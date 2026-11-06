--!strict
--[[
	Weekly — 5 weekly challenges and the Weekly Big Score (prompt §9, M8). Pure: pass `now`/rng.
	Resets Monday 00:00 UTC (TimeKeys.weekKey).
]]

local WeeklyConfig = require(script.Parent.Parent.Config.Weekly)
local TimeKeys = require(script.Parent.Parent.Util.TimeKeys)
local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)
type SeededRandom = SeededRandom.SeededRandom

local Weekly = {}

export type Challenge = {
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
	week: string,
	challenges: { Challenge },
	allDonePaid: boolean,
	bigScoreBest: number, -- best haul in this week's Big Score
	bigScoreEscaped: boolean, -- first escape bonus paid
}

function Weekly.new(): State
	return { week = "", challenges = {}, allDonePaid = false, bigScoreBest = 0, bigScoreEscaped = false }
end

local function make(t: WeeklyConfig.ChallengeDef, rng: SeededRandom): Challenge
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

--- New challenges when a new week starts (keeps this week's otherwise). Returns true if rolled.
function Weekly.ensure(w: State, now: number, rng: SeededRandom, rank: number): boolean
	local week = TimeKeys.weekKey(now)
	if w.week == week then
		return false
	end
	w.week = week
	w.challenges = {}
	w.allDonePaid = false
	w.bigScoreBest = 0
	w.bigScoreEscaped = false
	local pool = {}
	for _, t in WeeklyConfig.Challenges do
		if (t.minRank or 1) <= rank then
			table.insert(pool, t)
		end
	end
	for _, t in rng:Sample(pool, WeeklyConfig.ChallengesPerWeek) do
		table.insert(w.challenges, make(t, rng))
	end
	return true
end

--- Count a heist (or a live event) towards the challenges. Returns the ones that just finished
--- and whether that completed all of them (the bonus is paid once).
function Weekly.apply(w: State, stats: { [string]: number }): ({ Challenge }, boolean)
	local finished = {}
	for _, c in w.challenges do
		if not c.done then
			c.progress = math.min(c.target, c.progress + (stats[c.stat] or 0))
			if c.progress >= c.target then
				c.done = true
				table.insert(finished, c)
			end
		end
	end
	local all = #w.challenges > 0 and not w.allDonePaid
	for _, c in w.challenges do
		if not c.done then
			all = false
		end
	end
	if all then
		w.allDonePaid = true
	end
	return finished, all
end

function Weekly.doneCount(w: State): number
	local n = 0
	for _, c in w.challenges do
		if c.done then
			n += 1
		end
	end
	return n
end

-- ── Big Score ───────────────────────────────────────────────────────────

local function weekIndex(weekKey: string): number
	local year, week = string.match(weekKey, "^(%d+)W(%d+)$")
	return (tonumber(year) or 0) * 53 + (tonumber(week) or 0)
end

--- This week's Big Score: a LiveOps pick for the week if there is one, else the rotation.
--- Same answer in every server.
function Weekly.bigScoreFor(
	weekKey: string,
	overrides: { [string]: any }?,
	rotation: { WeeklyConfig.BigScoreDef }
): WeeklyConfig.BigScoreDef?
	local o = overrides and overrides[weekKey]
	if typeof(o) == "table" and o.baseTarget and o.modifier then
		return {
			id = o.id or ("Custom" .. weekKey),
			name = o.name or "The Big Score",
			baseTarget = o.baseTarget,
			modifier = o.modifier,
			cashMultiplier = o.cashMultiplier or 2,
			requiredRank = o.requiredRank or 3,
			blurb = o.blurb or "",
		}
	end
	if #rotation == 0 then
		return nil
	end
	return rotation[weekIndex(weekKey) % #rotation + 1]
end

--- Record a Big Score haul. Returns true if it's a new personal best this week.
function Weekly.recordBigScore(w: State, haul: number): boolean
	if haul > w.bigScoreBest then
		w.bigScoreBest = haul
		return true
	end
	return false
end

return Weekly
