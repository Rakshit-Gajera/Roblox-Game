--!strict
--[[
	CameraService — security cameras (Jewelry Store and up).

	Each camera sweeps left and right around its base direction. If it sees a player for
	Config/Heist.Cameras.SpotTime seconds, the alarm trips and every guard comes to look.
	Hacking the security terminal (or a power flicker) switches all cameras off for a while.
	Disguised players who walk calmly are ignored ("just the janitor").

	Cameras use the same "VisionCone" tag and attributes as guards, so the client draws their
	cones too (yellow → orange while spotting you; hidden when off).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local HeistConfig = require(Shared.Config.Heist)

local CameraService = {} :: any
local services: any

type Cam = {
	model: Model,
	body: BasePart,
	lens: BasePart,
	base: CFrame,
	phase: number,
	meter: number,
	state: string,
}

local SWEEP_DEGREES = 35

local function setState(cam: Cam, state: string)
	if cam.state ~= state then
		cam.state = state
		cam.model:SetAttribute("State", state)
		cam.lens.Color = if state == "Off"
			then Color3.fromRGB(60, 60, 60)
			elseif state == "Suspicious" then Color3.fromRGB(255, 160, 40)
			else Color3.fromRGB(255, 40, 40)
	end
end

function CameraService:Spawn(heist: any)
	heist.cameras = {}
	local cfg = HeistConfig.Cameras
	for i, spot in heist.built.cameraSpots do
		local model = Create("Model", { Name = "SecurityCamera" })
		Create("Part", {
			Name = "Mount",
			Anchored = true,
			CanCollide = false,
			Size = Vector3.new(0.4, 1.2, 0.4),
			CFrame = spot.cframe * CFrame.new(0, 0.9, 0),
			Color = Color3.fromRGB(70, 70, 80),
			Parent = model,
		})
		local body = Create("Part", {
			Name = "Body",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			Size = Vector3.new(1, 0.9, 1.8),
			CFrame = spot.cframe,
			Color = Color3.fromRGB(230, 230, 235),
			Parent = model,
		}) :: Part
		local lens = Create("Part", {
			Name = "Lens",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Size = Vector3.new(0.5, 0.5, 0.5),
			CFrame = spot.cframe * CFrame.new(0, 0, -0.95),
			Color = Color3.fromRGB(255, 40, 40),
			Parent = model,
		}) :: Part
		model.PrimaryPart = body
		model:SetAttribute("VisionRange", cfg.Range)
		model:SetAttribute("VisionAngle", cfg.Angle)
		model:SetAttribute("ConeDrop", spot.cframe.Position.Y - heist.built.floorY - 0.15)
		model:SetAttribute("State", "Patrol")
		model:SetAttribute("HeistId", heist.id)
		model.Parent = heist.built.fx -- Fx isn't a vision blocker, so cameras never block each other
		CollectionService:AddTag(model, "VisionCone")
		table.insert(heist.cameras, {
			model = model,
			body = body,
			lens = lens,
			base = spot.cframe,
			phase = (i - 1) * 1.7,
			meter = 0,
			state = "Patrol",
		})
	end
end

local function canSee(heist: any, cam: Cam, run: any): boolean
	if run.hidden or run.jailed or run.escaped or run.failed then
		return false
	end
	-- a calm janitor is nobody's business
	if run.disguisedUntil and run.disguisedUntil > os.clock() and not run.sprinting then
		return false
	end
	local char = run.player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	local cfg = HeistConfig.Cameras
	local origin = cam.lens.Position
	local to = hrp.Position - origin
	local flatTo = Vector3.new(to.X, 0, to.Z)
	if flatTo.Magnitude > cfg.Range or flatTo.Magnitude < 0.1 then
		return false
	end
	local look = cam.body.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.01 or flatLook.Unit:Dot(flatTo.Unit) < math.cos(math.rad(cfg.Angle / 2)) then
		return false
	end
	return Workspace:Raycast(origin, to, heist.rayParams) == nil
end

--- Called ~10×/second per heist.
function CameraService:Step(heist: any, dt: number)
	if not heist.cameras or #heist.cameras == 0 or not heist.rayParams then
		return
	end
	local now = os.clock()
	local cfg = HeistConfig.Cameras
	local off = (heist.camerasOffUntil or 0) > now
	for _, cam: Cam in heist.cameras do
		if off then
			setState(cam, "Off")
			cam.meter = 0
			continue
		end
		local yaw = math.sin(now * 2 * math.pi / cfg.SweepPeriod + cam.phase) * SWEEP_DEGREES
		local cf = cam.base * CFrame.Angles(0, math.rad(yaw), 0)
		cam.body.CFrame = cf
		cam.lens.CFrame = cf * CFrame.new(0, 0, -0.95)

		local seenRun = nil
		for _, run in heist.runs do
			if canSee(heist, cam, run) then
				seenRun = run
				break
			end
		end
		if seenRun then
			cam.meter += dt / cfg.SpotTime
		else
			cam.meter = math.max(0, cam.meter - dt)
		end
		setState(cam, if cam.meter > 0 then "Suspicious" else "Patrol")

		if seenRun and cam.meter >= 1 then
			cam.meter = 0
			local hrp = (seenRun.player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
			services.HeistService:Event(heist, "CameraSpotted", { pos = hrp.Position })
			services.HeistService:RaiseAlarm(heist, { def = { displayName = "A security camera" } })
			services.GuardService:AlertAll(heist, hrp.Position)
		end
	end
end

function CameraService:Init(s)
	services = s
end

return CameraService
