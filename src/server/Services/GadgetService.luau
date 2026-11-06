--!strict
--[[
	GadgetService — gadgets during a heist (prompt §4.5, §7).

	At heist start each gadget in your loadout gives `usesPerHeist` charges. The Donut adds to
	your donut count (shared with donuts you find in the level). Use gadgets with keys 1–4,
	the gadget bar, or F for donuts.

	  Donut          throw it; the nearest donut-loving guard walks over and eats it
	  Rubber Chicken throw it; it squeaks for a few seconds and every guard in earshot comes to look
	  Smoke Bomb     a cloud where you stand: nobody inside it can be seen (great for breaking a chase)

	Server authority: charges, cooldowns and effects all live here; the client only asks.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gadgets = require(Shared.Config.Gadgets)
local Net = require(script.Parent.Parent.Net)

local GadgetService = {} :: any
local services: any

--- Give a run its gadget charges from the player's loadout.
function GadgetService:SetupRun(run: any, loadout: { string })
	run.gadgets = {}
	run.gadgetCooldown = {}
	for _, id in loadout do
		local def = Gadgets.ById[id]
		if def and def.ready then
			if id == "Donut" then
				run.donuts += def.usesPerHeist
			end
			table.insert(run.gadgets, { id = id, charges = if id == "Donut" then 0 else def.usesPerHeist })
		end
	end
	-- bonus charges from the daily calendar, Mystery Safe, Gadget Lab and crew jobs are used now
	local p = services.DataService:Get(run.player)
	if p then
		for _, g in run.gadgets do
			local bonus = p.bonusCharges[g.id] or 0
			if bonus > 0 then
				if g.id == "Donut" then
					run.donuts += bonus
				else
					g.charges += bonus
				end
				p.bonusCharges[g.id] = nil
			end
		end
		services.DataService:Changed(run.player)
	end
end

--- For the HUD: { {id, charges} } with the Donut showing your donut count.
function GadgetService:Describe(run: any): { { id: string, charges: number } }
	local out = {}
	for _, g in run.gadgets or {} do
		table.insert(out, { id = g.id, charges = if g.id == "Donut" then run.donuts else g.charges })
	end
	return out
end

local function hrpOf(player: Player): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

-- Throw a small physics part; calls onLand(part) once it settles.
local function throwThing(heist: any, hrp: BasePart, dir: Vector3, props: { [string]: any }, onLand: (BasePart) -> ())
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	flatDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else hrp.CFrame.LookVector
	local p = Instance.new("Part")
	for k, v in props do
		(p :: any)[k] = v
	end
	p.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 2, 0) + flatDir * 2)
	p.CanCollide = true
	p.Parent = heist.built.fx
	p:SetNetworkOwner(nil)
	p.AssemblyLinearVelocity = flatDir * 40 + Vector3.new(0, 22 + math.clamp(dir.Y, -0.3, 0.8) * 15, 0)
	task.spawn(function()
		local started = os.clock()
		task.wait(0.3)
		while p.Parent and os.clock() - started < 3 and p.AssemblyLinearVelocity.Magnitude > 2 do
			task.wait(0.1)
		end
		if p.Parent and not heist.ended then
			p.Anchored = true
			onLand(p)
		end
	end)
end

local function useChicken(heist: any, run: any, hrp: BasePart, dir: Vector3, def: any)
	local params = def.params
	throwThing(heist, hrp, dir, {
		Name = "RubberChicken",
		Size = Vector3.new(1.2, 1.4, 0.8),
		Color = Color3.fromRGB(255, 220, 60),
		Material = Enum.Material.SmoothPlastic,
	}, function(chicken)
		local stop = os.clock() + params.duration
		task.spawn(function()
			while chicken.Parent and os.clock() < stop and not heist.ended do
				services.GuardService:OnNoise(heist, chicken.Position, params.radius)
				services.HeistService:Event(heist, "Squeak", { pos = chicken.Position, radius = params.radius })
				task.wait(params.interval)
			end
			if chicken.Parent then
				chicken:Destroy()
			end
		end)
	end)
	services.HeistService:Event(heist, "GadgetUsed", { player = run.player.UserId, id = def.id })
end

local function useSmoke(heist: any, run: any, hrp: BasePart, def: any)
	local params = def.params
	heist.smokes = heist.smokes or {}
	local cloud = { pos = hrp.Position, radius = params.radius, untilT = os.clock() + params.duration }
	table.insert(heist.smokes, cloud)
	-- chasing guards lose sight right away; they'll search where you vanished
	services.HeistService:CheckCloseCall(heist, run)
	services.HeistService:Event(heist, "SmokeBomb", {
		player = run.player.UserId,
		pos = hrp.Position,
		radius = params.radius,
		duration = params.duration,
	})
end

--- Is this position inside an active smoke cloud?
function GadgetService:InSmoke(heist: any, pos: Vector3): boolean
	local smokes = heist.smokes
	if not smokes then
		return false
	end
	local now = os.clock()
	for _, s in smokes do
		if s.untilT > now and (pos - s.pos).Magnitude <= s.radius then
			return true
		end
	end
	return false
end

function GadgetService:Use(heist: any, run: any, slot: number, dir: Vector3)
	local entry = run.gadgets and run.gadgets[slot]
	if not entry then
		return
	end
	local def = Gadgets.ById[entry.id]
	if not def then
		return
	end
	if entry.id == "Donut" then
		if run.donuts <= 0 then
			return services.HeistService:Toast(run.player, "No donuts left!")
		end
		local now = os.clock()
		if now - run.lastDonut < 1 then
			return
		end
		run.lastDonut = now
		services.HeistService:ThrowDonut(heist, run, dir)
		return
	end
	local now = os.clock()
	if entry.charges <= 0 then
		return services.HeistService:Toast(run.player, def.name .. " is used up for this heist.")
	end
	if now < (run.gadgetCooldown[entry.id] or 0) then
		return
	end
	local hrp = hrpOf(run.player)
	if not hrp then
		return
	end
	entry.charges -= 1
	run.gadgetCooldown[entry.id] = now + def.cooldown
	if entry.id == "RubberChicken" then
		useChicken(heist, run, hrp, dir, def)
	elseif entry.id == "SmokeBomb" then
		useSmoke(heist, run, hrp, def)
	end
end

function GadgetService:Init(s)
	services = s
end

function GadgetService:Start()
	Net.on("RequestUseGadget", { rate = { 6, 3 } }, function(player, slot, direction)
		if typeof(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > 4 then
			return Net.reject(player, "RequestUseGadget", "bad slot")
		end
		local dir = Net.unitVector(direction)
		if not dir then
			return Net.reject(player, "RequestUseGadget", "bad direction")
		end
		local heist = services.HeistService:GetHeistOf(player)
		local run = heist and services.HeistService:GetActiveRun(heist, player)
		if heist and run then
			self:Use(heist, run, slot, dir)
		end
	end)
end

return GadgetService
