--!strict
--[[
	SeasonPass — Heist Pass tiers and story chapters (Config/Season, M10). Pure: pass `now`.
]]

local TimeKeys = require(script.Parent.Parent.Util.TimeKeys)

local SeasonPass = {}

export type State = {
	id: string, -- season this state belongs to ("" = none yet)
	xp: number, -- pass XP this season
	freeTier: number, -- free rewards paid up to this tier
	premiumTier: number, -- premium rewards paid up to this tier
	loot: number, -- loot secured this season (season board)
	progress: { [string]: number }, -- story contract id → progress
	done: { [string]: boolean }, -- finished story contracts
	chapters: { [string]: boolean }, -- finished chapters
	seen: { [string]: boolean }, -- chapter intros already shown
}

function SeasonPass.new(id: string): State
	return {
		id = id,
		xp = 0,
		freeTier = 0,
		premiumTier = 0,
		loot = 0,
		progress = {},
		done = {},
		chapters = {},
		seen = {},
	}
end

--- A new season wipes pass progress (cosmetics and titles you earned stay in your profile).
function SeasonPass.ensure(s: State, id: string): boolean
	if s.id == id then
		return false
	end
	local fresh = SeasonPass.new(id)
	for k, v in fresh do
		(s :: any)[k] = v
	end
	return true
end

function SeasonPass.isActive(def: any, now: number, preview: boolean?): boolean
	if preview then
		return true
	end
	local s, e = TimeKeys.parseUtc(def.starts), TimeKeys.parseUtc(def.ends)
	return s ~= nil and e ~= nil and now >= s and now < e
end

--- How many story chapters are open: one more every week from the season start.
function SeasonPass.unlockedChapters(def: any, now: number, preview: boolean?): number
	if preview then
		return #def.chapters
	end
	local start = TimeKeys.parseUtc(def.starts)
	if not start or now < start then
		return 0
	end
	return math.clamp(math.floor((now - start) / TimeKeys.WEEK) + 1, 0, #def.chapters)
end

function SeasonPass.tier(xp: number, def: any): number
	return math.clamp(math.floor(xp / def.passXpPerTier), 0, def.passTiers)
end

--- Add pass XP. Returns the tiers newly reached (in order).
function SeasonPass.addXp(s: State, amount: number, def: any): { number }
	local before = SeasonPass.tier(s.xp, def)
	s.xp += math.max(0, math.floor(amount))
	local after = SeasonPass.tier(s.xp, def)
	local out = {}
	for t = before + 1, after do
		table.insert(out, t)
	end
	return out
end

--- Free-track tiers to pay now (marks them paid).
function SeasonPass.takeFree(s: State, def: any): { number }
	local current = SeasonPass.tier(s.xp, def)
	local out = {}
	for t = s.freeTier + 1, current do
		table.insert(out, t)
	end
	s.freeTier = math.max(s.freeTier, current)
	return out
end

--- Premium-track tiers with a reward to pay now (marks them paid). Only call if they own the pass.
function SeasonPass.takePremium(s: State, def: any, premium: { [number]: any }): { number }
	local current = SeasonPass.tier(s.xp, def)
	local out = {}
	for t = s.premiumTier + 1, current do
		if premium[t] then
			table.insert(out, t)
		end
	end
	s.premiumTier = math.max(s.premiumTier, current)
	return out
end

--- Count a heist towards the open story contracts. Returns finished contracts and chapters.
function SeasonPass.applyStory(
	s: State,
	chapters: { any },
	unlocked: number,
	stats: { [string]: number },
	targetId: string
): ({ any }, { any })
	local finishedContracts, finishedChapters = {}, {}
	for i = 1, math.min(unlocked, #chapters) do
		local ch = chapters[i]
		if not s.chapters[ch.id] then
			for _, c in ch.contracts do
				if not s.done[c.id] and (c.targetId == nil or c.targetId == targetId) then
					local add = stats[c.stat] or 0
					if add > 0 then
						s.progress[c.id] = math.min(c.target, (s.progress[c.id] or 0) + add)
						if s.progress[c.id] >= c.target then
							s.done[c.id] = true
							table.insert(finishedContracts, c)
						end
					end
				end
			end
			local all = true
			for _, c in ch.contracts do
				if not s.done[c.id] then
					all = false
				end
			end
			if all then
				s.chapters[ch.id] = true
				table.insert(finishedChapters, ch)
			end
		end
	end
	return finishedContracts, finishedChapters
end

--- Do The Copycats show up at this target for this player? (an open story contract asks for it)
function SeasonPass.copycatsAt(s: State, chapters: { any }, unlocked: number, targetId: string): boolean
	for i = 1, math.min(unlocked, #chapters) do
		for _, c in chapters[i].contracts do
			if c.copycats and c.targetId == targetId and not s.done[c.id] then
				return true
			end
		end
	end
	return false
end

return SeasonPass
