--!strict
--[[
	Hideout Raids (prompt M11) — async PvP, kid-friendly.

	  * Your VAULT ROOM has 7 defense slots: doors (lasers, alarm mats, sticky floors), floors
	    (alarm mats, sticky floors) and guard posts (Donut Dave, Biscuit, Sergeant Sharp).
	    Buy defenses once with cash, place them for free (a cash sink!).
	  * Others raid a copy of your vault while you're away. They can only take the VAULT OVERFLOW:
	    at most 20% of your *uncollected* Trophy Hall earnings (never your wallet), capped per raid.
	  * After any raid on you: an 8-hour shield. If your defenses catch the thief, YOU get paid.
	  * Raid log with Get Revenge. Raids are solo; crewmates can't raid each other.
	  * The Copycats' hideout is always there to raid (a bot vault), once every 30 minutes.
]]

export type DefenseDef = {
	id: string,
	name: string,
	icon: string,
	kind: string, -- "Laser" | "Alarm" | "Sticky" | "Post"
	slots: { string }, -- which slot kinds it fits: "door" | "floor" | "post"
	cost: number,
	rank: number,
	guard: string?, -- guard type for posts (Config/Guards)
	blurb: string,
}

local Defenses: { DefenseDef } = {
	{
		id = "LaserGrid",
		name = "Laser Grid",
		icon = "🔴",
		kind = "Laser",
		slots = { "door" },
		cost = 1200,
		rank = 8,
		blurb = "Blinking beams across a doorway. Touch one: ALARM.",
	},
	{
		id = "AlarmMat",
		name = "Alarm Mat",
		icon = "🚨",
		kind = "Alarm",
		slots = { "door", "floor" },
		cost = 600,
		rank = 8,
		blurb = "Step on it and every guard comes running.",
	},
	{
		id = "StickyFloor",
		name = "Sticky Floor",
		icon = "🟢",
		kind = "Sticky",
		slots = { "door", "floor" },
		cost = 800,
		rank = 8,
		blurb = "Gooey! Thieves move at half speed.",
	},
	{
		id = "DavePost",
		name = "Donut Dave's Post",
		icon = "🍩",
		kind = "Post",
		slots = { "post" },
		cost = 1500,
		rank = 8,
		guard = "DonutDave",
		blurb = "A guard who patrols this corner. Loves donuts.",
	},
	{
		id = "Kennel",
		name = "Biscuit's Kennel",
		icon = "🐶",
		kind = "Post",
		slots = { "post" },
		cost = 3000,
		rank = 12,
		guard = "Biscuit",
		blurb = "Biscuit sniffs out hidden thieves.",
	},
	{
		id = "SharpPost",
		name = "Sergeant Sharp's Post",
		icon = "🔦",
		kind = "Post",
		slots = { "post" },
		cost = 5000,
		rank = 16,
		guard = "SergeantSharp",
		blurb = "Flashlight, sharp eyes, checks hiding spots.",
	},
}

local ById: { [string]: DefenseDef } = {}
for _, d in Defenses do
	ById[d.id] = d
end

return {
	UnlockRank = 8, -- raid others and build defenses from this rank; you can only be raided from it too
	OverflowShare = 0.2, -- at most 20% of uncollected earnings
	MaxTake = 2500, -- and never more than this per raid
	MinTake = 100, -- vaults with less overflow aren't offered to raiders
	ShieldHours = 8,
	LeaseSeconds = 8 * 60, -- a raid in progress locks the vault for this long
	RankGap = 10, -- matchmaking: targets within this many ranks of you
	CooldownSeconds = 120, -- between your raids
	DefendReward = { cash = 200, xp = 60 }, -- your defenses caught a thief
	LogSize = 15,
	MaxPosts = 3,

	-- the Copycats' hideout: always raidable (a practice target), once per 30 minutes
	Copycats = {
		name = "The Copycats",
		cooldownSeconds = 30 * 60,
		takeBase = 150,
		takePerRank = 25,
		defense = { door1 = "AlarmMat", door2 = "StickyFloor", post1 = "DavePost" },
	},

	Defenses = Defenses,
	ById = ById,
}
