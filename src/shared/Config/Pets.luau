--!strict
--[[
	Pets — a little sidekick that follows you around and helps a bit.
	No paid randomness, ever: you BUY the pet you choose with in-game cash, or EARN one
	(ranks, the season pass, going Legendary). Robux can't buy pets (they give a bonus).

	Each pet levels up as you escape heists with it (PetXpPerEscape). Its bonus grows with its
	level, up to MaxLevel. Pets can be traded (except limited/earned ones marked untradeable).
]]

export type PetDef = {
	id: string,
	name: string,
	icon: string,
	color: Color3,
	rarity: string, -- for the value shown in trades and the name colour
	price: number?, -- cash; nil = earned only
	rank: number?, -- needed to buy
	source: string?, -- where an earned pet comes from
	bonus: { cash: number?, xp: number? },
	tradeable: boolean,
	limited: string?,
}

local List: { PetDef } = {
	{
		id = "SneakyRat",
		name = "Sneaky Rat",
		icon = "🐀",
		color = Color3.fromRGB(150, 140, 130),
		rarity = "Common",
		price = 2000,
		bonus = { cash = 0.02 },
		tradeable = true,
	},
	{
		id = "LookoutPigeon",
		name = "Lookout Pigeon",
		icon = "🐦",
		color = Color3.fromRGB(140, 150, 170),
		rarity = "Common",
		price = 3500,
		bonus = { xp = 0.03 },
		tradeable = true,
	},
	{
		id = "AlleyCat",
		name = "Alley Cat",
		icon = "🐈",
		color = Color3.fromRGB(230, 150, 70),
		rarity = "Rare",
		price = 6000,
		rank = 4,
		bonus = { cash = 0.03 },
		tradeable = true,
	},
	{
		id = "NightOwl",
		name = "Night Owl",
		icon = "🦉",
		color = Color3.fromRGB(120, 90, 60),
		rarity = "Rare",
		price = 9000,
		rank = 8,
		bonus = { xp = 0.05 },
		tradeable = true,
	},
	{
		id = "BanditRaccoon",
		name = "Bandit Raccoon",
		icon = "🦝",
		color = Color3.fromRGB(110, 110, 120),
		rarity = "Epic",
		price = 15000,
		rank = 12,
		bonus = { cash = 0.05 },
		tradeable = true,
	},
	{
		id = "MiniBiscuit",
		name = "Mini Biscuit",
		icon = "🐶",
		color = Color3.fromRGB(200, 150, 90),
		rarity = "Rare",
		source = "Reach rank 5",
		bonus = { xp = 0.03 },
		tradeable = true,
	},
	{
		id = "VaultTurtle",
		name = "Vault Turtle",
		icon = "🐢",
		color = Color3.fromRGB(90, 170, 90),
		rarity = "Epic",
		source = "Reach rank 15",
		bonus = { cash = 0.04 },
		tradeable = true,
	},
	{
		id = "GoldenFoxCub",
		name = "Golden Fox Cub",
		icon = "🦊",
		color = Color3.fromRGB(255, 190, 50),
		rarity = "Legendary",
		source = "Season 1 Heist Pass tier 25",
		bonus = { cash = 0.04, xp = 0.04 },
		tradeable = false,
		limited = "S1",
	},
	{
		id = "LegendDragon",
		name = "Legend Dragon",
		icon = "🐉",
		color = Color3.fromRGB(220, 60, 60),
		rarity = "Mythic",
		source = "Go Legendary (rank 30 prestige)",
		bonus = { cash = 0.06, xp = 0.03 },
		tradeable = false,
	},
}

local ById: { [string]: PetDef } = {}
for _, p in List do
	ById[p.id] = p
end

-- value of a pet in trade warnings (cash price, or by rarity for earned pets)
local RARITY_VALUE = { Common = 2000, Rare = 7000, Epic = 15000, Legendary = 30000, Mythic = 60000 }

return {
	List = List,
	ById = ById,
	RarityValue = RARITY_VALUE,
	MaxLevel = 10,
	XpPerLevel = 5, -- escapes per level
	PetXpPerEscape = 1,
	BonusPerLevel = 0.15, -- level 10 = base bonus × 2.35
	MaxOwned = 30,
}
