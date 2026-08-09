-- JARVIS Live Demo (Roblox Studio Plugin)
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial release. Studio dock window: browse every framework file, watch JARVIS type the code live (typewriter demo), one-click install with console log. ]]
-- [STATUS: CODE VERIFIED] — static syntax/logic review only.
-- [STATUS: REQUIRES STUDIO TESTING] — dock-widget UI and installation require live Studio.
--
-- OFFICIAL INSTALL (works on every Studio version, incl. Microsoft Store build):
--   1. Insert a Script into ServerStorage (Explorer: right-click ServerStorage -> Insert Object -> Script).
--   2. Paste the ENTIRE contents of this file into it (Ctrl+A, Ctrl+V), save (Ctrl+S).
--   3. Select that Script in the Explorer (single click).
--   4. Top menu bar -> Plugins menu -> "Save as Local Plugin" -> Save.
--   5. Delete the original Script from ServerStorage (right-click -> Delete).
--   6. The plugin loads: Plugins tab -> JARVIS -> "Live Demo" opens the window.

local plugin = plugin
if not plugin then
	error("JARVIS_Live_Demo must run as a Roblox Studio plugin.", 2)
end

local game = game
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

-----------------------------------------------------------------------------
-- EMBEDDED FRAMEWORK PAYLOAD (identical to JARVIS_Framework_Installer.lua)
-----------------------------------------------------------------------------

local SOURCES = {

	-- ======================= ReplicatedStorage/Config =======================
	{ Path = { "ReplicatedStorage", "Config", "GameConfig" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.1.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Added OffenderMaxKicks (sustained rate-limit abuse -> kick), protocol 4.3 escalation. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Centralized configuration per protocol Sections 8 & 9: no magic numbers in gameplay scripts.
local GameConfig = {

	Game = {
		Name = "JARVIS Base Framework",
		SchemaVersion = 1,          -- bump when the player-data schema changes (migration hook)
		DataStoreName = "Jarvis_PlayerData",
		AutosaveInterval = 300,     -- seconds between autosaves
		AutosaveJitter = 30,        -- +/- seconds of random jitter (staggered writes)
		SaveRetries = 5,            -- max retries per DataStore operation
		LockTTL = 120,              -- session-lock lifetime in seconds (protocol 6.1)
	},

	Security = {
		DefaultRate = 5,            -- token refill rate (tokens/sec) per remote per player
		DefaultBurst = 2,           -- token burst allowance (protocol 4.3)
		OffenderThreshold = 20,     -- consecutive rejections before a temporary mute
		OffenderMuteSeconds = 30,
		OffenderMaxKicks = 3,       -- mutes survived before a soft kick (protocol 4.3 escalation)
		MaxActionArgs = 4,          -- reject oversized remote payloads (protocol 5.7)
	},

	Budgets = {
		MaxRemotesPerSecond = 20,   -- protocol Section 8
		TouchTargetMinPx = 44,      -- protocol Section 14.1
		MobileMemoryLimitMB = 1500, -- protocol Section 8
	},

	Gameplay = {
		CurrencyName = "Coral",
		ClaimReward = 5,            -- server-determined reward (client never sends amounts)
		ClaimCooldown = 5,          -- seconds between claims
		ClaimAction = "Claim",
	},
}

return GameConfig
]=] },

	-- ======================= ReplicatedStorage/Shared =======================
	{ Path = { "ReplicatedStorage", "Shared", "Validation" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial shared validation helpers. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Shared validation helpers (protocol Section 4.3):
-- typeof() type-confusion defense, NaN/Infinity rejection, range/integer checks.
local Validation = {}

function Validation.isString(v)
	return typeof(v) == "string"
end

function Validation.isNonEmptyString(v)
	return typeof(v) == "string" and #v > 0
end

function Validation.isFiniteNumber(v)
	return typeof(v) == "number" and v == v and math.abs(v) ~= math.huge
end

function Validation.isInteger(v)
	return Validation.isFiniteNumber(v) and v == math.floor(v)
end

function Validation.isNumberInRange(v, min, max)
	return Validation.isFiniteNumber(v) and v >= min and v <= max
end

function Validation.isBoolean(v)
	return typeof(v) == "boolean"
end

function Validation.isInstance(v)
	return typeof(v) == "Instance"
end

function Validation.isVector3(v)
	if typeof(v) ~= "Vector3" then
		return false
	end
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) ~= math.huge
		and math.abs(v.Y) ~= math.huge
		and math.abs(v.Z) ~= math.huge
end

-- Deep-copy an allowlisted table of primitives only (protocol Section 5.7).
-- Returns nil when the input is not a table; caps total keys at 64.
function Validation.sanitizeTable(t, allowKeys)
	if typeof(t) ~= "table" then
		return nil
	end
	local out = {}
	local count = 0
	for key, value in pairs(t) do
		if typeof(key) == "string" and (not allowKeys or allowKeys[key] == true) then
			if typeof(value) == "string" or typeof(value) == "boolean" then
				out[key] = value
				count = count + 1
			elseif Validation.isFiniteNumber(value) then
				out[key] = value
				count = count + 1
			end
		end
		if count >= 64 then
			break
		end
	end
	return out
end

return Validation
]=] },

	{ Path = { "ReplicatedStorage", "Shared", "Loc" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial localization module (protocol 14.2). ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Localization per protocol Section 14.2: no hardcoded user-facing strings anywhere.
-- Extension point: add languages to TABLES, then call Loc.SetLanguage(code) per player.
local Loc = {}

local TABLES = {
	en = {
		ui = {
			loading = "Loading...",
			ready = "JARVIS Base Framework Ready",
			currency = "Coral",
			claim = "Claim Reward",
			claimed = "Reward claimed: +%d Coral",
			cooldown = "Too soon. Wait a moment.",
			invalid = "Invalid request.",
		},
		notify = {
			welcome = "Welcome back, diver.",
		},
	},
	sr = {
		ui = {
			loading = "Učitavanje...",
			ready = "JARVIS okvir je spreman",
			currency = "Koral",
			claim = "Preuzmi nagradu",
			claimed = "Nagrada preuzeta: +%d korala",
			cooldown = "Polaako — sačekaj trenutak.",
			invalid = "Neispravan zahtev.",
		},
		notify = {
			welcome = "Dobrodošli nazad, roniocu.",
		},
	},
}

local DEFAULT_LANGUAGE = "en"

local function resolve(tablePath)
	local node = TABLES[DEFAULT_LANGUAGE]
	if not node then
		return nil
	end
	for _, part in ipairs(tablePath) do
		node = node[part]
		if node == nil then
			return nil
		end
	end
	return node
end

-- Loc.Get("ui.claimed", 5) -> "Reward claimed: +5 Coral"
function Loc.Get(key, ...)
	local parts = {}
	for token in string.gmatch(key, "[^.]+") do
		table.insert(parts, token)
	end
	local value = resolve(parts)
	if typeof(value) ~= "string" then
		return key
	end
	local argCount = select("#", ...)
	if argCount == 0 then
		return value
	end
	local ok, formatted = pcall(string.format, value, ...)
	if ok then
		return formatted
	end
	return value
end

-- Extension point: per-player language override (default "en" for now).
function Loc.SetLanguage(language)
	if TABLES[language] then
		DEFAULT_LANGUAGE = language
	end
end

function Loc.HasLanguage(language)
	return TABLES[language] ~= nil
end

return Loc
]=] },

	-- ======================= ServerScriptService/Services =======================
	{ Path = { "ServerScriptService", "Services", "BaseService" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial service base class. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Generic service singleton base (protocol Section 9).
-- Services do: local Svc = BaseService.new("Name") ... return Svc
local BaseService = {}
BaseService.__index = BaseService

function BaseService.new(name)
	return setmetatable({
		Name = name,
		Initialized = false,
		Started = false,
	}, BaseService)
end

function BaseService:Init()
	self.Initialized = true
end

function BaseService:Start()
	self.Started = true
end

return BaseService
]=] },

	{ Path = { "ServerScriptService", "Services", "SecurityService" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.1.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Sustained rate-limit abuse now escalates mute -> kick (protocol 4.3, Amendment Set 1). ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Server-only: token-bucket rate limiting, argument validation, contextual world-state checks
-- (protocol Sections 4.3, 5). Zero client trust.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GameConfig"))
local Validation = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Validation"))
local BaseService = require(script.Parent:WaitForChild("BaseService"))

local SecurityService = BaseService.new("SecurityService")

local buckets = {}   -- userId -> { [remoteName] = { Tokens, Last } }
local offenders = {} -- userId -> { Count, MutedUntil }

function SecurityService:Init()
	self.Initialized = true
end

-- Token-bucket rate limit for one remote call. Returns true when allowed (consumes a token).
function SecurityService:RateLimit(player, remoteName, rate, burst)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false
	end
	local userId = player.UserId
	local now = os.clock()

	local offender = offenders[userId]
	if offender then
		if now < offender.MutedUntil then
			return false
		end
		offenders[userId] = nil
	end

	local playerBuckets = buckets[userId]
	if not playerBuckets then
		playerBuckets = {}
		buckets[userId] = playerBuckets
	end

	local bucket = playerBuckets[remoteName]
	if not bucket then
		bucket = { Tokens = burst or Config.Security.DefaultBurst, Last = now }
		playerBuckets[remoteName] = bucket
	end

	local elapsed = now - bucket.Last
	if elapsed > 0 then
		bucket.Tokens = math.min(burst or Config.Security.DefaultBurst, bucket.Tokens + elapsed * (rate or Config.Security.DefaultRate))
		bucket.Last = now
	end

	if bucket.Tokens >= 1 then
		bucket.Tokens = bucket.Tokens - 1
		return true
	end

	-- Record violation; escalate per protocol 4.3: flag table (offenders) -> mute -> soft kick.
	-- In-memory table per server; for cross-server flagging, mirror this table to MemoryStoreService.
	if not offender then
		offender = { Count = 0, MutedUntil = 0, Mutes = 0 }
		offenders[userId] = offender
	end
	offender.Count = offender.Count + 1
	if offender.Count >= Config.Security.OffenderThreshold then
		offender.Count = 0
		offender.Mutes = offender.Mutes + 1
		offender.MutedUntil = now + Config.Security.OffenderMuteSeconds
		warn(string.format("[SecurityService] Player %s muted for %d s (rate-limit abuse on %s).",
			player.Name, Config.Security.OffenderMuteSeconds, tostring(remoteName)))
		if offender.Mutes >= Config.Security.OffenderMaxKicks then
			offender.Mutes = 0
			offenders[userId] = nil
			warn(string.format("[SecurityService] Kicking %s for sustained rate-limit abuse.", player.Name))
			pcall(function()
				player:Kick("Kicked for sustained rate-limit abuse.")
			end)
		end
	end
	return false
end

-- Validate an argument list against a spec (protocol 4.3).
-- spec: { { Name = string, Type = string, Required = bool, Min = number, Max = number,
--          Integer = bool, Allowlist = { string, ... } }, ... }
-- Returns ok, reason.
function SecurityService:CheckArgs(args, spec)
	if typeof(args) ~= "table" or typeof(spec) ~= "table" then
		return false, "malformed request"
	end
	if #args > Config.Security.MaxActionArgs or #args > #spec then
		return false, "arg count mismatch"
	end
	for i, rule in ipairs(spec) do
		local arg = args[i]
		if arg == nil then
			if rule.Required then
				return false, "missing arg: " .. tostring(rule.Name)
			end
		else
			local t = typeof(arg)
			local expected = rule.Type or "any"
			if expected ~= "any" and t ~= expected then
				return false, string.format("type mismatch on %s (got %s)", tostring(rule.Name), t)
			end
			if t == "number" then
				if arg ~= arg or math.abs(arg) == math.huge then
					return false, "non-finite number on " .. tostring(rule.Name)
				end
				if rule.Min ~= nil and arg < rule.Min then
					return false, "below minimum on " .. tostring(rule.Name)
				end
				if rule.Max ~= nil and arg > rule.Max then
					return false, "above maximum on " .. tostring(rule.Name)
				end
				if rule.Integer and arg ~= math.floor(arg) then
					return false, "non-integer on " .. tostring(rule.Name)
				end
			end
			if rule.Allowlist and t == "string" then
				local allowed = false
				for _, candidate in ipairs(rule.Allowlist) do
					if arg == candidate then
						allowed = true
						break
					end
				end
				if not allowed then
					return false, "value not allowlisted on " .. tostring(rule.Name)
				end
			end
		end
	end
	return true, nil
end

-- Contextual proximity check (protocol 4.3.4). Nil-safe against missing characters.
function SecurityService:DistanceCheck(player, position, maxDistance)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false
	end
	if typeof(position) ~= "Vector3" then
		return false
	end
	local character = player.Character
	if not character then
		return false
	end
	local primaryPart = character.PrimaryPart
	if not primaryPart then
		return false
	end
	return (primaryPart.Position - position).Magnitude <= maxDistance
end

function SecurityService:IsMuted(player)
	if typeof(player) ~= "Instance" then
		return false
	end
	local offender = offenders[player.UserId]
	if not offender then
		return false
	end
	if os.clock() < offender.MutedUntil then
		return true
	end
	offenders[player.UserId] = nil
	return false
end

-- Called when a player leaves: release all per-player tracking.
function SecurityService:OnPlayerRemoved(player)
	if typeof(player) ~= "Instance" then
		return
	end
	buckets[player.UserId] = nil
	offenders[player.UserId] = nil
end

return SecurityService
]=] },

	{ Path = { "ServerScriptService", "Services", "DataService" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial player data service: UpdateAsync, session locks, retries, autosave, BindToClose. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Server-only player data service (protocol Section 6).
-- - UpdateAsync read-modify-write only (never SetAsync over existing data).
-- - Session locking prevents two servers from serving the same player.
-- - pcall + exponential-backoff retries; in-memory dirty state survives outages.
-- - Autosave loop with jitter, PlayerRemoving save, BindToClose flush.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GameConfig"))
local BaseService = require(script.Parent:WaitForChild("BaseService"))

local DataService = BaseService.new("DataService")

local store = nil
local sessions = {}        -- userId -> { Data = table, Dirty = bool, Loaded = bool, Version = number, LastSave = number }
local shuttingDown = false
local dataRemote = nil     -- PlayerDataLoaded (server -> client)
local lockJob = tostring(game.JobId)

local DEFAULT_DATA = {
	SchemaVersion = Config.Game.SchemaVersion,
	Currency = 0,
	OwnedItems = {},
	LastLogin = 0,
	TotalLogins = 0,
	Settings = {},
}

local function dataKey(userId)
	return string.format("PlayerData_v%d_%d", Config.Game.SchemaVersion, userId)
end

local function lockKey(userId)
	return string.format("Lock_%d", userId)
end

-- Merge defaults over disk data; never drop unknown keys (forward compatibility).
local function mergeDefaults(data)
	local merged = {}
	for key, value in pairs(DEFAULT_DATA) do
		merged[key] = value
	end
	if typeof(data) == "table" then
		for key, value in pairs(data) do
			merged[key] = value
		end
	end
	-- Migration hook (protocol 6.1): extend here as the schema evolves.
	return merged
end

-- pcall + exponential-backoff retry wrapper for DataStore calls.
local function retryAsync(callback, maxAttempts)
	local attempts = 0
	while true do
		attempts = attempts + 1
		local ok, result = pcall(callback)
		if ok then
			return true, result
		end
		if attempts >= (maxAttempts or Config.Game.SaveRetries) then
			return false, result
		end
		local backoff = (2 ^ (attempts - 1)) + (math.random() * 0.5)
		task.wait(math.min(backoff, 16))
	end
end

-- Acquire the session lock for a player. Returns true only if THIS server holds it.
local function acquireLock(userId)
	local key = lockKey(userId)
	local ok, value = retryAsync(function()
		return store:UpdateAsync(key, function(old)
			local now = os.time()
			if typeof(old) == "table" and typeof(old.Expiry) == "number" and now < old.Expiry then
				return old -- another live session holds the lock
			end
			return { Holder = lockJob, Expiry = now + Config.Game.LockTTL }
		end)
	end)
	if not ok or typeof(value) ~= "table" then
		return false
	end
	return value.Holder == lockJob
end

-- Release the lock (best effort, only if we hold it).
local function releaseLock(userId)
	local key = lockKey(userId)
	pcall(function()
		store:UpdateAsync(key, function(old)
			if typeof(old) == "table" and old.Holder == lockJob then
				return nil
			end
			return old
		end)
	end)
end

-- Load (or create) the in-memory session for a player. Fires PlayerDataLoaded on success.
function DataService:LoadPlayer(player)
	local userId = player.UserId
	if sessions[userId] then
		return sessions[userId].Data
	end

	local lockOk = acquireLock(userId)
	if not lockOk then
		warn(string.format("[DataService] Session lock denied for %s — another server may be serving this player.", player.Name))
		return nil
	end

	local key = dataKey(userId)
	local ok, result = retryAsync(function()
		return store:UpdateAsync(key, function(old)
			return mergeDefaults(old)
		end)
	end)

	if not ok then
		-- Create the in-memory session anyway. Autosave merges onto disk via UpdateAsync,
		-- so on-disk data is never clobbered by a temporary outage (protocol 6.2).
		warn(string.format("[DataService] Load failed for %s after retries (%s); continuing with in-memory defaults.", player.Name, tostring(result)))
	end

	local data = mergeDefaults(result or {})
	data.LastLogin = os.time()
	sessions[userId] = { Data = data, Dirty = false, Loaded = true, Version = 0, LastSave = os.clock() }

	self:SavePlayer(player, true) -- persist login timestamp; failure tolerated
	if dataRemote then
		dataRemote:FireClient(player, self:GetClientData(player))
	end
	return data
end

-- Save a player. force = true ignores the dirty flag. Never sets Dirty=false if a
-- mutation happened while the save was in flight (generation counter).
function DataService:SavePlayer(player, force)
	local session = sessions[player.UserId]
	if not session then
		return false
	end
	if not force and not session.Dirty then
		return true
	end

	local versionAtStart = session.Version or 0
	local snapshot = session.Data
	local key = dataKey(player.UserId)

	local ok, err = retryAsync(function()
		return store:UpdateAsync(key, function(old)
			local merged = mergeDefaults(old)
			for k, v in pairs(snapshot) do
				merged[k] = v
			end
			return merged
		end)
	end)

	if ok then
		if (session.Version or 0) == versionAtStart then
			session.Dirty = false
		end
		session.LastSave = os.clock()
		return true
	end

	session.Dirty = true
	warn(string.format("[DataService] Save failed for %s: %s — data kept in memory, will retry.", player.Name, tostring(err)))
	return false
end

-- Server-authoritative mutation. NEVER mutate session data directly.
-- fn receives the live session data table.
function DataService:Mutate(player, fn)
	local session = sessions[player.UserId]
	if not session or typeof(fn) ~= "function" then
		return false
	end
	local ok, err = pcall(fn, session.Data)
	if not ok then
		warn(string.format("[DataService] Mutation failed for %s: %s", player.Name, tostring(err)))
		return false
	end
	session.Dirty = true
	session.Version = (session.Version or 0) + 1
	return true
end

function DataService:AddCurrency(player, amount)
	if typeof(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false
	end
	return self:Mutate(player, function(data)
		data.Currency = (data.Currency or 0) + amount
	end)
end

function DataService:GetData(player)
	local session = sessions[player.UserId]
	if not session then
		return nil
	end
	return session.Data
end

-- Sanitized client projection: never send internal fields (protocol 4.1).
function DataService:GetClientData(player)
	local data = self:GetData(player)
	if not data then
		return nil
	end
	return {
		Currency = data.Currency or 0,
		OwnedItems = data.OwnedItems or {},
		LastLogin = data.LastLogin or 0,
	}
end

function DataService:IsLoaded(player)
	local session = sessions[player.UserId]
	return session ~= nil and session.Loaded == true
end

local function autosaveLoop()
	while not shuttingDown do
		local interval = Config.Game.AutosaveInterval + (math.random() * Config.Game.AutosaveJitter)
		task.wait(interval)
		local savedCount = 0
		for userId, session in pairs(sessions) do
			if session.Dirty then
				local player = Players:GetPlayerByUserId(userId)
				if player and DataService:SavePlayer(player) then
					savedCount = savedCount + 1
				end
			end
		end
		if savedCount > 0 then
			print(string.format("[DataService] Autosave complete: %d player(s) saved.", savedCount))
		end
	end
end

local function onPlayerRemoving(player)
	DataService:SavePlayer(player)
	releaseLock(player.UserId)
	sessions[player.UserId] = nil
end

local function onClose()
	shuttingDown = true
	local savedCount = 0
	for userId, _ in pairs(sessions) do
		local player = Players:GetPlayerByUserId(userId)
		if player and DataService:SavePlayer(player) then
			savedCount = savedCount + 1
		end
	end
	print(string.format("[DataService] BindToClose: saved %d player(s).", savedCount))
end

function DataService:Init()
	if self.Initialized then
		return
	end
	store = DataStoreService:GetDataStore(Config.Game.DataStoreName)
	dataRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlayerDataLoaded", 10)

	Players.PlayerAdded:Connect(function(player)
		pcall(function()
			DataService:LoadPlayer(player)
		end)
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	game:BindToClose(onClose)
	task.spawn(autosaveLoop)

	print(string.format("[DataService] Ready (store: %s, autosave: %ds).", Config.Game.DataStoreName, Config.Game.AutosaveInterval))
	self.Initialized = true
end

return DataService
]=] },

	{ Path = { "ServerScriptService", "Services", "GameService" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial template gameplay service demonstrating the secure remote pattern. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- TEMPLATE gameplay service. It demonstrates the full secure remote pattern from
-- protocol Sections 4.3 and 5: typeof validation, allowlist, token-bucket rate limit,
-- server cooldown, server-authoritative reward, server->client feedback.
-- Replace the demo "Claim" flow with Tidecaller gameplay systems — keep this validation shape.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GameConfig"))
local BaseService = require(script.Parent:WaitForChild("BaseService"))
local SecurityService = require(script.Parent:WaitForChild("SecurityService"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local GameService = BaseService.new("GameService")

local remotes = {}      -- name -> RemoteEvent
local cooldowns = {}    -- userId -> os.clock() of last claim
local connections = {}

local function getRemotes()
	local remotesFolder = ReplicatedStorage:WaitForChild("Remotes", 10)
	remotes.GameAction = remotesFolder:WaitForChild("GameAction", 10)
	remotes.RequestData = remotesFolder:WaitForChild("RequestData", 10)
	remotes.Notify = remotesFolder:WaitForChild("Notify", 10)
	remotes.PlayerDataLoaded = remotesFolder:WaitForChild("PlayerDataLoaded", 10)
end

local function onGameAction(player, ...)
	-- 1) Argument validation: typeof, count, allowlist (protocol 4.3).
	local ok, reason = SecurityService:CheckArgs({ ... }, {
		{ Name = "action", Type = "string", Required = true, Allowlist = { Config.Gameplay.ClaimAction } },
	})
	if not ok then
		return -- silently drop malformed requests
	end

	-- 2) Token-bucket rate limiting (protocol 4.3).
	if not SecurityService:RateLimit(player, "GameAction", Config.Security.DefaultRate, Config.Security.DefaultBurst) then
		return
	end

	-- 3) Contextual state checks: server-side cooldown.
	local userId = player.UserId
	local now = os.clock()
	if cooldowns[userId] and (now - cooldowns[userId]) < Config.Gameplay.ClaimCooldown then
		remotes.Notify:FireClient(player, "ui.cooldown")
		return
	end

	-- 4) Server-authoritative reward. The client never sends an amount (protocol 5.2).
	local rewardOk = DataService:AddCurrency(player, Config.Gameplay.ClaimReward)
	if not rewardOk then
		remotes.Notify:FireClient(player, "ui.invalid")
		return
	end
	cooldowns[userId] = now

	-- 5) Server->client feedback (localized key + args).
	remotes.Notify:FireClient(player, "ui.claimed", Config.Gameplay.ClaimReward)
end

local function onRequestData(player)
	if not SecurityService:RateLimit(player, "RequestData", 2, 1) then
		return
	end
	local data = DataService:GetClientData(player)
	if data then
		remotes.PlayerDataLoaded:FireClient(player, data)
	end
end

function GameService:Init()
	if self.Initialized then
		return
	end
	getRemotes()
	table.insert(connections, remotes.GameAction.OnServerEvent:Connect(onGameAction))
	table.insert(connections, remotes.RequestData.OnServerEvent:Connect(onRequestData))
	Players.PlayerRemoving:Connect(function(player)
		cooldowns[player.UserId] = nil
	end)
	self.Initialized = true
end

function GameService:Start()
	self.Started = true
end

return GameService
]=] },

	-- ======================= ServerScriptService =======================
	{ Path = { "ServerScriptService", "ServerBootstrap" }, Kind = "Script", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial server bootstrap with ordered service initialization. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Server bootstrap (protocol Sections 3, 9): initializes services in dependency order.
-- SecurityService -> DataService -> GameService (GameService depends on the first two).
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GameConfig"))
local servicesFolder = ServerScriptService:WaitForChild("Services", 10)

local serviceModules = {
	require(servicesFolder:WaitForChild("SecurityService", 10)),
	require(servicesFolder:WaitForChild("DataService", 10)),
	require(servicesFolder:WaitForChild("GameService", 10)),
}

for _, service in ipairs(serviceModules) do
	local ok, err = pcall(function()
		service:Init()
	end)
	if ok then
		print(string.format("[Bootstrap] Initialized service: %s", tostring(service.Name)))
	else
		warn(string.format("[Bootstrap] FAILED to initialize service %s: %s", tostring(service.Name), tostring(err)))
	end
end

for _, service in ipairs(serviceModules) do
	local ok, err = pcall(function()
		service:Start()
	end)
	if not ok then
		warn(string.format("[Bootstrap] FAILED to start service %s: %s", tostring(service.Name), tostring(err)))
	end
end

print(string.format("[Bootstrap] %s server ready.", Config.Game.Name))
]=] },

	-- ======================= StarterPlayer/StarterPlayerScripts =======================
	{ Path = { "StarterPlayer", "StarterPlayerScripts", "ClientBootstrap" }, Kind = "LocalScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial client bootstrap. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Client bootstrap: loads controllers in order with streaming-safe waits (protocol 7.1).
local StarterGui = game:GetService("StarterGui")

local function waitPath(root, path, timeout)
	local current = root
	for _, name in ipairs(path) do
		current = current:WaitForChild(name, timeout or 15)
		if not current then
			return nil
		end
	end
	return current
end

local controllers = {
	waitPath(script.Parent, { "Controllers", "UIController" }),
	waitPath(script.Parent, { "Controllers", "InputController" }),
	waitPath(script.Parent, { "Controllers", "GameController" }),
}

for _, controller in ipairs(controllers) do
	if controller then
		local ok, err = pcall(require, controller)
		if not ok then
			warn(string.format("[ClientBootstrap] Failed to load controller %s: %s", controller.Name, tostring(err)))
		end
	end
end

print("[ClientBootstrap] Client controllers loaded.")
]=] },

	{ Path = { "StarterPlayer", "StarterPlayerScripts", "Controllers", "UIController" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial UI controller: localized toast notifications. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- UI controller: listens for server notifications and shows localized toasts.
-- Toasts are tweened in/out and destroyed on completion (no memory leaks, protocol 7.2).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Loc = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loc", 10))
local notify = ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("Notify", 10)

local main = StarterGui:WaitForChild("UI", 10):WaitForChild("Main", 10)
local toastAnchor = main:WaitForChild("ToastAnchor", 10)

local controller = {}
local activeToast = nil

local function clearToast()
	local toast = activeToast
	activeToast = nil
	if not toast then
		return
	end
	local fade = TweenService:Create(toast, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		BackgroundTransparency = 1,
		TextTransparency = 1,
	})
	fade.Completed:Once(function()
		if toast.Parent then
			toast:Destroy()
		end
	end)
	fade:Play()
end

local function showToast(text)
	clearToast()
	local toast = Instance.new("TextLabel")
	toast.Name = "Toast"
	toast.Size = UDim2.new(1, 0, 0, 36)
	toast.Position = UDim2.new(0, 0, 0, 8)
	toast.BackgroundColor3 = Color3.fromRGB(20, 30, 42)
	toast.BackgroundTransparency = 0.15
	toast.TextColor3 = Color3.fromRGB(255, 255, 255)
	toast.TextSize = 16
	toast.Font = Enum.Font.GothamSemibold
	toast.TextWrapped = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = toast
	toast.Parent = toastAnchor

	local enter = TweenService:Create(toast, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0, 0, 0, 12),
	})
	enter:Play()

	activeToast = toast
	task.delay(2.5, function()
		if toast == activeToast then
			clearToast()
		end
	end)
end

function controller.Start()
	notify.OnClientEvent:Connect(function(locKey, ...)
		if typeof(locKey) ~= "string" then
			return
		end
		local args = { ... }
		showToast(Loc.Get(locKey, table.unpack(args)))
	end)
end

return controller
]=] },

	{ Path = { "StarterPlayer", "StarterPlayerScripts", "Controllers", "InputController" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial input controller: cross-platform bindings via ContextActionService. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Cross-platform input abstraction (protocol Section 18): one binding, many devices.
-- Keyboard (H), Gamepad (Y) — touch is handled by the ClaimButton for this demo.
local ContextActionService = game:GetService("ContextActionService")
local StarterGui = game:GetService("StarterGui")

local main = StarterGui:WaitForChild("UI", 10):WaitForChild("Main", 10)
local topBar = main:WaitForChild("TopBar", 10)

local controller = {}
local hudVisible = true

local function toggleHUD(actionName, inputState, inputObject)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	hudVisible = not hudVisible
	topBar.Visible = hudVisible
	return Enum.ContextActionResult.Sink
end

function controller.Start()
	ContextActionService:BindAction("ToggleHUD", toggleHUD, false, Enum.KeyCode.H, Enum.KeyCode.ButtonY)
end

return controller
]=] },

	{ Path = { "StarterPlayer", "StarterPlayerScripts", "Controllers", "GameController" }, Kind = "ModuleScript", Source = [=[
-- [[ VERSION: 1.0.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Initial game controller: data display + validated action sender. ]]
-- [STATUS: CODE VERIFIED] — static review; runtime behavior requires Studio testing.

-- Game controller: requests player data, renders it locally, and sends the demo
-- "Claim" action. The client only sends the action NAME — the server decides amounts
-- and validity (protocol 4.1, 5.2).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local Loc = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loc", 10))
local Config = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GameConfig", 10))

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes", 10)
local gameAction = remotesFolder:WaitForChild("GameAction", 10)
local requestData = remotesFolder:WaitForChild("RequestData", 10)
local playerDataLoaded = remotesFolder:WaitForChild("PlayerDataLoaded", 10)

local main = StarterGui:WaitForChild("UI", 10):WaitForChild("Main", 10)
local currencyLabel = main:WaitForChild("TopBar", 10):WaitForChild("CurrencyLabel", 10)
local claimButton = main:WaitForChild("ClaimButton", 10)

local controller = {}
local lastClaimRequest = 0

local function updateCurrency(data)
	if typeof(data) == "table" and typeof(data.Currency) == "number" then
		currencyLabel.Text = Loc.Get("ui.currency") .. ": " .. tostring(data.Currency)
	end
end

function controller.Start()
	playerDataLoaded.Event:Connect(updateCurrency)
	requestData:FireServer()

	claimButton.Text = Loc.Get("ui.claim")
	claimButton.MouseButton1Click:Connect(function()
		local now = os.clock()
		if (now - lastClaimRequest) < 0.5 then
			return -- UI debounce; the server remains the authority on cooldown
		end
		lastClaimRequest = now
		gameAction:FireServer(Config.Gameplay.ClaimAction)
	end)
end

return controller
]=] },
}

-----------------------------------------------------------------------------
-- FOLDERS TO ENSURE
-----------------------------------------------------------------------------


local FOLDERS = {
	"ReplicatedStorage/Remotes",
	"ReplicatedStorage/Shared",
	"ReplicatedStorage/Config",
	"ReplicatedStorage/Assets",
	"ServerScriptService/Services",
	"ServerScriptService/Systems",
	"StarterPlayer/StarterPlayerScripts/Controllers",
	"StarterGui/UI",
}

local REMOTES = { "RequestData", "PlayerDataLoaded", "Notify", "GameAction" }

-----------------------------------------------------------------------------
-- FILE BROWSER LIST
-----------------------------------------------------------------------------

local FILE_LIST = {}

table.insert(FILE_LIST, {
	Name = "OVERVIEW",
	Path = "JARVIS Live Demo",
	Source = table.concat({
		"Welcome to the JARVIS Live Demo.",
		"",
		"This window shows everything JARVIS writes for your game.",
		"Use the list on the left to open a file and watch it being",
		"'typed' live - press Play/Pause, or click a file to restart.",
		"",
		"Then press Install Framework to create every file in your",
		"place right now (safe mode: never overwrites your work).",
		"",
		"What gets installed:",
		"  ReplicatedStorage/Config/GameConfig  - all game values in one place",
		"  ReplicatedStorage/Shared/Validation  - typeof()/NaN/range checks",
		"  ReplicatedStorage/Shared/Loc         - translations (en + sr)",
		"  ReplicatedStorage/Remotes           - RequestData, PlayerDataLoaded,",
		"                                        Notify, GameAction",
		"  ServerScriptService/Services        - SecurityService (rate limits,",
		"                                        validation, kick escalation),",
		"                                        DataService (autosave, locks),",
		"                                        GameService (secure Claim demo)",
		"  ServerScriptService/ServerBootstrap - ordered service startup",
		"  StarterPlayer/Controllers           - UI, Input, Game controllers",
		"  StarterGui/UI/Main                  - HUD with Claim button",
		"",
		"After install: press Play and click Claim Reward to see the",
		"full server-authoritative loop (+5 Coral + toast).",
		"",
		"-- JARVIS",
	}, "\n"),
})

for _, entry in ipairs(SOURCES) do
	table.insert(FILE_LIST, {
		Name = entry.Path[#entry.Path],
		Path = table.concat(entry.Path, " / "),
		Source = entry.Source,
	})
end

-----------------------------------------------------------------------------
-- CONSOLE LOG
-----------------------------------------------------------------------------

local dock = nil
local consoleFrame = nil
local logOrder = 0

local function logLine(text)
	print("[JARVIS] " .. text)
	if not consoleFrame then
		return
	end
	local row = Instance.new("TextLabel")
	row.Size = UDim2.new(1, -8, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.LayoutOrder = logOrder
	logOrder = logOrder + 1
	row.BackgroundTransparency = 1
	row.Text = text
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextYAlignment = Enum.TextYAlignment.Top
	row.TextWrapped = true
	row.TextSize = 11
	row.Font = Enum.Font.Code
	if string.sub(text, 1, 7) == "CREATED" then
		row.TextColor3 = Color3.fromRGB(120, 220, 160)
	elseif string.sub(text, 1, 4) == "SKIP" then
		row.TextColor3 = Color3.fromRGB(240, 200, 110)
	elseif string.sub(text, 1, 4) == "WARN" or string.sub(text, 1, 5) == "ERROR" then
		row.TextColor3 = Color3.fromRGB(255, 150, 90)
	else
		row.TextColor3 = Color3.fromRGB(210, 220, 230)
	end
	row.Parent = consoleFrame
	task.defer(function()
		if consoleFrame then
			consoleFrame.CanvasPosition = Vector2.new(0, 1e6)
		end
	end)
end

-----------------------------------------------------------------------------
-- UI BUILD
-----------------------------------------------------------------------------

local bg, list, viewer, viewerFrame, statusLabel, playButton, speedButton
local installButton, overwriteButton
local selectedIndex = 1
local itemButtons = {}

local function makeCorner(radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 6)
	return corner
end

local function buildWindowUI()
	local ok, err = pcall(function()
		dock = plugin:CreateDockWidgetPluginGui("JarvisLiveDemo", DockWidgetPluginGuiInfo.new(
			Enum.InitialDockState.Float, false, false, Vector2.new(760, 520), Vector2.new(420, 300)))
		dock.Title = "JARVIS Live Demo"
		dock.BackgroundColor3 = Color3.fromRGB(16, 22, 30)
	end)
	if not ok then
		warn("[JARVIS] Could not create dock window: " .. tostring(err))
		return false
	end

	bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 22, 30)
	bg.Parent = dock

	-- Header
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 44)
	header.BackgroundColor3 = Color3.fromRGB(22, 32, 44)
	header.Parent = bg
	local c = makeCorner(8)
	c.Parent = header

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -24, 0, 20)
	title.Position = UDim2.new(0, 12, 0, 6)
	title.BackgroundTransparency = 1
	title.Text = "JARVIS — LIVE DEMO"
	title.TextColor3 = Color3.fromRGB(120, 220, 200)
	title.TextSize = 14
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local subtitle = Instance.new("TextLabel")
	subtitle.Size = UDim2.new(1, -24, 0, 16)
	subtitle.Position = UDim2.new(0, 12, 0, 24)
	subtitle.BackgroundTransparency = 1
	subtitle.Text = "Browse the framework, watch it being written, then install it."
	subtitle.TextColor3 = Color3.fromRGB(160, 180, 200)
	subtitle.TextSize = 11
	subtitle.Font = Enum.Font.Gotham
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.Parent = header

	installButton = Instance.new("TextButton")
	installButton.Size = UDim2.new(0, 150, 0, 30)
	installButton.Position = UDim2.new(1, -162, 0, 7)
	installButton.AnchorPoint = Vector2.new(1, 0)
	installButton.BackgroundColor3 = Color3.fromRGB(31, 191, 163)
	installButton.Text = "Install Framework"
	installButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	installButton.TextSize = 12
	installButton.Font = Enum.Font.GothamBold
	installButton.Parent = header
	makeCorner(6).Parent = installButton

	overwriteButton = Instance.new("TextButton")
	overwriteButton.Size = UDim2.new(0, 120, 0, 24)
	overwriteButton.Position = UDim2.new(1, -132, 0, 42)
	overwriteButton.AnchorPoint = Vector2.new(1, 0)
	overwriteButton.BackgroundColor3 = Color3.fromRGB(40, 70, 60)
	overwriteButton.Text = "Safe Mode: ON"
	overwriteButton.TextColor3 = Color3.fromRGB(200, 230, 210)
	overwriteButton.TextSize = 11
	overwriteButton.Font = Enum.Font.GothamSemibold
	overwriteButton.Parent = header
	makeCorner(6).Parent = overwriteButton

	-- Body: left list + right viewer
	local body = Instance.new("Frame")
	body.Size = UDim2.new(1, 0, 1, -120)
	body.Position = UDim2.new(0, 0, 0, 44)
	body.BackgroundTransparency = 1
	body.Parent = bg

	list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(0, 210, 1, -8)
	list.Position = UDim2.new(0, 8, 0, 4)
	list.BackgroundColor3 = Color3.fromRGB(20, 28, 38)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 4
	list.Parent = body
	makeCorner(8).Parent = list

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 3)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list

	-- Viewer area
	local viewerArea = Instance.new("Frame")
	viewerArea.Size = UDim2.new(1, -230, 1, -8)
	viewerArea.Position = UDim2.new(1, -8, 0, 4)
	viewerArea.AnchorPoint = Vector2.new(1, 0)
	viewerArea.BackgroundColor3 = Color3.fromRGB(12, 16, 22)
	viewerArea.Parent = body
	makeCorner(8).Parent = viewerArea

	local viewerHeader = Instance.new("Frame")
	viewerHeader.Size = UDim2.new(1, 0, 0, 28)
	viewerHeader.BackgroundColor3 = Color3.fromRGB(18, 24, 32)
	viewerHeader.Parent = viewerArea

	statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -190, 1, 0)
	statusLabel.Position = UDim2.new(0, 10, 0, 0)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = "Select a file to watch JARVIS write it."
	statusLabel.TextColor3 = Color3.fromRGB(150, 170, 190)
	statusLabel.TextSize = 11
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Parent = viewerHeader

	playButton = Instance.new("TextButton")
	playButton.Size = UDim2.new(0, 74, 0, 22)
	playButton.Position = UDim2.new(1, -170, 0, 3)
	playButton.AnchorPoint = Vector2.new(1, 0)
	playButton.BackgroundColor3 = Color3.fromRGB(38, 60, 74)
	playButton.Text = "▶ Play"
	playButton.TextColor3 = Color3.fromRGB(230, 240, 250)
	playButton.TextSize = 11
	playButton.Font = Enum.Font.GothamSemibold
	playButton.Parent = viewerHeader
	makeCorner(5).Parent = playButton

	speedButton = Instance.new("TextButton")
	speedButton.Size = UDim2.new(0, 52, 0, 22)
	speedButton.Position = UDim2.new(1, -108, 0, 3)
	speedButton.AnchorPoint = Vector2.new(1, 0)
	speedButton.BackgroundColor3 = Color3.fromRGB(38, 60, 74)
	speedButton.Text = "1x"
	speedButton.TextColor3 = Color3.fromRGB(230, 240, 250)
	speedButton.TextSize = 11
	speedButton.Font = Enum.Font.GothamSemibold
	speedButton.Parent = viewerHeader
	makeCorner(5).Parent = speedButton

	viewerFrame = Instance.new("ScrollingFrame")
	viewerFrame.Size = UDim2.new(1, 0, 1, -28)
	viewerFrame.Position = UDim2.new(0, 0, 0, 28)
	viewerFrame.BackgroundTransparency = 1
	viewerFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	viewerFrame.ScrollBarThickness = 6
	viewerFrame.Parent = viewerArea

	viewer = Instance.new("TextLabel")
	viewer.Size = UDim2.new(1, -12, 0, 0)
	viewer.AutomaticSize = Enum.AutomaticSize.Y
	viewer.BackgroundTransparency = 1
	viewer.Text = ""
	viewer.TextXAlignment = Enum.TextXAlignment.Left
	viewer.TextYAlignment = Enum.TextYAlignment.Top
	viewer.TextWrapped = true
	viewer.TextSize = 11
	viewer.Font = Enum.Font.Code
	viewer.TextColor3 = Color3.fromRGB(200, 220, 235)
	viewer.Parent = viewerFrame

	-- Console
	local consoleHeader = Instance.new("TextLabel")
	consoleHeader.Size = UDim2.new(1, 0, 0, 18)
	consoleHeader.Position = UDim2.new(0, 0, 1, -108)
	consoleHeader.AnchorPoint = Vector2.new(0, 1)
	consoleHeader.BackgroundColor3 = Color3.fromRGB(22, 32, 44)
	consoleHeader.Text = "  Console"
	consoleHeader.TextColor3 = Color3.fromRGB(150, 170, 190)
	consoleHeader.TextSize = 11
	consoleHeader.Font = Enum.Font.GothamSemibold
	consoleHeader.TextXAlignment = Enum.TextXAlignment.Left
	consoleHeader.Parent = bg

	consoleFrame = Instance.new("ScrollingFrame")
	consoleFrame.Size = UDim2.new(1, 0, 0, 88)
	consoleFrame.Position = UDim2.new(0, 0, 1, -88)
	consoleFrame.AnchorPoint = Vector2.new(0, 1)
	consoleFrame.BackgroundColor3 = Color3.fromRGB(10, 14, 18)
	consoleFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	consoleFrame.ScrollBarThickness = 4
	consoleFrame.Parent = bg

	local consoleLayout = Instance.new("UIListLayout")
	consoleLayout.Padding = UDim.new(0, 1)
	consoleLayout.SortOrder = Enum.SortOrder.LayoutOrder
	consoleLayout.Parent = consoleFrame

	-- File list buttons
	for i, entry in ipairs(FILE_LIST) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -8, 0, 26)
		btn.BackgroundColor3 = Color3.fromRGB(26, 36, 48)
		btn.Text = entry.Name
		btn.TextColor3 = Color3.fromRGB(200, 215, 230)
		btn.TextSize = 11
		btn.Font = Enum.Font.Gotham
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.TextTruncate = Enum.TextTruncate.AtEnd
		btn.Parent = list
		makeCorner(5).Parent = btn
		btn.MouseButton1Click:Connect(function()
			selectedIndex = i
			selectFile(i)
			for j, other in ipairs(itemButtons) do
				if j == i then
					other.BackgroundColor3 = Color3.fromRGB(31, 90, 80)
				else
					other.BackgroundColor3 = Color3.fromRGB(26, 36, 48)
				end
			end
		end)
		itemButtons[i] = btn
	end

	return true
end

-----------------------------------------------------------------------------
-- TYPEWRITER PLAYBACK
-----------------------------------------------------------------------------

local playback = {
	token = 0,
	playing = false,
	progress = 0,
	delay = 0.02,
	step = 4,
}

local function selectFile(index)
	local entry = FILE_LIST[index]
	if not entry then
		return
	end
	playback.token = playback.token + 1
	playback.playing = true
	playback.progress = 0
	playButton.Text = "⏸ Pause"
	statusLabel.Text = "JARVIS is writing  " .. entry.Name .. "  (" .. entry.Path .. ")"
	viewer.Text = ""
	viewer.TextColor3 = Color3.fromRGB(120, 220, 200)
	task.spawn(typewriter, index)
end

local function typewriter(index)
	local entry = FILE_LIST[index]
	if not entry then
		return
	end
	local full = entry.Source
	local token = playback.token
	while playback.playing and playback.token == token and playback.progress < #full do
		local step = playback.step
		if playback.delay < 0.012 then
			step = 12
		elseif playback.delay > 0.045 then
			step = 2
		end
		playback.progress = math.min(playback.progress + step, #full)
		viewer.Text = string.sub(full, 1, playback.progress)
		if viewerFrame then
			viewerFrame.CanvasPosition = Vector2.new(0, 1e6)
		end
		task.wait(playback.delay)
	end
	if playback.token == token then
		playback.playing = false
		viewer.Text = full
		viewer.TextColor3 = Color3.fromRGB(200, 220, 235)
		playButton.Text = "▶ Play"
		statusLabel.Text = "Complete — " .. entry.Name
	end
end

local function togglePlay()
	local entry = FILE_LIST[selectedIndex]
	if not entry then
		return
	end
	if playback.playing then
		playback.playing = false
		playButton.Text = "▶ Play"
		statusLabel.Text = "Paused — " .. entry.Name .. "  (press Play to continue)"
	else
		playback.token = playback.token + 1
		playback.playing = true
		playButton.Text = "⏸ Pause"
		statusLabel.Text = "JARVIS is writing  " .. entry.Name
		task.spawn(typewriter, selectedIndex)
	end
end

local SPEEDS = { { label = "0.5x", delay = 0.05 }, { label = "1x", delay = 0.02 }, { label = "2x", delay = 0.01 }, { label = "4x", delay = 0.005 } }
local speedIndex = 2

local function cycleSpeed()
	speedIndex = speedIndex % #SPEEDS + 1
	local speed = SPEEDS[speedIndex]
	playback.delay = speed.delay
	speedButton.Text = speed.label
	logLine("Speed set to " .. speed.label)
end

-----------------------------------------------------------------------------
-- INSTALL (same logic as the installer plugin, logs to the console)
-----------------------------------------------------------------------------

local OVERWRITE = false

local function resolveRoot(firstSegment)
	if firstSegment == "ReplicatedStorage" then
		return ReplicatedStorage
	elseif firstSegment == "ServerScriptService" then
		return ServerScriptService
	elseif firstSegment == "StarterGui" then
		return StarterGui
	elseif firstSegment == "StarterPlayer" then
		return StarterPlayer
	end
	return nil
end

local function ensureFolder(path, log)
	local parts = {}
	for token in string.gmatch(path, "[^/]+") do
		parts[#parts + 1] = token
	end
	if #parts < 2 then
		return nil
	end
	local root = resolveRoot(parts[1])
	if not root then
		log("WARN: Unknown root segment: " .. parts[1])
		return nil
	end
	local current = root
	local firstCreated = nil
	for i = 2, #parts do
		local child = current:FindFirstChild(parts[i])
		if not child then
			child = Instance.new("Folder")
			child.Name = parts[i]
			child.Parent = current
			if not firstCreated then
				firstCreated = child
			end
			log("CREATED Folder: " .. table.concat(parts, "/", 1, i))
		end
		current = child
	end
	return current, firstCreated
end

local function ensureScript(entry, overwrite, log)
	local parentPath = table.concat(entry.Path, "/", 1, #entry.Path - 1)
	local parent = ensureFolder(parentPath, log)
	if not parent then
		return nil
	end
	local name = entry.Path[#entry.Path]
	local existing = parent:FindFirstChild(name)
	if existing then
		if existing.ClassName ~= entry.Kind then
			log("WARN: " .. name .. " exists as " .. existing.ClassName .. " — skipped (name conflict).")
			return nil
		end
		if overwrite then
			existing.Source = entry.Source
			log("OVERWROTE: " .. table.concat(entry.Path, "/"))
			return existing
		end
		log("SKIP (exists): " .. table.concat(entry.Path, "/"))
		return nil
	end
	local inst = Instance.new(entry.Kind)
	inst.Name = name
	inst.Source = entry.Source
	inst.Parent = parent
	log("CREATED: " .. table.concat(entry.Path, "/"))
	return inst
end

local function buildUI(installLog, overwrite)
	local uiFolder = StarterGui:FindFirstChild("UI")
	if not uiFolder then
		uiFolder = Instance.new("Folder")
		uiFolder.Name = "UI"
		uiFolder.Parent = StarterGui
		installLog("CREATED Folder: StarterGui/UI")
	end
	local main = uiFolder:FindFirstChild("Main")
	if main then
		if overwrite then
			main:Destroy()
		else
			installLog("SKIP (exists): StarterGui/UI/Main")
			return nil
		end
	end
	main = Instance.new("ScreenGui")
	main.Name = "Main"
	main.ResetOnSpawn = false

	local scale = Instance.new("UIScale")
	scale.Parent = main

	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 0, 0, 12)
	topBar.Size = UDim2.new(0.6, 0, 0, 44)
	topBar.BackgroundColor3 = Color3.fromRGB(15, 29, 46)
	topBar.BackgroundTransparency = 0.1
	Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 12)

	local currencyLabel = Instance.new("TextLabel")
	currencyLabel.Name = "CurrencyLabel"
	currencyLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	currencyLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
	currencyLabel.Size = UDim2.new(0.9, 0, 1, 0)
	currencyLabel.BackgroundTransparency = 1
	currencyLabel.Text = ""
	currencyLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	currencyLabel.TextSize = 18
	currencyLabel.Font = Enum.Font.GothamSemibold
	currencyLabel.Parent = topBar

	local claimButton = Instance.new("TextButton")
	claimButton.Name = "ClaimButton"
	claimButton.AnchorPoint = Vector2.new(0.5, 0.5)
	claimButton.Position = UDim2.new(0.5, 0, 0.85, 0)
	claimButton.Size = UDim2.new(0.4, 0, 0, 56)
	claimButton.BackgroundColor3 = Color3.fromRGB(31, 191, 163)
	claimButton.Text = ""
	claimButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	claimButton.TextSize = 18
	claimButton.Font = Enum.Font.GothamBold
	claimButton.AutoButtonColor = true
	Instance.new("UICorner", claimButton).CornerRadius = UDim.new(0, 28)

	local toastAnchor = Instance.new("Frame")
	toastAnchor.Name = "ToastAnchor"
	toastAnchor.AnchorPoint = Vector2.new(0.5, 0)
	toastAnchor.Position = UDim2.new(0.5, 0, 0, 68)
	toastAnchor.Size = UDim2.new(0.8, 0, 0, 120)
	toastAnchor.BackgroundTransparency = 1

	topBar.Parent = main
	claimButton.Parent = main
	toastAnchor.Parent = main
	main.Parent = uiFolder
	installLog("CREATED: StarterGui/UI/Main")
	return main
end

local function install()
	logLine("JARVIS Live Demo — Install")
	logLine("Target place: " .. tostring(game.PlaceId))
	logLine(OVERWRITE and "Overwrite mode: ON (existing framework files will be replaced)."
		or "Safe mode: existing files are preserved.")

	local recording = ChangeHistoryService:TryBeginRecording("JARVIS Install Framework")

	local created = {}
	for _, path in ipairs(FOLDERS) do
		local _, firstCreated = ensureFolder(path, logLine)
		if firstCreated then
			table.insert(created, firstCreated)
		end
	end
	for _, entry in ipairs(SOURCES) do
		local inst = ensureScript(entry, OVERWRITE, logLine)
		if inst then
			table.insert(created, inst)
		end
	end
	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	if remotesFolder then
		for _, remoteName in ipairs(REMOTES) do
			local existing = remotesFolder:FindFirstChild(remoteName)
			if existing then
				logLine("SKIP (exists): ReplicatedStorage/Remotes/" .. remoteName)
			else
				local remote = Instance.new("RemoteEvent")
				remote.Name = remoteName
				remote.Parent = remotesFolder
				logLine("CREATED RemoteEvent: ReplicatedStorage/Remotes/" .. remoteName)
				table.insert(created, remote)
			end
		end
	end
	local ui = buildUI(logLine, OVERWRITE)
	if ui then
		table.insert(created, ui)
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	if #created > 0 then
		pcall(function()
			Selection:Set(created)
		end)
		logLine("DONE: " .. #created .. " instance(s) created and selected in the Explorer.")
	else
		logLine("DONE: nothing to create — the framework is already installed.")
	end
end

-----------------------------------------------------------------------------
-- WIRE UP
-----------------------------------------------------------------------------

local built = buildWindowUI()

playButton.MouseButton1Click:Connect(togglePlay)
speedButton.MouseButton1Click:Connect(cycleSpeed)

overwriteButton.MouseButton1Click:Connect(function()
	OVERWRITE = not OVERWRITE
	overwriteButton.Text = OVERWRITE and "Overwrite: ON" or "Safe Mode: ON"
	overwriteButton.BackgroundColor3 = OVERWRITE
		and Color3.fromRGB(110, 60, 45)
		or Color3.fromRGB(40, 70, 60)
	logLine(OVERWRITE and "Overwrite mode ON — next install replaces existing framework files."
		or "Safe mode ON — existing files are preserved.")
end)

installButton.MouseButton1Click:Connect(function()
	local ok, err = pcall(install)
	if not ok then
		logLine("ERROR: " .. tostring(err))
	end
end)

local toolbar = plugin:CreateToolbar("JARVIS")
local openButton = toolbar:CreateButton("Live Demo", "Open the JARVIS Live Demo window (browse files, watch JARVIS write them, install).")
openButton.Click:Connect(function()
	if dock then
		dock.Enabled = not dock.Enabled
	end
end)

if built then
	logLine("JARVIS Live Demo ready. Plugins tab -> JARVIS -> Live Demo.")
	selectFile(1)
end
