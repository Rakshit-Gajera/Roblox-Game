--!strict
--[[
	RaidService — Hideout Raids, async PvP (Config/Raids, Logic/Raids, Layouts/Vault), M11.

	HOW A RAID WORKS
	  1. Every player rank 8+ publishes a VAULT SNAPSHOT (DataStore "RaidVaults_v1", key
	     "v_<userId>"): name, rank, defense, uncollected earnings, shield. Their overflow goes
	     into OrderedDataStore "RaidPool_v1" so raiders can find juicy vaults.
	  2. A raider asks for a target: we pick a random vault from the pool and check it
	     (Logic/Raids.canRaid). They see the name, rank and take, then press RAID.
	  3. RAID claims the vault with UpdateAsync (a lease: nobody else can raid it meanwhile) and
	     starts a solo heist on the Vault map, fortified with the defender's lasers, alarm mats,
	     sticky floors and guard posts.
	  4. The heist ends: UpdateAsync again — shield 8 h, release the lease, subtract the stolen
	     overflow. The raider keeps what they secured. The DEFENDER hears about it through their
	     inbox (the ledger, §14.5): their own session removes the loss from uncollected storage
	     (never their wallet) — or pays them a reward if their defenses caught the thief.
	The Copycats' hideout is a bot vault that's always there (every 30 min), so raids work in
	Studio without other players. Without DataStores, snapshots live in memory (one server).
]]

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)
local Raids = require(Shared.Logic.Raids)
local Hideout = require(Shared.Logic.Hideout)
local RaidsConfig = require(Shared.Config.Raids)
local Net = require(script.Parent.Parent.Net)
local VaultLayout = require(Shared.Layouts.Vault)

local RaidService = {} :: any
local services: any

local RED = Color3.fromRGB(255, 90, 90)
local HUB = CFrame.new(0, 200, 0)
local SLOT_KINDS: { [string]: string } = {}
for id, slot in VaultLayout.Variants[1].defenseSlots do
	SLOT_KINDS[id] = slot.kind
end

local vaults: DataStore? = nil
local pool: OrderedDataStore? = nil
local memory: { [string]: any } = {} -- offline fallback
local offers: { [Player]: any } = {} -- the target a player was shown (must match when they press RAID)
local lastPublish: { [Player]: number } = {}

-- ── storage helpers ─────────────────────────────────────────────────────

local function key(userId: number): string
	return "v_" .. userId
end

local function read(userId: number): any
	if not vaults then
		return memory[key(userId)]
	end
	local ok, v = pcall(function()
		return (vaults :: DataStore):GetAsync(key(userId))
	end)
	return if ok then v else nil
end

local function update(userId: number, fn: (any) -> any): (boolean, any)
	if not vaults then
		local new = fn(memory[key(userId)])
		if new ~= nil then
			memory[key(userId)] = new
		end
		return true, memory[key(userId)]
	end
	local ok, v = pcall(function()
		return (vaults :: DataStore):UpdateAsync(key(userId), fn)
	end)
	return ok, v
end

local function profileOf(player: Player): any?
	return services.DataService:Get(player)
end

-- ── publishing your vault ───────────────────────────────────────────────

--- Write (merge) this player's public vault snapshot. Keeps any shield/lease already stored.
function RaidService:Publish(player: Player)
	local p = profileOf(player)
	if not p or p.rank < RaidsConfig.UnlockRank then
		return
	end
	local now = os.time()
	lastPublish[player] = now
	Hideout.tick(p.hideout, p.trophies, now)
	local fresh = {
		userId = player.UserId,
		name = player.DisplayName,
		rank = p.rank,
		storage = p.hideout.storage,
		rate = Hideout.ratePerHour(p.hideout, p.trophies),
		capacity = Hideout.capacity(p.hideout, p.trophies),
		at = now,
		defense = table.clone(p.raid.defense),
		shieldUntil = p.raid.shieldUntil,
		leaseUntil = 0,
		leaseBy = 0,
		crewId = p.crewId or "",
	}
	local ok, stored = update(player.UserId, function(old)
		if typeof(old) == "table" then
			fresh.shieldUntil = math.max(fresh.shieldUntil, old.shieldUntil or 0)
			fresh.leaseUntil = old.leaseUntil or 0
			fresh.leaseBy = old.leaseBy or 0
		end
		return fresh
	end)
	if ok and typeof(stored) == "table" and pool then
		local take = Raids.overflow(stored.storage)
		task.spawn(function()
			pcall(function()
				if take >= RaidsConfig.MinTake then
					(pool :: OrderedDataStore):SetAsync(tostring(player.UserId), take)
				else
					(pool :: OrderedDataStore):RemoveAsync(tostring(player.UserId))
				end
			end)
		end)
	end
end

-- ── finding a target ────────────────────────────────────────────────────

local function candidateIds(): { number }
	local ids = {}
	if pool then
		local ok, page = pcall(function()
			return (pool :: OrderedDataStore):GetSortedAsync(false, 50):GetCurrentPage()
		end)
		if ok and page then
			for _, e in page do
				table.insert(ids, tonumber(e.key) or 0)
			end
		end
	else
		for k, v in memory do
			if string.sub(k, 1, 2) == "v_" then
				table.insert(ids, v.userId)
			end
		end
	end
	-- shuffle so the same vault isn't always first
	for i = #ids, 2, -1 do
		local j = math.random(1, i)
		ids[i], ids[j] = ids[j], ids[i]
	end
	return ids
end

local function offerFor(_player: Player, snap: any, revenge: boolean): any
	local take = Raids.overflow(Raids.storageNow(snap, os.time()))
	return {
		userId = snap.userId,
		name = snap.name,
		rank = snap.rank,
		take = take,
		revenge = revenge,
		defenses = (function()
			local n = 0
			for _ in Raids.cleanDefense(snap.defense, SLOT_KINDS) do
				n += 1
			end
			return n
		end)(),
	}
end

function RaidService:Find(player: Player): (any?, string?)
	local p = profileOf(player)
	if not p then
		return nil, "Still loading..."
	end
	if p.rank < RaidsConfig.UnlockRank then
		return nil, string.format("Raids unlock at rank %d.", RaidsConfig.UnlockRank)
	end
	local now = os.time()
	for _, id in candidateIds() do
		local snap = read(id)
		if typeof(snap) == "table" then
			local ok = Raids.canRaid(snap, now, player.UserId, p.rank, p.crewId or "")
			if ok then
				local offer = offerFor(player, snap, false)
				offers[player] = offer
				return offer, nil
			end
		end
	end
	return nil, "No vaults to raid right now. Try the Copycats' hideout!"
end

-- ── raiding ─────────────────────────────────────────────────────────────

local function defendersFor(defense: { [string]: string }): { string }
	local out = {}
	for _, id in defense do
		local def = RaidsConfig.ById[id]
		if def and def.kind == "Post" and def.guard then
			table.insert(out, def.guard)
		end
	end
	return out
end

local function startRaid(player: Player, raid: any)
	local p = profileOf(player) :: any
	p.raid.lastRaidAt = os.time()
	raid.postGuards = defendersFor(raid.defense)
	services.HeistService:Toast(
		player,
		string.format("RAID! %s's vault — steal up to %s from the safe!", raid.name, Format.cash(raid.take)),
		RED
	)
	services.HeistService:StartGroup({ player }, "Raid", { raid = raid })
end

function RaidService:Raid(player: Player, targetUserId: any): (boolean, string)
	local p = profileOf(player)
	if not p then
		return false, "Still loading..."
	end
	if p.rank < RaidsConfig.UnlockRank then
		return false, string.format("Raids unlock at rank %d.", RaidsConfig.UnlockRank)
	end
	if services.PartyService:InParty(player) then
		return false, "Raids are solo — leave your party first."
	end
	if not services.HeistService:IsFree(player) then
		return false, "Finish what you're doing first."
	end
	local now = os.time()
	if now - p.raid.lastRaidAt < RaidsConfig.CooldownSeconds then
		return false,
			"Catch your breath! Next raid in " .. (RaidsConfig.CooldownSeconds - (now - p.raid.lastRaidAt)) .. " s."
	end
	local offer = offers[player]
	if not offer or offer.userId ~= targetUserId then
		return false, "Find a target first."
	end
	offers[player] = nil
	local why: string? = nil
	local take = 0
	local snapshot: any = nil
	local ok = update(offer.userId, function(snap)
		if typeof(snap) ~= "table" then
			why = "That vault is gone."
			return nil
		end
		local can, reason = Raids.canRaid(snap, now, player.UserId, p.rank, p.crewId or "", offer.revenge)
		if not can then
			why = reason
			return nil
		end
		take = Raids.claim(snap, player.UserId, now)
		snapshot = snap
		return snap
	end)
	if not ok or why or not snapshot then
		return false, why or "Couldn't reach that vault. Try again."
	end
	startRaid(player, {
		defenderId = offer.userId,
		name = snapshot.name,
		take = take,
		defense = Raids.cleanDefense(snapshot.defense, SLOT_KINDS),
		bot = false,
	})
	return true, "Here we go!"
end

function RaidService:RaidCopycats(player: Player): (boolean, string)
	local p = profileOf(player)
	if not p then
		return false, "Still loading..."
	end
	if p.rank < RaidsConfig.UnlockRank then
		return false, string.format("Raids unlock at rank %d.", RaidsConfig.UnlockRank)
	end
	if services.PartyService:InParty(player) then
		return false, "Raids are solo — leave your party first."
	end
	if not services.HeistService:IsFree(player) then
		return false, "Finish what you're doing first."
	end
	local wait = RaidsConfig.Copycats.cooldownSeconds - (os.time() - p.raid.copycatsAt)
	if wait > 0 then
		return false, "The Copycats are rebuilding. Back in " .. math.ceil(wait / 60) .. " min."
	end
	p.raid.copycatsAt = os.time()
	startRaid(player, {
		defenderId = 0,
		name = RaidsConfig.Copycats.name,
		take = Raids.copycatsTake(p.rank),
		defense = Raids.cleanDefense(RaidsConfig.Copycats.defense, SLOT_KINDS),
		bot = true,
	})
	return true, "Raiding the Copycats!"
end

--- Revenge: raid someone from your log (rank gap ignored, shield still respected).
function RaidService:Revenge(player: Player, index: any): (boolean, string)
	local p = profileOf(player)
	local entry = p and typeof(index) == "number" and p.raid.log[index]
	if not entry or not entry.revenge or entry.outgoing or entry.userId == 0 then
		return false, "Nothing to take revenge for."
	end
	local snap = read(entry.userId)
	if typeof(snap) ~= "table" then
		return false, "Their vault isn't open for raids."
	end
	local can, why = Raids.canRaid(snap, os.time(), player.UserId, p.rank, p.crewId or "", true)
	if not can then
		return false, why or "Not now."
	end
	entry.revenge = false
	offers[player] = offerFor(player, snap, true)
	return self:Raid(player, entry.userId)
end

-- ── the raid heist ──────────────────────────────────────────────────────

local function postRoute(pos: Vector3): { any }
	local r = 3
	local out = {}
	for _, c in { { -r, -r }, { r, -r }, { r, r }, { -r, r } } do
		table.insert(out, { pos = Vector3.new(pos.X + c[1], 0, pos.Z + c[2]), wait = 1, doze = false })
	end
	return out
end

--- A copy of the vault variant with the defender's defenses added (HeistService calls this).
function RaidService:Fortify(variant: any, raid: any): any
	local v = table.clone(variant)
	v.lasers = table.clone(v.lasers or {})
	v.routes = table.clone(v.routes)
	v.raidPads = {}
	local i = 0
	for slotId, id in raid.defense do
		local slot = variant.defenseSlots[slotId]
		local def = RaidsConfig.ById[id]
		if slot and def then
			i += 1
			if def.kind == "Laser" and slot.gap then
				for _, h in { 1.2, 3.2 } do
					table.insert(v.lasers, {
						a = Vector3.new(slot.gap[1], h, slot.pos.Z),
						b = Vector3.new(slot.gap[2], h, slot.pos.Z),
						period = 4,
						onTime = 2.4,
						offset = i * 1.3,
					})
				end
			elseif def.kind == "Alarm" or def.kind == "Sticky" then
				table.insert(
					v.raidPads,
					{ kind = def.kind, pos = slot.pos, size = if slot.gap then 4 else 6, name = def.name }
				)
			elseif def.kind == "Post" then
				table.insert(v.routes, postRoute(slot.pos))
			end
		end
	end
	return v
end

--- Build the alarm mats and sticky floors (after the map is built).
function RaidService:Setup(heist: any, resolved: any)
	heist.raidPads = {}
	local origin = CFrame.new(heist.built.origin.Position)
	for _, pad in resolved.raidPads or {} do
		local part = services.LayoutBuilder.Part({
			Name = pad.kind .. "Pad",
			Size = Vector3.new(pad.size, 0.15, pad.size),
			CFrame = origin * CFrame.new(pad.pos + Vector3.new(0, 0.2, 0)),
			Color = if pad.kind == "Alarm" then Color3.fromRGB(220, 50, 50) else Color3.fromRGB(80, 200, 60),
			Material = if pad.kind == "Alarm" then Enum.Material.Neon else Enum.Material.Sand,
			Transparency = if pad.kind == "Alarm" then 0.4 else 0,
			CanCollide = false,
			Parent = heist.built.model,
		})
		table.insert(heist.raidPads, { kind = pad.kind, part = part, name = pad.name, lastTrip = {} })
	end
end

local function onPad(part: BasePart, pos: Vector3): boolean
	local d = part.CFrame:PointToObjectSpace(pos)
	local h = part.Size / 2
	return math.abs(d.X) <= h.X and math.abs(d.Z) <= h.Z and d.Y > -1 and d.Y < 6
end

--- Every frame during a raid: alarm mats and sticky floors.
function RaidService:Step(heist: any)
	if not heist.raidPads then
		return
	end
	local now = os.clock()
	for player, run in heist.runs do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and not run.hidden and not run.jailed and not run.escaped then
			local sticky = false
			for _, pad in heist.raidPads do
				if onPad(pad.part, hrp.Position) then
					if pad.kind == "Sticky" then
						sticky = true
					elseif now - (pad.lastTrip[player] or 0) > 4 then
						pad.lastTrip[player] = now
						heist.trapHits = (heist.trapHits or 0) + 1
						services.GuardService:AlertAll(heist, hrp.Position)
						services.HeistService:Event(heist, "Noise", { pos = hrp.Position, radius = 40 })
						services.HeistService:Toast(player, "🚨 ALARM MAT! Every guard heard that.", RED)
					end
				end
			end
			local want = if sticky then 0.5 else nil
			if run.trapSlow ~= want then
				run.trapSlow = want
				services.HeistService:ApplySpeed(run)
			end
		end
	end
end

--- The raid heist ended for the raider. `stolen` = overflow they got out of the vault.
function RaidService:OnRaidEnd(heist: any, player: Player, success: boolean, run: any)
	local raid = heist.raid
	local p = profileOf(player)
	if not raid or not p then
		return
	end
	local stolen = 0
	for _, it in heist.secured do
		if it.id == "VaultOverflow" then
			stolen += it.value
		end
	end
	local caught = run.stats.timesCaught > 0 or not success
	local defended = stolen == 0 and (caught or (heist.trapHits or 0) > 0)
	local now = os.time()
	p.raid.stolen += stolen
	Raids.addLog(p.raid, {
		at = now,
		userId = raid.defenderId,
		name = raid.name,
		text = if stolen > 0
			then string.format("You raided %s and stole %s", raid.name, Format.cash(stolen))
			else string.format("Your raid on %s failed", raid.name),
		revenge = false,
		outgoing = true,
	})
	services.DataService:Changed(player)
	if stolen > 0 then
		services.HubLifeService:News(
			string.format("%s raided %s's vault for %s!", player.DisplayName, raid.name, Format.cash(stolen))
		)
	end
	if raid.bot then
		return
	end
	-- shield the vault, release the lease, take the overflow out of the snapshot
	task.spawn(function()
		update(raid.defenderId, function(snap)
			if typeof(snap) ~= "table" then
				return nil
			end
			Raids.finish(snap, now, stolen)
			return snap
		end)
		services.DataService:SendInbox(raid.defenderId, {
			kind = "raided",
			raider = player.UserId,
			name = player.DisplayName,
			amount = stolen,
			defended = defended,
			at = now,
		})
	end)
end

-- the defender's own session applies the raid (the ledger)
local function onRaided(player: Player, msg: any)
	local p = profileOf(player)
	if not p or typeof(msg.amount) ~= "number" then
		return
	end
	local now = os.time()
	Hideout.tick(p.hideout, p.trophies, now)
	local left, lost = Raids.applyLoss(p.hideout.storage, msg.amount)
	p.hideout.storage = left
	p.raid.shieldUntil = math.max(p.raid.shieldUntil, (msg.at or now) + RaidsConfig.ShieldHours * 3600)
	p.raid.raided += 1
	local name = tostring(msg.name or "Someone")
	local text
	if msg.defended then
		p.raid.defended += 1
		local r = RaidsConfig.DefendReward
		services.DailyService:Grant(player, { cash = r.cash, xp = r.xp }, "RaidDefense")
		text = string.format("%s tried to raid you — your defenses caught them! +%s", name, Format.cash(r.cash))
	elseif lost > 0 then
		text = string.format("%s raided your vault and took %s of your overflow", name, Format.cash(lost))
	else
		text = string.format("%s raided your vault but found nothing", name)
	end
	Raids.addLog(p.raid, {
		at = msg.at or now,
		userId = tonumber(msg.raider) or 0,
		name = name,
		text = text,
		revenge = not msg.defended,
		outgoing = false,
	})
	services.HeistService:Toast(
		player,
		"🛡 " .. text .. " (8 h shield)",
		if msg.defended then Color3.fromRGB(120, 255, 140) else RED
	)
	services.DataService:Changed(player)
	task.defer(function()
		RaidService:Publish(player)
	end)
end

-- ── client ──────────────────────────────────────────────────────────────

function RaidService:State(player: Player): any
	local p = profileOf(player)
	if not p then
		return nil
	end
	local now = os.time()
	Hideout.tick(p.hideout, p.trophies, now)
	local items = {}
	for _, d in RaidsConfig.Defenses do
		table.insert(items, {
			id = d.id,
			name = d.name,
			icon = d.icon,
			kind = d.kind,
			slots = d.slots,
			cost = d.cost,
			rank = d.rank,
			blurb = d.blurb,
			owned = p.raid.owned[d.id] or 0,
		})
	end
	local slots = {}
	for id, slot in VaultLayout.Variants[1].defenseSlots do
		table.insert(slots, { id = id, kind = slot.kind, item = p.raid.defense[id] or "" })
	end
	table.sort(slots, function(a, b)
		return a.id < b.id
	end)
	return {
		unlockRank = RaidsConfig.UnlockRank,
		rank = p.rank,
		overflow = Raids.overflow(p.hideout.storage),
		storage = math.floor(p.hideout.storage),
		shieldIn = math.max(0, p.raid.shieldUntil - now),
		cooldownIn = math.max(0, RaidsConfig.CooldownSeconds - (now - p.raid.lastRaidAt)),
		copycatsIn = math.max(0, RaidsConfig.Copycats.cooldownSeconds - (now - p.raid.copycatsAt)),
		copycatsTake = Raids.copycatsTake(p.rank),
		items = items,
		slots = slots,
		log = p.raid.log,
		offer = offers[player],
		stats = { raided = p.raid.raided, defended = p.raid.defended, stolen = p.raid.stolen },
	}
end

local function buildKiosk()
	local L = services.LayoutBuilder
	local kiosk = L.Part({
		Name = "RaidKiosk",
		Size = Vector3.new(6, 6, 3),
		CFrame = HUB * CFrame.new(-34, 3, 42),
		Color = Color3.fromRGB(160, 40, 50),
		Parent = workspace:FindFirstChild("HubFun") or workspace,
	})
	L.Sign({
		text = "🛡 HIDEOUT RAIDS",
		pos = Vector3.new(-34, 7.5, 43.6),
		size = Vector3.new(10, 1.8, 0.4),
		color = Color3.fromRGB(255, 160, 160),
	}, HUB, kiosk)
	local prompt = L.Prompt(kiosk, "Open", "Hideout Raids (rank " .. RaidsConfig.UnlockRank .. "+)", 0)
	prompt.MaxActivationDistance = 12
	prompt.Triggered:Connect(function(player)
		Net.fire(player, "OpenUI", "Raids")
	end)
	CollectionService:AddTag(kiosk, "RaidKiosk")
end

function RaidService:Init(s)
	services = s
end

function RaidService:Start()
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore("RaidVaults_v1")
	end)
	if ok and store then
		local probe = pcall(function()
			store:GetAsync("probe")
		end)
		if probe then
			vaults = store
			local okPool, p = pcall(function()
				return DataStoreService:GetOrderedDataStore("RaidPool_v1")
			end)
			pool = if okPool then p else nil
		end
	end
	if not vaults then
		print("[RaidService] DataStores unavailable — vaults are kept in memory for this session")
	end
	buildKiosk()
	services.DataService:OnInbox("raided", onRaided)
	services.DataService:OnLoaded(function(player)
		task.delay(5, function()
			if player.Parent then
				RaidService:Publish(player)
			end
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		offers[player] = nil
		lastPublish[player] = nil
		task.spawn(function()
			RaidService:Publish(player)
		end)
	end)
	Net.on("RequestRaid", { rate = { 4, 0.5 } }, function(player, action, a, b)
		local p = profileOf(player)
		if not p or typeof(action) ~= "string" then
			return
		end
		local done: boolean, message: string? = true, nil
		if action == "buy" then
			local can, why = Raids.canBuy(p.raid, a, p.rank, services.EconomyService:GetCash(player))
			if
				can and services.EconomyService:SpendCash(player, RaidsConfig.ById[a].cost, "Raids", "Defense_" .. a)
			then
				p.raid.owned[a] = (p.raid.owned[a] or 0) + 1
				message = "Bought " .. RaidsConfig.ById[a].name .. "! Now place it in a slot."
			else
				done, message = false, why or "Can't buy that."
			end
		elseif action == "place" then
			if typeof(a) ~= "string" or typeof(b) ~= "string" then
				return Net.reject(player, "RequestRaid", "bad place")
			end
			done, message = Raids.place(p.raid, a, b, SLOT_KINDS)
			if done then
				task.spawn(function()
					RaidService:Publish(player)
				end)
			end
		elseif action == "find" then
			local offer, why = RaidService:Find(player)
			done, message = offer ~= nil, if offer then nil else why
		elseif action == "raid" then
			done, message = RaidService:Raid(player, a)
		elseif action == "copycats" then
			done, message = RaidService:RaidCopycats(player)
		elseif action == "revenge" then
			done, message = RaidService:Revenge(player, a)
		end
		if message then
			services.HeistService:Toast(
				player,
				message,
				if done then Color3.fromRGB(120, 255, 140) else Color3.fromRGB(255, 170, 90)
			)
		end
		services.DataService:Changed(player)
		Net.fire(player, "RaidState", RaidService:State(player))
	end)
	-- keep vault snapshots fresh (storage keeps filling while you play)
	task.spawn(function()
		while true do
			task.wait(60)
			local now = os.time()
			for _, player in Players:GetPlayers() do
				if now - (lastPublish[player] or 0) > 180 then
					pcall(RaidService.Publish, RaidService, player)
				end
			end
		end
	end)
end

return RaidService
