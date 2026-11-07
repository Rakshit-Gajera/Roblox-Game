--!strict
--[[
	Raids — the rules of Hideout Raids (Config/Raids). Pure, so it can be tested.

	Two pieces of data:
	  * State (in your own profile): defenses you own and placed, your shield, your raid log.
	  * Snapshot (public, DataStore "RaidVaults_v1"): what raiders need — your name, rank,
	    defense, overflow estimate, shield and a "raid in progress" lease. Raiders change it
	    only through UpdateAsync with `claim` / `finish`, so two raids can't overlap.
	Money never moves between profiles directly: the raider keeps what they secured, and the
	defender's loss (or reward) arrives as an inbox message their own session applies.
]]

local RaidsConfig = require(script.Parent.Parent.Config.Raids)

local Raids = {}

export type LogEntry = {
	at: number,
	userId: number, -- the other player (0 = The Copycats)
	name: string,
	text: string,
	revenge: boolean, -- can still Get Revenge
	outgoing: boolean, -- true = you raided them
}

export type State = {
	owned: { [string]: number }, -- defense id → how many you own
	defense: { [string]: string }, -- slot id → defense id
	shieldUntil: number,
	lastRaidAt: number,
	copycatsAt: number,
	log: { LogEntry },
	raided: number, -- times you were raided
	defended: number, -- thieves your defenses caught
	stolen: number, -- total you stole
}

export type Snapshot = {
	userId: number,
	name: string,
	rank: number,
	storage: number, -- uncollected earnings when published
	rate: number, -- per hour
	capacity: number,
	at: number, -- when published
	defense: { [string]: string },
	shieldUntil: number,
	leaseUntil: number,
	leaseBy: number,
	crewId: string,
}

function Raids.new(): State
	return {
		owned = {},
		defense = {},
		shieldUntil = 0,
		lastRaidAt = 0,
		copycatsAt = 0,
		log = {},
		raided = 0,
		defended = 0,
		stolen = 0,
	}
end

-- ── defenses ────────────────────────────────────────────────────────────

function Raids.canBuy(_s: State, id: string, rank: number, cash: number): (boolean, string?)
	local def = RaidsConfig.ById[id]
	if not def then
		return false, "Unknown defense."
	end
	if rank < def.rank then
		return false, string.format("%s unlocks at rank %d.", def.name, def.rank)
	end
	if cash < def.cost then
		return false, "Not enough cash."
	end
	return true, nil
end

function Raids.placedCount(s: State, id: string): number
	local n = 0
	for _, d in s.defense do
		if d == id then
			n += 1
		end
	end
	return n
end

--- Put a defense in a slot ("" clears it). `slots` = the vault layout's slots { id → kind }.
function Raids.place(s: State, slotId: string, id: string, slots: { [string]: string }): (boolean, string?)
	local kind = slots[slotId]
	if not kind then
		return false, "No such slot."
	end
	if id == "" then
		s.defense[slotId] = nil
		return true, nil
	end
	local def = RaidsConfig.ById[id]
	if not def then
		return false, "Unknown defense."
	end
	if not table.find(def.slots, kind) then
		return false, def.name .. " doesn't fit there."
	end
	local current = s.defense[slotId]
	local placed = Raids.placedCount(s, id) - (if current == id then 1 else 0)
	if placed >= (s.owned[id] or 0) then
		return false, "Buy another " .. def.name .. " first."
	end
	if def.kind == "Post" then
		local posts = 0
		for sid, d in s.defense do
			local dd = RaidsConfig.ById[d]
			if sid ~= slotId and dd and dd.kind == "Post" then
				posts += 1
			end
		end
		if posts >= RaidsConfig.MaxPosts then
			return false, "That's the most guard posts allowed."
		end
	end
	s.defense[slotId] = id
	return true, nil
end

--- Only keep placements that are valid (used when building a raid from a public snapshot).
function Raids.cleanDefense(defense: any, slots: { [string]: string }): { [string]: string }
	local out = {}
	if typeof(defense) ~= "table" then
		return out
	end
	local posts = 0
	for slotId, id in defense do
		local kind: string? = if typeof(slotId) == "string" then slots[slotId] else nil
		local def: RaidsConfig.DefenseDef? = if typeof(id) == "string" then RaidsConfig.ById[id] else nil
		if kind and def and table.find(def.slots, kind) then
			if def.kind ~= "Post" or posts < RaidsConfig.MaxPosts then
				posts += if def.kind == "Post" then 1 else 0
				out[slotId] = id
			end
		end
	end
	return out
end

-- ── overflow, matchmaking, the lease ────────────────────────────────────

--- What a raid can take from uncollected `storage`: 20%, capped.
function Raids.overflow(storage: number): number
	return math.min(math.floor(math.max(0, storage) * RaidsConfig.OverflowShare), RaidsConfig.MaxTake)
end

--- The snapshot's storage right now (it keeps filling at `rate` up to `capacity`).
function Raids.storageNow(snap: Snapshot, now: number): number
	local grown = snap.storage + snap.rate * math.max(0, now - snap.at) / 3600
	return math.min(math.max(snap.capacity, snap.storage), grown)
end

--- Can `raiderId` (rank `raiderRank`) raid this vault now? `revenge` skips the rank-gap check.
function Raids.canRaid(
	snap: Snapshot,
	now: number,
	raiderId: number,
	raiderRank: number,
	raiderCrew: string,
	revenge: boolean?
): (boolean, string?)
	if snap.userId == raiderId then
		return false, "That's your own vault!"
	end
	if snap.rank < RaidsConfig.UnlockRank then
		return false, "They're too new to be raided."
	end
	if raiderCrew ~= "" and snap.crewId == raiderCrew then
		return false, "No raiding your own crew!"
	end
	if now < snap.shieldUntil then
		return false, "Their vault is shielded."
	end
	if now < snap.leaseUntil and snap.leaseBy ~= raiderId then
		return false, "Someone is raiding them right now."
	end
	if not revenge and math.abs(snap.rank - raiderRank) > RaidsConfig.RankGap then
		return false, "Rank too far from yours."
	end
	if Raids.overflow(Raids.storageNow(snap, now)) < RaidsConfig.MinTake then
		return false, "Their vault overflow is too small."
	end
	return true, nil
end

--- Lock the vault for this raid. Returns the take (the overflow right now).
function Raids.claim(snap: Snapshot, raiderId: number, now: number): number
	snap.leaseUntil = now + RaidsConfig.LeaseSeconds
	snap.leaseBy = raiderId
	return Raids.overflow(Raids.storageNow(snap, now))
end

--- The raid ended: shield the vault, release the lease, and take the stolen part out of the snapshot.
function Raids.finish(snap: Snapshot, now: number, stolen: number)
	snap.storage = math.max(0, Raids.storageNow(snap, now) - stolen)
	snap.at = now
	snap.leaseUntil = 0
	snap.leaseBy = 0
	snap.shieldUntil = now + RaidsConfig.ShieldHours * 3600
end

--- The defender's side, applied by their own session: lose at most what's actually in storage.
function Raids.applyLoss(storage: number, amount: number): (number, number)
	local lost = math.min(math.max(0, storage), math.max(0, amount))
	return storage - lost, lost
end

function Raids.copycatsTake(rank: number): number
	local c = RaidsConfig.Copycats
	return math.min(RaidsConfig.MaxTake, c.takeBase + c.takePerRank * math.max(1, rank))
end

function Raids.addLog(s: State, entry: LogEntry)
	table.insert(s.log, 1, entry)
	while #s.log > RaidsConfig.LogSize do
		table.remove(s.log)
	end
end

return Raids
