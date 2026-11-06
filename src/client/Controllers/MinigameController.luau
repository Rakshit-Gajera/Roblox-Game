--!strict
--[[
	MinigameController — draws mini-games the server starts (StartMinigame) and reports
	the result (SubmitMinigame). The challenge is rebuilt from the server's seed with the
	same shared module the server uses to check it (Minigames/Lockpick).

	Lockpick ring: a pick spins around a dial. Tap (anywhere / Space / gamepad A / click)
	when it is inside the gold zone. Each hit sets a pin; the next pin has a new zone.
	Angles are measured clockwise from 12 o'clock, same as GuiObject.Rotation.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Remotes = require(Shared.Remotes)
local Lockpick = require(Shared.Minigames.Lockpick)
local Theme = require(script.Parent.Parent:WaitForChild("UI").Theme)

local MinigameController = {} :: any
local controllers: any

local player = Players.LocalPlayer
local gui: ScreenGui
local current: any = nil -- the running mini-game, or nil

local RING = 240 -- ring diameter in pixels
local TITLES = {
	Jailbreak = { "JAILBREAK!", "Tap when the pick is in the gold zone" },
	Lockpick = { "LOCKPICK", "Tap when the pick is in the gold zone" },
}

function MinigameController:IsOpen(): boolean
	return current ~= nil
end

local function polar(angleDeg: number, radius: number): UDim2
	local a = math.rad(angleDeg)
	return UDim2.new(0.5, math.sin(a) * radius, 0.5, -math.cos(a) * radius)
end

local function close()
	if current then
		current.conn:Disconnect()
		current.frame:Destroy()
		current = nil
	end
end

local function drawZone(ring: Frame, challenge: Lockpick.Challenge, pinIndex: number): { Frame }
	local dots = {}
	local pin = challenge.pins[pinIndex]
	if not pin then
		return dots
	end
	local steps = 9
	for i = 0, steps - 1 do
		local a = pin.target - challenge.tolerance + (2 * challenge.tolerance) * i / (steps - 1)
		table.insert(
			dots,
			Create("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = polar(a, RING / 2 - 4),
				Size = UDim2.fromOffset(18, 18),
				BackgroundColor3 = Theme.Colors.Gold,
				BorderSizePixel = 0,
				ZIndex = 52,
				Parent = ring,
			}, { Theme.corner(9) })
		)
	end
	return dots
end

local function startLockpick(id: number, kind: string, seed: number, options: any)
	close()
	local challenge = Lockpick.generate(kind, seed, options)
	local title = TITLES[kind] or TITLES.Lockpick

	local frame = Create("Frame", {
		Name = "Minigame",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(5, 5, 15),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ZIndex = 50,
		Active = true,
		Parent = gui,
	})
	local card = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 470),
		ZIndex = 50,
		Parent = frame,
	})
	Theme.autoScale(card)
	Theme.label({
		Size = UDim2.new(1, 0, 0, 48),
		Position = UDim2.fromOffset(0, 10),
		Text = title[1],
		TextColor3 = Theme.Colors.Alarm,
		ZIndex = 51,
		Parent = card,
	})
	Theme.label({
		Size = UDim2.new(1, -20, 0, 22),
		Position = UDim2.fromOffset(10, 58),
		Text = title[2],
		TextColor3 = Theme.Colors.TextDim,
		ZIndex = 51,
		Parent = card,
	})

	local ring = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 92),
		Size = UDim2.fromOffset(RING, RING),
		BackgroundColor3 = Color3.fromRGB(40, 36, 60),
		ZIndex = 51,
		Parent = card,
	}, {
		Theme.corner(RING),
		Create("UIStroke", { Thickness = 10, Color = Color3.fromRGB(90, 85, 120) }),
	})
	-- GuiObject.Rotation spins around the object's centre, so the needle lives in a
	-- full-size transparent holder that we rotate; the needle sits in its top half.
	local needle = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 53,
		Parent = ring,
	})
	Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(8, RING / 2 - 6),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 53,
		Parent = needle,
	}, { Theme.corner(4) })
	local pinLabel = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(90, 40),
		Text = "",
		ZIndex = 54,
		Parent = ring,
	})

	local timerBar = Create("Frame", {
		Position = UDim2.fromOffset(20, 346),
		Size = UDim2.new(1, -40, 0, 12),
		BackgroundColor3 = Color3.fromRGB(15, 14, 25),
		BorderSizePixel = 0,
		ZIndex = 51,
		Parent = card,
	}, { Theme.corner(6) })
	local timerFill = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Good,
		BorderSizePixel = 0,
		ZIndex = 52,
		Parent = timerBar,
	}, { Theme.corner(6) })
	local pickButton = Theme.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(260, 74),
		Text = "PICK!",
		BackgroundColor3 = Theme.Colors.Accent,
		ZIndex = 52,
		Parent = card,
	})

	local g = {
		id = id,
		challenge = challenge,
		frame = frame,
		ringStart = os.clock(),
		pinStart = os.clock(),
		pinIndex = 1,
		hits = {},
		dots = drawZone(ring, challenge, 1),
		finished = false,
		conn = nil :: any,
	}
	current = g
	pinLabel.Text = string.format("%d / %d", 1, #challenge.pins)

	local lastTap = 0
	local function tap()
		if current ~= g or g.finished then
			return
		end
		local now = os.clock()
		-- one physical tap can arrive through two input paths; also never tap faster than
		-- the server's minimum believable time between pins
		if now - lastTap < 0.12 or now - g.pinStart < challenge.minPinTime then
			return
		end
		lastTap = now
		if Lockpick.isHit(challenge, g.pinIndex, now - g.pinStart) then
			table.insert(g.hits, now - g.ringStart)
			controllers.FeedbackController:Play("LockpickHit")
			Theme.pop(ring, 0.12)
			for _, d in g.dots do
				d:Destroy()
			end
			g.pinIndex += 1
			g.pinStart = now
			if g.pinIndex > #challenge.pins then
				g.finished = true
				pinLabel.Text = "OPEN!"
				pinLabel.TextColor3 = Theme.Colors.Good
				Remotes.get("SubmitMinigame"):FireServer(g.id, g.hits)
				task.delay(0.6, function()
					if current == g then
						close()
					end
				end)
			else
				g.dots = drawZone(ring, challenge, g.pinIndex)
				pinLabel.Text = string.format("%d / %d", g.pinIndex, #challenge.pins)
			end
		else
			controllers.FeedbackController:Play("LockpickMiss")
			controllers.CameraController:Shake(0.25, 0.2)
			ring.BackgroundColor3 = Color3.fromRGB(120, 30, 40)
			task.delay(0.12, function()
				ring.BackgroundColor3 = Color3.fromRGB(40, 36, 60)
			end)
		end
	end
	pickButton.Activated:Connect(tap)
	frame.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			tap()
		end
	end)
	g.tap = tap

	g.conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local pin = challenge.pins[g.pinIndex]
		if pin then
			needle.Rotation = Lockpick.angleAt(pin, now - g.pinStart)
		end
		local left = 1 - (now - g.ringStart) / challenge.timeLimit
		timerFill.Size = UDim2.fromScale(math.clamp(left, 0, 1), 1)
		timerFill.BackgroundColor3 = if left < 0.3 then Theme.Colors.Alarm else Theme.Colors.Good
		if left <= 0 and not g.finished then
			g.finished = true
			pinLabel.Text = "TOO SLOW"
			pinLabel.TextColor3 = Theme.Colors.Alarm
			task.delay(0.8, function()
				if current == g then
					close()
				end
			end)
		end
	end)
end

function MinigameController:Init(c)
	controllers = c
end

function MinigameController:Start()
	gui = Create("ScreenGui", {
		Name = "LootLegendsMinigame",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
		Parent = player:WaitForChild("PlayerGui"),
	})

	Remotes.get("StartMinigame").OnClientEvent:Connect(function(id: number, kind: string, seed: number, options: any)
		startLockpick(id, kind, seed, options)
	end)

	UserInputService.InputBegan:Connect(function(io, processed)
		if processed or not current then
			return
		end
		if io.KeyCode == Enum.KeyCode.Space or io.KeyCode == Enum.KeyCode.ButtonA then
			current.tap()
		end
	end)

	-- the heist ended or we left jail some other way
	Remotes.get("ShowRecap").OnClientEvent:Connect(close)
end

return MinigameController
