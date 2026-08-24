--[[
	IronholdSlice3.plugin.lua

	Installs SLICE 3: the siege. Waves, enemies, Core HP, turret combat and player shooting.

	REQUIREMENT
	    Slices 1 and 2 must already be installed.

	WHAT IT ADDS
	    ServerScriptService/Ironhold/Services/ProgressionService   wave + prestige state
	    ServerScriptService/Ironhold/Services/EnemyService         spawn, move, attack
	    ServerScriptService/Ironhold/Services/WaveDirector         Day / Siege / Settle machine
	    ServerScriptService/Ironhold/Services/CombatService        turrets + player hits
	    StarterPlayerScripts/Ironhold/Controllers/SiegeController  banner, core HP, shooting

	WHAT IT REPLACES
	    ServerScriptService/Ironhold/Services/BuildingService      adds building HP + damage
	    ServerScriptService/Ironhold/ServerBootstrap               wires the siege
	    StarterPlayerScripts/Ironhold/ClientBootstrap              starts SiegeController

	SECURITY NOTES
	    - Damage is always computed server-side. The client only says "I clicked this enemy".
	    - The client's timestamp is IGNORED. A client clock is not comparable to the server
	      clock, so hit abuse is limited by a server-side per-target rate limit instead.
	    - Enemy health, wave state and Core HP never originate from the client.
]]

local SLICE_ATTRIBUTE = "IronholdSlice3"
local SLICE_VERSION = 3
local SCAFFOLD_SCRIPT_ATTRIBUTE = "IronholdScaffoldScript"

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local StarterPlayerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")

----------------------------------------------------------------
-- Server: progression
----------------------------------------------------------------

local SRC_PROGRESSION_SERVICE = [==[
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

return ProgressionService
]==]

----------------------------------------------------------------
-- Server: enemies
----------------------------------------------------------------

local SRC_ENEMY_SERVICE = [==[
--[[
	EnemyService - spawning, movement and attacks.

	Enemies are anchored parts moved by the server, so their position is authoritative
	and clients cannot move them. Health lives in this module, not in an attribute a
	client could write.

	Movement is blocked by whatever the enemy would walk into: if a raycast forward
	hits a building belonging to the plot owner, the enemy attacks that building
	instead of advancing. That is what makes Walls worth building.
]]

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

-- Set by ServerBootstrap: routes damage to the Core or to a building.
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

-- Server-side damage. Returns true when the enemy died.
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

----------------------------------------------------------------
-- Server: buildings (adds HP and damage)
----------------------------------------------------------------

local SRC_BUILDING = [==[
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

return BuildingService
]==]

----------------------------------------------------------------
-- Server: wave director
----------------------------------------------------------------

local SRC_WAVE_DIRECTOR = [==[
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
]==]

----------------------------------------------------------------
-- Server: combat
----------------------------------------------------------------

local SRC_COMBAT_SERVICE = [==[
--[[
	CombatService - turret firing and player shooting.

	All damage is decided here. The client sends only "I clicked enemy X at position P".

	The client-supplied timestamp is deliberately IGNORED. A client clock is not
	comparable to the server clock, so trusting it would let an exploiter widen or
	shrink the tolerance window at will. Hit abuse is limited instead by a server-side
	per-target rate limit.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WAIT_TIMEOUT = 10

local TUNING = {
	-- Not carried by GameConfig yet; move there when config is next regenerated.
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
							-- Read the reward BEFORE the kill removes the enemy record.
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

-- Client says: "I clicked this enemy at this position." Nothing else is trusted.
function CombatService.registerHit(player, targetUid, hitPosition)
	if not Validators.stringId(targetUid, 32) then
		return false, "INVALID_TARGET"
	end
	if typeof(hitPosition) ~= "Vector3" then
		return false, "INVALID_POSITION"
	end

	-- NaN / inf components would poison every distance comparison.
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

	-- Read the reward BEFORE the kill removes the enemy record.
	local rewardMultiplier = EnemyService.getReward(player, targetUid)
	local killed = EnemyService.damage(player, targetUid, TUNING.PlayerDamage)
	if killed then
		EconomyService.earn(player, "Coins", TUNING.KillRewardBase * rewardMultiplier)
	end
	return true
end

return CombatService
]==]

----------------------------------------------------------------
-- Server bootstrap
----------------------------------------------------------------

local SRC_SERVER_BOOTSTRAP = [==[
--[[
	ServerBootstrap - authoritative entry point for IRONHOLD server systems.

	SLICE 3: plots, placement, economy, production, waves, enemies, combat.

	Startup order is deliberate: config -> services -> cross-service wiring -> remotes.
	Remotes are bound only after every service they touch exists.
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
local RemoteGate = require(waitFor(systems, "RemoteGate"))

EconomyService.init(Config)
BuildingService.init(Config)
ProductionService.init(Config)
ProgressionService.init(Config)
EnemyService.init(Config)
WaveDirector.init(Config)
CombatService.init(Config)
RemoteGate.init(Config)

-- Cross-service wiring. Enemies attack the Core via WaveDirector and buildings via
-- BuildingService; enemies need the plot to know where to walk.
EnemyService.setPlotProvider(function(player)
	return PlotService.get(player)
end)

EnemyService.setAttackHandler(function(player, uid, amount)
	if uid == "core" then
		WaveDirector.damageCore(player, amount)
	else
		local destroyed = BuildingService.damage(player, uid, amount)
		if destroyed and Config.Debug then
			print(("[Ironhold] %s lost a building to the siege."):format(player.Name))
		end
	end
end)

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
		Progression = ProgressionService.getSnapshot(player),
		Wave = WaveDirector.getState(player),
		PlotOrigin = plot and plot.Origin or CFrame.new(),
	}
end

EconomyService.onChange(markDirty)
BuildingService.onChange(markDirty)
WaveDirector.onStateChange(markDirty)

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
	markDirty(player)
	print(("[Ironhold] %s joined: plot assigned, %d starting coins."):format(
		player.Name, Config.Economy.StartingCoins))
end

local function onPlayerRemoving(player)
	RemoteGate.forgetPlayer(player)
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
	local ok, reason = BuildingService.place(player, defId, cellX, cellY)
	if not ok and Config.Debug then
		warn(("[Ironhold] PlaceBuilding rejected (%s) for user %d"):format(tostring(reason), player.UserId))
	end
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "UpgradeBuilding"), "UpgradeBuilding", function(player, uid)
	local ok = BuildingService.upgrade(player, uid)
	if not ok and Config.Debug then
		warn(("[Ironhold] UpgradeBuilding rejected for user %d"):format(player.UserId))
	end
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "RemoveBuilding"), "RemoveBuilding", function(player, uid)
	BuildingService.remove(player, uid)
	markDirty(player)
end)

RemoteGate.bind(waitFor(remotes, "RepairCore"), "RepairCore", function(player)
	local ok = BuildingService.repairCore(player, 100)
	if not ok and Config.Debug then
		warn(("[Ironhold] RepairCore rejected for user %d"):format(player.UserId))
	end
	markDirty(player)
end)

-- The client sends a target uid and a position. It does NOT send damage, and its
-- timestamp is ignored because a client clock cannot be compared to the server clock.
RemoteGate.bind(waitFor(remotes, "RegisterHit"), "RegisterHit", function(player, targetUid, hitPosition)
	local ok, reason = CombatService.registerHit(player, targetUid, hitPosition)
	if not ok and Config.Debug then
		warn(("[Ironhold] RegisterHit rejected (%s) for user %d"):format(tostring(reason), player.UserId))
	end
	markDirty(player)
end)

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

print(("[Ironhold] ServerBootstrap online | slice 3 | schema v%s | debug=%s"):format(
	tostring(Config.SchemaVersion), tostring(Config.Debug)))
]==]

----------------------------------------------------------------
-- Client: siege UI and shooting
----------------------------------------------------------------

local SRC_SIEGE_CONTROLLER = [==[
--[[
	SiegeController - wave banner, Core health, and click-to-shoot.

	Presentation only. Damage is never computed here; the client sends the enemy uid
	and the clicked position, and the server decides what happens.
]]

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

----------------------------------------------------------------
-- Client bootstrap
----------------------------------------------------------------

local SRC_CLIENT_BOOTSTRAP = [==[
--[[
	ClientBootstrap - starts IRONHOLD client controllers.

	Presentation only. The server owns every value shown or acted on here.
]]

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

HudController.init(localPlayer)
BuildController.init(remotes)
SiegeController.init()

if stateSync then
	stateSync.OnClientEvent:Connect(applySnapshot)
end

print("[Ironhold] ClientBootstrap online | slice 3 | schema v" .. tostring(Config.SchemaVersion))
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
	{ Path = "ServerScriptService/Ironhold/Services/ProgressionService", Class = "ModuleScript", Source = SRC_PROGRESSION_SERVICE, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/EnemyService", Class = "ModuleScript", Source = SRC_ENEMY_SERVICE, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/WaveDirector", Class = "ModuleScript", Source = SRC_WAVE_DIRECTOR, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/CombatService", Class = "ModuleScript", Source = SRC_COMBAT_SERVICE, Replace = false },
	{ Path = "StarterPlayerScripts/Ironhold/Controllers/SiegeController", Class = "ModuleScript", Source = SRC_SIEGE_CONTROLLER, Replace = false },
	{ Path = "ServerScriptService/Ironhold/Services/BuildingService", Class = "ModuleScript", Source = SRC_BUILDING, Replace = true, StubMarker = "BuildingService - building registry, placement, upgrades and refunds." },
	{ Path = "ServerScriptService/Ironhold/ServerBootstrap", Class = "Script", Source = SRC_SERVER_BOOTSTRAP, Replace = true, StubMarker = "SLICE 2: plots, placement, upgrades, refunds, economy, production." },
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

local function slice2Present()
	return resolve("ServerScriptService/Ironhold/Services/ProductionService") ~= nil
end

local function installSlice3()
	if not StarterPlayerScripts then
		warn("[Ironhold] StarterPlayerScripts not found. Slice 3 not installed.")
		return false
	end
	if not slice2Present() then
		warn("[Ironhold] Slice 2 not found (Services/ProductionService missing). Install Slice 2 first.")
		return false
	end

	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: install slice 3")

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

	print(("[Ironhold] Slice 3 installed (version %d): %d created, %d replaced, %d skipped."):format(
		SLICE_VERSION, created, replaced, skipped))

	if #problems > 0 then
		warn("[Ironhold] Slice 3 completed with " .. tostring(#problems) .. " issue(s):")
		for _, problem in ipairs(problems) do
			warn("  - " .. problem)
		end
	end

	return true
end

local function uninstallSlice3()
	if not StarterPlayerScripts then
		return false
	end
	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: remove slice 3")
	local removed = 0

	for _, spec in ipairs(TARGETS) do
		local parts = splitPath(spec.Path)
		local leafName = table.remove(parts, #parts)
		local parent = resolve(table.concat(parts, "/"))
		if parent then
			local existing = parent:FindFirstChild(leafName)
			if existing and existing:GetAttribute(SLICE_ATTRIBUTE) then
				if spec.Replace then
					warn("[Ironhold] " .. spec.Path .. " was replaced by slice 3; removing it."
						.. " Re-run the Slice 2 installer to restore it.")
				end
				existing:Destroy()
				removed = removed + 1
			end
		end
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print("[Ironhold] Slice 3 removed: " .. tostring(removed) .. " script(s).")
	return removed > 0
end

local toolbar = plugin:CreateToolbar("Ironhold")

local installButton = toolbar:CreateButton("Install Slice 3", "Add the siege: waves, enemies, Core HP, turret and player combat", "")
local removeButton = toolbar:CreateButton("Remove Slice 3", "Remove the slice 3 scripts", "")

installButton.ClickableWhenViewportHidden = true
removeButton.ClickableWhenViewportHidden = true

installButton.Click:Connect(function()
	local ok, err = pcall(installSlice3)
	if not ok then
		warn("[Ironhold] Slice 3 install failed: " .. tostring(err))
	end
end)

removeButton.Click:Connect(function()
	local ok, err = pcall(uninstallSlice3)
	if not ok then
		warn("[Ironhold] Slice 3 removal failed: " .. tostring(err))
	end
end)

print("[Ironhold] Slice 3 plugin loaded. Version " .. tostring(SLICE_VERSION) .. ".")
