--[[
	Print a new player's simulated progression (prompt §12):   lune run scripts/sim_progression
	Optional: minutes and seed                                  lune run scripts/sim_progression 120 3
	Assumptions live in tests/PacingSim.luau.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Harness = require("../tests/harness")

local minutes = tonumber(process.args[1]) or 90
local seed = tonumber(process.args[2]) or 1

local Shared, requireShared = Harness.loadShared("src/shared")
local env = setmetatable({
	Shared = Shared,
	requireShared = requireShared,
	Color3 = Harness.stubs.Color3,
	Vector3 = Harness.stubs.Vector3,
	typeof = Harness.stubs.typeof,
}, { __index = getfenv() })
local Sim = luau.load(fs.readFile("tests/PacingSim.luau"), { debugName = "PacingSim", environment = env })()

local result = Sim.simulate(minutes, seed)
print(string.format("Simulated %d minutes (seed %d), %.1f min per heist\n", minutes, seed, Sim.MINUTES_PER_HEIST))
for _, e in result.events do
	print(string.format("  %5.1f min  %s", e.minute, e.text))
end
local p = result.profile
print(
	string.format(
		"\nEnd: rank %d, cash $%d, biggest gap in first hour: %.1f min",
		p.rank,
		p.cash,
		Sim.maxGap(result.events, math.min(60, minutes))
	)
)
