--!strict
--[[
	Heist targets (prompt §4.2). New targets are added here + a Layouts module — no new systems.

	parTime        – seconds; escaping faster earns the Speedy star
	escapeTime     – seconds to reach the van after the alarm, or the cops arrive (heist fails)
	lootTargetRatio – share of spawned loot value you must secure for the Greedy star
	cashMultiplier – the "targetMultiplier" in the payout formula
	guards         – guard type ids; the layout's routes are assigned in order
]]

export type TargetDef = {
	id: string,
	displayName: string,
	tier: number,
	requiredRank: number,
	enabled: boolean,
	layout: string,
	parTime: number,
	escapeTime: number,
	lootTargetRatio: number,
	cashMultiplier: number,
	guards: { string },
	blurb: string,
}

local List: { TargetDef } = {
	{
		id = "CornerShop",
		displayName = "Corner Shop",
		tier = 1,
		requiredRank = 1,
		enabled = true,
		layout = "CornerShop",
		parTime = 150,
		escapeTime = 60,
		lootTargetRatio = 0.6,
		cashMultiplier = 1.0,
		guards = { "Snooze" },
		blurb = "One sleepy guard. Lots of snacks. What could go wrong?",
	},
	{
		id = "JewelryStore",
		displayName = "Jewelry Store",
		tier = 2,
		requiredRank = 4,
		enabled = false, -- M2
		layout = "JewelryStore",
		parTime = 210,
		escapeTime = 55,
		lootTargetRatio = 0.6,
		cashMultiplier = 1.6,
		guards = { "SergeantSharp", "DonutDave" },
		blurb = "Cameras, glass cases, and a guard with a very bright flashlight.",
	},
	{
		id = "Bank",
		displayName = "Bank",
		tier = 3,
		requiredRank = 10,
		enabled = false, -- M8
		layout = "Bank",
		parTime = 300,
		escapeTime = 50,
		lootTargetRatio = 0.55,
		cashMultiplier = 2.6,
		guards = { "SergeantSharp", "DonutDave", "Snooze" },
		blurb = "Lift a keycard, hack the terminal, beat the vault timer.",
	},
	{
		id = "Museum",
		displayName = "Museum",
		tier = 4,
		requiredRank = 16,
		enabled = false, -- M9
		layout = "Museum",
		parTime = 360,
		escapeTime = 50,
		lootTargetRatio = 0.5,
		cashMultiplier = 4.0,
		guards = { "SergeantSharp", "SergeantSharp", "DonutDave" },
		blurb = "Laser grids, a guard dog named Biscuit, and very heavy statues.",
	},
	{
		id = "Casino",
		displayName = "Casino",
		tier = 5,
		requiredRank = 24,
		enabled = false, -- post-launch
		layout = "Casino",
		parTime = 480,
		escapeTime = 45,
		lootTargetRatio = 0.5,
		cashMultiplier = 6.5,
		guards = {},
		blurb = "The big one. Prep missions required.",
	},
}

local ById: { [string]: TargetDef } = {}
for _, t in List do
	ById[t.id] = t
end

return {
	List = List,
	ById = ById,
}
