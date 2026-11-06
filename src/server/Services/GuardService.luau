--!strict
--[[
	GuardService — guards with personality (prompt §4.4).

	STATE MACHINE (one per guard, "thinks" 10 times a second)

	  Patrol ──sees you / hears noise──▶ Suspicious ("?")  ──meter full──▶ Chase ("!") ──tags you──▶ (jail)
	    ▲  │                                  │ lost you                      │ lost you
	    │  └─(at a doze point)─▶ Doze ("Zzz") ▼                               ▼
	    │       noise wakes him ──────▶  Search ("??") ◀───────────────────────┘
	    │                                     │ gave up
	    └──────────────── Return ◀────────────┘
	  Any calm state ──donut / pizza nearby──▶ Distracted (walks over, eats, ignores everything) ─▶ Return
	  Leaving: walks out of the front door and disappears (shift change, Copycats done).
	  Thief:   a Copycat. Walks to the nearest loot, steals it, repeats, then leaves.

	SUSPICION: a 0..1 meter. Seeing a player fills it (faster when close, when they sprint, or
	carry a heavy bag; much slower if they wear a disguise). At 0.25 the guard turns to look ("?").
	At 1.0 he chases ("!") and the heist alarm goes off. When he sees nobody, it drains.

	VISION: a cone (range + angle from Config/Guards) plus a raycast so walls and hiding spots
	block sight. The same numbers go to the client as attributes so it can draw the cone.
	Power flickers halve vision; Lights Out lowers it and gives every guard a flashlight.

	PERSONALITIES (Config/Guards):
	  checksHidingSpots (Sergeant Sharp): after searching, he opens the nearest hiding spot.
	  isDog (Biscuit): sniffs out players hiding within a few studs and barks, calling the others.

	Guards are minimal Humanoid rigs moved with Humanoid:MoveTo (smooth replication, DESIGN_NOTES D3).
	When the straight line to the goal is blocked, PathfindingService finds a way around.
]]

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local GuardsConfig = require(Shared.Config.Guards)
local HeistConfig = require(Shared.Config.Heist)
local Bag = require(Shared.Logic.Bag)

local GuardService = {} :: any
local services: any

export type GuardState =
	"Patrol"
	| "Doze"
	| "Suspicious"
	| "Search"
	| "Chase"
	| "Return"
	| "Distracted"
	| "Leaving"
	| "Thief"
	| "Frozen"

export type Guard = {
	id: number,
	def: GuardsConfig.GuardTypeDef,
	heist: any,
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	icon: TextLabel,
	bubble: TextLabel,
	route: { any },
	routeIndex: number,
	state: GuardState,
	stateTime: number,
	suspicion: number,
	target: any?, -- the Run being watched / chased
	lastKnown: Vector3?,
	lostSight: number,
	waitUntil: number,
	dozeUntil: number,
	donut: BasePart?,
	sharedFood: boolean, -- pizza: everybody eats, nobody destroys it
	foodTime: number,
	eatUntil: number,
	searchUntil: number,
	spotChecked: boolean,
	checkSpot: any?, -- hiding spot Sergeant Sharp is walking over to open
	barkedAt: { [any]: number },
	spottedThisEpisode: boolean,
	baseVision: number,
	visionRange: number,
	visionAngle: number,
	eyeHeight: number,
	exitPos: Vector3?,
	steals: number,
	stealTarget: BasePart?,
	path: { Vector3 }?,
	pathIndex: number,
	pathGoal: Vector3?,
	pathTime: number,
	pathComputing: boolean,
	lastLineAt: number,
	bubbleToken: number,
	gone: boolean,
}

local nextGuardId = 0

-- Icons shown above a guard's head for each state (big, readable telegraphs)
local ICONS: { [string]: { text: string, color: Color3 } } = {
	Patrol = { text = "", color = Color3.new(1, 1, 1) },
	Doze = { text = "Zzz", color = Color3.fromRGB(170, 200, 255) },
	Suspicious = { text = "?", color = Color3.fromRGB(255, 210, 60) },
	Search = { text = "??", color = Color3.fromRGB(255, 160, 40) },
	Chase = { text = "!", color = Color3.fromRGB(255, 60, 60) },
	Return = { text = "", color = Color3.new(1, 1, 1) },
	Distracted = { text = "🍩", color = Color3.fromRGB(255, 140, 200) },
	Leaving = { text = "👋", color = Color3.new(1, 1, 1) },
	Thief = { text = "💰", color = Color3.fromRGB(200, 120, 255) },
	Frozen = { text = "", color = Color3.new(1, 1, 1) },
}

local THINK_DT = 0.1
local SUSPICIOUS_AT = 0.25
local FEEL_RADIUS = 2.8 -- bumping into a guard always gets noticed, even from behind
local DOG_SNIFF_RADIUS = 6
local SHARP_CHECK_RADIUS = 14

-- ── helpers ─────────────────────────────────────────────────────────────

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function runRoot(run: any): BasePart?
	local char = run.player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

-- A run the guard is allowed to see / chase right now.
local function isTargetable(run: any): boolean
	return run ~= nil
		and not run.jailed
		and not run.escaped
		and not run.failed
		and run.hidden == nil
		and runRoot(run) ~= nil
end

local function isDisguised(run: any): boolean
	return run.disguisedUntil ~= nil and run.disguisedUntil > os.clock()
end

local function pickLine(g: Guard, key: string): string?
	local lines = g.def.lines[key]
	if not lines or #lines == 0 then
		return nil
	end
	return lines[g.heist.rng:NextInteger(1, #lines)]
end

--- Show a speech bubble for a few seconds. `text` overrides the line table.
function GuardService:Say(g: Guard, key: string, force: boolean?, text: string?)
	local now = os.clock()
	if not force and now - g.lastLineAt < 1.5 then
		return
	end
	local line = text or pickLine(g, key)
	if not line then
		return
	end
	g.lastLineAt = now
	g.bubbleToken += 1
	local token = g.bubbleToken
	g.bubble.Text = line
	g.bubble.Visible = true
	task.delay(2.6, function()
		if g.bubbleToken == token and g.bubble.Parent then
			g.bubble.Visible = false
		end
	end)
end

function GuardService:SetState(g: Guard, state: GuardState, lineKey: string?)
	if g.state == state then
		return
	end
	g.state = state
	g.stateTime = 0
	g.model:SetAttribute("State", state)
	local icon = ICONS[state]
	g.icon.Text = icon.text
	g.icon.TextColor3 = icon.color
	if lineKey then
		self:Say(g, lineKey, true)
	end
end

-- ── rig building ────────────────────────────────────────────────────────

local function weldTo(root: BasePart, p: BasePart, offset: CFrame)
	p.CFrame = root.CFrame * offset
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	Create("WeldConstraint", { Part0 = root, Part1 = p, Parent = p })
end

local function newHumanoid(def: GuardsConfig.GuardTypeDef, hipHeight: number, parent: Instance): Humanoid
	local humanoid = Create("Humanoid", {
		RigType = Enum.HumanoidRigType.R15,
		HipHeight = hipHeight,
		DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None,
		HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff,
		BreakJointsOnDeath = false,
		RequiresNeck = false,
		WalkSpeed = def.walkSpeed,
		Parent = parent,
	}) :: Humanoid
	for _, st in
		{
			Enum.HumanoidStateType.FallingDown,
			Enum.HumanoidStateType.Ragdoll,
			Enum.HumanoidStateType.Climbing,
			Enum.HumanoidStateType.Swimming,
			Enum.HumanoidStateType.Seated,
			Enum.HumanoidStateType.Dead,
		}
	do
		humanoid:SetStateEnabled(st, false)
	end
	return humanoid
end

--- Builds a guard (or Copycat). Returns model, root, humanoid, head, eye height above root.
local function buildRig(def: GuardsConfig.GuardTypeDef, cf: CFrame): (Model, BasePart, Humanoid, BasePart, number)
	local model = Create("Model", { Name = def.displayName })
	local hipHeight = if def.isDog then 0.6 else 2
	local root = Create("Part", {
		Name = "HumanoidRootPart",
		Size = Vector3.new(2, 2, 1),
		Transparency = 1,
		CFrame = cf * CFrame.new(0, hipHeight + 1, 0),
		CanCollide = true,
		Parent = model,
	}) :: Part

	local function bodyPart(name: string, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): Part
		local p = Create("Part", {
			Name = name,
			Size = size,
			Color = color,
			Material = Enum.Material.SmoothPlastic,
			Shape = shape or Enum.PartType.Block,
			TopSurface = Enum.SurfaceType.Smooth,
			BottomSurface = Enum.SurfaceType.Smooth,
			Parent = model,
		}) :: Part
		weldTo(root, p, offset)
		return p
	end

	local head: BasePart
	local eye: number
	if def.isDog then
		-- a little cartoon dog: long body, round head at the front (−z), floppy ears, tail
		local fur, dark = def.color, Color3.fromRGB(90, 60, 40)
		bodyPart("Body", Vector3.new(1.6, 1.4, 3), CFrame.new(0, 0, 0), fur)
		for _, x in { -0.55, 0.55 } do
			for _, z in { -1, 1 } do
				bodyPart("Leg", Vector3.new(0.4, 0.9, 0.4), CFrame.new(x, -1.15, z), fur)
			end
		end
		head = bodyPart("Head", Vector3.new(1.4, 1.4, 1.4), CFrame.new(0, 0.6, -1.9), fur, Enum.PartType.Ball)
		bodyPart("Snout", Vector3.new(0.7, 0.55, 0.7), CFrame.new(0, 0.4, -2.6), Color3.fromRGB(240, 220, 190))
		bodyPart("Nose", Vector3.new(0.3, 0.25, 0.2), CFrame.new(0, 0.55, -2.97), Color3.fromRGB(20, 20, 20))
		bodyPart("EarL", Vector3.new(0.3, 0.8, 0.5), CFrame.new(-0.65, 0.6, -1.8), dark)
		bodyPart("EarR", Vector3.new(0.3, 0.8, 0.5), CFrame.new(0.65, 0.6, -1.8), dark)
		bodyPart("Tail", Vector3.new(0.25, 0.25, 1), CFrame.new(0, 0.6, 1.8) * CFrame.Angles(math.rad(35), 0, 0), fur)
		bodyPart("Collar", Vector3.new(1.5, 0.3, 0.4), CFrame.new(0, 0.2, -1.3), Color3.fromRGB(220, 40, 40))
		eye = 0.6
	else
		local skin = Color3.fromRGB(255, 205, 160)
		local mask = def.isThief
		bodyPart("Torso", Vector3.new(2.6, 3, 1.6), CFrame.new(0, 0.4, 0), def.color)
		bodyPart("LegL", Vector3.new(1, 1.9, 1.1), CFrame.new(-0.6, -2.05, 0), Color3.fromRGB(40, 40, 50))
		bodyPart("LegR", Vector3.new(1, 1.9, 1.1), CFrame.new(0.6, -2.05, 0), Color3.fromRGB(40, 40, 50))
		bodyPart("ArmL", Vector3.new(0.8, 2.6, 0.9), CFrame.new(-1.75, 0.4, 0), def.color)
		bodyPart("ArmR", Vector3.new(0.8, 2.6, 0.9), CFrame.new(1.75, 0.4, 0), def.color)
		head = bodyPart("Head", Vector3.new(2, 2, 2), CFrame.new(0, 2.9, 0), skin, Enum.PartType.Ball)
		bodyPart(
			"Cap",
			Vector3.new(2.1, 0.6, 2.1),
			CFrame.new(0, 3.85, 0),
			if mask then Color3.fromRGB(30, 30, 30) else def.color
		)
		if mask then
			-- burglar mask stripe (the Copycats copy *everything*)
			bodyPart("Mask", Vector3.new(2.05, 0.5, 0.3), CFrame.new(0, 3.05, -0.9), Color3.fromRGB(20, 20, 20))
			bodyPart(
				"Sack",
				Vector3.new(1.8, 1.8, 1.8),
				CFrame.new(0, 0.6, 1.6),
				Color3.fromRGB(150, 105, 60),
				Enum.PartType.Ball
			)
		else
			bodyPart("Brim", Vector3.new(2.1, 0.15, 1), CFrame.new(0, 3.6, -1.2), Color3.fromRGB(30, 30, 40))
			if not (def :: any).civilian then -- Hub tourists have no police badge
				bodyPart(
					"Badge",
					Vector3.new(0.5, 0.5, 0.1),
					CFrame.new(0.65, 1.1, -0.82),
					Color3.fromRGB(255, 210, 60)
				)
			end
		end
		bodyPart("EyeL", Vector3.new(0.3, 0.42, 0.1), CFrame.new(-0.38, 3.05, -0.95), Color3.fromRGB(255, 255, 255))
		bodyPart("EyeR", Vector3.new(0.3, 0.42, 0.1), CFrame.new(0.38, 3.05, -0.95), Color3.fromRGB(255, 255, 255))
		eye = 2.6
	end

	local humanoid = newHumanoid(def, hipHeight, model)
	model.PrimaryPart = root
	return model, root, humanoid, head, eye
end

local function buildOverhead(head: BasePart, name: string): (TextLabel, TextLabel)
	local gui = Create("BillboardGui", {
		Name = "Overhead",
		Size = UDim2.fromOffset(240, 120),
		StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0),
		MaxDistance = 90,
		LightInfluence = 0,
		Parent = head,
	})
	local bubble = Create("TextLabel", {
		Name = "Bubble",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		TextColor3 = Color3.fromRGB(30, 30, 40),
		Font = Enum.Font.FredokaOne,
		TextSize = 18,
		TextWrapped = true,
		Text = "",
		Visible = false,
		Parent = gui,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 12) }),
		Create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
	})
	local icon = Create("TextLabel", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 36),
		Size = UDim2.new(1, 0, 0, 50),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 46,
		TextStrokeTransparency = 0.2,
		Text = "",
		Parent = gui,
	})
	Create("TextLabel", {
		Name = "Name",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextStrokeTransparency = 0.4,
		Text = name,
		Parent = gui,
	})
	return icon, bubble
end

-- ── spawning ────────────────────────────────────────────────────────────

local function spawnGuard(
	heist: any,
	def: GuardsConfig.GuardTypeDef,
	route: { any },
	startIndex: number,
	at: Vector3?
): Guard
	local startPos = at or route[startIndex].pos
	local model, root, humanoid, head, eye = buildRig(def, CFrame.new(startPos))
	local icon, bubble = buildOverhead(head, def.displayName)
	local vision = def.visionRange * (heist.visionMult or 1)
	model:SetAttribute("GuardType", def.id)
	if not def.isThief then
		model:SetAttribute("VisionRange", vision)
		model:SetAttribute("VisionAngle", def.visionAngle)
		-- how far below the root the floor is (root sits at HipHeight + 1), so the client draws the cone on the floor
		model:SetAttribute("ConeDrop", if def.isDog then 1.45 else 2.85)
		CollectionService:AddTag(model, "VisionCone")
	end
	model:SetAttribute("State", if def.isThief then "Thief" else "Patrol")
	model:SetAttribute("HeistId", heist.id)

	-- flashlight: Sergeant Sharp always, everybody on Lights Out
	if def.flashlight or (heist.modifier and heist.modifier.effects.darkness) then
		Create("SpotLight", {
			Face = Enum.NormalId.Front,
			Angle = def.visionAngle,
			Range = vision,
			Brightness = 4,
			Color = Color3.fromRGB(255, 245, 200),
			Shadows = true,
			Parent = head,
		})
	end

	model.Parent = heist.built.guards
	root:SetNetworkOwner(nil) -- the server simulates guards

	nextGuardId += 1
	local g: Guard = {
		id = nextGuardId,
		def = def,
		heist = heist,
		model = model,
		root = root,
		humanoid = humanoid,
		icon = icon,
		bubble = bubble,
		route = route,
		routeIndex = startIndex,
		state = if def.isThief then "Thief" else "Patrol",
		stateTime = 0,
		suspicion = 0,
		target = nil,
		lastKnown = nil,
		lostSight = 0,
		waitUntil = 0,
		dozeUntil = 0,
		donut = nil,
		sharedFood = false,
		foodTime = 0,
		eatUntil = 0,
		searchUntil = 0,
		spotChecked = false,
		checkSpot = nil,
		barkedAt = {},
		spottedThisEpisode = false,
		baseVision = vision,
		visionRange = vision,
		visionAngle = def.visionAngle,
		eyeHeight = eye,
		exitPos = nil,
		steals = 0,
		stealTarget = nil,
		path = nil,
		pathIndex = 1,
		pathGoal = nil,
		pathTime = 0,
		pathComputing = false,
		lastLineAt = 0,
		bubbleToken = 0,
		gone = false,
	}
	table.insert(heist.guards, g)
	return g
end

--- Bank: this guard carries the vault keycard on his back belt. Sneak up BEHIND him (or while he's
--- dozing or eating) and hold E to pickpocket it. From the front, he feels it and turns round.
function GuardService:GiveKeycard(g: Guard)
	local heist = g.heist
	local card = Create("Part", {
		Name = "Keycard",
		Size = Vector3.new(0.9, 1.3, 0.12),
		Color = Color3.fromRGB(255, 210, 60),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Massless = true,
		Anchored = false,
		Parent = g.model,
	})
	weldTo(g.root, card, CFrame.new(0.7, -0.6, 0.62)) -- +z is his back
	local prompt = Create("ProximityPrompt", {
		ActionText = "Pickpocket",
		ObjectText = "Vault keycard",
		HoldDuration = 1.2,
		MaxActivationDistance = 6,
		RequiresLineOfSight = false,
		Parent = g.root,
	})
	prompt.Triggered:Connect(function(player)
		local run = services.HeistService:GetActiveRun(heist, player)
		if not run or heist.keycard or g.gone or heist.ended then
			return
		end
		local hrp = runRoot(run)
		if not hrp then
			return
		end
		local toPlayer = flat(hrp.Position - g.root.Position)
		if toPlayer.Magnitude > 8 then
			return
		end
		local busy = g.state == "Doze" or g.state == "Distracted"
		local alert = g.state == "Chase" or g.state == "Suspicious" or g.state == "Search"
		local behind = toPlayer.Magnitude < 0.1 or flat(g.root.CFrame.LookVector).Unit:Dot(toPlayer.Unit) < -0.15
		if busy or (behind and not alert) then
			heist.keycard = true
			card:Destroy()
			prompt:Destroy()
			services.HeistService:Event(heist, "Keycard", { player = player.UserId, name = player.DisplayName })
			for other in heist.runs do
				services.HeistService:Toast(
					other,
					player.DisplayName .. " swiped the keycard! The vault drill is ready.",
					Color3.fromRGB(255, 215, 60)
				)
			end
		else
			services.HeistService:Toast(player, "He felt that! Sneak up from BEHIND him.", Color3.fromRGB(255, 150, 80))
			GuardService:OnNoise(heist, hrp.Position, 10)
		end
	end)
end

--- Spawn the heist's guards. Guard i walks built.routes[i] (Placement already chose and spread them).
function GuardService:SpawnGuards(heist: any, guardTypes: { string }, visionMult: number)
	heist.guards = {}
	heist.visionMult = visionMult
	local routes = heist.built.routes
	for i, typeId in guardTypes do
		local def = GuardsConfig[typeId]
		if not def then
			warn("[GuardService] unknown guard type", typeId)
			continue
		end
		local route = routes[(i - 1) % #routes + 1]
		-- stagger start points so guards (even on copies of the same route) never stack up
		local startIndex = ((i - 1) * 3) % #route + 1
		local g = spawnGuard(heist, def, route, startIndex)
		if heist.keycardGuard == i and not def.isDog and not def.isThief then
			GuardService:GiveKeycard(g)
		end
		if heist.ftue and i == 1 then
			-- first-time experience: Snooze starts the night fast asleep
			g.dozeUntil = os.clock() + 16
			g.waitUntil = g.dozeUntil
			GuardService:SetState(g, "Doze")
		end
	end
end

-- ── senses ──────────────────────────────────────────────────────────────

local function rayParams(heist: any): RaycastParams
	-- Only map geometry and hiding spots block vision. Players, guards, loot and effects don't.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { heist.built.geometry, heist.built.interact }
	return params
end

local function clearLine(heist: any, from: Vector3, to: Vector3): boolean
	local dir = to - from
	if dir.Magnitude < 0.1 then
		return true
	end
	return Workspace:Raycast(from, dir, heist.rayParams) == nil
end
GuardService.ClearLine = clearLine

--- Can guard g see this run right now? Returns visible, distance.
function GuardService:CanSee(g: Guard, run: any): (boolean, number)
	local hrp = runRoot(run)
	if not hrp or not isTargetable(run) then
		return false, math.huge
	end
	local eye = g.root.Position + Vector3.new(0, g.eyeHeight, 0)
	local targetPos = hrp.Position
	local dist = (targetPos - g.root.Position).Magnitude
	-- Smoke Bomb: nobody inside a cloud can be seen, not even up close
	if services.GadgetService:InSmoke(g.heist, targetPos) then
		return false, dist
	end
	if dist <= FEEL_RADIUS then
		return true, dist
	end
	if dist > g.visionRange then
		return false, dist
	end
	local look = flat(g.root.CFrame.LookVector)
	local toTarget = flat(targetPos - g.root.Position)
	if look.Magnitude < 0.01 or toTarget.Magnitude < 0.01 then
		return true, dist
	end
	local cosAngle = look.Unit:Dot(toTarget.Unit)
	if cosAngle < math.cos(math.rad(g.visionAngle / 2)) then
		return false, dist
	end
	-- check head and torso height: if either is visible, he sees you
	if clearLine(g.heist, eye, targetPos + Vector3.new(0, 1.2, 0)) or clearLine(g.heist, eye, targetPos) then
		return true, dist
	end
	return false, dist
end

-- ── movement ────────────────────────────────────────────────────────────

local function stop(g: Guard)
	g.humanoid:MoveTo(g.root.Position)
end

local function computePath(g: Guard, goal: Vector3)
	if g.pathComputing then
		return
	end
	g.pathComputing = true
	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = if g.def.isDog then 1.2 else 1.8,
			AgentHeight = if g.def.isDog then 3 else 6,
			AgentCanJump = false,
			WaypointSpacing = 4,
		})
		local ok = pcall(function()
			path:ComputeAsync(g.root.Position, goal)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			local points = {}
			for _, wp in path:GetWaypoints() do
				table.insert(points, wp.Position)
			end
			g.path = points
			g.pathIndex = 2
		else
			g.path = nil
		end
		g.pathGoal = goal
		g.pathTime = os.clock()
		g.pathComputing = false
	end)
end

--- Walk towards `dest`: straight if the way is clear, otherwise along a computed path.
local function moveToward(g: Guard, dest: Vector3)
	local from = g.root.Position - Vector3.new(0, if g.def.isDog then 0.3 else 1, 0)
	local to = Vector3.new(dest.X, from.Y, dest.Z)
	if clearLine(g.heist, from, to) then
		g.path = nil
		g.humanoid:MoveTo(dest)
		return
	end
	local stale = g.pathGoal == nil or (g.pathGoal :: Vector3 - dest).Magnitude > 4 or os.clock() - g.pathTime > 1.5
	if stale then
		computePath(g, dest)
	end
	local path = g.path
	if path then
		local wp = path[g.pathIndex]
		while wp and flatDist(g.root.Position, wp) < 2 do
			g.pathIndex += 1
			wp = path[g.pathIndex]
		end
		g.humanoid:MoveTo(wp or dest)
	else
		g.humanoid:MoveTo(dest)
	end
end

local function faceToward(g: Guard, point: Vector3, alpha: number)
	local pos = g.root.Position
	local target = Vector3.new(point.X, pos.Y, point.Z)
	if (target - pos).Magnitude < 0.1 then
		return
	end
	g.root.CFrame = g.root.CFrame:Lerp(CFrame.lookAt(pos, target), alpha)
end

local function speedFor(g: Guard): number
	local heist = g.heist
	local alarmMult = if heist.alarmRaised then HeistConfig.Alarm.GuardSpeedMult * heist.scaling.alarmSpeedMult else 1
	if g.def.isThief or g.state == "Leaving" then
		return g.def.walkSpeed * 1.3
	elseif g.state == "Chase" then
		return g.def.chaseSpeed * alarmMult
	elseif g.state == "Search" then
		return g.def.walkSpeed * 1.5 * alarmMult
	end
	return g.def.walkSpeed * alarmMult
end

local function nearestRouteIndex(g: Guard): number
	local best, bestD = 1, math.huge
	for i, wp in g.route do
		local d = flatDist(g.root.Position, wp.pos)
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

local function calm(g: Guard): boolean
	return g.state == "Patrol" or g.state == "Return" or g.state == "Suspicious" or g.state == "Search"
end

local function isWorker(g: Guard): boolean
	return not g.def.isThief and not g.gone and g.state ~= "Leaving"
end

-- ── events from other systems ───────────────────────────────────────────

--- A noise happened at `pos` (sprinting, a bag landing, a failed lockpick...). Guards in range react.
function GuardService:OnNoise(heist: any, pos: Vector3, radius: number)
	for _, g: Guard in heist.guards or {} do
		if not isWorker(g) then
			continue
		end
		local d = (g.root.Position - pos).Magnitude
		if d > radius * g.def.hearingMult then
			continue
		end
		if g.state == "Doze" then
			g.lastKnown = pos
			g.suspicion = math.max(g.suspicion, 0.45)
			self:SetState(g, "Suspicious", "Wake")
		elseif g.state == "Patrol" or g.state == "Return" then
			g.lastKnown = pos
			g.suspicion = math.max(g.suspicion, 0.3)
			self:SetState(g, "Suspicious", "Suspicious")
		elseif g.state == "Suspicious" then
			g.lastKnown = pos
			g.suspicion = math.min(0.95, g.suspicion + 0.1)
		elseif g.state == "Search" then
			g.lastKnown = pos
			g.searchUntil = 0 -- walk to the new spot first
			g.spotChecked = false
		end
	end
end

--- Everyone who isn't busy chasing heads to `pos` (a camera saw someone).
function GuardService:AlertAll(heist: any, pos: Vector3)
	for _, g: Guard in heist.guards or {} do
		if isWorker(g) and g.state ~= "Chase" and g.state ~= "Distracted" then
			g.lastKnown = pos
			g.suspicion = math.max(g.suspicion, 0.7)
			g.searchUntil = 0
			g.spotChecked = false
			self:SetState(g, "Search", "Search")
		end
	end
end

--- A donut landed. The closest calm guard who loves donuts goes for it.
function GuardService:OnDonutLanded(heist: any, donut: BasePart): boolean
	local best: Guard? = nil
	local bestD = math.huge
	for _, g: Guard in heist.guards or {} do
		local d = (g.root.Position - donut.Position).Magnitude
		if isWorker(g) and calm(g) and d <= g.def.donutRadius and d < bestD then
			best, bestD = g, d
		end
	end
	if best then
		best.donut = donut
		best.sharedFood = false
		best.foodTime = best.def.donutEatTime
		best.eatUntil = 0
		best.target = nil
		self:SetState(best, "Distracted", "Donut")
		return true
	end
	return false
end

--- Pizza! Every calm guard goes to eat for `duration` seconds.
function GuardService:DistractAll(heist: any, food: BasePart, duration: number)
	for _, g: Guard in heist.guards or {} do
		if isWorker(g) and g.state ~= "Chase" then
			g.donut = food
			g.sharedFood = true
			g.foodTime = duration
			g.eatUntil = 0
			g.target = nil
			self:SetState(g, "Distracted")
			self:Say(g, "Donut", true, if g.def.isDog then "*happy pizza dog*" else "PIZZA?! Don't mind if I do!")
		end
	end
end

--- Seconds until the closest chasing guard could tag this run (for CLOSE CALL detection).
function GuardService:TimeToCatch(heist: any, run: any): number
	local hrp = runRoot(run)
	if not hrp then
		return math.huge
	end
	local best = math.huge
	for _, g: Guard in heist.guards or {} do
		if g.state == "Chase" and g.target == run then
			local d = (g.root.Position - hrp.Position).Magnitude - HeistConfig.Catch.Radius
			best = math.min(best, math.max(d, 0) / math.max(speedFor(g), 1))
		end
	end
	return best
end

--- The run just hid. Chasing guards lose them and search the area instead.
function GuardService:OnRunHidden(heist: any, run: any, spotPos: Vector3)
	for _, g: Guard in heist.guards or {} do
		if g.target == run and (g.state == "Chase" or g.state == "Suspicious") then
			g.target = nil
			local away = g.root.Position - spotPos
			g.lastKnown = spotPos + (if away.Magnitude > 0.1 then away.Unit * 4 else Vector3.zero)
			g.searchUntil = 0
			g.spotChecked = false
			g.suspicion = 0.6
			self:SetState(g, "Search", "Search")
		end
	end
end

--- Everyone calm down (after a jailbreak, a player leaving, etc.)
function GuardService:ForgetRun(heist: any, run: any)
	for _, g: Guard in heist.guards or {} do
		if g.target == run then
			g.target = nil
			g.suspicion = 0
			if isWorker(g) then
				g.routeIndex = nearestRouteIndex(g)
				self:SetState(g, "Return", "Return")
			end
		end
	end
end

function GuardService:FreezeAll(heist: any)
	for _, g: Guard in heist.guards or {} do
		self:SetState(g, "Frozen")
		stop(g)
	end
end

--- Shift change: a fresh guard walks in and takes over the oldest guard's route; the old one leaves.
function GuardService:ShiftChange(heist: any)
	local old: Guard? = nil
	for _, g: Guard in heist.guards or {} do
		if isWorker(g) and g.state ~= "Chase" then
			old = g
			break
		end
	end
	if not old then
		return
	end
	local entry = heist.built.entry.Position
	local fresh = spawnGuard(heist, old.def, old.route, nearestRouteIndex(old), entry)
	fresh.routeIndex = 1
	self:SetState(fresh, "Return")
	self:Say(fresh, "Patrol", true, "Shift change! Your turn to sleep, pal.")
	old.exitPos = entry
	old.target = nil
	self:SetState(old, "Leaving")
	self:Say(old, "Return", true, "Shift's over! Night, folks!")
end

--- The Copycats sneak in through the front door.
function GuardService:SpawnCopycat(heist: any)
	local def = GuardsConfig.Copycat
	local entry = heist.built.entry.Position
	local g = spawnGuard(heist, def, { { pos = entry, wait = 0, doze = false } }, 1, entry)
	g.exitPos = entry
	self:Say(g, "Patrol", true)
end

-- ── the brain ───────────────────────────────────────────────────────────

local function bestVisibleRun(g: Guard): (any?, number)
	local best, bestD = nil, math.huge
	for _, run in g.heist.runs do
		local visible, d = GuardService:CanSee(g, run)
		if visible and d < bestD then
			best, bestD = run, d
		end
	end
	return best, bestD
end

local function suspicionGain(g: Guard, run: any, dist: number): number
	local proximity = 2.2 - 1.6 * math.clamp(dist / math.max(g.visionRange, 1), 0, 1)
	local mult = proximity
	if run.sprinting then
		mult *= 1.4
	end
	if Bag.fill(run.bag) >= HeistConfig.Noise.HeavyBagRatio then
		mult *= 1.2
	end
	if g.state == "Search" or g.heist.alarmRaised then
		mult *= 1.5
	end
	if dist <= FEEL_RADIUS then
		mult = 6
	end
	if run.perks then
		mult *= run.perks.suspicionMult -- Sneak specialty
	end
	if isDisguised(run) and g.state ~= "Chase" then
		local cfg = HeistConfig.Disguise
		mult *= if Bag.isEmpty(run.bag) then cfg.SuspicionMult else cfg.SuspicionMultWithBag
	end
	return g.def.suspicionRate * mult * THINK_DT
end

-- Remove a guard from the heist (walked out of the door).
local function despawn(g: Guard)
	g.gone = true
	g.model:Destroy()
end

-- Copycat logic: steal the nearest loot, three times, then leave.
local function thiefThink(self: any, g: Guard)
	local heist = g.heist
	if g.state == "Leaving" then
		local exit = g.exitPos or heist.built.entry.Position
		moveToward(g, exit)
		if flatDist(g.root.Position, exit) < 3 then
			despawn(g)
		end
		return
	end
	local target = g.stealTarget
	if not target or not target.Parent then
		target = services.LootService:NearestFreeLoot(heist, g.root.Position)
		g.stealTarget = target
	end
	if not target or g.steals >= 3 or g.stateTime > 60 then
		self:SetState(g, "Leaving")
		self:Say(g, "Return", true)
		return
	end
	moveToward(g, target.Position)
	if flatDist(g.root.Position, target.Position) < 3.5 then
		if services.LootService:Steal(heist, target) then
			g.steals += 1
			self:Say(g, "Steal", true)
		end
		g.stealTarget = nil
	elseif g.stateTime > 0 and math.floor(g.stateTime * 10) % 60 == 0 then
		self:Say(g, "Patrol")
	end
end

-- Biscuit: sniff out players hiding nearby, bark, and call the others over.
local function dogSniff(self: any, g: Guard, now: number)
	for _, run in g.heist.runs do
		local spot = run.hidden
		if spot and (spot.inside.Position - g.root.Position).Magnitude <= DOG_SNIFF_RADIUS then
			if now - (g.barkedAt[spot] or 0) > 8 then
				g.barkedAt[spot] = now
				g.lastKnown = spot.inside.Position
				self:Say(g, "Sniff", true)
				self:OnNoise(g.heist, spot.inside.Position, 34)
				services.HeistService:Event(g.heist, "DogBark", { pos = g.root.Position })
				if g.state ~= "Chase" then
					g.suspicion = math.max(g.suspicion, 0.5)
					self:SetState(g, "Suspicious")
				end
			end
		end
	end
end

-- Sergeant Sharp: after reaching the search spot, open the nearest hiding spot.
-- Returns true while he is busy walking over to it.
local function checkHidingSpot(self: any, g: Guard): boolean
	if g.spotChecked or not g.def.checksHidingSpots then
		return false
	end
	if not g.checkSpot then
		local best, bestD = nil, SHARP_CHECK_RADIUS
		for _, spot in g.heist.built.hideSpots do
			local d = (spot.inside.Position - (g.lastKnown or g.root.Position)).Magnitude
			if d < bestD then
				best, bestD = spot, d
			end
		end
		if not best then
			g.spotChecked = true
			return false
		end
		g.checkSpot = best
		self:Say(g, "Search", true, "Let's just check in here...")
	end
	local spot = g.checkSpot
	local stand = spot.exit.Position
	moveToward(g, stand)
	if flatDist(g.root.Position, stand) < 3.5 or g.stateTime > 14 then
		g.spotChecked = true
		g.checkSpot = nil
		local occupant = spot.occupant
		local run = occupant and g.heist.runs[occupant]
		if run and flatDist(g.root.Position, stand) < 4.5 then
			self:Say(g, "Catch", true, "Gotcha! Always check the " .. string.lower(spot.kind) .. ".")
			services.HeistService:OnCaught(g.heist, run, g)
			g.routeIndex = nearestRouteIndex(g)
			self:SetState(g, "Return")
		else
			self:Say(g, "Search", true, "Empty. Hmph.")
		end
		return false
	end
	return true
end

function GuardService:Think(g: Guard)
	local heist = g.heist
	local now = os.clock()
	g.stateTime += THINK_DT
	g.humanoid.WalkSpeed = speedFor(g)

	if g.state == "Frozen" or g.gone then
		return
	end
	if g.def.isThief then
		thiefThink(self, g)
		return
	end
	if g.state == "Leaving" then
		local exit = g.exitPos or heist.built.entry.Position
		moveToward(g, exit)
		if flatDist(g.root.Position, exit) < 3 then
			despawn(g)
		end
		return
	end

	-- vision changes with power flickers
	local vision = g.baseVision * (if (heist.powerOutUntil or 0) > now then 0.5 else 1)
	if vision ~= g.visionRange then
		g.visionRange = vision
		g.model:SetAttribute("VisionRange", vision)
	end

	if g.def.isDog and g.state ~= "Doze" and g.state ~= "Distracted" then
		dogSniff(self, g, now)
	end

	-- 1. SENSES (asleep or munching guards see nothing)
	local seen, seenDist = nil, math.huge
	if g.state ~= "Doze" and g.state ~= "Distracted" then
		seen, seenDist = bestVisibleRun(g)
	end
	if seen then
		g.suspicion = math.min(1, g.suspicion + suspicionGain(g, seen, seenDist))
		local hrp = runRoot(seen)
		if hrp then
			g.lastKnown = hrp.Position
		end
		g.target = seen
		g.lostSight = 0
	else
		local decay = g.def.suspicionDecay * THINK_DT * (if g.state == "Suspicious" then 0.5 else 1)
		if g.state ~= "Chase" then
			g.suspicion = math.max(0, g.suspicion - decay)
		end
		g.lostSight += THINK_DT
	end
	g.model:SetAttribute("Suspicion", math.floor(g.suspicion * 20) / 20)

	-- 2. STATE LOGIC
	local state = g.state

	if state == "Patrol" or state == "Return" then
		if seen and g.suspicion >= SUSPICIOUS_AT then
			if not g.spottedThisEpisode then
				g.spottedThisEpisode = true
				seen.stats.timesSpotted += 1
				services.HeistService:Event(heist, "Spotted", { guard = g.def.displayName })
			end
			self:SetState(g, "Suspicious", "Suspicious")
			stop(g)
			return
		end
		if state == "Return" then
			local wp = g.route[g.routeIndex]
			moveToward(g, wp.pos)
			if flatDist(g.root.Position, wp.pos) < 2.5 then
				g.spottedThisEpisode = false
				self:SetState(g, "Patrol")
			end
			return
		end
		-- Patrol: walk the route, pause at waypoints, maybe doze off
		local wp = g.route[g.routeIndex]
		if flatDist(g.root.Position, wp.pos) < 2 then
			if g.waitUntil == 0 then
				g.waitUntil = now + wp.wait
				if wp.doze and heist.rng:Chance(g.def.dozeChance) then
					local nap = heist.rng:NextRange(g.def.dozeTime[1], g.def.dozeTime[2])
					g.dozeUntil = now + nap
					g.waitUntil = g.dozeUntil
					self:SetState(g, "Doze", "Doze")
					stop(g)
					return
				end
				if heist.rng:Chance(0.25) then
					self:Say(g, "Patrol")
				end
			end
			if now >= g.waitUntil then
				g.waitUntil = 0
				g.routeIndex = g.routeIndex % #g.route + 1
			else
				stop(g)
				return
			end
		end
		moveToward(g, g.route[g.routeIndex].pos)
	elseif state == "Doze" then
		stop(g)
		if now - g.lastLineAt > 3 then
			self:Say(g, "Doze", true)
		end
		if now >= g.dozeUntil then
			g.waitUntil = 0
			g.routeIndex = g.routeIndex % #g.route + 1
			self:SetState(g, "Patrol")
		end
	elseif state == "Suspicious" then
		stop(g)
		if g.lastKnown then
			faceToward(g, g.lastKnown :: Vector3, 0.35)
		end
		if g.suspicion >= 1 and g.target then
			self:SetState(g, "Chase", "Chase")
			services.HeistService:RaiseAlarm(heist, g)
		elseif g.lostSight > 2.5 and g.stateTime > 1.2 then
			g.searchUntil = 0
			g.spotChecked = false
			self:SetState(g, "Search", "Search")
		elseif g.suspicion <= 0 and g.stateTime > 2 then
			g.routeIndex = nearestRouteIndex(g)
			self:SetState(g, "Return", "Return")
		end
	elseif state == "Search" then
		if seen and g.suspicion >= 0.75 then
			self:SetState(g, "Chase", "Chase")
			services.HeistService:RaiseAlarm(heist, g)
			return
		end
		local goal = g.lastKnown
		if goal and g.searchUntil == 0 then
			moveToward(g, goal)
			if flatDist(g.root.Position, goal) < 3 or g.stateTime > 12 then
				g.searchUntil = now + g.def.searchTime
			end
		else
			if checkHidingSpot(self, g) then
				return
			end
			-- look around
			stop(g)
			g.root.CFrame = g.root.CFrame * CFrame.Angles(0, math.rad(110 * THINK_DT), 0)
			if g.searchUntil == 0 then
				g.searchUntil = now + g.def.searchTime
			end
			if now >= g.searchUntil then
				g.target = nil
				g.suspicion = 0
				g.routeIndex = nearestRouteIndex(g)
				self:SetState(g, "Return", "Return")
			end
		end
	elseif state == "Chase" then
		local target = g.target
		if not target or not isTargetable(target) then
			g.target = nil
			g.searchUntil = 0
			g.spotChecked = false
			if target and target.hidden then
				self:SetState(g, "Search", "Search")
			else
				g.suspicion = 0
				g.routeIndex = nearestRouteIndex(g)
				self:SetState(g, "Return", "Return")
			end
			return
		end
		if g.lostSight > g.def.loseSightTime then
			g.suspicion = 0.7
			g.searchUntil = 0
			g.spotChecked = false
			self:SetState(g, "Search", "Search")
			return
		end
		local hrp = runRoot(target)
		if hrp then
			if (hrp.Position - g.root.Position).Magnitude <= HeistConfig.Catch.Radius then
				self:Say(g, "Catch", true)
				services.HeistService:OnCaught(heist, target, g)
				g.target = nil
				g.suspicion = 0
				g.routeIndex = nearestRouteIndex(g)
				self:SetState(g, "Return")
				return
			end
			moveToward(g, if seen then hrp.Position else (g.lastKnown or hrp.Position))
		end
		if now - g.lastLineAt > 3.5 then
			self:Say(g, "Chase")
		end
	elseif state == "Distracted" then
		local food = g.donut
		if g.eatUntil > 0 then
			stop(g)
			if now >= g.eatUntil then
				g.eatUntil = 0
				g.donut = nil
				g.sharedFood = false
				g.suspicion = 0
				g.routeIndex = nearestRouteIndex(g)
				self:SetState(g, "Return", "Return")
			end
		elseif not food or not food.Parent then
			g.donut = nil
			g.routeIndex = nearestRouteIndex(g)
			self:SetState(g, "Return")
		else
			moveToward(g, food.Position)
			local reach = if g.sharedFood then 5.5 else 3.2
			if flatDist(g.root.Position, food.Position) < reach then
				if not g.sharedFood then
					food:Destroy()
				end
				g.eatUntil = now + g.foodTime
				g.bubble.Text = if g.def.isDog then "*crunch crunch*" else "*munch munch*"
				g.bubble.Visible = true
				g.lastLineAt = now + g.foodTime -- keep the munching bubble up
				services.HeistService:Event(heist, "GuardMunch", { pos = g.root.Position })
			elseif g.stateTime > 15 then
				g.donut = nil
				g.sharedFood = false
				self:SetState(g, "Return")
			end
		end
	end
end

--- Called by HeistService ~10×/second for each live heist.
function GuardService:Step(heist: any)
	if not heist.rayParams then
		heist.rayParams = rayParams(heist)
	end
	local anyGone = false
	for _, g: Guard in heist.guards or {} do
		if g.model.Parent and not g.gone then
			local ok, err = pcall(self.Think, self, g)
			if not ok then
				warn("[GuardService] think error:", err)
			end
		end
		anyGone = anyGone or g.gone
	end
	if anyGone then
		local kept = {}
		for _, g: Guard in heist.guards do
			if not g.gone then
				table.insert(kept, g)
			end
		end
		heist.guards = kept
	end
end

GuardService.THINK_DT = THINK_DT

function GuardService:Init(s)
	services = s
end

-- the Hub's napping Snooze, Biscuit and tourists reuse the guard look (HubLifeService)
GuardService.BuildRig = buildRig

return GuardService
