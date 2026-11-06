--!strict
-- Heist gameplay tuning: movement, noise, bags, catching, jail. Per-target numbers live in Targets.

local Heist = {
	-- Studio testing: true = everyone starts in the Hub (skips the auto-started first heist).
	-- Set to false to test the first-time experience. Published games ignore this.
	StudioStartInHub = true,

	-- How long after joining a brand-new player's first heist auto-starts.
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
		JailbreakTimeLimit = 15,
	},

	Alarm = {
		GuardSpeedMult = 1.25,
	},

	-- Objectives: which mini-game each one uses and how hard it is (prompt §4.6).
	-- Failing makes noise at the spot (guards come to look), and you can try again.
	Objectives = {
		DisplayCase = {
			minigame = "Lockpick",
			action = "Pick lock",
			options = { pins = 2, timeLimit = 9, tolerance = 26 },
		},
		LockedDoor = {
			minigame = "Lockpick",
			action = "Pick lock",
			options = { pins = 3, timeLimit = 11, tolerance = 22 },
		},
		Safe = {
			minigame = "SafeCrack",
			action = "Crack safe",
			options = { numbers = 2, timeLimit = 16, tolerance = 4 },
		},
		Vault = {
			minigame = "SafeCrack",
			action = "Crack vault",
			options = { numbers = 3, timeLimit = 22, tolerance = 4 },
		},
		Terminal = { minigame = "Hack", action = "Hack", options = { pairs = 4, timeLimit = 14 } },
		DepositBox = {
			minigame = "Lockpick",
			action = "Pick lock",
			options = { pins = 2, timeLimit = 8, tolerance = 26 },
		},
		-- the Bank vault: needs the keycard, then drills for DrillSeconds (noisy!) — no mini-game
		TimedVault = { minigame = "", action = "Start drill", options = {} },
		DrillSeconds = 15,
		-- Museum (M9): lasers trip the alarm; the terminal hack switches them off with the cameras
		LaserTripCooldown = 3,
		DrillNoiseRadius = 24,
		FailNoiseRadius = 16,
		CamerasOffSeconds = 40, -- after hacking the security terminal
	},

	-- Disguises: guards barely notice you while you walk. Running blows your cover.
	Disguise = {
		Duration = 45,
		SuspicionMult = 0.08, -- empty-handed
		SuspicionMultWithBag = 0.35, -- "why is the janitor carrying a sack?"
	},

	-- Security cameras (Jewelry Store and up)
	Cameras = {
		Range = 34,
		Angle = 46,
		SpotTime = 0.9, -- seconds in view before the alarm trips
		SweepPeriod = 7,
	},

	-- Random events: at most one per heist (prompt §4.3). See Config/Events.
	EventChance = 0.5,

	-- Server checks for movement speed (anti-cheat). Generous to avoid false positives.
	AntiCheat = {
		MaxSpeedTolerance = 1.6, -- allowed multiple of the expected max speed
	},
}

return Heist
