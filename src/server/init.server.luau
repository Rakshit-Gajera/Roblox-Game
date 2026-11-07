--!strict
--[[
	Server entry point. Loads every service in ORDER, calls :Init(services) on all of them,
	then :Start() on all of them. Services talk to each other through the `services` table,
	so there are no circular requires.

	To add a service: create Services/MyService.luau with Init/Start, then add its name to ORDER.
]]

local ORDER = {
	"TelemetryService",
	"DataService",
	"LiveOpsService",
	"EconomyService",
	"ProgressionService",
	"DailyService",
	"HideoutService",
	"CrewJobService",
	"AnnouncementService",
	"FlexService",
	"LeaderboardService",
	"WeeklyService",
	"SeasonService",
	"LiveEventService",
	"CrewService",
	"CodesService",
	"LayoutBuilder",
	"LootService",
	"GuardService",
	"CameraService",
	"EventService",
	"GadgetService",
	"ObjectiveService",
	"MuseumService",
	"HubService",
	"HubFunService",
	"HubLifeService",
	"PartyService",
	"GetawayService",
	"HotStreakService",
	"RaidService",
	"PetService",
	"TradeService",
	"SocialService",
	"HeistService",
}

local servicesFolder = script:WaitForChild("Services")
local services: { [string]: any } = {}

for _, name in ORDER do
	local module = servicesFolder:FindFirstChild(name)
	if module then
		services[name] = require(module :: ModuleScript) :: any
	end
end

for _, name in ORDER do
	local s = services[name]
	if s and s.Init then
		s:Init(services)
	end
end

for _, name in ORDER do
	local s = services[name]
	if s and s.Start then
		task.spawn(function()
			s:Start()
		end)
	end
end

print("[LootLegends] Server ready —", #ORDER, "services")
