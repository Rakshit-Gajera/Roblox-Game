--!strict
--[[
	GetawayService — the Getaway Chase (Config/Chase, Logic/Chase), M9.

	When a heist ends with at least one escape, every player who escaped drives the chase on
	their own screen at the same time (seeded course). They send their lane changes; the server
	replays them to get crashes, bags and a payout multiplier. No answer (left, timed out) = ×1.
	Then HeistService ends the heist as usual, and the multiplier shows on the recap as "Getaway".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Chase = require(Shared.Logic.Chase)
local ChaseConfig = require(Shared.Config.Chase)
local Net = require(script.Parent.Parent.Net)

local GetawayService = {} :: any

type Active = {
	heist: any,
	course: Chase.Course,
	sentAt: number,
	waiting: { [Player]: boolean },
	results: { [Player]: Chase.Result },
	done: () -> (),
	finished: boolean,
}

local active: { [number]: Active } = {}
local seedRng = Random.new()

local function finish(a: Active)
	if a.finished then
		return
	end
	a.finished = true
	active[a.heist.id] = nil
	a.heist.chaseResults = a.results
	task.spawn(a.done)
end

--- Should this heist get a chase? (not the very first heist: keep the FTUE short)
function GetawayService:ShouldChase(heist: any): boolean
	return ChaseConfig.Enabled and not heist.ftue and not heist.raid
end

--- Start the chase for the escaped players; `done` runs once when everyone answered or time ran out.
function GetawayService:Begin(heist: any, players: { Player }, done: () -> ())
	local seed = seedRng:NextInteger(1, 2 ^ 30)
	local a: Active = {
		heist = heist,
		course = Chase.generate(seed, ChaseConfig),
		sentAt = os.clock(),
		waiting = {},
		results = {},
		done = done,
		finished = false,
	}
	active[heist.id] = a
	heist.chasing = true
	for _, player in players do
		a.waiting[player] = true
		Net.fire(player, "StartChase", heist.id, seed)
	end
	if next(a.waiting) == nil then
		finish(a)
		return
	end
	task.delay(ChaseConfig.Duration + 6, function()
		finish(a)
	end)
end

function GetawayService:Init(_s) end

function GetawayService:Start()
	Net.on("SubmitChase", { rate = { 3, 0.5 } }, function(player, heistId, inputs)
		local a = if typeof(heistId) == "number" then active[heistId] else nil
		if not a or not a.waiting[player] then
			return Net.reject(player, "SubmitChase", "no chase")
		end
		a.waiting[player] = nil
		local elapsed = os.clock() - a.sentAt
		local ok, why = Chase.validInputs(a.course, inputs, ChaseConfig)
		if not ok then
			Net.reject(player, "SubmitChase", why)
		elseif elapsed < ChaseConfig.Duration - 1.5 then
			Net.reject(player, "SubmitChase", "finished too early")
		else
			local run = a.heist.runs[player]
			local forgive = if run then run.perks.chaseForgive else 0
			a.results[player] = Chase.simulate(a.course, inputs, ChaseConfig, forgive)
		end
		if next(a.waiting) == nil then
			finish(a)
		end
	end)
end

return GetawayService
