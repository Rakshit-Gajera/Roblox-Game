--!strict
--[[
	Scaling — difficulty and loot set at heist start from party size (prompt §5).
	Every heist works for 1–4 players; nothing needs a specific party size.
]]

local Economy = require(script.Parent.Parent.Config.Economy)

export type HeistScaling = {
	partySize: number,
	guardTypes: { string },
	visionMult: number,
	alarmSpeedMult: number,
	lootMult: number,
}

local Scaling = {}

--- baseGuards: the target's guard list. Extra guards repeat the list from the start.
function Scaling.forParty(partySize: number, baseGuards: { string }, modifierGuardMult: number?): HeistScaling
	local size = math.clamp(math.floor(partySize), 1, #Economy.PartyScaling)
	local row = Economy.PartyScaling[size]
	local count = math.max(#baseGuards, math.floor(#baseGuards * row.guardMult * (modifierGuardMult or 1) + 0.5))
	local guardTypes = {}
	for i = 1, count do
		guardTypes[i] = baseGuards[(i - 1) % math.max(#baseGuards, 1) + 1]
	end
	return {
		partySize = size,
		guardTypes = if #baseGuards > 0 then guardTypes else {},
		visionMult = row.visionMult,
		alarmSpeedMult = row.alarmSpeedMult,
		lootMult = row.lootMult,
	}
end

return Scaling
