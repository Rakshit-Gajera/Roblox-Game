--!strict
--[[
	SeasonService — Season 1: The Golden Vault (Config/Season, Logic/SeasonPass), M10.

	  * Heist Pass: pass XP from contracts, weekly challenges, story contracts and escapes.
	    Free rewards pay automatically when you reach a tier. Premium rewards (cosmetic-only)
	    pay if you own the game pass `premiumGamePassId` — also for tiers reached before buying.
	  * Story chapters: one more opens each week. The intro scene plays the first time you see
	    a chapter; finishing all its contracts plays the outro and pays the chapter reward.
	    While a "Copycats" contract is open, The Copycats show up at that target.
	  * Season board: loot secured this season, OrderedDataStore "SeasonLoot_<id>".
	Client: "RequestSeason"(action, ...) → "SeasonState"; scenes arrive as "StoryScene".
]]

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)
local TimeKeys = require(Shared.Util.TimeKeys)
local SeasonPass = require(Shared.Logic.SeasonPass)
local Season = require(Shared.Config.Season)
local Cosmetics = require(Shared.Config.Cosmetics)
local Net = require(script.Parent.Parent.Net)

local SeasonService = {} :: any
local services: any

local GOLD = Color3.fromRGB(255, 205, 60)
local owns: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}
local board: { { name: string, score: number } } = {}

local function def(): any
	return Season.Seasons[Season.Current]
end

local function preview(): boolean
	return RunService:IsStudio() and Season.StudioPreview == true
end

local function profileOf(player: Player): any?
	return services.DataService:Get(player)
end

function SeasonService:IsActive(seasonId: string?): boolean
	local d = def()
	if seasonId and seasonId ~= d.id then
		return false
	end
	return SeasonPass.isActive(d, os.time(), preview())
end

local function unlocked(): number
	return SeasonPass.unlockedChapters(def(), os.time(), preview())
end

-- the player's season state, reset if a new season started
local function stateOf(player: Player): any?
	local p = profileOf(player)
	if not p or not SeasonService:IsActive() then
		return nil
	end
	if SeasonPass.ensure(p.season, def().id) then
		services.DataService:Changed(player)
	end
	return p.season
end

local function describe(r: any): string
	local parts = {}
	if r.cash then
		table.insert(parts, Format.cash(r.cash))
	end
	if r.safeKeys then
		table.insert(parts, r.safeKeys .. " safe key")
	end
	if r.title then
		table.insert(parts, 'title "' .. r.title .. '"')
	end
	if r.cosmetic and Cosmetics.ById[r.cosmetic] then
		table.insert(parts, Cosmetics.ById[r.cosmetic].name)
	end
	if r.pet then
		table.insert(parts, "pet: " .. (string.gsub(r.pet, "(%l)(%u)", "%1 %2")))
	end
	return table.concat(parts, " + ")
end

local function grant(player: Player, r: any, source: string)
	local p = profileOf(player)
	if not p then
		return
	end
	services.DailyService:Grant(
		player,
		{ cash = r.cash, xp = r.xp, safeKeys = r.safeKeys, charges = r.charges },
		source
	)
	if r.title then
		p.titles[r.title] = true
	end
	if r.cosmetic then
		p.cosmetics[r.cosmetic] = true
	end
	if r.pet then
		services.PetService:Give(player, r.pet)
	end
	services.DataService:Changed(player)
end

local function payPremium(player: Player)
	local s = stateOf(player)
	if not s or not owns[player] then
		return
	end
	for _, tier in SeasonPass.takePremium(s, def(), Season.Premium) do
		local r = Season.Premium[tier]
		grant(player, r, "HeistPassPremium")
		services.HeistService:Toast(player, string.format("⭐ PREMIUM tier %d: %s", tier, describe(r)), GOLD)
	end
end

local function payFree(player: Player)
	local s = stateOf(player)
	if not s then
		return
	end
	for _, tier in SeasonPass.takeFree(s, def()) do
		local r = Season.FreeReward(tier)
		grant(player, r, "HeistPass")
		services.HeistService:Toast(player, string.format("HEIST PASS tier %d! %s", tier, describe(r)), GOLD)
		if tier == def().passTiers then
			services.AnnouncementService:Server(player.DisplayName .. " finished the Season 1 Heist Pass!")
		end
	end
	payPremium(player)
end

--- Pass XP from anywhere (contracts, challenges, story, escapes).
function SeasonService:AddPassXp(player: Player, amount: number, _source: string)
	local s = stateOf(player)
	if not s or amount <= 0 then
		return
	end
	SeasonPass.addXp(s, amount, def())
	payFree(player)
	services.DataService:Changed(player)
end

local function sendScene(player: Player, chapter: any, which: string)
	Net.fire(player, "StoryScene", {
		chapterId = chapter.id,
		title = chapter.title,
		lines = if which == "outro" then chapter.outro else chapter.intro,
		which = which,
	})
end

--- Show the newest chapter intro the player hasn't seen yet.
function SeasonService:ShowNewChapter(player: Player)
	local s = stateOf(player)
	if not s then
		return
	end
	local chapters = def().chapters
	for i = unlocked(), 1, -1 do
		local ch = chapters[i]
		if not s.seen[ch.id] and not s.chapters[ch.id] then
			s.seen[ch.id] = true
			services.DataService:Changed(player)
			sendScene(player, ch, "intro")
			return
		end
	end
end

--- A heist ended: story progress (+ its pass XP), the season board, and the escape's pass XP.
function SeasonService:ApplyHeist(player: Player, stats: { [string]: number }, targetId: string, loot: number)
	local s = stateOf(player)
	if not s then
		return
	end
	s.loot += math.max(0, math.floor(loot))
	dirty[player] = true
	local contracts, chapters = SeasonPass.applyStory(s, def().chapters, unlocked(), stats, targetId)
	for _, c in contracts do
		grant(player, { cash = c.cash }, "Story")
		services.HeistService:Toast(player, "🦊 STORY: " .. c.text .. " — done!", Color3.fromRGB(255, 150, 60))
		SeasonPass.addXp(s, c.passXp, def())
	end
	if (stats.escapes or 0) > 0 then
		SeasonPass.addXp(s, Season.PassXp.Escape, def())
	end
	for _, ch in chapters do
		grant(player, ch.reward, "StoryChapter")
		services.HeistService:Toast(player, "CHAPTER COMPLETE: " .. ch.title .. "! " .. describe(ch.reward), GOLD)
		services.HubLifeService:News(player.DisplayName .. ' finished the story chapter "' .. ch.title .. '"!')
		task.delay(3, function()
			if player.Parent then
				sendScene(player, ch, "outro")
			end
		end)
	end
	payFree(player)
	services.DataService:Changed(player)
	if #chapters > 0 then
		task.delay(10, function()
			if player.Parent then
				SeasonService:ShowNewChapter(player)
			end
		end)
	end
end

--- Do The Copycats join this heist? (someone in the crew has an open Copycats story contract)
function SeasonService:CopycatsFor(players: { Player }, targetId: string): boolean
	for _, player in players do
		local s = stateOf(player)
		if s and SeasonPass.copycatsAt(s, def().chapters, unlocked(), targetId) then
			return true
		end
	end
	return false
end

-- ── season board ────────────────────────────────────────────────────────

local function store(): OrderedDataStore?
	local ok, s = pcall(function()
		return DataStoreService:GetOrderedDataStore("SeasonLoot_" .. def().id)
	end)
	return if ok then s else nil
end

local function flush()
	local s = store()
	for player in dirty do
		dirty[player] = nil
		local p = profileOf(player)
		if s and p and p.season.id == def().id then
			pcall(function()
				(s :: OrderedDataStore):SetAsync(tostring(player.UserId), p.season.loot)
			end)
		end
	end
end

local function refreshBoard()
	local rows = {}
	local s = store()
	local ok, page = false, nil
	if s then
		ok, page = pcall(function()
			return (s :: OrderedDataStore):GetSortedAsync(false, 10):GetCurrentPage()
		end)
	end
	if ok and page then
		for _, e in page do
			local id = tonumber(e.key) or 0
			local here = Players:GetPlayerByUserId(id)
			local name = if here then here.DisplayName else nil
			if not name then
				local okName, n = pcall(function()
					return Players:GetNameFromUserIdAsync(id)
				end)
				name = if okName then n else "Player " .. id
			end
			table.insert(rows, { name = name, score = e.value })
		end
	else
		for _, player in Players:GetPlayers() do
			local p = profileOf(player)
			if p and p.season.id == def().id and p.season.loot > 0 then
				table.insert(rows, { name = player.DisplayName, score = p.season.loot })
			end
		end
		table.sort(rows, function(a, b)
			return a.score > b.score
		end)
	end
	board = rows
end

-- ── client view ─────────────────────────────────────────────────────────

function SeasonService:State(player: Player): any
	local d = def()
	local now = os.time()
	local starts, ends = TimeKeys.parseUtc(d.starts) or 0, TimeKeys.parseUtc(d.ends) or 0
	local active = self:IsActive()
	local out: { [string]: any } = {
		id = d.id,
		name = d.name,
		active = active,
		startsIn = math.max(0, starts - now),
		endsIn = if preview() then 0 else math.max(0, ends - now),
		preview = preview(),
		passTiers = d.passTiers,
		perTier = d.passXpPerTier,
		premiumId = d.premiumGamePassId,
		ownsPremium = owns[player] == true,
		board = board,
	}
	local s = stateOf(player)
	if not s then
		return out
	end
	out.xp = s.xp
	out.tier = SeasonPass.tier(s.xp, d)
	out.loot = s.loot
	local tiers = {}
	for t = 1, d.passTiers do
		local free = Season.FreeReward(t)
		local prem = Season.Premium[t]
		tiers[t] = { free = describe(free), premium = if prem then describe(prem) else nil }
	end
	out.tiers = tiers
	local chapters = {}
	local open = unlocked()
	for i, ch in d.chapters do
		local contracts = {}
		for _, c in ch.contracts do
			table.insert(contracts, {
				text = c.text,
				progress = s.progress[c.id] or 0,
				target = c.target,
				done = s.done[c.id] == true,
				passXp = c.passXp,
			})
		end
		chapters[i] = {
			id = ch.id,
			title = ch.title,
			open = i <= open,
			done = s.chapters[ch.id] == true,
			contracts = contracts,
			reward = describe(ch.reward),
			opensIn = if i <= open then 0 else math.max(0, starts + (i - 1) * TimeKeys.WEEK - now),
		}
	end
	out.chapters = chapters
	return out
end

local function checkOwnership(player: Player)
	local id = def().premiumGamePassId
	if id == 0 then
		return
	end
	local ok, has = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	if ok and has then
		owns[player] = true
		payPremium(player)
	end
end

function SeasonService:Init(s)
	services = s
end

function SeasonService:Start()
	services.DataService:OnLoaded(function(player)
		task.spawn(checkOwnership, player)
		task.delay(7, function()
			if player.Parent and not services.HeistService:GetHeistOf(player) then
				payFree(player)
				SeasonService:ShowNewChapter(player)
			end
		end)
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == def().premiumGamePassId and passId ~= 0 then
			owns[player] = true
			services.HeistService:Toast(player, "⭐ Premium Heist Pass unlocked! Thank you!", GOLD)
			payPremium(player)
			Net.fire(player, "SeasonState", SeasonService:State(player))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		owns[player] = nil
		if dirty[player] then
			task.spawn(flush)
		end
	end)
	Net.on("RequestSeason", { rate = { 4, 0.5 } }, function(player, action, arg)
		if action == "scene" and typeof(arg) == "string" then
			for _, ch in def().chapters do
				local s = stateOf(player)
				if ch.id == arg and s then
					sendScene(player, ch, if s.chapters[ch.id] then "outro" else "intro")
				end
			end
			return
		end
		Net.fire(player, "SeasonState", SeasonService:State(player))
	end)
	task.spawn(function()
		task.wait(6)
		while true do
			pcall(flush)
			pcall(refreshBoard)
			task.wait(60)
		end
	end)
end

return SeasonService
