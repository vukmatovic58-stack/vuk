--[[
	ClientBootstrap - starts IRONHOLD client controllers.

	Presentation only. Every value shown here is sent by the server, and nothing in the
	client can change game state directly.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WAIT_TIMEOUT = 10

local function waitFor(container, name)
	if not container then
		return nil
	end
	return container:WaitForChild(name, WAIT_TIMEOUT)
end

local root = waitFor(ReplicatedStorage, "Ironhold")
if not root then
	warn("[Ironhold] ClientBootstrap: ReplicatedStorage/Ironhold missing. Controllers not started.")
	return
end

local Config = require(waitFor(waitFor(root, "Config"), "GameConfig"))
local remotes = waitFor(root, "Remotes")
local controllers = waitFor(script, "Controllers")

local HudController = require(waitFor(controllers, "HudController"))
local BuildController = require(waitFor(controllers, "BuildController"))
local SiegeController = require(waitFor(controllers, "SiegeController"))

local stateSync = waitFor(remotes, "StateSync")
local localPlayer = Players.LocalPlayer

local function applySnapshot(snapshot)
	if type(snapshot) ~= "table" then
		return
	end
	HudController.update(snapshot)
	BuildController.update(snapshot)
	SiegeController.update(snapshot)
end

HudController.init(localPlayer, remotes)
BuildController.init(remotes)
SiegeController.init()

if stateSync then
	stateSync.OnClientEvent:Connect(applySnapshot)
end

print("[Ironhold] ClientBootstrap online | full game | schema v" .. tostring(Config.SchemaVersion))
