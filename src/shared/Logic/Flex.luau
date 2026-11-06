--!strict
--[[
	Flex — collections, achievements, pity, weekly tiers and codes (prompt §7, §9, §10).
	Pure and tested (tests/flex.spec.luau). Servers apply these to the saved profile.
]]

local Collections = require(script.Parent.Parent.Config.Collections)
local Achievements = require(script.Parent.Parent.Config.Achievements)
local Community = require(script.Parent.Parent.Config.Community)
local Loot = require(script.Parent.Parent.Config.Loot)
local TimeKeys = require(script.Parent.Parent.Util.TimeKeys)

local Flex = {}

-- ── Loot Catalog and sets ───────────────────────────────────────────────

--- Record items you got out. Returns the ids seen for the very first time.
function Flex.recordItems(catalog: { [string]: number }, itemIds: { string }): { string }
	local fresh = {}
	for _, id in itemIds do
		if Loot.ById[id] then
			if not catalog[id] then
				table.insert(fresh, id)
			end
			catalog[id] = (catalog[id] or 0) + 1
		end
	end
	return fresh
end

function Flex.setProgress(catalog: { [string]: number }, set: Collections.SetDef): (number, number)
	local have = 0
	for _, id in set.items do
		if (catalog[id] or 0) > 0 then
			have += 1
		end
	end
	return have, #set.items
end

--- Sets that are complete now but weren't marked complete before.
function Flex.newlyCompletedSets(
	catalog: { [string]: number },
	completed: { [string]: boolean }
): { Collections.SetDef }
	local out = {}
	for _, set in Collections.Sets do
		local have, total = Flex.setProgress(catalog, set)
		if not completed[set.id] and have == total then
			table.insert(out, set)
		end
	end
	return out
end

function Flex.collectionBonus(completed: { [string]: boolean }): number
	local n = 0
	for _ in completed do
		n += 1
	end
	return math.min(Collections.BonusCap, n * Collections.BonusPerSet)
end

-- ── achievements ────────────────────────────────────────────────────────

--- The numbers achievements check, taken from a profile.
function Flex.achievementValues(p: any): { [string]: number }
	local mythics = 0
	for id, n in p.catalog or {} do
		local item = Loot.ById[id]
		if item and item.rarity == "Mythic" then
			mythics += n
		end
	end
	local sets = 0
	for _ in p.sets or {} do
		sets += 1
	end
	local st = p.stats or {}
	return {
		escapes = st.escapes or 0,
		ghostRuns = st.ghostRuns or 0,
		untouchableRuns = st.untouchableRuns or 0,
		closeCalls = st.closeCalls or 0,
		crewHeists = st.crewHeists or 0,
		cashEarned = st.cashEarned or 0,
		mythics = mythics,
		setsCompleted = sets,
		bestStreak = if p.daily then p.daily.bestStreak else 0,
		rank = p.rank or 1,
	}
end

--- Achievements reached now that weren't earned before.
function Flex.newAchievements(
	earned: { [string]: number },
	values: { [string]: number }
): { Achievements.AchievementDef }
	local out = {}
	for _, a in Achievements.List do
		if not earned[a.id] and (values[a.stat] or 0) >= a.atLeast then
			table.insert(out, a)
		end
	end
	return out
end

-- ── pity system ─────────────────────────────────────────────────────────

--- Should this heist guarantee a Rare-or-better item?
function Flex.pityActive(counter: number): boolean
	return counter >= Community.PityHeists
end

--- Counter after a heist: back to 0 when you got something Rare+, else +1.
function Flex.pityAfter(counter: number, gotRare: boolean): number
	return if gotRare then 0 else counter + 1
end

-- ── weekly competition ──────────────────────────────────────────────────

export type Weekly = { week: string, loot: number, tier: string }

--- New ISO week? Start over (returns true if it reset).
function Flex.weeklyRoll(w: Weekly, now: number): boolean
	local key = TimeKeys.weekKey(now)
	if w.week == key then
		return false
	end
	w.week = key
	w.loot = 0
	w.tier = ""
	return true
end

--- Add this week's secured loot. Returns tiers newly passed (in order).
function Flex.weeklyAdd(w: Weekly, amount: number): { any }
	local passed = {}
	local before = w.loot
	w.loot += math.max(0, amount)
	for _, t in Community.WeeklyTiers do
		if before < t.score and w.loot >= t.score then
			table.insert(passed, t)
			w.tier = t.name
		end
	end
	return passed
end

--- The next tier to reach (for the UI), or nil at Diamond.
function Flex.nextTier(w: Weekly): any?
	for _, t in Community.WeeklyTiers do
		if w.loot < t.score then
			return t
		end
	end
	return nil
end

-- ── codes ───────────────────────────────────────────────────────────────

--- Check a code. Returns the code's entry (and its canonical text) or nil and a reason.
function Flex.redeem(codes: { any }, input: string, now: number, redeemed: { [string]: boolean }): (any?, string)
	local cleaned = string.upper((string.gsub(input, "%s", "")))
	if #cleaned == 0 or #cleaned > 30 then
		return nil, "Type a code first."
	end
	for _, entry in codes do
		if string.upper(entry.code) == cleaned then
			if redeemed[cleaned] then
				return nil, "You already used that code."
			end
			local expires = TimeKeys.parseUtc(entry.expires)
			if expires and now > expires then
				return nil, "That code has expired."
			end
			return entry, cleaned
		end
	end
	return nil, "That code doesn't exist."
end

return Flex
