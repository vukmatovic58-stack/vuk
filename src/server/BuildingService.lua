--[[
	BuildingService - building registry, placement, upgrades, refunds and damage.

	Every mutation validates BEFORE it spends, and spends BEFORE it creates.
	Buildings are addressed by a server-issued uid; a client can never supply an
	Instance or claim a building that is not in its own registry.

	Slice 3 adds HP: enemies attack what blocks them, and a building at 0 HP is
	destroyed with no refund.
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

-- Server-side damage. Returns true when the building was destroyed.
-- The Core is excluded: its health is owned by WaveDirector.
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

-- Repairs the Core; routed here so the Core's own record stays consistent.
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

-- Rebuilds a persisted building without charging for it. Called only by
-- PersistenceService when a profile loads, so it validates placement exactly like a
-- normal placement but skips the economy step.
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

-- Removes every building except the Core, with no refund. Used by prestige: refunding
-- here would let a player convert a base back into coins and replay progression free.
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
