--!strict
--[[
	30 ranks in 7 named tiers (prompt §7). XP needed for each rank grows gently.
	`unlocks` says what reaching a rank gives you; the Next Up panel (M3) reads it.
	At rank 30 players can "Go Legendary" (Infamy prestige).
]]

export type RankDef = {
	rank: number,
	tier: string,
	name: string,
	xpToNext: number, -- XP needed to go from this rank to the next (0 at max)
	unlocks: { string },
}

local TIERS = {
	{ name = "Rookie", ranks = 4 },
	{ name = "Pickpocket", ranks = 4 },
	{ name = "Burglar", ranks = 4 },
	{ name = "Safecracker", ranks = 5 },
	{ name = "Vault Breaker", ranks = 5 },
	{ name = "Master Thief", ranks = 5 },
	{ name = "Legend", ranks = 3 },
}

local ROMAN = { "I", "II", "III", "IV", "V" }

-- What each rank unlocks. Ids are resolved by the systems that own them.
local UNLOCKS: { [number]: { string } } = {
	[2] = { "Gadget:Donut", "Upgrade:Shop" },
	[3] = { "Gadget:RubberChicken" },
	[4] = { "Target:JewelryStore" },
	[5] = { "Gadget:SmokeBomb", "Specialty:Choose", "Pet:MiniBiscuit" },
	[6] = { "LoadoutSlot:3" },
	[8] = { "Gadget:CardboardBox" },
	[10] = { "Target:Bank", "Gadget:EMP" },
	[12] = { "Gadget:DisguiseKit" },
	[14] = { "LoadoutSlot:4", "Gadget:GrappleHook" },
	[15] = { "Pet:VaultTurtle" },
	[16] = { "Target:Museum" },
	[18] = { "Gadget:Drone" },
	[20] = { "Cosmetic:VanFlame" },
	[22] = { "Cosmetic:VaultBreakerTrail" },
	[27] = { "Cosmetic:MasterThiefAura" },
	[30] = { "Prestige:GoLegendary" },
}

local MaxRank = 30

local function xpFor(rank: number): number
	-- quick first ranks (rank 2 after the first good heist), then a steady climb:
	-- 60, 110, 170, 230, 290 … ~720 at rank 10 … ~16,800 at rank 29. Rounded to tens.
	local raw = 60 * (1.22 ^ (rank - 1)) + 40 * (rank - 1)
	return math.floor(raw / 10 + 0.5) * 10
end

local list: { RankDef } = {}
local r = 1
for _, tier in TIERS do
	for i = 1, tier.ranks do
		table.insert(list, {
			rank = r,
			tier = tier.name,
			name = tier.name .. " " .. ROMAN[i],
			xpToNext = if r < MaxRank then xpFor(r) else 0,
			unlocks = UNLOCKS[r] or {},
		})
		r += 1
	end
end
assert(#list == MaxRank, "Ranks: tier sizes must add up to MaxRank")

local Ranks = {
	MaxRank = MaxRank,
	List = list,
}

function Ranks.get(rank: number): RankDef
	return list[math.clamp(rank, 1, MaxRank)]
end

return Ranks
