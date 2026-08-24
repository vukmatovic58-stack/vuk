--[[
	ServerBootstrap - authoritative entry point for every IRONHOLD system.

	Startup order is deliberate and matters:
	    config -> services init -> cross-service wiring -> player lifecycle -> remotes

	Remotes are bound only after every service they touch exists, so a partially
	initialised server can never act on missing state.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WAIT_TIMEOUT = 10
local SYNC_INTERVAL = 0.25

local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end

local root = waitFor(ReplicatedStorage, "Ironhold")
if not root then
	warn("[Ironhold] ServerBootstrap: ReplicatedStorage/Ironhold missing. Server systems not started.")
	return
end

local Config = require(waitFor(waitFor(root, "Config"), "GameConfig"))
local shared = waitFor(root, "Shared")
local remotes = waitFor(root, "Remotes")
local services = waitFor(script, "Services")
local systems = waitFor(script, "Systems")

local Grid = require(waitFor(shared, "Grid"))

local EconomyService = require(waitFor(services, "EconomyService"))
local PlotService = require(waitFor(services, "PlotService"))
local BuildingService = require(waitFor(services, "BuildingService"))
local ProductionService = require(waitFor(services, "ProductionService"))
local ProgressionService = require(waitFor(services, "ProgressionService"))
local EnemyService = require(waitFor(services, "EnemyService"))
local WaveDirector = require(waitFor(services, "WaveDirector"))
local CombatService = require(waitFor(services, "CombatService"))
local PersistenceService = require(waitFor(services, "PersistenceService"))
local PrestigeService = require(waitFor(services, "PrestigeService"))
local TradeService = require(waitFor(services, "TradeService"))
local MonetizationService = require(waitFor(services, "MonetizationService"))
local LiveService = require(waitFor(services, "LiveService"))
local RemoteGate = require(waitFor(systems, "RemoteGate"))

EconomyService.init(Config)
BuildingService.init(Config)
ProductionService.init(Config)
ProgressionService.init(Config)
EnemyService.init(Config)
WaveDirector.init(Config)
CombatService.init(Config)
PersistenceService.init(Config)
PrestigeService.init(Config)
TradeService.init(Config)
MonetizationService.init(Config)
LiveService.init(Config)
RemoteGate.init(Config)

local notifyTrade = waitFor(remotes, "NotifyTrade")

TradeService.setNotifier(function(player, kind, payload)
	if notifyTrade and player.Parent then
		notifyTrade:FireClient(player, kind, payload)
	end
end)

EnemyService.setPlotProvider(function(player)
	return PlotService.get(player)
end)

EnemyService.setAttackHandler(function(player, uid, amount)
	if uid == "core" then
		WaveDirector.damageCore(player, amount)
	else
		BuildingService.damage(player, uid, amount)
	end
end)

local dirty = {}

local function markDirty(player)
	dirty[player.UserId] = true
end

local function buildSnapshot(player)
	local plot = PlotService.get(player)
	local daily = LiveService.getState(player)
	return {
		Currency = EconomyService.getSnapshot(player),
		Buildings = BuildingService.getSnapshot(player),
		Rates = ProductionService.getRates(player),
		Progression = ProgressionService.getSnapshot(player),
		Wave = WaveDirector.getState(player),
		Daily = daily,
		OfflinePending = PersistenceService.getPendingOffline(player),
		Prestige = {
			CanPrestige = select(1, PrestigeService.canPrestige(player)),
			Multiplier = PrestigeService.multiplier(player),
			RequiredWave = Config.Prestige.RequiredWave,
		},
		PlotOrigin = plot and plot.Origin or CFrame.new(),
	}
end

EconomyService.onChange(markDirty)
BuildingService.onChange(markDirty)
WaveDirector.onStateChange(markDirty)
PrestigeService.onChange(markDirty)
LiveService.onChange(markDirty)

local stateSync = waitFor(remotes, "StateSync")

local function onPlayerAdded(player)
	-- Base state first, so the plot and Core exist before a profile is applied on top.
	EconomyService.setup(player, Config.Economy.StartingCoins)
	PlotService.setup(player, Grid)
	BuildingService.setup(player)
	ProductionService.teardown(player)
	ProgressionService.setup(player)
	EnemyService.setup(player)
	CombatService.setup(player)
	WaveDirector.setup(player)

	-- Loads currency, progression and buildings, or joins read-only if the profile
	-- cannot be trusted. Never overwrites stored data with defaults.
	PersistenceService.setup(player)

	markDirty(player)
	print(("[Ironhold] %s joined (%s)."):format(
		player.Name, PersistenceService.isReadOnly(player) and "read-only" or "profile loaded"))
end

local function onPlayerRemoving(player)
	RemoteGate.forgetPlayer(player)
	PersistenceService.teardown(player)
	TradeService.teardown(player)
	WaveDirector.teardown(player)
	CombatService.teardown(player)
	EnemyService.teardown(player)
	ProgressionService.teardown(player)
	BuildingService.teardown(player)
	ProductionService.teardown(player)
	PlotService.teardown(player)
	EconomyService.teardown(player)
	dirty[player.UserId] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

----------------------------------------------------------------
-- Remotes. Every handler validates; RemoteGate rate-limits and isolates errors.
----------------------------------------------------------------

RemoteGate.bind(waitFor(remotes, "PlaceBuilding"), "PlaceBuilding", function(player, defId, cellX, cellY)
	BuildingService.place(player, defId, cellX, cellY)
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "UpgradeBuilding"), "UpgradeBuilding", function(player, uid)
	BuildingService.upgrade(player, uid)
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "RemoveBuilding"), "RemoveBuilding", function(player, uid)
	BuildingService.remove(player, uid)
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "RepairCore"), "RepairCore", function(player)
	BuildingService.repairCore(player, 100)
	markDirty(player)
end)

-- The client sends a target uid and a position. Damage is computed server-side, and the
-- client clock is ignored because it cannot be compared to the server clock.
RemoteGate.bind(waitFor(remotes, "RegisterHit"), "RegisterHit", function(player, targetUid, hitPosition)
	CombatService.registerHit(player, targetUid, hitPosition)
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "ClaimOfflineEarnings"), "ClaimOfflineEarnings", function(player)
	local amount, reason = PersistenceService.claimOffline(player)
	if Config.Debug and amount == 0 then
		print(("[Ironhold] Offline claim for %s: %s"):format(player.Name, tostring(reason)))
	end
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "RequestPrestige"), "RequestPrestige", function(player)
	local ok, reason = PrestigeService.prestige(player)
	if not ok and Config.Debug then
		print(("[Ironhold] Prestige rejected for %s: %s"):format(player.Name, tostring(reason)))
	end
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "ClaimDaily"), "ClaimDaily", function(player)
	LiveService.claimDaily(player)
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "RequestTrade"), "RequestTrade", function(player, targetUserId, coins)
	TradeService.request(player, targetUserId, coins)
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "RespondTrade"), "RespondTrade", function(player, accept)
	TradeService.respond(player, accept)
	markDirty(player)
end)

MonetizationService.setup()

----------------------------------------------------------------
-- Frame loop
----------------------------------------------------------------

local productionElapsed = 0
local syncElapsed = 0
local lastSyncedSecond = {}

RunService.Heartbeat:Connect(function(deltaTime)
	productionElapsed = productionElapsed + deltaTime
	if productionElapsed >= ProductionService.tickSeconds() then
		local step = productionElapsed
		productionElapsed = 0
		ProductionService.step(step)
	end

	EnemyService.update(deltaTime)
	CombatService.update(deltaTime)
	WaveDirector.update(deltaTime)

	syncElapsed = syncElapsed + deltaTime
	if syncElapsed < SYNC_INTERVAL then
		return
	end
	syncElapsed = 0

	for userId in pairs(dirty) do
		dirty[userId] = nil
		local player = Players:GetPlayerByUserId(userId)
		if player and stateSync then
			stateSync:FireClient(player, buildSnapshot(player))
		end
	end

	-- The phase countdown must tick visibly, so flag a sync when the whole second
	-- changes rather than broadcasting every frame.
	for _, player in ipairs(Players:GetPlayers()) do
		local waveState = WaveDirector.getState(player)
		if lastSyncedSecond[player.UserId] ~= waveState.TimeLeft then
			lastSyncedSecond[player.UserId] = waveState.TimeLeft
			dirty[player.UserId] = true
		end
	end
end)

-- Flush before shutdown so progress is not lost when a server closes.
game:BindToClose(function()
	local deadline = os.clock() + Config.Persistence.ShutdownBudgetSeconds
	for _, player in ipairs(Players:GetPlayers()) do
		if os.clock() > deadline then
			warn("[Ironhold] Shutdown budget exhausted; some profiles may not have saved.")
			break
		end
		if not PersistenceService.isReadOnly(player) then
			pcall(function()
				PersistenceService.save(player)
			end)
		end
	end
end)

print(("[Ironhold] ServerBootstrap online | full game | schema v%s | debug=%s | monetization=%s | trading=%s"):format(
	tostring(Config.SchemaVersion),
	tostring(Config.Debug),
	tostring(Config.Flags.MonetizationEnabled),
	tostring(Config.Flags.TradingEnabled)))
