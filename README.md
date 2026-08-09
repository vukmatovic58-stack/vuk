# vuk — JARVIS Roblox Development Workspace

<!-- [[ VERSION: 1.1.0 | DATE: 2026-08-09 | AUTHOR: JARVIS | CHANGELOG: Added plugin installer, protocol, and game concepts documentation. ]] -->

A production-grade Roblox development workspace operated under the **JARVIS Elite Development Protocol**
(authoritative copy: [`docs/JARVIS_PROTOCOL.md`](docs/JARVIS_PROTOCOL.md)).

## Contents

| Path | What it is |
|---|---|
| [`docs/JARVIS_PROTOCOL.md`](docs/JARVIS_PROTOCOL.md) | Canonical operating protocol: security, architecture, performance, testing standards |
| [`docs/GAME_CONCEPTS.md`](docs/GAME_CONCEPTS.md) | Three original game concepts (Tidecaller / Hearthbound / Orbital Dash) with market audit |
| [`plugins/JARVIS_Framework_Installer.lua`](plugins/JARVIS_Framework_Installer.lua) | Roblox Studio plugin — one click scaffolds the secure base framework into any place |
| [`plugins/README.md`](plugins/README.md) | Plugin install guide, what it creates, test checklist |

## Quick start

1. Open `plugins/README.md` and install the plugin into Roblox Studio (copy `JARVIS_Framework_Installer.lua` to `%LOCALAPPDATA%\Roblox\Plugins\` on Windows).
2. Restart Studio, open your place, click **Plugins → JARVIS → Install Base Framework**.
3. Every script is created for you with version headers and verification status tags.
4. Selected concept: **Tidecaller** (see `docs/GAME_CONCEPTS.md`) — gameplay systems are built on top of the base framework.
