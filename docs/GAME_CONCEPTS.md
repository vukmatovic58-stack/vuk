# JARVIS — Game Concept Pitches

**Date:** 2026-08-09
**Status:** Concept phase (Phase 1 of the JARVIS pipeline) — no code written yet.
**Source repo:** fresh, empty project. Everything below is greenfield.

Three original concepts, each designed against the 2026 Roblox market (cozy idle-grow sims, co-op horror with long sessions, timing-based PvP hybrids, mobile-first social), each audited for commercial viability, security posture, and mobile/console performance before a single line of code.

---

## CONCEPT 1 — TIDECALLER

**Genre lane:** Cozy idle-grow / social world-building (Grow a Garden lane, differentiated)
**Tagline:** *Grow the reef. The reef grows the world.*

### Core loop
Dive → collect drifting plankton → feed coral → coral grows and unlocks reef depth layers → new species migrate in and drop resources → trade resources / donate to shared reef projects → unlock deeper, rarer biomes → repeat.

The twist versus other grow-sims: **the reef is a persistent shared world-state**. Every player's coral is a real physical structure in the same ocean, visible to everyone who visits. The world visibly and permanently changes because *you* planted something in it.

### First 30 seconds
Spawn on a sunlit diving boat. A glowing school of plankton drifts past — one tap collects. You plant your first coral on a shallow sandbar; it pulses and doubles in size within seconds. A fish circles your coral and drops a sparkle. UI is two buttons: *Dive* and *Harvest*. Zero reading required.

### First 10 minutes
- Unlock 3 fish species via coral depth tiers.
- Trigger a mini **migration chain** (collect species A → attracts species B → B's trail reveals a shipwreck).
- Join a Reef Project (shared goal with up to 20 players: restore the shallows) — first social reward: your name carved into the reef stone.
- First rare species spawns at the edge of your light radius. Emotional hook: the "discovery beat."

### Long-term progression
- **Depth ladder:** Shallows → Kelp forest → Shipwreck field → Abyssal trench. Each layer is a biome with its own flora, fauna, and light rules.
- **Migration collection book:** 100+ species to discover and breed variants of.
- **Reef Projects:** persistent world-structures built by community contribution (global-scale progression, like a shared base).
- **Diver mastery:** oxygen capacity, dive speed, sonar range, deep-pressure resistance.

### USP
A grow-sim where **your progress literally changes the shared world**, not just your private plot. Private garden + public world = both personalization and social proof in one system.

### Social mechanics
- Shared reef plots (friends plant together on one structure).
- Global Reef Projects with contribution leaderboards.
- Species trading between players (server-validated trades only).
- Visit other divers' reefs and leave "currents" (gift resources).

### Replayability
- Migration events reshuffle spawn conditions each week.
- Random shipwreck/drift deposits.
- Deep-dive risk/reward: stay longer for rarer plankton, risk an oxygen-related "current sweep" that drops you back up.
- Collection book completion drives repeat dives.

### Retention mechanics
- Daily plankton drift cycles.
- Slow-but-visible coral growth gives a "come back tomorrow" beat.
- Seasonal species that only appear during live events.
- Reef Project contribution caps per day (anti-grind, pro-return).

### Visual identity
Warm, saturated, pastel-abyss aesthetic: glowing bioluminescence, god-ray light shafts, soft particle plankton. Unified teal/coral/amber palette. Mobile-friendly render distance with LOD'd fish schools (VFX communicates gameplay — spawning, migration, rarity).

### Audio identity
Relaxing underwater ambience: filtered muffled world, bubbling, distant whale song. Reward blips pitched to the species rarity. UI sounds subtle, with pitch variation to avoid fatigue.

### Monetization
- **Developer products:** Plankton boosters (time-saver, not power), dive consumables (oxygen canisters, sonar pulses).
- **Gamepasses:** Larger private reef plot, deep-dive suit cosmetics, decorative boat skins.
- **Cosmetics over power — strictly.** No species, rarity, or growth speed sold for money beyond skip-lines.

### Live-event potential
- **The Great Migration** (seasonal): salmon-run-style species floods for 2 weeks.
- **Reef Restoration global events:** community-wide goals with a permanent world-state change on completion.
- **Abyssal Week:** a deep trench biome temporarily opens with exclusive species.

### Update potential
New biomes, new species packs, breeding system, underwater pets, Reef Project expansions, photo mode, private server with build tools.

### JARVIS viability audit
- **Performance:** shared world-state is the main risk — coral per-instance counts must be budgeted (object pooling, LOD, capping concurrent reef instances per region, server-authoritative growth tick instead of per-client loops). High compatibility with low-end mobile.
- **Security:** all growth, harvest yields, and trade values are server-computed; plankton collection is server-raycast-validated with rate limits; Reef Project contributions server-verified. No client-supplied resource amounts, ever.
- **Tech risk:** LOW. No physics-heavy gameplay, no hit-scan combat, simple replicated state.

---

## CONCEPT 2 — HEARTHBOUND

**Genre lane:** Co-op survival-roguelite dungeon crawl (DOORS/Forsaken lane — high session length, differentiated by light-management teamwork)
**Tagline:** *The deeper you go, the darker it gets. Never lose the light.*

### Core loop
Form a party of 3–4 → descend a procedurally-generated dungeon → keep the **Hearth** (a floating flame lantern carried by one player) alive → outside its light radius, shadow creatures spawn and the air drains your souls → harvest crystals and relics in lit zones → on reaching your depth goal, climb back up — the ascent is the climax, harder than the descent → spend haul at the camp to upgrade the Hearth, your gear, and the village.

The twist: **light is a shared, movable resource with a radius that shrinks the deeper you go.** Every run is a co-op light-management puzzle, not just a monster fight.

### First 30 seconds
Tutorial cave: you pick your role (Lanternbearer / Scavenger / Warden). A voice-less ghost guide tells you *"keep the flame close."* The flame flickers at the cave mouth; a shadow skitters at the edge of the light. You learn: hold the lantern close → safe; leave it behind → danger. One descent, one harvest, one sprint back. Hook is set.

### First 10 minutes
- Full first descent to Depth 3 with your party.
- First crystal haul → first camp upgrade (Hearth radius +10%).
- First "warden's choice": two relic paths, only one reward — introduces run-decision fantasy.
- First successful ascent: the fire flares and the village smith offers your first cosmetic lantern skin.
- A shadow touch at the base of the stairs teaches the penalty loop without a full wipe.

### Long-term progression
- **Camp upgrades:** Hearth radius, fuel efficiency, ward beacons, gear smithy, relic gallery, village NPCs.
- **Class mastery:** Lanternbearer (light control), Scavenger (haul capacity, mining speed), Warden (melee defense at the light edge), later: Embermage, Phantom.
- **Depth milestones:** 30 floors, 6 boss-floor Guardians; each Guardian kill unlocks a new starting blessing (meta-progression run modifiers).
- **Relic collection:** artifacts that give permanent, small account-wide bonuses.

### USP
Co-op horror-adjacent tension **without cheap jumpscares** — tension comes from resource management (light, fuel, oxygen, haul capacity) and coordination. The "carry the flame home" ascent makes every run end on a high, shareable moment.

### Social mechanics
- 4-player party runs with role synergy (light + haul + defense).
- Camp is a shared persistent social space (customize the village, sit at the hearth).
- Friend-leaderboard: deepest depth, fastest ascent, most relics rescued.
- Emote & lantern-signal communication for non-VC parties.

### Replayability
- Procedural floor layouts, shadow spawn patterns, and relic placement per run.
- 3 starting blessings = 3 run archetypes; class combos change the meta.
- Daily "Expedition" with a curated modifier (e.g., *Fuel Burns Twice As Fast*).
- Hardcore mode: single-life runs to the trench with permadeath-of-the-run rewards.

### Retention mechanics
- Weekly "Hearth-keeping" quests (rescue relics, descend to depth X).
- Relic gallery completion.
- Season-exclusive lantern skins earned by play, not purchase.
- Camp upgrades create a "one more run to afford that upgrade" cadence.

### Visual identity
Stylized dark fantasy with strong color coding: **warm amber = safe/light, teal = neutral, violet = shadow danger.** Light radius is a hard gameplay read, not just an effect. Fog, ember particles, and silhouette enemies (cheap to render, huge mood payoff). Unified material language.

### Audio identity
Camp = warm, crackling, safe. Dungeon = sparse, reverberant, heartbeat-bass when shadows are near (audio IS a gameplay read). Ascent = rising triumphant strings. Lantern flicker = subtle pitch-wobble tied to fuel level.

### Monetization
- **Gamepasses:** cosmetic lantern skins, camp decor, pet wisps, character outfit sets. No gameplay-power sales.
- **Developer products:** "Hearth coin" consumables only as convenience (revive tokens in runs — capped and server-validated).
- **Expedition Ledger (season pass):** cosmetic-only track; play-earned, purchaseable.
- Power strictly from play: upgrades are time/run-gated, never purchasable.

### Live-event potential
- **The Great Extinction:** limited-time abyssal biome with exclusive relics.
- **Guardian Gauntlet:** boss-rush weekend with global kill tracker.
- **Lantern Festival:** social event at the camp with community-voted decor.

### Update potential
New floors/biomes, new classes, relics expansion, raid-style 8-player descent, mod-like blessings, personal quarters, camera/photo mode, soundtrack tracks unlockable in the camp jukebox.

### JARVIS viability audit
- **Performance:** shadow spawns are server-tick controlled with pooled enemies; light radius rendered as local volumetric effect (client-side shader + server-side gameplay radius, never the reverse). Procedural generation is server-seeded, deterministic across clients.
- **Security:** all run rewards, relic drops, and ascent hauls are server-computed at run end; no client-side loot tables. RNG is server-generated (seeded per run). Revive tokens and fuel are server-validated resources with rate limits on all remote calls.
- **Tech risk:** MEDIUM — procedural generation and networked light-radius gameplay are the two hard systems; both are well-understood patterns but need careful Phase-2 architecture.

---

## CONCEPT 3 — ORBITAL DASH

**Genre lane:** Timing-based PvP sports hybrid (Blade Ball / Volleyball Legends lane — skill-driven, spectate-friendly, mobile-first)
**Tagline:** *Charge. Release. Outthink gravity.*

### Core loop
3-minute 3v3 matches on zero-gravity ice arenas → players **charge momentum** by holding a charge button (charge = speed + spin control, but also a bigger hitbox to be knocked) → release to dash and **knock glowing orbs** toward the opposing goal → steal momentum from opponents by body-checking them at the right charge level → first to 5 goals or highest score at time-out wins → rank up, unlock arena variations, climb the ladder.

The twist vs. similar timing PvP games: **momentum is a shared currency** — knocking an opponent doesn't just stun them, it *steals their charge into your next dash*, so timing a body-check is both defense and a combo-starter.

### First 30 seconds
Tutorial arena, one goal each side. A single orb floats to center. One button: *Hold to charge, release to dash.* First goal lands within 20 seconds. A "steal" popup teaches the core read: knock the enemy, steal their charge, triple-dash the orb in. Mobile: one thumb = charge, second thumb = aim. Zero camera fights (fixed side-view arena).

### First 10 minutes
- First 3 matches (quick queue, ~3 min each).
- Unlock 2 alternate arenas (ringed orbital, slingshot ring).
- First ladder placement.
- First "charge steal" combo that wins a match — the skill fantasy lands.
- Cosmetic drop: your first orb trail.

### Long-term progression
- **Ladder ranks** (seasonal resets with placement matches).
- **Arena mastery:** each arena has unique charge rules (slingshot rings multiply charge, hazard walls drain it).
- **Suit loadouts:** passive perk slots (wider steal range, faster base drift, stronger check) — earned via rank, balanced server-side.
- **Skill-based titles** — not purchasable.

### USP
The **steal-to-combo momentum economy**: every body-check is simultaneously defense, offense, and resource theft. Easy to understand in 30 seconds, deep to master (charge levels, angles, orb physics, teammate boost-passing), and every match produces clip-worthy 5-second highlights — the strongest free-marketing engine on Roblox.

### Social mechanics
- Squad queue (ranked party play).
- Cross-player boost-passing (dash into a teammate's orb to extend their charge).
- Replay/clip sharing via saveable match highlights.
- Club system with team ladders.

### Replayability
- 3-minute matches = "one more match" loop.
- Daily arena rotation with modifier rules.
- Ranked seasons with end-of-season rewards.
- 1v1 and 3v3 queues; custom lobbies for friends.

### Retention mechanics
- Daily win-track rewards (cosmetic).
- Seasonal ladder with placement anxiety = return motivation.
- Weekly "Momentum Mode" (rules swap).
- Limited-time collab arenas during live events.

### Visual identity
Sleek sci-fi sport: neon-lit arenas, clean geometry, strong silhouette colors per team, orb trails as the core VFX language. Zero-gravity float animations. Mobile-first readability: 60fps on mid-range, minimal particle count, arena-scale LOD.

### Audio identity
Electronic sports soundtrack with a heartbeat-synced charge-up tone (charge level is audibly readable), satisfying "thunk" on successful body-check, rising whistle on goals. Victory stingers per team color.

### Monetization
- **Gamepasses:** cosmetic suits, orb trails, goal-explosion effects, arena decals. **Zero power.**
- **Developer products:** season pass (cosmetic track), emote packs, limited-time cosmetic crates with pity system (odds server-generated).
- Ranked integrity is sacred: ladder is never purchasable.

### Live-event potential
- **Grand Prix seasons** with global prize leaderboards.
- **Dev-showcase tournaments** (sponsored by Roblox or brands) — esports-adjacent.
- **Holiday arena skins** and limited modes (2x momentum weekends).

### Update potential
New arenas, new loadout perks (balanced server-side), replay system, spectate mode, clan wars, cross-game cosmetics for a shared cosmetics catalog.

### JARVIS viability audit
- **Performance:** fixed arena = zero procedural streaming; orb physics are server-authoritative with client prediction and reconciliation (standard, well-trodden pattern). 60fps target on mobile; particles budgeted per arena.
- **Security:** charge state, steal outcomes, orb collisions, and goal scoring are all server-validated; client sends only inputs (charge start/release, aim direction) — the classic input-only model. Anti-cheat: velocity snapshots with server-side validation thresholds, rate-limited input remotes (single remote, high-frequency — the one system that needs careful rate limiting).
- **Tech risk:** MEDIUM-HIGH on networking (input prediction is the hardest subsystem here) but LOW on content; a strong candidate if the team has network-simulation experience. Alternatively, phase 1 ships with simple server-authoritative inputs (no prediction) and prediction added later.

---

## COMPARISON & RECOMMENDATION

| Criterion | 1 — Tidecaller | 2 — Hearthbound | 3 — Orbital Dash |
|---|---|---|---|
| Market lane | Cozy idle-grow | Co-op horror-adjacent | Timing PvP sports |
| Session length | 5–15 min | 20–45 min | 3–6 min |
| Mobile performance risk | LOW | LOW | MEDIUM (netcode) |
| Networking difficulty | LOW | MEDIUM | MEDIUM-HIGH |
| Monetization fit | HIGH (natural) | MEDIUM-HIGH | HIGH (esports skins) |
| Content depth needed | MEDIUM (species/biomes) | MEDIUM-HIGH (procedural gen) | LOW-MEDIUM (arenas) |
| Viral potential | HIGH (shared world proof) | HIGH (co-op clips) | VERY HIGH (highlight clips) |
| Team-size friendliness | Solo-friendly | Solo-friendly | Solo-friendly |

### JARVIS recommendation
**Concept 1 — Tidecaller** is the strongest first project for this repo: lowest technical risk, best fit for the currently dominant cozy lane, natural monetization, and the shared-world USP differentiates it from Grow a Garden without requiring heavy netcode. It is also the fastest path to a polished, shippable vertical slice, which de-risks everything else.

**Orbital Dash** is the strongest upside play (clip virality + esports longevity) but should only be chosen if netcode expertise is available — Phase 1 should ship input-only server-authoritative movement without prediction.

**Hearthbound** is the best long-session retention bet and pairs well with a content-cadence update strategy (the model that keeps DOORS/Forsaken alive).

---

## NEXT STEP

Pick a concept (or propose changes) and JARVIS will produce the full **Phase 1 Production Spec** for it:

- Gameplay flow, client vs. server responsibilities, data model, remote API map
- Security model (zero client trust: every remote validated, rate-limited)
- UI/UX spec, audio/VFX spec, performance budgets
- Implementation plan (folder architecture, services, controllers, modules)
- Test plan (normal / invalid / spam / multiplayer / disconnect / respawn / latency / exploit)
- Milestone 1 scope: smallest playable vertical slice

**Status:** Concepts are design proposals, not verified implementations. No code exists yet; nothing has been tested in Studio. Awaiting concept selection before Phase 1.
