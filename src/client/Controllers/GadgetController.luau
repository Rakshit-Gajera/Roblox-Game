--!strict
--[[
	GadgetController — use loadout gadgets during a heist (prompt §7).
	Keys 1–4 (or gamepad DPad Up/Left/Right/Down) use the gadget in that slot; the HUD's gadget
	bar calls :Use(slot) too. Aim = camera direction. The server decides everything.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local GadgetController = {} :: any
local controllers: any

local SLOT_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.DPadUp] = 1,
	[Enum.KeyCode.DPadLeft] = 2,
	[Enum.KeyCode.DPadRight] = 3,
	[Enum.KeyCode.DPadDown] = 4,
}

function GadgetController:Use(slot: number)
	if controllers.MinigameController:IsOpen() or not controllers.UIController:IsInHeist() then
		return
	end
	Remotes.get("RequestUseGadget"):FireServer(slot, Workspace.CurrentCamera.CFrame.LookVector)
end

function GadgetController:Init(c)
	controllers = c
end

function GadgetController:Start()
	UserInputService.InputBegan:Connect(function(io, processed)
		if processed then
			return
		end
		local slot = SLOT_KEYS[io.KeyCode]
		if slot then
			self:Use(slot)
		end
	end)
end

return GadgetController
