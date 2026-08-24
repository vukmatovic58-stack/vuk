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
