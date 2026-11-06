--!strict
--[[
	CrewJobs — hire NPC crew and send them on timed side jobs (prompt §8). Pure; pass `now`.
	The reward is rolled when the job STARTS (and saved), so rejoining can't reroll it.
]]

local Crew = require(script.Parent.Parent.Config.Crew)
local Loot = require(script.Parent.Parent.Config.Loot)
local SeededRandom = require(script.Parent.Parent.Util.SeededRandom)
type SeededRandom = SeededRandom.SeededRandom

local CrewJobs = {}

export type Reward = { cash: number, charges: { [string]: number }?, trophy: string? }
export type Job = { jobId: string, endsAt: number, reward: Reward }
export type State = { hired: { [string]: boolean }, jobs: { [string]: Job } }

function CrewJobs.new(): State
	return { hired = { Fingers = true }, jobs = {} }
end

function CrewJobs.activeCount(s: State): number
	local n = 0
	for _ in s.jobs do
		n += 1
	end
	return n
end

local function rollReward(job: Crew.JobDef, member: Crew.MemberDef, rng: SeededRandom): Reward
	local reward: Reward = { cash = math.floor(rng:NextInteger(job.cash[1], job.cash[2]) * member.cashMult + 0.5) }
	if rng:Chance(job.chargeChance + member.chargeBonus) then
		local gadget = rng:Pick(Crew.ChargeGadgets) :: string
		reward.charges = { [gadget] = 2 }
	end
	if rng:Chance(job.trophyChance + member.trophyBonus) then
		local pool = {}
		for _, item in Loot.Items do
			if item.rarity == "Rare" or item.rarity == "Epic" then
				table.insert(pool, item)
			end
		end
		local item = rng:Pick(pool)
		reward.trophy = item and item.id
	end
	return reward
end

--- Send a hired, idle crew member on a job. `slots` = Crew Lounge capacity.
function CrewJobs.start(
	s: State,
	memberId: string,
	jobId: string,
	now: number,
	rng: SeededRandom,
	slots: number
): (boolean, string)
	local member = Crew.MembersById[memberId]
	local job = Crew.JobsById[jobId]
	if not member or not job then
		return false, "Unknown crew member or job"
	end
	if not s.hired[memberId] then
		return false, member.name .. " isn't in your crew yet"
	end
	if s.jobs[memberId] then
		return false, member.name .. " is already out on a job"
	end
	if CrewJobs.activeCount(s) >= slots then
		return false, "Upgrade the Crew Lounge to send more crew out at once"
	end
	s.jobs[memberId] = { jobId = jobId, endsAt = now + job.minutes * 60, reward = rollReward(job, member, rng) }
	return true, "ok"
end

--- Collect a finished job. Returns the reward or nil if it isn't done.
function CrewJobs.collect(s: State, memberId: string, now: number): Reward?
	local j = s.jobs[memberId]
	if not j or now < j.endsAt then
		return nil
	end
	s.jobs[memberId] = nil
	return j.reward
end

--- Seconds until the next crew member gets back (nil if nobody is out).
function CrewJobs.nextReturn(s: State, now: number): number?
	local best: number? = nil
	for _, j in s.jobs do
		local left = math.max(0, j.endsAt - now)
		if best == nil or left < (best :: number) then
			best = left
		end
	end
	return best
end

return CrewJobs
