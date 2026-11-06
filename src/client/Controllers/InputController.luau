--!strict
--[[
	InputController — keyboard, gamepad and touch all call the same four actions.
	Interact (grab, hide, escape) is handled by ProximityPrompts, which already support
	E / gamepad X / tapping the prompt.

	  Action        Keyboard     Gamepad        Touch
	  Sprint        Shift (hold) L3 / L2 (hold) RUN (toggle)
	  Throw bag     Q            R1             THROW
	  Drop bag      G            B              DROP
	  Throw donut   F            L1             🍩

	The client only sends *requests*. Throw direction is the camera's look direction;
	the server checks it and does the actual throwing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local InputController = {} :: any
local controllers: any

local sprinting = false
local lastSent: boolean? = nil

local function aim(): Vector3
	return Workspace.CurrentCamera.CFrame.LookVector
end

local function busy(): boolean
	-- no heist actions while a mini-game or the recap is open
	return controllers.MinigameController:IsOpen() or not controllers.UIController:IsInHeist()
end

function InputController:SetSprint(on: boolean)
	sprinting = on
	if lastSent ~= on then
		lastSent = on
		Remotes.get("RequestSprint"):FireServer(on)
	end
end

function InputController:IsSprinting(): boolean
	return sprinting
end

function InputController:ThrowBag()
	if not busy() then
		Remotes.get("RequestThrowBag"):FireServer(aim())
	end
end

function InputController:DropBag()
	if not busy() then
		Remotes.get("RequestDropBag"):FireServer()
	end
end

function InputController:ThrowDonut()
	if not busy() then
		Remotes.get("RequestThrowDonut"):FireServer(aim())
	end
end

function InputController:Init(c)
	controllers = c
end

local SPRINT_KEYS = {
	[Enum.KeyCode.LeftShift] = true,
	[Enum.KeyCode.RightShift] = true,
	[Enum.KeyCode.ButtonL3] = true,
	[Enum.KeyCode.ButtonL2] = true,
}

function InputController:Start()
	UserInputService.InputBegan:Connect(function(io, processed)
		if processed then
			return
		end
		local key = io.KeyCode
		if SPRINT_KEYS[key] then
			self:SetSprint(true)
		elseif key == Enum.KeyCode.Q or key == Enum.KeyCode.ButtonR1 then
			self:ThrowBag()
		elseif key == Enum.KeyCode.G or key == Enum.KeyCode.ButtonB then
			self:DropBag()
		elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonL1 then
			self:ThrowDonut()
		end
	end)
	UserInputService.InputEnded:Connect(function(io)
		if SPRINT_KEYS[io.KeyCode] then
			self:SetSprint(false)
		end
	end)
end

return InputController
