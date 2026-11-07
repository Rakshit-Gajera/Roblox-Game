--!strict
--[[
	HideoutService — Hideout v1 (prompt §8): Trophy Hall income, room upgrades, Gadget Lab.
	Rules in Logic/Hideout (pure, tested). Time = server os.time only.
	Decorating, visiting and likes arrive in M7.

	Remote: RequestHideout(action, arg)
	  "collect"            take the Trophy Hall earnings
	  "upgrade", roomId    upgrade TrophyHall / GadgetLab / CrewLounge
	  "craft", gadgetId    start crafting bonus charges
	  "collectCrafts"      pick up finished crafts
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hideout = require(Shared.Logic.Hideout)
local HideoutConfig = require(Shared.Config.Hideout)
local Gadgets = require(Shared.Config.Gadgets)
local Format = require(Shared.Util.Format)
local Net = require(script.Parent.Parent.Net)

local HideoutService = {} :: any
local services: any
local GOOD = Color3.fromRGB(120, 255, 140)

local function profileOf(player: Player): any
	return services.DataService:Get(player)
end

--- Rare+ loot you got out becomes trophies (ticks income first so rates stay fair).
function HideoutService:AddTrophies(player: Player, itemIds: { string }): number
	local p = profileOf(player)
	if not p then
		return 0
	end
	Hideout.tick(p.hideout, p.trophies, os.time())
	local added = 0
	for _, id in itemIds do
		if Hideout.addTrophy(p.trophies, id) then
			added += 1
		end
	end
	return added
end

--- Next Up lines: storage fill and finished crafts.
function HideoutService:NextUpLines(player: Player): { string }
	local p = profileOf(player)
	if not p then
		return {}
	end
	local now = os.time()
	Hideout.tick(p.hideout, p.trophies, now)
	local cap = Hideout.capacity(p.hideout, p.trophies)
	local lines = {}
	if cap > 0 then
		table.insert(
			lines,
			string.format(
				"Trophy Hall: %s waiting (%d%% full)",
				Format.cash(math.floor(p.hideout.storage)),
				math.floor(p.hideout.storage / cap * 100)
			)
		)
	end
	for _, c in p.hideout.crafts do
		if now >= c.endsAt then
			table.insert(lines, "Gadget Lab: your " .. c.gadget .. " charges are ready!")
			break
		end
	end
	return lines
end

function HideoutService:Collect(player: Player)
	local p = profileOf(player)
	if not p then
		return
	end
	local amount = Hideout.collect(p.hideout, p.trophies, os.time())
	if amount <= 0 then
		return services.HeistService:Toast(player, "Nothing to collect yet — display Rare+ trophies to earn.")
	end
	services.EconomyService:AddCash(player, amount, "Hideout", "TrophyHall")
	services.HeistService:Toast(player, "Trophy Hall earnings: " .. Format.cash(amount), GOOD)
	-- collecting empties your vault overflow: tell raiders right away (M11)
	task.spawn(function()
		services.RaidService:Publish(player)
	end)
end

function HideoutService:Upgrade(player: Player, room: string)
	local p = profileOf(player)
	if not p or not (HideoutConfig.Rooms :: any)[room] then
		return
	end
	local cost = Hideout.upgradeCost(p.hideout, room)
	if not cost then
		return services.HeistService:Toast(player, "That room is fully upgraded!")
	end
	Hideout.tick(p.hideout, p.trophies, os.time()) -- bank income at the old rate first
	if not services.EconomyService:SpendCash(player, cost, "Hideout", "Room_" .. room) then
		return services.HeistService:Toast(player, "Not enough cash.")
	end
	p.hideout.rooms[room] = (p.hideout.rooms[room] or 1) + 1
	services.HeistService:Toast(player, (HideoutConfig.Rooms :: any)[room].name .. " upgraded!", GOOD)
	services.DataService:Changed(player)
end

function HideoutService:Craft(player: Player, gadget: string)
	local p = profileOf(player)
	local recipe = HideoutConfig.Craft[gadget]
	local def = Gadgets.ById[gadget]
	if not p or not recipe or not def then
		return
	end
	if not p.gadgets[gadget] then
		return services.HeistService:Toast(player, "Unlock the " .. def.name .. " first.")
	end
	if #p.hideout.crafts >= Hideout.slots(p.hideout, "GadgetLab") then
		return services.HeistService:Toast(player, "The Gadget Lab is busy.")
	end
	if not services.EconomyService:SpendCash(player, recipe.cost, "Hideout", "Craft_" .. gadget) then
		return services.HeistService:Toast(player, "Not enough cash.")
	end
	Hideout.startCraft(p.hideout, gadget, def.craftMinutes, os.time())
	services.HeistService:Toast(
		player,
		string.format("Crafting %d %s charges — ready in %d min.", recipe.charges, def.name, def.craftMinutes),
		GOOD
	)
	services.DataService:Changed(player)
end

function HideoutService:CollectCrafts(player: Player)
	local p = profileOf(player)
	if not p then
		return
	end
	local done = Hideout.collectCrafts(p.hideout, os.time())
	for _, c in done do
		p.bonusCharges[c.gadget] = (p.bonusCharges[c.gadget] or 0) + c.charges
		services.HeistService:Toast(
			player,
			string.format("+%d %s charges for your next heists!", c.charges, c.gadget),
			GOOD
		)
	end
	services.DataService:Changed(player)
end

-- ── visits and likes (prompt §8) ────────────────────────────────────────

--- Show another player's Trophy Hall (players in this server).
function HideoutService:Visit(player: Player, userId: number)
	local target = game:GetService("Players"):GetPlayerByUserId(userId)
	local tp = target and profileOf(target)
	if not target or not tp then
		return services.HeistService:Toast(player, "That thief isn't here right now.")
	end
	local shown = {}
	for _, t in Hideout.displayed(tp.hideout, tp.trophies) do
		table.insert(shown, { name = t.name, rarity = t.rarity })
	end
	Net.fire(player, "HideoutView", {
		userId = userId,
		name = target.DisplayName,
		rank = tp.rank,
		title = services.FlexService:TitleText(tp),
		likes = tp.likes,
		trophies = shown,
		rate = Hideout.ratePerHour(tp.hideout, tp.trophies),
	})
end

--- Like someone's hideout (once per hideout per day). Goes through their inbox (prompt §14.5).
function HideoutService:Like(player: Player, userId: number)
	local p = profileOf(player)
	if not p or userId == player.UserId then
		return
	end
	local today = math.floor(os.time() / 86400)
	local key = tostring(userId)
	if p.likesGiven[key] == today then
		return services.HeistService:Toast(player, "You already liked that hideout today.")
	end
	p.likesGiven[key] = today
	services.DataService:SendInbox(userId, { kind = "like", from = player.DisplayName })
	services.HeistService:Toast(player, "❤️ Liked!", GOOD)
	services.DataService:Changed(player)
end

function HideoutService:Init(s)
	services = s
end

function HideoutService:Start()
	-- likes arrive through the inbox; only the owner's own session applies them
	services.DataService:OnInbox("like", function(player: Player, msg: any)
		local p = profileOf(player)
		if p then
			p.likes += 1
			services.LeaderboardService:LikeReceived(player)
			services.HeistService:Toast(player, "❤️ " .. tostring(msg.from) .. " liked your hideout!", GOOD)
			services.DataService:Changed(player)
		end
	end)
	Net.on("RequestHideout", { rate = { 6, 2 } }, function(player, action, arg)
		if action == "collect" then
			self:Collect(player)
		elseif action == "upgrade" and typeof(arg) == "string" then
			self:Upgrade(player, arg)
		elseif action == "craft" and typeof(arg) == "string" then
			self:Craft(player, arg)
		elseif action == "collectCrafts" then
			self:CollectCrafts(player)
		elseif action == "visit" and typeof(arg) == "number" then
			self:Visit(player, arg)
		elseif action == "like" and typeof(arg) == "number" then
			self:Like(player, arg)
		else
			Net.reject(player, "RequestHideout", "bad action")
		end
	end)
end

return HideoutService
