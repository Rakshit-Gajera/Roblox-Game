--[[
	Test runner. From the project folder:  lune run tests/run
	Optional filter:                        lune run tests/run lockpick

	Each tests/*.spec.luau file runs with these globals:
	  Shared            – the virtual src/shared tree (Shared.Util.SeededRandom, ...)
	  requireShared(x)  – require a virtual module
	  test(name, fn)    – define a test
	  expect(value)     – .toBe(x) .toEqual(x) .toBeNear(x, eps) .toBeTruthy() .toBeFalsy() .toBeGreaterThan(x) .toBeLessThan(x)
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Harness = require("./harness")

local filter = process.args[1]

local function deepEqual(a, b): boolean
	if typeof(a) ~= typeof(b) then
		return false
	end
	if typeof(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function fmt(v): string
	if typeof(v) == "table" then
		local parts = {}
		for k, x in v do
			table.insert(parts, tostring(k) .. "=" .. fmt(x))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(v)
end

local function expect(actual)
	local function fail(msg: string)
		error(msg, 3)
	end
	return {
		toBe = function(expected)
			if actual ~= expected then
				fail(string.format("expected %s, got %s", fmt(expected), fmt(actual)))
			end
		end,
		toEqual = function(expected)
			if not deepEqual(actual, expected) then
				fail(string.format("expected %s, got %s", fmt(expected), fmt(actual)))
			end
		end,
		toBeNear = function(expected: number, eps: number?)
			if math.abs(actual - expected) > (eps or 1e-6) then
				fail(string.format("expected ~%s, got %s", fmt(expected), fmt(actual)))
			end
		end,
		toBeTruthy = function()
			if not actual then
				fail("expected truthy, got " .. fmt(actual))
			end
		end,
		toBeFalsy = function()
			if actual then
				fail("expected falsy, got " .. fmt(actual))
			end
		end,
		toBeGreaterThan = function(x: number)
			if not (actual > x) then
				fail(string.format("expected > %s, got %s", fmt(x), fmt(actual)))
			end
		end,
		toBeLessThan = function(x: number)
			if not (actual < x) then
				fail(string.format("expected < %s, got %s", fmt(x), fmt(actual)))
			end
		end,
	}
end

local passed, failed = 0, 0
local failures = {}

local files = fs.readDir("tests")
table.sort(files)
for _, file in files do
	if string.match(file, "%.spec%.luau$") and (not filter or string.find(file, filter, 1, true)) then
		local Shared, requireShared = Harness.loadShared("src/shared")
		local tests = {}
		local env = setmetatable({
			Shared = Shared,
			requireShared = requireShared,
			expect = expect,
			Color3 = Harness.stubs.Color3,
			Vector3 = Harness.stubs.Vector3,
			typeof = Harness.stubs.typeof,
			test = function(name: string, fn: () -> ())
				table.insert(tests, { name = name, fn = fn })
			end,
		}, { __index = getfenv() })
		-- requireTest("PacingSim") loads a helper module from tests/ with the same globals
		local testModules = {}
		env.requireTest = function(name: string)
			if testModules[name] == nil then
				local p = "tests/" .. name .. ".luau"
				testModules[name] = luau.load(fs.readFile(p), { debugName = p, environment = env })()
			end
			return testModules[name]
		end

		local path = "tests/" .. file
		local ok, err = pcall(function()
			luau.load(fs.readFile(path), { debugName = path, environment = env })()
		end)
		if not ok then
			failed += 1
			table.insert(failures, string.format("%s (load): %s", file, tostring(err)))
		end

		print(file)
		for _, t in tests do
			local tok, terr = pcall(t.fn)
			if tok then
				passed += 1
				print("  ✓ " .. t.name)
			else
				failed += 1
				print("  ✗ " .. t.name)
				table.insert(failures, string.format("%s › %s: %s", file, t.name, tostring(terr)))
			end
		end
	end
end

print(string.format("\n%d passed, %d failed", passed, failed))
for _, f in failures do
	print("  " .. f)
end
process.exit(if failed > 0 then 1 else 0)
