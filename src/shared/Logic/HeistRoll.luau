--!strict
--[[
	HeistRoll — the per-heist dice: which random event (if any) and when it starts.
	Uses the heist's own seed, so a run can be replayed for debugging.
]]

local Events = require(script.Parent.Parent.Config.Events)
local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)
type SeededRandom = SeededRandom.SeededRandom

local HeistRoll = {}

export type RolledEvent = { def: Events.EventDef, startsAt: number }

--- At most one event. `chance` = probability any event happens (Config/Heist.EventChance).
function HeistRoll.event(rng: SeededRandom, chance: number, allowed: { string }?): RolledEvent?
	if not rng:Chance(chance) then
		return nil
	end
	local options = {}
	for _, e in Events.List do
		if e.weight > 0 and (allowed == nil or table.find(allowed, e.id)) then
			table.insert(options, e)
		end
	end
	local def = rng:PickWeighted(options, function(e)
		return e.weight
	end)
	if not def then
		return nil
	end
	return { def = def, startsAt = rng:NextRange(def.startsAfter[1], def.startsAfter[2]) }
end

return HeistRoll
