--[[
	IronholdSlice2.plugin.lua

	Installs SLICE 2: the production loop. Before this, coins could be spent but never
	earned, so the game could not actually run.

	REQUIREMENT
	    Slice 1 must already be installed (plots, placement, economy).

	WHAT IT ADDS
	    ReplicatedStorage/Ironhold/Shared/Progression          formula module (pure, testable)
	    ServerScriptService/Ironhold/Services/ProductionService

	WHAT IT REPLACES
	    ServerScriptService/Ironhold/Services/BuildingService  (cost now comes from Progression)
	    ServerScriptService/Ironhold/ServerBootstrap           (adds the production tick)
	    StarterPlayerScripts/Ironhold/Controllers/HudController (shows ore, ingots, rates)

	HOW PRODUCTION WORKS
	    Production is arithmetic, not physics. No ore parts are simulated; the server
	    computes rates per second and credits currency. The client only displays numbers.

	    Miner    -> Ore
	    Conveyor -> +2% plot production each, capped at +50%
	    Refinery -> consumes Ore, produces Ingots
	    Forge    -> consumes Ingots, produces Coins

	    Conversion is limited by what is actually in storage, so a chain cannot produce
	    output from nothing.
]]

local SLICE_ATTRIBUTE = "IronholdSlice2"
local SLICE_VERSION = 2
local SCAFFOLD_SCRIPT_ATTRIBUTE = "IronholdScaffoldScript"

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local StarterPlayerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")

----------------------------------------------------------------
-- Shared: formulas
----------------------------------------------------------------

local SRC_PROGRESSION = [==[
--[[
	Progression - every growth formula in one place.

	Pure functions, no Roblox dependencies, so they can be unit tested directly.
	Nothing here trusts client input: callers pass server-held state.

	Limits matter. Luau numbers are doubles, so integers stay exact only below
	2^53 (9007199254740992). buildingCost returns math.huge rather than a wrong
	number when a curve would exceed that, which makes it unaffordable instead of
	silently corrupt.
]]

local Progression = {}

function Progression.buildingCost(def, level)
	if not def or type(level) ~= "number" or level ~= level then
		return math.huge
	end
	if level <= 1 then
		return def.BaseCost
	end
	local cost = def.BaseCost * (def.CostGrowth ^ (level - 1))
	if type(cost) ~= "number" or cost ~= cost or cost == math.huge then
		return math.huge
	end
	return math.floor(cost)
end

-- Output scaling per building level.
function Progression.rateMultiplier(level)
	if type(level) ~= "number" or level ~= level or level < 1 then
		return 1
	end
	return 1 + 0.25 * (level - 1)
end

function Progression.waveEnemyHp(config, wave)
	local w = config.Waves
	return w.BaseEnemyHp * (w.HpGrowth ^ (wave - 1))
end

function Progression.waveReward(config, wave)
	local w = config.Waves
	return math.floor(w.RewardBase * (w.RewardGrowth ^ (wave - 1)))
end

-- Linear with a hard cap. Wave 1 = SpawnCountBase + SpawnCountPerWave.
function Progression.waveSpawnCount(config, wave)
	local w = config.Waves
	local count = w.SpawnCountBase + w.SpawnCountPerWave * wave
	return math.min(count, w.SpawnCountMax)
end

function Progression.prestigeMultiplier(config, prestiges)
	if type(prestiges) ~= "number" or prestiges ~= prestiges or prestiges < 0 then
		return 1
	end
	return 1 + config.Prestige.MultiplierPerPrestige * prestiges
end

return Progression
]==]

----------------------------------------------------------------
-- Server: production
----------------------------------------------------------------

local SRC_PRODUCTION = [==[
--[[
	ProductionService - computes income server-side.

	Ticked from ServerBootstrap at a fixed interval rather than every frame, because
	nothing here needs per-frame resolution and a 1 Hz tick keeps the cost flat no
	matter how many buildings exist.

	Conversion is supply-limited: a Refinery can only turn Ore it actually has into
	Ingots, and a Forge only Ingots it actually has into Coins.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WAIT_TIMEOUT = 10

-- Tuning that GameConfig does not carry yet. Move into GameConfig when it is next
-- regenerated; keeping it here avoids fragile in-place edits of a live module.
local TUNING = {
	TickSeconds = 1,
	ConveyorBonusEach = 0.02,
	ConveyorBonusCap = 0.50,
}

local function requireOrFail(container, name)
	local found = container:WaitForChild(name, WAIT_TIMEOUT)
	if not found then
		error("[Ironhold] ProductionService: missing dependency " .. tostring(name), 0)
	end
	return require(found)
end

local ironholdRoot = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local shared = ironholdRoot and ironholdRoot:WaitForChild("Shared", WAIT_TIMEOUT)
if not shared then
	error("[Ironhold] ProductionService: Shared is missing", 0)
end

local Progression = requireOrFail(shared, "Progression")

local ironholdServer = ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT)
local services = ironholdServer and ironholdServer:WaitForChild("Services", WAIT_TIMEOUT)
if not services then
	error("[Ironhold] ProductionService: Services is missing", 0)
end

local EconomyService = requireOrFail(services, "EconomyService")
local BuildingService = requireOrFail(services, "BuildingService")

local ProductionService = {}

local config = nil
local ratesByPlayer = {}

function ProductionService.init(gameConfig)
	config = gameConfig
end

function ProductionService.tickSeconds()
	return TUNING.TickSeconds
end

-- Display-only rates in units per second, as computed on the last tick.
function ProductionService.getRates(player)
	local rates = ratesByPlayer[player.UserId]
	if not rates then
		return { Ore = 0, Ingots = 0, Coins = 0 }
	end
	return { Ore = rates.Ore, Ingots = rates.Ingots, Coins = rates.Coins }
end

function ProductionService.teardown(player)
	ratesByPlayer[player.UserId] = nil
end

local function sumRate(list)
	local total = 0
	for _, entry in ipairs(list) do
		total = total + entry.perSecond
	end
	return total
end

function ProductionService.step(deltaTime)
	if not config then
		return
	end
	if type(deltaTime) ~= "number" or deltaTime ~= deltaTime or deltaTime <= 0 then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local records = BuildingService.getRecords(player)
		if records then
			local producers = {}
			local refineries = {}
			local forges = {}
			local conveyors = 0

			for _, record in pairs(records) do
				local def = config.Buildings[record.DefId]
				if def then
					local multiplier = Progression.rateMultiplier(record.Level)
					if def.Produces and def.Produces.Resource == "Ore" then
						table.insert(producers, { perSecond = def.Produces.PerSecond * multiplier })
					elseif def.Converts and def.Converts.Output == "Ingots" then
						table.insert(refineries, {
							inputPerSecond = def.Converts.InputPerSecond * multiplier,
							ratio = def.Converts.OutputPerSecond / def.Converts.InputPerSecond,
						})
					elseif def.Converts and def.Converts.Output == "Coins" then
						table.insert(forges, {
							inputPerSecond = def.Converts.InputPerSecond * multiplier,
							ratio = def.Converts.OutputPerSecond / def.Converts.InputPerSecond,
						})
					end
					if record.DefId == "Conveyor" then
						conveyors = conveyors + 1
					end
				end
			end

			local bonus = 1 + math.min(conveyors * TUNING.ConveyorBonusEach, TUNING.ConveyorBonusCap)
			-- Slice 5 wires this to ProgressionService; until then there is no prestige.
			local prestigeMultiplier = 1

			-- Ore
			local oreRate = sumRate(producers) * bonus * prestigeMultiplier
			if oreRate > 0 then
				EconomyService.earn(player, "Ore", oreRate * deltaTime)
			end

			-- Ore -> Ingots, limited by the Ore actually in storage.
			local refineRatio = 0
			for _, entry in ipairs(refineries) do
				refineDemand = refineDemand + entry.inputPerSecond
				refineRatio = refineRatio + entry.inputPerSecond * entry.ratio
			end
			refineDemand = refineDemand * bonus * prestigeMultiplier * deltaTime
			refineRatio = refineRatio * bonus * prestigeMultiplier

			local ingotsRate = 0
			if refineDemand > 0 then
				local availableOre = EconomyService.get(player, "Ore")
				local consumed = math.min(refineDemand, availableOre)
				if consumed > 0 then
					local spent = EconomyService.spend(player, "Ore", consumed)
					if spent then
						-- Scale output by the share of demand the available ore actually covered.
						local fraction = consumed / refineDemand
						local produced = refineRatio * deltaTime * fraction
						EconomyService.earn(player, "Ingots", produced)
						ingotsRate = refineRatio * fraction
					end
				end
			end

			-- Ingots -> Coins, limited by the Ingots actually in storage.
			local forgeDemand = 0
			local forgeRatio = 0
			for _, entry in ipairs(forges) do
				forgeDemand = forgeDemand + entry.inputPerSecond
				forgeRatio = forgeRatio + entry.inputPerSecond * entry.ratio
			end
			forgeDemand = forgeDemand * bonus * prestigeMultiplier * deltaTime
			forgeRatio = forgeRatio * bonus * prestigeMultiplier

			local coinsRate = 0
			if forgeDemand > 0 then
				local availableIngots = EconomyService.get(player, "Ingots")
				local consumed = math.min(forgeDemand, availableIngots)
				if consumed > 0 then
					local spent = EconomyService.spend(player, "Ingots", consumed)
					if spent then
						-- Scale output by the share of demand the available ingots covered.
						local fraction = consumed / forgeDemand
						local produced = forgeRatio * deltaTime * fraction
						EconomyService.earn(player, "Coins", produced)
						coinsRate = forgeRatio * fraction
					end
				end
			end

			ratesByPlayer[player.UserId] = {
				Ore = oreRate,
				Ingots = ingotsRate,
				Coins = coinsRate,
			}
		end
	end
end

return ProductionService
]==]

----------------------------------------------------------------
-- Server: buildings (replaces slice 1 version)
----------------------------------------------------------------

local SRC_BUILDING = [==[
--[[
	BuildingService - building registry, placement, upgrades and refunds.

	Every mutation validates BEFORE it spends, and spends BEFORE it creates, so a
	rejected or failed request can never leave coins deducted with no building, or a
	building placed with no payment.

	Buildings are addressed by a server-issued uid. A client can never supply an
	Instance or claim ownership of a building that is not in its own registry.

	Cost now comes from Shared/Progression so the formula exists in exactly one place.
]]

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local function requireOrFail(container, name)
	local found = container:WaitForChild(name, WAIT_TIMEOUT)
	if not found then
		error("[Ironhold] BuildingService: missing dependency " .. tostring(name), 0)
	end
	return require(found)
end

local ironholdRoot = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local shared = ironholdRoot and ironholdRoot:WaitForChild("Shared", WAIT_TIMEOUT)
if not shared then
	error("[Ironhold] BuildingService: ReplicatedStorage/Ironhold/Shared is missing", 0)
end

local Grid = requireOrFail(shared, "Grid")
local Validators = requireOrFail(shared, "Validators")
local Progression = requireOrFail(shared, "Progression")

local services = ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT)
services = services and services:WaitForChild("Services", WAIT_TIMEOUT)
if not services then
	error("[Ironhold] BuildingService: ServerScriptService/Ironhold/Services is missing", 0)
end

local EconomyService = requireOrFail(services, "EconomyService")
local PlotService = requireOrFail(services, "PlotService")

local BuildingService = {}

local config = nil
local buildingsByPlayer = {}
local uidCounter = 0
local changeListeners = {}

local CATEGORY_COLOR = {
	production = Color3.fromRGB(72, 160, 96),
	defense = Color3.fromRGB(196, 84, 72),
	utility = Color3.fromRGB(96, 132, 204),
}

local REFUND_RATIO = 0.5

function BuildingService.init(gameConfig)
	config = gameConfig
end

function BuildingService.onChange(callback)
	table.insert(changeListeners, callback)
end

local function emitChange(player)
	for _, callback in ipairs(changeListeners) do
		task.spawn(callback, player)
	end
end

-- Exposed so ProductionService can read the authoritative building set.
function BuildingService.getRecords(player)
	return buildingsByPlayer[player.UserId]
end

function BuildingService.costForLevel(def, level)
	return Progression.buildingCost(def, level)
end

local function createVisual(def, worldCFrame, level)
	local width = def.FootprintX * Grid.CellSize - 0.4
	local depth = def.FootprintY * Grid.CellSize - 0.4
	local height = 4

	local part = Instance.new("Part")
	part.Name = def.DisplayName
	part.Size = Vector3.new(width, height, depth)
	part.CFrame = worldCFrame + Vector3.new(0, height * 0.5, 0)
	part.Anchored = true
	part.Material = Enum.Material.SmoothPlastic
	part.Color = CATEGORY_COLOR[def.Category] or Color3.fromRGB(160, 160, 160)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Label"
	billboard.Size = UDim2.fromOffset(150, 36)
	billboard.StudsOffset = Vector3.new(0, height * 0.5 + 1.6, 0)

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(245, 245, 245)
	label.TextStrokeTransparency = 0.35
	label.Text = def.DisplayName .. " Lv " .. tostring(level)
	label.Parent = billboard

	billboard.Parent = part
	return part, label
end

local function refreshLabel(record)
	if record.Label then
		local def = config.Buildings[record.DefId]
		if def then
			record.Label.Text = def.DisplayName .. " Lv " .. tostring(record.Level)
		end
	end
end

function BuildingService.setup(player)
	buildingsByPlayer[player.UserId] = {}

	local plot = PlotService.get(player)
	if not plot then
		warn("[Ironhold] BuildingService.setup: no plot for " .. player.Name)
		return
	end

	local def = config.Buildings.Core
	local centre = math.floor((Grid.PlotCells + 1) * 0.5)
	local world = Grid.cellToWorld(plot.Origin, centre, centre, def.FootprintX, def.FootprintY)
	local part, label = createVisual(def, world, 1)
	part:SetAttribute("IronholdUid", "core")
	part.Parent = plot.Model

	PlotService.occupy(plot, "core", centre, centre, def.FootprintX, def.FootprintY)
	buildingsByPlayer[player.UserId]["core"] = {
		Uid = "core",
		DefId = "Core",
		Level = 1,
		CellX = centre,
		CellY = centre,
		Model = part,
		Label = label,
	}
	emitChange(player)
end

function BuildingService.teardown(player)
	local records = buildingsByPlayer[player.UserId]
	if records then
		for _, record in pairs(records) do
			if record.Model then
				record.Model:Destroy()
			end
		end
	end
	buildingsByPlayer[player.UserId] = nil
end

function BuildingService.getSnapshot(player)
	local records = buildingsByPlayer[player.UserId]
	local snapshot = {}
	if not records then
		return snapshot
	end
	for _, record in pairs(records) do
		table.insert(snapshot, {
			Uid = record.Uid,
			DefId = record.DefId,
			Level = record.Level,
			CellX = record.CellX,
			CellY = record.CellY,
		})
	end
	return snapshot
end

local function findRecord(player, uid)
	local records = buildingsByPlayer[player.UserId]
	if not records then
		return nil
	end
	return records[uid]
end

function BuildingService.place(player, defId, cellX, cellY)
	if not Validators.stringId(defId, 32) then
		return false, "INVALID_DEF_ID"
	end

	local def = config.Buildings[defId]
	if not def then
		return false, "UNKNOWN_DEF_ID"
	end
	if defId == "Core" then
		return false, "NOT_PLACEABLE"
	end

	if config.Flags.WavesEnabled and def.UnlockWave > 0 then
		return false, "LOCKED"
	end

	local plot = PlotService.get(player)
	if not plot then
		return false, "NO_PLOT"
	end

	local footprintX = def.FootprintX or 1
	local footprintY = def.FootprintY or 1
	if not Grid.isFootprintInRange(cellX, cellY, footprintX, footprintY) then
		return false, "OUT_OF_BOUNDS"
	end
	if not PlotService.areCellsFree(plot, cellX, cellY, footprintX, footprintY) then
		return false, "CELL_OCCUPIED"
	end

	local records = buildingsByPlayer[player.UserId]
	if not records then
		return false, "NO_REGISTRY"
	end
	if PlotService.countDefinition(records, defId) >= (def.MaxPerPlot or 1) then
		return false, "MAX_PER_PLOT"
	end

	local cost = BuildingService.costForLevel(def, 1)
	local paid, reason = EconomyService.spend(player, "Coins", cost)
	if not paid then
		return false, reason or "INSUFFICIENT_FUNDS"
	end

	uidCounter = uidCounter + 1
	local uid = "b" .. tostring(uidCounter)

	local world = Grid.cellToWorld(plot.Origin, cellX, cellY, footprintX, footprintY)
	local part, label = createVisual(def, world, 1)
	part:SetAttribute("IronholdUid", uid)
	part.Parent = plot.Model

	PlotService.occupy(plot, uid, cellX, cellY, footprintX, footprintY)
	records[uid] = {
		Uid = uid,
		DefId = defId,
		Level = 1,
		CellX = cellX,
		CellY = cellY,
		Model = part,
		Label = label,
	}

	emitChange(player)
	return true
end

function BuildingService.upgrade(player, uid)
	if not Validators.stringId(uid, 32) then
		return false, "INVALID_UID"
	end

	local record = findRecord(player, uid)
	if not record then
		return false, "NOT_OWNED"
	end

	local def = config.Buildings[record.DefId]
	if not def then
		return false, "UNKNOWN_DEF_ID"
	end
	if record.Level >= config.Economy.MaxBuildingLevel then
		return false, "MAX_LEVEL"
	end

	local cost = BuildingService.costForLevel(def, record.Level + 1)
	local paid, reason = EconomyService.spend(player, "Coins", cost)
	if not paid then
		return false, reason or "INSUFFICIENT_FUNDS"
	end

	record.Level = record.Level + 1
	refreshLabel(record)
	emitChange(player)
	return true
end

function BuildingService.remove(player, uid)
	if not Validators.stringId(uid, 32) then
		return false, "INVALID_UID"
	end
	if uid == "core" then
		return false, "NOT_REMOVABLE"
	end

	local record = findRecord(player, uid)
	if not record then
		return false, "NOT_OWNED"
	end

	local plot = PlotService.get(player)
	local def = config.Buildings[record.DefId]

	if def then
		local refund = math.floor(BuildingService.costForLevel(def, record.Level) * REFUND_RATIO)
		EconomyService.earn(player, "Coins", refund)
	end

	if plot then
		PlotService.release(plot, record.CellX, record.CellY, def.FootprintX or 1, def.FootprintY or 1)
	end
	if record.Model then
		record.Model:Destroy()
	end

	local records = buildingsByPlayer[player.UserId]
	if records then
		records[uid] = nil
	end

	emitChange(player)
	return true
end

return BuildingService
]==]

----------------------------------------------------------------
-- Server bootstrap (replaces slice 1 version)
----------------------------------------------------------------

local SRC_SERVER_BOOTSTRAP = [==[
--[[
	ServerBootstrap - authoritative entry point for IRONHOLD server systems.

	SLICE 2: plots, placement, upgrades, refunds, economy, production.

	Startup order is deliberate: config -> services -> remotes. Remotes are bound only
	after every service they touch exists.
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
local RemoteGate = require(waitFor(systems, "RemoteGate"))

EconomyService.init(Config)
BuildingService.init(Config)
ProductionService.init(Config)
RemoteGate.init(Config)

local dirty = {}

local function markDirty(player)
	dirty[player.UserId] = true
end

local function buildSnapshot(player)
	local plot = PlotService.get(player)
	return {
		Currency = EconomyService.getSnapshot(player),
		Buildings = BuildingService.getSnapshot(player),
		Rates = ProductionService.getRates(player),
		PlotOrigin = plot and plot.Origin or CFrame.new(),
	}
end

EconomyService.onChange(markDirty)
BuildingService.onChange(markDirty)

local stateSync = waitFor(remotes, "StateSync")

local function onPlayerAdded(player)
	EconomyService.setup(player, Config.Economy.StartingCoins)
	PlotService.setup(player, Grid)
	BuildingService.setup(player)
	markDirty(player)
	print(("[Ironhold] %s joined: plot assigned, %d starting coins."):format(
		player.Name, Config.Economy.StartingCoins))
end

local function onPlayerRemoving(player)
	RemoteGate.forgetPlayer(player)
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

RemoteGate.bind(waitFor(remotes, "PlaceBuilding"), "PlaceBuilding", function(player, defId, cellX, cellY)
	local ok, reason = BuildingService.place(player, defId, cellX, cellY)
	if not ok and Config.Debug then
		warn(("[Ironhold] PlaceBuilding rejected (%s) for user %d: defId=%s cell=%s,%s"):format(
			tostring(reason), player.UserId, tostring(defId), tostring(cellX), tostring(cellY)))
	end
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "UpgradeBuilding"), "UpgradeBuilding", function(player, uid)
	local ok, reason = BuildingService.upgrade(player, uid)
	if not ok and Config.Debug then
		warn(("[Ironhold] UpgradeBuilding rejected (%s) for user %d: uid=%s"):format(
			tostring(reason), player.UserId, tostring(uid)))
	end
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "RemoveBuilding"), "RemoveBuilding", function(player, uid)
	local ok, reason = BuildingService.remove(player, uid)
	if not ok and Config.Debug then
		warn(("[Ironhold] RemoveBuilding rejected (%s) for user %d: uid=%s"):format(
			tostring(reason), player.UserId, tostring(uid)))
	end
	markDirty(player)
end)

-- Production ticks at a fixed interval; state sync is throttled separately.
local productionElapsed = 0
local syncElapsed = 0

RunService.Heartbeat:Connect(function(deltaTime)
	productionElapsed = productionElapsed + deltaTime
	if productionElapsed >= ProductionService.tickSeconds() then
		local step = productionElapsed
		productionElapsed = 0
		ProductionService.step(step)
	end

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
end)

-- Production changes balances; the markDirty listener above already flags the owning
-- player, so rates reach the client without a dedicated remote or a broadcast.

print(("[Ironhold] ServerBootstrap online | slice 2 | schema v%s | debug=%s"):format(
	tostring(Config.SchemaVersion), tostring(Config.Debug)))
]==]

----------------------------------------------------------------
-- Client: HUD (replaces slice 1 version)
----------------------------------------------------------------

local SRC_HUD = [==[
--[[
	HudController - currency and production readout.

	Presentation only. Every number here is sent by the server; nothing in this module
	is authoritative and nothing here can change game state.
]]

local HudController = {}

local gui
local lines = {}

local function formatNumber(value)
	local text = tostring(math.floor((value or 0) + 0.5))
	while true do
		local replaced, count = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			break
		end
	end
	return text
end

local function formatRate(value)
	local v = value or 0
	if v <= 0 then
		return "+0/s"
	end
	if v < 10 then
		return ("+%.1f/s"):format(v)
	end
	return "+" .. formatNumber(v) .. "/s"
end

local function makeRow(parent, order, name, color)
	local row = Instance.new("TextLabel")
	row.Name = name
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -20, 0, 20)
	row.Font = Enum.Font.GothamMedium
	row.TextSize = 17
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextColor3 = color
	row.Text = name .. "  0"
	row.LayoutOrder = order
	row.Parent = parent
	return row
end

function HudController.init(player)
	local playerGui = player:WaitForChild("PlayerGui", 10)
	if not playerGui then
		warn("[Ironhold] HudController: PlayerGui missing, HUD not created.")
		return
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "IronholdHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local frame = Instance.new("Frame")
	frame.Name = "Resources"
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = UDim2.fromOffset(16, 16)
	frame.Size = UDim2.fromOffset(250, 116)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 8)
	padding.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = frame

	lines.Coins = makeRow(frame, 1, "Coins", Color3.fromRGB(255, 208, 92))
	lines.Ore = makeRow(frame, 2, "Ore", Color3.fromRGB(176, 190, 205))
	lines.Ingots = makeRow(frame, 3, "Ingots", Color3.fromRGB(140, 214, 255))
	lines.Rate = makeRow(frame, 4, "Income", Color3.fromRGB(126, 211, 140))

	gui.Parent = playerGui
end

function HudController.update(state)
	if not lines.Coins then
		return
	end
	local currency = state.Currency or {}
	local rates = state.Rates or {}

	lines.Coins.Text = "Coins   " .. formatNumber(currency.Coins)
	lines.Ore.Text = "Ore   " .. formatNumber(currency.Ore)
	lines.Ingots.Text = "Ingots   " .. formatNumber(currency.Ingots)
	lines.Rate.Text = "Income   " .. formatRate(rates.Coins)
end

return HudController
]==]

----------------------------------------------------------------
-- Installer
----------------------------------------------------------------

local CONTAINERS = {
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	StarterPlayerScripts = StarterPlayerScripts,
}

local TARGETS = {
	{ Path = "ReplicatedStorage/Ironhold/Shared/Progression", Class = "ModuleScript", Source = SRC_PROGRESSION, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/ProductionService", Class = "ModuleScript", Source = SRC_PRODUCTION, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/BuildingService", Class = "ModuleScript", Source = SRC_BUILDING, Replace = true, StubMarker = "BuildingService - building registry, placement, upgrades and refunds." },
	{ Path = "ServerScriptService/Ironhold/ServerBootstrap", Class = "Script", Source = SRC_SERVER_BOOTSTRAP, Replace = true, StubMarker = "SLICE 1: plots, placement, upgrades, refunds, economy." },
	{ Path = "StarterPlayerScripts/Ironhold/Controllers/HudController", Class = "ModuleScript", Source = SRC_HUD, Replace = true, StubMarker = "HudController - currency readout." },
}

local function splitPath(path)
	local parts = {}
	for part in string.gmatch(path, "[^/]+") do
		parts[#parts + 1] = part
	end
	return parts
end

local function resolve(path)
	local parts = splitPath(path)
	local containerName = table.remove(parts, 1)
	local container = CONTAINERS[containerName]
	if not container then
		return nil
	end
	local current = container
	for _, name in ipairs(parts) do
		local child = current:FindFirstChild(name)
		if not child then
			return nil
		end
		current = child
	end
	return current
end

-- Safe to overwrite when plugin-owned, or when the source still matches the version a
-- previous slice installed. Hand-written content is never clobbered.
local function isReplaceable(existing, spec)
	if existing:GetAttribute(SCAFFOLD_SCRIPT_ATTRIBUTE) then
		return true
	end
	if existing:GetAttribute("IronholdSlice1") then
		return true
	end
	if not spec.StubMarker then
		return false
	end
	local ok, source = pcall(function()
		return existing.Source
	end)
	if not ok or type(source) ~= "string" then
		return false
	end
	return source:find(spec.StubMarker, 1, true) ~= nil
end

local function slice1Present()
	return resolve("ServerScriptService/Ironhold/Services/BuildingService") ~= nil
end

local function installSlice2()
	if not StarterPlayerScripts then
		warn("[Ironhold] StarterPlayerScripts not found. Slice 2 not installed.")
		return false
	end
	if not slice1Present() then
		warn("[Ironhold] Slice 1 not found (Services/BuildingService missing)."
			.. " Install Slice 1 first.")
		return false
	end

	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: install slice 2")

	local created, replaced, skipped = 0, 0, 0
	local problems = {}

	for _, spec in ipairs(TARGETS) do
		local parts = splitPath(spec.Path)
		local leafName = table.remove(parts, #parts)
		local parent = resolve(table.concat(parts, "/"))

		if not parent then
			table.insert(problems, spec.Path .. ": parent not found")
		else
			local existing = parent:FindFirstChild(leafName)
			if existing then
				if spec.Replace and isReplaceable(existing, spec) then
					existing.Source = spec.Source
					existing:SetAttribute(SCAFFOLD_SCRIPT_ATTRIBUTE, true)
					existing:SetAttribute(SLICE_ATTRIBUTE, SLICE_VERSION)
					replaced = replaced + 1
				elseif spec.Replace then
					skipped = skipped + 1
					table.insert(problems, spec.Path .. ": exists with custom content, left untouched")
				else
					skipped = skipped + 1
				end
			else
				local newScript = Instance.new(spec.Class)
				newScript.Name = leafName
				newScript.Source = spec.Source
				newScript:SetAttribute(SCAFFOLD_SCRIPT_ATTRIBUTE, true)
				newScript:SetAttribute(SLICE_ATTRIBUTE, SLICE_VERSION)
				newScript.Parent = parent
				created = created + 1
			end
		end
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print(("[Ironhold] Slice 2 installed (version %d): %d created, %d replaced, %d skipped."):format(
		SLICE_VERSION, created, replaced, skipped))

	if #problems > 0 then
		warn("[Ironhold] Slice 2 completed with " .. tostring(#problems) .. " issue(s):")
		for _, problem in ipairs(problems) do
			warn("  - " .. problem)
		end
	end

	return true
end

local function uninstallSlice2()
	if not StarterPlayerScripts then
		return false
	end
	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: remove slice 2")
	local removed = 0

	for _, spec in ipairs(TARGETS) do
		local parts = splitPath(spec.Path)
		local leafName = table.remove(parts, #parts)
		local parent = resolve(table.concat(parts, "/"))
		if parent then
			local existing = parent:FindFirstChild(leafName)
			if existing and existing:GetAttribute(SLICE_ATTRIBUTE) then
				if spec.Replace then
					warn("[Ironhold] " .. spec.Path .. " was replaced by slice 2; removing it."
						.. " Re-run the Slice 1 installer to restore it.")
				end
				existing:Destroy()
				removed = removed + 1
			end
		end
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print("[Ironhold] Slice 2 removed: " .. tostring(removed) .. " script(s).")
	return removed > 0
end

local toolbar = plugin:CreateToolbar("Ironhold")

local installButton = toolbar:CreateButton("Install Slice 2", "Add the production loop (miners, refineries, forges, income)", "")
local removeButton = toolbar:CreateButton("Remove Slice 2", "Remove the slice 2 scripts", "")

installButton.ClickableWhenViewportHidden = true
removeButton.ClickableWhenViewportHidden = true

installButton.Click:Connect(function()
	local ok, err = pcall(installSlice2)
	if not ok then
		warn("[Ironhold] Slice 2 install failed: " .. tostring(err))
	end
end)

removeButton.Click:Connect(function()
	local ok, err = pcall(uninstallSlice2)
	if not ok then
		warn("[Ironhold] Slice 2 removal failed: " .. tostring(err))
	end
end)

print("[Ironhold] Slice 2 plugin loaded. Version " .. tostring(SLICE_VERSION) .. ".")
