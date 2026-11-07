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
	-- Jewelry Store
	{ id = "SilverBracelet", name = "Silver Bracelet", rarity = "Common", value = 70, weight = 1, tags = { "window" } },
	{
		id = "FancySunglasses",
		name = "Fancy Sunglasses",
		rarity = "Common",
		value = 60,
		weight = 1,
		tags = { "window" },
	},
	{ id = "GoldChain", name = "Gold Chain", rarity = "Rare", value = 160, weight = 1, tags = { "window", "case" } },
	{ id = "PearlEarrings", name = "Pearl Earrings", rarity = "Common", value = 90, weight = 1, tags = { "case" } },
	{ id = "GoldWatch", name = "Gold Watch", rarity = "Common", value = 110, weight = 1, tags = { "case" } },
	{ id = "RubyRing", name = "Ruby Ring", rarity = "Rare", value = 180, weight = 1, tags = { "case" } },
	{
		id = "SapphireNecklace",
		name = "Sapphire Necklace",
		rarity = "Rare",
		value = 220,
		weight = 1,
		tags = { "case" },
	},
	{
		id = "DiamondTiara",
		name = "Diamond Tiara",
		rarity = "Epic",
		value = 520,
		weight = 2,
		tags = { "case", "vault" },
	},
	{ id = "EmeraldBrooch", name = "Emerald Brooch", rarity = "Epic", value = 480, weight = 1, tags = { "case" } },
	{
		id = "CatKingCrown",
		name = "Crown of the Cat King",
		rarity = "Legendary",
		value = 1400,
		weight = 3,
		tags = { "case", "vault" },
	},
	{
		id = "MoonstoneEgg",
		name = "The Moonstone Egg",
		rarity = "Mythic",
		value = 4000,
		weight = 3,
		tags = { "vault" },
	},
	{ id = "PettyCash", name = "Petty Cash Box", rarity = "Common", value = 100, weight = 2, tags = { "office" } },
	{ id = "GoldPen", name = "Solid Gold Pen", rarity = "Rare", value = 150, weight = 1, tags = { "office" } },
	{
		id = "GoldBar",
		name = "Gold Bar",
		rarity = "Rare",
		value = 300,
		weight = 3,
		tags = { "vault", "bankvault", "train" },
	},
	{
		id = "DiamondPouch",
		name = "Pouch of Diamonds",
		rarity = "Epic",
		value = 650,
		weight = 1,
		tags = { "vault", "bankvault" },
	},
	-- Bank (M8)
	{ id = "CashStack", name = "Stack of Cash", rarity = "Common", value = 120, weight = 1, tags = { "teller" } },
	{ id = "BankBag", name = "Bank Bag", rarity = "Common", value = 160, weight = 2, tags = { "teller" } },
	{
		id = "BearerBonds",
		name = "Bearer Bonds",
		rarity = "Rare",
		value = 300,
		weight = 1,
		tags = { "teller", "deposit" },
	},
	{ id = "DepositJewels", name = "Grandma's Jewels", rarity = "Epic", value = 750, weight = 1, tags = { "deposit" } },
	{
		id = "RareStamp",
		name = "The Upside-Down Stamp",
		rarity = "Legendary",
		value = 1900,
		weight = 1,
		tags = { "deposit", "bankvault" },
	},
	{
		id = "FoundersDiamond",
		name = "The Founder's Diamond",
		rarity = "Mythic",
		value = 6500,
		weight = 2,
		tags = { "bankvault" },
	},
	-- Golden Train (M8 live event)
	{ id = "GoldenIngot", name = "Golden Ingot", rarity = "Epic", value = 750, weight = 2, tags = { "train" } },
	{
		id = "GoldBullion",
		name = "Gold Bullion Crate",
		rarity = "Legendary",
		value = 1800,
		weight = 3,
		tags = { "train" },
	},
	{
		id = "GoldenEngine",
		name = "The Golden Whistle",
		rarity = "Mythic",
		value = 5000,
		weight = 2,
		tags = { "train" },
	},
	-- Hideout Raids (M11): the vault overflow. Its value is set by the raid, not rolled.
	{ id = "VaultOverflow", name = "Vault Overflow", rarity = "Common", value = 100, weight = 2, tags = { "raid" } },
	-- Museum (M9). "statue" items are HEAVY: they're never in a bag — carry them with a friend
	-- or a cart (MuseumService). They're placed by the layout, not rolled.
	{ id = "TinyPainting", name = "Tiny Painting", rarity = "Common", value = 140, weight = 1, tags = { "exhibit" } },
	{ id = "DinoTooth", name = "Dino Tooth", rarity = "Common", value = 170, weight = 1, tags = { "exhibit" } },
	{ id = "AncientVase", name = "Ancient Vase", rarity = "Rare", value = 380, weight = 2, tags = { "exhibit" } },
	{
		id = "GoldenScarab",
		name = "Golden Scarab",
		rarity = "Rare",
		value = 420,
		weight = 1,
		tags = { "gem", "exhibit" },
	},
	{ id = "DinoEgg", name = "Fossil Dino Egg", rarity = "Epic", value = 900, weight = 3, tags = { "exhibit" } },
	{ id = "RubySkull", name = "Ruby Skull", rarity = "Epic", value = 1000, weight = 1, tags = { "gem" } },
	{ id = "GoldenMask", name = "Golden Mask", rarity = "Legendary", value = 2400, weight = 2, tags = { "gem" } },
	{ id = "MoonDiamond", name = "The Moon Diamond", rarity = "Mythic", value = 8000, weight = 1, tags = { "gem" } },
	{ id = "MarbleBust", name = "Marble Bust", rarity = "Rare", value = 1200, weight = 0, tags = { "statue" } },
	{
		id = "GoldenPharaoh",
		name = "The Golden Pharaoh",
		rarity = "Legendary",
		value = 3500,
		weight = 0,
		tags = { "statue" },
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
