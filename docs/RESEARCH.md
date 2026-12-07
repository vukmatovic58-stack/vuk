# ROBLOX RESEARCH DOSSIER — repos, videos, and the eight disciplines

Compiled 2026-12-04. Everything here is either verified by me (GitHub star counts via
the API) or read from the sources cited beside it.

**One honest note before you read:** I cannot watch YouTube videos. What I can do — and
did — is study what the top Roblox dev channels teach, what the written analyses of
those topics say, and what the numbers from Roblox's own docs are. Section 2 lists the
~20 channels/videos worth your own time, with what to take from each. Everything else
is distilled into rules you can act on today.

---

## 1. GitHub — the repos actually worth reading

Verified star counts, 2026-12-04.

### The professional toolchain (read the source, steal the patterns)

| Repo | Stars | Why it matters to us |
|---|---|---|
| `rojo-rbx/rojo` | 1,944 | The reason real Roblox teams use git. Its file→instance mapping is the same idea our `sync/` tree fakes. Read `project.json` handling to understand what Studio sync *should* be. |
| `JohnnyMorganz/luau-lsp` | 583 | Type checking + autocomplete for Luau outside Studio. If we ever split scripts further, this is how you don't ship nil bugs. |
| `JohnnyMorganz/StyLua` | 2,370 | The formatter. Our `--//` comment convention is compatible; adopting StyLua would end style drift across 4 files. |
| `lune-org/lune` | 1,011 | Standalone Luau runtime — the same trick our `tools/mockrun.py` does with lupa, but supported. |
| `mlua-rs/mlua` | 2,990 | Lua/Luau bindings for Rust. Overkill now, but it's how the mock harness could become a real test runner. |

### Architecture — how large Roblox games stay sane

| Repo | Stars | Lesson |
|---|---|---|
| `Quenty/NevermoreEngine` | 647 | ~200 small packages, each with a clear single job. The single best example of "modules over megascripts". |
| `Sleitnick/Knit` | 631 | Services/controllers pattern: every system is a service with a lifecycle. This is what our EchoManager *should* look like if it keeps growing. |
| `dphfox/Fusion` | 833 | Reactive state — UI automatically follows state instead of you hand-writing 200 `Text =` assignments. Would fix our HUD spaghetti. |
| `Roblox/roact` | 623 | React for Roblox. Heavy, but reading its reconciliation shows how to build UI without destroying/recreating frames. |
| `Roblox/creator-docs` | 938 | The official docs *in markdown*, in git. Grep-able ground truth when a feature changes. |
| `Kampfkarren/Roblox` | 409 | One veteran's grab-bag of production utilities. Good for pattern-spotting, bad for documentation. |
| `awesome-roblox/awesome-roblox` | 105 | The curated index. Start here whenever we need a library instead of writing one. |

### UI libraries (for reference, not necessarily for use)

`centau/vide` (375) reactive UI · `SirMallard/Iris` (370) immediate-mode debug GUI ·
`EgoMoose/Rbx-Gui-Library` (86) component patterns · `chriscerie/roact-spring` (73)
spring physics for UI.

**What we take:** we don't need their frameworks, we need their *rules* — one system per
module, state drives UI, never rebuild a frame you can update.

---

## 2. The video landscape — ~20 sources, by discipline

Channels verified via creator-data listings (subscriber counts as of late 2026).

### Learning the engine (watch these, in this order)
1. **AlvinBlox** (492k) — full game builds, scripting fundamentals. Start of any learning path.
2. **TheDevKing** — the most complete free Luau course; follows a strict beginner→advanced ladder.
3. **SimTek Game Development** (242k) — Roblox Studio + Lua + systems, long-form.
4. **GnomeCode** — focused systems: combat, inventory, NPC AI. No filler; each video is one mechanic.
5. **PeasFactory** — architecture, patterns, optimisation. The step after "it works".
6. **Skripting Dev** — sub-10-minute references: DataStores, remote security, gamepass integration.

### The business / retention side
7. **BrawlDev** (206k) — game design theory, monetisation, analytics-driven development. The bridge between "make it" and "make it pay".
8. **RoDev** (375k) — six devs build a hit game without talking to each other; the fastest way to see what *actually* matters vs. what looks good.
9. **janisjanis01** (140k) — buys failed games and turns them around; viral RNG experiments; TikTok ad tests.
10. **PNX** (121k) — devlogs on building what other games leave out. Useful for "what's missing in the genre".
11. **Roblox official / RDC talks** — the platform's own numbers. RDC monetisation and retention talks are where the thresholds in this doc come from.

### Design theory (not Roblox-specific, but it is the actual craft)
12. **Game Maker's Toolkit** (1.7M) — pacing, difficulty curves, "the loop". His "sawtooth" and "teaching without words" videos map 1:1 onto Roblox retention problems.
13. **Adam Millard — The Architect of Games** (436k) — systems design, why games feel samey.
14. **Design Doc** (371k) — game feel, juice, difficulty.
15. **Lith2ium** (287k) — Roblox animation shorts; the current ceiling of what Roblox animation can look like.

### The "what to study" rule for all of them
Check the upload date. Anything older than ~18 months may use deprecated APIs (`wait()`,
`spawn()`, legacy GUI). Read the comments for "this no longer works" before copying.

---

## 3. Game design + core loops

**Definition that actually helps:** a core loop is *action → feedback → reward →
motivation to repeat*, operating on seconds-to-minutes. Most Roblox games fail on the
fourth step: the reward doesn't justify the next repetition.

**Three reward tiers, or you die after session one:**
- **Micro** (seconds): the click, the coin, the hit spark.
- **Mid** (minutes): a round won, a rank up, a level cleared.
- **Macro** (sessions): a persistent rank, a collection, a title.

A five-minute activity that resets fully has a mid-loop and no macro-loop: players
enjoy it once and leave, because there's no answer to *"why come back tomorrow?"*.

**The failure mode to avoid:** the *content-as-loop fallacy* — "we'll add more stuff"
is not a loop. Adopt Me! worked because pet→coins→upgrade→better pet was tuned *before*
content scaled. Content scales the loop; it doesn't replace it.

**Our loop must be writable in four questions:** what's the action, what confirms it
landed, what's the reward, and why repeat. If we can't answer all four in one breath,
the design isn't finished.

---

## 4. Retention — the numbers

From Roblox's Creator Hub retention docs and current practitioner data:

| Metric | Target | Lever |
|---|---|---|
| D1 | > 30% | core loop + FTUE + performance |
| D7 | > 15% | progression system |
| D30 | > 5% | content cadence + social |

- First reward **within 2 minutes** → ~60% higher D1 than games that delay it.
- **Daily streak rewards** → ~40% higher D7. A 7-day escalating ladder, day 7 exclusive,
  then reset. Day 3→4 must be a visible jump.
- **Friends** → players with friends in-game are ~3× more likely to return the next day,
  ~5× to still be playing at 30 days. Social obligation is the strongest return mechanic
  and the least used.
- **Session shape:** the sweet spot is **20–45 minutes**. A session should be *complete*
  at 5 minutes and *rewarding* at 30.
- **Visible status beats private reward.** A title, a crown, a pet, a leaderboard slot —
  anything other players can see — is close to a free multiplier on motivation.
- **Update cadence:** small weekly additions, monthly limited-time events, quarterly
  system additions.

---

## 5. UI / GUI / HUD — including what the hit games do

### The hard constraints (Roblox's own docs)
- Mobile controls eat the **bottom ~30%** of the screen. Critical HUD goes in the
  **top third**, or is anchored to the jump button.
- Minimum touch target **44–48 px**. Use `UIScale` / `UIAspectRatioConstraint`; size with
  **Scale**, not Offset, or it breaks on phones.
- `IgnoreGuiInset = false` unless you're deliberately drawing under the top bar.
- **Never hover-dependent** — there's no cursor on a phone.
- Layer with `DisplayOrder`: HUD 1–5, modals/popups 10+.
- Colour alone can't carry meaning — add a number, a flash, or an icon (colour blindness).
- Pool frequently-updated elements (damage numbers, toasts, bars) instead of
  creating/destroying them.

### What the hits actually do
- **Adopt Me!** — big friendly buttons, minimal text, consistent colour coding, everything
  readable by a 9-year-old in one second. Onboarding is *the action itself*.
- **Blox Fruits** — dense HUD but *tabbed*: health/XP/cooldowns/quest on screen, everything
  else behind menus. Proof that "complex" is fine if it's organised, and that only four
  things deserve permanent screen space in an action game.
- **99 Nights / Dandy's World / Evade** — one objective line, one resource, one threat
  indicator. The horror HUD rule: show the thing that kills you and nothing else.
- **Dress to Impress / Catalog Avatar** — UI *is* the game; big cards, big thumbnails,
  instant visual feedback on every tap.

### The pattern to copy
**Top third:** objective, timer, currency. **Bottom corners:** thumbs (movement/jump) and
at most 3 action buttons. **Middle:** nothing permanent — that's where the game is.
**Toasts** top-centre, stacking downward, auto-dismissing. **Prompts** appear only when
in range of the thing they act on.

---

## 6. Animation — what separates "moving" from "alive"

Principles that carry straight into our procedural CFrame rig:

- **Anticipation is for enemies, not for the player.** A wind-up on a player action reads
  as input lag. On a monster it's a *tell* — free readability, free tension. Our Watcher
  already does this (rises before it moves); keep it.
- **Squash and stretch on impacts, sparingly.** Volume stays constant. One impact frame
  plus one held frame beats 12 frames of smooth motion.
- **Hold the impact pose an extra 1–2 frames.** Cheapest way to make a hit feel heavy.
- **Secondary motion = life.** Cloth, hair, trailing limbs that keep moving after the body
  stops. This is why our Watcher's coat sway and the procedurally-built cape matter more
  than the number of parts.
- **Timing > shapes.** Fewer frames = snappier; more = heavier. A 4-frame shake is an
  impact; a 20-frame shake is nausea.
- **Mechanical feedback must line up.** The frame the hitbox activates, the flash, the
  sound, and the hit reaction must be the *same frame*. When they drift, players call it
  "floaty" or "unfair" and can't say why.
- **Action priority** (if using AnimationTracks): attacks override movement, hit reactions
  can't cancel attacks, dodges sit between. Getting this wrong causes flickering.
- **Test at 25% scale.** If the silhouette doesn't read small, it doesn't read.

---

## 7. Monetization — the honest version

**The split:** creators keep **70%** of Robux spent on passes and developer products;
Roblox takes 30%. DevEx is **$0.0038** per earned Robux, minimum **30,000** (~$114) to
cash out.

**What to sell:**
1. **One primary method** first, not five.
2. **Game passes** (permanent) — VIP access, extra slots, cosmetic identity.
3. **Developer products** (repeatable) — currency packs, boosts, skips.
4. **Premium Payouts** — passive Robux for keeping Premium users in-session; it pays for
   *time*, so it rewards retention work directly.

**Price points that work:** 49 / 99 / 199 / 499 / 999 / 4999. Prices ending in 9.
Ship 3+ tiers; list the expensive one first so the mid tier looks reasonable (decoy
effect). Low tier converts ~2–5%, high tier <0.5% but can be the revenue driver.

**The tests before shipping any paid item:**
- Strip every paid item out — does the free session still give 15–20 clean minutes?
- Does the paid item sell **speed or expression**, never power?
- Is it introduced *after* the first win, never on the landing screen?
- For a kids' audience: no pressure loops, no fake scarcity, no dark patterns.

**Engineering rules we must not break:** developer products are granted through
`ProcessReceipt` — grant + save, then return granted; handle the same `PurchaseId` twice
without double-granting; never use `PromptProductPurchaseFinished` to grant. Random paid
items require published odds (policy).

**What this means for us:** BLUFF sells *expression* (titles, emote packs, table skins,
name colours) and nothing that decides a duel. One cheap pass, one mid pass, one VIP —
priced 99 / 299 / 999. That's it until there's an audience.

---

## 8. What makes a game fun (the actual answer)

**Raph Koster's thesis, which everything else here is downstream of:** fun is the
feedback the brain gives you when it is *absorbing a pattern*. Games are pattern-teaching
machines. Boredom is the signal that there is nothing left to learn.

Three consequences that shape design:

1. **Chunking.** Beginners see individual pieces; experts see patterns. Design the first
   minute to create *one* chunk, not to explain the system.
2. **Flow.** Challenge must track skill. Too hard = anxiety, too easy = boredom. Games can
   *dynamically* adjust where other media can't.
3. **The sawtooth.** Climb, then a relief level, then climb again from a higher baseline.
   Dopamine peaks in the *anticipation* of success after effort, not in success itself.
   A flat difficulty curve becomes the new normal in about ten minutes.

And the piece that explains why players rage-quit: **attribution**. If failure feels
*internal* ("I misread him"), players retry. If it feels *external* ("the game cheated"),
they leave. Every unfair-feeling system is an attribution leak.

**Juice, in one line:** for every player action, return more feedback than strictly
necessary, across several channels at once — motion, particle, sound, hit-stop, flash —
all within a few frames. One channel is weak; five channels is an event. Juice that
doesn't align in time reads as noise.

---

## 9. The distilled checklist (this is the part we actually use)

**Design**
- [ ] Loop describable in one breath: action → confirm → reward → why repeat.
- [ ] Two of three reward tiers exist (micro / mid / macro).
- [ ] Difficulty is a sawtooth, not a ramp.
- [ ] Failure is attributable to the player, not to the game.
- [ ] The 15-second clip exists and involves another player.

**Retention**
- [ ] First reward under 2 minutes.
- [ ] Session complete at 5 min, rewarding at 30.
- [ ] Visible persistent status (title, rank, streak).
- [ ] Something to come back for tomorrow that isn't "more content".

**UI**
- [ ] Nothing critical in the bottom 30%.
- [ ] 44px+ targets, Scale-based sizing, phone-tested.
- [ ] Four things maximum on the main HUD.
- [ ] Every tap gets a visual + audio answer.

**Feel**
- [ ] Impact frame held; shake decays fast; no juice without responsiveness.
- [ ] Enemy wind-ups telegraph; player actions don't lag.
- [ ] Hitbox frame == flash frame == sound frame.

**Money**
- [ ] Free path is complete and fun on its own.
- [ ] Speed/expression only, never power.
- [ ] Three passes, 99 / 299 / 999, expensive one listed first.
- [ ] ProcessReceipt correct, idempotent, tested.

---

## 10. Applied to our two projects

### BLUFF (the lie duel)
- The **loop**: see a question → write a lie (or pick between truth and lie) → instant
  reveal → score → "next one". Confirm within 300ms of the pick.
- **Clip**: the reveal — two numbers, who lied, the loser launched off the chair.
  That's the sawtooth's peak, every 30 seconds.
- **Retention**: a persistent "read rate" — *"you have read 43 of 60 lies"* — visible to
  the other player. That's the macro-loop, one line of code, huge effect.
- **Onboarding**: round one has no timer and no score. It teaches the lie in ~20 seconds.
- **Money**: titles + table skins + emote packs. Never a "see the truth" pass.

### ECHO (the horror game, already built)
- HUD audit against section 5: the noise bar and the watcher alert are correct (they show
  the thing that kills you); the rank chip and act strip are in the top-left, which is
  safe; the touch buttons are bottom-right, which is the thumb zone — correct for actions.
- **Feel**: the clap already layers motion + sound + light; add the held impact frame on
  the hands meeting (currently 0.31s of a 0.44s clip).
- **Retention**: rank/XP exists; it needs a *visible-to-others* surface (a title above the
  character in the lobby) to get the free multiplier.
- **Money**: skins for the Watcher are the obvious later play — expression, not power.

---

## Sources

- Roblox Creator Hub — *Retention*, *Developer Products*, *Monetization*, *UI: position and
  size*, *Strategies* (creator-docs repo).
- GitHub API star counts, 2026-12-04 (`api.github.com/search/repositories`).
- RoWatcher — *Your Core Loop Is Wrong Before You Write One Line of Code*.
- ROLearn — *Player Engagement & Retention* (first-reward and streak figures).
- GameDesign.gg — *Designing Games for Roblox* (session shape, visible status).
- creation.dev — *Best YouTube Channels for Learning Roblox Development*; *UI/UX glossary*.
- Streamforge — *Top 25 game development YouTubers 2026*.
- GameJuice — *Disney's 12 Animation Principles Applied to Games*; falcon.so — *Juice*.
- TD Games — *Core Principles of 2D Game Animation*; Roblox DevForum — *Jespone's animation guide*.
- revix.tech — *How to make money on Roblox*; BloxToolbox — *Gamepass profit calculator*;
  CodePhobiia/claude-roblox-game-studio wiki — *game-pass.md*.
- Raph Koster — *A Theory of Fun for Game Design*, *An Atomic Theory of Fun*.
- Ludaxis — *The Invisible Architecture of Fun* (sawtooth, attribution).
- simplified.media, spawnblox — Roblox UI practical rules (thumb zones, 44px, Scale).
