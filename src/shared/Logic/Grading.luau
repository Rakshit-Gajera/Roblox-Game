--!strict
--[[
	Grading — three stars per heist (prompt §4.9) plus bonus tags for the recap.
	  Ghost  – the alarm never went off
	  Speedy – escaped under the target's par time
	  Greedy – secured at least the loot target
	Tags: Untouchable (never caught), Close Call (escaped a chase with < 1 s to spare)
	A failed heist earns no stars (but secured loot still pays).
]]

export type HeistStats = {
	escaped: boolean,
	alarmRaised: boolean,
	elapsed: number,
	parTime: number,
	securedValue: number,
	lootTarget: number,
	timesCaught: number,
	closeCalls: number,
}

export type Grade = {
	ghost: boolean,
	speedy: boolean,
	greedy: boolean,
	stars: number,
	tags: { string },
}

local Grading = {}

function Grading.grade(s: HeistStats): Grade
	local ghost = s.escaped and not s.alarmRaised
	local speedy = s.escaped and s.elapsed <= s.parTime
	local greedy = s.escaped and s.securedValue >= s.lootTarget
	local stars = (if ghost then 1 else 0) + (if speedy then 1 else 0) + (if greedy then 1 else 0)

	local tags = {}
	if s.escaped and s.timesCaught == 0 then
		table.insert(tags, "Untouchable")
	end
	if s.closeCalls > 0 then
		table.insert(tags, "Close Call")
	end
	return { ghost = ghost, speedy = speedy, greedy = greedy, stars = stars, tags = tags }
end

--- A funny one-line stat for the recap card (screenshot bait).
function Grading.funnyStat(s: HeistStats & { timesSpotted: number, donutsThrown: number, bagsThrown: number }): string
	if s.escaped and s.timesSpotted >= 3 then
		return string.format("Spotted %d times, escaped anyway", s.timesSpotted)
	elseif s.closeCalls >= 2 then
		return string.format("%d close calls. Nerves of steel.", s.closeCalls)
	elseif s.donutsThrown >= 2 then
		return string.format("Bribed security with %d donuts", s.donutsThrown)
	elseif s.bagsThrown >= 3 then
		return string.format("Threw the loot %d times. Why carry?", s.bagsThrown)
	elseif s.escaped and not s.alarmRaised and s.timesSpotted == 0 then
		return "Nobody saw a thing. Not even a shadow."
	elseif not s.escaped then
		return "The cell was comfy, at least."
	end
	return string.format("In and out in %d seconds", math.floor(s.elapsed))
end

return Grading
