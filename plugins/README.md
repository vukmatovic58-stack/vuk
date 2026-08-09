# JARVIS Base Framework Installer — Roblox Studio Plugin + No-Plugin Variant

<!-- [[ VERSION: 1.1.1 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Added the plugin-free scaffold script (Plan B) for Store-version Studio that hides the Plugins folder. ]] -->

[STATUS: CODE VERIFIED] — syntax and logic statically verified (luaparse, Luau-safe subset). Plugin execution, instance creation, and runtime behavior are [STATUS: REQUIRES STUDIO TESTING] — test in Studio before shipping.

---

## What this is

A single-file **Roblox Studio plugin** that, with one click, scaffolds the complete secure, modular JARVIS base framework into the place you have open in Studio. No copy-pasting hundreds of lines — the plugin writes every script for you, and it never touches anything that already exists (safe mode is the default).

## Install

1. Copy `JARVIS_Framework_Installer.lua` into your Studio Plugins folder:
   - **Windows:** `%LOCALAPPDATA%\Roblox\Plugins\` (create the folder if missing)
   - **macOS:** `~/Library/Application Support/Roblox/Plugins/` (create the folder if missing)
2. Fully restart Roblox Studio.
3. Open your place.
4. In the **Plugins** tab you'll see the **JARVIS** toolbar with two buttons:
   - **Install Base Framework** — scaffolds everything (safe mode: skips anything that already exists)
   - **Overwrite: OFF** — toggle to replace existing framework scripts on the next install (OFF by default; toggle to ON only when you deliberately want to re-scaffold)

A dock console on the right side of Studio logs every action (CREATED / SKIP / WARN). Created items are selected in the Explorer so you can review them.

> Manual alternative: open a Plugin script in Studio (Plugins tab → Plugins → Create new plugin), paste the whole file, save. Same result.

## Plan B — No plugin required (use this if the Plugins tab/folder is hidden — e.g. Microsoft Store Studio)

The plugin system is only a delivery mechanism. The same framework payload ships in
`JARVIS_Scaffold_Script.lua` — a plain Script you run once inside your game, then delete:

1. In Studio, open your place → in the Explorer, right-click **ServerScriptService → Insert Object → Script**.
2. Double-click the new Script → select all (**Ctrl+A**) → paste the entire contents of `JARVIS_Scaffold_Script.lua` (**Ctrl+A → Ctrl+C** in Notepad, then **Ctrl+V** in Studio) → **Ctrl+S**.
3. Press **Play** (▶) → watch the **Output** window for `[JARVIS] DONE: ...`.
4. Press **Stop** (⏹) → right-click the Script you pasted into → **Delete** (it already did its job).
5. The full framework now exists in your game — same result as the plugin, zero plugin system involved.

Safety is identical: it never overwrites existing files (set `OVERWRITE = true` at the top only if you deliberately want to re-scaffold).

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
