--[[
	IronholdSlice1.plugin.lua

	Installs SLICE 1 of IRONHOLD on top of the existing scaffold:
	plot assignment, server-validated placement, upgrades, refunds and the economy.

	REQUIREMENT
	    The base scaffold must already be installed (use IronholdBuilder.plugin.lua first).
	    This installer refuses to run if ReplicatedStorage/Ironhold is missing.

	INSTALL
	    Same as the scaffold plugin: paste into a Script, Plugins menu -> Save as Local Plugin.

	WHAT IT ADDS
	    ReplicatedStorage/Ironhold/Shared/Grid
	    ServerScriptService/Ironhold/Services/EconomyService
	    ServerScriptService/Ironhold/Services/PlotService
	    ServerScriptService/Ironhold/Services/BuildingService
	    ServerScriptService/Ironhold/Systems/RemoteGate
	    StarterPlayerScripts/Ironhold/Controllers/HudController
	    StarterPlayerScripts/Ironhold/Controllers/BuildController

	WHAT IT REPLACES
	    ServerScriptService/Ironhold/ServerBootstrap
	    StarterPlayerScripts/Ironhold/ClientBootstrap

	SAFETY
	    - Only overwrites scripts carrying the IronholdScaffoldScript attribute, so your own
	      scripts can never be clobbered.
	    - Recorded through ChangeHistoryService, so Ctrl+Z reverts the install.
]]

local SLICE_ATTRIBUTE = "IronholdSlice1"
local SLICE_VERSION = 1
local SCAFFOLD_SCRIPT_ATTRIBUTE = "IronholdScaffoldScript"
local WAIT_TIMEOUT = 10

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local StarterPlayerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")

----------------------------------------------------------------
-- Shared: grid math
----------------------------------------------------------------

local SRC_GRID = [==[
--[[
	Grid - shared cell math for plots.

	The server uses this for authoritative placement validation. The client uses it for
	the placement preview only; every placement is re-validated server-side.

	Verified mapping (24 cells, 4 studs each, plot spans -48..+48 studs):
	    cell centre offset = ((cell + (footprint - 1) * 0.5) - (cells + 1) * 0.5) * size
	    cell from world    = floor(relative / size + (cells + 2) * 0.5)
]]

local Grid = {}

Grid.CellSize = 4
Grid.PlotCells = 24
Grid.PlotThickness = 0.5

function Grid.isCellInRange(cell)
	return type(cell) == "number"
		and cell == cell
		and math.floor(cell) == cell
		and cell >= 1
		and cell <= Grid.PlotCells
end

-- Offset of a footprint's centre from the plot origin, in studs.
function Grid.footprintOffset(cellX, cellY, footprintX, footprintY)
	local centreX = (cellX + (footprintX - 1) * 0.5) - (Grid.PlotCells + 1) * 0.5
	local centreY = (cellY + (footprintY - 1) * 0.5) - (Grid.PlotCells + 1) * 0.5
	return Vector3.new(centreX * Grid.CellSize, 0, centreY * Grid.CellSize)
end

function Grid.cellToWorld(origin, cellX, cellY, footprintX, footprintY)
	return origin + Grid.footprintOffset(cellX, cellY, footprintX or 1, footprintY or 1)
end

-- Returns the 1-based cell containing this world position. May return values outside
-- 1..PlotCells; callers must range-check the result.
function Grid.worldToCell(origin, worldPosition)
	local relative = worldPosition - origin.Position
	local centre = (Grid.PlotCells + 2) * 0.5
	return math.floor(relative.X / Grid.CellSize + centre), math.floor(relative.Z / Grid.CellSize + centre)
end

-- True only if every cell the footprint covers is inside the plot.
function Grid.isFootprintInRange(cellX, cellY, footprintX, footprintY)
	if not Grid.isCellInRange(cellX) or not Grid.isCellInRange(cellY) then
		return false
	end
	for offsetX = 0, footprintX - 1 do
		for offsetY = 0, footprintY - 1 do
			if not Grid.isCellInRange(cellX + offsetX) or not Grid.isCellInRange(cellY + offsetY) then
				return false
			end
		end
	end
	return true
end

function Grid.plotSize()
	return Grid.PlotCells * Grid.CellSize
end

return Grid
]==]

----------------------------------------------------------------
-- Server: economy
----------------------------------------------------------------

local SRC_ECONOMY = [==[
--[[
	EconomyService - the ONLY authoritative mutation path for currency.

	No other system writes balances. Amounts are validated and clamped before they
	enter state; a failed spend never mutates anything.

	Slice 1 scope: coins only. Ore and ingots exist in the schema but stay at zero
	until the production slice lands.
]]

local EconomyService = {}

local MAX_CURRENCY = {}
local balances = {}
local listeners = {}

function EconomyService.init(config)
	MAX_CURRENCY = {
		Coins = config.Economy.MaxCoins,
		Ore = config.Economy.MaxOre,
		Ingots = config.Economy.MaxIngots,
		Gems = config.Economy.MaxGems,
	}
end

-- Listeners are spawned so a failing listener cannot break the mutation that fired it.
local function emit(player, currency, delta)
	for _, callback in ipairs(listeners) do
		task.spawn(callback, player, currency, delta)
	end
end

function EconomyService.onChange(callback)
	table.insert(listeners, callback)
end

function EconomyService.setup(player, startingCoins)
	local max = MAX_CURRENCY.Coins or 0
	local coins = startingCoins
	if type(coins) ~= "number" or coins ~= coins or coins < 0 then
		coins = 0
	end
	balances[player.UserId] = {
		Coins = math.min(coins, max),
		Ore = 0,
		Ingots = 0,
		Gems = 0,
	}
end

function EconomyService.teardown(player)
	balances[player.UserId] = nil
end

function EconomyService.get(player, currency)
	local balance = balances[player.UserId]
	if not balance then
		return 0
	end
	return balance[currency] or 0
end

function EconomyService.getSnapshot(player)
	local balance = balances[player.UserId]
	local copy = {}
	if balance then
		for currency, amount in pairs(balance) do
			copy[currency] = amount
		end
	end
	return copy
end

-- Returns true, or false plus a reason code for diagnostics.
function EconomyService.spend(player, currency, amount)
	if not MAX_CURRENCY[currency] then
		return false, "UNKNOWN_CURRENCY"
	end
	if type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false, "INVALID_AMOUNT"
	end
	local balance = balances[player.UserId]
	if not balance then
		return false, "NO_BALANCE"
	end
	local current = balance[currency] or 0
	if current < amount then
		return false, "INSUFFICIENT_FUNDS"
	end
	balance[currency] = current - amount
	emit(player, currency, -amount)
	return true
end

-- Returns the amount actually granted, which may be less than requested at the cap.
function EconomyService.earn(player, currency, amount)
	local max = MAX_CURRENCY[currency]
	if not max then
		return 0
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local balance = balances[player.UserId]
	if not balance then
		return 0
	end
	local current = balance[currency] or 0
	local granted = math.min(amount, max - current)
	if granted <= 0 then
		return 0
	end
	balance[currency] = current + granted
	emit(player, currency, granted)
	return granted
end

return EconomyService
]==]

----------------------------------------------------------------
-- Server: plots
----------------------------------------------------------------

local SRC_PLOT = [==[
--[[
	PlotService - owns plot geometry and cell occupancy.

	Occupancy is a flat set keyed by "x,y", which makes placement checks O(footprint)
	rather than a scan of the plot.
]]

local PlotService = {}

local plots = {}
local slotCursor = 0

local function cellKey(cellX, cellY)
	return cellX .. "," .. cellY
end

function PlotService.setup(player, grid)
	slotCursor = slotCursor + 1

	local size = grid.plotSize()
	local spacing = size + 48
	local originPosition = Vector3.new(slotCursor * spacing, 0, 0)

	local model = Instance.new("Model")
	model.Name = "Plot_" .. player.Name

	local base = Instance.new("Part")
	base.Name = "Base"
	base.Size = Vector3.new(size, grid.PlotThickness, size)
	base.CFrame = CFrame.new(originPosition - Vector3.new(0, grid.PlotThickness * 0.5, 0))
	base.Anchored = true
	base.Material = Enum.Material.Slate
	base.Color = Color3.fromRGB(56, 60, 70)
	base.Parent = model

	model.Parent = workspace

	local plot = {
		Origin = CFrame.new(originPosition),
		Model = model,
		Base = base,
		Occupied = {},
	}
	plots[player.UserId] = plot
	return plot
end

function PlotService.get(player)
	return plots[player.UserId]
end

function PlotService.teardown(player)
	local plot = plots[player.UserId]
	if plot then
		plot.Model:Destroy()
		plots[player.UserId] = nil
	end
end

function PlotService.areCellsFree(plot, cellX, cellY, footprintX, footprintY)
	for offsetX = 0, footprintX - 1 do
		for offsetY = 0, footprintY - 1 do
			if plot.Occupied[cellKey(cellX + offsetX, cellY + offsetY)] then
				return false
			end
		end
	end
	return true
end

function PlotService.occupy(plot, uid, cellX, cellY, footprintX, footprintY)
	for offsetX = 0, footprintX - 1 do
		for offsetY = 0, footprintY - 1 do
			plot.Occupied[cellKey(cellX + offsetX, cellY + offsetY)] = uid
		end
	end
end

function PlotService.release(plot, cellX, cellY, footprintX, footprintY)
	for offsetX = 0, footprintX - 1 do
		for offsetY = 0, footprintY - 1 do
			plot.Occupied[cellKey(cellX + offsetX, cellY + offsetY)] = nil
		end
	end
end

-- How many of a given definition this player already has.
function PlotService.countDefinition(buildingRecords, defId)
	local count = 0
	for _, record in pairs(buildingRecords) do
		if record.DefId == defId then
			count = count + 1
		end
	end
	return count
end

return PlotService
]==]

----------------------------------------------------------------
-- Server: buildings
----------------------------------------------------------------

local SRC_BUILDING = [==[
--[[
	BuildingService - building registry, placement, upgrades and refunds.

	Every mutation validates BEFORE it spends, and spends BEFORE it creates, so a
	rejected or failed request can never leave coins deducted with no building, or a
	building placed with no payment.

	Buildings are addressed by a server-issued uid. A client can never supply an
	Instance or claim ownership of a building that is not in its own registry.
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

-- Cost of the NEXT level. Returns math.huge when the value is not safely representable,
-- which makes it unaffordable rather than silently wrong.
function BuildingService.costForLevel(def, level)
	if level <= 1 then
		return def.BaseCost
	end
	local cost = def.BaseCost * (def.CostGrowth ^ (level - 1))
	if type(cost) ~= "number" or cost ~= cost or cost == math.huge then
		return math.huge
	end
	return math.floor(cost)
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

	-- The Core is granted free at the plot centre and cannot be placed by clients.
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

	-- Unlock gating only applies once waves exist; with no wave system live, every
	-- definition in the config is available.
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

	-- Refund is computed from the server's own record, never from a client amount.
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
-- Server: remote gate
----------------------------------------------------------------

local SRC_REMOTE_GATE = [==[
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
]==]

----------------------------------------------------------------
-- Server bootstrap (replaces the scaffold stub)
----------------------------------------------------------------

local SRC_SERVER_BOOTSTRAP = [==[
--[[
	ServerBootstrap - authoritative entry point for IRONHOLD server systems.

	SLICE 1: plots, placement, upgrades, refunds, economy.

	Startup order is deliberate: config -> services -> remotes. Remotes are bound only
	after every service they touch exists, so a partially initialised server can never
	act on missing state.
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

local configModule = waitFor(waitFor(root, "Config"), "GameConfig")
if not configModule then
	warn("[Ironhold] ServerBootstrap: Config/GameConfig missing. Server systems not started.")
	return
end
local Config = require(configModule)

local shared = waitFor(root, "Shared")
local remotes = waitFor(root, "Remotes")
local services = waitFor(script, "Services")
local systems = waitFor(script, "Systems")

local Grid = require(waitFor(shared, "Grid"))
local EconomyService = require(waitFor(services, "EconomyService"))
local PlotService = require(waitFor(services, "PlotService"))
local BuildingService = require(waitFor(services, "BuildingService"))
local RemoteGate = require(waitFor(systems, "RemoteGate"))

EconomyService.init(Config)
BuildingService.init(Config)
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
	PlotService.teardown(player)
	EconomyService.teardown(player)
	dirty[player.UserId] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Players already present when the script starts (Studio, or a late restart).
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- Placement
RemoteGate.bind(waitFor(remotes, "PlaceBuilding"), "PlaceBuilding", function(player, defId, cellX, cellY)
	local ok, reason = BuildingService.place(player, defId, cellX, cellY)
	if not ok then
		if Config.Debug then
			warn(("[Ironhold] PlaceBuilding rejected (%s) for user %d: defId=%s cell=%s,%s"):format(
				tostring(reason), player.UserId, tostring(defId), tostring(cellX), tostring(cellY)))
		end
		return
	end
	markDirty(player)
end)

-- Upgrade
RemoteGate.bind(waitFor(remotes, "UpgradeBuilding"), "UpgradeBuilding", function(player, uid)
	local ok, reason = BuildingService.upgrade(player, uid)
	if not ok and Config.Debug then
		warn(("[Ironhold] UpgradeBuilding rejected (%s) for user %d: uid=%s"):format(
			tostring(reason), player.UserId, tostring(uid)))
	end
	markDirty(player)
end)

-- Sell
RemoteGate.bind(waitFor(remotes, "RemoveBuilding"), "RemoveBuilding", function(player, uid)
	local ok, reason = BuildingService.remove(player, uid)
	if not ok and Config.Debug then
		warn(("[Ironhold] RemoveBuilding rejected (%s) for user %d: uid=%s"):format(
			tostring(reason), player.UserId, tostring(uid)))
	end
	markDirty(player)
end)

-- Batched state sync at 4 Hz, dirty-flagged. Nothing is sent for unchanged players.
local elapsed = 0
RunService.Heartbeat:Connect(function(deltaTime)
	elapsed = elapsed + deltaTime
	if elapsed < SYNC_INTERVAL then
		return
	end
	elapsed = 0

	for userId in pairs(dirty) do
		dirty[userId] = nil
		local player = Players:GetPlayerByUserId(userId)
		if player and stateSync then
			stateSync:FireClient(player, buildSnapshot(player))
		end
	end
end)

print(("[Ironhold] ServerBootstrap online | slice 1 | schema v%s | debug=%s"):format(
	tostring(Config.SchemaVersion), tostring(Config.Debug)))
]==]

----------------------------------------------------------------
-- Client: HUD
----------------------------------------------------------------

local SRC_HUD = [==[
--[[
	HudController - currency readout. Presentation only; every number shown here is
	sent by the server and nothing here is authoritative.
]]

local HudController = {}

local gui
local coinsLabel

local function formatNumber(value)
	local text = tostring(math.floor(value or 0))
	while true do
		local replaced, count = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			break
		end
	end
	return text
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
	frame.Name = "Currency"
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = UDim2.fromOffset(16, 16)
	frame.Size = UDim2.fromOffset(210, 52)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.Parent = frame

	coinsLabel = Instance.new("TextLabel")
	coinsLabel.Name = "Coins"
	coinsLabel.BackgroundTransparency = 1
	coinsLabel.Size = UDim2.fromScale(1, 1)
	coinsLabel.Font = Enum.Font.GothamBold
	coinsLabel.TextSize = 22
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
	coinsLabel.TextColor3 = Color3.fromRGB(255, 208, 92)
	coinsLabel.Text = "0"
	coinsLabel.Parent = frame

	gui.Parent = playerGui
end

function HudController.update(state)
	if not coinsLabel then
		return
	end
	local currency = state.Currency or {}
	coinsLabel.Text = formatNumber(currency.Coins)
end

return HudController
]==]

----------------------------------------------------------------
-- Client: building
----------------------------------------------------------------

local SRC_BUILD_CONTROLLER = [==[
--[[
	BuildController - build bar, placement preview and building selection.

	The preview is cosmetic. The server re-validates every placement and simply
	ignores illegal ones, so a modified client can at worst desync its own preview.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local WAIT_TIMEOUT = 10
local RAY_DISTANCE = 400

local BuildController = {}

local player = Players.LocalPlayer

local root = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local Config = require(root:WaitForChild("Config"):WaitForChild("GameConfig", WAIT_TIMEOUT))
local Grid = require(root:WaitForChild("Shared"):WaitForChild("Grid", WAIT_TIMEOUT))

local remotes
local placeRemote
local upgradeRemote
local removeRemote

local state = {
	Currency = {},
	Buildings = {},
	PlotOrigin = CFrame.new(),
}

local occupiedCells = {}
local buttons = {}
local ghost
local selectionFrame
local selectionTitle
local upgradeButton
local sellButton
local selectedDefId = nil
local selectedUid = nil
local hoverCellX = nil
local hoverCellY = nil

local function costForLevel(def, level)
	if level <= 1 then
		return def.BaseCost
	end
	return math.floor(def.BaseCost * (def.CostGrowth ^ (level - 1)))
end

local function canAfford(cost)
	return (state.Currency.Coins or 0) >= cost
end

local function cellKey(cellX, cellY)
	return cellX .. "," .. cellY
end

local function rebuildOccupancy()
	occupiedCells = {}
	for _, record in ipairs(state.Buildings or {}) do
		local def = Config.Buildings[record.DefId]
		local footprintX = def and def.FootprintX or 1
		local footprintY = def and def.FootprintY or 1
		for offsetX = 0, footprintX - 1 do
			for offsetY = 0, footprintY - 1 do
				occupiedCells[cellKey(record.CellX + offsetX, record.CellY + offsetY)] = true
			end
		end
	end
end

local function isPlacementValid(defId, cellX, cellY)
	local def = Config.Buildings[defId]
	if not def then
		return false
	end
	if not Grid.isFootprintInRange(cellX, cellY, def.FootprintX or 1, def.FootprintY or 1) then
		return false
	end
	for offsetX = 0, (def.FootprintX or 1) - 1 do
		for offsetY = 0, (def.FootprintY or 1) - 1 do
			if occupiedCells[cellKey(cellX + offsetX, cellY + offsetY)] then
				return false
			end
		end
	end
	return canAfford(costForLevel(def, 1))
end

local function ensureGhost()
	if ghost then
		return ghost
	end
	ghost = Instance.new("Part")
	ghost.Name = "IronholdGhost"
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.Transparency = 0.5
	ghost.Material = Enum.Material.Neon
	ghost.Parent = workspace
	return ghost
end

local function updateGhost()
	if not selectedDefId or not hoverCellX then
		if ghost then
			ghost.Transparency = 1
		end
		return
	end

	local def = Config.Buildings[selectedDefId]
	if not def then
		return
	end

	local part = ensureGhost()
	local width = (def.FootprintX or 1) * Grid.CellSize - 0.4
	local depth = (def.FootprintY or 1) * Grid.CellSize - 0.4
	local valid = isPlacementValid(selectedDefId, hoverCellX, hoverCellY)

	part.Size = Vector3.new(width, 4, depth)
	part.CFrame = Grid.cellToWorld(state.PlotOrigin, hoverCellX, hoverCellY, def.FootprintX or 1, def.FootprintY or 1)
		+ Vector3.new(0, 2, 0)
	part.Color = valid and Color3.fromRGB(90, 220, 120) or Color3.fromRGB(230, 80, 70)
	part.Transparency = 0.5
end

-- Built fresh each call so the array never contains a nil hole.
local function raycastFilter()
	local filter = {}
	if ghost then
		table.insert(filter, ghost)
	end
	if player.Character then
		table.insert(filter, player.Character)
	end
	return filter
end

local function screenToCell(screenPosition)
	local camera = workspace.CurrentCamera
	if not camera then
		return nil, nil
	end

	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = raycastFilter()

	local result = workspace:Raycast(ray.Origin, ray.Direction * RAY_DISTANCE, params)
	if not result then
		return nil, nil
	end
	return Grid.worldToCell(state.PlotOrigin, result.Position)
end

local function setSelectedDef(defId)
	selectedDefId = defId
	selectedUid = nil
	if selectionFrame then
		selectionFrame.Visible = false
	end
	updateGhost()
end

local function refreshSelection()
	if not selectionFrame then
		return
	end
	if not selectedUid then
		selectionFrame.Visible = false
		return
	end

	local record
	for _, entry in ipairs(state.Buildings or {}) do
		if entry.Uid == selectedUid then
			record = entry
			break
		end
	end
	if not record then
		selectedUid = nil
		selectionFrame.Visible = false
		return
	end

	local def = Config.Buildings[record.DefId]
	selectionFrame.Visible = true
	selectionTitle.Text = (def and def.DisplayName or record.DefId) .. " Lv " .. tostring(record.Level)

	if record.Uid == "core" then
		upgradeButton.Visible = false
		sellButton.Visible = false
		return
	end

	local cost = def and costForLevel(def, record.Level + 1) or 0
	upgradeButton.Visible = true
	upgradeButton.Text = "Upgrade  " .. tostring(cost)
	upgradeButton.AutoButtonColor = canAfford(cost)
	sellButton.Visible = true
	sellButton.Text = "Sell  +" .. tostring(math.floor(cost * 0.5))
end

local function refreshButtons()
	for defId, button in pairs(buttons) do
		local def = Config.Buildings[defId]
		if def then
			local affordable = canAfford(costForLevel(def, 1))
			button.AutoButtonColor = affordable
			button.TextColor3 = affordable and Color3.fromRGB(240, 240, 240) or Color3.fromRGB(130, 130, 130)
			if defId == selectedDefId then
				button.BackgroundColor3 = Color3.fromRGB(58, 96, 150)
			else
				button.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
			end
		end
	end
end

local function createUi()
	local playerGui = player:WaitForChild("PlayerGui", WAIT_TIMEOUT)
	if not playerGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "IronholdBuild"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local bar = Instance.new("Frame")
	bar.Name = "BuildBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 1)
	bar.Size = UDim2.fromOffset(780, 76)
	bar.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	bar.BackgroundTransparency = 0.25
	bar.BorderSizePixel = 0
	bar.Parent = gui

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, 10)
	barCorner.Parent = bar

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	local order = 0
	for defId, def in pairs(Config.Buildings) do
		local placeable = defId ~= "Core" and (def.Category ~= "utility" or defId == "Generator")
		if placeable then
			order = order + 1
			local button = Instance.new("TextButton")
			button.Name = defId
			button.Size = UDim2.fromOffset(104, 58)
			button.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
			button.BorderSizePixel = 0
			button.Font = Enum.Font.GothamMedium
			button.TextSize = 14
			button.TextColor3 = Color3.fromRGB(240, 240, 240)
			button.Text = def.DisplayName .. "\n" .. tostring(def.BaseCost)
			button.LayoutOrder = order
			button.AutoButtonColor = false
			button.Parent = bar

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = button

			button.Activated:Connect(function()
				if selectedDefId == defId then
					setSelectedDef(nil)
				else
					setSelectedDef(defId)
				end
			end)

			buttons[defId] = button
		end
	end

	selectionFrame = Instance.new("Frame")
	selectionFrame.Name = "Selection"
	selectionFrame.AnchorPoint = Vector2.new(0.5, 1)
	selectionFrame.Position = UDim2.new(0.5, 0, 1, -86)
	selectionFrame.Size = UDim2.fromOffset(330, 108)
	selectionFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	selectionFrame.BackgroundTransparency = 0.2
	selectionFrame.BorderSizePixel = 0
	selectionFrame.Visible = false
	selectionFrame.Parent = gui

	local selCorner = Instance.new("UICorner")
	selCorner.CornerRadius = UDim.new(0, 10)
	selCorner.Parent = selectionFrame

	local selLayout = Instance.new("UIListLayout")
	selLayout.FillDirection = Enum.FillDirection.Vertical
	selLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	selLayout.Padding = UDim.new(0, 4)
	selLayout.SortOrder = Enum.SortOrder.LayoutOrder
	selLayout.Parent = selectionFrame

	local selPadding = Instance.new("UIPadding")
	selPadding.PaddingTop = UDim.new(0, 6)
	selPadding.Parent = selectionFrame

	selectionTitle = Instance.new("TextLabel")
	selectionTitle.BackgroundTransparency = 1
	selectionTitle.Size = UDim2.fromOffset(300, 24)
	selectionTitle.Font = Enum.Font.GothamBold
	selectionTitle.TextSize = 16
	selectionTitle.TextColor3 = Color3.fromRGB(240, 240, 240)
	selectionTitle.Text = ""
	selectionTitle.LayoutOrder = 1
	selectionTitle.Parent = selectionFrame

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(300, 40)
	row.LayoutOrder = 2
	row.Parent = selectionFrame

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.Padding = UDim.new(0, 6)
	rowLayout.Parent = row

	upgradeButton = Instance.new("TextButton")
	upgradeButton.Size = UDim2.fromOffset(144, 36)
	upgradeButton.BackgroundColor3 = Color3.fromRGB(48, 108, 66)
	upgradeButton.BorderSizePixel = 0
	upgradeButton.Font = Enum.Font.GothamMedium
	upgradeButton.TextSize = 14
	upgradeButton.TextColor3 = Color3.fromRGB(240, 240, 240)
	upgradeButton.Text = "Upgrade"
	upgradeButton.Parent = row

	sellButton = Instance.new("TextButton")
	sellButton.Size = UDim2.fromOffset(144, 36)
	sellButton.BackgroundColor3 = Color3.fromRGB(120, 56, 52)
	sellButton.BorderSizePixel = 0
	sellButton.Font = Enum.Font.GothamMedium
	sellButton.TextSize = 14
	sellButton.TextColor3 = Color3.fromRGB(240, 240, 240)
	sellButton.Text = "Sell"
	sellButton.Parent = row

	upgradeButton.Activated:Connect(function()
		if selectedUid and upgradeRemote then
			upgradeRemote:FireServer(selectedUid)
		end
	end)

	sellButton.Activated:Connect(function()
		if selectedUid and removeRemote then
			removeRemote:FireServer(selectedUid)
			selectedUid = nil
		end
	end)

	local scale = Instance.new("UIScale")
	scale.Name = "ResponsiveScale"
	scale.Parent = bar

	local function updateScale()
		local activeCamera = workspace.CurrentCamera
		if not activeCamera then
			return
		end
		local width = activeCamera.ViewportSize.X
		if width > 0 then
			scale.Scale = math.clamp(width / 900, 0.55, 1)
		end
	end

	updateScale()
	local activeCamera = workspace.CurrentCamera
	if activeCamera then
		activeCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end

	gui.Parent = playerGui
end

local function onInputBegan(input, gameProcessed)
	if gameProcessed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		setSelectedDef(nil)
		return
	end

	local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch

	if not isClick then
		return
	end

	local screenPosition = input.Position
	if selectedDefId and hoverCellX then
		if placeRemote and isPlacementValid(selectedDefId, hoverCellX, hoverCellY) then
			placeRemote:FireServer(selectedDefId, hoverCellX, hoverCellY)
		end
		return
	end

	-- No building selected: a click on an existing building selects it for upgrade.
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = raycastFilter()
	local result = workspace:Raycast(ray.Origin, ray.Direction * RAY_DISTANCE, params)
	if result and result.Instance then
		local uid = result.Instance:GetAttribute("IronholdUid")
		if uid then
			selectedUid = uid
			refreshSelection()
		end
	end
end

local function onInputChanged(input)
	if input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	if not selectedDefId then
		return
	end
	local cellX, cellY = screenToCell(input.Position)
	if cellX then
		hoverCellX, hoverCellY = cellX, cellY
		updateGhost()
	end
end

function BuildController.init(remoteFolder)
	remotes = remoteFolder
	placeRemote = remotes:WaitForChild("PlaceBuilding", WAIT_TIMEOUT)
	upgradeRemote = remotes:WaitForChild("UpgradeBuilding", WAIT_TIMEOUT)
	removeRemote = remotes:WaitForChild("RemoveBuilding", WAIT_TIMEOUT)

	createUi()

	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
end

function BuildController.update(newState)
	state.Currency = newState.Currency or {}
	state.Buildings = newState.Buildings or {}
	if typeof(newState.PlotOrigin) == "CFrame" then
		state.PlotOrigin = newState.PlotOrigin
	end

	rebuildOccupancy()
	refreshButtons()
	refreshSelection()
	updateGhost()
end

return BuildController
]==]

----------------------------------------------------------------
-- Client bootstrap (replaces the scaffold stub)
----------------------------------------------------------------

local SRC_CLIENT_BOOTSTRAP = [==[
--[[
	ClientBootstrap - starts IRONHOLD client controllers.

	Presentation only. The server owns every value shown or acted on here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end

local root = waitFor(ReplicatedStorage, "Ironhold")
if not root then
	warn("[Ironhold] ClientBootstrap: ReplicatedStorage/Ironhold missing. Controllers not started.")
	return
end

local Config = require(waitFor(waitFor(root, "Config"), "GameConfig"))
local remotes = waitFor(root, "Remotes")
local controllers = waitFor(script, "Controllers")

local HudController = require(waitFor(controllers, "HudController"))
local BuildController = require(waitFor(controllers, "BuildController"))

local stateSync = waitFor(remotes, "StateSync")

local lastSnapshot = { Currency = {}, Buildings = {}, PlotOrigin = CFrame.new() }

local function applySnapshot(snapshot)
	if type(snapshot) ~= "table" then
		return
	end
	lastSnapshot = snapshot
	HudController.update(snapshot)
	BuildController.update(snapshot)
end

HudController.init(game:GetService("Players").LocalPlayer)
BuildController.init(remotes)

if stateSync then
	stateSync.OnClientEvent:Connect(applySnapshot)
end

print("[Ironhold] ClientBootstrap online | slice 1 | schema v" .. tostring(Config.SchemaVersion))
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
	{ Path = "ReplicatedStorage/Ironhold/Shared/Grid", Class = "ModuleScript", Source = SRC_GRID, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/EconomyService", Class = "ModuleScript", Source = SRC_ECONOMY, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/PlotService", Class = "ModuleScript", Source = SRC_PLOT, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/BuildingService", Class = "ModuleScript", Source = SRC_BUILDING, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Systems/RemoteGate", Class = "ModuleScript", Source = SRC_REMOTE_GATE, Replace = false },
	{ Path = "StarterPlayerScripts/Ironhold/Controllers/HudController", Class = "ModuleScript", Source = SRC_HUD, Replace = false },
	{ Path = "StarterPlayerScripts/Ironhold/Controllers/BuildController", Class = "ModuleScript", Source = SRC_BUILD_CONTROLLER, Replace = false },
	{ Path = "ServerScriptService/Ironhold/ServerBootstrap", Class = "Script", Source = SRC_SERVER_BOOTSTRAP, Replace = true, StubMarker = "Current slice: verify the scaffold" },
	{ Path = "StarterPlayerScripts/Ironhold/ClientBootstrap", Class = "LocalScript", Source = SRC_CLIENT_BOOTSTRAP, Replace = true, StubMarker = "ClientBootstrap - starts IRONHOLD client controllers." },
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
		return nil, "unknown container: " .. tostring(containerName)
	end
	local current = container
	for _, name in ipairs(parts) do
		local child = current:FindFirstChild(name)
		if not child then
			return nil, "missing: " .. name
		end
		current = child
	end
	return current, nil
end

local function scaffoldPresent()
	local existing = resolve("ReplicatedStorage/Ironhold")
	return existing ~= nil and existing:GetAttribute("IronholdScaffold") ~= nil
end

-- A replace target may be overwritten when it is plugin-owned, or when its source still
-- matches the untouched scaffold stub. Hand-written content is never clobbered.
local function isReplaceable(existing, spec)
	if existing:GetAttribute(SCAFFOLD_SCRIPT_ATTRIBUTE) then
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

local function installSlice1()
	if not StarterPlayerScripts then
		warn("[Ironhold] StarterPlayerScripts not found. Slice 1 not installed.")
		return false
	end

	if not scaffoldPresent() then
		warn("[Ironhold] Base scaffold not found (ReplicatedStorage/Ironhold with the IronholdScaffold attribute)."
			.. " Run IronholdBuilder's 'Install Scaffold' first.")
		return false
	end

	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: install slice 1")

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
					table.insert(problems, spec.Path
						.. ": exists with custom content, left untouched")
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

	print(("[Ironhold] Slice 1 installed (version %d): %d created, %d replaced, %d skipped."):format(
		SLICE_VERSION, created, replaced, skipped))

	if #problems > 0 then
		warn("[Ironhold] Slice 1 completed with " .. tostring(#problems) .. " issue(s):")
		for _, problem in ipairs(problems) do
			warn("  - " .. problem)
		end
	end

	return true
end

local function uninstallSlice1()
	if not StarterPlayerScripts then
		return false
	end

	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: remove slice 1")
	local removed = 0

	for _, spec in ipairs(TARGETS) do
		local parts = splitPath(spec.Path)
		local leafName = table.remove(parts, #parts)
		local parent = resolve(table.concat(parts, "/"))
		if parent then
			local existing = parent:FindFirstChild(leafName)
			if existing and existing:GetAttribute(SLICE_ATTRIBUTE) then
				if spec.Replace then
					warn("[Ironhold] " .. spec.Path
						.. " was replaced by slice 1; removing it. Re-run the scaffold installer to restore the stub.")
				end
				existing:Destroy()
				removed = removed + 1
			end
		end
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print("[Ironhold] Slice 1 removed: " .. tostring(removed) .. " script(s).")
	return removed > 0
end

local toolbar = plugin:CreateToolbar("Ironhold")

local installButton = toolbar:CreateButton("Install Slice 1", "Add plots, placement, upgrades and the economy to the existing scaffold", "")
local removeButton = toolbar:CreateButton("Remove Slice 1", "Remove the slice 1 scripts", "")

installButton.ClickableWhenViewportHidden = true
removeButton.ClickableWhenViewportHidden = true

installButton.Click:Connect(function()
	local ok, err = pcall(installSlice1)
	if not ok then
		warn("[Ironhold] Slice 1 install failed: " .. tostring(err))
	end
end)

removeButton.Click:Connect(function()
	local ok, err = pcall(uninstallSlice1)
	if not ok then
		warn("[Ironhold] Slice 1 removal failed: " .. tostring(err))
	end
end)

print("[Ironhold] Slice 1 plugin loaded. Version " .. tostring(SLICE_VERSION) .. ".")
