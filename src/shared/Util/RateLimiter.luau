--!strict
--[[
	RateLimiter — a token bucket per key (usually a player's UserId).

	Each key holds up to `capacity` tokens and regains `refillPerSecond` tokens per second.
	A request costs 1 token. No token → the request is rejected.

	`now` is passed in (os.clock() on the server) so this stays pure and testable.
]]

local RateLimiter = {}
RateLimiter.__index = RateLimiter

type Bucket = { tokens: number, last: number }

export type RateLimiter = typeof(setmetatable(
	{} :: { capacity: number, refill: number, buckets: { [any]: Bucket } },
	RateLimiter
))

function RateLimiter.new(capacity: number, refillPerSecond: number): RateLimiter
	return setmetatable({ capacity = capacity, refill = refillPerSecond, buckets = {} }, RateLimiter)
end

function RateLimiter.allow(self: RateLimiter, key: any, now: number): boolean
	local b = self.buckets[key]
	if not b then
		b = { tokens = self.capacity, last = now }
		self.buckets[key] = b
	end
	b.tokens = math.min(self.capacity, b.tokens + (now - b.last) * self.refill)
	b.last = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

--- Forget a key (call when a player leaves).
function RateLimiter.clear(self: RateLimiter, key: any)
	self.buckets[key] = nil
end

return RateLimiter
