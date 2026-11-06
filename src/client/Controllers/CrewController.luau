--!strict
--[[
	CrewController — everything about playing together on the client (prompt §5, §4.8).

	  * Crew panel (Hub only): your party, "+ Invite" (players in this server),
	    "Invite friends" (Roblox's invite prompt), "Leave".
	  * Invite pop-up with Join / No thanks.
	  * Quick-match banner while you stand on a van's pad.
	  * In jail: "Watch crew" spectates your teammates; P (or the Ping button) marks a spot for
	    your crew — so nobody sits bored in a cell.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Parent:WaitForChild("UI").Theme)

local CrewController = {} :: any
local controllers: any

local player = Players.LocalPlayer
local C = Theme.Colors

local gui: ScreenGui
local panel: Frame
local memberList: Frame
local leaveButton: TextButton
local pickList: Frame
local padBanner: TextLabel
local padSeenAt = 0
local jailBar: Frame
local members: { any } = {}
local inParty = false
local spectateIndex = 0

-- ── crew panel ──────────────────────────────────────────────────────────

local function renderMembers()
	for _, c in memberList:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local list: { any } = if inParty
		then members
		else { { userId = player.UserId, name = player.DisplayName, leader = true } }
	for i, m in list do
		Create("TextLabel", {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			Font = Theme.BodyFont,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if m.userId == player.UserId then C.Gold else C.Text,
			Text = (if m.leader and inParty then "👑 " else "• ") .. m.name,
			Parent = memberList,
		})
	end
	leaveButton.Visible = inParty
end

local function closePicker()
	pickList.Visible = false
	for _, c in pickList:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
end

local function openPicker()
	closePicker()
	local any = false
	for _, other in Players:GetPlayers() do
		local already = false
		for _, m in members do
			if m.userId == other.UserId then
				already = true
			end
		end
		if other ~= player and not already then
			any = true
			local b = Theme.button({
				Size = UDim2.new(1, 0, 0, 34),
				Text = other.DisplayName,
				BackgroundColor3 = C.PanelLight,
				Parent = pickList,
			})
			b.Activated:Connect(function()
				Remotes.get("RequestPartyInvite"):FireServer(other)
				closePicker()
			end)
		end
	end
	if not any then
		controllers.UIController:Toast("Nobody else is here yet — use Invite friends!")
		return
	end
	pickList.Visible = true
end

local function inviteFriends()
	local ok, canInvite = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and canInvite then
		pcall(function()
			SocialService:PromptGameInvite(player)
		end)
	else
		controllers.UIController:Toast("Invites aren't available here (try in the published game).")
	end
end

local function buildPanel()
	panel = Theme.panel({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.55, 0),
		Size = UDim2.fromOffset(220, 250),
		Visible = false,
		Parent = gui,
	})
	Theme.autoScale(panel)
	Theme.label({
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -20, 0, 26),
		Text = "YOUR CREW",
		TextColor3 = C.Gold,
		Parent = panel,
	})
	memberList = Create("Frame", {
		Position = UDim2.fromOffset(12, 36),
		Size = UDim2.new(1, -24, 0, 104),
		BackgroundTransparency = 1,
		Parent = panel,
	}, { Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }) })
	local invite = Theme.button({
		Position = UDim2.fromOffset(10, 144),
		Size = UDim2.new(1, -20, 0, 30),
		Text = "+ Invite",
		BackgroundColor3 = C.Good,
		Parent = panel,
	})
	invite.Activated:Connect(function()
		if pickList.Visible then
			closePicker()
		else
			openPicker()
		end
	end)
	local friends = Theme.button({
		Position = UDim2.fromOffset(10, 178),
		Size = UDim2.new(1, -20, 0, 30),
		Text = "Invite friends",
		BackgroundColor3 = C.Accent,
		Parent = panel,
	})
	friends.Activated:Connect(inviteFriends)
	leaveButton = Theme.button({
		Position = UDim2.fromOffset(10, 212),
		Size = UDim2.new(1, -20, 0, 30),
		Text = "Leave crew",
		BackgroundColor3 = C.Off,
		Visible = false,
		Parent = panel,
	})
	leaveButton.Activated:Connect(function()
		Remotes.get("RequestPartyLeave"):FireServer()
	end)
	pickList = Create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(-8, 0),
		Size = UDim2.fromOffset(180, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = panel,
	}, { Create("UIListLayout", { Padding = UDim.new(0, 4) }) })
	renderMembers()
end

-- ── invite pop-up ───────────────────────────────────────────────────────

local function showInvite(data: any)
	local pop = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 120),
		Size = UDim2.fromOffset(420, 120),
		ZIndex = 60,
		Parent = gui,
	})
	Theme.autoScale(pop)
	Theme.label({
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(1, -20, 0, 34),
		Text = data.fromName .. " wants you in their crew!",
		ZIndex = 61,
		Parent = pop,
	})
	local function answer(yes: boolean)
		Remotes.get("RequestPartyRespond"):FireServer(data.fromUserId, yes)
		pop:Destroy()
	end
	local join = Theme.button({
		Position = UDim2.fromOffset(20, 60),
		Size = UDim2.fromOffset(180, 46),
		Text = "Join",
		BackgroundColor3 = C.Good,
		ZIndex = 61,
		Parent = pop,
	})
	join.Activated:Connect(function()
		answer(true)
	end)
	local no = Theme.button({
		Position = UDim2.fromOffset(220, 60),
		Size = UDim2.fromOffset(180, 46),
		Text = "No thanks",
		BackgroundColor3 = C.Off,
		ZIndex = 61,
		Parent = pop,
	})
	no.Activated:Connect(function()
		answer(false)
	end)
	controllers.FeedbackController:Play("UiClick")
	task.delay(data.seconds or 25, function()
		if pop.Parent then
			pop:Destroy()
		end
	end)
end

-- ── jail: spectate + ping ───────────────────────────────────────────────

local function crewHumanoids(): { Humanoid }
	local out = {}
	local state = controllers.UIController:GetState()
	for _, id in (state and state.crew) or {} do
		local p = Players:GetPlayerByUserId(id)
		local hum = p and p ~= player and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			table.insert(out, hum)
		end
	end
	return out
end

local function resetCamera()
	spectateIndex = 0
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		Workspace.CurrentCamera.CameraSubject = hum
	end
end

local function spectateNext()
	local list = crewHumanoids()
	if #list == 0 then
		controllers.UIController:Toast("No crewmates to watch.")
		return
	end
	spectateIndex = spectateIndex % #list + 1
	Workspace.CurrentCamera.CameraSubject = list[spectateIndex]
end

function CrewController:Ping()
	if not controllers.UIController:IsInHeist() then
		return
	end
	local cam = Workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local ray = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		then cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
		else cam:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	if hit then
		Remotes.get("RequestPing"):FireServer(hit.Position)
	end
end

local function buildJailBar()
	jailBar = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(330, 56),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	Theme.autoScale(jailBar)
	local watch = Theme.button({
		Size = UDim2.fromOffset(160, 52),
		Text = "👀 Watch crew",
		BackgroundColor3 = C.PanelLight,
		Parent = jailBar,
	})
	watch.Activated:Connect(spectateNext)
	local ping = Theme.button({
		Position = UDim2.fromOffset(170, 0),
		Size = UDim2.fromOffset(160, 52),
		Text = "📍 Ping (P)",
		BackgroundColor3 = C.Accent,
		Parent = jailBar,
	})
	ping.Activated:Connect(function()
		CrewController:Ping()
	end)
end

-- ── wiring ──────────────────────────────────────────────────────────────

function CrewController:Init(c)
	controllers = c
end

function CrewController:Start()
	gui = Create("ScreenGui", {
		Name = "LootLegendsCrew",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 5,
		Parent = player:WaitForChild("PlayerGui"),
	})
	buildPanel()
	buildJailBar()
	padBanner = Theme.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -120),
		Size = UDim2.fromOffset(640, 40),
		TextColor3 = Color3.fromRGB(140, 255, 160),
		Text = "",
		Visible = false,
		Parent = gui,
	})
	Theme.autoScale(padBanner)

	Remotes.get("PartyState").OnClientEvent:Connect(function(state: any)
		if state.pad then
			local pad = state.pad
			padBanner.Text = string.format(
				"QUICK MATCH · %s · %d/%d crew · starting in %d…",
				pad.targetName,
				pad.count,
				pad.max,
				pad.seconds
			)
			padBanner.Visible = true
			padSeenAt = os.clock()
		end
		if state.members then
			members = state.members
			inParty = state.inParty == true
			renderMembers()
		end
	end)
	Remotes.get("PartyInvite").OnClientEvent:Connect(showInvite)

	UserInputService.InputBegan:Connect(function(io, processed)
		if processed then
			return
		end
		if io.KeyCode == Enum.KeyCode.P or io.KeyCode == Enum.KeyCode.ButtonL3 then
			self:Ping()
		end
	end)

	RunService.Heartbeat:Connect(function()
		local inHeist = controllers.UIController:IsInHeist()
		panel.Visible = not inHeist
		if inHeist then
			closePicker()
		end
		if padBanner.Visible and os.clock() - padSeenAt > 1.2 then
			padBanner.Visible = false
		end
		local state = controllers.UIController:GetState()
		local jailed = inHeist and state ~= nil and state.jailed
		jailBar.Visible = jailed and #(state.crew or {}) > 1
		if not jailed and spectateIndex ~= 0 then
			resetCamera()
		end
	end)
end

return CrewController
