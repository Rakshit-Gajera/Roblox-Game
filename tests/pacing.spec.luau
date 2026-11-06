-- Pacing goal (prompt §12): something unlocks every 5–10 minutes early on.
local Sim = requireTest("PacingSim")

test("first hour: never more than 10 minutes without an unlock or purchase", function()
	for seed = 1, 20 do
		local result = Sim.simulate(60, seed)
		local gap = Sim.maxGap(result.events, 60)
		assert(gap <= 10.5, string.format("seed %d: a %.1f-minute gap with nothing new", seed, gap))
	end
end)

test("first session (~15 min) reaches rank 2+ and buys an upgrade", function()
	for seed = 1, 20 do
		local p = Sim.simulate(15, seed).profile
		expect(p.rank >= 2).toBeTruthy()
		local anyUpgrade = false
		for _, lvl in p.upgrades do
			if lvl > 0 then
				anyUpgrade = true
			end
		end
		expect(anyUpgrade).toBeTruthy()
	end
end)

test("the long game: max rank takes many hours, not minutes", function()
	local p = Sim.simulate(6 * 60, 1).profile
	expect(p.rank < 30).toBeTruthy()
end)
