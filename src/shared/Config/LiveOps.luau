--!strict
--[[
	LiveOps schedule (prompt §14.6). All times are UTC strings ("2026-11-14" or "2026-11-14T18:00:00Z").
	Edit this file to schedule events without touching systems.
	At startup (M8) the server also reads overrides from the DataStore key "LiveOpsOverrides" — see README.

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
		ArmoredTruck = { everySeconds = 15 * 60, offsetSeconds = 0, durationSeconds = 60 },
		GoldenTrain = { everySeconds = 2 * 3600, offsetSeconds = 30 * 60, durationSeconds = 10 * 60 },
	},

	-- Shown on the Hub update board (M4)
	UpdateBoard = {
		title = "Grand Opening!",
		lines = { "The Corner Shop is open for business.", "Officer Snooze is on duty. Mostly." },
		nextUpdate = "2026-11-20T16:00:00Z",
	},
}
