# IRONHOLD

A base-building **tycoon-defense hybrid** for Roblox. By day you automate a production
chain; by night the siege comes and your walls, turrets and aim hold the line. Bank the
profit, prestige, rebuild bigger.

| Document | What it covers |
| --- | --- |
| [`docs/GAME_IDEA.md`](docs/GAME_IDEA.md) | The pitch: concept, loop, progression, risks |
| [`docs/DESIGN.md`](docs/DESIGN.md) | Engineering: architecture, security model, data, test plan |

---

## Install the plugin

**[`plugin/Ironhold.plugin.lua`](plugin/Ironhold.plugin.lua)** — 475 lines, the Studio plugin
itself. A dockable panel in the style of Lemonade: open it from the Plugins tab and click
**Install IRONHOLD**. It creates the folder structure, the five RemoteEvents, and empty
`Server` / `Client` script stubs. Game logic goes in those stubs later.

[`plugin/IronholdGame.plugin.lua`](plugin/IronholdGame.plugin.lua) is the earlier all-in-one
build that also embeds a playable tycoon-defense game, if you want that instead.

## Tests

Both builds are executed against a mock Roblox runtime, not just read:

```
python3 tools/test_plugin.py    # 43 assertions - panel, toolbar, install, remove, safety
python3 tools/test_server.py    # 46 assertions - placement, economy, waves, combat, teardown
```

## Install the whole game (one plugin)

**[`plugin/IronholdAll.plugin.lua`](plugin/IronholdAll.plugin.lua)** installs everything —
plots, placement, economy, production, the siege, persistence, prestige, daily rewards,
trading and monetization.

A Roblox **plugin** is required: writing the `Source` property of a Script needs the
`PluginOrOpenCloud` capability, so only a plugin can generate script files.

1. Open your place in **Roblox Studio**.
2. Insert a new **Script** into `ServerStorage`, rename it `IronholdAll`.
3. Paste the entire contents of `plugin/IronholdAll.plugin.lua` into it.
4. With it selected in the **Explorer**: **Plugins** menu → **Save as Local Plugin** → **Save**.
5. **Delete the original script from `ServerStorage`** and work from the installed plugin.
6. Click **Install Everything** in the new **Ironhold** toolbar section.

Expected Output:

```
[Ironhold] Installed (build 1): 14 folders, 14 remotes, 24 scripts created, 0 updated.
[Ironhold] ServerBootstrap online | full game | schema v1 | debug=false | monetization=false | trading=false
[Ironhold] <YourName> joined (read-only).
```

The install is **undoable** (`Ctrl+Z`) and only ever touches instances carrying the
`IronholdScaffold` attribute, so your own content is never modified.

### Make it a permanent one-click plugin (like RoPilot or Lemon)

The paste above happens **once**. Turning it into a Toolbox plugin means you never paste
again, in any place, on any machine signed into your account:

1. With the plugin script selected in `ServerStorage`, open **Plugins → Publish as Plugin**.
2. Give it a name (`IRONHOLD`), a description, optionally a 512×512 thumbnail.
3. Click **Submit**. It now appears in your **Toolbox → Inventory / Creations** tabs.
4. From then on: Toolbox → click the plugin → install. It loads with an **IRONHOLD** section
   in the Plugins tab and a dockable side panel with **Install IRONHOLD** / **Remove IRONHOLD**.

There is no Open Cloud API for uploading plugins — Roblox only supports publishing them from
Studio with your own account, so this one step cannot be automated from outside.

### Before saving works

The place must be **published**, and in Studio enable
**Game Settings → Security → Enable Studio Access to API Services**.
Until then the game plays normally but every player joins **read-only** and nothing is
saved — that is deliberate: a failed load never overwrites stored data.

### Faster testing

`Waves.DaySeconds` defaults to 150. Set it to `15` in
`ReplicatedStorage/Ironhold/Config/GameConfig` to cycle day/siege quickly.

---

## Repository layout

```
src/shared/    Validators, RateLimiter, Grid, Progression, GameConfig
src/server/    13 authoritative services + ServerBootstrap
src/client/    HudController, BuildController, SiegeController, ClientBootstrap
tools/         build_plugin.py — generates the installer from src/
plugin/        IronholdAll.plugin.lua (generated) + the older per-slice installers
docs/          GAME_IDEA.md, DESIGN.md
```

`plugin/IronholdAll.plugin.lua` is **generated**. Edit files in `src/`, then run:

```
python3 tools/build_plugin.py
```

The older `IronholdBuilder` / `IronholdSlice1..3` plugins are kept for reference; the
all-in-one installer supersedes them.

---

## Feature status

| System | State |
| --- | --- |
| Plots, placement, upgrades, refunds | ✅ implemented |
| Production (mine → refine → forge) | ✅ implemented |
| Siege: waves, enemies, Core HP, turrets, player shooting | ✅ implemented |
| Persistence, session lock, offline earnings | ✅ implemented — needs a published place |
| Prestige | ✅ implemented |
| Daily rewards with streak | ✅ implemented |
| Trading (coins) | ✅ implemented, **kill-switched off** by default |
| Monetization | ✅ implemented, **off** until product ids are set |

Trading is off via `Flags.TradingEnabled`. Monetization refuses to grant anything while a
product id is `0`, so a half-configured game cannot hand out free rewards.

### Known gaps

- No item inventory yet, so trades move coins only.
- Building layouts persist; cosmetics and settings do not.
- Nothing has been run in Roblox Studio. See the verification note below.

---

## Verification

- Every module parses with a real Lua parser; the generated plugin parses as a whole.
- **188 cross-module calls** were statically resolved against the definitions they target —
  this is what caught a call to a method that did not exist.
- The three dependency-free modules (`Progression`, `Validators`, `RateLimiter`) were
  **executed** in a Lua 5.5 runtime: 25 assertions on cost curves, NaN/inf rejection,
  rate-limit windows and config values.

None of it has run in Roblox Studio. Treat the Output window as the real test.
