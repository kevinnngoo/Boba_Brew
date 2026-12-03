--!strict
-- Token-bucket rate limiter keyed by player (or any key). Clock injected for tests.
local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable({} :: { capacity: number, refill: number, clock: () -> number, buckets: { [any]: { tokens: number, t: number } } }, RateLimiter))

-- capacity = burst size; perSecond = sustained rate.
function RateLimiter.new(capacity: number, perSecond: number, clock: (() -> number)?): RateLimiter
	return setmetatable({ capacity = capacity, refill = perSecond, clock = clock or function()
		return os.clock()
	end, buckets = {} }, RateLimiter)
end

function RateLimiter.allow(self: RateLimiter, key: any): boolean
	local now = self.clock()
	local b = self.buckets[key]
	if not b then
		b = { tokens = self.capacity, t = now }
		self.buckets[key] = b
	end
	b.tokens = math.min(self.capacity, b.tokens + (now - b.t) * self.refill)
	b.t = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

function RateLimiter.forget(self: RateLimiter, key: any)
	self.buckets[key] = nil
end

return RateLimiter
