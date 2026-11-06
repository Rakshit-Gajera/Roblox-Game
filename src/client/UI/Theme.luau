--!strict
-- Colours, fonts and small widget builders shared by every UI module.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Create = require(ReplicatedStorage:WaitForChild("Shared").Util.Create)

local Theme = {}

Theme.Font = Enum.Font.FredokaOne
Theme.BodyFont = Enum.Font.GothamBold

Theme.Colors = {
	Panel = Color3.fromRGB(28, 26, 44),
	PanelLight = Color3.fromRGB(48, 44, 72),
	Text = Color3.fromRGB(255, 255, 255),
	TextDim = Color3.fromRGB(190, 185, 215),
	Cash = Color3.fromRGB(120, 255, 140),
	Gold = Color3.fromRGB(255, 205, 60),
	Alarm = Color3.fromRGB(255, 70, 70),
	Accent = Color3.fromRGB(255, 140, 60),
	Good = Color3.fromRGB(90, 220, 120),
	Off = Color3.fromRGB(95, 90, 120),
	Bag = Color3.fromRGB(190, 140, 80),
}

function Theme.corner(radius: number?): Instance
	return Create("UICorner", { CornerRadius = UDim.new(0, radius or 14) })
end

function Theme.stroke(color: Color3?, thickness: number?): Instance
	return Create("UIStroke", {
		Color = color or Color3.fromRGB(0, 0, 0),
		Thickness = thickness or 2,
		Transparency = 0.2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Theme.panel(props: { [string]: any }): Frame
	local p = Create("Frame", {
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, { Theme.corner(), Theme.stroke(Color3.fromRGB(0, 0, 0), 2) })
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

function Theme.label(props: { [string]: any }): TextLabel
	local l = Create("TextLabel", {
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextColor3 = Theme.Colors.Text,
		TextScaled = true,
		Text = "",
	}, {
		Create("UIStroke", { Thickness = 1.5, Transparency = 0.35 }),
	})
	for k, v in props do
		(l :: any)[k] = v
	end
	return l
end

function Theme.button(props: { [string]: any }): TextButton
	local b = Create("TextButton", {
		BackgroundColor3 = Theme.Colors.Accent,
		Font = Theme.Font,
		TextColor3 = Theme.Colors.Text,
		TextScaled = true,
		AutoButtonColor = true,
		BorderSizePixel = 0,
	}, {
		Theme.corner(16),
		Create("UIStroke", { Thickness = 2.5, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		Create("UIPadding", {
			PaddingTop = UDim.new(0.12, 0),
			PaddingBottom = UDim.new(0.12, 0),
			PaddingLeft = UDim.new(0.06, 0),
			PaddingRight = UDim.new(0.06, 0),
		}),
	})
	for k, v in props do
		(b :: any)[k] = v
	end
	return b
end

--- A quick "pop": scale up then settle. Needs a UIScale child (created if missing).
function Theme.pop(gui: GuiObject, amount: number?)
	local scale = gui:FindFirstChildOfClass("UIScale") or Create("UIScale", { Parent = gui })
	scale.Scale = 1 + (amount or 0.25)
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

--- Scales a whole ScreenGui root so it reads well on small phones and big monitors.
function Theme.autoScale(root: GuiObject)
	local camera = workspace.CurrentCamera
	local scale = Create("UIScale", { Parent = root })
	local function update()
		local v = camera.ViewportSize
		scale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.6, 1.25)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
end

return Theme
