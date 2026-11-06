local TimeKeys = requireShared(Shared.Util.TimeKeys)
local DAY = 86400

local function t(s: string): number
	return TimeKeys.parseUtc(s) :: number
end

test("parseUtc known values", function()
	expect(t("1970-01-01T00:00:00Z")).toBe(0)
	expect(t("2000-03-01")).toBe(951868800)
	expect(t("2026-11-06T12:30:15Z")).toBe(t("2026-11-06") + 12 * 3600 + 30 * 60 + 15)
	expect(TimeKeys.parseUtc("not a date")).toBe(nil)
end)

test("dayKey round-trips with parseUtc", function()
	expect(TimeKeys.dayKey(t("2026-11-06T23:59:59Z"))).toBe("2026-11-06")
	expect(TimeKeys.dayKey(t("2026-11-07T00:00:00Z"))).toBe("2026-11-07")
	expect(TimeKeys.dayKey(t("2028-02-29T10:00:00Z"))).toBe("2028-02-29")
end)

test("daily reset is exactly 00:00 UTC", function()
	local justBefore = t("2026-11-06T23:59:59Z")
	local justAfter = t("2026-11-07T00:00:00Z")
	expect(TimeKeys.daysBetween(justBefore, justAfter)).toBe(1)
	expect(TimeKeys.nextDayReset(justBefore)).toBe(justAfter)
	expect(TimeKeys.dayStart(justBefore)).toBe(t("2026-11-06"))
end)

test("weekday: 1970-01-01 was Thursday, 2026-11-09 is Monday", function()
	expect(TimeKeys.weekday(0)).toBe(4)
	expect(TimeKeys.weekday(t("2026-11-09"))).toBe(1)
	expect(TimeKeys.weekday(t("2026-11-08T23:00:00Z"))).toBe(7)
end)

test("ISO week keys", function()
	expect(TimeKeys.weekKey(t("2026-11-06"))).toBe("2026W45")
	expect(TimeKeys.weekKey(t("2026-01-01"))).toBe("2026W01") -- Thursday
	expect(TimeKeys.weekKey(t("2027-01-01"))).toBe("2026W53") -- 2026 has 53 ISO weeks
	expect(TimeKeys.weekKey(t("2024-12-30"))).toBe("2025W01") -- Monday belongs to next ISO year
	expect(TimeKeys.weekKey(t("2021-01-03"))).toBe("2020W53") -- Sunday belongs to previous ISO year
end)

test("weekly reset is Monday 00:00 UTC", function()
	local fri = t("2026-11-06T15:00:00Z")
	expect(TimeKeys.weekStart(fri)).toBe(t("2026-11-02"))
	expect(TimeKeys.nextWeekReset(fri)).toBe(t("2026-11-09"))
	local sundayLate = t("2026-11-08T23:59:59Z")
	local mondayStart = t("2026-11-09T00:00:00Z")
	expect(TimeKeys.weekKey(sundayLate) ~= TimeKeys.weekKey(mondayStart)).toBeTruthy()
	expect(TimeKeys.weekStart(mondayStart)).toBe(mondayStart)
end)

test("simulated 8 days of resets", function()
	local start = t("2026-11-06T20:00:00Z")
	local keys = {}
	for i = 0, 7 do
		keys[i + 1] = TimeKeys.dayKey(start + i * DAY)
	end
	expect(keys[1]).toBe("2026-11-06")
	expect(keys[8]).toBe("2026-11-13")
end)

test("formatting", function()
	expect(TimeKeys.formatClock(161)).toBe("2:41")
	expect(TimeKeys.formatClock(-3)).toBe("0:00")
	expect(TimeKeys.formatDuration(3 * 3600 + 5 * 60)).toBe("3h 05m")
	expect(TimeKeys.formatDuration(729)).toBe("12m 09s")
	expect(TimeKeys.formatDuration(45)).toBe("45s")
end)
