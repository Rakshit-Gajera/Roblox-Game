-- Bag, grading, rate limiter, loot rolls and daily rolls.
local Bag = requireShared(Shared.Logic.Bag)
local Grading = requireShared(Shared.Logic.Grading)
local RateLimiter = requireShared(Shared.Util.RateLimiter)
local LootRoll = requireShared(Shared.Logic.LootRoll)
local DailyRoll = requireShared(Shared.Logic.DailyRoll)
local SeededRandom = requireShared(Shared.Util.SeededRandom)
local Modifiers = requireShared(Shared.Config.Modifiers)
local Format = requireShared(Shared.Util.Format)

local function item(id, value, weight)
	return { id = id, name = id, rarity = "Common", value = value, weight = weight }
end

test("bag: add respects capacity", function()
	local b = Bag.new(5)
	expect(Bag.add(b, item("a", 10, 3))).toBeTruthy()
	expect(Bag.add(b, item("b", 10, 3))).toBeFalsy()
	expect(Bag.add(b, item("c", 5, 2))).toBeTruthy()
	expect(b.weight).toBe(5)
	expect(b.value).toBe(15)
	expect(Bag.fill(b)).toBe(1)
end)

test("bag: merge moves most valuable first and keeps leftovers", function()
	local into = Bag.new(4)
	local from = Bag.new(10)
	Bag.add(from, item("cheap", 5, 2))
	Bag.add(from, item("pricey", 100, 3))
	Bag.add(from, item("mid", 20, 1))
	local moved = Bag.merge(into, from)
	expect(moved).toBe(2)
	expect(into.value).toBe(120)
	expect(from.value).toBe(5)
	expect(from.weight).toBe(2)
end)

test("bag: speed multiplier", function()
	local b = Bag.new(10)
	expect(Bag.speedMultiplier(b, 0.35)).toBeNear(1)
	Bag.add(b, item("x", 1, 10))
	expect(Bag.speedMultiplier(b, 0.35)).toBeNear(0.65)
	local items = Bag.take(b)
	expect(#items).toBe(1)
	expect(Bag.isEmpty(b)).toBeTruthy()
end)

local baseStats = {
	escaped = true,
	alarmRaised = false,
	elapsed = 100,
	parTime = 150,
	securedValue = 300,
	lootTarget = 200,
	timesCaught = 0,
	closeCalls = 0,
}

test("grading: perfect run is 3 stars + Untouchable", function()
	local g = Grading.grade(baseStats)
	expect(g.stars).toBe(3)
	expect(table.find(g.tags, "Untouchable") ~= nil).toBeTruthy()
end)

test("grading: alarm loses Ghost, slow loses Speedy, poor loses Greedy", function()
	local s = table.clone(baseStats)
	s.alarmRaised, s.elapsed, s.securedValue, s.closeCalls = true, 200, 100, 1
	local g = Grading.grade(s)
	expect(g.stars).toBe(0)
	expect(table.find(g.tags, "Close Call") ~= nil).toBeTruthy()
end)

test("grading: failed heist earns no stars", function()
	local s = table.clone(baseStats)
	s.escaped = false
	expect(Grading.grade(s).stars).toBe(0)
end)

test("grading: funny stat picks something", function()
	local s = table.clone(baseStats) :: any
	s.timesSpotted, s.donutsThrown, s.bagsThrown = 3, 0, 0
	expect(Grading.funnyStat(s)).toBe("Spotted 3 times, escaped anyway")
end)

test("rate limiter: burst then refill", function()
	local rl = RateLimiter.new(3, 1)
	expect(rl:allow("p", 0)).toBeTruthy()
	expect(rl:allow("p", 0)).toBeTruthy()
	expect(rl:allow("p", 0)).toBeTruthy()
	expect(rl:allow("p", 0)).toBeFalsy()
	expect(rl:allow("other", 0)).toBeTruthy()
	expect(rl:allow("p", 1.01)).toBeTruthy()
	expect(rl:allow("p", 1.02)).toBeFalsy()
end)

test("loot roll: register always gives register cash", function()
	local rng = SeededRandom.new(1)
	for _ = 1, 50 do
		expect(LootRoll.rollSpot(rng, "register").id).toBe("RegisterCash")
	end
end)

test("loot roll: boosted spots are rarer, minRarity is respected", function()
	local rng = SeededRandom.new(2)
	local rareish = { normal = 0, boosted = 0 }
	for _ = 1, 3000 do
		if LootRoll.rollSpot(rng, "shelf", 1).rarity ~= "Common" then
			rareish.normal += 1
		end
		if LootRoll.rollSpot(rng, "shelf", 3).rarity ~= "Common" then
			rareish.boosted += 1
		end
		local pity = LootRoll.rollSpot(rng, "shelf", 1, 2)
		expect(pity.rarity ~= "Common").toBeTruthy()
	end
	expect(rareish.boosted).toBeGreaterThan(rareish.normal)
	expect(LootRoll.rollSpot(rng, "no-such-tag")).toBe(nil)
end)

test("daily modifier: same for everyone, never twice in a row", function()
	local day0 = 20398
	for d = day0, day0 + 60 do
		local a = DailyRoll.modifierForDay(d, {})
		expect(a).toBe(DailyRoll.modifierForDay(d, {}))
		expect(Modifiers.ById[a] ~= nil).toBeTruthy()
		expect(a ~= DailyRoll.modifierForDay(d + 1, {}) or false).toBeTruthy()
	end
end)

test("daily modifier: LiveOps override wins", function()
	local TimeKeys = requireShared(Shared.Util.TimeKeys)
	local d = TimeKeys.dayNumber(TimeKeys.parseUtc("2026-12-25") :: number)
	expect(DailyRoll.modifierForDay(d, { ["2026-12-25"] = "TinyThieves" })).toBe("TinyThieves")
end)

test("format helpers", function()
	expect(Format.cash(1234567)).toBe("$1,234,567")
	expect(Format.cash(999)).toBe("$999")
	expect(Format.commas(-1500)).toBe("-1,500")
	expect(Format.percentBonus(0.2)).toBe("+20%")
end)
