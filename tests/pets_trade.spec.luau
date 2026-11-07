-- Pets (levels, bonus, buying) and safe trading.
local Pets = requireShared(Shared.Logic.Pets)
local Trade = requireShared(Shared.Logic.Trade)
local PetsConfig = requireShared(Shared.Config.Pets)

test("pets: levels grow with escapes and boost the bonus, capped", function()
	expect(Pets.level(0)).toBe(1)
	expect(Pets.level(PetsConfig.XpPerLevel)).toBe(2)
	expect(Pets.level(10 ^ 6)).toBe(PetsConfig.MaxLevel)
	local b1 = Pets.bonus("BanditRaccoon", 0)
	local b10 = Pets.bonus("BanditRaccoon", 10 ^ 6)
	expect(b1.cash).toBeNear(0.05)
	expect(b10.cash).toBeNear(0.05 * (1 + PetsConfig.BonusPerLevel * (PetsConfig.MaxLevel - 1)))
	expect(b1.xp).toBe(0)
end)

test("pets: buy rules, give once, auto-equip, equip and level up", function()
	local s = Pets.new()
	expect((Pets.canBuy(s, "MiniBiscuit", 30, 99999))).toBeFalsy() -- earned only
	expect((Pets.canBuy(s, "BanditRaccoon", 5, 99999))).toBeFalsy() -- rank
	expect((Pets.canBuy(s, "SneakyRat", 1, 100))).toBeFalsy() -- cash
	expect((Pets.canBuy(s, "SneakyRat", 1, 99999))).toBeTruthy()
	expect(Pets.give(s, "SneakyRat")).toBeTruthy()
	expect(s.equipped).toBe("SneakyRat")
	expect(Pets.give(s, "SneakyRat")).toBeFalsy()
	expect((Pets.canBuy(s, "SneakyRat", 1, 99999))).toBeFalsy() -- already have it
	expect(Pets.equip(s, "AlleyCat")).toBeFalsy()
	local leveled = nil
	for _ = 1, PetsConfig.XpPerLevel do
		leveled = Pets.addXp(s, 1) or leveled
	end
	expect(leveled).toBe(2)
	expect(Pets.equippedBonus(s).cash > 0.02).toBeTruthy()
	expect(Pets.equip(s, "")).toBeTruthy()
	expect(Pets.equippedBonus(s).cash).toBe(0)
end)

test("every buyable pet costs something; untradeable pets are earned", function()
	for _, p in PetsConfig.List do
		if p.price then
			assert(p.price > 0, p.id)
		else
			assert(p.source, p.id .. " has no source")
		end
		assert((p.bonus.cash or 0) <= 0.1 and (p.bonus.xp or 0) <= 0.1, p.id .. ": bonus too big")
	end
end)

local function profile(trophies, pets)
	local p = { trophies = trophies, pets = Pets.new() }
	for _, id in pets do
		Pets.give(p.pets, id, 7)
	end
	return p
end

test("trade: offers validate ownership, tradeability and the item cap", function()
	local s = Trade.newSession()
	expect((Trade.setTrophy(s, "a", "GoldBar", 2, 1))).toBeFalsy() -- only own 1
	expect((Trade.setTrophy(s, "a", "RegisterCash", 1, 5))).toBeFalsy() -- commons aren't tradeable
	expect((Trade.setTrophy(s, "a", "GoldBar", 1, 1))).toBeTruthy()
	expect((Trade.setPet(s, "a", "GoldenFoxCub", true, true))).toBeFalsy() -- untradeable
	expect((Trade.setPet(s, "a", "SneakyRat", true, false))).toBeFalsy() -- don't own it
	expect((Trade.setTrophy(s, "b", "GoldBar", Trade.MaxItemsPerSide + 1, 99))).toBeFalsy()
end)

test("trade: any change un-readies; ready → countdown → confirm → execute", function()
	local s = Trade.newSession()
	Trade.setTrophy(s, "a", "GoldBar", 1, 1)
	s.ready.a = true
	Trade.setPet(s, "b", "SneakyRat", true, true)
	expect(s.ready.a).toBeFalsy() -- b changed their offer
	s.ready.a, s.ready.b = true, true
	expect(Trade.advance(s, 100)).toBe("countdown")
	expect(Trade.advance(s, 101)).toBe("wait")
	expect(Trade.advance(s, 100 + Trade.CountdownSeconds)).toBe("confirm")
	s.confirmed.a = true
	expect(Trade.advance(s, 200)).toBe("wait")
	s.confirmed.b = true
	expect(Trade.advance(s, 200)).toBe("execute")
	local pa = profile({ GoldBar = 1 }, {})
	local pb = profile({}, { "SneakyRat" })
	expect((Trade.execute(s, pa, pb))).toBeTruthy()
	expect(pa.trophies.GoldBar).toBe(nil)
	expect(pb.trophies.GoldBar).toBe(1)
	expect(pa.pets.owned.SneakyRat.xp).toBe(7) -- the pet keeps its level
	expect(pb.pets.owned.SneakyRat).toBe(nil)
	expect(pb.pets.equipped).toBe("")
end)

test("trade: nothing moves if an item vanished, or the pet's a duplicate; empty trades don't start", function()
	local s = Trade.newSession()
	Trade.setTrophy(s, "a", "GoldBar", 1, 1)
	Trade.setPet(s, "b", "SneakyRat", true, true)
	local pa = profile({}, {}) -- the gold bar is gone (collected elsewhere / sold)
	local pb = profile({}, { "SneakyRat" })
	expect((Trade.execute(s, pa, pb))).toBeFalsy()
	expect(pb.pets.owned.SneakyRat ~= nil).toBeTruthy()
	local dup = Trade.newSession()
	Trade.setPet(dup, "b", "SneakyRat", true, true)
	expect((Trade.execute(dup, profile({}, { "SneakyRat" }), profile({}, { "SneakyRat" })))).toBeFalsy()
	local empty = Trade.newSession()
	empty.ready.a, empty.ready.b = true, true
	expect(Trade.advance(empty, 0)).toBe("wait")
end)

test("trade: value warning, daily limit and cooldown", function()
	local s = Trade.newSession()
	Trade.setTrophy(s, "a", "MoonDiamond", 1, 1)
	Trade.setTrophy(s, "b", "GoldPen", 1, 1)
	expect(Trade.lopsided(s, "a")).toBeTruthy()
	expect(Trade.lopsided(s, "b")).toBeFalsy()
	local d = Trade.newDaily()
	expect((Trade.allowed(d, 10, 1000))).toBeTruthy()
	d.lastAt = 1000
	expect((Trade.allowed(d, 10, 1005))).toBeFalsy()
	d.count = Trade.TradesPerDay
	expect((Trade.allowed(d, 10, 2000))).toBeFalsy()
	expect((Trade.allowed(d, 11, 2000))).toBeTruthy() -- a new day
end)
