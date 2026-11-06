--!strict
--[[
	CrewService — player crews (prompt §10, M8). Rules live in Logic/Crews + Config/Crews.

	Storage
	  DataStore "Crews_v1":   "crew_<id>"  → the crew record (members, chest, all-time loot)
	                          "name_<lowercase name>" → crew id (names are unique)
	  OrderedDataStore "CrewLoot_<2026W46>": crew id → this week's chest (the crew board)
	  Each member's profile keeps only `crewId` and which chest goals they've been paid.
	Without DataStores (Studio) crews live in memory for the session.

	Safety: crew names and tags go through TextService filtering before they're saved, and
	anything the filter changes is refused. Invites only reach players in the same server.

	Client: "RequestCrewAction"(action, ...) and "RequestCrewState"() → "CrewState".
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local Crews = require(Shared.Logic.Crews)
local CrewsConfig = require(Shared.Config.Crews)
local Net = require(script.Parent.Parent.Net)

local CrewService = {} :: any
local services: any

type Crew = Crews.Crew

local GOOD = Color3.fromRGB(120, 255, 140)
local CREW_COLOR = Color3.fromRGB(120, 200, 255)

local ds: DataStore? = nil
local memory: { [string]: any } = {} -- offline fallback (Studio)
local crews: { [string]: Crew } = {} -- cache: crews with someone online here
local memberCrew: { [Player]: string } = {}
local pendingLoot: { [string]: number } = {}
local invites: { [Player]: { crewId: string, crewName: string, tag: string, from: string, expires: number } } = {}
local boardRows: { any } = {}
local boardCache: { [string]: { crew: Crew?, at: number } } = {}

-- ── storage helpers ─────────────────────────────────────────────────────

local function read(key: string): any
	if not ds then
		return memory[key]
	end
	local ok, value = pcall(function()
		return (ds :: DataStore):GetAsync(key)
	end)
	return if ok then value else nil
end

--- Atomic read-modify-write. `fn` changes the value and returns it (or nil to leave it as it was).
local function update(key: string, fn: (any) -> any): (boolean, any)
	if not ds then
		local new = fn(memory[key])
		if new ~= nil then
			memory[key] = new
		end
		return true, memory[key]
	end
	local ok, value = pcall(function()
		return (ds :: DataStore):UpdateAsync(key, fn)
	end)
	return ok, value
end

local function remove(key: string)
	if not ds then
		memory[key] = nil
		return
	end
	pcall(function()
		(ds :: DataStore):RemoveAsync(key)
	end)
end

local function crewKey(id: string): string
	return "crew_" .. id
end

local function nameKey(name: string): string
	return "name_" .. string.lower(name)
end

--- Roblox text filtering: true if the text is fine to show to everyone.
local function passesFilter(text: string, userId: number): boolean
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return RunService:IsStudio() -- filtering can't run in some Studio setups; live servers refuse
	end
	return result == text
end

-- ── membership ──────────────────────────────────────────────────────────

local function profileOf(player: Player): any?
	return services.DataService:Get(player)
end

function CrewService:CrewOf(player: Player): Crew?
	local id = memberCrew[player]
	return if id then crews[id] else nil
end

--- "[OWL]" for the nametag, or nil.
function CrewService:TagOf(player: Player): string?
	local c = self:CrewOf(player)
	return if c then c.tag else nil
end

local function setMembership(player: Player, crew: Crew?)
	local p = profileOf(player)
	if crew then
		crews[crew.id] = crew
		memberCrew[player] = crew.id
		if p then
			p.crewId = crew.id
		end
	else
		memberCrew[player] = nil
		if p then
			p.crewId = ""
		end
	end
	if p then
		services.DataService:Changed(player)
	end
	services.FlexService:RefreshNametag(player)
end

--- Pay this member for chest goals the crew reached that they haven't been paid for yet.
local function payGoals(player: Player)
	local p = profileOf(player)
	local crew = CrewService:CrewOf(player)
	if not p or not crew then
		return
	end
	local week = TimeKeys.weekKey(os.time())
	local reached = Crews.goalsReached(crew, week)
	for _, i in Crews.unpaidGoals(reached, p.crewChest, week) do
		local goal = CrewsConfig.ChestGoals[i]
		local got = services.DailyService:Grant(player, { cash = goal.cash, xp = goal.xp }, "CrewChest")
		services.HeistService:Toast(
			player,
			string.format("CREW CHEST goal %d reached (%s)! You get %s", i, Format.cash(goal.loot), got),
			CREW_COLOR
		)
	end
	if p.crewChest.week ~= week or p.crewChest.goals ~= reached then
		p.crewChest = { week = week, goals = reached }
		services.DataService:Changed(player)
	end
end

local function membersOnline(crewId: string): { Player }
	local out = {}
	for player, id in memberCrew do
		if id == crewId and player.Parent then
			table.insert(out, player)
		end
	end
	return out
end

local function sendState(player: Player)
	Net.fire(player, "CrewState", CrewService:State(player))
end

local function sendCrew(crewId: string)
	for _, m in membersOnline(crewId) do
		sendState(m)
	end
end

-- load (or drop) the saved crew when a player joins
local function onLoaded(player: Player, p: any)
	if p.crewId == "" then
		return
	end
	local crew = read(crewKey(p.crewId))
	if typeof(crew) ~= "table" or not crew.members or not crew.members[tostring(player.UserId)] then
		setMembership(player, nil) -- kicked while away, or the crew was disbanded
		return
	end
	setMembership(player, crew)
	payGoals(player)
end

-- ── actions ─────────────────────────────────────────────────────────────

function CrewService:Create(player: Player, rawName: any, rawTag: any): (boolean, string)
	local p = profileOf(player)
	if not p then
		return false, "Still loading..."
	end
	if memberCrew[player] then
		return false, "Leave your crew first."
	end
	if p.rank < CrewsConfig.CreateRank then
		return false, string.format("Crews unlock at rank %d.", CrewsConfig.CreateRank)
	end
	local name, whyName = Crews.cleanName(rawName)
	if not name then
		return false, whyName or "Bad name."
	end
	local tag, whyTag = Crews.cleanTag(rawTag)
	if not tag then
		return false, whyTag or "Bad tag."
	end
	if services.EconomyService:GetCash(player) < CrewsConfig.CreateCost then
		return false, "A crew costs " .. Format.cash(CrewsConfig.CreateCost) .. "."
	end
	if not passesFilter(name, player.UserId) or not passesFilter(tag, player.UserId) then
		return false, "That name or tag isn't allowed. Try another!"
	end
	local id = string.format("%d_%d", player.UserId, os.time())
	local claimedOk, owner = update(nameKey(name), function(old)
		if old ~= nil and old ~= id then
			return nil -- taken: leave it as it is
		end
		return id
	end)
	if not claimedOk then
		return false, "Couldn't reach the crew list. Try again in a minute."
	end
	if owner ~= id then
		return false, "That crew name is taken."
	end
	if not services.EconomyService:SpendCash(player, CrewsConfig.CreateCost, "Crew", "CreateCrew") then
		remove(nameKey(name))
		return false, "Not enough cash."
	end
	local crew = Crews.new(id, name, tag, player.UserId, player.DisplayName, os.time())
	local ok = update(crewKey(id), function()
		return crew
	end)
	if not ok then
		services.EconomyService:AddCash(player, CrewsConfig.CreateCost, "Crew", "CreateCrewRefund")
		remove(nameKey(name))
		return false, "Couldn't save the crew. You've been refunded."
	end
	setMembership(player, crew)
	p.crewChest = { week = TimeKeys.weekKey(os.time()), goals = 0 }
	services.AnnouncementService:Server(string.format("[%s] %s is a new crew in town!", tag, name), CREW_COLOR)
	services.TelemetryService:Custom(player, "CrewCreated", 1)
	return true, "Crew created! Invite people from the Crew tab."
end

function CrewService:Invite(player: Player, targetUserId: any): (boolean, string)
	local crew = self:CrewOf(player)
	if not crew then
		return false, "You're not in a crew."
	end
	local target = if typeof(targetUserId) == "number" then Players:GetPlayerByUserId(targetUserId) else nil
	if not target or target == player then
		return false, "They're not in this server."
	end
	if memberCrew[target] then
		return false, target.DisplayName .. " is already in a crew."
	end
	local okJoin, why = Crews.canJoin(crew)
	if not okJoin then
		return false, why or "Full."
	end
	invites[target] = {
		crewId = crew.id,
		crewName = crew.name,
		tag = crew.tag,
		from = player.DisplayName,
		expires = os.clock() + CrewsConfig.InviteSeconds,
	}
	services.HeistService:Toast(
		target,
		string.format(
			"%s invited you to [%s] %s! Open Hideout & Daily → Crew to join.",
			player.DisplayName,
			crew.tag,
			crew.name
		),
		CREW_COLOR
	)
	sendState(target)
	return true, "Invite sent to " .. target.DisplayName .. "."
end

function CrewService:Accept(player: Player): (boolean, string)
	local inv = invites[player]
	invites[player] = nil
	if not inv or os.clock() > inv.expires then
		return false, "That invite ran out."
	end
	if memberCrew[player] then
		return false, "Leave your crew first."
	end
	local why: string? = nil
	local ok, crew = update(crewKey(inv.crewId), function(c)
		if typeof(c) ~= "table" then
			why = "That crew doesn't exist any more."
			return nil
		end
		local can, reason = Crews.canJoin(c)
		if not can then
			why = reason
			return nil
		end
		c.members[tostring(player.UserId)] = { name = player.DisplayName, joined = os.time() }
		return c
	end)
	if not ok or why or typeof(crew) ~= "table" then
		return false, why or "Couldn't join right now. Try again."
	end
	setMembership(player, crew)
	local p = profileOf(player)
	if p then
		-- goals reached before you joined don't pay out to you
		local week = TimeKeys.weekKey(os.time())
		p.crewChest = { week = week, goals = Crews.goalsReached(crew, week) }
	end
	for _, m in membersOnline(crew.id) do
		crews[crew.id] = crew
		services.HeistService:Toast(m, player.DisplayName .. " joined [" .. crew.tag .. "]!", GOOD)
	end
	sendCrew(crew.id)
	return true, "Welcome to [" .. crew.tag .. "] " .. crew.name .. "!"
end

local function removeFrom(crewId: string, userId: number): Crew?
	local emptied = false
	local name = ""
	local ok, crew = update(crewKey(crewId), function(c)
		if typeof(c) ~= "table" then
			return nil
		end
		name = c.name
		if not Crews.removeMember(c, userId) then
			emptied = true
		end
		return c
	end)
	if emptied then
		remove(crewKey(crewId))
		if name ~= "" then
			remove(nameKey(name))
		end
		crews[crewId] = nil
		return nil
	end
	if ok and typeof(crew) == "table" then
		crews[crewId] = crew
		return crew
	end
	return nil
end

function CrewService:Leave(player: Player): (boolean, string)
	local crewId = memberCrew[player]
	if not crewId then
		return false, "You're not in a crew."
	end
	local crew = removeFrom(crewId, player.UserId)
	setMembership(player, nil)
	if crew then
		sendCrew(crewId)
	end
	return true, "You left the crew."
end

function CrewService:Kick(player: Player, userId: any): (boolean, string)
	local crew = self:CrewOf(player)
	if not crew or crew.owner ~= player.UserId then
		return false, "Only the crew boss can do that."
	end
	if typeof(userId) ~= "number" or userId == player.UserId or not crew.members[tostring(userId)] then
		return false, "They're not in your crew."
	end
	removeFrom(crew.id, userId)
	local kicked = Players:GetPlayerByUserId(userId)
	if kicked and memberCrew[kicked] == crew.id then
		setMembership(kicked, nil)
		services.HeistService:Toast(kicked, "You were removed from [" .. crew.tag .. "].")
		sendState(kicked)
	end
	sendCrew(crew.id)
	return true, "Removed."
end

--- Secured loot fills the crew chest (pushed to the store every FlushSeconds).
function CrewService:AddLoot(player: Player, amount: number)
	local id = memberCrew[player]
	if id and amount > 0 then
		pendingLoot[id] = (pendingLoot[id] or 0) + math.floor(amount)
	end
end

-- ── sync loop ───────────────────────────────────────────────────────────

local function boardStore(week: string): OrderedDataStore?
	if not ds then
		return nil
	end
	local ok, s = pcall(function()
		return DataStoreService:GetOrderedDataStore("CrewLoot_" .. week)
	end)
	return if ok then s else nil
end

local function flush()
	local week = TimeKeys.weekKey(os.time())
	local seen: { [string]: boolean } = {}
	for crewId, amount in pendingLoot do
		pendingLoot[crewId] = nil
		seen[crewId] = true
		local ok, crew = update(crewKey(crewId), function(c)
			if typeof(c) ~= "table" then
				return nil
			end
			Crews.addLoot(c, week, amount)
			return c
		end)
		if ok and typeof(crew) == "table" then
			crews[crewId] = crew
			local s = boardStore(week)
			if s then
				pcall(function()
					(s :: OrderedDataStore):SetAsync(crewId, math.floor(crew.chest.loot))
				end)
			end
		else
			pendingLoot[crewId] = (pendingLoot[crewId] or 0) + amount -- try again next time
		end
	end
	-- re-read crews nobody here added to (someone elsewhere may have joined, left or kicked)
	for _, crewId in memberCrew do
		if not seen[crewId] then
			seen[crewId] = true
			local crew = read(crewKey(crewId))
			if typeof(crew) == "table" then
				crews[crewId] = crew
			end
		end
	end
	for player, crewId in memberCrew do
		local crew = crews[crewId]
		if crew and not crew.members[tostring(player.UserId)] then
			setMembership(player, nil) -- kicked from another server
		else
			payGoals(player)
		end
	end
end

local function refreshBoard()
	local week = TimeKeys.weekKey(os.time())
	local rows = {}
	local s = boardStore(week)
	local ok, page = false, nil
	if s then
		ok, page = pcall(function()
			return (s :: OrderedDataStore):GetSortedAsync(false, CrewsConfig.BoardSize):GetCurrentPage()
		end)
	end
	if ok and page then
		for _, e in page do
			local cached = boardCache[e.key]
			if not cached or os.clock() - cached.at > 600 then
				local c = read(crewKey(e.key))
				local fresh = { crew = if typeof(c) == "table" then c else nil, at = os.clock() }
				boardCache[e.key] = fresh
				cached = fresh
			end
			local c = (cached :: any).crew
			if c then
				table.insert(rows, { name = c.name, tag = c.tag, loot = e.value, level = Crews.level(c.lootAllTime) })
			end
		end
	else
		-- offline: every crew in memory
		for key, c in memory do
			if string.sub(key, 1, 5) == "crew_" and c.chest.week == week then
				table.insert(
					rows,
					{ name = c.name, tag = c.tag, loot = c.chest.loot, level = Crews.level(c.lootAllTime) }
				)
			end
		end
		table.sort(rows, function(a, b)
			return a.loot > b.loot
		end)
	end
	boardRows = rows
end

-- ── client view ─────────────────────────────────────────────────────────

function CrewService:State(player: Player): any
	local p = profileOf(player)
	local crew = self:CrewOf(player)
	local week = TimeKeys.weekKey(os.time())
	local out: { [string]: any } = {
		inCrew = crew ~= nil,
		canCreate = p ~= nil and p.rank >= CrewsConfig.CreateRank,
		createRank = CrewsConfig.CreateRank,
		createCost = CrewsConfig.CreateCost,
		maxMembers = CrewsConfig.MaxMembers,
		board = boardRows,
	}
	local inv = invites[player]
	if inv and os.clock() < inv.expires then
		out.invite = { crewName = inv.crewName, tag = inv.tag, from = inv.from }
	end
	if crew then
		local members = {}
		for uid, m in crew.members do
			local id = tonumber(uid) or 0
			table.insert(members, {
				userId = id,
				name = m.name,
				online = Players:GetPlayerByUserId(id) ~= nil,
				boss = id == crew.owner,
			})
		end
		table.sort(members, function(a, b)
			if a.boss ~= b.boss then
				return a.boss
			end
			return a.name < b.name
		end)
		local goals = {}
		local chestLoot = if crew.chest.week == week then crew.chest.loot else 0
		chestLoot += pendingLoot[crew.id] or 0
		for i, g in CrewsConfig.ChestGoals do
			goals[i] = { loot = g.loot, cash = g.cash, xp = g.xp, reached = chestLoot >= g.loot }
		end
		out.crew = {
			name = crew.name,
			tag = crew.tag,
			level = Crews.level(crew.lootAllTime),
			isBoss = crew.owner == player.UserId,
			members = members,
			chestLoot = chestLoot,
			goals = goals,
		}
		-- people here you could invite
		local here = {}
		for _, other in Players:GetPlayers() do
			if other ~= player and not memberCrew[other] then
				table.insert(here, { userId = other.UserId, name = other.DisplayName })
			end
		end
		out.inviteable = here
	end
	return out
end

function CrewService:Init(s)
	services = s
end

function CrewService:Start()
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore("Crews_v1")
	end)
	if ok and store then
		-- probe once: Studio without API access fails here, so we use memory instead
		local probeOk = pcall(function()
			store:GetAsync("probe")
		end)
		ds = if probeOk then store else nil
	end
	if not ds then
		print("[CrewService] DataStores unavailable — crews are kept in memory for this session")
	end

	services.DataService:OnLoaded(function(player, p)
		onLoaded(player, p)
	end)
	Players.PlayerRemoving:Connect(function(player)
		memberCrew[player] = nil
		invites[player] = nil
	end)

	Net.on("RequestCrewState", { rate = { 3, 0.5 } }, function(player)
		sendState(player)
	end)
	Net.on("RequestCrewAction", { rate = { 4, 0.5 } }, function(player, action, a, b)
		if typeof(action) ~= "string" then
			return Net.reject(player, "RequestCrewAction", "bad action")
		end
		local done, message
		if action == "create" then
			done, message = CrewService:Create(player, a, b)
		elseif action == "invite" then
			done, message = CrewService:Invite(player, a)
		elseif action == "accept" then
			done, message = CrewService:Accept(player)
		elseif action == "decline" then
			invites[player] = nil
			done, message = true, "Invite declined."
		elseif action == "leave" then
			done, message = CrewService:Leave(player)
		elseif action == "kick" then
			done, message = CrewService:Kick(player, a)
		else
			return Net.reject(player, "RequestCrewAction", "unknown action")
		end
		services.HeistService:Toast(player, message, if done then GOOD else Color3.fromRGB(255, 170, 90))
		sendState(player)
	end)

	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(CrewsConfig.FlushSeconds)
			pcall(flush)
			ticks += 1
			if ticks % 2 == 1 then
				pcall(refreshBoard)
			end
		end
	end)
	task.delay(6, function()
		pcall(refreshBoard)
	end)
end

return CrewService
