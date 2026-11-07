--!strict
--[[
	Earned cosmetics (prompt §10): auras and trails. All earned through play — Robux only ever
	buys cosmetics (Heist Pass, M10), never power. Where each one comes from is shown in the UI.
]]

export type CosmeticDef = {
	id: string,
	kind: "Aura" | "Trail",
	name: string,
	color: Color3,
	source: string,
	limited: string?, -- season id: only obtainable during that season
	premium: boolean?, -- premium Heist Pass (Robux), cosmetic only
}

local List: { CosmeticDef } = {
	{
		id = "RookieTrail",
		kind = "Trail",
		name = "Rookie Sparks",
		color = Color3.fromRGB(140, 220, 255),
		source = "Achievement: First Getaway",
	},
	{
		id = "DaredevilTrail",
		kind = "Trail",
		name = "Daredevil Streak",
		color = Color3.fromRGB(255, 90, 90),
		source = "Achievement: Daredevil",
	},
	{
		id = "VaultBreakerTrail",
		kind = "Trail",
		name = "Vault Breaker Trail",
		color = Color3.fromRGB(255, 200, 60),
		source = "Reach rank 22",
	},
	{
		id = "SparkleTrail",
		kind = "Trail",
		name = "Crown Sparkle",
		color = Color3.fromRGB(200, 120, 255),
		source = "Collection: Crown Jewels",
	},
	{
		id = "GhostAura",
		kind = "Aura",
		name = "Ghostly Glow",
		color = Color3.fromRGB(200, 230, 255),
		source = "Achievement: Phantom",
	},
	{
		id = "GoldenAura",
		kind = "Aura",
		name = "Golden Aura",
		color = Color3.fromRGB(255, 210, 60),
		source = "Collection: Corner Shop Treasures",
	},
	{
		id = "MythicAura",
		kind = "Aura",
		name = "Mythic Aura",
		color = Color3.fromRGB(255, 70, 140),
		source = "Achievement: Mythic Hunter",
	},
	{
		id = "MasterThiefAura",
		kind = "Aura",
		name = "Master Thief Aura",
		color = Color3.fromRGB(120, 255, 200),
		source = "Reach rank 27",
	},
	-- Season 1: The Golden Vault (limited: they never come back after the season)
	{
		id = "VaultSparkTrail",
		kind = "Trail",
		name = "Vault Sparks",
		color = Color3.fromRGB(255, 220, 120),
		source = "Heist Pass tier 10 (Season 1)",
		limited = "S1",
	},
	{
		id = "GoldenVaultAura",
		kind = "Aura",
		name = "Golden Vault Glow",
		color = Color3.fromRGB(255, 190, 40),
		source = "Heist Pass tier 20 (Season 1)",
		limited = "S1",
	},
	{
		id = "FoxTailTrail",
		kind = "Trail",
		name = "Fox Tail",
		color = Color3.fromRGB(255, 120, 40),
		source = "Heist Pass tier 40 (Season 1)",
		limited = "S1",
	},
	{
		id = "PremiumGoldTrail",
		kind = "Trail",
		name = "Gold Rush Trail",
		color = Color3.fromRGB(255, 230, 90),
		source = "Premium Heist Pass tier 1 (Season 1)",
		limited = "S1",
		premium = true,
	},
	{
		id = "FoxFireAura",
		kind = "Aura",
		name = "Fox Fire",
		color = Color3.fromRGB(255, 100, 30),
		source = "Premium Heist Pass tier 10 (Season 1)",
		limited = "S1",
		premium = true,
	},
	{
		id = "DiamondDustTrail",
		kind = "Trail",
		name = "Diamond Dust",
		color = Color3.fromRGB(180, 240, 255),
		source = "Premium Heist Pass tier 20 (Season 1)",
		limited = "S1",
		premium = true,
	},
	{
		id = "MidnightAura",
		kind = "Aura",
		name = "Midnight Heist",
		color = Color3.fromRGB(90, 70, 200),
		source = "Premium Heist Pass tier 30 (Season 1)",
		limited = "S1",
		premium = true,
	},
	{
		id = "GoldenCrownAura",
		kind = "Aura",
		name = "Golden Crown",
		color = Color3.fromRGB(255, 215, 0),
		source = "Premium Heist Pass tier 40 (Season 1)",
		limited = "S1",
		premium = true,
	},
}

local ById: { [string]: CosmeticDef } = {}
for _, c in List do
	ById[c.id] = c
end

return { List = List, ById = ById }
