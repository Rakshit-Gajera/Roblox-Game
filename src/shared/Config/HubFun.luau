--!strict
--[[
	Things to do in the Hub between heists (prompt §6: "a small, lively plaza").

	  Rooftop Run   a parkour course up the west side of the plaza, timed. First finish each
	                UTC day pays a little; your best time is saved; fastest runs in the server
	                show on a board at the top.
	  Jump pads     bouncy pads that launch you into the air (just for fun)
	  Practice      try the Lockpick / Hack / Safe Crack mini-games with no guards. Best times saved.
	  Dance floor   flashing tiles (type /e dance)
	  Hub life      news ticker with real things that happen in the server, Officer Snooze napping
	                on a bench, Biscuit the dog wandering about, chatty tourists, pigeons.
]]

return {
	Parkour = {
		MinSeconds = 10, -- faster than this is impossible: ignored
		DailyCash = 150, -- first finish of each UTC day
		DailyXp = 40,
		Title = "Rooftop Runner", -- first finish ever
		BoardSize = 5,
	},

	JumpPadPower = 105, -- upward speed (studs/s): about 28 studs high

	-- mini-game practice: same difficulty as in heists, but no guards and no reward
	Practice = {
		{ kind = "Lockpick", name = "Lock Practice", objective = "LockedDoor" },
		{ kind = "Hack", name = "Hack Practice", objective = "Terminal" },
		{ kind = "SafeCrack", name = "Safe Practice", objective = "Vault" },
	},

	NewsEverySeconds = 20,
	NewsKeep = 8, -- how many recent happenings the ticker remembers

	-- what tourists say as they wander about (plus live rumours built from real events)
	Chatter = {
		"I heard the vault at the Bank needs a KEYCARD...",
		"Somebody said the guards LOVE donuts.",
		"Is that the Golden Train whistle?",
		"Have you tried the Rooftop Run? I fell off. Twice.",
		"Shh! Officer Snooze is sleeping.",
		"I lost my sunglasses at the Jewelry Store. Again.",
		"My cousin hides in cardboard boxes. Works every time.",
		"Rumour says there's a Golden Toaster somewhere...",
	},

	SnoozeLines = {
		"Huh?! I wasn't sleeping! I was... resting my eyes.",
		"Five more minutes, Sarge...",
		"Is it donut o'clock?",
		"Nothing to see here. Zzz...",
		"Who poked me? I'll find you. After my nap.",
	},
	BiscuitLines = { "Woof!", "*happy wiggle*", "Arf arf!", "*rolls over*", "♥ ♥ ♥" },
}
