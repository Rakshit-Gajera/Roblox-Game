--!nonstrict
-- (layout files are plain data with optional fields; nonstrict avoids false type errors)
--[[
	Jewelry Store layout (tier 2). Cameras, glass cases, Sergeant Sharp and Donut Dave.

	z=-22 ┌[back door: LOCKED]──── back wall ───────────────────────────┐
	      │ boxes                         │ OFFICE   terminal   VAULT  │
	      │  case   case   case           └───[door]───────────────────┤ z = -8
	      │            corridor (z = 1)                                 │
	      │  case   case   case                         COUNTER + till  │
	z=+22 └ window ────────────[front door]────────────── window ───────┘
	                           STREET · getaway van

	Objectives: 6 display cases (lockpick), vault (safe crack), security terminal (hack →
	cameras off), back door (lockpick). Loot behind an objective appears when it's opened.
]]

local Kit = require(script.Parent.Parent.Util.LayoutKit)
local box, wallX, wallZ, wp = Kit.box, Kit.wallX, Kit.wallZ, Kit.wp

local MARBLE = Color3.fromRGB(240, 236, 245)
local WALL = Color3.fromRGB(120, 90, 160)
local WALL_IN = Color3.fromRGB(230, 220, 245)
local GOLD = Color3.fromRGB(230, 190, 80)

local CASES = {
	{ id = "case1", pos = Vector3.new(-22, 1.75, 8) },
	{ id = "case2", pos = Vector3.new(-12, 1.75, 8) },
	{ id = "case3", pos = Vector3.new(-2, 1.75, 8) },
	{ id = "case4", pos = Vector3.new(-22, 1.75, -6) },
	{ id = "case5", pos = Vector3.new(-12, 1.75, -6) },
	{ id = "case6", pos = Vector3.new(-2, 1.75, -6) },
}

local objectives = {
	{ id = "vault", kind = "Vault", pos = Vector3.new(27, 2.5, -17.5) },
	{ id = "terminal", kind = "Terminal", pos = Vector3.new(9.2, 2.5, -14), yaw = -90 },
	{ id = "backdoor", kind = "LockedDoor", pos = Vector3.new(-25.5, 5, -22), size = Vector3.new(5, 10, 0.8) },
}
local loot = {
	{ pos = Vector3.new(24, 5.3, 12), tag = "register", boost = 1, always = true },
	{ pos = Vector3.new(-20, 3.6, 19), tag = "window", boost = 1 },
	{ pos = Vector3.new(16, 3.6, 19), tag = "window", boost = 1 },
	{ pos = Vector3.new(-10, 3.6, 19), tag = "window", boost = 1.2 },
	{ pos = Vector3.new(16, 3.6, -20), tag = "office", boost = 1 },
	{ pos = Vector3.new(13.5, 3.6, -20), tag = "office", boost = 1.3 },
	{ pos = Vector3.new(23.5, 1.2, -19), tag = "vault", boost = 1.5, locked = "vault" },
	{ pos = Vector3.new(23.5, 1.2, -16), tag = "vault", boost = 1.2, locked = "vault" },
}
for _, c in CASES do
	table.insert(objectives, { id = c.id, kind = "DisplayCase", pos = c.pos })
	table.insert(loot, { pos = c.pos + Vector3.new(0, 2.3, 0), tag = "case", boost = 1, locked = c.id })
end

local outerLoop = { wp(-28, 16), wp(4, 16, 2), wp(4, 1), wp(4, -14, 2), wp(-28, -14, 2), wp(-28, 1) }
local corridor = { wp(-28, 1, 2), wp(4, 1), wp(4, -14), wp(-17, -14, 2), wp(-17, 16, 1), wp(-28, 16) }
local officeBeat = { wp(14, 16, 2), wp(14, 4), wp(27, 4, 2), wp(17, 2), wp(17, -14, 3), wp(17, 2) }

local geometry = Kit.concat(
	Kit.outdoors(32, 22, -22),
	{
		box(
			"Floor",
			Vector3.new(0, 0.06, 0),
			Vector3.new(64, 0.12, 44),
			MARBLE,
			{ material = "Marble", slippery = true }
		),
		box(
			"OfficeFloor",
			Vector3.new(20, 0.08, -15),
			Vector3.new(24, 0.12, 14),
			Color3.fromRGB(110, 100, 130),
			{ material = "Carpet" }
		),
		box(
			"Counter",
			Vector3.new(24, 1.75, 12),
			Vector3.new(12, 3.5, 3),
			Color3.fromRGB(60, 40, 80),
			{ asset = "JewelCounter", material = "Wood" }
		),
		box("Register", Vector3.new(27, 4.2, 12), Vector3.new(2, 1.4, 1.6), GOLD, { asset = "Register" }),
		box("Pedestal", Vector3.new(-20, 1.5, 19), Vector3.new(2, 3, 2), WALL_IN, { asset = "Pedestal" }),
		box("Pedestal", Vector3.new(16, 1.5, 19), Vector3.new(2, 3, 2), WALL_IN, { asset = "Pedestal" }),
		box("Pedestal", Vector3.new(-10, 1.5, 19), Vector3.new(2, 3, 2), WALL_IN, { asset = "Pedestal" }),
		box("Desk", Vector3.new(16, 1.5, -20), Vector3.new(7, 3, 2.5), Color3.fromRGB(90, 65, 50), { asset = "Desk" }),
		box(
			"Rug",
			Vector3.new(-12, 0.14, 1),
			Vector3.new(36, 0.05, 6),
			Color3.fromRGB(170, 40, 60),
			{ collide = false }
		),
		box("Lamp", Vector3.new(-14, 6, 32), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
		box("Lamp", Vector3.new(14, 6, 32), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
		box(
			"Bin",
			Vector3.new(-14, 1.5, -29),
			Vector3.new(3, 3, 3),
			Color3.fromRGB(40, 90, 60),
			{ asset = "Dumpster" }
		),
	},
	wallX("FrontWall", 22, -32.5, 32.5, { { -4, 4 } }, WALL),
	wallX("BackWall", -22, -32.5, 32.5, { { -28, -23 } }, WALL),
	wallZ("LeftWall", -32, -22, 22, {}, WALL),
	wallZ("RightWall", 32, -22, 22, {}, WALL),
	wallX("OfficeWall", -8, 8, 32, { { 14, 20 } }, WALL_IN),
	wallZ("OfficeSide", 8, -22, -8, {}, WALL_IN)
)

local classic = {
	name = "Classic",
	geometry = geometry,
	signs = {
		{ text = "SPARKLE & SHINE", pos = Vector3.new(0, 13.5, 22.6), size = Vector3.new(26, 3, 0.4), color = GOLD },
		{
			text = "SECURITY",
			pos = Vector3.new(17, 9.5, -7.4),
			size = Vector3.new(6, 1.4, 0.2),
			color = Color3.fromRGB(255, 255, 255),
		},
	},
	lights = {
		{ pos = Vector3.new(-12, 10, 8), range = 30, brightness = 1.2 },
		{ pos = Vector3.new(-12, 10, -6), range = 30, brightness = 1.2 },
		{ pos = Vector3.new(20, 10, 8), range = 30, brightness = 1.1 },
		{ pos = Vector3.new(20, 9, -15), range = 22, brightness = 0.8 },
		{ pos = Vector3.new(-14, 11.5, 32), range = 24, brightness = 1.5 },
		{ pos = Vector3.new(14, 11.5, 32), range = 24, brightness = 1.5 },
	},
	playerSpawn = Vector3.new(16, 3, 40),
	van = { pos = Vector3.new(-24, 0, 42), yaw = 90 },
	jail = { pos = Vector3.new(20, 0, -35), exit = Vector3.new(20, 3, -27) },
	entries = {
		{ name = "Front Door", pos = Vector3.new(0, 3, 24) },
		{ name = "Back Door (locked)", pos = Vector3.new(-25.5, 3, -24) },
	},

	objectives = objectives,
	loot = loot,
	lootCount = { 11, 13 },

	-- Security cameras sweep left/right around `yaw` (0 = looking towards −z / the back wall)
	cameras = {
		{ pos = Vector3.new(-31, 9, 21), yaw = -56 },
		{ pos = Vector3.new(31, 9, 21), yaw = 56 },
		{ pos = Vector3.new(-31, 9, -21), yaw = -124 },
		{ pos = Vector3.new(31, 9, -9.5), yaw = 90 },
	},
	cameraCount = { 2, 3 },

	hide = {
		{ kind = "Locker", pos = Vector3.new(10.5, 3.5, -20), exit = Vector3.new(11, 3, -17) },
		{ kind = "Plant", pos = Vector3.new(-29, 2.5, 19.5), exit = Vector3.new(-26, 3, 18) },
		{ kind = "Plant", pos = Vector3.new(29.5, 2.5, -4), exit = Vector3.new(26, 3, -4) },
		{ kind = "Box", pos = Vector3.new(-27, 1.75, -18), exit = Vector3.new(-27, 3, -14.5) },
		{ kind = "Box", pos = Vector3.new(0, 1.75, -18.5), exit = Vector3.new(0, 3, -15) },
	},
	hideCount = { 3, 4 },

	donuts = { Vector3.new(20.5, 4.1, 12.8), Vector3.new(18.5, 3.4, -20) },
	donutCount = { 1, 2 },

	disguises = { { pos = Vector3.new(-30.3, 3, -10) }, { pos = Vector3.new(30.3, 3, -2) } },
	disguiseCount = { 1, 1 },

	routes = { outerLoop, corridor, officeBeat },
}

-- Grand Reopening: mirrored, plus a showpiece case in the middle of the showroom.
local reopening = Kit.mirror(classic, "Grand Reopening")
table.insert(reopening.objectives, { id = "podium", kind = "DisplayCase", pos = Vector3.new(-21, 1.75, -3) })
table.insert(reopening.loot, { pos = Vector3.new(-21, 4.05, -3), tag = "case", boost = 3, locked = "podium" })
table.insert(
	reopening.geometry,
	box(
		"Balloons",
		Vector3.new(-21, 7, -3),
		Vector3.new(2, 2, 2),
		Color3.fromRGB(255, 90, 140),
		{ shape = "Ball", collide = false }
	)
)
reopening.signs[1] =
	{ text = "GRAND REOPENING!", pos = Vector3.new(0, 13.5, 22.6), size = Vector3.new(28, 3, 0.4), color = GOLD }

return {
	Id = "JewelryStore",
	Variants = { classic, reopening },
}
