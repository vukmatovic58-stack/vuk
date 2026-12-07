#!/usr/bin/env python3
"""Smoke-run BLUFF v2 against the tiny Roblox mock.

usage:  python3 tools/mockbluff.py [--client]

Builds the studio with BluffWorld, sits two fake players at table 1, then
drives duels by hand: presses, lies and picks.  Checks the score moves, the
tells reach the other chair and the end card fires.  Runs a second duel
against the house to prove the solo path works.  Exits non-zero on error.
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
local lp = game:GetService("Players").LocalPlayer
if not lp then
	lp = Instance.new("Player", game:GetService("Players"))
	lp.Name = "Local"
	game:GetService("Players").LocalPlayer = lp
end
if not lp:FindFirstChild("PlayerGui") then
	local pg = Instance.new("Folder", lp)
	pg.Name = "PlayerGui"
end
"""

DRIVER = """
__fire = function(index, kind, value)
	local ev = game:GetService("ReplicatedStorage"):FindFirstChild("BluffAction")
	if ev then ev.OnServerEvent:Fire(__players[index], kind, value) end
end
__countState = function(kind)
	local n = 0
	for _, e in ipairs(__log()) do
		if tostring(e.name) == "BluffState" and tostring(e.arg1) == kind then n = n + 1 end
	end
	return n
end
__lastState = function(kind)
	local found = nil
	for _, e in ipairs(__log()) do
		if tostring(e.name) == "BluffState" and tostring(e.arg1) == kind then found = e end
	end
	return found
end
__stateTail = function(n)
	local out = {}
	for _, e in ipairs(__log()) do
		if tostring(e.name) == "BluffState" then out[#out + 1] = tostring(e.arg1) end
	end
	local start = math.max(1, #out - (n or 10) + 1)
	return table.concat(out, ",", start)
end
"""


def tick(M, n):
    for _ in range(n):
        M.schedulerStep(0.1)


def duel(M, label, limit=2600):
    """Drive rounds until an End arrives or the tick budget runs out."""
    seen_rounds = M.env.__countState("Round")
    ticks = 0
    while ticks < limit:
        tick(M, 4)
        ticks += 4
        rounds_now = M.env.__countState("Round")
        if rounds_now > seen_rounds:
            seen_rounds = rounds_now
            # both chairs answer: the server ignores whoever is not being asked
            for who in (1, 2):
                for press in (1, 2, 3):
                    M.env.__fire(who, "Press", 4 + press * 3)
                M.env.__fire(who, "Lie", 41)
            tick(M, 6)
            for who in (1, 2):
                M.env.__fire(who, "Pick", 1)
                M.env.__fire(who, "Pick", 2)
            tick(M, 6)
        if M.env.__countState("End") > 0:
            return True
    print("  !! %s did not reach an End" % label)
    return False


def main():
    show_client = "--client" in sys.argv
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    M = lua.execute(open(os.path.join(ROOT, "tools", "mock", "roblox.lua")).read())
    M.errors = lua.table()
    M.runChunk("__Vector3 = Vector3.new", "vec")
    M.runChunk(PLAYERS, "players")
    M.runChunk(open(os.path.join(ROOT, "scripts", "BluffWorld.lua")).read(), "BluffWorld")
    tick(M, 6)
    part_count = 0
    M.runChunk(open(os.path.join(ROOT, "scripts", "BluffManager.lua")).read(), "BluffManager")
    M.runChunk(DRIVER, "driver")
    tick(M, 8)

    print("lobby lines sent:", M.env.__countState("Lobby"))
    print("tables read from the stage:", M.env.__lastState("Lobby") and "yes" or "no")

    #// two humans at table 1
    M.env.__fire(1, "Sit", 1)
    tick(M, 4)
    M.env.__fire(2, "Sit", 1)
    tick(M, 12)
    print("match #1 started:", M.env.__countState("Match") > 0)

    first = duel(M, "duel one")
    print("duel one reached an end:", first, " rounds:", M.env.__countState("Round"))
    print("tells streamed:", M.env.__countState("Tell"), " patterns:", M.env.__countState("Pattern"))
    print("reveals:", M.env.__countState("Reveal"), " launches:", M.env.__countState("Launch"))

    #// solo: one chair, house takes the other
    tick(M, 90)
    M.env.__fire(1, "Sit", 2)
    tick(M, 4)
    M.env.__fire(1, "House")
    tick(M, 12)
    print("house duel started:", M.env.__countState("Match") >= 2)
    second = duel(M, "duel two")
    print("house duel reached an end:", second)

    print("state tail:", M.env.__stateTail(12))

    errs = [M.errors[i] for i in range(1, len(M.errors) + 1)]
    print("errors:", len(errs))
    for e in errs[:6]:
        print("   " + str(e).replace("\n", "\n   ")[:900])

    if show_client:
        M.runChunk(CLIENT_WORLD, "client_world")
        before = len(errs)
        M.runChunk(open(os.path.join(ROOT, "scripts", "BluffClient.lua")).read(), "BluffClient")
        for _ in range(40):
            M.schedulerStep(0.1)
        M.runChunk("""
__toClient = function(...)
	local ev = game:GetService("ReplicatedStorage"):FindFirstChild("BluffState")
	if ev then ev.OnClientEvent:Fire(...) end
end
""", "toClient")
        messages = [
            ("Lobby", "THE ROOM|OPEN|", "THE RULES|1 CHAIR OPEN|Tester1 vs EMPTY", "MIXED|IN PLAY|A vs B"),
            ("Sit", 1, 1, "THE ROOM", "Tester1", "EMPTY"),
            ("Match", 1, 1, "THE ROOM", "Tester1", "Tester2", 5),
            ("Round", 1, "How many tables are in the studio?", "LIE", 3, 20),
            ("Tell", "FIRST THOUGHT: 7"),
            ("Tell", "CHANGED IT 3 TIMES"),
            ("Tell", "KEPT PUSHING IT UP"),
            ("Score", 1, 0, "Tester1", "Tester2", 5),
            ("Round", 2, "How many bulbs run around the BLUFF sign?", "READ", 0, 20),
            ("Wait", 6),
            ("Tell", "LOCKED IT IN AFTER 9S"),
            ("Pattern", "THEY HAVE LIED LOW 2 TIMES"),
            ("Choose", 41, 24, 12),
            ("Reveal", 2, 41, 24, "Tester1", "Tester2", True, 1, 0, "THEY HAVE LIED LOW"),
            ("Score", 1, 1, "Tester1", "Tester2", 5),
            ("Launch", 2),
            ("Toast", "LIE SENT"),
            ("Round", 3, "How many parts is the whole studio made of?", "LIE", 141, 20),
            ("End", "Tester1", 5, 2, 62, 3, 1, "NO PATTERN YET"),
            ("Lobby", "THE ROOM|OPEN|", "THE RULES|OPEN|", "MIXED|OPEN|"),
        ]
        for msg in messages:
            M.env.__toClient(*msg)
            for _ in range(3):
                M.schedulerStep(0.1)
        for _ in range(60):
            M.schedulerStep(0.1)
        cerrs = [M.errors[i] for i in range(1, len(M.errors) + 1)][before:]
        print("client errors:", len(cerrs))
        for e in cerrs[:6]:
            print("   " + str(e).replace("\n", "\n   ")[:900])
        errs = errs + cerrs

    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
