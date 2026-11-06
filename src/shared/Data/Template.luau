--!strict
--[[
	Template — the one default save for a brand-new player (prompt §14.5).
	When you add a field: add it here with a sensible default. Old saves get it automatically
	(Data/Migrations.reconcile). If you rename or reshape a field, bump VERSION and add a step
	in Data/Migrations.STEPS.
]]

local Template = {}

Template.VERSION = 1

export type MasteryRecord = {
	stars: number, -- total stars ever earned on this target
	escapes: number,
	bestTime: number?,
	starTypes: { ghost: boolean, speedy: boolean, greedy: boolean },
}

export type Profile = {
	version: number,
	cash: number,
	xp: number,
	rank: number,
	infamy: number,
	stats: {
		heists: number,
		escapes: number,
		cashEarned: number,
		cashSpent: number,
		lootSecured: number,
		timesCaught: number,
		closeCalls: number,
		starsEarned: number,
	},
	upgrades: { [string]: number }, -- upgrade id → level
	gadgets: { [string]: boolean }, -- owned gadget ids
	loadout: { string }, -- gadget ids, in slot order
	mastery: { [string]: MasteryRecord }, -- target id → record
	rest: { bonus: number, heistsLeft: number, lastSeen: number },
	unlocksSeen: { [string]: boolean },
	specialty: string, -- "" until chosen (rank 5+), see Config/Specialties
	funnel: { [string]: boolean }, -- onboarding steps already logged (M4)
	firstJoin: number,
	lastJoin: number,
	sessions: number,
}

function Template.new(now: number): Profile
	return {
		version = Template.VERSION,
		cash = 0,
		xp = 0,
		rank = 1,
		infamy = 0,
		stats = {
			heists = 0,
			escapes = 0,
			cashEarned = 0,
			cashSpent = 0,
			lootSecured = 0,
			timesCaught = 0,
			closeCalls = 0,
			starsEarned = 0,
		},
		upgrades = { Speed = 0, Capacity = 0, Quiet = 0, Assist = 0 },
		gadgets = {},
		loadout = {},
		mastery = {},
		rest = { bonus = 0, heistsLeft = 0, lastSeen = now },
		unlocksSeen = {},
		specialty = "",
		funnel = {},
		firstJoin = now,
		lastJoin = now,
		sessions = 0,
	}
end

return Template
