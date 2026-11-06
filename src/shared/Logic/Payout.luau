--!strict
--[[
	Payout — the heist cash formula (prompt §12), with a breakdown for the recap card.
	Pure: depends only on Config/Economy. Tested in tests/payout.spec.luau.
]]

local Economy = require(script.Parent.Parent.Config.Economy)

export type PayoutInput = {
	baseLoot: number, -- value of loot secured in the van
	targetMultiplier: number,
	modifierMultiplier: number?,
	partySize: number?,
	stars: number?,
	infamy: number?,
	dailyBonus: number?, -- e.g. 2 for first win of the day; multiply several bonuses together first
}

export type PayoutFactor = { label: string, mult: number }
export type PayoutResult = { total: number, factors: { PayoutFactor } }

local Payout = {}

function Payout.gradeBonus(stars: number): number
	return 1 + Economy.GradeBonusPerStar * math.clamp(stars, 0, 3)
end

function Payout.infamyBonus(infamy: number): number
	return math.min(Economy.InfamyBonusPerLevel * math.max(infamy, 0), Economy.InfamyBonusCap)
end

function Payout.partyBonus(partySize: number): number
	return 1 + Economy.PartyBonusPerExtraPlayer * (math.clamp(partySize, 1, 4) - 1)
end

function Payout.compute(input: PayoutInput): PayoutResult
	local factors: { PayoutFactor } = {}
	local function add(label: string, mult: number)
		if math.abs(mult - 1) > 1e-9 then
			table.insert(factors, { label = label, mult = mult })
		end
	end

	add("Target", input.targetMultiplier)
	add("Modifier", input.modifierMultiplier or 1)
	add("Crew bonus", Payout.partyBonus(input.partySize or 1))
	add("Stars", Payout.gradeBonus(input.stars or 0))
	add("Infamy", 1 + Payout.infamyBonus(input.infamy or 0))
	add("Daily bonus", input.dailyBonus or 1)

	local total = math.max(0, input.baseLoot)
	for _, f in factors do
		total *= f.mult
	end
	return { total = math.floor(total + 0.5), factors = factors }
end

return Payout
