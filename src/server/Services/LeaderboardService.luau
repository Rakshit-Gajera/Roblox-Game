--!strict
--[[
	LeaderboardService — weekly competition (prompt §9, §10).

	  * Weekly loot board: OrderedDataStore "WeeklyLoot_<2026W46>" (resets Monday 00:00 UTC).
	  * Thresholds (Bronze/Silver/Gold/Diamond) give everyone something to reach: a tier badge on
	    the nametag, the "<Tier> Thief" title for the week and a cash reward.
	  * Hall of Fame: statues of LAST week's top 3 in the Hub, built from their avatars.
	  * Hideout of the Week: last week's most-liked hideout, shown in the Hub.
	Without DataStores (Studio) the board shows players in this server instead.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local Flex = require(Shared.Logic.Flex)
local TimeKeys = require(Shared.Util.TimeKeys)
local Community = require(Shared.Config.Community)
local Net = require(script.Parent.Parent.Net)

local LeaderboardService = {} :: any
local services: any

local HUB = CFrame.new(0, 200, 0)
local dirty: { [Player]: boolean } = {}
local names: { [number]: string } = {}
local latest: any = { week = "", entries = {}, lastWeekTop = {}, hideoutOfWeek = nil }
local boardRows: { TextLabel } = {}
local hotwLabel: TextLabel? = nil
local statueFolder: Folder? = nil

local function store(prefix: string, week: string): OrderedDataStore?
	local ok, s = pcall(function()
		return DataStoreService:GetOrderedDataStore(prefix .. week)
	end)
	return if ok then s else nil
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		names[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok then n else ("Player " .. userId)
	return names[userId]
end

local function topOf(s: OrderedDataStore?, count: number): { { userId: number, score: number } }?
	if not s then
		return nil
	end
	local ok, page = pcall(function()
		return (s :: OrderedDataStore):GetSortedAsync(false, count):GetCurrentPage()
	end)
	if not ok then
		return nil
	end
	local out = {}
	for _, e in page do
		table.insert(out, { userId = tonumber(e.key) or 0, score = e.value })
	end
	return out
end

--- Secured loot counts towards this week's board and tier thresholds.
function LeaderboardService:AddLoot(player: Player, amount: number)
	local p = services.DataService:Get(player)
	if not p or amount <= 0 then
		return
	end
	Flex.weeklyRoll(p.weekly, os.time())
	for _, tier in Flex.weeklyAdd(p.weekly, amount) do
		services.EconomyService:AddCash(player, tier.cash, "Weekly", "Tier_" .. tier.name)
		services.HeistService:Toast(
			player,
			string.format("%s THIEF this week! +%s", string.upper(tier.name), Format.cash(tier.cash)),
			Color3.fromRGB(255, 215, 60)
		)
		if tier.name == "Diamond" then
			services.AnnouncementService:Server(player.DisplayName .. " reached DIAMOND this week!")
		end
	end
	dirty[player] = true
	services.FlexService:RefreshNametag(player)
	services.DataService:Changed(player)
end

--- The owner's own session received a like (from the inbox): count it for Hideout of the Week.
function LeaderboardService:LikeReceived(player: Player)
	local s = store("WeeklyLikes_", TimeKeys.weekKey(os.time()))
	if s then
		task.spawn(function()
			pcall(function()
				(s :: OrderedDataStore):IncrementAsync(tostring(player.UserId), 1)
			end)
		end)
	end
end

local function flush()
	local s = store("WeeklyLoot_", TimeKeys.weekKey(os.time()))
	for player in dirty do
		dirty[player] = nil
		local p = services.DataService:Get(player)
		if s and p and p.weekly.week == TimeKeys.weekKey(os.time()) then
			pcall(function()
				(s :: OrderedDataStore):SetAsync(tostring(player.UserId), math.floor(p.weekly.loot))
			end)
		end
	end
end

-- ── Hub: board, Hall of Fame, Hideout of the Week ───────────────────────

local function buildHubPieces()
	local L = services.LayoutBuilder
	local model = Create("Model", { Name = "HubLeaders", Parent = workspace })
	-- leaderboard board (west side, facing the plaza)
	local boardCf = HUB * CFrame.new(-50, 9, -16) * CFrame.Angles(0, math.rad(90), 0)
	local board = L.Part({
		Name = "LeaderBoard",
		Size = Vector3.new(20, 14, 0.6),
		CFrame = boardCf,
		Color = Color3.fromRGB(30, 30, 50),
		Parent = model,
	})
	local gui = Create("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		Parent = board,
	}, {
		Create("UIListLayout", { Padding = UDim.new(0, 2), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		Create(
			"UIPadding",
			{ PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }
		),
	})
	Create("TextLabel", {
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 38,
		TextColor3 = Color3.fromRGB(255, 215, 60),
		Text = "MOST WANTED (this week)",
		Parent = gui,
	})
	for i = 1, 10 do
		boardRows[i] = Create("TextLabel", {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = 28,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.new(1, 1, 1),
			Text = "",
			Parent = gui,
		})
	end
	L.Part({
		Name = "Post",
		Size = Vector3.new(0.6, 2, 0.6),
		CFrame = HUB * CFrame.new(-50, 1, -16),
		Color = Color3.fromRGB(60, 60, 70),
		Parent = model,
	})

	-- Hall of Fame pedestals (south of the spawn)
	statueFolder = Create("Folder", { Name = "HallOfFame", Parent = model })
	for i, x in { 0, -9, 9 } do
		local height = ({ 3, 2.2, 1.6 })[i]
		L.Part({
			Name = "Pedestal",
			Size = Vector3.new(6, height, 6),
			CFrame = HUB * CFrame.new(x, height / 2, 46),
			Color = ({ Color3.fromRGB(255, 210, 60), Color3.fromRGB(200, 205, 215), Color3.fromRGB(205, 127, 50) })[i],
			Material = Enum.Material.Marble,
			Parent = model,
		})
	end
	L.Sign({
		text = "HALL OF FAME — last week's top 3",
		pos = Vector3.new(0, 1.2, 50.5),
		size = Vector3.new(22, 1.6, 0.4),
		color = Color3.fromRGB(255, 215, 60),
	}, HUB, model)
	-- Hideout of the Week sign
	local sign = L.Part({
		Name = "HOTW",
		Size = Vector3.new(16, 3, 0.4),
		CFrame = HUB * CFrame.new(-26, 15, 32),
		Color = Color3.fromRGB(40, 30, 60),
		CanCollide = false,
		Parent = model,
	})
	local hotwGui = Create("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		Parent = sign,
	})
	hotwLabel = Create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(220, 190, 255),
		Text = "Hideout of the Week: could be yours!",
		Parent = hotwGui,
	})
end

local function placeStatues(top: { { userId: number, score: number } })
	local folder = statueFolder
	if not folder then
		return
	end
	folder:ClearAllChildren()
	for i, x in { 0, -9, 9 } do
		local entry = top[i]
		local height = ({ 3, 2.2, 1.6 })[i]
		if entry then
			local ok, model = pcall(function()
				return Players:CreateHumanoidModelFromUserId(entry.userId)
			end)
			if ok and model then
				for _, d in model:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
					elseif d:IsA("Script") or d:IsA("LocalScript") then
						d:Destroy()
					end
				end
				local hum = model:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.DisplayName = string.format("#%d %s — %s", i, nameOf(entry.userId), Format.cash(entry.score))
					hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
				end
				model:PivotTo(HUB * CFrame.new(x, height + 3, 46) * CFrame.Angles(0, math.rad(180), 0))
				model.Parent = folder
			end
		end
	end
end

local function refresh(includeLastWeek: boolean)
	local now = os.time()
	local week = TimeKeys.weekKey(now)
	type Entry = { userId: number, score: number }
	local fromStore = topOf(store("WeeklyLoot_", week), Community.LeaderboardSize)
	local entries: { Entry } = {}
	if fromStore then
		entries = fromStore
	else
		-- no DataStores: rank the people in this server
		for _, player in Players:GetPlayers() do
			local p = services.DataService:Get(player)
			if p and p.weekly.week == week and p.weekly.loot > 0 then
				table.insert(entries, { userId = player.UserId, score = p.weekly.loot })
			end
		end
		table.sort(entries, function(a: Entry, b: Entry)
			return a.score > b.score
		end)
	end
	local rows = {}
	for i, e in entries do
		table.insert(rows, { rank = i, name = nameOf(e.userId), score = e.score, userId = e.userId })
	end
	latest.week = week
	latest.entries = rows
	for i, label in boardRows do
		local r = rows[i]
		label.Text = if r then string.format("%d.  %s   %s", i, r.name, Format.cash(r.score)) else ""
	end
	if includeLastWeek then
		local lastWeek = TimeKeys.weekKey(now - 7 * 86400)
		local top: { Entry } = topOf(store("WeeklyLoot_", lastWeek), 3) or {}
		latest.lastWeekTop = {}
		for i, e in top do
			latest.lastWeekTop[i] = { name = nameOf(e.userId), score = e.score }
		end
		placeStatues(top)
		local likes = topOf(store("WeeklyLikes_", lastWeek), 1)
		if likes and likes[1] and hotwLabel then
			latest.hideoutOfWeek = nameOf(likes[1].userId)
			hotwLabel.Text = string.format("Hideout of the Week: %s (%d likes)", latest.hideoutOfWeek, likes[1].score)
		end
	end
	Net.fireAll("Leaderboard", latest)
end

function LeaderboardService:Init(s)
	services = s
end

function LeaderboardService:Start()
	buildHubPieces()
	Net.on("RequestLeaderboard", { rate = { 2, 0.2 } }, function(player)
		Net.fire(player, "Leaderboard", latest)
	end)
	Players.PlayerRemoving:Connect(function(player)
		if dirty[player] then
			task.spawn(flush)
		end
	end)
	task.spawn(function()
		task.wait(5)
		pcall(refresh, true)
		local ticks = 0
		while true do
			task.wait(30)
			pcall(flush)
			ticks += 1
			if ticks % math.max(1, Community.LeaderboardRefreshSeconds // 30) == 0 then
				pcall(refresh, ticks % 120 == 0) -- last week's statues: about once an hour
			end
		end
	end)
end

return LeaderboardService
