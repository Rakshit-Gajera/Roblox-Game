--!strict
--[[
	DataService — loads, autosaves and releases each player's save (prompt §14.5).

	HOW SAVING WORKS
	  * One DataStore key per player: "u_<UserId>" in the "PlayerData_v1" store.
	  * The record holds { data, lock, savedAt }. The lock says which server is using it
	    (Data/SessionLock). Only the lock owner may write, so two servers can never overwrite
	    each other (e.g. when a player quickly rejoins a different server).
	  * Join: take the lock (retry with backoff if another server still holds a fresh one).
	  * Every AUTOSAVE_SECONDS: write data + refresh the lock.
	  * Leave / server shutdown (BindToClose): write data + release the lock.
	  * Every DataStore call is retried with exponential backoff.
	  * Old saves are upgraded by Data/Migrations. A save from a NEWER game version is loaded
	    read-only, so we never overwrite data this server doesn't understand.

	STUDIO: if "Enable Studio Access to API Services" is off, DataStores fail; the game keeps
	working with an in-memory profile that is NOT saved (a warning is printed). See HUMAN_TODO.md.

	Other services read and change `DataService:Get(player)` directly, then call
	`DataService:Changed(player)` so the client's copy updates.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Template = require(Shared.Data.Template)
local Migrations = require(Shared.Data.Migrations)
local SessionLock = require(Shared.Data.SessionLock)
local Net = require(script.Parent.Parent.Net)

local DataService = {} :: any
local services: any

local STORE_NAME = "PlayerData_v1"
local LOCK_EXPIRE_SECONDS = 300 -- a lock not refreshed for this long belongs to a crashed server
local AUTOSAVE_SECONDS = 60
local LOAD_ATTEMPTS = 6

type Session = {
	player: Player,
	key: string,
	data: Template.Profile,
	readOnly: boolean, -- true: never write (newer save version, or saving unavailable)
	offline: boolean, -- DataStores unavailable (Studio without API access)
	loaded: boolean,
	released: boolean,
}

local sessions: { [Player]: Session } = {}
local inboxStore: DataStore? = nil
local inboxHandlers: { [string]: (Player, any) -> () } = {}
local INBOX_MAX = 200
local loadedCallbacks: { (Player, Template.Profile) -> () } = {}
local store: DataStore? = nil
local jobId = if game.JobId ~= "" then game.JobId else "studio-" .. tostring(math.random(1, 1e9))

local function keyFor(player: Player): string
	return "u_" .. player.UserId
end

-- Call `fn` up to `tries` times with exponential backoff. Returns ok, result/err.
local function withRetry(label: string, tries: number, fn: () -> ...any): (boolean, any)
	local lastErr: any = nil
	for attempt = 1, tries do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		warn(string.format("[DataService] %s failed (attempt %d/%d): %s", label, attempt, tries, tostring(result)))
		if attempt < tries then
			task.wait(math.min(2 ^ attempt, 16))
		end
	end
	return false, lastErr
end

local function isNoAccessError(err: any): boolean
	local s = string.lower(tostring(err))
	return string.find(s, "studio access", 1, true) ~= nil
		or string.find(s, "api services", 1, true) ~= nil
		or string.find(s, "403", 1, true) ~= nil
		or string.find(s, "cannot write to datastore from studio", 1, true) ~= nil
end

--- The live profile for a player (nil until loaded). Mutate it, then call :Changed(player).
function DataService:Get(player: Player): Template.Profile?
	local s = sessions[player]
	return if s and s.loaded then s.data else nil
end

function DataService:IsLoaded(player: Player): boolean
	local s = sessions[player]
	return s ~= nil and s.loaded
end

--- Run `callback(player, profile)` once a player's data is ready (now, if already loaded).
function DataService:OnLoaded(callback: (Player, Template.Profile) -> ())
	table.insert(loadedCallbacks, callback)
	for player, s in sessions do
		if s.loaded then
			task.spawn(callback, player, s.data)
		end
	end
end

--- Tell the client its data changed (cash, XP, upgrades...).
function DataService:Changed(player: Player)
	local s = sessions[player]
	if not s or not s.loaded then
		return
	end
	local d = s.data
	Net.fire(player, "ProfileSync", {
		cash = d.cash,
		xp = d.xp,
		rank = d.rank,
		infamy = d.infamy,
		upgrades = d.upgrades,
		gadgets = d.gadgets,
		loadout = d.loadout,
		specialty = d.specialty,
		daily = d.daily,
		hideout = d.hideout,
		crew = d.crew,
		trophies = d.trophies,
		bonusCharges = d.bonusCharges,
		catalog = d.catalog,
		sets = d.sets,
		achievements = d.achievements,
		titles = d.titles,
		title = d.title,
		cosmetics = d.cosmetics,
		equipped = d.equipped,
		pets = d.pets,
		trade = { log = d.trade.log },
		weekly = d.weekly,
		likes = d.likes,
		pity = d.pity,
		hotTarget = services.DailyService:HotTarget(),
		serverTime = os.time(), -- the client uses this to count down timers
		mastery = d.mastery,
		rest = { bonus = d.rest.bonus, heistsLeft = d.rest.heistsLeft },
		stats = d.stats,
		saving = not s.readOnly,
	})
end

local function load(player: Player): Session
	local session: Session = {
		player = player,
		key = keyFor(player),
		data = Template.new(os.time()),
		readOnly = false,
		offline = false,
		loaded = false,
		released = false,
	}
	sessions[player] = session

	local ds = store
	if not ds then
		session.offline = true
		session.readOnly = true
		session.loaded = true
		return session
	end

	for attempt = 1, LOAD_ATTEMPTS do
		local outcome: string = "error"
		local record: any = nil
		local ok, err = pcall(function()
			ds:UpdateAsync(session.key, function(old)
				local now = os.time()
				local updated, why = SessionLock.tryAcquire(old, jobId, now, LOCK_EXPIRE_SECONDS)
				outcome = why
				if not updated then
					return nil -- someone else has a fresh lock: don't write, retry later
				end
				record = updated
				return updated
			end)
		end)
		if not ok then
			if isNoAccessError(err) then
				warn(
					"[DataService] DataStores unavailable (enable Studio Access to API Services). Progress will NOT save this session."
				)
				session.offline = true
				session.readOnly = true
				session.loaded = true
				return session
			end
			warn("[DataService] load error:", err)
		elseif outcome ~= "locked" and record then
			local data, status = Migrations.migrate(record.data, os.time())
			session.data = data
			session.readOnly = status == "future"
			session.loaded = true
			if status == "future" then
				warn("[DataService] save for", player.Name, "is from a newer version; loaded read-only")
			end
			if outcome == "expired" then
				warn("[DataService] took over an expired session lock for", player.Name)
			end
			return session
		end
		if not player.Parent then
			break
		end
		task.wait(math.min(2 ^ attempt, 16))
	end

	-- Couldn't get the lock (another server still has it) or kept erroring.
	-- Play on, but never write: that protects the real save.
	warn("[DataService] could not load", player.Name, "safely; playing without saving this session")
	session.readOnly = true
	session.loaded = true
	return session
end

--- Write the profile. release = true frees the lock (player leaving / server closing).
function DataService:Save(player: Player, release: boolean?): boolean
	local s = sessions[player]
	local ds = store
	if not s or not s.loaded or s.readOnly or s.offline or s.released or not ds then
		return false
	end
	local lost = false
	local ok = withRetry("save " .. s.key, 3, function()
		ds:UpdateAsync(s.key, function(old)
			local written = SessionLock.write(old, jobId, os.time(), s.data, release == true)
			if not written then
				lost = true
				return nil
			end
			return written
		end)
	end)
	if lost then
		-- another server took the lock: this player is playing somewhere else now
		s.readOnly = true
		warn("[DataService] lost the session lock for", player.Name)
		if player.Parent and not release then
			player:Kick("You joined Loot Legends from another server. Your progress is safe there!")
		end
		return false
	end
	if ok and release then
		s.released = true
	end
	return ok
end

-- ── inbox (prompt §14.5) ────────────────────────────────────────────────
-- Cross-player effects (likes now; crew chests and raids later) are never written into
-- someone else's locked profile. They go into the receiver's inbox key, and the receiver's
-- own session applies them (on join and every minute).

function DataService:OnInbox(kind: string, handler: (Player, any) -> ())
	inboxHandlers[kind] = handler
end

local function deliver(player: Player, msg: any)
	if typeof(msg) ~= "table" then
		return
	end
	local handler = inboxHandlers[msg.kind]
	if handler then
		local ok, err = pcall(function()
			handler(player, msg)
		end)
		if not ok then
			warn("[DataService] inbox handler failed:", err)
		end
	end
end

--- Send a message to a player's inbox (they may be offline or on another server).
function DataService:SendInbox(userId: number, msg: { [string]: any })
	local ds = inboxStore
	if not ds then
		-- no DataStores (Studio): deliver directly if they're in this server
		local target = game:GetService("Players"):GetPlayerByUserId(userId)
		if target and self:IsLoaded(target) then
			deliver(target, msg)
		end
		return
	end
	task.spawn(function()
		withRetry("inbox send", 3, function()
			ds:UpdateAsync("u_" .. userId, function(old)
				local list = if typeof(old) == "table" then old else {}
				if #list >= INBOX_MAX then
					table.remove(list, 1)
				end
				table.insert(list, msg)
				return list
			end)
		end)
	end)
end

local function drainInbox(player: Player)
	local ds = inboxStore
	local s = sessions[player]
	if not ds or not s or not s.loaded or s.readOnly then
		return
	end
	local taken: { any } = {}
	local ok = withRetry("inbox drain", 2, function()
		ds:UpdateAsync("u_" .. player.UserId, function(old)
			if typeof(old) ~= "table" or #old == 0 then
				return nil -- nothing to do, don't write
			end
			taken = old
			return {}
		end)
	end)
	if ok then
		for _, msg in taken do
			deliver(player, msg)
		end
	end
end

local function onPlayerAdded(player: Player)
	if sessions[player] then
		return
	end
	local session = load(player)
	if not player.Parent then
		-- left while loading: release straight away
		DataService:Save(player, true)
		sessions[player] = nil
		return
	end
	local now = os.time()
	local d = session.data
	d.sessions += 1
	d.lastJoin = now
	services.ProgressionService:OnJoin(player, d, now)
	DataService:Changed(player)
	if session.offline or session.readOnly then
		task.delay(5, function()
			if player.Parent then
				services.HeistService:Toast(
					player,
					"Saving is off this session (Studio without API access).",
					Color3.fromRGB(255, 180, 80)
				)
			end
		end)
	end
	for _, cb in loadedCallbacks do
		task.spawn(cb, player, d)
	end
	task.delay(3, drainInbox, player)
end

local function onPlayerRemoving(player: Player)
	local s = sessions[player]
	if not s then
		return
	end
	if s.loaded then
		s.data.rest.lastSeen = os.time()
		DataService:Save(player, true)
	end
	sessions[player] = nil
end

function DataService:Init(s)
	services = s
end

function DataService:Start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
		pcall(function()
			inboxStore = DataStoreService:GetDataStore("Inbox_v1")
		end)
	else
		warn("[DataService] could not open DataStore:", result)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end

	-- autosave
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in sessions do
				task.spawn(function()
					DataService:Save(player, false)
					drainInbox(player)
				end)
			end
		end
	end)

	-- shutdown: save everyone, release locks, wait (Roblox gives ~30 s)
	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for player, s in sessions do
			pending += 1
			task.spawn(function()
				s.data.rest.lastSeen = os.time()
				DataService:Save(player, true)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.25)
		end
	end)
end

return DataService
