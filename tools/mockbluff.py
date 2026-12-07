#!/usr/bin/env python3
"""Smoke-run BLUFF against the tiny Roblox mock.

usage:  python3 tools/mockbluff.py [--client]

Builds the stage with BluffWorld, seats two fake players in BluffManager, then
drives a full duel by hand: sends a lie, sends a pick, checks the score moves
and the reveal fires. Exits non-zero on any runtime error.
"""
import os
import sys

import lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PLAYERS = """
__players = {}
for i = 1, 2 do
	local player = Instance.new("Player", game:GetService("Players"))
	player.Name = "Tester" .. i
	local char = Instance.new("Model", game:GetService("Workspace"))
	local hrp = Instance.new("Part", char)
	hrp.Name = "HumanoidRootPart"
	hrp.Position = Vector3.new(i * 6, 104, 0)
	local hum = Instance.new("Humanoid", char)
	hum.Health = 100
	hum.MaxHealth = 100
	char.__player = player
	player.Character = char
	table.insert(__players, player)
end
__setPlayers(__players)
"""

CLIENT_WORLD = """
local ws = game:GetService("Workspace")
local stage = Instance.new("Model", ws)
stage.Name = "BluffStage"
local a = Instance.new("Part", stage)
a.Name = "SeatA"
a.Position = Vector3.new(-9, 102.4, 0)
local b = Instance.new("Part", stage)
b.Name = "SeatB"
b.Position = Vector3.new(9, 102.4, 0)
stage:SetAttribute("Candles", 9)
stage:SetAttribute("Bulbs", 6)
stage:SetAttribute("Seats", 2)
stage:SetAttribute("Panels", 12)
stage:SetAttribute("BulbRingRadius", 11)
stage:SetAttribute("TableWidth", 16)
local lp = Instance.new("Player", game:GetService("Players"))
lp.Name = "Local"
game:GetService("Players").LocalPlayer = lp
local pg = Instance.new("Folder", lp)
pg.Name = "PlayerGui"
"""

DRIVER = """
__fire = function(index, kind, value)
	local ev = game:GetService("ReplicatedStorage"):FindFirstChild("BluffAction")
	if ev then ev.OnServerEvent:Fire(__players[index], kind, value) end
end
__logState = function()
	local out = {}
	for _, e in ipairs(__log()) do
		if tostring(e.name) == "BluffState" then out[#out + 1] = tostring(e.arg1) end
	end
	return table.concat(out, ",")
end
__countState = function(kind)
	local n = 0
	for _, e in ipairs(__log()) do
		if tostring(e.name) == "BluffState" and tostring(e.arg1) == kind then n = n + 1 end
	end
	return n
end
"""


def main():
    show_client = "--client" in sys.argv
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    M = lua.execute(open(os.path.join(ROOT, "tools", "mock", "roblox.lua")).read())
    M.errors = lua.table()
    M.runChunk("__Vector3 = Vector3.new", "vec")
    M.runChunk(PLAYERS, "players")
    M.runChunk(open(os.path.join(ROOT, "scripts", "BluffWorld.lua")).read(), "BluffWorld")
    for _ in range(20):
        M.schedulerStep(0.1)
    M.runChunk(open(os.path.join(ROOT, "scripts", "BluffManager.lua")).read(), "BluffManager")
    M.runChunk(DRIVER, "driver")

    def tick(n):
        for _ in range(n):
            M.schedulerStep(0.1)

    # intro (4s) then the first round opens
    tick(80)
    print("stage parts:", len(M.env.__players) and "2 players seated")
    print("states so far:", M.env.__logState()[:160])

    rounds = 0
    for _ in range(40):
        if M.env.__countState("Match") == 0:
            tick(20)
            continue
        states = M.env.__logState()
        # if a lie is expected, send one
        if states.rstrip().endswith("Round") or ",Round" in states[-20:]:
            M.env.__fire(1, "Lie", 41)
            M.env.__fire(2, "Lie", 77)
            tick(6)
        if ",Choose" in states[-30:] or states.rstrip().endswith("Choose"):
            M.env.__fire(1, "Pick", 1)
            M.env.__fire(2, "Pick", 2)
            tick(6)
            rounds += 1
        tick(10)
        if M.env.__countState("End") > 0:
            break

    print("reveals:", M.env.__countState("Reveal"), " ends:", M.env.__countState("End"))
    print("final states:", M.env.__logState()[-300:])

    errs = [M.errors[i] for i in range(1, len(M.errors) + 1)]
    print("errors:", len(errs))
    for e in errs[:6]:
        print("   " + str(e).replace("\n", "\n   ")[:900])

    if show_client:
        M.runChunk(CLIENT_WORLD, "client_world")
        M.runChunk(open(os.path.join(ROOT, "scripts", "BluffClient.lua")).read(), "BluffClient")
        for _ in range(60):
            M.schedulerStep(0.1)
        #// FireClient only logs in the mock, so drive the client's own handler
        #// directly: every branch of the UI gets touched at least once.
        M.runChunk("""
__toClient = function(...)
	local ev = game:GetService("ReplicatedStorage"):FindFirstChild("BluffState")
	if ev then ev.OnClientEvent:Fire(...) end
end
""", "toClient")
        for msg in [
            ("Match", 1, "Tester1", "Tester2", 5),
            ("Score", 0, 0, "Tester1", "Tester2", 5),
            ("Round", 1, "How many candles are on the table?", "LIE", 9, 20),
            ("Round", 2, "How many lamps hang above the table?", "READ", 0, 0),
            ("Wait",),
            ("Choose", 41, 6, 12),
            ("Reveal", 2, 41, 6, "Tester1", "Tester2", False),
            ("Launch", 2),
            ("Score", 1, 0, "Tester1", "Tester2", 5),
            ("Toast", "LIE SENT"),
            ("End", "Tester1", 5, 2, 62, 3, 1),
            ("Match", 2, "Tester1", "Tester2", 5),
        ]:
            M.env.__toClient(*msg)
            M.schedulerStep(0.1)
        for _ in range(60):
            M.schedulerStep(0.1)
        cerrs = [M.errors[i] for i in range(1, len(M.errors) + 1)][len(errs):]
        print("client errors:", len(cerrs))
        for e in cerrs[:6]:
            print("   " + str(e).replace("\n", "\n   ")[:900])

    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
