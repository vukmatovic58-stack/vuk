--[[
	RateLimiter - per-key sliding-window limiter.

	Pure and injectable: the caller supplies "now", so this is deterministic and
	testable without waiting in real time.

	Rate limiting is a layer of defence. It never replaces argument validation.
]]

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(maxRequests, windowSeconds)
	assert(type(maxRequests) == "number" and maxRequests > 0, "maxRequests must be a positive number")
	assert(type(windowSeconds) == "number" and windowSeconds > 0, "windowSeconds must be a positive number")

	local self = setmetatable({}, RateLimiter)
	self.MaxRequests = maxRequests
	self.WindowSeconds = windowSeconds
	self.Hits = {}
	return self
end

function RateLimiter:Allow(key, now)
	if type(key) ~= "string" and type(key) ~= "number" then
		return false
	end
	if type(now) ~= "number" or now ~= now then
		return false
	end

	local hits = self.Hits[key]
	if not hits then
		hits = {}
		self.Hits[key] = hits
	end

	local cutoff = now - self.WindowSeconds
	local kept = {}
	for _, timestamp in ipairs(hits) do
		if timestamp > cutoff then
			kept[#kept + 1] = timestamp
		end
	end

	if #kept >= self.MaxRequests then
		self.Hits[key] = kept
		return false
	end

	kept[#kept + 1] = now
	self.Hits[key] = kept
	return true
end

-- Call on PlayerRemoving so departed players do not accumulate state.
function RateLimiter:Forget(key)
	self.Hits[key] = nil
end

return RateLimiter
