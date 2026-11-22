# Code style

Read when: writing or changing any Luau code. The rules in [AGENTS.md](../../AGENTS.md) still apply.

## Formatting and linting

- Do not add comments to code. Luau directives such as `--!strict` and deliberate lint suppressions are allowed.
- Keep `--!strict` at the top of every Luau file. `./scripts/check.ps1` runs both checkers at their strictest, and Luau lint warnings fail like type errors.
- Format with StyLua (tabs, 110 columns, double quotes).
- Lint with Selene and fix what it reports in the code; warnings fail too, and `high_cyclomatic_complexity` is on, so split overly branchy functions. If a lint is wrong for the whole project, change its level in `selene.toml`; if it is wrong for one spot, a deliberate `-- selene: allow(lint)` or `--!nolint LintName` there is fine. Fix real problems rather than suppressing them. `selene.toml` excludes packages and generated code.

## Naming

| Thing | Convention | Example |
| --- | --- | --- |
| Files, modules, folders | PascalCase, matching the returned table | `PurchaseService.luau`, `RateLimit.luau` |
| Services and controllers | PascalCase ending in `Service` or `Controller`; `Name` matches the file | `DataService`, `UIController` |
| Types | PascalCase; export shared ones with `export type` | `PlayerData.Data`, `Types.Screen` |
| Public functions, methods, fields and signals | PascalCase | `DataService:GetData`, `DataService.PlayerLoaded` |
| Private fields | `_camelCase` | `self._trove` |
| Local variables and local functions | camelCase | `local activeSessions`, `local function refresh()` |
| Constants | camelCase locals, or PascalCase keys in a frozen `Config` table | `local maxReceipts = 100`, `GameConfig.Name` |
| Unused parameters | `_` prefix | `_self`, `_player` |
| Packets | PascalCase verb or event name | `Buy`, `RoundStarted` |
| Tags and attributes | PascalCase | `Spinner`, `SpinSpeed`, `Ready` |
| Services and packages | Local named after the service or package | `local Players = game:GetService("Players")`, `local Trove = require(...Trove)` |

- Name things for what they are, not how they are used: `Catalog`, not `ShopHelper`.
- Avoid abbreviations except universally understood ones (`id`, `ui`, `dt`).
- Booleans read as questions: `isOpen`, `hasLoaded`, `StartsOpen`.

## Where code goes

- Server-only code (secrets, rules, data) belongs in `src/server`. Everything in `src/shared` is visible to clients.
- Put tunable constants in `src/shared/Config` as frozen tables, or in server modules if clients must not see them.
- Put pure logic in plain modules (such as `src/server/Data`) with no service dependencies, and cover it with a test in `tests/` (see [setup.md](setup.md)).
- Keep `src/shared` tidy: its root holds only the framework (`Lifecycle`, `Packets`) and folders. Reusable, game-agnostic helpers used by more than one system go in `src/shared/Utils` (such as `Utils/RateLimit`), one module per helper. Server-only helpers go in `src/server/Utils`. Helpers used by a single system stay inside that system's folder.
