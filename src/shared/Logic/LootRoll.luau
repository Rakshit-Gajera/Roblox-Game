--!strict
--[[
	LootRoll — decides which item spawns on a loot spot.
	1. Roll a rarity: each rarity's weight × rarityBoost^(order − 1). Spots like safes use a boost > 1.
	   Only rarities that actually have an item for this spot's tag are considered.
	2. Pick an item of that rarity with the tag.
	`minRarity` supports the pity system (M7): a guaranteed rare-or-better roll.
]]

local Loot = require(script.Parent.Parent.Config.Loot)
local Rarity = require(script.Parent.Parent.Config.Rarity)
local SeededRandomModule = require(script.Parent.Parent.Util.SeededRandom)
type SeededRandom = SeededRandomModule.SeededRandom

local LootRoll = {}

local ORDERED = {}
for _, r in Rarity do
	table.insert(ORDERED, r)
end
table.sort(ORDERED, function(a, b)
	return a.order < b.order
end)

function LootRoll.rollSpot(rng: SeededRandom, tag: string, rarityBoost: number?, minRarity: number?): Loot.LootItemDef?
	local boost = rarityBoost or 1
	local options = {}
	for _, r in ORDERED do
		if r.order >= (minRarity or 1) then
			local items = Loot.candidates(tag, r.id)
			if #items > 0 then
				table.insert(options, { rarity = r, items = items, weight = r.weight * boost ^ (r.order - 1) })
			end
		end
	end
	local chosen = rng:PickWeighted(options, function(o)
		return o.weight
	end)
	if not chosen then
		return nil
	end
	return rng:Pick(chosen.items)
end

return LootRoll
