--!strict
--[[
	CrewJobService — hire NPC crew and send them on side jobs (prompt §8).
	Rules in Logic/CrewJobs (pure, tested). The reward is rolled when the job starts and saved,
	so it can't be rerolled by rejoining. Time = server os.time only.

	Remote: RequestCrew(action, memberId, jobId)
	  "hire", memberId          hire a crew member (cash)
	  "send", memberId, jobId   send them on a job
	  "collect", memberId       collect a finished job
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrewJobs = require(Shared.Logic.CrewJobs)
local Hideout = require(Shared.Logic.Hideout)
local Crew = require(Shared.Config.Crew)
local Loot = require(Shared.Config.Loot)
local SeededRandom = require(Shared.Util.SeededRandom)
local TimeKeys = require(Shared.Util.TimeKeys)
local Net = require(script.Parent.Parent.Net)

local CrewJobService = {} :: any
local services: any
local GOOD = Color3.fromRGB(120, 255, 140)
local rng = SeededRandom.new(os.time() * 7 + math.random(1, 1e6))

local function profileOf(player: Player): any
	return services.DataService:Get(player)
end

function CrewJobService:NextUpLines(player: Player): { string }
	local p = profileOf(player)
	if not p then
		return {}
	end
	local now = os.time()
	local back = CrewJobs.nextReturn(p.crew, now)
	if back == nil then
		return { "Your crew is idle — send them on a side job (press H)" }
	elseif back <= 0 then
		return { "Your crew is back with loot — collect it (press H)!" }
	end
	return { "Crew returns in " .. TimeKeys.formatDuration(back) }
end

function CrewJobService:Hire(player: Player, memberId: string)
	local p = profileOf(player)
	local m = Crew.MembersById[memberId]
	if not p or not m or p.crew.hired[memberId] then
		return
	end
	if not services.EconomyService:SpendCash(player, m.hireCost, "Crew", "Hire_" .. memberId) then
		return services.HeistService:Toast(player, "Not enough cash to hire " .. m.name .. ".")
	end
	p.crew.hired[memberId] = true
	services.HeistService:Toast(player, m.name .. " joined your crew!", GOOD)
	services.DataService:Changed(player)
end

function CrewJobService:Send(player: Player, memberId: string, jobId: string)
	local p = profileOf(player)
	if not p then
		return
	end
	local slots = Hideout.slots(p.hideout, "CrewLounge")
	local ok, why = CrewJobs.start(p.crew, memberId, jobId, os.time(), rng, slots)
	if not ok then
		return services.HeistService:Toast(player, why)
	end
	local m, j = Crew.MembersById[memberId], Crew.JobsById[jobId]
	services.HeistService:Toast(
		player,
		string.format("%s is off on %s — back in %s.", m.name, j.name, TimeKeys.formatDuration(j.minutes * 60)),
		GOOD
	)
	services.TelemetryService:Funnel(player, "CrewJobSent")
	services.DataService:Changed(player)
end

function CrewJobService:Collect(player: Player, memberId: string)
	local p = profileOf(player)
	if not p then
		return
	end
	local reward = CrewJobs.collect(p.crew, memberId, os.time())
	if not reward then
		return services.HeistService:Toast(player, "Not back yet!")
	end
	local parts = {}
	if reward.cash > 0 then
		services.EconomyService:AddCash(player, reward.cash, "CrewJob", memberId)
		table.insert(parts, "$" .. reward.cash)
	end
	if reward.charges then
		for gadget, n in reward.charges do
			p.bonusCharges[gadget] = (p.bonusCharges[gadget] or 0) + n
			table.insert(parts, string.format("+%d %s charges", n, gadget))
		end
	end
	if reward.trophy then
		services.HideoutService:AddTrophies(player, { reward.trophy })
		local item = Loot.ById[reward.trophy]
		table.insert(parts, "trophy: " .. (if item then item.name else reward.trophy))
	end
	services.HeistService:Toast(
		player,
		Crew.MembersById[memberId].name .. " brought back " .. table.concat(parts, ", ") .. "!",
		GOOD
	)
	services.DataService:Changed(player)
end

function CrewJobService:Init(s)
	services = s
end

function CrewJobService:Start()
	Net.on("RequestCrew", { rate = { 6, 2 } }, function(player, action, memberId, jobId)
		if typeof(memberId) ~= "string" then
			return Net.reject(player, "RequestCrew", "bad member")
		end
		if action == "hire" then
			self:Hire(player, memberId)
		elseif action == "send" and typeof(jobId) == "string" then
			self:Send(player, memberId, jobId)
		elseif action == "collect" then
			self:Collect(player, memberId)
		else
			Net.reject(player, "RequestCrew", "bad action")
		end
	end)
end

return CrewJobService
