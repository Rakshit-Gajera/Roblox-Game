--!strict
--[[
	WeeklyService — the weekly loop (prompt §9, M8).

	  * 5 weekly challenges per player (Logic/Weekly), rolled on Monday 00:00 UTC.
	    Each pays when finished; all 5 pays a bonus.
	  * The Weekly Big Score: a remixed heist — a known target with a forced twist and a bigger
	    payout — started from the purple van in the Hub. Its own board: OrderedDataStore
	    "BigScore_<2026W46>" (best haul per player this week).
	Client: "RequestWeekly" → "WeeklyState" (the Weekly tab in the Hideout & Daily menu).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local SeededRandom = require(Shared.Util.SeededRandom)
local TimeKeys = require(Shared.Util.TimeKeys)
local Weekly = require(Shared.Logic.Weekly)
local WeeklyConfig = require(Shared.Config.Weekly)
local Targets = require(Shared.Config.Targets)
local Modifiers = require(Shared.Config.Modifiers)
local SeasonConfig = require(Shared.Config.Season)
local Net = require(script.Parent.Parent.Net)

local WeeklyService = {} :: any
local services: any

local HUB = CFrame.new(0, 200, 0)
local GOOD = Color3.fromRGB(120, 255, 140)
local PURPLE = Color3.fromRGB(170, 110, 255)

local board: { { name: string, score: number } } = {}
local boardWeek = ""
local names: { [number]: string } = {}
local bigSign: TextLabel? = nil

local function profileOf(player: Player): any?
	return services.DataService:Get(player)
end

--- This week's Big Score (LiveOps can pick it; otherwise it rotates).
function WeeklyService:BigScore(): WeeklyConfig.BigScoreDef?
	local cfg = services.LiveOpsService:Config()
	return Weekly.bigScoreFor(TimeKeys.weekKey(os.time()), cfg.WeeklyBigScores, WeeklyConfig.BigScores)
end

--- New week? Roll this player's challenges.
function WeeklyService:Refresh(player: Player)
	local p = profileOf(player)
	if not p then
		return
	end
	local now = os.time()
	local rng = SeededRandom.new(SeededRandom.hash("weekly", player.UserId, TimeKeys.weekKey(now)))
	if Weekly.ensure(p.weeklyChallenges, now, rng, p.rank) then
		services.DataService:Changed(player)
	end
end

--- Count stats (a heist, a live event) towards this week's challenges.
function WeeklyService:Apply(player: Player, stats: { [string]: number })
	local p = profileOf(player)
	if not p then
		return
	end
	self:Refresh(player)
	local finished, allDone = Weekly.apply(p.weeklyChallenges, stats)
	for _, c in finished do
		local got = services.DailyService:Grant(player, { cash = c.cash, xp = c.xp }, "Weekly")
		services.HeistService:Toast(player, "WEEKLY CHALLENGE DONE: " .. c.text .. " (" .. got .. ")", GOOD)
		services.SeasonService:AddPassXp(player, SeasonConfig.PassXp.Weekly, "Weekly")
	end
	if allDone then
		local got = services.DailyService:Grant(player, WeeklyConfig.AllDoneReward, "Weekly")
		services.HeistService:Toast(player, "ALL 5 WEEKLY CHALLENGES! Bonus: " .. got, Color3.fromRGB(255, 215, 60))
		services.AnnouncementService:Server(player.DisplayName .. " finished all 5 weekly challenges!")
		services.SeasonService:AddPassXp(player, SeasonConfig.PassXp.WeeklyAll, "WeeklyAll")
	end
	services.DataService:Changed(player)
end

local function store(week: string): OrderedDataStore?
	local ok, s = pcall(function()
		return DataStoreService:GetOrderedDataStore("BigScore_" .. week)
	end)
	return if ok then s else nil
end

--- A Big Score run ended: personal best, the board, and the first-escape bonus.
function WeeklyService:RecordBigScore(player: Player, haul: number, escaped: boolean)
	local p = profileOf(player)
	if not p then
		return
	end
	self:Refresh(player)
	local w = p.weeklyChallenges
	if escaped and not w.bigScoreEscaped then
		w.bigScoreEscaped = true
		local got = services.DailyService:Grant(player, WeeklyConfig.BigScoreFirstEscape, "BigScore")
		services.HeistService:Toast(player, "First Big Score escape this week! " .. got, PURPLE)
	end
	if escaped and Weekly.recordBigScore(w, haul) then
		services.HeistService:Toast(player, "New Big Score best: " .. Format.cash(haul), PURPLE)
		local s = store(TimeKeys.weekKey(os.time()))
		if s then
			task.spawn(function()
				pcall(function()
					(s :: OrderedDataStore):SetAsync(tostring(player.UserId), math.floor(haul))
				end)
			end)
		end
	end
	services.DataService:Changed(player)
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok then n else ("Player " .. userId)
	return names[userId]
end

local function refreshBoard()
	local week = TimeKeys.weekKey(os.time())
	local s = store(week)
	local rows = {}
	local ok, page = false, nil
	if s then
		ok, page = pcall(function()
			return (s :: OrderedDataStore):GetSortedAsync(false, WeeklyConfig.BigScoreBoardSize):GetCurrentPage()
		end)
	end
	if ok and page then
		for _, e in page do
			table.insert(rows, { name = nameOf(tonumber(e.key) or 0), score = e.value })
		end
	else
		-- no DataStores (Studio): rank the people in this server
		for _, player in Players:GetPlayers() do
			local p = profileOf(player)
			if p and p.weeklyChallenges.week == week and p.weeklyChallenges.bigScoreBest > 0 then
				table.insert(rows, { name = player.DisplayName, score = p.weeklyChallenges.bigScoreBest })
			end
		end
		table.sort(rows, function(a, b)
			return a.score > b.score
		end)
	end
	board = rows
	boardWeek = week
end

function WeeklyService:State(player: Player): any
	local p = profileOf(player)
	if not p then
		return nil
	end
	self:Refresh(player)
	local now = os.time()
	local big = self:BigScore()
	local bigInfo = nil
	if big then
		local m = Modifiers.ById[big.modifier]
		local t = Targets.ById[big.baseTarget]
		bigInfo = {
			name = big.name,
			blurb = big.blurb,
			targetName = if t then t.displayName else big.baseTarget,
			modifierName = if m then m.name else big.modifier,
			cashMultiplier = big.cashMultiplier,
			requiredRank = big.requiredRank,
			best = p.weeklyChallenges.bigScoreBest,
			board = if boardWeek == TimeKeys.weekKey(now) then board else {},
		}
	end
	return {
		week = p.weeklyChallenges.week,
		resetsIn = TimeKeys.nextWeekReset(now) - now,
		challenges = p.weeklyChallenges.challenges,
		allDonePaid = p.weeklyChallenges.allDonePaid,
		allDoneReward = WeeklyConfig.AllDoneReward,
		bigScore = bigInfo,
		clocks = services.LiveEventService:Clocks(),
		boosts = services.LiveOpsService:Boosts(now).names,
	}
end

--- Start this week's Big Score for the player's party (from the Hub van).
function WeeklyService:StartBigScore(player: Player)
	local big = self:BigScore()
	if not big then
		return
	end
	if services.ProgressionService:GetRank(player) < big.requiredRank then
		return services.HeistService:Toast(player, string.format("The Big Score unlocks at rank %d.", big.requiredRank))
	end
	if not services.PartyService:IsLeader(player) then
		return services.HeistService:Toast(player, "Your party leader picks the heist.")
	end
	local members = services.PartyService:Members(player)
	for _, m in members do
		services.HeistService:Toast(m, "The Big Score: " .. big.name .. "!", PURPLE)
	end
	services.HeistService:StartGroup(members, big.baseTarget, { bigScore = big })
end

local function buildVan()
	local L = services.LayoutBuilder
	local model = Create("Model", { Name = "BigScoreVan", Parent = workspace })
	local van, main = L.Van(HUB * CFrame.new(28, 0, 4) * CFrame.Angles(0, math.rad(90), 0), model)
	for _, d in van:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Wheel" and d.Name ~= "Windshield" then
			d.Color = PURPLE
		end
	end
	local signPart = L.Part({
		Name = "BigScoreSign",
		Size = Vector3.new(16, 3.4, 0.4),
		CFrame = HUB * CFrame.new(28, 12.5, 4) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(40, 20, 60),
		CanCollide = false,
		Parent = model,
	})
	local gui = Create("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		Parent = signPart,
	})
	bigSign = Create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(230, 200, 255),
		Text = "WEEKLY BIG SCORE",
		Parent = gui,
	})
	local prompt = L.Prompt(main, "Start the Big Score", "Weekly Big Score", 0.4)
	prompt.MaxActivationDistance = 16
	prompt.Triggered:Connect(function(player)
		WeeklyService:StartBigScore(player)
	end)
end

function WeeklyService:Init(s)
	services = s
end

function WeeklyService:Start()
	buildVan()
	services.DataService:OnLoaded(function(player)
		WeeklyService:Refresh(player)
	end)
	Net.on("RequestWeekly", { rate = { 3, 0.5 } }, function(player)
		Net.fire(player, "WeeklyState", WeeklyService:State(player))
	end)
	task.spawn(function()
		task.wait(4)
		while true do
			pcall(refreshBoard)
			local big = WeeklyService:BigScore()
			if bigSign then
				bigSign.Text = if big then "BIG SCORE: " .. string.upper(big.name) else "WEEKLY BIG SCORE"
			end
			for _, player in Players:GetPlayers() do
				pcall(WeeklyService.Refresh, WeeklyService, player) -- the week can roll over mid-session
			end
			task.wait(60)
		end
	end)
end

return WeeklyService
