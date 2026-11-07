--!strict
--[[
	Remotes — one list of every RemoteEvent the game uses.

	The server creates them at startup (ReplicatedStorage.Remotes). The client waits for them.
	Naming: "Request*" / "Submit*" go client → server and are ALWAYS validated on the server
	(see server/Net.luau). Everything else goes server → client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	-- client → server (validated + rate limited)
	"RequestSprint", -- (isSprinting: boolean)
	"RequestThrowBag", -- (direction: Vector3)
	"RequestDropBag", -- ()
	"RequestThrowDonut", -- (direction: Vector3)
	"SubmitMinigame", -- (challengeId: number, answer: table | false to give up)
	"RequestPlayAgain", -- (targetId: string?)
	"RequestBuyUpgrade", -- (upgradeId: string)
	"RequestBuyGadget", -- (gadgetId: string)
	"RequestSetLoadout", -- ({gadgetId})
	"RequestUseGadget", -- (slot: number, direction: Vector3)
	"RequestSetSpecialty", -- (specialtyId: string)
	"RequestPartyInvite", -- (target: Player)
	"RequestPartyRespond", -- (leaderUserId: number, accept: boolean)
	"RequestPartyLeave", -- ()
	"RequestPing", -- (position: Vector3) — jailed or not, point something out to your crew
	"RequestLeaveHeist", -- () — give up this heist and go back to the Hub
	"RequestDaily", -- (action: "claim"|"comeback"|"safe"|"reroll", arg)
	"RequestHideout", -- (action: "collect"|"upgrade"|"craft"|"collectCrafts", arg)
	"RequestCrew", -- (action: "hire"|"send"|"collect", memberId, jobId)
	"RequestProfile", -- (action: "title"|"equip", ...) — choose title / aura / trail
	"RequestCode", -- (code: string)
	"RequestLeaderboard", -- () — ask for the latest weekly board
	"SubmitChase", -- (heistId: number, inputs: {{t, lane}}) — your Getaway Chase lane changes
	"RequestStreak", -- (choice: "bank"|"continue") — Hot Streak after a solo escape
	"RequestPet", -- (action: "buy"|"equip", petId)
	"RequestTrade", -- (action: "ask"|"answer"|"trophy"|"pet"|"ready"|"confirm"|"cancel", ...)
	"RequestRaid", -- (action: "buy"|"place"|"find"|"raid"|"copycats"|"revenge"|"state", a, b) — Hideout Raids (M11)
	"RequestSeason", -- (action: "state"|"scene", chapterId?) — Heist Pass and story (M10)
	"RequestWeekly", -- () — weekly challenges, Big Score, live clocks
	"RequestCrewState", -- () — your player crew, invites and the crew board
	"RequestCrewAction", -- (action: "create"|"invite"|"accept"|"decline"|"leave"|"kick", a, b)

	-- server → client
	"HeistState", -- (state: Types.HeistStatePayload)
	"HeistEvent", -- (kind: string, data: table) — juice triggers: loot grabbed, secured, caught, close call...
	"ShowRecap", -- (recap: Types.RecapPayload)
	"StartMinigame", -- (challengeId: number, kind: "Jailbreak"|"Lockpick"|"Hack"|"SafeCrack", seed: number, options: table)
	"Toast", -- (text: string, color: Color3?)
	"PartyState", -- ({ members?, inParty?, pad? }) — your crew and the quick-match pad you stand on
	"PartyInvite", -- ({ fromUserId, fromName, seconds })
	"Announce", -- (text, color, global: boolean) — rare moments for everyone to see
	"Leaderboard", -- ({ week, entries, lastWeekTop, hideoutOfWeek })
	"HideoutView", -- (snapshot) — another player's Trophy Hall when you visit
	"OpenUI", -- (name: "Shop") — a world kiosk asks the client to open a screen
	"StartChase", -- (heistId, seed) — drive the Getaway Chase (Logic/Chase builds the course)
	"StreakState", -- ({ pot, count, bank } | nil) — your Hot Streak pot after a choice
	"HubEvent", -- (kind: "ParkourStart"|"ParkourDone"|"ParkourCancel", data) — Hub activities
	"TradeState", -- (state | nil) — the open trade window (nil = closed)
	"TradeAsk", -- ({ fromUserId, fromName }) — someone wants to trade with you
	"RaidState", -- (state) — your vault defense, raid log, the target you were offered
	"SeasonState", -- (state) — Heist Pass tiers, story chapters, season board
	"StoryScene", -- ({ chapterId, title, lines, which }) — a story dialogue to play
	"WeeklyState", -- (state) — answer to RequestWeekly
	"CrewState", -- (state) — answer to RequestCrewState (also pushed on changes)
	"ProfileSync", -- (profile: table) — your saved progress: cash, rank, XP, upgrades, gadgets...
}

local Remotes = {}
local cache: { [string]: RemoteEvent } = {}

local folder: Folder
if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		for _, name in NAMES do
			local ev = Instance.new("RemoteEvent")
			ev.Name = name
			ev.Parent = folder
		end
		folder.Parent = ReplicatedStorage
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.get(name: string): RemoteEvent
	local cached = cache[name]
	if cached then
		return cached
	end
	assert(table.find(NAMES, name), "Unknown remote: " .. name)
	local ev = folder:WaitForChild(name) :: RemoteEvent
	cache[name] = ev
	return ev
end

return Remotes
