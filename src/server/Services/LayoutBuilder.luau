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
	hideSpots: { HideSpot },
	donutPickups: { { part: BasePart, prompt: ProximityPrompt } },
	routes: { { RoutePoint } },
	lootSpots: { { pos: Vector3, tag: string, boost: number } },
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
local function buildBox(box: any, origin: CFrame, parent: Instance)
	local cf = origin * CFrame.new(box.pos) * CFrame.Angles(0, math.rad(box.yaw or 0), 0)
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

local function buildJail(pos: CFrame, parent: Instance)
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

--- Build a target's map. Returns everything the heist systems need.
function LayoutBuilder:Build(layoutName: string, variantIndex: number, origin: CFrame, heistId: number): Built
	local layoutModule = Shared.Layouts:FindFirstChild(layoutName)
	assert(layoutModule, "No layout module named " .. layoutName)
	local layout = require(layoutModule :: ModuleScript) :: any
	local variant = layout.Variants[variantIndex] or layout.Variants[1]

	local model = Create("Model", { Name = string.format("Heist_%d_%s", heistId, layoutName) })
	local geometry = Create("Folder", { Name = "Geometry", Parent = model })
	local loot = Create("Folder", { Name = "Loot", Parent = model })
	local guards = Create("Folder", { Name = "Guards", Parent = model })
	local fx = Create("Folder", { Name = "Fx", Parent = model })
	local interact = Create("Folder", { Name = "Interact", Parent = model })

	for _, box in variant.geometry do
		buildBox(box, origin, geometry)
	end
	for _, sign in variant.signs or {} do
		buildSign(sign, origin, geometry)
	end
	for _, light in variant.lights or {} do
		buildLight(light, origin, geometry)
	end

	local vanCf = origin * CFrame.new(variant.van.pos) * CFrame.Angles(0, math.rad(variant.van.yaw or 0), 0)
	local vanModel, vanMain = buildVan(vanCf, geometry)
	local vanPrompt = newPrompt(vanMain, "Escape!", "Getaway Van", 0.6)
	vanPrompt.MaxActivationDistance = 14
	vanPrompt.KeyboardKeyCode = Enum.KeyCode.E

	local jailCf = origin * CFrame.new(variant.jail.pos)
	buildJail(jailCf, geometry)

	local hideSpots = {}
	for _, spec in variant.hide do
		table.insert(hideSpots, buildHideSpot(spec, origin, interact))
	end

	local donutPickups = {}
	for _, pos in variant.donuts do
		local d: BasePart = part({
			Name = "Donut",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, 1.6, 1.6),
			CFrame = origin * CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 130, 190),
			CanCollide = false,
			Parent = interact,
		})
		local prompt = newPrompt(d, "Grab", "Donut")
		table.insert(donutPickups, { part = d, prompt = prompt })
	end

	local routes = {}
	for _, route in variant.routes do
		local r = {}
		for _, wp in route do
			table.insert(r, { pos = origin * wp.pos, wait = wp.wait or 0, doze = wp.doze == true })
		end
		table.insert(routes, r)
	end

	local lootSpots = {}
	for _, spot in variant.loot do
		table.insert(lootSpots, { pos = origin * spot.pos, tag = spot.tag, boost = spot.boost or 1 })
	end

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
		spawn = origin * CFrame.new(variant.playerSpawn), -- default facing is -Z: towards the shop
		vanModel = vanModel,
		vanPrompt = vanPrompt,
		vanZone = { cframe = vanCf * CFrame.new(0, 4, 0), size = Vector3.new(16, 12, 26) },
		jailInside = jailCf * CFrame.new(0, 3, 0),
		jailExit = origin * CFrame.new(variant.jail.exit),
		hideSpots = hideSpots,
		donutPickups = donutPickups,
		routes = routes,
		lootSpots = lootSpots,
	}
end

--- The lobby players wait in between heists (replaced by the Hub in M4).
function LayoutBuilder:BuildLobby(): CFrame
	local origin = CFrame.new(0, 200, 0)
	local lobby = Create("Model", { Name = "Lobby" })
	part({
		Name = "Platform",
		Size = Vector3.new(50, 2, 50),
		CFrame = origin * CFrame.new(0, -1, 0),
		Color = Color3.fromRGB(255, 205, 90),
		Material = Enum.Material.SmoothPlastic,
		Parent = lobby,
	})
	Create("SpawnLocation", {
		Name = "LobbySpawn",
		Anchored = true,
		Size = Vector3.new(8, 1, 8),
		CFrame = origin * CFrame.new(0, 0.5, 0),
		Color = Color3.fromRGB(255, 140, 60),
		Duration = 0,
		Neutral = true,
		Parent = lobby,
	})
	buildSign({
		text = "LOOT LEGENDS",
		pos = Vector3.new(0, 8, -20),
		size = Vector3.new(30, 6, 0.5),
		color = Color3.fromRGB(255, 220, 70),
	}, origin, lobby)
	lobby.Parent = Workspace
	return origin * CFrame.new(0, 3, 0)
end

function LayoutBuilder:Init(_services) end

return LayoutBuilder
