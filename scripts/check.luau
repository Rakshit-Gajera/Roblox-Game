--[[
	One command to check everything:   lune run scripts/check
	  1. Lune tests (pure logic)
	  2. Type check with luau-lsp (Roblox types, strict mode)
	  3. Selene lint
	  4. StyLua formatting check   (fix with: stylua src tests scripts)

	First run downloads Roblox type definitions into .luau-lsp/ (ignored by git).
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local net = require("@lune/net")

local DEFS = ".luau-lsp/globalTypes.d.luau"
local DEFS_URL = "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau"

local failed = {}

local function run(label: string, cmd: string, args: { string })
	print(("\n── %s ──"):format(label))
	local result = process.exec(cmd, args, { stdio = "inherit", shell = true })
	if not result.ok then
		table.insert(failed, label)
	end
end

if not fs.isFile(DEFS) then
	print("Downloading Roblox type definitions...")
	if not fs.isDir(".luau-lsp") then
		fs.writeDir(".luau-lsp")
	end
	local res = net.request(DEFS_URL)
	assert(res.ok, "download failed: " .. tostring(res.statusCode))
	fs.writeFile(DEFS, res.body)
end

run("Tests", "lune", { "run", "tests/run" })
run("Sourcemap", "rojo", { "sourcemap", "default.project.json", "-o", "sourcemap.json" })
run("Types", "luau-lsp", {
	"analyze",
	"--sourcemap=sourcemap.json",
	"--definitions=" .. DEFS,
	"--no-strict-dm-types",
	"src",
})
run("Lint", "selene", { "src" })
run("Format", "stylua", { "--check", "src", "tests", "scripts" })

print("")
if #failed == 0 then
	print("All checks passed ✓")
	process.exit(0)
else
	print("Failed: " .. table.concat(failed, ", "))
	process.exit(1)
end
