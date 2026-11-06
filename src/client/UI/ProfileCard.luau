--!strict
--[[
	ProfileCard — your progress at a glance in the Hub (top left): rank and title, XP bar to the
	next rank, cash, specialty and rest bonus. Updated from ProfileSync; hidden during heists.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Format = require(Shared.Util.Format)
local Ranks = require(Shared.Config.Ranks)
local Specialties = require(Shared.Config.Specialties)
local Progression = require(Shared.Logic.Progression)
local Daily = require(Shared.Logic.Daily)
local CrewJobs = require(Shared.Logic.CrewJobs)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors

local ProfileCard = {}
ProfileCard.__index = ProfileCard

function ProfileCard.new(gui: ScreenGui, onOpenMenu: () -> ())
	local self = setmetatable({}, ProfileCard) :: any
	local card = Theme.panel({
		Position = UDim2.fromOffset(12, 62),
		Size = UDim2.fromOffset(270, 176),
		Visible = false,
		Parent = gui,
	})
	Theme.autoScale(card)
	self.card = card
	self.rankLabel = Theme.label({
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Gold,
		Text = "Loading...",
		Parent = card,
	})
	local barBack = Create("Frame", {
		Position = UDim2.fromOffset(12, 42),
		Size = UDim2.new(1, -24, 0, 14),
		BackgroundColor3 = Color3.fromRGB(15, 14, 25),
		BorderSizePixel = 0,
		Parent = card,
	}, { Theme.corner(7) })
	self.xpFill = Create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(110, 180, 255),
		BorderSizePixel = 0,
		Parent = barBack,
	}, { Theme.corner(7) })
	self.xpLabel = Theme.label({
		Position = UDim2.fromOffset(12, 58),
		Size = UDim2.new(1, -24, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextDim,
		Text = "",
		Parent = card,
	})
	self.cashLabel = Theme.label({
		Position = UDim2.fromOffset(12, 80),
		Size = UDim2.new(0.55, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Cash,
		Text = "$0",
		Parent = card,
	})
	self.specLabel = Theme.label({
		Position = UDim2.new(0.55, 0, 0, 82),
		Size = UDim2.new(0.45, -12, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = card,
	})
	self.extraLabel = Theme.label({
		Position = UDim2.fromOffset(12, 108),
		Size = UDim2.new(1, -24, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(140, 220, 255),
		Text = "",
		Parent = card,
	})
	local menuButton = Theme.button({
		Position = UDim2.fromOffset(12, 132),
		Size = UDim2.new(1, -24, 0, 36),
		Text = "📅 Hideout & Daily (H)",
		BackgroundColor3 = C.Accent,
		Parent = card,
	})
	menuButton.Activated:Connect(onOpenMenu)
	self.menuButton = menuButton
	return self
end

function ProfileCard.SetVisible(self: any, visible: boolean)
	self.card.Visible = visible
end

function ProfileCard.Update(self: any, p: any)
	if not p then
		return
	end
	local def = Ranks.get(p.rank)
	self.rankLabel.Text =
		string.format("%sRank %d · %s", if p.infamy > 0 then "★" .. p.infamy .. " " else "", p.rank, def.name)
	local ratio = if def.xpToNext > 0 then p.xp / def.xpToNext else 1
	TweenService:Create(
		self.xpFill,
		TweenInfo.new(0.6, Enum.EasingStyle.Quad),
		{ Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1) }
	):Play()
	local nextRank, unlocks = Progression.nextUnlock(p.rank)
	if def.xpToNext > 0 then
		local nextText = if nextRank
				and nextRank == p.rank + 1
				and #unlocks > 0
			then " → " .. Progression.describeUnlock(unlocks[1])
			else ""
		self.xpLabel.Text = string.format("%d / %d XP%s", p.xp, def.xpToNext, nextText)
	else
		self.xpLabel.Text = "MAX RANK — Go Legendary soon!"
	end
	self.cashLabel.Text = Format.cash(p.cash)
	local spec = p.specialty and Specialties.ById[p.specialty]
	self.specLabel.Text = if spec then spec.icon .. " " .. spec.name else ""
	local extras = {}
	if p.rest and p.rest.heistsLeft > 0 and p.rest.bonus > 0 then
		table.insert(extras, string.format("Rested +%d%% XP", math.floor(p.rest.bonus * 100 + 0.5)))
	end
	-- things waiting for you (prompt §3: a reason to come back)
	local now = p.serverTime or os.time()
	if p.daily and Daily.canClaim(p.daily, now) then
		table.insert(extras, "🎁 Reward ready!")
	end
	if p.crew then
		local back = CrewJobs.nextReturn(p.crew, now)
		if back ~= nil and back <= 0 then
			table.insert(extras, "👥 Crew is back!")
		end
	end
	self.menuButton.BackgroundColor3 = if #extras > 0 then C.Gold else C.Accent
	if p.saving == false then
		table.insert(extras, "Saving off (Studio)")
	end
	self.extraLabel.Text = table.concat(extras, "  ·  ")
end

return ProfileCard
