--!strict
--[[
	Random heist events (prompt §4.3). At most one per heist; the chance is Config/Heist.EventChance.
	`startsAfter` = {min, max} seconds into the heist. Set weight = 0 to turn an event off.
]]

export type EventDef = {
	id: string,
	name: string,
	announce: string, -- big call-out text
	weight: number,
	startsAfter: { number },
	duration: number,
}

local List: { EventDef } = {
	{
		id = "ShiftChange",
		name = "Shift Change",
		announce = "SHIFT CHANGE! A fresh guard is clocking in...",
		weight = 1,
		startsAfter = { 25, 70 },
		duration = 0,
	},
	{
		id = "PowerFlicker",
		name = "Power Flicker",
		announce = "POWER FLICKER! Cameras are down — move!",
		weight = 1,
		startsAfter = { 20, 80 },
		duration = 10,
	},
	{
		id = "PizzaDelivery",
		name = "Pizza Delivery",
		announce = "PIZZA DELIVERY! The guards are distracted!",
		weight = 1,
		startsAfter = { 20, 70 },
		duration = 14,
	},
	{
		id = "GoldenLoot",
		name = "Golden Loot",
		announce = "GOLDEN LOOT has appeared somewhere!",
		weight = 0.6,
		startsAfter = { 15, 50 },
		duration = 0,
	},
	{
		id = "Copycats",
		name = "The Copycats",
		announce = "THE COPYCATS are here — they're after YOUR loot!",
		weight = 0.8,
		startsAfter = { 15, 45 },
		duration = 60,
	},
}

local ById: { [string]: EventDef } = {}
for _, e in List do
	ById[e.id] = e
end

return { List = List, ById = ById }
