--[[
	IronholdBuilder.plugin.lua

	Studio plugin that installs the IRONHOLD project scaffold into the currently open place.

	WHY A PLUGIN
	    Writing the Source property of a Script / LocalScript / ModuleScript requires the
	    "PluginOrOpenCloud" capability, so only a plugin (or Open Cloud) can generate script
	    files. A normal in-place Script cannot do this job.

	INSTALL
	    1. Insert a Script into ServerStorage and rename it "IronholdBuilder".
	    2. Paste this whole file into it.
	    3. With it selected, use Studio's Plugins menu -> "Save as Local Plugin" -> Save.
	    4. Delete the original script from ServerStorage and work from the installed plugin.

	SAFETY
	    - Idempotent: refuses to install over an existing scaffold.
	    - Reversible: every change is recorded through ChangeHistoryService (Ctrl+Z works).
	    - Surgical: removal only touches instances carrying the IronholdScaffold attribute.

	This file is intentionally written in syntax that is also valid Lua 5.x, so it can be
	machine-parsed for syntax errors outside Studio. Luau type annotations are deferred until
	they can be checked with a real analyzer.
]]

local SCAFFOLD_ATTRIBUTE = "IronholdScaffold"
local SCAFFOLD_VERSION = 1
local WAIT_TIMEOUT = 10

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

----------------------------------------------------------------
-- Embedded sources
----------------------------------------------------------------

local SRC_GAMECONFIG = [==[
--[[
	GameConfig - single source of truth for IRONHOLD content, tuning and feature flags.

	Safe to replicate: no secrets and nothing exploit-sensitive. Enforcement of these
	values happens in server services; this module only describes them.

	Numbers below were computed against Luau's double-precision integer limit
	(2^53 = 9007199254740992). Do not raise CostGrowthDefault without recomputing.
]]

local GameConfig = {}

GameConfig.SchemaVersion = 1
GameConfig.Debug = false

GameConfig.Economy = {
	StartingCoins = 150,
	StartingOre = 0,
	-- Hard ceilings. Every currency value is clamped to these before it is stored.
	MaxCoins = 1e15,
	MaxOre = 1e12,
	MaxIngots = 1e12,
	MaxGems = 1e9,
	-- 50 * 1.12^249 = 9.00e13, safely below 2^53. Growth 1.18 would reach 3.96e19 and
	-- silently lose integer precision, so 1.18 must not be used with this level cap.
	MaxBuildingLevel = 250,
	CostGrowthDefault = 1.12,
	CoreRepairCostPerHp = 0.6,
	CoreMaxHp = 1000,
}

GameConfig.Offline = {
	Enabled = true,
	-- Server-computed only. The client never supplies time or amounts.
	Efficiency = 0.5,
	MaxSeconds = 8 * 3600,
	ClaimCooldownSeconds = 60,
}

-- Footprint is in grid cells. MaxPerPlot keeps plots readable and bounded.
GameConfig.Buildings = {
	Core = {
		DisplayName = "Core",
		Category = "utility",
		BaseCost = 0,
		CostGrowth = 1.0,
		UnlockWave = 0,
		FootprintX = 3,
		FootprintY = 3,
		MaxPerPlot = 1,
		Hp = 1000,
	},
	Miner = {
		DisplayName = "Miner",
		Category = "production",
		BaseCost = 50,
		CostGrowth = 1.12,
		UnlockWave = 0,
		FootprintX = 2,
		FootprintY = 2,
		MaxPerPlot = 25,
		Hp = 120,
		Produces = { Resource = "Ore", PerSecond = 2 },
	},
	Conveyor = {
		DisplayName = "Conveyor",
		Category = "production",
		BaseCost = 35,
		CostGrowth = 1.12,
		UnlockWave = 0,
		FootprintX = 1,
		FootprintY = 1,
		MaxPerPlot = 60,
		Hp = 60,
	},
	Refinery = {
		DisplayName = "Refinery",
		Category = "production",
		BaseCost = 180,
		CostGrowth = 1.12,
		UnlockWave = 2,
		FootprintX = 3,
		FootprintY = 2,
		MaxPerPlot = 12,
		Hp = 220,
		Converts = { Input = "Ore", Output = "Ingots", InputPerSecond = 4, OutputPerSecond = 1 },
	},
	Forge = {
		DisplayName = "Forge",
		Category = "production",
		BaseCost = 420,
		CostGrowth = 1.12,
		UnlockWave = 4,
		FootprintX = 3,
		FootprintY = 3,
		MaxPerPlot = 8,
		Hp = 300,
		Converts = { Input = "Ingots", Output = "Coins", InputPerSecond = 1, OutputPerSecond = 12 },
	},
	Generator = {
		DisplayName = "Generator",
		Category = "utility",
		BaseCost = 260,
		CostGrowth = 1.12,
		UnlockWave = 3,
		FootprintX = 2,
		FootprintY = 2,
		MaxPerPlot = 10,
		Hp = 180,
		Power = 10,
	},
	Wall = {
		DisplayName = "Wall",
		Category = "defense",
		BaseCost = 90,
		CostGrowth = 1.10,
		UnlockWave = 1,
		FootprintX = 1,
		FootprintY = 1,
		MaxPerPlot = 80,
		Hp = 600,
	},
	Turret = {
		DisplayName = "Turret",
		Category = "defense",
		BaseCost = 240,
		CostGrowth = 1.12,
		UnlockWave = 1,
		FootprintX = 1,
		FootprintY = 1,
		MaxPerPlot = 20,
		Hp = 260,
		Defense = { Damage = 8, Range = 45, FireRate = 1.2, PowerCost = 2 },
	},
}

GameConfig.Waves = {
	DaySeconds = 150,
	SiegeSeconds = 90,
	SettleSeconds = 15,
	-- Enemy HP is exponential so it keeps pace with income growth.
	BaseEnemyHp = 30,
	HpGrowth = 1.11,
	-- Reward growth is deliberately below HP growth: hp/reward drifts from 1.20 at
	-- wave 1 to about 4.62 at wave 150, which is the intended long-run pressure.
	RewardBase = 25,
	RewardGrowth = 1.10,
	-- Linear with a hard cap. An exponential 4 * 1.15^wave would spawn 230 enemies by
	-- wave 30, which is a frame-time problem, not a difficulty curve.
	SpawnCountBase = 4,
	SpawnCountPerWave = 1,
	SpawnCountMax = 40,
	BossEveryNWaves = 5,
	PrestigePromptWave = 25,
}

-- Hp and Reward are multipliers applied to the wave-scaled base values.
GameConfig.Enemies = {
	Scout = { Hp = 1.0, Speed = 14, Damage = 6, Reward = 1.0 },
	Brute = { Hp = 3.2, Speed = 9, Damage = 18, Reward = 2.5 },
	SiegeRam = { Hp = 6.0, Speed = 7, Damage = 45, Reward = 5.0 },
	Warlord = { Hp = 40.0, Speed = 8, Damage = 60, Reward = 50.0 },
}

GameConfig.Prestige = {
	RequiredWave = 25,
	-- 1 + 0.10 * prestiges: x1.5 at 5, x2.0 at 10, x3.5 at 25.
	MultiplierPerPrestige = 0.10,
	KeepsBuildings = false,
	KeepsCosmetics = true,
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
	},
	Placement = {
		MaxCellDistanceFromCore = 60,
	},
	Combat = {
		MaxHitDistance = 300,
		HitTimestampToleranceSeconds = 0.35,
		MaxHitsPerTargetPerSecond = 12,
	},
}

-- Kill switches. In production these should move to Roblox Configs so they can be
-- toggled without shipping a build; the module values remain the offline fallback.
GameConfig.Flags = {
	TradingEnabled = false,
	OfflineClaimEnabled = true,
	PrestigeEnabled = true,
	MonetizationEnabled = false,
	DebugRemotes = false,
}

return GameConfig
]==]

local SRC_VALIDATORS = [==[
--[[
	Validators - boundary guards for client-supplied remote arguments.

	Every value crossing the client/server boundary passes through here. These are
	pure functions with no Roblox dependencies, so they can be unit tested directly.
]]

local Validators = {}

-- NaN is the only value not equal to itself.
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

-- Identifiers are alphanumeric plus underscore only. This rejects embedded control
-- characters and oversized payloads before they reach any lookup table.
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

-- Bounds table size without trusting the client's claimed length.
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

-- Clamps a value into a safe range. Callers must still validate before mutating state.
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

local SRC_RATELIMITER = [==[
--[[
	RateLimiter - per-key sliding-window limiter.

	Pure and injectable: the caller supplies "now", so this is deterministic and
	testable without waiting in real time.

	Rate limiting is a layer of defence. It never replaces argument validation.
]]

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

-- Call on PlayerRemoving so departed players do not accumulate state.
function RateLimiter:Forget(key)
	self.Hits[key] = nil
end

return RateLimiter
]==]

local SRC_SERVER_BOOTSTRAP = [==[
--[[
	ServerBootstrap - authoritative entry point for IRONHOLD server systems.

	Current slice: verify the scaffold, load config, report readiness. Gameplay
	services attach here in later slices, in this order:

	    Persistence -> Economy -> Production -> WaveDirector -> Combat -> remotes open

	Remotes must only be connected after the services they depend on exist, so a
	partially initialised server can never act on missing state.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local root = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
if not root then
	warn("[Ironhold] ServerBootstrap: ReplicatedStorage/Ironhold missing after "
		.. tostring(WAIT_TIMEOUT) .. "s. Server systems not started.")
	return
end

local configFolder = root:WaitForChild("Config", WAIT_TIMEOUT)
local gameConfigModule = configFolder and configFolder:WaitForChild("GameConfig", WAIT_TIMEOUT)
if not gameConfigModule then
	warn("[Ironhold] ServerBootstrap: Config/GameConfig missing. Server systems not started.")
	return
end

local Config = require(gameConfigModule)

print(("[Ironhold] ServerBootstrap online | schema v%s | trading=%s | debug=%s"):format(
	tostring(Config.SchemaVersion),
	tostring(Config.Flags.TradingEnabled),
	tostring(Config.Debug)
))
]==]

local SRC_CLIENT_BOOTSTRAP = [==[
--[[
	ClientBootstrap - starts IRONHOLD client controllers.

	Presentation only. Nothing here is authoritative and nothing here may be trusted
	by the server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local root = ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT)
if not root then
	warn("[Ironhold] ClientBootstrap: ReplicatedStorage/Ironhold missing. Controllers not started.")
	return
end

local configFolder = root:WaitForChild("Config", WAIT_TIMEOUT)
local gameConfigModule = configFolder and configFolder:WaitForChild("GameConfig", WAIT_TIMEOUT)
if not gameConfigModule then
	warn("[Ironhold] ClientBootstrap: Config/GameConfig missing. Controllers not started.")
	return
end

local Config = require(gameConfigModule)

print("[Ironhold] ClientBootstrap online | schema v" .. tostring(Config.SchemaVersion))
]==]

----------------------------------------------------------------
-- Layout
----------------------------------------------------------------

local CONTAINERS = {
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	ServerStorage = ServerStorage,
	StarterGui = StarterGui,
	StarterPlayerScripts = StarterPlayerScripts,
}

local ROOT_PATHS = {
	"ReplicatedStorage/Ironhold",
	"ServerScriptService/Ironhold",
	"ServerStorage/Ironhold",
	"StarterPlayerScripts/Ironhold",
	"StarterGui/Ironhold",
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

local REMOTES = {
	{ Name = "PlaceBuilding", Direction = "C2S" },
	{ Name = "UpgradeBuilding", Direction = "C2S" },
	{ Name = "RemoveBuilding", Direction = "C2S" },
	{ Name = "RepairCore", Direction = "C2S" },
	{ Name = "ClaimOfflineEarnings", Direction = "C2S" },
	{ Name = "RegisterHit", Direction = "C2S" },
	{ Name = "RequestTrade", Direction = "C2S" },
	{ Name = "RespondTrade", Direction = "C2S" },
	{ Name = "StateSync", Direction = "S2C" },
	{ Name = "WaveEvent", Direction = "S2C" },
	{ Name = "OfflineReport", Direction = "S2C" },
}

local SCRIPTS = {
	{ Path = "ReplicatedStorage/Ironhold/Config/GameConfig", Class = "ModuleScript", Source = SRC_GAMECONFIG },
	{ Path = "ReplicatedStorage/Ironhold/Shared/Validators", Class = "ModuleScript", Source = SRC_VALIDATORS },
	{ Path = "ReplicatedStorage/Ironhold/Shared/RateLimiter", Class = "ModuleScript", Source = SRC_RATELIMITER },
	{ Path = "ServerScriptService/Ironhold/ServerBootstrap", Class = "Script", Source = SRC_SERVER_BOOTSTRAP },
	{ Path = "StarterPlayerScripts/Ironhold/ClientBootstrap", Class = "LocalScript", Source = SRC_CLIENT_BOOTSTRAP },
}

----------------------------------------------------------------
-- Path helpers
----------------------------------------------------------------

local function splitPath(path)
	local parts = {}
	for part in string.gmatch(path, "[^/]+") do
		parts[#parts + 1] = part
	end
	return parts
end

local function resolveExisting(path)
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

local function isScaffoldInstalled()
	for _, rootPath in ipairs(ROOT_PATHS) do
		local existing = resolveExisting(rootPath)
		if existing and existing:GetAttribute(SCAFFOLD_ATTRIBUTE) then
			return true, existing
		end
	end
	return false, nil
end

----------------------------------------------------------------
-- Actions
----------------------------------------------------------------

local function installScaffold()
	local alreadyInstalled, existing = isScaffoldInstalled()
	if alreadyInstalled then
		warn("[Ironhold] Scaffold already present at " .. existing:GetFullName()
			.. " (version " .. tostring(existing:GetAttribute(SCAFFOLD_ATTRIBUTE)) .. ")."
			.. " Use 'Remove Scaffold' first if you want a clean install.")
		return false
	end

	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: install scaffold")

	local createdFolders, createdRemotes, createdScripts = 0, 0, 0
	local problems = {}

	for _, folderPath in ipairs(FOLDER_PATHS) do
		local folder, err = resolveOrCreate(folderPath)
		if folder then
			createdFolders = createdFolders + 1
		else
			table.insert(problems, folderPath .. ": " .. tostring(err))
		end
	end

	for _, rootPath in ipairs(ROOT_PATHS) do
		local rootFolder = resolveExisting(rootPath)
		if rootFolder then
			rootFolder:SetAttribute(SCAFFOLD_ATTRIBUTE, SCAFFOLD_VERSION)
		end
	end

	local remotesFolder = resolveExisting("ReplicatedStorage/Ironhold/Remotes")
	if remotesFolder then
		for _, spec in ipairs(REMOTES) do
			if not remotesFolder:FindFirstChild(spec.Name) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = spec.Name
				remote:SetAttribute("Direction", spec.Direction)
				remote.Parent = remotesFolder
				createdRemotes = createdRemotes + 1
			end
		end
	else
		table.insert(problems, "Remotes folder could not be resolved")
	end

	for _, spec in ipairs(SCRIPTS) do
		local parts = splitPath(spec.Path)
		local leafName = table.remove(parts, #parts)
		local parentPath = table.concat(parts, "/")
		local parent = resolveOrCreate(parentPath)
		if not parent then
			table.insert(problems, spec.Path .. ": parent could not be resolved")
		elseif parent:FindFirstChild(leafName) then
			table.insert(problems, spec.Path .. ": already exists, left untouched")
		else
			local ok, err = pcall(function()
				-- "newScript", not "script": the plugin's own script reference must
				-- not be shadowed inside this closure.
				local newScript = Instance.new(spec.Class)
				newScript.Name = leafName
				newScript.Source = spec.Source
				-- Marks the script as plugin-owned so later slice installers may replace it.
				newScript:SetAttribute("IronholdScaffoldScript", true)
				newScript.Parent = parent
			end)
			if ok then
				createdScripts = createdScripts + 1
			else
				table.insert(problems, spec.Path .. ": " .. tostring(err))
			end
		end
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print(("[Ironhold] Scaffold installed (version %d): %d folders, %d remotes, %d scripts."):format(
		SCAFFOLD_VERSION, createdFolders, createdRemotes, createdScripts
	))

	if #problems > 0 then
		warn("[Ironhold] Completed with " .. tostring(#problems) .. " issue(s):")
		for _, problem in ipairs(problems) do
			warn("  - " .. problem)
		end
	end

	return true
end

local function removeScaffold()
	local recording = ChangeHistoryService:TryBeginRecording("Ironhold: remove scaffold")

	local removed, skipped = 0, 0
	for _, rootPath in ipairs(ROOT_PATHS) do
		local existing = resolveExisting(rootPath)
		if existing then
			if existing:GetAttribute(SCAFFOLD_ATTRIBUTE) then
				existing:Destroy()
				removed = removed + 1
			else
				skipped = skipped + 1
				warn("[Ironhold] Skipped " .. rootPath
					.. ": no " .. SCAFFOLD_ATTRIBUTE .. " attribute, so it was not created by this plugin.")
			end
		end
	end

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	print(("[Ironhold] Removed %d scaffold root(s), skipped %d."):format(removed, skipped))
	return removed > 0
end

local function openGameConfig()
	local configModule = resolveExisting("ReplicatedStorage/Ironhold/Config/GameConfig")
	if not configModule then
		warn("[Ironhold] GameConfig not found. Install the scaffold first.")
		return false
	end

	local ok, err = pcall(function()
		plugin:OpenScript(configModule)
	end)
	if not ok then
		warn("[Ironhold] Could not open GameConfig: " .. tostring(err))
		return false
	end
	return true
end

----------------------------------------------------------------
-- Toolbar
----------------------------------------------------------------

local toolbar = plugin:CreateToolbar("Ironhold")

local installButton = toolbar:CreateButton("Install Scaffold", "Create the IRONHOLD container tree, remotes, config and bootstrap stubs", "")
local removeButton = toolbar:CreateButton("Remove Scaffold", "Remove only the instances this plugin created", "")
local openConfigButton = toolbar:CreateButton("Open GameConfig", "Open the content and tuning module in the Script Editor", "")

installButton.ClickableWhenViewportHidden = true
removeButton.ClickableWhenViewportHidden = true
openConfigButton.ClickableWhenViewportHidden = true

installButton.Click:Connect(function()
	local ok, err = pcall(installScaffold)
	if not ok then
		warn("[Ironhold] Install failed: " .. tostring(err))
	end
end)

removeButton.Click:Connect(function()
	local ok, err = pcall(removeScaffold)
	if not ok then
		warn("[Ironhold] Remove failed: " .. tostring(err))
	end
end)

openConfigButton.Click:Connect(function()
	local ok, err = pcall(openGameConfig)
	if not ok then
		warn("[Ironhold] Open config failed: " .. tostring(err))
	end
end)

print("[Ironhold] Builder plugin loaded. Scaffold version " .. tostring(SCAFFOLD_VERSION) .. ".")
