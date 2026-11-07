-- M10: Heist Pass tiers, rewards, story chapters, season dates.
local SeasonPass = requireShared(Shared.Logic.SeasonPass)
local Season = requireShared(Shared.Config.Season)
local Cosmetics = requireShared(Shared.Config.Cosmetics)
local Targets = requireShared(Shared.Config.Targets)
local TimeKeys = requireShared(Shared.Util.TimeKeys)

local def = Season.Seasons[Season.Current]
local function t(s)
	return TimeKeys.parseUtc(s)
end

test("season dates and weekly chapter unlocks", function()
	expect(SeasonPass.isActive(def, t("2026-11-19"))).toBeFalsy()
	expect(SeasonPass.isActive(def, t(def.starts))).toBeTruthy()
	expect(SeasonPass.isActive(def, t(def.ends))).toBeFalsy()
	expect(SeasonPass.isActive(def, t("2020-01-01"), true)).toBeTruthy() -- Studio preview
	local start = t(def.starts)
	expect(SeasonPass.unlockedChapters(def, start - 10)).toBe(0)
	expect(SeasonPass.unlockedChapters(def, start)).toBe(1)
	expect(SeasonPass.unlockedChapters(def, start + 7 * 86400)).toBe(2)
	expect(SeasonPass.unlockedChapters(def, start + 300 * 86400)).toBe(#def.chapters)
	expect(SeasonPass.unlockedChapters(def, 0, true)).toBe(#def.chapters)
end)

test("pass XP reaches tiers; free rewards pay once; capped at the last tier", function()
	local s = SeasonPass.new("S1")
	local reached = SeasonPass.addXp(s, def.passXpPerTier * 2 + 10, def)
	expect(#reached).toBe(2)
	local free = SeasonPass.takeFree(s, def)
	expect(#free).toBe(2)
	expect(#SeasonPass.takeFree(s, def)).toBe(0)
	SeasonPass.addXp(s, def.passXpPerTier * 999, def)
	expect(SeasonPass.tier(s.xp, def)).toBe(def.passTiers)
	expect(#SeasonPass.takeFree(s, def)).toBe(def.passTiers - 2)
end)

test("premium rewards: only tiers that have one, and buying late pays all reached tiers", function()
	local s = SeasonPass.new("S1")
	SeasonPass.addXp(s, def.passXpPerTier * 12, def)
	local got = SeasonPass.takePremium(s, def, Season.Premium)
	expect(#got).toBe(3) -- tiers 1, 5, 10
	expect(#SeasonPass.takePremium(s, def, Season.Premium)).toBe(0)
end)

test("every reward points at real cosmetics; premium is cosmetic-only", function()
	for tier = 1, def.passTiers do
		local r = Season.FreeReward(tier)
		assert(r.cash and r.cash > 0, "free tier " .. tier .. " pays nothing")
		if r.cosmetic then
			assert(Cosmetics.ById[r.cosmetic], "unknown cosmetic " .. r.cosmetic)
		end
		local p = Season.Premium[tier]
		if p then
			assert(
				p.cash == nil and p.xp == nil and p.safeKeys == nil and p.charges == nil,
				"premium tier " .. tier .. " gives power"
			)
			if p.cosmetic then
				local c = Cosmetics.ById[p.cosmetic]
				assert(c and c.premium, "premium cosmetic missing or not marked premium: " .. p.cosmetic)
			end
		end
	end
end)

test("story: contracts count only at their target; chapters finish when all are done", function()
	local s = SeasonPass.new("S1")
	local chapters = def.chapters
	local c1 = chapters[1]
	local doneC, doneCh = SeasonPass.applyStory(s, chapters, 1, { escapes = 1, stars = 3 }, "JewelryStore")
	expect(#doneC).toBe(0) -- C1a needs the Corner Shop
	expect(s.progress.C1b).toBe(3)
	doneC, doneCh = SeasonPass.applyStory(s, chapters, 1, { escapes = 1, stars = 3 }, "CornerShop")
	expect(#doneC).toBe(2)
	expect(#doneCh).toBe(1)
	expect(doneCh[1].id).toBe(c1.id)
	-- chapter 2 is locked until unlocked
	SeasonPass.applyStory(s, chapters, 1, { donuts = 5 }, "CornerShop")
	expect(s.progress.C2b).toBe(nil)
end)

test("copycats show up while their story contract is open", function()
	local s = SeasonPass.new("S1")
	expect(SeasonPass.copycatsAt(s, def.chapters, 2, "CornerShop")).toBeTruthy()
	expect(SeasonPass.copycatsAt(s, def.chapters, 1, "CornerShop")).toBeFalsy() -- chapter 2 not open
	s.done.C2a = true
	expect(SeasonPass.copycatsAt(s, def.chapters, 2, "CornerShop")).toBeFalsy()
end)

test("a new season resets the pass", function()
	local s = SeasonPass.new("S1")
	s.xp = 5000
	expect(SeasonPass.ensure(s, "S1")).toBeFalsy()
	expect(SeasonPass.ensure(s, "S2")).toBeTruthy()
	expect(s.xp).toBe(0)
	expect(s.id).toBe("S2")
end)

test("story targets exist; the reskin target is seasonal", function()
	for _, ch in def.chapters do
		assert(#ch.contracts >= 2 and #ch.contracts <= 3, ch.id .. ": 2–3 contracts per chapter")
		assert(#ch.intro > 0, ch.id .. ": no intro scene")
		for _, c in ch.contracts do
			if c.targetId then
				assert(Targets.ById[c.targetId], c.id .. ": unknown target " .. c.targetId)
			end
		end
	end
	local vault = Targets.ById[def.reskinTarget]
	expect(vault.season).toBe(def.id)
end)
