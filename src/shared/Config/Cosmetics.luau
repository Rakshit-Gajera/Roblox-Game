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
}

local ById: { [string]: CosmeticDef } = {}
for _, c in List do
	ById[c.id] = c
end

return { List = List, ById = ById }
