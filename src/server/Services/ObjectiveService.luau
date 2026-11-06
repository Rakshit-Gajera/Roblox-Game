--!strict
--[[
	ObjectiveService — server side of all mini-games (prompt §4.6, §14.4).

	Flow:
	  1. Server: StartChallenge(player, kind, options, callback)
	       → picks a random seed, remembers the time, sends (id, kind, seed, options) to the client.
	  2. Client: plays the mini-game built from the same seed, then sends SubmitMinigame(id, hitTimes).
	  3. Server: rebuilds the challenge from the seed and validates (Minigames/Lockpick.validate).
	     A missing answer times out as a failure.

	In M1 only "Jailbreak" exists. M2 adds lockpick, hack and safe-crack objectives through
	the same path.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lockpick = require(Shared.Minigames.Lockpick)
local Net = require(script.Parent.Parent.Net)

local ObjectiveService = {} :: any

type Pending = {
	id: number,
	player: Player,
	kind: string,
	challenge: Lockpick.Challenge,
	sentAt: number,
	done: boolean,
	callback: (boolean, string) -> (),
}

local pending: { [number]: Pending } = {}
local nextId = 0
local seedRng = Random.new()

-- Which shared generator each kind uses (all timing-ring games for now).
local GENERATORS = {
	Jailbreak = Lockpick,
	Lockpick = Lockpick,
}

local function finish(p: Pending, ok: boolean, reason: string)
	if p.done then
		return
	end
	p.done = true
	pending[p.id] = nil
	task.spawn(p.callback, ok, reason)
end

--- Start a mini-game for a player. callback(success, reason) runs exactly once.
function ObjectiveService:StartChallenge(
	player: Player,
	kind: string,
	options: Lockpick.Options,
	callback: (boolean, string) -> ()
): number
	local gen = GENERATORS[kind]
	assert(gen, "Unknown mini-game kind " .. kind)
	nextId += 1
	local id = nextId
	local seed = seedRng:NextInteger(1, 2 ^ 30)
	local p: Pending = {
		id = id,
		player = player,
		kind = kind,
		challenge = gen.generate(kind, seed, options),
		sentAt = os.clock(),
		done = false,
		callback = callback,
	}
	pending[id] = p
	Net.fire(player, "StartMinigame", id, kind, seed, options)
	-- Time out if no valid answer arrives (time limit + network slack)
	task.delay(options.timeLimit + 2.5, function()
		finish(p, false, "timeout")
	end)
	return id
end

--- Cancel without calling back as success (e.g. the heist ended).
function ObjectiveService:CancelFor(player: Player)
	for _, p in pending do
		if p.player == player then
			finish(p, false, "cancelled")
		end
	end
end

function ObjectiveService:Init(_services) end

function ObjectiveService:Start()
	Net.on("SubmitMinigame", { rate = { 4, 1 } }, function(player, id, hitTimes)
		if typeof(id) ~= "number" then
			return Net.reject(player, "SubmitMinigame", "bad id")
		end
		local p = pending[id]
		if not p or p.done then
			return Net.reject(player, "SubmitMinigame", "no such challenge")
		end
		if p.player ~= player then
			return Net.reject(player, "SubmitMinigame", "not your challenge")
		end
		if typeof(hitTimes) ~= "table" or #hitTimes > 16 then
			finish(p, false, "bad payload")
			return Net.reject(player, "SubmitMinigame", "bad payload")
		end
		local elapsed = os.clock() - p.sentAt
		local ok, why = GENERATORS[p.kind].validate(p.challenge, hitTimes, elapsed)
		if not ok then
			Net.reject(player, "SubmitMinigame", "validation failed: " .. why)
		end
		finish(p, ok, why)
	end)

	Players.PlayerRemoving:Connect(function(player)
		self:CancelFor(player)
	end)
end

return ObjectiveService
