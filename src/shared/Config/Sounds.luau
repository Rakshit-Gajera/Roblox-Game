--!strict
--[[
	Sound IDs. These are EMPTY on purpose — we never guess asset IDs.
	Paste an ID like "rbxassetid://1234567890" to turn a sound on (see ASSETS_NEEDED.md).
	Empty sounds are skipped silently, so the game works without them.
]]

return {
	-- music
	MusicSneak = { id = "", volume = 0.35, looped = true },
	MusicChase = { id = "", volume = 0.45, looped = true },

	-- actions
	LootGrab = { id = "", volume = 0.7 },
	LootGrabRare = { id = "", volume = 0.8 },
	BagThrow = { id = "", volume = 0.6 },
	BagLand = { id = "", volume = 0.6 },
	CashSecured = { id = "", volume = 0.8 },
	DonutThrow = { id = "", volume = 0.6 },
	GadgetThrow = { id = "", volume = 0.6 },
	ChickenSqueak = { id = "", volume = 0.7 },
	SmokePoof = { id = "", volume = 0.7 },
	HideIn = { id = "", volume = 0.6 },
	HideOut = { id = "", volume = 0.6 },

	-- guards
	GuardHuh = { id = "", volume = 0.7 },
	GuardAlert = { id = "", volume = 0.9 },
	GuardSnore = { id = "", volume = 0.5 },
	GuardMunch = { id = "", volume = 0.6 },
	Caught = { id = "", volume = 0.9 },

	-- heist flow
	Alarm = { id = "", volume = 0.6 },
	CloseCall = { id = "", volume = 0.9 },
	StarPop = { id = "", volume = 0.8 },
	CashCount = { id = "", volume = 0.5 },
	LockpickTick = { id = "", volume = 0.5 },
	LockpickHit = { id = "", volume = 0.7 },
	LockpickMiss = { id = "", volume = 0.6 },
	JailDoor = { id = "", volume = 0.8 },
	UiClick = { id = "", volume = 0.5 },
}
