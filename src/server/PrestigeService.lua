--[[
	PrestigeService - the long-tail reset.

	Prestige clears the plot and the coin balance in exchange for a permanent production
	multiplier. It is destructive by design, so the server re-checks the requirement at
	call time and never trusts the client to say the player qualifies.

	Buildings are cleared WITHOUT a refund: a refund here would let a player convert a
	base back into coins and replay the same progression for free.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WAIT_TIMEOUT = 10

local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end

local services = waitFor(ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT), "Services")
local shared = waitFor(ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT), "Shared")

local EconomyService = require(waitFor(services, "EconomyService"))
local BuildingService = require(waitFor(services, "BuildingService"))
local ProgressionService = require(waitFor(services, "ProgressionService"))
local Progression = require(waitFor(shared, "Progression"))

local PrestigeService = {}

local config = nil
local listeners = {}

function PrestigeService.init(gameConfig)
	config = gameConfig
end

function PrestigeService.onChange(callback)
	table.insert(listeners, callback)
end

local function emit(player)
	for _, callback in ipairs(listeners) do
		task.spawn(callback, player)
	end
end

function PrestigeService.canPrestige(player)
	if not config.Flags.PrestigeEnabled then
		return false, "DISABLED"
	end
	if ProgressionService.getWave(player) < config.Prestige.RequiredWave then
		return false, "WAVE_TOO_LOW"
	end
	return true
end

function PrestigeService.prestige(player)
	local allowed, reason = PrestigeService.canPrestige(player)
	if not allowed then
		return false, reason
	end

	-- Clear first, then grant. If clearing somehow fails we have not already paid out.
	BuildingService.resetPlot(player)
	ProgressionService.addPrestige(player)

	local starting = config.Economy.StartingCoins
	EconomyService.setup(player, starting)

	emit(player)
	print(("[Ironhold] %s prestiged; multiplier now x%.2f."):format(
		player.Name, PrestigeService.multiplier(player)))
	return true
end

function PrestigeService.multiplier(player)
	local snapshot = ProgressionService.getSnapshot(player)
	return Progression.prestigeMultiplier(config, snapshot.Prestiges)
end

return PrestigeService
