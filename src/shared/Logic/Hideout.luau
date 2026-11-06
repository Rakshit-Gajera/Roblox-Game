--!strict
--[[
	Hideout — Trophy Hall income, room upgrades, Gadget Lab crafting (prompt §8).
	Pure: pass `now` (server os.time). Storage fills at the hall's hourly rate up to
	rate × StorageHours, then simply stops (earnings are never lost).
]]

local HideoutConfig = require(script.Parent.Parent.Config.Hideout)
local Loot = require(script.Parent.Parent.Config.Loot)

local Hideout = {}

export type Craft = { gadget: string, charges: number, endsAt: number }
export type State = {
	rooms: { [string]: number }, -- room id → level (1-based)
	storage: number,
	lastTick: number,
	crafts: { Craft },
}

function Hideout.new(now: number): State
	return { rooms = { TrophyHall = 1, GadgetLab = 1, CrewLounge = 1 }, storage = 0, lastTick = now, crafts = {} }
end

function Hideout.slots(h: State, room: string): number
	local def = (HideoutConfig.Rooms :: any)[room]
	local level = h.rooms[room] or 1
	return def.slots[math.clamp(level, 1, #def.slots)]
end

--- Cost to upgrade a room to the next level, or nil if maxed.
function Hideout.upgradeCost(h: State, room: string): number?
	local def = (HideoutConfig.Rooms :: any)[room]
	if not def then
		return nil
	end
	return def.costs[h.rooms[room] or 1]
end

export type Trophy = { id: string, name: string, rarity: string, rate: number }

--- Your best trophies, as many as the Trophy Hall can show (each copy counts separately).
function Hideout.displayed(h: State, trophies: { [string]: number }): { Trophy }
	local all = {}
	for id, count in trophies do
		local item = Loot.ById[id]
		local rate = item and HideoutConfig.TrophyRatePerHour[item.rarity]
		if item and rate then
			for _ = 1, count do
				table.insert(all, { id = id, name = item.name, rarity = item.rarity, rate = rate })
			end
		end
	end
	table.sort(all, function(a, b)
		return if a.rate == b.rate then a.id < b.id else a.rate > b.rate
	end)
	local out = {}
	for i = 1, math.min(#all, Hideout.slots(h, "TrophyHall")) do
		out[i] = all[i]
	end
	return out
end

function Hideout.ratePerHour(h: State, trophies: { [string]: number }): number
	local rate = 0
	for _, t in Hideout.displayed(h, trophies) do
		rate += t.rate
	end
	return rate
end

function Hideout.capacity(h: State, trophies: { [string]: number }): number
	return Hideout.ratePerHour(h, trophies) * HideoutConfig.StorageHours
end

--- Add earnings since the last tick. Call before anything that changes the rate.
function Hideout.tick(h: State, trophies: { [string]: number }, now: number)
	local dt = math.max(0, now - h.lastTick)
	local rate = Hideout.ratePerHour(h, trophies)
	h.storage = math.min(rate * HideoutConfig.StorageHours, h.storage + rate * dt / 3600)
	h.lastTick = now
end

--- Take the stored cash. Returns the whole-dollar amount collected.
function Hideout.collect(h: State, trophies: { [string]: number }, now: number): number
	Hideout.tick(h, trophies, now)
	local amount = math.floor(h.storage)
	h.storage -= amount
	return amount
end

--- Add a Rare+ item to the trophy collection (returns true if it counts as a trophy).
function Hideout.addTrophy(trophies: { [string]: number }, itemId: string): boolean
	local item = Loot.ById[itemId]
	if not item or not HideoutConfig.TrophyRatePerHour[item.rarity] then
		return false
	end
	trophies[itemId] = (trophies[itemId] or 0) + 1
	return true
end

-- ── Gadget Lab ──────────────────────────────────────────────────────────

function Hideout.startCraft(h: State, gadget: string, minutes: number, now: number): (boolean, string)
	local recipe = HideoutConfig.Craft[gadget]
	if not recipe then
		return false, "Can't craft that"
	end
	if #h.crafts >= Hideout.slots(h, "GadgetLab") then
		return false, "The Gadget Lab is busy"
	end
	table.insert(h.crafts, { gadget = gadget, charges = recipe.charges, endsAt = now + minutes * 60 })
	return true, "ok"
end

--- Finished crafts (removed from the lab). Add their charges to the player.
function Hideout.collectCrafts(h: State, now: number): { Craft }
	local done, still = {}, {}
	for _, c in h.crafts do
		if now >= c.endsAt then
			table.insert(done, c)
		else
			table.insert(still, c)
		end
	end
	h.crafts = still
	return done
end

return Hideout
