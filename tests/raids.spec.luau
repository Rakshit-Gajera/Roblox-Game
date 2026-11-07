-- M11: Hideout Raids — defenses, overflow cap, matchmaking checks, lease and shield.
local Raids = requireShared(Shared.Logic.Raids)
local RaidsConfig = requireShared(Shared.Config.Raids)
local Guards = requireShared(Shared.Config.Guards)

local SLOTS =
	{ door1 = "door", door2 = "door", floor1 = "floor", post1 = "post", post2 = "post", post3 = "post", post4 = "post" }

local function snap(over)
	local s = {
		userId = 2,
		name = "Ben",
		rank = 12,
		storage = 5000,
		rate = 100,
		capacity = 8000,
		at = 1000,
		defense = {},
		shieldUntil = 0,
		leaseUntil = 0,
		leaseBy = 0,
		crewId = "",
	}
	for k, v in over or {} do
		s[k] = v
	end
	return s
end

test("defenses: buy rules, slot kinds, owned counts and the guard post cap", function()
	local s = Raids.new()
	expect((Raids.canBuy(s, "LaserGrid", 7, 99999))).toBeFalsy() -- rank
	expect((Raids.canBuy(s, "LaserGrid", 8, 10))).toBeFalsy() -- cash
	expect((Raids.canBuy(s, "LaserGrid", 8, 99999))).toBeTruthy()
	expect((Raids.place(s, "door1", "LaserGrid", SLOTS))).toBeFalsy() -- not owned
	s.owned.LaserGrid = 1
	expect((Raids.place(s, "floor1", "LaserGrid", SLOTS))).toBeFalsy() -- lasers are doors only
	expect((Raids.place(s, "door1", "LaserGrid", SLOTS))).toBeTruthy()
	expect((Raids.place(s, "door2", "LaserGrid", SLOTS))).toBeFalsy() -- only own one
	expect((Raids.place(s, "door1", "LaserGrid", SLOTS))).toBeTruthy() -- same slot again is fine
	s.owned.DavePost = 4
	for i = 1, RaidsConfig.MaxPosts do
		expect((Raids.place(s, "post" .. i, "DavePost", SLOTS))).toBeTruthy()
	end
	expect((Raids.place(s, "post4", "DavePost", SLOTS))).toBeFalsy()
	expect((Raids.place(s, "door1", "", SLOTS))).toBeTruthy()
	expect(s.defense.door1).toBe(nil)
end)

test("defense from a snapshot is cleaned", function()
	local d =
		Raids.cleanDefense({ door1 = "LaserGrid", floor1 = "LaserGrid", nope = "AlarmMat", post1 = "Hacker" }, SLOTS)
	expect(d.door1).toBe("LaserGrid")
	expect(d.floor1).toBe(nil)
	expect(d.nope).toBe(nil)
	expect(d.post1).toBe(nil)
	expect(next(Raids.cleanDefense("junk", SLOTS))).toBe(nil)
end)

test("overflow: 20% of uncollected, capped; storage keeps filling to capacity", function()
	expect(Raids.overflow(1000)).toBe(200)
	expect(Raids.overflow(10 ^ 7)).toBe(RaidsConfig.MaxTake)
	expect(Raids.overflow(-5)).toBe(0)
	local s = snap()
	expect(Raids.storageNow(s, 1000 + 3600)).toBe(5100)
	expect(Raids.storageNow(s, 1000 + 3600 * 999)).toBe(8000)
end)

test("can raid: self, rank, crew, shield, lease, gap, too little", function()
	local now = 5000
	expect((Raids.canRaid(snap(), now, 1, 12, ""))).toBeTruthy()
	expect((Raids.canRaid(snap(), now, 2, 12, ""))).toBeFalsy()
	expect((Raids.canRaid(snap({ rank = 3 }), now, 1, 12, ""))).toBeFalsy()
	expect((Raids.canRaid(snap({ crewId = "c1" }), now, 1, 12, "c1"))).toBeFalsy()
	expect((Raids.canRaid(snap({ shieldUntil = now + 1 }), now, 1, 12, ""))).toBeFalsy()
	expect((Raids.canRaid(snap({ leaseUntil = now + 60, leaseBy = 9 }), now, 1, 12, ""))).toBeFalsy()
	expect((Raids.canRaid(snap(), now, 1, 30, ""))).toBeFalsy() -- rank gap
	expect((Raids.canRaid(snap(), now, 1, 30, "", true))).toBeTruthy() -- revenge ignores the gap
	expect((Raids.canRaid(snap({ storage = 100, rate = 0 }), now, 1, 12, ""))).toBeFalsy()
end)

test("claim locks the vault; finish shields it and removes what was stolen", function()
	local s = snap()
	local take = Raids.claim(s, 1, 1000)
	expect(take).toBe(1000)
	expect((Raids.canRaid(s, 1001, 3, 12, ""))).toBeFalsy() -- locked for others
	Raids.finish(s, 1000, take)
	expect(s.storage).toBe(4000)
	expect(s.leaseUntil).toBe(0)
	expect(s.shieldUntil).toBe(1000 + RaidsConfig.ShieldHours * 3600)
	expect((Raids.canRaid(s, 2000, 3, 12, ""))).toBeFalsy() -- shielded
end)

test("defender never loses more than is in storage, and never wallet cash", function()
	local left, lost = Raids.applyLoss(300, 1000)
	expect(left).toBe(0)
	expect(lost).toBe(300)
	left, lost = Raids.applyLoss(5000, 1000)
	expect(left).toBe(4000)
	expect(lost).toBe(1000)
end)

test("raid log keeps the newest entries", function()
	local s = Raids.new()
	for i = 1, RaidsConfig.LogSize + 5 do
		Raids.addLog(s, { at = i, userId = i, name = "P" .. i, text = "", revenge = true, outgoing = false })
	end
	expect(#s.log).toBe(RaidsConfig.LogSize)
	expect(s.log[1].at).toBe(RaidsConfig.LogSize + 5)
end)

test("every guard post uses a real guard; Copycats defense is valid", function()
	for _, d in RaidsConfig.Defenses do
		if d.kind == "Post" then
			assert(d.guard and Guards[d.guard], d.id .. ": bad guard")
		end
	end
	local clean = Raids.cleanDefense(RaidsConfig.Copycats.defense, SLOTS)
	local n = 0
	for _ in clean do
		n += 1
	end
	expect(n).toBe(3)
	expect(Raids.copycatsTake(10) > Raids.copycatsTake(1)).toBeTruthy()
end)
