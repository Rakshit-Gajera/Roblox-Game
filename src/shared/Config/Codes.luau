--!strict
--[[
	Redeemable codes (prompt §10). Codes are case-insensitive. Each player can redeem a code once.
	`expires` is a UTC string. Rewards are cosmetic or soft currency only.
	Redemption is server-side (CodesService, M7).
]]

return {
	{ code = "LOOTLAUNCH", reward = { cash = 500 }, expires = "2027-01-31T23:59:59Z" },
	{ code = "SNOOZE", reward = { cash = 250 }, expires = "2027-03-01T00:00:00Z" },
}
