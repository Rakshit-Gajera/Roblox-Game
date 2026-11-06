--!strict
--[[
	Migrations — bring any old save up to today's shape (prompt §14.5).

	1. STEPS[n] turns a version-n save into version n+1 (rename, reshape, convert fields).
	2. reconcile() then adds any field from the template that the save is missing, without
	   touching values that are already there.
	A save from a NEWER version than this server knows (e.g. during an update rollout) is left
	alone and flagged `future`, so the server won't overwrite data it doesn't understand.

	Pure: tested in tests/data.spec.luau.
]]

local Template = require(script.Parent.Template)

local Migrations = {}

export type Step = (data: { [string]: any }) -> ()

-- Example of how a future step looks:
--   [1] = function(data) data.cash = data.money or 0; data.money = nil end,  -- v1 → v2
Migrations.STEPS = {} :: { [number]: Step }

local function isArray(t: { [any]: any }): boolean
	return #t > 0 or next(t) == nil
end

--- Fill in missing keys from `template` (deep for dictionaries; arrays are left as they are).
function Migrations.reconcile(data: { [string]: any }, template: { [string]: any })
	for key, default in template do
		local current = data[key]
		if current == nil then
			data[key] = if typeof(default) == "table" then table.clone(default) else default
		elseif typeof(current) == "table" and typeof(default) == "table" and not isArray(default) then
			Migrations.reconcile(current, default)
		end
	end
end

export type Status = "new" | "ok" | "migrated" | "future"

--- Returns the up-to-date profile and what happened.
function Migrations.migrate(data: any, now: number, steps: { [number]: Step }?, targetVersion: number?): (any, Status)
	local target = targetVersion or Template.VERSION
	local stepList = steps or Migrations.STEPS
	if typeof(data) ~= "table" then
		return Template.new(now), "new"
	end
	local version = if typeof(data.version) == "number" then data.version else 0
	if version > target then
		return data, "future"
	end
	local status: Status = "ok"
	while version < target do
		local step = stepList[version]
		if step then
			step(data)
		end
		version += 1
		data.version = version
		status = "migrated"
	end
	Migrations.reconcile(data, Template.new(now) :: any)
	return data, status
end

return Migrations
