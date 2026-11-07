--!nonstrict
-- (layout files are plain data with optional fields; nonstrict avoids false type errors)
--[[
	Vault — the hideout vault room raiders break into (M11 Hideout Raids).
	Every raid uses this map; what's different is the DEFENDER's defense in the 7 slots.

	z=-18 ┌──────────────────── back wall ────────────────────┐
	      │ box  shelf  [post1]   SAFE   [post2]  shelf  locker│
	      │                     [floor2]                       │
	z=0   ├──[door1]──────────── wall ────────────[door2]──────┤
	      │ box                 [floor1]                  box  │
	      │                      [post3]                       │
	z=+18 └───────────────────[front door]─────────────────────┘
	                       STREET · getaway van

	The vault overflow (the cash you can steal) is in the SAFE. Petty cash sits on the shelves.
	RaidService:Fortify adds the defender's lasers, mats, goo and guard posts to a copy of this.
]]

local Kit = require(script.Parent.Parent.Util.LayoutKit)
local box, wallX, wallZ, wp = Kit.box, Kit.wallX, Kit.wallZ, Kit.wp

local WALL = Color3.fromRGB(90, 80, 110)
local STEEL = Color3.fromRGB(110, 115, 125)

local geometry = Kit.concat(
	Kit.outdoors(22, 18, -18),
	{
		box(
			"Floor",
			Vector3.new(0, 0.06, 0),
			Vector3.new(44, 0.12, 36),
			Color3.fromRGB(60, 55, 75),
			{ material = "Slate" }
		),
		box("VaultFloor", Vector3.new(0, 0.08, -9), Vector3.new(44, 0.12, 18), STEEL, { material = "DiamondPlate" }),
		box(
			"Shelf",
			Vector3.new(-10, 1.5, -16.5),
			Vector3.new(3, 3, 2),
			Color3.fromRGB(100, 75, 55),
			{ asset = "Shelf" }
		),
		box(
			"Shelf",
			Vector3.new(10, 1.5, -16.5),
			Vector3.new(3, 3, 2),
			Color3.fromRGB(100, 75, 55),
			{ asset = "Shelf" }
		),
		box("Lamp", Vector3.new(-12, 6, 26), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
		box("Lamp", Vector3.new(12, 6, 26), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
	},
	wallX("FrontWall", 18, -22.5, 22.5, { { -4, 4 } }, WALL),
	wallX("BackWall", -18, -22.5, 22.5, {}, WALL),
	wallZ("LeftWall", -22, -18, 18, {}, WALL),
	wallZ("RightWall", 22, -18, 18, {}, WALL),
	wallX("MidWall", 0, -22, 22, { { -14, -10 }, { 10, 14 } }, STEEL)
)

local variant = {
	name = "Hideout Vault",
	geometry = geometry,
	signs = {
		{
			text = "HIDEOUT",
			pos = Vector3.new(0, 13.5, 18.6),
			size = Vector3.new(16, 3, 0.4),
			color = Color3.fromRGB(220, 190, 255),
		},
		{
			text = "VAULT",
			pos = Vector3.new(0, 10.6, 0.6),
			size = Vector3.new(6, 1.2, 0.2),
			color = Color3.new(1, 1, 1),
		},
	},
	lights = {
		{ pos = Vector3.new(0, 10, 9), range = 30, brightness = 1 },
		{ pos = Vector3.new(0, 9, -9), range = 28, brightness = 0.9 },
		{ pos = Vector3.new(-12, 11.5, 26), range = 22, brightness = 1.4 },
		{ pos = Vector3.new(12, 11.5, 26), range = 22, brightness = 1.4 },
	},
	playerSpawn = Vector3.new(10, 3, 26),
	van = { pos = Vector3.new(-14, 0, 30), yaw = 90 },
	jail = { pos = Vector3.new(14, 0, -30), exit = Vector3.new(14, 3, -24) },
	entries = { { name = "Front Door", pos = Vector3.new(0, 3, 20) } },

	objectives = {
		{ id = "vaultsafe", kind = "Safe", pos = Vector3.new(0, 1.75, -15) },
	},
	loot = {
		{ pos = Vector3.new(0, 1.2, -11.5), tag = "raid", boost = 1, locked = "vaultsafe", always = true },
		{ pos = Vector3.new(-10, 3.6, -16.5), tag = "office", boost = 1 },
		{ pos = Vector3.new(10, 3.6, -16.5), tag = "office", boost = 1 },
	},
	lootCount = { 3, 3 },

	-- the defender's 7 slots: kind decides what fits (Config/Raids). `gap` = a doorway for lasers.
	defenseSlots = {
		door1 = { kind = "door", pos = Vector3.new(-12, 0, 0), gap = { -14, -10 } },
		door2 = { kind = "door", pos = Vector3.new(12, 0, 0), gap = { 10, 14 } },
		floor1 = { kind = "floor", pos = Vector3.new(0, 0, 6) },
		floor2 = { kind = "floor", pos = Vector3.new(0, 0, -7) },
		post1 = { kind = "post", pos = Vector3.new(-15, 0, -9) },
		post2 = { kind = "post", pos = Vector3.new(15, 0, -9) },
		post3 = { kind = "post", pos = Vector3.new(0, 0, 12) },
	},

	cameras = {},
	cameraCount = { 0, 0 },

	hide = {
		{ kind = "Box", pos = Vector3.new(-19, 1.75, 14), exit = Vector3.new(-19, 3, 10.5) },
		{ kind = "Box", pos = Vector3.new(19, 1.75, 14), exit = Vector3.new(19, 3, 10.5) },
		{ kind = "Box", pos = Vector3.new(-19, 1.75, -15), exit = Vector3.new(-15.5, 3, -15) },
		{ kind = "Locker", pos = Vector3.new(19.5, 3.5, -16), exit = Vector3.new(16, 3, -15) },
	},
	hideCount = { 3, 4 },

	donuts = { Vector3.new(-10, 3.4, -16) },
	donutCount = { 1, 1 },

	routes = { { wp(-16, 4, 2), wp(16, 4, 2, true), wp(16, 15), wp(-16, 15, 1) } },
}

return {
	Id = "Vault",
	Variants = { variant },
}
