--!strict
--[[
	Community and weekly competition settings (prompt §9, §10).

	GroupId: your Roblox group's id (0 = group bonus off). Members get +GroupCashBonus cash
	(Config/Economy). See HUMAN_TODO.md for creating the group.
]]

return {
	GroupId = 0,

	-- Weekly leaderboard: loot secured this week (resets Monday 00:00 UTC).
	-- Everyone who passes a threshold earns that week's tier title — not just the top 100.
	WeeklyTiers = {
		{ name = "Bronze", score = 3000, cash = 300 },
		{ name = "Silver", score = 12000, cash = 800 },
		{ name = "Gold", score = 40000, cash = 2000 },
		{ name = "Diamond", score = 120000, cash = 5000 },
	},
	LeaderboardSize = 50,
	LeaderboardRefreshSeconds = 120,

	-- Pity system (prompt §4.7): after this many heists without Rare-or-better loot,
	-- the next heist guarantees one.
	PityHeists = 4,

	-- Cross-server announcements (MessagingService topic)
	AnnounceTopic = "LootLegendsAnnounce",
}
