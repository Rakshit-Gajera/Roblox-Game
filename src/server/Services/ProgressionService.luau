--!strict
--[[
	ProgressionService — XP, ranks, mastery, upgrades, gadgets and loadout (prompt §7).
	The rules live in Logic/Progression (shared + tested); this service applies them to the
	saved profile, handles shop requests, and tells other services a player's current stats.

	Remotes (all validated server-side; cash only changes through EconomyService):
	  RequestBuyUpgrade(upgradeId)  RequestBuyGadget(gadgetId)  RequestSetLoadout({gadgetIds})
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progression = require(Shared.Logic.Progression)
local Payout = require(Shared.Logic.Payout)
local Ranks = require(Shared.Config.Ranks)
local Upgrades = require(Shared.Config.Upgrades)
local Gadgets = require(Shared.Config.Gadgets)
local Economy = require(Shared.Config.Economy)
local Specialties = require(Shared.Config.Specialties)
local Net = require(script.Parent.Parent.Net)

local ProgressionService = {} :: any
local FIRST_HEIST_BONUS_XP = 50
local services: any

local function profileOf(player: Player): any
	return services.DataService:Get(player)
end

-- Give free rewards that come with ranks (e.g. the Donut at rank 2) and keep the loadout valid.
local function grantRankRewards(p: any)
	for _, id in Progression.unlocksBetween(0, p.rank) do
		local cosmetic = string.match(id, "^Cosmetic:(.+)$")
		if cosmetic then
			p.cosmetics[cosmetic] = true -- rank cosmetics (e.g. the rank 22 trail)
		end
		local gadgetId = string.match(id, "^Gadget:(.+)$")
		local g = gadgetId and Gadgets.ById[gadgetId]
		if g and g.ready and g.price == 0 and not p.gadgets[g.id] then
			p.gadgets[g.id] = true
			if #p.loadout < Progression.loadoutSlots(p.rank) then
				table.insert(p.loadout, g.id)
			end
		end
	end
	p.loadout = Progression.cleanLoadout(p.loadout, p.gadgets, p.rank)
end

--- Called by DataService right after a profile loads.
function ProgressionService:OnJoin(_player: Player, p: any, now: number)
	Progression.restOnJoin(p.rest, now)
	grantRankRewards(p)
end

--- The rank used for UNLOCKS (targets, raids, trading...). Legendary players (Infamy 1+) keep
--- everything they unlocked, so they count as max rank here even after their rank resets.
function ProgressionService:GetRank(player: Player): number
	local p = profileOf(player)
	if not p then
		return 1
	end
	return if p.infamy > 0 then Ranks.MaxRank else p.rank
end

--- Prestige ("Go Legendary", rank 30): rank and XP back to 1, Infamy +1 (a permanent cash
--- bonus and a ★ on your nametag). You keep cash, upgrades, gadgets, unlocks, pets, cosmetics.
--- The first time also gives the Legend Dragon pet.
function ProgressionService:GoLegendary(player: Player): (boolean, string)
	local p = profileOf(player)
	if not p then
		return false, "Still loading..."
	end
	if p.rank < Ranks.MaxRank then
		return false, string.format("Reach rank %d first.", Ranks.MaxRank)
	end
	if services.HeistService:GetHeistOf(player) then
		return false, "Finish your heist first."
	end
	p.infamy += 1
	p.rank = 1
	p.xp = 0
	p.titles["Legend ★" .. p.infamy] = true
	services.TelemetryService:Progression(player, "Infamy", p.infamy, "Legendary")
	services.AnnouncementService:Global(
		string.format("★ %s went LEGENDARY (Infamy %d)!", player.DisplayName, p.infamy)
	)
	services.PetService:Give(player, "LegendDragon")
	services.EconomyService:UpdateLeaderstats(player)
	services.FlexService:RefreshNametag(player)
	services.DataService:Changed(player)
	return true,
		string.format(
			"LEGENDARY! Infamy %d: +%d%% cash forever. Rank 1 again — you keep all your unlocks.",
			p.infamy,
			math.floor(Payout.infamyBonus(p.infamy) * 100 + 0.5)
		)
end

--- Gameplay stats from upgrades (speed, bag size, noise, mini-game assist).
function ProgressionService:Stats(player: Player): Progression.PlayerStats
	local p = profileOf(player)
	if not p then
		return Progression.stats({})
	end
	return Progression.stats(p.upgrades, if p.specialty ~= "" then p.specialty else nil)
end

function ProgressionService:Loadout(player: Player): { string }
	local p = profileOf(player)
	return if p then table.clone(p.loadout) else {}
end

function ProgressionService:Infamy(player: Player): number
	local p = profileOf(player)
	return if p then p.infamy else 0
end

--- Mastery cash bonus on a target (0 until Bronze).
function ProgressionService:MasteryBonus(player: Player, targetId: string): number
	local p = profileOf(player)
	local rec = p and p.mastery[targetId]
	if not rec then
		return 0
	end
	local _, tier = Progression.masteryTier(rec.stars)
	return if tier then tier.cashBonus else 0
end

export type HeistResult = {
	targetId: string,
	escaped: boolean,
	stars: number,
	starFlags: { ghost: boolean, speedy: boolean, greedy: boolean },
	crewHeist: boolean?,
	cash: number,
	elapsed: number,
	timesCaught: number,
	closeCalls: number,
	lootSecured: number,
	withFriends: boolean?,
}

--- Apply a finished heist to the profile. Returns what changed, for the recap card.
function ProgressionService:AwardHeist(player: Player, r: HeistResult): any
	local p = profileOf(player)
	if not p then
		return nil
	end
	-- lifetime stats
	local st = p.stats
	st.heists += 1
	st.escapes += if r.escaped then 1 else 0
	st.lootSecured += r.lootSecured
	st.timesCaught += r.timesCaught
	st.closeCalls += r.closeCalls
	st.starsEarned += r.stars
	if r.escaped and r.starFlags.ghost then
		st.ghostRuns += 1
	end
	if r.escaped and r.timesCaught == 0 then
		st.untouchableRuns += 1
	end
	if r.escaped and r.crewHeist then
		st.crewHeists += 1
	end

	-- mastery
	local rec = p.mastery[r.targetId]
	if not rec then
		rec = { stars = 0, escapes = 0, bestTime = nil, starTypes = { ghost = false, speedy = false, greedy = false } }
		p.mastery[r.targetId] = rec
	end
	local tierBefore = Progression.masteryTier(rec.stars)
	rec.stars += r.stars
	if r.escaped then
		rec.escapes += 1
		if rec.bestTime == nil or r.elapsed < rec.bestTime then
			rec.bestTime = r.elapsed
		end
	end
	for k, v in r.starFlags do
		if v then
			(rec.starTypes :: any)[k] = true
		end
	end
	local tierAfter, tier, nextTier = Progression.masteryTier(rec.stars)

	-- XP, rest bonus, ranks
	local baseXp = Progression.heistXp({ escaped = r.escaped, stars = r.stars, cashEarned = r.cash })
	if st.heists == 1 then
		baseXp += FIRST_HEIST_BONUS_XP -- guarantees rank 2 after the very first heist (prompt §11)
	end
	if r.withFriends then
		baseXp = math.floor(baseXp * (1 + Economy.FriendsXpBonus) + 0.5)
	end
	-- live boosts: LiveOps XP events and the weekend boost (M8)
	-- your pet's XP bonus
	local petXp = services.PetService:Bonus(player).xp
	if petXp > 0 then
		baseXp = math.floor(baseXp * (1 + petXp) + 0.5)
	end
	local xpBoost = services.LiveOpsService:Boosts().xp
	if xpBoost ~= 1 then
		baseXp = math.floor(baseXp * xpBoost + 0.5)
	end
	local xp, restBonus = Progression.applyRest(p.rest, baseXp)
	local rankBefore = p.rank
	local ups = Progression.addXp(p, xp)
	local rankUps = {}
	for _, newRank in ups do
		local def = Ranks.get(newRank)
		local unlocks = {}
		for _, u in def.unlocks do
			table.insert(unlocks, Progression.describeUnlock(u))
		end
		table.insert(rankUps, { rank = newRank, name = def.name, unlocks = unlocks })
		services.TelemetryService:Progression(player, "Rank", newRank, def.name)
	end
	if #ups > 0 then
		grantRankRewards(p)
	end

	services.EconomyService:UpdateLeaderstats(player)
	services.DataService:Changed(player)
	return {
		xpGained = xp,
		restBonus = restBonus,
		rankBefore = rankBefore,
		rank = p.rank,
		rankName = Ranks.get(p.rank).name,
		xp = p.xp,
		xpToNext = Ranks.get(p.rank).xpToNext,
		rankUps = rankUps,
		mastery = {
			stars = rec.stars,
			tierName = if tier then tier.name else nil,
			nextTierName = if nextTier then nextTier.name else nil,
			nextAt = if nextTier then nextTier.stars else nil,
			tierUp = tierAfter > tierBefore,
			targetName = nil,
		},
		bestTime = rec.bestTime,
	}
end

--- Give XP from outside heists (contracts, Mystery Safe). Returns the new ranks reached.
function ProgressionService:AddXp(player: Player, amount: number): { number }
	local p = profileOf(player)
	if not p or amount <= 0 then
		return {}
	end
	local ups = Progression.addXp(p, amount)
	for _, newRank in ups do
		local def = Ranks.get(newRank)
		services.TelemetryService:Progression(player, "Rank", newRank, def.name)
		services.HeistService:Toast(player, "RANK UP! " .. def.name, Color3.fromRGB(255, 210, 60))
	end
	if #ups > 0 then
		grantRankRewards(p)
	end
	services.EconomyService:UpdateLeaderstats(player)
	services.DataService:Changed(player)
	return ups
end

--- Next Up lines about progression (rank, upgrades, mastery, rest) for the recap.
function ProgressionService:NextUpLines(player: Player, targetId: string): { string }
	local p = profileOf(player)
	if not p then
		return {}
	end
	local lines = {}
	local nextRank, unlocks = Progression.nextUnlock(p.rank)
	if nextRank then
		local need = 0
		for r = p.rank, nextRank - 1 do
			need += Ranks.get(r).xpToNext
		end
		need -= p.xp
		local words = {}
		for _, u in unlocks do
			table.insert(words, Progression.describeUnlock(u))
		end
		table.insert(lines, string.format("Rank %d in %d XP → %s", nextRank, need, table.concat(words, ", ")))
	end
	-- the cheapest upgrade you can't afford yet (or can!)
	local bestName, bestCost = nil, math.huge
	for _, u in Upgrades.List do
		local cost = Progression.upgradeCost(u.id, p.upgrades[u.id] or 0)
		if cost and p.rank >= u.unlockRank and cost < bestCost then
			bestName, bestCost = u.name .. " " .. ((p.upgrades[u.id] or 0) + 1), cost
		end
	end
	if bestName then
		if p.cash >= bestCost then
			table.insert(lines, string.format("You can afford %s — open the SHOP!", bestName))
		else
			table.insert(lines, string.format("%s: $%d more", bestName, bestCost - p.cash))
		end
	end
	local rec = p.mastery[targetId]
	local _, _, nextTier = Progression.masteryTier(if rec then rec.stars else 0)
	if nextTier then
		table.insert(
			lines,
			string.format("%s mastery: %d / %d stars", nextTier.name, if rec then rec.stars else 0, nextTier.stars)
		)
	end
	if p.rest.heistsLeft > 0 and p.rest.bonus > 0 then
		table.insert(
			lines,
			string.format(
				"Rested: +%d%% XP for %d more heist(s)",
				math.floor(p.rest.bonus * 100 + 0.5),
				p.rest.heistsLeft
			)
		)
	end
	return lines
end

-- ── shop ────────────────────────────────────────────────────────────────

local function firstPurchase(player: Player, _p: any)
	services.TelemetryService:Funnel(player, "FirstUpgrade") -- logged once per player, ever
end

function ProgressionService:BuyUpgrade(player: Player, id: string): (boolean, string)
	local p = profileOf(player)
	local def = Upgrades.ById[id]
	if not p or not def then
		return false, "Unknown upgrade"
	end
	if p.rank < def.unlockRank then
		return false, "Reach rank " .. def.unlockRank .. " first"
	end
	local level = p.upgrades[id] or 0
	local cost = Progression.upgradeCost(id, level)
	if not cost then
		return false, "Already maxed!"
	end
	if not services.EconomyService:SpendCash(player, cost, "Shop", "Upgrade_" .. id .. "_" .. (level + 1)) then
		return false, "Not enough cash"
	end
	p.upgrades[id] = level + 1
	firstPurchase(player, p)
	services.DataService:Changed(player)
	return true, string.format("%s %d bought!", def.name, level + 1)
end

function ProgressionService:BuyGadget(player: Player, id: string): (boolean, string)
	local p = profileOf(player)
	if not p then
		return false, "Not loaded"
	end
	local ok, why = Progression.canBuyGadget(id, p.rank, p.gadgets, p.cash)
	if not ok then
		return false, why
	end
	local def = Gadgets.ById[id]
	if def.price > 0 and not services.EconomyService:SpendCash(player, def.price, "Shop", "Gadget_" .. id) then
		return false, "Not enough cash"
	end
	p.gadgets[id] = true
	if #p.loadout < Progression.loadoutSlots(p.rank) then
		table.insert(p.loadout, id)
	end
	firstPurchase(player, p)
	services.DataService:Changed(player)
	return true, def.name .. " unlocked!"
end

function ProgressionService:SetLoadout(player: Player, list: any): boolean
	local p = profileOf(player)
	if not p then
		return false
	end
	p.loadout = Progression.cleanLoadout(list, p.gadgets, p.rank)
	services.DataService:Changed(player)
	return true
end

function ProgressionService:Init(s)
	services = s
end

function ProgressionService:Start()
	local function busyInHeist(player: Player): boolean
		local heist = services.HeistService:GetHeistOf(player)
		return heist ~= nil and not heist.ended
	end

	Net.on("RequestBuyUpgrade", { rate = { 6, 2 } }, function(player, id)
		if typeof(id) ~= "string" then
			return Net.reject(player, "RequestBuyUpgrade", "bad id")
		end
		local ok, msg = self:BuyUpgrade(player, id)
		services.HeistService:Toast(
			player,
			msg,
			if ok then Color3.fromRGB(120, 255, 140) else Color3.fromRGB(255, 160, 80)
		)
	end)
	Net.on("RequestBuyGadget", { rate = { 6, 2 } }, function(player, id)
		if typeof(id) ~= "string" then
			return Net.reject(player, "RequestBuyGadget", "bad id")
		end
		local ok, msg = self:BuyGadget(player, id)
		services.HeistService:Toast(
			player,
			msg,
			if ok then Color3.fromRGB(120, 255, 140) else Color3.fromRGB(255, 160, 80)
		)
	end)
	Net.on("RequestSetSpecialty", { rate = { 4, 1 } }, function(player, id)
		local p = profileOf(player)
		if typeof(id) ~= "string" or not p then
			return Net.reject(player, "RequestSetSpecialty", "bad id")
		end
		if busyInHeist(player) then
			return services.HeistService:Toast(player, "Change specialty between heists.")
		end
		if not Progression.canChooseSpecialty(p.rank, id) then
			return services.HeistService:Toast(player, "Specialties unlock at rank " .. Specialties.UnlockRank .. ".")
		end
		p.specialty = id
		services.DataService:Changed(player)
		services.HeistService:Toast(
			player,
			"You're now the crew's " .. Specialties.ById[id].name .. "!",
			Color3.fromRGB(120, 255, 140)
		)
	end)
	Net.on("RequestSetLoadout", { rate = { 6, 2 } }, function(player, list)
		if typeof(list) ~= "table" or #list > 8 then
			return Net.reject(player, "RequestSetLoadout", "bad list")
		end
		if busyInHeist(player) then
			return services.HeistService:Toast(player, "Change your loadout between heists.")
		end
		self:SetLoadout(player, list)
	end)
end

return ProgressionService
