--!strict
--[[
	CodesService — redeemable codes for social media and creators (prompt §10).
	Codes live in Config/Codes.luau (case-insensitive, one use per player, UTC expiry).
	Remote: RequestCode(text) — rate-limited to stop guessing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Flex = require(Shared.Logic.Flex)
local Codes = require(Shared.Config.Codes)
local Net = require(script.Parent.Parent.Net)

local CodesService = {} :: any
local services: any

function CodesService:Redeem(player: Player, text: string)
	local p = services.DataService:Get(player)
	if not p then
		return
	end
	local entry, keyOrReason = Flex.redeem(Codes, text, os.time(), p.codes)
	if not entry then
		return services.HeistService:Toast(player, keyOrReason, Color3.fromRGB(255, 160, 80))
	end
	p.codes[keyOrReason] = true
	local got = services.DailyService:Grant(player, entry.reward, "Code")
	services.HeistService:Toast(player, "Code redeemed: " .. got .. "!", Color3.fromRGB(120, 255, 140))
	services.DataService:Changed(player)
end

function CodesService:Init(s)
	services = s
end

function CodesService:Start()
	Net.on("RequestCode", { rate = { 3, 0.2 } }, function(player, text)
		if typeof(text) ~= "string" or #text > 40 then
			return Net.reject(player, "RequestCode", "bad code")
		end
		self:Redeem(player, text)
	end)
end

return CodesService
