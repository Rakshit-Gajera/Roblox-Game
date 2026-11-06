--!strict
--[[
	LootService — loot items, bags, throwing, and securing loot at the getaway van (prompt §4.7).

	SERVER AUTHORITY: a bag's contents and value live only here (in Run.bag / worldBags).
	The client never tells us what is in a bag; it only asks to drop or throw "my bag".
	Thrown bags are physics parts owned by the server (SetNetworkOwner(nil)).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Bag = require(Shared.Logic.Bag)
local LootRoll = require(Shared.Logic.LootRoll)
local Rarity = require(Shared.Config.Rarity)
local HeistConfig = require(Shared.Config.Heist)
local Format = require(Shared.Util.Format)

local LootService = {} :: any
local services: any

export type WorldBag = {
	part: BasePart,
	bag: Bag.Bag,
	prompt: ProximityPrompt,
	landed: boolean,
	thrower: Player?,
}

local BAG_COLOR = Color3.fromRGB(150, 105, 60)

local function hrpOf(player: Player): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

local function inZone(zone: { cframe: CFrame, size: Vector3 }, pos: Vector3): boolean
	local p = zone.cframe:PointToObjectSpace(pos)
	local h = zone.size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end
LootService.inZone = inZone

-- ── loot items in the level ─────────────────────────────────────────────

local function buildLootPart(item: any, pos: Vector3, parent: Instance): BasePart
	local rarity = Rarity[item.rarity]
	local s = 0.9 + item.weight * 0.3
	local asset = services.LayoutBuilder:FindAsset("Loot_" .. item.id)
	local main: BasePart
	if asset and asset:IsA("BasePart") then
		main = asset
		main.Anchored = true
		main.CFrame = CFrame.new(pos)
		main.Parent = parent
	else
		main = Create("Part", {
			Name = item.id,
			Size = Vector3.new(s, s, s),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(25), 0),
			Color = item.color or rarity.color,
			Material = if rarity.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			Anchored = true,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	main:SetAttribute("Rarity", item.rarity)
	main:SetAttribute("LootName", item.name)
	if rarity.glow then
		Create("PointLight", { Color = rarity.color, Range = 8, Brightness = 1.5, Parent = main })
	end
	Create("BillboardGui", {
		Size = UDim2.fromOffset(160, 40),
		StudsOffsetWorldSpace = Vector3.new(0, s / 2 + 1.2, 0),
		MaxDistance = 28,
		LightInfluence = 0,
		Parent = main,
	}, {
		Create("TextLabel", {
			Size = UDim2.fromScale(1, 0.55),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			Text = item.name,
			TextColor3 = rarity.color,
			TextStrokeTransparency = 0.3,
		}),
		Create("TextLabel", {
			Position = UDim2.fromScale(0, 0.55),
			Size = UDim2.fromScale(1, 0.45),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			Text = Format.cash(item.value),
			TextColor3 = Color3.fromRGB(140, 255, 140),
			TextStrokeTransparency = 0.3,
		}),
	})
	return main
end

--- Roll and place an item on every loot spot. Sets heist.spawnedValue and heist.lootTarget.
function LootService:SpawnLoot(heist: any)
	local rng = heist.rng:Fork("loot")
	local total = 0
	heist.lootItems = {}
	for _, spot in heist.built.lootSpots do
		local item = LootRoll.rollSpot(rng, spot.tag, spot.boost)
		if not item then
			continue
		end
		local value = math.floor(item.value * heist.scaling.lootMult + 0.5)
		local entry = { id = item.id, name = item.name, rarity = item.rarity, value = value, weight = item.weight }
		local p = buildLootPart(entry, spot.pos, heist.built.loot)
		total += value

		local prompt = Create("ProximityPrompt", {
			ActionText = "Grab",
			ObjectText = string.format("%s (%s)", item.name, Format.cash(value)),
			HoldDuration = 0.2 + 0.12 * item.weight,
			MaxActivationDistance = 8,
			RequiresLineOfSight = false,
			Parent = p,
		}) :: ProximityPrompt
		prompt.Triggered:Connect(function(player)
			self:TryGrab(heist, player, p, entry)
		end)
		heist.lootItems[p] = entry
	end
	heist.spawnedValue = total
	heist.lootTarget = math.floor(total * heist.target.lootTargetRatio / 5 + 0.5) * 5
end

function LootService:TryGrab(heist: any, player: Player, p: BasePart, entry: any)
	local run = services.HeistService:GetActiveRun(heist, player)
	if not run or not p.Parent then
		return
	end
	local hrp = hrpOf(player)
	if not hrp or (hrp.Position - p.Position).Magnitude > 12 then
		services.HeistService:Reject(player, "Grab", "too far")
		return
	end
	if not Bag.add(run.bag, entry) then
		services.HeistService:Toast(
			player,
			"Bag full! Stash it at the van or throw it (Q).",
			Color3.fromRGB(255, 180, 80)
		)
		return
	end
	heist.lootItems[p] = nil
	local pos = p.Position
	p:Destroy()
	self:UpdateBagVisual(run)
	services.HeistService:ApplySpeed(run)
	services.HeistService:Event(heist, "LootGrabbed", {
		player = player.UserId,
		name = entry.name,
		rarity = entry.rarity,
		value = entry.value,
		pos = pos,
	})
	services.TelemetryService:Funnel(player, "LootGrabbed")
end

-- ── the bag on your back ────────────────────────────────────────────────

function LootService:UpdateBagVisual(run: any)
	local char = run.player.Character
	if not char then
		return
	end
	local existing = char:FindFirstChild("LootBag")
	if Bag.isEmpty(run.bag) then
		if existing then
			existing:Destroy()
		end
		char:SetAttribute("BagValue", 0)
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local fill = Bag.fill(run.bag)
	local size = 1.4 + fill * 1.6
	local bagPart = existing :: BasePart?
	if not bagPart then
		local p = Create("Part", {
			Name = "LootBag",
			Shape = Enum.PartType.Ball,
			Color = BAG_COLOR,
			Material = Enum.Material.Fabric,
			CanCollide = false,
			CanQuery = false,
			Massless = true,
		}) :: Part
		bagPart = p
	end
	local b = bagPart :: BasePart
	b.Size = Vector3.new(size, size, size)
	local weld = b:FindFirstChildOfClass("Weld")
	if weld then
		weld:Destroy()
	end
	b.CFrame = torso.CFrame * CFrame.new(0, 0.2, 0.6 + size / 2)
	b.Parent = char
	Create("Weld", { Part0 = torso, Part1 = b, C0 = CFrame.new(0, 0.2, 0.6 + size / 2), Parent = b })
	char:SetAttribute("BagValue", run.bag.value)
end

-- ── bags in the world (dropped or thrown) ───────────────────────────────

local function createWorldBag(self: any, heist: any, items: { Bag.BagItem }, cf: CFrame, thrower: Player?): WorldBag
	local bag = Bag.new(math.huge)
	for _, it in items do
		Bag.add(bag, it)
	end
	local size = 1.6 + math.clamp(bag.weight / HeistConfig.Bag.BaseCapacity, 0, 1) * 1.2
	local p = Create("Part", {
		Name = "DroppedBag",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		CFrame = cf,
		Color = BAG_COLOR,
		Material = Enum.Material.Fabric,
		CanCollide = true,
		Parent = heist.built.fx,
	}) :: Part
	p.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.8, 0.15)
	local prompt = Create("ProximityPrompt", {
		ActionText = "Pick up",
		ObjectText = "Loot bag (" .. Format.cash(bag.value) .. ")",
		HoldDuration = 0.15,
		MaxActivationDistance = HeistConfig.Bag.PickupRange,
		RequiresLineOfSight = false,
		Parent = p,
	}) :: ProximityPrompt
	local wb: WorldBag = { part = p, bag = bag, prompt = prompt, landed = false, thrower = thrower }
	heist.worldBags[p] = wb
	p:SetNetworkOwner(nil)
	prompt.Triggered:Connect(function(player)
		self:PickUpWorldBag(heist, player, wb)
	end)
	return wb
end

function LootService:PickUpWorldBag(heist: any, player: Player, wb: WorldBag)
	local run = services.HeistService:GetActiveRun(heist, player)
	if not run or not wb.part.Parent then
		return
	end
	local hrp = hrpOf(player)
	if not hrp or (hrp.Position - wb.part.Position).Magnitude > HeistConfig.Bag.PickupRange + 4 then
		services.HeistService:Reject(player, "PickUpBag", "too far")
		return
	end
	local moved = Bag.merge(run.bag, wb.bag)
	if moved == 0 then
		services.HeistService:Toast(player, "Your bag is too full to carry that!", Color3.fromRGB(255, 180, 80))
		return
	end
	if Bag.isEmpty(wb.bag) then
		heist.worldBags[wb.part] = nil
		wb.part:Destroy()
	else
		wb.prompt.ObjectText = "Loot bag (" .. Format.cash(wb.bag.value) .. ")"
		services.HeistService:Toast(player, "Couldn't fit everything — some loot is still in the bag.")
	end
	self:UpdateBagVisual(run)
	services.HeistService:ApplySpeed(run)
	services.HeistService:Event(heist, "BagPickedUp", { player = player.UserId })
end

--- Drop (velocity = nil) or throw your bag.
function LootService:ReleaseBag(heist: any, run: any, direction: Vector3?): boolean
	if Bag.isEmpty(run.bag) then
		return false
	end
	local hrp = hrpOf(run.player)
	if not hrp then
		return false
	end
	local items = Bag.take(run.bag)
	local start: CFrame
	if direction then
		start = CFrame.new(hrp.Position + Vector3.new(0, 2, 0) + Vector3.new(direction.X, 0, direction.Z).Unit * 2)
	else
		start = CFrame.new(hrp.Position + hrp.CFrame.LookVector * 2.5 + Vector3.new(0, -0.5, 0))
	end
	local wb = createWorldBag(self, heist, items, start, run.player)
	if direction then
		-- flatten the aim a bit so throws arc nicely instead of straight up/down
		local flatDir = Vector3.new(direction.X, 0, direction.Z)
		flatDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else hrp.CFrame.LookVector
		local up = math.clamp(direction.Y, -0.3, 0.8)
		wb.part.AssemblyLinearVelocity = flatDir * HeistConfig.Bag.ThrowSpeed
			+ Vector3.new(0, HeistConfig.Bag.ThrowUpSpeed + up * 20, 0)
		run.stats.bagsThrown += 1
		services.HeistService:Event(heist, "BagThrown", { player = run.player.UserId, from = start.Position })
		self:WatchLanding(heist, wb)
	else
		wb.landed = true
		services.HeistService:Event(heist, "BagDropped", { player = run.player.UserId })
	end
	self:UpdateBagVisual(run)
	services.HeistService:ApplySpeed(run)
	return true
end

--- Wait for a thrown bag to settle: it makes noise when it lands.
function LootService:WatchLanding(heist: any, wb: WorldBag)
	task.spawn(function()
		local started = os.clock()
		task.wait(0.3)
		while wb.part.Parent and os.clock() - started < 4 do
			if wb.part.AssemblyLinearVelocity.Magnitude < 2 then
				break
			end
			task.wait(0.1)
		end
		if not wb.part.Parent or heist.ended then
			return
		end
		wb.landed = true
		services.GuardService:OnNoise(heist, wb.part.Position, HeistConfig.Noise.LandRadius)
		services.HeistService:Event(heist, "Noise", { pos = wb.part.Position, radius = HeistConfig.Noise.LandRadius })
		services.HeistService:Event(heist, "BagLanded", { pos = wb.part.Position })
	end)
end

--- Confiscate everything a caught player was carrying.
function LootService:Confiscate(run: any): { Bag.BagItem }
	local items = Bag.take(run.bag)
	self:UpdateBagVisual(run)
	return items
end

-- ── securing loot at the van ────────────────────────────────────────────

local function secureItems(heist: any, items: { Bag.BagItem }, by: Player?, pos: Vector3)
	local value = 0
	for _, it in items do
		table.insert(heist.secured, it)
		value += it.value
	end
	heist.securedValue += value
	if value > 0 then
		services.HeistService:Event(heist, "Secured", {
			player = by and by.UserId,
			value = value,
			total = heist.securedValue,
			pos = pos,
		})
	end
end

--- Move a run's bag into the van.
function LootService:SecureRun(heist: any, run: any)
	if Bag.isEmpty(run.bag) then
		return
	end
	local hrp = hrpOf(run.player)
	secureItems(heist, Bag.take(run.bag), run.player, if hrp then hrp.Position else heist.built.vanZone.cframe.Position)
	self:UpdateBagVisual(run)
	services.HeistService:ApplySpeed(run)
end

--- Called ~5×/second: walking into the van zone, or a bag landing in it, secures loot.
function LootService:ZoneTick(heist: any)
	local zone = heist.built.vanZone
	for _, run in heist.runs do
		if not run.jailed and not Bag.isEmpty(run.bag) then
			local hrp = hrpOf(run.player)
			if hrp and inZone(zone, hrp.Position) then
				self:SecureRun(heist, run)
			end
		end
	end
	for p, wb in heist.worldBags do
		if p.Parent and inZone(zone, p.Position) then
			heist.worldBags[p] = nil
			secureItems(heist, Bag.take(wb.bag), wb.thrower, p.Position)
			p:Destroy()
		elseif p.Parent and p.Position.Y < heist.built.floorY - 30 then
			-- fell out of the world: put it back near the van so loot is never lost to physics
			p.AssemblyLinearVelocity = Vector3.zero
			p.CFrame = zone.cframe * CFrame.new(0, 2, 16)
		end
	end
end

function LootService:Init(s)
	services = s
end

return LootService
