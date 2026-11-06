--!strict
--[[
	Hideout v1 (prompt §8).

	TROPHY HALL: every Rare-or-better item you get out becomes a trophy. Your best trophies are
	displayed (TrophySlots by room level); visitors pay to see them → cash per hour by rarity.
	Earnings collect in storage that fills in ~StorageHours, then simply stops filling
	(never lost). Worth checking in twice a day.

	GADGET LAB: craft extra gadget charges for future heists on a short timer.
	CREW LOUNGE: more crew members can be out on side jobs at once (Config/Crew).
]]

return {
	StorageHours = 8,
	TrophyRatePerHour = { Rare = 25, Epic = 60, Legendary = 150, Mythic = 400 } :: { [string]: number },

	Rooms = {
		TrophyHall = {
			name = "Trophy Hall",
			description = "Show off your best loot. Visitors pay to see it.",
			-- level n → slots[n]; upgrade costs[n] goes from level n to n+1
			slots = { 3, 5, 8, 12 },
			costs = { 1500, 4000, 10000 },
		},
		GadgetLab = {
			name = "Gadget Lab",
			description = "Craft extra gadget charges while you're away.",
			slots = { 1, 2, 3 },
			costs = { 2500, 7000 },
		},
		CrewLounge = {
			name = "Crew Lounge",
			description = "More crew members out on side jobs at once.",
			slots = { 1, 2, 3, 4 },
			costs = { 1200, 3500, 9000 },
		},
	},

	-- Gadget Lab recipes: cash cost and how many charges you get. Time = Config/Gadgets.craftMinutes.
	Craft = {
		Donut = { cost = 40, charges = 3 },
		RubberChicken = { cost = 120, charges = 2 },
		SmokeBomb = { cost = 220, charges = 2 },
	} :: { [string]: { cost: number, charges: number } },
}
