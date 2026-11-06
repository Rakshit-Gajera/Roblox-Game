--!strict
--[[
	LiveClock — fixed-UTC-clock events and timed boosts (prompt §14.6, M8). Pure: pass `now`.

	A clock event repeats every `everySeconds`, starting `offsetSeconds` after each multiple of
	`everySeconds` since 1970 (UTC), and lasts `durationSeconds`. Every server computes the same
	answer from os.time(), so the Hub countdowns agree everywhere without any messaging.
]]

local TimeKeys = require(script.Parent.Parent.Util.TimeKeys)

local LiveClock = {}

export type ClockDef = { everySeconds: number, offsetSeconds: number?, durationSeconds: number }
export type Phase = {
	active: boolean,
	cycle: number, -- increases by one each time the event starts (use it as an id)
	endsIn: number, -- seconds left while active (0 otherwise)
	startsIn: number, -- seconds until the next start (0 while active)
}

function LiveClock.phase(def: ClockDef, now: number): Phase
	local shifted = now - (def.offsetSeconds or 0)
	local cycle = math.floor(shifted / def.everySeconds)
	local into = shifted - cycle * def.everySeconds
	if into < def.durationSeconds then
		return { active = true, cycle = cycle, endsIn = def.durationSeconds - into, startsIn = 0 }
	end
	return { active = false, cycle = cycle, endsIn = 0, startsIn = def.everySeconds - into }
end

export type TimedEvent = {
	id: string,
	name: string,
	starts: string,
	ends: string,
	xpMultiplier: number?,
	cashMultiplier: number?,
}
export type Boosts = { xp: number, cash: number, names: { string } }

--- Every boost active at `now`: scheduled events (LiveOps.Events) plus the weekend one.
--- Multipliers stack by multiplying.
function LiveClock.boosts(events: { TimedEvent }, weekend: any?, now: number): Boosts
	local out: Boosts = { xp = 1, cash = 1, names = {} }
	for _, e in events do
		local s, f = TimeKeys.parseUtc(e.starts), TimeKeys.parseUtc(e.ends)
		if s and f and now >= s and now <= f then
			out.xp *= e.xpMultiplier or 1
			out.cash *= e.cashMultiplier or 1
			table.insert(out.names, e.name)
		end
	end
	if weekend and weekend.enabled and TimeKeys.weekday(now) >= 6 then
		out.xp *= weekend.xpMultiplier or 1
		out.cash *= weekend.cashMultiplier or 1
		table.insert(out.names, weekend.name)
	end
	return out
end

--- Cash for one armored-truck bag at this rank.
function LiveClock.truckBagCash(def: any, rank: number): number
	return math.floor((def.bagCash or 60) + (def.bagCashPerRank or 0) * math.max(rank, 1))
end

--- How many bags this player may still grab in this truck cycle. `grabs` = { cycle, count }.
function LiveClock.truckGrabsLeft(def: any, grabs: { cycle: number, count: number }, cycle: number): number
	if grabs.cycle ~= cycle then
		return def.perPlayer
	end
	return math.max(0, def.perPlayer - grabs.count)
end

--- Merge DataStore overrides into the config (shallow per section). Unknown sections are ignored
--- and wrong types are skipped, so a typo in the override can't break the game.
function LiveClock.mergeOverrides(config: { [string]: any }, overrides: any): ({ [string]: any }, { string })
	local merged = table.clone(config)
	local applied = {}
	if typeof(overrides) ~= "table" then
		return merged, applied
	end
	for key, value in overrides do
		local current = config[key]
		if current ~= nil and typeof(value) == typeof(current) then
			if typeof(value) == "table" and next(value) ~= nil and value[1] == nil and current[1] == nil then
				-- a keyed section (LiveEvents, WeeklyBigScores...): merge entries over the defaults
				local section = table.clone(current)
				for k, v in value do
					section[k] = v
				end
				merged[key] = section
			else
				merged[key] = value
			end
			table.insert(applied, key)
		end
	end
	table.sort(applied)
	return merged, applied
end

return LiveClock
