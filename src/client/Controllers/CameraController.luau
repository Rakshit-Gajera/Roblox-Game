--!strict
-- CameraController — light screen shake for juice (catches, alarms, close calls).

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraController = {} :: any

local intensity = 0
local decayPerSecond = 0

--- Shake the camera. magnitude ~0.3 (light) to ~1.2 (big), duration in seconds.
function CameraController:Shake(magnitude: number, duration: number)
	if magnitude > intensity then
		intensity = magnitude
		decayPerSecond = magnitude / math.max(duration, 0.05)
	end
end

function CameraController:Init(_controllers) end

function CameraController:Start()
	-- Runs right after the default camera so our offset is applied on top of it.
	RunService:BindToRenderStep("LootLegendsShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if intensity <= 0 then
			return
		end
		local camera = Workspace.CurrentCamera
		local t = os.clock() * 40
		local offset = Vector3.new(math.noise(t, 0, 0), math.noise(0, t, 0), 0) * intensity
		camera.CFrame = camera.CFrame * CFrame.new(offset) * CFrame.Angles(0, 0, math.noise(0, 0, t) * intensity * 0.03)
		intensity = math.max(0, intensity - decayPerSecond * dt)
	end)
end

return CameraController
