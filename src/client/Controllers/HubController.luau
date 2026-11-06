--!strict
--[[
	HubController — the client half of the Hub's fun bits (server: HubFunService, HubLifeService).

	  * Jump pads (tag "JumpPad"): launch your own character (the client owns its physics).
	  * Dance floor (tag "DanceTile"): tiles flash colours — purely local.
	  * Pigeons around the fountain: hop about and flap away when you run at them. Local only.
	  * News ticker: scrolls ReplicatedStorage.HubNews along the sign.
	  * Rooftop Run timer at the top of the screen while you're on the course.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Remotes = require(Shared.Remotes)

local HubController = {} :: any
local controllers: any

local player = Players.LocalPlayer
local HUB_Y = 200
local FOUNTAIN = Vector3.new(0, HUB_Y, 6)

local function myRoot(): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function inHub(): boolean
	local root = myRoot()
	return root ~= nil and root.Position.Y > HUB_Y - 20 and math.abs(root.Position.X) < 80
end

-- ── jump pads ───────────────────────────────────────────────────────────

local lastBoing = 0
local function hookPad(pad: Instance)
	if not pad:IsA("BasePart") then
		return
	end
	pad.Touched:Connect(function(hit)
		local char = player.Character
		if not char or not hit:IsDescendantOf(char) then
			return
		end
		local now = os.clock()
		if now - lastBoing < 0.6 then
			return
		end
		lastBoing = now
		local root = myRoot()
		if root then
			local power = (pad:GetAttribute("Power") :: number?) or 100
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X * 1.2, power, v.Z * 1.2)
			controllers.FeedbackController:Play("UiClick")
		end
	end)
end

-- ── dance floor ─────────────────────────────────────────────────────────

local DANCE_COLORS = {
	Color3.fromRGB(255, 80, 160),
	Color3.fromRGB(80, 200, 255),
	Color3.fromRGB(255, 220, 60),
	Color3.fromRGB(120, 255, 140),
	Color3.fromRGB(180, 110, 255),
	Color3.fromRGB(60, 50, 90),
}

local function danceLoop()
	while true do
		task.wait(0.45)
		if inHub() then
			for _, tile in CollectionService:GetTagged("DanceTile") do
				if tile:IsA("BasePart") then
					tile.Color = DANCE_COLORS[math.random(1, #DANCE_COLORS)]
				end
			end
		end
	end
end

-- ── pigeons ─────────────────────────────────────────────────────────────

type Pigeon = { body: BasePart, home: Vector3, away: boolean, backAt: number, nextHop: number }
local pigeons: { Pigeon } = {}

local function makePigeon(home: Vector3, folder: Instance): Pigeon
	local body = Create("Part", {
		Name = "Pigeon",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.9, 0.9, 0.9),
		Color = Color3.fromRGB(140, 140, 155),
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CFrame = CFrame.new(home),
		Parent = folder,
	})
	local head = Create("Part", {
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.5, 0.5, 0.5),
		Color = Color3.fromRGB(90, 110, 120),
		Anchored = false,
		CanCollide = false,
		Massless = true,
		CFrame = body.CFrame * CFrame.new(0, 0.4, -0.4),
		Parent = body,
	})
	Create("WeldConstraint", { Part0 = body, Part1 = head, Parent = body })
	return { body = body, home = home, away = false, backAt = 0, nextHop = os.clock() + math.random() * 3 }
end

local function spawnPigeons()
	local folder = Create("Folder", { Name = "Pigeons", Parent = workspace })
	for i = 1, 9 do
		local angle = (i / 9) * math.pi * 2 + math.random() * 0.4
		local r = 9 + math.random() * 4
		table.insert(
			pigeons,
			makePigeon(FOUNTAIN + Vector3.new(math.cos(angle) * r, 0.45, math.sin(angle) * r), folder)
		)
	end
end

local function pigeonStep()
	local root = myRoot()
	local now = os.clock()
	for _, p in pigeons do
		if p.away then
			if now >= p.backAt then
				p.away = false
				TweenService:Create(p.body, TweenInfo.new(2.5, Enum.EasingStyle.Sine), { CFrame = CFrame.new(p.home) })
					:Play()
				p.nextHop = now + 3
			end
		elseif root and (root.Position - p.home).Magnitude < 8 and root.AssemblyLinearVelocity.Magnitude > 8 then
			-- scare! fly up and away from the player
			p.away = true
			p.backAt = now + 6 + math.random() * 4
			local dir = (p.home - root.Position) * Vector3.new(1, 0, 1)
			dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(1, 0, 0)
			local target = p.home + dir * 20 + Vector3.new(0, 22 + math.random() * 8, 0)
			TweenService:Create(p.body, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.lookAt(target, target + dir),
			}):Play()
		elseif now >= p.nextHop then
			-- peck / hop a little around home
			p.nextHop = now + 1.5 + math.random() * 3
			local offset = Vector3.new(math.random() * 1.6 - 0.8, 0, math.random() * 1.6 - 0.8)
			local hop = p.home + offset
			p.body.CFrame = CFrame.lookAt(p.body.Position, hop + Vector3.new(0, 0.001, 0) + offset)
			TweenService:Create(p.body, TweenInfo.new(0.25), { CFrame = CFrame.new(hop) }):Play()
		end
	end
end

-- ── news ticker ─────────────────────────────────────────────────────────

local function tickerLoop()
	local news = ReplicatedStorage:WaitForChild("HubNews", 30) :: StringValue?
	if not news then
		return
	end
	local offset = 0
	local lastText = ""
	RunService.RenderStepped:Connect(function(dt: number)
		local part = CollectionService:GetTagged("NewsTicker")[1]
		local label = part and part:FindFirstChild("Ticker", true) :: TextLabel?
		local clip = label and label.Parent :: Frame?
		if not label or not clip then
			return
		end
		if news.Value ~= lastText then
			lastText = news.Value
			label.Text = news.Value
		end
		local width = math.max(label.TextBounds.X, 1)
		label.Size = UDim2.new(0, width + 40, 1, 0)
		offset += dt * 150
		local span = clip.AbsoluteSize.X + width
		if offset > span then
			offset = 0
		end
		label.Position = UDim2.new(1, -offset, 0, 0)
	end)
end

-- ── Rooftop Run timer ───────────────────────────────────────────────────

local timerLabel: TextLabel
local runStart: number? = nil

local function buildTimer()
	local gui = Create("ScreenGui", {
		Name = "HubTimer",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		Parent = player:WaitForChild("PlayerGui"),
	})
	timerLabel = Create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(260, 50),
		BackgroundColor3 = Color3.fromRGB(20, 20, 35),
		BackgroundTransparency = 0.3,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 220, 90),
		Text = "",
		Visible = false,
		Parent = gui,
	}, { Create("UICorner", { CornerRadius = UDim.new(0, 12) }) })
	RunService.Heartbeat:Connect(function()
		if runStart then
			timerLabel.Text = string.format("⏱ %.1f s", os.clock() - runStart)
		end
	end)
end

local function onHubEvent(kind: string, data: any)
	local ui = controllers.UIController
	if kind == "ParkourStart" then
		runStart = os.clock()
		timerLabel.Visible = true
		ui:Toast("ROOFTOP RUN! Climb to the gold platform!", Color3.fromRGB(140, 255, 160))
	elseif kind == "ParkourDone" then
		runStart = nil
		timerLabel.Visible = false
		local sub = string.format("Best: %.1f s", data.best)
		if #data.notes > 0 then
			sub ..= "  ·  " .. table.concat(data.notes, "  ·  ")
		end
		ui:BigText(
			string.format("%s%.1f s!", if data.newBest then "NEW BEST! " else "", data.seconds),
			Color3.fromRGB(255, 215, 60),
			sub,
			2.6
		)
		controllers.FeedbackController:Play("CashSecured")
	elseif kind == "ParkourCancel" then
		runStart = nil
		timerLabel.Visible = false
	end
end

function HubController:Init(c)
	controllers = c
end

function HubController:Start()
	buildTimer()
	Remotes.get("HubEvent").OnClientEvent:Connect(onHubEvent)
	for _, pad in CollectionService:GetTagged("JumpPad") do
		hookPad(pad)
	end
	CollectionService:GetInstanceAddedSignal("JumpPad"):Connect(hookPad)
	task.spawn(danceLoop)
	task.spawn(tickerLoop)
	spawnPigeons()
	task.spawn(function()
		while true do
			task.wait(0.15)
			pigeonStep()
		end
	end)
end

return HubController
