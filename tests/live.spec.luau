-- M8: live clock events, boosts, LiveOps overrides, weekly challenges, Big Score and crews.
local LiveClock = requireShared(Shared.Logic.LiveClock)
local Weekly = requireShared(Shared.Logic.Weekly)
local Crews = requireShared(Shared.Logic.Crews)
local WeeklyConfig = requireShared(Shared.Config.Weekly)
local CrewsConfig = requireShared(Shared.Config.Crews)
local LiveOps = requireShared(Shared.Config.LiveOps)
local Targets = requireShared(Shared.Config.Targets)
local Modifiers = requireShared(Shared.Config.Modifiers)
local TimeKeys = requireShared(Shared.Util.TimeKeys)
local SeededRandom = requireShared(Shared.Util.SeededRandom)

local function t(s)
	return TimeKeys.parseUtc(s)
end

-- ── live clock ──────────────────────────────────────────────────────────

test("armored truck: every 15 minutes on the UTC clock, for 60 seconds", function()
	local def = LiveOps.LiveEvents.ArmoredTruck
	local p = LiveClock.phase(def, t("2026-11-06T12:00:30Z"))
	expect(p.active).toBeTruthy()
	expect(p.endsIn).toBe(30)
	local q = LiveClock.phase(def, t("2026-11-06T12:01:00Z"))
	expect(q.active).toBeFalsy()
	expect(q.startsIn).toBe(14 * 60)
	-- the next window is a new cycle
	local r = LiveClock.phase(def, t("2026-11-06T12:15:00Z"))
	expect(r.active).toBeTruthy()
	expect(r.cycle).toBe(p.cycle + 1)
end)

test("golden train: 10 minutes starting at :30 past every even hour", function()
	local def = LiveOps.LiveEvents.GoldenTrain
	expect(LiveClock.phase(def, t("2026-11-06T12:29:59Z")).active).toBeFalsy()
	expect(LiveClock.phase(def, t("2026-11-06T12:29:59Z")).startsIn).toBe(1)
	local open = LiveClock.phase(def, t("2026-11-06T12:30:00Z"))
	expect(open.active).toBeTruthy()
	expect(open.endsIn).toBe(600)
	expect(LiveClock.phase(def, t("2026-11-06T12:40:00Z")).active).toBeFalsy()
	expect(LiveClock.phase(def, t("2026-11-06T13:30:00Z")).active).toBeFalsy() -- odd hour
	expect(LiveClock.phase(def, t("2026-11-06T14:35:00Z")).active).toBeTruthy()
end)

test("boosts: scheduled events and weekends stack", function()
	local events = {
		{ id = "X", name = "Double XP", starts = "2026-11-14", ends = "2026-11-15T23:59:59Z", xpMultiplier = 2 },
	}
	local weekend = { enabled = true, name = "Weekend", xpMultiplier = 1.5, cashMultiplier = 1 }
	local friday = LiveClock.boosts(events, weekend, t("2026-11-13T12:00:00Z"))
	expect(friday.xp).toBe(1)
	expect(#friday.names).toBe(0)
	local saturday = LiveClock.boosts(events, weekend, t("2026-11-14T12:00:00Z"))
	expect(saturday.xp).toBeNear(3)
	expect(#saturday.names).toBe(2)
	local monday = LiveClock.boosts(events, weekend, t("2026-11-16T00:00:00Z"))
	expect(monday.xp).toBe(1)
	expect(LiveClock.boosts({}, { enabled = false, xpMultiplier = 9 }, t("2026-11-14")).xp).toBe(1)
end)

test("truck bags: per-player cap resets each cycle", function()
	local def = LiveOps.LiveEvents.ArmoredTruck
	local grabs = { cycle = 10, count = def.perPlayer }
	expect(LiveClock.truckGrabsLeft(def, grabs, 10)).toBe(0)
	expect(LiveClock.truckGrabsLeft(def, grabs, 11)).toBe(def.perPlayer)
	expect(LiveClock.truckBagCash(def, 10) > LiveClock.truckBagCash(def, 1)).toBeTruthy()
end)

test("LiveOps overrides merge safely", function()
	local merged, applied = LiveClock.mergeOverrides(LiveOps, {
		Weekend = { enabled = false },
		LiveEvents = { ArmoredTruck = { everySeconds = 600, offsetSeconds = 0, durationSeconds = 90 } },
		NotARealSection = { 1, 2, 3 },
		UpdateBoard = "oops", -- wrong type: ignored
	})
	expect(merged.Weekend.enabled).toBe(false)
	expect(merged.LiveEvents.ArmoredTruck.everySeconds).toBe(600)
	expect(merged.LiveEvents.GoldenTrain ~= nil).toBeTruthy() -- untouched entries stay
	expect(merged.UpdateBoard.title).toBe(LiveOps.UpdateBoard.title)
	expect(merged.NotARealSection).toBe(nil)
	expect(#applied).toBe(2)
	expect(LiveOps.Weekend.enabled).toBe(true) -- the original config is not changed
	local same = LiveClock.mergeOverrides(LiveOps, nil)
	expect(same.Weekend.enabled).toBe(true)
end)

-- ── weekly challenges ───────────────────────────────────────────────────

test("weekly challenges: 5 per week, rank-gated, reset on Monday", function()
	local w = Weekly.new()
	local rng = SeededRandom.new(42)
	expect(Weekly.ensure(w, t("2026-11-11"), rng, 1)).toBeTruthy()
	expect(#w.challenges).toBe(WeeklyConfig.ChallengesPerWeek)
	for _, c in w.challenges do
		expect(c.id ~= "WBank" and c.id ~= "WBigScore").toBeTruthy() -- rank 1 can't get these
		expect(c.target > 0 and c.cash > 0).toBeTruthy()
	end
	expect(Weekly.ensure(w, t("2026-11-15T23:00:00Z"), rng, 1)).toBeFalsy()
	expect(Weekly.ensure(w, t("2026-11-16T00:00:00Z"), rng, 1)).toBeTruthy()
	expect(w.week).toBe("2026W47")
end)

test("weekly challenges: progress, finish and the all-done bonus once", function()
	local w = Weekly.new()
	Weekly.ensure(w, t("2026-11-11"), SeededRandom.new(7), 12)
	local huge = {}
	for _, c in w.challenges do
		huge[c.stat] = c.target - 1
	end
	local finished, all = Weekly.apply(w, huge)
	expect(#finished).toBe(0)
	expect(all).toBeFalsy()
	local ones = {}
	for _, c in w.challenges do
		ones[c.stat] = 1
	end
	finished, all = Weekly.apply(w, ones)
	expect(#finished).toBe(#w.challenges)
	expect(all).toBeTruthy()
	expect(Weekly.doneCount(w)).toBe(#w.challenges)
	local _, again = Weekly.apply(w, ones)
	expect(again).toBeFalsy()
end)

test("big score: same pick everywhere, rotates weekly, LiveOps can override", function()
	local a = Weekly.bigScoreFor("2026W46", {}, WeeklyConfig.BigScores)
	local b = Weekly.bigScoreFor("2026W46", {}, WeeklyConfig.BigScores)
	local c = Weekly.bigScoreFor("2026W47", {}, WeeklyConfig.BigScores)
	expect(a.id).toBe(b.id)
	expect(a.id ~= c.id).toBeTruthy()
	local custom = Weekly.bigScoreFor(
		"2026W46",
		{ ["2026W46"] = { name = "Cheese Factory", baseTarget = "CornerShop", modifier = "DoubleTrouble" } },
		WeeklyConfig.BigScores
	)
	expect(custom.name).toBe("Cheese Factory")
	expect(custom.cashMultiplier).toBe(2)
	local w = Weekly.new()
	expect(Weekly.recordBigScore(w, 500)).toBeTruthy()
	expect(Weekly.recordBigScore(w, 300)).toBeFalsy()
	expect(w.bigScoreBest).toBe(500)
end)

test("every Big Score uses a real target and modifier", function()
	for _, def in WeeklyConfig.BigScores do
		local target = Targets.ById[def.baseTarget]
		assert(target and target.enabled and not target.eventOnly, def.id .. ": bad target")
		assert(Modifiers.ById[def.modifier], def.id .. ": bad modifier")
		assert(def.requiredRank >= target.requiredRank, def.id .. ": rank below the target's")
	end
end)

-- ── crews ───────────────────────────────────────────────────────────────

test("crew names and tags are cleaned and checked", function()
	expect(Crews.cleanName("  The   Night  Owls ")).toBe("The Night Owls")
	expect((Crews.cleanName("ab"))).toBe(nil)
	expect((Crews.cleanName("Bad<Name>"))).toBe(nil)
	expect((Crews.cleanName(string.rep("x", CrewsConfig.NameMax + 1)))).toBe(nil)
	expect((Crews.cleanName(42))).toBe(nil)
	expect(Crews.cleanTag(" gg ")).toBe("GG")
	expect((Crews.cleanTag("TOOLONG"))).toBe(nil)
	expect((Crews.cleanTag("a!"))).toBe(nil)
end)

test("crew members: cap, leaving, owner hand-over", function()
	local c = Crews.new("c1", "Night Owls", "OWL", 1, "Ann", 100)
	for i = 2, CrewsConfig.MaxMembers do
		c.members[tostring(i)] = { name = "P" .. i, joined = 100 + i }
	end
	expect((Crews.canJoin(c))).toBeFalsy()
	expect(Crews.removeMember(c, 1)).toBeTruthy()
	expect(c.owner).toBe(2) -- the longest-serving member takes over
	expect((Crews.canJoin(c))).toBeTruthy()
	local solo = Crews.new("c2", "Solo Act", "ONE", 9, "Zed", 0)
	expect(Crews.removeMember(solo, 9)).toBeFalsy() -- empty: delete it
end)

test("crew chest: weekly goals, unpaid goals per member, levels", function()
	local c = Crews.new("c1", "Night Owls", "OWL", 1, "Ann", 0)
	Crews.addLoot(c, "2026W46", CrewsConfig.ChestGoals[2].loot)
	expect(Crews.goalsReached(c, "2026W46")).toBe(2)
	expect(Crews.goalsReached(c, "2026W47")).toBe(0)
	expect(#Crews.unpaidGoals(2, { week = "", goals = 0 }, "2026W46")).toBe(2)
	expect(#Crews.unpaidGoals(2, { week = "2026W46", goals = 1 }, "2026W46")).toBe(1)
	expect(#Crews.unpaidGoals(2, { week = "2026W46", goals = 2 }, "2026W46")).toBe(0)
	Crews.addLoot(c, "2026W47", 10)
	expect(c.chest.loot).toBe(10) -- new week, fresh chest
	expect(c.lootAllTime).toBe(CrewsConfig.ChestGoals[2].loot + 10)
	expect(Crews.level(0)).toBe(1)
	expect(Crews.level(CrewsConfig.LevelLoot[3])).toBe(3)
end)

test("event-only targets stay out of normal rotation", function()
	local train = Targets.ById.GoldenTrain
	expect(train.eventOnly).toBe(true)
	expect(Targets.ById.Bank.enabled).toBe(true)
end)
