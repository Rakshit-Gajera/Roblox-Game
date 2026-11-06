--!nonstrict
-- (layout files are plain data with optional fields; nonstrict avoids false type errors)
--[[
	Corner Shop layout (tier 1, tutorial target). Three variants; one is picked per run,
	then Logic/Placement picks which candidate loot / hiding / donut / disguise spots are used.

	CLASSIC                                         LATE NIGHT
	z=-20 ┌─────────── back wall ─────[back door]┐  ┌─[office]──── fridge ────────[back door]┐
	      │ SHELF  SHELF     │ BACK ROOM (safe)  │  │ safe  │                                │
	      │  S1     S2       └──[door]───────────┤  │───────┘   ══════ shelf ══════          │
	      │ fridge                 COUNTER + till│  │            ══════ shelf ══════  COUNTER │
	z=+20 └──────────[front door]────────────────┘  └──────────[front door]──────────────────┘

	RENOVATION = Classic mirrored (back room on the left) plus scaffolding and paint cans.

	All positions are studs from the heist origin; floor y = 0; the street is +z.
]]

local Kit = require(script.Parent.Parent.Util.LayoutKit)
local box, wallX, wallZ, wp = Kit.box, Kit.wallX, Kit.wallZ, Kit.wp

local FLOOR = Color3.fromRGB(235, 222, 196)
local WALL = Color3.fromRGB(245, 160, 120)
local WALL_IN = Color3.fromRGB(255, 236, 205)
local SHELF = Color3.fromRGB(120, 180, 230)
local WOOD = Color3.fromRGB(190, 140, 80)

-- The building shell every variant shares: floor, outer walls with front + back doors.
local function shell(): { Kit.Box }
	return Kit.concat(
		Kit.outdoors(30, 20, -20),
		{
			box(
				"Floor",
				Vector3.new(0, 0.06, 0),
				Vector3.new(60, 0.12, 40),
				FLOOR,
				{ material = "WoodPlanks", slippery = true }
			),
			box("Lamp", Vector3.new(-12, 6, 30), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
			box("Lamp", Vector3.new(14, 6, 30), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
			box(
				"Dumpster",
				Vector3.new(10, 2.5, -27),
				Vector3.new(6, 5, 4),
				Color3.fromRGB(40, 120, 70),
				{ asset = "Dumpster" }
			),
		},
		wallX("FrontWall", 20, -30.5, 30.5, { { -4, 4 } }, WALL),
		wallX("BackWall", -20, -30.5, 30.5, { { 22, 27 } }, WALL),
		wallZ("LeftWall", -30, -20, 20, {}, WALL),
		wallZ("RightWall", 30, -20, 20, {}, WALL)
	)
end

local SHARED = {
	signs = {
		{
			text = "CORNER SHOP",
			pos = Vector3.new(0, 13.5, 20.6),
			size = Vector3.new(20, 3, 0.4),
			color = Color3.fromRGB(255, 220, 70),
		},
	},
	lights = {
		{ pos = Vector3.new(-14, 10, 0), range = 34, brightness = 1.2 },
		{ pos = Vector3.new(14, 10, 6), range = 30, brightness = 1.2 },
		{ pos = Vector3.new(17, 9, -14), range = 22, brightness = 0.8 },
		{ pos = Vector3.new(-12, 11.5, 30), range = 24, brightness = 1.5 },
		{ pos = Vector3.new(14, 11.5, 30), range = 24, brightness = 1.5 },
	},
	playerSpawn = Vector3.new(16, 3, 38),
	van = { pos = Vector3.new(-22, 0, 40), yaw = 90 },
	jail = { pos = Vector3.new(-20, 0, -33), exit = Vector3.new(-20, 3, -25) },
	entries = {
		{ name = "Front Door", pos = Vector3.new(0, 3, 22) },
		{ name = "Back Door", pos = Vector3.new(24.5, 3, -22) },
	},
}

local function withShared(v: { [string]: any }): any
	for k, val in SHARED do
		if v[k] == nil then
			v[k] = val
		end
	end
	return v
end

-- ── CLASSIC ─────────────────────────────────────────────────────────────

local classicRoute = {
	wp(4, 15, 3, true), -- Snooze's favourite chair
	wp(13, 3),
	wp(13, -14, 2, true), -- back room
	wp(13, 3),
	wp(-2, -4),
	wp(-2, -15),
	wp(-14, -15, 1),
	wp(-24, -13),
	wp(-24, 13, 2, true), -- by the fridge
	wp(-14, 13),
}

local classic = withShared({
	name = "Classic",
	geometry = Kit.concat(
		shell(),
		wallX("BackRoomWall", -8, 4, 30, { { 10, 16 } }, WALL_IN),
		wallZ("BackRoomSide", 4, -20, -8, {}, WALL_IN),
		{
			box(
				"BackRoomFloor",
				Vector3.new(17, 0.08, -14),
				Vector3.new(26, 0.12, 12),
				Color3.fromRGB(180, 175, 170),
				{ material = "Concrete", slippery = true }
			),
			box("Shelf", Vector3.new(-20, 3, -3), Vector3.new(3, 6, 18), SHELF, { asset = "Shelf" }),
			box("Shelf", Vector3.new(-8, 3, -3), Vector3.new(3, 6, 18), SHELF, { asset = "Shelf" }),
			box(
				"Fridge",
				Vector3.new(-28.5, 4, 8),
				Vector3.new(2, 8, 14),
				Color3.fromRGB(210, 240, 255),
				{ asset = "Fridge", material = "Glass", transparency = 0.2 }
			),
			box(
				"Counter",
				Vector3.new(17, 1.75, 11),
				Vector3.new(14, 3.5, 3),
				Color3.fromRGB(170, 110, 70),
				{ asset = "Counter", material = "Wood" }
			),
			box(
				"Register",
				Vector3.new(20, 4.2, 11),
				Vector3.new(2, 1.4, 1.6),
				Color3.fromRGB(60, 60, 70),
				{ asset = "Register" }
			),
			box(
				"Crate",
				Vector3.new(26, 2, -17),
				Vector3.new(4, 4, 4),
				WOOD,
				{ asset = "Crate", material = "WoodPlanks" }
			),
			box(
				"Crate",
				Vector3.new(21.5, 1.5, -18),
				Vector3.new(3, 3, 3),
				WOOD,
				{ asset = "Crate", material = "WoodPlanks" }
			),
			box(
				"BreakTable",
				Vector3.new(9, 1.5, -12.5),
				Vector3.new(4, 3, 3),
				Color3.fromRGB(150, 150, 160),
				{ asset = "Table" }
			),
			box(
				"SnoozeChair",
				Vector3.new(4, 1, 17.5),
				Vector3.new(2.5, 2, 2.5),
				Color3.fromRGB(90, 70, 160),
				{ asset = "Chair" }
			),
		}
	),
	signs = {
		SHARED.signs[1],
		{
			text = "STAFF ONLY",
			pos = Vector3.new(13, 9.5, -7.4),
			size = Vector3.new(6, 1.4, 0.2),
			color = Color3.fromRGB(255, 255, 255),
		},
	},

	objectives = {
		{ id = "safe", kind = "Safe", pos = Vector3.new(27, 1.75, -11) },
	},

	loot = {
		{ pos = Vector3.new(20, 5.3, 11), tag = "register", boost = 1, always = true },
		{ pos = Vector3.new(13, 4.1, 11), tag = "counter", boost = 1.4 },
		{ pos = Vector3.new(24.5, 4.1, 11), tag = "counter", boost = 1.2 },
		{ pos = Vector3.new(-18, 3.2, -9), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(-22, 3.2, 1), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(-18.2, 3.2, 4), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(-6, 3.2, -6), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(-10, 3.2, 3), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(-6.2, 3.2, -10), tag = "shelf", boost = 1.2 },
		{ pos = Vector3.new(-26.8, 3, 4), tag = "shelf", boost = 1.2 },
		{ pos = Vector3.new(23, 1, -13), tag = "storage", boost = 1.5 },
		{ pos = Vector3.new(17, 1, -17.5), tag = "storage", boost = 1.3 },
		{ pos = Vector3.new(27, 4.2, -11), tag = "safe", boost = 2, locked = "safe" },
	},
	lootCount = { 8, 10 },

	hide = {
		{ kind = "Locker", pos = Vector3.new(6, 3.5, -18), exit = Vector3.new(6, 3, -15) },
		{ kind = "Box", pos = Vector3.new(-27, 1.75, -17.5), exit = Vector3.new(-23.5, 3, -17) },
		{ kind = "Plant", pos = Vector3.new(-9, 2.5, 17.5), exit = Vector3.new(-9, 3, 14.5) },
		{ kind = "Box", pos = Vector3.new(-1, 1.75, 8), exit = Vector3.new(2.5, 3, 8) },
		{ kind = "Plant", pos = Vector3.new(27.5, 2.5, 17.5), exit = Vector3.new(24.5, 3, 17) },
	},
	hideCount = { 3, 4 },

	donuts = { Vector3.new(9, 3.4, -12.5), Vector3.new(23, 4.1, 12), Vector3.new(-26.8, 3, 12) },
	donutCount = { 1, 2 },

	disguises = { { pos = Vector3.new(28.3, 3, 3) }, { pos = Vector3.new(-10, 3, -26) } },
	disguiseCount = { 1, 1 },

	routes = { classicRoute, Kit.reversed(classicRoute) },
})

-- ── RENOVATION (mirror of Classic + building-site clutter) ──────────────

local renovation = Kit.mirror(classic, "Renovation")
for _, b in
	{
		box(
			"Scaffold",
			Vector3.new(20, 5, 18),
			Vector3.new(10, 0.5, 3),
			Color3.fromRGB(230, 170, 40),
			{ asset = "Scaffold" }
		),
		box("ScaffoldLeg", Vector3.new(15.5, 2.5, 18), Vector3.new(0.4, 5, 0.4), Color3.fromRGB(120, 120, 130)),
		box("ScaffoldLeg", Vector3.new(24.5, 2.5, 18), Vector3.new(0.4, 5, 0.4), Color3.fromRGB(120, 120, 130)),
		box(
			"PaintCans",
			Vector3.new(26, 0.8, 6),
			Vector3.new(3, 1.6, 2),
			Color3.fromRGB(240, 90, 120),
			{ asset = "PaintCans" }
		),
		box(
			"DropCloth",
			Vector3.new(14, 0.15, -2),
			Vector3.new(10, 0.1, 8),
			Color3.fromRGB(240, 240, 235),
			{ collide = false }
		),
	}
do
	table.insert(renovation.geometry, b)
end
renovation.signs = {
	SHARED.signs[1],
	{
		text = "WET PAINT!",
		pos = Vector3.new(20, 8, 19.4),
		size = Vector3.new(6, 1.4, 0.2),
		color = Color3.fromRGB(255, 90, 120),
	},
	{
		text = "STAFF ONLY",
		pos = Vector3.new(-13, 9.5, -7.4),
		size = Vector3.new(6, 1.4, 0.2),
		color = Color3.fromRGB(255, 255, 255),
	},
}

-- ── LATE NIGHT (sideways aisles, safe in a corner office) ───────────────

local lateRouteA = {
	wp(4, 15, 3, true),
	wp(8, 13),
	wp(8, 4),
	wp(20, 4, 1),
	wp(20, -14, 2, true),
	wp(-12, -14),
	wp(-12, -6),
	wp(-26, -6, 2, true),
	wp(-26, 13),
	wp(-14, 13),
}
local lateRouteB = {
	wp(4, 15, 2),
	wp(8, 13),
	wp(8, 3),
	wp(-24, 3, 2, true),
	wp(-24, -6),
	wp(14, -6, 1),
	wp(14, 4),
	wp(8, 5),
	wp(8, 13),
}

local lateNight = withShared({
	name = "Late Night",
	geometry = Kit.concat(
		shell(),
		wallX("OfficeWall", -10, -30.5, -16, { { -23, -19 } }, WALL_IN),
		wallZ("OfficeSide", -16, -20, -10, {}, WALL_IN),
		{
			box(
				"OfficeFloor",
				Vector3.new(-23, 0.08, -15),
				Vector3.new(14, 0.12, 10),
				Color3.fromRGB(150, 120, 110),
				{ material = "Carpet" }
			),
			box("Shelf", Vector3.new(-8, 3, -2), Vector3.new(28, 6, 3), SHELF, { asset = "ShelfLong" }),
			box("Shelf", Vector3.new(-8, 3, 8), Vector3.new(28, 6, 3), SHELF, { asset = "ShelfLong" }),
			box(
				"Fridge",
				Vector3.new(-5, 4, -18.5),
				Vector3.new(18, 8, 2),
				Color3.fromRGB(210, 240, 255),
				{ asset = "FridgeLong", material = "Glass", transparency = 0.2 }
			),
			box(
				"Counter",
				Vector3.new(17, 1.75, 11),
				Vector3.new(14, 3.5, 3),
				Color3.fromRGB(170, 110, 70),
				{ asset = "Counter", material = "Wood" }
			),
			box(
				"Register",
				Vector3.new(20, 4.2, 11),
				Vector3.new(2, 1.4, 1.6),
				Color3.fromRGB(60, 60, 70),
				{ asset = "Register" }
			),
			box(
				"Crate",
				Vector3.new(24, 2, -16),
				Vector3.new(4, 4, 4),
				WOOD,
				{ asset = "Crate", material = "WoodPlanks" }
			),
			box(
				"Crate",
				Vector3.new(27.5, 1.5, -17.5),
				Vector3.new(3, 3, 3),
				WOOD,
				{ asset = "Crate", material = "WoodPlanks" }
			),
			box(
				"OfficeDesk",
				Vector3.new(-22, 1.5, -18.2),
				Vector3.new(5, 3, 2.5),
				Color3.fromRGB(120, 85, 60),
				{ asset = "Desk" }
			),
			box(
				"SnoozeChair",
				Vector3.new(4, 1, 17.5),
				Vector3.new(2.5, 2, 2.5),
				Color3.fromRGB(90, 70, 160),
				{ asset = "Chair" }
			),
			box(
				"NeonOpen",
				Vector3.new(-14, 7, 19.4),
				Vector3.new(6, 2, 0.2),
				Color3.fromRGB(255, 60, 140),
				{ material = "Neon", collide = false }
			),
		}
	),
	signs = {
		SHARED.signs[1],
		{
			text = "OFFICE",
			pos = Vector3.new(-21, 9.5, -9.4),
			size = Vector3.new(5, 1.4, 0.2),
			color = Color3.fromRGB(255, 255, 255),
		},
	},
	lights = {
		{ pos = Vector3.new(-8, 10, 3), range = 30, brightness = 0.9 },
		{ pos = Vector3.new(18, 10, 8), range = 26, brightness = 1 },
		{ pos = Vector3.new(-23, 9, -15), range = 16, brightness = 0.8 },
		{ pos = Vector3.new(-12, 11.5, 30), range = 24, brightness = 1.5 },
		{ pos = Vector3.new(14, 11.5, 30), range = 24, brightness = 1.5 },
	},

	objectives = {
		{ id = "safe", kind = "Safe", pos = Vector3.new(-27.5, 1.75, -17.5) },
	},

	loot = {
		{ pos = Vector3.new(20, 5.3, 11), tag = "register", boost = 1, always = true },
		{ pos = Vector3.new(13, 4.1, 11), tag = "counter", boost = 1.4 },
		{ pos = Vector3.new(-16, 3.2, -4), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(-2, 3.2, 0.1), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(-10, 3.2, 6.1), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(2, 3.2, 9.9), tag = "shelf", boost = 1.2 },
		{ pos = Vector3.new(-18, 3.2, 9.9), tag = "shelf", boost = 1 },
		{ pos = Vector3.new(-8, 3, -17.2), tag = "shelf", boost = 1.2 },
		{ pos = Vector3.new(21, 1, -13), tag = "storage", boost = 1.5 },
		{ pos = Vector3.new(-22, 3.5, -18.2), tag = "counter", boost = 1.5 },
		{ pos = Vector3.new(-27.5, 4.2, -17.5), tag = "safe", boost = 2, locked = "safe" },
	},
	lootCount = { 8, 10 },

	hide = {
		{ kind = "Locker", pos = Vector3.new(-18, 3.5, -18), exit = Vector3.new(-21, 3, -14) },
		{ kind = "Box", pos = Vector3.new(24, 1.75, -6), exit = Vector3.new(20.5, 3, -6) },
		{ kind = "Plant", pos = Vector3.new(-9, 2.5, 17.5), exit = Vector3.new(-9, 3, 14.5) },
		{ kind = "Box", pos = Vector3.new(2, 1.75, -10), exit = Vector3.new(5.5, 3, -10) },
		{ kind = "Plant", pos = Vector3.new(27.5, 2.5, 17.5), exit = Vector3.new(24.5, 3, 17) },
	},
	hideCount = { 3, 4 },

	donuts = { Vector3.new(23, 4.1, 12), Vector3.new(24, 4.3, -16), Vector3.new(-24, 3.4, -18.2) },
	donutCount = { 1, 2 },

	disguises = { { pos = Vector3.new(28.3, 3, -2) }, { pos = Vector3.new(-8, 3, -27) } },
	disguiseCount = { 1, 1 },

	routes = { lateRouteA, lateRouteB },
})

return {
	Id = "CornerShop",
	Variants = { classic, renovation, lateNight },
}
