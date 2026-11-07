--!strict
--[[
	TradeService — trading trophies and pets between two players in the same server
	(rules and safeguards: Logic/Trade).

	  1. "ask" someone (rank 5+, both in the Hub). They get a popup: accept or decline.
	  2. The trade window opens for both. Add or remove items; both see both sides live.
	     Any change un-readies both.
	  3. Both press READY → a 4-second countdown → both press CONFIRM on the final offers.
	     If you'd give far more than you get, you see a big warning first.
	  4. The server re-checks both saves and swaps everything at once (both saves are loaded in
	     this server, so it's all-or-nothing). Both trade logs record it.
	Leaving, starting a heist, or either side cancelling closes the trade. No chat in trades.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TimeKeys = require(Shared.Util.TimeKeys)
local Trade = require(Shared.Logic.Trade)
local Pets = require(Shared.Logic.Pets)
local Hideout = require(Shared.Logic.Hideout)
local Loot = require(Shared.Config.Loot)
local PetsConfig = require(Shared.Config.Pets)
local Net = require(script.Parent.Parent.Net)

local TradeService = {} :: any
local services: any

type Open = { a: Player, b: Player, s: Trade.Session }

local open: { [Player]: Open } = {}
local asks: { [Player]: { from: Player, expires: number } } = {}

local function profileOf(player: Player): any?
	return services.DataService:Get(player)
end

local function sideOf(t: Open, player: Player): string
	return if t.a == player then "a" else "b"
end

local function otherOf(t: Open, player: Player): Player
	return if t.a == player then t.b else t.a
end

local function canTrade(player: Player): (boolean, string?)
	local p = profileOf(player)
	if not p then
		return false, "Still loading..."
	end
	if services.ProgressionService:GetRank(player) < Trade.UnlockRank then
		return false, string.format("Trading unlocks at rank %d.", Trade.UnlockRank)
	end
	if services.HeistService:GetHeistOf(player) then
		return false, "Trading only works in the Hub."
	end
	if open[player] then
		return false, "Already trading."
	end
	return Trade.allowed(p.trade, TimeKeys.dayNumber(os.time()), os.time())
end

local function describeOffer(o: Trade.Offer): { any }
	local list = {}
	for id, c in o.trophies do
		local item = Loot.ById[id]
		table.insert(list, {
			kind = "trophy",
			id = id,
			name = if item then item.name else id,
			count = c,
			rarity = item and item.rarity,
		})
	end
	for id in o.pets do
		local def = PetsConfig.ById[id]
		table.insert(list, {
			kind = "pet",
			id = id,
			name = if def then def.icon .. " " .. def.name else id,
			count = 1,
			rarity = def and def.rarity,
		})
	end
	table.sort(list, function(x, y)
		return x.name < y.name
	end)
	return list
end

local function stateFor(t: Open, player: Player): any
	local me, them = sideOf(t, player), if sideOf(t, player) == "a" then "b" else "a"
	local p = profileOf(player)
	local offers = t.s.offers :: any
	-- what you could add: Rare+ trophies and tradeable pets
	local mine = {}
	if p then
		for id, count in p.trophies do
			if Trade.tradeableTrophy(id) and count > 0 then
				local item = Loot.ById[id]
				table.insert(mine, {
					kind = "trophy",
					id = id,
					name = item.name,
					have = count,
					offered = offers[me].trophies[id] or 0,
					rarity = item.rarity,
				})
			end
		end
		for id, rec in p.pets.owned do
			if Trade.tradeablePet(id) then
				local def = PetsConfig.ById[id]
				table.insert(mine, {
					kind = "pet",
					id = id,
					name = string.format("%s %s (Lv %d)", def.icon, def.name, Pets.level(rec.xp)),
					have = 1,
					offered = if offers[me].pets[id] then 1 else 0,
					rarity = def.rarity,
				})
			end
		end
		table.sort(mine, function(x, y)
			return x.name < y.name
		end)
	end
	return {
		other = otherOf(t, player).DisplayName,
		stage = t.s.stage,
		countdown = math.max(0, math.ceil(t.s.countdownEnds - os.clock())),
		you = describeOffer(offers[me]),
		them = describeOffer(offers[them]),
		youValue = Trade.value(offers[me]),
		themValue = Trade.value(offers[them]),
		youReady = (t.s.ready :: any)[me],
		themReady = (t.s.ready :: any)[them],
		youConfirmed = (t.s.confirmed :: any)[me],
		themConfirmed = (t.s.confirmed :: any)[them],
		warning = Trade.lopsided(t.s, me),
		mine = mine,
		maxItems = Trade.MaxItemsPerSide,
	}
end

local function push(t: Open)
	Net.fire(t.a, "TradeState", stateFor(t, t.a))
	Net.fire(t.b, "TradeState", stateFor(t, t.b))
end

local function close(t: Open, why: string?)
	t.s.stage = "cancelled"
	for _, player in { t.a, t.b } do
		open[player] = nil
		if player.Parent then
			Net.fire(player, "TradeState", nil)
			if why then
				services.HeistService:Toast(player, why, Color3.fromRGB(255, 170, 90))
			end
		end
	end
end

local function logTrade(player: Player, other: Player, gave: { any }, got: { any })
	local p = profileOf(player)
	if not p then
		return
	end
	local function names(list: { any }): string
		local out = {}
		for _, it in list do
			table.insert(out, (if it.count > 1 then it.count .. "× " else "") .. it.name)
		end
		return if #out > 0 then table.concat(out, ", ") else "nothing"
	end
	p.trade.count += 1
	p.trade.lastAt = os.time()
	table.insert(p.trade.log, 1, { at = os.time(), with = other.DisplayName, gave = names(gave), got = names(got) })
	while #p.trade.log > Trade.LogSize do
		table.remove(p.trade.log)
	end
end

local function execute(t: Open)
	local pa, pb = profileOf(t.a), profileOf(t.b)
	if not pa or not pb or not t.a.Parent or not t.b.Parent then
		return close(t, "The trade was cancelled.")
	end
	if services.HeistService:GetHeistOf(t.a) or services.HeistService:GetHeistOf(t.b) then
		return close(t, "The trade was cancelled.")
	end
	local now = os.time()
	-- trophies change Trophy Hall income: bank earnings at the old rate first
	Hideout.tick(pa.hideout, pa.trophies, now)
	Hideout.tick(pb.hideout, pb.trophies, now)
	local gaveA, gaveB = describeOffer(t.s.offers.a), describeOffer(t.s.offers.b)
	local ok, why = Trade.execute(t.s, pa, pb)
	if not ok then
		return close(t, why or "The trade couldn't happen.")
	end
	logTrade(t.a, t.b, gaveA, gaveB)
	logTrade(t.b, t.a, gaveB, gaveA)
	for _, player in { t.a, t.b } do
		services.DataService:Changed(player)
		services.PetService:Refresh(player)
		services.TelemetryService:Custom(player, "TradeDone", 1)
	end
	print(string.format("[Trade] %s ↔ %s: %d ↔ %d items", t.a.Name, t.b.Name, #gaveA, #gaveB))
	for _, player in { t.a, t.b } do
		open[player] = nil
		Net.fire(player, "TradeState", nil)
		services.HeistService:Toast(
			player,
			"🤝 Trade complete with " .. otherOf(t, player).DisplayName .. "!",
			Color3.fromRGB(120, 255, 140)
		)
	end
end

-- ── actions ─────────────────────────────────────────────────────────────

local function ask(player: Player, userId: any)
	local target = if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	if not target or target == player then
		return services.HeistService:Toast(player, "They're not in this server.")
	end
	local ok, why = canTrade(player)
	if not ok then
		return services.HeistService:Toast(player, why or "Can't trade right now.")
	end
	local okT, whyT = canTrade(target)
	if not okT then
		return services.HeistService:Toast(player, target.DisplayName .. ": " .. (whyT or "can't trade right now."))
	end
	asks[target] = { from = player, expires = os.clock() + 30 }
	Net.fire(target, "TradeAsk", { fromUserId = player.UserId, fromName = player.DisplayName })
	services.HeistService:Toast(player, "Trade request sent to " .. target.DisplayName .. ".")
end

local function answer(player: Player, fromUserId: any, accept: any)
	local a = asks[player]
	asks[player] = nil
	if not a or a.from.UserId ~= fromUserId or os.clock() > a.expires or not a.from.Parent then
		return
	end
	if accept ~= true then
		return services.HeistService:Toast(a.from, player.DisplayName .. " said no thanks.")
	end
	local ok1, why1 = canTrade(a.from)
	local ok2, why2 = canTrade(player)
	if not ok1 or not ok2 then
		return services.HeistService:Toast(player, why1 or why2 or "Can't trade right now.")
	end
	local t: Open = { a = a.from, b = player, s = Trade.newSession() }
	open[a.from] = t
	open[player] = t
	push(t)
end

function TradeService:Init(s)
	services = s
end

function TradeService:Start()
	Players.PlayerRemoving:Connect(function(player)
		asks[player] = nil
		local t = open[player]
		if t then
			close(t, "The other player left. Nothing was traded.")
		end
	end)
	Net.on("RequestTrade", { rate = { 10, 4 } }, function(player, action, a, b)
		if action == "ask" then
			return ask(player, a)
		elseif action == "answer" then
			return answer(player, a, b)
		end
		local t = open[player]
		if not t then
			return
		end
		local side = sideOf(t, player)
		local p = profileOf(player)
		if not p then
			return
		end
		local ok, why = true, nil
		if action == "trophy" and typeof(a) == "string" and typeof(b) == "number" then
			ok, why = Trade.setTrophy(t.s, side, a, b, p.trophies[a] or 0)
		elseif action == "pet" and typeof(a) == "string" then
			ok, why = Trade.setPet(t.s, side, a, b == true, p.pets.owned[a] ~= nil)
		elseif action == "ready" then
			if t.s.stage == "offer" then
				(t.s.ready :: any)[side] = b == true
			elseif t.s.stage == "countdown" and b ~= true then
				Trade.changed(t.s) -- un-ready during the countdown stops it
			end
		elseif action == "confirm" then
			if t.s.stage == "confirm" then
				(t.s.confirmed :: any)[side] = true
			end
		elseif action == "cancel" then
			return close(t, player.DisplayName .. " cancelled the trade.")
		else
			return Net.reject(player, "RequestTrade", "bad action")
		end
		if not ok then
			services.HeistService:Toast(player, why or "Can't do that.")
		end
		push(t)
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local seen: { [Open]: boolean } = {}
			for _, t in open do
				if not seen[t] then
					seen[t] = true
					if services.HeistService:GetHeistOf(t.a) or services.HeistService:GetHeistOf(t.b) then
						close(t, "Trade cancelled — someone started a heist.")
					else
						local before = t.s.stage
						local step = Trade.advance(t.s, os.clock())
						if step == "execute" then
							execute(t)
						elseif step ~= "wait" or t.s.stage == "countdown" or before ~= t.s.stage then
							push(t)
						end
					end
				end
			end
		end
	end)
end

return TradeService
