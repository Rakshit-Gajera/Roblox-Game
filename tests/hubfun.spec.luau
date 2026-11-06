-- Hub activities: Rooftop Run rewards and bests, practice records, the fastest board.
local HubFun = requireShared(Shared.Logic.HubFun)
local HubFunConfig = requireShared(Shared.Config.HubFun)

test("rooftop run: impossible times are ignored", function()
	local s = HubFun.new()
	local r = HubFun.finishParkour(s, 3, 100, HubFunConfig.Parkour.MinSeconds)
	expect(r.valid).toBeFalsy()
	expect(s.parkourRuns).toBe(0)
	expect(HubFun.finishParkour(s, 0 / 0, 100, 10).valid).toBeFalsy() -- NaN
end)

test("rooftop run: first ever, daily reward once a day, best time", function()
	local s = HubFun.new()
	local a = HubFun.finishParkour(s, 30, 100, 10)
	expect(a.valid and a.firstEver and a.dailyReward and a.newBest).toBeTruthy()
	local b = HubFun.finishParkour(s, 35, 100, 10)
	expect(b.firstEver or b.dailyReward or b.newBest).toBeFalsy()
	expect(s.parkourBest).toBe(30)
	local c = HubFun.finishParkour(s, 25, 101, 10)
	expect(c.dailyReward and c.newBest).toBeTruthy()
	expect(s.parkourBest).toBe(25)
	expect(s.parkourRuns).toBe(3)
end)

test("practice keeps the best time per mini-game", function()
	local s = HubFun.new()
	expect(HubFun.recordPractice(s, "Hack", 8)).toBeTruthy()
	expect(HubFun.recordPractice(s, "Hack", 9)).toBeFalsy()
	expect(HubFun.recordPractice(s, "Hack", 6.5)).toBeTruthy()
	expect(s.practice.Hack).toBe(6.5)
	expect(HubFun.recordPractice(s, "Lockpick", 12)).toBeTruthy()
end)

test("fastest board: one entry per player, sorted, capped", function()
	local board = {}
	board = HubFun.addToBoard(board, "Ann", 20, 3)
	board = HubFun.addToBoard(board, "Ben", 15, 3)
	board = HubFun.addToBoard(board, "Ann", 25, 3) -- slower: Ann keeps 20
	board = HubFun.addToBoard(board, "Cat", 30, 3)
	board = HubFun.addToBoard(board, "Dan", 10, 3)
	expect(#board).toBe(3)
	expect(board[1].name).toBe("Dan")
	expect(board[2].name).toBe("Ben")
	expect(board[3].seconds).toBe(20)
end)

test("practice stations point at real objectives", function()
	local HeistConfig = requireShared(Shared.Config.Heist)
	for _, st in HubFunConfig.Practice do
		local obj = (HeistConfig.Objectives :: any)[st.objective]
		assert(obj and obj.minigame == st.kind, st.name .. ": objective/kind mismatch")
	end
end)
