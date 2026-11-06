--!strict
--[[
	MuseumService — lasers and heavy loot (M9). Any layout can use them; the Museum does.

	LASERS (layout `lasers`, rules in Logic/Security)
	  Thin red beams. Blinking ones switch on and off; the Moon Diamond's beam sweeps along the
	  floor (jump it). Touching a lit beam trips the alarm (or, after the alarm, brings the
	  guards). The security terminal hack switches lasers off together with the cameras.

	HEAVY STATUES (layout `heavy` + `carts`)
	  Too heavy for a bag. Two ways to move one:
	    * a CART: walk the statue's prompt next to a cart to load it, then "Push cart";
	    * a CREWMATE: lift it while a teammate is close by. If they wander off (14 studs) for
	      2 seconds, it slips out of your hands.
	  Either way you're slow. Get it into the getaway van zone and it's secured.
	  Caught, jailed or hiding → you let go; it stays where it fell.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local Security = require(Shared.Logic.Security)
local Loot = require(Shared.Config.Loot)
local HeistConfig = require(Shared.Config.Heist)

local MuseumService = {} :: any
local services: any

local LASER_COLOR = Color3.fromRGB(255, 40, 60)

type Laser = { def: any, part: BasePart, origin: CFrame }
type Cart = { model: Model, base: BasePart, prompt: ProximityPrompt, pusher: any?, statue: any? }
type Statue = {
	id: string,
	item: any,
	part: BasePart,
	prompt: ProximityPrompt,
	state: string, -- "rest" | "carried" | "cart" | "secured"
	carrier: any?, -- the run carrying it (team lift)
	cart: Cart?,
	aloneSince: number?,
}

local function hrpOf(player: Player): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

local function canAct(run: any): boolean
	return run ~= nil and not run.hidden and not run.jailed and not run.escaped and not run.failed and not run.busy
end

local function setHeavy(run: any, mult: number?)
	run.heavyMult = mult
	services.HeistService:ApplySpeed(run)
end

local function helperNear(heist: any, run: any, pos: Vector3, range: number): boolean
	for _, other in heist.runs do
		if other ~= run and canAct(other) then
			local hrp = hrpOf(other.player)
			if hrp and (hrp.Position - pos).Magnitude <= range then
				return true
			end
		end
	end
	return false
end

-- ── building ────────────────────────────────────────────────────────────

local function buildLaser(def: any, origin: CFrame, parent: Instance): Laser
	local p = Create("Part", {
		Name = "Laser",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Material = Enum.Material.Neon,
		Color = LASER_COLOR,
		Size = Vector3.new(0.15, 0.15, 1),
		Parent = parent,
	}) :: BasePart
	return { def = def, part = p, origin = origin }
end

local function placeBeam(l: Laser, a: Vector3, b: Vector3)
	local wa, wb = l.origin * a, l.origin * b
	local len = math.max((wb - wa).Magnitude, 0.1)
	l.part.Size = Vector3.new(0.15, 0.15, len)
	l.part.CFrame = CFrame.lookAt((wa + wb) / 2, wb)
end

local function buildCart(pos: Vector3, origin: CFrame, parent: Instance): Cart
	local L = services.LayoutBuilder
	local model = Create("Model", { Name = "Cart", Parent = parent })
	local base = L.Part({
		Name = "CartBase",
		Size = Vector3.new(4, 1, 6),
		CFrame = origin * CFrame.new(pos + Vector3.new(0, 1.2, 0)),
		Color = Color3.fromRGB(120, 90, 60),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		Parent = model,
	})
	for _, x in { -1.8, 1.8 } do
		for _, z in { -2.3, 2.3 } do
			L.Part({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.5, 1.2, 1.2),
				CFrame = base.CFrame * CFrame.new(x, -0.6, z),
				Color = Color3.fromRGB(30, 30, 30),
				CanCollide = false,
				Parent = model,
			})
		end
	end
	L.Part({
		Name = "Handle",
		Size = Vector3.new(4, 0.3, 0.3),
		CFrame = base.CFrame * CFrame.new(0, 1.6, 3.1),
		Color = Color3.fromRGB(60, 60, 70),
		CanCollide = false,
		Parent = model,
	})
	model.PrimaryPart = base
	local prompt = L.Prompt(base, "Push cart", "Museum cart", 0.2)
	prompt.MaxActivationDistance = 9
	return { model = model, base = base, prompt = prompt, pusher = nil, statue = nil }
end

local function buildStatue(spec: any, origin: CFrame, parent: Instance): Statue?
	local item = Loot.ById[spec.item]
	if not item then
		warn("[Museum] unknown heavy item", spec.item)
		return nil
	end
	local L = services.LayoutBuilder
	local golden = item.rarity == "Legendary" or item.rarity == "Mythic"
	local size = if golden then Vector3.new(3, 6, 3) else Vector3.new(2.5, 4, 2.5)
	local asset = services.LayoutBuilder:FindAsset(item.id)
	local part: BasePart
	if asset and asset:IsA("BasePart") then
		part = asset
		part.Anchored = true
		part.CFrame = origin * CFrame.new(spec.pos + Vector3.new(0, part.Size.Y / 2, 0))
		part.Parent = parent
	else
		part = L.Part({
			Name = item.id,
			Size = size,
			CFrame = origin * CFrame.new(spec.pos + Vector3.new(0, size.Y / 2, 0)),
			Color = if golden then Color3.fromRGB(255, 205, 60) else Color3.fromRGB(240, 240, 245),
			Material = if golden then Enum.Material.Metal else Enum.Material.Marble,
			Parent = parent,
		})
		-- a head so it reads as a statue (welded: it follows when the statue moves)
		local head = L.Part({
			Name = "StatueHead",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size.X * 0.8, size.X * 0.8, size.X * 0.8),
			CFrame = part.CFrame * CFrame.new(0, size.Y / 2 + size.X * 0.3, 0),
			Color = part.Color,
			Material = part.Material,
			CanCollide = false,
			Anchored = false,
			Massless = true,
			Parent = part,
		})
		Create("WeldConstraint", { Part0 = part, Part1 = head, Parent = part })
	end
	local prompt = L.Prompt(part, "Lift", item.name .. " (" .. Format.cash(item.value) .. ", heavy!)", 0.4)
	prompt.MaxActivationDistance = 9
	return { id = spec.id, item = item, part = part, prompt = prompt, state = "rest", carrier = nil, cart = nil }
end

-- ── actions ─────────────────────────────────────────────────────────────

local function dropStatue(heist: any, s: Statue, toast: string?)
	if s.state ~= "carried" then
		return
	end
	local run = s.carrier
	s.state = "rest"
	s.carrier = nil
	s.aloneSince = nil
	s.part.CanCollide = true
	s.prompt.ActionText = "Lift"
	-- put it down on the floor where it is
	local pos = s.part.Position
	local floorY = heist.built.floorY or heist.built.origin.Position.Y
	s.part.CFrame = CFrame.new(pos.X, floorY + s.part.Size.Y / 2, pos.Z)
	if run then
		setHeavy(run, nil)
		if toast and run.player.Parent then
			services.HeistService:Toast(run.player, toast, Color3.fromRGB(255, 170, 90))
		end
	end
end

local function releaseCart(cart: Cart)
	local run = cart.pusher
	cart.pusher = nil
	cart.prompt.ActionText = "Push cart"
	if run then
		setHeavy(run, nil)
	end
end

local function nearestFreeCart(heist: any, pos: Vector3): Cart?
	local best, bestD = nil, 9
	for _, c in heist.carts or {} do
		local d = (c.base.Position - pos).Magnitude
		if not c.statue and d < bestD then
			best, bestD = c, d
		end
	end
	return best
end

local function onLift(heist: any, s: Statue, player: Player)
	local run = services.HeistService:GetActiveRun(heist, player)
	if not canAct(run) or heist.ended then
		return
	end
	if s.state == "carried" then
		if s.carrier == run then
			dropStatue(heist, s)
		end
		return
	end
	if s.state == "secured" then
		return
	end
	local hrp = hrpOf(player)
	if not hrp then
		return
	end
	local cart = if s.state == "rest" then nearestFreeCart(heist, s.part.Position) else nil
	local mode = Security.liftMode(cart ~= nil, helperNear(heist, run, hrp.Position, 10))
	if mode == "cart" and cart then
		s.state = "cart"
		s.cart = cart
		s.part.CanCollide = false
		cart.statue = s
		s.prompt.ActionText = "Lift off cart"
		services.HeistService:Toast(player, "Loaded! Now PUSH the cart to the van.", Color3.fromRGB(140, 255, 160))
	elseif mode == "team" then
		if s.cart then
			s.cart.statue = nil
			s.cart = nil
		end
		s.state = "carried"
		s.carrier = run
		s.part.CanCollide = false
		s.prompt.ActionText = "Put down"
		setHeavy(run, Security.TeamSpeed)
		services.HeistService:Toast(player, "Team lift! Stay close to your crewmate.", Color3.fromRGB(140, 255, 160))
	elseif s.state == "cart" then
		services.HeistService:Toast(player, "Push the cart — it's too heavy to lift alone.")
	else
		services.HeistService:Toast(
			player,
			"Too heavy! Bring a CART over (there's one in this wing) or get a crewmate to help.",
			Color3.fromRGB(255, 200, 90)
		)
	end
end

local function onPush(heist: any, cart: Cart, player: Player)
	local run = services.HeistService:GetActiveRun(heist, player)
	if not canAct(run) or heist.ended then
		return
	end
	if cart.pusher == run then
		releaseCart(cart)
		return
	end
	if cart.pusher then
		return services.HeistService:Toast(player, "Someone's already pushing it!")
	end
	cart.pusher = run
	cart.prompt.ActionText = "Let go"
	setHeavy(run, Security.CartSpeed)
end

local function secure(heist: any, s: Statue, by: any?)
	local value = math.floor(s.item.value * heist.scaling.lootMult + 0.5)
	s.state = "secured"
	local cart = s.cart
	if cart then
		cart.statue = nil
		releaseCart(cart)
	end
	if s.carrier then
		setHeavy(s.carrier, nil)
		s.carrier = nil
	end
	local pos = s.part.Position
	s.part:Destroy()
	services.LootService:SecureItems(
		heist,
		{ { id = s.item.id, name = s.item.name, rarity = s.item.rarity, value = value, weight = 0 } },
		if by then by.player else nil,
		pos
	)
	services.HeistService:Event(heist, "StatueSecured", { name = s.item.name, value = value, pos = pos })
end

-- ── per heist ───────────────────────────────────────────────────────────

--- Build this heist's lasers, statues and carts (after LayoutBuilder built the map).
function MuseumService:Setup(heist: any, resolved: any)
	local origin = CFrame.new(heist.built.origin.Position)
	local parent = heist.built.model
	heist.lasers = {}
	for _, def in resolved.lasers or {} do
		local l = buildLaser(def, origin, parent)
		placeBeam(l, def.a, def.b)
		table.insert(heist.lasers, l)
	end
	heist.carts = {}
	for _, pos in resolved.carts or {} do
		local cart = buildCart(pos, origin, parent)
		cart.prompt.Triggered:Connect(function(player)
			onPush(heist, cart, player)
		end)
		table.insert(heist.carts, cart)
	end
	heist.statues = {}
	for _, spec in resolved.heavy or {} do
		local s = buildStatue(spec, origin, parent)
		if s then
			local statue = s
			statue.prompt.Triggered:Connect(function(player)
				onLift(heist, statue, player)
			end)
			table.insert(heist.statues, statue)
		end
	end
	heist.laserTrips = {}
end

local function inVan(heist: any, pos: Vector3): boolean
	return services.LootService.inZone(heist.built.vanZone, pos)
end

local function laserStep(heist: any, now: number)
	if #heist.lasers == 0 then
		return
	end
	local t = now - heist.startClock
	local off = (heist.camerasOffUntil or 0) > now
	for _, l in heist.lasers do
		local on = not off and Security.laserOn(l.def, t)
		local a, b = Security.segment(l.def, t)
		if l.def.move then
			placeBeam(l, a, b)
		end
		l.part.Transparency = if on then 0.15 else 1
		if on then
			local wa, wb = l.origin * a, l.origin * b
			for player, run in heist.runs do
				if canAct(run) or run.busy then
					local hrp = hrpOf(player)
					local last = heist.laserTrips[player] or 0
					if
						hrp
						and now - last > HeistConfig.Objectives.LaserTripCooldown
						and Security.touches(wa, wb, hrp.Position)
					then
						heist.laserTrips[player] = now
						services.HeistService:Event(
							heist,
							"LaserTripped",
							{ player = player.UserId, pos = hrp.Position }
						)
						if heist.alarmRaised then
							services.GuardService:AlertAll(heist, hrp.Position)
						else
							services.HeistService:RaiseAlarm(heist, nil, "A laser")
						end
					end
				end
			end
		end
	end
end

local function heavyStep(heist: any, now: number)
	local floorY = heist.built.floorY or heist.built.origin.Position.Y
	for _, cart in heist.carts do
		local run = cart.pusher
		if run and (not canAct(run) or not run.player.Parent) then
			releaseCart(cart)
			run = nil
		end
		if run then
			local hrp = hrpOf(run.player)
			if hrp then
				local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
				look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
				local at = Vector3.new(hrp.Position.X, floorY + 1.2, hrp.Position.Z) + look * 4.5
				cart.model:PivotTo(CFrame.lookAt(at, at + look))
			end
		end
		if cart.statue then
			local s = cart.statue
			s.part.CFrame = cart.base.CFrame * CFrame.new(0, 0.5 + s.part.Size.Y / 2, 0)
			if inVan(heist, cart.base.Position) then
				secure(heist, s, cart.pusher)
			end
		end
	end
	for _, s in heist.statues do
		if s.state == "carried" then
			local run = s.carrier
			if not canAct(run) or not run.player.Parent then
				dropStatue(heist, s)
				continue
			end
			local hrp = hrpOf(run.player)
			if hrp then
				s.part.CFrame = hrp.CFrame * CFrame.new(0, 0.5, -3)
				if helperNear(heist, run, hrp.Position, Security.HelperRange) then
					s.aloneSince = nil
				elseif not s.aloneSince then
					s.aloneSince = now
				elseif now - s.aloneSince > Security.HelperGrace then
					dropStatue(heist, s, "It slipped! Too heavy without your crewmate close by.")
					continue
				end
				if inVan(heist, hrp.Position) then
					secure(heist, s, run)
				end
			end
		end
	end
end

--- Called by HeistService:Step every frame.
function MuseumService:Step(heist: any)
	if not heist.lasers then
		return
	end
	local now = os.clock()
	laserStep(heist, now)
	heavyStep(heist, now)
end

function MuseumService:Init(s)
	services = s
end

return MuseumService
