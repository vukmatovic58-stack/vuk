--[[
	LiveService - daily reward with a streak.

	All timing is server-side. The client asks to claim; the server decides whether the
	claim is legal, what the streak is, and how much is paid.

	Streak rules:
	  - first claim ever                     -> streak 1
	  - claimed again within StreakResetSeconds -> streak + 1
	  - otherwise                            -> streak resets to 1
	ClaimIntervalSeconds is the minimum gap between claims, which is shorter than the
	streak window so a slightly-late player does not lose the streak.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local WAIT_TIMEOUT = 10

local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end

local services = waitFor(ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT), "Services")
local EconomyService = require(waitFor(services, "EconomyService"))
local PersistenceService = require(waitFor(services, "PersistenceService"))

local LiveService = {}

local config = nil
local listeners = {}

function LiveService.init(gameConfig)
	config = gameConfig
end

function LiveService.onChange(callback)
	table.insert(listeners, callback)
end

local function emit(player)
	for _, callback in ipairs(listeners) do
		task.spawn(callback, player)
	end
end

function LiveService.getState(player)
	if not config.Flags.DailyEnabled or not config.Daily.Enabled then
		return { Enabled = false, CanClaim = false, Streak = 0, SecondsUntil = 0 }
	end

	local daily = PersistenceService.getDaily(player)
	local now = os.time()
	local elapsed = daily.LastClaimUnix > 0 and (now - daily.LastClaimUnix) or math.huge
	local secondsUntil = math.max(0, config.Daily.ClaimIntervalSeconds - elapsed)

	return {
		Enabled = true,
		CanClaim = elapsed >= config.Daily.ClaimIntervalSeconds,
		Streak = daily.Streak,
		SecondsUntil = math.floor(secondsUntil),
	}
end

function LiveService.claimDaily(player)
	if not config.Flags.DailyEnabled or not config.Daily.Enabled then
		return false, "DISABLED"
	end
	if PersistenceService.isReadOnly(player) then
		return false, "READ_ONLY"
	end

	local daily = PersistenceService.getDaily(player)
	local now = os.time()

	if daily.LastClaimUnix > 0 and now - daily.LastClaimUnix < config.Daily.ClaimIntervalSeconds then
		return false, "TOO_SOON"
	end

	local streak
	if daily.LastClaimUnix > 0 and now - daily.LastClaimUnix <= config.Daily.StreakResetSeconds then
		streak = daily.Streak + 1
	else
		streak = 1
	end

	local bonus = math.min(config.Daily.StreakBonusPerDay * (streak - 1), config.Daily.MaxStreakBonus)
	local total = config.Daily.BaseCoins + bonus

	-- Record the claim before paying, so a failure cannot leave a paid-out but
	-- unrecorded claim that could be repeated.
	PersistenceService.setDaily(player, streak, now)
	local granted = EconomyService.earn(player, "Coins", total)

	emit(player)
	print(("[Ironhold] %s claimed daily reward: %d coins (streak %d)."):format(player.Name, granted, streak))
	return true, granted
end

return LiveService
