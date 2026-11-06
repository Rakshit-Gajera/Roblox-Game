--!strict
--[[
	Target Mastery (prompt §4.9): every star you earn on a target counts towards its mastery.
	Tiers unlock a title (shown on nametags in M7) and a small cash bonus on that target.
]]

export type Tier = { name: string, stars: number, cashBonus: number, color: Color3 }

return {
	Tiers = {
		{ name = "Bronze", stars = 3, cashBonus = 0.02, color = Color3.fromRGB(205, 127, 50) },
		{ name = "Silver", stars = 12, cashBonus = 0.04, color = Color3.fromRGB(200, 205, 215) },
		{ name = "Gold", stars = 30, cashBonus = 0.07, color = Color3.fromRGB(255, 200, 40) },
		{ name = "Platinum", stars = 60, cashBonus = 0.1, color = Color3.fromRGB(150, 230, 255) },
	} :: { Tier },
}
