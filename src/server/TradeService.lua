--[[
	TradeService - coin transfer between players.

	Scope note: the game currently has no item inventory, so trades move coins only.
	Item trading arrives with an item system; the transaction shape below is already
	built for it (re-validate at commit, single atomic mutation, no partial state).

	Why this is safe against duplication:
	  - The transfer touches only in-memory state and performs NO yielding call, so it
	    cannot interleave with another request. Two "simultaneous" requests still run
	    one after the other in Luau.
	  - Balances are re-checked at commit time, not at offer time, so an offer cannot be
	    spent twice by mutating the balance in between.
	  - Each player may hold at most one pending offer, and it expires.

	The whole system sits behind Flags.TradingEnabled, which defaults to false.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end

local services = waitFor(ServerScriptService:WaitForChild("Ironhold", WAIT_TIMEOUT), "Services")
local shared = waitFor(ReplicatedStorage:WaitForChild("Ironhold", WAIT_TIMEOUT), "Shared")

local EconomyService = require(waitFor(services, "EconomyService"))
local Validators = require(waitFor(shared, "Validators"))

local TradeService = {}

local config = nil
local pending = {}
local notifier = nil

function TradeService.init(gameConfig)
	config = gameConfig
end

-- Set by ServerBootstrap so this module never touches a remote directly.
function TradeService.setNotifier(fn)
	notifier = fn
end

local function notify(player, kind, payload)
	if notifier then
		task.spawn(notifier, player, kind, payload)
	end
end

function TradeService.teardown(player)
	pending[player.UserId] = nil
end

local function expired(entry)
	return os.clock() - entry.Created > config.Trading.OfferTimeoutSeconds
end

function TradeService.request(player, targetUserId, coins)
	if not config.Flags.TradingEnabled or not config.Trading.Enabled then
		return false, "DISABLED"
	end
	if not Validators.integerInRange(targetUserId, 1, 1e12) then
		return false, "INVALID_TARGET"
	end
	if targetUserId == player.UserId then
		return false, "SELF_TRADE"
	end
	if not Validators.integerInRange(coins, config.Trading.MinCoins, config.Trading.MaxCoinsPerTrade) then
		return false, "INVALID_AMOUNT"
	end

	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return false, "TARGET_OFFLINE"
	end
	if not EconomyService.canAfford(player, "Coins", coins) then
		return false, "INSUFFICIENT_FUNDS"
	end

	pending[player.UserId] = {
		Other = targetUserId,
		Coins = coins,
		Created = os.clock(),
	}

	notify(target, "Incoming", {
		From = player.Name,
		FromUserId = player.UserId,
		Coins = coins,
	})
	notify(player, "Sent", { To = target.Name, Coins = coins })
	return true
end

function TradeService.respond(player, accept)
	if not config.Flags.TradingEnabled or not config.Trading.Enabled then
		return false, "DISABLED"
	end
	if not Validators.isBoolean(accept) then
		return false, "INVALID_ARGUMENT"
	end

	-- Find an offer addressed to this player.
	local senderId = nil
	local entry = nil
	for userId, candidate in pairs(pending) do
		if candidate.Other == player.UserId and not expired(candidate) then
			senderId = userId
			entry = candidate
			break
		end
	end

	if not entry then
		return false, "NO_OFFER"
	end

	pending[senderId] = nil

	if not accept then
		local sender = Players:GetPlayerByUserId(senderId)
		if sender then
			notify(sender, "Declined", { By = player.Name })
		end
		return true
	end

	local sender = Players:GetPlayerByUserId(senderId)
	if not sender then
		return false, "SENDER_LEFT"
	end

	-- Re-validate at commit time: balances may have changed since the offer was made.
	if not EconomyService.canAfford(sender, "Coins", entry.Coins) then
		notify(player, "Failed", { Reason = "SENDER_INSUFFICIENT" })
		return false, "SENDER_INSUFFICIENT"
	end

	local spent = EconomyService.spend(sender, "Coins", entry.Coins)
	if not spent then
		return false, "SPEND_FAILED"
	end

	-- Coins are capped by EconomyService.earn; anything above the cap is lost rather
	-- than duplicated, which is the safe direction for a failure.
	local granted = EconomyService.earn(player, "Coins", entry.Coins)

	notify(player, "Completed", { From = sender.Name, Coins = granted })
	notify(sender, "Completed", { To = player.Name, Coins = granted })
	return true
end

function TradeService.getState(player)
	local entry = pending[player.UserId]
	if not entry or expired(entry) then
		return { Pending = false }
	end
	local target = Players:GetPlayerByUserId(entry.Other)
	return {
		Pending = true,
		To = target and target.Name or "Unknown",
		Coins = entry.Coins,
	}
end

return TradeService
