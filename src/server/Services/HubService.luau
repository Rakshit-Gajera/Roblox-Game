--!strict
--[[
	HubService — the plaza players return to between heists (prompt §6).

	  * A getaway van for every target. Walk up and press E to start that heist.
	    Locked targets show the rank they need; future targets say "COMING SOON".
	  * Update board: what's new + a countdown to the next update (Config/LiveOps.UpdateBoard).
	  * Daily board: today's modifier and when the next one starts (same in every server).
	  * Shop kiosk: opens the shop.
	Later milestones add Hall of Fame statues, leaderboards, the codes terminal, the hideout
	portal and live-event clocks here (M6–M8). Parties and quick-match pads arrive in M5.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local TimeKeys = require(Shared.Util.TimeKeys)
local Targets = require(Shared.Config.Targets)
local LiveOps = require(Shared.Config.LiveOps)
local Modifiers = require(Shared.Config.Modifiers)
local DailyRoll = require(Shared.Logic.DailyRoll)
local Net = require(script.Parent.Parent.Net)

local HubService = {} :: any
local services: any

local ORIGIN = CFrame.new(0, 200, 0)
local spawnCf = ORIGIN * CFrame.new(0, 3, 30)

local pads: { { targetId: string, position: Vector3 } } = {}
local updateCountdown: TextLabel
local dailyText: TextLabel
local dailyCountdown: TextLabel

function HubService:SpawnCFrame(): CFrame
	return spawnCf
end

--- Quick-match pads (one per enabled target), used by PartyService.
function HubService:Pads(): { { targetId: string, position: Vector3 } }
	return pads
end

-- A board with a SurfaceGui facing +z (towards the players). Returns the gui to fill.
local function board(L: any, parent: Instance, cf: CFrame, size: Vector3, color: Color3): SurfaceGui
	local p = L.Part({ Name = "Board", Size = size, CFrame = cf, Color = color, Parent = parent })
	local bottom = cf.Position.Y - size.Y / 2
	local floorY = ORIGIN.Position.Y
	L.Part({
		Name = "Post",
		Size = Vector3.new(0.6, bottom - floorY, 0.6),
		CFrame = CFrame.new(cf.Position.X, (bottom + floorY) / 2, cf.Position.Z),
		Color = Color3.fromRGB(60, 60, 70),
		Parent = parent,
	})
	return Create("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 30,
		Parent = p,
	}, {
		Create("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		Create(
			"UIPadding",
			{ PaddingTop = UDim.new(0, 12), PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }
		),
	})
end

local function line(parent: Instance, text: string, size: number, color: Color3?, order: number): TextLabel
	return Create("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, size + 8),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = size,
		TextWrapped = true,
		TextColor3 = color or Color3.new(1, 1, 1),
		Text = text,
		Parent = parent,
	})
end

function HubService:Build()
	local L = services.LayoutBuilder
	local hub = Create("Model", { Name = "Hub" })
	local o = ORIGIN

	-- plaza: checkered tiles, a fountain, low invisible walls so nobody falls off
	L.Part({
		Name = "Plaza",
		Size = Vector3.new(130, 2, 110),
		CFrame = o * CFrame.new(0, -1, 0),
		Color = Color3.fromRGB(240, 220, 180),
		Material = Enum.Material.Pavement,
		Parent = hub,
	})
	for x = -2, 2 do
		for z = -2, 2 do
			if (x + z) % 2 == 0 then
				L.Part({
					Name = "Tile",
					Size = Vector3.new(12, 0.1, 12),
					CFrame = o * CFrame.new(x * 12, 0.05, z * 12 + 6),
					Color = Color3.fromRGB(255, 200, 120),
					CanCollide = false,
					Parent = hub,
				})
			end
		end
	end
	L.Part({
		Name = "Fountain",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.5, 14, 14),
		CFrame = o * CFrame.new(0, 0.75, 6) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(120, 180, 230),
		Material = Enum.Material.Marble,
		Parent = hub,
	})
	L.Part({
		Name = "FountainTop",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(4, 4, 4),
		CFrame = o * CFrame.new(0, 3, 6),
		Color = Color3.fromRGB(255, 215, 60),
		Material = Enum.Material.Neon,
		Parent = hub,
	})
	for _, w in { { 0, -55, 130, 1 }, { 0, 55, 130, 1 }, { -65, 0, 1, 110 }, { 65, 0, 1, 110 } } do
		L.Part({
			Name = "Edge",
			Size = Vector3.new(w[3], 90, w[4]), -- tall: jump pads and the Rooftop Run can't fling you out
			CFrame = o * CFrame.new(w[1], 45, w[2]),
			Transparency = 1,
			Parent = hub,
		})
	end
	Create("SpawnLocation", {
		Name = "HubSpawn",
		Anchored = true,
		Size = Vector3.new(8, 1, 8),
		CFrame = o * CFrame.new(0, 0.5, 30),
		Color = Color3.fromRGB(255, 140, 60),
		Duration = 0,
		Neutral = true,
		Parent = hub,
	})
	L.Sign({
		text = "LOOT LEGENDS",
		pos = Vector3.new(0, 22, -50),
		size = Vector3.new(44, 8, 0.6),
		color = Color3.fromRGB(255, 220, 70),
	}, o, hub)

	-- a getaway van per target, in a row along the back of the plaza, facing the spawn
	local list = {}
	for _, t in Targets.List do
		if not t.eventOnly then -- event targets (Golden Train) get their own van from LiveEventService
			table.insert(list, t)
		end
	end
	local spacing = 18
	local startX = -spacing * (#list - 1) / 2
	for i, target in list do
		local x = startX + (i - 1) * spacing
		local vanCf = o * CFrame.new(x, 0, -34) * CFrame.Angles(0, math.rad(180), 0)
		local vanModel, vanMain = L.Van(vanCf, hub)
		vanModel.Name = "Van_" .. target.id
		L.Part({
			Name = "Pad",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 12, 12),
			CFrame = o * CFrame.new(x, 0.15, -20) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if target.enabled then Color3.fromRGB(90, 220, 120) else Color3.fromRGB(150, 150, 160),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = hub,
		})
		if target.enabled then
			table.insert(pads, { targetId = target.id, position = (o * CFrame.new(x, 0, -20)).Position })
			L.Sign({
				text = "QUICK MATCH — stand here",
				pos = Vector3.new(x, 0.4, -13.5),
				size = Vector3.new(10, 0.6, 0.2),
				color = Color3.fromRGB(140, 255, 160),
			}, o, hub)
		end
		local status = if not target.enabled
			then "COMING SOON"
			elseif target.season then string.format("SEASON 1 ONLY · Rank %d+", target.requiredRank)
			elseif target.requiredRank > 1 then "Rank " .. target.requiredRank .. "+"
			else "Start here!"
		L.Sign({
			text = string.upper(target.displayName),
			pos = Vector3.new(x, 13, -34),
			size = Vector3.new(18, 3, 0.4),
			color = Color3.fromRGB(255, 255, 255),
		}, o, hub)
		L.Sign({
			text = status,
			pos = Vector3.new(x, 10.6, -34),
			size = Vector3.new(14, 1.6, 0.4),
			color = if target.enabled then Color3.fromRGB(140, 255, 160) else Color3.fromRGB(200, 200, 210),
		}, o, hub)
		local prompt =
			L.Prompt(vanMain, if target.enabled then "Start heist" else "Coming soon", target.displayName, 0.4)
		prompt.MaxActivationDistance = 16
		prompt.Triggered:Connect(function(player)
			if not target.enabled then
				return services.HeistService:Toast(player, target.displayName .. " opens in a future update!")
			end
			services.HeistService:StartFromHub(player, target.id)
		end)
	end

	-- update board (west) and daily board (east), both facing the middle
	local updateGui = board(
		L,
		hub,
		o * CFrame.new(-44, 9, 4) * CFrame.Angles(0, math.rad(90), 0),
		Vector3.new(22, 12, 0.6),
		Color3.fromRGB(50, 40, 80)
	)
	local u = LiveOps.UpdateBoard
	line(updateGui, "WHAT'S NEW: " .. string.upper(u.title), 34, Color3.fromRGB(255, 220, 70), 1)
	for i, text in u.lines do
		line(updateGui, "• " .. text, 24, nil, i + 1)
	end
	updateCountdown = line(updateGui, "", 28, Color3.fromRGB(140, 220, 255), 99)

	local dailyGui = board(
		L,
		hub,
		o * CFrame.new(44, 9, 4) * CFrame.Angles(0, math.rad(-90), 0),
		Vector3.new(22, 12, 0.6),
		Color3.fromRGB(40, 70, 80)
	)
	line(dailyGui, "TODAY'S MODIFIER", 34, Color3.fromRGB(255, 200, 90), 1)
	dailyText = line(dailyGui, "", 28, nil, 2)
	dailyCountdown = line(dailyGui, "", 24, Color3.fromRGB(180, 230, 255), 3)
	line(dailyGui, "Same for everyone, everywhere. Changes at 00:00 UTC.", 20, Color3.fromRGB(200, 200, 210), 4)

	-- shop kiosk (south-east)
	local kiosk = L.Part({
		Name = "ShopKiosk",
		Size = Vector3.new(8, 7, 4),
		CFrame = o * CFrame.new(26, 3.5, 32),
		Color = Color3.fromRGB(255, 140, 60),
		Parent = hub,
	})
	L.Sign({
		text = "SHOP",
		pos = Vector3.new(26, 9, 32),
		size = Vector3.new(8, 2.5, 0.4),
		color = Color3.fromRGB(255, 255, 255),
	}, o, hub)
	local shopPrompt = L.Prompt(kiosk, "Open shop", "Upgrades & gadgets", 0)
	shopPrompt.MaxActivationDistance = 12
	shopPrompt.Triggered:Connect(function(player)
		Net.fire(player, "OpenUI", "Shop")
	end)

	-- codes terminal (next to the shop)
	local terminal = L.Part({
		Name = "CodesTerminal",
		Size = Vector3.new(3, 5, 2),
		CFrame = o * CFrame.new(36, 2.5, 32),
		Color = Color3.fromRGB(60, 200, 160),
		Parent = hub,
	})
	L.Sign(
		{ text = "CODES", pos = Vector3.new(36, 6.2, 32), size = Vector3.new(4, 1.4, 0.4), color = Color3.new(1, 1, 1) },
		o,
		hub
	)
	local codesPrompt = L.Prompt(terminal, "Enter a code", "Codes terminal", 0)
	codesPrompt.MaxActivationDistance = 10
	codesPrompt.Triggered:Connect(function(player)
		Net.fire(player, "OpenUI", "Codes")
	end)

	-- hideout portal (south-west): opens Daily, Contracts, Hideout and Crew
	local portal = L.Part({
		Name = "HideoutPortal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 10, 10),
		CFrame = o * CFrame.new(-26, 5, 32) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(150, 90, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Parent = hub,
	})
	L.Sign({
		text = "HIDEOUT & DAILY",
		pos = Vector3.new(-26, 11.5, 32),
		size = Vector3.new(12, 2.2, 0.4),
		color = Color3.fromRGB(220, 190, 255),
	}, o, hub)
	local portalPrompt = L.Prompt(portal, "Enter", "Hideout, daily rewards & crew", 0)
	portalPrompt.MaxActivationDistance = 12
	portalPrompt.Triggered:Connect(function(player)
		Net.fire(player, "OpenUI", "HubMenu")
	end)

	-- lights so the plaza glows at dusk
	for _, pos in { Vector3.new(-30, 14, 20), Vector3.new(30, 14, 20), Vector3.new(0, 14, -20) } do
		local lamp = L.Part({
			Name = "Lamp",
			Size = Vector3.new(1, 0.5, 1),
			CFrame = o * CFrame.new(pos),
			Color = Color3.fromRGB(255, 240, 200),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = hub,
		})
		Create("PointLight", { Range = 40, Brightness = 1.5, Color = Color3.fromRGB(255, 235, 200), Parent = lamp })
	end

	hub.Parent = Workspace
end

-- Boards that count down: refreshed once a second (server time, same in every server).
local function refreshBoards()
	local now = os.time()
	local nextUpdate = TimeKeys.parseUtc(services.LiveOpsService:Config().UpdateBoard.nextUpdate)
	if nextUpdate and nextUpdate > now then
		updateCountdown.Text = "Next update in " .. TimeKeys.formatDuration(nextUpdate - now)
	else
		updateCountdown.Text = "Fresh update out now!"
	end
	local day = TimeKeys.dayNumber(now)
	local m = Modifiers.ById[DailyRoll.modifierForDay(day, services.LiveOpsService:Config().ModifierOverrides)]
	dailyText.Text = if m
		then string.format("%s — %s (cash ×%.2f)", m.name, m.description, m.cashMultiplier)
		else "?"
	local hot = services.DailyService:HotTarget(now)
	local hotName = if hot then Targets.ById[hot].displayName else "?"
	dailyCountdown.Text = "🔥 Hot Target: "
		.. hotName
		.. " (×2)  ·  New day in "
		.. TimeKeys.formatDuration(TimeKeys.nextDayReset(now) - now)
end

function HubService:Init(s)
	services = s
end

function HubService:Start()
	self:Build()
	task.spawn(function()
		while true do
			pcall(refreshBoards)
			task.wait(1)
		end
	end)
end

return HubService
