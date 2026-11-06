--[[
	Test harness: lets shared Roblox modules run in Lune (DESIGN_NOTES D8).

	It mirrors what Rojo does: every folder under src/shared becomes a "virtual instance",
	every .luau file becomes a "virtual ModuleScript". Inside a module, `script`, `script.Parent`
	and `require(script.Parent.X)` work just like in Roblox.

	Only pure modules should be tested here. A few Roblox datatypes (Color3, Vector3) are stubbed
	because config files use them as plain values.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local Harness = {}

-- ── Minimal Roblox stubs ────────────────────────────────────────────────
local function color3(r: number, g: number, b: number)
	return { R = r, G = g, B = b }
end
local Color3Stub = {
	new = color3,
	fromRGB = function(r: number, g: number, b: number)
		return color3(r / 255, g / 255, b / 255)
	end,
}
-- A small Vector3 with the maths layouts use (+, -, *, unary -, Magnitude, Unit).
local vecMeta = {}
local function vec(x: number?, y: number?, z: number?)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, vecMeta)
end
vecMeta.__add = function(a, b)
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
vecMeta.__sub = function(a, b)
	return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
vecMeta.__mul = function(a, b)
	if type(a) == "number" then
		a, b = b, a
	end
	return vec(a.X * b, a.Y * b, a.Z * b)
end
vecMeta.__unm = function(a)
	return vec(-a.X, -a.Y, -a.Z)
end
vecMeta.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
vecMeta.__index = function(self, key)
	if key == "Magnitude" then
		return math.sqrt(self.X ^ 2 + self.Y ^ 2 + self.Z ^ 2)
	elseif key == "Unit" then
		local m = math.sqrt(self.X ^ 2 + self.Y ^ 2 + self.Z ^ 2)
		return vec(self.X / m, self.Y / m, self.Z / m)
	end
	return nil
end
vecMeta.__tostring = function(a)
	return string.format("(%g, %g, %g)", a.X, a.Y, a.Z)
end
local Vector3Stub = {
	new = vec,
	zero = vec(0, 0, 0),
	yAxis = vec(0, 1, 0),
}

-- typeof() that recognises the stubs, like Roblox's does for real datatypes
local function typeofStub(v: any): string
	if type(v) == "table" and getmetatable(v) == vecMeta then
		return "Vector3"
	end
	return typeof(v)
end

-- ── Virtual instance tree ───────────────────────────────────────────────
local nodeMeta = {}
nodeMeta.__index = function(self, key)
	local method = nodeMeta[key]
	if method then
		return method
	end
	local child = rawget(self, "_children")[key]
	if child then
		return child
	end
	error(string.format("[harness] '%s' has no child named '%s'", rawget(self, "Name"), tostring(key)), 2)
end
function nodeMeta.FindFirstChild(self, name)
	return rawget(self, "_children")[name]
end
function nodeMeta.WaitForChild(self, name)
	return self[name]
end
function nodeMeta.GetChildren(self)
	local out = {}
	for _, c in rawget(self, "_children") do
		table.insert(out, c)
	end
	return out
end
function nodeMeta.GetFullName(self)
	local parent = rawget(self, "Parent")
	return if parent then parent:GetFullName() .. "." .. rawget(self, "Name") else rawget(self, "Name")
end

local function newNode(name: string, parent: any, path: string?)
	local node = setmetatable({ Name = name, Parent = parent, _children = {}, _path = path }, nodeMeta)
	if parent then
		rawget(parent, "_children")[name] = node
	end
	return node
end

local function stripName(file: string): string?
	local base = string.match(file, "^(.-)%.luau$")
	if not base then
		return nil
	end
	base = string.gsub(base, "%.server$", "")
	base = string.gsub(base, "%.client$", "")
	return base
end

local function buildDir(dirPath: string, name: string, parent: any)
	local initPath = dirPath .. "/init.luau"
	local node = newNode(name, parent, if fs.isFile(initPath) then initPath else nil)
	for _, entry in fs.readDir(dirPath) do
		local full = dirPath .. "/" .. entry
		if fs.isDir(full) then
			buildDir(full, entry, node)
		elseif entry ~= "init.luau" then
			local modName = stripName(entry)
			if modName then
				newNode(modName, node, full)
			end
		end
	end
	return node
end

-- ── require for virtual modules ─────────────────────────────────────────
local cache = {}
local loading = {}

local baseEnv = getfenv()

local function requireNode(node)
	if cache[node] ~= nil then
		return cache[node]
	end
	local path = rawget(node, "_path")
	assert(path, "[harness] cannot require a folder: " .. node:GetFullName())
	assert(not loading[node], "[harness] circular require: " .. node:GetFullName())
	loading[node] = true

	local env = setmetatable({
		script = node,
		require = requireNode,
		Color3 = Color3Stub,
		Vector3 = Vector3Stub,
		typeof = typeofStub,
	}, { __index = baseEnv })

	local chunk = luau.load(fs.readFile(path), { debugName = path, environment = env })
	local result = chunk()
	loading[node] = nil
	cache[node] = result
	return result
end

function Harness.loadShared(root: string?)
	local shared = buildDir(root or "src/shared", "Shared", nil)
	return shared, requireNode
end

Harness.stubs = { Color3 = Color3Stub, Vector3 = Vector3Stub, typeof = typeofStub }

return Harness
