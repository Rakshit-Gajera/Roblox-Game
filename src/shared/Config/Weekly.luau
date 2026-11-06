--!strict
--[[
	Weekly loop (prompt §9, M8). Resets Monday 00:00 UTC, like the weekly board.

	  * 5 weekly challenges, bigger than daily contracts. Finishing all 5 pays a bonus.
	  * The Weekly Big Score: a remixed heist (a known target + a forced twist + a bigger payout)
	    with its own board. LiveOps can pick it per week (Config/LiveOps WeeklyBigScores or the
	    DataStore override); otherwise it rotates through `BigScores` below.
]]

export type ChallengeDef = {
	id: string,
	text: string, -- "%d" is replaced by the amount
	stat: string, -- counted from heist results (same names as daily contracts, plus a few)
	min: number,
	max: number,
	step: number?,
	cash: number, -- per unit
	xp: number, -- per unit
	minRank: number?,
}

export type BigScoreDef = {
	id: string,
	name: string,
	baseTarget: string, -- a normal target's layout and guards
	modifier: string, -- forced Config/Modifiers id
	cashMultiplier: number, -- on top of the target's own
	requiredRank: number,
	blurb: string,
}

local Challenges: { ChallengeDef } = {
	{ id = "WEscapes", text = "Escape from %d heists", stat = "escapes", min = 8, max = 14, cash = 90, xp = 30 },
	{ id = "WStars", text = "Earn %d stars", stat = "stars", min = 20, max = 32, cash = 40, xp = 14 },
	{ id = "WGhost", text = "Get the Ghost star %d times", stat = "ghost", min = 3, max = 6, cash = 220, xp = 60 },
	{
		id = "WLoot",
		text = "Secure $%d of loot",
		stat = "loot",
		min = 8000,
		max = 16000,
		step = 1000,
		cash = 0.15,
		xp = 0.04,
	},
	{ id = "WRares", text = "Secure %d Rare-or-better items", stat = "rares", min = 6, max = 12, cash = 150, xp = 40 },
	{
		id = "WObjectives",
		text = "Crack or pick %d locks",
		stat = "objectives",
		min = 8,
		max = 14,
		cash = 100,
		xp = 30,
	},
	{ id = "WCrew", text = "Escape from %d crew heists", stat = "crewHeists", min = 3, max = 6, cash = 200, xp = 60 },
	{
		id = "WBigScore",
		text = "Escape from the Big Score %d times",
		stat = "bigScore",
		min = 1,
		max = 2,
		cash = 600,
		xp = 150,
		minRank = 3,
	},
	{
		id = "WLive",
		text = "Join %d live events (truck grabs or the Golden Train)",
		stat = "liveEvents",
		min = 2,
		max = 4,
		cash = 200,
		xp = 50,
	},
	{
		id = "WBank",
		text = "Escape from the Bank %d times",
		stat = "bankEscapes",
		min = 2,
		max = 4,
		cash = 350,
		xp = 90,
		minRank = 10,
	},
}

local BigScores: { BigScoreDef } = {
	{
		id = "MidnightSnack",
		name = "The Midnight Snack",
		baseTarget = "CornerShop",
		modifier = "LightsOut",
		cashMultiplier = 2.5,
		requiredRank = 3,
		blurb = "The Corner Shop after dark. Every snack is worth more tonight.",
	},
	{
		id = "DoubleDiamonds",
		name = "Double Diamonds",
		baseTarget = "JewelryStore",
		modifier = "DoubleTrouble",
		cashMultiplier = 2,
		requiredRank = 4,
		blurb = "Twice the guards, twice the jewels.",
	},
	{
		id = "IceRink",
		name = "The Ice Rink",
		baseTarget = "JewelryStore",
		modifier = "SlipperyFloors",
		cashMultiplier = 2.2,
		requiredRank = 4,
		blurb = "Someone waxed the marble. Slide carefully.",
	},
	{
		id = "TinyTellers",
		name = "Tiny Tellers",
		baseTarget = "CornerShop",
		modifier = "TinyThieves",
		cashMultiplier = 2.5,
		requiredRank = 3,
		blurb = "Shrink down and squeeze past everyone.",
	},
	{
		id = "SpeedBank",
		name = "Bank Blitz",
		baseTarget = "Bank",
		modifier = "SpeedRun",
		cashMultiplier = 1.8,
		requiredRank = 10,
		blurb = "In, vault, out. The clock is the real guard.",
	},
}

return {
	ChallengesPerWeek = 5,
	Challenges = Challenges,
	-- finish all five → this, once per week
	AllDoneReward = { cash = 2500, xp = 600, safeKeys = 2 },

	BigScores = BigScores,
	-- first Big Score escape of the week pays this extra (on top of the heist payout)
	BigScoreFirstEscape = { cash = 1000, xp = 250 },
	BigScoreBoardSize = 10,
}
