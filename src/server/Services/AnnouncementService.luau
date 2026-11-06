--!strict
--[[
	AnnouncementService — shout-outs for rare moments (prompt §10).
	  Server(text)  everyone in this server sees a banner (Legendary loot, a set completed...)
	  Global(text)  every server sees it, via MessagingService (Mythic loot, Platinum mastery)
	MessagingService is rate-limited and can fail; failures are ignored (it's only flair).
]]

local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Community = require(Shared.Config.Community)
local Net = require(script.Parent.Parent.Net)

local AnnouncementService = {} :: any
local lastGlobal = 0

function AnnouncementService:Server(text: string, color: Color3?)
	Net.fireAll("Announce", text, color or Color3.fromRGB(255, 210, 60), false)
end

function AnnouncementService:Global(text: string, color: Color3?)
	local c = color or Color3.fromRGB(255, 90, 160)
	Net.fireAll("Announce", text, c, true)
	-- keep cross-server traffic modest: at most one per 10 s from this server
	if os.clock() - lastGlobal < 10 or RunService:IsStudio() then
		return
	end
	lastGlobal = os.clock()
	task.spawn(function()
		pcall(function()
			MessagingService:PublishAsync(Community.AnnounceTopic, {
				text = text,
				r = c.R,
				g = c.G,
				b = c.B,
				job = game.JobId,
			})
		end)
	end)
end

function AnnouncementService:Init(_s) end

function AnnouncementService:Start()
	if RunService:IsStudio() then
		return
	end
	pcall(function()
		MessagingService:SubscribeAsync(Community.AnnounceTopic, function(message)
			local data = message.Data
			if typeof(data) ~= "table" or data.job == game.JobId or typeof(data.text) ~= "string" then
				return
			end
			Net.fireAll(
				"Announce",
				string.sub(data.text, 1, 140),
				Color3.new(data.r or 1, data.g or 1, data.b or 1),
				true
			)
		end)
	end)
end

return AnnouncementService
