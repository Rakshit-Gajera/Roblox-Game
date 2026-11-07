--!strict
--[[
	DailyService — the daily loop (prompt §9): reward calendar, streak + shields, contracts with a
	free reroll, first-win bonus, Hot Target of the Day, Mystery Safe and the comeback gift.
	Rules live in Logic/Daily (pure, tested with simulated dates). Server time only.

	Remote: RequestDaily(action, arg)
	  "claim"            claim today's calendar reward
	  "comeback"         claim the welcome-back gift
	  "safe"             open the Mystery Safe (free daily + keys)
	  "reroll", index    reroll one contract (once a day)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Daily = require(Shared.Logic.Daily)
local DailyRoll = require(Shared.Logic.DailyRoll)
local SeededRandom = require(Shared.Util.SeededRandom)
local TimeKeys = require(Shared.Util.TimeKeys)
local Format = require(Shared.Util.Format)
local DailyConfig = require(Shared.Config.Daily)
local Economy = require(Shared.Config.Economy)
local Targets = require(Shared.Config.Targets)
local Net = require(script.Parent.Parent.Net)
local SeasonConfig = require(Shared.Config.Season)

local DailyService = {} :: any
local services: any

local GOOD = Color3.fromRGB(120, 255, 140)
local rng = SeededRandom.new(os.time() + math.random(1, 1e6))

local function profileOf(player: Player): any
	return services.DataService:Get(player)
end

--- Hot Target of the Day: one enabled target, the same in every server.
function DailyService:HotTarget(now: number?): string?
	local ids = {}
	for _, t in Targets.List do
		if t.enabled and not t.eventOnly and not t.season then
			table.insert(ids, t.id)
		end
	end
	return DailyRoll.hotTargetForDay(TimeKeys.dayNumber(now or os.time()), ids)
end

--- Give a reward table ({cash, xp, charges, safeKeys}). Returns a short description.
function DailyService:Grant(player: Player, reward: any, source: string): string
	local p = profileOf(player)
	if not p or not reward then
		return ""
	end
	local parts = {}
	if reward.cash and reward.cash > 0 then
		services.EconomyService:AddCash(player, reward.cash, source, source)
		table.insert(parts, Format.cash(reward.cash))
	end
	if reward.xp and reward.xp > 0 then
		services.ProgressionService:AddXp(player, reward.xp)
		table.insert(parts, reward.xp .. " XP")
	end
	if reward.charges then
		for gadget, n in reward.charges do
			p.bonusCharges[gadget] = (p.bonusCharges[gadget] or 0) + n
			table.insert(parts, string.format("+%d %s charges", n, gadget))
		end
	end
	if reward.safeKeys and reward.safeKeys > 0 then
		p.daily.safeKeys += reward.safeKeys
		table.insert(parts, reward.safeKeys .. " safe key" .. (if reward.safeKeys > 1 then "s" else ""))
	end
	services.DataService:Changed(player)
	return table.concat(parts, " + ")
end

--- New day? Refresh streak/shields/contracts. Toasts for the fun bits.
function DailyService:Refresh(player: Player, quiet: boolean?)
	local p = profileOf(player)
	if not p then
		return
	end
	local now = os.time()
	local ev = Daily.refresh(p.daily, now)
	Daily.ensureContracts(p.daily, now, rng, p.rank)
	if ev.newDay and not quiet then
		services.HeistService:Toast(player, "A new day! Your daily reward is ready (press H).", GOOD)
	end
	if ev.streakSaved then
		services.HeistService:Toast(player, "Your streak shield saved your " .. p.daily.streak .. "-day streak!", GOOD)
	end
	if ev.newDay or ev.comeback then
		services.DataService:Changed(player)
	end
end

--- Heist payout multiplier from the daily systems; uses up the first win if it applies.
function DailyService:HeistBonus(player: Player, targetId: string, success: boolean): (number, { string })
	local p = profileOf(player)
	local mult, notes = 1, {}
	if p and success and Daily.firstWin(p.daily, os.time(), true) then
		mult *= Economy.FirstWinMultiplier
		table.insert(notes, "First win of the day ×" .. Economy.FirstWinMultiplier)
	end
	if success and self:HotTarget() == targetId then
		mult *= Economy.HotTargetMultiplier
		table.insert(notes, "Hot Target ×" .. Economy.HotTargetMultiplier)
	end
	return mult, notes
end

--- Count a heist towards today's contracts; finished contracts pay out right away.
function DailyService:ApplyHeist(player: Player, stats: { [string]: number }): { string }
	local p = profileOf(player)
	if not p then
		return {}
	end
	local done = {}
	for _, c in Daily.applyHeist(p.daily, stats) do
		local got = self:Grant(player, { cash = c.cash, xp = c.xp }, "Contract")
		table.insert(done, c.text .. " → " .. got)
		services.HeistService:Toast(player, "CONTRACT DONE: " .. c.text .. " (" .. got .. ")", GOOD)
		services.SeasonService:AddPassXp(player, SeasonConfig.PassXp.Contract, "Contract")
	end
	services.DataService:Changed(player)
	return done
end

--- Next Up lines for the recap (prompt §3 open-loop rule).
function DailyService:NextUpLines(player: Player): { string }
	local p = profileOf(player)
	if not p then
		return {}
	end
	local now = os.time()
	local lines = {}
	if Daily.canClaim(p.daily, now) then
		table.insert(lines, "🎁 Your daily reward is waiting — press H!")
	else
		local reward, day = Daily.nextReward(p.daily)
		local what = if reward.cash then Format.cash(reward.cash) else "a surprise"
		table.insert(
			lines,
			string.format(
				"Tomorrow: day %d reward (%s) in %s",
				day,
				what,
				TimeKeys.formatDuration(TimeKeys.nextDayReset(now) - now)
			)
		)
	end
	local c = Daily.closestContract(p.daily)
	if c then
		table.insert(lines, string.format("Contract: %s (%d/%d)", c.text, c.progress, c.target))
	end
	local hot = self:HotTarget(now)
	if hot then
		table.insert(lines, "🔥 Hot Target today: " .. Targets.ById[hot].displayName .. " pays ×2")
	end
	if Daily.firstWin(p.daily, now, false) then
		table.insert(lines, "Your first win today pays ×2!")
	end
	return lines
end

-- ── actions ─────────────────────────────────────────────────────────────

function DailyService:Claim(player: Player)
	local p = profileOf(player)
	if not p then
		return
	end
	local reward, day = Daily.claim(p.daily, os.time())
	if not reward then
		return services.HeistService:Toast(player, "Already claimed today — come back tomorrow!")
	end
	local got = self:Grant(player, reward, "Daily")
	services.HeistService:Toast(
		player,
		string.format("DAY %d REWARD: %s! Streak: %d days", day, got, p.daily.streak),
		GOOD
	)
	services.TelemetryService:Funnel(player, "Day1RewardClaimed")
	services.DataService:Changed(player)
end

function DailyService:Comeback(player: Player)
	local p = profileOf(player)
	if not p or not p.daily.comeback then
		return
	end
	p.daily.comeback = false
	local got = self:Grant(player, DailyConfig.ComebackGift, "Comeback")
	services.HeistService:Toast(player, "Welcome back! " .. got, GOOD)
end

function DailyService:OpenSafe(player: Player)
	local p = profileOf(player)
	if not p then
		return
	end
	local prize = Daily.openSafe(p.daily, os.time(), rng)
	if not prize then
		return services.HeistService:Toast(player, "No safe opens left today. Calendar days 5 and 7 give keys!")
	end
	local got = self:Grant(player, prize.reward, "MysterySafe")
	Net.fire(player, "HeistEvent", "SafeOpened", { label = prize.label, got = got })
	services.DataService:Changed(player)
end

function DailyService:Reroll(player: Player, index: number)
	local p = profileOf(player)
	if not p then
		return
	end
	if Daily.reroll(p.daily, os.time(), index, rng, p.rank) then
		services.DataService:Changed(player)
	else
		services.HeistService:Toast(player, "You've used today's free reroll (or that one's done).")
	end
end

function DailyService:Init(s)
	services = s
end

function DailyService:Start()
	services.DataService:OnLoaded(function(player: Player)
		self:Refresh(player, true)
	end)
	Net.on("RequestDaily", { rate = { 6, 2 } }, function(player, action, arg)
		if action == "claim" then
			self:Claim(player)
		elseif action == "comeback" then
			self:Comeback(player)
		elseif action == "safe" then
			self:OpenSafe(player)
		elseif action == "reroll" and typeof(arg) == "number" and arg == math.floor(arg) and arg >= 1 and arg <= 3 then
			self:Reroll(player, arg)
		else
			Net.reject(player, "RequestDaily", "bad action")
		end
	end)
	-- UTC midnight can pass while people play
	task.spawn(function()
		while true do
			task.wait(30)
			for _, player in Players:GetPlayers() do
				task.spawn(function()
					self:Refresh(player, false)
				end)
			end
		end
	end)
end

return DailyService
