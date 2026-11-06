--!strict
--[[
	Crews — player crew rules (Config/Crews, M8). Pure: no DataStores here, so it can be tested.
	CrewService does the storage, invites and TextService filtering.
]]

local CrewsConfig = require(script.Parent.Parent.Config.Crews)

local Crews = {}

export type Member = { name: string, joined: number }
export type Crew = {
	id: string,
	name: string,
	tag: string,
	owner: number,
	members: { [string]: Member }, -- userId (string) → member
	created: number,
	lootAllTime: number,
	chest: { week: string, loot: number },
}

local function trim(s: string): string
	return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end

--- Clean up a crew name, or say why it can't be used (before text filtering).
function Crews.cleanName(raw: any): (string?, string?)
	if typeof(raw) ~= "string" then
		return nil, "Pick a name."
	end
	local name = string.gsub(trim(raw), "%s+", " ")
	if #name < CrewsConfig.NameMin or #name > CrewsConfig.NameMax then
		return nil, string.format("Names are %d–%d letters.", CrewsConfig.NameMin, CrewsConfig.NameMax)
	end
	if string.find(name, "[^%w ]") then
		return nil, "Only letters, numbers and spaces."
	end
	return name, nil
end

--- Tags are short and UPPERCASE: "LOOT", "GG".
function Crews.cleanTag(raw: any): (string?, string?)
	if typeof(raw) ~= "string" then
		return nil, "Pick a tag."
	end
	local tag = string.upper(trim(raw))
	if #tag < CrewsConfig.TagMin or #tag > CrewsConfig.TagMax then
		return nil, string.format("Tags are %d–%d letters.", CrewsConfig.TagMin, CrewsConfig.TagMax)
	end
	if string.find(tag, "[^%u%d]") then
		return nil, "Tags use only letters and numbers."
	end
	return tag, nil
end

function Crews.new(id: string, name: string, tag: string, owner: number, ownerName: string, now: number): Crew
	return {
		id = id,
		name = name,
		tag = tag,
		owner = owner,
		members = { [tostring(owner)] = { name = ownerName, joined = now } },
		created = now,
		lootAllTime = 0,
		chest = { week = "", loot = 0 },
	}
end

function Crews.memberCount(c: Crew): number
	local n = 0
	for _ in c.members do
		n += 1
	end
	return n
end

function Crews.canJoin(c: Crew): (boolean, string?)
	if Crews.memberCount(c) >= CrewsConfig.MaxMembers then
		return false, "That crew is full."
	end
	return true, nil
end

--- Remove a member. If the owner leaves, the longest-serving member takes over.
--- Returns false when the crew is now empty (delete it).
function Crews.removeMember(c: Crew, userId: number): boolean
	c.members[tostring(userId)] = nil
	if next(c.members) == nil then
		return false
	end
	if c.owner == userId then
		local bestId, bestJoined = nil, math.huge
		for id, m in c.members do
			if m.joined < bestJoined or (m.joined == bestJoined and bestId and id < bestId) then
				bestId, bestJoined = id, m.joined
			end
		end
		c.owner = tonumber(bestId) or c.owner
	end
	return true
end

--- Add loot to the crew chest; a new week starts a fresh chest.
function Crews.addLoot(c: Crew, week: string, amount: number)
	if c.chest.week ~= week then
		c.chest = { week = week, loot = 0 }
	end
	c.chest.loot += amount
	c.lootAllTime += amount
end

--- How many chest goals are reached (0..#ChestGoals) for this week's chest.
function Crews.goalsReached(c: Crew, week: string): number
	if c.chest.week ~= week then
		return 0
	end
	local n = 0
	for i, g in CrewsConfig.ChestGoals do
		if c.chest.loot >= g.loot then
			n = i
		end
	end
	return n
end

--- Goals a member still has to be paid for. `claimed` = { week, goals } from their profile.
function Crews.unpaidGoals(reached: number, claimed: { week: string, goals: number }, week: string): { number }
	local from = if claimed.week == week then claimed.goals + 1 else 1
	local out = {}
	for i = from, reached do
		table.insert(out, i)
	end
	return out
end

function Crews.level(lootAllTime: number): number
	local lvl = 1
	for i, need in CrewsConfig.LevelLoot do
		if lootAllTime >= need then
			lvl = i
		end
	end
	return lvl
end

return Crews
