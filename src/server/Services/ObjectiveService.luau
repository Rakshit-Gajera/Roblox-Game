--!strict
--[[
	ObjectiveService — server side of all mini-games and the objectives that use them
	(prompt §4.6, §14.4).

	MINI-GAME FLOW
	  1. Server: StartChallenge(player, kind, options, callback)
	       → picks a random seed, remembers the time, sends (id, kind, seed, options) to the client.
	  2. Client: plays the mini-game built from the same seed, then sends SubmitMinigame(id, answer)
	     (or `false` to give up).
	  3. Server: rebuilds the challenge from the seed and validates the answer with the shared
	     module (Minigames/Lockpick, Hack, SafeCrack). No answer → it times out as a failure.

	OBJECTIVES (built by LayoutBuilder from layout data)
	  DisplayCase / LockedDoor → Lockpick,  Safe / Vault → SafeCrack,  Terminal → Hack.
	  While you play, you stand still (and guards can still catch you!). Success opens it:
	  loot behind it appears, doors vanish, the terminal switches the cameras off.
	  Failing makes a noise at the spot — guards come to look — and you can try again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lockpick = require(Shared.Minigames.Lockpick)
local Hack = require(Shared.Minigames.Hack)
local SafeCrack = require(Shared.Minigames.SafeCrack)
local HeistConfig = require(Shared.Config.Heist)
local Progression = require(Shared.Logic.Progression)
local Net = require(script.Parent.Parent.Net)

local ObjectiveService = {} :: any
local services: any

type Pending = {
	id: number,
	player: Player,
	kind: string,
	challenge: any,
	sentAt: number,
	done: boolean,
	callback: (boolean, string) -> (),
}

local pending: { [number]: Pending } = {}
local nextId = 0
local seedRng = Random.new()

-- Each kind's shared module: generate(kind, seed, options) and validate(challenge, answer, elapsed)
local GENERATORS: { [string]: any } = {
	Jailbreak = Lockpick,
	Lockpick = Lockpick,
	Hack = Hack,
	SafeCrack = SafeCrack,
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
	options: any,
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

--- Cancel without success (caught, heist ended, left the game).
function ObjectiveService:CancelFor(player: Player)
	for _, p in pending do
		if p.player == player then
			finish(p, false, "cancelled")
		end
	end
end

-- ── objectives in the world ─────────────────────────────────────────────

function ObjectiveService:WireHeist(heist: any)
	for _, obj in heist.built.objectives do
		obj.prompt.Triggered:Connect(function(player)
			self:TryObjective(heist, player, obj)
		end)
	end
end

function ObjectiveService:TryObjective(heist: any, player: Player, obj: any)
	if obj.done or heist.ended then
		return
	end
	local run = services.HeistService:GetActiveRun(heist, player)
	if not run then
		return
	end
	if obj.busyBy and obj.busyBy ~= player then
		return services.HeistService:Toast(player, "Someone's already working on that!")
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") or (hrp.Position - obj.part.Position).Magnitude > 14 then
		return Net.reject(player, "Objective", "too far")
	end
	local cfg = (HeistConfig.Objectives :: any)[obj.kind]
	if not cfg then
		return
	end
	if obj.kind == "TimedVault" then
		return self:StartDrill(heist, player, obj)
	end

	obj.busyBy = player
	obj.prompt.Enabled = false
	run.busy = true
	services.HeistService:ApplySpeed(run)
	-- the Steady Hands upgrade makes mini-games easier (more time, bigger sweet spots)
	local options =
		Progression.assistOptions(cfg.minigame, cfg.options, Progression.minigameAssist(cfg.minigame, run.perks))
	self:StartChallenge(player, cfg.minigame, options, function(ok: boolean, reason: string)
		obj.busyBy = nil
		run.busy = false
		if heist.ended then
			return
		end
		services.HeistService:ApplySpeed(run)
		if ok then
			run.objectivesDone += 1
			self:Complete(heist, obj, player)
		else
			obj.prompt.Enabled = true
			if reason ~= "cancelled" then
				local pos = obj.part.Position
				local radius = HeistConfig.Objectives.FailNoiseRadius
				services.GuardService:OnNoise(heist, pos, radius)
				services.HeistService:Event(heist, "Noise", { pos = pos, radius = radius })
				services.HeistService:Event(heist, "ObjectiveFailed", { player = player.UserId, kind = obj.kind })
			end
		end
	end)
end

--- The Bank vault: no mini-game. Needs the keycard (pickpocketed from a guard), then the drill
--- runs on its own for DrillSeconds — loud enough that guards come to look every few seconds.
function ObjectiveService:StartDrill(heist: any, player: Player, obj: any)
	if obj.drilling then
		return
	end
	if not heist.keycard then
		return services.HeistService:Toast(
			player,
			"Locked tight. A guard carries the keycard — sneak up BEHIND him to pickpocket it!",
			Color3.fromRGB(255, 200, 90)
		)
	end
	obj.drilling = true
	obj.prompt.Enabled = false
	local total = HeistConfig.Objectives.DrillSeconds
	local radius = HeistConfig.Objectives.DrillNoiseRadius
	local gui = obj.part:FindFirstChild("Drill") :: BillboardGui?
	local label = gui and gui:FindFirstChild("Label") :: TextLabel?
	if gui then
		gui.Enabled = true
	end
	services.HeistService:Event(heist, "DrillStarted", { seconds = total, player = player.UserId })
	task.spawn(function()
		for left = total, 1, -1 do
			if heist.ended or obj.done then
				return
			end
			if label then
				label.Text = string.format("DRILLING... %d", left)
			end
			if (total - left) % 3 == 0 then
				local pos = obj.part.Position
				services.GuardService:OnNoise(heist, pos, radius)
				services.HeistService:Event(heist, "Noise", { pos = pos, radius = radius })
			end
			task.wait(1)
		end
		if heist.ended then
			return
		end
		local run = heist.runs[player]
		if run then
			run.objectivesDone += 1
		end
		self:Complete(heist, obj, if player.Parent then player else nil)
	end)
end

function ObjectiveService:Complete(heist: any, obj: any, player: Player?)
	if obj.done then
		return
	end
	obj.done = true
	obj.prompt.Enabled = false
	local pos = obj.part.Position
	for _, p in obj.extra do
		p:Destroy()
	end
	if obj.kind == "Terminal" then
		local hacker = player and heist.runs[player]
		local seconds = HeistConfig.Objectives.CamerasOffSeconds + (if hacker then hacker.perks.camerasOffBonus else 0)
		heist.camerasOffUntil = math.max(heist.camerasOffUntil or 0, os.clock() + seconds)
		services.HeistService:Event(
			heist,
			"CamerasOff",
			{ seconds = seconds, lasers = heist.lasers ~= nil and #heist.lasers > 0 }
		)
	end
	services.LootService:Unlock(heist, obj.id)
	services.HeistService:Event(
		heist,
		"ObjectiveDone",
		{ kind = obj.kind, pos = pos, player = player and player.UserId }
	)
end

-- ── remote ──────────────────────────────────────────────────────────────

function ObjectiveService:Init(s)
	services = s
end

function ObjectiveService:Start()
	Net.on("SubmitMinigame", { rate = { 4, 1 } }, function(player, id, answer)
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
		if answer == false then
			finish(p, false, "gave up")
			return
		end
		if typeof(answer) ~= "table" or #answer > 16 then
			finish(p, false, "bad payload")
			return Net.reject(player, "SubmitMinigame", "bad payload")
		end
		local elapsed = os.clock() - p.sentAt
		local ok, why = GENERATORS[p.kind].validate(p.challenge, answer, elapsed)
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
