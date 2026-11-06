--!strict
--[[
	Permanent upgrades bought with cash (prompt §7). Each level costs more; `perLevel` is the effect.
	The shop unlocks at rank 2 (Config/Ranks). Effects are applied by Logic/Progression.stats.
]]

export type UpgradeDef = {
	id: string,
	name: string,
	description: string,
	unlockRank: number,
	costs: { number }, -- costs[n] = price of level n
	perLevel: number,
}

local List: { UpgradeDef } = {
	{
		id = "Speed",
		name = "Quick Feet",
		description = "Walk and run 4% faster per level.",
		unlockRank = 2,
		costs = { 150, 400, 1000, 2400, 5000 },
		perLevel = 0.04,
	},
	{
		id = "Capacity",
		name = "Bigger Bag",
		description = "+2 bag space per level.",
		unlockRank = 2,
		costs = { 200, 500, 1200, 2800, 5500 },
		perLevel = 2,
	},
	{
		id = "Quiet",
		name = "Soft Shoes",
		description = "Running makes 12% less noise per level.",
		unlockRank = 3,
		costs = { 250, 700, 1800, 4000 },
		perLevel = 0.12,
	},
	{
		id = "Assist",
		name = "Steady Hands",
		description = "Mini-games get bigger sweet spots and more time.",
		unlockRank = 4,
		costs = { 300, 1000, 3000 },
		perLevel = 0.15,
	},
}

local ById: { [string]: UpgradeDef } = {}
for _, u in List do
	ById[u.id] = u
end

return { List = List, ById = ById }
