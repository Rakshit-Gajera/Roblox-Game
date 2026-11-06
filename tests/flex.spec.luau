-- Collections, achievements, pity, weekly tiers and codes.
local Flex = requireShared(Shared.Logic.Flex)
local Collections = requireShared(Shared.Config.Collections)
local Community = requireShared(Shared.Config.Community)
local TimeKeys = requireShared(Shared.Util.TimeKeys)

local function t(s)
	return TimeKeys.parseUtc(s)
end

test("collection sets reference real loot items", function()
	local Loot = requireShared(Shared.Config.Loot)
	for _, set in Collections.Sets do
		for _, id in set.items do
			assert(Loot.ById[id], set.id .. " has unknown item " .. id)
		end
	end
end)

test("catalog: first sightings, set progress and completion", function()
	local catalog = {}
	local fresh = Flex.recordItems(catalog, { "TipJar", "TipJar", "GummyTub", "NotAnItem" })
	expect(#fresh).toBe(2) -- TipJar only counts as new once
	expect(catalog.TipJar).toBe(2)
	local set = Collections.Sets[1]
	local have, total = Flex.setProgress(catalog, set)
	expect(have).toBe(2)
	expect(total).toBe(5)
	Flex.recordItems(catalog, set.items)
	local done = Flex.newlyCompletedSets(catalog, {})
	expect(done[1].id).toBe(set.id)
	expect(#Flex.newlyCompletedSets(catalog, { [set.id] = true })).toBe(0)
end)

test("collection bonus caps", function()
	expect(Flex.collectionBonus({})).toBe(0)
	expect(Flex.collectionBonus({ a = true, b = true })).toBeNear(0.04)
	local many = {}
	for i = 1, 20 do
		many["s" .. i] = true
	end
	expect(Flex.collectionBonus(many)).toBeNear(Collections.BonusCap)
end)

test("achievements unlock once when their number is reached", function()
	local p = {
		rank = 10,
		stats = { escapes = 1, closeCalls = 3 },
		catalog = { GoldenToaster = 1 },
		sets = {},
		daily = { bestStreak = 2 },
	}
	local values = Flex.achievementValues(p)
	expect(values.mythics).toBe(1)
	local new = Flex.newAchievements({}, values)
	local ids = {}
	for _, a in new do
		ids[a.id] = true
	end
	expect(ids.FirstGetaway).toBeTruthy()
	expect(ids.MythicHunter).toBeTruthy()
	expect(ids.Rank10).toBeTruthy()
	expect(ids.Daredevil).toBe(nil)
	expect(#Flex.newAchievements({ FirstGetaway = 1, MythicHunter = 1, Rank10 = 1 }, values)).toBe(0)
end)

test("pity guarantees a rare after N dry heists and resets", function()
	local c = 0
	for _ = 1, Community.PityHeists do
		expect(Flex.pityActive(c)).toBeFalsy()
		c = Flex.pityAfter(c, false)
	end
	expect(Flex.pityActive(c)).toBeTruthy()
	expect(Flex.pityAfter(c, true)).toBe(0)
end)

test("weekly tiers: thresholds pass in order and reset on Monday", function()
	local w = { week = "", loot = 0, tier = "" }
	expect(Flex.weeklyRoll(w, t("2026-11-11"))).toBeTruthy()
	expect(w.week).toBe("2026W46")
	local passed = Flex.weeklyAdd(w, Community.WeeklyTiers[2].score + 1)
	expect(#passed).toBe(2) -- Bronze and Silver at once
	expect(w.tier).toBe("Silver")
	expect(Flex.nextTier(w).name).toBe("Gold")
	expect(#Flex.weeklyAdd(w, 1)).toBe(0)
	expect(Flex.weeklyRoll(w, t("2026-11-15T23:59:59Z"))).toBeFalsy() -- still Sunday
	expect(Flex.weeklyRoll(w, t("2026-11-16T00:00:00Z"))).toBeTruthy() -- Monday reset
	expect(w.loot).toBe(0)
	expect(w.tier).toBe("")
end)

test("codes: case-insensitive, once each, expiry respected", function()
	local codes = { { code = "LOOTLAUNCH", reward = { cash = 500 }, expires = "2027-01-31T23:59:59Z" } }
	local entry, key = Flex.redeem(codes, "  lootLaunch ", t("2026-12-01"), {})
	expect(entry ~= nil).toBeTruthy()
	expect(key).toBe("LOOTLAUNCH")
	expect((Flex.redeem(codes, "LOOTLAUNCH", t("2026-12-01"), { LOOTLAUNCH = true }))).toBe(nil)
	local _, why = Flex.redeem(codes, "LOOTLAUNCH", t("2027-02-01"), {})
	expect(why).toBe("That code has expired.")
	expect((Flex.redeem(codes, "NOPE", t("2026-12-01"), {}))).toBe(nil)
	expect((Flex.redeem(codes, "", t("2026-12-01"), {}))).toBe(nil)
end)
