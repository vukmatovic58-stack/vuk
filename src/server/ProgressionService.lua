--[[
	ProgressionService - per-player wave and prestige state.

	Server-held only. Nothing here is derived from client input.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local ironholdRoot = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local shared = ironholdRoot and ironholdRoot:WaitForChild("Shared", WAIT_TIMEOUT)
local progressionModule = shared and shared:WaitForChild("Progression", WAIT_TIMEOUT)
if not progressionModule then
	error("[Ironhold] ProgressionService: Shared/Progression is missing", 0)
end
local Progression = require(progressionModule)

local ProgressionService = {}

local config = nil
local data = {}

function ProgressionService.init(gameConfig)
	config = gameConfig
end

function ProgressionService.setup(player)
	data[player.UserId] = {
		Wave = 0,
		BestWave = 0,
		Prestiges = 0,
	}
end

function ProgressionService.teardown(player)
	data[player.UserId] = nil
end

function ProgressionService.getWave(player)
	local entry = data[player.UserId]
	return entry and entry.Wave or 0
end

function ProgressionService.advanceWave(player)
	local entry = data[player.UserId]
	if not entry then
		return 0
	end
	entry.Wave = entry.Wave + 1
	if entry.Wave > entry.BestWave then
		entry.BestWave = entry.Wave
	end
	return entry.Wave
end

function ProgressionService.multiplier(player)
	local entry = data[player.UserId]
	return Progression.prestigeMultiplier(config, entry and entry.Prestiges or 0)
end

function ProgressionService.getSnapshot(player)
	local entry = data[player.UserId]
	if not entry then
		return { Wave = 0, BestWave = 0, Prestiges = 0 }
	end
	return { Wave = entry.Wave, BestWave = entry.BestWave, Prestiges = entry.Prestiges }
end

-- Applies a loaded profile. Values are already validated by PersistenceService.
function ProgressionService.restore(player, progression)
	local entry = data[player.UserId]
	if not entry or type(progression) ~= "table" then
		return
	end
	entry.Wave = math.floor(progression.Wave or 0)
	entry.BestWave = math.floor(progression.BestWave or 0)
	entry.Prestiges = math.floor(progression.Prestiges or 0)
end

function ProgressionService.addPrestige(player)
	local entry = data[player.UserId]
	if not entry then
		return 0
	end
	entry.Prestiges = entry.Prestiges + 1
	entry.Wave = 0
	return entry.Prestiges
end

return ProgressionService
