--!strict
--[[
	Economy — every money/XP number lives here. Systems never hard-code these.
	Tuning notes and tables: BALANCE.md. Sanity-check with: lune run tests/sim_progression

	Payout formula (prompt §12):
	  payout = baseLoot × targetMultiplier × modifierMultiplier
	           × (1 + PartyBonusPerExtraPlayer × (partySize − 1))
	           × gradeBonus × (1 + infamyBonus) × dailyBonus
	  gradeBonus  = 1 + GradeBonusPerStar × stars
	  infamyBonus = min(InfamyBonusPerLevel × infamy, InfamyBonusCap)
]]

local Economy = {
	StartingCash = 0,

	-- Payout multipliers
	PartyBonusPerExtraPlayer = 0.2, -- +20% per extra teammate
	FriendsXpBonus = 0.1, -- +10% XP when playing with Roblox friends
	GradeBonusPerStar = 0.15, -- 3 stars → ×1.45
	InfamyBonusPerLevel = 0.05,
	InfamyBonusCap = 0.5,
	FirstWinMultiplier = 2, -- first successful heist each UTC day
	HotTargetMultiplier = 2, -- Hot Target of the Day
	GroupCashBonus = 0.1, -- members of the game's Roblox group (M7)

	-- A failed heist still pays for loot that was already in the van.
	FailedHeistSecuredPayoutRatio = 1.0,

	-- XP per heist (M3 uses this; listed now so BALANCE.md has one source)
	Xp = {
		PerHeistCompleted = 40,
		PerStar = 20,
		PerCashEarned = 0.03, -- 1000 cash → +30 XP (stars matter more than raw cash)
		FailedHeistRatio = 0.4,
		RestBonusMax = 0.5, -- up to +50% XP while rested
		RestBonusPerOfflineHour = 0.05,
		RestBonusHeists = 3,
	},

	-- Difficulty and loot scaling by party size (prompt §5). Index = party size.
	PartyScaling = {
		{ guardMult = 1.0, visionMult = 1.0, alarmSpeedMult = 1.0, lootMult = 1.0 },
		{ guardMult = 1.35, visionMult = 1.05, alarmSpeedMult = 1.1, lootMult = 1.5 },
		{ guardMult = 1.7, visionMult = 1.1, alarmSpeedMult = 1.15, lootMult = 2.0 },
		{ guardMult = 2.0, visionMult = 1.15, alarmSpeedMult = 1.2, lootMult = 2.5 },
	},
}

return Economy
