--!nonstrict
-- (layout files are plain data with optional fields; nonstrict avoids false type errors)
--[[
	Bank layout (tier 3, M8). Pickpocket the keycard, hack the cameras, drill the vault.

	z=-24 ┌──────────── back wall ─────────────────────────────────────────┐
	      │ MANAGER'S OFFICE │  BACK HALL               │   VAULT ROOM    │
	      │  desk  terminal  │  deposit boxes · locker  │  gold · diamond │
	z=-6  └──[door]──────────┘                          └──[VAULT DOOR]───┤ z = -8
	      │               staff area · cash carts                          │
	z=+6  │  ══ teller counter ══        gap        ══ teller counter ══   │
	      │                       LOBBY · benches                          │
	z=+24 └ plant ─────────────────[front door]────────────────── plant ───┘
	                               STREET · getaway van

	The vault door ("TimedVault") needs the keycard that guard #1 carries: sneak up behind him and
	hold E. Then the drill runs for a few noisy seconds. Deposit boxes are small lockpicks.
]]

local Kit = require(script.Parent.Parent.Util.LayoutKit)
local box, wallX, wallZ, wp = Kit.box, Kit.wallX, Kit.wallZ, Kit.wp

local MARBLE = Color3.fromRGB(225, 220, 205)
local WALL = Color3.fromRGB(150, 140, 120)
local WALL_IN = Color3.fromRGB(235, 228, 210)
local STEEL = Color3.fromRGB(110, 115, 125)
local GREEN = Color3.fromRGB(40, 110, 70)

local objectives = {
	{ id = "vault", kind = "TimedVault", pos = Vector3.new(18, 5, -8), size = Vector3.new(6, 10, 1) },
	{ id = "terminal", kind = "Terminal", pos = Vector3.new(-15.2, 2.5, -14), yaw = 90 },
}
local loot = {
	-- teller counter (customer side can't reach over: you go round through the gap)
	{ pos = Vector3.new(-16, 4.1, 6), tag = "teller", boost = 1, always = true },
	{ pos = Vector3.new(-9, 4.1, 6), tag = "teller", boost = 1 },
	{ pos = Vector3.new(9, 4.1, 6), tag = "teller", boost = 1 },
	{ pos = Vector3.new(16, 4.1, 6), tag = "teller", boost = 1.1 },
	-- cash carts in the staff area
	{ pos = Vector3.new(-8, 2.6, 1), tag = "teller", boost = 1.2 },
	{ pos = Vector3.new(8, 2.6, 1), tag = "teller", boost = 1.2 },
	-- manager's desk
	{ pos = Vector3.new(-28, 3.6, -18), tag = "office", boost = 1.2 },
	{ pos = Vector3.new(-25.5, 3.6, -18), tag = "office", boost = 1 },
	-- the vault
	{ pos = Vector3.new(22, 1.2, -14), tag = "bankvault", boost = 1.4, locked = "vault" },
	{ pos = Vector3.new(26, 1.2, -18), tag = "bankvault", boost = 1.6, locked = "vault" },
	{ pos = Vector3.new(30, 1.2, -12), tag = "bankvault", boost = 1.3, locked = "vault" },
	{ pos = Vector3.new(30, 1.2, -21), tag = "bankvault", boost = 2.2, locked = "vault" },
}
for i, x in { -8, -3, 2 } do
	local id = "deposit" .. i
	table.insert(objectives, { id = id, kind = "DepositBox", pos = Vector3.new(x, 3, -23.2) })
	table.insert(loot, { pos = Vector3.new(x, 1.2, -21.4), tag = "deposit", boost = 1.2, locked = id })
end

local lobbyLoop = { wp(-28, 16, 1), wp(28, 16, 2), wp(28, -2), wp(-28, -2, 2) }
local backBeat = {
	wp(-21, -2),
	wp(-21, -15, 2, true),
	wp(-21, -2),
	wp(0, -2),
	wp(0, -16, 2),
	wp(0, -4),
	wp(18, -4, 3),
}
local frontBeat = { wp(-10, 20, 2), wp(10, 20, 2, true), wp(10, 12), wp(-10, 12, 1) }

local geometry = Kit.concat(
	Kit.outdoors(34, 24, -24),
	{
		box(
			"Floor",
			Vector3.new(0, 0.06, 0),
			Vector3.new(68, 0.12, 48),
			MARBLE,
			{ material = "Marble", slippery = true }
		),
		box(
			"OfficeFloor",
			Vector3.new(-24, 0.08, -15),
			Vector3.new(20, 0.12, 18),
			Color3.fromRGB(120, 60, 50),
			{ material = "Carpet" }
		),
		box("VaultFloor", Vector3.new(22, 0.08, -16), Vector3.new(24, 0.12, 16), STEEL, { material = "DiamondPlate" }),
		box(
			"Counter",
			Vector3.new(-11.5, 1.75, 6),
			Vector3.new(17, 3.5, 3),
			GREEN,
			{ asset = "TellerCounter", material = "Wood" }
		),
		box(
			"Counter",
			Vector3.new(11.5, 1.75, 6),
			Vector3.new(17, 3.5, 3),
			GREEN,
			{ asset = "TellerCounter", material = "Wood" }
		),
		box("CashCart", Vector3.new(-8, 1, 1), Vector3.new(3, 2, 2), STEEL, { asset = "CashCart", material = "Metal" }),
		box("CashCart", Vector3.new(8, 1, 1), Vector3.new(3, 2, 2), STEEL, { asset = "CashCart", material = "Metal" }),
		box("Bench", Vector3.new(-22, 1, 11), Vector3.new(6, 2, 2), Color3.fromRGB(90, 65, 50), { asset = "Bench" }),
		box("Bench", Vector3.new(22, 1, 11), Vector3.new(6, 2, 2), Color3.fromRGB(90, 65, 50), { asset = "Bench" }),
		box("Desk", Vector3.new(-27, 1.5, -18), Vector3.new(7, 3, 2.5), Color3.fromRGB(90, 55, 40), { asset = "Desk" }),
		box("GoldShelf", Vector3.new(32.5, 3, -16), Vector3.new(2, 6, 8), STEEL, { material = "Metal" }),
		box(
			"Rug",
			Vector3.new(0, 0.14, 15),
			Vector3.new(8, 0.05, 18),
			Color3.fromRGB(160, 30, 40),
			{ collide = false }
		),
		box("Lamp", Vector3.new(-14, 6, 34), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
		box("Lamp", Vector3.new(14, 6, 34), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
		box("Column", Vector3.new(-6.5, 7, 24.8), Vector3.new(1.6, 14, 1.6), WALL_IN, { material = "Marble" }),
		box("Column", Vector3.new(6.5, 7, 24.8), Vector3.new(1.6, 14, 1.6), WALL_IN, { material = "Marble" }),
	},
	wallX("FrontWall", 24, -34.5, 34.5, { { -5, 5 } }, WALL),
	wallX("BackWall", -24, -34.5, 34.5, {}, WALL),
	wallZ("LeftWall", -34, -24, 24, {}, WALL),
	wallZ("RightWall", 34, -24, 24, {}, WALL),
	wallX("OfficeWall", -6, -34, -14, { { -24, -18 } }, WALL_IN),
	wallZ("OfficeSide", -14, -24, -6, {}, WALL_IN),
	wallX("VaultWall", -8, 10, 34, { { 15, 21 } }, STEEL),
	wallZ("VaultSide", 10, -24, -8, {}, STEEL)
)

local classic = {
	name = "Main Street",
	geometry = geometry,
	keycardGuard = 1, -- the first guard carries the vault keycard
	signs = {
		{
			text = "FIRST NATIONAL PIGGY BANK",
			pos = Vector3.new(0, 13.5, 24.6),
			size = Vector3.new(30, 3, 0.4),
			color = Color3.fromRGB(255, 220, 120),
		},
		{
			text = "VAULT",
			pos = Vector3.new(18, 10.6, -7.4),
			size = Vector3.new(5, 1.2, 0.2),
			color = Color3.fromRGB(255, 255, 255),
		},
		{
			text = "MANAGER",
			pos = Vector3.new(-21, 10.6, -5.4),
			size = Vector3.new(6, 1.2, 0.2),
			color = Color3.fromRGB(255, 255, 255),
		},
	},
	lights = {
		{ pos = Vector3.new(-16, 10, 14), range = 32, brightness = 1.2 },
		{ pos = Vector3.new(16, 10, 14), range = 32, brightness = 1.2 },
		{ pos = Vector3.new(0, 10, -2), range = 30, brightness = 1 },
		{ pos = Vector3.new(-24, 9, -15), range = 22, brightness = 0.8 },
		{ pos = Vector3.new(22, 9, -16), range = 22, brightness = 0.9 },
		{ pos = Vector3.new(-14, 11.5, 34), range = 24, brightness = 1.5 },
		{ pos = Vector3.new(14, 11.5, 34), range = 24, brightness = 1.5 },
	},
	playerSpawn = Vector3.new(16, 3, 42),
	van = { pos = Vector3.new(-26, 0, 46), yaw = 90 },
	jail = { pos = Vector3.new(24, 0, -37), exit = Vector3.new(24, 3, -29) },
	entries = {
		{ name = "Front Door", pos = Vector3.new(0, 3, 26) },
	},

	objectives = objectives,
	loot = loot,
	lootCount = { 12, 14 },

	cameras = {
		{ pos = Vector3.new(-33, 9, 23), yaw = -56 },
		{ pos = Vector3.new(33, 9, 23), yaw = 56 },
		{ pos = Vector3.new(33, 9, -6.5), yaw = 90 },
		{ pos = Vector3.new(-33, 9, -7), yaw = -90 },
	},
	cameraCount = { 2, 3 },

	hide = {
		{ kind = "Plant", pos = Vector3.new(-31, 2.5, 21), exit = Vector3.new(-28, 3, 19) },
		{ kind = "Plant", pos = Vector3.new(31, 2.5, 21), exit = Vector3.new(28, 3, 19) },
		{ kind = "Box", pos = Vector3.new(-30, 1.75, -10), exit = Vector3.new(-26.5, 3, -10) },
		{ kind = "Locker", pos = Vector3.new(7, 3.5, -22.5), exit = Vector3.new(7, 3, -19) },
		{ kind = "Box", pos = Vector3.new(-10, 1.75, -14), exit = Vector3.new(-6.5, 3, -14) },
	},
	hideCount = { 3, 4 },

	donuts = { Vector3.new(-18.5, 4.1, 6.5), Vector3.new(-30, 3.4, -18) },
	donutCount = { 1, 2 },

	disguises = { { pos = Vector3.new(-32.3, 3, 2) }, { pos = Vector3.new(32.3, 3, 2) } },
	disguiseCount = { 1, 1 },

	routes = { lobbyLoop, backBeat, frontBeat },
}

-- Uptown branch: the same bank mirrored, with the vault on the left.
local uptown = Kit.mirror(classic, "Uptown Branch")
uptown.routes = { Kit.reversed(uptown.routes[2]), uptown.routes[1], uptown.routes[3] }

return {
	Id = "Bank",
	Variants = { classic, uptown },
}
