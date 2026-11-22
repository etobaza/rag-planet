# Architecture docs

Read when: adding a game system or feature area, or changing something an area doc records. The rules in [AGENTS.md](../../AGENTS.md) still apply.

[ARCHITECTURE.md](../../ARCHITECTURE.md) indexes the systems the game adds on top of this framework, with one doc per area in `docs/architecture`. AGENTS.md and its guides stay the reference for the framework itself.

- Before changing a system, read the index, then only the area docs your change touches, not all of them.
- An area doc records only what the code cannot show: what the area owns, what lives outside the code (Studio instances, tags, attributes, DataStore names, product IDs), invariants, where to make common changes, and known limitations. Never describe how code works or copy values from it; name the module instead.
- Update an area doc in the same change, but only when you change something it records. A new system or feature area gets a doc and an index line: `- [Shop](docs/architecture/Shop.md): item catalog and soft-currency purchases.` Fix or delete any stale line you notice.
- When an area outgrows its limit, split it into two areas rather than dropping facts.
- Write one fact per bullet, in one or two sentences. Do not count characters: `check.ps1` reports exact sizes when something is over.
- `check.ps1` enforces the format. The index stays under 4,000 characters and each area doc under 8,000 (about 2,000 tokens), and it rejects run-on lines over 500 characters. Area docs use only the headings in the example below, skipping any they do not need, and no code blocks. Every backticked `src/`, `assets/`, `scripts/` or `docs/` path and every relative link must exist, and every area doc must be listed in the index.

```markdown
# Shop

## Owns

- `src/server/Services/ShopService`: stock, prices and purchase validation.
- `src/client/Controllers/UIController/Screens/Shop.luau`: the shop screen.

## Outside the code

- `Workspace.ShopStand` model with a `ShopPrompt` ProximityPrompt that opens the shop screen.

## Invariants

- The server prices every purchase; the client sends only an item id.

## Common changes

- Add an item: add an entry to `src/shared/Config/ShopItems.luau` and its icon under `assets/images/Items`.

## Known limitations

- Stock is per server, not global.
```
