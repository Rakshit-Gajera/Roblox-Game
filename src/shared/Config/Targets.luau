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
	eventOnly: boolean?, -- only reachable through a live event (not a Hub van, not Hot Target)
	raidOnly: boolean?, -- Hideout Raids (M11): only started by RaidService
	season: string?, -- only open during this season (Config/Season); limited reskin
	reskin: any?, -- recolour the layout: { wall, floor, material, sign } (M10)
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
		enabled = true,
		layout = "JewelryStore",
		parTime = 210,
		escapeTime = 55,
		lootTargetRatio = 0.6,
		cashMultiplier = 1.25,
		guards = { "SergeantSharp", "DonutDave" },
		blurb = "Cameras, glass cases, and a guard with a very bright flashlight.",
	},
	{
		id = "Bank",
		displayName = "Bank",
		tier = 3,
		requiredRank = 10,
		enabled = true,
		layout = "Bank",
		parTime = 300,
		escapeTime = 55,
		lootTargetRatio = 0.55,
		cashMultiplier = 1.5,
		guards = { "SergeantSharp", "DonutDave", "Snooze" },
		blurb = "Lift a keycard, hack the terminal, beat the vault timer.",
	},
	{
		id = "GoldenTrain",
		displayName = "Golden Train",
		tier = 3,
		requiredRank = 3,
		enabled = true,
		eventOnly = true,
		layout = "GoldenTrain",
		parTime = 240,
		escapeTime = 50,
		lootTargetRatio = 0.5,
		cashMultiplier = 2,
		guards = { "SergeantSharp", "DonutDave" },
		blurb = "Every two hours, for ten minutes only: a train full of gold.",
	},
	{
		id = "Museum",
		displayName = "Museum",
		tier = 4,
		requiredRank = 16,
		enabled = true,
		layout = "Museum",
		parTime = 360,
		escapeTime = 55,
		lootTargetRatio = 0.5,
		cashMultiplier = 1.6,
		guards = { "SergeantSharp", "Biscuit", "DonutDave" },
		blurb = "Laser grids, a guard dog named Biscuit, and very heavy statues.",
	},
	{
		id = "GoldenVault",
		displayName = "The Golden Vault",
		tier = 3,
		requiredRank = 4,
		enabled = true,
		season = "S1",
		layout = "Bank",
		reskin = {
			wall = Color3.fromRGB(230, 180, 50),
			floor = Color3.fromRGB(40, 30, 20),
			material = "Metal",
			sign = "THE GOLDEN VAULT",
		},
		parTime = 300,
		escapeTime = 55,
		lootTargetRatio = 0.55,
		cashMultiplier = 1.4,
		guards = { "SergeantSharp", "DonutDave", "Snooze" },
		blurb = "Season 1 only: the Fox's big job. Gold walls, gold floors, gold everything.",
	},
	{
		id = "Raid",
		displayName = "Hideout Raid",
		tier = 3,
		requiredRank = 8,
		enabled = true,
		eventOnly = true, -- never a Hub van, Hot Target or recap button
		raidOnly = true,
		layout = "Vault",
		parTime = 180,
		escapeTime = 45,
		lootTargetRatio = 0.6,
		cashMultiplier = 1,
		guards = { "Snooze" },
		blurb = "Someone's hideout vault. Get the overflow out of the safe!",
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
