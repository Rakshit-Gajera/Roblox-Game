local Scaling = requireShared(Shared.Logic.Scaling)

test("solo keeps the target's guards", function()
	local s = Scaling.forParty(1, { "Snooze" })
	expect(s.guardTypes).toEqual({ "Snooze" })
	expect(s.lootMult).toBe(1)
end)

test("bigger parties get more guards and loot", function()
	local base = { "SergeantSharp", "DonutDave" }
	local prevGuards, prevLoot = 0, 0
	for size = 1, 4 do
		local s = Scaling.forParty(size, base)
		expect(#s.guardTypes >= prevGuards).toBeTruthy()
		expect(s.lootMult).toBeGreaterThan(prevLoot)
		prevGuards, prevLoot = #s.guardTypes, s.lootMult
	end
	expect(prevGuards).toBe(4)
end)

test("extra guards repeat the list in order", function()
	local s = Scaling.forParty(4, { "A", "B" })
	expect(s.guardTypes).toEqual({ "A", "B", "A", "B" })
end)

test("party size is clamped to 1..4", function()
	expect(Scaling.forParty(0, { "A" }).partySize).toBe(1)
	expect(Scaling.forParty(12, { "A" }).partySize).toBe(4)
end)

test("modifier guard multiplier (Double Trouble)", function()
	expect(#Scaling.forParty(1, { "A" }, 2).guardTypes).toBe(2)
end)

test("no guards stays no guards", function()
	expect(#Scaling.forParty(3, {}).guardTypes).toBe(0)
end)
