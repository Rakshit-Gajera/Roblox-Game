--!strict
--[[
	NextUp — the "what's waiting for you" panel after every heist (prompt §3, open-loop rule).
	In M1 it lists missing stars, your best time and a rumour. M3+ adds rank XP, contracts,
	crew job timers, hideout storage and tomorrow's reward.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Create = require(ReplicatedStorage:WaitForChild("Shared").Util.Create)
local Theme = require(script.Parent.Theme)

local NextUp = {}

function NextUp.build(parent: Instance, lines: { string }): Frame
	local panel = Theme.panel({
		Name = "NextUp",
		BackgroundColor3 = Theme.Colors.PanelLight,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	Theme.label({
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.fromOffset(10, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Gold,
		Text = "NEXT UP",
		Parent = panel,
	})
	local list = Create("Frame", {
		Position = UDim2.fromOffset(10, 44),
		Size = UDim2.new(1, -20, 1, -52),
		BackgroundTransparency = 1,
		Parent = panel,
	}, {
		Create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, line in lines do
		Create("TextLabel", {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			Font = Theme.BodyFont,
			TextSize = 17,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Theme.Colors.Text,
			Text = "› " .. line,
			Parent = list,
		})
	end
	return panel
end

return NextUp
