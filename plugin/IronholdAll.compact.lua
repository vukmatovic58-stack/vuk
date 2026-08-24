local SCAFFOLD_ATTRIBUTE = "IronholdScaffold"
local OWNED_ATTRIBUTE = "IronholdScaffoldScript"
local BUILD_VERSION = 1
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterPlayerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
if not StarterPlayerScripts then
	StarterPlayerScripts = Instance.new("Folder")
	StarterPlayerScripts.Name = "StarterPlayerScripts"
	StarterPlayerScripts.Parent = StarterPlayer
end
local SOURCES = {}
SOURCES["ReplicatedStorage_Ironhold_Config_GameConfig"] = [==[
local GameConfig = {}
GameConfig.SchemaVersion = 1
GameConfig.Debug = false
GameConfig.Economy = {
	StartingCoins = 150,
	StartingOre = 0,
	MaxCoins = 1e15,
	MaxOre = 1e12,
	MaxIngots = 1e12,
	MaxGems = 1e9,
	MaxBuildingLevel = 250,
	CostGrowthDefault = 1.12,
	CoreRepairCostPerHp = 0.6,
	CoreMaxHp = 1000,
}
GameConfig.Offline = {
	Enabled = true,
	Efficiency = 0.5,
	MaxSeconds = 8 * 3600,
	ClaimCooldownSeconds = 60,
}
GameConfig.Buildings = {
	Core = {
		DisplayName = "Core", Category = "utility", BaseCost = 0, CostGrowth = 1.0,
		UnlockWave = 0, FootprintX = 3, FootprintY = 3, MaxPerPlot = 1, Hp = 1000,
	},
	Miner = {
		DisplayName = "Miner", Category = "production", BaseCost = 50, CostGrowth = 1.12,
		UnlockWave = 0, FootprintX = 2, FootprintY = 2, MaxPerPlot = 25, Hp = 120,
		Produces = { Resource = "Ore", PerSecond = 2 },
	},
	Conveyor = {
		DisplayName = "Conveyor", Category = "production", BaseCost = 35, CostGrowth = 1.12,
		UnlockWave = 0, FootprintX = 1, FootprintY = 1, MaxPerPlot = 60, Hp = 60,
	},
	Refinery = {
		DisplayName = "Refinery", Category = "production", BaseCost = 180, CostGrowth = 1.12,
		UnlockWave = 2, FootprintX = 3, FootprintY = 2, MaxPerPlot = 12, Hp = 220,
		Converts = { Input = "Ore", Output = "Ingots", InputPerSecond = 4, OutputPerSecond = 1 },
	},
	Forge = {
		DisplayName = "Forge", Category = "production", BaseCost = 420, CostGrowth = 1.12,
		UnlockWave = 4, FootprintX = 3, FootprintY = 3, MaxPerPlot = 8, Hp = 300,
		Converts = { Input = "Ingots", Output = "Coins", InputPerSecond = 1, OutputPerSecond = 12 },
	},
	Generator = {
		DisplayName = "Generator", Category = "utility", BaseCost = 260, CostGrowth = 1.12,
		UnlockWave = 3, FootprintX = 2, FootprintY = 2, MaxPerPlot = 10, Hp = 180,
		Power = 10,
	},
	Wall = {
		DisplayName = "Wall", Category = "defense", BaseCost = 90, CostGrowth = 1.10,
		UnlockWave = 1, FootprintX = 1, FootprintY = 1, MaxPerPlot = 80, Hp = 600,
	},
	Turret = {
		DisplayName = "Turret", Category = "defense", BaseCost = 240, CostGrowth = 1.12,
		UnlockWave = 1, FootprintX = 1, FootprintY = 1, MaxPerPlot = 20, Hp = 260,
		Defense = { Damage = 8, Range = 45, FireRate = 1.2, PowerCost = 2 },
	},
}
GameConfig.Waves = {
	DaySeconds = 150,
	SiegeSeconds = 90,
	SettleSeconds = 15,
	BaseEnemyHp = 30,
	HpGrowth = 1.11,
	RewardBase = 25,
	RewardGrowth = 1.10,
	SpawnCountBase = 4,
	SpawnCountPerWave = 1,
	SpawnCountMax = 40,
	BossEveryNWaves = 5,
	PrestigePromptWave = 25,
}
GameConfig.Enemies = {
	Scout = { Hp = 1.0, Speed = 14, Damage = 6, Reward = 1.0 },
	Brute = { Hp = 3.2, Speed = 9, Damage = 18, Reward = 2.5 },
	SiegeRam = { Hp = 6.0, Speed = 7, Damage = 45, Reward = 5.0 },
	Warlord = { Hp = 40.0, Speed = 8, Damage = 60, Reward = 50.0 },
}
GameConfig.Prestige = {
	RequiredWave = 25,
	MultiplierPerPrestige = 0.10,
	KeepsBuildings = false,
	KeepsCosmetics = true,
}
GameConfig.Persistence = {
	ProfileStoreName = "IronholdProfiles_v1",
	LockStoreName = "IronholdLocks_v1",
	ReceiptStoreName = "IronholdReceipts_v1",
	SaveIntervalSeconds = 60,
	MaxRetries = 4,
	RetryBaseDelay = 0.5,
	LockTtlSeconds = 30,
	LockHeartbeatSeconds = 10,
	ShutdownBudgetSeconds = 20,
}
GameConfig.Products = {
	CoinPackSmall = { ProductId = 0, Currency = "Coins", Amount = 5000 },
	CoinPackLarge = { ProductId = 0, Currency = "Coins", Amount = 30000 },
	GemPack = { ProductId = 0, Currency = "Gems", Amount = 100 },
}
GameConfig.Daily = {
	Enabled = true,
	BaseCoins = 750,
	StreakBonusPerDay = 250,
	MaxStreakBonus = 2500,
	ClaimIntervalSeconds = 20 * 3600,
	StreakResetSeconds = 44 * 3600,
}
GameConfig.Trading = {
	Enabled = false,
	MinCoins = 1,
	MaxCoinsPerTrade = 1e9,
	OfferTimeoutSeconds = 60,
}
GameConfig.Security = {
	RateLimits = {
		PlaceBuilding = { Max = 8, WindowSeconds = 1 },
		UpgradeBuilding = { Max = 10, WindowSeconds = 1 },
		RemoveBuilding = { Max = 8, WindowSeconds = 1 },
		RepairCore = { Max = 4, WindowSeconds = 1 },
		ClaimOfflineEarnings = { Max = 2, WindowSeconds = 60 },
		RegisterHit = { Max = 30, WindowSeconds = 1 },
		RequestTrade = { Max = 3, WindowSeconds = 30 },
		RespondTrade = { Max = 10, WindowSeconds = 5 },
		RequestPrestige = { Max = 2, WindowSeconds = 30 },
		ClaimDaily = { Max = 2, WindowSeconds = 30 },
	},
	Placement = { MaxCellDistanceFromCore = 60 },
	Combat = {
		MaxHitDistance = 300,
		HitTimestampToleranceSeconds = 0.35,
		MaxHitsPerTargetPerSecond = 12,
	},
}
GameConfig.Flags = {
	TradingEnabled = false,
	OfflineClaimEnabled = true,
	PrestigeEnabled = true,
	MonetizationEnabled = false,
	DailyEnabled = true,
	DebugRemotes = false,
}
return GameConfig
]==]
SOURCES["ReplicatedStorage_Ironhold_Shared_Validators"] = [==[
local Validators = {}
function Validators.isFiniteNumber(value)
	if type(value) ~= "number" then
		return false
	end
	if value ~= value then
		return false
	end
	return value ~= math.huge and value ~= -math.huge
end
function Validators.numberInRange(value, minValue, maxValue)
	if not Validators.isFiniteNumber(value) then
		return false
	end
	return value >= minValue and value <= maxValue
end
function Validators.integerInRange(value, minValue, maxValue)
	if not Validators.numberInRange(value, minValue, maxValue) then
		return false
	end
	return math.floor(value) == value
end
function Validators.stringId(value, maxLength)
	if type(value) ~= "string" then
		return false
	end
	if #value == 0 or #value > maxLength then
		return false
	end
	return value:match("^[%w_]+$") ~= nil
end
function Validators.isBoolean(value)
	return type(value) == "boolean"
end
function Validators.tableWithMaxEntries(value, maxEntries)
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for _ in pairs(value) do
		count = count + 1
		if count > maxEntries then
			return false
		end
	end
	return true
end
function Validators.clampNumber(value, minValue, maxValue)
	if not Validators.isFiniteNumber(value) then
		return minValue
	end
	if value < minValue then
		return minValue
	end
	if value > maxValue then
		return maxValue
	end
	return value
end
return Validators
]==]
SOURCES["ReplicatedStorage_Ironhold_Shared_RateLimiter"] = [==[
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
function RateLimiter:Forget(key)
	self.Hits[key] = nil
end
return RateLimiter
]==]
SOURCES["ReplicatedStorage_Ironhold_Shared_Grid"] = [==[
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
function Grid.footprintOffset(cellX, cellY, footprintX, footprintY)
	local centreX = (cellX + (footprintX - 1) * 0.5) - (Grid.PlotCells + 1) * 0.5
	local centreY = (cellY + (footprintY - 1) * 0.5) - (Grid.PlotCells + 1) * 0.5
	return Vector3.new(centreX * Grid.CellSize, 0, centreY * Grid.CellSize)
end
function Grid.cellToWorld(origin, cellX, cellY, footprintX, footprintY)
	return origin + Grid.footprintOffset(cellX, cellY, footprintX or 1, footprintY or 1)
end
function Grid.worldToCell(origin, worldPosition)
	local relative = worldPosition - origin.Position
	local centre = (Grid.PlotCells + 2) * 0.5
	return math.floor(relative.X / Grid.CellSize + centre), math.floor(relative.Z / Grid.CellSize + centre)
end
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
SOURCES["ReplicatedStorage_Ironhold_Shared_Progression"] = [==[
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
SOURCES["ServerScriptService_Ironhold_Services_EconomyService"] = [==[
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
function EconomyService.canAfford(player, currency, amount)
	if not MAX_CURRENCY[currency] then
		return false
	end
	if type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false
	end
	return EconomyService.get(player, currency) >= amount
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
SOURCES["ServerScriptService_Ironhold_Services_PlotService"] = [==[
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
SOURCES["ServerScriptService_Ironhold_Services_BuildingService"] = [==[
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
	billboard.Size = UDim2.fromOffset(160, 36)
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
			record.Label.Text = ("%s Lv %d  %d/%d"):format(
				def.DisplayName, record.Level, math.max(0, math.floor(record.Hp)), record.MaxHp)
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
		Hp = def.Hp,
		MaxHp = def.Hp,
		Model = part,
		Label = label,
	}
	refreshLabel(buildingsByPlayer[player.UserId]["core"])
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
			Hp = math.max(0, math.floor(record.Hp)),
			MaxHp = record.MaxHp,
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
function BuildingService.damage(player, uid, amount)
	if not Validators.stringId(uid, 32) or uid == "core" then
		return false
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false
	end
	local record = findRecord(player, uid)
	if not record then
		return false
	end
	record.Hp = record.Hp - amount
	if record.Hp > 0 then
		refreshLabel(record)
		emitChange(player)
		return false
	end
	local plot = PlotService.get(player)
	local def = config.Buildings[record.DefId]
	if plot and def then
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
		Hp = def.Hp,
		MaxHp = def.Hp,
		Model = part,
		Label = label,
	}
	refreshLabel(records[uid])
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
	record.MaxHp = def.Hp * record.Level
	record.Hp = record.MaxHp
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
function BuildingService.repairCore(player, amount)
	local record = findRecord(player, "core")
	if not record then
		return false, "NO_CORE"
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false, "INVALID_AMOUNT"
	end
	local cost = math.ceil(amount * config.Economy.CoreRepairCostPerHp)
	local paid, reason = EconomyService.spend(player, "Coins", cost)
	if not paid then
		return false, reason or "INSUFFICIENT_FUNDS"
	end
	record.Hp = math.min(record.MaxHp, record.Hp + amount)
	refreshLabel(record)
	emitChange(player)
	return true
end
function BuildingService.restore(player, defId, level, cellX, cellY)
	if type(defId) ~= "string" then
		return false
	end
	local def = config.Buildings[defId]
	if not def or defId == "Core" then
		return false
	end
	local plot = PlotService.get(player)
	local records = buildingsByPlayer[player.UserId]
	if not plot or not records then
		return false
	end
	local footprintX = def.FootprintX or 1
	local footprintY = def.FootprintY or 1
	if not Grid.isFootprintInRange(cellX, cellY, footprintX, footprintY) then
		return false
	end
	if not PlotService.areCellsFree(plot, cellX, cellY, footprintX, footprintY) then
		return false
	end
	if PlotService.countDefinition(records, defId) >= (def.MaxPerPlot or 1) then
		return false
	end
	local safeLevel = math.clamp(math.floor(level or 1), 1, config.Economy.MaxBuildingLevel)
	uidCounter = uidCounter + 1
	local uid = "b" .. tostring(uidCounter)
	local world = Grid.cellToWorld(plot.Origin, cellX, cellY, footprintX, footprintY)
	local part, label = createVisual(def, world, safeLevel)
	part:SetAttribute("IronholdUid", uid)
	part.Parent = plot.Model
	PlotService.occupy(plot, uid, cellX, cellY, footprintX, footprintY)
	records[uid] = {
		Uid = uid,
		DefId = defId,
		Level = safeLevel,
		CellX = cellX,
		CellY = cellY,
		Hp = def.Hp * safeLevel,
		MaxHp = def.Hp * safeLevel,
		Model = part,
		Label = label,
	}
	refreshLabel(records[uid])
	return true
end
function BuildingService.resetPlot(player)
	local records = buildingsByPlayer[player.UserId]
	local plot = PlotService.get(player)
	if not records then
		return 0
	end
	local removed = 0
	for uid, record in pairs(records) do
		if uid ~= "core" then
			local def = config.Buildings[record.DefId]
			if plot and def then
				PlotService.release(plot, record.CellX, record.CellY, def.FootprintX or 1, def.FootprintY or 1)
			end
			if record.Model then
				record.Model:Destroy()
			end
			records[uid] = nil
			removed = removed + 1
		end
	end
	emitChange(player)
	return removed
end
return BuildingService
]==]
SOURCES["ServerScriptService_Ironhold_Services_ProductionService"] = [==[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local WAIT_TIMEOUT = 10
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
			local prestigeMultiplier = 1
			local oreRate = sumRate(producers) * bonus * prestigeMultiplier
			if oreRate > 0 then
				EconomyService.earn(player, "Ore", oreRate * deltaTime)
			end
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
						local fraction = consumed / refineDemand
						local produced = refineRatio * deltaTime * fraction
						EconomyService.earn(player, "Ingots", produced)
						ingotsRate = refineRatio * fraction
					end
				end
			end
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
SOURCES["ServerScriptService_Ironhold_Services_ProgressionService"] = [==[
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
]==]
SOURCES["ServerScriptService_Ironhold_Services_EnemyService"] = [==[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WAIT_TIMEOUT = 10
local ATTACK_INTERVAL = 1.0
local ATTACK_RANGE = 6
local SPAWN_MARGIN = 6
local ENEMY_HEIGHT = 3
local ironholdRoot = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local shared = ironholdRoot and ironholdRoot:WaitForChild("Shared", WAIT_TIMEOUT)
local function requireOrFail(container, name)
	local found = container:WaitForChild(name, WAIT_TIMEOUT)
	if not found then
		error("[Ironhold] EnemyService: missing dependency " .. tostring(name), 0)
	end
	return require(found)
end
local Progression = requireOrFail(shared, "Progression")
local Grid = requireOrFail(shared, "Grid")
local EnemyService = {}
local config = nil
local enemiesByPlayer = {}
local uidCounter = 0
local attackTarget = nil
local ARCHETYPE_COLOR = {
	Scout = Color3.fromRGB(214, 122, 92),
	Brute = Color3.fromRGB(168, 74, 74),
	SiegeRam = Color3.fromRGB(126, 92, 168),
	Warlord = Color3.fromRGB(226, 196, 84),
}
function EnemyService.init(gameConfig)
	config = gameConfig
end
function EnemyService.setAttackHandler(handler)
	attackTarget = handler
end
function EnemyService.setup(player)
	enemiesByPlayer[player.UserId] = {}
end
function EnemyService.teardown(player)
	local enemies = enemiesByPlayer[player.UserId]
	if enemies then
		for _, enemy in pairs(enemies) do
			if enemy.Part then
				enemy.Part:Destroy()
			end
		end
	end
	enemiesByPlayer[player.UserId] = nil
end
function EnemyService.clear(player)
	local enemies = enemiesByPlayer[player.UserId]
	if not enemies then
		return
	end
	for uid, enemy in pairs(enemies) do
		if enemy.Part then
			enemy.Part:Destroy()
		end
		enemies[uid] = nil
	end
end
function EnemyService.aliveCount(player)
	local enemies = enemiesByPlayer[player.UserId]
	if not enemies then
		return 0
	end
	local count = 0
	for _ in pairs(enemies) do
		count = count + 1
	end
	return count
end
local function pickArchetype(wave)
	local roll = math.random()
	if wave % config.Waves.BossEveryNWaves == 0 then
		return "Warlord"
	end
	if wave < 3 then
		return "Scout"
	end
	if roll < 0.6 then
		return "Scout"
	elseif roll < 0.85 then
		return "Brute"
	else
		return "SiegeRam"
	end
end
function EnemyService.spawnWave(player, wave, plot)
	local enemies = enemiesByPlayer[player.UserId]
	if not enemies or not plot then
		return 0
	end
	local count = Progression.waveSpawnCount(config, wave)
	local hpBase = Progression.waveEnemyHp(config, wave)
	local halfPlot = Grid.plotSize() * 0.5 - SPAWN_MARGIN
	local spawned = 0
	for _ = 1, count do
		local archetypeName = pickArchetype(wave)
		local archetype = config.Enemies[archetypeName]
		if archetype then
			local uid = "e" .. tostring(uidCounter + 1)
			uidCounter = uidCounter + 1
			local angle = math.random() * math.pi * 2
			local spawnPosition = plot.Origin.Position
				+ Vector3.new(math.cos(angle) * halfPlot, ENEMY_HEIGHT * 0.5, math.sin(angle) * halfPlot)
			local part = Instance.new("Part")
			part.Name = "Enemy_" .. archetypeName
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.new(ENEMY_HEIGHT, ENEMY_HEIGHT, ENEMY_HEIGHT)
			part.CFrame = CFrame.new(spawnPosition)
			part.Anchored = true
			part.CanCollide = false
			part.Material = Enum.Material.Neon
			part.Color = ARCHETYPE_COLOR[archetypeName] or Color3.fromRGB(200, 90, 90)
			part:SetAttribute("IronholdEnemyUid", uid)
			part.Parent = plot.Model
			local maxHp = hpBase * archetype.Hp
			enemies[uid] = {
				Uid = uid,
				Archetype = archetypeName,
				Hp = maxHp,
				MaxHp = maxHp,
				Speed = archetype.Speed,
				Damage = archetype.Damage,
				Reward = archetype.Reward,
				AttackTimer = 0,
				Part = part,
			}
			spawned = spawned + 1
		end
	end
	return spawned
end
function EnemyService.damage(player, uid, amount)
	local enemies = enemiesByPlayer[player.UserId]
	if not enemies then
		return false
	end
	local enemy = enemies[uid]
	if not enemy then
		return false
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false
	end
	enemy.Hp = enemy.Hp - amount
	if enemy.Hp > 0 then
		return false
	end
	if enemy.Part then
		enemy.Part:Destroy()
	end
	enemies[uid] = nil
	return true
end
function EnemyService.getReward(player, uid)
	local enemies = enemiesByPlayer[player.UserId]
	local enemy = enemies and enemies[uid]
	return enemy and enemy.Reward or 0
end
local plotProvider = nil
function EnemyService.setPlotProvider(provider)
	plotProvider = provider
end
function EnemyService.update(deltaTime)
	if type(deltaTime) ~= "number" or deltaTime ~= deltaTime or deltaTime <= 0 then
		return
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local enemies = enemiesByPlayer[player.UserId]
		if enemies then
			local plot = plotProvider and plotProvider(player) or nil
			if plot then
				local corePosition = plot.Origin.Position
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				for uid, enemy in pairs(enemies) do
					if enemy.Part then
						local filter = { enemy.Part }
						if player.Character then
							table.insert(filter, player.Character)
						end
						params.FilterDescendantsInstances = filter
						local partPosition = enemy.Part.Position
						local toCore = corePosition - partPosition
						local flat = Vector3.new(toCore.X, 0, toCore.Z)
						local distance = flat.Magnitude
						if distance <= ATTACK_RANGE then
							enemy.AttackTimer = enemy.AttackTimer + deltaTime
							if enemy.AttackTimer >= ATTACK_INTERVAL then
								enemy.AttackTimer = 0
								if attackTarget then
									attackTarget(player, "core", enemy.Damage)
								end
							end
						else
							local step = math.min(enemy.Speed * deltaTime, distance)
							local direction = flat.Unit
							local probe = workspace:Raycast(
								partPosition, direction * (step + ENEMY_HEIGHT), params)
							local blocker = probe and probe.Instance or nil
							local blockerUid = blocker and blocker:GetAttribute("IronholdUid") or nil
							if blockerUid and attackTarget then
								enemy.AttackTimer = enemy.AttackTimer + deltaTime
								if enemy.AttackTimer >= ATTACK_INTERVAL then
									enemy.AttackTimer = 0
									attackTarget(player, blockerUid, enemy.Damage)
								end
							else
								enemy.Part.CFrame = enemy.Part.CFrame + direction * step
							end
						end
					end
				end
			end
		end
	end
end
return EnemyService
]==]
SOURCES["ServerScriptService_Ironhold_Services_WaveDirector"] = [==[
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
]==]
SOURCES["ServerScriptService_Ironhold_Services_CombatService"] = [==[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local WAIT_TIMEOUT = 10
local TUNING = {
	PlayerDamage = 12,
	KillRewardBase = 10,
}
local function requireOrFail(container, name)
	local found = container:WaitForChild(name, WAIT_TIMEOUT)
	if not found then
		error("[Ironhold] CombatService: missing dependency " .. tostring(name), 0)
	end
	return require(found)
end
local ironholdRoot = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local shared = ironholdRoot and ironholdRoot:WaitForChild("Shared", WAIT_TIMEOUT)
if not shared then
	error("[Ironhold] CombatService: Shared is missing", 0)
end
local Validators = requireOrFail(shared, "Validators")
local Progression = requireOrFail(shared, "Progression")
local RateLimiter = requireOrFail(shared, "RateLimiter")
local services = ServerScriptService:WaitForChild("Services", WAIT_TIMEOUT)
if not services then
	error("[Ironhold] CombatService: Services is missing", 0)
end
local EconomyService = requireOrFail(services, "EconomyService")
local BuildingService = requireOrFail(services, "BuildingService")
local EnemyService = requireOrFail(services, "EnemyService")
local PlotService = requireOrFail(services, "PlotService")
local CombatService = {}
local config = nil
local hitLimiter = nil
local turretCooldowns = {}
function CombatService.init(gameConfig)
	config = gameConfig
	hitLimiter = RateLimiter.new(config.Security.Combat.MaxHitsPerTargetPerSecond, 1)
end
function CombatService.setup(player)
	turretCooldowns[player.UserId] = {}
end
function CombatService.teardown(player)
	turretCooldowns[player.UserId] = nil
end
local function nearestEnemy(player, origin, range)
	local best = nil
	local bestDistance = range
	local plot = PlotService.get(player)
	if not plot then
		return nil
	end
	for _, child in ipairs(plot.Model:GetChildren()) do
		local uid = child:GetAttribute("IronholdEnemyUid")
		if uid then
			local distance = (child.Position - origin).Magnitude
			if distance <= bestDistance then
				bestDistance = distance
				best = uid
			end
		end
	end
	return best
end
function CombatService.update(deltaTime)
	if type(deltaTime) ~= "number" or deltaTime ~= deltaTime or deltaTime <= 0 then
		return
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local cooldowns = turretCooldowns[player.UserId]
		local records = BuildingService.getRecords(player)
		if cooldowns and records then
			local plot = PlotService.get(player)
			local plotOrigin = plot and plot.Origin.Position or Vector3.new(0, 0, 0)
			for uid, record in pairs(records) do
				local def = config.Buildings[record.DefId]
				if def and def.Defense and record.Model then
					local interval = 1 / math.max(0.05, def.Defense.FireRate)
					local remaining = (cooldowns[uid] or 0) - deltaTime
					if remaining <= 0 then
						local target = nearestEnemy(player, record.Model.Position, def.Defense.Range)
						if target then
							local damage = def.Defense.Damage * Progression.rateMultiplier(record.Level)
							local rewardMultiplier = EnemyService.getReward(player, target)
							local killed = EnemyService.damage(player, target, damage)
							if killed then
								EconomyService.earn(player, "Coins", TUNING.KillRewardBase * rewardMultiplier)
							end
							cooldowns[uid] = interval
						else
							cooldowns[uid] = 0
						end
					else
						cooldowns[uid] = remaining
					end
				end
			end
		end
	end
end
function CombatService.registerHit(player, targetUid, hitPosition)
	if not Validators.stringId(targetUid, 32) then
		return false, "INVALID_TARGET"
	end
	if typeof(hitPosition) ~= "Vector3" then
		return false, "INVALID_POSITION"
	end
	if hitPosition.X ~= hitPosition.X or hitPosition.Y ~= hitPosition.Y or hitPosition.Z ~= hitPosition.Z then
		return false, "NON_FINITE_POSITION"
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false, "NO_CHARACTER"
	end
	local distance = (root.Position - hitPosition).Magnitude
	if distance > config.Security.Combat.MaxHitDistance then
		return false, "OUT_OF_RANGE"
	end
	local key = tostring(player.UserId) .. ":" .. targetUid
	if not hitLimiter:Allow(key, os.clock()) then
		return false, "RATE_LIMITED"
	end
	local rewardMultiplier = EnemyService.getReward(player, targetUid)
	local killed = EnemyService.damage(player, targetUid, TUNING.PlayerDamage)
	if killed then
		EconomyService.earn(player, "Coins", TUNING.KillRewardBase * rewardMultiplier)
	end
	return true
end
return CombatService
]==]
SOURCES["ServerScriptService_Ironhold_Services_PersistenceService"] = [==[
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local WAIT_TIMEOUT = 10
local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end
local root = waitFor(ReplicatedStorage, "Ironhold")
local services = waitFor(ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT), "Services")
local EconomyService = require(waitFor(services, "EconomyService"))
local ProgressionService = require(waitFor(services, "ProgressionService"))
local BuildingService = require(waitFor(services, "BuildingService"))
local ProductionService = require(waitFor(services, "ProductionService"))
local PersistenceService = {}
local config = nil
local profileStore = nil
local lockStore = nil
local sessions = {}
local function newSession()
	return {
		Loaded = false,
		ReadOnly = true,
		LockToken = nil,
		PendingOffline = 0,
		LastSaveUnix = 0,
	}
end
function PersistenceService.init(gameConfig)
	config = gameConfig
	local ok, err = pcall(function()
		profileStore = DataStoreService:GetDataStore(config.Persistence.ProfileStoreName)
		lockStore = DataStoreService:GetDataStore(config.Persistence.LockStoreName)
	end)
	if not ok then
		warn("[Ironhold] PersistenceService: could not open data stores: " .. tostring(err))
	end
end
local function defaultProfile()
	return {
		schemaVersion = 1,
		lastSeenUnix = 0,
		currency = { Coins = 0, Ore = 0, Ingots = 0, Gems = 0 },
		progression = { Wave = 0, BestWave = 0, Prestiges = 0 },
		buildings = {},
		rates = { Coins = 0 },
		daily = { Streak = 0, LastClaimUnix = 0 },
	}
end
local function isNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end
local function validateProfile(raw)
	local clean = defaultProfile()
	if type(raw) ~= "table" then
		return clean, false
	end
	local knownSchema = raw.schemaVersion == 1
	if not knownSchema then
		return clean, false
	end
	if type(raw.currency) == "table" then
		for _, currency in ipairs({ "Coins", "Ore", "Ingots", "Gems" }) do
			if isNumber(raw.currency[currency]) and raw.currency[currency] >= 0 then
				clean.currency[currency] = raw.currency[currency]
			end
		end
	end
	if type(raw.progression) == "table" then
		for _, key in ipairs({ "Wave", "BestWave", "Prestiges" }) do
			if isNumber(raw.progression[key]) and raw.progression[key] >= 0 then
				clean.progression[key] = math.floor(raw.progression[key])
			end
		end
	end
	if isNumber(raw.lastSeenUnix) and raw.lastSeenUnix >= 0 then
		clean.lastSeenUnix = math.floor(raw.lastSeenUnix)
	end
	if type(raw.rates) == "table" and isNumber(raw.rates.Coins) and raw.rates.Coins >= 0 then
		clean.rates.Coins = raw.rates.Coins
	end
	if type(raw.daily) == "table" then
		if isNumber(raw.daily.Streak) and raw.daily.Streak >= 0 then
			clean.daily.Streak = math.floor(raw.daily.Streak)
		end
		if isNumber(raw.daily.LastClaimUnix) and raw.daily.LastClaimUnix >= 0 then
			clean.daily.LastClaimUnix = math.floor(raw.daily.LastClaimUnix)
		end
	end
	if type(raw.buildings) == "table" then
		local count = 0
		for _, entry in ipairs(raw.buildings) do
			if count >= 400 then
				break
			end
			if type(entry) == "table"
				and type(entry.DefId) == "string"
				and isNumber(entry.Level)
				and isNumber(entry.CellX)
				and isNumber(entry.CellY) then
				table.insert(clean.buildings, {
					DefId = entry.DefId,
					Level = math.floor(entry.Level),
					CellX = math.floor(entry.CellX),
					CellY = math.floor(entry.CellY),
				})
				count = count + 1
			end
		end
	end
	return clean, true
end
local function withRetry(label, fn)
	local attempts = 0
	local maxRetries = config.Persistence.MaxRetries
	while true do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		attempts = attempts + 1
		if attempts > maxRetries then
			warn(("[Ironhold] Persistence: %s failed after %d attempts: %s"):format(
				label, attempts, tostring(result)))
			return false, result
		end
		local delay = config.Persistence.RetryBaseDelay * (2 ^ (attempts - 1))
		delay = delay + math.random() * 0.25
		task.wait(math.min(delay, 5))
	end
end
local function acquireLock(player)
	if not lockStore then
		return false, nil
	end
	local token = tostring(os.clock()) .. ":" .. tostring(player.UserId) .. ":" .. tostring(math.random(1, 999999))
	local acquired = false
	local ok = withRetry("acquireLock " .. player.Name, function()
		lockStore:UpdateAsync("lock_" .. tostring(player.UserId), function(current)
			local now = os.time()
			if type(current) == "table" and isNumber(current.expires) and current.expires > now then
				return current
			end
			acquired = true
			return { token = token, expires = now + config.Persistence.LockTtlSeconds }
		end)
	end)
	if not ok then
		return false, nil
	end
	if not acquired then
		return false, nil
	end
	return true, token
end
local function heartbeatLock(player, token)
	task.spawn(function()
		while player.Parent and sessions[player.UserId] and sessions[player.UserId].LockToken == token do
			task.wait(config.Persistence.LockHeartbeatSeconds)
			if not (player.Parent and sessions[player.UserId] and sessions[player.UserId].LockToken == token) then
				return
			end
			pcall(function()
				lockStore:UpdateAsync("lock_" .. tostring(player.UserId), function(current)
					if type(current) == "table" and current.token == token then
						return { token = token, expires = os.time() + config.Persistence.LockTtlSeconds }
					end
					return current
				end)
			end)
		end
	end)
end
local function releaseLock(player, token)
	if not lockStore or not token then
		return
	end
	pcall(function()
		lockStore:UpdateAsync("lock_" .. tostring(player.UserId), function(current)
			if type(current) == "table" and current.token == token then
				return nil
			end
			return current
		end)
	end)
end
function PersistenceService.isReadOnly(player)
	local session = sessions[player.UserId]
	return not session or session.ReadOnly
end
function PersistenceService.getPendingOffline(player)
	local session = sessions[player.UserId]
	return session and session.PendingOffline or 0
end
function PersistenceService.getDaily(player)
	local session = sessions[player.UserId]
	if not session or not session.Profile then
		return { Streak = 0, LastClaimUnix = 0 }
	end
	return session.Profile.daily
end
function PersistenceService.setDaily(player, streak, lastClaimUnix)
	local session = sessions[player.UserId]
	if not session or not session.Profile then
		return
	end
	session.Profile.daily.Streak = streak
	session.Profile.daily.LastClaimUnix = lastClaimUnix
end
local function applyProfile(player, profile)
	EconomyService.setup(player, 0)
	for _, currency in ipairs({ "Coins", "Ore", "Ingots", "Gems" }) do
		local amount = profile.currency[currency]
		if amount and amount > 0 then
			EconomyService.earn(player, currency, amount)
		end
	end
	ProgressionService.setup(player)
	ProgressionService.restore(player, profile.progression)
	for _, entry in ipairs(profile.buildings) do
		BuildingService.restore(player, entry.DefId, entry.Level, entry.CellX, entry.CellY)
	end
end
local function computeOffline(profile)
	if not config.Offline.Enabled then
		return 0
	end
	local lastSeen = profile.lastSeenUnix
	if lastSeen <= 0 then
		return 0
	end
	local delta = os.time() - lastSeen
	if delta <= 0 then
		return 0
	end
	delta = math.min(delta, config.Offline.MaxSeconds)
	local rate = profile.rates.Coins or 0
	if rate <= 0 then
		return 0
	end
	return math.floor(rate * delta * config.Offline.Efficiency)
end
function PersistenceService.setup(player)
	local session = newSession()
	sessions[player.UserId] = session
	if not profileStore then
		session.Profile = defaultProfile()
		session.Loaded = true
		session.ReadOnly = true
		applyProfile(player, session.Profile)
		return
	end
	local locked, token = acquireLock(player)
	if not locked then
		warn(("[Ironhold] %s could not acquire a session lock; joining read-only."):format(player.Name))
		session.Profile = defaultProfile()
		session.Loaded = true
		session.ReadOnly = true
		applyProfile(player, session.Profile)
		return
	end
	session.LockToken = token
	local ok, raw = withRetry("load " .. player.Name, function()
		return profileStore:GetAsync("profile_" .. tostring(player.UserId))
	end)
	if not ok then
		warn(("[Ironhold] %s profile load failed; staying read-only to protect stored data."):format(player.Name))
		session.Profile = defaultProfile()
		session.Loaded = false
		session.ReadOnly = true
		applyProfile(player, session.Profile)
		heartbeatLock(player, token)
		return
	end
	local profile, valid = validateProfile(raw)
	if raw ~= nil and not valid then
		warn(("[Ironhold] %s profile failed validation; using defaults but preserving stored data."):format(player.Name))
	end
	session.Profile = profile
	session.Loaded = true
	session.ReadOnly = false
	session.PendingOffline = computeOffline(profile)
	applyProfile(player, profile)
	heartbeatLock(player, token)
end
function PersistenceService.claimOffline(player)
	local session = sessions[player.UserId]
	if not session or session.ReadOnly then
		return 0, "READ_ONLY"
	end
	local pending = session.PendingOffline
	if pending <= 0 then
		return 0, "NOTHING_PENDING"
	end
	session.PendingOffline = 0
	EconomyService.earn(player, "Coins", pending)
	return pending
end
function PersistenceService.buildSaveData(player)
	local session = sessions[player.UserId]
	if not session or not session.Profile then
		return nil
	end
	local buildings = {}
	local records = BuildingService.getRecords(player)
	if records then
		for _, record in pairs(records) do
			if record.Uid ~= "core" then
				table.insert(buildings, {
					DefId = record.DefId,
					Level = record.Level,
					CellX = record.CellX,
					CellY = record.CellY,
				})
			end
		end
	end
	local progression = ProgressionService.getSnapshot(player)
	local currency = EconomyService.getSnapshot(player)
	local rates = ProductionService.getRates(player)
	session.Profile.currency = currency
	session.Profile.progression = progression
	session.Profile.buildings = buildings
	session.Profile.rates = { Coins = rates.Coins or 0 }
	session.Profile.lastSeenUnix = os.time()
	return session.Profile
end
function PersistenceService.save(player)
	local session = sessions[player.UserId]
	if not session or session.ReadOnly or not session.Loaded then
		return false, "READ_ONLY"
	end
	if not profileStore then
		return false, "NO_STORE"
	end
	local data = PersistenceService.buildSaveData(player)
	if not data then
		return false, "NO_PROFILE"
	end
	local ok = withRetry("save " .. player.Name, function()
		profileStore:UpdateAsync("profile_" .. tostring(player.UserId), function()
			return data
		end)
	end)
	if ok then
		session.LastSaveUnix = os.time()
	end
	return ok
end
function PersistenceService.teardown(player)
	local session = sessions[player.UserId]
	if session then
		if not session.ReadOnly and session.Loaded then
			PersistenceService.save(player)
		end
		releaseLock(player, session.LockToken)
	end
	sessions[player.UserId] = nil
end
task.spawn(function()
	while true do
		local interval = (config and config.Persistence.SaveIntervalSeconds) or 60
		task.wait(interval)
		for _, player in ipairs(Players:GetPlayers()) do
			local session = sessions[player.UserId]
			if session and not session.ReadOnly and session.Loaded then
				PersistenceService.save(player)
			end
		end
	end
end)
return PersistenceService
]==]
SOURCES["ServerScriptService_Ironhold_Services_PrestigeService"] = [==[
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
]==]
SOURCES["ServerScriptService_Ironhold_Services_TradeService"] = [==[
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local Validators = require(waitFor(shared, "Validators"))
local TradeService = {}
local config = nil
local pending = {}
local notifier = nil
function TradeService.init(gameConfig)
	config = gameConfig
end
function TradeService.setNotifier(fn)
	notifier = fn
end
local function notify(player, kind, payload)
	if notifier then
		task.spawn(notifier, player, kind, payload)
	end
end
function TradeService.teardown(player)
	pending[player.UserId] = nil
end
local function expired(entry)
	return os.clock() - entry.Created > config.Trading.OfferTimeoutSeconds
end
function TradeService.request(player, targetUserId, coins)
	if not config.Flags.TradingEnabled or not config.Trading.Enabled then
		return false, "DISABLED"
	end
	if not Validators.integerInRange(targetUserId, 1, 1e12) then
		return false, "INVALID_TARGET"
	end
	if targetUserId == player.UserId then
		return false, "SELF_TRADE"
	end
	if not Validators.integerInRange(coins, config.Trading.MinCoins, config.Trading.MaxCoinsPerTrade) then
		return false, "INVALID_AMOUNT"
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return false, "TARGET_OFFLINE"
	end
	if not EconomyService.canAfford(player, "Coins", coins) then
		return false, "INSUFFICIENT_FUNDS"
	end
	pending[player.UserId] = {
		Other = targetUserId,
		Coins = coins,
		Created = os.clock(),
	}
	notify(target, "Incoming", {
		From = player.Name,
		FromUserId = player.UserId,
		Coins = coins,
	})
	notify(player, "Sent", { To = target.Name, Coins = coins })
	return true
end
function TradeService.respond(player, accept)
	if not config.Flags.TradingEnabled or not config.Trading.Enabled then
		return false, "DISABLED"
	end
	if not Validators.isBoolean(accept) then
		return false, "INVALID_ARGUMENT"
	end
	local senderId = nil
	local entry = nil
	for userId, candidate in pairs(pending) do
		if candidate.Other == player.UserId and not expired(candidate) then
			senderId = userId
			entry = candidate
			break
		end
	end
	if not entry then
		return false, "NO_OFFER"
	end
	pending[senderId] = nil
	if not accept then
		local sender = Players:GetPlayerByUserId(senderId)
		if sender then
			notify(sender, "Declined", { By = player.Name })
		end
		return true
	end
	local sender = Players:GetPlayerByUserId(senderId)
	if not sender then
		return false, "SENDER_LEFT"
	end
	if not EconomyService.canAfford(sender, "Coins", entry.Coins) then
		notify(player, "Failed", { Reason = "SENDER_INSUFFICIENT" })
		return false, "SENDER_INSUFFICIENT"
	end
	local spent = EconomyService.spend(sender, "Coins", entry.Coins)
	if not spent then
		return false, "SPEND_FAILED"
	end
	local granted = EconomyService.earn(player, "Coins", entry.Coins)
	notify(player, "Completed", { From = sender.Name, Coins = granted })
	notify(sender, "Completed", { To = player.Name, Coins = granted })
	return true
end
function TradeService.getState(player)
	local entry = pending[player.UserId]
	if not entry or expired(entry) then
		return { Pending = false }
	end
	local target = Players:GetPlayerByUserId(entry.Other)
	return {
		Pending = true,
		To = target and target.Name or "Unknown",
		Coins = entry.Coins,
	}
end
return TradeService
]==]
SOURCES["ServerScriptService_Ironhold_Services_MonetizationService"] = [==[
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WAIT_TIMEOUT = 10
local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end
local services = waitFor(ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT), "Services")
local EconomyService = require(waitFor(services, "EconomyService"))
local MonetizationService = {}
local config = nil
local receiptStore = nil
function MonetizationService.init(gameConfig)
	config = gameConfig
	local ok, err = pcall(function()
		receiptStore = DataStoreService:GetDataStore(config.Persistence.ReceiptStoreName)
	end)
	if not ok then
		warn("[Ironhold] MonetizationService: receipt store unavailable: " .. tostring(err))
	end
end
local function findProductByProductId(productId)
	for name, product in pairs(config.Products) do
		if product.ProductId == productId then
			return name, product
		end
	end
	return nil, nil
end
local function recordReceipt(purchaseId, data)
	if not receiptStore then
		return false
	end
	local ok = pcall(function()
		receiptStore:UpdateAsync("rcpt_" .. tostring(purchaseId), function(current)
			if current then
				return current
			end
			return data
		end)
	end)
	return ok
end
local function receiptAlreadyRecorded(purchaseId)
	if not receiptStore then
		return nil
	end
	local ok, result = pcall(function()
		return receiptStore:GetAsync("rcpt_" .. tostring(purchaseId))
	end)
	if not ok then
		return nil
	end
	return result ~= nil
end
local function grant(player, productName, product)
	if product.Special == "RepairCore" then
		return true
	end
	if not product.Currency or not product.Amount or product.Amount <= 0 then
		warn("[Ironhold] Monetization: product " .. tostring(productName) .. " has no valid reward.")
		return false
	end
	EconomyService.earn(player, product.Currency, product.Amount)
	return true
end
function MonetizationService.setup()
	if not config.Flags.MonetizationEnabled then
		print("[Ironhold] Monetization disabled by config; ProcessReceipt not installed.")
		return
	end
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		if type(receiptInfo) ~= "table" then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local productName, product = findProductByProductId(receiptInfo.ProductId)
		if not product then
			warn(("[Ironhold] Receipt for unknown product id %s; not granting."):format(
				tostring(receiptInfo.ProductId)))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if product.ProductId == 0 then
			warn("[Ironhold] Product " .. tostring(productName) .. " is not configured (id 0); not granting.")
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local already = receiptAlreadyRecorded(receiptInfo.PurchaseId)
		if already == nil then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if already then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local recorded = recordReceipt(receiptInfo.PurchaseId, {
			ProductId = receiptInfo.ProductId,
			PlayerId = receiptInfo.PlayerId,
			Unix = os.time(),
		})
		if not recorded then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		grant(player, productName, product)
		print(("[Ironhold] Granted %s to %s (purchase %s)."):format(
			productName, player.Name, tostring(receiptInfo.PurchaseId)))
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end
return MonetizationService
]==]
SOURCES["ServerScriptService_Ironhold_Services_LiveService"] = [==[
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
	PersistenceService.setDaily(player, streak, now)
	local granted = EconomyService.earn(player, "Coins", total)
	emit(player)
	print(("[Ironhold] %s claimed daily reward: %d coins (streak %d)."):format(player.Name, granted, streak))
	return true, granted
end
return LiveService
]==]
SOURCES["ServerScriptService_Ironhold_Systems_RemoteGate"] = [==[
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
SOURCES["ServerScriptService_Ironhold_ServerBootstrap"] = [==[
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
	EconomyService.setup(player, Config.Economy.StartingCoins)
	PlotService.setup(player, Grid)
	BuildingService.setup(player)
	ProductionService.teardown(player)
	ProgressionService.setup(player)
	EnemyService.setup(player)
	CombatService.setup(player)
	WaveDirector.setup(player)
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
	for _, player in ipairs(Players:GetPlayers()) do
		local waveState = WaveDirector.getState(player)
		if lastSyncedSecond[player.UserId] ~= waveState.TimeLeft then
			lastSyncedSecond[player.UserId] = waveState.TimeLeft
			dirty[player.UserId] = true
		end
	end
end)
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
]==]
SOURCES["StarterPlayerScripts_Ironhold_Controllers_HudController"] = [==[
local HudController = {}
local gui
local lines = {}
local dailyButton
local prestigeButton
local remotes = nil
local lastSnapshot = nil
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
local function formatClock(seconds)
	local s = math.max(0, math.floor(seconds or 0))
	return ("%d:%02d:00"):format(math.floor(s / 3600), math.floor((s % 3600) / 60))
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
local function makeButton(parent, order, name, color)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(1, -20, 0, 30)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.TextColor3 = Color3.fromRGB(245, 245, 245)
	button.Text = name
	button.LayoutOrder = order
	button.AutoButtonColor = true
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	return button
end
function HudController.init(player, remoteFolder)
	remotes = remoteFolder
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
	frame.Size = UDim2.fromOffset(262, 196)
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
	layout.Padding = UDim.new(0, 3)
	layout.Parent = frame
	lines.Coins = makeRow(frame, 1, "Coins", Color3.fromRGB(255, 208, 92))
	lines.Ore = makeRow(frame, 2, "Ore", Color3.fromRGB(176, 190, 205))
	lines.Ingots = makeRow(frame, 3, "Ingots", Color3.fromRGB(140, 214, 255))
	lines.Rate = makeRow(frame, 4, "Income", Color3.fromRGB(126, 211, 140))
	lines.Offline = makeRow(frame, 5, "Offline", Color3.fromRGB(206, 176, 255))
	dailyButton = makeButton(frame, 6, "Claim daily", Color3.fromRGB(58, 96, 150))
	prestigeButton = makeButton(frame, 7, "Prestige", Color3.fromRGB(126, 74, 150))
	local dailyRemote = remotes and remotes:WaitForChild("ClaimDaily", 10) or nil
	if dailyRemote then
		dailyButton.Activated:Connect(function()
			dailyRemote:FireServer()
		end)
	end
	local prestigeRemote = remotes and remotes:WaitForChild("RequestPrestige", 10) or nil
	if prestigeRemote then
		prestigeButton.Activated:Connect(function()
			prestigeRemote:FireServer()
		end)
	end
	local offlineRemote = remotes and remotes:WaitForChild("ClaimOfflineEarnings", 10) or nil
	if offlineRemote then
		lines.Offline.InputBegan = nil
		lines.Offline.Active = true
	end
	gui.Parent = playerGui
end
function HudController.update(state)
	if not lines.Coins then
		return
	end
	lastSnapshot = state
	local currency = state.Currency or {}
	local rates = state.Rates or {}
	local daily = state.Daily or {}
	local prestige = state.Prestige or {}
	local offline = state.OfflinePending or 0
	lines.Coins.Text = "Coins   " .. formatNumber(currency.Coins)
	lines.Ore.Text = "Ore   " .. formatNumber(currency.Ore)
	lines.Ingots.Text = "Ingots   " .. formatNumber(currency.Ingots)
	lines.Rate.Text = "Income   " .. formatRate(rates.Coins)
	if offline > 0 then
		lines.Offline.Text = "Offline   +" .. formatNumber(offline)
		lines.Offline.Visible = true
	else
		lines.Offline.Visible = false
	end
	if dailyButton then
		if daily.Enabled == false then
			dailyButton.Visible = false
		else
			dailyButton.Visible = true
			if daily.CanClaim then
				dailyButton.Text = "Claim daily  (streak " .. tostring(daily.Streak or 0) .. ")"
				dailyButton.AutoButtonColor = true
			else
				dailyButton.Text = "Daily in " .. formatClock(daily.SecondsUntil)
				dailyButton.AutoButtonColor = false
			end
		end
	end
	if prestigeButton then
		local multiplier = prestige.Multiplier or 1
		if prestige.CanPrestige then
			prestigeButton.Text = ("PRESTIGE  (x%.2f)"):format(multiplier)
			prestigeButton.AutoButtonColor = true
		else
			prestigeButton.Text = ("Prestige at wave %s  (x%.2f)"):format(
				tostring(prestige.RequiredWave or 25), multiplier)
			prestigeButton.AutoButtonColor = false
		end
	end
end
return HudController
]==]
SOURCES["StarterPlayerScripts_Ironhold_Controllers_BuildController"] = [==[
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
SOURCES["StarterPlayerScripts_Ironhold_Controllers_SiegeController"] = [==[
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WAIT_TIMEOUT = 10
local RAY_DISTANCE = 400
local SiegeController = {}
local player = Players.LocalPlayer
local root = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
local remotes = root:WaitForChild("Remotes", WAIT_TIMEOUT)
local registerHit = remotes:WaitForChild("RegisterHit", WAIT_TIMEOUT)
local banner
local phaseLabel
local coreBar
local coreFill
local hintText
local state = { Wave = { Phase = "Day", TimeLeft = 0, Wave = 0, CoreHp = 0, CoreMaxHp = 1 } }
local function formatTime(seconds)
	local s = math.max(0, math.floor(seconds or 0))
	return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end
local function buildRayFilter()
	local filter = {}
	if player.Character then
		table.insert(filter, player.Character)
	end
	return filter
end
local function createUi()
	local playerGui = player:WaitForChild("PlayerGui", WAIT_TIMEOUT)
	if not playerGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "IronholdSiege"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	banner = Instance.new("Frame")
	banner.Name = "WaveBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0)
	banner.Size = UDim2.fromOffset(320, 74)
	banner.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	banner.BackgroundTransparency = 0.2
	banner.BorderSizePixel = 0
	banner.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = banner
	phaseLabel = Instance.new("TextLabel")
	phaseLabel.BackgroundTransparency = 1
	phaseLabel.Size = UDim2.new(1, 0, 0, 28)
	phaseLabel.Position = UDim2.fromOffset(0, 6)
	phaseLabel.Font = Enum.Font.GothamBold
	phaseLabel.TextSize = 18
	phaseLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
	phaseLabel.Text = "DAY  2:30"
	phaseLabel.Parent = banner
	local barBack = Instance.new("Frame")
	barBack.Name = "CoreBar"
	barBack.AnchorPoint = Vector2.new(0.5, 0)
	barBack.Position = UDim2.new(0.5, 0, 0, 38)
	barBack.Size = UDim2.fromOffset(260, 14)
	barBack.BackgroundColor3 = Color3.fromRGB(52, 24, 24)
	barBack.BorderSizePixel = 0
	barBack.Parent = banner
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = barBack
	coreFill = Instance.new("Frame")
	coreFill.Name = "Fill"
	coreFill.Size = UDim2.fromScale(1, 1)
	coreFill.BackgroundColor3 = Color3.fromRGB(120, 214, 140)
	coreFill.BorderSizePixel = 0
	coreFill.Parent = barBack
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = coreFill
	coreBar = barBack
	hintText = Instance.new("TextLabel")
	hintText.BackgroundTransparency = 1
	hintText.Size = UDim2.new(1, 0, 0, 16)
	hintText.Position = UDim2.fromOffset(0, 55)
	hintText.Font = Enum.Font.Gotham
	hintText.TextSize = 12
	hintText.TextColor3 = Color3.fromRGB(180, 186, 198)
	hintText.Text = "Click enemies to shoot"
	hintText.Parent = banner
	gui.Parent = playerGui
end
local function onInputBegan(input, gameProcessed)
	if gameProcessed then
		return
	end
	local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	if not isClick then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local screen = input.Position
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = buildRayFilter()
	local result = workspace:Raycast(ray.Origin, ray.Direction * RAY_DISTANCE, params)
	if not result or not result.Instance then
		return
	end
	local enemyUid = result.Instance:GetAttribute("IronholdEnemyUid")
	if enemyUid then
		registerHit:FireServer(enemyUid, result.Position)
	end
end
function SiegeController.init()
	createUi()
	UserInputService.InputBegan:Connect(onInputBegan)
end
function SiegeController.update(snapshot)
	state.Wave = snapshot.Wave or state.Wave
	local wave = state.Wave
	if not phaseLabel then
		return
	end
	local phase = tostring(wave.Phase or "Day"):upper()
	phaseLabel.Text = ("WAVE %d  |  %s  %s"):format(
		wave.Wave or 0, phase, formatTime(wave.TimeLeft))
	local maxHp = wave.CoreMaxHp or 1
	if maxHp <= 0 then
		maxHp = 1
	end
	local ratio = math.clamp((wave.CoreHp or 0) / maxHp, 0, 1)
	coreFill.Size = UDim2.fromScale(ratio, 1)
	if ratio > 0.6 then
		coreFill.BackgroundColor3 = Color3.fromRGB(120, 214, 140)
	elseif ratio > 0.3 then
		coreFill.BackgroundColor3 = Color3.fromRGB(240, 196, 90)
	else
		coreFill.BackgroundColor3 = Color3.fromRGB(226, 92, 80)
	end
	if wave.Phase == "Siege" then
		hintText.Text = "Click enemies to shoot"
	elseif wave.Phase == "Settle" then
		hintText.Text = tostring(wave.Result or "") .. " - rebuild and repair"
	else
		hintText.Text = "Build. The siege is coming."
	end
end
return SiegeController
]==]
SOURCES["StarterPlayerScripts_Ironhold_ClientBootstrap"] = [==[
local Players = game:GetService("Players")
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
local SiegeController = require(waitFor(controllers, "SiegeController"))
local stateSync = waitFor(remotes, "StateSync")
local localPlayer = Players.LocalPlayer
local function applySnapshot(snapshot)
	if type(snapshot) ~= "table" then
		return
	end
	HudController.update(snapshot)
	BuildController.update(snapshot)
	SiegeController.update(snapshot)
end
HudController.init(localPlayer, remotes)
BuildController.init(remotes)
SiegeController.init()
if stateSync then
	stateSync.OnClientEvent:Connect(applySnapshot)
end
print("[Ironhold] ClientBootstrap online | full game | schema v" .. tostring(Config.SchemaVersion))
]==]
local CONTAINERS = {
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	ServerStorage = ServerStorage,
	StarterGui = StarterGui,
	StarterPlayerScripts = StarterPlayerScripts,
}
local FOLDER_PATHS = {
	"ReplicatedStorage/Ironhold",
	"ReplicatedStorage/Ironhold/Config",
	"ReplicatedStorage/Ironhold/Shared",
	"ReplicatedStorage/Ironhold/Remotes",
	"ServerScriptService/Ironhold",
	"ServerScriptService/Ironhold/Services",
	"ServerScriptService/Ironhold/Systems",
	"ServerStorage/Ironhold",
	"ServerStorage/Ironhold/Assets",
	"ServerStorage/Ironhold/Modules",
	"StarterPlayerScripts/Ironhold",
	"StarterPlayerScripts/Ironhold/Controllers",
	"StarterGui/Ironhold",
	"StarterGui/Ironhold/UI",
}
local ROOT_PATHS = {
	"ReplicatedStorage/Ironhold",
	"ServerScriptService/Ironhold",
	"ServerStorage/Ironhold",
	"StarterPlayerScripts/Ironhold",
	"StarterGui/Ironhold",
}
local REMOTES = {
	{ Name = "PlaceBuilding", Direction = "C2S" },
	{ Name = "UpgradeBuilding", Direction = "C2S" },
	{ Name = "RemoveBuilding", Direction = "C2S" },
	{ Name = "RepairCore", Direction = "C2S" },
	{ Name = "ClaimOfflineEarnings", Direction = "C2S" },
	{ Name = "RegisterHit", Direction = "C2S" },
	{ Name = "RequestTrade", Direction = "C2S" },
	{ Name = "RespondTrade", Direction = "C2S" },
	{ Name = "RequestPrestige", Direction = "C2S" },
	{ Name = "ClaimDaily", Direction = "C2S" },
	{ Name = "StateSync", Direction = "S2C" },
	{ Name = "WaveEvent", Direction = "S2C" },
	{ Name = "OfflineReport", Direction = "S2C" },
	{ Name = "NotifyTrade", Direction = "S2C" },
}
local TARGETS = {
	{ Path = "ReplicatedStorage/Ironhold/Config/GameConfig", Class = "ModuleScript", SourceKey = "ReplicatedStorage_Ironhold_Config_GameConfig" },
	{ Path = "ReplicatedStorage/Ironhold/Shared/Validators", Class = "ModuleScript", SourceKey = "ReplicatedStorage_Ironhold_Shared_Validators" },
	{ Path = "ReplicatedStorage/Ironhold/Shared/RateLimiter", Class = "ModuleScript", SourceKey = "ReplicatedStorage_Ironhold_Shared_RateLimiter" },
	{ Path = "ReplicatedStorage/Ironhold/Shared/Grid", Class = "ModuleScript", SourceKey = "ReplicatedStorage_Ironhold_Shared_Grid" },
	{ Path = "ReplicatedStorage/Ironhold/Shared/Progression", Class = "ModuleScript", SourceKey = "ReplicatedStorage_Ironhold_Shared_Progression" },
	{ Path = "ServerScriptService/Ironhold/Services/EconomyService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_EconomyService" },
	{ Path = "ServerScriptService/Ironhold/Services/PlotService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_PlotService" },
	{ Path = "ServerScriptService/Ironhold/Services/BuildingService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_BuildingService" },
	{ Path = "ServerScriptService/Ironhold/Services/ProductionService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_ProductionService" },
	{ Path = "ServerScriptService/Ironhold/Services/ProgressionService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_ProgressionService" },
	{ Path = "ServerScriptService/Ironhold/Services/EnemyService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_EnemyService" },
	{ Path = "ServerScriptService/Ironhold/Services/WaveDirector", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_WaveDirector" },
	{ Path = "ServerScriptService/Ironhold/Services/CombatService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_CombatService" },
	{ Path = "ServerScriptService/Ironhold/Services/PersistenceService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_PersistenceService" },
	{ Path = "ServerScriptService/Ironhold/Services/PrestigeService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_PrestigeService" },
	{ Path = "ServerScriptService/Ironhold/Services/TradeService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_TradeService" },
	{ Path = "ServerScriptService/Ironhold/Services/MonetizationService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_MonetizationService" },
	{ Path = "ServerScriptService/Ironhold/Services/LiveService", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Services_LiveService" },
	{ Path = "ServerScriptService/Ironhold/Systems/RemoteGate", Class = "ModuleScript", SourceKey = "ServerScriptService_Ironhold_Systems_RemoteGate" },
	{ Path = "ServerScriptService/Ironhold/ServerBootstrap", Class = "Script", SourceKey = "ServerScriptService_Ironhold_ServerBootstrap" },
	{ Path = "StarterPlayerScripts/Ironhold/Controllers/HudController", Class = "ModuleScript", SourceKey = "StarterPlayerScripts_Ironhold_Controllers_HudController" },
	{ Path = "StarterPlayerScripts/Ironhold/Controllers/BuildController", Class = "ModuleScript", SourceKey = "StarterPlayerScripts_Ironhold_Controllers_BuildController" },
	{ Path = "StarterPlayerScripts/Ironhold/Controllers/SiegeController", Class = "ModuleScript", SourceKey = "StarterPlayerScripts_Ironhold_Controllers_SiegeController" },
	{ Path = "StarterPlayerScripts/Ironhold/ClientBootstrap", Class = "LocalScript", SourceKey = "StarterPlayerScripts_Ironhold_ClientBootstrap" },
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
local function resolveOrCreate(path)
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
			child = Instance.new("Folder")
			child.Name = name
			child.Parent = current
		end
		current = child
	end
	return current, nil
end
local function installAll()
	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: install everything")
	local problems = {}
	local folders = 0
	for _, folderPath in ipairs(FOLDER_PATHS) do
		local folder, err = resolveOrCreate(folderPath)
		if folder then
			folders = folders + 1
		else
			table.insert(problems, folderPath .. ": " .. tostring(err))
		end
	end
	for _, rootPath in ipairs(ROOT_PATHS) do
		local rootFolder = resolve(rootPath)
		if rootFolder then
			rootFolder:SetAttribute(SCAFFOLD_ATTRIBUTE, BUILD_VERSION)
		end
	end
	local remotesFolder = resolve("ReplicatedStorage/Ironhold/Remotes")
	local remoteCount = 0
	if remotesFolder then
		for _, spec in ipairs(REMOTES) do
			local existing = remotesFolder:FindFirstChild(spec.Name)
			if not existing then
				local remote = Instance.new("RemoteEvent")
				remote.Name = spec.Name
				remote:SetAttribute("Direction", spec.Direction)
				remote.Parent = remotesFolder
				remoteCount = remoteCount + 1
			end
		end
	else
		table.insert(problems, "Remotes folder could not be resolved")
	end
	local created, updated = 0, 0
	for _, spec in ipairs(TARGETS) do
		local parts = splitPath(spec.Path)
		local leafName = table.remove(parts, #parts)
		local parent = resolve(table.concat(parts, "/"))
		if not parent then
			table.insert(problems, spec.Path .. ": parent not found")
		else
			local existing = parent:FindFirstChild(leafName)
			if existing then
				if existing:GetAttribute(OWNED_ATTRIBUTE) then
					existing.Source = SOURCES[spec.SourceKey]
					existing:SetAttribute(SCAFFOLD_ATTRIBUTE, BUILD_VERSION)
					updated = updated + 1
				else
					table.insert(problems, spec.Path .. ": exists but is not plugin-owned, left untouched")
				end
			else
				local ok, err = pcall(function()
					local newScript = Instance.new(spec.Class)
					newScript.Name = leafName
					newScript.Source = SOURCES[spec.SourceKey]
					newScript:SetAttribute(OWNED_ATTRIBUTE, true)
					newScript:SetAttribute(SCAFFOLD_ATTRIBUTE, BUILD_VERSION)
					newScript.Parent = parent
				end)
				if ok then
					created = created + 1
				else
					table.insert(problems, spec.Path .. ": " .. tostring(err))
				end
			end
		end
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	print(("[Ironhold] Installed (build %d): %d folders, %d remotes, %d scripts created, %d updated."):format(
		BUILD_VERSION, folders, remoteCount, created, updated))
	if #problems > 0 then
		warn("[Ironhold] Completed with " .. tostring(#problems) .. " issue(s):")
		for _, problem in ipairs(problems) do
			warn("  - " .. problem)
		end
	end
	return true
end
local function removeAll()
	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: remove everything")
	local removed = 0
	for _, rootPath in ipairs(ROOT_PATHS) do
		local existing = resolve(rootPath)
		if existing then
			if existing:GetAttribute(SCAFFOLD_ATTRIBUTE) then
				existing:Destroy()
				removed = removed + 1
			else
				warn("[Ironhold] Skipped " .. rootPath .. ": not created by this plugin.")
			end
		end
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	print("[Ironhold] Removed " .. tostring(removed) .. " root folder(s).")
	return removed > 0
end
local widgetInfo = DockWidgetPluginGuiInfo.new(
	Enum.InitialDockState.Right,
	false,
	false,
	320, 460,
	280, 380
)
local widget = nil
do
	local ok, result = pcall(function()
		return plugin:CreateDockWidgetPluginGuiAsync("IronholdPanel", widgetInfo)
	end)
	if ok and result then
		widget = result
	else
		local ok2, result2 = pcall(function()
			return plugin:CreateDockWidgetPluginGui("IronholdPanel", widgetInfo)
		end)
		if ok2 then
			widget = result2
		end
	end
end
local statusLabel
local logLabel
local function logLine(text)
	print("[Ironhold] " .. text)
	if logLabel then
		if logLabel.Text == "" then
			logLabel.Text = text
		else
			logLabel.Text = logLabel.Text .. "\n" .. text
		end
	end
end
local function installedVersion()
	local existing = ReplicatedStorage:FindFirstChild("Ironhold")
	if existing and existing:GetAttribute(SCAFFOLD_ATTRIBUTE) then
		return existing:GetAttribute(SCAFFOLD_ATTRIBUTE)
	end
	return nil
end
local function refreshStatus()
	if not statusLabel then
		return
	end
	local version = installedVersion()
	if version then
		statusLabel.Text = "Installed in this place (build " .. tostring(version) .. ")"
		statusLabel.TextColor3 = Color3.fromRGB(126, 211, 140)
	else
		statusLabel.Text = "Not installed in this place"
		statusLabel.TextColor3 = Color3.fromRGB(230, 176, 96)
	end
end
local function buildPanel()
	if not widget then
		warn("[Ironhold] Could not create the dock panel; use the toolbar buttons instead.")
		return
	end
	widget.Name = "IronholdPanel"
	widget.Title = "IRONHOLD"
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	root.BorderSizePixel = 0
	root.Parent = widget
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = root
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = root
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 26)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 20
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(245, 245, 245)
	title.Text = "IRONHOLD"
	title.LayoutOrder = 1
	title.Parent = root
	statusLabel = Instance.new("TextLabel")
	statusLabel.BackgroundTransparency = 1
	statusLabel.Size = UDim2.new(1, 0, 0, 18)
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.TextSize = 14
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = ""
	statusLabel.LayoutOrder = 2
	statusLabel.Parent = root
	local function makeButton(order, text, color)
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(1, 0, 0, 38)
		button.BackgroundColor3 = color
		button.BorderSizePixel = 0
		button.Font = Enum.Font.GothamBold
		button.TextSize = 15
		button.TextColor3 = Color3.fromRGB(250, 250, 250)
		button.Text = text
		button.AutoButtonColor = true
		button.LayoutOrder = order
		button.Parent = root
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = button
		return button
	end
	local installButton = makeButton(3, "Install IRONHOLD", Color3.fromRGB(56, 128, 84))
	local removeButton = makeButton(4, "Remove IRONHOLD", Color3.fromRGB(140, 62, 58))
	local logScroll = Instance.new("ScrollingFrame")
	logScroll.BackgroundTransparency = 1
	logScroll.Size = UDim2.new(1, 0, 1, -170)
	logScroll.BorderSizePixel = 0
	logScroll.ScrollBarThickness = 4
	logScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	logScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	logScroll.LayoutOrder = 5
	logScroll.Parent = root
	logLabel = Instance.new("TextLabel")
	logLabel.BackgroundTransparency = 1
	logLabel.Size = UDim2.new(1, 0, 0, 0)
	logLabel.AutomaticSize = Enum.AutomaticSize.Y
	logLabel.Font = Enum.Font.Code
	logLabel.TextSize = 12
	logLabel.TextXAlignment = Enum.TextXAlignment.Left
	logLabel.TextYAlignment = Enum.TextYAlignment.Top
	logLabel.TextWrapped = true
	logLabel.TextColor3 = Color3.fromRGB(168, 176, 190)
	logLabel.Text = "Ready."
	logLabel.Parent = logScroll
	installButton.Activated:Connect(function()
		logLine("Installing...")
		local ok, err = pcall(installAll)
		if ok then
			logLine("Done. Press Play to test.")
		else
			logLine("Failed: " .. tostring(err))
		end
		refreshStatus()
	end)
	removeButton.Activated:Connect(function()
		logLine("Removing...")
		local ok, err = pcall(removeAll)
		if ok then
			logLine("Removed.")
		else
			logLine("Failed: " .. tostring(err))
		end
		refreshStatus()
	end)
	refreshStatus()
end
buildPanel()
local toolbar = plugin:CreateToolbar("IRONHOLD")
local panelButton = toolbar:CreateButton("IRONHOLD", "Open or close the IRONHOLD panel", "")
local quickInstall = toolbar:CreateButton("Install", "Install IRONHOLD into this place", "")
panelButton.ClickableWhenViewportHidden = true
quickInstall.ClickableWhenViewportHidden = true
panelButton.Click:Connect(function()
	if widget then
		widget.Enabled = not widget.Enabled
	else
		warn("[Ironhold] Panel unavailable on this Studio build; use the Install button.")
	end
end)
quickInstall.Click:Connect(function()
	local ok, err = pcall(installAll)
	if not ok then
		warn("[Ironhold] Install failed: " .. tostring(err))
	end
	refreshStatus()
end)
print("[Ironhold] Installer loaded. Build " .. tostring(BUILD_VERSION) .. ".")
