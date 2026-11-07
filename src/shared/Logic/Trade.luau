--!strict
--[[
	Trade — safe player-to-player trading of trophies and pets (in the same server). Pure.

	Anti-scam safeguards:
	  * both players see both offers live; ANY change un-readies both sides
	  * READY on both sides → a short countdown → both must CONFIRM the final offers
	  * a value warning when you'd give much more than you get
	  * limits: items per side, trades per day, a cooldown after each trade
	  * everything is re-checked against both saves at the moment it happens, then moved in one go
	    (both saves are loaded in this server, so the swap is all-or-nothing)
	  * only tradeable items: Rare+ trophies, and pets not marked untradeable
]]

local Loot = require(script.Parent.Parent.Config.Loot)
local PetsConfig = require(script.Parent.Parent.Config.Pets)
local Pets = require(script.Parent.Pets)

local Trade = {}

Trade.MaxItemsPerSide = 8
Trade.TradesPerDay = 30
Trade.CooldownSeconds = 20
Trade.CountdownSeconds = 4
Trade.UnlockRank = 5
Trade.LopsidedRatio = 3 -- warn if you give more than 3× what you get (plus a little slack)
Trade.LopsidedSlack = 500
Trade.LogSize = 10

export type Offer = { trophies: { [string]: number }, pets: { [string]: boolean } }
export type Session = {
	offers: { a: Offer, b: Offer },
	ready: { a: boolean, b: boolean },
	confirmed: { a: boolean, b: boolean },
	stage: string, -- "offer" | "countdown" | "confirm" | "done" | "cancelled"
	countdownEnds: number,
}
export type Daily = { day: number, count: number, lastAt: number, log: { any } }

function Trade.newDaily(): Daily
	return { day = -1, count = 0, lastAt = 0, log = {} }
end

function Trade.newSession(): Session
	return {
		offers = { a = { trophies = {}, pets = {} }, b = { trophies = {}, pets = {} } },
		ready = { a = false, b = false },
		confirmed = { a = false, b = false },
		stage = "offer",
		countdownEnds = 0,
	}
end

local function itemCount(o: Offer): number
	local n = 0
	for _, c in o.trophies do
		n += c
	end
	for _ in o.pets do
		n += 1
	end
	return n
end
Trade.itemCount = itemCount

--- Any change to an offer: both sides must look again.
function Trade.changed(s: Session)
	s.ready.a, s.ready.b = false, false
	s.confirmed.a, s.confirmed.b = false, false
	s.stage = "offer"
end

function Trade.tradeableTrophy(id: string): boolean
	local item = Loot.ById[id]
	return item ~= nil and item.rarity ~= "Common"
end

function Trade.tradeablePet(id: string): boolean
	local def = PetsConfig.ById[id]
	return def ~= nil and def.tradeable
end

--- Offer `count` of a trophy (0 removes it). `owned` = how many that player has.
function Trade.setTrophy(s: Session, side: string, id: string, count: number, owned: number): (boolean, string?)
	if s.stage ~= "offer" and s.stage ~= "countdown" then
		return false, "The trade is being confirmed."
	end
	if not Trade.tradeableTrophy(id) then
		return false, "That can't be traded."
	end
	if count ~= math.floor(count) or count < 0 or count > owned then
		return false, "You don't have that many."
	end
	local o: Offer = (s.offers :: any)[side]
	local before = o.trophies[id] or 0
	if itemCount(o) - before + count > Trade.MaxItemsPerSide then
		return false, "That's the most items per trade."
	end
	(o.trophies :: any)[id] = if count > 0 then count else nil
	Trade.changed(s)
	return true, nil
end

function Trade.setPet(s: Session, side: string, id: string, include: boolean, owns: boolean): (boolean, string?)
	if s.stage ~= "offer" and s.stage ~= "countdown" then
		return false, "The trade is being confirmed."
	end
	if not Trade.tradeablePet(id) then
		return false, "That pet can't be traded."
	end
	if include and not owns then
		return false, "You don't have that pet."
	end
	local o: Offer = (s.offers :: any)[side]
	if include and not o.pets[id] and itemCount(o) + 1 > Trade.MaxItemsPerSide then
		return false, "That's the most items per trade."
	end
	(o.pets :: any)[id] = if include then true else nil
	Trade.changed(s)
	return true, nil
end

--- Both ready → countdown; countdown over → confirm; both confirmed → "execute".
--- Returns what to do now: "wait" | "countdown" | "confirm" | "execute".
function Trade.advance(s: Session, now: number): string
	if s.stage == "offer" then
		if s.ready.a and s.ready.b then
			if itemCount(s.offers.a) + itemCount(s.offers.b) == 0 then
				Trade.changed(s)
				return "wait"
			end
			s.stage = "countdown"
			s.countdownEnds = now + Trade.CountdownSeconds
			return "countdown"
		end
	elseif s.stage == "countdown" then
		if now >= s.countdownEnds then
			s.stage = "confirm"
			return "confirm"
		end
	elseif s.stage == "confirm" then
		if s.confirmed.a and s.confirmed.b then
			return "execute"
		end
	end
	return "wait"
end

function Trade.value(o: Offer): number
	local v = 0
	for id, c in o.trophies do
		local item = Loot.ById[id]
		v += (if item then item.value else 0) * c
	end
	for id in o.pets do
		v += Pets.value(id)
	end
	return v
end

--- Would `side` give away much more than they get?
function Trade.lopsided(s: Session, side: string): boolean
	local give = Trade.value((s.offers :: any)[side])
	local get = Trade.value((s.offers :: any)[if side == "a" then "b" else "a"])
	return give > get * Trade.LopsidedRatio + Trade.LopsidedSlack
end

--- Daily limit and cooldown for one player.
function Trade.allowed(d: Daily, day: number, now: number): (boolean, string?)
	if d.day ~= day then
		d.day, d.count = day, 0
	end
	if d.count >= Trade.TradesPerDay then
		return false, "That's enough trading for today!"
	end
	if now - d.lastAt < Trade.CooldownSeconds then
		return false, "Wait a few seconds before the next trade."
	end
	return true, nil
end

local function stillOwns(p: any, o: Offer): boolean
	for id, c in o.trophies do
		if (p.trophies[id] or 0) < c or not Trade.tradeableTrophy(id) then
			return false
		end
	end
	for id in o.pets do
		if not p.pets.owned[id] or not Trade.tradeablePet(id) then
			return false
		end
	end
	return true
end

local function petCount(o: Offer): number
	local n = 0
	for _ in o.pets do
		n += 1
	end
	return n
end

--- Move everything between the two saves. `pa`/`pb` are the profiles of sides a/b.
--- All-or-nothing: if anything doesn't check out, nothing moves.
function Trade.execute(s: Session, pa: any, pb: any): (boolean, string?)
	if not stillOwns(pa, s.offers.a) or not stillOwns(pb, s.offers.b) then
		return false, "Something in the trade changed."
	end
	for id in s.offers.b.pets do
		if pa.pets.owned[id] then
			return false, "They already have one of those pets."
		end
	end
	for id in s.offers.a.pets do
		if pb.pets.owned[id] then
			return false, "They already have one of those pets."
		end
	end
	if
		Pets.count(pa.pets) - petCount(s.offers.a) + petCount(s.offers.b) > PetsConfig.MaxOwned
		or Pets.count(pb.pets) - petCount(s.offers.b) + petCount(s.offers.a) > PetsConfig.MaxOwned
	then
		return false, "Someone has too many pets."
	end
	local function move(from: any, to: any, o: Offer)
		for id, c in o.trophies do
			from.trophies[id] -= c
			if from.trophies[id] <= 0 then
				from.trophies[id] = nil
			end
			to.trophies[id] = (to.trophies[id] or 0) + c
		end
		for id in o.pets do
			local rec = Pets.take(from.pets, id)
			if rec then
				to.pets.owned[id] = { xp = rec.xp }
			end
		end
	end
	move(pa, pb, s.offers.a)
	move(pb, pa, s.offers.b)
	s.stage = "done"
	return true, nil
end

return Trade
