--!strict
--[[
	Daily — calendar, streak + shields, first win, Mystery Safe, comeback gift and contracts
	(prompt §9). Pure: every function takes `now` (server os.time) so tests can simulate dates.
	Resets at 00:00 UTC (TimeKeys.dayNumber); streak shields refill each ISO week.
]]

local DailyConfig = require(script.Parent.Parent.Config.Daily)
local TimeKeys = require(script.Parent.Parent.Util.TimeKeys)
local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)
type SeededRandom = SeededRandom.SeededRandom

local Daily = {}

export type Contract = {
	id: string,
	text: string,
	stat: string,
	target: number,
	progress: number,
	done: boolean,
	cash: number,
	xp: number,
}

export type State = {
	lastDay: number,
	streak: number,
	bestStreak: number,
	shields: number,
	shieldWeek: string,
	calendarIndex: number, -- 0..6: the next calendar reward
	claimedDay: number,
	firstWinDay: number,
	safeDay: number,
	safeKeys: number,
	contractsDay: number,
	contracts: { Contract },
	rerollDay: number,
	comeback: boolean,
}

function Daily.new(): State
	return {
		lastDay = -1,
		streak = 0,
		bestStreak = 0,
		shields = DailyConfig.StreakShieldsPerWeek,
		shieldWeek = "",
		calendarIndex = 0,
		claimedDay = -1,
		firstWinDay = -1,
		safeDay = -1,
		safeKeys = 0,
		contractsDay = -1,
		contracts = {},
		rerollDay = -1,
		comeback = false,
	}
end

export type RefreshEvents = { newDay: boolean, streakSaved: boolean?, streakLost: boolean?, comeback: boolean? }

--- Call on join and whenever a UTC day may have passed. Updates streak, shields, comeback.
function Daily.refresh(d: State, now: number): RefreshEvents
	local today = TimeKeys.dayNumber(now)
	local week = TimeKeys.weekKey(now)
	if d.shieldWeek ~= week then
		d.shieldWeek = week
		d.shields = DailyConfig.StreakShieldsPerWeek
	end
	if d.lastDay == today then
		return { newDay = false }
	end
	local ev: RefreshEvents = { newDay = true }
	if d.lastDay < 0 then
		d.streak = 1
	else
		local gap = today - d.lastDay
		if gap == 1 then
			d.streak += 1
		elseif gap == 2 and d.shields > 0 then
			-- missed exactly one day: a shield keeps the streak alive
			d.shields -= 1
			d.streak += 1
			ev.streakSaved = true
		else
			ev.streakLost = d.streak > 1
			d.streak = 1
		end
		if gap >= DailyConfig.ComebackDays then
			d.comeback = true
			ev.comeback = true
		end
	end
	d.bestStreak = math.max(d.bestStreak, d.streak)
	d.lastDay = today
	return ev
end

-- ── calendar ────────────────────────────────────────────────────────────

function Daily.canClaim(d: State, now: number): boolean
	return d.claimedDay ~= TimeKeys.dayNumber(now)
end

--- Claim today's calendar reward. Returns the reward and which day of the 7 it was (1–7).
function Daily.claim(d: State, now: number): (DailyConfig.Reward?, number)
	if not Daily.canClaim(d, now) then
		return nil, 0
	end
	local index = d.calendarIndex % #DailyConfig.Calendar
	d.calendarIndex = (index + 1) % #DailyConfig.Calendar
	d.claimedDay = TimeKeys.dayNumber(now)
	return DailyConfig.Calendar[index + 1], index + 1
end

--- The reward you'll get on your next claim (shown as "tomorrow" after claiming).
function Daily.nextReward(d: State): (DailyConfig.Reward, number)
	local index = d.calendarIndex % #DailyConfig.Calendar
	return DailyConfig.Calendar[index + 1], index + 1
end

-- ── first win of the day ────────────────────────────────────────────────

--- Is the first-win bonus still available today? If `consume`, use it up.
function Daily.firstWin(d: State, now: number, consume: boolean): boolean
	local today = TimeKeys.dayNumber(now)
	if d.firstWinDay == today then
		return false
	end
	if consume then
		d.firstWinDay = today
	end
	return true
end

-- ── Mystery Safe ────────────────────────────────────────────────────────

function Daily.safeOpensLeft(d: State, now: number): number
	return (if d.safeDay ~= TimeKeys.dayNumber(now) then 1 else 0) + d.safeKeys
end

--- Open the safe (the free daily one first, then keys). Returns the prize entry or nil.
function Daily.openSafe(d: State, now: number, rng: SeededRandom): any?
	local today = TimeKeys.dayNumber(now)
	if d.safeDay ~= today then
		d.safeDay = today
	elseif d.safeKeys > 0 then
		d.safeKeys -= 1
	else
		return nil
	end
	return rng:PickWeighted(DailyConfig.MysterySafe, function(e)
		return e.weight
	end)
end

--- Odds as percentages, for the UI ("odds are shown", prompt §13).
function Daily.safeOdds(): { { label: string, percent: number } }
	local total = 0
	for _, e in DailyConfig.MysterySafe do
		total += e.weight
	end
	local out = {}
	for _, e in DailyConfig.MysterySafe do
		table.insert(out, { label = e.label, percent = math.floor(e.weight / total * 1000 + 0.5) / 10 })
	end
	return out
end

-- ── contracts ───────────────────────────────────────────────────────────

local function makeContract(t: any, rng: SeededRandom): Contract
	local target
	if t.step then
		target = rng:NextInteger(t.min // t.step, t.max // t.step) * t.step
	else
		target = rng:NextInteger(t.min, t.max)
	end
	return {
		id = t.id,
		text = string.format(t.text, target),
		stat = t.stat,
		target = target,
		progress = 0,
		done = false,
		cash = math.floor(t.cash * target + 0.5),
		xp = math.floor(t.xp * target + 0.5),
	}
end

local function eligible(rank: number, exclude: { [string]: boolean }): { any }
	local out = {}
	for _, t in DailyConfig.Contracts do
		if (t.minRank or 1) <= rank and not exclude[t.id] then
			table.insert(out, t)
		end
	end
	return out
end

--- New contracts for a new day (keeps today's if already rolled).
function Daily.ensureContracts(d: State, now: number, rng: SeededRandom, rank: number): boolean
	local today = TimeKeys.dayNumber(now)
	if d.contractsDay == today then
		return false
	end
	d.contractsDay = today
	d.contracts = {}
	for _, t in rng:Sample(eligible(rank, {}), DailyConfig.ContractsPerDay) do
		table.insert(d.contracts, makeContract(t, rng))
	end
	return true
end

--- Swap one unfinished contract for a different one (one free reroll per day).
function Daily.reroll(d: State, now: number, index: number, rng: SeededRandom, rank: number): boolean
	local today = TimeKeys.dayNumber(now)
	local c = d.contracts[index]
	if d.rerollDay == today or not c or c.done then
		return false
	end
	local exclude = {}
	for _, other in d.contracts do
		exclude[other.id] = true
	end
	local pick = rng:Pick(eligible(rank, exclude))
	if not pick then
		return false
	end
	d.contracts[index] = makeContract(pick, rng)
	d.rerollDay = today
	return true
end

--- Count a heist's results towards contracts. Returns contracts that just finished.
function Daily.applyHeist(d: State, stats: { [string]: number }): { Contract }
	local finished = {}
	for _, c in d.contracts do
		if not c.done then
			c.progress = math.min(c.target, c.progress + (stats[c.stat] or 0))
			if c.progress >= c.target then
				c.done = true
				table.insert(finished, c)
			end
		end
	end
	return finished
end

--- The unfinished contract closest to done (for the Next Up panel).
function Daily.closestContract(d: State): Contract?
	local best, bestRatio = nil, -1
	for _, c in d.contracts do
		if not c.done then
			local ratio = c.progress / math.max(c.target, 1)
			if ratio > bestRatio then
				best, bestRatio = c, ratio
			end
		end
	end
	return best
end

return Daily
