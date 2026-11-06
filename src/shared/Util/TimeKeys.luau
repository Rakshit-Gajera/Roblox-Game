--!strict
--[[
	TimeKeys — UTC day / week keys and time helpers.

	Rules (see the build prompt §9):
	  * Daily reset is 00:00 UTC.
	  * Weekly reset is Monday 00:00 UTC. Weeks are ISO weeks, keyed like "2026W45".
	  * ALWAYS pass server time (os.time() on the server). Never trust the client clock.

	Only os.date("!*t") is used, because that is what Roblox supports everywhere.
]]

local DAY = 86400
local WEEK = DAY * 7

local TimeKeys = {}
TimeKeys.DAY = DAY
TimeKeys.WEEK = WEEK

--- Whole UTC days since 1970-01-01. Good for "has a day passed?" comparisons.
function TimeKeys.dayNumber(t: number): number
	return math.floor(t / DAY)
end

--- "2026-11-06"
function TimeKeys.dayKey(t: number): string
	local d = os.date("!*t", math.floor(t)) :: any
	return string.format("%04d-%02d-%02d", d.year, d.month, d.day)
end

--- 1 = Monday ... 7 = Sunday (1970-01-01 was a Thursday)
function TimeKeys.weekday(t: number): number
	return (TimeKeys.dayNumber(t) + 3) % 7 + 1
end

--- ISO-8601 week-numbering year and week (1..53).
function TimeKeys.isoWeek(t: number): (number, number)
	local day = TimeKeys.dayNumber(t)
	local mondayBased = (day + 3) % 7 -- 0 = Monday
	local thursday = day - mondayBased + 3 -- the Thursday of this week decides the ISO year
	local d = os.date("!*t", thursday * DAY) :: any
	local week = math.floor((d.yday - 1) / 7) + 1
	return d.year, week
end

--- "2026W45" — use for weekly leaderboard keys.
function TimeKeys.weekKey(t: number): string
	local year, week = TimeKeys.isoWeek(t)
	return string.format("%dW%02d", year, week)
end

--- Timestamp of the most recent 00:00 UTC.
function TimeKeys.dayStart(t: number): number
	return TimeKeys.dayNumber(t) * DAY
end

--- Timestamp of the most recent Monday 00:00 UTC.
function TimeKeys.weekStart(t: number): number
	local day = TimeKeys.dayNumber(t)
	return (day - (day + 3) % 7) * DAY
end

function TimeKeys.nextDayReset(t: number): number
	return TimeKeys.dayStart(t) + DAY
end

function TimeKeys.nextWeekReset(t: number): number
	return TimeKeys.weekStart(t) + WEEK
end

--- How many UTC day boundaries lie between two times (b later than a → positive).
function TimeKeys.daysBetween(a: number, b: number): number
	return TimeKeys.dayNumber(b) - TimeKeys.dayNumber(a)
end

-- Howard Hinnant's days-from-civil algorithm: (y, m, d) → days since 1970-01-01.
local function daysFromCivil(y: number, m: number, d: number): number
	if m <= 2 then
		y -= 1
	end
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local mp = (m + 9) % 12
	local doy = math.floor((153 * mp + 2) / 5) + d - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

--- Parse "2026-11-14" or "2026-11-14T18:30:00Z" (always UTC) into a timestamp.
--- Used by LiveOps / Codes / Season config. Returns nil if the string is malformed.
function TimeKeys.parseUtc(s: string): number?
	local y, mo, d = string.match(s, "^(%d%d%d%d)%-(%d%d)%-(%d%d)")
	if not y then
		return nil
	end
	local hh, mm, ss = string.match(s, "T(%d%d):(%d%d):?(%d?%d?)")
	local days = daysFromCivil(tonumber(y) :: number, tonumber(mo) :: number, tonumber(d) :: number)
	local secs = 0
	if hh then
		secs = (tonumber(hh) :: number) * 3600 + (tonumber(mm) :: number) * 60 + (tonumber(ss) or 0)
	end
	return days * DAY + secs
end

--- "2:41" (minutes:seconds) for heist timers.
function TimeKeys.formatClock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

--- "3h 05m", "12m 09s", "45s" for countdowns.
function TimeKeys.formatDuration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local sec = s % 60
	if h > 0 then
		return string.format("%dh %02dm", h, m)
	elseif m > 0 then
		return string.format("%dm %02ds", m, sec)
	end
	return string.format("%ds", sec)
end

return TimeKeys
