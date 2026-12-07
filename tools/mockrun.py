#!/usr/bin/env python3
"""Smoke-run the game scripts against a tiny Roblox mock (tools/mock/roblox.lua).

usage:  python3 tools/mockrun.py [EchoWorld] [EchoManager] [EchoClient] [EchoEffects]

Each script gets: a construct pass, a few hundred scheduler ticks, then a
scenario pass that fires the same remotes a real session would, then more
ticks.  Every print/warn and every runtime error is reported.  Not a
simulator - it proves the construct and remote paths don't index or call nil.
"""
import os
import sys

import lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

DIAG = """
__diag = function()
	local ws = game:GetService("Workspace")
	local out = {}
	for _, n in ipairs({ "RoundItems", "Pickups", "TheWatcher", "HouseMap", "Lobby" }) do
		local c = ws:FindFirstChild(n)
		if c then out[#out + 1] = n .. "(" .. #c:GetChildren() .. ")" end
	end
	local gui = game:GetService("Players").LocalPlayer
	out[#out + 1] = "ticks=" .. tostring(__steps())
	return table.concat(out, " ")
end
"""

WORLD_SETUP = ""

MANAGER_SETUP = """
local Workspace = game:GetService("Workspace")
local lobby = Instance.new("Folder", Workspace)
lobby.Name = "Lobby"
local arena = Instance.new("Model", Workspace)
arena.Name = "HouseMap"
local floor = Instance.new("Part", arena)
floor.Name = "HouseFloor"
floor.Size = Vector3.new(200, 2, 360)
floor.Position = Vector3.new(0, 0, -160)
arena.WorldPivot = CFrame.new(0, 0, -160)
for i = 1, 6 do
	local h = Instance.new("Part", arena)
	h.Name = "HideWall_" .. i
	h.Size = Vector3.new(64, 24, 3)
	h.Position = Vector3.new(-64, 12, -72 - i * 40)
end
local watcher = Instance.new("Model", Workspace)
watcher.Name = "TheWatcher"
for _, n in ipairs({ "Torso", "Head", "EyeLeft", "EyeRight", "ArmLeft", "ArmRight", "HandLeft", "HandRight", "HornLeft", "HornRight", "Decor_Cape", "Decor_Rib1", "Decor_Collar" }) do
	local p = Instance.new("Part", watcher)
	p.Name = n
	p.Position = Vector3.new(0, 6, 0)
end
__players = {}
for i = 1, 2 do
	local player = Instance.new("Player", game:GetService("Players"))
	player.Name = "Tester" .. i
	local char = Instance.new("Model", Workspace)
	local hrp = Instance.new("Part", char)
	hrp.Name = "HumanoidRootPart"
	hrp.Position = Vector3.new(i * 6, 5, -300)
	local hum = Instance.new("Humanoid", char)
	hum.Health = 100
	hum.MaxHealth = 100
	char.__player = player
	player.Character = char
	table.insert(__players, player)
end
__setPlayers(__players)
"""

CLIENT_SETUP = """
local Players = game:GetService("Players")
local player = Instance.new("Player", Players)
player.Name = "Tester"
Players.LocalPlayer = player
local char = Instance.new("Model", game:GetService("Workspace"))
local hrp = Instance.new("Part", char)
hrp.Name = "HumanoidRootPart"
local hum = Instance.new("Humanoid", char)
hum.Health = 100
hum.MaxHealth = 100
player.Character = char
char.__player = player
for _, n in ipairs({ "RoundStateEvent", "EchoEvent", "EchoRevealEvent", "KnockbackEvent", "ShopEvent",
	"PopupEvent", "TutorialEvent", "HeartbeatEvent", "GhostEvent", "NoiseEvent",
	"ClapWaveEvent", "ModifierEvent", "FinaleEvent", "HudEvent", "GrabEvent" }) do
	local r = Instance.new("RemoteEvent", game:GetService("ReplicatedStorage"))
	r.Name = n
end
__setPlayers({ player })
__client = player
"""

MANAGER_SCENARIO = """
local RS = game:GetService("ReplicatedStorage")
local function remote(n) return RS:FindFirstChild(n) end
local p1, p2 = __players[1], __players[2]
local function dollars(p, n)
	local ls = p:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Coins")
	if c then c.Value = n end
end
dollars(p1, 5000)
-- buy the whole shop
local shop = remote("ShopEvent")
for _, key in ipairs({ "LongerSonar", "DoubleJump", "RainbowWave", "DecoyEcho", "SilentSoles",
	"SwiftFeet", "RichVein", "CoolHead", "IronSkin", "IronSkin", "BogusKey" }) do
	shop.__signals.OnServerEvent:Fire(p1, "Buy", key)
end
shop.__signals.OnServerEvent:Fire(p1, "Sync")
shop.__signals.OnServerEvent:Fire(p1, "Nonsense")
-- every ability, twice (cooldowns must hold)
local echo = remote("EchoEvent")
for _ = 1, 2 do
	echo.__signals.OnServerEvent:Fire(p1, "Pulse")
	echo.__signals.OnServerEvent:Fire(p1, "Clap", __Vector3(0, 0, -1))
	echo.__signals.OnServerEvent:Fire(p1, "Crouch", true)
	echo.__signals.OnServerEvent:Fire(p1, "Crouch", false)
	echo.__signals.OnServerEvent:Fire(p1, "Decoy")
end
echo.__signals.OnServerEvent:Fire(p1, "Clap", nil)
echo.__signals.OnServerEvent:Fire(p2, "Pulse")
-- ghost tricks + grab escape + tutorial ack
local ghost = remote("GhostEvent")
for _, act in ipairs({ "Creak", "Flicker", "Knock", "Whisper", "Garbage" }) do
	ghost.__signals.OnServerEvent:Fire(p2, act)
end
remote("GrabEvent").__signals.OnServerEvent:Fire(p1, "Escape")
remote("TutorialEvent").__signals.OnServerEvent:Fire(p1, "Done")
-- force a watcher grab on the player so the QTE path runs server side
__grabTest()
"""

MANAGER_HELPERS = """
__grabTest = function()
	local ws = game:GetService("Workspace")
	local p1 = __players[1]
	if not p1 or not p1.Character then return end
	local hrp = p1.Character:FindFirstChild("HumanoidRootPart")
	local watcher = ws:FindFirstChild("TheWatcher")
	if hrp and watcher and watcher.Parent then
		local torso = watcher:FindFirstChild("Torso")
		if torso then
			hrp.Position = torso.Position
			hrp.__props.Position = torso.Position
		end
	end
end
"""

CLIENT_SCENARIO = """
local RS = game:GetService("ReplicatedStorage")
local function remote(n) return RS:FindFirstChild(n) end
local p = __client
p:SetAttribute("InRound", true)
remote("RoundStateEvent").__signals.OnClientEvent:Fire("INTERMISSION", 20, "")
remote("RoundStateEvent").__signals.OnClientEvent:Fire("ACTIVE", 180, "GO", nil, false)
remote("RoundStateEvent").__signals.OnClientEvent:Fire("ACTIVE", 15, "x", 7, true)
remote("RoundStateEvent").__signals.OnClientEvent:Fire("ENDED", 3, "WINNER")
remote("ModifierEvent").__signals.OnClientEvent:Fire("TIGHT", "TIGHT ARENA", "small")
remote("ModifierEvent").__signals.OnClientEvent:Fire("NONE", "NEXT ROUND", "")
remote("FinaleEvent").__signals.OnClientEvent:Fire("DETONATION", 20)
remote("FinaleEvent").__signals.OnClientEvent:Fire("ENDED", 0)
remote("GhostEvent").__signals.OnClientEvent:Fire("Creak", nil)
remote("GhostEvent").__signals.OnClientEvent:Fire("Flicker")
remote("PopupEvent").__signals.OnClientEvent:Fire("PURCHASED COOL HEAD!")
remote("HudEvent").__signals.OnClientEvent:Fire(64, true, 2)
remote("ShopEvent").__signals.OnClientEvent:Fire({ LongerSonar = true, CoolHead = true, DecoyEcho = true })
remote("ShopEvent").__signals.OnClientEvent:Fire("__open")
remote("ShopEvent").__signals.OnClientEvent:Fire(12)
remote("TutorialEvent").__signals.OnClientEvent:Fire("Open")
remote("TutorialEvent").__signals.OnClientEvent:Fire("Close")
remote("HeartbeatEvent").__signals.OnClientEvent:Fire(p.Name)
remote("HeartbeatEvent").__signals.OnClientEvent:Fire(nil)
remote("GrabEvent").__signals.OnClientEvent:Fire("Start", 25)
remote("GrabEvent").__signals.OnClientEvent:Fire("End", false)
remote("KnockbackEvent").__signals.OnClientEvent:Fire(__Vector3(0, 40, -10))
remote("EchoRevealEvent").__signals.OnClientEvent:Fire(__Vector3(0, 5, -60), 65, 2.5, nil)
remote("ClapWaveEvent").__signals.OnClientEvent:Fire({ __Vector3(0, 5, -60), __Vector3(0, 5, -70) }, nil)
remote("NoiseEvent").__signals.OnClientEvent:Fire("SPRINT", __Vector3(4, 5, -80))
remote("NoiseEvent").__signals.OnClientEvent:Fire("DECOY", __Vector3(4, 5, -80))
p:SetAttribute("InRound", false)
"""

EFFECTS_SCENARIO = """
local RS = game:GetService("ReplicatedStorage")
local function remote(n) return RS:FindFirstChild(n) end
remote("EchoRevealEvent").__signals.OnClientEvent:Fire(__Vector3(0, 5, -60), 65, 2.5, nil)
remote("ClapWaveEvent").__signals.OnClientEvent:Fire({ __Vector3(0, 5, -60), __Vector3(1, 5, -70) }, nil)
remote("KnockbackEvent").__signals.OnClientEvent:Fire(__Vector3(0, 40, -10))
remote("NoiseEvent").__signals.OnClientEvent:Fire("SPRINT", __Vector3(4, 5, -80))
remote("HeartbeatEvent").__signals.OnClientEvent:Fire("Tester")
remote("HeartbeatEvent").__signals.OnClientEvent:Fire(nil)
remote("FinaleEvent").__signals.OnClientEvent:Fire("DETONATION", 20)
remote("PopupEvent").__signals.OnClientEvent:Fire("PURCHASED COOL HEAD!")
remote("PopupEvent").__signals.OnClientEvent:Fire("TOO LOUD! YOU JUST PINGED YOURSELF")
"""

CONFIG = {
    "EchoWorld": (WORLD_SETUP, "", ""),
    "EchoManager": (MANAGER_SETUP, MANAGER_HELPERS + MANAGER_SCENARIO, ""),
    "EchoClient": (CLIENT_SETUP, CLIENT_SCENARIO, ""),
    "EchoEffects": (CLIENT_SETUP, EFFECTS_SCENARIO, ""),
}


FULL_SETUP = MANAGER_SETUP  # players + map come from EchoWorld in Full mode

FULL_HELPERS = """
__watcherPos = function()
	local w = game:GetService("Workspace"):FindFirstChild("TheWatcher")
	if not w or not w.Parent then return nil end
	local t = w:FindFirstChild("Torso")
	if not t or not t.CFrame then return nil end
	local p = t.CFrame.Position
	return { p.X, p.Y, p.Z }
end
__remoteLog = function()
	local out = {}
	for i, e in ipairs(__log()) do
		out[i] = e.kind .. ":" .. tostring(e.name) .. "=" .. tostring(e.arg1)
	end
	return table.concat(out, " | ")
end
"""


def run_full(lua, Mock):
    """Build the real map with EchoWorld, then dry-run EchoManager against it."""
    Mock.errors = lua.table()
    Mock.runChunk(DIAG, "diag")
    Mock.runChunk("__Vector3 = Vector3.new", "vec")
    Mock.runChunk(MANAGER_SETUP_PLAYERS_ONLY, "players")
    Mock.runChunk(open(os.path.join(ROOT, "scripts", "EchoWorld.lua")).read(), "EchoWorld")
    for _ in range(20):
        Mock.schedulerStep(0.1)
    Mock.runChunk(FULL_HELPERS, "full_helpers")
    Mock.runChunk(open(os.path.join(ROOT, "scripts", "EchoManager.lua")).read(), "EchoManager")

    print("=== Full (EchoWorld + EchoManager)")
    prev, travelled, stuck, maxstuck, samples = None, 0.0, 0, 0, []
    for i in range(2600):
        Mock.schedulerStep(0.1)
        if i % 25 == 0:
            pos = Mock.env.__watcherPos()
            if pos is not None:
                pos = tuple(pos.values())
                samples.append((round(i * 0.1, 1), pos))
                if prev is not None:
                    d = sum((a - b) ** 2 for a, b in zip(pos, prev)) ** 0.5
                    travelled += d
                    if d < 0.02:
                        stuck += 1
                        maxstuck = max(maxstuck, stuck)
                    else:
                        stuck = 0
                prev = pos
    errs = [Mock.errors[i] for i in range(1, len(Mock.errors) + 1)]
    print("    errors:", len(errs))
    for e in errs:
        print("    " + str(e).replace("\n", "\n    ")[:1400])
    print("    watcher travelled %.1f studs, longest stall %d samples" % (travelled, maxstuck))
    for t, p in samples[:6] + samples[-4:]:
        print("      t=%5.1f  pos=(%.1f, %.1f, %.1f)" % (t, p[0], p[1], p[2]))
    counts = {}
    for i in range(1, len(Mock.log) + 1):
        e = Mock.log[i]
        key = "%s:%s=%s" % (e.kind, e.name, e.arg1)
        counts[key] = counts.get(key, 0) + 1
    for k in sorted(counts, key=lambda k: -counts[k])[:14]:
        print("      %-46s x%d" % (k, counts[k]))
    return 1 if errs else 0


MANAGER_SETUP_PLAYERS_ONLY = """
__players = {}
for i = 1, 2 do
	local player = Instance.new("Player", game:GetService("Players"))
	player.Name = "Tester" .. i
	local char = Instance.new("Model", game:GetService("Workspace"))
	local hrp = Instance.new("Part", char)
	hrp.Name = "HumanoidRootPart"
	hrp.Position = Vector3.new(i * 6, 5, -300)
	local hum = Instance.new("Humanoid", char)
	hum.Health = 100
	hum.MaxHealth = 100
	char.__player = player
	player.Character = char
	table.insert(__players, player)
end
__setPlayers(__players)
"""


def main():
    args = sys.argv[1:] or ["EchoWorld", "EchoManager", "EchoClient", "EchoEffects"]
    if args == ["Full"]:
        lua = lupa.LuaRuntime(unpack_returned_tuples=True)
        Mock = lua.execute(open(os.path.join(ROOT, "tools", "mock", "roblox.lua")).read())
        return run_full(lua, Mock)
    names = args
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    Mock = lua.execute(open(os.path.join(ROOT, "tools", "mock", "roblox.lua")).read())
    worst = 0

    for name in names:
        Mock.errors = lua.table()
        setup, scenario, _ = CONFIG.get(name, ("", "", ""))
        Mock.runChunk(DIAG, "diag")
        Mock.runChunk("__Vector3 = Vector3.new", "vec")
        if setup:
            Mock.runChunk(setup, "setup_" + name)
        src = open(os.path.join(ROOT, "scripts", name + ".lua")).read()
        Mock.runChunk(src, name)
        for _ in range(260):
            Mock.schedulerStep(0.1)
        if scenario:
            Mock.runChunk(scenario, "scenario_" + name)
        for _ in range(300):
            Mock.schedulerStep(0.1)

        errs = [Mock.errors[i] for i in range(1, len(Mock.errors) + 1)]
        worst += len(errs)
        print("=== %s: %s" % (name, "OK" if not errs else "%d error(s)" % len(errs)))
        for e in errs:
            print("    " + str(e).replace("\n", "\n    ")[:1400])
        try:
            print("    world:", Mock.env.__diag())
        except Exception as exc:
            print("    diag failed:", exc)
    return 1 if worst else 0


if __name__ == "__main__":
    sys.exit(main())
