--!strict
--[[
	SocialService — playing with friends (most players join because a friend is already here).

	  * When you join a game BY FOLLOWING a Roblox friend (Join on their profile), you both get a
	    Friend Bonus: cash + XP, once per friend per UTC day.
	  * Whenever a Roblox friend joins your server, you get a "👋 your friend is here" toast with a
	    nudge to party up.
	(Co-op itself, parties, crews and the +10% XP with friends live in their own services.)
]]

local Players = game:GetService("Players")

local TimeKeys = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Util.TimeKeys)

local SocialService = {} :: any
local services: any

local BONUS = { cash = 150, xp = 50 }
local FRIEND = Color3.fromRGB(120, 200, 255)

local function friends(a: Player, b: Player): boolean
	local ok, yes = pcall(function()
		return a:IsFriendsWithAsync(b.UserId)
	end)
	return ok and yes == true
end

-- pay the pair once per UTC day (each side remembers the other)
local function payPair(a: Player, b: Player)
	local today = TimeKeys.dayNumber(os.time())
	for _, pair in { { a, b }, { b, a } } do
		local me, friend = pair[1], pair[2]
		local p = services.DataService:Get(me)
		if p and p.social.friendDays[tostring(friend.UserId)] ~= today then
			p.social.friendDays[tostring(friend.UserId)] = today
			local got = services.DailyService:Grant(me, BONUS, "FriendJoin")
			services.HeistService:Toast(
				me,
				string.format("👥 FRIEND BONUS with %s! %s", friend.DisplayName, got),
				FRIEND
			)
			services.DataService:Changed(me)
		end
	end
end

local function onLoaded(player: Player)
	task.wait(4)
	if not player.Parent then
		return
	end
	-- tell friends already here
	for _, other in Players:GetPlayers() do
		if other ~= player and friends(player, other) then
			services.HeistService:Toast(
				other,
				"👋 Your friend " .. player.DisplayName .. " is here! Invite them to your party.",
				FRIEND
			)
			services.HeistService:Toast(
				player,
				"👋 Your friend " .. other.DisplayName .. " is in this server!",
				FRIEND
			)
		end
	end
	-- joined by following a friend?
	local followed = player.FollowUserId
	if followed and followed ~= 0 then
		local host = Players:GetPlayerByUserId(followed)
		if host and services.DataService:IsLoaded(host) and friends(player, host) then
			payPair(player, host)
		end
	end
end

function SocialService:Init(s)
	services = s
end

function SocialService:Start()
	services.DataService:OnLoaded(function(player)
		task.spawn(onLoaded, player)
	end)
end

return SocialService
