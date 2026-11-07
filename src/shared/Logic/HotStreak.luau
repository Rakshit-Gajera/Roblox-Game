--!strict
--[[
	Hot Streak (prompt §4.1 step 9, M9): after a solo escape, BANK the cash now or keep it in
	the pot and chain straight into another target. The pot's multiplier grows with each heist
	in the chain. Get busted mid-streak and you lose part of the pot.
	The pot is saved in the profile, so leaving the game banks it on your next visit.
]]

local HotStreak = {}

export type State = { pot: number, count: number, lastTarget: string }

HotStreak.Multipliers = { 1, 1.2, 1.4, 1.6, 1.8 } -- by heists in the pot
HotStreak.MaxChain = #HotStreak.Multipliers
HotStreak.FailKeep = 0.5 -- busted mid-streak: keep half the pot

function HotStreak.new(): State
	return { pot = 0, count = 0, lastTarget = "" }
end

function HotStreak.multiplier(count: number): number
	if count <= 0 then
		return 1
	end
	return HotStreak.Multipliers[math.min(count, HotStreak.MaxChain)]
end

--- An escape's cash goes into the pot.
function HotStreak.add(s: State, cash: number, targetId: string)
	s.pot += math.max(0, math.floor(cash))
	s.count += 1
	s.lastTarget = targetId
end

--- What banking pays right now.
function HotStreak.bankValue(s: State): number
	return math.floor(s.pot * HotStreak.multiplier(s.count) + 0.5)
end

--- Can you chain another heist? (the pot is full after MaxChain heists)
function HotStreak.canContinue(s: State): boolean
	return s.count > 0 and s.count < HotStreak.MaxChain
end

--- Bank: returns the cash to pay and empties the pot.
function HotStreak.bank(s: State): number
	local value = if s.count > 0 then HotStreak.bankValue(s) else 0
	s.pot, s.count, s.lastTarget = 0, 0, ""
	return value
end

--- Busted mid-streak: returns (kept, lost) and empties the pot. No multiplier on what's kept.
function HotStreak.fail(s: State): (number, number)
	local kept = math.floor(s.pot * HotStreak.FailKeep + 0.5)
	local lost = s.pot - kept
	s.pot, s.count, s.lastTarget = 0, 0, ""
	return kept, lost
end

--- Pick the next target for a chain: unlocked, normal (not event-only or seasonal), different from the
--- last one when possible. `pick` chooses from the list (random on the server, fixed in tests).
function HotStreak.nextTarget(targets: { any }, rank: number, last: string, pick: ({ string }) -> string?): string?
	local options, fallback = {}, {}
	for _, t in targets do
		if t.enabled and not t.eventOnly and not t.season and rank >= t.requiredRank then
			table.insert(fallback, t.id)
			if t.id ~= last then
				table.insert(options, t.id)
			end
		end
	end
	return pick(if #options > 0 then options else fallback)
end

return HotStreak
