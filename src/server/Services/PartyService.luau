--!strict
--[[
	PartyService — playing together (prompt §5).

	PARTIES (up to 4)
	  * Invite anyone in the server (RequestPartyInvite). They get a pop-up and can accept
	    (RequestPartyRespond). Invites expire after INVITE_SECONDS.
	  * The leader starts heists from any Hub van; every party member who is in the Hub comes along.
	  * Leaving (or disconnecting) passes the lead to the next member; a party of one dissolves.
	  * "Invite friends" on the client uses Roblox's own game-invite prompt, so friends can join
	    this server and then be invited to the party.

	QUICK-MATCH PADS
	  * The glowing pad in front of each van. Stand on it: a countdown starts; anyone else who
	    steps on joins (max 4). At zero, everyone on the pad starts that heist together.

	The client sees its party and any pad it stands on through the PartyState remote.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Targets = require(Shared.Config.Targets)
local Net = require(script.Parent.Parent.Net)

local PartyService = {} :: any
local services: any

local MAX_SIZE = 4
local INVITE_SECONDS = 30
local PAD_COUNTDOWN = 8
local PAD_RADIUS = 6

type Party = { leader: Player, members: { Player }, invites: { [Player]: number } }

local partyOf: { [Player]: Party } = {}
local padTimers: { [string]: number? } = {} -- targetId → os.clock() when the pad countdown ends

-- ── helpers ─────────────────────────────────────────────────────────────

local function sendState(party: Party?, player: Player?)
	local targets: { Player } = if party then party.members else { player :: Player }
	for _, member in targets do
		local members = {}
		local list: { Player } = if party then party.members else { member }
		for _, m in list do
			table.insert(
				members,
				{ userId = m.UserId, name = m.DisplayName, leader = party ~= nil and party.leader == m }
			)
		end
		Net.fire(member, "PartyState", { members = members, inParty = party ~= nil })
	end
end

local function removeFromParty(player: Player)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	local i = table.find(party.members, player)
	if i then
		table.remove(party.members, i)
	end
	if party.leader == player and #party.members > 0 then
		party.leader = party.members[1]
		services.HeistService:Toast(party.leader, "You're the party leader now.")
	end
	if #party.members <= 1 then
		for _, m in party.members do
			partyOf[m] = nil
			sendState(nil, m)
		end
	else
		sendState(party, nil)
	end
	sendState(nil, player)
end

--- The player's party members (including themselves), or just { player } when solo.
function PartyService:Members(player: Player): { Player }
	local party = partyOf[player]
	return if party then table.clone(party.members) else { player }
end

function PartyService:IsLeader(player: Player): boolean
	local party = partyOf[player]
	return party == nil or party.leader == player
end

function PartyService:InParty(player: Player): boolean
	return partyOf[player] ~= nil
end

-- ── invites ─────────────────────────────────────────────────────────────

function PartyService:Invite(from: Player, to: Player)
	if from == to or not to.Parent then
		return
	end
	local party = partyOf[from]
	if party and party.leader ~= from then
		return services.HeistService:Toast(from, "Only the party leader can invite.")
	end
	if party and #party.members >= MAX_SIZE then
		return services.HeistService:Toast(from, "Your party is full (4 max).")
	end
	if party and table.find(party.members, to) then
		return
	end
	if not party then
		party = { leader = from, members = { from }, invites = {} }
		partyOf[from] = party
		sendState(party, nil)
	end
	local p = party :: Party
	p.invites[to] = os.clock() + INVITE_SECONDS
	Net.fire(to, "PartyInvite", { fromUserId = from.UserId, fromName = from.DisplayName, seconds = INVITE_SECONDS })
	services.HeistService:Toast(from, "Invite sent to " .. to.DisplayName .. ".")
end

function PartyService:Respond(player: Player, leaderUserId: number, accept: boolean)
	local leader = Players:GetPlayerByUserId(leaderUserId)
	local party = leader and partyOf[leader]
	if not party or party.leader ~= leader then
		return services.HeistService:Toast(player, "That party doesn't exist anymore.")
	end
	local expires = party.invites[player]
	party.invites[player] = nil
	if not expires or os.clock() > expires then
		return services.HeistService:Toast(player, "That invite expired.")
	end
	if not accept then
		return services.HeistService:Toast(leader :: Player, player.DisplayName .. " said no thanks.")
	end
	if #party.members >= MAX_SIZE then
		return services.HeistService:Toast(player, "That party is already full.")
	end
	removeFromParty(player)
	table.insert(party.members, player)
	partyOf[player] = party
	sendState(party, nil)
	for _, m in party.members do
		services.HeistService:Toast(m, player.DisplayName .. " joined the crew!", Color3.fromRGB(120, 255, 140))
	end
end

-- ── quick-match pads ────────────────────────────────────────────────────

local function padTick()
	local now = os.clock()
	for _, pad in services.HubService:Pads() do
		local target = Targets.ById[pad.targetId]
		local onPad = {}
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") and services.HeistService:IsFree(player) then
				local d = hrp.Position - pad.position
				if Vector3.new(d.X, 0, d.Z).Magnitude <= PAD_RADIUS and math.abs(d.Y) < 8 then
					table.insert(onPad, player)
				end
			end
		end
		if #onPad == 0 then
			padTimers[pad.targetId] = nil
			continue
		end
		local endsAt = padTimers[pad.targetId]
		if not endsAt then
			endsAt = now + PAD_COUNTDOWN
			padTimers[pad.targetId] = endsAt
		end
		local left = math.max(0, math.ceil((endsAt :: number) - now))
		for _, player in onPad do
			Net.fire(player, "PartyState", {
				pad = {
					targetName = target.displayName,
					count = math.min(#onPad, MAX_SIZE),
					max = MAX_SIZE,
					seconds = left,
				},
			})
		end
		if now >= (endsAt :: number) then
			padTimers[pad.targetId] = nil
			local group = {}
			for i = 1, math.min(#onPad, MAX_SIZE) do
				table.insert(group, onPad[i])
			end
			services.HeistService:StartGroup(group, pad.targetId)
		end
	end
end

-- ── wiring ──────────────────────────────────────────────────────────────

function PartyService:Init(s)
	services = s
end

function PartyService:Start()
	Net.on("RequestPartyInvite", { rate = { 5, 1 } }, function(player, target)
		if typeof(target) ~= "Instance" or not target:IsA("Player") then
			return Net.reject(player, "RequestPartyInvite", "not a player")
		end
		self:Invite(player, target :: Player)
	end)
	Net.on("RequestPartyRespond", { rate = { 5, 1 } }, function(player, leaderUserId, accept)
		if typeof(leaderUserId) ~= "number" or typeof(accept) ~= "boolean" then
			return Net.reject(player, "RequestPartyRespond", "bad args")
		end
		self:Respond(player, leaderUserId, accept)
	end)
	Net.on("RequestPartyLeave", { rate = { 3, 1 } }, function(player)
		removeFromParty(player)
		services.HeistService:Toast(player, "You left the party.")
	end)
	Players.PlayerRemoving:Connect(removeFromParty)
	Players.PlayerAdded:Connect(function(player)
		task.delay(3, function()
			if player.Parent then
				sendState(nil, player)
			end
		end)
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(function()
				padTick()
			end)
			if not ok then
				warn("[PartyService] pad error:", err)
			end
		end
	end)
end

return PartyService
