# BLUFF — the lie duel (v2)

**One sentence:** two players, one question, one number — and only one of them is telling the truth.

**The clip:** *"He wrote 41. The real answer was 9. I picked 41."* Then the loser is thrown out of their chair.

---

## The room

A television studio, not a dungeon. Bright floor, a lit board over the tables, a marquee **BLUFF** sign, eight floor cans, a three-tier audience bank, and **three tables** in an arc facing the board.

| Table | Theme | Questions |
|---|---|---|
| 1 | **THE ROOM** | things you can count by looking: tables, chairs, wall panels, bulbs, lamps, parts |
| 2 | **THE RULES** | this game's own clock: 20s to lie, 12s to pick, 5 to win, 9 rounds |
| 3 | **MIXED** | both decks shuffled together |

Walk in, read the floating tag over each table, and **press E at a chair** — or tap **SIT** on the lobby card if you would rather not walk. When both chairs are full the duel starts by itself. Alone? Press **PLAY THE HOUSE** — or wait 25 seconds and the house takes the empty chair anyway. Every table runs its own duel, so six people can play three matches at once.

The lobby is physical on purpose: three tables in an arc, a tag over each one showing `THE ROOM · 1 CHAIR OPEN` and turning cyan when a duel is live, a leaderboard on the lit board over the stage, and the winner of each duel getting a ring of light while the loser is launched out of their chair.

## The round

1. **The liar** is shown the true number and builds a fake with `-10 / -1 / +1 / +10`. 20 seconds.
2. **The reader** watches the liar's hands in the meantime — see the tells below.
3. Two cards appear, shuffled on the server: the truth and the lie. 12 seconds to pick.
4. Reader picks the truth → reader scores. Reader picks the lie → liar scores.
5. Roles swap. **First to 5** wins, 9 rounds maximum.
6. The loser is launched out of their chair. That's the punchline and the thing a phone camera catches.

---

## Detecting the lie (the actual game)

This is new in v2 and it is the reason the game is about people, not numbers.

**Live tells.** Every press the liar makes is sent to the server, and the server streams the meaningful ones to the other chair while they happen:

- `FIRST THOUGHT: 37` — the number they opened with, before they got clever
- `CHANGED IT 3 TIMES` — commitment problems
- `KEPT PUSHING IT UP` / `KEPT PULLING IT DOWN` — the direction they drifted away from the truth
- `LOCKED IT IN AFTER 14S` or `WROTE IT IN 2S — NO HESITATION` — panic or confidence

**Pattern memory.** The server remembers every lie a player has written this session. After two, the reader gets a gold chip before picking:

> `THEY HAVE LIED LOW 2 TIMES`

People are consistent. A liar who undershoots once undershoots again. Reading that is a skill you can actually get good at, and it makes a rematch worth playing.

**Your own tells, at the reveal.** If you were the liar, the reveal shows what leaked: `YOUR TELLS: CHANGED IT 3 TIMES · KEPT PUSHING IT UP`. You learn to hold still. That's the loop.

**What it is not:** the tells never say which card is true, and no tell can be faked into a free point. They narrow the person, not the answer.

---

## What the hit games taught (research, Dec 2026)

- **Guess The Price** (Siga Siga) is the model for the lobby: *"Sit down at a table, face an opponent... Pick a table: Electronics, Fashion, Cars or Food... Play with friends, or press 'Play Bots' anytime."* Tables as rooms, categories as flavours, bots on tap, chairs and win effects as the long-term collection. Source: <https://www.roblox.com/games/123291844239648/Guess-The-Price>
- **Game-show set design** puts four things on stage: podiums, a host mark, a **board lit like a lead actor**, and a tiered audience bank facing the set — plus three lighting states (base play, chase for tension, reveal for the payoff). Source: <https://www.lacastlestudios.com/blog/game-show-stage-design-guide/>
- **Bright blue-and-yellow squares, a glowing marquee border, screens showing names and timers** — the visual grammar people already read as "game show". Source: <https://yuobserver.org/2026/03/lights-camera-chaos-ycdss-game-show-brings-a-live-studio-to-yu/>
- **On camera, separation and mid-tones win**: keep the presenter off the back wall, avoid fine stripes (they shimmer), run screens at 20–40% brightness. Source: <https://www.virtualstudio.events/guide-set-design-for-camera.html>

## HUD rules it was built against

| Rule (from `docs/RESEARCH.md`) | How BLUFF does it |
|---|---|
| Nothing you must touch in the bottom third | question top, pads centre, reveal banner only at the bottom |
| 44px+ touch targets | step buttons 128×70, cards 310×196, SIT 104×52 |
| Scale, never raw pixels | every panel carries a `UIScale` refit to the viewport each frame — the phone gets the same layout at ~0.5× |
| Max 4 permanent items | wordmark + theme chip, five score pips, question card, timer |
| Every tap answers | sound blip + colour change + value change on every press |
| Persistent status | win/loss record and cards-read % on the end card, saved in DataStore |

---

## Installing it (one time, new place)

**Do not paste this into the ECHO place.** Two games in one place fight over the camera and the HUD. Make a new place.

### Fastest: the port 8099 page — one paste

1. Studio → **New → Baseplate**, save it as *Bluff*.
2. Open the live preview for **port 8099** (page titled *BLUFF — build files*).
3. Plugins → **Arena Builder** → **Copy** on the gold **BUILD EVERYTHING** block → click the plugin box → **Ctrl+A**, **Ctrl+V** → **Build into Game** → it must say **Created 3**.
4. Press **Play**.

One block carries all three scripts, so there is no ordering to get wrong. The three smaller blocks exist only to repair a single file later.

This route needs no file downloads and no *Allow HTTP Requests* — the plugin only writes scripts.

**If the screen is empty,** the top-left of the game always shows a status light: `CONNECTING...` turns `LIVE` when the client reaches the server, and reads `NO SERVER - CHECK SCRIPTS` if `BluffManager` is missing. A red light means block 2 never landed; a missing game at all means block 3 never landed.

### Long way: the self-updating pipe

Game Settings → Security → **Allow HTTP Requests**, then paste the poller snippet (the big code block in the older install notes) into the Command Bar once. It watches `live/bluff.json` and rewrites the three scripts every 5 seconds, so every push I make lands in your place automatically.

---

## Testing it

- **Alone:** Play, pick a table, press **PLAY THE HOUSE**. You'll be liar on odd rounds, reader on even.
- **Two players:** Test → *Clients and Servers → 2 players* → both sit at table 1.
- **Phone:** Test → Device → iPhone. Everything that matters is in the top two-thirds.

## Known limits (v2)

- Bots don't yet learn *your* patterns — the house lies wide and reads you at 52%. A house that remembers is the obvious next step.
- No audio beyond UI clicks. Deliberate: silence makes the reveal land.
- The studio has no crowd NPCs; the audience bank is empty seating (no assets to upload).
- One DataStore key per player (`BluffProfiles_v1`): wins, losses, cards read, hits.
