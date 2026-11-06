--!strict
--[[
	SafeCrack — turn the dial and stop on the clicks (prompt §4.6).
	The dial goes 0–99. Each step of the combination is a hidden number; when the dial is
	within `tolerance` of it, the safe "clicks" (sound + glow). Lock it in to move on.

	Answer sent to the server: { {value, t}, ... } — one entry per number, in order.
	The server checks each value against the seed's combination and that the timing is
	humanly possible and not longer than really passed (DESIGN_NOTES D7).
]]

local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)

export type Challenge = {
	kind: string,
	seed: number,
	combination: { number },
	tolerance: number,
	timeLimit: number,
	minStepTime: number,
}

export type Options = { numbers: number, timeLimit: number, tolerance: number? }

local SafeCrack = {}

SafeCrack.DIAL = 100
SafeCrack.TURN_SPEED = 32 -- dial numbers per second while holding a turn button
SafeCrack.SERVER_SLACK_SECONDS = 0.35

--- Shortest distance between two dial numbers (the dial wraps 99 → 0).
function SafeCrack.dialDiff(a: number, b: number): number
	local d = math.abs(a - b) % SafeCrack.DIAL
	return math.min(d, SafeCrack.DIAL - d)
end

function SafeCrack.generate(kind: string, seed: number, opts: Options): Challenge
	local rng = SeededRandom.new(seed)
	local combo = {}
	local last = 0 -- the dial starts at 0
	for i = 1, opts.numbers do
		-- each number at least 25 away from the previous one so you have to actually turn
		local n
		repeat
			n = rng:NextInteger(0, SafeCrack.DIAL - 1)
		until SafeCrack.dialDiff(n, last) >= 25
		combo[i] = n
		last = n
	end
	return {
		kind = kind,
		seed = seed,
		combination = combo,
		tolerance = opts.tolerance or 4,
		timeLimit = opts.timeLimit,
		minStepTime = 0.45,
	}
end

function SafeCrack.isClick(ch: Challenge, step: number, value: number): boolean
	local target = ch.combination[step]
	return target ~= nil and SafeCrack.dialDiff(value, target) <= ch.tolerance
end

function SafeCrack.validate(ch: Challenge, answer: any, serverElapsed: number): (boolean, string)
	if typeof(answer) ~= "table" or #answer ~= #ch.combination then
		return false, "wrong number of steps"
	end
	local prev = 0
	for i, entry in answer do
		if typeof(entry) ~= "table" then
			return false, "bad entry"
		end
		local value, t = entry[1], entry[2]
		if typeof(value) ~= "number" or typeof(t) ~= "number" or value ~= value or t ~= t then
			return false, "bad entry"
		end
		if not SafeCrack.isClick(ch, i, value) then
			return false, "wrong number " .. i
		end
		if t - prev < ch.minStepTime then
			return false, "too fast"
		end
		prev = t
	end
	if prev > ch.timeLimit + SafeCrack.SERVER_SLACK_SECONDS then
		return false, "over time limit"
	end
	if prev > serverElapsed + SafeCrack.SERVER_SLACK_SECONDS then
		return false, "claimed more time than passed"
	end
	return true, "ok"
end

return SafeCrack
