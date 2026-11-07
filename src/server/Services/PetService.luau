--!strict
--[[
	PetService — pets (Config/Pets, Logic/Pets).

	  * Buy the pet you choose with cash (no random eggs), or earn one: ranks 5 and 15, the
	    Season 1 pass (tier 25), going Legendary.
	  * The equipped pet floats next to you everywhere (it's part of your character, so it hides
	    with you), with its name and level over its head for everyone to see.
	  * Each escape gives it XP; its bonus (cash and/or XP %) grows with its level.
	Client: "RequestPet"(action "buy"|"equip", petId). Pets are listed in the Pets tab.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local Pets = require(Shared.Logic.Pets)
local Progression = require(Shared.Logic.Progression)
local PetsConfig = require(Shared.Config.Pets)
local Rarity = require(Shared.Config.Rarity)
local Net = require(script.Parent.Parent.Net)

local PetService = {} :: any
local services: any

local GOOD = Color3.fromRGB(120, 255, 140)

local function profileOf(player: Player): any?
	return services.DataService:Get(player)
end

-- ── the pet that follows you ────────────────────────────────────────────

local function removePet(char: Model)
	local old = char:FindFirstChild("LL_Pet")
	if old then
		old:Destroy()
	end
end

function PetService:Refresh(player: Player)
	local p = profileOf(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not p or not char or not hrp then
		return
	end
	removePet(char)
	local id = p.pets.equipped
	local def = PetsConfig.ById[id]
	local owned = p.pets.owned[id]
	if not def or not owned then
		return
	end
	local model = Create("Model", { Name = "LL_Pet" })
	local body = Create("Part", {
		Name = "PetBody",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		Color = def.color,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Massless = true,
		CFrame = hrp.CFrame * CFrame.new(2.5, 1, 2),
		Parent = model,
	}) :: BasePart
	for _, x in { -0.45, 0.45 } do
		local ear = Create("Part", {
			Name = "Ear",
			Size = Vector3.new(0.4, 0.6, 0.2),
			Color = def.color,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Massless = true,
			CFrame = body.CFrame * CFrame.new(x, 0.85, 0),
			Parent = model,
		})
		Create("WeldConstraint", { Part0 = body, Part1 = ear, Parent = ear })
	end
	for _, x in { -0.3, 0.3 } do
		local eye = Create("Part", {
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.3, 0.3, 0.3),
			Color = Color3.fromRGB(20, 20, 20),
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Massless = true,
			CFrame = body.CFrame * CFrame.new(x, 0.25, -0.72),
			Parent = model,
		})
		Create("WeldConstraint", { Part0 = body, Part1 = eye, Parent = eye })
	end
	local rar = (Rarity :: any)[def.rarity]
	Create("BillboardGui", {
		Size = UDim2.fromOffset(160, 34),
		StudsOffset = Vector3.new(0, 1.8, 0),
		MaxDistance = 60,
		Parent = body,
	}, {
		Create("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextStrokeTransparency = 0.3,
			TextColor3 = if rar then rar.color else Color3.new(1, 1, 1),
			Text = string.format("%s %s · Lv %d", def.icon, def.name, Pets.level(owned.xp)),
		}),
	})
	-- float beside you: physics constraints, simulated by your own client (smooth)
	local target = Create("Attachment", { Name = "LL_PetTarget", Position = Vector3.new(2.5, 1.2, 2), Parent = hrp })
	local own = Create("Attachment", { Parent = body })
	Create("AlignPosition", {
		Attachment0 = own,
		Attachment1 = target,
		Responsiveness = 18,
		MaxForce = 1e5,
		Parent = body,
	})
	Create("AlignOrientation", {
		Attachment0 = own,
		Attachment1 = target,
		Responsiveness = 14,
		MaxTorque = 1e5,
		Parent = body,
	})
	model.PrimaryPart = body
	model.Parent = char
	pcall(function()
		body:SetNetworkOwner(player)
	end)
end

-- ── giving, buying, equipping ───────────────────────────────────────────

function PetService:Give(player: Player, id: string): boolean
	local p = profileOf(player)
	if not p or not Pets.give(p.pets, id) then
		return false
	end
	local def = PetsConfig.ById[id]
	services.HeistService:Toast(player, "NEW PET: " .. def.icon .. " " .. def.name .. "! (Pets tab)", GOOD)
	services.DataService:Changed(player)
	self:Refresh(player)
	return true
end

--- Pets earned from ranks (Config/Ranks "Pet:<id>"). Safe to call any time.
function PetService:CheckRankPets(player: Player)
	local p = profileOf(player)
	if not p then
		return
	end
	for _, u in Progression.unlocksBetween(0, p.rank) do
		local id = string.match(u, "^Pet:(.+)$")
		if id and not p.pets.owned[id] then
			self:Give(player, id)
		end
	end
end

--- Bonus from the equipped pet: { cash, xp } fractions.
function PetService:Bonus(player: Player): { cash: number, xp: number }
	local p = profileOf(player)
	if not p then
		return { cash = 0, xp = 0 }
	end
	return Pets.equippedBonus(p.pets)
end

--- A heist ended: your pet gains XP for an escape; rank pets are handed out.
function PetService:AfterHeist(player: Player, escaped: boolean)
	local p = profileOf(player)
	if not p then
		return
	end
	if escaped then
		local level = Pets.addXp(p.pets, PetsConfig.PetXpPerEscape)
		if level then
			local def = PetsConfig.ById[p.pets.equipped]
			services.HeistService:Toast(
				player,
				string.format("%s %s is now level %d!", def.icon, def.name, level),
				GOOD
			)
			task.delay(1, function()
				self:Refresh(player)
			end)
		end
	end
	self:CheckRankPets(player)
	services.DataService:Changed(player)
end

function PetService:Init(s)
	services = s
end

function PetService:Start()
	services.DataService:OnLoaded(function(player)
		PetService:CheckRankPets(player)
		task.delay(1.5, function()
			PetService:Refresh(player)
		end)
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.8)
			PetService:Refresh(player)
		end)
	end)
	-- if you teleport (heist ↔ Hub) the pet jumps along instead of flying across the map
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local pet = char and char:FindFirstChild("LL_Pet") :: Model?
				if hrp and pet and pet.PrimaryPart and (pet.PrimaryPart.Position - hrp.Position).Magnitude > 40 then
					pet:PivotTo(hrp.CFrame * CFrame.new(2.5, 1.2, 2))
				end
			end
		end
	end)
	Net.on("RequestPet", { rate = { 4, 1 } }, function(player, action, id)
		local p = profileOf(player)
		if not p or typeof(id) ~= "string" then
			return
		end
		if action == "buy" then
			local ok, why = Pets.canBuy(p.pets, id, p.rank, services.EconomyService:GetCash(player))
			local def = PetsConfig.ById[id]
			if ok and def.price and services.EconomyService:SpendCash(player, def.price, "Pets", "Pet_" .. id) then
				Pets.give(p.pets, id)
				Pets.equip(p.pets, id)
				services.HeistService:Toast(
					player,
					string.format("%s %s joined you! (%s)", def.icon, def.name, Format.cash(def.price or 0)),
					GOOD
				)
				PetService:Refresh(player)
			else
				services.HeistService:Toast(player, why or "Can't buy that.", Color3.fromRGB(255, 170, 90))
			end
		elseif action == "equip" then
			if Pets.equip(p.pets, id) then
				PetService:Refresh(player)
			end
		else
			return Net.reject(player, "RequestPet", "bad action")
		end
		services.DataService:Changed(player)
	end)
end

return PetService
