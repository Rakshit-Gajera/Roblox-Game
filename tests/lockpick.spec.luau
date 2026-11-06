local Lockpick = requireShared(Shared.Minigames.Lockpick)

local OPTS = { pins = 3, timeLimit = 10 }

-- What a perfect (honest) player would send: the first moment each pin lines up.
local function perfectHits(ch)
	local hits, now = {}, 0
	for _, pin in ch.pins do
		local delta = ((pin.target - pin.startAngle) * pin.dir) % 360
		local tLocal = delta / pin.speed
		while tLocal < ch.minPinTime do
			tLocal += 360 / pin.speed
		end
		now += tLocal
		table.insert(hits, now)
	end
	return hits, now
end

test("generation is deterministic from the seed", function()
	local a = Lockpick.generate("Jailbreak", 777, OPTS)
	local b = Lockpick.generate("Jailbreak", 777, OPTS)
	expect(a).toEqual(b)
	expect(#a.pins).toBe(3)
end)

test("pins never start inside the sweet spot", function()
	for seed = 1, 200 do
		local ch = Lockpick.generate("Jailbreak", seed, OPTS)
		for i = 1, #ch.pins do
			expect(Lockpick.isHit(ch, i, 0)).toBeFalsy()
		end
	end
end)

test("an honest perfect run validates", function()
	for seed = 1, 50 do
		local ch = Lockpick.generate("Jailbreak", seed, OPTS)
		local hits, total = perfectHits(ch)
		local ok, why = Lockpick.validate(ch, hits, total + 0.1)
		expect(ok).toBeTruthy()
		expect(why).toBe("ok")
	end
end)

test("a cheater sending made-up times fails", function()
	local ch = Lockpick.generate("Jailbreak", 4242, OPTS)
	local hits, total = perfectHits(ch)
	local fake = { hits[1] + 0.12, hits[2] + 0.12 + 0.4, hits[3] + 0.9 } -- way off the sweet spots
	local ok = Lockpick.validate(ch, fake, total + 2)
	expect(ok).toBeFalsy()
end)

test("claiming more time than really passed fails", function()
	local ch = Lockpick.generate("Jailbreak", 9, OPTS)
	local hits, total = perfectHits(ch)
	local ok, why = Lockpick.validate(ch, hits, total - 1)
	expect(ok).toBeFalsy()
	expect(why).toBe("claimed more time than passed")
end)

test("wrong shapes are rejected", function()
	local ch = Lockpick.generate("Jailbreak", 9, OPTS)
	expect((Lockpick.validate(ch, { 1, 2 }, 99))).toBeFalsy()
	expect((Lockpick.validate(ch, { 1, 2, 0 / 0 }, 99))).toBeFalsy()
	expect((Lockpick.validate(ch, { "a", "b", "c" } :: any, 99))).toBeFalsy()
	expect((Lockpick.validate(ch, "hi" :: any, 99))).toBeFalsy()
end)

test("angleDiff wraps around 360", function()
	expect(Lockpick.angleDiff(350, 10)).toBeNear(20)
	expect(Lockpick.angleDiff(10, 350)).toBeNear(20)
	expect(Lockpick.angleDiff(-90, 270)).toBeNear(0)
end)
