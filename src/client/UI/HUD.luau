--!strict
--[[
	HUD — what you see during a heist.

	  top centre : target name + timer (turns gold under par, red when over)
	  under it   : ALARM banner with the escape countdown
	  top left   : loot in the van vs. the Greedy target, and the three live star goals
	  bottom left: your bag (value + how heavy) and donuts
	  bottom     : one-line hint and key reminders
	  bottom right (touch only): big SPRINT / THROW / DONUT / DROP buttons
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local Types = require(Shared.Types)
local Theme = require(script.Parent.Theme)
local Gadgets = require(Shared.Config.Gadgets)

local C = Theme.Colors

local HUD = {}
HUD.__index = HUD

export type Actions = {
	setSprint: (boolean) -> (),
	isSprinting: () -> boolean,
	throwBag: () -> (),
	dropBag: () -> (),
	throwDonut: () -> (),
	useGadget: (number) -> (),
	leaveHeist: () -> (),
}

local function bar(parent: Instance, pos: UDim2, size: UDim2, color: Color3): Frame
	local back = Create("Frame", {
		Position = pos,
		Size = size,
		BackgroundColor3 = Color3.fromRGB(15, 14, 25),
		BorderSizePixel = 0,
		Parent = parent,
	}, { Theme.corner(6) })
	Create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = back,
	}, { Theme.corner(6) })
	return back
end

local function setBar(b: Frame, ratio: number, color: Color3?)
	local fill = b:FindFirstChild("Fill") :: Frame
	fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
	if color then
		fill.BackgroundColor3 = color
	end
end

function HUD.new(gui: ScreenGui, actions: Actions)
	local self = setmetatable({}, HUD) :: any
	self.gui = gui
	self.actions = actions

	local root =
		Create("Frame", { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	self.root = root

	-- full-screen tints (under everything)
	self.alarmTint = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Alarm,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = root,
	})
	self.hiddenTint = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(10, 15, 40),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = root,
	})

	-- timer
	local timer = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(280, 72),
		Parent = root,
	})
	Theme.autoScale(timer)
	self.targetLabel = Theme.label({
		Size = UDim2.fromScale(1, 0.34),
		Position = UDim2.fromScale(0, 0.06),
		TextColor3 = C.TextDim,
		Text = "",
		Parent = timer,
	})
	self.timerLabel = Theme.label({
		Size = UDim2.fromScale(1, 0.58),
		Position = UDim2.fromScale(0, 0.38),
		Text = "0:00",
		Parent = timer,
	})

	-- leave button (top left, under Roblox's menu buttons): tap twice to confirm
	local leave = Theme.button({
		Position = UDim2.fromOffset(12, 62),
		Size = UDim2.fromOffset(130, 36),
		Text = "🚪 Leave heist",
		BackgroundColor3 = C.PanelLight,
		Parent = root,
	})
	Theme.autoScale(leave)
	local armedUntil = 0
	leave.Activated:Connect(function()
		if os.clock() < armedUntil then
			armedUntil = 0
			leave.Text = "🚪 Leave heist"
			actions.leaveHeist()
		else
			armedUntil = os.clock() + 3
			leave.Text = "Sure? Tap again"
			task.delay(3, function()
				if os.clock() >= armedUntil then
					leave.Text = "🚪 Leave heist"
				end
			end)
		end
	end)

	-- alarm banner
	local alarm = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 88),
		Size = UDim2.fromOffset(400, 48),
		BackgroundColor3 = C.Alarm,
		BackgroundTransparency = 0,
		Visible = false,
		Parent = root,
	})
	Theme.autoScale(alarm)
	self.alarm = alarm
	self.alarmLabel = Theme.label({
		Size = UDim2.fromScale(0.94, 0.8),
		Position = UDim2.fromScale(0.03, 0.1),
		Text = "ALARM!",
		Parent = alarm,
	})

	-- van / goals (top left, below Roblox's top bar)
	-- left-middle, clear of the Roblox chat window and menu buttons
	local goals = Theme.panel({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.45, 0),
		Size = UDim2.fromOffset(250, 118),
		Parent = root,
	})
	Theme.autoScale(goals)
	Theme.label({
		Size = UDim2.new(1, -20, 0, 18),
		Position = UDim2.fromOffset(10, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextDim,
		Text = "IN THE VAN",
		Parent = goals,
	})
	self.securedLabel = Theme.label({
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.fromOffset(10, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Cash,
		Text = "$0",
		Parent = goals,
	})
	self.securedBar = bar(goals, UDim2.fromOffset(10, 58), UDim2.new(1, -20, 0, 10), C.Cash)
	-- status line under the goals: cameras offline, disguise timer
	self.statusLabel = Theme.label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.new(0, 0, 1, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(140, 230, 160),
		Text = "",
		Parent = goals,
	})
	self.stars = {}
	for i, name in { "Ghost", "Speedy", "Greedy" } do
		local chip = Create("Frame", {
			Position = UDim2.new((i - 1) / 3, 10 - (i - 1) * 6, 0, 76),
			Size = UDim2.new(1 / 3, -10, 0, 32),
			BackgroundColor3 = C.PanelLight,
			BorderSizePixel = 0,
			Parent = goals,
		}, { Theme.corner(10) })
		self.stars[name] = Theme.label({
			Size = UDim2.fromScale(0.9, 0.8),
			Position = UDim2.fromScale(0.05, 0.1),
			Text = "★ " .. name,
			Parent = chip,
		})
		self.stars[name .. "Chip"] = chip
	end

	-- bag (bottom left)
	local bag = Theme.panel({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.fromOffset(250, 84),
		Parent = root,
	})
	Theme.autoScale(bag)
	self.bagLabel = Theme.label({
		Size = UDim2.new(0.62, 0, 0, 30),
		Position = UDim2.fromOffset(10, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Bag,
		Text = "BAG  $0",
		Parent = bag,
	})
	self.donutLabel = Theme.label({
		Size = UDim2.new(0.34, 0, 0, 30),
		Position = UDim2.new(0.64, 0, 0, 8),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = bag,
	})
	self.bagBar = bar(bag, UDim2.fromOffset(10, 46), UDim2.new(1, -20, 0, 12), C.Bag)
	self.heavyLabel = Theme.label({
		Size = UDim2.new(1, -20, 0, 16),
		Position = UDim2.fromOffset(10, 62),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextDim,
		Text = "",
		Parent = bag,
	})

	-- hint + keys (bottom centre)
	local hintHolder = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -40),
		Size = UDim2.fromOffset(640, 36),
		BackgroundTransparency = 1,
		Parent = root,
	})
	Theme.autoScale(hintHolder)
	self.hintLabel = Theme.label({ Size = UDim2.fromScale(1, 1), Text = "", Parent = hintHolder })
	if not UserInputService.TouchEnabled or UserInputService.KeyboardEnabled then
		local keys = Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.fromOffset(720, 24),
			BackgroundTransparency = 1,
			Parent = root,
		})
		Theme.autoScale(keys)
		Theme.label({
			Size = UDim2.fromScale(1, 1),
			TextColor3 = C.TextDim,
			Text = "E Interact   ·   Shift Sprint (noisy!)   ·   Q Throw bag   ·   G Drop bag   ·   F Donut   ·   1-4 Gadgets",
			Parent = keys,
		})
	end

	-- gadget bar (bottom centre, above the hint): one button per loadout slot
	local gadgetBar = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -82),
		Size = UDim2.fromOffset(4 * 92, 64),
		BackgroundTransparency = 1,
		Parent = root,
	}, {
		Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
	})
	Theme.autoScale(gadgetBar)
	self.gadgetBar = gadgetBar
	self.gadgetButtons = {}
	self.gadgetKey = ""

	-- big touch buttons (bottom right, above the jump button)
	if UserInputService.TouchEnabled then
		local pad = Create("Frame", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -150, 1, -20),
			Size = UDim2.fromOffset(200, 200),
			BackgroundTransparency = 1,
			Parent = root,
		})
		Theme.autoScale(pad)
		local function round(text: string, pos: UDim2, color: Color3, onTap: () -> ()): TextButton
			local b = Theme.button({
				Text = text,
				Position = pos,
				Size = UDim2.fromOffset(92, 92),
				BackgroundColor3 = color,
				Parent = pad,
			});
			(b:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(1, 0)
			b.Activated:Connect(onTap)
			return b
		end
		self.sprintButton = round("RUN", UDim2.fromOffset(0, 0), C.PanelLight, function()
			actions.setSprint(not actions.isSprinting())
		end)
		round("THROW", UDim2.fromOffset(104, 0), C.Accent, actions.throwBag)
		round("🍩", UDim2.fromOffset(0, 104), Color3.fromRGB(255, 120, 180), actions.throwDonut)
		round("DROP", UDim2.fromOffset(104, 104), C.Bag, actions.dropBag)
	end

	root.Visible = false
	return self
end

function HUD.SetVisible(self: any, visible: boolean)
	self.root.Visible = visible
end

function HUD.SetHint(self: any, text: string)
	if self.hintLabel.Text ~= text then
		self.hintLabel.Text = text
		if text ~= "" then
			Theme.pop(self.hintLabel, 0.15)
		end
	end
end

function HUD.PopSecured(self: any)
	Theme.pop(self.securedLabel, 0.4)
end

function HUD.Update(self: any, s: Types.HeistStatePayload, elapsed: number)
	self.targetLabel.Text = string.upper(s.targetName)
		.. (if s.modifierName then "  ·  " .. string.upper(s.modifierName) else "")
	local status = {}
	if s.camerasOff then
		table.insert(status, "📷 Cameras off " .. TimeKeys.formatClock(s.camerasOff))
	end
	if s.disguise then
		table.insert(status, "🧹 Disguised " .. TimeKeys.formatClock(s.disguise))
	end
	self.statusLabel.Text = table.concat(status, "   ")
	self.timerLabel.Text = TimeKeys.formatClock(elapsed) .. "  /  " .. TimeKeys.formatClock(s.parTime)
	self.timerLabel.TextColor3 = if elapsed <= s.parTime then C.Text else C.Alarm

	local alarmOn = s.phase == "Alarm"
	self.alarm.Visible = alarmOn
	if alarmOn and s.escapeRemaining then
		self.alarmLabel.Text = "ALARM!  Get to the van: " .. TimeKeys.formatClock(s.escapeRemaining)
		-- pulse a red tint, faster when time is short
		local speed = if s.escapeRemaining < 15 then 8 else 4
		self.alarmTint.BackgroundTransparency = 0.9 + 0.06 * math.sin(os.clock() * speed)
	else
		self.alarmTint.BackgroundTransparency = 1
	end
	self.hiddenTint.BackgroundTransparency = if s.hidden then 0.55 else 1

	self.securedLabel.Text = Format.cash(s.securedValue) .. "  /  " .. Format.cash(s.lootTarget)
	setBar(
		self.securedBar,
		if s.lootTarget > 0 then s.securedValue / s.lootTarget else 0,
		if s.securedValue >= s.lootTarget then C.Gold else C.Cash
	)

	-- live star goals: lit = still on track / achieved
	local goals: { [string]: boolean } = {
		Ghost = not alarmOn,
		Speedy = elapsed <= s.parTime,
		Greedy = s.securedValue >= s.lootTarget,
	}
	for name, ok in goals do
		local chip = self.stars[name .. "Chip"] :: Frame
		chip.BackgroundColor3 = if ok then (if name == "Greedy" then C.Gold else C.Good) else C.Off
		self.stars[name].TextColor3 = if ok then C.Text else C.TextDim
	end

	self.bagLabel.Text = "BAG  " .. Format.cash(s.bagValue)
	local fill = if s.bagCapacity > 0 then s.bagWeight / s.bagCapacity else 0
	setBar(self.bagBar, fill, if fill >= 0.99 then C.Alarm elseif fill >= 0.6 then C.Accent else C.Bag)
	self.heavyLabel.Text = if fill >= 0.99
		then "FULL — stash it or throw it!"
		elseif fill >= 0.6 then "Heavy! Slower and noisier"
		else ""
	self.donutLabel.Text = if s.donuts > 0 then "🍩 x" .. s.donuts else ""

	-- gadget bar: rebuild only when the loadout changes, then update the counts
	local gadgets: { { id: string, charges: number } } = s.gadgets or {}
	local ids = {}
	for _, g in gadgets do
		table.insert(ids, g.id)
	end
	local key = table.concat(ids, ",")
	if key ~= self.gadgetKey then
		self.gadgetKey = key
		for _, b in self.gadgetButtons do
			b:Destroy()
		end
		self.gadgetButtons = {}
		for i, g in gadgets do
			local def = Gadgets.ById[g.id]
			local b = Theme.button({
				LayoutOrder = i,
				Size = UDim2.fromOffset(82, 60),
				Text = "",
				BackgroundColor3 = C.Panel,
				Parent = self.gadgetBar,
			})
			Theme.label({ Size = UDim2.fromScale(1, 0.62), Text = if def then def.icon else "?", Parent = b })
			Theme.label({
				Name = "Count",
				Position = UDim2.fromScale(0, 0.6),
				Size = UDim2.fromScale(1, 0.4),
				Text = "",
				Parent = b,
			})
			Theme.label({
				Position = UDim2.fromOffset(-2, -4),
				Size = UDim2.fromOffset(18, 18),
				Text = tostring(i),
				TextColor3 = C.TextDim,
				Parent = b,
			})
			b.Activated:Connect(function()
				self.actions.useGadget(i)
			end)
			self.gadgetButtons[i] = b
		end
	end
	for i, g in gadgets do
		local b = self.gadgetButtons[i]
		if b then
			local count = b:FindFirstChild("Count") :: TextLabel
			count.Text = "x" .. g.charges
			b.BackgroundColor3 = if g.charges > 0 then C.Panel else C.Off
		end
	end

	if self.sprintButton then
		self.sprintButton.BackgroundColor3 = if self.actions.isSprinting() then C.Accent else C.PanelLight
	end
end

return HUD
