--!strict
--[[
	FlexService — status you earn and show off (prompt §7, §10).

	  * Nametags: display name + "Rank 12 · <title>", Infamy colour, weekly tier badge,
	    high ranks glow. Replaces the default Roblox name.
	  * Titles (mastery, sets, achievements, weekly tiers) — pick one in the Profile tab.
	  * Auras and trails — earned only, equip one of each.
	  * Loot Catalog + collection sets (permanent cash bonus, title, cosmetic).
	  * Achievements (+ Roblox badge hooks), pity counter, rare-loot announcements.
	  * Group bonus (+10% cash for members of Config/Community.GroupId).

	Remote: RequestProfile(action, ...)  "title", text  |  "equip", "Aura"|"Trail", id ("" = none)
]]

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared.Util.Create)
local Flex = require(Shared.Logic.Flex)
local Ranks = require(Shared.Config.Ranks)
local Loot = require(Shared.Config.Loot)
local Cosmetics = require(Shared.Config.Cosmetics)
local Community = require(Shared.Config.Community)
local Economy = require(Shared.Config.Economy)
local TimeKeys = require(Shared.Util.TimeKeys)
local Progression = require(Shared.Logic.Progression)
local Net = require(script.Parent.Parent.Net)

local FlexService = {} :: any
local services: any
local inGroup: { [Player]: boolean } = {}
local GOOD = Color3.fromRGB(120, 255, 140)

local TIER_BADGE = { Bronze = "🥉", Silver = "🥈", Gold = "🥇", Diamond = "💎" }

local function profileOf(player: Player): any
	return services.DataService:Get(player)
end

--- The title text shown on the nametag ("" → rank name; "@Weekly" → this week's tier).
function FlexService:TitleText(p: any): string
	if p.title == "@Weekly" then
		if p.weekly and p.weekly.tier ~= "" and p.weekly.week == TimeKeys.weekKey(os.time()) then
			return p.weekly.tier .. " Thief"
		end
		return Ranks.get(p.rank).name
	end
	if p.title ~= "" and p.titles[p.title] then
		return p.title
	end
	return Ranks.get(p.rank).name
end

-- ── nametags and cosmetics ──────────────────────────────────────────────

function FlexService:RefreshNametag(player: Player)
	local p = profileOf(player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not p or not head or not hum then
		return
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local gui = head:FindFirstChild("Nametag") :: BillboardGui?
	if not gui then
		local g = Create("BillboardGui", {
			Name = "Nametag",
			Size = UDim2.fromOffset(240, 52),
			StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0),
			MaxDistance = 90,
			LightInfluence = 0,
			Parent = head,
		})
		Create("TextLabel", {
			Name = "NameLabel",
			Size = UDim2.fromScale(1, 0.55),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextStrokeTransparency = 0.3,
			Parent = g,
		})
		Create("TextLabel", {
			Name = "SubLabel",
			Position = UDim2.fromScale(0, 0.55),
			Size = UDim2.fromScale(1, 0.45),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextStrokeTransparency = 0.3,
			Parent = g,
		})
		gui = g
	end
	local nameLabel = (gui :: BillboardGui):FindFirstChild("NameLabel") :: TextLabel
	local subLabel = (gui :: BillboardGui):FindFirstChild("SubLabel") :: TextLabel
	local week = TimeKeys.weekKey(os.time())
	local badge = if p.weekly and p.weekly.week == week then TIER_BADGE[p.weekly.tier] else nil
	local crewTag = services.CrewService:TagOf(player)
	nameLabel.Text = (if badge then badge .. " " else "")
		.. (if crewTag then "[" .. crewTag .. "] " else "")
		.. player.DisplayName
	nameLabel.TextColor3 = if p.infamy > 0 then Color3.fromRGB(255, 120, 200) else Color3.new(1, 1, 1)
	subLabel.Text = string.format(
		"%sRank %d · %s",
		if p.infamy > 0 then "★" .. p.infamy .. " " else "",
		p.rank,
		self:TitleText(p)
	)
	-- high ranks glow
	subLabel.TextColor3 = if p.rank >= 20
		then Color3.fromRGB(255, 215, 80)
		elseif p.rank >= 10 then Color3.fromRGB(140, 220, 255)
		else Color3.fromRGB(220, 220, 230)
	subLabel.TextStrokeColor3 = if p.rank >= 20 then Color3.fromRGB(120, 70, 0) else Color3.new(0, 0, 0)
end

function FlexService:ApplyCosmetics(player: Player)
	local p = profileOf(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not p or not hrp then
		return
	end
	for _, name in { "LL_Aura", "LL_TrailA", "LL_TrailB", "LL_Trail" } do
		local old = hrp:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local aura = Cosmetics.ById[p.equipped.Aura]
	if aura and p.cosmetics[aura.id] then
		Create("ParticleEmitter", {
			Name = "LL_Aura",
			Color = ColorSequence.new(aura.color),
			LightEmission = 1,
			Size = NumberSequence.new(0.6, 0),
			Transparency = NumberSequence.new(0.2, 1),
			Lifetime = NumberRange.new(0.8, 1.2),
			Rate = 14,
			Speed = NumberRange.new(1, 2),
			SpreadAngle = Vector2.new(180, 180),
			Parent = hrp,
		})
	end
	local trail = Cosmetics.ById[p.equipped.Trail]
	if trail and p.cosmetics[trail.id] then
		local a0 = Create("Attachment", { Name = "LL_TrailA", Position = Vector3.new(0, 0.9, 0.4), Parent = hrp })
		local a1 = Create("Attachment", { Name = "LL_TrailB", Position = Vector3.new(0, -0.9, 0.4), Parent = hrp })
		Create("Trail", {
			Name = "LL_Trail",
			Attachment0 = a0,
			Attachment1 = a1,
			Color = ColorSequence.new(trail.color),
			LightEmission = 0.8,
			Lifetime = 0.6,
			Transparency = NumberSequence.new(0.2, 1),
			Parent = hrp,
		})
	end
end

-- ── achievements, sets, pity ────────────────────────────────────────────

local function grantCosmetic(p: any, id: string?)
	if id and Cosmetics.ById[id] then
		p.cosmetics[id] = true
	end
end

function FlexService:CheckAchievements(player: Player)
	local p = profileOf(player)
	if not p then
		return
	end
	for _, a in Flex.newAchievements(p.achievements, Flex.achievementValues(p)) do
		p.achievements[a.id] = os.time()
		if a.cash > 0 then
			services.EconomyService:AddCash(player, a.cash, "Achievement", a.id)
		end
		if a.title then
			p.titles[a.title] = true
		end
		grantCosmetic(p, a.cosmetic)
		if a.badgeId > 0 then
			task.spawn(function()
				pcall(function()
					BadgeService:AwardBadge(player.UserId, a.badgeId)
				end)
			end)
		end
		Net.fire(player, "HeistEvent", "Achievement", { name = a.name, description = a.description })
	end
	services.DataService:Changed(player)
end

export type HeistInfo = {
	items: { string }, -- every item secured this heist
	gotRare: boolean,
	targetName: string,
	masteryTierUp: boolean,
	masteryTierName: string?,
}

--- Everything flex-related after a heist: catalog, sets, pity, announcements, mastery title.
function FlexService:AfterHeist(player: Player, info: HeistInfo)
	local p = profileOf(player)
	if not p then
		return
	end
	local fresh = Flex.recordItems(p.catalog, info.items)
	if #fresh > 0 then
		services.HeistService:Toast(
			player,
			string.format("📖 %d new item%s in your Loot Catalog!", #fresh, if #fresh > 1 then "s" else ""),
			GOOD
		)
	end
	for _, set in Flex.newlyCompletedSets(p.catalog, p.sets) do
		p.sets[set.id] = true
		p.titles[set.title] = true
		grantCosmetic(p, set.cosmetic)
		services.AnnouncementService:Server(player.DisplayName .. " completed the " .. set.name .. " collection!")
	end
	p.pity = Flex.pityAfter(p.pity, info.gotRare)

	local announced = {}
	for _, id in info.items do
		local item = Loot.ById[id]
		if item and not announced[id] then
			announced[id] = true
			if item.rarity == "Mythic" then
				services.AnnouncementService:Global(
					string.format("%s just stole %s — MYTHIC!", player.DisplayName, item.name)
				)
			elseif item.rarity == "Legendary" then
				services.AnnouncementService:Server(
					string.format("%s got away with %s (Legendary)!", player.DisplayName, item.name)
				)
			end
		end
	end
	if info.masteryTierUp and info.masteryTierName then
		local title = info.targetName .. " " .. info.masteryTierName
		p.titles[title] = true
		services.HeistService:Toast(player, "New title: " .. title, GOOD)
		if info.masteryTierName == "Platinum" then
			services.AnnouncementService:Global(
				string.format("%s reached PLATINUM mastery of the %s!", player.DisplayName, info.targetName)
			)
		end
	end
	self:CheckAchievements(player)
	services.DataService:Changed(player)
end

--- Does anyone in this group need a pity drop (no Rare+ for a while)?
function FlexService:PityFor(players: { Player }): boolean
	for _, player in players do
		local p = profileOf(player)
		if p and Flex.pityActive(p.pity) then
			return true
		end
	end
	return false
end

--- Permanent personal cash bonuses: collection sets + group membership. Returns factors.
function FlexService:CashFactors(player: Player): { { label: string, mult: number } }
	local p = profileOf(player)
	local out = {}
	if p then
		local sets = Flex.collectionBonus(p.sets)
		if sets > 0 then
			table.insert(out, { label = "Collections", mult = 1 + sets })
		end
	end
	if inGroup[player] then
		table.insert(out, { label = "Group", mult = 1 + Economy.GroupCashBonus })
	end
	local pet = services.PetService:Bonus(player)
	if pet.cash > 0 then
		table.insert(out, { label = "Pet", mult = 1 + pet.cash })
	end
	return out
end

-- ── wiring ──────────────────────────────────────────────────────────────

function FlexService:Init(s)
	services = s
end

function FlexService:Start()
	services.DataService:OnLoaded(function(player: Player, p: any)
		-- backfill: titles for mastery tiers and cosmetics from ranks earned before M7
		for _, u in Progression.unlocksBetween(0, p.rank) do
			local cosmetic = string.match(u, "^Cosmetic:(.+)$")
			grantCosmetic(p, cosmetic)
		end
		self:CheckAchievements(player)
		self:RefreshNametag(player)
		self:ApplyCosmetics(player)
		if Community.GroupId > 0 then
			task.spawn(function()
				local ok, member = pcall(function()
					return player:IsInGroupAsync(Community.GroupId)
				end)
				inGroup[player] = ok and member == true
			end)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("Head", 10)
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.5)
			self:RefreshNametag(player)
			self:ApplyCosmetics(player)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		inGroup[player] = nil
	end)

	Net.on("RequestProfile", { rate = { 6, 2 } }, function(player, action, a, b)
		local p = profileOf(player)
		if not p then
			return
		end
		if action == "title" and typeof(a) == "string" then
			if a == "" or a == "@Weekly" or p.titles[a] then
				p.title = a
			end
		elseif action == "buy" and typeof(a) == "string" then
			-- van paint jobs (cash only, cosmetic)
			local def = Cosmetics.ById[a]
			if def and def.price and not p.cosmetics[a] then
				if services.EconomyService:SpendCash(player, def.price, "Cosmetic", "Cosmetic_" .. a) then
					p.cosmetics[a] = true
					p.equipped[def.kind] = a
					services.HeistService:Toast(
						player,
						"New paint job: " .. def.name .. "!",
						Color3.fromRGB(120, 255, 140)
					)
				else
					services.HeistService:Toast(player, "Not enough cash.")
				end
			end
		elseif action == "legendary" then
			local ok, msg = services.ProgressionService:GoLegendary(player)
			services.HeistService:Toast(
				player,
				msg,
				if ok then Color3.fromRGB(255, 215, 60) else Color3.fromRGB(255, 170, 90)
			)
		elseif action == "equip" and (a == "Aura" or a == "Trail" or a == "Van") and typeof(b) == "string" then
			local def = Cosmetics.ById[b]
			if b == "" or (def and def.kind == a and p.cosmetics[b]) then
				p.equipped[a] = b
				self:ApplyCosmetics(player)
			end
		else
			return Net.reject(player, "RequestProfile", "bad action")
		end
		self:RefreshNametag(player)
		services.DataService:Changed(player)
	end)
end

return FlexService
