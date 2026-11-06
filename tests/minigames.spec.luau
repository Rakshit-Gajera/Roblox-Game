-- Hack (wires) and SafeCrack (dial): honest answers pass, cheats fail.
local Hack = requireShared(Shared.Minigames.Hack)
local SafeCrack = requireShared(Shared.Minigames.SafeCrack)

local function honestHack(ch)
	local answer, t = {}, 0
	for slot = 1, ch.pairs do
		t += 0.6
		table.insert(answer, { ch.rightOrder[slot], slot, t })
	end
	return answer, t
end

test("hack: deterministic and never pre-solved", function()
	for seed = 1, 200 do
		local a = Hack.generate("Hack", seed, { pairs = 4, timeLimit = 14 })
		expect(a).toEqual(Hack.generate("Hack", seed, { pairs = 4, timeLimit = 14 }))
		local identity = true
		for i = 1, 4 do
			if a.rightOrder[i] ~= i then
				identity = false
			end
		end
		expect(identity).toBeFalsy()
	end
end)

test("hack: an honest solve validates", function()
	local ch = Hack.generate("Hack", 99, { pairs = 4, timeLimit = 14 })
	local answer, total = honestHack(ch)
	local ok, why = Hack.validate(ch, answer, total + 0.2)
	expect(ok).toBeTruthy()
	expect(why).toBe("ok")
end)

test("hack: wrong wires, duplicates, speed and time cheats fail", function()
	local ch = Hack.generate("Hack", 5, { pairs = 4, timeLimit = 14 })
	local answer, total = honestHack(ch)
	-- swap two answers' right slots → wrong wires
	local wrong = table.clone(answer)
	wrong[1] = { answer[1][1], answer[2][2], answer[1][3] }
	expect((Hack.validate(ch, wrong, total + 1))).toBeFalsy()
	-- duplicate
	local dup = table.clone(answer)
	dup[2] = { answer[1][1], answer[1][2], answer[2][3] }
	expect((Hack.validate(ch, dup, total + 1))).toBeFalsy()
	-- too fast
	local fast = {}
	for i, e in answer do
		fast[i] = { e[1], e[2], i * 0.05 }
	end
	expect((Hack.validate(ch, fast, 10))).toBeFalsy()
	-- claimed more time than passed
	expect((Hack.validate(ch, answer, total - 1))).toBeFalsy()
	-- junk
	expect((Hack.validate(ch, "nope" :: any, 10))).toBeFalsy()
	expect((Hack.validate(ch, { 1, 2, 3, 4 } :: any, 10))).toBeFalsy()
end)

test("safecrack: combination is deterministic and spread out", function()
	for seed = 1, 200 do
		local ch = SafeCrack.generate("SafeCrack", seed, { numbers = 3, timeLimit = 20 })
		expect(ch).toEqual(SafeCrack.generate("SafeCrack", seed, { numbers = 3, timeLimit = 20 }))
		local last = 0
		for _, n in ch.combination do
			expect(n >= 0 and n <= 99).toBeTruthy()
			expect(SafeCrack.dialDiff(n, last) >= 25).toBeTruthy()
			last = n
		end
	end
end)

test("safecrack: dial wraps around", function()
	expect(SafeCrack.dialDiff(98, 2)).toBe(4)
	expect(SafeCrack.dialDiff(2, 98)).toBe(4)
	expect(SafeCrack.dialDiff(50, 50)).toBe(0)
end)

test("safecrack: honest solve passes, wrong numbers and speed cheats fail", function()
	local ch = SafeCrack.generate("SafeCrack", 77, { numbers = 3, timeLimit = 20, tolerance = 4 })
	local honest = {}
	for i, n in ch.combination do
		honest[i] = { (n + 3) % 100, i * 1.5 } -- within tolerance
	end
	local ok, why = SafeCrack.validate(ch, honest, 5)
	expect(ok).toBeTruthy()
	expect(why).toBe("ok")

	local off = table.clone(honest)
	off[2] = { (ch.combination[2] + 10) % 100, 3 }
	expect((SafeCrack.validate(ch, off, 5))).toBeFalsy()

	local fast = {}
	for i, n in ch.combination do
		fast[i] = { n, i * 0.1 }
	end
	expect((SafeCrack.validate(ch, fast, 5))).toBeFalsy()
	expect((SafeCrack.validate(ch, honest, 2))).toBeFalsy()
	expect((SafeCrack.validate(ch, nil :: any, 5))).toBeFalsy()
end)
