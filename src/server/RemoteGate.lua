--[[
	RemoteGate - the only place client remotes are connected.

	Applies per-player rate limiting, wraps handlers so one error cannot kill the
	connection, and never lets a handler's failure propagate to the client.

	Rate limiting is a layer of defence. It does not replace argument validation,
	which each service performs on its own inputs.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local ironholdRoot = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local shared = ironholdRoot and ironholdRoot:WaitForChild("Shared", WAIT_TIMEOUT)
local rateLimiterModule = shared and shared:WaitForChild("RateLimiter", WAIT_TIMEOUT)
if not rateLimiterModule then
	error("[Ironhold] RemoteGate: Shared/RateLimiter is missing", 0)
end

local RateLimiter = require(rateLimiterModule)

local RemoteGate = {}

local limiters = {}
local debugEnabled = false

function RemoteGate.init(gameConfig)
	debugEnabled = gameConfig.Debug and true or false
	for remoteName, spec in pairs(gameConfig.Security.RateLimits) do
		limiters[remoteName] = RateLimiter.new(spec.Max, spec.WindowSeconds)
	end
end

function RemoteGate.bind(remote, remoteName, handler)
	if not remote then
		warn("[Ironhold] RemoteGate: remote " .. tostring(remoteName) .. " is missing, not bound.")
		return
	end

	local limiter = limiters[remoteName]

	remote.OnServerEvent:Connect(function(player, ...)
		-- os.clock is monotonic server time, which is what a sliding window needs.
		if limiter and not limiter:Allow(tostring(player.UserId), os.clock()) then
			if debugEnabled then
				warn(("[Ironhold] %s rate-limited for user %d"):format(remoteName, player.UserId))
			end
			return
		end

		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(("[Ironhold] %s handler error for user %d: %s"):format(
				remoteName, player.UserId, tostring(err)))
		end
	end)
end

function RemoteGate.forgetPlayer(player)
	local key = tostring(player.UserId)
	for _, limiter in pairs(limiters) do
		limiter:Forget(key)
	end
end

return RemoteGate
