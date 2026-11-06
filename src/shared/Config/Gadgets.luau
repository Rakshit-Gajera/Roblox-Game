--!strict
--[[
	Gadgets (prompt §7). Loadout has 2 slots, growing to 4 with rank (see Ranks unlocks).
	In M1 only the Donut exists, as a level pickup. The rest come in M3+.
]]

export type GadgetDef = {
	id: string,
	name: string,
	description: string,
	unlockRank: number,
	price: number,
	usesPerHeist: number,
	cooldown: number,
	craftMinutes: number, -- Gadget Lab crafting time (M6)
}

local List: { GadgetDef } = {
	{
		id = "Donut",
		name = "Donut",
		description = "Throw it. Guards can't resist.",
		unlockRank = 2,
		price = 150,
		usesPerHeist = 3,
		cooldown = 2,
		craftMinutes = 15,
	},
	{
		id = "RubberChicken",
		name = "Rubber Chicken",
		description = "A squeaky decoy that pulls guards away.",
		unlockRank = 3,
		price = 300,
		usesPerHeist = 2,
		cooldown = 4,
		craftMinutes = 20,
	},
	{
		id = "SmokeBomb",
		name = "Smoke Bomb",
		description = "Poof! Break line of sight and slip away.",
		unlockRank = 5,
		price = 600,
		usesPerHeist = 2,
		cooldown = 6,
		craftMinutes = 30,
	},
	{
		id = "CardboardBox",
		name = "Cardboard Box",
		description = "A hiding spot you carry. Don't run in it.",
		unlockRank = 8,
		price = 900,
		usesPerHeist = 1,
		cooldown = 0,
		craftMinutes = 30,
	},
	{
		id = "EMP",
		name = "EMP",
		description = "Turns off cameras, lasers and SecuriBots for a while.",
		unlockRank = 10,
		price = 1500,
		usesPerHeist = 1,
		cooldown = 0,
		craftMinutes = 60,
	},
	{
		id = "DisguiseKit",
		name = "Disguise Kit",
		description = "Dress as staff. Running blows your cover.",
		unlockRank = 12,
		price = 2200,
		usesPerHeist = 1,
		cooldown = 0,
		craftMinutes = 60,
	},
	{
		id = "GrappleHook",
		name = "Grapple Hook",
		description = "Zip up to rooftops and across gaps.",
		unlockRank = 14,
		price = 3000,
		usesPerHeist = 3,
		cooldown = 3,
		craftMinutes = 90,
	},
	{
		id = "Drone",
		name = "Drone",
		description = "Fly it to do a second task from afar.",
		unlockRank = 18,
		price = 4500,
		usesPerHeist = 1,
		cooldown = 0,
		craftMinutes = 120,
	},
}

local ById: { [string]: GadgetDef } = {}
for _, g in List do
	ById[g.id] = g
end

return {
	List = List,
	ById = ById,
	BaseLoadoutSlots = 2,
}
