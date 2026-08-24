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
