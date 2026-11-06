--!strict
--[[
	Bag — pure loot-bag bookkeeping. The server owns the real bags; this module is the math.
	Heavier bags slow you down (prompt §4.7). One bag per player; picking up another merges it.
]]

export type BagItem = {
	id: string,
	name: string,
	rarity: string,
	value: number,
	weight: number,
}

export type Bag = {
	items: { BagItem },
	weight: number,
	value: number,
	capacity: number,
}

local Bag = {}

function Bag.new(capacity: number): Bag
	return { items = {}, weight = 0, value = 0, capacity = capacity }
end

function Bag.isEmpty(bag: Bag): boolean
	return #bag.items == 0
end

function Bag.canFit(bag: Bag, weight: number): boolean
	return bag.weight + weight <= bag.capacity + 1e-9
end

function Bag.add(bag: Bag, item: BagItem): boolean
	if not Bag.canFit(bag, item.weight) then
		return false
	end
	table.insert(bag.items, item)
	bag.weight += item.weight
	bag.value += item.value
	return true
end

--- Move as many items from `from` into `into` as fit (most valuable first).
--- Returns how many moved. Items that don't fit stay in `from`.
function Bag.merge(into: Bag, from: Bag): number
	table.sort(from.items, function(a, b)
		return a.value > b.value
	end)
	local moved = 0
	local remaining = {}
	for _, item in from.items do
		if Bag.add(into, item) then
			moved += 1
		else
			table.insert(remaining, item)
		end
	end
	from.items = remaining
	from.weight, from.value = 0, 0
	for _, item in remaining do
		from.weight += item.weight
		from.value += item.value
	end
	return moved
end

--- Empties the bag and returns what was in it.
function Bag.take(bag: Bag): { BagItem }
	local items = bag.items
	bag.items = {}
	bag.weight = 0
	bag.value = 0
	return items
end

--- 0..1 how full the bag is.
function Bag.fill(bag: Bag): number
	if bag.capacity <= 0 then
		return 1
	end
	return math.clamp(bag.weight / bag.capacity, 0, 1)
end

--- Walk-speed multiplier: 1 when empty, (1 - maxSlowdown) when full.
function Bag.speedMultiplier(bag: Bag, maxSlowdown: number): number
	return 1 - maxSlowdown * Bag.fill(bag)
end

return Bag
