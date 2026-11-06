--!strict
--[[
	Achievements (prompt §7). Each checks one number from your profile (see
	Logic/Achievements.values). `badgeId` = a Roblox badge to award too: create the badge on the
	Creator Dashboard and paste its id here (0 = no badge yet; see HUMAN_TODO.md).
]]

export type AchievementDef = {
	id: string,
	name: string,
	description: string,
	stat: string,
	atLeast: number,
	cash: number,
	title: string?,
	cosmetic: string?,
	badgeId: number,
}

local List: { AchievementDef } = {
	{
		id = "FirstGetaway",
		name = "First Getaway",
		description = "Escape from your first heist",
		stat = "escapes",
		atLeast = 1,
		cash = 100,
		cosmetic = "RookieTrail",
		badgeId = 0,
	},
	{
		id = "Regular",
		name = "Regular",
		description = "Escape from 25 heists",
		stat = "escapes",
		atLeast = 25,
		cash = 500,
		title = "Regular",
		badgeId = 0,
	},
	{
		id = "Veteran",
		name = "Veteran",
		description = "Escape from 100 heists",
		stat = "escapes",
		atLeast = 100,
		cash = 2500,
		title = "Veteran",
		badgeId = 0,
	},
	{
		id = "Phantom",
		name = "Phantom",
		description = "Earn the Ghost star 10 times",
		stat = "ghostRuns",
		atLeast = 10,
		cash = 800,
		title = "Phantom",
		cosmetic = "GhostAura",
		badgeId = 0,
	},
	{
		id = "Untouchable",
		name = "Untouchable",
		description = "Escape 10 times without being caught",
		stat = "untouchableRuns",
		atLeast = 10,
		cash = 800,
		title = "Untouchable",
		badgeId = 0,
	},
	{
		id = "Daredevil",
		name = "Daredevil",
		description = "Pull off 10 close calls",
		stat = "closeCalls",
		atLeast = 10,
		cash = 600,
		title = "Daredevil",
		cosmetic = "DaredevilTrail",
		badgeId = 0,
	},
	{
		id = "MythicHunter",
		name = "Mythic Hunter",
		description = "Get a Mythic item out",
		stat = "mythics",
		atLeast = 1,
		cash = 1500,
		title = "Mythic Hunter",
		cosmetic = "MythicAura",
		badgeId = 0,
	},
	{
		id = "Collector",
		name = "Collector",
		description = "Complete a collection set",
		stat = "setsCompleted",
		atLeast = 1,
		cash = 500,
		title = "Collector",
		badgeId = 0,
	},
	{
		id = "CrewPlayer",
		name = "Crew Player",
		description = "Finish 10 heists with a crew",
		stat = "crewHeists",
		atLeast = 10,
		cash = 700,
		title = "Team Player",
		badgeId = 0,
	},
	{
		id = "Dedicated",
		name = "Dedicated",
		description = "Reach a 7-day login streak",
		stat = "bestStreak",
		atLeast = 7,
		cash = 1000,
		title = "Dedicated",
		badgeId = 0,
	},
	{
		id = "Rank10",
		name = "Burglar",
		description = "Reach rank 10",
		stat = "rank",
		atLeast = 10,
		cash = 1000,
		badgeId = 0,
	},
	{
		id = "Rank20",
		name = "Vault Breaker",
		description = "Reach rank 20",
		stat = "rank",
		atLeast = 20,
		cash = 3000,
		badgeId = 0,
	},
	{
		id = "Rank30",
		name = "Legend",
		description = "Reach rank 30",
		stat = "rank",
		atLeast = 30,
		cash = 10000,
		title = "Living Legend",
		badgeId = 0,
	},
	{
		id = "Millionaire",
		name = "Millionaire",
		description = "Earn $1,000,000 in total",
		stat = "cashEarned",
		atLeast = 1000000,
		cash = 0,
		title = "Millionaire",
		badgeId = 0,
	},
}

local ById: { [string]: AchievementDef } = {}
for _, a in List do
	ById[a.id] = a
end

return { List = List, ById = ById }
