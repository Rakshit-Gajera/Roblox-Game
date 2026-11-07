--!strict
--[[
	HeistService — runs heists from start to recap (prompt §4.1).

	One Heist = one copy of a target's map + its guards + the players in it (1–4).
	Flow: StartHeist → Infiltrate → (Alarm) → everyone escaped / failed → EndHeist → recap.

	It owns per-player "Run" state: bag, hiding, jail, donuts, stats. Other services ask
	HeistService for runs and report events back (guard caught someone, alarm, loot secured).

	TIME: all heist timers use the server's os.clock(). Nothing trusts the client's clock.
	CASH: in M1 cash is kept per server session (and shown on the leaderboard). M3 saves it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bag = require(Shared.Logic.Bag)
local Grading = require(Shared.Logic.Grading)
local Payout = require(Shared.Logic.Payout)
local Scaling = require(Shared.Logic.Scaling)
local SeededRandom = require(Shared.Util.SeededRandom)
local TimeKeys = require(Shared.Util.TimeKeys)
local Format = require(Shared.Util.Format)
local Targets = require(Shared.Config.Targets)
local Cosmetics = require(Shared.Config.Cosmetics)
local HeistConfig = require(Shared.Config.Heist)
local Economy = require(Shared.Config.Economy)
local Modifiers = require(Shared.Config.Modifiers)
local DailyRoll = require(Shared.Logic.DailyRoll)
local Placement = require(Shared.Logic.Placement)
local Progression = require(Shared.Logic.Progression)
local Types = require(Shared.Types)
local Net = require(script.Parent.Parent.Net)

local HeistService = {} :: any
local services: any

export type RunStats = {
	timesCaught: number,
	timesSpotted: number,
	donutsThrown: number,
	bagsThrown: number,
	closeCalls: number,
}

export type Run = {
	player: Player,
	bag: Bag.Bag,
	confiscated: { Bag.BagItem },
	hidden: any?, -- LayoutBuilder.HideSpot
	savedTransparency: { [Instance]: number },
	jailed: boolean,
	jailbreaksUsed: number,
	failed: boolean,
	failReason: string?,
	escaped: boolean,
	escapedAt: number?,
	donuts: number,
	sprinting: boolean,
	lastThrow: number,
	lastDonut: number,
	lastPos: Vector3?,
	lastPosAt: number,
	teleportedAt: number,
	stats: RunStats,
	busy: boolean, -- playing an objective mini-game (stands still)
	disguisedUntil: number?,
	speedMult: number, -- Quick Feet upgrade
	noiseMult: number, -- Soft Shoes upgrade
	assist: number, -- Steady Hands upgrade (0..1)
	gadgets: { { id: string, charges: number } },
	perks: any, -- Logic/Progression.PlayerStats: upgrades + specialty
	objectivesDone: number, -- for the co-op loot split bonus
	withFriends: boolean, -- playing with a Roblox friend → +10% XP
	inJailbreak: boolean,
	gadgetCooldown: { [string]: number },
	trapSlow: number?, -- standing in a raid's sticky floor (RaidService)
	heavyMult: number?, -- pushing a cart / carrying a statue (MuseumService)
}

type Session = {
	heist: any?,
	heistsPlayed: number,
	starting: boolean,
	lastTarget: string,
}

-- The first heist of a brand-new player has no modifier (prompt §11: tuned to be delightful).
local NEUTRAL_MODIFIER = {
	id = "None",
	name = "Calm Night",
	description = "No surprises tonight. Probably.",
	cashMultiplier = 1,
	weight = 0,
	effects = {},
}
-- ...and always pays at least enough for a first upgrade.
local FTUE_MIN_CASH = 200

local heists: { [number]: any } = {}
local sessions: { [Player]: Session } = {}
local usedSlots: { [number]: boolean } = {}
local nextHeistId = 0
local lobbyCf = CFrame.new(0, 203, 0)
local seedRng = Random.new()

-- ── small helpers ───────────────────────────────────────────────────────

local function hrpOf(player: Player): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

local function humanoidOf(player: Player): Humanoid?
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function allocateSlot(): number
	local i = 1
	while usedSlots[i] do
		i += 1
	end
	usedSlots[i] = true
	return i
end

local function newRun(player: Player): Run
	local stats = services.ProgressionService:Stats(player)
	return {
		player = player,
		bag = Bag.new(HeistConfig.Bag.BaseCapacity + stats.bagCapacityBonus),
		perks = stats,
		objectivesDone = 0,
		withFriends = false,
		inJailbreak = false,
		speedMult = stats.speedMult,
		noiseMult = stats.noiseMult,
		assist = stats.assist,
		gadgets = {},
		gadgetCooldown = {},
		confiscated = {},
		hidden = nil,
		savedTransparency = {},
		jailed = false,
		jailbreaksUsed = 0,
		failed = false,
		failReason = nil,
		escaped = false,
		escapedAt = nil,
		donuts = 0,
		sprinting = false,
		lastThrow = 0,
		lastDonut = 0,
		lastPos = nil,
		lastPosAt = 0,
		teleportedAt = 0,
		stats = { timesCaught = 0, timesSpotted = 0, donutsThrown = 0, bagsThrown = 0, closeCalls = 0 },
		busy = false,
		disguisedUntil = nil,
	}
end

local function teleport(run: Run, cf: CFrame)
	local char = run.player.Character
	if char then
		run.teleportedAt = os.clock()
		run.lastPos = nil
		char:PivotTo(cf)
	end
end

function HeistService:Reject(player: Player, what: string, reason: string)
	Net.reject(player, what, reason)
end

function HeistService:Toast(player: Player, text: string, color: Color3?)
	Net.fire(player, "Toast", text, color)
end

--- Send a juice/event message to everyone in the heist.
function HeistService:Event(heist: any, kind: string, data: { [string]: any }?)
	for player in heist.runs do
		Net.fire(player, "HeistEvent", kind, data or {})
	end
end

function HeistService:GetHeistOf(player: Player): any?
	local s = sessions[player]
	return s and s.heist
end

--- The run if this player can act right now (in the heist, not jailed/hidden/escaped/failed).
function HeistService:GetActiveRun(heist: any, player: Player): Run?
	if heist.ended then
		return nil
	end
	local run = heist.runs[player]
	if not run or run.jailed or run.escaped or run.failed or run.hidden or run.busy then
		return nil
	end
	return run
end

function HeistService:ApplySpeed(run: Run)
	local hum = humanoidOf(run.player)
	if not hum then
		return
	end
	if run.hidden or run.escaped or run.busy then
		hum.WalkSpeed = 0
		return
	end
	local base = if run.sprinting and not run.jailed
		then HeistConfig.Movement.SprintSpeed
		else HeistConfig.Movement.WalkSpeed
	hum.WalkSpeed = base
		* (run.heavyMult or 1)
		* (run.trapSlow or 1)
		* run.speedMult
		* Bag.speedMultiplier(run.bag, HeistConfig.Movement.MaxBagSlowdown * run.perks.slowdownMult)
end

-- ── hiding ──────────────────────────────────────────────────────────────

local function setCharacterVisible(run: Run, visible: boolean)
	local char = run.player.Character
	if not char then
		return
	end
	if visible then
		for inst, t in run.savedTransparency do
			if inst.Parent then
				(inst :: any).Transparency = t
			end
		end
		run.savedTransparency = {}
	else
		for _, d in char:GetDescendants() do
			if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal") then
				run.savedTransparency[d] = (d :: any).Transparency;
				(d :: any).Transparency = 1
			end
		end
	end
end

function HeistService:CheckCloseCall(heist: any, run: Run)
	if services.GuardService:TimeToCatch(heist, run) < HeistConfig.Catch.CloseCallSeconds then
		run.stats.closeCalls += 1
		self:Event(heist, "CloseCall", { player = run.player.UserId })
	end
end

function HeistService:Hide(heist: any, run: Run, spot: any)
	local hrp = hrpOf(run.player)
	if not hrp then
		return
	end
	if (hrp.Position - spot.inside.Position).Magnitude > 12 then
		return self:Reject(run.player, "Hide", "too far")
	end
	self:CheckCloseCall(heist, run)
	run.hidden = spot
	spot.occupant = run.player
	spot.prompt.ActionText = "Come out"
	setCharacterVisible(run, false)
	hrp.Anchored = true
	teleport(run, spot.inside)
	self:ApplySpeed(run)
	services.GuardService:OnRunHidden(heist, run, spot.inside.Position)
	self:Event(heist, "Hid", { player = run.player.UserId, kind = spot.kind, pos = spot.inside.Position })
end

function HeistService:Unhide(heist: any, run: Run, moveOut: boolean?)
	local spot = run.hidden
	if not spot then
		return
	end
	run.hidden = nil
	spot.occupant = nil
	spot.prompt.ActionText = "Hide"
	setCharacterVisible(run, true)
	local hrp = hrpOf(run.player)
	if hrp then
		hrp.Anchored = false
	end
	if moveOut ~= false then
		teleport(run, spot.exit)
	end
	self:ApplySpeed(run)
	self:Event(heist, "Unhid", { player = run.player.UserId, pos = spot.exit.Position })
end

-- ── disguises ───────────────────────────────────────────────────────────
-- A janitor vest, cap and mop as extra parts (they show up over any avatar clothing).

local DISGUISE_COLOR = Color3.fromRGB(80, 120, 150)

local function disguisePart(
	parent: Instance,
	attachTo: BasePart,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	shape: Enum.PartType?
)
	local p = Instance.new("Part")
	p.Name = "DisguisePiece"
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.Color = color
	p.Material = Enum.Material.Fabric
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = attachTo.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = attachTo
	weld.Part1 = p
	weld.Parent = p
	p.Parent = parent
end

function HeistService:ApplyDisguise(heist: any, run: Run)
	local char = run.player.Character
	if not char then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	local head = char:FindFirstChild("Head")
	if not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return
	end
	local old = char:FindFirstChild("Disguise")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Disguise"
	folder.Parent = char
	disguisePart(folder, torso, torso.Size * Vector3.new(1.15, 1.05, 1.35), CFrame.new(), DISGUISE_COLOR)
	disguisePart(folder, head, Vector3.new(1.35, 0.45, 1.35), CFrame.new(0, head.Size.Y / 2 + 0.15, 0), DISGUISE_COLOR)
	disguisePart(
		folder,
		head,
		Vector3.new(1.35, 0.12, 0.7),
		CFrame.new(0, head.Size.Y / 2 - 0.02, -0.8),
		Color3.fromRGB(40, 50, 60)
	)
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		disguisePart(folder, hand, Vector3.new(0.2, 5, 0.2), CFrame.new(0, 1, -0.4), Color3.fromRGB(150, 110, 70))
		disguisePart(folder, hand, Vector3.new(1.2, 0.6, 0.6), CFrame.new(0, -1.6, -0.4), Color3.fromRGB(230, 230, 220))
	end
	run.disguisedUntil = os.clock() + HeistConfig.Disguise.Duration
	self:Event(heist, "Disguised", { player = run.player.UserId, seconds = HeistConfig.Disguise.Duration })
end

--- reason: "blown" (ran), "expired", "caught", "ended"
function HeistService:RemoveDisguise(heist: any, run: Run, reason: string)
	if not run.disguisedUntil then
		return
	end
	run.disguisedUntil = nil
	local char = run.player.Character
	local folder = char and char:FindFirstChild("Disguise")
	if folder then
		folder:Destroy()
	end
	if reason ~= "ended" then
		self:Event(heist, "DisguiseOff", { player = run.player.UserId, reason = reason })
	end
end

-- Tiny Thieves modifier: shrink everyone in the heist (and grow them back afterwards).
local function applyScale(run: Run, scale: number)
	local char = run.player.Character
	if char then
		pcall(function()
			char:ScaleTo(scale)
		end)
	end
end

-- ── donuts ──────────────────────────────────────────────────────────────

function HeistService:ThrowDonut(heist: any, run: Run, dir: Vector3)
	local hrp = hrpOf(run.player)
	if not hrp then
		return
	end
	run.donuts -= 1
	run.stats.donutsThrown += 1
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	flatDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else hrp.CFrame.LookVector
	local donut = Instance.new("Part")
	donut.Name = "ThrownDonut"
	donut.Shape = Enum.PartType.Cylinder
	donut.Size = Vector3.new(0.5, 1.6, 1.6)
	donut.Color = Color3.fromRGB(255, 130, 190)
	donut.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 2, 0) + flatDir * 2) * CFrame.Angles(0, 0, math.rad(90))
	donut.CanCollide = true
	donut.Parent = heist.built.fx
	donut:SetNetworkOwner(nil)
	donut.AssemblyLinearVelocity = flatDir * HeistConfig.Donut.ThrowSpeed
		+ Vector3.new(0, HeistConfig.Donut.ThrowUpSpeed + math.clamp(dir.Y, -0.3, 0.8) * 15, 0)
	self:Event(heist, "DonutThrown", { player = run.player.UserId })

	task.spawn(function()
		local started = os.clock()
		task.wait(0.3)
		while donut.Parent and os.clock() - started < 3 and donut.AssemblyLinearVelocity.Magnitude > 2 do
			task.wait(0.1)
		end
		if not donut.Parent or heist.ended then
			return
		end
		donut.Anchored = true
		local lured = services.GuardService:OnDonutLanded(heist, donut)
		self:Event(heist, "DonutLanded", { pos = donut.Position, lured = lured })
		if not lured then
			self:Toast(run.player, "No guard close enough to smell it...")
		end
	end)
	task.delay(HeistConfig.Donut.Lifetime, function()
		if donut.Parent then
			donut:Destroy()
		end
	end)
end

-- ── alarm, jail, escape ─────────────────────────────────────────────────

function HeistService:RaiseAlarm(heist: any, guard: any, source: string?)
	if heist.alarmRaised or heist.ended then
		return
	end
	heist.alarmRaised = true
	heist.phase = "Alarm"
	local driverBonus = 0
	for _, run in heist.runs do
		driverBonus = math.max(driverBonus, run.perks.escapeBonus)
	end
	heist.escapeDeadline = os.clock() + heist.target.escapeTime + driverBonus
	local who = if guard then guard.def.displayName else (source or "Security")
	self:Event(heist, "Alarm", { guard = who, escapeTime = heist.target.escapeTime })
end

local function startJailbreak(self: any, heist: any, run: Run)
	local player = run.player
	run.inJailbreak = true
	services.ObjectiveService:StartChallenge(
		player,
		"Jailbreak",
		Progression.assistOptions("Jailbreak", {
			pins = HeistConfig.Jail.JailbreakPins,
			timeLimit = HeistConfig.Jail.JailbreakTimeLimit,
		}, Progression.minigameAssist("Jailbreak", run.perks)),
		function(ok: boolean, _reason: string)
			run.inJailbreak = false
			if heist.ended or heist.runs[player] ~= run or not run.jailed then
				return
			end
			if ok then
				run.jailbreaksUsed += 1
				run.jailed = false
				local lost = 0
				for _, it in run.confiscated do
					lost += it.value
				end
				run.confiscated = {}
				teleport(run, heist.built.jailExit)
				self:ApplySpeed(run)
				services.GuardService:ForgetRun(heist, run)
				self:Event(heist, "JailbreakSuccess", { player = player.UserId, lost = lost })
				self:RefreshJailPrompt(heist)
			else
				run.failed = true
				run.failReason = "Jailbreak failed"
				self:Event(heist, "JailbreakFailed", { player = player.UserId })
				self:CheckEnd(heist)
			end
		end
	)
end

function HeistService:OnCaught(heist: any, run: Run, guard: any)
	if heist.ended or run.jailed or run.escaped or run.failed then
		return
	end
	if run.hidden then
		self:Unhide(heist, run, false)
	end
	if run.busy then
		services.ObjectiveService:CancelFor(run.player) -- caught mid-lockpick!
		run.busy = false
	end
	self:RemoveDisguise(heist, run, "caught")
	run.stats.timesCaught += 1
	run.sprinting = false
	local items = services.LootService:Confiscate(run)
	local lostValue = 0
	for _, it in items do
		table.insert(run.confiscated, it)
		lostValue += it.value
	end
	run.jailed = true
	teleport(run, heist.built.jailInside)
	self:ApplySpeed(run)
	services.GuardService:ForgetRun(heist, run)

	local canBreakOut = run.jailbreaksUsed < HeistConfig.Jail.JailbreaksPerHeist
	local waitForRescue = self:FreeCount(heist) > 0
	self:Event(heist, "Caught", {
		player = run.player.UserId,
		name = run.player.DisplayName,
		guard = guard.def.displayName,
		lost = lostValue,
		canBreakOut = canBreakOut,
		waitForRescue = waitForRescue,
	})
	self:RefreshJailPrompt(heist)
	if not waitForRescue then
		self:CrewJailCheck(heist)
	end
end

--- How many crew members are still free to act (not jailed, escaped or out).
function HeistService:FreeCount(heist: any): number
	local n = 0
	for _, r in heist.runs do
		if not r.jailed and not r.escaped and not r.failed then
			n += 1
		end
	end
	return n
end

--- Solo, or the whole crew is in jail / gone: each jailed player gets their one Jailbreak,
--- or is out of the heist if they already used it (prompt §4.8).
function HeistService:CrewJailCheck(heist: any)
	if heist.ended or self:FreeCount(heist) > 0 then
		return
	end
	for _, r in heist.runs do
		if r.jailed and not r.failed and not r.inJailbreak then
			if r.jailbreaksUsed < HeistConfig.Jail.JailbreaksPerHeist then
				r.inJailbreak = true -- reserved now; the mini-game starts after a beat
				task.delay(1.6, function()
					if not heist.ended and r.jailed then
						startJailbreak(self, heist, r)
					else
						r.inJailbreak = false
					end
				end)
			else
				r.failed = true
				r.failReason = "Caught twice"
			end
		end
	end
	task.delay(1.5, function()
		self:CheckEnd(heist)
	end)
end

--- The jail's "Break out" prompt is only on while someone is waiting inside (co-op).
function HeistService:RefreshJailPrompt(heist: any)
	local anyJailed = false
	local count = 0
	for _, r in heist.runs do
		count += 1
		if r.jailed and not r.failed then
			anyJailed = true
		end
	end
	heist.built.jailPrompt.Enabled = anyJailed and count > 1 and not heist.ended
end

--- A free teammate held E at the cell: everybody inside walks out, with their bags back.
function HeistService:Rescue(heist: any, rescuerPlayer: Player)
	local rescuer = self:GetActiveRun(heist, rescuerPlayer)
	local hrp = hrpOf(rescuerPlayer)
	if not rescuer or not hrp then
		return
	end
	if (hrp.Position - heist.built.jailPrompt.Parent.Position).Magnitude > 16 then
		return self:Reject(rescuerPlayer, "Rescue", "too far")
	end
	local freed = {}
	for _, r in heist.runs do
		if r.jailed and not r.failed then
			if r.inJailbreak then
				services.ObjectiveService:CancelFor(r.player)
				r.inJailbreak = false
			end
			r.jailed = false
			for _, it in r.confiscated do
				Bag.add(r.bag, it)
			end
			r.confiscated = {}
			teleport(r, heist.built.jailExit * CFrame.new(#freed * 3, 0, 0))
			services.LootService:UpdateBagVisual(r)
			self:ApplySpeed(r)
			services.GuardService:ForgetRun(heist, r)
			table.insert(freed, r.player.DisplayName)
		end
	end
	if #freed > 0 then
		self:Event(heist, "Rescued", { player = rescuerPlayer.UserId, by = rescuerPlayer.DisplayName, names = freed })
		self:RefreshJailPrompt(heist)
	end
end

function HeistService:Escape(heist: any, run: Run)
	local hrp = hrpOf(run.player)
	if not hrp then
		return
	end
	local vanPos = heist.built.vanZone.cframe.Position
	if (hrp.Position - vanPos).Magnitude > 26 then
		return self:Reject(run.player, "Escape", "too far from van")
	end
	self:CheckCloseCall(heist, run)
	services.LootService:SecureRun(heist, run)
	run.escaped = true
	run.escapedAt = os.clock() - heist.startClock
	self:ApplySpeed(run)
	self:Event(heist, "Escaped", { player = run.player.UserId })
	self:CrewJailCheck(heist)
	self:CheckEnd(heist)
end

--- End the heist once nobody is still playing.
function HeistService:CheckEnd(heist: any)
	if heist.ended then
		return
	end
	local anyEscaped, anyPlaying = false, false
	for _, run in heist.runs do
		if run.escaped then
			anyEscaped = true
		elseif not run.failed then
			anyPlaying = true
		end
	end
	if not anyPlaying and not heist.chasing then
		if anyEscaped and services.GetawayService:ShouldChase(heist) then
			-- Getaway Chase (M9): everyone who escaped drives, then the heist ends
			services.GuardService:FreezeAll(heist)
			local drivers = {}
			for player, run in heist.runs do
				if run.escaped and player.Parent then
					table.insert(drivers, player)
				elseif player.Parent then
					self:Toast(player, "Your crew is in a car chase! Hang on...", Color3.fromRGB(255, 220, 90))
				end
			end
			self:Event(heist, "ChaseStarted", {})
			services.GetawayService:Begin(heist, drivers, function()
				heist.chasing = false
				self:EndHeist(heist, true, nil)
			end)
			return
		end
		self:EndHeist(heist, anyEscaped, nil)
	end
end

-- ── start / end ─────────────────────────────────────────────────────────

local function nextUpLines(heist: any, grade: Grading.Grade, success: boolean, best: number?): { string }
	local lines = {}
	local t = heist.target
	if not success then
		table.insert(lines, 'Tip: hide in a locker or box when a guard yells "!"')
	end
	if not grade.ghost then
		table.insert(lines, "★ Ghost — escape without setting off the alarm")
	end
	if not grade.speedy then
		table.insert(lines, "★ Speedy — escape in under " .. TimeKeys.formatClock(t.parTime))
	end
	if not grade.greedy then
		table.insert(lines, "★ Greedy — secure " .. Format.cash(heist.lootTarget) .. " of loot")
	end
	if grade.stars == 3 and best then
		table.insert(lines, "Beat your best time: " .. TimeKeys.formatClock(best))
	end
	local gotSafe = false
	for _, it in heist.secured do
		if it.rarity ~= "Common" and it.rarity ~= "Rare" then
			gotSafe = true
		end
	end
	if not gotSafe then
		table.insert(lines, "Rumour: the shiniest loot hides behind locks — crack the safe or the cases!")
	end
	return lines
end

-- Season reskin (M10): recolour the walls and floors of a layout (the Golden Vault = gold Bank)
local function applyReskin(model: Instance, reskin: any)
	local geometry = model:FindFirstChild("Geometry")
	if not geometry then
		return
	end
	local mat = (Enum.Material :: any)[reskin.material or "Metal"] or Enum.Material.Metal
	for _, d in geometry:GetDescendants() do
		if d:IsA("BasePart") then
			if string.find(d.Name, "Wall") or string.find(d.Name, "Side") or d.Name == "Counter" then
				d.Color = reskin.wall
				d.Material = mat
			elseif string.find(d.Name, "Floor") then
				d.Color = reskin.floor
				d.Material = Enum.Material.Marble
			end
		end
	end
end

--- Can a heist at this target be started right now? (event-only targets: only while their event runs)
local function available(target: any): boolean
	if not target or not target.enabled then
		return false
	end
	if target.eventOnly then
		return services.LiveEventService:IsTargetOpen(target.id)
	end
	if target.raidOnly then
		return false -- raids start only through RaidService (StartGroup with opts.raid)
	end
	if target.season then
		return services.SeasonService:IsActive(target.season)
	end
	return true
end

--- Start a heist. `opts.bigScore` (a Config/Weekly BigScoreDef) turns it into the Weekly Big Score:
--- that week's forced modifier, a bigger payout and its own board.
function HeistService:StartHeist(players: { Player }, targetId: string, opts: { bigScore: any?, raid: any? }?)
	local target = Targets.ById[targetId]
	assert(target and target.enabled, "Target not available: " .. targetId)
	local raid = opts and opts.raid -- Hideout Raid (M11): the defender's vault
	local bigScore = opts and opts.bigScore

	nextHeistId += 1
	local id = nextHeistId
	local slot = allocateSlot()
	local origin = CFrame.new(slot * 1000, 0, 0)
	local seed = SeededRandom.hash(os.time(), id, seedRng:NextInteger(1, 1e9))
	local rng = SeededRandom.new(seed)

	-- First-time experience (prompt §11): a brand-new player's first Corner Shop run is the
	-- gentle, generous one — classic layout, no modifier, no random event, Snooze fast asleep.
	local ftue = false
	if #players == 1 and targetId == "CornerShop" and not bigScore then
		local profile = services.DataService:Get(players[1])
		ftue = profile ~= nil and profile.stats.heists == 0
	end

	-- today's modifier (the same in every server — Logic/DailyRoll)
	local modifier = if ftue
		then NEUTRAL_MODIFIER
		elseif bigScore and Modifiers.ById[bigScore.modifier] then Modifiers.ById[bigScore.modifier]
		else Modifiers.ById[DailyRoll.modifierForDay(
			TimeKeys.dayNumber(os.time()),
			services.LiveOpsService:Config().ModifierOverrides
		)]
	local effects = modifier.effects :: any

	-- party scaling + modifier: Double Trouble doubles guards and loot, Dog Day adds Biscuit
	local scaling = Scaling.forParty(#players, target.guards, effects.guardMult)
	local guardTypes = table.clone(scaling.guardTypes)
	for _ = 1, effects.extraDogs or 0 do
		table.insert(guardTypes, "Biscuit")
	end
	local lootFactor = effects.lootMult or 1
	if lootFactor > 1 then
		scaling.lootMult *= 1.5 -- every loot spot is used, and each is worth more
	end
	local visionMult = scaling.visionMult * (effects.guardVisionMult or 1)

	-- pick a layout variant, then this run's placements (loot, hiding spots, cameras, routes)
	local layoutModule = Shared.Layouts:FindFirstChild(target.layout) :: ModuleScript
	local layout = require(layoutModule) :: any
	local variant = if ftue then layout.Variants[1] else layout.Variants[rng:NextInteger(1, #layout.Variants)]
	if raid then
		-- the defender's lasers, mats, goo and guard posts
		variant = services.RaidService:Fortify(variant, raid)
		for _, g in raid.postGuards or {} do
			table.insert(guardTypes, g)
		end
	end
	if ftue then
		scaling.lootMult *= 1.3
	end
	local resolved =
		Placement.resolve(variant, rng:Fork("placement"), { guardCount = #guardTypes, lootFactor = lootFactor })
	if target.reskin and target.reskin.sign and resolved.signs and resolved.signs[1] then
		resolved.signs = table.clone(resolved.signs) -- don't change the shared layout data
		local first = table.clone(resolved.signs[1])
		first.text = target.reskin.sign
		first.color = target.reskin.wall
		resolved.signs[1] = first
	end
	local built =
		services.LayoutBuilder:Build(resolved, origin, id, target.layout, { slippery = effects.slippery == true })
	if target.reskin then
		applyReskin(built.model, target.reskin)
	end
	-- the crew leader's van paint job (cosmetic)
	local leader = services.DataService:Get(players[1])
	local paint = leader and Cosmetics.ById[leader.equipped.Van or ""]
	if paint and leader.cosmetics[paint.id] then
		for _, d in built.model:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "Body" or d.Name == "Cab") and d:FindFirstAncestor("GetawayVan") then
				d.Color = paint.color
			end
		end
	end

	local heist = {
		id = id,
		slot = slot,
		target = target,
		seed = seed,
		rng = rng,
		scaling = scaling,
		modifier = modifier,
		variantName = resolved.name,
		ftue = ftue,
		bigScore = bigScore,
		raid = raid,
		keycardGuard = resolved.keycardGuard, -- Bank: this guard carries the vault keycard
		keycard = false,
		built = built,
		camerasOffUntil = 0,
		powerOutUntil = 0,
		activeEvent = nil :: string?,
		lockedLoot = {},
		phase = "Infiltrate" :: Types.HeistPhase,
		startClock = os.clock(),
		alarmRaised = false,
		escapeDeadline = nil :: number?,
		ended = false,
		runs = {} :: { [Player]: Run },
		partySize = #players,
		secured = {} :: { Bag.BagItem },
		securedValue = 0,
		spawnedValue = 0,
		lootTarget = 0,
		guards = {},
		worldBags = {},
		lootItems = {},
		acc = { think = 0, zone = 0, noise = 0, state = 0 },
	}
	heists[id] = heist
	print(
		string.format(
			"[Heist] #%d started: %s (%s), modifier %s, %d player(s), slot %d",
			id,
			target.displayName,
			resolved.name,
			modifier.name,
			#players,
			slot
		)
	)

	-- Hot Streak: a solo player chaining heists sees the multiplier they're playing for
	local streakMult: number? = nil
	if #players == 1 then
		local info = services.HotStreakService:Info(players[1])
		if info then
			streakMult = info.nextMult
		end
	end

	-- pity (prompt §4.7): a crew member with a long dry streak gets a guaranteed Rare+
	heist.pity = services.FlexService:PityFor(players)
	services.LootService:SpawnLoot(heist)
	services.GuardService:SpawnGuards(heist, guardTypes, visionMult)
	-- story (M10): The Copycats race you to the loot while their chapter is open
	if not ftue and services.SeasonService:CopycatsFor(players, target.id) then
		services.GuardService:SpawnCopycat(heist)
		heist.storyCopycats = true
	end
	services.CameraService:Spawn(heist)
	services.ObjectiveService:WireHeist(heist)
	services.MuseumService:Setup(heist, resolved) -- lasers, statues, carts (if the layout has any)
	if raid then
		services.RaidService:Setup(heist, resolved)
	end
	services.EventService:Schedule(heist)

	-- wire up interactables
	for _, pickup in built.disguisePickups do
		pickup.prompt.Triggered:Connect(function(player)
			local run = self:GetActiveRun(heist, player)
			if not run or not pickup.part.Parent then
				return
			end
			if run.disguisedUntil then
				return self:Toast(player, "You're already in disguise!")
			end
			pickup.prompt.Enabled = false
			pickup.part.Transparency = 1
			self:ApplyDisguise(heist, run)
		end)
	end
	for _, spot in built.hideSpots do
		spot.prompt.Triggered:Connect(function(player)
			local run = heist.runs[player]
			if not run or heist.ended or run.jailed or run.escaped or run.failed or run.busy then
				return
			end
			if run.hidden == spot then
				self:Unhide(heist, run)
			elseif run.hidden then
				return
			elseif spot.occupant then
				self:Toast(player, "Someone's already in there!")
			else
				self:Hide(heist, run, spot)
			end
		end)
	end
	for _, pickup in built.donutPickups do
		pickup.prompt.Triggered:Connect(function(player)
			local run = self:GetActiveRun(heist, player)
			if not run or not pickup.part.Parent then
				return
			end
			if run.donuts >= HeistConfig.Donut.MaxCarried then
				return self:Toast(player, "Your pockets are full of donuts!")
			end
			run.donuts += 1
			pickup.part:Destroy()
			self:Event(heist, "DonutPickedUp", { player = player.UserId, count = run.donuts })
		end)
	end
	built.jailPrompt.Triggered:Connect(function(player)
		self:Rescue(heist, player)
	end)
	built.vanPrompt.Triggered:Connect(function(player)
		local run = self:GetActiveRun(heist, player)
		if run then
			self:Escape(heist, run)
		end
	end)

	for i, player in players do
		local session = sessions[player]
		if not session then
			continue
		end
		session.starting = false
		session.heist = heist
		session.heistsPlayed += 1
		if not target.raidOnly then
			session.lastTarget = target.id
		end
		services.HubFunService:CancelRun(player)
		local run = newRun(player)
		heist.runs[player] = run
		services.GadgetService:SetupRun(run, services.ProgressionService:Loadout(player))
		teleport(run, built.spawn * CFrame.new((i - 1) * 3, 0, 0))
		if effects.playerScale then
			applyScale(run, effects.playerScale)
		end
		self:ApplySpeed(run)
		services.LootService:UpdateBagVisual(run)
		services.TelemetryService:Funnel(player, "HeistStarted")
	end

	-- playing with Roblox friends gives +10% XP (prompt §5); IsFriendsWith can yield
	if #players > 1 then
		task.spawn(function()
			for a, runA in heist.runs do
				for b in heist.runs do
					if a ~= b and not runA.withFriends then
						local ok, isFriend = pcall(function()
							return a:IsFriendsWithAsync(b.UserId)
						end)
						if ok and isFriend then
							runA.withFriends = true
						end
					end
				end
			end
		end)
	end

	self:Event(heist, "HeistStarted", {
		targetName = if raid
			then "RAID: " .. raid.name .. "'s vault"
			elseif bigScore then "BIG SCORE: " .. bigScore.name
			elseif streakMult then string.format("🔥 HOT STREAK ×%.1f — %s", streakMult, target.displayName)
			else target.displayName,
		variantName = resolved.name,
		blurb = if bigScore then bigScore.blurb else target.blurb,
		lootTarget = heist.lootTarget,
		parTime = target.parTime,
		modifierId = modifier.id,
		modifierName = modifier.name,
		modifierDesc = modifier.description,
		ftue = ftue,
		vanPos = built.vanZone.cframe.Position,
		heistId = id,
	})
	return heist
end

function HeistService:EndHeist(heist: any, success: boolean, reason: string?)
	if heist.ended then
		return
	end
	heist.ended = true
	print(
		string.format(
			"[Heist] #%d ended — %s (%s)",
			heist.id,
			if success then "escaped" else "failed",
			tostring(reason)
		)
	)
	heist.phase = "Ended"
	services.GuardService:FreezeAll(heist)

	-- the heist's time is the latest escape (or now if it failed)
	local elapsed = os.clock() - heist.startClock
	if success then
		local latest = 0
		for _, run in heist.runs do
			if run.escapedAt then
				latest = math.max(latest, run.escapedAt)
			end
		end
		elapsed = latest
	end

	local totals = { timesCaught = 0, timesSpotted = 0, donutsThrown = 0, bagsThrown = 0, closeCalls = 0 }
	local failReason = reason
	for _, run in heist.runs do
		for k, v in run.stats do
			(totals :: any)[k] += v
		end
		if run.failReason and not failReason then
			failReason = run.failReason
		end
	end

	local stats = {
		escaped = success,
		alarmRaised = heist.alarmRaised,
		elapsed = elapsed,
		parTime = heist.target.parTime,
		securedValue = heist.securedValue,
		lootTarget = heist.lootTarget,
		timesCaught = totals.timesCaught,
		closeCalls = totals.closeCalls,
	}
	local grade = Grading.grade(stats)
	local funny = Grading.funnyStat({
		escaped = stats.escaped,
		alarmRaised = stats.alarmRaised,
		elapsed = stats.elapsed,
		parTime = stats.parTime,
		securedValue = stats.securedValue,
		lootTarget = stats.lootTarget,
		timesCaught = stats.timesCaught,
		closeCalls = stats.closeCalls,
		timesSpotted = totals.timesSpotted,
		donutsThrown = totals.donutsThrown,
		bagsThrown = totals.bagsThrown,
	})
	local base = heist.securedValue * (if success then 1 else Economy.FailedHeistSecuredPayoutRatio)
	-- today's modifier pays its cash bonus; Speed Run adds a bonus for the Speedy star
	local effects = heist.modifier.effects :: any
	local modifierMult = heist.modifier.cashMultiplier
	if effects.speedyBonus and grade.speedy then
		modifierMult *= 1 + effects.speedyBonus
	end
	-- each player's payout: shared factors + their own Infamy and target Mastery bonus
	local function payoutFor(player: Player): any
		if heist.raid then
			-- raids pay exactly what you got out (no multipliers: it's someone's overflow)
			local total = if success
				then heist.securedValue
				else math.floor(heist.securedValue * Economy.FailedHeistSecuredPayoutRatio)
			return { total = total, factors = { { label = "Raid on " .. heist.raid.name, mult = 1 } } }
		end
		local result = Payout.compute({
			baseLoot = base,
			targetMultiplier = heist.target.cashMultiplier,
			modifierMultiplier = modifierMult,
			partySize = heist.partySize,
			stars = grade.stars,
			infamy = services.ProgressionService:Infamy(player),
			-- first win of the day ×2, Hot Target ×2 (DailyService uses up the first win here)
			dailyBonus = (services.DailyService:HeistBonus(player, heist.target.id, success)),
		})
		local mastery = services.ProgressionService:MasteryBonus(player, heist.target.id)
		if mastery > 0 then
			result.total = math.floor(result.total * (1 + mastery) + 0.5)
			table.insert(result.factors, { label = "Mastery", mult = 1 + mastery })
		end
		local chase = heist.chaseResults and heist.chaseResults[player]
		if chase and chase.mult ~= 1 then
			result.total = math.floor(result.total * chase.mult + 0.5)
			table.insert(result.factors, {
				label = string.format("Getaway (%d bags, %d crashes)", chase.bags, chase.crashes),
				mult = chase.mult,
			})
		end
		if heist.bigScore then
			result.total = math.floor(result.total * heist.bigScore.cashMultiplier + 0.5)
			table.insert(result.factors, { label = "Big Score", mult = heist.bigScore.cashMultiplier })
		end
		-- live boosts (LiveOps events, weekends)
		local boosts = services.LiveOpsService:Boosts()
		if boosts.cash ~= 1 then
			result.total = math.floor(result.total * boosts.cash + 0.5)
			table.insert(result.factors, { label = "Event boost", mult = boosts.cash })
		end
		-- collection sets and Roblox group membership (FlexService)
		for _, factor in services.FlexService:CashFactors(player) do
			result.total = math.floor(result.total * factor.mult + 0.5)
			table.insert(result.factors, factor)
		end
		return result
	end

	local items = {}
	for _, it in heist.secured do
		table.insert(items, { name = it.name, rarity = it.rarity, value = it.value })
	end
	table.sort(items, function(a, b)
		return a.value > b.value
	end)

	for player, run in heist.runs do
		local session = sessions[player]
		services.ObjectiveService:CancelFor(player)
		run.busy = false
		if run.hidden then
			self:Unhide(heist, run, false)
		end
		self:RemoveDisguise(heist, run, "ended")
		if effects.playerScale then
			applyScale(run, 1)
		end
		local hrp = hrpOf(player)
		if hrp then
			hrp.Anchored = false
		end
		run.sprinting = false
		if not session then
			continue
		end
		session.heist = nil
		local payout = payoutFor(player)
		local share = math.floor(payout.total / math.max(heist.partySize, 1))
		if heist.partySize > 1 and run.objectivesDone > 0 then
			local bonus = math.min(0.25, 0.05 * run.objectivesDone)
			share = math.floor(share * (1 + bonus) + 0.5)
			table.insert(payout.factors, { label = "Objectives", mult = 1 + bonus })
		end
		if heist.ftue and share < FTUE_MIN_CASH then
			table.insert(payout.factors, { label = "Welcome bonus", mult = 1 })
			share = FTUE_MIN_CASH
		end
		local streakInfo, streakLost = nil, nil
		local totalCash
		if success and run.escaped and services.HotStreakService:Eligible(heist) then
			streakInfo = services.HotStreakService:AddEscape(player, share, heist.target.id)
			totalCash = services.EconomyService:GetCash(player)
		else
			if not run.escaped then
				streakLost = services.HotStreakService:Fail(player)
			end
			totalCash = services.EconomyService:AddCash(player, share, "Gameplay", "Heist_" .. heist.target.id)
		end
		services.HubLifeService:HeistNews(player, heist.target.displayName, success, share)
		services.PetService:AfterHeist(player, run.escaped)

		local profile = services.DataService:Get(player)
		local mastery = profile and profile.mastery[heist.target.id]
		local prevBest = if mastery then mastery.bestTime else nil
		local isPB = success and (prevBest == nil or elapsed < prevBest)
		local progress = services.ProgressionService:AwardHeist(player, {
			targetId = heist.target.id,
			escaped = success,
			stars = grade.stars,
			starFlags = { ghost = grade.ghost, speedy = grade.speedy, greedy = grade.greedy },
			cash = share,
			elapsed = elapsed,
			timesCaught = run.stats.timesCaught,
			closeCalls = run.stats.closeCalls,
			lootSecured = heist.securedValue,
			withFriends = run.withFriends,
			crewHeist = heist.partySize > 1,
		})
		local best = if progress then progress.bestTime else nil

		-- flex: Loot Catalog, sets, pity, rare-loot announcements, mastery titles, weekly board
		local allIds = {}
		local gotRare = false
		for _, it in heist.secured do
			table.insert(allIds, it.id)
			if it.rarity ~= "Common" then
				gotRare = true
			end
		end
		services.FlexService:AfterHeist(player, {
			items = allIds,
			gotRare = gotRare,
			targetName = heist.target.displayName,
			masteryTierUp = progress ~= nil and progress.mastery.tierUp,
			masteryTierName = progress and progress.mastery.tierName,
		})
		services.LeaderboardService:AddLoot(player, heist.securedValue)
		services.CrewService:AddLoot(player, heist.securedValue)
		if heist.bigScore then
			services.WeeklyService:RecordBigScore(player, heist.securedValue, success)
		end

		-- daily loop: Rare+ loot becomes trophies; the heist counts towards contracts
		local rareIds = {}
		for _, it in heist.secured do
			if it.rarity ~= "Common" then
				table.insert(rareIds, it.id)
			end
		end
		services.HideoutService:AddTrophies(player, rareIds)
		local heistStats = {
			escapes = if success then 1 else 0,
			stars = grade.stars,
			ghost = if grade.ghost then 1 else 0,
			loot = heist.securedValue,
			rares = #rareIds,
			objectives = run.objectivesDone,
			donuts = run.stats.donutsThrown,
			untouchable = if success and run.stats.timesCaught == 0 then 1 else 0,
			crewHeists = if success and heist.partySize > 1 then 1 else 0,
			-- weekly-only stats (M8)
			bigScore = if success and heist.bigScore then 1 else 0,
			bankEscapes = if success and heist.target.id == "Bank" then 1 else 0,
			liveEvents = if heist.target.eventOnly and not heist.target.raidOnly then 1 else 0,
			-- story-only stats (M10)
			perfect = if success and grade.stars == 3 then 1 else 0,
			chaseClean = if success
					and heist.chaseResults
					and heist.chaseResults[player]
					and heist.chaseResults[player].crashes == 0
				then 1
				else 0,
		}
		services.DailyService:ApplyHeist(player, heistStats)
		services.WeeklyService:Apply(player, heistStats)
		services.SeasonService:ApplyHeist(player, heistStats, heist.target.id, heist.securedValue)

		-- Next Up (open-loop rule): what's waiting, most important first, then missing stars
		local nextUp = {}
		local function add(lines: { string })
			for _, line in lines do
				table.insert(nextUp, line)
			end
		end
		add(services.ProgressionService:NextUpLines(player, heist.target.id))
		add(services.DailyService:NextUpLines(player))
		add(services.CrewJobService:NextUpLines(player))
		add(services.HideoutService:NextUpLines(player))
		add(nextUpLines(heist, grade, success, best))
		while #nextUp > 8 do
			table.remove(nextUp)
		end

		local recap: Types.RecapPayload = {
			targetId = heist.target.id,
			targetName = heist.target.displayName,
			escaped = success,
			failReason = if success then nil else (failReason or "Busted!"),
			elapsed = elapsed,
			parTime = heist.target.parTime,
			stars = { ghost = grade.ghost, speedy = grade.speedy, greedy = grade.greedy },
			starCount = grade.stars,
			tags = grade.tags,
			funnyStat = funny,
			items = items,
			securedValue = heist.securedValue,
			lootTarget = heist.lootTarget,
			payout = share,
			payoutFactors = payout.factors,
			sessionCash = totalCash,
			personalBest = best,
			isPersonalBest = isPB,
			nextUp = nextUp,
			progress = progress,
			streak = streakInfo,
			streakLost = streakLost,
			chase = heist.chaseResults and heist.chaseResults[player],
		}

		teleport(run, lobbyCf)
		local hum = humanoidOf(player)
		if hum then
			hum.WalkSpeed = HeistConfig.Movement.WalkSpeed
		end
		Net.fire(player, "ShowRecap", recap)
		if heist.raid then
			services.RaidService:OnRaidEnd(heist, player, success, run)
		end

		services.TelemetryService:Custom(player, "HeistResult", grade.stars, {
			heist.target.id,
			if success then "escaped" else (failReason or "failed"),
			"party" .. heist.partySize,
		})
		if success then
			services.TelemetryService:Funnel(player, "Escaped")
		end
	end

	heists[heist.id] = nil
	task.delay(1, function()
		heist.built.model:Destroy()
		usedSlots[heist.slot] = nil
	end)
end

-- ── per-frame work ──────────────────────────────────────────────────────

local function noiseTick(self: any, heist: any, _dt: number)
	local now = os.clock()
	for _, run: Run in heist.runs do
		if run.hidden or run.jailed or run.escaped or run.failed then
			run.lastPos = nil
			continue
		end
		local hrp = hrpOf(run.player)
		if not hrp then
			continue
		end
		local vel = hrp.AssemblyLinearVelocity
		local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local moving = speed > 3
		local radius = 0
		if moving then
			radius = if run.sprinting then HeistConfig.Noise.SprintRadius else HeistConfig.Noise.WalkRadius
			if Bag.fill(run.bag) >= HeistConfig.Noise.HeavyBagRatio then
				radius += HeistConfig.Noise.HeavyBagExtraRadius
			end
			radius *= run.noiseMult
		end
		-- disguises: running blows your cover; they also wear off
		if run.disguisedUntil then
			if moving and run.sprinting then
				self:RemoveDisguise(heist, run, "blown")
			elseif now >= run.disguisedUntil then
				self:RemoveDisguise(heist, run, "expired")
			end
		end
		if radius > 0 then
			services.GuardService:OnNoise(heist, hrp.Position, radius)
			self:Event(heist, "Noise", { pos = hrp.Position, radius = radius, player = run.player.UserId })
		end

		-- Anti-cheat: log impossible movement speed (we only log in M1; no punishment).
		local pos = hrp.Position
		if run.lastPos and now - run.teleportedAt > 1 then
			local moved = Vector3.new(pos.X - run.lastPos.X, 0, pos.Z - run.lastPos.Z).Magnitude
			local maxAllowed = (HeistConfig.Movement.SprintSpeed * HeistConfig.AntiCheat.MaxSpeedTolerance + 4)
				* (now - run.lastPosAt)
			if moved > maxAllowed and moved > 8 then
				Net.reject(
					run.player,
					"Movement",
					string.format("moved %.1f studs in %.2fs", moved, now - run.lastPosAt)
				)
			end
		end
		run.lastPos = pos
		run.lastPosAt = now
	end
end

local function pushState(heist: any)
	local now = os.clock()
	local crewIds = {}
	for p in heist.runs do
		table.insert(crewIds, p.UserId)
	end
	for player, run: Run in heist.runs do
		local payload: Types.HeistStatePayload = {
			heistId = heist.id,
			targetName = heist.target.displayName,
			phase = heist.phase,
			elapsed = now - heist.startClock,
			parTime = heist.target.parTime,
			escapeRemaining = if heist.escapeDeadline then math.max(0, heist.escapeDeadline - now) else nil,
			securedValue = heist.securedValue,
			lootTarget = heist.lootTarget,
			bagValue = run.bag.value,
			bagWeight = run.bag.weight,
			bagCapacity = run.bag.capacity,
			donuts = run.donuts,
			jailed = run.jailed,
			hidden = run.hidden ~= nil,
			modifierName = heist.modifier.name,
			modifierDesc = heist.modifier.description,
			camerasOff = if heist.camerasOffUntil > now and #(heist.cameras or {}) > 0
				then heist.camerasOffUntil - now
				else nil,
			disguise = if run.disguisedUntil then math.max(0, run.disguisedUntil - now) else nil,
			busy = run.busy,
			gadgets = services.GadgetService:Describe(run),
			crew = crewIds,
		}
		Net.fire(player, "HeistState", payload)
	end
end

function HeistService:Step(dt: number)
	for _, heist in heists do
		if heist.ended or heist.chasing then
			continue
		end
		local acc = heist.acc
		acc.think += dt
		acc.zone += dt
		acc.noise += dt
		acc.state += dt

		if acc.think >= services.GuardService.THINK_DT then
			local stepDt = acc.think
			acc.think = 0
			services.GuardService:Step(heist)
			services.CameraService:Step(heist, stepDt)
			services.EventService:Step(heist)
		end
		-- every frame, so pushed carts and carried statues move smoothly
		services.MuseumService:Step(heist)
		services.RaidService:Step(heist)
		if heist.ended then
			continue
		end
		if acc.zone >= 0.2 then
			acc.zone = 0
			services.LootService:ZoneTick(heist)
		end
		if acc.noise >= HeistConfig.Noise.TickInterval then
			noiseTick(self, heist, acc.noise)
			acc.noise = 0
		end
		if acc.state >= 0.5 then
			acc.state = 0
			pushState(heist)
		end
		if heist.escapeDeadline and os.clock() >= heist.escapeDeadline then
			local anyEscaped = false
			for _, run in heist.runs do
				if run.escaped then
					anyEscaped = true
				elseif not run.failed then
					run.failed = true
					run.failReason = "The cops showed up!"
				end
			end
			self:EndHeist(heist, anyEscaped, "The cops showed up!")
		end
	end
end

-- ── players ─────────────────────────────────────────────────────────────

local function placeCharacter(player: Player)
	local session = sessions[player]
	local heist = session and session.heist
	local run = heist and heist.runs[player]
	if heist and run then
		if run.hidden then
			-- respawned while hidden: free the spot without moving
			local spot = run.hidden
			spot.occupant = nil
			spot.prompt.ActionText = "Hide"
			run.hidden = nil
			run.savedTransparency = {}
		end
		-- a fresh character has no disguise parts and normal size
		run.disguisedUntil = nil
		if run.busy then
			services.ObjectiveService:CancelFor(player)
			run.busy = false
		end
		if run.jailed then
			teleport(run, heist.built.jailInside)
		else
			teleport(run, heist.built.spawn)
		end
		run.sprinting = false
		local scale = (heist.modifier.effects :: any).playerScale
		if scale then
			applyScale(run, scale)
		end
		HeistService:ApplySpeed(run)
		services.LootService:UpdateBagVisual(run)
	else
		local char = player.Character
		if char then
			char:PivotTo(lobbyCf)
		end
	end
end

local function requestStart(player: Player, delaySeconds: number, targetId: string?)
	local session = sessions[player]
	if not session or session.heist or session.starting then
		return
	end
	session.starting = true
	services.HotStreakService:Bank(player)
	local chosen = targetId or session.lastTarget
	task.delay(delaySeconds, function()
		-- wait (briefly) for saved data so upgrades and loadout apply from the first heist
		local waitStart = os.clock()
		while not services.DataService:IsLoaded(player) and os.clock() - waitStart < 15 and player.Parent do
			task.wait(0.2)
		end
		local target = Targets.ById[chosen]
		if not available(target) or services.ProgressionService:GetRank(player) < target.requiredRank then
			chosen = "CornerShop"
		end
		if sessions[player] == session and not session.heist and player.Parent then
			local ok, err = pcall(function()
				HeistService:StartHeist({ player }, chosen)
			end)
			if not ok then
				session.starting = false
				warn("[HeistService] failed to start heist:", err)
			end
		end
	end)
end

--- The player gives up this heist and goes back to the Hub.
--- Solo: the heist ends now (loot already in the van still pays) and the recap shows.
--- Co-op: they drop out (their bag is lost) and the crew carries on.
function HeistService:LeaveHeist(player: Player)
	local session = sessions[player]
	local heist = session and session.heist
	if not session or not heist or heist.ended then
		return
	end
	local run = heist.runs[player]
	if not run then
		return
	end
	local others = 0
	for p in heist.runs do
		if p ~= player then
			others += 1
		end
	end
	if others == 0 then
		run.failed = true
		run.failReason = "You left the heist"
		self:EndHeist(heist, false, "You left the heist")
		return
	end
	services.ObjectiveService:CancelFor(player)
	run.busy = false
	run.inJailbreak = false
	if run.hidden then
		self:Unhide(heist, run, false)
	end
	self:RemoveDisguise(heist, run, "ended")
	if (heist.modifier.effects :: any).playerScale then
		applyScale(run, 1)
	end
	services.LootService:Confiscate(run)
	heist.runs[player] = nil
	services.GuardService:ForgetRun(heist, run)
	session.heist = nil
	local hrp = hrpOf(player)
	if hrp then
		hrp.Anchored = false
	end
	teleport(run, lobbyCf)
	local hum = humanoidOf(player)
	if hum then
		hum.WalkSpeed = HeistConfig.Movement.WalkSpeed
	end
	Net.fire(player, "HeistEvent", "YouLeft", {})
	self:Toast(player, "You left the heist. Your crew carries on!")
	self:Event(heist, "LeftHeist", { name = player.DisplayName })
	self:RefreshJailPrompt(heist)
	self:CrewJailCheck(heist)
	self:CheckEnd(heist)
end

--- A player used a van in the Hub.
function HeistService:StartFromHub(player: Player, targetId: string)
	local target = Targets.ById[targetId]
	if not available(target) then
		if target and target.season then
			return self:Toast(player, target.displayName .. " is only open during its season.")
		end
		return
	end
	if services.ProgressionService:GetRank(player) < target.requiredRank then
		return self:Toast(player, string.format("%s unlocks at rank %d.", target.displayName, target.requiredRank))
	end
	if not services.PartyService:IsLeader(player) then
		return self:Toast(player, "Your party leader picks the heist.")
	end
	local members = services.PartyService:Members(player)
	for _, m in members do
		self:Toast(m, "Heading to the " .. target.displayName .. "...", Color3.fromRGB(255, 220, 90))
	end
	self:StartGroup(members, target.id)
end

--- Is this player in the Hub and free to start a heist?
function HeistService:IsFree(player: Player): boolean
	local s = sessions[player]
	return s ~= nil and s.heist == nil and not s.starting and services.DataService:IsLoaded(player)
end

--- Start one heist for a group (party or quick-match pad). Skips anyone busy or under-ranked.
function HeistService:StartGroup(
	players: { Player },
	targetId: string,
	opts: { bigScore: any?, keepStreak: boolean?, raid: any? }?
)
	local target = Targets.ById[targetId]
	local isRaid = opts ~= nil and opts.raid ~= nil and target ~= nil and target.raidOnly == true
	if not available(target) and not isRaid then
		return
	end
	local group = {}
	for _, p in players do
		if not (opts and opts.keepStreak) then
			services.HotStreakService:Bank(p)
		end
		if self:IsFree(p) then
			if services.ProgressionService:GetRank(p) >= target.requiredRank then
				table.insert(group, p)
			else
				self:Toast(
					p,
					string.format(
						"%s needs rank %d — you'll sit this one out.",
						target.displayName,
						target.requiredRank
					)
				)
			end
		end
	end
	if #group == 0 then
		return
	end
	for _, p in group do
		(sessions[p] :: Session).starting = true
	end
	task.delay(0.8, function()
		local ready = {}
		for _, p in group do
			local s = sessions[p]
			if p.Parent and s and not s.heist then
				table.insert(ready, p)
			end
		end
		if #ready == 0 then
			return
		end
		local ok, err = pcall(function()
			self:StartHeist(ready, targetId, opts)
		end)
		if not ok then
			for _, p in ready do
				local s = sessions[p]
				if s then
					s.starting = false
				end
			end
			warn("[HeistService] failed to start group heist:", err)
		end
	end)
end

local function onPlayerAdded(player: Player)
	-- PlayerAdded and the "players already here" loop can both fire for the same player at startup
	if sessions[player] then
		return
	end
	local session: Session = {
		heist = nil,
		heistsPlayed = 0,
		starting = false,
		lastTarget = "CornerShop",
	}
	sessions[player] = session

	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("HumanoidRootPart", 10)
		task.defer(placeCharacter, player)
	end)
	if player.Character then
		task.defer(placeCharacter, player)
	end

	-- First-time experience: brand-new players go straight into the Corner Shop (in a heist within
	-- seconds, prompt §11). Returning players spawn in the Hub and pick a van.
	task.spawn(function()
		local started = os.clock()
		while not services.DataService:IsLoaded(player) and os.clock() - started < 15 and player.Parent do
			task.wait(0.2)
		end
		local profile = services.DataService:Get(player)
		local skipInStudio = HeistConfig.StudioStartInHub and RunService:IsStudio()
		if player.Parent and not skipInStudio and (not profile or profile.stats.heists == 0) then
			requestStart(player, HeistConfig.AutoStartDelay, "CornerShop")
		end
	end)
end

local function onPlayerRemoving(player: Player)
	local session = sessions[player]
	sessions[player] = nil
	local heist = session and session.heist
	if heist and not heist.ended then
		local run = heist.runs[player]
		if run and run.hidden then
			run.hidden.occupant = nil
			run.hidden.prompt.ActionText = "Hide"
		end
		heist.runs[player] = nil
		services.GuardService:ForgetRun(heist, run)
		if next(heist.runs) == nil then
			heist.ended = true
			heists[heist.id] = nil
			heist.built.model:Destroy()
			usedSlots[heist.slot] = nil
		else
			HeistService:RefreshJailPrompt(heist)
			HeistService:CrewJailCheck(heist) -- the jailed crew may now be on their own
			HeistService:CheckEnd(heist)
		end
	end
end

-- ── remotes ─────────────────────────────────────────────────────────────

local function activeRunFor(player: Player): (any?, Run?)
	local heist = HeistService:GetHeistOf(player)
	if not heist then
		return nil, nil
	end
	return heist, HeistService:GetActiveRun(heist, player)
end

function HeistService:Init(s)
	services = s
end

function HeistService:Start()
	Net.init()
	lobbyCf = services.HubService:SpawnCFrame()

	Net.on("RequestSprint", { rate = { 12, 6 } }, function(player, isSprinting)
		if typeof(isSprinting) ~= "boolean" then
			return Net.reject(player, "RequestSprint", "not a boolean")
		end
		local heist = self:GetHeistOf(player)
		local run = heist and heist.runs[player]
		if run then
			run.sprinting = isSprinting
			self:ApplySpeed(run)
		end
	end)

	Net.on("RequestThrowBag", { rate = { 4, 2 } }, function(player, direction)
		local dir = Net.unitVector(direction)
		if not dir then
			return Net.reject(player, "RequestThrowBag", "bad direction")
		end
		local heist, run = activeRunFor(player)
		if not heist or not run then
			return
		end
		local now = os.clock()
		if now - run.lastThrow < HeistConfig.Bag.ThrowCooldown then
			return Net.reject(player, "RequestThrowBag", "cooldown")
		end
		run.lastThrow = now
		services.LootService:ReleaseBag(heist, run, dir)
	end)

	Net.on("RequestDropBag", { rate = { 4, 2 } }, function(player)
		local heist, run = activeRunFor(player)
		if heist and run then
			services.LootService:ReleaseBag(heist, run, nil)
		end
	end)

	Net.on("RequestThrowDonut", { rate = { 4, 2 } }, function(player, direction)
		local dir = Net.unitVector(direction)
		if not dir then
			return Net.reject(player, "RequestThrowDonut", "bad direction")
		end
		local heist, run = activeRunFor(player)
		if not heist or not run then
			return
		end
		if run.donuts <= 0 then
			return self:Toast(player, "No donuts! Find one in the shop.")
		end
		local now = os.clock()
		if now - run.lastDonut < 1 then
			return Net.reject(player, "RequestThrowDonut", "cooldown")
		end
		run.lastDonut = now
		self:ThrowDonut(heist, run, dir)
	end)

	Net.on("RequestLeaveHeist", { rate = { 2, 0.5 } }, function(player)
		self:LeaveHeist(player)
	end)

	Net.on("RequestPing", { rate = { 2, 1 } }, function(player, pos)
		if typeof(pos) ~= "Vector3" or pos.Magnitude ~= pos.Magnitude then
			return Net.reject(player, "RequestPing", "bad position")
		end
		local heist = self:GetHeistOf(player)
		if not heist or heist.ended or not heist.runs[player] then
			return
		end
		if (pos - heist.built.origin.Position).Magnitude > 300 then
			return Net.reject(player, "RequestPing", "too far from the heist")
		end
		self:Event(heist, "Ping", { pos = pos, player = player.UserId, name = player.DisplayName })
	end)

	Net.on("RequestPlayAgain", { rate = { 3, 0.5 } }, function(player, targetId)
		-- the recap lets you pick a target; ranks gate targets from M3 on
		local target = if typeof(targetId) == "string" then Targets.ById[targetId] else nil
		if targetId ~= nil and not available(target) then
			return Net.reject(player, "RequestPlayAgain", "bad target")
		end
		if target and services.ProgressionService:GetRank(player) < target.requiredRank then
			return self:Toast(player, string.format("%s unlocks at rank %d.", target.displayName, target.requiredRank))
		end
		print("[Heist] play again requested by", player.Name, target and target.id or "(same target)")
		if services.PartyService:InParty(player) then
			if not services.PartyService:IsLeader(player) then
				return self:Toast(player, "Waiting for your party leader to start the next job...")
			end
			local session = sessions[player]
			local chosen = if target then target.id else (if session then session.lastTarget else "CornerShop")
			return self:StartGroup(services.PartyService:Members(player), chosen)
		end
		requestStart(player, 0.4, target and target.id)
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end

	RunService.Heartbeat:Connect(function(dt)
		self:Step(dt)
	end)
end

return HeistService
