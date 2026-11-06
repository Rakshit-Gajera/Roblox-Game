--!strict
--[[
	LiveTabs — the M8 tabs of the Hideout & Daily menu (prompt §9, §10):
	  Weekly   5 weekly challenges, this week's Big Score (+ its board), live event clocks, boosts
	  Crew     your player crew: chest goals, members, invites, the crew board — or create one
	The server sends the data (WeeklyState / CrewState); buttons only ask (RequestCrewAction).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local Remotes = require(Shared.Remotes)
local CrewsConfig = require(Shared.Config.Crews)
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

return LiveTabs
