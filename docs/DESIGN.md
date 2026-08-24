# IRONHOLD — Design & Engineering Document

**Genre:** base-building tycoon / tower-defense hybrid (co-op capable)
**Doc version:** 1.0 · **Schema version:** 1 · **Date:** 2026-08-24
**Status:** design complete, scaffold implemented, **no gameplay systems implemented yet**

---

## 1. Concept

You run a forge-bastion on a besieged frontier.

- **By day** you lay out an automated chain: mine → refine → forge → bank.
- **By night** the siege comes. Your walls, turrets and your own aim hold the line.
- Lose the **Core** and the run's *unbanked* profit burns. Bank it, **prestige**, rebuild bigger.

### Pillars

1. **Build** — satisfying, readable automation. You can see why your chain works.
2. **Defend** — real stakes every cycle. A tycoon you can *lose* is a tycoon you keep watching.
3. **Grow** — prestige + permanent meta upgrades give the long tail.
4. **Trade** — social economy, shipped behind a kill switch until it is proven safe.

### Why this loop holds players

Pure tycoons decay into watching a number go up. The siege converts idle watching into an
active decision every cycle: *do I spend on production or on defense?* That single tension is
the game, and it produces the shareable moments ("held wave 47 with the Core at 4 HP").

---

## 2. Session structure

| Phase | Length | What happens |
| --- | --- | --- |
| **DAY** | 150 s | Place, upgrade, sell, repair. No enemies. |
| **SIEGE** | 90 s | Waves attack the Core. Player fights alongside defenses. |
| **SETTLE** | 15 s | Wave-clear reward, repair window, next-day preview. |

Boss/elite wave every 5th wave. Prestige prompt from wave 25.

### Onboarding

- **0:00–0:30** — Spawn with a Core, one Miner, and a guided first Conveyor placement. A
  3-enemy scout wave lands at ~0:20 so combat is *felt* before it is explained. First coins
  land at ~0:30.
- **0:30–5:00** — 3 building types, first upgrade, first 10-enemy wave, first enemy killed by
  the player's own hand, Turret unlocked.
- **5:00–10:00** — Two full day→siege→settle cycles, first blueprint drop, first *bank vs
  spend* decision, co-op invite prompt.

---

## 3. Systems map

| System | Owner | Authority |
| --- | --- | --- |
| Plot / grid placement | `PlotService` | Server |
| Building registry & ownership | `BuildingService` | Server |
| Production (math-based) | `ProductionService` | Server |
| Wave director & enemy spawning | `WaveDirector` | Server |
| Combat resolution & damage | `CombatService` | Server |
| Economy (coins, ore, ingots) | `EconomyService` | Server |
| Progression / prestige | `ProgressionService` | Server |
| Persistence, migration, offline calc | `PersistenceService` | Server |
| Trading | `TradeService` | Server (kill-switched) |
| Purchases / receipts | `MonetizationService` | Server |
| Build menu, HUD, trade UI | Controllers + UI | Client (presentation only) |
| Ghost preview, cosmetic ore, VFX, SFX | Controllers | Client (cosmetic only) |

**Rule:** the client only ever says *"I want to do X"*. The server decides whether X is legal
and what actually happens.

---

## 4. Content data (data-driven)

Content lives in `ReplicatedStorage/Ironhold/Config/GameConfig`, separated from logic so
balancing never requires touching systems.

| Building | Category | Base cost | Role |
| --- | --- | --- | --- |
| `Core` | utility | — | Win/lose condition. 1 per plot. |
| `Miner` | production | 50 | Ore/s |
| `Conveyor` | production | 35 | Links chain segments |
| `Refinery` | production | 180 | Ore → ingots |
| `Forge` | production | 420 | Ingots → coins |
| `Generator` | utility | 260 | Power budget for defenses |
| `Wall` | defense | 90 | HP blocker |
| `Turret` | defense | 240 | Damage / range / fire rate |

Enemy archetypes are **multipliers** on the wave-scaled base, not absolute stats:

| Enemy | HP × | Speed | Damage | Reward × |
| --- | --- | --- | --- | --- |
| Scout | 1.0 | 14 | 6 | 1.0 |
| Brute | 3.2 | 9 | 18 | 2.5 |
| SiegeRam | 6.0 | 7 | 45 | 5.0 |
| Warlord (boss) | 40.0 | 8 | 60 | 50.0 |

---

## 5. Economy & formulas

Currency: **coins** (soft, main), **ore** (raw), **ingots** (refined), **gems** (premium —
purchases, rare drops and dailies only).

### Formulas and their verified bounds

Every curve below was computed, not eyeballed. Luau numbers are doubles; integers are exact
only below `2^53 = 9007199254740992 (~9.007e15)`.

| Formula | Values |
| --- | --- |
| Building cost | `base * costGrowth^(level-1)`, `costGrowth = 1.12` |
| Enemy HP | `30 * 1.11^(wave-1)` × archetype HP multiplier |
| Wave reward | `25 * 1.10^(wave-1)` |
| Spawn count | `min(4 + wave, 40)` |
| Prestige multiplier | `1 + 0.10 * prestiges` |
| Offline earnings | `rate * seconds * 0.5`, capped at 8 h |

Computed results:

```
cost 1.12^: lvl 10 = 1.39e2 · lvl 50 = 1.29e4 · lvl 100 = 3.73e6 · lvl 250 = 9.00e13   (all < 2^53)
enemy HP  : wave 10 = 76.7 · wave 50 = 4988 · wave 100 = 9.21e5 · wave 150 = 1.70e8    (all < 2^53)
wave reward: wave 50 = 2668 · wave 100 = 3.13e5 · wave 150 = 3.68e7
hp/reward : wave 1 = 1.20 · wave 50 = 1.87 · wave 150 = 4.62
spawn cap : wave 30 = 34 enemies · wave 40+ = 40 enemies (hard cap)
prestige  : x1.5 at 5 · x2.0 at 10 · x3.5 at 25
offline   : 12/s * 8h * 0.5 = 172,800 coins
```

### Two design decisions those numbers forced

1. **`costGrowth` is 1.12, not 1.18.** At level 250, `1.18` yields `3.96e19` — past `2^53`,
   where coin arithmetic silently loses integer precision and dupes become plausible. `1.12`
   yields `9.00e13`, safely inside. Every stored currency value is also clamped to
   `MaxCoins = 1e15`.
2. **Spawn count is linear with a hard cap of 40.** The naive `4 * 1.15^wave` reaches **230
   enemies by wave 30**, which is a frame-time problem masquerading as a difficulty curve.
   Difficulty comes from HP and archetype mix, not from instance count.

`hp/reward` drifting from 1.20 to 4.62 across 150 waves is deliberate: it is the long-run
pressure that makes prestige feel necessary rather than optional.

### Integrity rules

- One authoritative mutation path per resource (`EconomyService`). No other system writes balances.
- All amounts are server-computed. Clients never send an amount, price, or reward.
- NaN/Inf rejected at the remote boundary; every value range-checked before it enters state.

---

## 6. Offline progression integrity

The classic exploit surface for this genre. Design:

- Server stores `lastSeenUnix` using the **server clock** at `PlayerRemoving` and
  `game:BindToClose`.
- On join: `delta = clamp(os.time() - lastSeenUnix, 0, MaxSeconds)`.
- Earnings computed **server-side** from the *persisted* building set at
  `Efficiency = 0.5`, then clamped by storage capacity and `MaxCoins`.
- Client receives the finished result for display only. `ClaimOfflineEarnings` is a *confirm*
  action, never a source of numbers.
- `delta < 0` (clock skew, server migration) → treated as `0` and logged, never negative.

**Never** accept a client-sent timestamp, elapsed time, or earning amount.

---

## 7. Persistence

Verified platform facts (Creator Hub, *Choose between cloud services*, updated 2026-08-20):

| Service | Persistence | Notes |
| --- | --- | --- |
| Standard data stores | Permanent, cross-server | Automatically keeps previous versions for **30 days** |
| Ordered data stores | Permanent | **Numbers only**, no version history — leaderboards |
| Memory stores | Up to **45 days** | Matchmaking, queues, temporary cross-server state |
| Configs | Permanent, **read-only in-game** | Feature flags; changes deploy over ~5 minutes |
| Secrets stores | Permanent | API keys — not needed for this design |

Cloud services are reachable **only from server scripts**.

### Schema v1

```
{
  schemaVersion = 1,
  lastSeenUnix  = <number>,
  currency      = { coins, ore, ingots, gems },
  progression   = { level, xp, wave, prestiges, bestWave },
  plot          = { buildings = { { uid, defId, level, cellX, cellY } } },
  inventory     = { [itemId] = count },
  settings      = { reducedShake, sfxVolume, musicVolume },
  flags         = { dailyStreak, lastDailyClaimUnix },
}
```

### Rules

- **Load:** validate every field against the template; unknown keys dropped, missing keys
  defaulted. A failed load **never** overwrites stored data with defaults.
- **Save:** `UpdateAsync` with bounded retries + exponential backoff + jitter; classified
  errors; hard stop on repeated failure with the in-memory copy preserved.
- **Session lock:** required, because a player can server-hop and load twice. Lock key with
  TTL + heartbeat + release on `PlayerRemoving` and `game:BindToClose`. If a lock cannot be
  acquired, the player joins in **read-only** mode rather than risking a split-brain write.
- **Migration:** `migrations = { [1] = migrateV1ToV2, ... }` applied in order. A failed
  migration aborts the save; it never partially rewrites a profile.
- **Shutdown:** `game:BindToClose` flushes with a deadline and logs what did not finish.
- **Kill switches** belong in **Configs**, not a module, so a broken system can be disabled
  without shipping a build (~5 min deploy, read-only in-game, server-authoritative).

---

## 8. Security model

### Remote contract

| Remote | Dir | Validated arguments | Server-side context checks |
| --- | --- | --- | --- |
| `PlaceBuilding` | C2S | `defId: string` (whitelist), `cell: Vector2int16` | def exists, unlocked, cell inside plot, cell empty, not in exclusion zone, cost ≤ balance, rate limit 8/s |
| `UpgradeBuilding` | C2S | `uid: string` | uid belongs to *this* player's plot, level < cap, cost ≤ balance, rate limit 10/s |
| `RemoveBuilding` | C2S | `uid: string` | ownership, not the Core, refund rules, rate limit 8/s |
| `RepairCore` | C2S | none | Core damaged, cost ≤ balance, rate limit 4/s |
| `ClaimOfflineEarnings` | C2S | none | pending server-computed amount exists, cooldown, rate limit 2/min |
| `RegisterHit` | C2S | `targetUid`, `hitPosition`, `timestamp` | target alive & owned by wave, distance ≤ 300, timestamp tolerance 0.35 s, ≤ 12 hits/target/s |
| `RequestTrade` / `RespondTrade` | C2S | player/offer ids | see §9 |
| `StateSync`, `WaveEvent`, `OfflineReport` | S2C | — | server → client only |

### Core rules

1. **Ownership is never client-provided.** Buildings are addressed by a server-issued `uid`
   looked up in the owning player's registry. A client-sent `Instance` is never trusted.
2. **Placement is server-authoritative** with a spatial hash: O(1) occupancy and bounds
   checks. The client's ghost preview is cosmetic; a rejected placement snaps back.
3. **Production is computed, never reported.** There is no remote through which a client can
   state an amount of anything.
4. **Combat is server-resolved.** Client-side hit detection may exist for feel, but damage,
   kills and rewards are decided server-side against server positions with tolerance windows.
5. **All timers are server clocks.** No client-supplied time is ever used for cooldowns,
   offline earnings, or trade expiry.
6. **Rate limits are a layer, not a substitute** for validation, and are per-player,
   per-remote, feature-tuned (`GameConfig.Security.RateLimits`).

### Attack-surface review

| Attack | Mitigation |
| --- | --- |
| Spam `PlaceBuilding` with a free building id | cost + unlock + rate limit; ids whitelisted against server config |
| Place outside the plot / on another player's plot | bounds check against *server* plot record |
| Upgrade a building you don't own | uid → owner lookup, reject on mismatch |
| Forge offline earnings | server-only computation, client confirms only |
| Fake damage / self-kill rewards | server damage resolution, per-target hit rate cap |
| Race two `RequestTrade` to dupe items | transaction lock + offer versioning (§9) |
| Replay a purchase | idempotent receipt handling (§10) |
| Type confusion (`NaN`, table-as-number, huge ints) | `Validators` at the boundary |

This architecture is **designed for strong exploit resistance**. It is not "exploit-proof",
and no such claim should be made without adversarial testing.

---

## 9. Trading (kill-switched)

`GameConfig.Flags.TradingEnabled = false` until the transaction layer has passed testing.

State machine: `Idle → Requested → Offered → Confirming → Committed | Cancelled`.
Impossible transitions are rejected; both players' states are validated on every step.

Commit protocol:

1. Acquire a lock on **both** players' trade state (single lock order by `UserId` to avoid deadlock).
2. Re-validate both inventories, quantities and ownership at commit time — never at offer time.
3. Compare `offerVersion`; a stale version aborts (protects against an offer mutated mid-flight).
4. Apply as a single atomic transfer, or not at all.
5. Release locks, log a transaction id.

Disconnect at any point → cancel and roll back to the pre-offer snapshot. A failed commit must
never leave one side deducted and the other not credited.

---

## 10. Monetization (ethical)

- **Passes:** second plot, +offline hours cap, turret skins, auto-repair convenience.
- **Dev products:** gems, instant repair, resource packs.
- No fake urgency, no fake scarcity, no misleading buttons, no pay-to-skip-the-game.

`ProcessReceipt` must be **idempotent**: validate product + purchaser + receipt, record the
purchase in a dedicated store *before* granting, and treat a repeated receipt as already
delivered. A grant that cannot be recorded does not happen.

---

## 11. Architecture

```
ReplicatedStorage/Ironhold/
  Config/GameConfig          ModuleScript   content, tuning, flags (safe to replicate)
  Shared/Validators          ModuleScript   type / range / NaN guards
  Shared/RateLimiter         ModuleScript   per-key sliding window
  Remotes/                   Folder         all RemoteEvents, attributed C2S / S2C

ServerScriptService/Ironhold/
  ServerBootstrap            Script         starts services in a defined order
  Services/                                 authoritative systems
  Systems/                                  rules, state machines, transactions

ServerStorage/Ironhold/
  Assets/                                   enemy & building models (server-only)
  Modules/                                  server-only helpers

StarterPlayerScripts/Ironhold/
  ClientBootstrap            LocalScript    starts controllers
  Controllers/                              presentation + input

StarterGui/Ironhold/UI/                     ScreenGuis
```

Initialization is deterministic: bootstrap → config → persistence → economy → production →
waves → combat → remotes open. **Remotes are only connected after the services they depend on
exist**, so a partially initialised server cannot be tricked into acting on missing state.

`WaitForChild` always carries a timeout; nothing waits forever.

---

## 12. Networking

- One batched `StateSync` at 4–10 Hz, dirty-flagged. No per-building remotes.
- Wave events are edge-triggered (`WaveEvent`), not polled.
- No raw instance replication of enemy health; enemies carry attributes read by the client.

## 13. Performance strategy

- **Virtual production.** Income is arithmetic, not physics. Classic tycoons spawn a part per
  ore; IRONHOLD computes the number server-side and lets the client render *cosmetic* ore from
  a pool. This is the single largest win and it removes a whole exploit class at the same time.
- **Spatial hash** for placement checks — O(1) instead of scanning the plot.
- **Pooled enemies**, capped at 40 concurrent by design (§5). Trash enemies avoid `Humanoid`
  where practical; only bosses get full rigs. *(Needs Studio profiling to confirm.)*
- **Streaming-aware** clients: nothing assumes a world instance is present.
- Optimise from measurement, never preemptively.

## 14. UI / UX, input, accessibility, localization

- Layouts use `AnchorPoint`, `UIScale`, `UIAspectRatioConstraint`, `AutomaticSize` — no
  single-resolution UI.
- Touch targets sized for thumbs; `ContextActionService`/`UserInputService` for
  keyboard/mouse, touch and gamepad from one code path.
- Reduced-shake and reduced-flash settings (persisted in `settings`), colour-independent state
  indicators, and gameplay information never carried by a single sensory channel.
- All user-facing strings go through a `LocalizationTable` + `Translator`; no hardcoded text in
  gameplay logic. Dynamic strings stay translation-friendly.

## 15. Live service

Daily reward with a server-side streak, weekly mutation modifier, limited events, and
leaderboards on **ordered data stores** (permanent, numbers-only).

---

## 16. Test plan

**Normal:** full day→siege→settle cycle · place/upgrade/sell · respawn mid-wave · rejoin.
**Invalid input:** wrong types, `nil`, `NaN`, `inf`, negative and huge values, unknown `defId`,
a `uid` belonging to another player, an `Instance` where a string is expected.
**Spam:** 100× `PlaceBuilding`, button-mash `RepairCore`, rapid `RegisterHit`.
**Multiplayer:** two players place on adjacent cells simultaneously; two trade requests at once.
**Disconnect:** during a trade commit, during reward grant, during `BindToClose` save.
**Latency:** placement and hits under artificial lag; confirm no false rejections.
**Exploit resistance:** forged amounts, foreign `uid`, out-of-plot cells, replayed receipts,
negative offline time, type confusion on every remote.
**Edge cases:** empty inventory, max level, zero-value offers, missing attributes, streaming
delay on the Core.

---

## 17. Verification status

| Item | Status |
| --- | --- |
| This design document | Design intent, not a test result |
| `Script.Source` is plugin-gated (`PluginOrOpenCloud`) | **[VERIFIED]** — Creator Hub `Script` reference, updated 2026-08-20 |
| Plugin install flow (Save as Local Plugin) | **[VERIFIED]** — Creator Hub *Studio plugins*, updated 2026-08-20 |
| Cloud-service properties (30-day versions, 45-day memory stores, read-only Configs) | **[VERIFIED]** — Creator Hub *Choose between cloud services*, updated 2026-08-20 |
| Economy/wave formula bounds vs `2^53` | **[VERIFIED]** — computed numerically (see §5) |
| `plugin/IronholdBuilder.plugin.lua` syntax | **[STATICALLY REVIEWED]** — parsed with a real Lua parser; not executed |
| Any runtime behaviour in Studio | **[REQUIRES STUDIO TESTING]** |

**Sandbox limitation, stated plainly:** this environment has no Roblox Studio and no Luau
toolchain (`luau`, `luau-analyze`, Rojo are all unavailable; the official Luau CLI download host
is unreachable from here). Nothing here has been *run*. Do not treat any of it as
production-ready until it has been tested in Studio.

---

## 18. Roadmap (vertical slices)

1. **Scaffold** — containers, remotes, config, validators, rate limiter. ✅ done
2. **Slice 1 — plot + placement + economy:** place/upgrade buildings, server-validated, coins
   spendable. Playable and testable on its own.
3. **Slice 2 — production loop:** math-based income, HUD, bank decision.
4. **Slice 3 — siege:** wave director, enemies, Core HP, combat resolution.
5. **Slice 4 — persistence:** schema v1, session lock, offline earnings.
6. **Slice 5 — prestige + progression.**
7. **Slice 6 — trading** (only after 1–5 are solid).
8. **Slice 7 — monetization + live service.**

Each slice is complete, secured and tested before the next begins.

## 19. Open questions

- Solo-first or co-op-first? Co-op changes plot ownership and trade priority.
- Mobile-first control scheme for building placement (drag vs tap-to-place grid)?
- Art direction: stylised low-poly, or realistic industrial?
- Target concurrent players per server (drives enemy cap and network budget).
