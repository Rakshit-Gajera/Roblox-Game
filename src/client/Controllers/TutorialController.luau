--!strict
--[[
	TutorialController — teach by doing (prompt §11). Only runs in a brand-new player's first heist.
	No walls of text: a glowing arrow from you to the next goal and one short tip at a time.

	  1. "Sneak in and grab something shiny"   → arrow to the nearest loot
	  2. "Bring it to the van"                  → arrow to the van
	  3. "Grab more, or ESCAPE at the van"      → arrow to the van
	  + "HIDE!" whenever a guard spots you.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Remotes = require(Shared.Remotes)

local TutorialController = {} :: any
local controllers: any

local player = Players.LocalPlayer
local active = false
local step = 0
local heistId: number? = nil
local vanPos: Vector3? = nil
local beam: Beam? = nil
local targetAttachment: Attachment? = nil
local fromAttachment: Attachment? = nil

local TIPS = {
	"Sneak in and grab something shiny (walk up and press E)",
	"Nice! Bring it to the getaway van — just walk into it",
	"Grab more loot, or press E at the van to ESCAPE!",
}

local function clearArrow()
	if beam then
		beam:Destroy()
		beam = nil
	end
	if targetAttachment then
		targetAttachment:Destroy()
		targetAttachment = nil
	end
	if fromAttachment then
		fromAttachment:Destroy()
		fromAttachment = nil
	end
end

local function stop()
	active = false
	step = 0
	clearArrow()
end

-- A bright beam from the player to `pos`, redrawn as the target changes.
local function pointAt(pos: Vector3?)
	if not pos then
		clearArrow()
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	if not beam or not fromAttachment or fromAttachment.Parent ~= hrp then
		clearArrow()
		fromAttachment =
			Create("Attachment", { Name = "TutorialFrom", Position = Vector3.new(0, -1.5, 0), Parent = hrp })
		targetAttachment =
			Create("Attachment", { Name = "TutorialTo", WorldPosition = pos, Parent = Workspace.Terrain })
		beam = Create("Beam", {
			Attachment0 = fromAttachment,
			Attachment1 = targetAttachment,
			Color = ColorSequence.new(Color3.fromRGB(255, 220, 70)),
			LightEmission = 1,
			Width0 = 0.8,
			Width1 = 0.8,
			FaceCamera = true,
			Segments = 2,
			Transparency = NumberSequence.new(0.15, 0.5),
			Parent = Workspace.Terrain,
		})
	end
	(targetAttachment :: Attachment).WorldPosition = pos
end

local function nearestLoot(): Vector3?
	if not heistId then
		return nil
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end
	for _, model in Workspace:GetChildren() do
		if string.find(model.Name, "^Heist_" .. heistId .. "_") then
			local folder = model:FindFirstChild("Loot")
			local best, bestD = nil, math.huge
			for _, p in if folder then folder:GetChildren() else {} do
				if p:IsA("BasePart") and p.Transparency < 1 then
					local d = (p.Position - hrp.Position).Magnitude
					if d < bestD then
						best, bestD = p.Position, d
					end
				end
			end
			return best
		end
	end
	return nil
end

local function setStep(n: number)
	step = n
	controllers.UIController:Hint(TIPS[n], 600)
end

function TutorialController:Init(c)
	controllers = c
end

function TutorialController:Start()
	Remotes.get("HeistEvent").OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "HeistStarted" then
			stop()
			if data.ftue then
				active = true
				heistId = data.heistId
				vanPos = data.vanPos
				task.delay(2.8, function()
					if active then
						setStep(1)
					end
				end)
			end
			return
		end
		if not active then
			return
		end
		local mine = data.player == player.UserId
		if kind == "LootGrabbed" and mine and step < 2 then
			setStep(2)
		elseif kind == "Secured" and step >= 1 then
			setStep(3)
		elseif kind == "Spotted" then
			controllers.UIController:Hint("A guard spotted you — HIDE in a box, locker or plant (press E)!", 4)
		elseif kind == "Caught" and mine then
			controllers.UIController:Hint("Busted! Tap when the pick lines up to break out.", 5)
		end
	end)
	Remotes.get("ShowRecap").OnClientEvent:Connect(stop)

	RunService.Heartbeat:Connect(function()
		if not active or step == 0 then
			return
		end
		if step == 1 then
			pointAt(nearestLoot())
		else
			pointAt(vanPos)
		end
	end)
end

return TutorialController
