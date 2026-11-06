--!strict
-- Heist gameplay tuning: movement, noise, bags, catching, jail. Per-target numbers live in Targets.

local Heist = {
	-- How long after joining before a solo heist auto-starts (until the Hub exists in M4).
	AutoStartDelay = 3,
	-- Seconds the recap stays up before "Play Again" auto-focuses.
	RecapMinSeconds = 2,

	Movement = {
		WalkSpeed = 14,
		SprintSpeed = 22,
		-- At full bag the player moves this much slower (0.35 = 35% slower).
		MaxBagSlowdown = 0.35,
	},

	-- Noise rings: guards within the radius hear you and come look.
	Noise = {
		WalkRadius = 0, -- walking is silent
		SprintRadius = 20,
		HeavyBagExtraRadius = 7, -- added while moving with a bag ≥ HeavyBagRatio full
		HeavyBagRatio = 0.6,
		LandRadius = 14, -- thrown bag or donut hitting the floor
		TickInterval = 0.25, -- how often the server checks player noise
	},

	Bag = {
		BaseCapacity = 10, -- weight units
		ThrowSpeed = 48,
		ThrowUpSpeed = 26,
		ThrowCooldown = 0.6,
		PickupRange = 10, -- max distance for prompts on dropped bags
	},

	Donut = {
		ThrowSpeed = 42,
		ThrowUpSpeed = 22,
		MaxCarried = 3,
		Lifetime = 20, -- donut disappears after this long if nobody eats it
	},

	Catch = {
		Radius = 3.6, -- a chasing guard within this distance tags you
		CloseCallSeconds = 1.0, -- escaped a chase with less than this to spare → CLOSE CALL
	},

	Jail = {
		JailbreaksPerHeist = 1, -- solo / whole crew jailed: one free Jailbreak
		JailbreakPins = 3,
		JailbreakTimeLimit = 10,
	},

	Alarm = {
		GuardSpeedMult = 1.25,
	},

	-- Server checks for movement speed (anti-cheat). Generous to avoid false positives.
	AntiCheat = {
		MaxSpeedTolerance = 1.6, -- allowed multiple of the expected max speed
	},
}

return Heist
