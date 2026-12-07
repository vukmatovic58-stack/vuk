# Echo Sculptor — install guide (4 small files)

The old 93 KB bundle is gone. The game is now four files, biggest one is **54 KB**.

| Paste | File | Size | What it does |
|---|---|---|---|
| 1 | `1_EchoWorld.json` | 26 KB | Builds the pitch-black arena, the shop terminal, the lobby and the Watcher |
| 2 | `2_EchoManager.json` | 54 KB | Runs rounds, beacon, shop, noise, ghosts, the Watcher's body, round lighting |
| 3 | `3_EchoClient.json` | 47 KB | HUD, tutorial, shop panel, controls, spectating |
| 4 | `4_EchoEffects.json` | 37 KB | Invisible sonar reveal, clap waves, footprints, heartbeat, **body animation** |

Paste them **in order** — 1, 2, 3, 4 — clicking **Build into Game** after each one.

---

## Steps (Arena Builder plugin)

1. **Plugins** tab → **Arena Builder**.
2. Click inside the text box → **Ctrl+A** → **Delete**.
3. Open `1_EchoWorld.json`, **Ctrl+A**, **Ctrl+C**, **Ctrl+V** into the box.
4. Click **Build into Game** → it says *Created 1*.
5. Repeat 2–4 for `2_EchoManager.json`, then `3_EchoClient.json`, then `4_EchoEffects.json`.

When you are done, Explorer should show:

```
ServerScriptService
 ├─ EchoWorld        (Script)
 └─ EchoManager      (Script)
StarterPlayer
 └─ StarterPlayerScripts
     ├─ EchoClient   (LocalScript)
     └─ EchoEffects  (LocalScript)
```

Press **Play**.

---

## If the plugin box is still slow

Skip the plugin and paste the raw Lua instead. The readable sources are in the `scripts/` folder
(`EchoWorld.lua`, `EchoManager.lua`, `EchoClient.lua`, `EchoEffects.lua`) and they wrap normally,
so they copy easily.

1. `ServerScriptService` → **+** → **Script** → rename it `EchoWorld` → open it → **Ctrl+A** → paste `EchoWorld.lua`.
2. Same for `EchoManager` (Script in ServerScriptService).
3. `StarterPlayerScripts` → **+** → **LocalScript** → `EchoClient` → paste.
4. `StarterPlayerScripts` → **+** → **LocalScript** → `EchoEffects` → paste.

Names must match exactly — they talk to each other by name.

---

## Checks

- After building, the Output window should print `[EchoWorld] lobby, arena and watcher built.`
- If you see *"EchoWorld did not build the map"*, paste `1_EchoWorld.json` first and rebuild.
- Everything else (remotes, folders) is created automatically at runtime.
