--!strict
--[[
	Daily modifiers (prompt §4.3). One per UTC day across all targets, picked by
	Logic/DailyRoll so every server agrees. LiveOps can force a specific one on a date.
	Effects are applied in M2; numbers live here.
]]

export type ModifierDef = {
	id: string,
	name: string,
	description: string,
	cashMultiplier: number,
	weight: number, -- 0 disables it from the daily rotation
	effects: { [string]: number | boolean },
}

local List: { ModifierDef } = {
	{
		id = "LightsOut",
		name = "Lights Out",
		description = "Power's out. Flashlights only.",
		cashMultiplier = 1.2,
		weight = 1,
		effects = { darkness = true, guardVisionMult = 0.75 },
	},
	{
		id = "SlipperyFloors",
		name = "Slippery Floors",
		description = "Freshly mopped. Running is a gamble.",
		cashMultiplier = 1.15,
		weight = 1,
		effects = { slippery = true },
	},
	{
		id = "Butterfingers",
		name = "Butterfingers",
		description = "Dropped bags bounce away!",
		cashMultiplier = 1.15,
		weight = 1,
		effects = { bouncyBags = true },
	},
	{
		id = "DoubleTrouble",
		name = "Double Trouble",
		description = "2× guards. 2× loot.",
		cashMultiplier = 1.0,
		weight = 1,
		effects = { guardMult = 2, lootMult = 2 },
	},
	{
		id = "TinyThieves",
		name = "Tiny Thieves",
		description = "Everyone shrinks. Vents feel huge.",
		cashMultiplier = 1.1,
		weight = 1,
		effects = { playerScale = 0.6 },
	},
	{
		id = "DogDay",
		name = "Dog Day",
		description = "Extra guard dogs on patrol.",
		cashMultiplier = 1.25,
		weight = 1,
		effects = { extraDogs = 1 },
	},
	{
		id = "SpeedRun",
		name = "Speed Run",
		description = "Big bonus for fast escapes.",
		cashMultiplier = 1.0,
		weight = 1,
		effects = { speedyBonus = 0.5 },
	},
}

local ById: { [string]: ModifierDef } = {}
for _, m in List do
	ById[m.id] = m
end

return {
	List = List,
	ById = ById,
}
