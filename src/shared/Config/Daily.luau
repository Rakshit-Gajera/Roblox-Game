--!strict
--[[
	Daily systems (prompt §9). All resets happen at 00:00 UTC (Util/TimeKeys).

	Rules worth knowing (and tested in tests/daily.spec.luau):
	  * The 7-day calendar advances one step per day you claim. Missing days never resets it.
	  * Streak: +1 for each consecutive day. One missed day is covered by a free shield
	    (one per ISO week). Losing a streak only resets the flair, never any reward.
	  * Away 3+ days → a comeback gift waits for you.
]]

export type Reward = {
	cash: number?,
	xp: number?,
	charges: { [string]: number }?, -- bonus gadget charges for future heists
	safeKeys: number?, -- extra Mystery Safe opens
}

return {
	-- 7-day reward calendar; day 7 is the big one
	Calendar = {
		{ cash = 150 },
		{ cash = 250 },
		{ charges = { Donut = 3 } },
		{ cash = 400 },
		{ safeKeys = 1 },
		{ cash = 600 },
		{ cash = 1000, safeKeys = 2 },
	} :: { Reward },

	StreakShieldsPerWeek = 1,

	ComebackDays = 3,
	ComebackGift = { cash = 750, safeKeys = 1 } :: Reward,

	-- Daily Mystery Safe: one free open per day (+ keys). Odds are shown in the UI.
	MysterySafe = {
		{ weight = 40, label = "$150", reward = { cash = 150 } },
		{ weight = 25, label = "$400", reward = { cash = 400 } },
		{ weight = 15, label = "3 bonus Donuts", reward = { charges = { Donut = 3 } } },
		{ weight = 12, label = "150 XP", reward = { xp = 150 } },
		{ weight = 6, label = "$1,500 jackpot", reward = { cash = 1500 } },
		{ weight = 2, label = "$5,000 MEGA jackpot", reward = { cash = 5000 } },
	} :: { { weight: number, label: string, reward: Reward } },

	-- Daily contracts: 3 per day, one free reroll. `stat` is counted from heist results.
	-- `min/max` = how many; `perUnit` scales the reward with the amount asked.
	ContractsPerDay = 3,
	Contracts = {
		{ id = "Escapes", text = "Escape from %d heists", stat = "escapes", min = 2, max = 4, cash = 120, xp = 40 },
		{ id = "Stars", text = "Earn %d stars", stat = "stars", min = 4, max = 8, cash = 60, xp = 20 },
		{ id = "Ghost", text = "Get the Ghost star %d times", stat = "ghost", min = 1, max = 2, cash = 250, xp = 60 },
		{
			id = "Loot",
			text = "Secure $%d of loot",
			stat = "loot",
			min = 800,
			max = 2000,
			step = 100,
			cash = 0.25,
			xp = 0.05,
		},
		{ id = "Rare", text = "Secure %d Rare-or-better items", stat = "rares", min = 1, max = 3, cash = 200, xp = 50 },
		{
			id = "Objectives",
			text = "Crack or pick %d locks",
			stat = "objectives",
			min = 2,
			max = 4,
			cash = 150,
			xp = 40,
			minRank = 4,
		},
		{
			id = "Donuts",
			text = "Distract guards with %d donuts",
			stat = "donuts",
			min = 2,
			max = 4,
			cash = 90,
			xp = 25,
			minRank = 2,
		},
		{
			id = "Untouchable",
			text = "Escape %d times without getting caught",
			stat = "untouchable",
			min = 1,
			max = 3,
			cash = 180,
			xp = 50,
		},
		{
			id = "Crew",
			text = "Finish %d heists with a crew",
			stat = "crewHeists",
			min = 1,
			max = 2,
			cash = 220,
			xp = 60,
		},
	},
}
