--!strict
--[[
	Template — the one default save for a brand-new player (prompt §14.5).
	When you add a field: add it here with a sensible default. Old saves get it automatically
	(Data/Migrations.reconcile). If you rename or reshape a field, bump VERSION and add a step
	in Data/Migrations.STEPS.
]]

local Daily = require(script.Parent.Parent.Logic.Daily)
local Hideout = require(script.Parent.Parent.Logic.Hideout)
local CrewJobs = require(script.Parent.Parent.Logic.CrewJobs)
local Weekly = require(script.Parent.Parent.Logic.Weekly)
local HubFun = require(script.Parent.Parent.Logic.HubFun)
local HotStreak = require(script.Parent.Parent.Logic.HotStreak)
local SeasonPass = require(script.Parent.Parent.Logic.SeasonPass)
local Raids = require(script.Parent.Parent.Logic.Raids)
local Pets = require(script.Parent.Parent.Logic.Pets)
local Trade = require(script.Parent.Parent.Logic.Trade)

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
		ghostRuns: number,
		untouchableRuns: number,
		crewHeists: number,
	},
	upgrades: { [string]: number }, -- upgrade id → level
	gadgets: { [string]: boolean }, -- owned gadget ids
	loadout: { string }, -- gadget ids, in slot order
	mastery: { [string]: MasteryRecord }, -- target id → record
	rest: { bonus: number, heistsLeft: number, lastSeen: number },
	unlocksSeen: { [string]: boolean },
	specialty: string, -- "" until chosen (rank 5+), see Config/Specialties
	daily: Daily.State, -- calendar, streak, contracts, safe (M6)
	hideout: Hideout.State, -- Trophy Hall income, Gadget Lab (M6)
	crew: CrewJobs.State, -- hired crew and side jobs (M6)
	trophies: { [string]: number }, -- Rare+ loot item id → how many
	bonusCharges: { [string]: number }, -- extra gadget charges for future heists
	-- M7: flex and collections
	catalog: { [string]: number }, -- every item ever secured → count (Loot Catalog)
	sets: { [string]: boolean }, -- completed collection sets
	achievements: { [string]: number }, -- achievement id → when earned (os.time)
	titles: { [string]: boolean }, -- earned title texts
	title: string, -- selected title ("" = rank name)
	cosmetics: { [string]: boolean }, -- earned auras / trails
	equipped: { Aura: string, Trail: string, Van: string },
	pets: Pets.State, -- owned pets (with their XP) and the one following you
	trade: Trade.Daily, -- trades today, cooldown, trade log
	social: { friendDays: { [string]: number } }, -- friend-join bonus: friend userId → day paid
	pity: number, -- heists in a row without Rare+ loot
	weekly: { week: string, loot: number, tier: string },
	codes: { [string]: boolean }, -- redeemed codes
	-- M8: weekly loop, live events, player crews
	weeklyChallenges: Weekly.State, -- 5 weekly challenges + Big Score best
	truckGrabs: { cycle: number, count: number }, -- armored-truck bags grabbed this cycle
	crewId: string, -- "" = not in a crew
	crewChest: { week: string, goals: number }, -- crew chest goals already paid to you
	hubFun: HubFun.State, -- Rooftop Run best/daily, practice bests
	streak: HotStreak.State, -- Hot Streak pot not banked yet (M9)
	raid: Raids.State, -- Hideout Raids: defenses, shield, raid log (M11)
	season: SeasonPass.State, -- Heist Pass + story progress for the current season (M10)
	likes: number, -- hideout likes received
	likesGiven: { [string]: number }, -- userId → day number liked (one like per hideout per day)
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
			ghostRuns = 0,
			untouchableRuns = 0,
			crewHeists = 0,
		},
		upgrades = { Speed = 0, Capacity = 0, Quiet = 0, Assist = 0 },
		gadgets = {},
		loadout = {},
		mastery = {},
		rest = { bonus = 0, heistsLeft = 0, lastSeen = now },
		unlocksSeen = {},
		specialty = "",
		daily = Daily.new(),
		hideout = Hideout.new(now),
		crew = CrewJobs.new(),
		trophies = {},
		bonusCharges = {},
		catalog = {},
		sets = {},
		achievements = {},
		titles = {},
		title = "",
		cosmetics = {},
		equipped = { Aura = "", Trail = "", Van = "" },
		pets = Pets.new(),
		trade = Trade.newDaily(),
		social = { friendDays = {} },
		pity = 0,
		weekly = { week = "", loot = 0, tier = "" },
		codes = {},
		weeklyChallenges = Weekly.new(),
		truckGrabs = { cycle = -1, count = 0 },
		crewId = "",
		crewChest = { week = "", goals = 0 },
		hubFun = HubFun.new(),
		streak = HotStreak.new(),
		season = SeasonPass.new(""),
		raid = Raids.new(),
		likes = 0,
		likesGiven = {},
		funnel = {},
		firstJoin = now,
		lastJoin = now,
		sessions = 0,
	}
end

return Template
