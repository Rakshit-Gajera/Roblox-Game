--[[
	Layout sanity checks for every variant of every target. Catches the layout mistakes that are
	hard to see without playing: guards walking through shelves, loot buried in a counter,
	a hiding spot that pops you out inside a wall, a locked loot spot with no objective.
]]

local SeededRandom = requireShared(Shared.Util.SeededRandom)
local Placement = requireShared(Shared.Logic.Placement)
local Targets = requireShared(Shared.Config.Targets)

-- Rough body sizes of things the builder creates (keep in sync with LayoutBuilder)
local OBJECTIVE_SIZES = {
	Safe = Vector3.new(3, 3.5, 3),
	Vault = Vector3.new(5, 5, 4),
	DisplayCase = Vector3.new(4, 3.5, 2.6),
	Terminal = Vector3.new(2, 3, 1.2),
	DepositBox = Vector3.new(3, 3, 1),
}
local HIDE_SIZES = {
	Locker = Vector3.new(3, 7, 3),
	Box = Vector3.new(4, 3.5, 4),
	Plant = Vector3.new(2.4, 2, 2.4), -- the pot; leaves don't collide
}

local GUARD_RADIUS = 0.9

type Solid = { name: string, center: any, half: any }

local function solid(name, center, size, yaw): Solid
	local sx, sz = size.X, size.Z
	if yaw and math.abs(math.abs(yaw) - 90) < 1 then
		sx, sz = sz, sx
	end
	return { name = name, center = center, half = Vector3.new(sx / 2, size.Y / 2, sz / 2) }
end

local function solidsFor(v): { Solid }
	local out = {}
	for _, b in v.geometry do
		-- skip floors, ground, rugs and anything you can walk through
		if b.collide ~= false and b.size.Y > 0.6 and b.pos.Y + b.size.Y / 2 > 0.6 then
			table.insert(out, solid(b.name, b.pos, b.size, b.yaw))
		end
	end
	for _, o in v.objectives or {} do
		local size = o.size or OBJECTIVE_SIZES[o.kind]
		if size and o.kind ~= "LockedDoor" then
			table.insert(out, solid("Objective:" .. o.kind, o.pos, size, o.yaw))
		end
	end
	for _, h in v.hide or {} do
		local size = HIDE_SIZES[h.kind]
		local center = if h.kind == "Plant" then h.pos + Vector3.new(0, -1.5, 0) else h.pos
		table.insert(out, solid("Hide:" .. h.kind, center, size))
	end
	return out
end

local function inside(p, s: Solid, pad: number, padY: number?): boolean
	local d = p - s.center
	return math.abs(d.X) < s.half.X + pad
		and math.abs(d.Z) < s.half.Z + pad
		and math.abs(d.Y) < s.half.Y + (padY or pad)
end

local function firstHit(p, solids, pad, padY): Solid?
	for _, s in solids do
		if inside(p, s, pad, padY) then
			return s
		end
	end
	return nil
end

local function eachVariant(fn)
	for _, target in Targets.List do
		if target.enabled then
			local layout = requireShared(Shared.Layouts[target.layout])
			for _, v in layout.Variants do
				fn(target, v)
			end
		end
	end
end

test("every variant has the basics", function()
	eachVariant(function(t, v)
		local where = t.id .. "/" .. v.name
		assert(v.geometry and #v.geometry > 0, where .. ": no geometry")
		assert(v.playerSpawn and v.van and v.jail, where .. ": missing spawn/van/jail")
		assert(#v.routes > 0, where .. ": no routes")
		assert(#v.loot > 0, where .. ": no loot")
	end)
end)

test("locked loot always points at a real objective", function()
	eachVariant(function(t, v)
		local ids = {}
		for _, o in v.objectives or {} do
			ids[o.id] = true
		end
		for _, spot in v.loot do
			if spot.locked then
				assert(
					ids[spot.locked],
					string.format("%s/%s: loot locked by missing objective '%s'", t.id, v.name, spot.locked)
				)
			end
		end
	end)
end)

test("patrol routes don't walk through walls or props", function()
	eachVariant(function(t, v)
		local solids = solidsFor(v)
		for r, route in v.routes do
			for i = 1, #route do
				local a, b = route[i].pos, route[i % #route + 1].pos
				local len = (b - a).Magnitude
				local steps = math.max(1, math.ceil(len / 0.5))
				for s = 0, steps do
					local p = a + (b - a) * (s / steps) + Vector3.new(0, 2.5, 0)
					local hit = firstHit(p, solids, GUARD_RADIUS, 0)
					assert(
						not hit,
						string.format(
							"%s/%s route %d leg %d passes through %s at %s",
							t.id,
							v.name,
							r,
							i,
							hit and hit.name or "?",
							tostring(p)
						)
					)
				end
			end
		end
	end)
end)

test("loot, exits, donuts, disguises and spawn aren't buried in solids", function()
	eachVariant(function(t, v)
		local solids = solidsFor(v)
		local function check(label, p, pad)
			local hit = firstHit(p, solids, -pad, -pad) -- strictly inside, with a little give
			assert(
				not hit,
				string.format("%s/%s: %s at %s is inside %s", t.id, v.name, label, tostring(p), hit and hit.name or "?")
			)
		end
		for _, spot in v.loot do
			check("loot(" .. spot.tag .. ")", spot.pos, 0.25)
		end
		for _, h in v.hide do
			check("hide exit", h.exit, 0)
		end
		for _, d in v.donuts or {} do
			check("donut", d, 0.25)
		end
		for _, d in v.disguises or {} do
			check("disguise", d.pos, 0.25)
		end
		check("spawn", v.playerSpawn, 0)
		check("jail exit", v.jail.exit, 0)
	end)
end)

test("placement resolves for every variant and party size", function()
	eachVariant(function(t, v)
		for seed = 1, 10 do
			for guards = 1, 4 do
				local r = Placement.resolve(v, SeededRandom.new(seed), { guardCount = guards })
				assert(#r.guardRoutes == guards, t.id .. ": wrong guard route count")
				assert(#r.loot > 0, t.id .. ": no loot after placement")
			end
		end
	end)
end)

test("every loot spot's tag has items to roll", function()
	local LootRoll = requireShared(Shared.Logic.LootRoll)
	eachVariant(function(t, v)
		for _, spot in v.loot do
			local item = LootRoll.rollSpot(SeededRandom.new(1), spot.tag)
			assert(item, string.format("%s/%s: no loot items tagged '%s'", t.id, v.name, spot.tag))
		end
	end)
end)
