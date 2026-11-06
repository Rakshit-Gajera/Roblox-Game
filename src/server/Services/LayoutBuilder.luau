--!strict
--[[
	LayoutBuilder — turns layout data (src/shared/Layouts) into a real map.

	Placeholder rule (prompt §14.2): for every prop with an `asset` name, we first look for a
	Model with that exact name in ReplicatedStorage.Assets. If it exists we clone it; otherwise
	we build a colour-coded block. So the owner can swap in art without code changes.

	Each heist gets its own copy of the map at a far-away origin, so solo players never overlap.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local HeistConfig = require(Shared.Config.Heist)

local LayoutBuilder = {} :: any

export type HideSpot = {
	kind: string,
	part: BasePart,
	prompt: ProximityPrompt,
	inside: CFrame,
	exit: CFrame,
	occupant: Player?,
}

export type RoutePoint = { pos: Vector3, wait: number, doze: boolean }

export type Built = {
	model: Model,
	geometry: Folder,
	loot: Folder,
	guards: Folder,
	fx: Folder,
	interact: Folder,
	origin: CFrame,
	floorY: number,
	spawn: CFrame,
	vanModel: Model,
	vanPrompt: ProximityPrompt,
	vanZone: { cframe: CFrame, size: Vector3 },
	jailInside: CFrame,
	jailExit: CFrame,
	jailPrompt: ProximityPrompt,
	hideSpots: { HideSpot },
	donutPickups: { { part: BasePart, prompt: ProximityPrompt } },
	disguisePickups: { { part: BasePart, prompt: ProximityPrompt } },
	objectives: { Objective },
	cameraSpots: { { cframe: CFrame } },
	routes: { { RoutePoint } }, -- one per guard (already chosen by Placement)
	lootSpots: { { pos: Vector3, tag: string, boost: number, locked: string? } },
	entry: CFrame, -- the front door, where shift-change guards and Copycats walk in
}

export type Objective = {
	id: string,
	kind: string, -- Safe | Vault | DisplayCase | Terminal | LockedDoor
	part: BasePart, -- the thing you interact with
	prompt: ProximityPrompt,
	extra: { BasePart }, -- parts removed when it opens (glass lid, door)
	done: boolean,
	busyBy: Player?,
}

local function assetsFolder(): Instance?
	return ReplicatedStorage:FindFirstChild("Assets")
end

--- Clone a model from ReplicatedStorage.Assets if the owner added one.
function LayoutBuilder:FindAsset(name: string?): Instance?
	if not name then
		return nil
	end
	local folder = assetsFolder()
	local found = folder and folder:FindFirstChild(name)
	if found and (found:IsA("Model") or found:IsA("BasePart")) then
		return found:Clone()
	end
	return nil
end

local function anchorAll(inst: Instance)
	if inst:IsA("BasePart") then
		inst.Anchored = true
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
end

local function material(name: string?): Enum.Material
	if name then
		local ok, value = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and value then
			return value
		end
	end
	return Enum.Material.SmoothPlastic
end

local function part(props: { [string]: any }): Part
	local p = Create("Part", {
		Anchored = true,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
		Material = Enum.Material.SmoothPlastic,
	})
	for k, v in props do
		if k ~= "Parent" then
			(p :: any)[k] = v
		end
	end
	p.Parent = props.Parent
	return p
end

-- Build one box from layout data: real asset if present, otherwise a placeholder part.
local function buildBox(box: any, origin: CFrame, parent: Instance, slippery: boolean?)
	local cf = origin * CFrame.new(box.pos) * CFrame.Angles(0, math.rad(box.yaw or 0), 0)
	if slippery and box.slippery then
		-- Slippery Floors modifier: an icy floor (low friction that wins against shoes)
		local p = part({
			Name = box.name,
			Size = box.size,
			CFrame = cf,
			Color = box.color:Lerp(Color3.fromRGB(170, 220, 255), 0.35),
			Material = Enum.Material.Glass,
			Reflectance = 0.15,
			Parent = parent,
		})
		p.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.02, 0.3, 100, 1)
		return
	end
	local asset = LayoutBuilder:FindAsset(box.asset)
	if asset then
		anchorAll(asset)
		if asset:IsA("Model") then
			asset:PivotTo(cf)
		elseif asset:IsA("BasePart") then
			asset.CFrame = cf
		end
		asset.Parent = parent
		return
	end
	part({
		Name = box.name,
		Size = box.size,
		CFrame = cf,
		Color = box.color,
		Material = material(box.material),
		Transparency = box.transparency or 0,
		CanCollide = if box.collide == nil then true else box.collide,
		Shape = if box.shape then (Enum.PartType :: any)[box.shape] else Enum.PartType.Block,
		Parent = parent,
	})
end

local function buildSign(sign: any, origin: CFrame, parent: Instance)
	local p = part({
		Name = "Sign",
		Size = sign.size,
		CFrame = origin * CFrame.new(sign.pos),
		Color = Color3.fromRGB(40, 40, 60),
		CanCollide = false,
		Parent = parent,
	})
	Create("SurfaceGui", {
		Face = Enum.NormalId.Back, -- signs face +Z (towards the street)
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
		Parent = p,
	}, {
		Create("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = sign.text,
			TextColor3 = sign.color,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}),
	})
end

local function buildLight(light: any, origin: CFrame, parent: Instance)
	local p = part({
		Name = "Light",
		Size = Vector3.new(1, 0.3, 1),
		CFrame = origin * CFrame.new(light.pos),
		Color = Color3.fromRGB(255, 245, 210),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	Create("PointLight", {
		Range = light.range,
		Brightness = light.brightness,
		Color = Color3.fromRGB(255, 240, 215),
		Shadows = true,
		Parent = p,
	})
end

local function newPrompt(parent: Instance, action: string, object: string, hold: number?): ProximityPrompt
	return Create("ProximityPrompt", {
		ActionText = action,
		ObjectText = object,
		HoldDuration = hold or 0,
		MaxActivationDistance = 8,
		RequiresLineOfSight = false,
		Parent = parent,
	})
end

-- The getaway van. Its zone is where loot gets "secured".
local function buildVan(cf: CFrame, parent: Instance): (Model, BasePart)
	local asset = LayoutBuilder:FindAsset("GetawayVan")
	if asset and asset:IsA("Model") then
		anchorAll(asset)
		asset:PivotTo(cf)
		asset.Parent = parent
		local main = asset.PrimaryPart or asset:FindFirstChildWhichIsA("BasePart", true)
		assert(main, "GetawayVan asset needs at least one part")
		return asset, main :: BasePart
	end

	local van = Create("Model", { Name = "GetawayVan" })
	local teal = Color3.fromRGB(70, 200, 190)
	local body = part({
		Name = "Body",
		Size = Vector3.new(9, 6.5, 15),
		CFrame = cf * CFrame.new(0, 4.5, 1.5),
		Color = teal,
		Parent = van,
	})
	part({
		Name = "Cab",
		Size = Vector3.new(9, 5, 4.5),
		CFrame = cf * CFrame.new(0, 3.7, -8.2),
		Color = teal,
		Parent = van,
	})
	part({
		Name = "Windshield",
		Size = Vector3.new(8, 2.4, 0.3),
		CFrame = cf * CFrame.new(0, 5, -10.5),
		Color = Color3.fromRGB(30, 40, 60),
		Material = Enum.Material.Glass,
		Parent = van,
	})
	for _, x in { -4.6, 4.6 } do
		for _, z in { -7, 6 } do
			part({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.4, 3, 3),
				CFrame = cf * CFrame.new(x, 1.5, z),
				Color = Color3.fromRGB(30, 30, 35),
				Parent = van,
			})
		end
	end
	Create("SurfaceGui", {
		Face = Enum.NormalId.Right,
		PixelsPerStud = 30,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		Parent = body,
	}, {
		Create("TextLabel", {
			Size = UDim2.fromScale(1, 0.5),
			Position = UDim2.fromScale(0, 0.25),
			BackgroundTransparency = 1,
			Text = "TOTALLY NORMAL VAN",
			TextColor3 = Color3.fromRGB(255, 255, 255),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}),
	})
	Create("SurfaceGui", {
		Face = Enum.NormalId.Left,
		PixelsPerStud = 30,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		Parent = body,
	}, {
		Create("TextLabel", {
			Size = UDim2.fromScale(1, 0.5),
			Position = UDim2.fromScale(0, 0.25),
			BackgroundTransparency = 1,
			Text = "GETAWAY →",
			TextColor3 = Color3.fromRGB(255, 255, 255),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}),
	})
	van.PrimaryPart = body
	van.Parent = parent
	return van, body
end

local function buildJail(pos: CFrame, parent: Instance): ProximityPrompt
	local jail = Create("Model", { Name = "JailCell", Parent = parent })
	local grey = Color3.fromRGB(120, 120, 130)
	part({
		Name = "Floor",
		Size = Vector3.new(10, 0.4, 10),
		CFrame = pos * CFrame.new(0, 0.2, 0),
		Color = grey,
		Material = Enum.Material.Concrete,
		Parent = jail,
	})
	part({
		Name = "Roof",
		Size = Vector3.new(10, 0.4, 10),
		CFrame = pos * CFrame.new(0, 9.8, 0),
		Color = grey,
		Parent = jail,
	})
	part({
		Name = "Back",
		Size = Vector3.new(10, 10, 0.6),
		CFrame = pos * CFrame.new(0, 5, -4.7),
		Color = grey,
		Material = Enum.Material.Brick,
		Parent = jail,
	})
	part({
		Name = "Side",
		Size = Vector3.new(0.6, 10, 10),
		CFrame = pos * CFrame.new(-4.7, 5, 0),
		Color = grey,
		Material = Enum.Material.Brick,
		Parent = jail,
	})
	part({
		Name = "Side",
		Size = Vector3.new(0.6, 10, 10),
		CFrame = pos * CFrame.new(4.7, 5, 0),
		Color = grey,
		Material = Enum.Material.Brick,
		Parent = jail,
	})
	for i = -4, 4 do
		part({
			Name = "Bar",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(10, 0.4, 0.4),
			CFrame = pos * CFrame.new(i, 5, 4.7) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(60, 60, 70),
			Material = Enum.Material.Metal,
			Parent = jail,
		})
	end
	-- invisible wall behind the bars so nobody squeezes out
	part({
		Name = "BarsCollider",
		Size = Vector3.new(10, 10, 0.4),
		CFrame = pos * CFrame.new(0, 5, 4.7),
		Transparency = 1,
		Parent = jail,
	})
	buildSign(
		{ text = "TIME OUT", pos = Vector3.zero, size = Vector3.new(6, 1.2, 0.2), color = Color3.fromRGB(255, 90, 90) },
		pos * CFrame.new(0, 8.8, 4.95),
		jail
	)
	-- teammates hold E here to break you out (enabled only while someone is jailed)
	local lock = part({
		Name = "CellLock",
		Size = Vector3.new(1.2, 1.2, 0.6),
		CFrame = pos * CFrame.new(3.5, 4, 5.2),
		Color = Color3.fromRGB(230, 190, 60),
		Material = Enum.Material.Metal,
		Parent = jail,
	})
	local prompt = newPrompt(lock, "Break out", "Jail cell", 2.5)
	prompt.Enabled = false
	prompt.MaxActivationDistance = 10
	return prompt
end

local function buildHideSpot(spec: any, origin: CFrame, parent: Instance): HideSpot
	local cf = origin * CFrame.new(spec.pos)
	local model = Create("Model", { Name = "Hide_" .. spec.kind, Parent = parent })
	local main: BasePart
	local asset = LayoutBuilder:FindAsset(spec.kind)
	if asset and asset:IsA("Model") then
		anchorAll(asset)
		asset:PivotTo(cf)
		asset.Parent = model
		main = (asset.PrimaryPart or asset:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
	elseif spec.kind == "Locker" then
		main = part({
			Name = "Locker",
			Size = Vector3.new(3, 7, 3),
			CFrame = cf,
			Color = Color3.fromRGB(110, 140, 180),
			Material = Enum.Material.Metal,
			Parent = model,
		})
		part({
			Name = "Vent",
			Size = Vector3.new(1.6, 0.8, 0.1),
			CFrame = cf * CFrame.new(0, 2.2, 1.55),
			Color = Color3.fromRGB(40, 50, 70),
			CanCollide = false,
			Parent = model,
		})
	elseif spec.kind == "Plant" then
		part({
			Name = "Pot",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2, 2.4, 2.4),
			CFrame = cf * CFrame.new(0, -1.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(200, 100, 70),
			Parent = model,
		})
		main = part({
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(5, 5, 5),
			CFrame = cf * CFrame.new(0, 1.5, 0),
			Color = Color3.fromRGB(70, 170, 80),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = model,
		})
	else -- Box
		main = part({
			Name = "Box",
			Size = Vector3.new(4, 3.5, 4),
			CFrame = cf,
			Color = Color3.fromRGB(205, 165, 105),
			Material = Enum.Material.Cardboard,
			Parent = model,
		})
		part({
			Name = "Tape",
			Size = Vector3.new(0.8, 0.05, 4.02),
			CFrame = cf * CFrame.new(0, 1.76, 0),
			Color = Color3.fromRGB(230, 210, 160),
			CanCollide = false,
			Parent = model,
		})
	end
	local prompt = newPrompt(main, "Hide", spec.kind, 0.25)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	return {
		kind = spec.kind,
		part = main,
		prompt = prompt,
		inside = cf,
		exit = origin * CFrame.new(spec.exit),
		occupant = nil,
	}
end

-- ── objectives (things you open with a mini-game) ───────────────────────

local OBJECTIVE_LABEL = {
	Safe = "Safe",
	Vault = "Vault",
	DisplayCase = "Display case",
	Terminal = "Security terminal",
	LockedDoor = "Back door",
	DepositBox = "Deposit box",
	TimedVault = "Vault door",
}

local function buildObjective(spec: any, origin: CFrame, parent: Instance): Objective
	local cf = origin * CFrame.new(spec.pos) * CFrame.Angles(0, math.rad(spec.yaw or 0), 0)
	local model = Create("Model", { Name = "Objective_" .. spec.id, Parent = parent })
	local main: BasePart
	local extra: { BasePart } = {}
	local asset = LayoutBuilder:FindAsset(spec.kind)
	if asset and asset:IsA("Model") then
		anchorAll(asset)
		asset:PivotTo(cf)
		asset.Parent = model
		main = (asset.PrimaryPart or asset:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
		-- parts named "Lid" or "Door" in the owner's model disappear when it opens
		for _, d in asset:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "Lid" or d.Name == "Door") then
				table.insert(extra, d)
			end
		end
	elseif spec.kind == "Safe" or spec.kind == "Vault" then
		local size = if spec.kind == "Vault" then Vector3.new(5, 5, 4) else Vector3.new(3, 3.5, 3)
		main = part({
			Name = spec.kind,
			Size = size,
			CFrame = cf,
			Color = Color3.fromRGB(80, 85, 95),
			Material = Enum.Material.DiamondPlate,
			Parent = model,
		})
		-- a door slab on the room side (−x) that vanishes when cracked, plus a gold dial
		local door = part({
			Name = "Door",
			Size = Vector3.new(0.3, size.Y - 0.6, size.Z - 0.6),
			CFrame = cf * CFrame.new(-size.X / 2 - 0.15, 0, 0),
			Color = Color3.fromRGB(60, 65, 75),
			Material = Enum.Material.Metal,
			Parent = model,
		})
		local dial = part({
			Name = "Dial",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 1.2, 1.2),
			CFrame = cf * CFrame.new(-size.X / 2 - 0.35, 0.3, 0),
			Color = Color3.fromRGB(230, 200, 90),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
		table.insert(extra, door)
		table.insert(extra, dial)
	elseif spec.kind == "DisplayCase" then
		main = part({
			Name = "CaseBase",
			Size = Vector3.new(4, 3.5, 2.6),
			CFrame = cf,
			Color = Color3.fromRGB(70, 50, 90),
			Material = Enum.Material.Wood,
			Parent = model,
		})
		local lid = part({
			Name = "Lid",
			Size = Vector3.new(3.8, 1.6, 2.4),
			CFrame = cf * CFrame.new(0, 2.55, 0),
			Color = Color3.fromRGB(200, 235, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.6,
			Parent = model,
		})
		table.insert(extra, lid)
	elseif spec.kind == "Terminal" then
		main = part({
			Name = "Terminal",
			Size = Vector3.new(2, 3, 1.2),
			CFrame = cf,
			Color = Color3.fromRGB(50, 55, 70),
			Parent = model,
		})
		part({
			Name = "Screen",
			Size = Vector3.new(1.6, 1, 0.1),
			CFrame = cf * CFrame.new(0, 0.8, -0.65),
			Color = Color3.fromRGB(60, 255, 140),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = model,
		})
	elseif spec.kind == "DepositBox" then
		main = part({
			Name = "DepositBox",
			Size = Vector3.new(3, 3, 1),
			CFrame = cf,
			Color = Color3.fromRGB(150, 155, 165),
			Material = Enum.Material.Metal,
			Parent = model,
		})
		-- a grid of little doors on the room side (+z); the middle one opens
		local door = part({
			Name = "Door",
			Size = Vector3.new(1.2, 1.2, 0.15),
			CFrame = cf * CFrame.new(0, 0, 0.55),
			Color = Color3.fromRGB(210, 180, 90),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
		table.insert(extra, door)
	elseif spec.kind == "TimedVault" then
		main = part({
			Name = "VaultDoor",
			Size = spec.size or Vector3.new(6, 10, 1),
			CFrame = cf,
			Color = Color3.fromRGB(95, 100, 110),
			Material = Enum.Material.DiamondPlate,
			Parent = model,
		})
		local wheel = part({
			Name = "Wheel",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, 3, 3),
			CFrame = cf * CFrame.new(0, 0, 0.7) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(230, 200, 90),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
		-- a countdown the drill fills in (ObjectiveService)
		Create("BillboardGui", {
			Name = "Drill",
			Size = UDim2.fromOffset(220, 60),
			StudsOffset = Vector3.new(0, 6.5, 0),
			AlwaysOnTop = true,
			MaxDistance = 90,
			Enabled = false,
			Parent = main,
		}, {
			Create("TextLabel", {
				Name = "Label",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextScaled = true,
				TextColor3 = Color3.fromRGB(255, 220, 80),
				TextStrokeTransparency = 0.3,
				Text = "",
			}),
		})
		table.insert(extra, wheel)
		table.insert(extra, main)
	else -- LockedDoor
		main = part({
			Name = "LockedDoor",
			Size = spec.size or Vector3.new(5, 10, 0.8),
			CFrame = cf,
			Color = Color3.fromRGB(110, 80, 60),
			Material = Enum.Material.WoodPlanks,
			Parent = model,
		})
		table.insert(extra, main)
	end
	local cfg = (HeistConfig.Objectives :: any)[spec.kind]
	local prompt = newPrompt(main, if cfg then cfg.action else "Use", OBJECTIVE_LABEL[spec.kind] or spec.kind, 0.3)
	prompt.MaxActivationDistance = 9
	main:SetAttribute("ObjectiveKind", spec.kind)
	return { id = spec.id, kind = spec.kind, part = main, prompt = prompt, extra = extra, done = false, busyBy = nil }
end

local function buildDisguise(spec: any, origin: CFrame, parent: Instance): { part: BasePart, prompt: ProximityPrompt }
	local cf = origin * CFrame.new(spec.pos)
	local asset = LayoutBuilder:FindAsset("DisguiseRack")
	local main: BasePart
	if asset and asset:IsA("Model") then
		anchorAll(asset)
		asset:PivotTo(cf)
		asset.Parent = parent
		main = (asset.PrimaryPart or asset:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
	else
		-- a coat stand with a janitor's overalls
		part({
			Name = "Stand",
			Size = Vector3.new(0.3, 6, 0.3),
			CFrame = cf,
			Color = Color3.fromRGB(60, 60, 70),
			CanCollide = false,
			Parent = parent,
		})
		main = part({
			Name = "JanitorOutfit",
			Size = Vector3.new(1.8, 2.6, 0.6),
			CFrame = cf * CFrame.new(0, 1.2, 0),
			Color = Color3.fromRGB(80, 120, 150),
			Material = Enum.Material.Fabric,
			CanCollide = false,
			Parent = parent,
		})
	end
	local prompt = newPrompt(main, "Disguise", "Janitor outfit", 0.5)
	return { part = main, prompt = prompt }
end

--- Build a heist map from a *resolved* variant (Logic/Placement already picked spots and routes).
--- opts.slippery turns the floors icy (Slippery Floors modifier).
function LayoutBuilder:Build(
	v: any,
	origin: CFrame,
	heistId: number,
	label: string,
	opts: { slippery: boolean? }?
): Built
	local slippery = opts and opts.slippery
	local model = Create("Model", { Name = string.format("Heist_%d_%s", heistId, label) })
	local geometry = Create("Folder", { Name = "Geometry", Parent = model })
	local loot = Create("Folder", { Name = "Loot", Parent = model })
	local guards = Create("Folder", { Name = "Guards", Parent = model })
	local fx = Create("Folder", { Name = "Fx", Parent = model })
	local interact = Create("Folder", { Name = "Interact", Parent = model })

	for _, box in v.geometry do
		buildBox(box, origin, geometry, slippery)
	end
	for _, sign in v.signs or {} do
		buildSign(sign, origin, geometry)
	end
	for _, light in v.lights or {} do
		buildLight(light, origin, geometry)
	end

	local vanCf = origin * CFrame.new(v.van.pos) * CFrame.Angles(0, math.rad(v.van.yaw or 0), 0)
	local vanModel, vanMain = buildVan(vanCf, geometry)
	local vanPrompt = newPrompt(vanMain, "Escape!", "Getaway Van", 0.6)
	vanPrompt.MaxActivationDistance = 14
	vanPrompt.KeyboardKeyCode = Enum.KeyCode.E

	local jailCf = origin * CFrame.new(v.jail.pos)
	local jailPrompt = buildJail(jailCf, geometry)

	local hideSpots = {}
	for _, spec in v.hide or {} do
		table.insert(hideSpots, buildHideSpot(spec, origin, interact))
	end

	local donutPickups = {}
	for _, pos in v.donuts or {} do
		local d: BasePart = part({
			Name = "Donut",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, 1.6, 1.6),
			CFrame = origin * CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 130, 190),
			CanCollide = false,
			Parent = interact,
		})
		table.insert(donutPickups, { part = d, prompt = newPrompt(d, "Grab", "Donut") })
	end

	local disguisePickups = {}
	for _, spec in v.disguises or {} do
		table.insert(disguisePickups, buildDisguise(spec, origin, interact))
	end

	-- objectives live in Geometry so their bodies block guard vision like any other prop
	local objectives = {}
	for _, spec in v.objectives or {} do
		table.insert(objectives, buildObjective(spec, origin, geometry))
	end

	local cameraSpots = {}
	for _, spec in v.cameras or {} do
		table.insert(
			cameraSpots,
			{ cframe = origin * CFrame.new(spec.pos) * CFrame.Angles(0, math.rad(spec.yaw or 0), 0) }
		)
	end

	local routes = {}
	for _, route in v.guardRoutes or v.routes do
		local r = {}
		for _, wp in route do
			table.insert(r, { pos = origin * wp.pos, wait = wp.wait or 0, doze = wp.doze == true })
		end
		table.insert(routes, r)
	end

	local lootSpots = {}
	for _, spot in v.loot do
		table.insert(
			lootSpots,
			{ pos = origin * spot.pos, tag = spot.tag, boost = spot.boost or 1, locked = spot.locked }
		)
	end

	local entryPos = if v.entries and v.entries[1] then v.entries[1].pos else v.playerSpawn
	model.Parent = Workspace

	return {
		model = model,
		geometry = geometry,
		loot = loot,
		guards = guards,
		fx = fx,
		interact = interact,
		origin = origin,
		floorY = origin.Position.Y,
		spawn = origin * CFrame.new(v.playerSpawn), -- default facing is -Z: towards the building
		vanModel = vanModel,
		vanPrompt = vanPrompt,
		vanZone = { cframe = vanCf * CFrame.new(0, 4, 0), size = Vector3.new(16, 12, 26) },
		jailInside = jailCf * CFrame.new(0, 3, 0),
		jailExit = origin * CFrame.new(v.jail.exit),
		jailPrompt = jailPrompt,
		hideSpots = hideSpots,
		donutPickups = donutPickups,
		disguisePickups = disguisePickups,
		objectives = objectives,
		cameraSpots = cameraSpots,
		routes = routes,
		lootSpots = lootSpots,
		-- just inside the front door: where shift-change guards and Copycats walk in
		entry = origin * CFrame.new(Vector3.new(entryPos.X, 0, entryPos.Z - 5)),
	}
end

-- Building blocks shared with the Hub (HubService)
LayoutBuilder.Part = part
LayoutBuilder.Sign = buildSign
LayoutBuilder.Prompt = newPrompt
LayoutBuilder.Van = buildVan

function LayoutBuilder:Init(_services) end

return LayoutBuilder
