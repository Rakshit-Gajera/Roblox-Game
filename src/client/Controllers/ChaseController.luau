--!strict
--[[
	ChaseController — draws and drives the Getaway Chase (server: GetawayService).

	The course comes from the seed (Logic/Chase.generate), built far away in a client-only
	scene: a three-lane road, cartoon police cars and barriers, ramps, cash bags, buildings.
	Steer with A/D or ←/→ (or the big on-screen buttons on phones). We record each lane change
	with its time and send the list at the end; the server replays it (Logic/Chase.simulate),
	so what you see here matches your real result.
]]

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Remotes = require(Shared.Remotes)
local Chase = require(Shared.Logic.Chase)
local ChaseConfig = require(Shared.Config.Chase)
local Cosmetics = require(Shared.Config.Cosmetics)

local ChaseController = {} :: any
local controllers: any

local player = Players.LocalPlayer
local ORIGIN = CFrame.new(0, 900, 40000) -- far from heists (x = slot × 1000) and the Hub (y = 200)
local active = false

local function laneX(lane: number): number
	return (lane - (ChaseConfig.Lanes + 1) / 2) * ChaseConfig.LaneWidth
end

local function part(props: { [string]: any }): BasePart
	local p = Create(props.ClassName or "Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
		Material = Enum.Material.SmoothPlastic,
	})
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	return p :: BasePart
end

-- a little car: body + cabin + wheels. Returns the model (PrimaryPart = body).
local function car(parent: Instance, color: Color3, police: boolean): Model
	local m = Create("Model", { Name = if police then "PoliceCar" else "Van", Parent = parent })
	local body = part({ Name = "Body", Size = Vector3.new(5, 2.4, 9), Color = color, Parent = m })
	part({
		Name = "Cabin",
		Size = Vector3.new(4.6, 2, 4.5),
		CFrame = body.CFrame * CFrame.new(0, 2.2, if police then 0.5 else -1),
		Color = if police then Color3.new(1, 1, 1) else color,
		Parent = m,
	})
	part({
		Name = "Glass",
		Size = Vector3.new(4.2, 1.4, 0.2),
		CFrame = body.CFrame * CFrame.new(0, 2.3, if police then -1.8 else -3.3),
		Color = Color3.fromRGB(40, 50, 70),
		Material = Enum.Material.Glass,
		Parent = m,
	})
	for _, x in { -2.6, 2.6 } do
		for _, z in { -3, 3 } do
			part({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.8, 2, 2),
				CFrame = body.CFrame * CFrame.new(x, -1, z),
				Color = Color3.fromRGB(25, 25, 25),
				Parent = m,
			})
		end
	end
	if police then
		part({
			Name = "LightRed",
			Size = Vector3.new(1.4, 0.5, 0.8),
			CFrame = body.CFrame * CFrame.new(-0.8, 3.45, 0.5),
			Color = Color3.fromRGB(255, 40, 40),
			Material = Enum.Material.Neon,
			Parent = m,
		})
		part({
			Name = "LightBlue",
			Size = Vector3.new(1.4, 0.5, 0.8),
			CFrame = body.CFrame * CFrame.new(0.8, 3.45, 0.5),
			Color = Color3.fromRGB(40, 120, 255),
			Material = Enum.Material.Neon,
			Parent = m,
		})
	end
	m.PrimaryPart = body
	return m
end

local function buildScene(course: Chase.Course): (Model, { Instance })
	local scene = Create("Model", { Name = "GetawayChase", Parent = Workspace })
	local length = ChaseConfig.Speed * (course.duration + 4) + 200
	local mid = ORIGIN * CFrame.new(0, 0, -length / 2 + 60)
	part({
		Name = "Ground",
		Size = Vector3.new(400, 1, length),
		CFrame = mid * CFrame.new(0, -1, 0),
		Color = Color3.fromRGB(100, 160, 90),
		Material = Enum.Material.Grass,
		Parent = scene,
	})
	local roadWidth = ChaseConfig.LaneWidth * course.lanes + 6
	part({
		Name = "Road",
		Size = Vector3.new(roadWidth, 0.4, length),
		CFrame = mid * CFrame.new(0, -0.3, 0),
		Color = Color3.fromRGB(60, 62, 70),
		Material = Enum.Material.Asphalt,
		Parent = scene,
	})
	for lane = 1, course.lanes - 1 do
		local x = laneX(lane) + ChaseConfig.LaneWidth / 2
		for z = 0, length, 14 do
			part({
				Name = "Dash",
				Size = Vector3.new(0.4, 0.05, 6),
				CFrame = ORIGIN * CFrame.new(x, -0.08, -z + 60),
				Color = Color3.new(1, 1, 1),
				Parent = scene,
			})
		end
	end
	-- buildings and lamps on both sides
	local rng = Random.new(course.events[1] and math.floor(course.events[1].t * 1000) or 1)
	local palette = {
		Color3.fromRGB(230, 170, 120),
		Color3.fromRGB(150, 180, 220),
		Color3.fromRGB(220, 220, 200),
		Color3.fromRGB(190, 140, 190),
	}
	for z = 0, length, 22 do
		for _, side in { -1, 1 } do
			local h = rng:NextNumber(10, 34)
			part({
				Name = "Building",
				Size = Vector3.new(16, h, 18),
				CFrame = ORIGIN * CFrame.new(side * (roadWidth / 2 + 14), h / 2 - 0.5, -z + 60),
				Color = palette[rng:NextInteger(1, #palette)],
				Parent = scene,
			})
			if z % 44 == 0 then
				part({
					Name = "Lamp",
					Size = Vector3.new(0.5, 9, 0.5),
					CFrame = ORIGIN * CFrame.new(side * (roadWidth / 2 + 1.5), 4, -z + 60),
					Color = Color3.fromRGB(50, 50, 55),
					Parent = scene,
				})
			end
		end
	end
	-- the course
	local objects: { Instance } = {}
	for i, e in course.events do
		local cf = ORIGIN * CFrame.new(laneX(e.lane), 0, -ChaseConfig.Speed * e.t)
		local obj: Instance
		if e.kind == "Police" then
			local m = car(scene, Color3.fromRGB(30, 50, 120), true)
			m:PivotTo(cf * CFrame.new(0, 1.4, 0))
			obj = m
		elseif e.kind == "Barrier" then
			obj = part({
				Name = "Barrier",
				Size = Vector3.new(6, 2.6, 1),
				CFrame = cf * CFrame.new(0, 1.3, 0),
				Color = Color3.fromRGB(255, 140, 40),
				Material = Enum.Material.Neon,
				Parent = scene,
			})
			part({
				Name = "Stripe",
				Size = Vector3.new(6.05, 0.6, 1.05),
				CFrame = cf * CFrame.new(0, 1.3, 0),
				Color = Color3.new(1, 1, 1),
				Parent = obj,
			})
		elseif e.kind == "Ramp" then
			obj = part({
				ClassName = "WedgePart",
				Name = "Ramp",
				Size = Vector3.new(6, 2, 7),
				CFrame = cf * CFrame.new(0, 1, 0) * CFrame.Angles(0, math.rad(180), 0),
				Color = Color3.fromRGB(255, 215, 60),
				Parent = scene,
			})
		else
			obj = part({
				Name = "CashBag",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(2.6, 2.6, 2.6),
				CFrame = cf * CFrame.new(0, 2, 0),
				Color = Color3.fromRGB(80, 180, 90),
				Material = Enum.Material.Fabric,
				Parent = scene,
			})
			Create(
				"BillboardGui",
				{ Size = UDim2.fromOffset(40, 40), StudsOffset = Vector3.new(0, 2.2, 0), Parent = obj },
				{
					Create("TextLabel", {
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Font = Enum.Font.FredokaOne,
						TextScaled = true,
						TextColor3 = Color3.fromRGB(255, 220, 80),
						TextStrokeTransparency = 0.2,
						Text = "$",
					}),
				}
			)
		end
		objects[i] = obj
	end
	return scene, objects
end

local function buildHud(): (ScreenGui, TextLabel)
	local gui = Create("ScreenGui", {
		Name = "ChaseHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 15,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local label = Create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(460, 54),
		BackgroundColor3 = Color3.fromRGB(20, 20, 35),
		BackgroundTransparency = 0.25,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 220, 90),
		Text = "",
		Parent = gui,
	}, { Create("UICorner", { CornerRadius = UDim.new(0, 12) }) })
	return gui, label
end

local function spill(at: Vector3, parent: Instance)
	for _ = 1, 5 do
		local coin = part({
			Name = "Spill",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.9, 0.9, 0.9),
			CFrame = CFrame.new(at + Vector3.new(0, 3, 4)),
			Color = Color3.fromRGB(255, 210, 60),
			Material = Enum.Material.Neon,
			Parent = parent,
		})
		local target = at + Vector3.new(math.random(-8, 8), math.random(4, 9), math.random(8, 22))
		TweenService:Create(
			coin,
			TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = target, Transparency = 1 }
		):Play()
		Debris:AddItem(coin, 1)
	end
end

local function run(heistId: number, seed: number)
	if active then
		return
	end
	active = true
	local ui = controllers.UIController
	local course = Chase.generate(seed, ChaseConfig)
	local scene, objects = buildScene(course)
	local profile = ui:GetProfile()
	local paint = profile and profile.equipped and Cosmetics.ById[profile.equipped.Van or ""]
	local van = car(scene, if paint then paint.color else Color3.fromRGB(70, 200, 190), false)
	local chasers = { car(scene, Color3.fromRGB(30, 50, 120), true), car(scene, Color3.fromRGB(30, 50, 120), true) }
	local hud, hudLabel = buildHud()
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable

	local inputs: { Chase.Input } = {}
	local lane = math.ceil(course.lanes / 2)
	local x = laneX(lane)
	local started = os.clock()
	local lastInputT = -1
	local nextEvent = 1
	local airUntil = -1
	local bags, crashes = 0, 0

	-- the lane at time t, exactly as the server's replay sees it
	local function laneAt(t: number): number
		local l = math.ceil(course.lanes / 2)
		for _, input in inputs do
			if input.t <= t then
				l = input.lane
			else
				break
			end
		end
		return l
	end

	local function steer(dir: number)
		local t = os.clock() - started
		local newLane = math.clamp(lane + dir, 1, course.lanes)
		if newLane == lane or t > course.duration or t < lastInputT + ChaseConfig.MinLaneChangeGap + 0.02 then
			return
		end
		lane = newLane
		lastInputT = t
		table.insert(inputs, { t = t, lane = lane })
	end

	local function onAction(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		local k = input.KeyCode
		if k == Enum.KeyCode.A or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
			steer(-1)
		else
			steer(1)
		end
		return Enum.ContextActionResult.Sink
	end
	ContextActionService:BindActionAtPriority(
		"ChaseSteer",
		onAction,
		false,
		3000,
		Enum.KeyCode.A,
		Enum.KeyCode.D,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right,
		Enum.KeyCode.DPadLeft,
		Enum.KeyCode.DPadRight,
		Enum.KeyCode.W,
		Enum.KeyCode.S,
		Enum.KeyCode.Space
	)
	-- W/S/Space are bound (and ignored) so the character doesn't wander while you drive
	for i, dir in { -1, 1 } do
		local b = Create("TextButton", {
			AnchorPoint = Vector2.new(if i == 1 then 0 else 1, 1),
			Position = if i == 1 then UDim2.new(0, 24, 1, -24) else UDim2.new(1, -24, 1, -24),
			Size = UDim2.fromOffset(140, 140),
			BackgroundColor3 = Color3.fromRGB(255, 140, 60),
			BackgroundTransparency = 0.2,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			Text = if dir < 0 then "◀" else "▶",
			Parent = hud,
		}, { Create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		b.Activated:Connect(function()
			steer(dir)
		end)
	end

	ui:BigText("GETAWAY!", Color3.fromRGB(255, 220, 70), "Dodge the cops · ramps fly · grab the $ bags", 1.8)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock() - started
		-- events we just passed: same rules as the server's replay
		while nextEvent <= #course.events and course.events[nextEvent].t <= t do
			local e = course.events[nextEvent]
			local obj = objects[nextEvent]
			if e.lane == laneAt(e.t) then
				if e.kind == "Cash" then
					bags += 1
					controllers.FeedbackController:Play("CashSecured")
					if obj then
						obj:Destroy()
					end
				elseif e.kind == "Ramp" then
					if e.t >= airUntil then
						airUntil = e.t + ChaseConfig.JumpTime
					end
				elseif e.t >= airUntil then
					crashes += 1
					controllers.CameraController:Shake(0.9, 0.5)
					controllers.FeedbackController:Play("GuardAlert")
					spill(van:GetPivot().Position, scene)
					if obj and obj:IsA("Model") then
						local pivot = obj:GetPivot()
						obj:PivotTo(
							pivot
								* CFrame.new(math.random(-6, 6), 2, 0)
								* CFrame.Angles(0, math.rad(math.random(40, 140)), math.rad(25))
						)
					elseif obj and obj:IsA("BasePart") then
						obj.CFrame = obj.CFrame * CFrame.new(0, 3, 0) * CFrame.Angles(math.rad(60), 0, 0)
					end
				end
			end
			nextEvent += 1
		end
		-- move the van
		x += (laneX(lane) - x) * math.min(1, dt * 12)
		local air = 0
		if t < airUntil then
			local f = 1 - (airUntil - t) / ChaseConfig.JumpTime
			air = math.sin(f * math.pi) * 6
		end
		local z = -ChaseConfig.Speed * t
		local tilt = (laneX(lane) - x) * -0.04
		van:PivotTo(ORIGIN * CFrame.new(x, 1.4 + air, z) * CFrame.Angles(0, 0, tilt))
		for i, c in chasers do
			c:PivotTo(ORIGIN * CFrame.new(laneX(if i == 1 then 1 else course.lanes), 1.4, z + 16 + i * 4))
			local flash = math.floor(t * 6) % 2 == 0
			local red = c:FindFirstChild("LightRed") :: BasePart?
			local blue = c:FindFirstChild("LightBlue") :: BasePart?
			if red and blue then
				red.Transparency = if flash then 0 else 0.7
				blue.Transparency = if flash then 0.7 else 0
			end
		end
		camera.CFrame = CFrame.lookAt(
			(ORIGIN * CFrame.new(x * 0.6, 10, z + 22)).Position,
			(ORIGIN * CFrame.new(x * 0.8, 2, z - 24)).Position
		)
		hudLabel.Text =
			string.format("🚐 %.0f s   ·   💰 %d   ·   💥 %d", math.max(0, course.duration - t), bags, crashes)
		if t >= course.duration then
			conn:Disconnect()
			ContextActionService:UnbindAction("ChaseSteer")
			Remotes.get("SubmitChase"):FireServer(heistId, inputs)
			local profile = ui:GetProfile()
			local forgive = if profile and profile.specialty == "Driver" then 1 else 0
			local result = Chase.simulate(course, inputs, ChaseConfig, forgive)
			ui:BigText(
				"GOT AWAY!",
				Color3.fromRGB(255, 215, 60),
				string.format("%d bags · %d crashes · loot ×%.2f", result.bags, result.crashes, result.mult),
				2
			)
			task.delay(0.6, function()
				hud:Destroy()
				scene:Destroy()
				camera.CameraType = Enum.CameraType.Custom
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hum then
					camera.CameraSubject = hum
				end
				active = false
			end)
		end
	end)
end

function ChaseController:Init(c)
	controllers = c
end

function ChaseController:Start()
	Remotes.get("StartChase").OnClientEvent:Connect(function(heistId: number, seed: number)
		run(heistId, seed)
	end)
end

return ChaseController
