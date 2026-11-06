-- Daily loop, hideout and crew jobs — with simulated dates (prompt M6 "done when").
local Daily = requireShared(Shared.Logic.Daily)
local Hideout = requireShared(Shared.Logic.Hideout)
local CrewJobs = requireShared(Shared.Logic.CrewJobs)
local DailyConfig = requireShared(Shared.Config.Daily)
local TimeKeys = requireShared(Shared.Util.TimeKeys)
local SeededRandom = requireShared(Shared.Util.SeededRandom)

local DAY = 86400
local function t(s)
	return TimeKeys.parseUtc(s)
end

test("streak grows day by day and survives one missed day with a shield", function()
	local d = Daily.new()
	Daily.refresh(d, t("2026-11-09T10:00:00Z")) -- Monday
	expect(d.streak).toBe(1)
	expect(Daily.refresh(d, t("2026-11-09T23:00:00Z")).newDay).toBeFalsy()
	Daily.refresh(d, t("2026-11-10T00:00:01Z"))
	expect(d.streak).toBe(2)
	-- skip Wednesday
	local ev = Daily.refresh(d, t("2026-11-12T08:00:00Z"))
	expect(ev.streakSaved).toBeTruthy()
	expect(d.streak).toBe(3)
	expect(d.shields).toBe(0)
	-- skip Friday too: no shield left this week
	local ev2 = Daily.refresh(d, t("2026-11-14T08:00:00Z"))
	expect(ev2.streakLost).toBeTruthy()
	expect(d.streak).toBe(1)
	expect(d.bestStreak).toBe(3)
end)

test("shields refill each ISO week", function()
	local d = Daily.new()
	Daily.refresh(d, t("2026-11-11"))
	d.shields = 0
	Daily.refresh(d, t("2026-11-16T01:00:00Z")) -- next Monday
	expect(d.shields).toBe(DailyConfig.StreakShieldsPerWeek)
end)

test("calendar: one claim per UTC day, advances only when claimed, never resets", function()
	local d = Daily.new()
	local now = t("2026-11-09T12:00:00Z")
	local r1, day1 = Daily.claim(d, now)
	expect(day1).toBe(1)
	expect(r1.cash).toBe(DailyConfig.Calendar[1].cash)
	expect((Daily.claim(d, now + 3600))).toBe(nil) -- same day
	-- away for 5 days: next claim is simply day 2 (no reset)
	local _, day2 = Daily.claim(d, now + 5 * DAY)
	expect(day2).toBe(2)
	for i = 3, 7 do
		local _, n = Daily.claim(d, now + (5 + i) * DAY)
		expect(n).toBe(i)
	end
	local _, wrap = Daily.claim(d, now + 20 * DAY)
	expect(wrap).toBe(1)
end)

test("comeback gift after 3+ days away", function()
	local d = Daily.new()
	Daily.refresh(d, t("2026-11-01"))
	expect(Daily.refresh(d, t("2026-11-03")).comeback).toBe(nil)
	expect(Daily.refresh(d, t("2026-11-07")).comeback).toBeTruthy()
	expect(d.comeback).toBeTruthy()
end)

test("first win bonus once per day", function()
	local d = Daily.new()
	local now = t("2026-11-09T10:00:00Z")
	expect(Daily.firstWin(d, now, false)).toBeTruthy()
	expect(Daily.firstWin(d, now, true)).toBeTruthy()
	expect(Daily.firstWin(d, now + 60, true)).toBeFalsy()
	expect(Daily.firstWin(d, now + DAY, false)).toBeTruthy()
end)

test("mystery safe: one free open per day plus keys; odds add to 100%", function()
	local d = Daily.new()
	local rng = SeededRandom.new(1)
	local now = t("2026-11-09")
	expect(Daily.safeOpensLeft(d, now)).toBe(1)
	expect(Daily.openSafe(d, now, rng) ~= nil).toBeTruthy()
	expect(Daily.openSafe(d, now, rng)).toBe(nil)
	d.safeKeys = 1
	expect(Daily.openSafe(d, now, rng) ~= nil).toBeTruthy()
	expect(Daily.safeOpensLeft(d, now + DAY)).toBe(1)
	local total = 0
	for _, o in Daily.safeOdds() do
		total += o.percent
	end
	expect(total).toBeNear(100, 0.2)
end)

test("contracts: 3 a day, distinct, progress, one reroll", function()
	local d = Daily.new()
	local rng = SeededRandom.new(5)
	local now = t("2026-11-09")
	expect(Daily.ensureContracts(d, now, rng, 10)).toBeTruthy()
	expect(#d.contracts).toBe(3)
	expect(Daily.ensureContracts(d, now + 100, rng, 10)).toBeFalsy()
	local ids = {}
	for _, c in d.contracts do
		expect(ids[c.id]).toBe(nil)
		ids[c.id] = true
		expect(c.cash > 0).toBeTruthy()
	end
	-- complete one by feeding a big heist
	local c1 = d.contracts[1]
	local finished = Daily.applyHeist(d, { [c1.stat] = c1.target })
	expect(#finished >= 1).toBeTruthy()
	expect(c1.done).toBeTruthy()
	expect(Daily.reroll(d, now, 1, rng, 10)).toBeFalsy() -- done contracts can't be rerolled
	expect(Daily.reroll(d, now, 2, rng, 10)).toBeTruthy()
	expect(Daily.reroll(d, now, 3, rng, 10)).toBeFalsy() -- one reroll per day
	expect(Daily.ensureContracts(d, now + DAY, rng, 10)).toBeTruthy()
end)

test("low ranks don't get contracts they can't do yet", function()
	for seed = 1, 30 do
		local d = Daily.new()
		Daily.ensureContracts(d, t("2026-11-09"), SeededRandom.new(seed), 1)
		for _, c in d.contracts do
			expect(c.id ~= "Objectives" and c.id ~= "Donuts").toBeTruthy()
		end
	end
end)

test("trophy hall: income fills ~8 hours then stops, nothing is lost", function()
	local now = t("2026-11-09T08:00:00Z")
	local h = Hideout.new(now)
	local trophies = {}
	expect(Hideout.addTrophy(trophies, "GoldenGum")).toBeTruthy() -- Rare
	expect(Hideout.addTrophy(trophies, "TipJar")).toBeFalsy() -- Common: not a trophy
	Hideout.addTrophy(trophies, "LuckyCatStatue") -- Epic
	local rate = Hideout.ratePerHour(h, trophies)
	expect(rate).toBe(25 + 60)
	Hideout.tick(h, trophies, now + 4 * 3600)
	expect(h.storage).toBeNear(rate * 4)
	-- away for 3 days: storage stops at the cap
	local got = Hideout.collect(h, trophies, now + 3 * DAY)
	expect(got).toBe(rate * 8)
	expect(Hideout.collect(h, trophies, now + 3 * DAY)).toBe(0)
end)

test("trophy hall shows only the best trophies that fit", function()
	local h = Hideout.new(0)
	local trophies = { GoldenGum = 5, DiamondDonut = 1 } -- 6 trophies, 3 slots at level 1
	local shown = Hideout.displayed(h, trophies)
	expect(#shown).toBe(3)
	expect(shown[1].id).toBe("DiamondDonut")
	h.rooms.TrophyHall = 2
	expect(#Hideout.displayed(h, trophies)).toBe(5)
	expect(Hideout.upgradeCost(h, "TrophyHall")).toBe(4000)
end)

test("gadget lab: crafting takes time and respects slots", function()
	local h = Hideout.new(0)
	expect((Hideout.startCraft(h, "Donut", 15, 0))).toBeTruthy()
	expect((Hideout.startCraft(h, "Donut", 15, 0))).toBeFalsy() -- 1 slot
	expect(#Hideout.collectCrafts(h, 14 * 60)).toBe(0)
	local done = Hideout.collectCrafts(h, 15 * 60)
	expect(#done).toBe(1)
	expect(done[1].charges).toBe(3)
	expect((Hideout.startCraft(h, "EMP", 15, 0))).toBeFalsy()
end)

test("crew jobs: hire check, one job each, slots, reward fixed at start", function()
	local s = CrewJobs.new()
	local rng = SeededRandom.new(9)
	expect((CrewJobs.start(s, "Grandma", "Quick", 0, rng, 1))).toBeFalsy() -- not hired
	expect((CrewJobs.start(s, "Fingers", "Night", 0, rng, 1))).toBeTruthy()
	expect((CrewJobs.start(s, "Fingers", "Quick", 0, rng, 1))).toBeFalsy() -- busy
	s.hired.Grandma = true
	expect((CrewJobs.start(s, "Grandma", "Quick", 0, rng, 1))).toBeFalsy() -- lounge full
	expect((CrewJobs.start(s, "Grandma", "Quick", 0, rng, 2))).toBeTruthy()
	expect(CrewJobs.nextReturn(s, 0)).toBe(30 * 60)
	expect(CrewJobs.collect(s, "Fingers", 3600)).toBe(nil) -- 2 h job not done
	local promised = s.jobs.Fingers.reward.cash
	local r = CrewJobs.collect(s, "Fingers", 2 * 3600)
	expect(r.cash).toBe(promised)
	expect(r.cash >= 300 and r.cash <= 550).toBeTruthy()
	expect(s.jobs.Fingers).toBe(nil)
end)

test("returning after 8 hours: storage full, crew back, new day rewards ready", function()
	-- the 'feels rewarding' check: log off at 22:00 with the crew out, return at 06:00
	local leave = t("2026-11-09T22:00:00Z")
	local back = leave + 8 * 3600
	local d = Daily.new()
	Daily.refresh(d, leave)
	Daily.claim(d, leave)
	local h = Hideout.new(leave)
	local trophies = { GoldenGum = 2, LuckyCatStatue = 1 }
	local crew = CrewJobs.new()
	CrewJobs.start(crew, "Fingers", "Big", leave, SeededRandom.new(3), 1)
	Daily.refresh(d, back)
	expect(Daily.canClaim(d, back)).toBeTruthy()
	expect(Hideout.collect(h, trophies, back)).toBe((25 * 2 + 60) * 8)
	expect(CrewJobs.collect(crew, "Fingers", back) ~= nil).toBeTruthy()
	expect(Daily.firstWin(d, back, false)).toBeTruthy()
end)
