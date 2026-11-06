--!strict
--[[
	HotStreakService — bank it or chain it (Logic/HotStreak), M9.

	After a SOLO escape the heist's cash goes into your Hot Streak pot instead of your wallet.
	The recap asks: BANK it (pot × multiplier) or KEEP GOING (straight into another target,
	bigger multiplier). Busted mid-streak → you keep half the pot.
	Anything else you do (Play Again, a Hub van, a quick-match pad) banks it first. The pot is
	saved in your profile, so if you leave the game it's banked when you come back.
	Co-op heists pay out normally (no streak) in this version.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)
local HotStreak = require(Shared.Logic.HotStreak)
local Targets = require(Shared.Config.Targets)
local Net = require(script.Parent.Parent.Net)

local HotStreakService = {} :: any
local services: any

local FIRE = Color3.fromRGB(255, 140, 50)
local AUTO_BANK_SECONDS = 90

local lastTouched: { [Player]: number } = {}

local function profileOf(player: Player): any?
	return services.DataService:Get(player)
end

--- Does this finished heist feed the Hot Streak? (solo, normal targets, not the first heist)
function HotStreakService:Eligible(heist: any): boolean
	return heist.partySize == 1 and not heist.ftue and not heist.bigScore and not heist.target.eventOnly
end

--- Info for the recap card.
function HotStreakService:Info(player: Player): any?
	local p = profileOf(player)
	if not p or p.streak.count == 0 then
		return nil
	end
	local s = p.streak
	return {
		pot = s.pot,
		count = s.count,
		mult = HotStreak.multiplier(s.count),
		bank = HotStreak.bankValue(s),
		nextMult = HotStreak.multiplier(s.count + 1),
		canContinue = HotStreak.canContinue(s),
		failKeep = HotStreak.FailKeep,
	}
end

--- An eligible escape: put the cash in the pot. Returns the recap info.
function HotStreakService:AddEscape(player: Player, cash: number, targetId: string): any?
	local p = profileOf(player)
	if not p then
		return nil
	end
	HotStreak.add(p.streak, cash, targetId)
	lastTouched[player] = os.clock()
	services.DataService:Changed(player)
	return self:Info(player)
end

--- Busted (or gave up) mid-streak: keep half. Returns { kept, lost } or nil if no streak.
function HotStreakService:Fail(player: Player): any?
	local p = profileOf(player)
	if not p or p.streak.count == 0 then
		return nil
	end
	local count = p.streak.count
	local kept, lost = HotStreak.fail(p.streak)
	if kept > 0 then
		services.EconomyService:AddCash(player, kept, "Gameplay", "HotStreakKept")
	end
	services.DataService:Changed(player)
	return { kept = kept, lost = lost, count = count }
end

--- Pay out the pot (if any). Safe to call any time.
function HotStreakService:Bank(player: Player, quiet: boolean?): number
	local p = profileOf(player)
	if not p or p.streak.count == 0 then
		return 0
	end
	local count = p.streak.count
	local value = HotStreak.bank(p.streak)
	lastTouched[player] = nil
	if value > 0 then
		services.EconomyService:AddCash(player, value, "Gameplay", "HotStreakBank")
		if not quiet then
			services.HeistService:Toast(
				player,
				string.format("🔥 Banked %s from a %d-heist Hot Streak!", Format.cash(value), count),
				FIRE
			)
		end
		if count >= 3 then
			services.HubLifeService:News(
				string.format(
					"%s banked a %d-heist Hot Streak worth %s!",
					player.DisplayName,
					count,
					Format.cash(value)
				)
			)
		end
	end
	services.DataService:Changed(player)
	Net.fire(player, "StreakState", nil)
	return value
end

--- Keep going: straight into another (random, unlocked) target with the pot riding along.
function HotStreakService:Continue(player: Player)
	local p = profileOf(player)
	if not p or not HotStreak.canContinue(p.streak) then
		return
	end
	if services.PartyService:InParty(player) then
		services.HeistService:Toast(player, "Hot Streaks are solo only — banking your pot.")
		self:Bank(player)
		return
	end
	local nextId = HotStreak.nextTarget(Targets.List, p.rank, p.streak.lastTarget, function(list)
		return list[math.random(1, #list)]
	end)
	if not nextId then
		self:Bank(player)
		return
	end
	lastTouched[player] = os.clock()
	services.HeistService:Toast(
		player,
		string.format(
			"🔥 HOT STREAK ×%.1f! Next stop: the %s. Don't get caught!",
			HotStreak.multiplier(p.streak.count + 1),
			Targets.ById[nextId].displayName
		),
		FIRE
	)
	services.HeistService:StartGroup({ player }, nextId, { keepStreak = true })
end

function HotStreakService:Init(s)
	services = s
end

function HotStreakService:Start()
	-- a pot left over from last time (left the game mid-streak) is banked on join
	services.DataService:OnLoaded(function(player, p)
		if p.streak and p.streak.count > 0 then
			task.delay(4, function()
				if player.Parent then
					local value = HotStreakService:Bank(player, true)
					if value > 0 then
						services.HeistService:Toast(
							player,
							"Your Hot Streak pot from last time was banked: " .. Format.cash(value),
							FIRE
						)
					end
				end
			end)
		end
	end)
	Net.on("RequestStreak", { rate = { 3, 0.5 } }, function(player, choice)
		if services.HeistService:GetHeistOf(player) then
			return Net.reject(player, "RequestStreak", "in a heist")
		end
		if choice == "bank" then
			HotStreakService:Bank(player)
		elseif choice == "continue" then
			HotStreakService:Continue(player)
		else
			Net.reject(player, "RequestStreak", "bad choice")
		end
	end)
	-- sitting in the Hub with an unbanked pot for a while banks it
	task.spawn(function()
		while true do
			task.wait(15)
			local now = os.clock()
			for player, at in lastTouched do
				if not player.Parent then
					lastTouched[player] = nil
				elseif now - at > AUTO_BANK_SECONDS and not services.HeistService:GetHeistOf(player) then
					HotStreakService:Bank(player)
				end
			end
		end
	end)
end

return HotStreakService
