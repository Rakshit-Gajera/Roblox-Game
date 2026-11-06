--!strict
--[[
	HubFun — rules for the Hub activities (Config/HubFun). Pure, so it can be tested.
]]

local HubFun = {}

export type State = {
	parkourBest: number, -- 0 = never finished
	parkourDay: number, -- UTC day of the last daily reward
	parkourRuns: number,
	practice: { [string]: number }, -- mini-game kind → best seconds
}

function HubFun.new(): State
	return { parkourBest = 0, parkourDay = -1, parkourRuns = 0, practice = {} }
end

export type ParkourResult = { valid: boolean, newBest: boolean, firstEver: boolean, dailyReward: boolean }

--- A Rooftop Run finished in `seconds` on UTC day `day`. Updates the state.
function HubFun.finishParkour(s: State, seconds: number, day: number, minSeconds: number): ParkourResult
	if seconds < minSeconds or seconds ~= seconds then
		return { valid = false, newBest = false, firstEver = false, dailyReward = false }
	end
	local firstEver = s.parkourRuns == 0
	s.parkourRuns += 1
	local newBest = s.parkourBest == 0 or seconds < s.parkourBest
	if newBest then
		s.parkourBest = seconds
	end
	local dailyReward = s.parkourDay ~= day
	s.parkourDay = day
	return { valid = true, newBest = newBest, firstEver = firstEver, dailyReward = dailyReward }
end

--- A practice mini-game solved in `seconds`. Returns true for a new best.
function HubFun.recordPractice(s: State, kind: string, seconds: number): boolean
	local best = s.practice[kind]
	if best == nil or seconds < best then
		s.practice[kind] = seconds
		return true
	end
	return false
end

export type BoardEntry = { name: string, seconds: number }

--- Keep a small "fastest" board: one entry per name (their best), sorted, at most `size`.
function HubFun.addToBoard(board: { BoardEntry }, name: string, seconds: number, size: number): { BoardEntry }
	local out: { BoardEntry } = {}
	local replaced = false
	for _, e in board do
		if e.name == name then
			replaced = true
			table.insert(out, { name = name, seconds = math.min(e.seconds, seconds) })
		else
			table.insert(out, e)
		end
	end
	if not replaced then
		table.insert(out, { name = name, seconds = seconds })
	end
	table.sort(out, function(a, b)
		return a.seconds < b.seconds
	end)
	while #out > size do
		table.remove(out)
	end
	return out
end

--- Join headlines for the ticker, newest first.
function HubFun.tickerText(headlines: { string }): string
	return table.concat(headlines, "      ★      ")
end

return HubFun
