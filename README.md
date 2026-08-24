# IRONHOLD

A base-building **tycoon-defense hybrid** for Roblox. By day you automate a production
chain; by night the siege comes and your own walls, turrets and aim hold the line.
Bank the profit, prestige, rebuild bigger.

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

## Current state

Scaffolding only. Gameplay systems are built as vertical slices on top of this skeleton;
see the roadmap in the design doc.
