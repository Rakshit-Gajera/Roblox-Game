--!strict
--[[
	FeedbackController — the "juice" (prompt §4.10). Everything here is cosmetic and local.

	  * Guard vision cones on the floor (from the guard's VisionRange / VisionAngle / State
	    attributes), clipped by walls with a few raycasts so they read honestly.
	  * Noise rings when someone sprints or a bag lands.
	  * Floating "+$120 Golden Gum" text, sparkle bursts, rarity call-outs.
	  * Big call-outs (ALARM!, BUSTED!, CLOSE CALL!) and camera shake.
	  * Sounds and music from Config/Sounds (empty IDs are skipped).
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Rarity = require(Shared.Config.Rarity)
local Sounds = require(Shared.Config.Sounds)

local FeedbackController = {} :: any
local controllers: any

local player = Players.LocalPlayer
local fxFolder: Folder
local music: { [string]: Sound } = {}
local currentMusic: string? = nil

-- ── sound ───────────────────────────────────────────────────────────────

function FeedbackController:Play(name: string)
	local def = (Sounds :: any)[name]
	if not def or def.id == "" then
		return
	end
	local s = Create("Sound", { SoundId = def.id, Volume = def.volume or 0.6, Parent = SoundService })
	s:Play()
	Debris:AddItem(s, 8)
end

local function setMusic(name: string?)
	if currentMusic == name then
		return
	end
	currentMusic = name
	for key, s in music do
		if key == name then
			s:Play()
		else
			s:Stop()
		end
	end
end

-- ── world effects ───────────────────────────────────────────────────────

local function floatText(pos: Vector3, text: string, color: Color3, big: boolean?)
	local att = Create("Attachment", { WorldPosition = pos + Vector3.new(0, 1.5, 0), Parent = Workspace.Terrain })
	local gui = Create("BillboardGui", {
		Adornee = att,
		Size = UDim2.fromOffset(if big then 320 else 240, if big then 60 else 44),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = att,
	})
	local label = Create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = color,
		TextStrokeTransparency = 0,
		Text = text,
		Parent = gui,
	})
	local info = TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(att, info, { WorldPosition = att.WorldPosition + Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.8), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(att, 1.5)
end

local function sparkle(pos: Vector3, color: Color3, count: number)
	local p = Create("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.new(pos),
		Parent = fxFolder,
	})
	local emitter = Create("ParticleEmitter", {
		Color = ColorSequence.new(color),
		LightEmission = 0.8,
		Size = NumberSequence.new(0.6, 0),
		Speed = NumberRange.new(8, 16),
		SpreadAngle = Vector2.new(180, 180),
		Lifetime = NumberRange.new(0.4, 0.8),
		Rate = 0,
		Parent = p,
	})
	emitter:Emit(count)
	Debris:AddItem(p, 1.5)
end

local function noiseRing(pos: Vector3, radius: number, color: Color3, heightAboveFloor: number)
	local ring = Create("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = color,
		Transparency = 0.45,
		Size = Vector3.new(0.15, 2, 2),
		-- a cylinder's axis is X, so tip it on its side to lie flat
		CFrame = CFrame.new(pos.X, pos.Y - heightAboveFloor + 0.1, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = fxFolder,
	})
	local info = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(0.15, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.8)
end

-- A puffy smoke cloud: a few grey balls that swell, then fade away.
local function smokeCloud(pos: Vector3, radius: number, duration: number)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		local offset = if i == 9 then Vector3.zero else Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 0.5
		local puff = Create("Part", {
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(200, 200, 210),
			Transparency = 0.25,
			Size = Vector3.new(2, 2, 2),
			CFrame = CFrame.new(pos + offset + Vector3.new(0, 1.5 + (i % 3), 0)),
			Parent = fxFolder,
		})
		local grow = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(puff, grow, { Size = Vector3.one * radius * 1.1 }):Play()
		TweenService
			:Create(puff, TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, duration - 1), {
				Transparency = 1,
			})
			:Play()
		Debris:AddItem(puff, duration + 0.2)
	end
end

-- ── vision cones ────────────────────────────────────────────────────────

local CONE_RAYS = 7 -- rays → CONE_RAYS-1 triangles → 2 wedges each
local CONE_COLORS: { [string]: { Color3 | number } } = {
	Patrol = { Color3.fromRGB(255, 240, 120), 0.72 },
	Return = { Color3.fromRGB(255, 240, 120), 0.72 },
	Suspicious = { Color3.fromRGB(255, 170, 40), 0.6 },
	Search = { Color3.fromRGB(255, 140, 30), 0.58 },
	Chase = { Color3.fromRGB(255, 50, 50), 0.5 },
}

type Cone = { wedges: { WedgePart }, params: RaycastParams }
local cones: { [Model]: Cone } = {}

local function newWedge(): WedgePart
	return Create("WedgePart", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.Neon,
		Transparency = 1,
		Size = Vector3.new(0.05, 1, 1),
		Parent = fxFolder,
	})
end

-- Draw a 3D triangle with two wedges (classic EgoMoose method).
local function drawTriangle(a: Vector3, b: Vector3, c: Vector3, w1: WedgePart, w2: WedgePart): boolean
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-4 or bc.Magnitude < 1e-4 then
		return false
	end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	w1.Size = Vector3.new(0.05, height, math.abs(ab:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	w2.Size = Vector3.new(0.05, height, math.abs(ac:Dot(back)))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
	return true
end

local function coneFor(model: Model): Cone
	local cone = cones[model]
	if cone then
		return cone
	end
	local wedges = {}
	for i = 1, (CONE_RAYS - 1) * 2 do
		wedges[i] = newWedge()
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local heistModel = model.Parent and model.Parent.Parent
	local blockers = {}
	if heistModel then
		for _, name in { "Geometry", "Interact" } do
			local f = heistModel:FindFirstChild(name)
			if f then
				table.insert(blockers, f)
			end
		end
	end
	params.FilterDescendantsInstances = blockers
	local created: Cone = { wedges = wedges, params = params }
	cones[model] = created
	return created
end

local function hideCone(cone: Cone)
	for _, w in cone.wedges do
		w.Transparency = 1
	end
end

local function updateCones()
	for model, cone in cones do
		if not model.Parent then
			for _, w in cone.wedges do
				w:Destroy()
			end
			cones[model] = nil
		end
	end
	for _, inst in CollectionService:GetTagged("VisionCone") do
		if not inst:IsA("Model") then
			continue
		end
		local model = inst :: Model
		local root = model.PrimaryPart
		local cone = coneFor(model)
		local state = model:GetAttribute("State") :: string?
		local style = state and CONE_COLORS[state]
		if not root or not style then
			hideCone(cone) -- dozing, munching, frozen: no cone = "safe to sneak past"
			continue
		end
		local range = (model:GetAttribute("VisionRange") :: number?) or 30
		local angle = (model:GetAttribute("VisionAngle") :: number?) or 80
		local origin = root.Position
		-- guards and cameras say how high above the floor they are, so the cone sits on the floor
		local drop = (model:GetAttribute("ConeDrop") :: number?) or 2.85
		local floor = Vector3.new(origin.X, origin.Y - drop, origin.Z)
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if look.Magnitude < 0.01 then
			hideCone(cone)
			continue
		end
		look = look.Unit
		local points = {}
		for i = 0, CONE_RAYS - 1 do
			local a = math.rad(-angle / 2 + angle * i / (CONE_RAYS - 1))
			local dir = CFrame.fromAxisAngle(Vector3.yAxis, a):VectorToWorldSpace(look)
			local hit = Workspace:Raycast(origin + Vector3.new(0, 1, 0), dir * range, cone.params)
			local len = if hit then (hit.Position - (origin + Vector3.new(0, 1, 0))).Magnitude else range
			table.insert(points, floor + dir * len)
		end
		local color = style[1] :: Color3
		local transparency = style[2] :: number
		for i = 1, CONE_RAYS - 1 do
			local w1, w2 = cone.wedges[i * 2 - 1], cone.wedges[i * 2]
			if drawTriangle(floor, points[i], points[i + 1], w1, w2) then
				w1.Color, w2.Color = color, color
				w1.Transparency, w2.Transparency = transparency, transparency
			else
				w1.Transparency, w2.Transparency = 1, 1
			end
		end
	end
end

-- ── heist events → juice ────────────────────────────────────────────────

-- ── lighting (Lights Out modifier, power flickers) ──────────────────────

local Lighting = game:GetService("Lighting")
local savedLighting: { [string]: any }? = nil
local DARK = {
	Brightness = 0.4,
	ClockTime = 0.5,
	Ambient = Color3.fromRGB(35, 35, 55),
	OutdoorAmbient = Color3.fromRGB(45, 45, 70),
}

local function setDark(dark: boolean)
	if dark and not savedLighting then
		savedLighting = {}
		for k, v in DARK do
			(savedLighting :: any)[k] = (Lighting :: any)[k];
			(Lighting :: any)[k] = v
		end
	elseif not dark and savedLighting then
		for k, v in savedLighting do
			(Lighting :: any)[k] = v
		end
		savedLighting = nil
	end
end

local lightsOutToday = false
local function flicker(seconds: number)
	task.spawn(function()
		local stop = os.clock() + seconds
		while os.clock() < stop do
			setDark(true)
			task.wait(0.08 + math.random() * 0.25)
			if os.clock() > stop - 0.5 then
				break
			end
			setDark(false)
			task.wait(0.05 + math.random() * 0.15)
		end
		setDark(lightsOutToday)
	end)
end

local OBJECTIVE_CALLOUT: { [string]: string } = {
	Vault = "VAULT OPEN!",
	Safe = "SAFE CRACKED!",
	DisplayCase = "CASE OPEN!",
	Terminal = "HACKED!",
	LockedDoor = "UNLOCKED!",
	DepositBox = "BOX OPEN!",
	TimedVault = "VAULT OPEN!",
}

local RARITY_CALLOUT = { Rare = "RARE!", Epic = "EPIC!!", Legendary = "LEGENDARY!!!", Mythic = "MYTHIC!!!!" }

local function onEvent(kind: string, data: any)
	local ui = controllers.UIController
	local cam = controllers.CameraController
	local isMe = data.player == player.UserId

	if kind == "HeistStarted" then
		controllers.InputController:SetSprint(false)
		setMusic("MusicSneak")
		ui:BigText(string.upper(data.targetName), Color3.fromRGB(255, 220, 70), data.blurb, 2.6)
		if data.modifierName then
			ui:Toast(
				"TODAY: " .. data.modifierName .. " — " .. (data.modifierDesc or ""),
				Color3.fromRGB(255, 200, 90)
			)
		end
		lightsOutToday = data.modifierId == "LightsOut"
		setDark(lightsOutToday)
	elseif kind == "LootGrabbed" then
		local rar = Rarity[data.rarity]
		local color = if rar then rar.color else Color3.new(1, 1, 1)
		floatText(data.pos, "+" .. Format.cash(data.value) .. "  " .. data.name, color)
		sparkle(data.pos, color, if data.rarity == "Common" then 12 else 40)
		local callout = RARITY_CALLOUT[data.rarity]
		if callout then
			FeedbackController:Play("LootGrabRare")
			if isMe then
				ui:BigText(callout, color, data.name, 1.6)
				cam:Shake(0.35, 0.3)
			end
		else
			FeedbackController:Play("LootGrab")
		end
	elseif kind == "Secured" then
		floatText(data.pos, "+" .. Format.cash(data.value) .. " SECURED!", Color3.fromRGB(120, 255, 140), true)
		sparkle(data.pos, Color3.fromRGB(120, 255, 140), 30)
		FeedbackController:Play("CashSecured")
		ui:PopSecured()
	elseif kind == "Spotted" then
		FeedbackController:Play("GuardHuh")
	elseif kind == "Alarm" then
		FeedbackController:Play("Alarm")
		setMusic("MusicChase")
		ui:BigText(
			"ALARM!",
			Color3.fromRGB(255, 70, 70),
			data.guard .. (if data.guard == "A laser" then " caught you" else " spotted you") .. ". RUN to the van!",
			2
		)
		cam:Shake(0.6, 0.5)
	elseif kind == "Caught" then
		FeedbackController:Play("Caught")
		if data.waitForRescue then
			if isMe then
				task.delay(2, function()
					ui:Toast(
						"Hang tight — your crew can break you out at the cell lock!",
						Color3.fromRGB(255, 220, 90)
					)
				end)
			else
				ui:Toast(
					data.name .. " got caught! Hold E at the jail's lock to break them out.",
					Color3.fromRGB(255, 150, 80)
				)
			end
		end
		if isMe then
			local sub = if data.lost > 0
				then "They took your bag (" .. Format.cash(data.lost) .. ")"
				else data.guard .. " got you!"
			ui:BigText("BUSTED!", Color3.fromRGB(255, 70, 70), sub, 2)
			cam:Shake(1.0, 0.6)
		end
	elseif kind == "CloseCall" then
		FeedbackController:Play("CloseCall")
		ui:BigText("CLOSE CALL!", Color3.fromRGB(255, 220, 60), "That was WAY too close", 1.6)
		cam:Shake(0.5, 0.4)
	elseif kind == "JailbreakSuccess" then
		FeedbackController:Play("JailDoor")
		if isMe then
			ui:BigText("FREE!", Color3.fromRGB(90, 220, 120), "Your old bag's gone — go grab more!", 2)
		end
	elseif kind == "JailbreakFailed" then
		if isMe then
			ui:BigText("STUCK!", Color3.fromRGB(255, 70, 70), "The lock won this time...", 2)
		end
	elseif kind == "Escaped" then
		setMusic(nil)
		if isMe then
			ui:BigText("ESCAPED!", Color3.fromRGB(255, 220, 70), nil, 1.4)
		end
	elseif kind == "Noise" then
		noiseRing(
			data.pos,
			data.radius,
			if data.player then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(255, 170, 60),
			if data.player then 3 else 1
		)
	elseif kind == "BagThrown" then
		FeedbackController:Play("BagThrow")
	elseif kind == "BagLanded" then
		FeedbackController:Play("BagLand")
	elseif kind == "DonutPickedUp" then
		if isMe then
			ui:Toast("Donut! Throw it near a guard (F or 🍩).", Color3.fromRGB(255, 140, 200))
			ui:Hint("Throw a donut near a guard — he can't resist!", 4)
		end
	elseif kind == "DonutThrown" then
		FeedbackController:Play("DonutThrow")
	elseif kind == "DonutLanded" then
		if data.lured then
			floatText(data.pos, "Ooh, donut!", Color3.fromRGB(255, 140, 200))
		end
	elseif kind == "GuardMunch" then
		FeedbackController:Play("GuardMunch")
		floatText(data.pos, "munch munch", Color3.fromRGB(255, 200, 230))
	elseif kind == "Hid" then
		FeedbackController:Play("HideIn")
	elseif kind == "Unhid" then
		FeedbackController:Play("HideOut")
	elseif kind == "ObjectiveDone" then
		local text = OBJECTIVE_CALLOUT[data.kind] or "DONE!"
		sparkle(data.pos, Color3.fromRGB(255, 220, 90), 40)
		FeedbackController:Play("JailDoor")
		if data.kind == "Vault" or data.kind == "Safe" or data.kind == "TimedVault" then
			ui:BigText(text, Color3.fromRGB(255, 215, 60), "Grab what's inside!", 1.8)
			cam:Shake(0.45, 0.4)
		else
			floatText(data.pos, text, Color3.fromRGB(255, 220, 90), true)
		end
	elseif kind == "ObjectiveFailed" then
		if isMe then
			ui:Toast("It jammed — and that was LOUD. Try again!", Color3.fromRGB(255, 150, 80))
		end
	elseif kind == "LootRevealed" then
		local rar = Rarity[data.rarity]
		local color = if rar then rar.color else Color3.new(1, 1, 1)
		sparkle(data.pos, color, 30)
		floatText(data.pos, data.name, color)
	elseif kind == "LaserTripped" then
		if isMe then
			cam:Shake(0.5, 0.3)
			ui:Toast("ZAP! You touched a laser.", Color3.fromRGB(255, 70, 90))
		end
	elseif kind == "StatueSecured" then
		FeedbackController:Play("CashSecured")
		cam:Shake(0.4, 0.4)
		ui:BigText("STATUE SECURED!", Color3.fromRGB(255, 215, 60), data.name .. " is in the van", 2)
	elseif kind == "ChaseStarted" then
		setMusic("MusicChase")
	elseif kind == "Keycard" then
		FeedbackController:Play("CashSecured")
		ui:BigText("KEYCARD!", Color3.fromRGB(255, 215, 60), data.name .. " swiped it — the vault drill is ready", 2)
	elseif kind == "DrillStarted" then
		cam:Shake(0.3, 0.3)
		ui:BigText(
			"DRILLING!",
			Color3.fromRGB(255, 170, 60),
			string.format("%d seconds — and it's LOUD. Guards will come!", data.seconds),
			2
		)
	elseif kind == "CamerasOff" then
		ui:BigText(
			"CAMERAS OFFLINE",
			Color3.fromRGB(110, 230, 140),
			string.format("%sfor %d seconds — go go go!", if data.lasers then "lasers too, " else "", data.seconds),
			1.8
		)
	elseif kind == "CameraSpotted" then
		FeedbackController:Play("GuardAlert")
		cam:Shake(0.4, 0.3)
	elseif kind == "RandomEvent" then
		FeedbackController:Play("Alarm")
		ui:BigText(string.upper(data.name) .. "!", Color3.fromRGB(120, 200, 255), data.announce, 2.4)
		if data.id == "PowerFlicker" then
			flicker(10)
		end
	elseif kind == "CopycatStole" then
		floatText(data.pos, "STOLEN by the Copycats!", Color3.fromRGB(200, 120, 255))
		ui:Toast(
			"The Copycats swiped " .. data.name .. " (" .. Format.cash(data.value) .. ")!",
			Color3.fromRGB(200, 120, 255)
		)
	elseif kind == "Disguised" then
		if isMe then
			ui:BigText(
				"DISGUISED!",
				Color3.fromRGB(120, 180, 230),
				"Walk, don't run. Guards think you're the janitor.",
				2
			)
		end
	elseif kind == "DisguiseOff" then
		if isMe then
			local text = if data.reason == "blown"
				then "COVER BLOWN! (no running in disguise)"
				else "Your disguise wore off."
			ui:Toast(text, Color3.fromRGB(255, 150, 80))
		end
	elseif kind == "Achievement" then
		FeedbackController:Play("StarPop")
		ui:BigText("🏆 " .. string.upper(data.name), Color3.fromRGB(255, 215, 60), data.description, 2.4)
	elseif kind == "SafeOpened" then
		FeedbackController:Play("JailDoor")
		ui:BigText("SAFE CRACKED!", Color3.fromRGB(255, 215, 60), data.label .. " — " .. data.got, 2.4)
		cam:Shake(0.3, 0.3)
	elseif kind == "LeftHeist" then
		ui:Toast(data.name .. " left the heist.", Color3.fromRGB(200, 200, 210))
	elseif kind == "Rescued" then
		FeedbackController:Play("JailDoor")
		ui:BigText(
			"BROKEN OUT!",
			Color3.fromRGB(90, 220, 120),
			data.by .. " freed " .. table.concat(data.names, ", "),
			2
		)
	elseif kind == "BagCaught" then
		FeedbackController:Play("CashSecured")
		floatText(data.pos, "NICE CATCH!", Color3.fromRGB(120, 255, 140), true)
		if isMe then
			ui:Toast("Caught " .. data.from .. "'s bag!", Color3.fromRGB(120, 255, 140))
		end
	elseif kind == "Ping" then
		FeedbackController:Play("UiClick")
		floatText(data.pos, "📍 " .. data.name, Color3.fromRGB(255, 220, 70), true)
		noiseRing(data.pos, 4, Color3.fromRGB(255, 220, 70), 0.1)
	elseif kind == "Squeak" then
		noiseRing(data.pos, data.radius, Color3.fromRGB(255, 230, 60), 0.7)
		floatText(data.pos, "SQUEAK!", Color3.fromRGB(255, 230, 60))
	elseif kind == "SmokeBomb" then
		smokeCloud(data.pos, data.radius, data.duration)
		FeedbackController:Play("BagThrow")
		if isMe then
			ui:Toast("Smoke! Nobody can see you inside the cloud.", Color3.fromRGB(200, 200, 220))
		end
	elseif kind == "GadgetUsed" then
		FeedbackController:Play("GadgetThrow")
	elseif kind == "DogBark" then
		FeedbackController:Play("GuardAlert")
	end
end

function FeedbackController:Init(c)
	controllers = c
end

function FeedbackController:Start()
	fxFolder = Create("Folder", { Name = "LocalFx", Parent = Workspace })
	for _, key in { "MusicSneak", "MusicChase" } do
		local def = (Sounds :: any)[key]
		if def.id ~= "" then
			music[key] =
				Create("Sound", { SoundId = def.id, Volume = def.volume, Looped = true, Parent = SoundService })
		end
	end

	Remotes.get("HeistEvent").OnClientEvent:Connect(function(kind: string, data: any)
		local ok, err = pcall(function()
			onEvent(kind, data or {})
		end)
		if not ok then
			warn("[Feedback] event error", kind, err)
		end
	end)
	Remotes.get("ShowRecap").OnClientEvent:Connect(function()
		setMusic(nil)
		lightsOutToday = false
		setDark(false)
		for _, cone in cones do
			hideCone(cone)
		end
	end)

	RunService.RenderStepped:Connect(function()
		updateCones()
	end)
end

return FeedbackController
