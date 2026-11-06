--!strict
--[[
	HubFunService — things to do in the Hub between heists (Config/HubFun, Logic/HubFun).

	  * Rooftop Run: a timed parkour course up the west side of the plaza. Touch START, climb,
	    touch FINISH. The server times it (os.clock), ignores impossible times, pays the first
	    finish of each UTC day, saves your best and keeps a "fastest in this server" board.
	  * Jump pads: bouncy pads (tag "JumpPad"); the client launches its own character.
	  * Practice range: Lockpick / Hack / Safe Crack with no guards — best times saved.
	  * Dance floor: tiles tagged "DanceTile" that the client lights up.
	Client side: HubController. Events go to the client as "HubEvent"(kind, data).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local HubFun = require(Shared.Logic.HubFun)
local HubFunConfig = require(Shared.Config.HubFun)
local HeistConfig = require(Shared.Config.Heist)
local Net = require(script.Parent.Parent.Net)

local HubFunService = {} :: any
local services: any

local HUB = CFrame.new(0, 200, 0)
local GOOD = Color3.fromRGB(120, 255, 140)

-- Rooftop Run platforms: {x, topY, z, size}. Rises ≤ 3, gaps ≤ ~4 studs (default jump ≈ 7 high).
local COURSE: { { number } } = {
	{ -58, 3, 43, 4 },
	{ -58, 6, 36, 4 },
	{ -61, 9, 29, 3 },
	{ -56, 11, 22, 4 },
	{ -60, 13.5, 15, 3 },
	{ -58, 16, 8, 2.5 },
	{ -58, 18, 1, 4 },
	{ -61, 20, -6, 3 },
	{ -56, 22, -13, 4 },
	{ -58, 24.5, -20, 2.5 },
	{ -61, 26.5, -27, 3 },
	{ -57, 28.5, -34, 4 },
}
local START_POS = Vector3.new(-58, 0, 50)
local FINISH_POS = Vector3.new(-56, 30.5, -42)

local runs: { [Player]: number } = {}
local board: { HubFun.BoardEntry } = {}
local boardLabel: TextLabel? = nil
local practicing: { [Player]: boolean } = {}

local function playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	local player = model and Players:GetPlayerFromCharacter(model)
	if not player then
		return nil
	end
	local hum = (model :: Model):FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	return player
end

local function inHub(player: Player): boolean
	return services.HeistService:GetHeistOf(player) == nil
end

local function profileOf(player: Player): any?
	return services.DataService:Get(player)
end

local function refreshBoard()
	if not boardLabel then
		return
	end
	local lines = { "FASTEST ROOFTOP RUNS (this server)" }
	for i, e in board do
		table.insert(lines, string.format("%d. %s  %.1f s", i, e.name, e.seconds))
	end
	if #board == 0 then
		table.insert(lines, "Be the first to the top!")
	end
	boardLabel.Text = table.concat(lines, "\n")
end

local function finishRun(player: Player)
	local started = runs[player]
	if not started then
		return
	end
	runs[player] = nil
	local p = profileOf(player)
	if not p then
		return
	end
	local seconds = math.floor((os.clock() - started) * 10 + 0.5) / 10
	local cfg = HubFunConfig.Parkour
	local r = HubFun.finishParkour(p.hubFun, seconds, TimeKeys.dayNumber(os.time()), cfg.MinSeconds)
	if not r.valid then
		Net.fire(player, "HubEvent", "ParkourCancel", {})
		return
	end
	local notes = {}
	if r.dailyReward then
		services.EconomyService:AddCash(player, cfg.DailyCash, "HubFun", "RooftopRun")
		services.ProgressionService:AddXp(player, cfg.DailyXp)
		table.insert(notes, string.format("Daily: +%s + %d XP", Format.cash(cfg.DailyCash), cfg.DailyXp))
	end
	if r.firstEver then
		p.titles[cfg.Title] = true
		table.insert(notes, "New title: " .. cfg.Title)
	end
	board = HubFun.addToBoard(board, player.DisplayName, seconds, cfg.BoardSize)
	refreshBoard()
	services.DataService:Changed(player)
	Net.fire(player, "HubEvent", "ParkourDone", {
		seconds = seconds,
		best = p.hubFun.parkourBest,
		newBest = r.newBest,
		notes = notes,
	})
	if board[1] and board[1].name == player.DisplayName and board[1].seconds == seconds then
		services.HubLifeService:News(
			string.format("%s set the Rooftop Run record: %.1f s!", player.DisplayName, seconds)
		)
	end
end

local function buildCourse(parent: Instance)
	local L = services.LayoutBuilder
	local startPad = L.Part({
		Name = "ParkourStart",
		Size = Vector3.new(7, 0.4, 7),
		CFrame = HUB * CFrame.new(START_POS + Vector3.new(0, 0.2, 0)),
		Color = Color3.fromRGB(90, 220, 120),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	L.Sign({
		text = "ROOFTOP RUN ⬆ start",
		pos = START_POS + Vector3.new(0, 6, 4),
		size = Vector3.new(12, 2, 0.4),
		color = Color3.fromRGB(140, 255, 160),
	}, HUB, parent)
	local colors = { Color3.fromRGB(255, 140, 60), Color3.fromRGB(255, 205, 60), Color3.fromRGB(110, 190, 255) }
	for i, c in COURSE do
		local size = c[4]
		local plat = L.Part({
			Name = "RooftopStep",
			Size = Vector3.new(size, 1, size),
			CFrame = HUB * CFrame.new(c[1], c[2] - 0.5, c[3]),
			Color = colors[(i - 1) % #colors + 1],
			Material = Enum.Material.SmoothPlastic,
			Parent = parent,
		})
		if i == 6 then
			-- a mid-course jump pad for a big boost
			plat.Material = Enum.Material.Neon
			plat.Color = Color3.fromRGB(255, 90, 200)
			plat:SetAttribute("Power", 70)
			CollectionService:AddTag(plat, "JumpPad")
		end
	end
	local finish = L.Part({
		Name = "ParkourFinish",
		Size = Vector3.new(9, 1, 9),
		CFrame = HUB * CFrame.new(FINISH_POS - Vector3.new(0, 0.5, 0)),
		Color = Color3.fromRGB(255, 215, 60),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	-- trophy on top
	L.Part({
		Name = "Trophy",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.4, 2.4, 2.4),
		CFrame = HUB * CFrame.new(FINISH_POS + Vector3.new(-3, 2.2, -3)),
		Color = Color3.fromRGB(255, 215, 60),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = parent,
	})
	-- fastest board facing the plaza
	local boardPart = L.Part({
		Name = "ParkourBoard",
		Size = Vector3.new(12, 7, 0.4),
		CFrame = HUB * CFrame.new(FINISH_POS + Vector3.new(-4, 4.5, 0)) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(30, 30, 50),
		CanCollide = false,
		Parent = parent,
	})
	local gui = Create("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		Parent = boardPart,
	})
	boardLabel = Create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 30,
		TextColor3 = Color3.fromRGB(255, 220, 90),
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		Parent = gui,
	})
	refreshBoard()

	startPad.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player or not inHub(player) then
			return
		end
		local now = os.clock()
		if runs[player] and now - runs[player] < 1.5 then
			return -- still standing on the pad
		end
		runs[player] = now
		Net.fire(player, "HubEvent", "ParkourStart", {})
	end)
	finish.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if player then
			finishRun(player)
		end
	end)
end

local function buildJumpPads(parent: Instance)
	local L = services.LayoutBuilder
	for _, pos in { Vector3.new(40, 0, 22), Vector3.new(14, 0, 22) } do
		local pad = L.Part({
			Name = "JumpPad",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, 7, 7),
			CFrame = HUB * CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 90, 200),
			Material = Enum.Material.Neon,
			Parent = parent,
		})
		pad:SetAttribute("Power", HubFunConfig.JumpPadPower)
		CollectionService:AddTag(pad, "JumpPad")
		L.Sign({
			text = "BOING!",
			pos = pos + Vector3.new(0, 0.6, 4.2),
			size = Vector3.new(5, 0.8, 0.2),
			color = Color3.fromRGB(255, 160, 230),
		}, HUB, parent)
	end
end

local function buildDanceFloor(parent: Instance)
	local L = services.LayoutBuilder
	local center = Vector3.new(-44, 0, 26)
	for x = -2, 1 do
		for z = -2, 1 do
			local tile = L.Part({
				Name = "DanceTile",
				Size = Vector3.new(2.9, 0.2, 2.9),
				CFrame = HUB * CFrame.new(center + Vector3.new(x * 3 + 1.5, 0.1, z * 3 + 1.5)),
				Color = Color3.fromRGB(80, 60, 120),
				Material = Enum.Material.Neon,
				Parent = parent,
			})
			CollectionService:AddTag(tile, "DanceTile")
		end
	end
	L.Sign({
		text = "DANCE FLOOR — type /e dance",
		pos = center + Vector3.new(0, 7, -7),
		size = Vector3.new(14, 1.8, 0.4),
		color = Color3.fromRGB(255, 160, 230),
	}, HUB, parent)
end

local function practice(player: Player, station: any)
	if practicing[player] or not inHub(player) then
		return
	end
	local p = profileOf(player)
	if not p then
		return
	end
	local cfg = (HeistConfig.Objectives :: any)[station.objective]
	practicing[player] = true
	local started = os.clock()
	services.ObjectiveService:StartChallenge(player, station.kind, cfg.options, function(ok: boolean, reason: string)
		practicing[player] = nil
		if not player.Parent then
			return
		end
		if not ok then
			if reason ~= "cancelled" and reason ~= "gave up" then
				services.HeistService:Toast(player, "Missed it — that's what practice is for! Try again.")
			end
			return
		end
		local seconds = math.floor((os.clock() - started) * 10 + 0.5) / 10
		local newBest = HubFun.recordPractice(p.hubFun, station.kind, seconds)
		services.DataService:Changed(player)
		services.HeistService:Toast(
			player,
			string.format(
				"%s in %.1f s%s",
				station.name,
				seconds,
				if newBest then " — NEW BEST!" else string.format(" (best %.1f s)", p.hubFun.practice[station.kind])
			),
			GOOD
		)
	end)
end

local function buildPracticeRange(parent: Instance)
	local L = services.LayoutBuilder
	L.Sign({
		text = "PRACTICE RANGE — no guards, no pressure",
		pos = Vector3.new(52, 7.5, 52),
		size = Vector3.new(20, 1.8, 0.4),
		color = Color3.fromRGB(140, 220, 255),
	}, HUB, parent)
	for i, station in HubFunConfig.Practice do
		local x = 40 + i * 6
		local stand = L.Part({
			Name = "PracticeStation",
			Size = Vector3.new(3, 4, 2),
			CFrame = HUB * CFrame.new(x, 2, 50),
			Color = ({ Color3.fromRGB(200, 150, 90), Color3.fromRGB(60, 200, 160), Color3.fromRGB(110, 115, 130) })[i],
			Material = Enum.Material.Metal,
			Parent = parent,
		})
		L.Sign({
			text = station.name,
			pos = Vector3.new(x, 4.8, 48.9),
			size = Vector3.new(5, 1, 0.2),
			color = Color3.new(1, 1, 1),
		}, HUB, parent)
		local prompt = L.Prompt(stand, "Practice", station.name, 0)
		prompt.MaxActivationDistance = 9
		prompt.Triggered:Connect(function(player)
			practice(player, station)
		end)
	end
end

--- Teleported into a heist mid-run? Drop the run.
function HubFunService:CancelRun(player: Player)
	if runs[player] then
		runs[player] = nil
		Net.fire(player, "HubEvent", "ParkourCancel", {})
	end
end

function HubFunService:Init(s)
	services = s
end

function HubFunService:Start()
	local model = Create("Model", { Name = "HubFun", Parent = workspace })
	buildCourse(model)
	buildJumpPads(model)
	buildDanceFloor(model)
	buildPracticeRange(model)
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		practicing[player] = nil
	end)
	-- a run that wanders off (fell, gave up, went to a heist) quietly ends after 3 minutes
	task.spawn(function()
		while true do
			task.wait(10)
			local now = os.clock()
			for player, started in runs do
				if now - started > 180 or not inHub(player) then
					HubFunService:CancelRun(player)
				end
			end
		end
	end)
end

return HubFunService
