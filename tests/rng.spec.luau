local SeededRandom = requireShared(Shared.Util.SeededRandom)

test("same seed gives the same sequence", function()
	local a, b = SeededRandom.new(42), SeededRandom.new(42)
	for _ = 1, 100 do
		expect(a:NextNumber()).toBe(b:NextNumber())
	end
end)

test("different seeds diverge", function()
	local a, b = SeededRandom.new(1), SeededRandom.new(2)
	local same = 0
	for _ = 1, 50 do
		if a:NextInteger(1, 1000) == b:NextInteger(1, 1000) then
			same += 1
		end
	end
	expect(same).toBeLessThan(5)
end)

test("NextNumber stays in [0, 1)", function()
	local r = SeededRandom.new(7)
	for _ = 1, 5000 do
		local x = r:NextNumber()
		expect(x >= 0 and x < 1).toBeTruthy()
	end
end)

test("NextInteger is inclusive and roughly uniform", function()
	local r = SeededRandom.new(99)
	local counts = { 0, 0, 0, 0, 0, 0 }
	for _ = 1, 6000 do
		local n = r:NextInteger(1, 6)
		counts[n] += 1
	end
	for i = 1, 6 do
		expect(counts[i]).toBeGreaterThan(850)
		expect(counts[i]).toBeLessThan(1150)
	end
end)

test("seed 0, negative and fractional seeds work", function()
	for _, s in { 0, -5, 3.7, 2 ^ 40 } do
		local r = SeededRandom.new(s)
		local x = r:NextNumber()
		expect(x >= 0 and x < 1).toBeTruthy()
	end
end)

test("Shuffle is a permutation and does not change the input", function()
	local list = { 1, 2, 3, 4, 5, 6, 7, 8 }
	local out = SeededRandom.new(3):Shuffle(list)
	expect(#out).toBe(8)
	table.sort(out)
	expect(out).toEqual(list)
	expect(list[1]).toBe(1)
end)

test("Sample returns distinct entries", function()
	local out = SeededRandom.new(5):Sample({ "a", "b", "c", "d" }, 3)
	expect(#out).toBe(3)
	expect(out[1] ~= out[2] and out[2] ~= out[3] and out[1] ~= out[3]).toBeTruthy()
end)

test("PickWeighted respects weights", function()
	local r = SeededRandom.new(11)
	local entries = { { id = "a", w = 9 }, { id = "b", w = 1 }, { id = "zero", w = 0 } }
	local a = 0
	for _ = 1, 2000 do
		local e = r:PickWeighted(entries, function(e)
			return e.w
		end)
		expect(e.id ~= "zero").toBeTruthy()
		if e.id == "a" then
			a += 1
		end
	end
	expect(a).toBeGreaterThan(1650)
	expect(a).toBeLessThan(1950)
end)

test("hash is stable and order-sensitive", function()
	expect(SeededRandom.hash("modifier", 20000)).toBe(SeededRandom.hash("modifier", 20000))
	expect(SeededRandom.hash("ab", "c") ~= SeededRandom.hash("a", "bc")).toBeTruthy()
	expect(SeededRandom.hash("x") < 2 ^ 32).toBeTruthy()
end)

test("Fork streams are independent of later rolls on the parent", function()
	local a = SeededRandom.new(123)
	local fa = a:Fork("loot")
	local b = SeededRandom.new(123)
	local fb = b:Fork("loot")
	b:NextNumber() -- extra roll on parent b only
	expect(fa:NextNumber()).toBe(fb:NextNumber())
end)
