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
