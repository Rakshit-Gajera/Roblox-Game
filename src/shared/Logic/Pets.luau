--!strict
--[[
	Pets — owning, buying, levelling and the bonus (Config/Pets). Pure, so it can be tested.
]]

local PetsConfig = require(script.Parent.Parent.Config.Pets)

local Pets = {}

export type Owned = { xp: number }
export type State = { owned: { [string]: Owned }, equipped: string }

function Pets.new(): State
	return { owned = {}, equipped = "" }
end

function Pets.level(xp: number): number
	return math.clamp(1 + math.floor(xp / PetsConfig.XpPerLevel), 1, PetsConfig.MaxLevel)
end

--- The pet's bonus at its level: { cash, xp } as fractions (0.05 = +5%).
function Pets.bonus(id: string, xp: number): { cash: number, xp: number }
	local def = PetsConfig.ById[id]
	if not def then
		return { cash = 0, xp = 0 }
	end
	local mult = 1 + PetsConfig.BonusPerLevel * (Pets.level(xp) - 1)
	return { cash = (def.bonus.cash or 0) * mult, xp = (def.bonus.xp or 0) * mult }
end

--- The equipped pet's bonus (none equipped = zero).
function Pets.equippedBonus(s: State): { cash: number, xp: number }
	local owned = s.owned[s.equipped]
	if not owned then
		return { cash = 0, xp = 0 }
	end
	return Pets.bonus(s.equipped, owned.xp)
end

function Pets.count(s: State): number
	local n = 0
	for _ in s.owned do
		n += 1
	end
	return n
end

--- Give a pet (earned or bought). False if you already have it or have too many.
function Pets.give(s: State, id: string, xp: number?): boolean
	if not PetsConfig.ById[id] or s.owned[id] or Pets.count(s) >= PetsConfig.MaxOwned then
		return false
	end
	s.owned[id] = { xp = xp or 0 }
	if s.equipped == "" then
		s.equipped = id
	end
	return true
end

function Pets.canBuy(s: State, id: string, rank: number, cash: number): (boolean, string?)
	local def = PetsConfig.ById[id]
	if not def or not def.price then
		return false, "That pet can't be bought — it's earned."
	end
	if s.owned[id] then
		return false, "You already have " .. def.name .. "."
	end
	if rank < (def.rank or 1) then
		return false, string.format("%s needs rank %d.", def.name, def.rank or 1)
	end
	if cash < def.price then
		return false, "Not enough cash."
	end
	return true, nil
end

function Pets.equip(s: State, id: string): boolean
	if id == "" or s.owned[id] then
		s.equipped = id
		return true
	end
	return false
end

--- An escape with your pet: it gains XP. Returns the new level if it levelled up.
function Pets.addXp(s: State, amount: number): number?
	local owned = s.owned[s.equipped]
	if not owned then
		return nil
	end
	local before = Pets.level(owned.xp)
	owned.xp += amount
	local after = Pets.level(owned.xp)
	return if after > before then after else nil
end

--- Remove a pet (traded away). Returns its record, or nil.
function Pets.take(s: State, id: string): Owned?
	local owned = s.owned[id]
	if not owned then
		return nil
	end
	s.owned[id] = nil
	if s.equipped == id then
		s.equipped = next(s.owned) or ""
	end
	return owned
end

function Pets.value(id: string): number
	local def = PetsConfig.ById[id]
	if not def then
		return 0
	end
	return def.price or PetsConfig.RarityValue[def.rarity] or 0
end

return Pets
