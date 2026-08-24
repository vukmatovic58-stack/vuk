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
