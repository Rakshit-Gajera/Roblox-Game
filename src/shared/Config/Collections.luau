--!strict
--[[
	Loot Catalog sets (prompt §7). Getting every item of a set out of heists completes it:
	a small permanent cash bonus, a title and sometimes a cosmetic.
]]

export type SetDef = {
	id: string,
	name: string,
	target: string,
	items: { string },
	title: string,
	cosmetic: string?,
}

local Sets: { SetDef } = {
	{
		id = "SnackAttack",
		name = "Snack Attack",
		target = "CornerShop",
		items = { "RegisterCash", "TipJar", "FancyCheese", "GummyTub", "LottoScratchers" },
		title = "Snack Connoisseur",
	},
	{
		id = "ShopTreasures",
		name = "Corner Shop Treasures",
		target = "CornerShop",
		items = { "GoldenGum", "MysterySoda", "LuckyCatStatue", "AncientCoin", "DiamondDonut", "GoldenToaster" },
		title = "Corner Shop Legend",
		cosmetic = "GoldenAura",
	},
	{
		id = "WindowShopping",
		name = "Window Shopping",
		target = "JewelryStore",
		items = { "SilverBracelet", "FancySunglasses", "GoldChain", "PearlEarrings", "GoldWatch" },
		title = "Window Shopper",
	},
	{
		id = "CrownJewels",
		name = "Crown Jewels",
		target = "JewelryStore",
		items = { "RubyRing", "SapphireNecklace", "DiamondTiara", "EmeraldBrooch", "CatKingCrown", "MoonstoneEgg" },
		title = "Crown Jeweler",
		cosmetic = "SparkleTrail",
	},
	{
		id = "BackOffice",
		name = "Back Office",
		target = "JewelryStore",
		items = { "PettyCash", "GoldPen", "GoldBar", "DiamondPouch" },
		title = "Paper Pusher",
	},
	{
		id = "BankJob",
		name = "The Bank Job",
		target = "Bank",
		items = { "CashStack", "BankBag", "BearerBonds", "DepositJewels", "RareStamp", "FoundersDiamond" },
		title = "Bank Breaker",
	},
	{
		id = "GoldRush",
		name = "Gold Rush",
		target = "GoldenTrain",
		items = { "GoldBar", "GoldenIngot", "GoldBullion", "GoldenEngine" },
		title = "Train Robber",
		cosmetic = "GoldenAura",
	},
	{
		id = "NightAtTheMuseum",
		name = "Night at the Museum",
		target = "Museum",
		items = { "TinyPainting", "DinoTooth", "AncientVase", "DinoEgg", "MarbleBust", "GoldenPharaoh" },
		title = "Curator",
	},
	{
		id = "MuseumGems",
		name = "The Gem Gallery",
		target = "Museum",
		items = { "GoldenScarab", "RubySkull", "GoldenMask", "MoonDiamond" },
		title = "Gem Thief",
		cosmetic = "SparkleTrail",
	},
}

return {
	Sets = Sets,
	BonusPerSet = 0.02, -- permanent +2% heist cash per completed set...
	BonusCap = 0.1, -- ...up to +10%
}
