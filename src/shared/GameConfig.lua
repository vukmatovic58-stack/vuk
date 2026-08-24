--[[
	GameConfig - single source of truth for IRONHOLD content, tuning and feature flags.

	Safe to replicate: no secrets and nothing exploit-sensitive. Enforcement of these
	values happens in server services; this module only describes them.

	Numbers were computed against Luau's double-precision integer limit
	(2^53 = 9007199254740992). Do not raise CostGrowthDefault without recomputing:
	1.18 reaches 3.96e19 at level 250 and silently loses integer precision.
]]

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

-- Persistence. A failed load must never overwrite stored data with defaults, and a
-- player who cannot acquire the session lock plays read-only rather than risking a
-- split-brain write.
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

-- ProductIds are 0 until they are created in the Creator Hub. MonetizationService
-- refuses to grant anything while a product id is 0, so a half-configured game cannot
-- hand out free rewards.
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
