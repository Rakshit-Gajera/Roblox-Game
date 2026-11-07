--!strict
--[[
	UIController — owns the screen: HUD, recap, toasts, big pop-up text and hints.
	It only *shows* server state (HeistState, ShowRecap, Toast); it never decides anything.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local UI = script.Parent.Parent:WaitForChild("UI")
local Theme = require(UI.Theme)
local HUD = require(UI.HUD)
local Recap = require(UI.Recap)
local Shop = require(UI.Shop)
local ProfileCard = require(UI.ProfileCard)
local HubMenu = require(UI.HubMenu)
local Story = require(UI.Story)
local TradeUI = require(UI.Trade)

local UIController = {} :: any
local controllers: any

local player = Players.LocalPlayer
local state: Types.HeistStatePayload? = nil
local stateReceivedAt = 0
local hud: any
local recap: any
local shop: any
local profileCard: any
local hubMenu: any
local profileReceivedAt = 0
local profile: any = nil
local bigLabel: TextLabel
local bigSub: TextLabel
local toastList: Frame
local bigToken = 0
local hintOverride: string? = nil
local hintOverrideUntil = 0

function UIController:Init(c)
	controllers = c
end

-- Text outlines (UIStroke) don't fade with TextTransparency, so fade them too.
local function fadeStroke(label: TextLabel, info: TweenInfo?, transparency: number)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if not stroke then
		return
	end
	if info then
		TweenService:Create(stroke, info, { Transparency = transparency }):Play()
	else
		stroke.Transparency = transparency
	end
end

--- Huge centred text that pops in and fades: "CLOSE CALL!", "BUSTED!", "LEGENDARY!"
function UIController:BigText(text: string, color: Color3?, sub: string?, duration: number?)
	bigToken += 1
	local token = bigToken
	bigLabel.Text = text
	bigLabel.TextColor3 = color or Theme.Colors.Gold
	bigLabel.TextTransparency = 0
	fadeStroke(bigLabel, nil, 0.35)
	bigSub.Text = sub or ""
	bigSub.TextTransparency = 0
	fadeStroke(bigSub, nil, 0.35)
	Theme.pop(bigLabel, 0.8)
	task.delay(duration or 1.4, function()
		if token ~= bigToken then
			return
		end
		local info = TweenInfo.new(0.4)
		TweenService:Create(bigLabel, info, { TextTransparency = 1 }):Play()
		fadeStroke(bigLabel, info, 1)
		TweenService:Create(bigSub, info, { TextTransparency = 1 }):Play()
		fadeStroke(bigSub, info, 1)
	end)
end

function UIController:Toast(text: string, color: Color3?)
	local label = Theme.label({
		Size = UDim2.new(1, 0, 0, 30),
		TextColor3 = color or Theme.Colors.Text,
		Text = text,
		Parent = toastList,
	})
	Theme.pop(label, 0.2)
	task.delay(2.8, function()
		TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		fadeStroke(label, TweenInfo.new(0.4), 1)
		task.wait(0.45)
		label:Destroy()
	end)
	-- keep at most 4 toasts on screen
	local labels = {}
	for _, child in toastList:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
	if #labels > 4 then
		labels[1]:Destroy()
	end
end

--- Show a hint for a while instead of the automatic one.
function UIController:Hint(text: string, seconds: number)
	hintOverride = text
	hintOverrideUntil = os.clock() + seconds
end

function UIController:PopSecured()
	if hud then
		hud:PopSecured()
	end
end

function UIController:GetState(): Types.HeistStatePayload?
	return state
end

function UIController:GetProfile(): any
	return profile
end

function UIController:OpenShop()
	if shop and not self:IsInHeist() then
		shop:Open()
	end
end

function UIController:OpenHubMenu(tab: string?)
	if hubMenu and not self:IsInHeist() then
		if shop then
			shop:Close()
		end
		hubMenu:Open(tab)
	end
end

function UIController:IsInHeist(): boolean
	return state ~= nil and state.phase ~= "Ended"
end

local function autoHint(s: Types.HeistStatePayload): string
	if s.jailed then
		return "Busted! Pick the lock to break out."
	elseif s.busy then
		return "Working on it... guards can still catch you!"
	elseif s.hidden then
		return "Hidden! Guards can't see you. Press E to come out."
	elseif s.disguise then
		return "Disguised! WALK past the guards — running blows your cover."
	elseif s.phase == "Alarm" then
		return "RUN! Get to the van before the cops arrive!"
	elseif s.bagValue > 0 then
		return "Walk into the van to stash your loot — or throw your bag at it!"
	elseif s.securedValue > 0 then
		return "Grab more loot, or press E at the van to ESCAPE."
	end
	return "Sneak in and grab the loot! Stay out of the guard's light."
end

function UIController:Start()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local gui = Create("ScreenGui", {
		Name = "LootLegendsUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})

	local input = function()
		return controllers.InputController
	end
	hud = HUD.new(gui, {
		setSprint = function(on)
			input():SetSprint(on)
		end,
		isSprinting = function()
			return input():IsSprinting()
		end,
		throwBag = function()
			input():ThrowBag()
		end,
		dropBag = function()
			input():DropBag()
		end,
		throwDonut = function()
			input():ThrowDonut()
		end,
		useGadget = function(slot)
			controllers.GadgetController:Use(slot)
		end,
		leaveHeist = function()
			Remotes.get("RequestLeaveHeist"):FireServer()
		end,
	})
	hubMenu = HubMenu.new(gui, function(name)
		controllers.FeedbackController:Play(name)
	end, function()
		-- server time now = last synced server time + time since then
		local p = profile
		return if p and p.serverTime then p.serverTime + (os.clock() - profileReceivedAt) else os.time()
	end)
	profileCard = ProfileCard.new(gui, function()
		self:OpenHubMenu()
	end)
	shop = Shop.new(gui, function(name)
		controllers.FeedbackController:Play(name)
	end)

	recap = Recap.new(gui, function(targetId: string?)
		Remotes.get("RequestPlayAgain"):FireServer(targetId)
		self:BigText("NEXT JOB...", Theme.Colors.Gold, "Get ready!", 1.2)
	end, function(name)
		controllers.FeedbackController:Play(name)
	end, function()
		shop:Open()
	end, function()
		return profile
	end)

	-- big centre text
	local bigHolder = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(700, 140),
		BackgroundTransparency = 1,
		ZIndex = 30,
		Parent = gui,
	})
	Theme.autoScale(bigHolder)
	bigLabel = Theme.label({ Size = UDim2.new(1, 0, 0, 96), TextTransparency = 1, ZIndex = 30, Parent = bigHolder })
	bigSub = Theme.label({
		Position = UDim2.fromOffset(0, 98),
		Size = UDim2.new(1, 0, 0, 34),
		TextTransparency = 1,
		ZIndex = 30,
		Parent = bigHolder,
	})

	-- toasts
	local toastHolder = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -86),
		Size = UDim2.fromOffset(620, 140),
		BackgroundTransparency = 1,
		ZIndex = 25,
		Parent = gui,
	})
	Theme.autoScale(toastHolder)
	toastList = Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = toastHolder }, {
		Create("UIListLayout", {
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		}),
	})

	Remotes.get("HeistState").OnClientEvent:Connect(function(s: Types.HeistStatePayload)
		state = s
		stateReceivedAt = os.clock()
		if not recap:IsOpen() then
			hud:SetVisible(true)
		end
	end)

	Remotes.get("ProfileSync").OnClientEvent:Connect(function(p: any)
		profile = p
		profileReceivedAt = os.clock()
		shop:SetProfile(p)
		hubMenu:SetProfile(p)
		profileCard:Update(p)
	end)

	Remotes.get("ShowRecap").OnClientEvent:Connect(function(r: Types.RecapPayload)
		state = nil
		hud:SetVisible(false)
		recap:Show(r)
		local p = profile
		if p and p.stats and p.stats.heists <= 1 and p.cash >= 150 then
			local anyUpgrade = false
			for _, lvl in p.upgrades do
				if lvl > 0 then
					anyUpgrade = true
				end
			end
			if not anyUpgrade then
				recap:HighlightShop()
			end
		end
		-- celebrate rank-ups a moment after the card appears
		local progress = r.progress
		if progress and #progress.rankUps > 0 then
			local last = progress.rankUps[#progress.rankUps]
			task.delay(1.2, function()
				self:BigText(
					"RANK UP!",
					Theme.Colors.Gold,
					last.name .. (if #last.unlocks > 0 then " — " .. table.concat(last.unlocks, ", ") else ""),
					3
				)
				controllers.FeedbackController:Play("StarPop")
				controllers.CameraController:Shake(0.3, 0.3)
			end)
		end
	end)

	-- left a co-op heist early: back in the Hub, hide the heist HUD
	Remotes.get("HeistEvent").OnClientEvent:Connect(function(kind: string)
		if kind == "YouLeft" then
			state = nil
			hud:SetVisible(false)
		end
	end)

	Remotes.get("OpenUI").OnClientEvent:Connect(function(name: string)
		if name == "Shop" then
			self:OpenShop()
		elseif name == "Raids" then
			self:OpenHubMenu("Raids")
		elseif name == "HubMenu" then
			self:OpenHubMenu()
		elseif name == "Codes" then
			self:OpenHubMenu("Codes")
		end
	end)

	-- rare moments for everyone (Mythic loot, Platinum mastery, sets, Diamond tier)
	local banner = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(820, 40),
		TextTransparency = 1,
		ZIndex = 35,
		Parent = gui,
	})
	Theme.autoScale(banner)
	local bannerToken = 0
	Remotes.get("Announce").OnClientEvent:Connect(function(text: string, color: Color3, global: boolean)
		bannerToken += 1
		local token = bannerToken
		banner.Text = (if global then "🌍 " else "📣 ") .. text
		banner.TextColor3 = color
		banner.TextTransparency = 0
		Theme.pop(banner, 0.3)
		controllers.FeedbackController:Play("StarPop")
		task.delay(5, function()
			if token == bannerToken then
				TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
			end
		end)
	end)

	-- season (M10): pass state for the Season tab, and story scenes
	local story = Story.new(gui, function(name)
		controllers.FeedbackController:Play(name)
	end)
	Remotes.get("StoryScene").OnClientEvent:Connect(function(scene: any)
		story:Play(scene)
	end)
	local trade = TradeUI.new(gui, function(name)
		controllers.FeedbackController:Play(name)
	end)
	Remotes.get("TradeState").OnClientEvent:Connect(function(s: any)
		if s then
			hubMenu:Close()
		end
		trade:Show(s)
	end)
	Remotes.get("TradeAsk").OnClientEvent:Connect(function(data: any)
		trade:Ask(data)
	end)
	Remotes.get("RaidState").OnClientEvent:Connect(function(data: any)
		if not data then
			return
		end
		hubMenu.raid = { data = data, at = hubMenu.serverNow() }
		if hubMenu:IsOpen() and hubMenu.tab == "Raids" then
			hubMenu:Render()
		end
	end)
	Remotes.get("SeasonState").OnClientEvent:Connect(function(data: any)
		hubMenu.season = { data = data, at = hubMenu.serverNow() }
		if hubMenu:IsOpen() and hubMenu.tab == "Season" then
			hubMenu:Render()
		end
	end)
	Remotes.get("WeeklyState").OnClientEvent:Connect(function(data: any)
		if not data then
			return
		end
		hubMenu.weekly = { data = data, at = hubMenu.serverNow() }
		if hubMenu:IsOpen() and hubMenu.tab == "Weekly" then
			hubMenu:Render()
		end
	end)
	Remotes.get("CrewState").OnClientEvent:Connect(function(data: any)
		hubMenu.crewState = data
		hubMenu.leaveConfirm = false
		if hubMenu:IsOpen() and hubMenu.tab == "Crew" then
			hubMenu:Render()
		end
	end)

	Remotes.get("Leaderboard").OnClientEvent:Connect(function(data: any)
		hubMenu.leaderboard = data
		if hubMenu:IsOpen() and hubMenu.tab == "Leaders" then
			hubMenu:Render()
		end
	end)

	-- visiting someone's hideout: their Trophy Hall + a Like button
	Remotes.get("HideoutView").OnClientEvent:Connect(function(v: any)
		local pop = Theme.panel({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(460, 360),
			ZIndex = 60,
			Parent = gui,
		})
		Theme.autoScale(pop)
		Theme.label({
			Position = UDim2.fromOffset(12, 10),
			Size = UDim2.new(1, -24, 0, 34),
			Text = v.name .. "'s Hideout",
			TextColor3 = Theme.Colors.Gold,
			ZIndex = 61,
			Parent = pop,
		})
		Theme.label({
			Position = UDim2.fromOffset(12, 46),
			Size = UDim2.new(1, -24, 0, 22),
			Text = string.format("Rank %d · %s · ❤️ %d · earns $%d/h", v.rank, v.title, v.likes, v.rate),
			TextColor3 = Theme.Colors.TextDim,
			ZIndex = 61,
			Parent = pop,
		})
		local names = {}
		for _, t in v.trophies do
			table.insert(names, t.name .. " (" .. t.rarity .. ")")
		end
		Create("TextLabel", {
			Position = UDim2.fromOffset(16, 76),
			Size = UDim2.new(1, -32, 1, -150),
			BackgroundTransparency = 1,
			Font = Theme.BodyFont,
			TextSize = 17,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Theme.Colors.Text,
			Text = if #names > 0
				then "🏛 Trophy Hall:\n" .. table.concat(names, "\n")
				else "No trophies on display yet.",
			ZIndex = 61,
			Parent = pop,
		})
		local like = Theme.button({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 16, 1, -14),
			Size = UDim2.fromOffset(200, 50),
			Text = "❤️ Like",
			BackgroundColor3 = Color3.fromRGB(230, 80, 120),
			ZIndex = 61,
			Parent = pop,
		})
		like.Activated:Connect(function()
			Remotes.get("RequestHideout"):FireServer("like", v.userId)
			pop:Destroy()
		end)
		local closeB = Theme.button({
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -16, 1, -14),
			Size = UDim2.fromOffset(160, 50),
			Text = "Close",
			BackgroundColor3 = Theme.Colors.PanelLight,
			ZIndex = 61,
			Parent = pop,
		})
		closeB.Activated:Connect(function()
			pop:Destroy()
		end)
	end)

	Remotes.get("Toast").OnClientEvent:Connect(function(text: string, color: Color3?)
		self:Toast(text, color)
	end)

	-- Enter / gamepad A on the recap = play again
	UserInputService.InputBegan:Connect(function(io, processed)
		if processed then
			return
		end
		if (io.KeyCode == Enum.KeyCode.H or io.KeyCode == Enum.KeyCode.ButtonY) and not self:IsInHeist() then
			if hubMenu:IsOpen() then
				hubMenu:Close()
			else
				recap:Hide()
				self:OpenHubMenu()
			end
			return
		end
		if not recap:IsOpen() then
			if (io.KeyCode == Enum.KeyCode.B or io.KeyCode == Enum.KeyCode.ButtonY) and not self:IsInHeist() then
				if shop:IsOpen() then
					shop:Close()
				else
					shop:Open()
				end
			end
			return
		end
		if shop:IsOpen() then
			if io.KeyCode == Enum.KeyCode.B or io.KeyCode == Enum.KeyCode.ButtonB then
				shop:Close()
			end
			return
		end
		if io.KeyCode == Enum.KeyCode.Return or io.KeyCode == Enum.KeyCode.ButtonA then
			recap:Hide()
			Remotes.get("RequestPlayAgain"):FireServer()
		elseif io.KeyCode == Enum.KeyCode.B or io.KeyCode == Enum.KeyCode.ButtonY then
			shop:Open()
		end
	end)

	RunService.RenderStepped:Connect(function()
		profileCard:SetVisible(profile ~= nil and not self:IsInHeist() and not recap:IsOpen())
		if hubMenu:IsOpen() and self:IsInHeist() then
			hubMenu:Close()
		end
		local s = state
		if not s then
			return
		end
		-- elapsed ticks smoothly between server updates (display only)
		local elapsed = s.elapsed + (os.clock() - stateReceivedAt)
		local shown: Types.HeistStatePayload = table.clone(s)
		if s.escapeRemaining then
			shown.escapeRemaining = math.max(0, s.escapeRemaining - (os.clock() - stateReceivedAt))
		end
		hud:Update(shown, elapsed)
		if hintOverride and os.clock() < hintOverrideUntil then
			hud:SetHint(hintOverride)
		else
			hud:SetHint(autoHint(s))
		end
	end)
end

return UIController
