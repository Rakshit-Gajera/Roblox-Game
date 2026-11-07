--!strict
--[[
	Sound IDs. Most start with Roblox's BUILT-IN client sounds (rbxasset://sounds/...), which
	ship with every Roblox player, so the game isn't silent out of the box. They're simple
	placeholders: paste your own "rbxassetid://1234567890" over any of them (see ASSETS_NEEDED.md).
	Music and a few others are empty — empty sounds are skipped silently.
]]

return {
	-- music
	MusicSneak = { id = "", volume = 0.35, looped = true },
	MusicChase = { id = "", volume = 0.45, looped = true },

	-- actions
	LootGrab = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.7 },
	LootGrabRare = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.8 },
	BagThrow = { id = "rbxasset://sounds/swoosh.wav", volume = 0.6 },
	BagLand = { id = "rbxasset://sounds/collide.wav", volume = 0.6 },
	CashSecured = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.8 },
	DonutThrow = { id = "rbxasset://sounds/swoosh.wav", volume = 0.6 },
	GadgetThrow = { id = "rbxasset://sounds/swoosh.wav", volume = 0.6 },
	ChickenSqueak = { id = "rbxasset://sounds/snap.mp3", volume = 0.7 },
	SmokePoof = { id = "rbxasset://sounds/swoosh.wav", volume = 0.7 },
	HideIn = { id = "rbxasset://sounds/clickfast.wav", volume = 0.6 },
	HideOut = { id = "rbxasset://sounds/clickfast.wav", volume = 0.6 },

	-- guards
	GuardHuh = { id = "", volume = 0.7 },
	GuardAlert = { id = "rbxasset://sounds/collide.wav", volume = 0.9 },
	GuardSnore = { id = "", volume = 0.5 },
	GuardMunch = { id = "", volume = 0.6 },
	Caught = { id = "rbxasset://sounds/uuhhh.mp3", volume = 0.9 },

	-- heist flow
	Alarm = { id = "", volume = 0.6 },
	CloseCall = { id = "", volume = 0.9 },
	StarPop = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.8 },
	CashCount = { id = "rbxasset://sounds/clickfast.wav", volume = 0.5 },
	LockpickTick = { id = "rbxasset://sounds/clickfast.wav", volume = 0.5 },
	LockpickHit = { id = "rbxasset://sounds/snap.mp3", volume = 0.7 },
	LockpickMiss = { id = "rbxasset://sounds/collide.wav", volume = 0.6 },
	JailDoor = { id = "rbxasset://sounds/collide.wav", volume = 0.8 },
	UiClick = { id = "rbxasset://sounds/button.wav", volume = 0.5 },
}
