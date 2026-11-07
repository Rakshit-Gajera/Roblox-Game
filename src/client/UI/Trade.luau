--!strict
--[[
	Trade — the trade window and the "X wants to trade" popup (server: TradeService).
	Left: what YOU give (tap your items below to add, the − to remove). Right: what THEY give.
	READY → countdown → CONFIRM. A red warning shows if you'd give far more than you get.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Rarity = require(Shared.Config.Rarity)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors

local Trade = {}
Trade.__index = Trade

local function send(...: any)
	Remotes.get("RequestTrade"):FireServer(...)
end

function Trade.new(gui: ScreenGui, playSound: (string) -> ())
	local self = setmetatable({}, Trade) :: any
	self.gui = gui
	self.playSound = playSound
	self.frame = nil
	return self
end

local function rarityColor(r: string?): Color3
	local def = r and (Rarity :: any)[r]
	return if def then def.color else C.Text
end

local function column(
	parent: Instance,
	x: number,
	title: string,
	items: { any },
	value: number,
	removable: boolean,
	kindSend: boolean
)
	local col = Create("Frame", {
		Position = UDim2.new(x, 8, 0, 56),
		Size = UDim2.new(0.5, -16, 0, 190),
		BackgroundColor3 = C.PanelLight,
		ZIndex = 72,
		Parent = parent,
	}, { Theme.corner(10) })
	Theme.label({
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.format("%s  (worth ~%s)", title, Format.cash(value)),
		ZIndex = 73,
		Parent = col,
	})
	local list = Create("ScrollingFrame", {
		Position = UDim2.fromOffset(6, 32),
		Size = UDim2.new(1, -12, 1, -38),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 73,
		Parent = col,
	}, { Create("UIListLayout", { Padding = UDim.new(0, 4) }) })
	if #items == 0 then
		Theme.label({
			Size = UDim2.new(1, 0, 0, 22),
			Text = "(nothing yet)",
			TextColor3 = C.TextDim,
			ZIndex = 74,
			Parent = list,
		})
	end
	for _, it in items do
		local r =
			Create("Frame", { Size = UDim2.new(1, -4, 0, 28), BackgroundTransparency = 1, ZIndex = 74, Parent = list })
		Theme.label({
			Size = UDim2.new(1, -40, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = rarityColor(it.rarity),
			Text = (if it.count > 1 then it.count .. "× " else "") .. it.name,
			ZIndex = 74,
			Parent = r,
		})
		if removable and kindSend then
			local minus = Theme.button({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.fromOffset(34, 28),
				Text = "−",
				BackgroundColor3 = C.Alarm,
				ZIndex = 75,
				Parent = r,
			})
			minus.Activated:Connect(function()
				if it.kind == "trophy" then
					send("trophy", it.id, it.count - 1)
				else
					send("pet", it.id, false)
				end
			end)
		end
	end
end

function Trade.Show(self: any, s: any?)
	if self.frame then
		self.frame:Destroy()
		self.frame = nil
	end
	if not s then
		return
	end
	local frame = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(720, 520),
		ZIndex = 70,
		Parent = self.gui,
	})
	Theme.autoScale(frame)
	self.frame = frame
	Theme.label({
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -32, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Gold,
		Text = "🤝 TRADE WITH " .. string.upper(s.other),
		ZIndex = 71,
		Parent = frame,
	})
	column(frame, 0, "YOU GIVE", s.you, s.youValue, true, s.stage == "offer" or s.stage == "countdown")
	column(frame, 0.5, s.other .. " GIVES", s.them, s.themValue, false, false)

	-- your stuff to add
	local pick = Create("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 254),
		Size = UDim2.new(1, -32, 0, 150),
		BackgroundColor3 = C.Panel,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 71,
		Parent = frame,
	}, {
		Theme.corner(10),
		Create("UIGridLayout", { CellSize = UDim2.fromOffset(165, 34), CellPadding = UDim2.fromOffset(6, 6) }),
		Create("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6) }),
	})
	if #s.mine == 0 then
		Theme.label({
			Text = "You have nothing tradeable yet (Rare+ trophies, pets).",
			TextColor3 = C.TextDim,
			ZIndex = 72,
			Parent = pick,
		})
	end
	for _, it in s.mine do
		local left = it.have - it.offered
		local b = Theme.button({
			Text = string.format("+ %s%s", it.name, if it.kind == "trophy" then " (" .. left .. ")" else ""),
			TextScaled = true,
			BackgroundColor3 = if left > 0 then C.PanelLight else C.Off,
			ZIndex = 72,
			Parent = pick,
		})
		b.TextColor3 = rarityColor(it.rarity)
		b.Activated:Connect(function()
			if left <= 0 then
				return
			end
			self.playSound("UiClick")
			if it.kind == "trophy" then
				send("trophy", it.id, it.offered + 1)
			else
				send("pet", it.id, true)
			end
		end)
	end

	-- status + buttons
	local status
	if s.stage == "countdown" then
		status = string.format("Both ready… checking in %d", s.countdown)
	elseif s.stage == "confirm" then
		status = if s.youConfirmed
			then "Waiting for " .. s.other .. " to confirm…"
			else "Look carefully, then CONFIRM."
	else
		status = string.format(
			"%s  ·  %s",
			if s.youReady then "You're ready" else "Add items, then press READY",
			if s.themReady then s.other .. " is ready" else s.other .. " isn't ready"
		)
	end
	Theme.label({
		Position = UDim2.fromOffset(16, 410),
		Size = UDim2.new(1, -32, 0, 24),
		TextColor3 = C.TextDim,
		Text = status,
		ZIndex = 71,
		Parent = frame,
	})
	if s.warning then
		Theme.label({
			Position = UDim2.fromOffset(16, 434),
			Size = UDim2.new(1, -32, 0, 24),
			TextColor3 = C.Alarm,
			Text = "⚠ You're giving MUCH more than you get. Are you sure?",
			ZIndex = 71,
			Parent = frame,
		})
	end
	local main = Theme.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -12),
		Size = UDim2.fromOffset(220, 48),
		Text = if s.stage == "confirm"
			then (if s.youConfirmed then "CONFIRMED" else "CONFIRM")
			elseif s.youReady then "NOT READY"
			else "READY",
		BackgroundColor3 = if s.stage == "confirm" then C.Gold elseif s.youReady then C.Off else C.Good,
		ZIndex = 72,
		Parent = frame,
	})
	main.Activated:Connect(function()
		self.playSound("UiClick")
		if s.stage == "confirm" then
			send("confirm")
		else
			send("ready", not s.youReady)
		end
	end)
	local cancel = Theme.button({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -12),
		Size = UDim2.fromOffset(160, 48),
		Text = "CANCEL",
		BackgroundColor3 = C.Alarm,
		ZIndex = 72,
		Parent = frame,
	})
	cancel.Activated:Connect(function()
		self.playSound("UiClick")
		send("cancel")
	end)
end

--- "X wants to trade" popup.
function Trade.Ask(self: any, data: any)
	local pop = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 90),
		Size = UDim2.fromOffset(440, 130),
		ZIndex = 75,
		Parent = self.gui,
	})
	Theme.autoScale(pop)
	Theme.label({
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -24, 0, 40),
		Text = "🤝 " .. data.fromName .. " wants to trade!",
		ZIndex = 76,
		Parent = pop,
	})
	local function answer(yes: boolean)
		self.playSound("UiClick")
		send("answer", data.fromUserId, yes)
		pop:Destroy()
	end
	local yes = Theme.button({
		Position = UDim2.fromOffset(12, 64),
		Size = UDim2.new(0.5, -18, 0, 50),
		Text = "Let's trade",
		BackgroundColor3 = C.Good,
		ZIndex = 76,
		Parent = pop,
	})
	yes.Activated:Connect(function()
		answer(true)
	end)
	local no = Theme.button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 64),
		Size = UDim2.new(0.5, -18, 0, 50),
		Text = "No thanks",
		BackgroundColor3 = C.Off,
		ZIndex = 76,
		Parent = pop,
	})
	no.Activated:Connect(function()
		answer(false)
	end)
	task.delay(25, function()
		if pop.Parent then
			pop:Destroy()
		end
	end)
end

return Trade
