--!strict
--[[
	LiveEventService — Hub live events on a fixed UTC clock (prompt §9, M8).

	  * Armored Truck (every 15 min, 60 s): a truck parks by the fountain and spills cash bags.
	    Anyone in the Hub grabs up to `perPlayer` bags per truck (saved, so server-hopping can't
	    farm it). Bags pay more at higher ranks.
	  * Golden Train (every 2 h, 10 min): a golden van opens in the Hub — a co-op event heist
	    (Layouts/GoldenTrain) that can't be reached any other way.
	  * Live board: countdowns for both, active boosts (weekend XP...) and this week's Big Score.
	The clock is pure (Logic/LiveClock) so every server shows the same times.
	In Studio, LiveOps.StudioDemo runs a short demo clock instead.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local LiveClock = require(Shared.Logic.LiveClock)
local Targets = require(Shared.Config.Targets)

local LiveEventService = {} :: any
local services: any

local HUB = CFrame.new(0, 200, 0)
local TRUCK_CF = HUB * CFrame.new(0, 0, -8) * CFrame.Angles(0, math.rad(90), 0)
local GOLD = Color3.fromRGB(255, 205, 60)

local truckCycle = -1
local truckModel: Model? = nil
local bags: { BasePart } = {}
local trainCycle = -1
local trainWarned = -1

local boardLines: { [string]: TextLabel } = {}
local trainSign: TextLabel? = nil
local trainPrompt: ProximityPrompt? = nil
local trainVanParts: { BasePart } = {}

--- Is an event-only target open right now? (Golden Train → only during its window)
function LiveEventService:IsTargetOpen(targetId: string): boolean
	if targetId == "GoldenTrain" then
		local phase = services.LiveOpsService:Phase("GoldenTrain")
		return phase ~= nil and phase.active
	end
	return false
end

--- Countdowns for the client (Weekly tab).
function LiveEventService:Clocks(): { [string]: any }
	local out = {}
	for _, name in { "ArmoredTruck", "GoldenTrain" } do
		local phase = services.LiveOpsService:Phase(name)
		if phase then
			out[name] = { active = phase.active, endsIn = phase.endsIn, startsIn = phase.startsIn }
		end
	end
	return out
end

-- ── armored truck ───────────────────────────────────────────────────────

local function clearTruck()
	for _, bag in bags do
		bag:Destroy()
	end
	table.clear(bags)
	if truckModel then
		truckModel:Destroy()
		truckModel = nil
	end
end

local function grabBag(player: Player, bag: BasePart, cycle: number)
	if not bag.Parent or cycle ~= truckCycle then
		return
	end
	if services.HeistService:GetHeistOf(player) then
		return
	end
	local p = services.DataService:Get(player)
	if not p then
		return
	end
	local def = services.LiveOpsService:Config().LiveEvents.ArmoredTruck
	local left = LiveClock.truckGrabsLeft(def, p.truckGrabs, cycle)
	if left <= 0 then
		return services.HeistService:Toast(player, "Your hands are full! Save some bags for the others.")
	end
	if p.truckGrabs.cycle ~= cycle then
		p.truckGrabs.cycle = cycle
		p.truckGrabs.count = 0
		services.WeeklyService:Apply(player, { liveEvents = 1 })
		services.TelemetryService:Custom(player, "LiveEvent", 1, { "ArmoredTruck" })
	end
	p.truckGrabs.count += 1
	bag:Destroy()
	local i = table.find(bags, bag)
	if i then
		table.remove(bags, i)
	end
	local cash = LiveClock.truckBagCash(def, p.rank)
	services.EconomyService:AddCash(player, cash, "LiveEvent", "ArmoredTruck")
	services.HeistService:Toast(
		player,
		string.format("+%s cash bag! (%d/%d)", Format.cash(cash), p.truckGrabs.count, def.perPlayer),
		GOLD
	)
	services.DataService:Changed(player)
end

local function spawnTruck(cycle: number)
	clearTruck()
	local L = services.LayoutBuilder
	local model = Create("Model", { Name = "ArmoredTruck", Parent = workspace })
	local steel = Color3.fromRGB(95, 105, 115)
	L.Part({
		Name = "Body",
		Size = Vector3.new(8, 7, 12),
		CFrame = TRUCK_CF * CFrame.new(0, 4.5, 2),
		Color = steel,
		Parent = model,
	})
	L.Part({
		Name = "Cab",
		Size = Vector3.new(8, 5, 4),
		CFrame = TRUCK_CF * CFrame.new(0, 3.5, -6),
		Color = steel,
		Parent = model,
	})
	L.Part({
		Name = "Stripe",
		Size = Vector3.new(8.1, 1, 12.1),
		CFrame = TRUCK_CF * CFrame.new(0, 5, 2),
		Color = GOLD,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})
	for _, x in { -4.2, 4.2 } do
		for _, z in { -5.5, 5 } do
			L.Part({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.2, 3, 3),
				CFrame = TRUCK_CF * CFrame.new(x, 1.5, z),
				Color = Color3.fromRGB(30, 30, 30),
				Parent = model,
			})
		end
	end
	L.Sign({
		text = "💰 GRAB THE BAGS! 💰",
		pos = Vector3.new(0, 10.5, -8),
		size = Vector3.new(16, 2.4, 0.4),
		color = GOLD,
	}, HUB, model)
	truckModel = model

	local def = services.LiveOpsService:Config().LiveEvents.ArmoredTruck
	local rng = Random.new(cycle)
	for _ = 1, def.bags do
		local x, z
		repeat
			x = rng:NextNumber(-22, 22)
			z = rng:NextNumber(-17, -1)
		until not (math.abs(x) < 10 and z > -14 and z < -2) and not (math.abs(x) < 8 and z > -2)
		local bag = L.Part({
			Name = "CashBag",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.2, 2.2, 2.2),
			CFrame = HUB * CFrame.new(x, 1.1, z),
			Color = Color3.fromRGB(80, 170, 90),
			Material = Enum.Material.Fabric,
			Parent = model,
		})
		Create("BillboardGui", {
			Size = UDim2.fromOffset(40, 40),
			StudsOffset = Vector3.new(0, 2, 0),
			AlwaysOnTop = true,
			MaxDistance = 70,
			Parent = bag,
		}, {
			Create("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextScaled = true,
				TextColor3 = GOLD,
				TextStrokeTransparency = 0.2,
				Text = "$",
			}),
		})
		local prompt = L.Prompt(bag, "Grab", "Cash bag", 0.3)
		prompt.MaxActivationDistance = 9
		prompt.Triggered:Connect(function(player)
			grabBag(player, bag, cycle)
		end)
		table.insert(bags, bag)
	end
	services.AnnouncementService:Server("🚚 ARMORED TRUCK in the Hub! Grab the cash bags — 60 seconds!", GOLD)
end

-- ── golden train van ────────────────────────────────────────────────────

local function buildTrainVan()
	local L = services.LayoutBuilder
	local model = Create("Model", { Name = "GoldenTrainVan", Parent = workspace })
	local vanModel, vanMain = L.Van(HUB * CFrame.new(-28, 0, 4) * CFrame.Angles(0, math.rad(-90), 0), model)
	for _, d in vanModel:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Wheel" and d.Name ~= "Windshield" then
			table.insert(trainVanParts, d)
		end
	end
	if vanModel:IsA("BasePart") then
		table.insert(trainVanParts, vanModel :: any)
	end
	local signPart = L.Part({
		Name = "TrainSign",
		Size = Vector3.new(16, 3.4, 0.4),
		CFrame = HUB * CFrame.new(-28, 12.5, 4) * CFrame.Angles(0, math.rad(-90), 0),
		Color = Color3.fromRGB(60, 40, 10),
		CanCollide = false,
		Parent = model,
	})
	local gui = Create("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		Parent = signPart,
	})
	trainSign = Create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = GOLD,
		Text = "GOLDEN TRAIN",
		Parent = gui,
	})
	local target = Targets.ById.GoldenTrain
	local prompt = L.Prompt(vanMain, "Board the train", "Golden Train (rank " .. target.requiredRank .. "+)", 0.4)
	prompt.MaxActivationDistance = 16
	prompt.Triggered:Connect(function(player)
		if not LiveEventService:IsTargetOpen("GoldenTrain") then
			return services.HeistService:Toast(player, "The Golden Train isn't in the station right now.")
		end
		services.HeistService:StartFromHub(player, "GoldenTrain")
	end)
	trainPrompt = prompt
end

local function setTrainLook(open: boolean)
	for _, p in trainVanParts do
		p.Color = if open then GOLD else Color3.fromRGB(120, 115, 100)
		p.Material = if open then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	if trainPrompt then
		trainPrompt.Enabled = open
	end
end

-- ── live board ──────────────────────────────────────────────────────────

local function buildBoard()
	local L = services.LayoutBuilder
	local model = Create("Model", { Name = "LiveBoard", Parent = workspace })
	local p = L.Part({
		Name = "Board",
		Size = Vector3.new(20, 12, 0.6),
		CFrame = HUB * CFrame.new(52, 9, -16) * CFrame.Angles(0, math.rad(-90), 0),
		Color = Color3.fromRGB(60, 30, 40),
		Parent = model,
	})
	L.Part({
		Name = "Post",
		Size = Vector3.new(0.6, 3, 0.6),
		CFrame = HUB * CFrame.new(52, 1.5, -16),
		Color = Color3.fromRGB(60, 60, 70),
		Parent = model,
	})
	local gui = Create("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		Parent = p,
	}, {
		Create("UIListLayout", {
			Padding = UDim.new(0, 6),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Create(
			"UIPadding",
			{ PaddingTop = UDim.new(0, 12), PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }
		),
	})
	for i, key in { "title", "truck", "train", "bigScore", "boosts" } do
		boardLines[key] = Create("TextLabel", {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, if key == "title" then 44 else 64),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = if key == "title" then 36 else 26,
			TextWrapped = true,
			TextColor3 = if key == "title" then GOLD else Color3.new(1, 1, 1),
			Text = if key == "title" then "LIVE EVENTS" else "",
			Parent = gui,
		})
	end
end

local function step()
	local now = os.time()
	-- truck
	local truck = services.LiveOpsService:Phase("ArmoredTruck", now)
	if truck then
		if truck.active and truck.cycle ~= truckCycle then
			truckCycle = truck.cycle
			spawnTruck(truck.cycle)
		elseif not truck.active and truckModel then
			clearTruck()
		end
		boardLines.truck.Text = if truck.active
			then string.format("🚚 ARMORED TRUCK — NOW! %ds left", truck.endsIn)
			else "🚚 Armored Truck in " .. TimeKeys.formatClock(truck.startsIn)
		boardLines.truck.TextColor3 = if truck.active then GOLD else Color3.new(1, 1, 1)
	end
	-- train
	local train = services.LiveOpsService:Phase("GoldenTrain", now)
	if train then
		if train.active and train.cycle ~= trainCycle then
			trainCycle = train.cycle
			services.AnnouncementService:Server(
				"🚂 The GOLDEN TRAIN is in the station! Board the gold van (rank 3+).",
				GOLD
			)
		end
		if not train.active and train.startsIn <= 60 and trainWarned ~= train.cycle then
			trainWarned = train.cycle
			services.AnnouncementService:Server("🚂 The Golden Train arrives in 1 minute!", GOLD)
		end
		setTrainLook(train.active)
		local text = if train.active
			then "🚂 GOLDEN TRAIN — OPEN! " .. TimeKeys.formatClock(train.endsIn) .. " left"
			else "🚂 Golden Train in " .. TimeKeys.formatDuration(train.startsIn)
		boardLines.train.Text = text
		boardLines.train.TextColor3 = if train.active then GOLD else Color3.new(1, 1, 1)
		if trainSign then
			trainSign.Text = if train.active
				then "GOLDEN TRAIN — " .. TimeKeys.formatClock(train.endsIn)
				else "GOLDEN TRAIN in " .. TimeKeys.formatDuration(train.startsIn)
		end
	end
	-- Big Score and boosts
	local big = services.WeeklyService:BigScore()
	boardLines.bigScore.Text = if big then "⭐ This week's Big Score: " .. big.name else ""
	local boosts = services.LiveOpsService:Boosts(now)
	boardLines.boosts.Text = if #boosts.names > 0
		then "🎉 " .. table.concat(boosts.names, " · ")
		else "No boosts right now"
	boardLines.boosts.TextColor3 = if #boosts.names > 0
		then Color3.fromRGB(140, 255, 160)
		else Color3.fromRGB(190, 190, 200)
end

function LiveEventService:Init(s)
	services = s
end

function LiveEventService:Start()
	buildBoard()
	buildTrainVan()
	task.spawn(function()
		while true do
			local ok, err = pcall(function()
				step()
			end)
			if not ok then
				warn("[LiveEvents]", err)
			end
			task.wait(1)
		end
	end)
end

return LiveEventService
