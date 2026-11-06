--!strict
--[[
	MinigameController — draws mini-games the server starts (StartMinigame) and reports the
	answer (SubmitMinigame). Each challenge is rebuilt from the server's seed with the same
	shared module the server uses to check it (src/shared/Minigames).

	  Jailbreak / Lockpick  timing ring: tap when the pick is in the gold zone
	  Hack                  tap a wire on the left, then its match on the right
	  SafeCrack             hold ◀ ▶ (or A / D) to turn the dial; it glows on the right number; lock it in

	Every mini-game except Jailbreak has a "Give up" button (sends `false`).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Remotes = require(Shared.Remotes)
local Lockpick = require(Shared.Minigames.Lockpick)
local Hack = require(Shared.Minigames.Hack)
local SafeCrack = require(Shared.Minigames.SafeCrack)
local Theme = require(script.Parent.Parent:WaitForChild("UI").Theme)

local MinigameController = {} :: any
local controllers: any

local player = Players.LocalPlayer
local gui: ScreenGui
local current: any = nil -- the running mini-game, or nil

local TITLES: { [string]: { string } } = {
	Jailbreak = { "JAILBREAK!", "Tap when the pick is in the gold zone" },
	Lockpick = { "PICK THE LOCK", "Tap when the pick is in the gold zone" },
	Hack = { "HACK THE SYSTEM", "Tap a wire, then the one that matches it" },
	SafeCrack = { "CRACK THE SAFE", "Turn the dial until it clicks and glows, then lock it in" },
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
		for _, c in current.conns do
			c:Disconnect()
		end
		current.frame:Destroy()
		current = nil
	end
end

local function sfx(name: string)
	controllers.FeedbackController:Play(name)
end

local function shake(target: GuiObject)
	controllers.CameraController:Shake(0.25, 0.2)
	sfx("LockpickMiss")
	local was = target.BackgroundColor3
	target.BackgroundColor3 = Color3.fromRGB(120, 30, 40)
	task.delay(0.12, function()
		target.BackgroundColor3 = was
	end)
end

-- Shared card: dark overlay, title, subtitle, timer bar, optional Give up button.
-- Returns the game object `g` with g.card / g.body for the mini-game to fill.
local function openCard(id: number, kind: string, timeLimit: number, height: number): any
	close()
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
		Size = UDim2.fromOffset(460, height),
		ZIndex = 50,
		Parent = frame,
	})
	Theme.autoScale(card)
	Theme.label({
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 10),
		Text = title[1],
		TextColor3 = if kind == "Jailbreak" then Theme.Colors.Alarm else Theme.Colors.Gold,
		ZIndex = 51,
		Parent = card,
	})
	Theme.label({
		Size = UDim2.new(1, -20, 0, 20),
		Position = UDim2.fromOffset(10, 54),
		Text = title[2],
		TextColor3 = Theme.Colors.TextDim,
		ZIndex = 51,
		Parent = card,
	})
	local timerBar = Create("Frame", {
		Position = UDim2.fromOffset(20, 80),
		Size = UDim2.new(1, -40, 0, 10),
		BackgroundColor3 = Color3.fromRGB(15, 14, 25),
		BorderSizePixel = 0,
		ZIndex = 51,
		Parent = card,
	}, { Theme.corner(5) })
	local timerFill = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Good,
		BorderSizePixel = 0,
		ZIndex = 52,
		Parent = timerBar,
	}, { Theme.corner(5) })
	local body = Create("Frame", {
		Position = UDim2.fromOffset(0, 98),
		Size = UDim2.new(1, 0, 1, -98),
		BackgroundTransparency = 1,
		ZIndex = 51,
		Parent = card,
	})

	local g: any = {
		id = id,
		kind = kind,
		frame = frame,
		card = card,
		body = body,
		started = os.clock(),
		lastFrame = os.clock(),
		timeLimit = timeLimit,
		finished = false,
		conns = {},
	}

	if kind ~= "Jailbreak" then
		local giveUp = Theme.button({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 10),
			Size = UDim2.fromOffset(84, 34),
			Text = "Give up",
			BackgroundColor3 = Theme.Colors.PanelLight,
			ZIndex = 53,
			Parent = card,
		})
		giveUp.Activated:Connect(function()
			if current == g and not g.finished then
				g.finished = true
				Remotes.get("SubmitMinigame"):FireServer(g.id, false)
				close()
			end
		end)
	end

	table.insert(
		g.conns,
		RunService.RenderStepped:Connect(function()
			local now = os.clock()
			local dt = now - g.lastFrame
			g.lastFrame = now
			local left = 1 - (now - g.started) / g.timeLimit
			timerFill.Size = UDim2.fromScale(math.clamp(left, 0, 1), 1)
			timerFill.BackgroundColor3 = if left < 0.3 then Theme.Colors.Alarm else Theme.Colors.Good
			if g.onFrame then
				g.onFrame(dt)
			end
			if left <= 0 and not g.finished then
				g.finished = true
				if g.onTimeout then
					g.onTimeout()
				end
				task.delay(0.8, function()
					if current == g then
						close()
					end
				end)
			end
		end)
	)
	current = g
	return g
end

local function submit(g: any, answer: any)
	g.finished = true
	Remotes.get("SubmitMinigame"):FireServer(g.id, answer)
	task.delay(0.6, function()
		if current == g then
			close()
		end
	end)
end

-- ── Lockpick / Jailbreak: timing ring ───────────────────────────────────

local RING = 230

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
	local challenge = Lockpick.generate(kind, seed, options)
	local g = openCard(id, kind, challenge.timeLimit, 470)

	local ring = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(RING, RING),
		BackgroundColor3 = Color3.fromRGB(40, 36, 60),
		ZIndex = 51,
		Parent = g.body,
	}, {
		Theme.corner(RING),
		Create("UIStroke", { Thickness = 10, Color = Color3.fromRGB(90, 85, 120) }),
	})
	-- GuiObject.Rotation spins around the object's centre, so the needle lives in a
	-- full-size transparent holder that we rotate; the needle sits in its top half.
	local needle =
		Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 53, Parent = ring })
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
	local pickButton = Theme.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(250, 70),
		Text = "PICK!",
		BackgroundColor3 = Theme.Colors.Accent,
		ZIndex = 52,
		Parent = g.body,
	})

	g.pinStart = os.clock()
	g.pinIndex = 1
	g.hits = {}
	g.dots = drawZone(ring, challenge, 1)
	pinLabel.Text = string.format("%d / %d", 1, #challenge.pins)

	local lastTap = 0
	function g.tap()
		if current ~= g or g.finished then
			return
		end
		local now = os.clock()
		-- one physical tap can arrive through two input paths; also never faster than the server allows
		if now - lastTap < 0.12 or now - g.pinStart < challenge.minPinTime then
			return
		end
		lastTap = now
		if Lockpick.isHit(challenge, g.pinIndex, now - g.pinStart) then
			table.insert(g.hits, now - g.started)
			sfx("LockpickHit")
			Theme.pop(ring, 0.12)
			for _, d in g.dots do
				d:Destroy()
			end
			g.pinIndex += 1
			g.pinStart = now
			if g.pinIndex > #challenge.pins then
				pinLabel.Text = "OPEN!"
				pinLabel.TextColor3 = Theme.Colors.Good
				submit(g, g.hits)
			else
				g.dots = drawZone(ring, challenge, g.pinIndex)
				pinLabel.Text = string.format("%d / %d", g.pinIndex, #challenge.pins)
			end
		else
			shake(ring)
		end
	end
	pickButton.Activated:Connect(g.tap)
	g.frame.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			g.tap()
		end
	end)
	function g.onFrame(_dt: number)
		local pin = challenge.pins[g.pinIndex]
		if pin and not g.finished then
			needle.Rotation = Lockpick.angleAt(pin, os.clock() - g.pinStart)
		end
	end
	function g.onTimeout()
		pinLabel.Text = "TOO SLOW"
		pinLabel.TextColor3 = Theme.Colors.Alarm
	end
end

-- ── Hack: connect matching wires ────────────────────────────────────────

local function startHack(id: number, kind: string, seed: number, options: any)
	local challenge = Hack.generate(kind, seed, options)
	local n = challenge.pairs
	local g = openCard(id, kind, challenge.timeLimit, 150 + n * 64)
	local board = Create("Frame", {
		Position = UDim2.fromOffset(30, 6),
		Size = UDim2.new(1, -60, 1, -20),
		BackgroundTransparency = 1,
		ZIndex = 51,
		Parent = g.body,
	})
	local answer = {}
	local selected: number? = nil
	local lastPair = 0
	local lefts: { TextButton } = {}
	local rights: { TextButton } = {}
	local doneLeft, doneRight = {}, {}

	local function wireButton(slot: number, isLeft: boolean): TextButton
		local wire = if isLeft then slot else challenge.rightOrder[slot]
		return Theme.button({
			AnchorPoint = Vector2.new(if isLeft then 0 else 1, 0),
			Position = UDim2.new(if isLeft then 0 else 1, 0, 0, (slot - 1) * 64),
			Size = UDim2.fromOffset(110, 52),
			Text = Hack.SYMBOLS[wire],
			BackgroundColor3 = Hack.COLORS[wire],
			ZIndex = 52,
			Parent = board,
		})
	end

	-- a straight "wire" drawn between two buttons (in the board's own pixel space)
	local function drawLink(leftSlot: number, rightSlot: number, color: Color3)
		-- the card is 460 wide and the board is inset 30 on each side; UIScale scales it all evenly
		local boardWidth = 400
		local p1 = Vector2.new(110, (leftSlot - 1) * 64 + 26)
		local p2 = Vector2.new(boardWidth - 110, (rightSlot - 1) * 64 + 26)
		local mid = (p1 + p2) / 2
		local d = p2 - p1
		Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(mid.X, mid.Y),
			Size = UDim2.fromOffset(d.Magnitude, 6),
			Rotation = math.deg(math.atan2(d.Y, d.X)),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = 51,
			Parent = board,
		})
	end

	for i = 1, n do
		lefts[i] = wireButton(i, true)
		rights[i] = wireButton(i, false)
	end
	for i = 1, n do
		lefts[i].Activated:Connect(function()
			if g.finished or doneLeft[i] then
				return
			end
			selected = i
			for j, b in lefts do
				local stroke = b:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = if j == i then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
				end
			end
			sfx("UiClick")
		end)
		rights[i].Activated:Connect(function()
			local left = selected
			if g.finished or doneRight[i] or not left then
				return
			end
			local now = os.clock()
			if now - lastPair < challenge.minPairTime then
				return
			end
			if Hack.matches(challenge, left, i) then
				lastPair = now
				doneLeft[left], doneRight[i] = true, true
				table.insert(answer, { left, i, now - g.started })
				drawLink(left, i, Hack.COLORS[left])
				lefts[left].Text, rights[i].Text = "✓", "✓"
				selected = nil
				sfx("LockpickHit")
				if #answer == n then
					submit(g, answer)
				end
			else
				shake(rights[i])
			end
		end)
	end
end

-- ── SafeCrack: dial ─────────────────────────────────────────────────────

local DIAL = 210

local function startSafeCrack(id: number, kind: string, seed: number, options: any)
	local challenge = SafeCrack.generate(kind, seed, options)
	local g = openCard(id, kind, challenge.timeLimit, 520)

	local dialHolder = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(DIAL, DIAL),
		BackgroundTransparency = 1,
		ZIndex = 51,
		Parent = g.body,
	})
	local dial = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(60, 62, 75),
		ZIndex = 51,
		Parent = dialHolder,
	}, { Theme.corner(DIAL), Create("UIStroke", { Thickness = 8, Color = Color3.fromRGB(200, 170, 80) }) })
	for i = 0, 9 do
		Theme.label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = polar(i * 36, DIAL / 2 - 20),
			Size = UDim2.fromOffset(30, 22),
			Text = tostring(i * 10),
			Rotation = i * 36,
			ZIndex = 52,
			Parent = dial,
		})
	end
	-- fixed pointer at 12 o'clock
	Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(12, 18),
		BackgroundColor3 = Theme.Colors.Alarm,
		BorderSizePixel = 0,
		ZIndex = 54,
		Parent = dialHolder,
	})
	local center = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(92, 92),
		BackgroundColor3 = Color3.fromRGB(35, 35, 45),
		ZIndex = 53,
		Parent = dialHolder,
	}, { Theme.corner(46) })
	local valueLabel = Theme.label({
		Size = UDim2.fromScale(1, 0.6),
		Position = UDim2.fromScale(0, 0.12),
		Text = "0",
		ZIndex = 54,
		Parent = center,
	})
	local stepLabel = Theme.label({
		Size = UDim2.fromScale(1, 0.25),
		Position = UDim2.fromScale(0, 0.7),
		Text = string.format("1 / %d", #challenge.combination),
		TextColor3 = Theme.Colors.TextDim,
		ZIndex = 54,
		Parent = center,
	})

	g.value = 0
	g.turn = 0
	g.step = 1
	g.answer = {}
	g.lastStep = 0
	g.wasClick = false

	local function holdButton(text: string, pos: UDim2, dir: number)
		local b = Theme.button({
			AnchorPoint = Vector2.new(0.5, 1),
			Position = pos,
			Size = UDim2.fromOffset(90, 64),
			Text = text,
			BackgroundColor3 = Theme.Colors.PanelLight,
			ZIndex = 52,
			Parent = g.body,
		})
		b.MouseButton1Down:Connect(function()
			g.turn = dir
		end)
		b.MouseButton1Up:Connect(function()
			if g.turn == dir then
				g.turn = 0
			end
		end)
		b.MouseLeave:Connect(function()
			if g.turn == dir then
				g.turn = 0
			end
		end)
	end
	holdButton("◀", UDim2.new(0.5, -170, 1, -16), -1)
	holdButton("▶", UDim2.new(0.5, 170, 1, -16), 1)
	local lockButton = Theme.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(200, 64),
		Text = "LOCK IN",
		BackgroundColor3 = Theme.Colors.Accent,
		ZIndex = 52,
		Parent = g.body,
	})

	function g.tap()
		if current ~= g or g.finished then
			return
		end
		local t = os.clock() - g.started
		if t - g.lastStep < challenge.minStepTime then
			return
		end
		if SafeCrack.isClick(challenge, g.step, g.value) then
			table.insert(g.answer, { g.value, t })
			g.lastStep = t
			sfx("LockpickHit")
			Theme.pop(center, 0.3)
			g.step += 1
			if g.step > #challenge.combination then
				stepLabel.Text = "OPEN!"
				stepLabel.TextColor3 = Theme.Colors.Good
				submit(g, g.answer)
			else
				stepLabel.Text = string.format("%d / %d", g.step, #challenge.combination)
			end
		else
			shake(center)
		end
	end
	lockButton.Activated:Connect(g.tap)

	function g.onFrame(dt: number)
		if g.finished then
			return
		end
		g.value = (g.value + g.turn * SafeCrack.TURN_SPEED * math.min(dt, 0.1)) % SafeCrack.DIAL
		dial.Rotation = -g.value * 3.6
		valueLabel.Text = tostring(math.floor(g.value + 0.5) % SafeCrack.DIAL)
		local click = SafeCrack.isClick(challenge, g.step, g.value)
		if click and not g.wasClick then
			sfx("LockpickTick")
			Theme.pop(center, 0.15)
		end
		g.wasClick = click
		center.BackgroundColor3 = if click then Color3.fromRGB(200, 160, 40) else Color3.fromRGB(35, 35, 45)
	end
	function g.onTimeout()
		stepLabel.Text = "TOO SLOW"
		stepLabel.TextColor3 = Theme.Colors.Alarm
	end
end

-- ── wiring ──────────────────────────────────────────────────────────────

function MinigameController:Init(c)
	controllers = c
end

local TURN_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.A] = -1,
	[Enum.KeyCode.Left] = -1,
	[Enum.KeyCode.DPadLeft] = -1,
	[Enum.KeyCode.ButtonL1] = -1,
	[Enum.KeyCode.D] = 1,
	[Enum.KeyCode.Right] = 1,
	[Enum.KeyCode.DPadRight] = 1,
	[Enum.KeyCode.ButtonR1] = 1,
}

function MinigameController:Start()
	gui = Create("ScreenGui", {
		Name = "LootLegendsMinigame",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
		Parent = player:WaitForChild("PlayerGui"),
	})

	Remotes.get("StartMinigame").OnClientEvent:Connect(function(id: number, kind: string, seed: number, options: any)
		if kind == "Hack" then
			startHack(id, kind, seed, options)
		elseif kind == "SafeCrack" then
			startSafeCrack(id, kind, seed, options)
		else
			startLockpick(id, kind, seed, options)
		end
	end)

	UserInputService.InputBegan:Connect(function(io, processed)
		if processed or not current then
			return
		end
		local key = io.KeyCode
		if (key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return) and current.tap then
			current.tap()
		elseif TURN_KEYS[key] and current.turn ~= nil then
			current.turn = TURN_KEYS[key]
		end
	end)
	UserInputService.InputEnded:Connect(function(io)
		if current and current.turn ~= nil and TURN_KEYS[io.KeyCode] == current.turn then
			current.turn = 0
		end
	end)

	-- the heist ended (or we got caught mid-game): close whatever is open
	Remotes.get("ShowRecap").OnClientEvent:Connect(close)
	Remotes.get("HeistEvent").OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Caught" and data.player == player.UserId and current and current.kind ~= "Jailbreak" then
			close()
		end
	end)
end

return MinigameController
