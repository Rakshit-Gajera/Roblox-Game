--!strict
--[[
	Loot catalog. Each item: value (cash), weight (bag units), rarity, and which spot tags it can spawn on.
	Layouts mark loot spots with tags (e.g. "register", "shelf", "safe").
	A spot rolls a rarity (Rarity weights × the spot's rarityBoost) and then an item of that rarity.
	Rare+ items will become trophies and Loot Catalog entries in M7.
]]

export type LootItemDef = {
	id: string,
	name: string,
	rarity: string,
	value: number,
	weight: number,
	tags: { string },
	color: Color3?,
}

local Items: { LootItemDef } = {
	-- Corner Shop
	{ id = "RegisterCash", name = "Register Cash", rarity = "Common", value = 60, weight = 1, tags = { "register" } },
	{ id = "TipJar", name = "Tip Jar", rarity = "Common", value = 25, weight = 1, tags = { "counter", "shelf" } },
	{ id = "FancyCheese", name = "Fancy Cheese Wheel", rarity = "Common", value = 40, weight = 2, tags = { "shelf" } },
	{ id = "GummyTub", name = "Giant Gummy Tub", rarity = "Common", value = 30, weight = 2, tags = { "shelf" } },
	{
		id = "LottoScratchers",
		name = "Scratch Card Stack",
		rarity = "Common",
		value = 45,
		weight = 1,
		tags = { "counter" },
	},
	{ id = "GoldenGum", name = "Golden Gum", rarity = "Rare", value = 120, weight = 1, tags = { "shelf", "counter" } },
	{ id = "MysterySoda", name = "Mystery Soda Crate", rarity = "Rare", value = 140, weight = 3, tags = { "storage" } },
	{
		id = "LuckyCatStatue",
		name = "Lucky Cat Statue",
		rarity = "Epic",
		value = 320,
		weight = 3,
		tags = { "counter", "safe" },
	},
	{ id = "AncientCoin", name = "Ancient Coin", rarity = "Epic", value = 360, weight = 1, tags = { "safe" } },
	{
		id = "DiamondDonut",
		name = "Diamond Donut",
		rarity = "Legendary",
		value = 900,
		weight = 2,
		tags = { "safe", "storage" },
	},
	{
		id = "GoldenToaster",
		name = "The Golden Toaster",
		rarity = "Mythic",
		value = 2500,
		weight = 4,
		tags = { "safe" },
	},
}

local byId: { [string]: LootItemDef } = {}
for _, item in Items do
	byId[item.id] = item
end

local Loot = {
	Items = Items,
	ById = byId,
}

--- All items that can spawn on a spot with this tag and rarity.
function Loot.candidates(tag: string, rarity: string): { LootItemDef }
	local out = {}
	for _, item in Items do
		if item.rarity == rarity and table.find(item.tags, tag) then
			table.insert(out, item)
		end
	end
	return out
end

return Loot
