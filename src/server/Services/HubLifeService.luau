--!strict
--[[
	HubLifeService — makes the Hub feel alive (Config/HubFun).

	  * News ticker under the big LOOT LEGENDS sign: real things that just happened in this
	    server (escapes, busts, records) mixed with today's modifier, Hot Target, the Big Score
	    and the Golden Train countdown. The text lives in ReplicatedStorage.HubNews; each client
	    scrolls it (HubController).
	  * Officer Snooze naps on a bench. Poke him (E) and he wakes up grumbling.
	  * Biscuit the dog wanders the plaza. Pet him (E).
	  * Two tourists stroll about, chatting rumours — some made up, some about real events.
	NPCs use the guard rigs (GuardService.BuildRig) but have no AI: they only walk and talk.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local TimeKeys = require(Shared.Util.TimeKeys)
local HubFun = require(Shared.Logic.HubFun)
local HubFunConfig = require(Shared.Config.HubFun)
local GuardsConfig = require(Shared.Config.Guards)
local Targets = require(Shared.Config.Targets)
local Modifiers = require(Shared.Config.Modifiers)
local DailyRoll = require(Shared.Logic.DailyRoll)

local HubLifeService = {} :: any
local services: any

local HUB = CFrame.new(0, 200, 0)
local recent: { string } = {}
local newsValue: StringValue

-- walkable spots for wandering NPCs (a graph that avoids the fountain, vans and boards)
local SPOTS: { Vector3 } = {
	Vector3.new(13, 0, 6), -- 1
	Vector3.new(9, 0, 15), -- 2
	Vector3.new(0, 0, 19), -- 3
	Vector3.new(-9, 0, 15), -- 4
	Vector3.new(-13, 0, 6), -- 5
	Vector3.new(0, 0, 25), -- 6
	Vector3.new(-7, 0, 38), -- 7
	Vector3.new(7, 0, 38), -- 8
	Vector3.new(22, 0, 14), -- 9
	Vector3.new(30, 0, 16), -- 10
	Vector3.new(-22, 0, 14), -- 11
	Vector3.new(-32, 0, 16), -- 12
}
local LINKS: { { number } } = {
	{ 2 },
	{ 1, 3, 9 },
	{ 2, 4, 6 },
	{ 3, 5, 11 },
	{ 4 },
	{ 3, 7, 8 },
	{ 6, 8 },
	{ 6, 7 },
	{ 2, 10 },
	{ 9 },
	{ 4, 12 },
	{ 11 },
}

--- Add something that just happened to the ticker (newest first).
function HubLifeService:News(text: string)
	table.insert(recent, 1, text)
	while #recent > HubFunConfig.NewsKeep do
		table.remove(recent)
	end
end

--- A heist ended for a player: one line for the ticker.
function HubLifeService:HeistNews(player: Player, targetName: string, escaped: boolean, cash: number)
	if escaped and cash > 0 then
		self:News(string.format("%s escaped the %s with $%d!", player.DisplayName, targetName, math.floor(cash)))
	elseif not escaped then
		self:News(string.format("%s got BUSTED at the %s!", player.DisplayName, targetName))
	end
end

local function dynamicLines(): { string }
	local now = os.time()
	local out = {}
	local m = Modifiers.ById[DailyRoll.modifierForDay(
		TimeKeys.dayNumber(now),
		services.LiveOpsService:Config().ModifierOverrides
	)]
	if m then
		table.insert(out, "Today: " .. m.name .. " — " .. m.description)
	end
	local hot = services.DailyService:HotTarget(now)
	if hot then
		table.insert(out, "🔥 Hot Target: " .. Targets.ById[hot].displayName .. " pays double today")
	end
	local train = services.LiveOpsService:Phase("GoldenTrain", now)
	if train then
		table.insert(
			out,
			if train.active
				then "🚂 The GOLDEN TRAIN is in the station right now!"
				else "🚂 Golden Train in " .. TimeKeys.formatDuration(train.startsIn)
		)
	end
	local season = services.SeasonService:State(nil :: any)
	if season.active and season.endsIn > 0 then
		table.insert(out, "🦊 Season 1: " .. season.name .. " ends in " .. TimeKeys.formatDuration(season.endsIn))
	elseif not season.active and season.startsIn > 0 then
		table.insert(out, "🦊 Season 1: " .. season.name .. " starts in " .. TimeKeys.formatDuration(season.startsIn))
	end
	local big = services.WeeklyService:BigScore()
	if big then
		table.insert(out, "⭐ This week's Big Score: " .. big.name)
	end
	return out
end

local function refreshTicker()
	local lines = table.clone(recent)
	for _, l in dynamicLines() do
		table.insert(lines, l)
	end
	newsValue.Value = HubFun.tickerText(lines)
end

local function buildTicker()
	local L = services.LayoutBuilder
	local part = L.Part({
		Name = "NewsTicker",
		Size = Vector3.new(44, 2.4, 0.5),
		CFrame = HUB * CFrame.new(0, 16.4, -49.6),
		Color = Color3.fromRGB(20, 20, 30),
		CanCollide = false,
		Parent = workspace:FindFirstChild("HubFun") or workspace,
	})
	local gui = Create("SurfaceGui", {
		Name = "TickerGui",
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		Parent = part,
	})
	local clip = Create("Frame", {
		Name = "Clip",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = gui,
	})
	Create("TextLabel", {
		Name = "Ticker",
		Size = UDim2.new(0, 4000, 1, 0),
		Position = UDim2.fromScale(1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 52,
		TextColor3 = Color3.fromRGB(255, 220, 90),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = clip,
	})
	part:AddTag("NewsTicker")
end

-- ── NPCs ────────────────────────────────────────────────────────────────

local function bubble(head: BasePart): TextLabel
	local gui = Create("BillboardGui", {
		Name = "Bubble",
		Size = UDim2.fromOffset(240, 60),
		StudsOffset = Vector3.new(0, 3, 0),
		MaxDistance = 60,
		Parent = head,
	})
	return Create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(30, 30, 40),
		TextStrokeColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0,
		Text = "",
		Parent = gui,
	})
end

local function say(label: TextLabel, text: string, seconds: number?, after: string?)
	label.Text = text
	local token = ((label:GetAttribute("Token") :: number?) or 0) + 1
	label:SetAttribute("Token", token)
	task.delay(seconds or 4, function()
		if label:GetAttribute("Token") == token then
			label.Text = after or ""
		end
	end)
end

local function spawnSnooze(parent: Instance)
	local L = services.LayoutBuilder
	local benchPos = Vector3.new(-44, 0, 44)
	L.Part({
		Name = "Bench",
		Size = Vector3.new(6, 1.6, 2),
		CFrame = HUB * CFrame.new(benchPos + Vector3.new(0, 0.8, 0)),
		Color = Color3.fromRGB(110, 80, 55),
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	local cf = HUB * CFrame.new(benchPos + Vector3.new(0, 0, -2)) * CFrame.Angles(0, math.rad(180), math.rad(8))
	local model, root, _, head = services.GuardService.BuildRig(GuardsConfig.Snooze, cf)
	model.Name = "NappingSnooze"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	model.Parent = parent
	local label = bubble(head)
	label.Text = "Zzz..."
	local prompt = L.Prompt(root, "Poke", "Officer Snooze", 0)
	prompt.MaxActivationDistance = 9
	prompt.Triggered:Connect(function()
		local lines = HubFunConfig.SnoozeLines
		say(label, lines[math.random(1, #lines)], 4, "Zzz...")
	end)
end

type Walker = { model: Model, humanoid: Humanoid, label: TextLabel, at: number, kind: string }

local function spawnWalker(parent: Instance, def: any, start: number, kind: string): Walker
	local model, root, humanoid, head = services.GuardService.BuildRig(def, HUB * CFrame.new(SPOTS[start]))
	model.Name = def.displayName
	model.Parent = parent
	root:SetNetworkOwner(nil)
	local w: Walker = { model = model, humanoid = humanoid, label = bubble(head), at = start, kind = kind }
	return w
end

local function chatterLine(): string
	if #recent > 0 and math.random() < 0.5 then
		return "Did you hear? " .. recent[math.random(1, math.min(3, #recent))]
	end
	local lines = HubFunConfig.Chatter
	return lines[math.random(1, #lines)]
end

local function walkLoop(w: Walker)
	while w.model.Parent do
		local links = LINKS[w.at]
		local nextSpot = links[math.random(1, #links)]
		w.humanoid:MoveTo((HUB * CFrame.new(SPOTS[nextSpot])).Position)
		local reached = false
		local conn = w.humanoid.MoveToFinished:Connect(function()
			reached = true
		end)
		local t0 = os.clock()
		while not reached and os.clock() - t0 < 8 do
			task.wait(0.2)
		end
		conn:Disconnect()
		w.at = nextSpot
		-- stop for a moment; sometimes say something
		if math.random() < (if w.kind == "dog" then 0.25 else 0.4) then
			if w.kind == "dog" then
				local lines = HubFunConfig.BiscuitLines
				say(w.label, lines[math.random(1, #lines)], 2.5)
			else
				say(w.label, chatterLine(), 5)
			end
		end
		task.wait(math.random(15, 50) / 10)
	end
end

local function spawnWalkers(parent: Instance)
	local L = services.LayoutBuilder
	local dog = spawnWalker(parent, GuardsConfig.Biscuit, 3, "dog")
	local pet = L.Prompt(dog.model.PrimaryPart :: BasePart, "Pet", "Biscuit", 0)
	pet.MaxActivationDistance = 8
	pet.Triggered:Connect(function()
		say(dog.label, "♥ ♥ ♥", 2.5)
	end)
	task.spawn(walkLoop, dog)
	local tourists = {
		{ color = Color3.fromRGB(240, 120, 160), start = 7 },
		{ color = Color3.fromRGB(110, 190, 120), start = 10 },
	}
	for _, t in tourists do
		local def = table.clone(GuardsConfig.Snooze) :: any
		def.id = "Tourist"
		def.displayName = "Tourist"
		def.color = t.color
		def.walkSpeed = 6
		def.civilian = true
		task.spawn(walkLoop, spawnWalker(parent, def, t.start, "tourist"))
	end
end

function HubLifeService:Init(s)
	services = s
	newsValue = Instance.new("StringValue")
	newsValue.Name = "HubNews"
	newsValue.Value = "Welcome to Loot Legends!"
	newsValue.Parent = ReplicatedStorage
end

function HubLifeService:Start()
	local folder = Create("Model", { Name = "HubLife", Parent = workspace })
	buildTicker()
	spawnSnooze(folder)
	spawnWalkers(folder)
	task.spawn(function()
		task.wait(3)
		while true do
			pcall(refreshTicker)
			task.wait(HubFunConfig.NewsEverySeconds)
		end
	end)
end

return HubLifeService
