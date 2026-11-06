--!strict
--[[
	Specialties (prompt §5). Chosen in the shop from rank 5 (free to change between heists).
	They make some tasks faster or easier — never exclusive: anyone can still do everything.
	Effects are read by Logic/Progression.stats.
]]

export type SpecialtyDef = {
	id: string,
	name: string,
	icon: string,
	description: string,
	effects: { [string]: number },
}

local List: { SpecialtyDef } = {
	{
		id = "Hacker",
		name = "Hacker",
		icon = "💻",
		description = "Hacks get 40% more time; hacked cameras stay off 20 s longer.",
		effects = { hackAssist = 0.4, camerasOffBonus = 20 },
	},
	{
		id = "Lockpicker",
		name = "Lockpicker",
		icon = "🔓",
		description = "Locks and safes: bigger sweet spots and 30% more time (Jailbreak too).",
		effects = { lockAssist = 0.3 },
	},
	{
		id = "Driver",
		name = "Driver",
		icon = "🚐",
		description = "+15 s to escape after the alarm, the van grabs loot from further away, and your first crash in the Getaway Chase spills nothing.",
		effects = { escapeBonus = 15, vanReach = 6, chaseForgive = 1 },
	},
	{
		id = "Muscle",
		name = "Muscle",
		icon = "💪",
		description = "Heavy bags barely slow you down, and you throw 35% farther.",
		effects = { slowdownMult = 0.5, throwMult = 1.35 },
	},
	{
		id = "Sneak",
		name = "Sneak",
		icon = "🥷",
		description = "40% quieter steps, and guards take a bit longer to notice you.",
		effects = { noiseMult = 0.6, suspicionMult = 0.85 },
	},
}

local ById: { [string]: SpecialtyDef } = {}
for _, s in List do
	ById[s.id] = s
end

return {
	List = List,
	ById = ById,
	UnlockRank = 5,
}
