--!strict
--[[
	Progression — XP, ranks, rest bonus, mastery, upgrades, loadout (prompt §7).
	All the rules in one pure module so the server, the client UI and the pacing simulation
	agree. Tested in tests/progression.spec.luau; pacing in tests/PacingSim.luau.
]]

local Economy = require(script.Parent.Parent.Config.Economy)
local Ranks = require(script.Parent.Parent.Config.Ranks)
local Upgrades = require(script.Parent.Parent.Config.Upgrades)
local Gadgets = require(script.Parent.Parent.Config.Gadgets)
local Mastery = require(script.Parent.Parent.Config.Mastery)
local Targets = require(script.Parent.Parent.Config.Targets)
local Specialties = require(script.Parent.Parent.Config.Specialties)

local Progression = {}

-- ── XP and ranks ────────────────────────────────────────────────────────

export type HeistXpInput = { escaped: boolean, stars: number, cashEarned: number }

--- Base XP for one heist (before rest bonus and friend bonus).
function Progression.heistXp(r: HeistXpInput): number
	local x = Economy.Xp
	local xp = x.PerHeistCompleted + x.PerStar * r.stars + x.PerCashEarned * r.cashEarned
	if not r.escaped then
		xp *= x.FailedHeistRatio
	end
	return math.floor(xp + 0.5)
end

--- Add XP; ranks up as many times as it can (capped at MaxRank). Returns the list of new ranks.
function Progression.addXp(state: { rank: number, xp: number }, amount: number): { number }
	local ups = {}
	state.xp += math.max(0, amount)
	while state.rank < Ranks.MaxRank do
		local need = Ranks.get(state.rank).xpToNext
		if state.xp < need then
			break
		end
		state.xp -= need
		state.rank += 1
		table.insert(ups, state.rank)
	end
	if state.rank >= Ranks.MaxRank then
		state.xp = 0 -- at max rank XP stops; "Go Legendary" (Infamy) resets the rank
	end
	return ups
end

--- Every unlock id from ranks (fromRank, toRank].
function Progression.unlocksBetween(fromRank: number, toRank: number): { string }
	local out = {}
	for r = fromRank + 1, toRank do
		for _, u in Ranks.get(r).unlocks do
			table.insert(out, u)
		end
	end
	return out
end

--- Turn an unlock id ("Gadget:Donut", "Target:JewelryStore", ...) into words for the UI.
function Progression.describeUnlock(id: string): string
	local kind, value = string.match(id, "^(%w+):(.+)$")
	if kind == "Gadget" and value then
		local g = Gadgets.ById[value]
		return if g then g.icon .. " " .. g.name .. " gadget" .. (if g.ready then "" else " (coming soon)") else value
	elseif kind == "Target" and value then
		local t = Targets.ById[value]
		return "New target: "
			.. (if t then t.displayName else value)
			.. (if t and not t.enabled then " (coming soon)" else "")
	elseif kind == "LoadoutSlot" then
		return "Gadget slot #" .. tostring(value)
	elseif kind == "Upgrade" then
		return "Upgrade shop"
	elseif kind == "Specialty" then
		return "Specialties (coming with co-op)"
	elseif kind == "Prestige" then
		return "Go Legendary (Infamy)"
	elseif kind == "Pet" and value then
		return "New pet: " .. (string.gsub(value, "(%l)(%u)", "%1 %2"))
	elseif kind == "Cosmetic" and value then
		return "Cosmetic: " .. (string.gsub(value, "(%l)(%u)", "%1 %2"))
	end
	return id
end

--- The next rank that unlocks something, and what (for the Next Up panel).
function Progression.nextUnlock(rank: number): (number?, { string })
	for r = rank + 1, Ranks.MaxRank do
		local unlocks = Ranks.get(r).unlocks
		if #unlocks > 0 then
			return r, unlocks
		end
	end
	return nil, {}
end

-- ── rest bonus ──────────────────────────────────────────────────────────

export type Rest = { bonus: number, heistsLeft: number, lastSeen: number }

--- Called when a player joins: time away builds up a bonus (never a penalty).
function Progression.restOnJoin(rest: Rest, now: number)
	local hours = math.max(0, now - rest.lastSeen) / 3600
	local gained = hours * Economy.Xp.RestBonusPerOfflineHour
	if gained >= 0.01 then
		rest.bonus = math.min(Economy.Xp.RestBonusMax, rest.bonus + gained)
		rest.heistsLeft = Economy.Xp.RestBonusHeists
	end
	rest.lastSeen = now
end

--- XP after the rest bonus; uses up one rested heist. Returns xp and the bonus that applied.
function Progression.applyRest(rest: Rest, baseXp: number): (number, number)
	if rest.heistsLeft <= 0 or rest.bonus <= 0 then
		return baseXp, 0
	end
	local bonus = rest.bonus
	rest.heistsLeft -= 1
	if rest.heistsLeft <= 0 then
		rest.bonus = 0
	end
	return math.floor(baseXp * (1 + bonus) + 0.5), bonus
end

-- ── mastery ─────────────────────────────────────────────────────────────

--- Tier index (0 = none yet) for a star total, plus the next tier (or nil at Platinum).
function Progression.masteryTier(stars: number): (number, Mastery.Tier?, Mastery.Tier?)
	local index, current, nextTier = 0, nil, nil
	for i, tier in Mastery.Tiers do
		if stars >= tier.stars then
			index, current = i, tier
		elseif not nextTier then
			nextTier = tier
		end
	end
	return index, current, nextTier
end

-- ── upgrades ────────────────────────────────────────────────────────────

--- Price of the next level, or nil if maxed / unknown.
function Progression.upgradeCost(id: string, level: number): number?
	local def = Upgrades.ById[id]
	if not def then
		return nil
	end
	return def.costs[level + 1]
end

export type PlayerStats = {
	speedMult: number,
	bagCapacityBonus: number,
	noiseMult: number,
	assist: number, -- 0..1: how much easier mini-games are (Steady Hands)
	-- specialty effects (prompt §5)
	specialty: string?,
	hackAssist: number,
	lockAssist: number,
	camerasOffBonus: number,
	escapeBonus: number,
	vanReach: number,
	chaseForgive: number, -- Getaway Chase crashes that spill nothing (Driver)
	slowdownMult: number,
	throwMult: number,
	suspicionMult: number,
}

function Progression.stats(levels: { [string]: number }, specialty: string?): PlayerStats
	local function lvl(id: string): number
		return math.max(0, levels[id] or 0)
	end
	local spec = specialty and Specialties.ById[specialty]
	local e: { [string]: number } = if spec then spec.effects else {}
	return {
		speedMult = 1 + Upgrades.ById.Speed.perLevel * lvl("Speed"),
		bagCapacityBonus = Upgrades.ById.Capacity.perLevel * lvl("Capacity"),
		noiseMult = math.max(0.3, 1 - Upgrades.ById.Quiet.perLevel * lvl("Quiet")) * (e.noiseMult or 1),
		assist = Upgrades.ById.Assist.perLevel * lvl("Assist"),
		specialty = if spec then spec.id else nil,
		hackAssist = e.hackAssist or 0,
		lockAssist = e.lockAssist or 0,
		camerasOffBonus = e.camerasOffBonus or 0,
		escapeBonus = e.escapeBonus or 0,
		vanReach = e.vanReach or 0,
		chaseForgive = e.chaseForgive or 0,
		slowdownMult = e.slowdownMult or 1,
		throwMult = e.throwMult or 1,
		suspicionMult = e.suspicionMult or 1,
	}
end

--- Total mini-game help for one kind: Steady Hands + the matching specialty.
function Progression.minigameAssist(kind: string, stats: PlayerStats): number
	local extra = 0
	if kind == "Hack" then
		extra = stats.hackAssist
	elseif kind == "Lockpick" or kind == "Jailbreak" or kind == "SafeCrack" then
		extra = stats.lockAssist
	end
	return stats.assist + extra
end

--- Can this player pick a specialty yet?
function Progression.canChooseSpecialty(rank: number, id: string): boolean
	return rank >= Specialties.UnlockRank and Specialties.ById[id] ~= nil
end

--- Mini-game options made easier by the Steady Hands upgrade: more time, bigger sweet spots.
function Progression.assistOptions(kind: string, options: { [string]: any }, assist: number): { [string]: any }
	local out = table.clone(options)
	if assist <= 0 then
		return out
	end
	out.timeLimit = (options.timeLimit or 10) * (1 + assist)
	if kind == "Lockpick" or kind == "Jailbreak" then
		out.tolerance = (options.tolerance or 22) * (1 + assist)
	elseif kind == "SafeCrack" then
		out.tolerance = (options.tolerance or 4) + math.floor(assist * 10 + 0.5) / 2
	end
	return out
end

-- ── gadgets and loadout ─────────────────────────────────────────────────

--- How many loadout slots a rank has (2 → 4).
function Progression.loadoutSlots(rank: number): number
	local slots = Gadgets.BaseLoadoutSlots
	for r = 1, math.min(rank, Ranks.MaxRank) do
		for _, u in Ranks.get(r).unlocks do
			local n = string.match(u, "^LoadoutSlot:(%d+)$")
			if n then
				slots = math.max(slots, tonumber(n) :: number)
			end
		end
	end
	return slots
end

--- Can this player buy this gadget right now? Returns ok and a reason.
function Progression.canBuyGadget(
	id: string,
	rank: number,
	owned: { [string]: boolean },
	cash: number
): (boolean, string)
	local def = Gadgets.ById[id]
	if not def or not def.ready then
		return false, "not available"
	end
	if owned[id] then
		return false, "already owned"
	end
	if rank < def.unlockRank then
		return false, "rank " .. def.unlockRank .. " needed"
	end
	if cash < def.price then
		return false, "not enough cash"
	end
	return true, "ok"
end

--- Clean a requested loadout: owned, ready, no duplicates, within slot count. Returns the clean list.
function Progression.cleanLoadout(requested: any, owned: { [string]: boolean }, rank: number): { string }
	local out = {}
	if typeof(requested) ~= "table" then
		return out
	end
	local slots = Progression.loadoutSlots(rank)
	for _, id in requested do
		if
			typeof(id) == "string"
			and owned[id]
			and Gadgets.ById[id]
			and Gadgets.ById[id].ready
			and not table.find(out, id)
		then
			table.insert(out, id)
			if #out >= slots then
				break
			end
		end
	end
	return out
end

return Progression
