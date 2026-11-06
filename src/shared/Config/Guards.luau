--!strict
--[[
	Guard personalities (prompt §4.4). The GuardService state machine reads these numbers.

	visionRange  – studs a guard can see
	visionAngle  – full cone angle in degrees
	suspicionRate – how fast the "?" meter fills per second when he sees you (scaled by distance)
	hearingMult  – multiplies noise radius for this guard
	doze         – chance per patrol stop to fall asleep, and nap length
	donutRadius  – how far away a thrown donut catches his attention (0 = ignores donuts)
]]

export type GuardTypeDef = {
	id: string,
	displayName: string,
	color: Color3,
	walkSpeed: number,
	chaseSpeed: number,
	visionRange: number,
	visionAngle: number,
	suspicionRate: number,
	suspicionDecay: number,
	hearingMult: number,
	dozeChance: number,
	dozeTime: { number },
	donutRadius: number,
	donutEatTime: number,
	searchTime: number,
	loseSightTime: number,
	checksHidingSpots: boolean,
	lines: { [string]: { string } },
}

local Guards: { [string]: GuardTypeDef } = {
	Snooze = {
		id = "Snooze",
		displayName = "Officer Snooze",
		color = Color3.fromRGB(60, 90, 170),
		walkSpeed = 6,
		chaseSpeed = 15,
		visionRange = 30,
		visionAngle = 80,
		suspicionRate = 0.5,
		suspicionDecay = 0.35,
		hearingMult = 0.8,
		dozeChance = 0.5,
		dozeTime = { 5, 9 },
		donutRadius = 30,
		donutEatTime = 6,
		searchTime = 6,
		loseSightTime = 3.5,
		checksHidingSpots = false,
		lines = {
			Patrol = { "Hmm hmm hmmm...", "Quiet night. Love it.", "Just 5 more hours..." },
			Doze = { "Zzz...", "Zzz... five more minutes...", "Zzz... mmm, pancakes..." },
			Wake = { "Wha--? Who's there?!", "I'm awake! Totally awake!" },
			Suspicious = { "Huh?", "Must be the wind...", "Did that shelf just move?" },
			Search = { "Come out, come out...", "I know I heard something.", "Mr. Mouse? Is that you?" },
			Chase = { "HEY! Stop right there!", "THIEF! THIEEEF!", "Come back here!" },
			Return = { "Eh. Must've been nothing.", "Back to my rounds.", "Nobody's here. Probably." },
			Donut = { "Ooh! A donut!", "Is that... sprinkles?!", "Don't mind if I do!" },
			Catch = { "Gotcha!", "Into the cell you go!", "Nice try, sneaky!" },
		},
	},
	DonutDave = {
		id = "DonutDave",
		displayName = "Donut Dave",
		color = Color3.fromRGB(200, 120, 60),
		walkSpeed = 7,
		chaseSpeed = 15.5,
		visionRange = 34,
		visionAngle = 85,
		suspicionRate = 0.65,
		suspicionDecay = 0.3,
		hearingMult = 1,
		dozeChance = 0,
		dozeTime = { 0, 0 },
		donutRadius = 55,
		donutEatTime = 9,
		searchTime = 7,
		loseSightTime = 3.5,
		checksHidingSpots = false,
		lines = {
			Patrol = { "I could go for a snack...", "Is it lunch yet?" },
			Suspicious = { "Huh? Who's there?", "Did someone say donuts?" },
			Search = { "I know someone's here..." },
			Chase = { "HEY! Stop!", "Nobody escapes Donut Dave!" },
			Return = { "Nobody here. Snack time soon." },
			Donut = { "DONUT!!", "Sprinkles! My weakness!", "Free donut? Best night ever!" },
			Catch = { "Caught ya!" },
		},
	},
	SergeantSharp = {
		id = "SergeantSharp",
		displayName = "Sergeant Sharp",
		color = Color3.fromRGB(40, 50, 70),
		walkSpeed = 8,
		chaseSpeed = 17,
		visionRange = 44,
		visionAngle = 70,
		suspicionRate = 0.9,
		suspicionDecay = 0.25,
		hearingMult = 1.2,
		dozeChance = 0,
		dozeTime = { 0, 0 },
		donutRadius = 12,
		donutEatTime = 3,
		searchTime = 10,
		loseSightTime = 5,
		checksHidingSpots = true,
		lines = {
			Patrol = { "Everything by the book.", "Stay sharp. Always." },
			Suspicious = { "Something's off.", "I saw that." },
			Search = { "Checking the lockers.", "You can't hide forever." },
			Chase = { "Freeze!", "Halt!" },
			Return = { "Area clear. For now." },
			Donut = { "A donut? ...Just one bite." },
			Catch = { "Sharp as ever." },
		},
	},
}

return Guards
