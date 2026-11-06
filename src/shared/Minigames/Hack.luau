--!strict
--[[
	Hack — connect matching wires (prompt §4.6).
	Left column: wires 1..N in order. Right column: the same wires shuffled by the seed.
	Tap a left wire, then the right wire with the same colour and symbol.

	Answer sent to the server: { {left, right, t}, ... } — one entry per connected pair,
	`t` = seconds since the mini-game started.
	The server checks every pair against the seed's shuffle, that taps aren't inhumanly fast,
	and that the client didn't claim more time than really passed (DESIGN_NOTES D7).
]]

local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)

export type Challenge = {
	kind: string,
	seed: number,
	pairs: number,
	rightOrder: { number }, -- rightOrder[slot] = which left wire sits in that right-hand slot
	timeLimit: number,
	minPairTime: number,
}

export type Options = { pairs: number, timeLimit: number }

local Hack = {}

Hack.COLORS = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(255, 215, 60),
	Color3.fromRGB(110, 230, 120),
	Color3.fromRGB(200, 110, 255),
	Color3.fromRGB(255, 150, 60),
}
Hack.SYMBOLS = { "●", "▲", "■", "◆", "★", "✚" }
Hack.SERVER_SLACK_SECONDS = 0.35

function Hack.generate(kind: string, seed: number, opts: Options): Challenge
	local n = math.clamp(opts.pairs, 2, #Hack.COLORS)
	local rng = SeededRandom.new(seed)
	local order = {}
	for i = 1, n do
		order[i] = i
	end
	-- make sure it isn't already solved (identity), so there's always something to do
	local shuffled = rng:Shuffle(order)
	local same = true
	for i = 1, n do
		if shuffled[i] ~= i then
			same = false
		end
	end
	if same then
		shuffled[1], shuffled[2] = shuffled[2], shuffled[1]
	end
	return {
		kind = kind,
		seed = seed,
		pairs = n,
		rightOrder = shuffled,
		timeLimit = opts.timeLimit,
		minPairTime = 0.3,
	}
end

--- Is right-hand slot `slot` the match for left wire `left`?
function Hack.matches(ch: Challenge, left: number, slot: number): boolean
	return ch.rightOrder[slot] == left
end

function Hack.validate(ch: Challenge, answer: any, serverElapsed: number): (boolean, string)
	if typeof(answer) ~= "table" or #answer ~= ch.pairs then
		return false, "wrong number of pairs"
	end
	local usedLeft, usedRight = {}, {}
	local prev = 0
	for _, entry in answer do
		if typeof(entry) ~= "table" then
			return false, "bad entry"
		end
		local left, slot, t = entry[1], entry[2], entry[3]
		if typeof(left) ~= "number" or typeof(slot) ~= "number" or typeof(t) ~= "number" or t ~= t then
			return false, "bad entry"
		end
		if usedLeft[left] or usedRight[slot] then
			return false, "duplicate wire"
		end
		if not Hack.matches(ch, left, slot) then
			return false, "wrong wire"
		end
		if t - prev < ch.minPairTime then
			return false, "too fast"
		end
		usedLeft[left], usedRight[slot] = true, true
		prev = t
	end
	if prev > ch.timeLimit + Hack.SERVER_SLACK_SECONDS then
		return false, "over time limit"
	end
	if prev > serverElapsed + Hack.SERVER_SLACK_SECONDS then
		return false, "claimed more time than passed"
	end
	return true, "ok"
end

return Hack
