# IRONHOLD

A base-building **tycoon-defense hybrid** for Roblox. By day you automate a production
chain; by night the siege comes and your own walls, turrets and aim hold the line.
Bank the profit, prestige, rebuild bigger.

- **Game idea / pitch:** [`docs/GAME_IDEA.md`](docs/GAME_IDEA.md)
- **Design & engineering document:** [`docs/DESIGN.md`](docs/DESIGN.md)
- **Studio installer plugin:** [`plugin/IronholdBuilder.plugin.lua`](plugin/IronholdBuilder.plugin.lua)

---

## Installing the plugin (one-time, ~60 seconds)

A Roblox **plugin** is required here, not a normal in-place Script: writing the `Source`
property of a `Script`/`LocalScript`/`ModuleScript` is gated to the `PluginOrOpenCloud`
capability, so only a plugin (or Open Cloud) can generate script files for you.

1. Open your place in **Roblox Studio**.
2. Insert a new **Script** into `ServerStorage` and rename it `IronholdBuilder`.
3. Copy the entire contents of `plugin/IronholdBuilder.plugin.lua` into it.
4. With that script selected in the **Explorer**, open Studio's **Plugins** menu and choose
   **Save as Local Plugin**, then click **Save**.
5. **Delete the original script from `ServerStorage`** and work from the installed plugin.
   (Leaving both around means edits can land on the wrong copy.)
6. An **Ironhold** section now appears in the **Plugins** tab with three buttons.

## Using the plugin

| Button | What it does |
| --- | --- |
| **Install Scaffold** | Creates the container tree, remote events, config module, shared security modules and bootstrap stubs described in the design doc. |
| **Remove Scaffold** | Removes *only* instances this plugin created (verified by the `IronholdScaffold` attribute). Never touches your own content. |
| **Open GameConfig** | Opens the content/tuning module in the Script Editor. |

The install is **idempotent** — running it twice will not create a duplicate tree — and it is
**undoable** via `Ctrl+Z` (the plugin records through `ChangeHistoryService`).

## Slice 1 — plots, placement, economy

A second plugin, [`plugin/IronholdSlice1.plugin.lua`](plugin/IronholdSlice1.plugin.lua), adds the
first playable slice on top of the scaffold. Install it the same way (paste into a Script →
**Save as Local Plugin**), then click **Install Slice 1**.

| Button | What it does |
| --- | --- |
| **Install Slice 1** | Adds `Grid`, `EconomyService`, `PlotService`, `BuildingService`, `RemoteGate`, `HudController`, `BuildController`, and replaces both bootstrap stubs. |
| **Remove Slice 1** | Removes the slice 1 scripts. |

It refuses to run if the base scaffold is missing, and it only overwrites scripts that carry the
`IronholdScaffoldScript` attribute — your own scripts are never touched.

Expected Output after installing and pressing Play:

```
[Ironhold] ServerBootstrap online | slice 1 | schema v1 | debug=false
[Ironhold] <YourName> joined: plot assigned, 150 starting coins.
[Ironhold] ClientBootstrap online | slice 1 | schema v1
```

## Slice 2 — production loop

[`plugin/IronholdSlice2.plugin.lua`](plugin/IronholdSlice2.plugin.lua) makes the economy actually run.
Install it the same way, then click **Install Slice 2**. Requires Slice 1.

Adds `Shared/Progression` (every growth formula in one pure, testable module) and
`ProductionService`; replaces `BuildingService`, `ServerBootstrap` and `HudController`.

- Miner produces Ore, Conveyor adds +2% plot output each (capped +50%), Refinery turns Ore into
  Ingots, Forge turns Ingots into Coins.
- Conversion is **supply-limited**: output is scaled by the share of demand the stored resource
  actually covered, so a chain cannot create value from nothing.
- Production ticks at 1 Hz, not per frame, so cost stays flat as the base grows.

## Slice 3 — the siege

[`plugin/IronholdSlice3.plugin.lua`](plugin/IronholdSlice3.plugin.lua) adds waves, enemies, Core health
and combat. Install the same way, then click **Install Slice 3**. Requires Slice 2.

- **Day / Siege / Settle** state machine per player; the client cannot request a transition.
- Enemies are server-moved anchored parts. Their health lives in a server module, not in an
  attribute a client could write.
- Enemies attack whatever blocks them, so **Walls are worth building**.
- Turrets fire server-side. Players click an enemy; the client sends only the enemy uid and the
  clicked position.
- **The client's timestamp is ignored** — a client clock cannot be compared to the server clock,
  so hit abuse is limited by a server-side per-target rate limit instead.
- Core at 0 HP: the siege is lost and 25% of coins burn.

## Current state

- ✅ Scaffold: containers, remotes, config, shared security modules
- ✅ Slice 1: plots, placement, upgrades, refunds, economy, HUD
- ✅ Slice 2: production loop (mine, refine, forge, income)
- ✅ Slice 3: siege — waves, enemies, Core HP, turret and player combat
- ⬜ Slice 4: persistence, session lock, offline earnings

Progression is **not persisted yet** — coins and buildings reset when the server closes. That is
Slice 4.
