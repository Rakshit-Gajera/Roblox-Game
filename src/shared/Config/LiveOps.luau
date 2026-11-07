--!strict
--[[
	LiveOps schedule (prompt §14.6). All times are UTC strings ("2026-11-14" or "2026-11-14T18:00:00Z").
	Edit this file to schedule events without touching systems.
	At startup (M8) the server also reads overrides from the DataStore "LiveOps_v1", key "Overrides" —
	see README §8. Anything set there replaces the matching section here, without an update.

	Fixed-clock live events in the Hub (M8) use `LiveEvents` so every server shows the same countdown.
]]

return {
	-- Weekend events and other timed multipliers
	Events = {
		{
			id = "LaunchWeekendXP",
			name = "Launch Weekend: 2× XP",
			starts = "2026-12-05",
			ends = "2026-12-07T23:59:59Z",
			xpMultiplier = 2,
			cashMultiplier = 1,
		},
	},

	-- Every Saturday and Sunday (UTC), automatically. Set enabled = false to switch it off.
	Weekend = { enabled = true, name = "Weekend Heist Fest: 1.5× XP", xpMultiplier = 1.5, cashMultiplier = 1 },

	-- Force a daily modifier on a given UTC date (otherwise it's rolled from the date).
	ModifierOverrides = {
		-- ["2026-12-25"] = "TinyThieves",
	},

	-- Weekly Big Score definitions (M8), keyed by ISO week
	WeeklyBigScores = {
		-- ["2026W50"] = { id = "CheeseFactory", name = "The Cheese Factory", baseTarget = "CornerShop", modifier = "DoubleTrouble" },
	},

	-- Hub live events on a fixed UTC clock (M8)
	LiveEvents = {
		-- a truck parks in the Hub and spills cash bags: grab up to `perPlayer` of them in 60 s
		ArmoredTruck = {
			everySeconds = 15 * 60,
			offsetSeconds = 0,
			durationSeconds = 60,
			bags = 14,
			perPlayer = 3,
			bagCash = 60, -- + bagCashPerRank × rank
			bagCashPerRank = 12,
		},
		-- the Golden Train event heist: a golden van in the Hub while it runs (rank 3+)
		GoldenTrain = { everySeconds = 2 * 3600, offsetSeconds = 30 * 60, durationSeconds = 10 * 60 },
	},

	-- Testing in Studio: the truck comes every 3 minutes (first one 20 s after you press Play) and
	-- the Golden Train is always open, so you don't have to wait for the real clock. Live servers
	-- always use the real schedule above.
	StudioDemo = true,

	-- Shown on the Hub update board (M4)
	UpdateBoard = {
		title = "Night at the Museum!",
		lines = {
			"NEW: the Museum (rank 16) — lasers, Biscuit the dog, statues on carts.",
			"NEW: a Getaway Chase after every escape, and Hot Streaks for solo thieves.",
			"NEW: the Bank, the Golden Train, the Armored Truck, weekly challenges and Crews.",
			"NEW: Rooftop Run, jump pads and a practice range right here in the Hub!",
			"NEW: pets, trading, van paint jobs, Go Legendary — and a bonus for joining friends!",
		},
		nextUpdate = "2026-12-04T16:00:00Z",
	},
}
