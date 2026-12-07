# ECHO STUDIO — game concept research

Research date: 2026-12-04.
Purpose: pick the *next* game, built for how Roblox games actually travel, without
rebuilding something that already exists.

---

## 1. What the evidence actually says

**Clips are the distribution channel, not a bonus.** Roblox content pulls roughly
15 billion views a month across YouTube and TikTok, and horror/social games generate
2–4× more content per player than the platform average. A viral TikTok can take a game
from zero to 100k concurrents in under 48 hours — and the traffic decays within days.
That decay is the whole argument for designing *moments*, not features.

**The moment must arrive in the first two sessions.** The steepest retention drop-off
happens between session one and three. If a player has no story to tell by session two,
they don't recruit anybody. Content that travels must be early, not unlocked.

**The moment must involve another person.** The strongest shareable moments are
*asymmetric*: one player causes something, another player experiences it unexpectedly.
The gap between those two perspectives is where the story lives.

**Short, legible, emotional beats win.** The most explosive format of 2026 is the
"brainrot" edit: absurd, chaotic, heavily remixed. Highest engagement of any Roblox
content type (11.3%). Games don't need depth to travel — they need a scroll-stopping
moment.

**Platform support is arriving.** Roblox Moments (a TikTok-style in-platform clip feed,
30-second clips) plus Moments APIs mean in-game moments will be shareable *inside*
Roblox, not just exported.

### The rule this gives us

A hit game is now: **one sentence to explain, one clip per session, one other player
required, under 30 seconds per round.**

---

## 2. What is saturated — do not build these

From the current top-50 chart and the Roblox search shelf:

| Saturated | Examples | Why not |
|---|---|---|
| Steal / grab-tycoon | Steal a Brainrot, Steal an Egg, Snipe For Animals, Steal with Spider Arms | 5+ live clones, all fighting over the same meme, huge content budgets |
| Grow / idle garden | Grow a Garden, Fish It!, Bee Swarm, Sol's RNG | needs hundreds of items and constant content drops |
| Obby / tower | Tower of Hell, 99 Nights | skill-gated, low clip density per player |
| Survival horror co-op | Dandy's World, Forsaken, Evade, Piggy, 99 Nights | expensive art, saturated, and *we already built one* |
| Guess-the-X quiz shelf | Guess the Balance, Guess the Price, Guess Flag or SLAP, Guess My Number, Guess The Person, Guess The Flag, Guess The Anime | see below — the shelf itself is the opportunity |
| Elevator / random-floor | The Normal Elevator, Regretevator, Elevator of Fun | 10 years of accumulated floors; impossible to catch up |

### The important observation: the "guess" shelf

The screenshot of the `guess` search is the most useful thing in this research, because
it shows a **format** that is winning with almost no content:

- Two players, split screen, one question, one answer, one reaction.
- Answer gets revealed with big numbers and an emoji.
- Wrong answer = a physical punishment (slap, shock, launch).
- Thumbnail = two avatar faces + a number + 😱.
- No map. No assets. No progression. 68–91% liked, thousands of concurrents each.

That shelf proves the *format* works. It also proves the *content* is exhausted: every
one of those games is "guess a value that the game knows". Weight, price, flag, number,
person, anime. The mechanic is knowledge recall with a punishment sticker on it.

**So the opening is not a new subject to guess. It is a new reason to guess.**

---

## 3. Four original concepts in that format

All four: two players, 20–40 second rounds, procedural visuals only (no uploaded
assets), avatars are the only art, and a clip that fits in 15 seconds.

---

### CONCEPT A — **BLUFF**  ⭐ recommended

**One sentence:** Two players, one number, and only one of them is telling the truth.

**How a round works**
1. The game shows both players a question with a real answer the server knows
   (e.g. *"how many windows are in this house?"*). Only **Player A** is shown the truth.
2. Player A types a **fake** answer instead.
3. Player B sees exactly two numbers — the truth and A's lie — and must pick one.
4. Right pick: B scores. Wrong pick: A scores. Both see who lied and what they typed.

**The 15-second clip:** *"He wrote 43. The real answer was 12. I picked 43."*
Followed by the winner's avatar doing a celebration and the loser being launched off
the table. No skill required, pure human read.

**Why it is not a copy:** the others on that shelf ask *"what is the value?"*. BLUFF
asks *"can you read this person?"*. The value is irrelevant — the lie is the game.
Nobody on the shelf has the answer written by the other player.

**Why it travels:** every clip is a betrayal or a fail. The viewer can play along from
the video alone ("I'd have picked 43 too"), which is the strongest possible hook for
comments and stitches.

**Build cost:** low. One question table, one text input, scoring, one reveal animation.
No map — a table, two chairs, two avatars.

---

### CONCEPT B — **ONE NUMBER** (the split)

**One sentence:** Both secretly pick a number from 0 to 100. If the two add up to 100
or less, both keep them. If they go over, both get nothing.

**The clip:** *"We both picked 60. We both got nothing."* — greed versus trust, five
rounds, visible scoreboard.

**Why it is not a copy:** it is the prisoner's dilemma as a 20-second duel. No trivia,
no knowledge, no luck — only what you think the other person will do. Genuinely
different every time two different people play.

**Risk:** it is a *thinking* game, not a *reacting* game. Clips are quieter. Better
for friends than for strangers.

---

### CONCEPT C — **SAME BRAIN**

**One sentence:** You never guess the answer — you guess *what they answered*.

**The clip:** *"She said 67. I said 67."* — the double-reveal of two identical numbers
is the moment, and the mismatch is funnier than the match.

**Why it is not a copy:** the target is a mind, not a fact. Same shelf, opposite
direction.

**Risk:** without a strong penalty for a miss it plays like a gentle party game. Needs
the punishment to land.

---

### CONCEPT D — **THE TIMER** (wildcard, pure nerve)

**One sentence:** A clock is running and neither of you can see it. Stop it at exactly
10.00 seconds.

**The clip:** dead silence, two thumbs hovering, then 9.03 vs 9.97.

**Why it is not a copy:** no knowledge, no questions, no answers — a nerve test. The
cheapest possible game to build and the most "watchable failure" of the four.

**Risk:** it is a skill game, so clips repeat. Needs escalating targets (5s, 10s, 20s,
reverse-counting) to stay fresh.

---

## 4. Recommendation

| | Clip-ability | Build cost | Originality | Replayability | Total |
|---|---|---|---|---|---|
| **A · BLUFF** | 5 | 5 | 5 | 4 | **19** |
| B · ONE NUMBER | 3 | 5 | 5 | 4 | 17 |
| C · SAME BRAIN | 4 | 4 | 4 | 4 | 16 |
| D · THE TIMER | 4 | 5 | 4 | 2 | 15 |

**Build A · BLUFF first.** It is the only one where the *other player* is the content,
which is the thing this format was missing, and it costs almost nothing to make.

Second build: **D · THE TIMER** as a second game mode inside the same place — shared
lobby, shared avatars, one extra script. Two modes = two clip formats for one audience.

---

## 5. If we build it — the plan

- **Separate place.** BLUFF is not the echo game. New empty Studio place, second
  one-time paste, its own bundle (`live/bluff.json`). The echo game keeps its place and
  its link, untouched.
- **Scripts:** `BluffWorld` (table, chairs, lighting — procedural), `BluffManager`
  (matchmaking, question table, rounds, scoring, timers), `BluffClient` (the duel UI,
  text input on PC and phone, reveal animation).
- **Question data:** a hand-written table of ~120 questions with real numeric answers
  about the *game world itself* (how many windows, how many chairs, how tall the door),
  so every answer is verifiable by looking — which makes losing feel fair.
- **Punishment:** procedural — the loser's character gets launched and the winner gets
  a crown of neon. No assets.
- **Onboarding:** the first round has no timer and no score, it just teaches the lie.
  Round two is the real thing. This is deliberately under 20 seconds of onboarding.

---

## Sources

- RoWatcher, *How YouTubers and TikTokers Move the Charts in 2026* — creator pipeline,
  Grow a Garden / Steal a Brainrot CCU records, content-to-CCU ratios.
- rolearn.dev, *Roblox on YouTube & TikTok: Content Trends Report 2026* — 15B monthly
  views, brainrot engagement 11.3%, horror 3.2× content ratio.
- RoWatcher, *The Compounding Loop* — shareable moment in the first two sessions,
  asymmetry, low friction to involve a friend.
- Mashable, *Roblox Moments* — in-platform 30-second clip feed and Moments APIs.
- endgametools / datarefs / GEEIQ charts, Dec 2026 — what currently occupies the top 50.
- Roblox search shelf for "guess" (user screenshot, 2026-12-04) — the format analysis
  in section 2.
