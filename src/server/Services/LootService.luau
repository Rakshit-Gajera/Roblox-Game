--!strict
--[[
	LootService — loot items, bags, throwing, and securing loot at the getaway van (prompt §4.7).

	SERVER AUTHORITY: a bag's contents and value live only here (in Run.bag / worldBags).
	The client never tells us what is in a bag; it only asks to drop or throw "my bag".
	Thrown bags are physics parts owned by the server (SetNetworkOwner(nil)).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Bag = require(Shared.Logic.Bag)
local LootRoll = require(Shared.Logic.LootRoll)
local Rarity = require(Shared.Config.Rarity)
local Loot = require(Shared.Config.Loot)
local HeistConfig = require(Shared.Config.Heist)
local Format = require(Shared.Util.Format)

local LootService = {} :: any
local services: any

export type WorldBag = {
	part: BasePart,
	bag: Bag.Bag,
	prompt: ProximityPrompt,
	landed: boolean,
	thrower: Player?,
}

local BAG_COLOR = Color3.fromRGB(150, 105, 60)

local function hrpOf(player: Player): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

local function inZone(zone: { cframe: CFrame, size: Vector3 }, pos: Vector3): boolean
	local p = zone.cframe:PointToObjectSpace(pos)
	local h = zone.size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end
LootService.inZone = inZone

-- ── loot items in the level ─────────────────────────────────────────────

local function buildLootPart(item: any, pos: Vector3, parent: Instance): BasePart
	local rarity = Rarity[item.rarity]
	local s = 0.9 + item.weight * 0.3
	local asset = services.LayoutBuilder:FindAsset("Loot_" .. item.id)
	local main: BasePart
	if asset and asset:IsA("BasePart") then
		main = asset
		main.Anchored = true
		main.CFrame = CFrame.new(pos)
		main.Parent = parent
	else
		main = Create("Part", {
			Name = item.id,
			Size = Vector3.new(s, s, s),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(25), 0),
			Color = item.color or rarity.color,
			Material = if rarity.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			Anchored = true,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	main:SetAttribute("Rarity", item.rarity)
	main:SetAttribute("LootName", item.name)
	if rarity.glow then
		Create("PointLight", { Color = rarity.color, Range = 8, Brightness = 1.5, Parent = main })
	end
	Create("BillboardGui", {
		Size = UDim2.fromOffset(160, 40),
		StudsOffsetWorldSpace = Vector3.new(0, s / 2 + 1.2, 0),
		MaxDistance = 28,
		LightInfluence = 0,
		Parent = main,
	}, {
		Create("TextLabel", {
			Size = UDim2.fromScale(1, 0.55),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			Text = item.name,
			TextColor3 = rarity.color,
			TextStrokeTransparency = 0.3,
		}),
		Create("TextLabel", {
			Position = UDim2.fromScale(0, 0.55),
			Size = UDim2.fromScale(1, 0.45),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			Text = Format.cash(item.value),
			TextColor3 = Color3.fromRGB(140, 255, 140),
			TextStrokeTransparency = 0.3,
		}),
	})
	return main
end

-- Show/hide a loot part and everything on it (used for loot locked behind an objective).
local function setLootVisible(p: BasePart, visible: boolean)
	p.Transparency = if visible then 0 else 1
	for _, d in p:GetDescendants() do
		if d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("PointLight") then
			(d :: any).Enabled = visible
		end
	end
end

--- Put one loot item in the world with a Grab prompt. `lockedBy` hides it until that objective opens.
function LootService:PlaceItem(heist: any, entry: any, pos: Vector3, lockedBy: string?): BasePart
	local p = buildLootPart(entry, pos, heist.built.loot)
	local prompt = Create("ProximityPrompt", {
		ActionText = "Grab",
		ObjectText = string.format("%s (%s)", entry.name, Format.cash(entry.value)),
		HoldDuration = 0.2 + 0.12 * entry.weight,
		MaxActivationDistance = 8,
		RequiresLineOfSight = false,
		Parent = p,
	}) :: ProximityPrompt
	prompt.Triggered:Connect(function(player)
		self:TryGrab(heist, player, p, entry)
	end)
	heist.lootItems[p] = entry
	if lockedBy then
		p:SetAttribute("LockedBy", lockedBy)
		setLootVisible(p, false)
		heist.lockedLoot[lockedBy] = heist.lockedLoot[lockedBy] or {}
		table.insert(heist.lockedLoot[lockedBy], p)
	end
	return p
end

--- Roll and place an item on every chosen loot spot. Sets heist.spawnedValue and heist.lootTarget.
function LootService:SpawnLoot(heist: any)
	local rng = heist.rng:Fork("loot")
	local total = 0
	heist.lootItems = {}
	heist.lockedLoot = {}
	local pityDone = not heist.pity
	for _, spot in heist.built.lootSpots do
		local item = nil
		if not pityDone and not spot.locked then
			-- pity: this spot is guaranteed Rare-or-better (if its pool has one)
			item = LootRoll.rollSpot(rng, spot.tag, spot.boost, 2)
			pityDone = item ~= nil
		end
		item = item or LootRoll.rollSpot(rng, spot.tag, spot.boost)
		if not item then
			continue
		end
		local value = math.floor(item.value * heist.scaling.lootMult + 0.5)
		if item.id == "VaultOverflow" and heist.raid then
			value = heist.raid.take -- the defender's overflow, decided when the raid started
		end
		local entry = { id = item.id, name = item.name, rarity = item.rarity, value = value, weight = item.weight }
		self:PlaceItem(heist, entry, spot.pos, spot.locked)
		total += value
	end
	heist.spawnedValue = total
	heist.lootTarget = math.floor(total * heist.target.lootTargetRatio / 5 + 0.5) * 5
end

--- An objective opened: reveal the loot it was guarding (the big "vault opening" moment).
function LootService:Unlock(heist: any, objectiveId: string)
	local parts = heist.lockedLoot and heist.lockedLoot[objectiveId]
	if not parts then
		return
	end
	heist.lockedLoot[objectiveId] = nil
	for _, p in parts do
		if p.Parent then
			p:SetAttribute("LockedBy", nil)
			setLootVisible(p, true)
			local entry = heist.lootItems[p]
			if entry then
				services.HeistService:Event(
					heist,
					"LootRevealed",
					{ pos = p.Position, rarity = entry.rarity, name = entry.name }
				)
			end
		end
	end
end

--- Golden Loot event: a Legendary-or-better item floats above a random loot spot.
function LootService:SpawnGolden(heist: any): any?
	local spots = heist.built.lootSpots
	if #spots == 0 then
		return nil
	end
	local rng = heist.rng:Fork("golden")
	local spot = spots[rng:NextInteger(1, #spots)]
	local item = LootRoll.rollSpot(rng, spot.tag, 3, 4)
	if not item then
		local legendary = {}
		for _, it in Loot.Items do
			if it.rarity == "Legendary" then
				table.insert(legendary, it)
			end
		end
		item = rng:Pick(legendary)
	end
	if not item then
		return nil
	end
	local entry = {
		id = item.id,
		name = "Golden " .. item.name,
		rarity = item.rarity,
		value = math.floor(item.value * 1.5 * heist.scaling.lootMult + 0.5),
		weight = item.weight,
		color = Color3.fromRGB(255, 200, 40),
	}
	local p = self:PlaceItem(heist, entry, spot.pos + Vector3.new(0, 2.2, 0))
	services.HeistService:Event(heist, "LootRevealed", { pos = p.Position, rarity = entry.rarity, name = entry.name })
	return entry
end

--- The closest loot a Copycat could grab (not locked, still there).
function LootService:NearestFreeLoot(heist: any, from: Vector3): BasePart?
	local best, bestD = nil, math.huge
	for p in heist.lootItems do
		if p.Parent and p:GetAttribute("LockedBy") == nil then
			local d = (p.Position - from).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

--- A Copycat takes an item. Returns true if it was still there.
function LootService:Steal(heist: any, p: BasePart): boolean
	local entry = heist.lootItems[p]
	if not entry or not p.Parent then
		return false
	end
	heist.lootItems[p] = nil
	local pos = p.Position
	p:Destroy()
	services.HeistService:Event(heist, "CopycatStole", { name = entry.name, value = entry.value, pos = pos })
	return true
end

function LootService:TryGrab(heist: any, player: Player, p: BasePart, entry: any)
	local run = services.HeistService:GetActiveRun(heist, player)
	if not run or not p.Parent then
		return
	end
	local hrp = hrpOf(player)
	if not hrp or (hrp.Position - p.Position).Magnitude > 12 then
		services.HeistService:Reject(player, "Grab", "too far")
		return
	end
	if not Bag.add(run.bag, entry) then
		services.HeistService:Toast(
			player,
			"Bag full! Stash it at the van or throw it (Q).",
			Color3.fromRGB(255, 180, 80)
		)
		return
	end
	heist.lootItems[p] = nil
	local pos = p.Position
	p:Destroy()
	self:UpdateBagVisual(run)
	services.HeistService:ApplySpeed(run)
	services.HeistService:Event(heist, "LootGrabbed", {
		player = player.UserId,
		name = entry.name,
		rarity = entry.rarity,
		value = entry.value,
		pos = pos,
	})
	services.TelemetryService:Funnel(player, "LootGrabbed")
end

-- ── the bag on your back ────────────────────────────────────────────────

function LootService:UpdateBagVisual(run: any)
	local char = run.player.Character
	if not char then
		return
	end
	local existing = char:FindFirstChild("LootBag")
	if Bag.isEmpty(run.bag) then
		if existing then
			existing:Destroy()
		end
		char:SetAttribute("BagValue", 0)
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local fill = Bag.fill(run.bag)
	local size = 1.4 + fill * 1.6
	local bagPart = existing :: BasePart?
	if not bagPart then
		local p = Create("Part", {
			Name = "LootBag",
			Shape = Enum.PartType.Ball,
			Color = BAG_COLOR,
			Material = Enum.Material.Fabric,
			CanCollide = false,
			CanQuery = false,
			Massless = true,
		}) :: Part
		bagPart = p
	end
	local b = bagPart :: BasePart
	b.Size = Vector3.new(size, size, size)
	local weld = b:FindFirstChildOfClass("Weld")
	if weld then
		weld:Destroy()
	end
	b.CFrame = torso.CFrame * CFrame.new(0, 0.2, 0.6 + size / 2)
	b.Parent = char
	Create("Weld", { Part0 = torso, Part1 = b, C0 = CFrame.new(0, 0.2, 0.6 + size / 2), Parent = b })
	char:SetAttribute("BagValue", run.bag.value)
end

-- ── bags in the world (dropped or thrown) ───────────────────────────────

local function createWorldBag(self: any, heist: any, items: { Bag.BagItem }, cf: CFrame, thrower: Player?): WorldBag
	local bag = Bag.new(math.huge)
	for _, it in items do
		Bag.add(bag, it)
	end
	local size = 1.6 + math.clamp(bag.weight / HeistConfig.Bag.BaseCapacity, 0, 1) * 1.2
	local p = Create("Part", {
		Name = "DroppedBag",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		CFrame = cf,
		Color = BAG_COLOR,
		Material = Enum.Material.Fabric,
		CanCollide = true,
		Parent = heist.built.fx,
	}) :: Part
	local bouncy = heist.modifier and heist.modifier.effects.bouncyBags
	-- Butterfingers modifier: bags are super bouncy
	p.CustomPhysicalProperties = if bouncy
		then PhysicalProperties.new(1.2, 0.3, 0.95, 1, 100)
		else PhysicalProperties.new(1.2, 0.8, 0.15)
	local prompt = Create("ProximityPrompt", {
		ActionText = "Pick up",
		ObjectText = "Loot bag (" .. Format.cash(bag.value) .. ")",
		HoldDuration = 0.15,
		MaxActivationDistance = HeistConfig.Bag.PickupRange,
		RequiresLineOfSight = false,
		Parent = p,
	}) :: ProximityPrompt
	local wb: WorldBag = { part = p, bag = bag, prompt = prompt, landed = false, thrower = thrower }
	heist.worldBags[p] = wb
	p:SetNetworkOwner(nil)
	prompt.Triggered:Connect(function(player)
		self:PickUpWorldBag(heist, player, wb)
	end)
	return wb
end

function LootService:PickUpWorldBag(heist: any, player: Player, wb: WorldBag)
	local run = services.HeistService:GetActiveRun(heist, player)
	if not run or not wb.part.Parent then
		return
	end
	local hrp = hrpOf(player)
	if not hrp or (hrp.Position - wb.part.Position).Magnitude > HeistConfig.Bag.PickupRange + 4 then
		services.HeistService:Reject(player, "PickUpBag", "too far")
		return
	end
	local moved = Bag.merge(run.bag, wb.bag)
	if moved == 0 then
		services.HeistService:Toast(player, "Your bag is too full to carry that!", Color3.fromRGB(255, 180, 80))
		return
	end
	if Bag.isEmpty(wb.bag) then
		heist.worldBags[wb.part] = nil
		wb.part:Destroy()
	else
		wb.prompt.ObjectText = "Loot bag (" .. Format.cash(wb.bag.value) .. ")"
		services.HeistService:Toast(player, "Couldn't fit everything — some loot is still in the bag.")
	end
	self:UpdateBagVisual(run)
	services.HeistService:ApplySpeed(run)
	services.HeistService:Event(heist, "BagPickedUp", { player = player.UserId })
end

--- Drop (velocity = nil) or throw your bag.
function LootService:ReleaseBag(heist: any, run: any, direction: Vector3?): boolean
	if Bag.isEmpty(run.bag) then
		return false
	end
	local hrp = hrpOf(run.player)
	if not hrp then
		return false
	end
	local items = Bag.take(run.bag)
	local start: CFrame
	if direction then
		local flatAim = Vector3.new(direction.X, 0, direction.Z)
		local ahead = if flatAim.Magnitude > 0.05 then flatAim.Unit else hrp.CFrame.LookVector
		start = CFrame.new(hrp.Position + Vector3.new(0, 2, 0) + ahead * 2)
	else
		start = CFrame.new(hrp.Position + hrp.CFrame.LookVector * 2.5 + Vector3.new(0, -0.5, 0))
	end
	local wb = createWorldBag(self, heist, items, start, run.player)
	if direction then
		-- flatten the aim a bit so throws arc nicely instead of straight up/down
		local flatDir = Vector3.new(direction.X, 0, direction.Z)
		flatDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else hrp.CFrame.LookVector
		local up = math.clamp(direction.Y, -0.3, 0.8)
		local power = run.perks and run.perks.throwMult or 1 -- Muscle throws farther
		wb.part.AssemblyLinearVelocity = flatDir * HeistConfig.Bag.ThrowSpeed * power
			+ Vector3.new(0, HeistConfig.Bag.ThrowUpSpeed + up * 20, 0)
		run.stats.bagsThrown += 1
		services.HeistService:Event(heist, "BagThrown", { player = run.player.UserId, from = start.Position })
		self:WatchLanding(heist, wb)
	elseif heist.modifier and heist.modifier.effects.bouncyBags then
		-- Butterfingers: a dropped bag bounces away in a random direction
		local a = heist.rng:NextRange(0, math.pi * 2)
		wb.part.AssemblyLinearVelocity = Vector3.new(math.cos(a) * 22, 26, math.sin(a) * 22)
		services.HeistService:Event(heist, "BagDropped", { player = run.player.UserId, bouncy = true })
		self:WatchLanding(heist, wb)
	else
		wb.landed = true
		services.HeistService:Event(heist, "BagDropped", { player = run.player.UserId })
	end
	self:UpdateBagVisual(run)
	services.HeistService:ApplySpeed(run)
	return true
end

--- Wait for a thrown bag to settle: it makes noise when it lands.
local CATCH_RADIUS = 4.5

--- A free teammate (not the thrower) within reach of a flying bag catches it into their own bag.
function LootService:TryCatch(heist: any, wb: WorldBag): boolean
	for player, run in heist.runs do
		if player ~= wb.thrower and services.HeistService:GetActiveRun(heist, player) then
			local hrp = hrpOf(player)
			if hrp and (hrp.Position - wb.part.Position).Magnitude <= CATCH_RADIUS then
				local moved = Bag.merge(run.bag, wb.bag)
				if moved > 0 then
					if Bag.isEmpty(wb.bag) then
						heist.worldBags[wb.part] = nil
						wb.part:Destroy()
					end
					self:UpdateBagVisual(run)
					services.HeistService:ApplySpeed(run)
					services.HeistService:Event(heist, "BagCaught", {
						player = player.UserId,
						by = player.DisplayName,
						from = wb.thrower and wb.thrower.DisplayName or "someone",
						pos = hrp.Position,
					})
					return Bag.isEmpty(wb.bag)
				end
			end
		end
	end
	return false
end

function LootService:WatchLanding(heist: any, wb: WorldBag)
	task.spawn(function()
		local started = os.clock()
		task.wait(0.3)
		while wb.part.Parent and os.clock() - started < 4 do
			if wb.part.AssemblyLinearVelocity.Magnitude < 2 then
				break
			end
			-- co-op: a teammate near a flying bag catches it (prompt §4.7 "throw bags to teammates")
			if self:TryCatch(heist, wb) then
				return
			end
			task.wait(0.1)
		end
		if not wb.part.Parent or heist.ended then
			return
		end
		wb.landed = true
		services.GuardService:OnNoise(heist, wb.part.Position, HeistConfig.Noise.LandRadius)
		services.HeistService:Event(heist, "Noise", { pos = wb.part.Position, radius = HeistConfig.Noise.LandRadius })
		services.HeistService:Event(heist, "BagLanded", { pos = wb.part.Position })
	end)
end

--- Confiscate everything a caught player was carrying.
function LootService:Confiscate(run: any): { Bag.BagItem }
	local items = Bag.take(run.bag)
	self:UpdateBagVisual(run)
	return items
end

-- ── securing loot at the van ────────────────────────────────────────────

local function secureItems(heist: any, items: { Bag.BagItem }, by: Player?, pos: Vector3)
	local value = 0
	for _, it in items do
		table.insert(heist.secured, it)
		value += it.value
	end
	heist.securedValue += value
	if value > 0 then
		services.HeistService:Event(heist, "Secured", {
			player = by and by.UserId,
			value = value,
			total = heist.securedValue,
			pos = pos,
		})
	end
end

--- Secure items that never were in a bag (Museum statues pushed into the van).
function LootService:SecureItems(heist: any, items: { Bag.BagItem }, by: Player?, pos: Vector3)
	secureItems(heist, items, by, pos)
end

--- Move a run's bag into the van.
function LootService:SecureRun(heist: any, run: any)
	if Bag.isEmpty(run.bag) then
		return
	end
	local hrp = hrpOf(run.player)
	secureItems(heist, Bag.take(run.bag), run.player, if hrp then hrp.Position else heist.built.vanZone.cframe.Position)
	self:UpdateBagVisual(run)
	services.HeistService:ApplySpeed(run)
end

--- Called ~5×/second: walking into the van zone, or a bag landing in it, secures loot.
function LootService:ZoneTick(heist: any)
	local zone = heist.built.vanZone
	for _, run in heist.runs do
		if not run.jailed and not Bag.isEmpty(run.bag) then
			local hrp = hrpOf(run.player)
			local reach = run.perks and run.perks.vanReach or 0 -- Driver
			local reachZone = if reach > 0
				then { cframe = zone.cframe, size = zone.size + Vector3.new(reach * 2, 0, reach * 2) }
				else zone
			if hrp and inZone(reachZone, hrp.Position) then
				self:SecureRun(heist, run)
			end
		end
	end
	for p, wb in heist.worldBags do
		if p.Parent and inZone(zone, p.Position) then
			heist.worldBags[p] = nil
			secureItems(heist, Bag.take(wb.bag), wb.thrower, p.Position)
			p:Destroy()
		elseif p.Parent and p.Position.Y < heist.built.floorY - 30 then
			-- fell out of the world: put it back near the van so loot is never lost to physics
			p.AssemblyLinearVelocity = Vector3.zero
			p.CFrame = zone.cframe * CFrame.new(0, 2, 16)
		end
	end
end

function LootService:Init(s)
	services = s
end

return LootService
