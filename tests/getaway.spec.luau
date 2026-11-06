-- M9: Getaway Chase course + replay, Hot Streak pot.
local Chase = requireShared(Shared.Logic.Chase)
local HotStreak = requireShared(Shared.Logic.HotStreak)
local ChaseConfig = requireShared(Shared.Config.Chase)
local Targets = requireShared(Shared.Config.Targets)

local function rowsOf(course)
	local rows = {}
	for _, e in course.events do
		rows[e.t] = rows[e.t] or {}
		table.insert(rows[e.t], e)
	end
	return rows
end

test("chase: same seed, same course; obstacles never block every lane", function()
	for seed = 1, 60 do
		local a = Chase.generate(seed, ChaseConfig)
		local b = Chase.generate(seed, ChaseConfig)
		expect(#a.events).toBe(#b.events)
		assert(#a.events >= 8, "course too empty")
		for t, row in rowsOf(a) do
			local blocked = {}
			for _, e in row do
				if e.kind == "Police" or e.kind == "Barrier" then
					blocked[e.lane] = true
				end
			end
			local free = 0
			for lane = 1, a.lanes do
				if not blocked[lane] then
					free += 1
				end
			end
			assert(free >= 1, "seed " .. seed .. " blocks every lane at " .. t)
			assert(t <= a.duration, "event after the end")
		end
	end
end)

-- a perfect driver: before every row, move to a free lane (preferring cash)
local function perfectInputs(course)
	local inputs = {}
	local times = {}
	local rows = rowsOf(course)
	for t in rows do
		table.insert(times, t)
	end
	table.sort(times)
	local lane = 2
	for _, t in times do
		local blocked, cashLane = {}, nil
		for _, e in rows[t] do
			if e.kind == "Police" or e.kind == "Barrier" then
				blocked[e.lane] = true
			elseif e.kind == "Cash" then
				cashLane = e.lane
			end
		end
		local want = cashLane or lane
		if blocked[want] then
			for l = 1, course.lanes do
				if not blocked[l] then
					want = l
					break
				end
			end
		end
		if want ~= lane then
			table.insert(inputs, { t = t - 0.3, lane = want })
			lane = want
		end
	end
	return inputs
end

test("chase: a perfect run never crashes and grabs every bag", function()
	local course = Chase.generate(7, ChaseConfig)
	local inputs = perfectInputs(course)
	expect((Chase.validInputs(course, inputs, ChaseConfig))).toBeTruthy()
	local r = Chase.simulate(course, inputs, ChaseConfig)
	expect(r.crashes).toBe(0)
	local cash = 0
	for _, e in course.events do
		if e.kind == "Cash" then
			cash += 1
		end
	end
	expect(r.bags).toBe(cash)
	expect(r.mult >= 1).toBeTruthy()
end)

test("chase: staying put crashes; ramps make you fly over trouble; Driver forgives one", function()
	local cfg = table.clone(ChaseConfig)
	local course = {
		duration = 10,
		lanes = 3,
		events = {
			{ t = 1, lane = 2, kind = "Police" },
			{ t = 2, lane = 2, kind = "Ramp" },
			{ t = 2.5, lane = 2, kind = "Barrier" }, -- in the air: no crash
			{ t = 2.8, lane = 2, kind = "Cash" }, -- grabbed mid-air
			{ t = 5, lane = 2, kind = "Barrier" },
		},
	}
	local r = Chase.simulate(course, {}, cfg)
	expect(r.crashes).toBe(2)
	expect(r.bags).toBe(1)
	expect(r.mult).toBeNear(1 + cfg.BagBonus - 2 * cfg.CrashSpill)
	local driver = Chase.simulate(course, {}, cfg, 1)
	expect(driver.mult).toBeNear(1 + cfg.BagBonus - cfg.CrashSpill)
	local dodge = Chase.simulate(course, { { t = 0.5, lane = 1 }, { t = 1.5, lane = 2 }, { t = 4, lane = 3 } }, cfg)
	expect(dodge.crashes).toBe(0)
end)

test("chase: impossible inputs are refused", function()
	local course = Chase.generate(3, ChaseConfig)
	expect((Chase.validInputs(course, "nope", ChaseConfig))).toBeFalsy()
	expect((Chase.validInputs(course, { { t = 2, lane = 1 }, { t = 1, lane = 3 } }, ChaseConfig))).toBeFalsy()
	expect((Chase.validInputs(course, { { t = 1, lane = 4 } }, ChaseConfig))).toBeFalsy()
	expect((Chase.validInputs(course, { { t = 1, lane = 1 }, { t = 1.01, lane = 2 } }, ChaseConfig))).toBeFalsy()
	expect((Chase.validInputs(course, { { t = 999, lane = 1 } }, ChaseConfig))).toBeFalsy()
	expect((Chase.validInputs(course, { { t = 0 / 0, lane = 1 } }, ChaseConfig))).toBeFalsy()
end)

test("chase: the multiplier stays within its limits", function()
	local cfg = table.clone(ChaseConfig)
	local events = {}
	for i = 1, 30 do
		table.insert(events, { t = i * 0.5, lane = 2, kind = "Police" })
	end
	local r = Chase.simulate({ duration = 20, lanes = 3, events = events }, {}, cfg)
	expect(r.mult).toBe(cfg.MinMult)
end)

test("hot streak: pot grows, multiplier grows, banking pays and empties", function()
	local s = HotStreak.new()
	expect(HotStreak.canContinue(s)).toBeFalsy()
	HotStreak.add(s, 1000, "CornerShop")
	expect(HotStreak.bankValue(s)).toBe(1000) -- ×1 for a single heist
	HotStreak.add(s, 1000, "JewelryStore")
	expect(HotStreak.bankValue(s)).toBe(2400) -- 2000 × 1.2
	expect(HotStreak.canContinue(s)).toBeTruthy()
	expect(HotStreak.bank(s)).toBe(2400)
	expect(s.pot).toBe(0)
	expect(s.count).toBe(0)
	expect(HotStreak.bank(s)).toBe(0)
end)

test("hot streak: full after MaxChain; busted keeps half with no multiplier", function()
	local s = HotStreak.new()
	for _ = 1, HotStreak.MaxChain do
		HotStreak.add(s, 100, "CornerShop")
	end
	expect(HotStreak.canContinue(s)).toBeFalsy()
	local kept, lost = HotStreak.fail(s)
	expect(kept + lost).toBe(100 * HotStreak.MaxChain)
	expect(kept).toBe(math.floor(100 * HotStreak.MaxChain * HotStreak.FailKeep + 0.5))
	expect(s.pot).toBe(0)
end)

test("hot streak: next target is unlocked, normal and different when possible", function()
	local first = function(list)
		table.sort(list)
		return list[1]
	end
	expect(HotStreak.nextTarget(Targets.List, 1, "CornerShop", first)).toBe("CornerShop") -- only one unlocked
	local nextAt5 = HotStreak.nextTarget(Targets.List, 5, "CornerShop", first)
	expect(nextAt5).toBe("JewelryStore")
	for _ = 1, 20 do
		local id = HotStreak.nextTarget(Targets.List, 30, "Bank", function(list)
			return list[math.random(1, #list)]
		end)
		local t = Targets.ById[id]
		assert(t and not t.eventOnly and id ~= "Bank", "bad chain target " .. tostring(id))
	end
end)
