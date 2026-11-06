--!strict
--[[
	Crew side jobs (prompt §8). Hire NPC crew in your hideout and send them on jobs.
	They come back with cash, gadget charges and sometimes a trophy. Send them out before you
	log off — a reward is waiting when you return. How many can be out at once = Crew Lounge.
]]

export type JobDef = {
	id: string,
	name: string,
	minutes: number,
	cash: { number }, -- {min, max}
	chargeChance: number, -- chance of bonus gadget charges
	trophyChance: number, -- chance of a Rare+ trophy
}

export type MemberDef = {
	id: string,
	name: string,
	icon: string,
	quirk: string,
	hireCost: number,
	cashMult: number,
	chargeBonus: number, -- added to chargeChance
	trophyBonus: number, -- added to trophyChance
}

local Jobs: { JobDef } = {
	{ id = "Quick", name = "Quick Snatch", minutes = 30, cash = { 80, 160 }, chargeChance = 0.15, trophyChance = 0.03 },
	{ id = "Night", name = "Night Run", minutes = 120, cash = { 300, 550 }, chargeChance = 0.35, trophyChance = 0.1 },
	{ id = "Big", name = "The Big Job", minutes = 480, cash = { 1200, 2000 }, chargeChance = 0.6, trophyChance = 0.25 },
}

local Members: { MemberDef } = {
	{
		id = "Fingers",
		name = "Fingers Flynn",
		icon = "🧤",
		quirk = "Never misses a pocket. Reliable, if a bit sticky.",
		hireCost = 0,
		cashMult = 1,
		chargeBonus = 0,
		trophyBonus = 0,
	},
	{
		id = "Grandma",
		name = "Grandma Grit",
		icon = "👵",
		quirk = "Knits gadgets on the side: more gadget charges.",
		hireCost = 1500,
		cashMult = 0.9,
		chargeBonus = 0.3,
		trophyBonus = 0,
	},
	{
		id = "Pixel",
		name = "Pixel",
		icon = "🤖",
		quirk = "Hacks museum catalogues: better trophy odds.",
		hireCost = 3500,
		cashMult = 0.9,
		chargeBonus = 0,
		trophyBonus = 0.1,
	},
	{
		id = "BigLou",
		name = "Big Lou",
		icon = "🦍",
		quirk = "Carries twice as much. Eats twice as much.",
		hireCost = 6000,
		cashMult = 1.5,
		chargeBonus = 0,
		trophyBonus = 0,
	},
}

local JobsById: { [string]: JobDef } = {}
for _, j in Jobs do
	JobsById[j.id] = j
end
local MembersById: { [string]: MemberDef } = {}
for _, m in Members do
	MembersById[m.id] = m
end

return {
	Jobs = Jobs,
	JobsById = JobsById,
	Members = Members,
	MembersById = MembersById,
	ChargeGadgets = { "Donut", "RubberChicken", "SmokeBomb" },
}
