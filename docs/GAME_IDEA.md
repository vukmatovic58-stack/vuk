# IRONHOLD — Game Idea

**Working title:** IRONHOLD *(alternates considered: Bastion Foundry, Corefall, Last Forge)*
**Genre:** base-building tycoon / tower-defense hybrid, co-op capable
**Platform:** Roblox — PC, mobile, console
**Session length:** 8–20 minutes, infinitely extendable
**Companion doc:** [`DESIGN.md`](DESIGN.md) holds the engineering, security and data design.

---

## Logline

**Run a forge-bastion on a besieged frontier: automate by day, hold the wall by night, and
bank the profit before the next siege burns it.**

## The pitch

Tycoons on Roblox have proven retention but decay into watching a number climb. Tower defense
has tension but no lasting ownership. IRONHOLD fuses them so that **your factory layout *is*
your defense strategy** — the same grid, the same coins, the same decision, twice a cycle.

You are not the hero of this story. You are the person who keeps the forge lit while everything
outside tries to put it out.

---

## The gap it fills

| Existing genre | What it does well | Where it loses players |
| --- | --- | --- |
| Classic tycoon | Ownership, visible growth, idle comfort | Nothing is at risk; you watch, then leave |
| Tower defense | Tension, skill expression, spectacle | Nothing persists; the run ends and it's gone |
| Survival/base builder | Stakes and crafting depth | Too demanding for a 10-minute Roblox session |

**IRONHOLD takes the ownership of the first, the tension of the second, and the session shape
of the third.**

The reference point a player instantly understands: *"a tycoon with teeth."*

---

## The design spine

> **Every coin you spend on a Miner is a coin you did not spend on a Turret.**

That single sentence is the game. It creates a real decision every cycle, it makes every
layout a personal expression, and it means no two players' bases look alike. Everything below
exists to keep that tension sharp.

---

## Core loop

| Phase | Length | What the player does | What they feel |
| --- | --- | --- | --- |
| **DAY** | 150 s | Extend the chain, upgrade, repair, decide what to build next | Planning, optimism |
| **SIEGE** | 90 s | Fight alongside turrets, patch breaches, watch the Core HP | Pressure, focus |
| **SETTLE** | 15 s | Collect the wave reward, look at what broke, plan | Relief, then appetite |

Boss wave every 5th. Prestige becomes available from wave 25.

A cycle is **255 seconds** — short enough that "one more wave" is always a small commitment,
which is exactly the hook that keeps sessions running long.

---

## First 10 minutes

**0:00–0:30 — Teach by doing.**
Spawn beside a Core with one Miner already running. A single guided prompt: place a Conveyor.
At ~0:20 a three-enemy scout wave arrives *before any explanation* — combat is felt first,
explained second. First coins land at ~0:30.

**0:30–2:00 — The chain clicks.**
Miner → Conveyor → Refinery. The player watches ore become ingots become coins. This is the
satisfaction beat; it must read instantly, with no menu diving.

**2:00–5:00 — First real siege.**
A 10-enemy wave. Turret unlocks. The player discovers the hard way that a Miner where a Wall
should have been is a hole in the line. **Let them lose a little.** A scrape teaches more than
a tutorial.

**5:00–10:00 — The decision appears.**
Two full cycles done, coins are healthy, and now both a production upgrade and a second Turret
are affordable — but not both. This is the spine of the game arriving in the player's hands.
End with the co-op invite prompt: a neighbour's base is visible from yours.

---

## Why players keep playing

**Skill expression.** Good players win through layout, not spending: funneling enemies into
turret coverage, routing chains so production survives a breach, knowing when to stop
expanding and start hardening.

**Visible mastery.** A wave-50 base is instantly readable as *good* — dense, layered, ugly in
the right places. That readability is what makes screenshots and clips spread.

**Three stacked progressions.**

1. **Run** — waves survived, the immediate climb.
2. **Meta** — permanent upgrades bought with banked profit.
3. **Prestige** — reset the plot for a permanent multiplier, keeping cosmetics and unlocks.

The numbers are tuned so pressure rises slowly and never breaks: enemy HP grows `1.11^wave`,
rewards grow `1.10^wave`, so the HP-to-reward ratio drifts from **1.20 at wave 1 to 4.62 at
wave 150**. Late game is meant to feel like it is getting away from you — that is what makes
prestige feel necessary rather than optional.

**The clip moment.** "Held wave 47 with the Core at 4 HP" is a shareable story with a picture
attached. Design for that sentence.

---

## Failure, and why it isn't punishing

Losing the Core burns **unbanked** profit — not the account, not the prestige, not the
cosmetics. You keep everything you banked.

This is deliberate. Loss must cost enough to matter and never enough to make a player quit.
The banking decision ("do I bank now at a penalty, or risk another wave?") becomes its own
small, repeated thrill.

---

## Social

- **Adjacent plots.** Neighbours are visible, which turns a good base into a free advertisement.
- **Co-op sieges.** Wave 20+ can be fought together; a friend's turrets can cover your weak side.
- **Trading.** Materials and blueprints, shipped last and behind a kill switch until the
  transaction layer is proven safe.
- **Visiting.** Walk another player's base between sieges. Cheap to build, disproportionately
  good for learning and for showing off.

---

## Content roadmap

| Layer | Examples | Why |
| --- | --- | --- |
| **Biomes** | Frozen quarry, volcanic shelf, floating ruin | New grid shapes force new layouts |
| **Enemy factions** | Burrowers (ignore walls), Flyers (ignore funnels), Sappers (target production) | Each one breaks a strategy, forcing adaptation |
| **Building branches** | Three tech trees: Industry, Ballistics, Arcana | Build identity and replayability |
| **Blueprints** | Rare drops that add exotic buildings | Chase items with visible payoff |

The enemy factions matter most: an enemy that *invalidates* your current layout is worth more
than ten stat bumps.

---

## Monetization (ethical, and stated up front)

- **Passes:** second plot, higher offline cap, turret skins, auto-repair convenience.
- **Dev products:** gems, instant repair, resource packs.
- **Never:** fake urgency, fake scarcity, misleading buttons, or paying to skip the game.

Nothing purchasable should decide a siege. Cosmetics and convenience only — a paying player
should look cooler, not win automatically.

---

## Why Roblox specifically

- **Session shape matches.** 255-second cycles fit a browser-tab attention span and survive
  interruptions.
- **Mobile is the majority audience**, and a grid-placement game with tap-to-place is a natural
  fit — no twitch aiming required to be competent.
- **Co-op discovery is free.** Friends join from the same page; adjacency does the marketing.
- **The tycoon audience already exists** and is looking for exactly this variation.

---

## Honest risks

| Risk | Mitigation |
| --- | --- |
| Many buildings = frame-time death | Production is **arithmetic, not physics** — no ore parts are simulated; the client renders cosmetic ore from a pool |
| Exponential curves break at high levels | Every curve is computed against Luau's `2^53` exact-integer limit; cost growth capped at `1.12` because `1.18` overflows by level 250 |
| Two genres = double the content cost | Strict vertical slices: each system is finished and secured before the next begins |
| Tycoon players may not want combat | Sieges are 90 s and the player can lean on defenses; combat deepens the loop without gating it |
| Enemy count scaling kills performance | Hard cap of 40 concurrent enemies; difficulty comes from HP and archetype mix, not instance count |

---

## What success looks like

- **D1 retention above 25%** — the loop must teach itself in under a minute.
- **Median wave reached ≥ 8** on a first session — long enough to feel the escalation.
- **Average session ≥ 12 minutes** — proof the "one more cycle" hook works.
- **A visible share of players prestige at least once** — proof the long tail exists.

---

## The description-page version

> The frontier wants your forge dark. You want it burning.
>
> Build an automated production chain by day — mine, refine, forge, bank. When night falls,
> the siege comes, and the walls and turrets *you* placed are the only thing between the horde
> and your Core.
>
> Every coin is a choice: another Miner, or another Turret? Bank early and play it safe, or
> risk one more wave for a bigger haul. Lose the Core and the unbanked profit burns.
>
> Prestige, rebuild smarter, and hold the line further than last time.

---

## Where this stands

- ✅ Concept locked, engineering design written
- ✅ Scaffold and Slice 1 (plots, placement, economy) built and awaiting Studio testing
- ⬜ Slice 2: production loop
- ⬜ Slice 3: **the siege** — the half that makes this more than a tycoon
- ⬜ Slice 4: persistence, offline earnings
- ⬜ Slice 5: prestige
- ⬜ Slice 6: trading
- ⬜ Slice 7: monetization and live service

Nothing here has been playtested. The idea is sound on paper; the first real signal will be
whether the day/siege tension feels as good in Studio as it does in this document.
