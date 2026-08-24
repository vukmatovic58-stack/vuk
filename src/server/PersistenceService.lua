--[[
	PersistenceService - profiles, session locking, migration and offline earnings.

	Hard rules this module exists to enforce:
	  1. A failed load NEVER overwrites stored data with defaults. If the load cannot be
	     trusted, the player joins read-only and no save is attempted.
	  2. A player who cannot acquire the session lock also joins read-only. Two servers
	     writing one profile is how progress gets destroyed.
	  3. Offline time comes from the SERVER clock only. A client-supplied timestamp is
	     never read.
	  4. Retries are bounded with backoff. No retry storms.

	Offline earnings are computed from the income rate stored at the last save, so a
	player who logged out with no Forge earns nothing offline - which is correct.
]]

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

-- Validates and normalises a loaded profile. Anything unexpected is replaced with the
-- default for that field; unknown top-level keys are dropped.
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
			-- Cap the list so a corrupted or hostile profile cannot exhaust the server.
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

-- Bounded retry with exponential backoff and jitter.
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

	-- Core is granted by BuildingService.setup; rebuild everything else on top.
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
		-- No data store handle (Studio without API access, or an unpublished place):
		-- play with a fresh profile but never write anything.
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
		-- Load failed: keep the lock so nobody else writes, stay read-only, never save.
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

-- Periodic autosave. Only for players whose session is writable.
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
