--!strict
--[[
	LayoutKit — helpers for writing target layouts (src/shared/Layouts).

	  wallX / wallZ  walls with door gaps
	  box            a prop
	  wp             a guard waypoint
	  outdoors       the shared street, sidewalk, alley and grass around a building
	  mirror         flip a whole variant left↔right (x → −x): a cheap, genuinely different layout

	All positions are studs relative to the heist origin; the floor is y = 0; the street is +z.
]]

local LayoutKit = {}

LayoutKit.WALL_H = 12
LayoutKit.WALL_T = 1

export type Box = {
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
	slippery: boolean?, -- floors that turn slick on the Slippery Floors modifier
}

export type Waypoint = { pos: Vector3, wait: number, doze: boolean }

function LayoutKit.box(name: string, pos: Vector3, size: Vector3, color: Color3, extra: { [string]: any }?): Box
	local b: Box = { name = name, pos = pos, size = size, color = color }
	if extra then
		for k, v in extra do
			(b :: any)[k] = v
		end
	end
	return b
end

--- A wall along X at `z`, from x0 to x1, with gaps {from, to}.
function LayoutKit.wallX(name: string, z: number, x0: number, x1: number, gaps: { { number } }, color: Color3): { Box }
	local out = {}
	local cursor = x0
	local sorted = table.clone(gaps)
	table.sort(sorted, function(a, b)
		return a[1] < b[1]
	end)
	local function seg(a: number, b: number)
		if b - a > 0.01 then
			table.insert(out, {
				name = name,
				pos = Vector3.new((a + b) / 2, LayoutKit.WALL_H / 2, z),
				size = Vector3.new(b - a, LayoutKit.WALL_H, LayoutKit.WALL_T),
				color = color,
			})
		end
	end
	for _, g in sorted do
		seg(cursor, g[1])
		cursor = g[2]
	end
	seg(cursor, x1)
	return out
end

--- A wall along Z at `x`, from z0 to z1, with gaps {from, to}.
function LayoutKit.wallZ(name: string, x: number, z0: number, z1: number, gaps: { { number } }, color: Color3): { Box }
	local out = {}
	for _, b in LayoutKit.wallX(name, 0, z0, z1, gaps, color) do
		table.insert(out, {
			name = b.name,
			pos = Vector3.new(x, b.pos.Y, b.pos.X),
			size = Vector3.new(LayoutKit.WALL_T, b.size.Y, b.size.X),
			color = b.color,
		})
	end
	return out
end

function LayoutKit.concat(...: { Box }): { Box }
	local out = {}
	for i = 1, select("#", ...) do
		for _, b in (select(i, ...)) do
			table.insert(out, b)
		end
	end
	return out
end

--- Patrol waypoint on the floor: wp(x, z, waitSeconds, mayDozeHere)
function LayoutKit.wp(x: number, z: number, wait: number?, doze: boolean?): Waypoint
	return { pos = Vector3.new(x, 0, z), wait = wait or 0, doze = doze == true }
end

--- Reverse a route (same stops, walked the other way round).
function LayoutKit.reversed(route: { Waypoint }): { Waypoint }
	local out = {}
	for i = #route, 1, -1 do
		table.insert(out, route[i])
	end
	return out
end

--- Grass, sidewalk, street and back alley around a building of the given half-width.
function LayoutKit.outdoors(halfWidth: number, frontZ: number, backZ: number): { Box }
	return {
		LayoutKit.box(
			"Ground",
			Vector3.new(0, -0.5, 5),
			Vector3.new(halfWidth * 2 + 100, 1, 140),
			Color3.fromRGB(110, 170, 90),
			{ material = "Grass" }
		),
		LayoutKit.box(
			"Sidewalk",
			Vector3.new(0, 0.05, frontZ + 5),
			Vector3.new(halfWidth * 2 + 40, 0.1, 10),
			Color3.fromRGB(190, 190, 195),
			{ material = "Concrete" }
		),
		LayoutKit.box(
			"Street",
			Vector3.new(0, 0.04, frontZ + 20),
			Vector3.new(halfWidth * 2 + 100, 0.08, 20),
			Color3.fromRGB(70, 72, 80),
			{ material = "Asphalt" }
		),
		LayoutKit.box(
			"Alley",
			Vector3.new(0, 0.05, backZ - 10),
			Vector3.new(halfWidth * 2 + 20, 0.1, 20),
			Color3.fromRGB(140, 135, 130),
			{ material = "Concrete" }
		),
	}
end

local function flipV(v: Vector3): Vector3
	return Vector3.new(-v.X, v.Y, v.Z)
end

-- Deep-copy a value, mirroring every Vector3 and negating any `yaw` field.
local function flip(value: any): any
	if typeof(value) == "Vector3" then
		return flipV(value)
	elseif typeof(value) == "table" then
		local out = {}
		for k, v in value do
			if k == "yaw" and typeof(v) == "number" then
				out[k] = -v
			elseif k == "size" then
				out[k] = v -- sizes are symmetric
			else
				out[k] = flip(v)
			end
		end
		return out
	end
	return value
end

--- A left↔right mirror image of a variant. Signs keep their text; extra boxes can be appended after.
function LayoutKit.mirror(variant: any, name: string): any
	local out = flip(variant)
	out.name = name
	return out
end

return LayoutKit
