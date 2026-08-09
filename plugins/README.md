# JARVIS Roblox Studio Tools — Installer Plugin, Live Demo Plugin, No-Plugin Variant

<!-- [[ VERSION: 1.2.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Added JARVIS_Live_Demo.lua (dock window: file browser, live typewriter viewer, one-click install, console). Documented the official install method: Plugins menu -> Save as Local Plugin. ]] -->

[STATUS: CODE VERIFIED] — syntax and logic statically verified (luaparse, Luau-safe subset). Plugin execution, instance creation, and runtime behavior are [STATUS: REQUIRES STUDIO TESTING] — test in Studio before shipping.

---

## What's in this folder

| File | What it is |
|---|---|
| `JARVIS_Framework_Installer.lua` | One-click toolbar plugin: scaffolds the full base framework into the open place (safe mode). |
| `JARVIS_Live_Demo.lua` | **NEW** — dock-window plugin: browse every framework file, watch JARVIS "type" the code live (typewriter demo), one-click Install + console log. |
| `JARVIS_Scaffold_Script.lua` | No-plugin fallback: paste into a plain Script in your game, run once, delete. Same result, no plugin system. |

## ✅ Official install (works on EVERY Studio version — including Microsoft Store builds)

This is the method Roblox documents in the official creator docs [1](https://create.roblox.com/docs/studio/plugins), and it bypasses all plugin-folder problems — Studio writes the plugin into its own correct local storage:

1. In Studio, open your place → **Explorer**: right-click **ServerStorage → Insert Object → Script**.
2. Open that Script → **Ctrl+A** → paste the ENTIRE contents of the plugin file → **Ctrl+S**.
3. **Select the Script in the Explorer** (single click so it's highlighted).
4. Top **menu bar → Plugins → "Save as Local Plugin"** → click **Save**.
5. **Delete the original Script** from ServerStorage (right-click → Delete) — the docs explicitly warn to do this.
6. The plugin now loads from Studio's own local plugin storage and appears in the **Plugins tab** ribbon (JARVIS section) immediately.

> This works even when the Plugins folder is hidden (Microsoft Store build) because Studio handles the path itself. If you don't see "Save as Local Plugin" in the Plugins menu, make sure the Script is **selected in the Explorer** first.

## Alternative install — the Plugins folder

1. Copy the `.lua` file to `%LOCALAPPDATA%\Roblox\Plugins` (Windows) or `~/Library/Application Support/Roblox/Plugins` (macOS) — create the folder if missing.
2. Fully restart Studio (check Task Manager for a lingering Roblox Studio process).
3. Plugins tab → JARVIS toolbar appears.

## Plan B — No plugin required (scaffold only)

1. Right-click **ServerScriptService → Insert Object → Script**, paste the contents of `JARVIS_Scaffold_Script.lua`, save.
2. Press **Play** → Output shows `[JARVIS] DONE: ...` → **Stop** → delete the Script.
3. Framework exists in your game. (The Live Demo *window* is plugin-only — use the official install above for that one.)

## JARVIS Live Demo — what you get

Open it via **Plugins tab → JARVIS → Live Demo**. A dock window opens showing:

- **File browser** (left): all 12 framework files + an overview.
- **Live typewriter viewer** (center): select a file and watch JARVIS "type" the code into the window, like a live demo. Play/Pause + speed (0.5x–4x).
- **Install Framework** button: scaffolds everything into your place, with **undo support (Ctrl+Z)** and a **Safe Mode / Overwrite** toggle.
- **Console** (bottom): live log of every CREATED / SKIP / WARN line.

## What gets created

```
ReplicatedStorage
├── Remotes                 RemoteEvents: RequestData, PlayerDataLoaded, Notify, GameAction
├── Shared
│   ├── Validation          typeof()/NaN/Infinity/range helpers (protocol 4.3)
│   └── Loc                 i18n tables (en + sr demo) — no hardcoded strings (protocol 14.2)
├── Config
│   └── GameConfig          centralized config: security, budgets, gameplay values (protocol 8/9)
└── Assets                  (empty — drop your models/audio here)

ServerScriptService
├── Services
│   ├── BaseService         service singleton base class
│   ├── SecurityService     token-bucket rate limits, arg validation, distance checks (4.3)
│   ├── DataService         UpdateAsync saves, session locks, retries, autosave, BindToClose (6)
│   └── GameService         TEMPLATE service: validated remote pattern + demo Claim reward
├── Systems                 (empty — future gameplay systems live here)
└── ServerBootstrap         ordered service init (Security → Data → Game)

StarterPlayer → StarterPlayerScripts
├── Controllers
│   ├── UIController        localized toast notifications, tweened, auto-cleanup
│   ├── InputController     ContextActionService bindings (Keyboard H / Gamepad Y) (protocol 18)
│   └── GameController      data display + Claim action sender (client sends names, never amounts)
└── ClientBootstrap         loads controllers with streaming-safe waits (7.1)

StarterGui → UI → Main       responsive HUD shell: top bar, currency label, Claim button (≥44px touch target)
```

### Built-in demo (proves the whole pipeline)

1. Play the game. The client fires `RequestData` → server replies with your saved data → the top bar shows your **Coral** balance.
2. Click **Claim Reward** (or it works with keyboard/gamepad via the InputController pattern). The client sends only the action *name*. The server validates it (`typeof`, allowlist, token-bucket rate limit, 5s cooldown), awards **+5 Coral** (server-determined), and fires a localized toast back.
3. Press **H** (keyboard) or **Y** (gamepad) to toggle the top bar.

## Post-install steps (required for the data layer)

1. **Enable Studio API access:** File → Game Settings → **Security** → enable *Enable Studio Access to API Services*. Without this, DataStores silently fail in Studio.
2. **DataStores require a real place:** publish the place (File → Publish to Roblox) for DataStores to persist across sessions. In Studio, data is stored under the Studio test scope.
3. **Multiplayer test:** Studio **Test** tab → run with *Clients and Server* (at least 2 clients) to exercise concurrency, respawn, and leave-mid-save.

## Test checklist (protocol §19)

- [ ] Normal: claim reward, watch toast + balance update
- [ ] Invalid: fire `GameAction` with a non-string / wrong action name (F9 console or a temp script) → silently dropped
- [ ] Spam: fire `GameAction` as fast as possible → rate-limited, no reward spam; sustained abuse escalates: flag table → temporary mute → soft kick (protocol §4.3)
- [ ] Multiplayer: 2+ clients claim simultaneously → both get their own cooldown/balance
- [ ] Disconnect: leave mid-save → autosave/BindToClose persists, no data loss
- [ ] Respawn: character dies/respawns → HUD persists (`ResetOnSpawn = false`)
- [ ] Latency: Studio → Settings → Network emulation (250ms+) → behavior stays correct (server-authoritative)
- [ ] Exploit simulation: FireServer with altered payloads (wrong types, NaN, negative numbers) → all rejected
- [ ] Edge cases: brand-new player (defaults), player with corrupted data (defaults + merge), 2 servers on the same player (session lock)

## Extending into Tidecaller

The base framework is genre-agnostic with Tidecaller-ready defaults (currency "Coral", data template, localized strings). To build the real game:

1. **GameConfig** — add species tables, biome config, economy values (never hardcode).
2. **Services/Systems** — new `ModuleScript` services following the `BaseService` + GameService validation shape.
3. **Remotes** — add named RemoteEvents in `ReplicatedStorage/Remotes` (server→client and client→server), each with a validator in the owning service.
4. **Loc** — every user-facing string lives here (protocol 14.2).
5. **DataService** — bump `SchemaVersion` + add a migration branch in `mergeDefaults` when the save schema changes (protocol 6.1).

## FAQ

- **It says "SKIP (exists)" — is something broken?** No. The plugin preserves existing systems by design (protocol §2.1/§21). Delete the conflicting instance and re-run to recreate it.
- **The dock console didn't appear.** It fell back to the Output window — check Studio's View → Output. (Dock widgets can be disabled in some Studio versions.)
- **Do I need to re-run the plugin after edits?** No — it only creates files; after that you edit them in Studio like any other script.
