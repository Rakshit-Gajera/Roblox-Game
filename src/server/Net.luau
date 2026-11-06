--!strict
--[[
	Net — the server's front door for every client request (prompt §14.4).

	Net.on(name, { rate = {capacity, perSecond} }, handler)
	  * rate-limits per player (token bucket),
	  * wraps the handler in pcall so a bad request can't crash a service,
	  * logs every rejection with a reason (Net.reject).

	Handlers must still validate their own arguments (types, distance, state, ownership).
	Helper validators live here so the checks look the same everywhere.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local RateLimiter = require(Shared.Util.RateLimiter)

local Net = {}

local limiters: { RateLimiter.RateLimiter } = {}
local rejectCounts: { [Player]: number } = {}

--- Log a rejected request. Repeated spam is summarised so the output stays readable.
function Net.reject(player: Player, remoteName: string, reason: string)
	local n = (rejectCounts[player] or 0) + 1
	rejectCounts[player] = n
	if n <= 20 or n % 50 == 0 then
		warn(string.format("[Net] rejected %s from %s (%d): %s", remoteName, player.Name, n, reason))
	end
end

export type Options = { rate: { number }? }

function Net.on(name: string, opts: Options, handler: (Player, ...any) -> ())
	local rate = opts.rate or { 10, 5 }
	local limiter = RateLimiter.new(rate[1], rate[2])
	table.insert(limiters, limiter)
	Remotes.get(name).OnServerEvent:Connect(function(player, ...)
		if not limiter:allow(player, os.clock()) then
			Net.reject(player, name, "rate limited")
			return
		end
		local args = table.pack(...)
		local ok, err = pcall(function()
			handler(player, table.unpack(args, 1, args.n))
		end)
		if not ok then
			warn(string.format("[Net] handler error in %s from %s: %s", name, player.Name, tostring(err)))
		end
	end)
end

function Net.fire(player: Player, name: string, ...: any)
	Remotes.get(name):FireClient(player, ...)
end

function Net.fireAll(name: string, ...: any)
	Remotes.get(name):FireAllClients(...)
end

-- ── Validators ──────────────────────────────────────────────────────────

--- A finite Vector3 with a sensible length, returned as a unit vector (or nil if invalid).
function Net.unitVector(v: any): Vector3?
	if typeof(v) ~= "Vector3" then
		return nil
	end
	local m = v.Magnitude
	if m ~= m or m < 0.1 or m > 10 then -- m ~= m catches NaN
		return nil
	end
	return v.Unit
end

function Net.isFiniteNumber(x: any): boolean
	return typeof(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

function Net.init()
	Players.PlayerRemoving:Connect(function(player)
		rejectCounts[player] = nil
		for _, l in limiters do
			l:clear(player)
		end
	end)
end

return Net
