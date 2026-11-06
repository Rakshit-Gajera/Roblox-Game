--!strict
--[[
	TelemetryService — the only place that talks to Roblox AnalyticsService (prompt §14.7).
	Every call is wrapped in pcall: analytics must never break gameplay.

	Funnel steps are logged once per player EVER: the "already done" flags live in the saved
	profile (profile.funnel). Before the profile loads, a per-session table is used as a fallback.
	How to read the results: README → "Analytics".
]]

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local FUNNEL_STEPS = {
	"Joined",
	"HeistStarted",
	"LootGrabbed",
	"Escaped",
	"FirstUpgrade",
	"Day1RewardClaimed",
	"CrewJobSent",
}

local FIELD_KEYS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}

local TelemetryService = {} :: any
local doneSteps: { [Player]: { [string]: boolean } } = {}

local function fields(values: { string }?): { [string]: string }?
	if not values then
		return nil
	end
	local out = {}
	for i = 1, math.min(#values, 3) do
		out[FIELD_KEYS[i]] = values[i]
	end
	return out
end

local services: any

function TelemetryService:Init(s)
	services = s
end

function TelemetryService:Start()
	-- "Joined" waits for the save so it is only counted for brand-new players
	services.DataService:OnLoaded(function(player: Player)
		self:Funnel(player, "Joined")
	end)
	Players.PlayerRemoving:Connect(function(player)
		doneSteps[player] = nil
	end)
end

--- Onboarding funnel step (see FUNNEL_STEPS). Logged once.
function TelemetryService:Funnel(player: Player, stepName: string)
	local step = table.find(FUNNEL_STEPS, stepName)
	if not step then
		warn("[Telemetry] unknown funnel step", stepName)
		return
	end
	local profile = services and services.DataService:Get(player)
	local done = if profile then profile.funnel else (doneSteps[player] or {})
	if not profile then
		doneSteps[player] = done
	end
	if done[stepName] then
		return
	end
	done[stepName] = true
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
	if not ok then
		warn("[Telemetry] funnel failed:", err)
	end
end

--- Custom event, e.g. Custom(player, "HeistResult", 1, {"CornerShop", "escaped", "3stars"})
function TelemetryService:Custom(player: Player, eventName: string, value: number?, fieldValues: { string }?)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1, fields(fieldValues) :: any)
	end)
end

--- Economy event. flow: "Source" (earned) or "Sink" (spent).
function TelemetryService:Economy(
	player: Player,
	flow: "Source" | "Sink",
	amount: number,
	endingBalance: number,
	transactionType: string, -- e.g. "Gameplay", "Shop"
	itemSku: string?
)
	pcall(function()
		AnalyticsService:LogEconomyEvent(
			player,
			if flow == "Source" then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink,
			"Cash",
			amount,
			endingBalance,
			transactionType,
			itemSku
		)
	end)
end

--- Progression event, used for rank-ups (M3).
function TelemetryService:Progression(player: Player, pathName: string, level: number, levelName: string?)
	pcall(function()
		AnalyticsService:LogProgressionCompleteEvent(player, pathName, level, levelName)
	end)
end

return TelemetryService
