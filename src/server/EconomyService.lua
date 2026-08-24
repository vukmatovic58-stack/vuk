--[[
	EconomyService - the ONLY authoritative mutation path for currency.

	No other system writes balances. Amounts are validated and clamped before they
	enter state; a failed spend never mutates anything.

	Slice 1 scope: coins only. Ore and ingots exist in the schema but stay at zero
	until the production slice lands.
]]

local EconomyService = {}

local MAX_CURRENCY = {}
local balances = {}
local listeners = {}

function EconomyService.init(config)
	MAX_CURRENCY = {
		Coins = config.Economy.MaxCoins,
		Ore = config.Economy.MaxOre,
		Ingots = config.Economy.MaxIngots,
		Gems = config.Economy.MaxGems,
	}
end

-- Listeners are spawned so a failing listener cannot break the mutation that fired it.
local function emit(player, currency, delta)
	for _, callback in ipairs(listeners) do
		task.spawn(callback, player, currency, delta)
	end
end

function EconomyService.onChange(callback)
	table.insert(listeners, callback)
end

function EconomyService.setup(player, startingCoins)
	local max = MAX_CURRENCY.Coins or 0
	local coins = startingCoins
	if type(coins) ~= "number" or coins ~= coins or coins < 0 then
		coins = 0
	end
	balances[player.UserId] = {
		Coins = math.min(coins, max),
		Ore = 0,
		Ingots = 0,
		Gems = 0,
	}
end

function EconomyService.teardown(player)
	balances[player.UserId] = nil
end

function EconomyService.get(player, currency)
	local balance = balances[player.UserId]
	if not balance then
		return 0
	end
	return balance[currency] or 0
end

-- Read-only affordability check. Deliberately does not reserve or mutate anything:
-- reservation would need expiry handling, and every spend path re-validates anyway.
function EconomyService.canAfford(player, currency, amount)
	if not MAX_CURRENCY[currency] then
		return false
	end
	if type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false
	end
	return EconomyService.get(player, currency) >= amount
end

function EconomyService.getSnapshot(player)
	local balance = balances[player.UserId]
	local copy = {}
	if balance then
		for currency, amount in pairs(balance) do
			copy[currency] = amount
		end
	end
	return copy
end

-- Returns true, or false plus a reason code for diagnostics.
function EconomyService.spend(player, currency, amount)
	if not MAX_CURRENCY[currency] then
		return false, "UNKNOWN_CURRENCY"
	end
	if type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false, "INVALID_AMOUNT"
	end
	local balance = balances[player.UserId]
	if not balance then
		return false, "NO_BALANCE"
	end
	local current = balance[currency] or 0
	if current < amount then
		return false, "INSUFFICIENT_FUNDS"
	end
	balance[currency] = current - amount
	emit(player, currency, -amount)
	return true
end

-- Returns the amount actually granted, which may be less than requested at the cap.
function EconomyService.earn(player, currency, amount)
	local max = MAX_CURRENCY[currency]
	if not max then
		return 0
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local balance = balances[player.UserId]
	if not balance then
		return 0
	end
	local current = balance[currency] or 0
	local granted = math.min(amount, max - current)
	if granted <= 0 then
		return 0
	end
	balance[currency] = current + granted
	emit(player, currency, granted)
	return granted
end

return EconomyService
