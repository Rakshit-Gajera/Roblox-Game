--!strict
--[[
	EventService — random heist events (prompt §4.3). At most one per heist, rolled from the
	heist seed at start (Logic/HeistRoll), fired at a random moment (Config/Events.startsAfter).

	  ShiftChange   a fresh guard walks in and takes over; the old one goes home
	  PowerFlicker  cameras off and guards half-blind for a few seconds
	  PizzaDelivery a pizza lands at the front door; every calm guard goes to eat
	  GoldenLoot    a golden Legendary+ item appears; the whole server hears about it
	  Copycats      a rival thief races you to the loot
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local HeistConfig = require(Shared.Config.Heist)
local HeistRoll = require(Shared.Logic.HeistRoll)
local Net = require(script.Parent.Parent.Net)

local EventService = {} :: any
local services: any

function EventService:Schedule(heist: any)
	if heist.ftue then
		heist.eventPlan = nil -- the first-ever heist stays calm and readable
		return
	end
	heist.eventPlan = HeistRoll.event(heist.rng:Fork("event"), HeistConfig.EventChance)
	heist.eventStarted = false
end

local function pizza(heist: any, duration: number)
	local box = Create("Part", {
		Name = "Pizza",
		Size = Vector3.new(2.4, 0.4, 2.4),
		CFrame = heist.built.entry * CFrame.new(0, 0.3, 0),
		Color = Color3.fromRGB(245, 200, 120),
		Material = Enum.Material.Cardboard,
		Anchored = true,
		CanCollide = false,
		Parent = heist.built.fx,
	}) :: Part
	Create("BillboardGui", { Size = UDim2.fromOffset(120, 40), StudsOffset = Vector3.new(0, 2, 0), Parent = box }, {
		Create("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "🍕 PIZZA",
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			TextColor3 = Color3.fromRGB(255, 220, 120),
			TextStrokeTransparency = 0.2,
		}),
	})
	services.GuardService:DistractAll(heist, box, duration)
	task.delay(duration + 8, function()
		if box.Parent then
			box:Destroy()
		end
	end)
end

function EventService:Run(heist: any, def: any)
	local now = os.clock()
	heist.activeEvent = def.name
	services.HeistService:Event(heist, "RandomEvent", { id = def.id, name = def.name, announce = def.announce })
	if def.id == "ShiftChange" then
		services.GuardService:ShiftChange(heist)
	elseif def.id == "PowerFlicker" then
		heist.camerasOffUntil = math.max(heist.camerasOffUntil or 0, now + def.duration)
		heist.powerOutUntil = now + def.duration
	elseif def.id == "PizzaDelivery" then
		pizza(heist, def.duration)
	elseif def.id == "GoldenLoot" then
		local item = services.LootService:SpawnGolden(heist)
		if item then
			-- everybody in the server hears about it (cross-server announcements arrive in M7)
			Net.fireAll(
				"Toast",
				string.format("✨ Golden %s spotted in a %s! ✨", item.name, heist.target.displayName),
				Color3.fromRGB(255, 210, 60)
			)
		end
	elseif def.id == "Copycats" then
		services.GuardService:SpawnCopycat(heist)
	end
end

--- Called ~10×/second per heist.
function EventService:Step(heist: any)
	local plan = heist.eventPlan
	if not plan or heist.eventStarted or heist.ended then
		return
	end
	if os.clock() - heist.startClock >= plan.startsAt then
		heist.eventStarted = true
		local ok, err = pcall(self.Run, self, heist, plan.def)
		if not ok then
			warn("[EventService] event failed:", plan.def.id, err)
		end
	end
end

function EventService:Init(s)
	services = s
end

return EventService
