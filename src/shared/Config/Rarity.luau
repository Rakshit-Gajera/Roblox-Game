--!strict
-- Loot rarity tiers: color, glow, reveal style, and default drop weights.

export type RarityDef = {
	id: string,
	order: number,
	displayName: string,
	color: Color3,
	glow: boolean,
	weight: number, -- relative chance when a loot spot rolls "any rarity"
	announce: boolean, -- server-wide announcement (M7)
}

local Rarity: { [string]: RarityDef } = {
	Common = {
		id = "Common",
		order = 1,
		displayName = "Common",
		color = Color3.fromRGB(200, 205, 215),
		glow = false,
		weight = 70,
		announce = false,
	},
	Rare = {
		id = "Rare",
		order = 2,
		displayName = "Rare",
		color = Color3.fromRGB(70, 150, 255),
		glow = true,
		weight = 22,
		announce = false,
	},
	Epic = {
		id = "Epic",
		order = 3,
		displayName = "Epic",
		color = Color3.fromRGB(175, 90, 255),
		glow = true,
		weight = 6.5,
		announce = false,
	},
	Legendary = {
		id = "Legendary",
		order = 4,
		displayName = "Legendary",
		color = Color3.fromRGB(255, 180, 40),
		glow = true,
		weight = 1.3,
		announce = true,
	},
	Mythic = {
		id = "Mythic",
		order = 5,
		displayName = "Mythic",
		color = Color3.fromRGB(255, 70, 140),
		glow = true,
		weight = 0.05,
		announce = true,
	},
}

return Rarity
