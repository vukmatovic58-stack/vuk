--[[
	WaveDirector - the Day / Siege / Settle state machine, per player.

	Impossible transitions are rejected: the phase only ever moves
	Day -> Siege -> Settle -> Day. Clients cannot request a transition.

	Failure model: if the Core reaches 0 HP the siege is lost and a fixed share of
	coins is burned. The full "unbanked profit" model from the design doc arrives with
	the banking feature; until then a flat penalty keeps the stake real.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WAIT_TIMEOUT = 10
local FAILURE_PENALTY_RATIO = 0.25
local SIEGE_HARD_LIMIT_MULTIPLIER = 3

local function requireOrFail(container, name)
	local found = container:WaitForChild(name, WAIT_TIMEOUT)
	if not found then
		error("[Ironhold] WaveDirector: missing dependency " .. tostring(name), 0)
	end
	return require(found)
end

local ironholdRoot = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local shared = ironholdRoot and ironholdRoot:WaitForChild("Shared", WAIT_TIMEOUT)
local Progression = requireOrFail(shared, "Progression")

local ironholdServer = ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT)
local services = ironholdServer and ironholdServer:WaitForChild("Services", WAIT_TIMEOUT)
if not services then
	error("[Ironhold] WaveDirector: Services is missing", 0)
end

local EconomyService = requireOrFail(services, "EconomyService")
local PlotService = requireOrFail(services, "PlotService")
local EnemyService = requireOrFail(services, "EnemyService")
local ProgressionService = requireOrFail(services, "ProgressionService")

local WaveDirector = {}

local config = nil
local states = {}
local listeners = {}

function WaveDirector.init(gameConfig)
	config = gameConfig
end

function WaveDirector.onStateChange(callback)
	table.insert(listeners, callback)
end

local function emit(player)
	for _, callback in ipairs(listeners) do
		task.spawn(callback, player)
	end
end

function WaveDirector.setup(player)
	states[player.UserId] = {
		Phase = "Day",
		TimeLeft = config.Waves.DaySeconds,
		Wave = 0,
		CoreHp = config.Economy.CoreMaxHp,
		CoreMaxHp = config.Economy.CoreMaxHp,
		SiegeElapsed = 0,
		Result = nil,
	}
	emit(player)
end

function WaveDirector.teardown(player)
	states[player.UserId] = nil
end

function WaveDirector.getState(player)
	local state = states[player.UserId]
	if not state then
		return { Phase = "Day", TimeLeft = 0, Wave = 0, CoreHp = 0, CoreMaxHp = 1, Result = nil }
	end
	return {
		Phase = state.Phase,
		TimeLeft = math.max(0, math.floor(state.TimeLeft + 0.5)),
		Wave = state.Wave,
		CoreHp = math.max(0, math.floor(state.CoreHp)),
		CoreMaxHp = state.CoreMaxHp,
		Result = state.Result,
	}
end

function WaveDirector.damageCore(player, amount)
	local state = states[player.UserId]
	if not state or state.Phase ~= "Siege" then
		return
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return
	end

	state.CoreHp = state.CoreHp - amount
	emit(player)

	if state.CoreHp <= 0 then
		state.CoreHp = 0
		state.Result = "Lost"
		EnemyService.clear(player)
		local coins = EconomyService.get(player, "Coins")
		EconomyService.spend(player, "Coins", math.floor(coins * FAILURE_PENALTY_RATIO))
		state.Phase = "Settle"
		state.TimeLeft = config.Waves.SettleSeconds
		emit(player)
	end
end

local function beginSiege(player, state)
	state.Wave = ProgressionService.advanceWave(player)
	state.Phase = "Siege"
	state.SiegeElapsed = 0
	state.Result = nil
	state.CoreHp = state.CoreMaxHp

	local plot = PlotService.get(player)
	local spawned = EnemyService.spawnWave(player, state.Wave, plot)
	print(("[Ironhold] %s: wave %d begins (%d enemies)."):format(player.Name, state.Wave, spawned))
	emit(player)
end

local function endSiege(player, state, result)
	state.Result = result
	state.Phase = "Settle"
	state.TimeLeft = config.Waves.SettleSeconds

	if result == "Won" then
		local reward = Progression.waveReward(config, state.Wave)
		EconomyService.earn(player, "Coins", reward)
	end
	EnemyService.clear(player)
	emit(player)
end

function WaveDirector.update(deltaTime)
	if type(deltaTime) ~= "number" or deltaTime ~= deltaTime or deltaTime <= 0 then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local state = states[player.UserId]
		if state then
			state.TimeLeft = state.TimeLeft - deltaTime

			if state.Phase == "Day" then
				if state.TimeLeft <= 0 then
					beginSiege(player, state)
				end
			elseif state.Phase == "Siege" then
				state.SiegeElapsed = state.SiegeElapsed + deltaTime
				if EnemyService.aliveCount(player) == 0 then
					endSiege(player, state, "Won")
				elseif state.SiegeElapsed > config.Waves.SiegeSeconds * SIEGE_HARD_LIMIT_MULTIPLIER then
					-- Safety valve: never let a siege hang forever.
					endSiege(player, state, "Won")
				end
			elseif state.Phase == "Settle" then
				if state.TimeLeft <= 0 then
					state.Phase = "Day"
					state.TimeLeft = config.Waves.DaySeconds
					state.Result = nil
					state.CoreHp = state.CoreMaxHp
					emit(player)
				end
			end
		end
	end
end

return WaveDirector
