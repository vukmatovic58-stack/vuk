#!/usr/bin/env python3
"""Behavioural probe: builds the real map with EchoWorld, runs EchoManager
against a tiny Roblox mock, and asserts the round flow actually happens -
beacon win, last one standing, coin pickup, watcher grab (escape + death),
sudden death, lobby teleport, win rewards."""
import os
import sys

import lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load():
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    Mock = lua.execute(open(os.path.join(ROOT, "tools", "mock", "roblox.lua")).read())
    Mock.errors = lua.table()
    Mock.runChunk("__Vector3 = Vector3.new", "vec")
    Mock.runChunk(open(os.path.join(ROOT, "tools", "mock", "probe_setup.lua")).read(), "setup")
    Mock.runChunk(open(os.path.join(ROOT, "scripts", "EchoWorld.lua")).read(), "EchoWorld")
    for _ in range(20):
        Mock.schedulerStep(0.1)
    Mock.runChunk(open(os.path.join(ROOT, "tools", "mock", "probe_helpers.lua")).read(), "helpers")
    Mock.runChunk(open(os.path.join(ROOT, "scripts", "EchoManager.lua")).read(), "EchoManager")
    errs = [Mock.errors[i] for i in range(1, len(Mock.errors) + 1)]
    if errs:
        print("load errors:")
        for e in errs:
            print("   " + str(e)[:800])
    return lua, Mock


def log(Mock):
    return [Mock.log[i] for i in range(1, len(Mock.log) + 1)]


def phases(Mock):
    return [(str(e.arg1), str(e.arg2), str(e.arg3)) for e in log(Mock) if str(e.name) == "RoundStateEvent"]


def tick(Mock, n):
    for _ in range(n):
        Mock.schedulerStep(0.1)


def tick_until(Mock, pred, limit=3000):
    for _ in range(limit):
        Mock.schedulerStep(0.1)
        if pred():
            return True
    return False


class Probe:
    def __init__(self):
        self.ok = True
        self.lua, self.M = load()

    def check(self, label, cond, extra=""):
        print(("  PASS  " if cond else "  FAIL  ") + label + (("   " + str(extra)) if extra else ""))
        if not cond:
            self.ok = False

    def ended_count(self):
        return len([p for p in phases(self.M) if p[0] == "ENDED"])

    def last_ended(self):
        ended = [p for p in phases(self.M) if p[0] == "ENDED"]
        return ended[-1] if ended else None

    def wait_fresh(self, limit=4000):
        """Wait for a round that has just started (full clock)."""
        def fresh():
            self.M.env._healAll()
            ph = phases(self.M)
            if not ph or ph[-1][0] != "ACTIVE":
                return False
            try:
                return int(ph[-1][1]) >= 170
            except ValueError:
                return False
        return tick_until(self.M, fresh, limit)

    def run(self):
        M = self.M
        # both testers leave the tutorial, exactly like a player pressing E
        M.env._closeTutorial()
        # ---------------- round 1: beacon ----------------
        self.check("intermission ends in a round", self.wait_fresh(), phases(M)[-1])
        inter = [p[1] for p in phases(M) if p[0] == "INTERMISSION"]
        # a shorter lobby is a direct retention lever: 15s to the fun, not 20
        self.check("intermission counts 15..1", inter[:15] == [str(x) for x in range(15, 0, -1)], inter[:4])

        # grab the beacon on the very first tick: the 20s hold then finishes
        # before the watcher wakes at 30s, so a corpse can never be the winner
        # (that is exactly what used to make this test lie)
        base = self.ended_count()
        wins_before = M.env._wins(1)
        self.check("beacon accept touch", M.env._touchBeacon(1) is True)
        tick(M, 60)
        self.check("holding the beacon shows the holder", M.env._holderName() == "Tester1", M.env._holderName())
        tick_until(M, lambda: self.ended_count() > base, 600)
        ended = self.last_ended()
        self.check("20s hold wins the round", ended is not None, ended)
        self.check("beacon win text", ended is not None and "ESCAPED WITH THE BEACON" in ended[2], ended)
        self.check("round items cleared on end", M.env._roundItemCount() == 0, M.env._roundItemCount())
        self.check("watcher sent home after the round", M.env._watcherParented() is False)
        tick(M, 10)  # the "round over" countdown, then the lobby teleport
        self.check("players teleported back to the lobby", M.env._playerY(1) > 60, M.env._playerY(1))
        self.check("winner got a win", M.env._wins(1) == wins_before + 1, "wins=%s" % M.env._wins(1))

        # ---------------- round 2: coins, then last one standing ----------------
        self.check("next round starts", self.wait_fresh(), phases(M)[-1])
        self.check("both players are back in", M.env._inRoundCount() == 2, M.env._inRoundCount())
        tick(M, 130)  # ~13s: the coin shower has landed
        before = M.env._coins(1)
        got = M.env._pickCoin(1)
        after = M.env._coins(1)
        self.check("coin pickup pays the player", got is True and after - before in (5, 10), "delta=%s" % (after - before))
        base = self.ended_count()
        tick(M, 40)
        M.env._kill(2)
        tick_until(M, lambda: self.ended_count() > base, 200)
        ended = self.last_ended()
        self.check("killing the last opponent ends the round", ended is not None, ended)
        self.check("last-one-standing text", ended is not None and "LAST ONE STANDING" in ended[2], ended)

        # ---------------- round 3: watcher grab, escape then death ----------------
        self.check("round 3 starts", self.wait_fresh(), phases(M)[-1])
        tick(M, 340)  # the watcher wakes 30s into a round
        M.env._reviveAll()

        def grab_attempt(index=1, tries=40):
            """Teleport onto the watcher until it actually grabs.

            The watcher walks its own patrol, and when it happens to be tucked
            into a nook the body-to-body ray is blocked by the wall it is
            standing against, so a single teleport is a coin flip. Retry until
            the grab starts (or give up) instead of asserting on one tick.
            """
            before = M.env._grabStarts()
            for _ in range(tries):
                #// the thing hunts now: it may grab the OTHER tester first, and
                #// a busy grabOwner makes our teleport a no-op. Clear any grab
                #// that is not the one we are waiting for.
                if M.env._grabStarts() == before:
                    M.env._escapeGrab(2 - index if index in (1, 2) else 2)
                M.env._walkIntoWatcher(index)
                tick(M, 6)
                if M.env._grabStarts() > before:
                    break
            return M.env._grabStarts()

        starts = grab_attempt()
        self.check("watcher grabs a player it can reach", starts > 0, "starts=%s" % starts)
        M.env._escapeGrab(1)
        tick(M, 20)
        self.check("escaped grab keeps the player alive", M.env._health(1) > 0, M.env._health(1))
        starts2 = grab_attempt()
        self.check("a second grab can happen", starts2 > starts, "starts=%s" % starts2)
        tick(M, 300)
        self.check("un-escaped grab kills the player", M.env._health(1) <= 0,
                   "hp=%s starts=%s" % (M.env._health(1), starts2))

        # ---------------- round 4: beacon dropped when the holder dies ----------------
        self.check("round 4 starts", self.wait_fresh(), phases(M)[-1])
        tick(M, 10)
        M.env._reviveAll()
        if M.env._holderName() is None:
            M.env._touchBeacon(1)
        tick(M, 6)
        holder = M.env._holderName()
        self.check("beacon holder set", holder is not None, holder)
        M.env._kill(1 if holder in (None, "Tester1") else 2)
        tick(M, 6)
        self.check("beacon drops when the holder dies", M.env._holderName() is None, M.env._holderName())
        self.check("drop is announced", "BEACON DROPPED" in M.env._popups())

        # ---------------- round 5: noise ----------------
        self.check("round 5 starts", self.wait_fresh(), phases(M)[-1])
        tick(M, 10)
        M.env._reviveAll()
        M.env._setVelocity(1, 20)
        tick(M, 60)
        M.env._setVelocity(1, 0)
        self.check("sprinting makes noise and pings you", "TOO LOUD" in M.env._popups(), M.env._lastPopup())

        # ---------------- round 6: sudden death ----------------
        self.check("round 6 starts", self.wait_fresh(), phases(M)[-1])
        tick(M, 10)
        M.env._reviveAll()
        base = self.ended_count()
        kinds_before = M.env._finaleKinds()
        # break out of any grab that lands, so nobody dies before the clock
        for _ in range(19):
            tick(M, 100)
            if self.ended_count() > base:
                break
            M.env._escapeGrab(1)
            M.env._escapeGrab(2)
        kinds = M.env._finaleKinds()[len(kinds_before):]
        self.check("detonation fires at the round clock", "DETONATION" in kinds, kinds)
        tick_until(M, lambda: self.ended_count() > base, 400)
        ended = self.last_ended()
        self.check("sudden death ends the round", ended is not None, ended)
        # the round can also close on LAST ONE STANDING if the watcher eats
        # somebody during the 180s, so accept either survivor text
        self.check("sudden death names a survivor",
                   ended is not None and ("SURVIVED" in ended[2] or "NOBODY MADE IT OUT" in ended[2]), ended)

        # ---------------- round 7: doors, the one clap, the director ----------------
        self.check("round 7 starts", self.wait_fresh(), phases(M)[-1])
        tick(M, 10)
        M.env._reviveAll()

        self.check("three iron doors in the house", M.env._gateCount() == 3, M.env._gateCount())
        self.check("doors start open", M.env._gateShut(1) is False and M.env._gateShut(2) is False, M.env._gateShut(1))
        self.check("the sanctuary is built", M.env._sanctuaryExists() is True)

        open_y = M.env._gateY(1)
        M.env._movePlayerNearGate(1, 1)
        tick(M, 4)
        M.env._slamDoor(1)
        tick(M, 6)
        self.check("a slammed door blocks the gap", M.env._gateShut(1) is True, M.env._gateShut(1))
        self.check("a slammed door drops into the doorway", M.env._gateY(1) < open_y - 10,
                   "open=%s now=%s" % (open_y, M.env._gateY(1)))
        M.env._slamDoor(1)
        tick(M, 6)
        self.check("a door can be opened again by hand", M.env._gateShut(1) is False, M.env._gateShut(1))

        # the clap is a one-shot: the second one must be refused out loud
        before = M.env._popups().count("SPENT")
        M.env._clap(1)
        tick(M, 4)
        M.env._clap(1)
        tick(M, 4)
        self.check("the clap is once a night", M.env._popups().count("SPENT") > before, M.env._lastPopup())

        acts = M.env._directorActs()
        self.check("the director opens in act 1", 1 in acts, acts[:8])
        self.check("the director escalates to act 3 in sudden death", 3 in acts, sorted(set(acts)))

        errs = [M.errors[i] for i in range(1, len(M.errors) + 1)]
        self.check("no runtime errors", not errs, "%d" % len(errs))
        for e in errs[:5]:
            print("        " + str(e).replace("\n", "\n        ")[:900])
        return 0 if self.ok else 1


if __name__ == "__main__":
    sys.exit(Probe().run())
