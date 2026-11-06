--!strict
--[[
	Chase — the Getaway Chase course and its replay (Config/Chase). Pure and deterministic:
	the client draws `generate(seed)` and plays it; the server replays the same course with the
	player's lane changes to get the real result.
]]

local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)

local Chase = {}

export type Event = { t: number, lane: number, kind: string } -- kind: Police | Barrier | Ramp | Cash
export type Course = { duration: number, lanes: number, events: { Event } }
export type Input = { t: number, lane: number }
export type Result = { crashes: number, bags: number, mult: number, hits: { number }, grabs: { number } }

--- Build the course for a seed. Every obstacle row leaves at least one free lane.
function Chase.generate(seed: number, cfg: any): Course
	local rng = SeededRandom.new(seed)
	local events: { Event } = {}
	local t = cfg.FirstEventAt
	while t < cfg.Duration - 0.8 do
		local roll = rng:NextNumber()
		if roll < cfg.CashChance then
			table.insert(events, { t = t, lane = rng:NextInteger(1, cfg.Lanes), kind = "Cash" })
		elseif roll < cfg.CashChance + cfg.RampChance then
			table.insert(events, { t = t, lane = rng:NextInteger(1, cfg.Lanes), kind = "Ramp" })
		else
			-- one or (later on) two blocked lanes, never all of them
			local blocked = if t > cfg.Duration * 0.4 and rng:Chance(0.45) then 2 else 1
			blocked = math.min(blocked, cfg.Lanes - 1)
			local lanes = {}
			for i = 1, cfg.Lanes do
				lanes[i] = i
			end
			for _, lane in rng:Sample(lanes, blocked) do
				table.insert(events, { t = t, lane = lane, kind = if rng:Chance(0.65) then "Police" else "Barrier" })
			end
		end
		t += rng:NextRange(cfg.GapMin, cfg.GapMax)
	end
	return { duration = cfg.Duration, lanes = cfg.Lanes, events = events }
end

--- Are these inputs possible? (sorted, in range, not inhumanly fast)
function Chase.validInputs(course: Course, inputs: any, cfg: any): (boolean, string)
	if typeof(inputs) ~= "table" then
		return false, "not a table"
	end
	if #inputs > cfg.MaxInputs then
		return false, "too many inputs"
	end
	local lastT = -1
	for _, input in inputs do
		if typeof(input) ~= "table" or typeof(input.t) ~= "number" or typeof(input.lane) ~= "number" then
			return false, "bad input"
		end
		if input.t ~= input.t or input.t < 0 or input.t > course.duration then
			return false, "time out of range"
		end
		if input.lane ~= math.floor(input.lane) or input.lane < 1 or input.lane > course.lanes then
			return false, "bad lane"
		end
		if input.t < lastT + cfg.MinLaneChangeGap then
			return false, "too fast"
		end
		lastT = input.t
	end
	return true, "ok"
end

local function laneAt(inputs: { Input }, t: number, start: number): number
	local lane = start
	for _, input in inputs do
		if input.t <= t then
			lane = input.lane
		else
			break
		end
	end
	return lane
end

--- Replay a run. `forgiveCrashes` = crashes that spill nothing (Driver specialty).
function Chase.simulate(course: Course, inputs: { Input }, cfg: any, forgiveCrashes: number?): Result
	local start = math.ceil(course.lanes / 2)
	local airUntil = -1
	local crashes, bags = 0, 0
	local hits, grabs = {}, {}
	for i, e in course.events do
		local lane = laneAt(inputs, e.t, start)
		if lane == e.lane then
			if e.kind == "Cash" then
				bags += 1
				table.insert(grabs, i)
			elseif e.kind == "Ramp" then
				if e.t >= airUntil then
					airUntil = e.t + cfg.JumpTime
				end
			elseif e.t >= airUntil then
				crashes += 1
				table.insert(hits, i)
			end
		end
	end
	local spilled = math.max(0, crashes - (forgiveCrashes or 0))
	local mult = 1 + bags * cfg.BagBonus - spilled * cfg.CrashSpill
	mult = math.clamp(mult, cfg.MinMult, cfg.MaxMult)
	return { crashes = crashes, bags = bags, mult = math.floor(mult * 100 + 0.5) / 100, hits = hits, grabs = grabs }
end

return Chase
