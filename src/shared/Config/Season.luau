--!strict
--[[
	Seasons (prompt §9, M10). Season 1: The Golden Vault.

	  * Heist Pass: 40 tiers. Pass XP comes from contracts, weekly challenges, story contracts
	    and (a little) from every escape. The FREE track pays cash, safe keys, gadget charges and
	    limited titles/cosmetics. The PREMIUM track (a Roblox game pass the owner creates) is
	    cosmetic-only — never power, never random.
	  * Story: The Fox (a mysterious mastermind) sends contracts; the rival crew The Copycats keep
	    getting there first. A new chapter unlocks every week of the season.
	  * The Golden Vault: a limited gold reskin of the Bank, only during the season.
	  * Season board: loot secured during the season (OrderedDataStore "SeasonLoot_S1").
	Limited cosmetics live in Config/Cosmetics with `limited = "S1"`: they never come back.
]]

export type Reward = {
	cash: number?,
	xp: number?,
	safeKeys: number?,
	charges: { [string]: number }?,
	title: string?,
	cosmetic: string?,
	pet: string?, -- a free-track pet (never on the premium track: pets give a bonus)
}

export type StoryContract = {
	id: string,
	text: string,
	stat: string, -- a heist stat (escapes, stars, loot, rares, objectives, donuts, ghost, untouchable, liveEvents, chaseClean, statues)
	target: number,
	targetId: string?, -- only heists at this target count
	copycats: boolean?, -- while this is unfinished, The Copycats show up at targetId
	passXp: number,
	cash: number,
}

export type Line = { speaker: string, text: string }

export type Chapter = {
	id: string,
	title: string,
	intro: { Line },
	outro: { Line },
	contracts: { StoryContract },
	reward: Reward,
}

-- Free track: every tier pays cash; every 5th adds keys + charges; a few limited extras.
local FREE_SPECIAL: { [number]: Reward } = {
	[3] = { title = "Fox's Apprentice" },
	[10] = { cosmetic = "VaultSparkTrail" },
	[15] = { title = "Vault Runner" },
	[20] = { cosmetic = "GoldenVaultAura" },
	[25] = { pet = "GoldenFoxCub" },
	[30] = { title = "Golden Vault Breaker" },
	[35] = { cosmetic = "VanGold" },
	[40] = { cosmetic = "FoxTailTrail", title = "Season 1 Legend" },
}

-- Premium track (cosmetic-only). Tiers not listed have no premium reward.
local PREMIUM: { [number]: Reward } = {
	[1] = { cosmetic = "PremiumGoldTrail" },
	[5] = { title = "High Roller" },
	[10] = { cosmetic = "FoxFireAura" },
	[15] = { title = "The Fox's Favourite" },
	[20] = { cosmetic = "DiamondDustTrail" },
	[25] = { title = "Gold Standard" },
	[30] = { cosmetic = "MidnightAura" },
	[35] = { title = "Vault Royalty" },
	[40] = { cosmetic = "GoldenCrownAura", title = "Golden Legend" },
}

local function freeReward(tier: number): Reward
	local r: Reward = { cash = 150 + 15 * tier }
	if tier % 5 == 0 then
		r.safeKeys = 1
		r.charges = { Donut = 3 }
	end
	local special = FREE_SPECIAL[tier]
	if special then
		r.title = special.title
		r.cosmetic = special.cosmetic
		r.pet = special.pet
	end
	return r
end

local Chapters: { Chapter } = {
	{
		id = "C1",
		title = "A Note from the Fox",
		intro = {
			{ speaker = "The Fox", text = "So you're the new thief everyone's talking about. I've been watching." },
			{
				speaker = "The Fox",
				text = "I'm planning something big: the Golden Vault. But first, show me what you can do.",
			},
			{ speaker = "The Fox", text = "Start small. The Corner Shop. Don't embarrass me." },
		},
		outro = {
			{ speaker = "The Fox", text = "Not bad. Not bad at all. I'll be in touch." },
		},
		contracts = {
			{
				id = "C1a",
				text = "Escape from the Corner Shop",
				stat = "escapes",
				target = 1,
				targetId = "CornerShop",
				passXp = 500,
				cash = 200,
			},
			{ id = "C1b", text = "Earn 6 stars", stat = "stars", target = 6, passXp = 500, cash = 250 },
		},
		reward = { cash = 500 },
	},
	{
		id = "C2",
		title = "Copycats!",
		intro = {
			{
				speaker = "The Fox",
				text = "Bad news. A crew calling themselves THE COPYCATS has been copying my plans.",
			},
			{ speaker = "Copycat", text = "Nyah nyah! Whatever you steal, we steal FIRST!" },
			{
				speaker = "The Fox",
				text = "They'll be at the Corner Shop. Get out with the loot before they swipe it.",
			},
		},
		outro = {
			{ speaker = "Copycat", text = "Hmph. Lucky. We'll get you next time!" },
			{ speaker = "The Fox", text = "Ha! Did you see their faces?" },
		},
		contracts = {
			{
				id = "C2a",
				text = "Beat the Copycats at the Corner Shop (escape while they're there)",
				stat = "escapes",
				target = 1,
				targetId = "CornerShop",
				copycats = true,
				passXp = 700,
				cash = 300,
			},
			{
				id = "C2b",
				text = "Distract guards with 3 donuts",
				stat = "donuts",
				target = 3,
				passXp = 500,
				cash = 200,
			},
		},
		reward = { cash = 600, safeKeys = 1 },
	},
	{
		id = "C3",
		title = "Clean Hands",
		intro = {
			{ speaker = "The Fox", text = "The Golden Vault has the best locks money can buy. You'll need practice." },
			{ speaker = "The Fox", text = "Pick locks, crack safes. And don't get caught — I hate paperwork." },
		},
		outro = { { speaker = "The Fox", text = "Smooth. You're almost ready." } },
		contracts = {
			{ id = "C3a", text = "Crack or pick 4 locks", stat = "objectives", target = 4, passXp = 600, cash = 300 },
			{
				id = "C3b",
				text = "Escape without getting caught, twice",
				stat = "untouchable",
				target = 2,
				passXp = 600,
				cash = 300,
			},
		},
		reward = { cash = 800 },
	},
	{
		id = "C4",
		title = "Copycats on the Rails",
		intro = {
			{ speaker = "Copycat", text = "We heard about the Golden Train! It's OURS this time!" },
			{
				speaker = "The Fox",
				text = "Ignore them. Hit the Armored Truck or the Golden Train — and grab something shiny.",
			},
		},
		outro = { { speaker = "The Fox", text = "The Copycats went home with empty bags. Again." } },
		contracts = {
			{
				id = "C4a",
				text = "Join 2 live events (truck or train)",
				stat = "liveEvents",
				target = 2,
				passXp = 700,
				cash = 300,
			},
			{
				id = "C4b",
				text = "Secure 3 Rare-or-better items",
				stat = "rares",
				target = 3,
				passXp = 600,
				cash = 300,
			},
		},
		reward = { cash = 900, charges = { Donut = 3 } },
	},
	{
		id = "C5",
		title = "Hot Pursuit",
		intro = {
			{ speaker = "The Fox", text = "When we hit the Vault, the cops will chase us. Every. Single. Block." },
			{ speaker = "The Fox", text = "Show me a clean getaway. No crashes." },
		},
		outro = { { speaker = "The Fox", text = "Like a ghost on wheels. Tomorrow, we go for gold." } },
		contracts = {
			{
				id = "C5a",
				text = "Finish a Getaway Chase with no crashes",
				stat = "chaseClean",
				target = 1,
				passXp = 700,
				cash = 300,
			},
			{ id = "C5b", text = "Secure $5,000 of loot", stat = "loot", target = 5000, passXp = 600, cash = 400 },
		},
		reward = { cash = 1000, safeKeys = 1 },
	},
	{
		id = "C6",
		title = "The Golden Vault",
		intro = {
			{ speaker = "The Fox", text = "This is it. The Golden Vault. Gold walls, gold floors, gold everything." },
			{ speaker = "Copycat", text = "We're coming too! ...Wait, where is it?" },
			{ speaker = "The Fox", text = "Take the gold van in the Hub. Get in, get the vault, get OUT." },
		},
		outro = {
			{ speaker = "The Fox", text = "We did it. The Golden Vault, empty. You're a legend, partner." },
			{ speaker = "The Fox", text = "...Until next season." },
		},
		contracts = {
			{
				id = "C6a",
				text = "Escape from the Golden Vault",
				stat = "escapes",
				target = 1,
				targetId = "GoldenVault",
				copycats = true,
				passXp = 1000,
				cash = 600,
			},
			{
				id = "C6b",
				text = "Earn 3 stars in one heist... three times",
				stat = "perfect",
				target = 3,
				passXp = 800,
				cash = 500,
			},
		},
		reward = { cash = 2000, title = "Fox's Partner" },
	},
}

return {
	Current = "S1",
	Seasons = {
		S1 = {
			id = "S1",
			name = "The Golden Vault",
			starts = "2026-11-20T16:00:00Z",
			ends = "2027-01-15T16:00:00Z",
			passTiers = 40,
			passXpPerTier = 1000,
			premiumGamePassId = 0, -- the owner creates the game pass (HUMAN_TODO.md), then pastes its id here
			chapters = Chapters,
			reskinTarget = "GoldenVault",
		},
	},
	FreeReward = freeReward,
	Premium = PREMIUM,

	-- pass XP sources
	PassXp = {
		Escape = 40,
		Contract = 150, -- each daily contract
		Weekly = 400, -- each weekly challenge
		WeeklyAll = 800, -- all five
	},

	-- Studio: the season is always on and every chapter is unlocked, so you can test it all.
	StudioPreview = true,
}
