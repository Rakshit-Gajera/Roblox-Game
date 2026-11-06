--!strict
--[[
	SeededRandom — a small deterministic random number generator.

	Why not Roblox's `Random`? This one is pure Luau, so:
	  * the same seed gives the same numbers on every server (daily modifiers),
	  * the server and client can rebuild the same mini-game from a seed,
	  * it runs in Lune tests outside Studio.

	Algorithm: Park–Miller "minimal standard" LCG (multiplier 48271, modulus 2^31 - 1).
	All math stays below 2^53, so it is exact with Luau doubles.
]]

local MOD = 2147483647
local MULT = 48271
local TWO_32 = 4294967296

local SeededRandom = {}
SeededRandom.__index = SeededRandom

export type SeededRandom = typeof(setmetatable({} :: { state: number }, SeededRandom))

--- FNV-1a style 32-bit hash of any number of values (converted with tostring).
--- Use it to turn labels into seeds: SeededRandom.hash("modifier", dayNumber)
function SeededRandom.hash(...: any): number
	local h = 2166136261
	for i = 1, select("#", ...) do
		local s = tostring((select(i, ...)))
		for c = 1, #s do
			h = bit32.bxor(h, string.byte(s, c))
			-- h * 16777619 mod 2^32, split as h * 2^24 + h * 403 to stay exact
			h = (bit32.lshift(h, 24) + h * 403) % TWO_32
		end
		-- separator so hash("ab", "c") ~= hash("a", "bc")
		h = bit32.bxor(h, 0x7C)
		h = (bit32.lshift(h, 24) + h * 403) % TWO_32
	end
	return h
end

function SeededRandom.new(seed: number): SeededRandom
	local s = math.floor(math.abs(seed)) % (MOD - 1) + 1 -- state must be in [1, MOD-1]
	local self = setmetatable({ state = s }, SeededRandom)
	-- warm up so similar seeds diverge quickly
	for _ = 1, 3 do
		self:_next()
	end
	return self
end

function SeededRandom._next(self: SeededRandom): number
	self.state = (self.state * MULT) % MOD
	return self.state
end

--- Float in [0, 1)
function SeededRandom.NextNumber(self: SeededRandom): number
	return (self:_next() - 1) / (MOD - 1)
end

--- Float in [min, max)
function SeededRandom.NextRange(self: SeededRandom, min: number, max: number): number
	return min + (max - min) * self:NextNumber()
end

--- Integer in [min, max] (inclusive)
function SeededRandom.NextInteger(self: SeededRandom, min: number, max: number): number
	if max < min then
		min, max = max, min
	end
	return min + math.floor(self:NextNumber() * (max - min + 1))
end

--- true with probability p (0..1)
function SeededRandom.Chance(self: SeededRandom, p: number): boolean
	return self:NextNumber() < p
end

function SeededRandom.Pick<T>(self: SeededRandom, list: { T }): T?
	if #list == 0 then
		return nil
	end
	return list[self:NextInteger(1, #list)]
end

--- Returns a shuffled copy (Fisher–Yates). The input is not changed.
function SeededRandom.Shuffle<T>(self: SeededRandom, list: { T }): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = self:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

--- Up to n distinct entries, in random order.
function SeededRandom.Sample<T>(self: SeededRandom, list: { T }, n: number): { T }
	local shuffled = self:Shuffle(list)
	local out = {}
	for i = 1, math.min(n, #shuffled) do
		out[i] = shuffled[i]
	end
	return out
end

--- Pick from entries that each have a numeric `weight` field.
function SeededRandom.PickWeighted<T>(self: SeededRandom, entries: { T }, getWeight: (T) -> number): T?
	local total = 0
	for _, e in entries do
		total += math.max(0, getWeight(e))
	end
	if total <= 0 then
		return nil
	end
	local roll = self:NextNumber() * total
	for _, e in entries do
		roll -= math.max(0, getWeight(e))
		if roll < 0 then
			return e
		end
	end
	return entries[#entries]
end

--- A new independent generator derived from this one and a label.
--- Using forks (e.g. "loot", "guards") means adding a roll in one system
--- does not shift the numbers of another.
function SeededRandom.Fork(self: SeededRandom, label: string): SeededRandom
	return SeededRandom.new(SeededRandom.hash(self.state, label))
end

return SeededRandom
