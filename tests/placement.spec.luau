-- Randomized placements and random event rolls.
local Placement = requireShared(Shared.Logic.Placement)
local HeistRoll = requireShared(Shared.Logic.HeistRoll)
local SeededRandom = requireShared(Shared.Util.SeededRandom)

local function variant()
	local loot = {}
	for i = 1, 10 do
		loot[i] = { id = i, tag = "shelf" }
	end
	loot[3].locked = "safe"
	loot[7].always = true
	return {
		name = "Test",
		extra = "copied",
		loot = loot,
		lootCount = { 5, 7 },
		hide = { 1, 2, 3, 4 },
		hideCount = { 2, 3 },
		donuts = { "a", "b" },
		donutCount = { 1, 1 },
		disguises = { "x", "y" },
		disguiseCount = { 0, 1 },
		routes = { "r1", "r2" },
	}
end

local function has(list, pred)
	for _, v in list do
		if pred(v) then
			return true
		end
	end
	return false
end

test("same seed → same placements", function()
	local a = Placement.resolve(variant(), SeededRandom.new(42), { guardCount = 2 })
	local b = Placement.resolve(variant(), SeededRandom.new(42), { guardCount = 2 })
	expect(a).toEqual(b)
end)

test("counts stay in range and required loot is always kept", function()
	for seed = 1, 100 do
		local r = Placement.resolve(variant(), SeededRandom.new(seed), { guardCount = 1 })
		expect(#r.loot >= 5 and #r.loot <= 7).toBeTruthy()
		expect(has(r.loot, function(s)
			return s.locked == "safe"
		end)).toBeTruthy()
		expect(has(r.loot, function(s)
			return s.always == true
		end)).toBeTruthy()
		expect(#r.hide >= 2 and #r.hide <= 3).toBeTruthy()
		expect(#r.donuts).toBe(1)
		expect(#r.disguises <= 1).toBeTruthy()
		expect(r.extra).toBe("copied")
	end
end)

test("different seeds give different runs", function()
	local seen = {}
	local distinct = 0
	for seed = 1, 20 do
		local r = Placement.resolve(variant(), SeededRandom.new(seed), { guardCount = 1 })
		local ids = {}
		for _, s in r.loot do
			table.insert(ids, s.id)
		end
		table.sort(ids)
		local key = table.concat(ids, ",")
		if not seen[key] then
			seen[key] = true
			distinct += 1
		end
	end
	expect(distinct).toBeGreaterThan(10)
end)

test("Double Trouble uses every loot spot", function()
	local r = Placement.resolve(variant(), SeededRandom.new(1), { guardCount = 2, lootFactor = 2 })
	expect(#r.loot).toBe(10)
end)

test("guards get spread over routes", function()
	local r = Placement.resolve(variant(), SeededRandom.new(9), { guardCount = 3 })
	expect(#r.guardRoutes).toBe(3)
	expect(r.guardRoutes[1] ~= r.guardRoutes[2]).toBeTruthy()
	expect(r.guardRoutes[3]).toBe(r.guardRoutes[1])
end)

test("event roll: chance respected, at most one, inside its time window", function()
	local rng = SeededRandom.new(3)
	local hits = 0
	for _ = 1, 1000 do
		local e = HeistRoll.event(rng, 0.5)
		if e then
			hits += 1
			expect(e.startsAt >= e.def.startsAfter[1] and e.startsAt <= e.def.startsAfter[2]).toBeTruthy()
		end
	end
	expect(hits > 420 and hits < 580).toBeTruthy()
	expect(HeistRoll.event(rng, 0)).toBe(nil)
	local only = HeistRoll.event(SeededRandom.new(1), 1, { "PizzaDelivery" })
	expect(only and only.def.id).toBe("PizzaDelivery")
end)
