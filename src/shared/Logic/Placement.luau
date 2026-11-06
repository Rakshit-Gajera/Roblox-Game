--!strict
--[[
	Placement — turns a layout variant (lots of *candidate* spots) into this run's actual
	placements, using the heist seed (prompt §4.3 "randomized placements").

	Variant fields it understands (all optional except loot/routes):
	  loot        candidate loot spots; spots with `locked` (behind an objective) or `always` are kept
	  lootCount   {min, max} spots used
	  hide, hideCount           hiding spots
	  donuts, donutCount        donut pickups
	  disguises, disguiseCount  disguise pickups
	  cameras, cameraCount      security cameras
	  routes                    candidate patrol routes; each guard gets one (spread out)
	Everything else on the variant is copied through unchanged.

	Pure: tested in tests/placement.spec.luau.
]]

local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)
type SeededRandom = SeededRandom.SeededRandom

export type Options = {
	guardCount: number,
	lootFactor: number?, -- >1 (Double Trouble) uses every loot spot
}

local Placement = {}

local function pickCount(rng: SeededRandom, range: { number }?, available: number, default: number): number
	local n = default
	if range then
		n = rng:NextInteger(range[1], range[2] or range[1])
	end
	return math.clamp(n, 0, available)
end

--- Keep required entries, then fill up to `count` with a random sample of the rest.
local function choose<T>(rng: SeededRandom, list: { T }, count: number, isRequired: (T) -> boolean): { T }
	local out, optional = {}, {}
	for _, item in list do
		if isRequired(item) then
			table.insert(out, item)
		else
			table.insert(optional, item)
		end
	end
	for _, item in rng:Sample(optional, math.max(0, count - #out)) do
		table.insert(out, item)
	end
	return out
end

local function never(_: any): boolean
	return false
end

function Placement.resolve(variant: any, rng: SeededRandom, opts: Options): any
	local out = table.clone(variant)

	local loot = variant.loot or {}
	local lootCount = if (opts.lootFactor or 1) > 1 then #loot else pickCount(rng, variant.lootCount, #loot, #loot)
	out.loot = choose(rng, loot, lootCount, function(spot)
		return spot.locked ~= nil or spot.always == true
	end)

	local hide = variant.hide or {}
	out.hide = choose(rng, hide, pickCount(rng, variant.hideCount, #hide, #hide), never)

	local donuts = variant.donuts or {}
	out.donuts = choose(rng, donuts, pickCount(rng, variant.donutCount, #donuts, #donuts), never)

	local disguises = variant.disguises or {}
	out.disguises = choose(rng, disguises, pickCount(rng, variant.disguiseCount, #disguises, #disguises), never)

	local cameras = variant.cameras or {}
	out.cameras = choose(rng, cameras, pickCount(rng, variant.cameraCount, #cameras, #cameras), never)

	-- spread guards over the routes: shuffle once, then hand them out in order
	local routes = variant.routes or {}
	local order = rng:Shuffle(routes)
	out.guardRoutes = {}
	for i = 1, opts.guardCount do
		out.guardRoutes[i] = order[(i - 1) % math.max(#order, 1) + 1]
	end
	return out
end

return Placement
