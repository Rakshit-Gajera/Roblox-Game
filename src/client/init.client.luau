--!strict
--[[
	Client entry point. Same pattern as the server: Init all controllers, then Start them.
	Controllers only show things and send *requests*; the server decides what really happens.
]]

local ORDER = {
	"FeedbackController",
	"CameraController",
	"UIController",
	"MinigameController",
	"InputController",
	"GadgetController",
	"TutorialController",
	"CrewController",
	"HubController",
	"ChaseController",
}

local folder = script:WaitForChild("Controllers")
local controllers: { [string]: any } = {}

for _, name in ORDER do
	local module = folder:FindFirstChild(name)
	if module then
		controllers[name] = require(module :: ModuleScript) :: any
	end
end

for _, name in ORDER do
	local c = controllers[name]
	if c and c.Init then
		c:Init(controllers)
	end
end

for _, name in ORDER do
	local c = controllers[name]
	if c and c.Start then
		task.spawn(function()
			c:Start()
		end)
	end
end

print("[LootLegends] Client ready")
