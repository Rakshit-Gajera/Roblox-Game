--!strict
--[[
	Player crews (prompt §10, M8) — real friends who team up under a name and a tag.
	(Not to be confused with Config/Crew.luau: the NPC crew you send on side jobs.)

	  * Create a crew (rank 3+, costs cash), invite people in the same server, they accept.
	  * Your [TAG] shows on your nametag.
	  * Crew Chest: everyone's secured loot fills it each week. Each goal reached pays every member.
	  * Crew board: crews ranked by this week's chest.
	Names and tags go through Roblox text filtering (TextService) before anyone else sees them.
]]

return {
	CreateRank = 3,
	CreateCost = 2500,
	MaxMembers = 8,
	NameMin = 3,
	NameMax = 20,
	TagMin = 2,
	TagMax = 4,
	InviteSeconds = 60,

	-- weekly chest goals; each pays every member once (claimed when they're next online)
	ChestGoals = {
		{ loot = 10000, cash = 400, xp = 100 },
		{ loot = 30000, cash = 900, xp = 250 },
		{ loot = 75000, cash = 2000, xp = 500 },
		{ loot = 150000, cash = 4000, xp = 1000 },
	},

	-- crew level from all-time chest loot (shown next to the name)
	LevelLoot = { 0, 20000, 60000, 150000, 300000, 600000, 1000000 },

	BoardSize = 10,
	FlushSeconds = 60, -- how often a server pushes its members' loot into the crew store
}
