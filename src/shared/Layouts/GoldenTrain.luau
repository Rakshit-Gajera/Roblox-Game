--!nonstrict
-- (layout files are plain data with optional fields; nonstrict avoids false type errors)
--[[
	Golden Train (M8 live event). Only open for ten minutes every two hours (Config/LiveOps).

	      ┌─ CAR 1: display cases ─┬─ CAR 2: cargo ─┬─ CAR 3: gold vault ─┐ z = -5
	      │ case       case  crate │ crate   crate  │ crate   crate  VAULT│
	      │ ════════ aisle ════════╪════ aisle ═════╪═════ aisle ═════════│ z = 0
	      └────────[door]──────────┴─────[door]─────┴────────[door]───────┘ z = +5
	x = -50                    x = -17          x = +17                x = +50
	            PLATFORM  (spawn · plant · mail cart · getaway van beyond)
]]

local Kit = require(script.Parent.Parent.Util.LayoutKit)
local box, wallX, wallZ, wp = Kit.box, Kit.wallX, Kit.wallZ, Kit.wp

local GOLD = Color3.fromRGB(230, 185, 60)
local PAINT = Color3.fromRGB(120, 30, 40)
local WOOD = Color3.fromRGB(140, 100, 60)
local CRATE = Color3.fromRGB(150, 115, 70)

local CRATES = { -46, -10, 10, 22, 34 }

local objectives = {
	{ id = "case1", kind = "DisplayCase", pos = Vector3.new(-40, 1.75, -3.2) },
	{ id = "case2", kind = "DisplayCase", pos = Vector3.new(-26, 1.75, -3.2) },
	{ id = "goldvault", kind = "Vault", pos = Vector3.new(47, 2.5, 0) },
}
local loot = {
	{ pos = Vector3.new(-40, 4.05, -3.2), tag = "train", boost = 1.2, locked = "case1" },
	{ pos = Vector3.new(-26, 4.05, -3.2), tag = "train", boost = 1.2, locked = "case2" },
	{ pos = Vector3.new(43, 1.2, -2.5), tag = "train", boost = 1.8, locked = "goldvault" },
	{ pos = Vector3.new(43, 1.2, 2.5), tag = "train", boost = 1.5, locked = "goldvault" },
	{ pos = Vector3.new(20, 1.2, 12), tag = "train", boost = 0.8, always = true }, -- the mail cart
}
local crates = {}
for _, x in CRATES do
	table.insert(crates, box("Crate", Vector3.new(x, 1.5, -3.6), Vector3.new(3, 3, 2.6), CRATE, { asset = "Crate" }))
	table.insert(loot, { pos = Vector3.new(x, 3.6, -3.6), tag = "train", boost = 1 })
end

local aisle = { wp(-46, 0, 2), wp(-17, 0), wp(0, 0, 1), wp(17, 0), wp(40, 0, 2) }
local platform = { wp(-40, 11, 2), wp(40, 11, 2, true) }
local middle = { wp(-12, 0.5, 1, true), wp(12, 0.5, 2) }

local geometry = Kit.concat(
	{
		box(
			"Ground",
			Vector3.new(0, -0.5, 10),
			Vector3.new(200, 1, 120),
			Color3.fromRGB(110, 170, 90),
			{ material = "Grass" }
		),
		box(
			"Platform",
			Vector3.new(0, 0.05, 13),
			Vector3.new(120, 0.1, 16),
			Color3.fromRGB(190, 185, 175),
			{ material = "Concrete" }
		),
		box(
			"PlatformEdge",
			Vector3.new(0, 0.07, 5.8),
			Vector3.new(120, 0.1, 0.6),
			Color3.fromRGB(255, 220, 60),
			{ collide = false }
		),
		box("TrainFloor", Vector3.new(0, 0.08, 0), Vector3.new(100, 0.12, 10), WOOD, { material = "WoodPlanks" }),
		box(
			"Rail",
			Vector3.new(0, 0.1, -7),
			Vector3.new(160, 0.2, 0.4),
			Color3.fromRGB(90, 90, 95),
			{ collide = false }
		),
		box(
			"Rail",
			Vector3.new(0, 0.1, -9),
			Vector3.new(160, 0.2, 0.4),
			Color3.fromRGB(90, 90, 95),
			{ collide = false }
		),
		box("Gravel", Vector3.new(0, 0.03, -8), Vector3.new(160, 0.05, 6), Color3.fromRGB(120, 110, 100), {
			material = "Slate",
			collide = false,
		}),
		box(
			"MailCart",
			Vector3.new(20, 0.5, 12),
			Vector3.new(3, 1, 2),
			Color3.fromRGB(60, 80, 140),
			{ material = "Metal" }
		),
		box("Lamp", Vector3.new(-25, 5, 19), Vector3.new(0.6, 10, 0.6), Color3.fromRGB(50, 50, 55)),
		box("Lamp", Vector3.new(25, 5, 19), Vector3.new(0.6, 10, 0.6), Color3.fromRGB(50, 50, 55)),
		box("Bench", Vector3.new(0, 1, 18.5), Vector3.new(6, 2, 2), Color3.fromRGB(90, 65, 50), { asset = "Bench" }),
		box(
			"GoldTrim",
			Vector3.new(0, 11.8, 5.6),
			Vector3.new(100, 0.4, 0.3),
			GOLD,
			{ collide = false, material = "Metal" }
		),
		box(
			"GoldTrim",
			Vector3.new(0, 11.8, -5.6),
			Vector3.new(100, 0.4, 0.3),
			GOLD,
			{ collide = false, material = "Metal" }
		),
	},
	crates,
	wallX("CarSide", 5, -50.5, 50.5, { { -36, -32 }, { -3, 3 }, { 30, 34 } }, PAINT),
	wallX("CarBack", -5, -50.5, 50.5, {}, PAINT),
	wallZ("CarEnd", -50, -5, 5, {}, PAINT),
	wallZ("CarEnd", 50, -5, 5, {}, PAINT),
	wallZ("Coupling", -17, -5, 5, { { -2, 2 } }, Color3.fromRGB(70, 20, 30)),
	wallZ("Coupling", 17, -5, 5, { { -2, 2 } }, Color3.fromRGB(70, 20, 30))
)

local express = {
	name = "Golden Express",
	geometry = geometry,
	signs = {
		{
			text = "★ GOLDEN EXPRESS ★",
			pos = Vector3.new(0, 10.4, 5.6),
			size = Vector3.new(26, 2.4, 0.4),
			color = GOLD,
		},
	},
	lights = {
		{ pos = Vector3.new(-33, 9, 0), range = 26, brightness = 1.1 },
		{ pos = Vector3.new(0, 9, 0), range = 26, brightness = 1.1 },
		{ pos = Vector3.new(33, 9, 0), range = 26, brightness = 1.2 },
		{ pos = Vector3.new(-25, 10.5, 19), range = 24, brightness = 1.4 },
		{ pos = Vector3.new(25, 10.5, 19), range = 24, brightness = 1.4 },
	},
	playerSpawn = Vector3.new(-20, 3, 14),
	van = { pos = Vector3.new(-34, 0, 30), yaw = 90 },
	jail = { pos = Vector3.new(10, 0, 36), exit = Vector3.new(10, 3, 26) },
	entries = {
		{ name = "Car 1 door", pos = Vector3.new(-34, 3, 7) },
		{ name = "Car 2 door", pos = Vector3.new(0, 3, 7) },
		{ name = "Car 3 door", pos = Vector3.new(32, 3, 7) },
	},

	objectives = objectives,
	loot = loot,
	lootCount = { 8, 10 },

	cameras = {
		{ pos = Vector3.new(-49.3, 8, 0), yaw = -90 },
		{ pos = Vector3.new(0, 8, -4.3), yaw = 180 },
		{ pos = Vector3.new(16, 8, -4.3), yaw = 150 },
	},
	cameraCount = { 1, 2 },

	hide = {
		{ kind = "Box", pos = Vector3.new(-31, 1.75, -3), exit = Vector3.new(-31, 3, 1.5) },
		{ kind = "Box", pos = Vector3.new(4, 1.75, -3), exit = Vector3.new(4, 3, 1.5) },
		{ kind = "Box", pos = Vector3.new(28, 1.75, -3), exit = Vector3.new(28, 3, 1.5) },
		{ kind = "Plant", pos = Vector3.new(8, 2.5, 17.5), exit = Vector3.new(8, 3, 14.5) },
	},
	hideCount = { 3, 4 },

	donuts = { Vector3.new(-46, 3.4, -3.6), Vector3.new(10, 3.4, -3.6) },
	donutCount = { 1, 1 },

	disguises = { { pos = Vector3.new(-14, 3, -4.2) } },
	disguiseCount = { 1, 1 },

	routes = { aisle, platform, middle },
}

return {
	Id = "GoldenTrain",
	Variants = { express },
}
