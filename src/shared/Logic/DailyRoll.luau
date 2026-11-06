--!strict
--[[
	DailyRoll — things that are "the same for everyone today": the daily modifier and Hot Target.
	Picked from the UTC day number with SeededRandom, so every server agrees without talking.

	Daily modifier: the enabled modifiers (weight > 0) are shuffled into a "cycle" of N days,
	so each one shows up once per cycle and never two days in a row (the first day of a cycle
	is swapped if it matches the last day of the previous cycle).
	LiveOps.ModifierOverrides can force a modifier on a date.
]]

local Modifiers = require(script.Parent.Parent.Config.Modifiers)
local LiveOps = require(script.Parent.Parent.Config.LiveOps)
local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)
local TimeKeys = require(script.Parent.Parent.Util.TimeKeys)

local DailyRoll = {}

local function enabledIds(): { string }
	local ids = {}
	for _, m in Modifiers.List do
		if m.weight > 0 then
			table.insert(ids, m.id)
		end
	end
	return ids
end

-- The raw shuffled order for cycle c (no boundary fix).
local function rawCycle(c: number, ids: { string }): { string }
	return SeededRandom.new(SeededRandom.hash("modifier-cycle", c)):Shuffle(ids)
end

local function cycleOrder(c: number, ids: { string }): { string }
	local order = rawCycle(c, ids)
	if #order >= 3 then
		-- the previous cycle's last entry is never touched by its own boundary swap (n ≥ 3)
		local prev = rawCycle(c - 1, ids)
		if order[1] == prev[#prev] then
			order[1], order[2] = order[2], order[1]
		end
	end
	return order
end

--- The modifier id for a UTC day number.
function DailyRoll.modifierForDay(dayNumber: number, overrides: { [string]: string }?): string
	local key = TimeKeys.dayKey(dayNumber * TimeKeys.DAY)
	local forced = (overrides or LiveOps.ModifierOverrides :: any)[key]
	if forced and Modifiers.ById[forced] then
		return forced
	end
	local ids = enabledIds()
	local n = #ids
	local c = math.floor(dayNumber / n)
	local order = cycleOrder(c, ids)
	return order[dayNumber - c * n + 1]
end

--- Hot Target of the Day: one of the given (enabled) target ids, rotating by day.
function DailyRoll.hotTargetForDay(dayNumber: number, targetIds: { string }): string?
	if #targetIds == 0 then
		return nil
	end
	local rng = SeededRandom.new(SeededRandom.hash("hot-target", dayNumber))
	return rng:Pick(targetIds)
end

return DailyRoll
