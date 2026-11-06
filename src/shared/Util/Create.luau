--!strict
--[[
	Create — build Roblox instances in one expression.

	Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		Create("TextLabel", { Text = "Hi" }),
	})

	Props are set before Parent (faster, and avoids flicker). Children are parented last.
	This is our whole "UI library" (see DESIGN_NOTES D1).
]]

local function Create(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				(inst :: any)[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

return Create
