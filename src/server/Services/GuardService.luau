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
	  Any calm state ──donut lands nearby──▶ Distracted (walks over, eats, ignores everything) ─▶ Return

	SUSPICION: a 0..1 meter. Seeing a player fills it (faster when close, when they sprint, or
	carry a heavy bag). At 0.25 the guard turns to look ("?"). At 1.0 he chases ("!") and the
	heist alarm goes off. When he sees nobody, it drains.

	VISION: a cone (range + angle from Config/Guards) plus a raycast so walls and hiding spots
	block sight. The same numbers go to the client as attributes so it can draw the cone.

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

export type GuardState = "Patrol" | "Doze" | "Suspicious" | "Search" | "Chase" | "Return" | "Distracted" | "Frozen"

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
	eatUntil: number,
	searchUntil: number,
	spottedThisEpisode: boolean,
	visionRange: number,
	visionAngle: number,
	path: { Vector3 }?,
	pathIndex: number,
	pathGoal: Vector3?,
	pathTime: number,
	pathComputing: boolean,
	lastLineAt: number,
	bubbleToken: number,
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
	Frozen = { text = "", color = Color3.new(1, 1, 1) },
}

local THINK_DT = 0.1
local SUSPICIOUS_AT = 0.25
local FEEL_RADIUS = 2.8 -- bumping into a guard always gets noticed, even from behind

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
	return run ~= nil and not run.jailed and not run.escaped and run.hidden == nil and runRoot(run) ~= nil
end

local function pickLine(g: Guard, key: string): string?
	local lines = g.def.lines[key]
	if not lines or #lines == 0 then
		return nil
	end
	return lines[g.heist.rng:NextInteger(1, #lines)]
end

--- Show a speech bubble for a few seconds.
function GuardService:Say(g: Guard, key: string, force: boolean?)
	local now = os.clock()
	if not force and now - g.lastLineAt < 1.5 then
		return
	end
	local line = pickLine(g, key)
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

local function buildRig(def: GuardsConfig.GuardTypeDef, cf: CFrame): (Model, BasePart, Humanoid, BasePart)
	local model = Create("Model", { Name = def.displayName })
	local root = Create("Part", {
		Name = "HumanoidRootPart",
		Size = Vector3.new(2, 2, 1),
		Transparency = 1,
		CFrame = cf * CFrame.new(0, 3, 0),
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

	local skin = Color3.fromRGB(255, 205, 160)
	bodyPart("Torso", Vector3.new(2.6, 3, 1.6), CFrame.new(0, 0.4, 0), def.color)
	bodyPart("LegL", Vector3.new(1, 1.9, 1.1), CFrame.new(-0.6, -2.05, 0), Color3.fromRGB(40, 40, 50))
	bodyPart("LegR", Vector3.new(1, 1.9, 1.1), CFrame.new(0.6, -2.05, 0), Color3.fromRGB(40, 40, 50))
	bodyPart("ArmL", Vector3.new(0.8, 2.6, 0.9), CFrame.new(-1.75, 0.4, 0), def.color)
	bodyPart("ArmR", Vector3.new(0.8, 2.6, 0.9), CFrame.new(1.75, 0.4, 0), def.color)
	local head = bodyPart("Head", Vector3.new(2, 2, 2), CFrame.new(0, 2.9, 0), skin, Enum.PartType.Ball)
	bodyPart("Cap", Vector3.new(2.1, 0.6, 2.1), CFrame.new(0, 3.85, 0), def.color)
	bodyPart("Brim", Vector3.new(2.1, 0.15, 1), CFrame.new(0, 3.6, -1.2), Color3.fromRGB(30, 30, 40))
	bodyPart("EyeL", Vector3.new(0.3, 0.42, 0.1), CFrame.new(-0.38, 3.05, -0.95), Color3.fromRGB(20, 20, 20))
	bodyPart("EyeR", Vector3.new(0.3, 0.42, 0.1), CFrame.new(0.38, 3.05, -0.95), Color3.fromRGB(20, 20, 20))
	bodyPart("Badge", Vector3.new(0.5, 0.5, 0.1), CFrame.new(0.65, 1.1, -0.82), Color3.fromRGB(255, 210, 60))

	local humanoid = Create("Humanoid", {
		RigType = Enum.HumanoidRigType.R15,
		HipHeight = 2,
		DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None,
		HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff,
		BreakJointsOnDeath = false,
		RequiresNeck = false,
		WalkSpeed = def.walkSpeed,
		Parent = model,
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
	model.PrimaryPart = root
	return model, root, humanoid, head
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

--- Spawn the heist's guards. Guard i walks route ((i-1) mod #routes)+1, starting at a spread-out waypoint.
function GuardService:SpawnGuards(heist: any, guardTypes: { string }, visionMult: number)
	local built = heist.built
	heist.guards = {}
	for i, typeId in guardTypes do
		local def = GuardsConfig[typeId]
		if not def then
			warn("[GuardService] unknown guard type", typeId)
			continue
		end
		local route = built.routes[(i - 1) % #built.routes + 1]
		local startIndex = ((i - 1) * 3) % #route + 1
		local startPos = route[startIndex].pos

		local model, root, humanoid, head = buildRig(def, CFrame.new(startPos))
		local icon, bubble = buildOverhead(head, def.displayName)
		model:SetAttribute("GuardType", def.id)
		model:SetAttribute("VisionRange", def.visionRange * visionMult)
		model:SetAttribute("VisionAngle", def.visionAngle)
		model:SetAttribute("State", "Patrol")
		model:SetAttribute("HeistId", heist.id)
		model.Parent = built.guards
		root:SetNetworkOwner(nil) -- the server simulates guards
		CollectionService:AddTag(model, "Guard")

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
			state = "Patrol",
			stateTime = 0,
			suspicion = 0,
			target = nil,
			lastKnown = nil,
			lostSight = 0,
			waitUntil = 0,
			dozeUntil = 0,
			donut = nil,
			eatUntil = 0,
			searchUntil = 0,
			spottedThisEpisode = false,
			visionRange = def.visionRange * visionMult,
			visionAngle = def.visionAngle,
			path = nil,
			pathIndex = 1,
			pathGoal = nil,
			pathTime = 0,
			pathComputing = false,
			lastLineAt = 0,
			bubbleToken = 0,
		}
		table.insert(heist.guards, g)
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

--- Can guard g see this run right now? Returns visible, distance.
function GuardService:CanSee(g: Guard, run: any): (boolean, number)
	local hrp = runRoot(run)
	if not hrp or not isTargetable(run) then
		return false, math.huge
	end
	local eye = g.root.Position + Vector3.new(0, 2.6, 0)
	local targetPos = hrp.Position
	local dist = (targetPos - g.root.Position).Magnitude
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
			AgentRadius = 1.8,
			AgentHeight = 6,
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
	local from = g.root.Position - Vector3.new(0, 1, 0)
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
	if g.state == "Chase" then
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

-- ── events from other systems ───────────────────────────────────────────

--- A noise happened at `pos` (sprinting, a bag landing...). Guards in range react.
function GuardService:OnNoise(heist: any, pos: Vector3, radius: number)
	for _, g: Guard in heist.guards or {} do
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
		end
	end
end

--- A donut landed. The closest calm guard who loves donuts goes for it.
function GuardService:OnDonutLanded(heist: any, donut: BasePart): boolean
	local best: Guard? = nil
	local bestD = math.huge
	for _, g: Guard in heist.guards or {} do
		local calm = g.state == "Patrol" or g.state == "Return" or g.state == "Suspicious" or g.state == "Search"
		local d = (g.root.Position - donut.Position).Magnitude
		if calm and d <= g.def.donutRadius and d < bestD then
			best, bestD = g, d
		end
	end
	if best then
		best.donut = donut
		best.eatUntil = 0
		best.target = nil
		self:SetState(best, "Distracted", "Donut")
		return true
	end
	return false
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
			g.lastKnown = spotPos + (g.root.Position - spotPos).Unit * 4
			g.searchUntil = 0
			g.suspicion = 0.6
			self:SetState(g, "Search", "Search")
		end
	end
end

--- Everyone calm down (after a jailbreak, etc.)
function GuardService:ForgetRun(heist: any, run: any)
	for _, g: Guard in heist.guards or {} do
		if g.target == run then
			g.target = nil
			g.suspicion = 0
			self:SetState(g, "Return", "Return")
		end
	end
end

function GuardService:FreezeAll(heist: any)
	for _, g: Guard in heist.guards or {} do
		self:SetState(g, "Frozen")
		stop(g)
	end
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
	return g.def.suspicionRate * mult * THINK_DT
end

function GuardService:Think(g: Guard)
	local heist = g.heist
	local now = os.clock()
	g.stateTime += THINK_DT
	g.humanoid.WalkSpeed = speedFor(g)

	if g.state == "Frozen" then
		return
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
		local donut = g.donut
		if g.eatUntil > 0 then
			stop(g)
			if now >= g.eatUntil then
				g.eatUntil = 0
				g.donut = nil
				g.suspicion = 0
				g.routeIndex = nearestRouteIndex(g)
				self:SetState(g, "Return", "Return")
			end
		elseif not donut or not donut.Parent then
			g.donut = nil
			g.routeIndex = nearestRouteIndex(g)
			self:SetState(g, "Return")
		else
			moveToward(g, donut.Position)
			if flatDist(g.root.Position, donut.Position) < 3.2 then
				donut:Destroy()
				g.eatUntil = now + g.def.donutEatTime
				g.bubble.Text = "*munch munch*"
				g.bubble.Visible = true
				g.lastLineAt = now + g.def.donutEatTime -- keep the munching bubble up
				services.HeistService:Event(heist, "GuardMunch", { pos = g.root.Position })
			elseif g.stateTime > 15 then
				g.donut = nil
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
	for _, g: Guard in heist.guards or {} do
		if g.model.Parent then
			local ok, err = pcall(self.Think, self, g)
			if not ok then
				warn("[GuardService] think error:", err)
			end
		end
	end
end

GuardService.THINK_DT = THINK_DT

function GuardService:Init(s)
	services = s
end

return GuardService
