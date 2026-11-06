--!strict
--[[
	Shop — upgrades, gadgets and your loadout (prompt §7). Opened from the recap (SHOP) or with B.
	Everything shown comes from your saved profile (ProfileSync); every button only *asks* the
	server (RequestBuyUpgrade / RequestBuyGadget / RequestSetLoadout), which checks rank and cash.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Upgrades = require(Shared.Config.Upgrades)
local Gadgets = require(Shared.Config.Gadgets)
local Ranks = require(Shared.Config.Ranks)
local Specialties = require(Shared.Config.Specialties)
local Progression = require(Shared.Logic.Progression)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors

local Shop = {}
Shop.__index = Shop

function Shop.new(gui: ScreenGui, playSound: (string) -> ())
	local self = setmetatable({}, Shop) :: any
	self.playSound = playSound
	self.tab = "Upgrades"
	self.profile = nil
	self.overlay = Create("Frame", {
		Name = "Shop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(10, 8, 20),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 40,
		Active = true,
		Parent = gui,
	})
	return self
end

function Shop.IsOpen(self: any): boolean
	return self.overlay.Visible
end

function Shop.Close(self: any)
	self.overlay.Visible = false
	self.overlay:ClearAllChildren()
end

function Shop.Open(self: any)
	self.overlay.Visible = true
	self:Render()
end

function Shop.SetProfile(self: any, profile: any)
	self.profile = profile
	if self:IsOpen() then
		self:Render()
	end
end

local function row(parent: Instance, order: number, height: number): Frame
	return Create("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, height),
		BackgroundColor3 = C.PanelLight,
		BorderSizePixel = 0,
		ZIndex = 42,
		Parent = parent,
	}, { Theme.corner(12) })
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local t = Create("TextLabel", {
		BackgroundTransparency = 1,
		Font = Theme.BodyFont,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		ZIndex = 43,
		Parent = parent,
	})
	for k, v in props do
		(t :: any)[k] = v
	end
	return t
end

function Shop.Render(self: any)
	local overlay = self.overlay
	overlay:ClearAllChildren()
	local p = self.profile
	local card = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(720, 520),
		ZIndex = 41,
		Parent = overlay,
	})
	Theme.autoScale(card)
	Theme.label({
		Size = UDim2.new(0.5, 0, 0, 44),
		Position = UDim2.fromOffset(20, 10),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "SHOP",
		TextColor3 = C.Gold,
		ZIndex = 42,
		Parent = card,
	})
	Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -70, 0, 16),
		Size = UDim2.fromOffset(300, 34),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = if p then string.format("%s   ·   Rank %d", Format.cash(p.cash), p.rank) else "Loading...",
		TextColor3 = C.Cash,
		ZIndex = 42,
		Parent = card,
	})
	local close = Theme.button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(46, 42),
		Text = "✕",
		BackgroundColor3 = C.Alarm,
		ZIndex = 43,
		Parent = card,
	})
	close.Activated:Connect(function()
		self.playSound("UiClick")
		self:Close()
	end)

	-- tabs
	local tabs = { "Upgrades", "Gadgets", "Loadout", "Specialty" }
	for i, name in tabs do
		local b = Theme.button({
			Position = UDim2.fromOffset(20 + (i - 1) * 140, 62),
			Size = UDim2.fromOffset(130, 40),
			Text = name,
			BackgroundColor3 = if self.tab == name then C.Accent else C.PanelLight,
			ZIndex = 42,
			Parent = card,
		})
		b.Activated:Connect(function()
			self.playSound("UiClick")
			self.tab = name
			self:Render()
		end)
	end

	local list = Create("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 112),
		Size = UDim2.new(1, -32, 1, -128),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 42,
		Parent = card,
	}, { Create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })

	if not p then
		text(list, { Size = UDim2.new(1, 0, 0, 30), Text = "Loading your save..." })
		return
	end

	if self.tab == "Upgrades" then
		for i, u in Upgrades.List do
			local level = p.upgrades[u.id] or 0
			local cost = Progression.upgradeCost(u.id, level)
			local r = row(list, i, 78)
			text(r, {
				Position = UDim2.fromOffset(14, 8),
				Size = UDim2.new(1, -220, 0, 26),
				Font = Theme.Font,
				TextSize = 22,
				Text = string.format("%s  %s", u.name, string.rep("●", level) .. string.rep("○", #u.costs - level)),
			})
			text(r, {
				Position = UDim2.fromOffset(14, 38),
				Size = UDim2.new(1, -220, 0, 32),
				TextSize = 16,
				TextColor3 = C.TextDim,
				Text = u.description,
			})
			local locked = p.rank < u.unlockRank
			local label = if locked then "Rank " .. u.unlockRank elseif not cost then "MAXED" else Format.cash(cost)
			local canBuy = not locked and cost ~= nil and p.cash >= (cost :: number)
			local b = Theme.button({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(180, 52),
				Text = label,
				BackgroundColor3 = if canBuy then C.Good else C.Off,
				AutoButtonColor = canBuy,
				ZIndex = 43,
				Parent = r,
			})
			b.Activated:Connect(function()
				if canBuy then
					self.playSound("CashSecured")
					Remotes.get("RequestBuyUpgrade"):FireServer(u.id)
				else
					self.playSound("LockpickMiss")
				end
			end)
		end
	elseif self.tab == "Gadgets" then
		local order = 0
		for _, g in Gadgets.List do
			order += 1
			local r = row(list, order, 78)
			text(r, {
				Position = UDim2.fromOffset(14, 8),
				Size = UDim2.new(1, -220, 0, 26),
				Font = Theme.Font,
				TextSize = 22,
				Text = g.icon .. "  " .. g.name,
			})
			text(r, {
				Position = UDim2.fromOffset(14, 38),
				Size = UDim2.new(1, -220, 0, 32),
				TextSize = 16,
				TextColor3 = C.TextDim,
				Text = g.description .. string.format("  (%d per heist)", g.usesPerHeist),
			})
			local owned = p.gadgets[g.id]
			local ok = Progression.canBuyGadget(g.id, p.rank, p.gadgets, p.cash)
			local label = if owned
				then "OWNED"
				elseif not g.ready then "Coming soon"
				elseif p.rank < g.unlockRank then "Rank " .. g.unlockRank
				elseif g.price == 0 then "FREE"
				else Format.cash(g.price)
			local b = Theme.button({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(180, 52),
				Text = label,
				BackgroundColor3 = if ok then C.Good elseif owned then C.Accent else C.Off,
				AutoButtonColor = ok,
				ZIndex = 43,
				Parent = r,
			})
			b.Activated:Connect(function()
				if ok then
					self.playSound("CashSecured")
					Remotes.get("RequestBuyGadget"):FireServer(g.id)
				elseif owned then
					self.tab = "Loadout"
					self:Render()
				else
					self.playSound("LockpickMiss")
				end
			end)
		end
	elseif self.tab == "Specialty" then
		local unlocked = p.rank >= Specialties.UnlockRank
		text(list, {
			LayoutOrder = 0,
			Size = UDim2.new(1, -8, 0, 44),
			TextSize = 17,
			TextColor3 = C.TextDim,
			Text = if unlocked
				then "Pick how you help your crew. Specialties make tasks faster — anyone can still do everything. Free to change between heists."
				else string.format("Specialties unlock at rank %d.", Specialties.UnlockRank),
		})
		for i, s in Specialties.List do
			local r = row(list, i, 78)
			text(r, {
				Position = UDim2.fromOffset(14, 8),
				Size = UDim2.new(1, -220, 0, 26),
				Font = Theme.Font,
				TextSize = 22,
				Text = s.icon .. "  " .. s.name,
			})
			text(r, {
				Position = UDim2.fromOffset(14, 38),
				Size = UDim2.new(1, -220, 0, 32),
				TextSize = 16,
				TextColor3 = C.TextDim,
				Text = s.description,
			})
			local chosen = p.specialty == s.id
			local b = Theme.button({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(180, 52),
				Text = if chosen then "CHOSEN ✓" elseif unlocked then "Choose" else "Rank " .. Specialties.UnlockRank,
				BackgroundColor3 = if chosen then C.Accent elseif unlocked then C.Good else C.Off,
				AutoButtonColor = unlocked and not chosen,
				ZIndex = 43,
				Parent = r,
			})
			b.Activated:Connect(function()
				if unlocked and not chosen then
					self.playSound("UiClick")
					Remotes.get("RequestSetSpecialty"):FireServer(s.id)
				end
			end)
		end
	else -- Loadout
		local slots = Progression.loadoutSlots(p.rank)
		local loadout = table.clone(p.loadout)
		text(list, {
			LayoutOrder = 0,
			Size = UDim2.new(1, -8, 0, 44),
			TextSize = 17,
			TextColor3 = C.TextDim,
			Text = string.format(
				"You have %d gadget slots. Tap a gadget to add or remove it. In a heist use keys 1–%d or the gadget bar.%s",
				slots,
				slots,
				if slots < 4 then string.format(" More slots at rank %d.", if slots < 3 then 6 else 14) else ""
			),
		})
		local order = 0
		for _, g in Gadgets.List do
			if p.gadgets[g.id] and g.ready then
				order += 1
				local inSlot = table.find(loadout, g.id)
				local r = row(list, order, 60)
				text(r, {
					Position = UDim2.fromOffset(14, 0),
					Size = UDim2.new(1, -220, 1, 0),
					Font = Theme.Font,
					TextSize = 22,
					Text = g.icon .. "  " .. g.name,
				})
				local b = Theme.button({
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -12, 0.5, 0),
					Size = UDim2.fromOffset(180, 44),
					Text = if inSlot then "Slot " .. inSlot .. " ✓" else "Equip",
					BackgroundColor3 = if inSlot then C.Accent else C.Good,
					ZIndex = 43,
					Parent = r,
				})
				b.Activated:Connect(function()
					self.playSound("UiClick")
					local new = table.clone(loadout)
					local at = table.find(new, g.id)
					if at then
						table.remove(new, at)
					elseif #new < slots then
						table.insert(new, g.id)
					else
						new[#new] = g.id -- full: replace the last slot
					end
					Remotes.get("RequestSetLoadout"):FireServer(new)
				end)
			end
		end
		if order == 0 then
			text(list, {
				LayoutOrder = 1,
				Size = UDim2.new(1, -8, 0, 30),
				Text = "No gadgets yet — reach rank " .. Ranks.get(2).rank .. " for your first one!",
			})
		end
	end
end

return Shop
