--!strict
--[[
	FlexTabs — the M7 tabs of the Hideout & Daily menu (prompt §7, §9, §10):
	  Profile   pick a title, equip an aura / trail, achievements, this week's tier
	  Catalog   Loot Catalog: every item, grouped into collection sets
	  Leaders   weekly Most Wanted board, last week's Hall of Fame, visit hideouts in this server
	  Codes     redeem a code
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local Remotes = require(Shared.Remotes)
local Ranks = require(Shared.Config.Ranks)
local Cosmetics = require(Shared.Config.Cosmetics)
local Achievements = require(Shared.Config.Achievements)
local Collections = require(Shared.Config.Collections)
local Community = require(Shared.Config.Community)
local Loot = require(Shared.Config.Loot)
local Rarity = require(Shared.Config.Rarity)
local Flex = require(Shared.Logic.Flex)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors
local FlexTabs = {}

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

local function button(parent: Instance, props: { [string]: any }, color: Color3, onClick: () -> ()): TextButton
	local b = Theme.button({ BackgroundColor3 = color, ZIndex = 43, Parent = parent })
	for k, v in props do
		(b :: any)[k] = v
	end
	b.Activated:Connect(onClick)
	return b
end

-- a wrapping grid of small chips
local function chipGrid(parent: Instance, order: number, height: number): Frame
	local f = row(parent, order, height)
	Create("UIGridLayout", {
		CellSize = UDim2.fromOffset(170, 34),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = f,
	})
	Create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), Parent = f })
	return f
end

function FlexTabs.Profile(menu: any, list: Frame, p: any, now: number)
	-- weekly tier
	local week = TimeKeys.weekKey(now)
	local w = if p.weekly.week == week then p.weekly else { week = week, loot = 0, tier = "" }
	local nextTier = Flex.nextTier(w)
	text(list, {
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 44),
		Font = Theme.Font,
		TextSize = 19,
		Text = string.format(
			"This week: %s secured%s%s",
			Format.cash(w.loot),
			if w.tier ~= "" then "  ·  " .. w.tier .. " Thief!" else "",
			if nextTier
				then string.format("  ·  %s at %s", nextTier.name, Format.cash(nextTier.score))
				else "  ·  Diamond — top tier!"
		),
	})

	-- titles
	text(list, {
		LayoutOrder = 1,
		Size = UDim2.new(1, -8, 0, 22),
		TextColor3 = C.Gold,
		Font = Theme.Font,
		Text = "TITLE  (shown on your nametag)",
	})
	local titles = chipGrid(list, 2, 130)
	local options = { { key = "", label = Ranks.get(p.rank).name .. " (rank)" } }
	if w.tier ~= "" then
		table.insert(options, { key = "@Weekly", label = w.tier .. " Thief (this week)" })
	end
	local owned = {}
	for t in p.titles do
		table.insert(owned, t)
	end
	table.sort(owned)
	for _, t in owned do
		table.insert(options, { key = t, label = t })
	end
	for i, o in options do
		button(
			titles,
			{ LayoutOrder = i, Text = o.label, TextScaled = true },
			if p.title == o.key then C.Gold else C.Panel,
			function()
				menu.playSound("UiClick")
				Remotes.get("RequestProfile"):FireServer("title", o.key)
			end
		)
	end

	-- cosmetics
	text(list, {
		LayoutOrder = 3,
		Size = UDim2.new(1, -8, 0, 22),
		TextColor3 = C.Gold,
		Font = Theme.Font,
		Text = "AURAS, TRAILS & VAN PAINT  (earned — van paint can also be bought with cash)",
	})
	local cos = chipGrid(list, 4, 96)
	for i, c in Cosmetics.List do
		local have = p.cosmetics[c.id]
		local equipped = p.equipped[c.kind] == c.id
		local buyable = not have and c.price ~= nil
		button(
			cos,
			{
				LayoutOrder = i,
				Text = if have
					then c.name
					elseif buyable then string.format("🛒 %s %s", c.name, Format.cash(c.price :: number))
					else "🔒 " .. c.source,
				TextScaled = true,
			},
			if equipped then C.Gold elseif have then C.Panel elseif buyable then C.Good else C.Off,
			function()
				if have then
					menu.playSound("UiClick")
					Remotes.get("RequestProfile"):FireServer("equip", c.kind, if equipped then "" else c.id)
				elseif buyable then
					menu.playSound("CashSecured")
					Remotes.get("RequestProfile"):FireServer("buy", c.id)
				end
			end
		)
	end

	-- prestige
	if p.rank >= Ranks.MaxRank or (p.infamy or 0) > 0 then
		local r = row(list, 4, 54)
		r.LayoutOrder = 4
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -260, 1, 0),
			Text = if p.rank >= Ranks.MaxRank
				then "★ GO LEGENDARY: back to rank 1, keep everything, +5% cash forever, a ★ on your name (first time: the Legend Dragon pet)."
				else string.format(
					"★ Legendary — Infamy %d. Reach rank %d again to go even higher.",
					p.infamy,
					Ranks.MaxRank
				),
		})
		if p.rank >= Ranks.MaxRank then
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(230, 40),
					Text = if menu.legendConfirm then "TAP AGAIN TO CONFIRM" else "★ GO LEGENDARY",
				},
				C.Gold,
				function()
					if menu.legendConfirm then
						menu.legendConfirm = false
						menu.playSound("CashSecured")
						Remotes.get("RequestProfile"):FireServer("legendary")
					else
						menu.legendConfirm = true
						menu:Render()
					end
				end
			)
		end
	end

	-- achievements
	local values = Flex.achievementValues(p)
	text(list, {
		LayoutOrder = 5,
		Size = UDim2.new(1, -8, 0, 22),
		TextColor3 = C.Gold,
		Font = Theme.Font,
		Text = "ACHIEVEMENTS",
	})
	for i, a in Achievements.List do
		local done = p.achievements[a.id] ~= nil
		local r = row(list, 5 + i, 40)
		r.BackgroundColor3 = if done then Color3.fromRGB(50, 90, 60) else C.PanelLight
		text(r, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			TextSize = 16,
			Text = string.format(
				"%s %s — %s%s",
				if done then "🏆" else "▫️",
				a.name,
				a.description,
				if done
					then ""
					else string.format(
						"  (%s/%s)",
						Format.commas(math.min(values[a.stat] or 0, a.atLeast)),
						Format.commas(a.atLeast)
					)
			),
		})
	end
end

function FlexTabs.Catalog(_menu: any, list: Frame, p: any, _now: number)
	local found, total = 0, #Loot.Items
	for _, item in Loot.Items do
		if (p.catalog[item.id] or 0) > 0 then
			found += 1
		end
	end
	text(list, {
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 40),
		TextColor3 = C.TextDim,
		Text = string.format(
			"Loot Catalog: %d / %d items found. Complete a set for a title and a permanent +%d%% cash bonus (up to +%d%%).",
			found,
			total,
			Collections.BonusPerSet * 100,
			Collections.BonusCap * 100
		),
	})
	for i, set in Collections.Sets do
		local have, count = Flex.setProgress(p.catalog, set)
		local done = p.sets[set.id]
		local r = row(list, i, 46 + 24 * math.ceil(#set.items / 3))
		r.BackgroundColor3 = if done then Color3.fromRGB(70, 60, 30) else C.PanelLight
		text(r, {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -24, 0, 24),
			Font = Theme.Font,
			TextSize = 19,
			Text = string.format(
				'%s%s  (%d/%d)  →  title "%s"%s',
				if done then "✅ " else "",
				set.name,
				have,
				count,
				set.title,
				if set.cosmetic then " + " .. set.cosmetic else ""
			),
		})
		for k, id in set.items do
			local item = Loot.ById[id]
			local got = (p.catalog[id] or 0) > 0
			text(r, {
				Position = UDim2.new(((k - 1) % 3) / 3, 12, 0, 34 + 24 * ((k - 1) // 3)),
				Size = UDim2.new(1 / 3, -16, 0, 22),
				TextSize = 15,
				TextColor3 = if got and item then Rarity[item.rarity].color else C.Off,
				Text = if got and item then item.name .. " ×" .. p.catalog[id] else "???",
			})
		end
	end
end

function FlexTabs.Leaders(menu: any, list: Frame, p: any, now: number)
	local lb = menu.leaderboard
	text(list, {
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 40),
		TextColor3 = C.TextDim,
		Text = string.format(
			"MOST WANTED — loot secured this week (resets in %s). Bronze %s · Silver %s · Gold %s · Diamond %s",
			TimeKeys.formatDuration(TimeKeys.nextWeekReset(now) - now),
			Format.cash(Community.WeeklyTiers[1].score),
			Format.cash(Community.WeeklyTiers[2].score),
			Format.cash(Community.WeeklyTiers[3].score),
			Format.cash(Community.WeeklyTiers[4].score)
		),
	})
	local board = row(list, 1, 30 + 22 * math.min(10, if lb then #lb.entries else 0))
	if not lb or #lb.entries == 0 then
		text(board, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			Text = "No scores yet this week — be the first!",
		})
	else
		for i = 1, math.min(10, #lb.entries) do
			local e = lb.entries[i]
			text(board, {
				Position = UDim2.fromOffset(12, 8 + 22 * (i - 1)),
				Size = UDim2.new(1, -24, 0, 22),
				TextColor3 = if e.userId == Players.LocalPlayer.UserId then C.Gold else C.Text,
				Text = string.format("%d.  %s  —  %s", e.rank, e.name, Format.cash(e.score)),
			})
		end
	end
	if lb and #lb.lastWeekTop > 0 then
		local names = {}
		for i, e in lb.lastWeekTop do
			table.insert(names, string.format("#%d %s", i, e.name))
		end
		text(list, {
			LayoutOrder = 2,
			Size = UDim2.new(1, -8, 0, 24),
			TextColor3 = C.Gold,
			Text = "Hall of Fame (last week): " .. table.concat(names, "   "),
		})
	end
	if lb and lb.hideoutOfWeek then
		text(list, {
			LayoutOrder = 3,
			Size = UDim2.new(1, -8, 0, 24),
			TextColor3 = Color3.fromRGB(220, 190, 255),
			Text = "Hideout of the Week: " .. lb.hideoutOfWeek,
		})
	end

	-- visit hideouts of people in this server
	text(list, {
		LayoutOrder = 4,
		Size = UDim2.new(1, -8, 0, 24),
		Font = Theme.Font,
		TextColor3 = C.Gold,
		Text = string.format("VISIT HIDEOUTS  (yours has ❤️ %d)", p.likes or 0),
	})
	local order = 5
	for _, other in Players:GetPlayers() do
		if other ~= Players.LocalPlayer then
			order += 1
			local r = row(list, order, 48)
			text(r, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -220, 1, 0), Text = other.DisplayName })
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -180, 0.5, 0),
					Size = UDim2.fromOffset(160, 36),
					Text = "🤝 Trade",
				},
				C.Good,
				function()
					menu.playSound("UiClick")
					Remotes.get("RequestTrade"):FireServer("ask", other.UserId)
				end
			)
			button(
				r,
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -10, 0.5, 0),
					Size = UDim2.fromOffset(160, 36),
					Text = "Visit",
				},
				C.Accent,
				function()
					menu.playSound("UiClick")
					Remotes.get("RequestHideout"):FireServer("visit", other.UserId)
				end
			)
		end
	end
	if order == 5 then
		text(list, {
			LayoutOrder = 6,
			Size = UDim2.new(1, -8, 0, 24),
			TextColor3 = C.TextDim,
			Text = "Nobody else is here yet — invite friends from the crew panel!",
		})
	end
end

function FlexTabs.Codes(menu: any, list: Frame, _p: any, _now: number)
	text(list, {
		LayoutOrder = 0,
		Size = UDim2.new(1, -8, 0, 40),
		TextColor3 = C.TextDim,
		Text = "Codes come from our social media and creators. Each works once per player.",
	})
	local r = row(list, 1, 70)
	local box = Create("TextBox", {
		Position = UDim2.fromOffset(12, 13),
		Size = UDim2.new(1, -220, 0, 44),
		BackgroundColor3 = C.Panel,
		Font = Theme.Font,
		TextSize = 22,
		TextColor3 = C.Text,
		PlaceholderText = "Type a code...",
		Text = menu.codeDraft or "",
		ClearTextOnFocus = false,
		ZIndex = 43,
		Parent = r,
	}, { Theme.corner(10) })
	box:GetPropertyChangedSignal("Text"):Connect(function()
		menu.codeDraft = box.Text
	end)
	button(
		r,
		{
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(180, 44),
			Text = "Redeem",
		},
		C.Good,
		function()
			menu.playSound("CashSecured")
			Remotes.get("RequestCode"):FireServer(box.Text)
			menu.codeDraft = ""
		end
	)
end

return FlexTabs
