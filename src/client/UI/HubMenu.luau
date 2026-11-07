--!strict
--[[
	HubMenu — the daily loop and hideout in one screen (prompt §8, §9). Open with H, the Hub's
	hideout portal, or the profile card button.

	  Daily      7-day calendar, streak + shields, comeback gift, Mystery Safe (odds shown)
	  Contracts  today's 3 contracts, progress, one free reroll
	  Hideout    Trophy Hall income (fills ~8 h), room upgrades, Gadget Lab crafting
	  Jobs       hire NPC crew, send them on 30 min / 2 h / 8 h side jobs, collect
	  Weekly, Crew (player crews): see LiveTabs.luau (M8)

	Everything is drawn from your saved profile; buttons only *ask* the server
	(RequestDaily / RequestHideout / RequestCrew). Timers count down with server time.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local Remotes = require(Shared.Remotes)
local DailyConfig = require(Shared.Config.Daily)
local HideoutConfig = require(Shared.Config.Hideout)
local Crew = require(Shared.Config.Crew)
local Gadgets = require(Shared.Config.Gadgets)
local Loot = require(Shared.Config.Loot)
local Rarity = require(Shared.Config.Rarity)
local Daily = require(Shared.Logic.Daily)
local Hideout = require(Shared.Logic.Hideout)
local CrewJobs = require(Shared.Logic.CrewJobs)
local Theme = require(script.Parent.Theme)
local FlexTabs = require(script.Parent.FlexTabs)
local LiveTabs = require(script.Parent.LiveTabs)

local C = Theme.Colors

local HubMenu = {}
HubMenu.__index = HubMenu

function HubMenu.new(gui: ScreenGui, playSound: (string) -> (), serverNow: () -> number)
	local self = setmetatable({}, HubMenu) :: any
	self.playSound = playSound
	self.serverNow = serverNow
	self.tab = "Daily"
	self.profile = nil
	self.overlay = Create("Frame", {
		Name = "HubMenu",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(10, 8, 20),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 40,
		Active = true,
		Parent = gui,
	})
	task.spawn(function()
		while true do
			task.wait(1)
			-- keep countdowns ticking (not on tabs with typing or nothing to count)
			if
				self.overlay.Visible
				and (
					self.tab == "Daily"
					or self.tab == "Contracts"
					or self.tab == "Hideout"
					or self.tab == "Jobs"
					or self.tab == "Weekly"
				)
			then
				self:Render()
			end
		end
	end)
	return self
end

function HubMenu.IsOpen(self: any): boolean
	return self.overlay.Visible
end

function HubMenu.Close(self: any)
	self.overlay.Visible = false
	self.overlay:ClearAllChildren()
end

function HubMenu.Open(self: any, tab: string?)
	if tab then
		self.tab = tab
	end
	self.overlay.Visible = true
	self:Render()
end

function HubMenu.SetProfile(self: any, p: any)
	self.profile = p
	if self:IsOpen() then
		self:Render()
	end
end

-- ── small builders ──────────────────────────────────────────────────────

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
		TextSize = 17,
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

local function button(parent: Instance, props: { [string]: any }, enabled: boolean, onClick: () -> ()): TextButton
	local b = Theme.button({
		BackgroundColor3 = if enabled then C.Good else C.Off,
		AutoButtonColor = enabled,
		ZIndex = 43,
		Parent = parent,
	})
	for k, v in props do
		(b :: any)[k] = v
	end
	b.Activated:Connect(function()
		if enabled then
			onClick()
		end
	end)
	return b
end

local function rewardText(r: any): string
	local parts = {}
	if r.cash then
		table.insert(parts, Format.cash(r.cash))
	end
	if r.xp then
		table.insert(parts, r.xp .. " XP")
	end
	if r.charges then
		for g, n in r.charges do
			table.insert(parts, n .. " " .. g)
		end
	end
	if r.safeKeys then
		table.insert(parts, r.safeKeys .. " 🔑")
	end
	return table.concat(parts, " + ")
end

-- ── tabs ────────────────────────────────────────────────────────────────

function HubMenu.RenderDaily(self: any, list: Frame, p: any, now: number)
	local d = p.daily
	text(list, {
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 28),
		Font = Theme.Font,
		TextSize = 22,
		Text = string.format(
			"🔥 %d-day streak  (best %d)   ·   🛡 %d shield%s this week",
			d.streak,
			d.bestStreak,
			d.shields,
			if d.shields == 1 then "" else "s"
		),
	})
	if d.comeback then
		local r = row(list, 1, 60)
		text(r, {
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, -220, 1, 0),
			Text = "Welcome back! A gift is waiting: " .. rewardText(DailyConfig.ComebackGift),
		})
		button(
			r,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(180, 44),
				Text = "Claim gift",
			},
			true,
			function()
				self.playSound("CashSecured")
				Remotes.get("RequestDaily"):FireServer("comeback")
			end
		)
	end

	-- calendar
	local cal = row(list, 2, 130)
	local canClaim = Daily.canClaim(d, now)
	local nextIndex = d.calendarIndex % #DailyConfig.Calendar
	for i, reward in DailyConfig.Calendar do
		local isNext = i - 1 == nextIndex
		local claimedThisCycle = i - 1 < nextIndex
		local tile = Create("Frame", {
			Position = UDim2.new((i - 1) / 7, 6, 0, 8),
			Size = UDim2.new(1 / 7, -12, 0, 76),
			BackgroundColor3 = if isNext and canClaim then C.Gold elseif claimedThisCycle then C.Off else C.Panel,
			BorderSizePixel = 0,
			ZIndex = 43,
			Parent = cal,
		}, { Theme.corner(10) })
		text(tile, {
			Size = UDim2.new(1, 0, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Center,
			Font = Theme.Font,
			Text = "Day " .. i .. (if claimedThisCycle then " ✓" else ""),
		})
		text(tile, {
			Position = UDim2.fromOffset(2, 24),
			Size = UDim2.new(1, -4, 1, -26),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 14,
			Text = rewardText(reward),
		})
	end
	local nextReward, day = Daily.nextReward(d)
	button(
		cal,
		{
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.fromOffset(300, 36),
			Text = if canClaim
				then "CLAIM DAY " .. day .. ": " .. rewardText(nextReward)
				else "Next reward in " .. TimeKeys.formatDuration(TimeKeys.nextDayReset(now) - now),
		},
		canClaim,
		function()
			self.playSound("CashSecured")
			Remotes.get("RequestDaily"):FireServer("claim")
		end
	)

	-- Mystery Safe
	local opens = Daily.safeOpensLeft(d, now)
	local safe = row(list, 3, 150)
	text(safe, {
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(0.5, 0, 0, 26),
		Font = Theme.Font,
		TextSize = 22,
		Text = "🔒 Mystery Safe",
	})
	text(safe, {
		Position = UDim2.fromOffset(14, 34),
		Size = UDim2.new(0.5, -20, 0, 50),
		TextColor3 = C.TextDim,
		Text = "One free crack every day, plus any keys you earn. No Robux — ever.",
	})
	button(
		safe,
		{
			Position = UDim2.fromOffset(14, 96),
			Size = UDim2.fromOffset(220, 44),
			Text = if opens > 0 then "Crack it! (" .. opens .. ")" else "Back tomorrow",
		},
		opens > 0,
		function()
			self.playSound("LockpickHit")
			Remotes.get("RequestDaily"):FireServer("safe")
		end
	)
	local odds = {}
	for _, o in Daily.safeOdds() do
		table.insert(odds, string.format("%s — %.1f%%", o.label, o.percent))
	end
	text(safe, {
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.new(0.5, -14, 1, -16),
		TextSize = 15,
		TextColor3 = C.TextDim,
		Text = "Odds:\n" .. table.concat(odds, "\n"),
	})
end

function HubMenu.RenderContracts(self: any, list: Frame, p: any, now: number)
	local d = p.daily
	local today = TimeKeys.dayNumber(now)
	local canReroll = d.rerollDay ~= today
	text(list, {
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 26),
		TextColor3 = C.TextDim,
		Text = "New contracts every day at 00:00 UTC (in "
			.. TimeKeys.formatDuration(TimeKeys.nextDayReset(now) - now)
			.. "). Rewards pay out the moment you finish.",
	})
	for i, c in d.contracts do
		local r = row(list, i, 84)
		text(r, {
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(1, -220, 0, 24),
			Font = Theme.Font,
			TextSize = 20,
			Text = (if c.done then "✅ " else "") .. c.text,
		})
		local back = Create("Frame", {
			Position = UDim2.fromOffset(14, 40),
			Size = UDim2.new(1, -230, 0, 12),
			BackgroundColor3 = Color3.fromRGB(15, 14, 25),
			BorderSizePixel = 0,
			ZIndex = 43,
			Parent = r,
		}, { Theme.corner(6) })
		Create("Frame", {
			Size = UDim2.fromScale(math.clamp(c.progress / math.max(c.target, 1), 0, 1), 1),
			BackgroundColor3 = if c.done then C.Gold else C.Good,
			BorderSizePixel = 0,
			ZIndex = 44,
			Parent = back,
		}, { Theme.corner(6) })
		text(r, {
			Position = UDim2.fromOffset(14, 56),
			Size = UDim2.new(1, -230, 0, 22),
			TextSize = 15,
			TextColor3 = C.TextDim,
			Text = string.format("%d / %d   ·   Reward: %s + %d XP", c.progress, c.target, Format.cash(c.cash), c.xp),
		})
		if not c.done then
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(170, 44),
					Text = if canReroll then "🎲 Reroll (free)" else "Rerolled today",
					BackgroundColor3 = if canReroll then C.Accent else C.Off,
				},
				canReroll,
				function()
					self.playSound("UiClick")
					Remotes.get("RequestDaily"):FireServer("reroll", i)
				end
			)
		end
	end
end

function HubMenu.RenderHideout(self: any, list: Frame, p: any, now: number)
	local h = p.hideout
	local rate = Hideout.ratePerHour(h, p.trophies)
	local cap = rate * HideoutConfig.StorageHours
	local storage = math.min(cap, h.storage + rate * math.max(0, now - h.lastTick) / 3600)

	local hall = row(list, 1, 150)
	text(hall, {
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -220, 0, 26),
		Font = Theme.Font,
		TextSize = 22,
		Text = "🏛 Trophy Hall",
	})
	text(hall, {
		Position = UDim2.fromOffset(14, 34),
		Size = UDim2.new(1, -220, 0, 44),
		TextColor3 = C.TextDim,
		Text = if rate > 0
			then string.format(
				"Visitors pay %s/hour to see your trophies. Storage: %s / %s (fills in %d h, never lost).",
				Format.cash(rate),
				Format.cash(math.floor(storage)),
				Format.cash(cap),
				HideoutConfig.StorageHours
			)
			else "Get Rare-or-better loot out of a heist and it becomes a trophy here — visitors pay to see it!",
	})
	button(
		hall,
		{
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 12),
			Size = UDim2.fromOffset(180, 50),
			Text = "Collect " .. Format.cash(math.floor(storage)),
		},
		storage >= 1,
		function()
			self.playSound("CashSecured")
			Remotes.get("RequestHideout"):FireServer("collect")
		end
	)
	local shown = {}
	for _, t in Hideout.displayed(h, p.trophies) do
		table.insert(shown, t.name)
	end
	local slots = Hideout.slots(h, "TrophyHall")
	text(hall, {
		Position = UDim2.fromOffset(14, 84),
		Size = UDim2.new(1, -28, 0, 58),
		TextSize = 15,
		Text = string.format(
			"On display (%d/%d): %s",
			#shown,
			slots,
			if #shown > 0 then table.concat(shown, ", ") else "nothing yet"
		),
	})

	-- rooms
	local order = 2
	local rooms: { [string]: any } = HideoutConfig.Rooms :: any
	for roomId: string, def: any in rooms do
		order += 1
		local r = row(list, order, 64)
		local level = h.rooms[roomId] or 1
		local cost = Hideout.upgradeCost(h, roomId)
		text(r, {
			Position = UDim2.fromOffset(14, 6),
			Size = UDim2.new(1, -220, 0, 24),
			Font = Theme.Font,
			TextSize = 19,
			Text = string.format("%s — level %d", def.name, level),
		})
		text(r, {
			Position = UDim2.fromOffset(14, 32),
			Size = UDim2.new(1, -220, 0, 26),
			TextSize = 15,
			TextColor3 = C.TextDim,
			Text = def.description,
		})
		button(
			r,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(180, 44),
				Text = if cost then "Upgrade " .. Format.cash(cost) else "MAXED",
			},
			cost ~= nil and p.cash >= (cost :: number),
			function()
				self.playSound("CashSecured")
				Remotes.get("RequestHideout"):FireServer("upgrade", roomId)
			end
		)
	end

	-- Gadget Lab
	order += 1
	local lab = row(list, order, 60 + 50 * math.max(1, #h.crafts))
	text(lab, {
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -28, 0, 24),
		Font = Theme.Font,
		TextSize = 19,
		Text = string.format("🧪 Gadget Lab (%d/%d busy)", #h.crafts, Hideout.slots(h, "GadgetLab")),
	})
	local anyDone = false
	for i, c in h.crafts do
		local left = c.endsAt - now
		anyDone = anyDone or left <= 0
		text(lab, {
			Position = UDim2.fromOffset(14, 34 + (i - 1) * 50),
			Size = UDim2.new(1, -220, 0, 40),
			Text = string.format(
				"%d %s charges — %s",
				c.charges,
				c.gadget,
				if left <= 0 then "READY!" else TimeKeys.formatDuration(left)
			),
		})
	end
	if anyDone then
		button(
			lab,
			{
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -10, 0, 34),
				Size = UDim2.fromOffset(180, 40),
				Text = "Collect",
			},
			true,
			function()
				self.playSound("CashSecured")
				Remotes.get("RequestHideout"):FireServer("collectCrafts")
			end
		)
	end
	local free = #h.crafts < Hideout.slots(h, "GadgetLab")
	for gadgetId, recipe in HideoutConfig.Craft do
		local g = Gadgets.ById[gadgetId]
		if p.gadgets[gadgetId] and g then
			order += 1
			local r = row(list, order, 52)
			text(r, {
				Position = UDim2.fromOffset(14, 0),
				Size = UDim2.new(1, -220, 1, 0),
				Text = string.format("%s Craft %d %s charges (%d min)", g.icon, recipe.charges, g.name, g.craftMinutes),
			})
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(180, 40),
					Text = "Craft " .. Format.cash(recipe.cost),
				},
				free and p.cash >= recipe.cost,
				function()
					self.playSound("UiClick")
					Remotes.get("RequestHideout"):FireServer("craft", gadgetId)
				end
			)
		end
	end
	local charges = {}
	for gadgetId, n in p.bonusCharges do
		table.insert(charges, n .. " " .. gadgetId)
	end
	if #charges > 0 then
		order += 1
		text(list, {
			LayoutOrder = order,
			Size = UDim2.new(1, -8, 0, 24),
			TextColor3 = C.Cash,
			Text = "Bonus charges for your next heist: " .. table.concat(charges, ", "),
		})
	end
end

function HubMenu.RenderCrew(self: any, list: Frame, p: any, now: number)
	local slots = Hideout.slots(p.hideout, "CrewLounge")
	text(list, {
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 40),
		TextColor3 = C.TextDim,
		Text = string.format(
			"Crew out on jobs: %d / %d (upgrade the Crew Lounge for more). Send them out before you log off — the reward waits for you!",
			CrewJobs.activeCount(p.crew),
			slots
		),
	})
	for i, m in Crew.Members do
		local hired = p.crew.hired[m.id]
		local job = p.crew.jobs[m.id]
		local r = row(list, i, if hired and not job then 112 else 74)
		text(r, {
			Position = UDim2.fromOffset(14, 6),
			Size = UDim2.new(1, -220, 0, 26),
			Font = Theme.Font,
			TextSize = 20,
			Text = m.icon .. "  " .. m.name,
		})
		text(r, {
			Position = UDim2.fromOffset(14, 34),
			Size = UDim2.new(1, -220, 0, 34),
			TextSize = 15,
			TextColor3 = C.TextDim,
			Text = m.quirk,
		})
		if not hired then
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(180, 44),
					Text = "Hire " .. Format.cash(m.hireCost),
				},
				p.cash >= m.hireCost,
				function()
					self.playSound("CashSecured")
					Remotes.get("RequestCrew"):FireServer("hire", m.id)
				end
			)
		elseif job then
			local left = job.endsAt - now
			local j = Crew.JobsById[job.jobId]
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(180, 44),
					Text = if left <= 0
						then "Collect!"
						else (j and j.name or "Job") .. " " .. TimeKeys.formatDuration(left),
					BackgroundColor3 = if left <= 0 then C.Gold else C.Off,
				},
				left <= 0,
				function()
					self.playSound("CashSecured")
					Remotes.get("RequestCrew"):FireServer("collect", m.id)
				end
			)
		else
			for k, jdef in Crew.Jobs do
				local canSend = CrewJobs.activeCount(p.crew) < slots
				button(
					r,
					{
						Position = UDim2.new((k - 1) / 3, 14, 0, 72),
						Size = UDim2.new(1 / 3, -20, 0, 34),
						Text = string.format("%s (%s)", jdef.name, TimeKeys.formatDuration(jdef.minutes * 60)),
						BackgroundColor3 = if canSend then C.Accent else C.Off,
						TextScaled = true,
					},
					canSend,
					function()
						self.playSound("UiClick")
						Remotes.get("RequestCrew"):FireServer("send", m.id, jdef.id)
					end
				)
			end
		end
	end
	-- trophies collected (a peek at the M7 Loot Catalog)
	local count, best = 0, nil
	for id, n in p.trophies do
		count += n
		local item = Loot.ById[id]
		if item and (best == nil or Rarity[item.rarity].order > Rarity[best.rarity].order) then
			best = item
		end
	end
	text(list, {
		LayoutOrder = 99,
		Size = UDim2.new(1, -8, 0, 24),
		TextColor3 = C.TextDim,
		Text = string.format("Trophies collected: %d%s", count, if best then "  ·  best: " .. best.name else ""),
	})
end

function HubMenu.Render(self: any)
	local overlay = self.overlay
	overlay:ClearAllChildren()
	local p = self.profile
	local card = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(760, 580),
		ZIndex = 41,
		Parent = overlay,
	})
	Theme.autoScale(card)
	Theme.label({
		Size = UDim2.new(0.6, 0, 0, 44),
		Position = UDim2.fromOffset(20, 10),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "HIDEOUT & DAILY",
		TextColor3 = C.Gold,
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
	local tabs = {
		"Daily",
		"Contracts",
		"Weekly",
		"Season",
		"Hideout",
		"Raids",
		"Pets",
		"Jobs",
		"Crew",
		"Profile",
		"Catalog",
		"Leaders",
		"Codes",
	}
	for i, name in tabs do
		local b = Theme.button({
			-- two rows: 7 tabs on top, 6 below
			Position = UDim2.fromOffset(16 + ((i - 1) % 7) * 104, 58 + math.floor((i - 1) / 7) * 42),
			Size = UDim2.fromOffset(100, 38),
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
		Position = UDim2.fromOffset(16, 148),
		Size = UDim2.new(1, -32, 1, -164),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 42,
		Parent = card,
	}, { Create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	if not p or not p.daily then
		text(list, { Size = UDim2.new(1, 0, 0, 30), Text = "Loading your save..." })
		return
	end
	local now = self.serverNow()
	if self.tab == "Daily" then
		self:RenderDaily(list, p, now)
	elseif self.tab == "Contracts" then
		self:RenderContracts(list, p, now)
	elseif self.tab == "Hideout" then
		self:RenderHideout(list, p, now)
	elseif (LiveTabs :: any)[self.tab] then
		(LiveTabs :: any)[self.tab](self, list, p, now)
	elseif (FlexTabs :: any)[self.tab] then
		(FlexTabs :: any)[self.tab](self, list, p, now)
		if self.tab == "Leaders" and not self.leaderboard then
			Remotes.get("RequestLeaderboard"):FireServer()
		end
	else
		self:RenderCrew(list, p, now)
	end
end

return HubMenu
