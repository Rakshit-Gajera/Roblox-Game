--!strict
--[[
	Recap — the end-of-heist card. Designed to look good in a screenshot (prompt §10):
	big result, three stars popping in one by one, tags (Untouchable, Close Call, NEW BEST),
	time vs par, the loot you got out, a funny stat, the payout counting up, and Next Up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local Rarity = require(Shared.Config.Rarity)
local Targets = require(Shared.Config.Targets)
local Types = require(Shared.Types)
local Theme = require(script.Parent.Theme)
local NextUp = require(script.Parent.NextUp)

local C = Theme.Colors

local Recap = {}
Recap.__index = Recap

function Recap.new(gui: ScreenGui, onPlayAgain: (string?) -> (), playSound: (string) -> ())
	local self = setmetatable({}, Recap) :: any
	self.gui = gui
	self.onPlayAgain = onPlayAgain
	self.playSound = playSound
	self.token = 0
	self.overlay = Create("Frame", {
		Name = "Recap",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(10, 8, 20),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	})
	return self
end

function Recap.Hide(self: any)
	self.token += 1
	self.overlay.Visible = false
	self.overlay:ClearAllChildren()
end

local function tagChip(parent: Instance, text: string, color: Color3, order: number)
	local chip = Create("Frame", {
		LayoutOrder = order,
		Size = UDim2.fromOffset(150, 30),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = parent,
	}, { Theme.corner(10) })
	Theme.label({ Size = UDim2.fromScale(0.9, 0.8), Position = UDim2.fromScale(0.05, 0.1), Text = text, Parent = chip })
	Theme.pop(chip, 0.5)
end

function Recap.Show(self: any, r: Types.RecapPayload)
	self:Hide()
	self.token += 1
	local token = self.token
	local overlay = self.overlay
	overlay.Visible = true

	local card = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(860, 540),
		ZIndex = 21,
		Parent = overlay,
	})
	Theme.autoScale(card)

	-- headline
	local title = Theme.label({
		Size = UDim2.new(1, 0, 0, 60),
		Position = UDim2.fromOffset(0, 12),
		Text = if r.escaped then "ESCAPED!" else "BUSTED!",
		TextColor3 = if r.escaped then C.Gold else C.Alarm,
		Parent = card,
	})
	Theme.pop(title, 0.6)
	Theme.label({
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 70),
		TextColor3 = C.TextDim,
		Text = string.upper(r.targetName) .. (if r.failReason then "  ·  " .. r.failReason else ""),
		Parent = card,
	})

	-- left column: stars, tags, stats, loot
	local left = Create("Frame", {
		Position = UDim2.fromOffset(24, 104),
		Size = UDim2.new(0.58, -24, 1, -190),
		BackgroundTransparency = 1,
		Parent = card,
	})
	local starRow = Create("Frame", { Size = UDim2.new(1, 0, 0, 92), BackgroundTransparency = 1, Parent = left })
	local starDefs = {
		{ key = "ghost", name = "Ghost", hint = "No alarm" },
		{ key = "speedy", name = "Speedy", hint = "Under " .. TimeKeys.formatClock(r.parTime) },
		{ key = "greedy", name = "Greedy", hint = Format.cash(r.lootTarget) .. " loot" },
	}
	local starLabels = {}
	for i, def in starDefs do
		local holder = Create("Frame", {
			Position = UDim2.fromScale((i - 1) / 3, 0),
			Size = UDim2.fromScale(1 / 3, 1),
			BackgroundTransparency = 1,
			Parent = starRow,
		})
		starLabels[i] =
			Theme.label({ Size = UDim2.new(1, 0, 0, 54), Text = "★", TextColor3 = C.Off, Parent = holder })
		Theme.label({
			Size = UDim2.new(1, 0, 0, 20),
			Position = UDim2.fromOffset(0, 54),
			Text = def.name,
			Parent = holder,
		})
		Theme.label({
			Size = UDim2.new(1, 0, 0, 16),
			Position = UDim2.fromOffset(0, 74),
			Text = def.hint,
			TextColor3 = C.TextDim,
			Parent = holder,
		})
	end

	local tags = Create("Frame", {
		Position = UDim2.fromOffset(0, 100),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Parent = left,
	}, {
		Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local statText = string.format(
		"Time %s%s",
		TimeKeys.formatClock(r.elapsed),
		if r.personalBest then "   ·   Best " .. TimeKeys.formatClock(r.personalBest) else ""
	)
	Theme.label({
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 140),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = statText,
		Parent = left,
	})
	Create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 166),
		BackgroundTransparency = 1,
		Font = Theme.BodyFont,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Gold,
		Text = "“" .. r.funnyStat .. "”",
		Parent = left,
	})

	local lootList = Create("Frame", {
		Position = UDim2.fromOffset(0, 198),
		Size = UDim2.new(1, 0, 1, -198),
		BackgroundTransparency = 1,
		Parent = left,
	}, {
		Create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	if #r.items == 0 then
		Create("TextLabel", {
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			Font = Theme.BodyFont,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextDim,
			Text = "No loot made it to the van.",
			Parent = lootList,
		})
	end
	for i, it in r.items do
		if i > 6 then
			Create("TextLabel", {
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, 20),
				BackgroundTransparency = 1,
				Font = Theme.BodyFont,
				TextSize = 16,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.TextDim,
				Text = string.format("+ %d more", #r.items - 6),
				Parent = lootList,
			})
			break
		end
		local rar = Rarity[it.rarity]
		Create("TextLabel", {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			Font = Theme.BodyFont,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if rar then rar.color else C.Text,
			Text = string.format("%s   %s", it.name, Format.cash(it.value)),
			Parent = lootList,
		})
	end

	-- right column: Next Up
	local right = Create("Frame", {
		Position = UDim2.new(0.58, 8, 0, 104),
		Size = UDim2.new(0.42, -32, 1, -190),
		BackgroundTransparency = 1,
		Parent = card,
	})
	NextUp.build(right, r.nextUp)

	-- bottom: payout + play again
	local payoutLabel = Theme.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -16),
		Size = UDim2.new(0.5, -24, 0, 54),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Cash,
		Text = "+$0",
		Parent = card,
	})
	local factorText = {}
	for _, f in r.payoutFactors do
		table.insert(factorText, string.format("%s ×%.2f", f.label, f.mult))
	end
	Theme.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -70),
		Size = UDim2.new(0.5, -24, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextDim,
		Text = (if #factorText > 0 then table.concat(factorText, "  ·  ") .. "   ·   " else "")
			.. "Total "
			.. Format.cash(r.sessionCash),
		Parent = card,
	})
	local again = Theme.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -16),
		Size = UDim2.fromOffset(250, 62),
		Text = "PLAY AGAIN",
		BackgroundColor3 = C.Good,
		Parent = card,
	})
	again.Activated:Connect(function()
		self.playSound("UiClick")
		self:Hide()
		self.onPlayAgain(nil)
	end)
	self.playAgainButton = again

	-- switch target: one small button per other unlocked target (rank gating arrives in M3)
	local switchRow = Create("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -84),
		Size = UDim2.fromOffset(330, 34),
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 6),
		}),
	})
	for _, t in Targets.List do
		if t.enabled and t.id ~= r.targetId then
			local b = Theme.button({
				Size = UDim2.fromOffset(160, 34),
				Text = "Try: " .. t.displayName,
				BackgroundColor3 = C.PanelLight,
				Parent = switchRow,
			})
			b.Activated:Connect(function()
				self.playSound("UiClick")
				self:Hide()
				self.onPlayAgain(t.id)
			end)
		end
	end

	-- animate: stars one by one, tags, then cash counting up
	task.spawn(function()
		task.wait(0.5)
		local got = { r.stars.ghost, r.stars.speedy, r.stars.greedy }
		for i = 1, 3 do
			if self.token ~= token then
				return
			end
			if got[i] then
				starLabels[i].TextColor3 = C.Gold
				Theme.pop(starLabels[i], 0.9)
				self.playSound("StarPop")
			end
			task.wait(0.35)
		end
		local order = 0
		if r.isPersonalBest then
			order += 1
			tagChip(tags, "NEW BEST!", C.Accent, order)
		end
		for _, tag in r.tags do
			order += 1
			tagChip(tags, string.upper(tag), if tag == "Close Call" then C.Alarm else C.Good, order)
			task.wait(0.2)
		end
		-- count the cash up
		local counter = Instance.new("NumberValue")
		counter.Changed:Connect(function(v)
			payoutLabel.Text = "+" .. Format.cash(math.floor(v))
		end)
		self.playSound("CashCount")
		local tween = TweenService:Create(
			counter,
			TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Value = r.payout }
		)
		tween:Play()
		tween.Completed:Wait()
		payoutLabel.Text = "+" .. Format.cash(r.payout)
		Theme.pop(payoutLabel, 0.3)
		counter:Destroy()
	end)
end

function Recap.IsOpen(self: any): boolean
	return self.overlay.Visible
end

return Recap
