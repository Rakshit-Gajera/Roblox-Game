--!strict
--[[
	LiveTabs — the M8 tabs of the Hideout & Daily menu (prompt §9, §10):
	  Raids    your vault defenses, raid someone, the Copycats, raid log + Get Revenge (M11)
	  Season   Heist Pass (free + premium), story chapters with The Fox, the season board (M10)
	  Weekly   5 weekly challenges, this week's Big Score (+ its board), live event clocks, boosts
	  Crew     your player crew: chest goals, members, invites, the crew board — or create one
	The server sends the data (WeeklyState / CrewState); buttons only ask (RequestCrewAction).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local Remotes = require(Shared.Remotes)
local CrewsConfig = require(Shared.Config.Crews)
local PetsConfig = require(Shared.Config.Pets)
local PetsLogic = require(Shared.Logic.Pets)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors
local LiveTabs = {}

local PURPLE = Color3.fromRGB(190, 140, 255)
local CREW_BLUE = Color3.fromRGB(120, 200, 255)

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

local function heading(parent: Instance, order: number, label: string, color: Color3?)
	text(parent, {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 28),
		Font = Theme.Font,
		TextSize = 20,
		TextColor3 = color or C.Gold,
		Text = label,
	})
end

local function button(parent: Instance, props: { [string]: any }, color: Color3, onClick: () -> ()): TextButton
	local b = Theme.button({ BackgroundColor3 = color, ZIndex = 43, Parent = parent })
	for k, v in props do
		(b :: any)[k] = v
	end
	b.Activated:Connect(onClick)
	return b
end

local function input(parent: Instance, props: { [string]: any }, onChange: (string) -> ()): TextBox
	local box = Create("TextBox", {
		BackgroundColor3 = C.Panel,
		Font = Theme.Font,
		TextSize = 20,
		TextColor3 = C.Text,
		ClearTextOnFocus = false,
		ZIndex = 43,
		Parent = parent,
	}, { Theme.corner(10) })
	for k, v in props do
		(box :: any)[k] = v
	end
	box:GetPropertyChangedSignal("Text"):Connect(function()
		onChange(box.Text)
	end)
	return box
end

-- ── Weekly ──────────────────────────────────────────────────────────────

function LiveTabs.Weekly(menu: any, list: Frame, _p: any, now: number)
	local entry = menu.weekly
	if not entry or now - entry.at > 30 then
		if not menu.weeklyAsked or now - menu.weeklyAsked > 5 then
			menu.weeklyAsked = now
			Remotes.get("RequestWeekly"):FireServer()
		end
	end
	if not entry then
		text(list, { LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 30), Text = "Loading this week..." })
		return
	end
	local w = entry.data
	local since = now - entry.at

	-- challenges
	local done = 0
	for _, c in w.challenges do
		if c.done then
			done += 1
		end
	end
	heading(list, 0, string.format("WEEKLY CHALLENGES  %d/%d", done, #w.challenges))
	text(list, {
		LayoutOrder = 1,
		Size = UDim2.new(1, -8, 0, 22),
		TextColor3 = C.TextDim,
		Text = string.format(
			"New ones in %s · finish all 5 for %s%s",
			TimeKeys.formatDuration(math.max(0, w.resetsIn - since)),
			Format.cash(w.allDoneReward.cash),
			if w.allDonePaid then " ✓ paid!" else " + " .. w.allDoneReward.xp .. " XP + safe keys"
		),
	})
	for i, c in w.challenges do
		local r = row(list, 1 + i, 44)
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -260, 1, 0),
			TextColor3 = if c.done then C.Good else C.Text,
			Text = (if c.done then "✓ " else "") .. c.text,
		})
		text(r, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 0),
			Size = UDim2.fromOffset(240, 44),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.TextDim,
			Text = string.format(
				"%s/%s  ·  %s",
				Format.commas(c.progress),
				Format.commas(c.target),
				Format.cash(c.cash)
			),
		})
	end

	-- Big Score
	local big = w.bigScore
	if big then
		heading(list, 20, "⭐ THIS WEEK'S BIG SCORE: " .. string.upper(big.name), PURPLE)
		local r = row(list, 21, 74)
		text(r, {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -24, 0, 22),
			Text = string.format(
				"%s + %s · cash ×%s · rank %d+",
				big.targetName,
				big.modifierName,
				tostring(big.cashMultiplier),
				big.requiredRank
			),
		})
		text(r, {
			Position = UDim2.fromOffset(12, 28),
			Size = UDim2.new(1, -24, 0, 40),
			TextColor3 = C.TextDim,
			Text = big.blurb .. "  Start it from the PURPLE van in the Hub." .. (if big.best > 0
				then "  Your best: " .. Format.cash(big.best)
				else ""),
		})
		local rows = big.board or {}
		local b = row(list, 22, 16 + 22 * math.max(1, math.min(10, #rows)))
		if #rows == 0 then
			text(b, {
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -24, 1, 0),
				TextColor3 = C.TextDim,
				Text = "No Big Score hauls yet this week — set the record!",
			})
		end
		for i = 1, math.min(10, #rows) do
			text(b, {
				Position = UDim2.fromOffset(12, 8 + 22 * (i - 1)),
				Size = UDim2.new(1, -24, 0, 22),
				Text = string.format("%d.  %s  —  %s", i, rows[i].name, Format.cash(rows[i].score)),
			})
		end
	end

	-- live events
	heading(list, 30, "LIVE EVENTS")
	local lines = {}
	local truck = w.clocks and w.clocks.ArmoredTruck
	if truck then
		table.insert(
			lines,
			if truck.active and truck.endsIn - since > 0
				then string.format("🚚 Armored Truck in the Hub NOW! (%ds left)", math.floor(truck.endsIn - since))
				else "🚚 Armored Truck in " .. TimeKeys.formatClock(math.max(0, truck.startsIn - since))
		)
	end
	local train = w.clocks and w.clocks.GoldenTrain
	if train then
		table.insert(
			lines,
			if train.active and train.endsIn - since > 0
				then "🚂 Golden Train OPEN — "
					.. TimeKeys.formatClock(math.floor(train.endsIn - since))
					.. " left (rank 3+)"
				else "🚂 Golden Train in " .. TimeKeys.formatDuration(math.max(0, train.startsIn - since))
		)
	end
	table.insert(lines, if #w.boosts > 0 then "🎉 " .. table.concat(w.boosts, " · ") else "No boosts right now")
	for i, l in lines do
		text(list, { LayoutOrder = 30 + i, Size = UDim2.new(1, -8, 0, 24), Text = l })
	end
end

-- ── Crew (player crews) ─────────────────────────────────────────────────

local function act(menu: any, ...: any)
	menu.playSound("UiClick")
	Remotes.get("RequestCrewAction"):FireServer(...)
end

function LiveTabs.Crew(menu: any, list: Frame, _p: any, now: number)
	local s = menu.crewState
	if not s or (menu.crewAsked == nil or now - menu.crewAsked > 20) then
		menu.crewAsked = now
		Remotes.get("RequestCrewState"):FireServer()
	end
	if not s then
		text(list, { LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 30), Text = "Loading crews..." })
		return
	end

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	if s.invite then
		local r = row(list, nextOrder(), 56)
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -300, 1, 0),
			TextColor3 = CREW_BLUE,
			Text = string.format("%s invited you to [%s] %s!", s.invite.from, s.invite.tag, s.invite.crewName),
		})
		button(
			r,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -150, 0.5, 0),
				Size = UDim2.fromOffset(130, 40),
				Text = "Join",
			},
			C.Good,
			function()
				act(menu, "accept")
			end
		)
		button(
			r,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(130, 40),
				Text = "No thanks",
			},
			C.Off,
			function()
				act(menu, "decline")
			end
		)
	end

	local crew = s.crew
	if crew then
		heading(
			list,
			nextOrder(),
			string.format(
				"[%s] %s  ·  Level %d  ·  %d/%d members",
				crew.tag,
				crew.name,
				crew.level,
				#crew.members,
				s.maxMembers
			),
			CREW_BLUE
		)
		-- chest
		local reached = 0
		for _, g in crew.goals do
			if g.reached then
				reached += 1
			end
		end
		local chest = row(list, nextOrder(), 34 + 24 * #crew.goals)
		text(chest, {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -24, 0, 24),
			Font = Theme.Font,
			Text = string.format(
				"CREW CHEST this week: %s  (%d/%d goals) — everyone's secured loot fills it",
				Format.cash(crew.chestLoot),
				reached,
				#crew.goals
			),
		})
		for i, g in crew.goals do
			text(chest, {
				Position = UDim2.fromOffset(24, 30 + 24 * (i - 1)),
				Size = UDim2.new(1, -36, 0, 24),
				TextColor3 = if g.reached then C.Good else C.TextDim,
				Text = string.format(
					"%s %s → everyone gets %s + %d XP",
					if g.reached then "✓" else "○",
					Format.cash(g.loot),
					Format.cash(g.cash),
					g.xp
				),
			})
		end
		-- members
		for _, m in crew.members do
			local r = row(list, nextOrder(), 40)
			text(r, {
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -200, 1, 0),
				TextColor3 = if m.online then C.Text else C.TextDim,
				Text = string.format(
					"%s %s%s",
					if m.online then "🟢" else "⚪",
					m.name,
					if m.boss then "  👑 boss" else ""
				),
			})
			if crew.isBoss and not m.boss then
				button(
					r,
					{
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -10, 0.5, 0),
						Size = UDim2.fromOffset(120, 32),
						Text = if menu.kickConfirm == m.userId then "Sure?" else "Remove",
					},
					C.Alarm,
					function()
						if menu.kickConfirm == m.userId then
							menu.kickConfirm = nil
							act(menu, "kick", m.userId)
						else
							menu.kickConfirm = m.userId
							menu:Render()
						end
					end
				)
			end
		end
		-- invite people here
		if s.inviteable and #s.inviteable > 0 and #crew.members < s.maxMembers then
			heading(list, nextOrder(), "INVITE PEOPLE IN THIS SERVER")
			for _, other in s.inviteable do
				local r = row(list, nextOrder(), 40)
				text(r, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -200, 1, 0), Text = other.name })
				button(
					r,
					{
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -10, 0.5, 0),
						Size = UDim2.fromOffset(120, 32),
						Text = "Invite",
					},
					C.Accent,
					function()
						act(menu, "invite", other.userId)
					end
				)
			end
		end
		local leaveRow = row(list, nextOrder(), 48)
		button(
			leaveRow,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(200, 36),
				Text = if menu.leaveConfirm then "Tap again to leave" else "Leave crew",
			},
			C.Alarm,
			function()
				if menu.leaveConfirm then
					menu.leaveConfirm = false
					act(menu, "leave")
				else
					menu.leaveConfirm = true
					menu:Render()
				end
			end
		)
	else
		heading(list, nextOrder(), "START A CREW", CREW_BLUE)
		text(list, {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 44),
			TextColor3 = C.TextDim,
			Text = string.format(
				"Team up with up to %d friends under one name. Your [TAG] shows over your head, and everyone's loot fills a weekly Crew Chest that pays the whole crew.",
				s.maxMembers
			),
		})
		if s.canCreate then
			local r = row(list, nextOrder(), 64)
			input(r, {
				Position = UDim2.fromOffset(12, 10),
				Size = UDim2.new(0.5, -20, 0, 44),
				PlaceholderText = string.format("Crew name (%d–%d)", CrewsConfig.NameMin, CrewsConfig.NameMax),
				Text = menu.crewNameDraft or "",
			}, function(t)
				menu.crewNameDraft = t
			end)
			input(r, {
				Position = UDim2.new(0.5, 0, 0, 10),
				Size = UDim2.new(0.2, -8, 0, 44),
				PlaceholderText = "TAG",
				Text = menu.crewTagDraft or "",
			}, function(t)
				menu.crewTagDraft = t
			end)
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -10, 0, 10),
					Size = UDim2.new(0.3, -16, 0, 44),
					Text = "Create (" .. Format.cash(s.createCost) .. ")",
				},
				C.Good,
				function()
					act(menu, "create", menu.crewNameDraft or "", menu.crewTagDraft or "")
				end
			)
		else
			text(list, {
				LayoutOrder = nextOrder(),
				Size = UDim2.new(1, -8, 0, 24),
				TextColor3 = C.Gold,
				Text = "Crews unlock at rank " .. s.createRank .. ". Someone can still invite you!",
			})
		end
	end

	-- crew board
	heading(list, nextOrder(), "TOP CREWS THIS WEEK")
	local rows = s.board or {}
	local b = row(list, nextOrder(), 16 + 22 * math.max(1, math.min(10, #rows)))
	if #rows == 0 then
		text(b, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			TextColor3 = C.TextDim,
			Text = "No crew loot yet this week.",
		})
	end
	for i = 1, math.min(10, #rows) do
		local e = rows[i]
		text(b, {
			Position = UDim2.fromOffset(12, 8 + 22 * (i - 1)),
			Size = UDim2.new(1, -24, 0, 22),
			TextColor3 = if crew and e.tag == crew.tag and e.name == crew.name then CREW_BLUE else C.Text,
			Text = string.format("%d.  [%s] %s  (lvl %d)  —  %s", i, e.tag, e.name, e.level, Format.cash(e.loot)),
		})
	end
end

-- ── Season (M10) ────────────────────────────────────────────────────────

local FOX = Color3.fromRGB(255, 140, 50)

local function askNotifications(menu: any)
	menu.playSound("UiClick")
	task.spawn(function()
		local ok, service = pcall(function()
			return game:GetService("ExperienceNotificationService")
		end)
		if not ok or not service then
			return
		end
		local canOk, can = pcall(function()
			return (service :: any):CanPromptOptInAsync()
		end)
		if canOk and can then
			pcall(function()
				(service :: any):PromptOptIn()
			end)
		end
	end)
end

function LiveTabs.Season(menu: any, list: Frame, _p: any, now: number)
	local entry = menu.season
	if not entry or now - entry.at > 20 then
		if not menu.seasonAsked or now - menu.seasonAsked > 5 then
			menu.seasonAsked = now
			Remotes.get("RequestSeason"):FireServer("state")
		end
	end
	if not entry then
		text(list, { LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 30), Text = "Loading the season..." })
		return
	end
	local s = entry.data
	local since = now - entry.at
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	heading(
		list,
		nextOrder(),
		string.format(
			"🦊 SEASON 1: %s%s",
			string.upper(s.name),
			if s.preview
				then "  (Studio preview)"
				elseif s.active then "  · ends in " .. TimeKeys.formatDuration(math.max(0, s.endsIn - since))
				else ""
		),
		FOX
	)
	if not s.active then
		text(list, {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 30),
			Text = if s.startsIn > 0
				then "Starts in "
					.. TimeKeys.formatDuration(math.max(0, s.startsIn - since))
					.. ". The Fox is getting ready..."
				else "This season has ended. Thanks for playing!",
		})
		return
	end

	-- pass progress
	local intoTier = s.xp - s.tier * s.perTier
	local bar = row(list, nextOrder(), 54)
	text(bar, {
		Position = UDim2.fromOffset(12, 2),
		Size = UDim2.new(1, -24, 0, 24),
		Font = Theme.Font,
		Text = if s.tier >= s.passTiers
			then string.format("HEIST PASS: tier %d/%d — complete!", s.tier, s.passTiers)
			else string.format(
				"HEIST PASS: tier %d/%d  ·  %d / %d XP to the next tier",
				s.tier,
				s.passTiers,
				intoTier,
				s.perTier
			),
	})
	local track = Create("Frame", {
		Position = UDim2.fromOffset(12, 32),
		Size = UDim2.new(1, -24, 0, 12),
		BackgroundColor3 = C.Panel,
		ZIndex = 43,
		Parent = bar,
	}, { Theme.corner(6) })
	Create("Frame", {
		Size = UDim2.fromScale(if s.tier >= s.passTiers then 1 else math.clamp(intoTier / s.perTier, 0, 1), 1),
		BackgroundColor3 = FOX,
		ZIndex = 44,
		Parent = track,
	}, { Theme.corner(6) })
	text(list, {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 22),
		TextColor3 = C.TextDim,
		Text = "Pass XP: daily contracts, weekly challenges, story contracts and every escape.",
	})

	-- premium
	local prem = row(list, nextOrder(), 50)
	if s.ownsPremium then
		text(prem, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			TextColor3 = C.Gold,
			Text = "⭐ Premium Heist Pass: yours! Premium rewards unlock with your tiers.",
		})
	elseif s.premiumId ~= 0 then
		text(prem, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -260, 1, 0),
			Text = "⭐ Premium track: limited auras, trails and titles. Cosmetic only.",
		})
		button(
			prem,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(230, 38),
				Text = "Get Premium Pass",
			},
			C.Gold,
			function()
				menu.playSound("UiClick")
				MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, s.premiumId)
			end
		)
	else
		text(prem, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			TextColor3 = C.TextDim,
			Text = "⭐ Premium track (cosmetics only) — coming soon.",
		})
	end

	-- tiers around where you are
	local from = math.max(1, s.tier - 1)
	for t = from, math.min(s.passTiers, from + 7) do
		local tier = s.tiers[t]
		local r = row(list, nextOrder(), 36)
		local reached = t <= s.tier
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(0.55, -12, 1, 0),
			TextColor3 = if reached then C.Good else C.Text,
			Text = string.format("%s Tier %d: %s", if reached then "✓" else "○", t, tier.free),
		})
		if tier.premium then
			text(r, {
				Position = UDim2.fromScale(0.55, 0),
				Size = UDim2.new(0.45, -12, 1, 0),
				TextColor3 = if reached and s.ownsPremium then C.Good else C.Gold,
				Text = "⭐ " .. tier.premium,
			})
		end
	end

	-- story
	heading(list, nextOrder(), "THE STORY", FOX)
	for i, ch in s.chapters do
		local h = row(list, nextOrder(), 40)
		text(h, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -200, 1, 0),
			Font = Theme.Font,
			TextColor3 = if ch.done then C.Good elseif ch.open then C.Text else C.TextDim,
			Text = string.format(
				"%s Chapter %d: %s%s",
				if ch.done then "✓" elseif ch.open then "▶" else "🔒",
				i,
				ch.title,
				if ch.open
					then "  (reward: " .. ch.reward .. ")"
					else "  — opens in " .. TimeKeys.formatDuration(math.max(0, ch.opensIn - since))
			),
		})
		if ch.open then
			button(
				h,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(170, 30),
					Text = "▶ Watch scene",
				},
				C.Accent,
				function()
					menu.playSound("UiClick")
					Remotes.get("RequestSeason"):FireServer("scene", ch.id)
				end
			)
			if not ch.done then
				for _, c in ch.contracts do
					text(list, {
						LayoutOrder = nextOrder(),
						Size = UDim2.new(1, -8, 0, 22),
						TextColor3 = if c.done then C.Good else C.TextDim,
						Text = string.format(
							"      %s %s  (%s/%s · %d pass XP)",
							if c.done then "✓" else "○",
							c.text,
							Format.commas(c.progress),
							Format.commas(c.target),
							c.passXp
						),
					})
				end
			end
		end
	end

	-- season board
	heading(list, nextOrder(), "SEASON BOARD — loot secured this season")
	local rows = s.board or {}
	local b = row(list, nextOrder(), 16 + 22 * math.max(1, math.min(10, #rows)))
	if #rows == 0 then
		text(b, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			TextColor3 = C.TextDim,
			Text = "No scores yet — be the first!",
		})
	end
	for i = 1, math.min(10, #rows) do
		text(b, {
			Position = UDim2.fromOffset(12, 8 + 22 * (i - 1)),
			Size = UDim2.new(1, -24, 0, 22),
			Text = string.format("%d.  %s  —  %s", i, rows[i].name, Format.cash(rows[i].score)),
		})
	end
	text(list, {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 22),
		TextColor3 = C.TextDim,
		Text = "Your season loot: " .. Format.cash(s.loot or 0),
	})
	local n = row(list, nextOrder(), 48)
	button(
		n,
		{
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(380, 36),
			Text = "🔔 Tell me when a new chapter opens",
		},
		C.Accent,
		function()
			askNotifications(menu)
		end
	)
end

-- ── Raids (M11) ─────────────────────────────────────────────────────────

local RAID_RED = Color3.fromRGB(255, 110, 110)

local function raidAct(menu: any, ...: any)
	menu.playSound("UiClick")
	Remotes.get("RequestRaid"):FireServer(...)
end

local SLOT_LABEL = {
	door1 = "Left vault door",
	door2 = "Right vault door",
	floor1 = "Hall floor",
	floor2 = "Vault floor",
	post1 = "Vault, left corner",
	post2 = "Vault, right corner",
	post3 = "Hall entrance",
}

function LiveTabs.Raids(menu: any, list: Frame, _p: any, now: number)
	local entry = menu.raid
	if not entry or now - entry.at > 15 then
		if not menu.raidAsked or now - menu.raidAsked > 5 then
			menu.raidAsked = now
			Remotes.get("RequestRaid"):FireServer("state")
		end
	end
	if not entry then
		text(list, { LayoutOrder = 0, Size = UDim2.new(1, -8, 0, 30), Text = "Loading your vault..." })
		return
	end
	local s = entry.data
	local since = now - entry.at
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	if s.rank < s.unlockRank then
		heading(list, nextOrder(), "🛡 HIDEOUT RAIDS", RAID_RED)
		text(list, {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 70),
			Text = string.format(
				"Unlocks at rank %d. Then you can build traps and guard posts in your vault, and raid other players' vaults for their overflow (never their wallet). Until then nobody can raid you.",
				s.unlockRank
			),
		})
		return
	end

	-- your vault
	local shield = math.max(0, s.shieldIn - since)
	heading(list, nextOrder(), "🛡 YOUR VAULT", RAID_RED)
	text(list, {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 44),
		Text = string.format(
			"Raiders can take up to %s (20%% of your %s uncollected Trophy Hall earnings — collect to keep it safe).  %s",
			Format.cash(s.overflow),
			Format.cash(s.storage),
			if shield > 0 then "🛡 Shield: " .. TimeKeys.formatDuration(shield) else "No shield."
		),
	})
	text(list, {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 22),
		TextColor3 = C.TextDim,
		Text = string.format(
			"Raided %d times · thieves caught %d · you stole %s in total",
			s.stats.raided,
			s.stats.defended,
			Format.cash(s.stats.stolen)
		),
	})

	-- raid someone
	heading(list, nextOrder(), "RAID")
	local find = row(list, nextOrder(), 50)
	local cooldown = math.max(0, s.cooldownIn - since)
	button(
		find,
		{
			Position = UDim2.fromOffset(10, 7),
			Size = UDim2.new(0.5, -15, 0, 36),
			Text = if cooldown > 0
				then string.format("Ready in %d s", math.ceil(cooldown))
				else "🔍 Find a vault to raid",
		},
		if cooldown > 0 then C.Off else C.Accent,
		function()
			if cooldown <= 0 then
				raidAct(menu, "find")
			end
		end
	)
	local cc = math.max(0, s.copycatsIn - since)
	button(
		find,
		{
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 7),
			Size = UDim2.new(0.5, -15, 0, 36),
			Text = if cc > 0
				then "🐱 Copycats back in " .. TimeKeys.formatDuration(cc)
				else "🐱 Raid the Copycats (" .. Format.cash(s.copycatsTake) .. ")",
		},
		if cc > 0 then C.Off else C.Good,
		function()
			if cc <= 0 then
				raidAct(menu, "copycats")
				menu:Close()
			end
		end
	)
	if s.offer then
		local o = s.offer
		local r = row(list, nextOrder(), 56)
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -200, 1, 0),
			Text = string.format(
				"🎯 %s (rank %d) · up to %s in the safe · %d defense%s",
				o.name,
				o.rank,
				Format.cash(o.take),
				o.defenses,
				if o.defenses == 1 then "" else "s"
			),
		})
		button(
			r,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(160, 40),
				Text = "RAID!",
			},
			RAID_RED,
			function()
				raidAct(menu, "raid", o.userId)
				menu:Close()
			end
		)
	end

	-- defense slots
	heading(list, nextOrder(), "DEFENSES — tap a slot to cycle through what you own")
	local byId = {}
	for _, it in s.items do
		byId[it.id] = it
	end
	for _, slot in s.slots do
		local r = row(list, nextOrder(), 40)
		local current = byId[slot.item]
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -220, 1, 0),
			Text = string.format(
				"%s (%s): %s",
				SLOT_LABEL[slot.id] or slot.id,
				slot.kind,
				if current then current.icon .. " " .. current.name else "— empty —"
			),
		})
		button(
			r,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(180, 30),
				Text = "Change ▶",
			},
			C.Accent,
			function()
				local options = { "" }
				for _, it in s.items do
					if it.owned > 0 and table.find(it.slots, slot.kind) then
						table.insert(options, it.id)
					end
				end
				local i = table.find(options, slot.item) or 1
				raidAct(menu, "place", slot.id, options[i % #options + 1])
			end
		)
	end

	-- shop
	heading(list, nextOrder(), "BUY DEFENSES")
	for _, it in s.items do
		local r = row(list, nextOrder(), 44)
		local locked = s.rank < it.rank
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -220, 1, 0),
			TextColor3 = if locked then C.TextDim else C.Text,
			Text = string.format("%s %s (own %d) — %s", it.icon, it.name, it.owned, it.blurb),
		})
		button(
			r,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(180, 32),
				Text = if locked then "🔒 Rank " .. it.rank else "Buy " .. Format.cash(it.cost),
			},
			if locked then C.Off else C.Good,
			function()
				if not locked then
					raidAct(menu, "buy", it.id)
				end
			end
		)
	end

	-- raid log
	heading(list, nextOrder(), "RAID LOG")
	if #s.log == 0 then
		text(list, {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 22),
			TextColor3 = C.TextDim,
			Text = "Nothing yet.",
		})
	end
	for i, e in s.log do
		local r = row(list, nextOrder(), 40)
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -200, 1, 0),
			TextColor3 = if e.outgoing then C.Text else RAID_RED,
			Text = string.format("%s  (%s ago)", e.text, TimeKeys.formatDuration(math.max(0, now - e.at))),
		})
		if e.revenge and not e.outgoing and e.userId ~= 0 then
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(170, 30),
					Text = "⚔ Get Revenge",
				},
				RAID_RED,
				function()
					raidAct(menu, "revenge", i)
					menu:Close()
				end
			)
		end
	end
end

-- ── Pets ────────────────────────────────────────────────────────────────

function LiveTabs.Pets(menu: any, list: Frame, p: any, _now: number)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local ps = p.pets or { owned = {}, equipped = "" }
	local eq = PetsConfig.ById[ps.equipped]
	heading(list, nextOrder(), "🐾 PETS — a sidekick that follows you and helps a bit")
	if eq and ps.owned[ps.equipped] then
		local rec = ps.owned[ps.equipped]
		local b = PetsLogic.bonus(eq.id, rec.xp)
		text(list, {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 44),
			Text = string.format(
				"Following you: %s %s · Level %d/%d · %s  (levels up every %d escapes)",
				eq.icon,
				eq.name,
				PetsLogic.level(rec.xp),
				PetsConfig.MaxLevel,
				string.format("+%.1f%% cash, +%.1f%% XP", b.cash * 100, b.xp * 100),
				PetsConfig.XpPerLevel
			),
		})
	else
		text(list, {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 24),
			TextColor3 = C.TextDim,
			Text = "No pet yet. Buy one below (no random eggs — you pick!) or earn one.",
		})
	end
	for _, def in PetsConfig.List do
		local rec = ps.owned[def.id]
		local r = row(list, nextOrder(), 46)
		local bonus = PetsLogic.bonus(def.id, if rec then rec.xp else 0)
		local bonusText = {}
		if bonus.cash > 0 then
			table.insert(bonusText, string.format("+%.1f%% cash", bonus.cash * 100))
		end
		if bonus.xp > 0 then
			table.insert(bonusText, string.format("+%.1f%% XP", bonus.xp * 100))
		end
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -230, 1, 0),
			Text = string.format(
				"%s %s%s — %s%s",
				def.icon,
				def.name,
				if rec then " (Lv " .. PetsLogic.level(rec.xp) .. ")" else "",
				table.concat(bonusText, ", "),
				if def.tradeable then "" else " · not tradeable"
			),
		})
		local label: string, color: Color3, action: string? = "", C.Off, nil
		if rec then
			if ps.equipped == def.id then
				label, color, action = "Following", C.Gold, "unequip"
			else
				label, color, action = "Equip", C.Accent, "equip"
			end
		elseif def.price then
			local locked = (p.rank or 1) < (def.rank or 1) and (p.infamy or 0) == 0
			label = if locked then "🔒 Rank " .. tostring(def.rank) else "Buy " .. Format.cash(def.price :: number)
			color = if locked then C.Off else C.Good
			action = if locked then nil else "buy"
		else
			label, color, action = def.source or "Earned", C.Off, nil
		end
		button(
			r,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(200, 34),
				Text = label,
				TextScaled = true,
			},
			color,
			function()
				if action == "buy" then
					menu.playSound("CashSecured")
					Remotes.get("RequestPet"):FireServer("buy", def.id)
				elseif action == "equip" then
					menu.playSound("UiClick")
					Remotes.get("RequestPet"):FireServer("equip", def.id)
				elseif action == "unequip" then
					menu.playSound("UiClick")
					Remotes.get("RequestPet"):FireServer("equip", "")
				end
			end
		)
	end
	-- trading
	heading(list, nextOrder(), "🤝 TRADING (rank 5+)")
	text(list, {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 44),
		TextColor3 = C.TextDim,
		Text = "Trade Rare+ trophies and pets with people in this server: Leaders tab → Trade. Both sides must press READY, then CONFIRM. Never trade for promises outside the game!",
	})
	for _, e in (p.trade and p.trade.log) or {} do
		text(list, {
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 22),
			Text = string.format("With %s: gave %s · got %s", e.with, e.gave, e.got),
		})
	end
end

return LiveTabs
