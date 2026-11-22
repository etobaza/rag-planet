# Project — agent instructions

Roblox game project: strict Luau synced into Studio by Rojo, with packages from Wally. This file always applies. Detailed rules live in guides under `docs/agents/`. They are part of these instructions, not background reading: read every guide that matches your task before you plan or edit.

## Rules that always apply

1. Explicit user instructions take precedence over this file and the guides.
2. Read the matching guides (see Guides) before planning or editing. If several match, read all of them; if unsure whether one applies, read it. Read a guide again when the task moves into its area, rather than working from memory.
3. Run `./scripts/check.ps1` after every change and fix everything it reports until it passes. Never hand off code that fails it, and never weaken a check to make it pass.
4. Start every Luau file with `--!strict`. Do not add comments to code; Luau directives and deliberate lint suppressions are allowed.
5. Never edit generated files: `Packages/`, `ServerPackages/`, `build/`, `sourcemap.json`, `src/shared/Assets/`, Blender exports (`blender/*/Exports/`, `assets/models/`), `blender/models.lock.json` and `asphalt.lock.toml`.
6. The server decides outcomes. Validate every client request on the server, rate limit every packet the client can send, and keep controllers and client components to input and presentation.
7. Code lives on disk. Read, search and edit it with file tools; Rojo overwrites Studio's copies of synced scripts, so never read or edit them through Studio MCP.
8. Build all UI in code with Vide, as screens under `UIController` (see [ui.md](docs/agents/ui.md)). Never author game UI in StarterGui.
9. Keep the project game-agnostic: no genre-specific systems, assets or design decisions unless the user asks. Ask before making material design decisions.
10. Never hardcode asset IDs; read them from the generated modules in `ReplicatedStorage.Assets`. Never make or upload an asset that breaks the moderation rules in [assets.md](docs/agents/assets.md). Upload only with `./scripts/sync-assets.ps1`, and never read or edit `.env`.
11. Use Blender only when the user names it. Never publish a model to Roblox or bring it into Studio unless the user explicitly asks.
12. Do not add packages that duplicate existing ones (no Comm, Net, TypedRemote, ReplicaService, Janitor, Knit, React, Roact or Fusion) without the user's agreement.
13. Keep every doc you write or change compressed, to save tokens: only what the code and other docs do not already say, links instead of repetition, short bullets and tables over prose, and under 150 lines per file. Split a file by topic rather than drop facts.
14. Write every script and test (PowerShell, Python, Lune) for speed from the start, aiming for under 5 seconds a run: skip unchanged work, avoid needless process spawns and network calls, and run independent steps in parallel. For work that is slow by nature (Blender, ffmpeg, uploads), cut everything around it. When you see a significant speedup in a script or test you touch or run, make it, without dropping anything it checks.
15. Never attribute work to an AI in Git: no `Co-Authored-By` lines, "Generated with" footers or agent names in commits or pull requests. The `.githooks/commit-msg` hook that `install.ps1` enables strips any that slip into a commit.

## Guides

| When the task involves                                                                                 | Read                                                                                                         |
| ------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| Setup, tool versions, connecting Studio, or a failing check or tool                                    | [setup.md](docs/agents/setup.md)                                                                             |
| Writing or changing any Luau code                                                                      | [code-style.md](docs/agents/code-style.md)                                                                   |
| A service or controller: adding, changing, splitting or wiring it, `Registry.luau` or `Lifecycle.luau` | [systems.md](docs/agents/systems.md)                                                                         |
| Screens, HUD, popups or any other UI                                                                   | [ui.md](docs/agents/ui.md), plus [ui-examples.md](docs/agents/ui-examples.md) when writing a new screen      |
| Behaviour on tagged instances, or `EditorOnly` content                                                 | [components.md](docs/agents/components.md)                                                                   |
| Packets, or anything sent between client and server                                                    | [networking.md](docs/agents/networking.md)                                                                   |
| Reading, changing, saving or showing player data; per-player setup or cleanup                          | [player-data.md](docs/agents/player-data.md)                                                                 |
| Developer products, game passes or paid rewards                                                        | [purchases.md](docs/agents/purchases.md)                                                                     |
| Using a package, or adding, removing or updating one                                                   | [packages.md](docs/agents/packages.md)                                                                       |
| Images, sounds, models or any upload                                                                   | [assets.md](docs/agents/assets.md)                                                                           |
| Blender, only when the user names it                                                                   | [blender.md](docs/agents/blender.md), plus optional [procedural-models.md](docs/agents/procedural-models.md) |
| A game system beyond the framework                                                                     | [ARCHITECTURE.md](ARCHITECTURE.md), then only the area docs it touches                                       |
| Adding a feature area or changing what an area doc records                                             | [architecture-docs.md](docs/agents/architecture-docs.md)                                                     |

Most changes match several rows. A new shop, for example, needs code-style, systems, networking, player-data and ui.

## Workflow

1. Read the matching guides and, for game systems, `ARCHITECTURE.md` and the area docs it points to.
2. Read the code you will change and follow its existing patterns.
3. Make the change, kept to what the user asked for.
4. Run `./scripts/check.ps1` until it passes.
5. Update the area docs in the same change when you changed something they record.
6. Run a Play test through Studio MCP only when runtime behaviour matters.
7. Report what changed, whether the check passed, and anything you could not verify.

## Project at a glance

- **Systems:** services (server) own state, validation and game rules; controllers (client) own input, camera, UI and presentation. Each is a table with a `Name` and optional `Init`, `Start` and `Destroy`, listed in its side's `Registry.luau` and run by `src/shared/Lifecycle.luau`. Systems reach each other through the registry, never by requiring each other.
- **Networking:** Packet carries actions and events, all defined in `src/shared/Packets.luau`. Replica carries player state.
- **Player data:** only `DataService` touches ProfileStore; clients read data through `DataController`.
- **UI:** Vide code. One `UIController` mounts every screen in `UIController/Screens` into its own ScreenGui and owns which are open. Screens are built from its `Theme` and `Widgets`.
- **Components:** tag-driven behaviour, loaded by `ComponentService` and `ComponentController`.
- **Assets:** Asphalt uploads `assets/` and generates ID modules in `src/shared/Assets`.
- **Placeholder name:** `Game`, in `GameConfig.Name` and the `name` in `default.project.json`; rename both for your game.

## Code essentials

The full conventions are in [code-style.md](docs/agents/code-style.md); these are the ones every change touches.

- PascalCase for files, modules, types, public functions, fields and signals, packets, tags and attributes. camelCase for locals, `_camelCase` for private fields, and a `_` prefix for unused parameters.
- Services end in `Service` and controllers in `Controller`, and each `Name` matches its file.
- Format with StyLua (tabs, 110 columns, double quotes). Selene and luau-lsp warnings fail the check like errors.
- Tunable constants go in `src/shared/Config` as frozen tables, or in server modules if clients must not see them. Helpers shared by several systems go in `src/shared/Utils` or `src/server/Utils`.

## Layout

| Files                                  | Studio destination                   | Contents                                                                                                     |
| -------------------------------------- | ------------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| `src/server`                           | `ServerScriptService`                | `Bootstrap.server.luau`, `Registry.luau`, `Services/`, `Data/`, `Utils/`, `Components/` (create when needed) |
| `src/client`                           | `StarterPlayer.StarterPlayerScripts` | `Bootstrap.client.luau`, `Registry.luau`, `Controllers/`, `Components/`                                      |
| `src/shared`                           | `ReplicatedStorage`                  | `Lifecycle`, `Packets`, `Config/`, `Utils/`, `Assets/` (generated by Asphalt)                                |
| `tests`                                | Not synced; run by Lune              | Tests for pure modules, run by `check.ps1`                                                                   |
| `assets`                               | Not synced; Asphalt uploads it       | Images, sounds and published models                                                                          |
| `blender`                              | Not synced                           | Blender masters and their stored `Exports/`                                                                  |
| `ARCHITECTURE.md`, `docs/architecture` | Not synced                           | Docs for the game's own systems                                                                              |
| `docs/agents`                          | Not synced                           | The guides listed above                                                                                      |
| `Packages`                             | `ReplicatedStorage.Packages`         | Generated Wally dependencies                                                                                 |
| `ServerPackages`                       | `ServerScriptService.ServerPackages` | Generated server-only Wally dependencies                                                                     |

- Edit code on disk; Rojo syncs it. Code lives directly in the service roots, with no Client/Server/Shared wrapper folders.
- Rojo owns mapped folders. Unknown children at service roots are preserved. Workspace, lighting and other art are edited and saved in Studio, not on disk; UI is code.
- Server-only code (secrets, rules, data) belongs in `src/server`. Everything in `src/shared` is visible to clients.

## Working with tools

- Use Studio MCP only for what lives only in the place (Workspace, lighting), for UI previews and for Play tests. Keep its queries narrow: scope tree searches to a path and a small depth, inspect instances rather than taking screenshots, and take screenshots only to check something visual.
- Rely on `./scripts/check.ps1` for code correctness; run a Play test only when runtime behaviour matters.
- The scripts are PowerShell. From a POSIX shell such as Git Bash, run them with `powershell -NoProfile -File scripts/<name>.ps1`.
- Delete a synced folder only with `./scripts/remove-folder.ps1 <path>`. Deleting it in one step (`rm -r`) crashes `rojo serve`, and Studio silently stops syncing.

## Setup

```powershell
./scripts/install.ps1
rojo plugin install
rojo serve
```

Rerun `./scripts/install.ps1` after changing `wally.toml` or `rokit.toml`; never run bare `wally install`. Prerequisites, Studio settings and what `check.ps1` runs are in [setup.md](docs/agents/setup.md).
