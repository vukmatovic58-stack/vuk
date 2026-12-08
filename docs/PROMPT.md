# BLUFF — build prompt for Claude Code

Paste everything inside the block below into Claude Code, in an empty folder. Nothing else is needed.
It is written to be short on purpose: no repo to explore, no plan to agree, no test suite to grow.

---

```text
Build BLUFF, a Roblox lie-duel game, in Luau. Procedural parts only: no uploaded
assets, no meshes, no images, no HttpService. Deliver exactly three scripts and
one headless test. Start writing files immediately - no plan, no questions.

FILES (exact names and parents)
  BluffWorld   Script       ServerScriptService
  BluffManager Script       ServerScriptService
  BluffClient  LocalScript  StarterPlayer/StarterPlayerScripts
  tools/mock.lua + tools/mockrun.py   (test only, not shipped)

OWNERSHIP - do not blur these
  World   : geometry, lighting, sit prompts, billboards, stage attributes.
  Manager : remotes, seating, rounds, truth/lie/shuffle, bot, scores, tells, DataStore.
  Client  : every Instance that draws UI, camera, input, sound.

HARD RULES
- task.wait / task.spawn / task.delay only. Never wait(), spawn(), delay().
- No deprecated GUI objects; no .rbxmx assets; no ContentProvider preload.
- Text on world parts: SurfaceGui parented to the part, Face = Enum.NormalId.Back
  so it faces +Z. Floating labels: BillboardGui, AlwaysOnTop = true.
- Server authority: the truth, which card is which, and the score exist only on
  the server. A client may never learn the answer except the liar's own truth.
- Reject a lie equal to the truth, on the server, not just in the UI.
- GUI: nothing interactive in the bottom third of the screen; every target at
  least 64 px tall; every tap plays a sound and changes colour; DisplayOrder 10.
  Keep each file under 800 lines; no globals, no shared module.

STUDIO (World) - bright television studio, floor top at y=100
  floor 160 x 130 dark navy, red carpet 26 wide down the middle
  back wall at z=-44: 8 x 2 neon panels, alternating gold and cyan
  marquee board 62 x 14 at y=136 with the word BLUFF, 24 gold balls around it
  big board 74 x 30 at y=162: title, subtitle, and a "Ranks" TextLabel the
  manager writes a top-3 leaderboard into (find it by name, never by index)
  four corner pillars, eight floor cans with PointLight, three table lamps
  three tables, models named Table1..Table3 at x = -44, 0, 44, z = -2; each has
  Top, Rim, Leg, Placard, SeatA at z=-10, SeatB at z=+6, a gold ring under each
  seat, and a Status BillboardGui over the Top containing a TextLabel "Label"
  each seat carries a ProximityPrompt named "Sit": ActionText "SIT",
  ObjectText = table theme, HoldDuration 0, MaxActivationDistance 18
  audience bank: 3 tiers of benches behind the tables; SpawnLocation at z=52
  themes, in order: "THE ROOM", "THE RULES", "MIXED"
  After building, count parts and write stage attributes so questions can never
  drift: Tables 3, SeatsAtTables 6, Panels 16, Bulbs 24, BenchRows 3,
  BenchSeats 18, StageLights 3, FloorLights 8, Truss 4, SignLetters 5,
  TableWidth 20, CarpetLength 74, PartsTotal <counted>
  Also write attribute Theme on each Table model.
  Lighting: Brightness 3, ClockTime 14, Ambient 96,96,112, FogEnd 100000.

CONSTANTS
  LIE_TIME 20, PICK_TIME 12, REVEAL_TIME 7, INTRO_TIME 4, POINTS_TO_WIN 5,
  MAX_ROUNDS 9, HOUSE_WAIT 25, TABLES 3

REMOTES (create in ReplicatedStorage, destroy any old copy first)
  BluffAction  client -> server : Sit(tableIndex) | Leave | House |
                                 Press(value) | Lie(value) | Pick(1|2)
  BluffState   server -> client : Lobby(line1,line2,line3) | Sit(seat,table,theme) |
    Match(seat,table,theme,nameA,nameB,target) | Round(n,question,role,truth,secs) |
    Wait(secs) | Tell(text) | Pattern(text) | Choose(n1,n2,secs) |
    Reveal(truthIndex,n1,n2,liarName,readerName,right,s1,s2,leakedTells) |
    Score(s1,s2,nameA,nameB,target) | Launch(loserSeat) | Toast(text) |
    End(winner,s1,s2,readRate,wins,losses,pattern)
  Lobby lines are strings "THEME|STATUS|who vs who" - the client splits on "|".

LOBBY FLOW (no auto-seating, ever)
  Player joins: teleported to the door, walkable, sees the lobby card.
  Sit: by ProximityPrompt or the SIT button -> claim the free chair if the table
  is not running; teleport the body into the chair; WalkSpeed 0.
  A supervisor loop every 0.5 s per table: drop departed players, let the house
  take a lonely chair after HOUSE_WAIT seconds or on the House action, and start
  a duel with task.spawn the moment both chairs are full. Set running=true
  before spawning so a table can never start twice.
  Leaving mid-duel: the house takes the chair, the remaining player is told.
  Every broadcast updates each table's Status label and the Ranks board.

ROUND
  Liar seat alternates each round (odd round -> seat 1). Question comes from the
  table's theme deck (Room / Rules / both), never the same question twice in a
  row at the same table. Send Round to both seats with the correct role.
  Liar builds a number with -10 / -1 / +1 / +10 and sends Press on every tap and
  Lie on submit. On timeout the house writes the lie and says so.
  Server shuffles the two cards; reader gets Choose with both numbers.
  Right pick -> reader scores; wrong -> liar scores. Send Reveal to both, launch
  the loser's chair (AssemblyLinearVelocity), give the winner a ring of 16 neon
  parts that rise and fade. Wait REVEAL_TIME. First to 5 or 9 rounds.
  On End: update + save the record, free the body, show the end card 7 s, then
  return both players to the door.

TELLS (the reason the game exists)
  The server records every Press with its value and streams at most one Tell
  every 1.2 s to the other chair: "FIRST THOUGHT: n" on the first press,
  "CHANGED IT 3 TIMES" on the third, a direction line on the sixth, and
  "LOCKED IT IN AFTER nS" / "WROTE IT IN nS - NO HESITATION" when the lie lands.
  It keeps the last 6 lies per player for the session and, from two onwards,
  sends the reader a Pattern line before they pick: "THEY HAVE LIED LOW 2 TIMES"
  from the mean lie/truth ratio (<0.72 LOW, <0.92 A BIT LOW, >1.38 HIGH,
  >1.08 A BIT HIGH, else CLOSE). Reveal carries the leaked tells back to the
  liar so they learn what they gave away. Tells never reveal which card is true.

BOT "THE HOUSE"
  Lie: truth * random(0.45..1.6) +/- 6, never equal to truth or truth+1.
  Pick: right 52% of the time. It sits instantly when asked, waits 2-5 s.

PERSISTENCE
  DataStore "BluffProfiles_v1", key "b_<UserId>", fields wins, losses, reads,
  hits. pcall everything; wrap in a pcall so Studio without API access still runs.

CLIENT
  Build the entire GUI before looking for remotes, then poll
  ReplicatedStorage:FindFirstChild every 0.5 s and show a top-left status light:
  "CONNECTING..." -> "LIVE", or red "NO SERVER - CHECK SCRIPTS" after 60 s.
  Never block on WaitForChild for the remotes: an empty screen is a bug.
  Panels carry a UIScale that refits to camera.ViewportSize every frame, so a
  390 px phone gets the same layout at about 0.5x. Guard ViewportSize for nil.
  Screens: lobby card (3 rows: theme, status, who, SIT button) | seated card
  (PLAY THE HOUSE, GET UP) | question card at the top | liar pad (truth chip,
  big value, four step buttons, SEND) | reader view (tell feed of 3 lines, then
  two 310 x 196 cards) | reveal bar | timer bar under the question | end card.
  Scriptable seat camera while seated, Custom in the lobby, restored on End.

VERIFY BEFORE YOU REPORT
  Write tools/mock.lua: stub Instance/Enum/Vector3/CFrame/UDim2/Color3/task/
  RunService/game services with __props field assignment, a Signal class with
  Connect/Fire, task.spawn on a coroutine scheduler with schedulerStep(dt), and
  RemoteEvent FireClient that only logs.
  Write tools/mockrun.py (lupa): build the world, tick, run the manager, sit two
  fake players at Table1, drive presses/lies/picks until an End, then run a
  second duel against the house, then load the client and fire every message.
  Required result: both duels reach an end card, tells > 0, reveals > 0, and
  zero errors on both server and client. If anything errors, fix it and rerun.
  Also parse all three files with a Lua parser; a syntax error fails the test.

DO NOT
  Add features I did not ask for. Add configuration modules. Rename anything
  above. Use CollectionService, ViewportFrames, TextChatService, GUI animations
  longer than 0.4 s, or any service not listed. Print anything except one line
  per script at startup.

TOKEN DISCIPLINE
  Do not restate this spec. Do not write a plan or a summary longer than 10
  lines. Do not re-read a file you just wrote. Do not run more than three shell
  commands per fix cycle. One comment line per section, no block comments.
  When done, reply with: the four file paths, the test output line, and nothing
  else.
```

---

## Why each part is in there

- **Exact file names and parents** — the three scripts find each other by name; a rename is a silent failure.
- **Ownership sections** — the usual Claude Code failure is putting GUI code in the server script, which then can't draw.
- **The protocol table** — without it, an agent invents its own event names and the client/server disagree at runtime.
- **"Reject a lie equal to the truth, on the server"** — the one rule that turns a fun game into a free point if it lives only in the UI.
- **"Build the GUI before looking for remotes"** — this is exactly the bug that gave us a blank screen.
- **The verify step** — an agent that can't run the game will otherwise tell you it works. The mock is the only cheap way to prove a duel completes.
- **Token discipline** — no plan, no re-reads, three commands per fix, terse reply. That's where the tokens actually go.
