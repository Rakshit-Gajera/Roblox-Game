--!strict
--[[
	Corner Shop layout (tier 1, tutorial target).

	All positions are in studs, relative to the heist origin. Floor is y = 0.
	The shop interior spans x = -30..30, z = -20..20. The street (front) is +z.

	    z = -20  ┌──────────────── back wall ──────[back door]┐
	             │ SHELF   SHELF        │   BACK ROOM (safe)   │
	             │   S1      S2         └──[door]──────────────┤ z = -8
	             │                                             │
	             │ fridge                       COUNTER + till │
	    z = +20  └──────────[front door]───────────────────────┘
	                         STREET  ·  getaway van

	Variants (M2) reuse the same builder; each variant is a full description.
]]

local Layout = {}

local WALL_H = 12
local WALL_T = 1

local FLOOR = Color3.fromRGB(235, 222, 196)
local WALL = Color3.fromRGB(245, 160, 120)
local WALL_IN = Color3.fromRGB(255, 236, 205)
local SHELF = Color3.fromRGB(120, 180, 230)

type Box = {
	name: string,
	pos: Vector3,
	size: Vector3,
	color: Color3,
	material: string?,
	transparency: number?,
	collide: boolean?,
	shape: string?, -- "Block" | "Ball" | "Cylinder"
	asset: string?, -- name of a Model in ReplicatedStorage.Assets that replaces this box
	yaw: number?, -- degrees
}

-- A wall running along X at a given z, from x0 to x1, with door/window gaps {x0, x1}.
local function wallX(name: string, z: number, x0: number, x1: number, gaps: { { number } }, color: Color3): { Box }
	local out = {}
	local cursor = x0
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	local function seg(a: number, b: number)
		if b - a > 0.01 then
			table.insert(out, {
				name = name,
				pos = Vector3.new((a + b) / 2, WALL_H / 2, z),
				size = Vector3.new(b - a, WALL_H, WALL_T),
				color = color,
			})
		end
	end
	for _, g in gaps do
		seg(cursor, g[1])
		cursor = g[2]
	end
	seg(cursor, x1)
	return out
end

-- A wall running along Z at a given x.
local function wallZ(name: string, x: number, z0: number, z1: number, gaps: { { number } }, color: Color3): { Box }
	local out = {}
	for _, b in wallX(name, 0, z0, z1, gaps, color) do
		-- swap axes: the X-wall builder's x becomes our z
		table.insert(out, {
			name = b.name,
			pos = Vector3.new(x, b.pos.Y, b.pos.X),
			size = Vector3.new(WALL_T, b.size.Y, b.size.X),
			color = b.color,
		})
	end
	return out
end

local function concat(...: { Box }): { Box }
	local out = {}
	for i = 1, select("#", ...) do
		for _, b in (select(i, ...)) do
			table.insert(out, b)
		end
	end
	return out
end

local geometry: { Box } = concat(
	{
		-- outdoor ground, sidewalk and street
		{
			name = "Ground",
			pos = Vector3.new(0, -0.5, 5),
			size = Vector3.new(160, 1, 130),
			color = Color3.fromRGB(110, 170, 90),
			material = "Grass",
		},
		{
			name = "Sidewalk",
			pos = Vector3.new(0, 0.05, 25),
			size = Vector3.new(100, 0.1, 10),
			color = Color3.fromRGB(190, 190, 195),
			material = "Concrete",
		},
		{
			name = "Street",
			pos = Vector3.new(0, 0.04, 40),
			size = Vector3.new(160, 0.08, 20),
			color = Color3.fromRGB(70, 72, 80),
			material = "Asphalt",
		},
		{
			name = "Alley",
			pos = Vector3.new(0, 0.05, -30),
			size = Vector3.new(80, 0.1, 20),
			color = Color3.fromRGB(140, 135, 130),
			material = "Concrete",
		},
		{
			name = "Floor",
			pos = Vector3.new(0, 0.06, 0),
			size = Vector3.new(60, 0.12, 40),
			color = FLOOR,
			material = "WoodPlanks",
		},
		{
			name = "BackRoomFloor",
			pos = Vector3.new(17, 0.08, -14),
			size = Vector3.new(26, 0.12, 12),
			color = Color3.fromRGB(180, 175, 170),
			material = "Concrete",
		},
	},
	-- outer walls
	wallX("FrontWall", 20, -30.5, 30.5, { { -4, 4 } }, WALL),
	wallX("BackWall", -20, -30.5, 30.5, { { 22, 27 } }, WALL),
	wallZ("LeftWall", -30, -20, 20, {}, WALL),
	wallZ("RightWall", 30, -20, 20, {}, WALL),
	-- back room partition with a doorway
	wallX("BackRoomWall", -8, 4, 30, { { 10, 16 } }, WALL_IN),
	wallZ("BackRoomSide", 4, -20, -8, {}, WALL_IN),
	{
		-- furniture
		{ name = "Shelf", asset = "Shelf", pos = Vector3.new(-20, 3, -3), size = Vector3.new(3, 6, 18), color = SHELF },
		{ name = "Shelf", asset = "Shelf", pos = Vector3.new(-8, 3, -3), size = Vector3.new(3, 6, 18), color = SHELF },
		{
			name = "Fridge",
			asset = "Fridge",
			pos = Vector3.new(-28.5, 4, 8),
			size = Vector3.new(2, 8, 14),
			color = Color3.fromRGB(210, 240, 255),
			material = "Glass",
			transparency = 0.2,
		},
		{
			name = "Counter",
			asset = "Counter",
			pos = Vector3.new(17, 1.75, 11),
			size = Vector3.new(14, 3.5, 3),
			color = Color3.fromRGB(170, 110, 70),
			material = "Wood",
		},
		{
			name = "Register",
			asset = "Register",
			pos = Vector3.new(20, 4.2, 11),
			size = Vector3.new(2, 1.4, 1.6),
			color = Color3.fromRGB(60, 60, 70),
		},
		{
			name = "Crate",
			asset = "Crate",
			pos = Vector3.new(26, 2, -17),
			size = Vector3.new(4, 4, 4),
			color = Color3.fromRGB(190, 140, 80),
			material = "WoodPlanks",
		},
		{
			name = "Crate",
			asset = "Crate",
			pos = Vector3.new(21.5, 1.5, -18),
			size = Vector3.new(3, 3, 3),
			color = Color3.fromRGB(190, 140, 80),
			material = "WoodPlanks",
		},
		{
			name = "BreakTable",
			asset = "Table",
			pos = Vector3.new(9, 1.5, -12.5),
			size = Vector3.new(4, 3, 3),
			color = Color3.fromRGB(150, 150, 160),
		},
		{
			name = "Safe",
			asset = "Safe",
			pos = Vector3.new(27, 1.75, -11),
			size = Vector3.new(3, 3.5, 3),
			color = Color3.fromRGB(80, 85, 95),
			material = "Metal",
		},
		{
			name = "SnoozeChair",
			asset = "Chair",
			pos = Vector3.new(4, 1, 17.5),
			size = Vector3.new(2.5, 2, 2.5),
			color = Color3.fromRGB(90, 70, 160),
		},
		-- outdoor decor
		{
			name = "Lamp",
			pos = Vector3.new(-12, 6, 30),
			size = Vector3.new(0.6, 12, 0.6),
			color = Color3.fromRGB(50, 50, 55),
			collide = true,
		},
		{
			name = "Lamp",
			pos = Vector3.new(14, 6, 30),
			size = Vector3.new(0.6, 12, 0.6),
			color = Color3.fromRGB(50, 50, 55),
			collide = true,
		},
		{
			name = "Dumpster",
			asset = "Dumpster",
			pos = Vector3.new(10, 2.5, -27),
			size = Vector3.new(6, 5, 4),
			color = Color3.fromRGB(40, 120, 70),
		},
	}
)

Layout.Id = "CornerShop"

type Waypoint = { pos: Vector3, wait: number, doze: boolean }

-- A patrol waypoint on the floor: wp(x, z, waitSeconds, mayDozeHere)
local function wp(x: number, z: number, wait: number?, doze: boolean?): Waypoint
	return { pos = Vector3.new(x, 0, z), wait = wait or 0, doze = doze == true }
end

Layout.Variants = {
	{
		name = "Classic",
		geometry = geometry,

		-- Big sign over the front door (SurfaceGui text)
		signs = {
			{
				text = "CORNER SHOP",
				pos = Vector3.new(0, 13.5, 20.6),
				size = Vector3.new(20, 3, 0.4),
				color = Color3.fromRGB(255, 220, 70),
			},
			{
				text = "STAFF ONLY",
				pos = Vector3.new(13, 9.5, -7.4),
				size = Vector3.new(6, 1.4, 0.2),
				color = Color3.fromRGB(255, 255, 255),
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

		-- Loot spots: tag decides the item pool; boost makes rare items more likely.
		loot = {
			{ pos = Vector3.new(20, 5.3, 11), tag = "register", boost = 1 },
			{ pos = Vector3.new(13, 4.1, 11), tag = "counter", boost = 1.4 },
			{ pos = Vector3.new(-18, 3.2, -9), tag = "shelf", boost = 1 },
			{ pos = Vector3.new(-22, 3.2, 1), tag = "shelf", boost = 1 },
			{ pos = Vector3.new(-6, 3.2, -6), tag = "shelf", boost = 1 },
			{ pos = Vector3.new(-10, 3.2, 3), tag = "shelf", boost = 1 },
			{ pos = Vector3.new(-26.8, 3, 4), tag = "shelf", boost = 1.2 },
			{ pos = Vector3.new(23, 1, -13), tag = "storage", boost = 1.5 },
			{ pos = Vector3.new(27, 4.2, -11), tag = "safe", boost = 2 },
		},

		-- Hiding spots. `exit` is where you pop out.
		hide = {
			{ kind = "Locker", pos = Vector3.new(6, 3.5, -18), exit = Vector3.new(6, 3, -15) },
			{ kind = "Box", pos = Vector3.new(-27, 1.75, -17.5), exit = Vector3.new(-23.5, 3, -17) },
			{ kind = "Plant", pos = Vector3.new(-9, 2.5, 17.5), exit = Vector3.new(-9, 3, 14.5) },
			{ kind = "Box", pos = Vector3.new(-1, 1.75, 8), exit = Vector3.new(2.5, 3, 8) },
		},

		-- Donut pickups (throw them to distract guards)
		donuts = {
			Vector3.new(9, 3.4, -12.5),
			Vector3.new(23, 4.1, 12),
		},

		-- Guard patrol routes. wait = seconds to pause; doze = may fall asleep here.
		routes = {
			{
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
			},
		},

		-- Entry points (used by the planning screen in M2)
		entries = {
			{ name = "Front Door", pos = Vector3.new(0, 3, 22) },
			{ name = "Back Door", pos = Vector3.new(24.5, 3, -22) },
		},
	},
} :: any

return Layout
