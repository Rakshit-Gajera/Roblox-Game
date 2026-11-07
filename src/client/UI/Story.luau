--!strict
--[[
	Story — short dialogue scenes for the season story (The Fox and The Copycats), M10.
	A panel at the bottom of the screen: portrait, name, the line typing out, and a Next button
	(or tap anywhere on the panel). Server sends them as "StoryScene".
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors

local Story = {}
Story.__index = Story

local PORTRAITS: { [string]: { icon: string, color: Color3 } } = {
	["The Fox"] = { icon = "🦊", color = Color3.fromRGB(255, 130, 40) },
	Copycat = { icon = "🐱", color = Color3.fromRGB(150, 110, 220) },
}

function Story.new(gui: ScreenGui, playSound: (string) -> ())
	local self = setmetatable({}, Story) :: any
	self.gui = gui
	self.playSound = playSound
	self.queue = {}
	self.playing = false
	return self
end

function Story.Play(self: any, scene: any)
	table.insert(self.queue, scene)
	if not self.playing then
		self:Next()
	end
end

function Story.Next(self: any)
	local scene = table.remove(self.queue, 1)
	if not scene then
		self.playing = false
		return
	end
	self.playing = true
	local panel = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.fromOffset(720, 190),
		ZIndex = 60,
		Parent = self.gui,
	})
	Theme.autoScale(panel)
	local portrait = Create("TextLabel", {
		Position = UDim2.fromOffset(16, 34),
		Size = UDim2.fromOffset(120, 120),
		BackgroundColor3 = C.PanelLight,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		Text = "",
		ZIndex = 61,
		Parent = panel,
	}, { Create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	Theme.label({
		Position = UDim2.fromOffset(16, 6),
		Size = UDim2.new(1, -32, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextDim,
		Text = string.format(
			"SEASON STORY · %s%s",
			scene.title,
			if scene.which == "outro" then " (complete!)" else ""
		),
		ZIndex = 61,
		Parent = panel,
	})
	local nameLabel = Theme.label({
		Position = UDim2.fromOffset(152, 34),
		Size = UDim2.new(1, -170, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		ZIndex = 61,
		Parent = panel,
	})
	local body = Create("TextLabel", {
		Position = UDim2.fromOffset(152, 70),
		Size = UDim2.new(1, -170, 0, 70),
		BackgroundTransparency = 1,
		Font = Theme.BodyFont,
		TextSize = 22,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.Text,
		Text = "",
		ZIndex = 61,
		Parent = panel,
	})
	local nextButton = Theme.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -12),
		Size = UDim2.fromOffset(150, 40),
		Text = "Next ▶",
		ZIndex = 62,
		Parent = panel,
	})
	local index = 0
	local token = 0
	local function show()
		index += 1
		local line = scene.lines[index]
		if not line then
			panel:Destroy()
			self:Next()
			return
		end
		local p = PORTRAITS[line.speaker] or { icon = "❓", color = C.Text }
		portrait.Text = p.icon
		nameLabel.Text = line.speaker
		nameLabel.TextColor3 = p.color
		nextButton.Text = if index == #scene.lines then "Got it!" else "Next ▶"
		self.playSound("UiClick")
		token += 1
		local my = token
		task.spawn(function()
			for i = 1, #line.text do
				if token ~= my or not body.Parent then
					return
				end
				body.Text = string.sub(line.text, 1, i)
				task.wait(0.018)
			end
		end)
	end
	nextButton.Activated:Connect(function()
		local line = scene.lines[index]
		if line and body.Text ~= line.text then
			token += 1 -- first tap finishes the typing
			body.Text = line.text
			return
		end
		show()
	end)
	show()
end

return Story
