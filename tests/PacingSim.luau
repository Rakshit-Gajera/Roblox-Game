--[[
	PacingSim — a small simulation of a new player's progression (prompt §12).
	Used by tests/pacing.spec.luau (asserts the pacing goal) and scripts/sim_progression
	(prints the timeline for BALANCE.md).

	Assumptions (tweak here, then re-run):
	  * a heist takes MINUTES_PER_HEIST including the recap and walking back
	  * the player escapes SUCCESS_RATE of the time with ~1.6 stars on average
	  * secured loot ≈ a share of what a target usually spawns (see BALANCE.md)
	  * after each heist the player buys the cheapest thing they can afford
	  * one session, no rest bonus, playing solo, average daily modifier (×1.1)
]]

local Template = requireShared(Shared.Data.Template)
local Progression = requireShared(Shared.Logic.Progression)
local Payout = requireShared(Shared.Logic.Payout)
local SeededRandom = requireShared(Shared.Util.SeededRandom)
local Targets = requireShared(Shared.Config.Targets)
local Upgrades = requireShared(Shared.Config.Upgrades)
local Gadgets = requireShared(Shared.Config.Gadgets)

local MINUTES_PER_HEIST = 3.5
local SUCCESS_RATE = 0.85
local SECURED = { CornerShop = { 380, 620 }, JewelryStore = { 900, 1500 } }

local function bestTarget(rank: number)
	local best = Targets.ById.CornerShop
	for _, t in Targets.List do
		if t.enabled and rank >= t.requiredRank and SECURED[t.id] and t.tier > best.tier then
			best = t
		end
	end
	return best
end

local function simulate(totalMinutes: number, seed: number?)
	local rng = SeededRandom.new(seed or 1)
	local p = Template.new(0)
	local events = {}
	local function event(minute, text)
		table.insert(events, { minute = minute, text = text })
	end
	local minute = 0
	while minute < totalMinutes do
		minute += MINUTES_PER_HEIST
		local target = bestTarget(p.rank)
		local range = SECURED[target.id]
		-- the first heist is tuned to be a guaranteed, generous win (FTUE, prompt §11)
		local first = minute <= MINUTES_PER_HEIST
		local escaped = first or rng:Chance(SUCCESS_RATE)
		local secured = rng:NextRange(range[1], range[2]) * (if escaped then 1 else 0.4)
		local stars = if escaped
			then rng:PickWeighted({ { n = 1, w = 3 }, { n = 2, w = 4 }, { n = 3, w = 2 } }, function(e)
				return e.w
			end).n
			else 0
		local cash = Payout.compute({
			baseLoot = secured,
			targetMultiplier = target.cashMultiplier,
			modifierMultiplier = 1.1,
			stars = stars,
		}).total
		p.cash += cash
		local ups = Progression.addXp(p, Progression.heistXp({ escaped = escaped, stars = stars, cashEarned = cash }))
		for _, r in ups do
			local unlocks = Progression.unlocksBetween(r - 1, r)
			event(minute, "Rank " .. r .. (if #unlocks > 0 then " → " .. table.concat(unlocks, ", ") else ""))
			for _, u in unlocks do
				if u == "Gadget:Donut" then
					p.gadgets.Donut = true
				end
			end
		end
		-- shopping: cheapest affordable gadget or upgrade, repeat while possible
		while true do
			local bestId, bestKind, bestCost = nil, nil, math.huge
			for _, g in Gadgets.List do
				local ok = Progression.canBuyGadget(g.id, p.rank, p.gadgets, p.cash)
				if ok and g.price < bestCost then
					bestId, bestKind, bestCost = g.id, "gadget", g.price
				end
			end
			for _, u in Upgrades.List do
				local cost = Progression.upgradeCost(u.id, p.upgrades[u.id])
				if cost and p.rank >= u.unlockRank and cost <= p.cash and cost < bestCost then
					bestId, bestKind, bestCost = u.id, "upgrade", cost
				end
			end
			if not bestId then
				break
			end
			p.cash -= bestCost
			if bestKind == "gadget" then
				p.gadgets[bestId] = true
				event(minute, "Bought gadget " .. bestId .. " ($" .. bestCost .. ")")
			else
				p.upgrades[bestId] += 1
				event(minute, "Bought " .. bestId .. " " .. p.upgrades[bestId] .. " ($" .. bestCost .. ")")
			end
		end
	end
	return { events = events, profile = p }
end

--- Largest gap (minutes) between two unlock/purchase moments in the first `window` minutes.
local function maxGap(events, window: number): number
	local last, gap = 0, 0
	for _, e in events do
		if e.minute > window then
			break
		end
		gap = math.max(gap, e.minute - last)
		last = e.minute
	end
	return math.max(gap, window - last)
end

return { simulate = simulate, maxGap = maxGap, MINUTES_PER_HEIST = MINUTES_PER_HEIST }
