-- XP, ranks, rest bonus, mastery, upgrades and loadout rules.
local Progression = requireShared(Shared.Logic.Progression)
local Ranks = requireShared(Shared.Config.Ranks)
local Economy = requireShared(Shared.Config.Economy)

test("heist XP: stars and cash add up, failing gives less", function()
	local win = Progression.heistXp({ escaped = true, stars = 2, cashEarned = 500 })
	expect(win).toBe(40 + 2 * 20 + math.floor(500 * Economy.Xp.PerCashEarned + 0.5))
	local fail = Progression.heistXp({ escaped = false, stars = 0, cashEarned = 0 })
	expect(fail).toBe(16)
end)

test("addXp ranks up, even several times at once", function()
	local s = { rank = 1, xp = 0 }
	local ups = Progression.addXp(s, Ranks.get(1).xpToNext - 1)
	expect(#ups).toBe(0)
	ups = Progression.addXp(s, 1 + Ranks.get(2).xpToNext + 5)
	expect(ups).toEqual({ 2, 3 })
	expect(s.rank).toBe(3)
	expect(s.xp).toBe(5)
end)

test("rank caps at MaxRank and XP stops", function()
	local s = { rank = Ranks.MaxRank - 1, xp = 0 }
	Progression.addXp(s, 10 ^ 9)
	expect(s.rank).toBe(Ranks.MaxRank)
	expect(s.xp).toBe(0)
end)

test("unlocks between ranks and the next unlock", function()
	local u = Progression.unlocksBetween(1, 4)
	expect(table.find(u, "Gadget:Donut") ~= nil).toBeTruthy()
	expect(table.find(u, "Target:JewelryStore") ~= nil).toBeTruthy()
	local r, list = Progression.nextUnlock(1)
	expect(r).toBe(2)
	expect(#list > 0).toBeTruthy()
end)

test("rest bonus builds while away and is used over a few heists", function()
	local rest = { bonus = 0, heistsLeft = 0, lastSeen = 0 }
	Progression.restOnJoin(rest, 4 * 3600)
	expect(rest.bonus).toBeNear(4 * Economy.Xp.RestBonusPerOfflineHour)
	expect(rest.heistsLeft).toBe(Economy.Xp.RestBonusHeists)
	local xp, used = Progression.applyRest(rest, 100)
	expect(used).toBeNear(0.2)
	expect(xp).toBe(120)
	for _ = 2, Economy.Xp.RestBonusHeists do
		Progression.applyRest(rest, 100)
	end
	local xp2, used2 = Progression.applyRest(rest, 100)
	expect(xp2).toBe(100)
	expect(used2).toBe(0)
end)

test("rest bonus caps and short gaps don't count", function()
	local rest = { bonus = 0, heistsLeft = 0, lastSeen = 0 }
	Progression.restOnJoin(rest, 1000 * 3600)
	expect(rest.bonus).toBeNear(Economy.Xp.RestBonusMax)
	local quick = { bonus = 0, heistsLeft = 0, lastSeen = 0 }
	Progression.restOnJoin(quick, 60)
	expect(quick.heistsLeft).toBe(0)
end)

test("mastery tiers", function()
	expect((Progression.masteryTier(0))).toBe(0)
	local i, cur, nextTier = Progression.masteryTier(12)
	expect(i).toBe(2)
	expect(cur.name).toBe("Silver")
	expect(nextTier.name).toBe("Gold")
	local top, _, none = Progression.masteryTier(999)
	expect(top).toBe(4)
	expect(none).toBe(nil)
end)

test("upgrade costs and stats", function()
	expect(Progression.upgradeCost("Speed", 0)).toBe(150)
	expect(Progression.upgradeCost("Speed", 5)).toBe(nil)
	expect(Progression.upgradeCost("Nope", 0)).toBe(nil)
	local st = Progression.stats({ Speed = 2, Capacity = 3, Quiet = 1, Assist = 0 })
	expect(st.speedMult).toBeNear(1.08)
	expect(st.bagCapacityBonus).toBe(6)
	expect(st.noiseMult).toBeNear(0.88)
end)

test("assist makes mini-games easier", function()
	local base = { pins = 3, timeLimit = 10, tolerance = 20 }
	local eased = Progression.assistOptions("Lockpick", base, 0.3)
	expect(eased.timeLimit).toBeNear(13)
	expect(eased.tolerance).toBeNear(26)
	expect(base.timeLimit).toBe(10) -- original untouched
	local safe = Progression.assistOptions("SafeCrack", { numbers = 2, timeLimit = 16, tolerance = 4 }, 0.3)
	expect(safe.tolerance > 4).toBeTruthy()
end)

test("loadout slots grow with rank and loadouts are cleaned", function()
	expect(Progression.loadoutSlots(1)).toBe(2)
	expect(Progression.loadoutSlots(6)).toBe(3)
	expect(Progression.loadoutSlots(30)).toBe(4)
	local owned = { Donut = true, RubberChicken = true, SmokeBomb = true }
	expect(Progression.cleanLoadout({ "Donut", "Donut", "EMP", "RubberChicken", "SmokeBomb" }, owned, 1)).toEqual({
		"Donut",
		"RubberChicken",
	})
	expect(Progression.cleanLoadout("junk", owned, 1)).toEqual({})
end)

test("buying gadgets needs rank, cash and readiness", function()
	expect((Progression.canBuyGadget("Donut", 2, {}, 0))).toBeTruthy() -- free
	expect((Progression.canBuyGadget("Donut", 1, {}, 999))).toBeFalsy()
	expect((Progression.canBuyGadget("RubberChicken", 3, {}, 10))).toBeFalsy()
	expect((Progression.canBuyGadget("EMP", 30, {}, 10 ^ 6))).toBeFalsy() -- not ready yet
	expect((Progression.canBuyGadget("Donut", 5, { Donut = true }, 999))).toBeFalsy()
end)

test("specialties change stats and mini-game help", function()
	local base = Progression.stats({ Assist = 1 })
	expect(base.specialty).toBe(nil)
	expect(base.throwMult).toBe(1)
	local muscle = Progression.stats({}, "Muscle")
	expect(muscle.slowdownMult).toBeNear(0.5)
	expect(muscle.throwMult).toBeNear(1.35)
	local sneak = Progression.stats({ Quiet = 1 }, "Sneak")
	expect(sneak.noiseMult).toBeNear(0.88 * 0.6)
	local hacker = Progression.stats({ Assist = 1 }, "Hacker")
	expect(Progression.minigameAssist("Hack", hacker)).toBeNear(0.15 + 0.4)
	expect(Progression.minigameAssist("Lockpick", hacker)).toBeNear(0.15)
	local picker = Progression.stats({}, "Lockpicker")
	expect(Progression.minigameAssist("Jailbreak", picker)).toBeNear(0.3)
	expect(Progression.stats({}, "Nonsense").specialty).toBe(nil)
end)

test("specialty unlocks at rank 5", function()
	expect(Progression.canChooseSpecialty(4, "Sneak")).toBeFalsy()
	expect(Progression.canChooseSpecialty(5, "Sneak")).toBeTruthy()
	expect(Progression.canChooseSpecialty(9, "Wizard")).toBeFalsy()
end)
