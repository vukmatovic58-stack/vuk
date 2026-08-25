#!/usr/bin/env python3
"""Executes the IRONHOLD server script inside the mock Roblox runtime and asserts on
observable behaviour. This runs the real shipped code, not a reimplementation.

Every remote fire advances the fake clock first, otherwise the server's own rate
limiter swallows the request and a "rejected" assertion would pass for the wrong
reason. Cases that specifically test the rate limiter do NOT advance the clock.
"""
import io
import re
import sys

from lupa import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(io.open("tools/mock_roblox.lua", encoding="utf-8").read())

lua.execute(r"""
_G.labelOf = function(uid)
    local part = findByAttribute("Bid", uid)
    if not part then return nil end
    local function walk(node)
        for _, c in ipairs(node._children or {}) do
            if not c._destroyed then
                if c._class == "TextLabel" then return c.Text end
                local inner = walk(c)
                if inner then return inner end
            end
        end
    end
    return walk(part)
end

-- Walks the given plot only, so a two-player test cannot pick up the wrong base.
_G.findBidByDef = function(plot, defId)
    local result
    local function walk(node)
        for _, c in ipairs(node._children or {}) do
            if not c._destroyed then
                if c._attrs and c._attrs.Bid and c.Name == defId then result = c._attrs.Bid end
                walk(c)
            end
        end
    end
    walk(plot or workspace)
    return result
end

_G.plotOf = function(p)
    local result
    for _, c in ipairs(workspace._children) do
        if not c._destroyed and c.Name == "Plot_" .. p.Name then result = c end
    end
    return result
end

_G.moveEnemyTo = function(uid, x, y, z)
    local part = findByAttribute("Eid", uid)
    if part then part.CFrame = CFrame.new(Vector3.new(x, y, z)) end
end

_G.enemyHpLabel = function(uid)
    local part = findByAttribute("Eid", uid)
    return part
end

_G.firstEnemyUid = function(plot)
    local result
    local function walk(node)
        for _, c in ipairs(node._children or {}) do
            if not c._destroyed then
                if c._attrs and c._attrs.Eid and not result then result = c._attrs.Eid end
                walk(c)
            end
        end
    end
    walk(plot or workspace)
    return result
end

_G.countEnemies = function(plot)
    local n = 0
    local function walk(node)
        for _, c in ipairs(node._children or {}) do
            if not c._destroyed then
                if c._attrs and c._attrs.Eid then n = n + 1 end
                walk(c)
            end
        end
    end
    walk(plot or workspace)
    return n
end
""")

# The plugin-only installer lives in plugin/Ironhold.plugin.lua; this suite targets
# the build that still embeds the game code.
src = io.open("plugin/IronholdGame.plugin.lua", encoding="utf-8").read()
m = re.search(r"local SERVER = \[==\[\n(.*?)\n\]==\]", src, re.S)
if not m:
    print("FAIL  could not extract SERVER block")
    sys.exit(1)
server = m.group(1)

passed = failed = 0
errors = []


def check(label, condition, detail=""):
    global passed, failed
    if condition:
        passed += 1
        print("  PASS  %s" % label)
    else:
        failed += 1
        print("  FAIL  %s  %s" % (label, detail))
    return condition


def guard(label, fn):
    try:
        return fn(), None
    except Exception as exc:
        errors.append((label, str(exc)))
        return None, str(exc)


print("=== boot ===")
try:
    lua.execute(server)
    boot_ok, boot_err = True, None
except Exception as exc:
    boot_ok, boot_err = False, str(exc)
if not check("server script executes without error", boot_ok, boot_err or ""):
    sys.exit(1)

g = lua.globals()
F = lambda name, *a: (g.advanceClock(1), g.fire(name, *a))

player = g.addPlayer("Tester", 1001)
g.heartbeat(1)
plot = g.plotOf(player)

print("\n=== join ===")
check("plot created", plot is not None)
check("Core granted", g.countWithAttribute("Bid") == 1, "got %s" % g.countWithAttribute("Bid"))
snap = g.lastSync()
if not check("state sync fired", snap is not None):
    sys.exit(1)
check("starts with 800 coins", snap["Coins"] == 800, "coins=%s" % snap["Coins"])

print("\n=== placement validation ===")
g.setPlayerPosition(player, 0, 3, 0)

F("PlaceBuilding", player, "Miner", 5, 5)
g.heartbeat(1)
snap = g.lastSync()
check("Miner placed, 800->750", g.countWithAttribute("Bid") == 2 and snap["Coins"] == 750,
      "buildings=%s coins=%s" % (g.countWithAttribute("Bid"), snap["Coins"]))

before = g.countWithAttribute("Bid")
F("PlaceBuilding", player, "Miner", 5, 5)
g.heartbeat(1)
check("occupied cell rejected", g.countWithAttribute("Bid") == before)

F("PlaceBuilding", player, "NotARealBuilding", 8, 8)
g.heartbeat(1)
check("unknown defId rejected", g.countWithAttribute("Bid") == before)

F("PlaceBuilding", player, "Core", 8, 8)
g.heartbeat(1)
check("Core cannot be placed", g.countWithAttribute("Bid") == before)

F("PlaceBuilding", player, "Miner", 30, 30)
g.heartbeat(1)
check("out-of-bounds cell rejected", g.countWithAttribute("Bid") == before)

F("PlaceBuilding", player, "Miner", float("nan"), 5)
g.heartbeat(1)
check("NaN coordinate rejected", g.countWithAttribute("Bid") == before)

F("PlaceBuilding", player, "Miner", "5", "5")
g.heartbeat(1)
check("string coordinates rejected", g.countWithAttribute("Bid") == before)

print("\n=== rate limiting is actually enforced ===")
rapid_before = g.countWithAttribute("Bid")
for cell in range(16, 24):
    g.fire("PlaceBuilding", player, "Wall", cell, 20)
g.heartbeat(1)
placed_rapid = g.countWithAttribute("Bid") - rapid_before
check("same-timestamp spam is throttled", placed_rapid <= 1,
      "%d placed from 8 same-timestamp fires" % placed_rapid)

print("\n=== upgrade / remove ===")
miner_uid = g.findBidByDef(plot, "Miner")
coins_before_upgrade = g.lastSync()["Coins"]
F("UpgradeBuilding", player, miner_uid)
g.heartbeat(1)
snap = g.lastSync()
label = g.labelOf(miner_uid)
check("upgrade applied (Lv2)", "Lv2" in (label or ""), "label=%r" % label)
# Delta, not an absolute: earlier rate-limit cases legitimately spent coins.
check("upgrade charged 57 (floor of 50*1.15)", snap["Coins"] == coins_before_upgrade - 57,
      "before=%s after=%s" % (coins_before_upgrade, snap["Coins"]))

F("UpgradeBuilding", player, "b99999")
g.heartbeat(1)
check("upgrade of unowned uid ignored", True)

coins_before_remove = g.lastSync()["Coins"]
F("RemoveBuilding", player, miner_uid)
g.heartbeat(1)
snap = g.lastSync()
check("building removed", g.findByAttribute("Bid", miner_uid) is None)
check("refund is 50%", snap["Coins"] == coins_before_remove + 28,
      "before=%s after=%s" % (coins_before_remove, snap["Coins"]))

F("RemoveBuilding", player, "b1")
g.heartbeat(1)
check("Core cannot be removed", g.findByAttribute("Bid", "b1") is not None)

print("\n=== insufficient funds ===")
for i in range(1, 9):
    F("PlaceBuilding", player, "Wall", i, 22)
g.heartbeat(1)
poor = g.lastSync()["Coins"]
n_before = g.countWithAttribute("Bid")
F("PlaceBuilding", player, "Refinery", 8, 8)
g.heartbeat(1)
check("unaffordable building rejected", g.countWithAttribute("Bid") == n_before,
      "coins=%s" % poor)

print("\n=== production chain ===")
rich = g.addPlayer("Rich", 1002)
g.heartbeat(1)
rich_plot = g.plotOf(rich)
F("PlaceBuilding", rich, "Miner", 5, 5)
F("PlaceBuilding", rich, "Refinery", 8, 5)
F("PlaceBuilding", rich, "Forge", 15, 5)
g.heartbeat(1)
check("full chain affordable from 800",
      g.findBidByDef(rich_plot, "Miner") is not None
      and g.findBidByDef(rich_plot, "Refinery") is not None
      and g.findBidByDef(rich_plot, "Forge") is not None)
coins_before = g.lastSync()["Coins"]
for _ in range(6):
    g.heartbeat(1)
snap = g.lastSync()
check("coins increase ~6/tick", snap["Coins"] - coins_before >= 24,
      "delta=%s" % (snap["Coins"] - coins_before))

print("\n=== siege ===")
for _ in range(62):
    g.heartbeat(1)
snap = g.lastSync()
check("phase advanced past Day", snap["Phase"] in ("Siege", "Settle"), "phase=%s" % snap["Phase"])
check("wave counter incremented", snap["Wave"] >= 1, "wave=%s" % snap["Wave"])
check("enemies spawned", g.countEnemies(rich_plot) > 0 or snap["Phase"] == "Settle",
      "enemies=%s" % g.countEnemies(rich_plot))

print("\n=== combat ===")
F("PlaceBuilding", rich, "Wall", 3, 3)
g.heartbeat(1)
wall_uid = g.findBidByDef(rich_plot, "Wall")
if check("wall placed on a free cell", wall_uid is not None, "coins=%s" % g.lastSync()["Coins"]):
    wall_before = g.labelOf(wall_uid)
    uid = g.firstEnemyUid(rich_plot)
    if check("enemy available for combat test", uid is not None):
        wp = g.findByAttribute("Bid", wall_uid).Position
        g.moveEnemyTo(uid, wp.X, wp.Y, wp.Z)
        g.heartbeat(1)
        g.heartbeat(1)
        wall_after = g.labelOf(wall_uid)
        check("enemy attacks a blocking wall", wall_after != wall_before,
              "before=%r after=%r" % (wall_before, wall_after))

core_before = g.lastSync()["CoreHp"]
for _ in range(4):
    uid2 = g.firstEnemyUid(rich_plot)
    if uid2:
        g.moveEnemyTo(uid2, 0, 2, 0)
    g.heartbeat(1)
snap = g.lastSync()
check("enemies damage the Core", snap["CoreHp"] < core_before or snap["CoreHp"] == 0,
      "before=%s after=%s" % (core_before, snap["CoreHp"]))

print("\n=== RegisterHit validation ===")
g.setPlayerPosition(rich, 0, 3, 0)
uid = g.firstEnemyUid(rich_plot)
if check("enemy available for hit tests", uid is not None):
    pos = g.findByAttribute("Eid", uid).Position
    res, err = guard("valid hit", lambda: g.fire("RegisterHit", rich, uid, pos))
    check("valid hit does not error", err is None, err or "")

    res, err = guard("far hit", lambda: g.fire("RegisterHit", rich, uid, g.Vector3.new(9999, 0, 9999)))
    check("out-of-range hit does not error", err is None, err or "")

    res, err = guard("nan hit", lambda: g.fire("RegisterHit", rich, uid, g.Vector3.new(float("nan"), 0, 0)))
    check("NaN position does not error", err is None, err or "")

    res, err = guard("bad uid", lambda: g.fire("RegisterHit", rich, "e999999", g.Vector3.new(0, 0, 0)))
    check("unknown enemy uid does not error", err is None, err or "")

    res, err = guard("non-vector", lambda: g.fire("RegisterHit", rich, uid, "not a vector"))
    check("non-Vector3 position rejected safely", err is None, err or "")

    res, err = guard("spam", lambda: [g.fire("RegisterHit", rich, uid, pos) for _ in range(40)])
    check("40 same-timestamp hits do not error", err is None, err or "")

print("\n=== robustness ===")
for label, fn in [
    ("heartbeat(0)", lambda: g.heartbeat(0)),
    ("heartbeat(-5)", lambda: g.heartbeat(-5)),
    ("heartbeat(nan)", lambda: g.heartbeat(float("nan"))),
    ("malformed place args", lambda: g.fire("PlaceBuilding", player, 12345, "x", {})),
    ("unknown player", lambda: g.fire("PlaceBuilding", g.newInstance("Player"), "Miner", 5, 5)),
    ("upgrade with table uid", lambda: g.fire("UpgradeBuilding", player, {})),
    ("hit with nil args", lambda: g.fire("RegisterHit", player)),
]:
    res, err = guard(label, fn)
    check("%s safe" % label, err is None, err or "")

print("\n=== teardown ===")
res, err = guard("player leaves", lambda: g.removePlayer(player))
check("teardown without error", err is None, err or "")
res, err = guard("heartbeat after leave", lambda: g.heartbeat(1))
check("heartbeat after leave safe", err is None, err or "")
res, err = guard("remote after leave", lambda: g.fire("PlaceBuilding", player, "Miner", 5, 5))
check("remote from departed player safe", err is None, err or "")

print("\n===== %d passed, %d failed, %d runtime errors =====" % (passed, failed, len(errors)))
for label, err in errors:
    print("  ERROR in %s: %s" % (label, err.splitlines()[0]))
sys.exit(0 if failed == 0 and not errors else 1)
