# Setup and checks

Read when: setting up the project, changing tools or their versions, connecting Studio, or a check or tool fails. The rules in [AGENTS.md](../../AGENTS.md) still apply.

## Tools

Tools are pinned in `rokit.toml`: Rojo, Wally, StyLua, Selene, wally-package-types, luau-lsp, Asphalt and Lune. The prerequisites are [Rokit](https://github.com/rojo-rbx/rokit), plus ffmpeg 5 or later once the game has sounds (`winget install Gyan.FFmpeg`) and Blender 4.2 LTS or later once it has Blender models (`winget install BlenderFoundation.Blender`). An editor is optional: VS Code or a fork such as Cursor, with the recommended extensions in `.vscode/extensions.json`, adds autocomplete and inline errors.

```powershell
./scripts/install.ps1
rojo plugin install
rojo serve
```

- `scripts/install.ps1` installs the tools, runs `wally install`, then `wally-package-types` so package types (such as `Signal.Signal<T...>`) are visible to strict code. Run it on a fresh clone and after changing `wally.toml` or `rokit.toml`; never run bare `wally install`. On first run Rokit may ask the user to trust each tool. If PowerShell refuses to run the script because running scripts is disabled, run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once.
- `rojo plugin install` installs the Studio plugin that matches the pinned Rojo. Rerun it whenever Rojo's version in `rokit.toml` changes. To move every tool to its latest release, run `rokit update`, then `./scripts/install.ps1` and `rojo plugin install`.
- `rojo serve` serves `default.project.json` on `localhost:34873`. Connect the Rojo plugin in Studio to it. Once the game has a place, add `"servePlaceIds": [<placeId>]` to `default.project.json`.
- `rojo build` output is code-only, not a replacement for the authored place.
- Rojo 7.7.1 crashes when a synced folder is deleted in one step, such as with `rm -r` (`Rojo crashed!` from `change_processor.rs`, file not found), and Studio then silently stops syncing. Delete synced folders with `./scripts/remove-folder.ps1 <path>`, which removes the files first and then each folder a second apart. If Rojo crashed anyway, start `rojo serve` again and reconnect the plugin.

## Studio

- For editor autocomplete of instances that exist only in the place (Workspace models, lighting), install the [Luau Language Server Companion](https://www.roblox.com/library/10913122509/Luau-Language-Server-Companion) plugin in Studio and click **Connect** on its toolbar, or set `startAutomatically` in the `LuauLSP_Settings` module it creates in TestService. `.vscode/settings.json` already enables `luau-lsp.studioPlugin`. It is editor-only: `check.ps1` never sees those instances, so code still finds them with `WaitFor` or `FindFirstChild` and checks `IsA`.
- In Studio, enable **Game Settings > Security > Enable Studio Access to API Services** (the place must be published). Without it (or in an unpublished place), ProfileStore falls back to in-memory mock data: everything works, but data resets when Play stops, and `DataService` warns once. Live servers always have DataStore access.
- In Play, output shows `[Game] At your service, sir`, `Client controllers ready` and a Packet round trip. `Game` is the placeholder name in `GameConfig.Name` and the `name` in `default.project.json`; rename both for your game. Both Bootstraps set a `Ready` attribute.

## check.ps1

`./scripts/check.ps1` is the one command to run after every change. Fix every error it reports and rerun it until it passes. In order, it:

1. formats `src` and `tests` with StyLua, lints them with Selene (warnings fail too), and checks UI property and prop names (see [ui.md](ui.md));
2. checks that every sound is safe to upload and every Blender model export is current (see [assets.md](assets.md) and [blender.md](blender.md));
3. checks the architecture docs (see [architecture-docs.md](architecture-docs.md));
4. checks that nothing in `assets/` is new or changed since the last upload;
5. regenerates the sourcemap, which also validates the Rojo project and every synced file;
6. runs luau-lsp type and lint analysis; Luau lint warnings fail like type errors;
7. runs the tests in `tests/` with Lune (see Tests).

- Selene downloads its Roblox definitions on its first run, so that run needs internet.
- `luau-lsp.ignoreGlobs` skips workspace diagnostics for tests, tooling, caches, build output and packages. The same folders open as plain text via `files.associations` because the Selene extension lints open buffers without a file path. `check.ps1` still lints `tests/` with Selene.
- `check.ps1` analyzes with the newest Roblox type definitions that the Luau extension (`JohnnyMorganz.luau-lsp`) stored for VS Code or a fork. Without a copy from the last week, it downloads them into the Git-ignored `.cache/`, and keeps using an older copy if the download fails.

## Tests

- `scripts/test.luau` runs every `tests/*.luau` file with Lune, outside Roblox; a file passes when it runs without error, so write plain `assert`s. Run them alone with `lune run scripts/test.luau`.
- Name a test file after the module it covers and require that module by relative path: `require("../src/shared/Utils/RateLimit")`.
- Only pure modules can be tested: no `game`, `script`, Roblox types or packages, in the module or anything it requires. Keep rules worth testing in such modules (see [code-style.md](code-style.md)) and add a test when you add or change one.
- Tests are not type-checked. Behaviour that needs Roblox is still checked with a Play test.

## Agents

- Claude Code reads `CLAUDE.md` and `.claude/settings.json` in VS Code, the desktop app and the CLI alike. Codex reads `AGENTS.md`, and `.codex/rules/` once the user trusts the project.
- Run agents on Windows, not in WSL: the scripts are Windows PowerShell. The Claude desktop app ignores PowerShell profiles, so tools such as Rokit and ffmpeg must be on the user or system `PATH`.
- Codex's default sandbox has no network, so `install.ps1`, `sync-assets.ps1` and the type-definitions download need the user's approval there.
