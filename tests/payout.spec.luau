local Payout = requireShared(Shared.Logic.Payout)
local Economy = requireShared(Shared.Config.Economy)

test("base case: just loot × target", function()
	local r = Payout.compute({ baseLoot = 100, targetMultiplier = 1 })
	expect(r.total).toBe(100)
	expect(#r.factors).toBe(0)
end)

test("every factor multiplies", function()
	local r = Payout.compute({
		baseLoot = 200,
		targetMultiplier = 1.5,
		modifierMultiplier = 1.2,
		partySize = 3,
		stars = 2,
		infamy = 2,
		dailyBonus = 2,
	})
	local expected = 200 * 1.5 * 1.2 * (1 + 0.2 * 2) * (1 + Economy.GradeBonusPerStar * 2) * (1 + 0.1) * 2
	expect(r.total).toBe(math.floor(expected + 0.5))
	expect(#r.factors).toBe(6)
end)

test("party bonus: +20% per extra teammate, capped at 4", function()
	expect(Payout.partyBonus(1)).toBeNear(1)
	expect(Payout.partyBonus(2)).toBeNear(1.2)
	expect(Payout.partyBonus(4)).toBeNear(1.6)
	expect(Payout.partyBonus(9)).toBeNear(1.6)
end)

test("infamy bonus is capped", function()
	expect(Payout.infamyBonus(100)).toBeNear(Economy.InfamyBonusCap)
	expect(Payout.infamyBonus(-1)).toBeNear(0)
end)

test("stars clamp to 0..3", function()
	expect(Payout.gradeBonus(5)).toBeNear(Payout.gradeBonus(3))
	expect(Payout.gradeBonus(-2)).toBeNear(1)
end)

test("negative loot never pays negative", function()
	expect(Payout.compute({ baseLoot = -50, targetMultiplier = 2 }).total).toBe(0)
end)
