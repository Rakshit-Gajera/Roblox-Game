--!nonstrict
-- (layout files are plain data with optional fields; nonstrict avoids false type errors)
--[[
	Museum layout (tier 4, M9). Lasers, Biscuit the dog, and statues too heavy to carry alone.

	z=-28 ┌──────────────────────────── back wall ──────────────────────────────┐
	      │ EGYPT WING           │  │ SECURITY │  │            DINO WING        │
	      │ pharaoh ⛁  cart     │  │ terminal │  │   cart  ⛁ bust   bones     │
	z=-6  └──[door + lasers]─────┘  └─[door]───┘  └─────[door + lasers]────────┤
	      │  stand  stand    case    ◆ MOON ◆ (sweeping laser)   case  stand    │
	z=10  ├────[side arch]────────────[ARCH + lasers]───────────[side arch]─────┤
	      │ gift stand       benches        ticket desk             gift stand  │
	z=+28 └ plant ──────────────────────[front door]────────────────── plant ───┘
	                                 STREET · getaway van

	Lasers (MuseumService): touching a lit beam trips the alarm. Most blink on and off — time
	your run, or jump over the low ones. Hacking the security terminal turns them off along
	with the cameras. Statues ("heavy"): carry one with a crewmate next to you, or load it onto a
	cart and push it to the van.
]]

local Kit = require(script.Parent.Parent.Util.LayoutKit)
local box, wallX, wallZ, wp = Kit.box, Kit.wallX, Kit.wallZ, Kit.wp

local FLOOR = Color3.fromRGB(215, 205, 185)
local WALL = Color3.fromRGB(170, 160, 140)
local WALL_IN = Color3.fromRGB(235, 228, 212)
local SAND = Color3.fromRGB(225, 195, 130)
local STAND = Color3.fromRGB(245, 245, 245)

local CASES = {
	{ id = "case1", pos = Vector3.new(-10, 1.75, 2) },
	{ id = "case2", pos = Vector3.new(10, 1.75, 2) },
	{ id = "case3", pos = Vector3.new(-12, 1.75, -12) },
	{ id = "case4", pos = Vector3.new(12, 1.75, -12) },
}
local STANDS = {
	{ pos = Vector3.new(-30, 1.5, 25), boost = 0.9 }, -- gift shop
	{ pos = Vector3.new(30, 1.5, 25), boost = 0.9 },
	{ pos = Vector3.new(-30, 1.5, 3), boost = 1 }, -- gallery
	{ pos = Vector3.new(-20, 1.5, 3), boost = 1 },
	{ pos = Vector3.new(20, 1.5, 3), boost = 1 },
	{ pos = Vector3.new(30, 1.5, 3), boost = 1 },
	{ pos = Vector3.new(-36, 1.5, -24), boost = 1.3 }, -- Egypt wing
	{ pos = Vector3.new(-20, 1.5, -24), boost = 1.3 },
	{ pos = Vector3.new(20, 1.5, -24), boost = 1.3 }, -- Dino wing
	{ pos = Vector3.new(36, 1.5, -24), boost = 1.3 },
}

local objectives = {
	{ id = "terminal", kind = "Terminal", pos = Vector3.new(0, 2.5, -26.6), yaw = 180 },
	{ id = "moon", kind = "DisplayCase", pos = Vector3.new(0, 1.75, 0) },
}
local loot = {
	{ pos = Vector3.new(20, 3.6, 17), tag = "exhibit", boost = 0.8, always = true }, -- ticket desk
	{ pos = Vector3.new(4, 3.6, -21), tag = "office", boost = 1 },
	{ pos = Vector3.new(0, 4.05, 0), tag = "gem", boost = 3, locked = "moon" },
}
local stands = {}
for _, c in CASES do
	table.insert(objectives, { id = c.id, kind = "DisplayCase", pos = c.pos })
	table.insert(loot, { pos = c.pos + Vector3.new(0, 2.3, 0), tag = "gem", boost = 1.2, locked = c.id })
end
for _, s in STANDS do
	table.insert(
		stands,
		box("Stand", s.pos, Vector3.new(2, 3, 2), STAND, { asset = "ExhibitStand", material = "Marble" })
	)
	table.insert(loot, { pos = s.pos + Vector3.new(0, 2.1, 0), tag = "exhibit", boost = s.boost })
end

local lobbyLoop = { wp(-34, 22, 2), wp(34, 22, 1), wp(34, 14), wp(-34, 14, 1) }
local galleryLoop = { wp(-34, 6, 1), wp(34, 6, 2), wp(34, -3), wp(-34, -3, 2) }
local egyptBeat = { wp(-27, -3), wp(-27, -12, 2), wp(-20, -14, 1), wp(-36, -14, 2, true), wp(-27, -12) }
local dinoBeat = { wp(27, -3), wp(27, -12, 2), wp(20, -14, 1), wp(36, -14, 2), wp(27, -12) }
local corridor = { wp(0, -4, 1), wp(0, -16), wp(0, -23, 3, true), wp(0, -16) }

local geometry = Kit.concat(
	Kit.outdoors(40, 28, -28),
	{
		box(
			"Floor",
			Vector3.new(0, 0.06, 0),
			Vector3.new(80, 0.12, 56),
			FLOOR,
			{ material = "Marble", slippery = true }
		),
		box("EgyptFloor", Vector3.new(-28, 0.08, -17), Vector3.new(24, 0.12, 22), SAND, { material = "Sand" }),
		box("DinoFloor", Vector3.new(28, 0.08, -17), Vector3.new(24, 0.12, 22), Color3.fromRGB(150, 130, 105), {
			material = "Slate",
		}),
		box(
			"TicketDesk",
			Vector3.new(20, 1.5, 17),
			Vector3.new(8, 3, 2.5),
			Color3.fromRGB(110, 70, 50),
			{ asset = "TicketDesk", material = "Wood" }
		),
		box("Bench", Vector3.new(-20, 1, 18), Vector3.new(6, 2, 2), Color3.fromRGB(90, 65, 50), { asset = "Bench" }),
		box("Bench", Vector3.new(-6, 1, 18), Vector3.new(6, 2, 2), Color3.fromRGB(90, 65, 50), { asset = "Bench" }),
		box("Desk", Vector3.new(4, 1.5, -21), Vector3.new(4, 3, 2), Color3.fromRGB(90, 55, 40), { asset = "Desk" }),
		box(
			"DinoBones",
			Vector3.new(28, 4, -25),
			Vector3.new(8, 8, 3),
			Color3.fromRGB(240, 230, 200),
			{ asset = "DinoSkeleton" }
		),
		box(
			"Obelisk",
			Vector3.new(-28, 5, -26),
			Vector3.new(2.5, 10, 2.5),
			SAND,
			{ asset = "Obelisk", material = "Sandstone" }
		),
		box("Rope", Vector3.new(0, 0.6, 5), Vector3.new(6, 0.2, 0.2), Color3.fromRGB(170, 30, 40), { collide = false }),
		box("Lamp", Vector3.new(-14, 6, 34), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
		box("Lamp", Vector3.new(14, 6, 34), Vector3.new(0.6, 12, 0.6), Color3.fromRGB(50, 50, 55)),
		box("Column", Vector3.new(-7, 7, 28.8), Vector3.new(1.8, 14, 1.8), WALL_IN, { material = "Marble" }),
		box("Column", Vector3.new(7, 7, 28.8), Vector3.new(1.8, 14, 1.8), WALL_IN, { material = "Marble" }),
	},
	stands,
	wallX("FrontWall", 28, -40.5, 40.5, { { -5, 5 } }, WALL),
	wallX("BackWall", -28, -40.5, 40.5, {}, WALL),
	wallZ("LeftWall", -40, -28, 28, {}, WALL),
	wallZ("RightWall", 40, -28, 28, {}, WALL),
	wallX("LobbyWall", 10, -40, 40, { { -32, -26 }, { -4, 4 }, { 26, 32 } }, WALL_IN),
	wallX("EgyptWall", -6, -40, -16, { { -30, -24 } }, WALL_IN),
	wallZ("EgyptSide", -16, -28, -6, {}, WALL_IN),
	wallX("DinoWall", -6, 16, 40, { { 24, 30 } }, WALL_IN),
	wallZ("DinoSide", 16, -28, -6, {}, WALL_IN),
	wallX("OfficeWall", -18, -8, 8, { { -2, 2 } }, WALL_IN),
	wallZ("OfficeSideL", -8, -28, -18, {}, WALL_IN),
	wallZ("OfficeSideR", 8, -28, -18, {}, WALL_IN)
)

-- Laser beams: a → b (heights are studs above the floor). `period`/`onTime`/`offset` make it
-- blink (no period = always on); `move` slides the whole beam back and forth over `period`.
local function beams(
	x0: number,
	x1: number,
	z: number,
	heights: { number },
	period: number?,
	onTime: number?,
	offset: number?
)
	local out = {}
	for _, h in heights do
		table.insert(out, {
			a = Vector3.new(x0, h, z),
			b = Vector3.new(x1, h, z),
			period = period,
			onTime = onTime,
			offset = offset,
		})
	end
	return out
end
local lasers = {}
for _, group in
	{
		beams(-4, 4, 10, { 1.2, 3.4 }, 4, 2.4, 0), -- main arch: blinking
		beams(-30, -24, -6, { 1, 3.2 }, 5, 3, 1), -- Egypt wing door
		beams(24, 30, -6, { 1, 3.2 }, 5, 3, 3), -- Dino wing door
		beams(-2, 2, -18, { 2.2 }, 3, 1.5, 0.5), -- security office door
	}
do
	for _, l in group do
		table.insert(lasers, l)
	end
end
-- the Moon Diamond's sweeping low beam: jump it!
table.insert(
	lasers,
	{ a = Vector3.new(-6, 1, -5), b = Vector3.new(6, 1, -5), move = Vector3.new(0, 0, 10), period = 6 }
)

local classic = {
	name = "Opening Night",
	geometry = geometry,
	signs = {
		{
			text = "GRAND MUSEUM",
			pos = Vector3.new(0, 13.5, 28.6),
			size = Vector3.new(26, 3, 0.4),
			color = Color3.fromRGB(255, 220, 120),
		},
		{ text = "EGYPT", pos = Vector3.new(-27, 10.6, -5.4), size = Vector3.new(6, 1.2, 0.2), color = SAND },
		{
			text = "DINOSAURS",
			pos = Vector3.new(27, 10.6, -5.4),
			size = Vector3.new(8, 1.2, 0.2),
			color = Color3.fromRGB(140, 220, 120),
		},
		{
			text = "SECURITY",
			pos = Vector3.new(0, 10.6, -17.4),
			size = Vector3.new(6, 1.2, 0.2),
			color = Color3.new(1, 1, 1),
		},
	},
	lights = {
		{ pos = Vector3.new(-20, 10, 19), range = 30, brightness = 1.1 },
		{ pos = Vector3.new(20, 10, 19), range = 30, brightness = 1.1 },
		{ pos = Vector3.new(0, 10, 2), range = 34, brightness = 1.2 },
		{ pos = Vector3.new(-28, 9, -17), range = 24, brightness = 0.9 },
		{ pos = Vector3.new(28, 9, -17), range = 24, brightness = 0.9 },
		{ pos = Vector3.new(0, 9, -23), range = 14, brightness = 0.7 },
		{ pos = Vector3.new(-14, 11.5, 34), range = 24, brightness = 1.5 },
		{ pos = Vector3.new(14, 11.5, 34), range = 24, brightness = 1.5 },
	},
	playerSpawn = Vector3.new(16, 3, 44),
	van = { pos = Vector3.new(-26, 0, 48), yaw = 90 },
	jail = { pos = Vector3.new(24, 0, -38), exit = Vector3.new(24, 3, -30) },
	entries = { { name = "Front Door", pos = Vector3.new(0, 3, 30) } },

	objectives = objectives,
	loot = loot,
	lootCount = { 13, 15 },

	lasers = lasers,
	-- heavy statues: never in a bag. `item` is a Config/Loot id tagged "statue".
	heavy = {
		{ id = "pharaoh", item = "GoldenPharaoh", pos = Vector3.new(-28, 0, -20) },
		{ id = "bust", item = "MarbleBust", pos = Vector3.new(28, 0, -20) },
	},
	carts = { Vector3.new(-34, 0, -10), Vector3.new(34, 0, -10) },

	cameras = {
		{ pos = Vector3.new(-39, 9, 27), yaw = -56 },
		{ pos = Vector3.new(39, 9, 27), yaw = 56 },
		{ pos = Vector3.new(-39, 9, 9), yaw = -90 },
		{ pos = Vector3.new(39, 9, -5), yaw = 90 },
	},
	cameraCount = { 2, 3 },

	hide = {
		{ kind = "Plant", pos = Vector3.new(-37, 2.5, 25), exit = Vector3.new(-34, 3, 23) },
		{ kind = "Plant", pos = Vector3.new(37, 2.5, 25), exit = Vector3.new(34, 3, 23) },
		{ kind = "Box", pos = Vector3.new(-5, 1.75, -24), exit = Vector3.new(-2, 3, -22) },
		{ kind = "Locker", pos = Vector3.new(38.5, 3.5, -10), exit = Vector3.new(35, 3, -16) },
		{ kind = "Box", pos = Vector3.new(-37, 1.75, -18), exit = Vector3.new(-33, 3, -19) },
	},
	hideCount = { 3, 4 },

	donuts = { Vector3.new(18, 3.4, 17), Vector3.new(5.5, 3.4, -21) },
	donutCount = { 1, 2 },

	disguises = { { pos = Vector3.new(-38.3, 3, 0) }, { pos = Vector3.new(38.3, 3, 0) } },
	disguiseCount = { 1, 1 },

	routes = { lobbyLoop, galleryLoop, egyptBeat, dinoBeat, corridor },
}

-- After Dark: the whole museum mirrored (Egypt on the right, dinosaurs on the left).
local afterDark = Kit.mirror(classic, "After Dark")

return {
	Id = "Museum",
	Variants = { classic, afterDark },
}
