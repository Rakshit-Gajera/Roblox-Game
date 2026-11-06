--!strict
--[[
	Lockpick / Jailbreak timing ring (prompt §4.6, §4.8).

	A pick spins around a ring. Tap when it lines up with the pin's sweet spot. Each pin
	starts spinning when the previous one is hit. Same code runs on client (UI) and server (check).

	Anti-cheat (DESIGN_NOTES D7):
	  * The server generates the challenge from a seed and remembers when it sent it.
	  * The client reports the time of each successful tap, measured from when the ring started.
	  * The server rebuilds every pin from the seed and checks each tap really is in the sweet spot,
	    that taps are not inhumanly fast, and that the client didn't claim more time than passed.
]]

local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)

export type Pin = {
	startAngle: number, -- degrees
	target: number, -- degrees, centre of the sweet spot
	speed: number, -- degrees per second
	dir: number, -- 1 or -1
}

export type Challenge = {
	kind: string,
	seed: number,
	pins: { Pin },
	tolerance: number, -- half-width of the sweet spot in degrees
	timeLimit: number,
	minPinTime: number, -- fastest believable time between two hits
}

export type Options = {
	pins: number,
	timeLimit: number,
	tolerance: number?,
	speedMin: number?,
	speedMax: number?,
}

local Lockpick = {}

-- Extra degrees the server accepts on top of the tolerance, to absorb float rounding.
Lockpick.SERVER_SLACK_DEGREES = 2
-- Extra seconds the server accepts for clock jitter between send and receive.
Lockpick.SERVER_SLACK_SECONDS = 0.35

--- Shortest distance between two angles, 0..180.
function Lockpick.angleDiff(a: number, b: number): number
	return math.abs((a - b + 180) % 360 - 180)
end

function Lockpick.generate(kind: string, seed: number, opts: Options): Challenge
	local rng = SeededRandom.new(seed)
	local pins = {}
	for i = 1, opts.pins do
		local target = rng:NextRange(0, 360)
		-- start well away from the target so the first moment is never a free hit
		local start = (target + rng:NextRange(100, 260)) % 360
		pins[i] = {
			startAngle = start,
			target = target,
			speed = rng:NextRange(opts.speedMin or 150, opts.speedMax or 210),
			dir = if rng:Chance(0.5) then 1 else -1,
		}
	end
	return {
		kind = kind,
		seed = seed,
		pins = pins,
		tolerance = opts.tolerance or 22,
		timeLimit = opts.timeLimit,
		minPinTime = 0.18,
	}
end

--- Angle of the pick for a pin, `t` seconds after that pin became active.
function Lockpick.angleAt(pin: Pin, t: number): number
	return (pin.startAngle + pin.dir * pin.speed * t) % 360
end

function Lockpick.isHit(challenge: Challenge, pinIndex: number, tLocal: number, extraTolerance: number?): boolean
	local pin = challenge.pins[pinIndex]
	if not pin then
		return false
	end
	local diff = Lockpick.angleDiff(Lockpick.angleAt(pin, tLocal), pin.target)
	return diff <= challenge.tolerance + (extraTolerance or 0)
end

--- Server-side check. `hitTimes[i]` = seconds from ring start to the tap that cleared pin i.
--- `serverElapsed` = seconds the server measured between sending the challenge and receiving this.
function Lockpick.validate(challenge: Challenge, hitTimes: { any }, serverElapsed: number): (boolean, string)
	if typeof(hitTimes) ~= "table" or #hitTimes ~= #challenge.pins then
		return false, "wrong number of hits"
	end
	local prev = 0
	for i, t in hitTimes do
		if typeof(t) ~= "number" or t ~= t then -- t ~= t catches NaN
			return false, "bad hit time"
		end
		local gap = t - prev
		if gap < challenge.minPinTime then
			return false, "too fast"
		end
		if not Lockpick.isHit(challenge, i, gap, Lockpick.SERVER_SLACK_DEGREES) then
			return false, "missed pin " .. i
		end
		prev = t
	end
	if prev > challenge.timeLimit + Lockpick.SERVER_SLACK_SECONDS then
		return false, "over time limit"
	end
	if prev > serverElapsed + Lockpick.SERVER_SLACK_SECONDS then
		return false, "claimed more time than passed"
	end
	return true, "ok"
end

return Lockpick
