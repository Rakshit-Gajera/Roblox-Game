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
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local NextUp = require(script.Parent.NextUp)

local C = Theme.Colors

local Recap = {}
Recap.__index = Recap

function Recap.new(
	gui: ScreenGui,
	onPlayAgain: (string?) -> (),
	playSound: (string) -> (),
	onShop: () -> (),
	getProfile: () -> any
)
	local self = setmetatable({}, Recap) :: any
	self.gui = gui
	self.onPlayAgain = onPlayAgain
	self.playSound = playSound
	self.onShop = onShop
	self.getProfile = getProfile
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
	-- progress: rank, XP bar (animated), mastery
	local progress = r.progress
	local nextHolder = right
	if progress then
		local box = Theme.panel({ Size = UDim2.new(1, 0, 0, 92), BackgroundColor3 = C.PanelLight, Parent = right })
		Theme.label({
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.new(1, -20, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.format("Rank %d · %s", progress.rank, progress.rankName),
			Parent = box,
		})
		local xpText = "+" .. progress.xpGained .. " XP"
		if progress.restBonus > 0 then
			xpText ..= string.format(" (rested +%d%%)", math.floor(progress.restBonus * 100 + 0.5))
		end
		Theme.label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 8),
			Size = UDim2.fromOffset(170, 20),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Color3.fromRGB(140, 200, 255),
			Text = xpText,
			Parent = box,
		})
		local barBack = Create("Frame", {
			Position = UDim2.fromOffset(10, 36),
			Size = UDim2.new(1, -20, 0, 14),
			BackgroundColor3 = Color3.fromRGB(15, 14, 25),
			BorderSizePixel = 0,
			Parent = box,
		}, { Theme.corner(7) })
		local fill = Create("Frame", {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = Color3.fromRGB(110, 180, 255),
			BorderSizePixel = 0,
			Parent = barBack,
		}, { Theme.corner(7) })
		local ratio = if progress.xpToNext > 0 then progress.xp / progress.xpToNext else 1
		TweenService:Create(fill, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.6), {
			Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1),
		}):Play()
		local m = progress.mastery
		local masteryText = if m.tierName then m.tierName .. " mastery" else "No mastery yet"
		if m.nextTierName and m.nextAt then
			masteryText ..= string.format(" · %d/%d ★ to %s", m.stars, m.nextAt, m.nextTierName)
		end
		if m.tierUp then
			masteryText = "NEW! " .. masteryText
		end
		Theme.label({
			Position = UDim2.fromOffset(10, 58),
			Size = UDim2.new(1, -20, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if m.tierUp then C.Gold else C.TextDim,
			Text = masteryText,
			Parent = box,
		})
		nextHolder = Create("Frame", {
			Position = UDim2.fromOffset(0, 100),
			Size = UDim2.new(1, 0, 1, -100),
			BackgroundTransparency = 1,
			Parent = right,
		})
	end
	NextUp.build(nextHolder, r.nextUp)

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

	local shopButton = Theme.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -284, 1, -16),
		Size = UDim2.fromOffset(120, 62),
		Text = "SHOP",
		BackgroundColor3 = C.Accent,
		Parent = card,
	})
	shopButton.Activated:Connect(function()
		self.playSound("UiClick")
		if r.streak then
			Remotes.get("RequestStreak"):FireServer("bank") -- you want to spend it: bank the pot
		end
		self.onShop()
	end)
	self.shopButton = shopButton

	-- back to the Hub (you're already standing there; this just closes the card)
	local hubButton = Theme.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -414, 1, -16),
		Size = UDim2.fromOffset(110, 62),
		Text = "HUB",
		BackgroundColor3 = C.PanelLight,
		Parent = card,
	})
	hubButton.Activated:Connect(function()
		self.playSound("UiClick")
		if r.streak then
			Remotes.get("RequestStreak"):FireServer("bank")
		end
		self:Hide()
	end)

	-- switch target: one button per other target; locked ones show the rank they need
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
	local profile = self.getProfile()
	local rank = if r.progress then r.progress.rank elseif profile then profile.rank else 1
	for _, t in Targets.List do
		if t.enabled and not t.eventOnly and not t.season and t.id ~= r.targetId then
			local locked = rank < t.requiredRank
			local b = Theme.button({
				Size = UDim2.fromOffset(170, 34),
				Text = if locked
					then string.format("🔒 %s (rank %d)", t.displayName, t.requiredRank)
					else "Try: " .. t.displayName,
				BackgroundColor3 = if locked then C.Off else C.PanelLight,
				AutoButtonColor = not locked,
				Parent = switchRow,
			})
			b.Activated:Connect(function()
				if locked then
					self.playSound("LockpickMiss")
					return
				end
				self.playSound("UiClick")
				self:Hide()
				self.onPlayAgain(t.id)
			end)
		end
	end

	-- Hot Streak (M9): bank the pot, or chain into another target for a bigger multiplier
	if r.streak or r.streakLost then
		local panel = Theme.panel({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 10),
			Size = UDim2.fromOffset(640, if r.streak then 120 else 56),
			ZIndex = 25,
			Parent = overlay,
		})
		Theme.autoScale(panel)
		if r.streakLost then
			Theme.label({
				Size = UDim2.new(1, -24, 0, 40),
				Position = UDim2.fromOffset(12, 8),
				TextColor3 = C.Alarm,
				Text = string.format(
					"🔥 Hot Streak broken! Lost %s — kept %s",
					Format.cash(r.streakLost.lost),
					Format.cash(r.streakLost.kept)
				),
				ZIndex = 26,
				Parent = panel,
			})
		else
			local s = r.streak
			local info = Theme.label({
				Size = UDim2.new(1, -24, 0, 36),
				Position = UDim2.fromOffset(12, 6),
				TextColor3 = Color3.fromRGB(255, 160, 60),
				Text = string.format(
					"🔥 HOT STREAK  ·  pot %s (%d heist%s) ×%.1f = %s",
					Format.cash(s.pot),
					s.count,
					if s.count == 1 then "" else "s",
					s.mult,
					Format.cash(s.bank)
				),
				ZIndex = 26,
				Parent = panel,
			})
			local bank = Theme.button({
				Position = UDim2.fromOffset(12, 50),
				Size = UDim2.new(0.5, -18, 0, 58),
				Text = "BANK " .. Format.cash(s.bank),
				BackgroundColor3 = C.Good,
				ZIndex = 26,
				Parent = panel,
			})
			local chain = Theme.button({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -12, 0, 50),
				Size = UDim2.new(0.5, -18, 0, 58),
				Text = if s.canContinue
					then string.format("KEEP GOING ×%.1f 🔥", s.nextMult)
					else "Pot is full — bank it!",
				BackgroundColor3 = if s.canContinue then Color3.fromRGB(255, 120, 40) else C.Off,
				AutoButtonColor = s.canContinue,
				ZIndex = 26,
				Parent = panel,
			})
			local decided = false
			bank.Activated:Connect(function()
				if decided then
					return
				end
				decided = true
				self.playSound("CashSecured")
				Remotes.get("RequestStreak"):FireServer("bank")
				info.Text = "Banked " .. Format.cash(s.bank) .. "!"
				bank.Visible = false
				chain.Visible = false
			end)
			chain.Activated:Connect(function()
				if decided or not s.canContinue then
					return
				end
				decided = true
				self.playSound("UiClick")
				Remotes.get("RequestStreak"):FireServer("continue")
				self:Hide()
			end)
			Theme.label({
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 1, 4),
				Size = UDim2.new(1, 0, 0, 20),
				TextColor3 = C.TextDim,
				Text = string.format(
					"Get busted on the next one and you keep only %d%% of the pot. Play Again banks it.",
					math.floor(s.failKeep * 100)
				),
				ZIndex = 26,
				Parent = panel,
			})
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

--- First-time experience: make the SHOP button impossible to miss.
function Recap.HighlightShop(self: any)
	local b = self.shopButton
	if not b then
		return
	end
	local token = self.token
	Theme.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -6),
		Size = UDim2.fromOffset(240, 26),
		Text = "Spend your cash! ↓",
		TextColor3 = C.Gold,
		Parent = b,
	})
	task.spawn(function()
		while self.token == token and b.Parent do
			Theme.pop(b, 0.18)
			task.wait(0.9)
		end
	end)
end

function Recap.IsOpen(self: any): boolean
	return self.overlay.Visible
end

return Recap
