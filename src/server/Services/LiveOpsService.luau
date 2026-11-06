--!strict
--[[
	LiveOpsService — the live schedule (prompt §14.6, M8).

	Config/LiveOps.luau is the schedule that ships with the game. On top of that, the server reads
	overrides from DataStore "LiveOps_v1", key "Overrides", at startup and every 5 minutes, so you
	can switch on an event, change the weekend boost or pick next week's Big Score WITHOUT
	publishing an update. See README §8 for how to write one. Bad overrides are ignored.

	Everyone else asks this service, never Config/LiveOps directly:
	  :Config()          merged schedule
	  :Boosts()          { xp, cash, names } active right now (events + weekend)
	  :Phase(name)       where a Hub clock event (ArmoredTruck / GoldenTrain) is right now
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LiveOps = require(Shared.Config.LiveOps)
local LiveClock = require(Shared.Logic.LiveClock)

local LiveOpsService = {} :: any

local REFRESH_SECONDS = 300
local merged: { [string]: any } = LiveOps :: any
local lastApplied = ""
local serverStart = os.time()

-- Studio demo clocks (LiveOps.StudioDemo): truck every 3 min from 20 s after Play; train always open
local function demoDef(name: string): LiveClock.ClockDef?
	if not (RunService:IsStudio() and merged.StudioDemo) then
		return nil
	end
	if name == "ArmoredTruck" then
		return { everySeconds = 180, offsetSeconds = serverStart + 20, durationSeconds = 60 }
	elseif name == "GoldenTrain" then
		return { everySeconds = 3600, offsetSeconds = serverStart - 5, durationSeconds = 3599 }
	end
	return nil
end

function LiveOpsService:Config(): { [string]: any }
	return merged
end

function LiveOpsService:Boosts(now: number?): LiveClock.Boosts
	return LiveClock.boosts(merged.Events or {}, merged.Weekend, now or os.time())
end

function LiveOpsService:Phase(name: string, now: number?): LiveClock.Phase?
	local def = merged.LiveEvents and merged.LiveEvents[name]
	if not def then
		return nil
	end
	return LiveClock.phase(demoDef(name) or def, now or os.time())
end

local function load()
	local ok, overrides = pcall(function()
		return DataStoreService:GetDataStore("LiveOps_v1"):GetAsync("Overrides")
	end)
	if not ok then
		return -- Studio without API access, or DataStores are down: keep the shipped schedule
	end
	local applied
	merged, applied = LiveClock.mergeOverrides(LiveOps :: any, overrides)
	local summary = table.concat(applied, ", ")
	if summary ~= lastApplied then
		lastApplied = summary
		print("[LiveOps] overrides applied:", if summary == "" then "(none)" else summary)
	end
end

function LiveOpsService:Init(_s) end

function LiveOpsService:Start()
	task.spawn(function()
		while true do
			load()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return LiveOpsService
