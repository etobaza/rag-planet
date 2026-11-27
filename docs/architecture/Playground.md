# Playground

## Owns

- `src/shared/Sandbox/Layout.luau`: every zone on the park in site-local studs (toys, hazards, pools, pits, structures, props, breakables), the occupancy and edge checks, open-lawn spawn and wander points, rider lanes, lawn tiling and `Sunken()` hole rectangles; tested by `tests/PlaygroundLayout.luau`.
- `src/shared/Sandbox/Surfaces.luau`: physical properties and materials per surface (grass, wood, dirt, concrete, tile, sand, rock, metal, ice, rubber, goo, honey, slide, foam, glass).
- `src/server/Services/PlaygroundService`: `init.luau` (gravity, base, zone builds, one job scheduler, `Reset`, spots, areas, bests, graves, signals); `Base` (lawn tiles cut around sunken zones, rim); `Structures` (static pieces, seats, boards, pads, paddock gate); `Stray` (a dummy wanders into a hazard every 70-140 s).
- Shared helpers there: `Shape` (stand-in parts, kit spawn, markers, prompts), `Motion` (constraint drives for kit moving parts), `Controls` (button and lever posts), `Crowd` (body queries, launches, hurts, player knocks, captions, fetching a dummy, straps, flight bests), `Jobs`, `Sfx`.
- `Toys/` (one module per machine), `Hazards/` (`Bed` runtime, `Water` swim and drown, `Stages` pure timings tested by `tests/PlaygroundHazards.luau`) and `Props/` (loose props, explosive barrels, breakables, trees, debris budget; `Materials` tested by `tests/PlaygroundProps.luau`).
- `src/client/Controllers/PlaygroundController`: `Captions` (4 pooled caption billboards, nearest first), `Readouts` (`Score` plates, crane beam `Number` stencils), `Smoulder` (pooled smoke, fire and fuse plumes); `GetNews()` is the latest dummy caption or event headline.
- Client components in `src/client/Components`: `SandboxBoard`, `SandboxHeadstone`, `SandboxNews`, `SandboxPinWall`, `SandboxShowcase` (spinning paid tool this player lacks; its prompt opens the Tools window), with `Markers` for kit marker lookups.
- Hazard walking for players is `src/client/Controllers/SandboxController/Footing.luau` (see [Sandbox.md](Sandbox.md)).

## Outside the code

- Kit models come from [PlaygroundKit.md](PlaygroundKit.md); until a model is synced its module builds a part stand-in with the same part names, moving-part attributes and markers.
- Pools are Terrain water filled by their hazard module and cleared over every `Water` area on Destroy.
- Models tagged `SandboxCaption` carry `Caption` and `CaptionAt` (server time); clients float the line over the model for a few seconds.
- Other tags: `SandboxBoard` (attributes `Board`, `Top1`..`Top5`), `SandboxShowcase`, `SandboxNews`, `SandboxPinWall`, `SandboxHeadstone` (`Name`, `Epitaph`).
- Character attributes `Hazard`, `HazardSlow` and `HazardSink` while a player stands in a bed; dummy attributes `Busy` (Errand, Strapped, Hazard, Fight, Rise...), `Hazard`, `HazardStage`, `Thrash`, `Char`, `Acid`, `Xray`, `Paint`, and `Dissolved` on parts.
- Model attributes clients may show: `Score` (target board, pinball), `Number` (crane beam), `Wrecked`, `Smoking`, `Explosive`.
- `SandboxKnock` carries a machine knockdown (velocity, down speed, stumble speed, shake, lag) to the knocked player's client, which runs `SandboxController:Knock` unless riding.
- `Crowd.Shake` sends `Wire.Shake` with trauma × 100 as the amount; clients shake by distance.
- Signs are SurfaceGuis on invisible anchor parts at the kit markers `Screen` (board), `Name` (headstone), `Face` (news box, pin wall); the showcase uses `Item` and `ReplicatedStorage.ToolModels`.

## Invariants

- Machines knock players down or bounce them but never damage them; only lava (8/s) and acid (4/s) surfaces hurt players.
- Idle machines run no jobs: work starts from a prompt, a sensor touch or an attribute change and stops when done; active jobs tick at 10 Hz or less with capped body counts.
- Moving parts move through `Motion` constraints, server-owned while running and anchored at rest; the server never writes CFrames every frame.
- Zones never overlap and stay 8 studs inside the rim; `Layout.Sunken()` is the only source of holes for the server lawn and the client ground, walk slabs and far-ground pit lining (through `Site.Pits`). A hole's `Depth` must match its pit floor.
- The client far ground lines each pit: a floor 0.15 m under `Depth` and inward walls 5 cm behind the hole edge, hidden by the pit model and shown only once it streams out. `tests/Pits.luau` checks cuts, slabs and lining.
- Toys damage breakables by lowering a model's `Health` attribute or through `Props.Damage`.
- Detonating a playground barrel releases its lid and four curved shell pieces under the shared debris allowance. Fragments expire after four seconds and clear on reset. The intact prop respawns after one second.
- Client playground presentation is event-driven: tags, attribute signals and one-shot timers; the only loop is `Smoulder`'s 1 Hz distance check while a plume exists.

## Common changes

- Add a machine: a zone line in `Layout.luau` (run the layout test), then `Toys/<Module>.luau` returning `Build(context, zone)` with a stand-in and a `Reset`.
- Add a hazard bed: a zone, then a module that configures `Hazards/Bed.luau`; register it with `Shape.Area` as deadly so wandering dummies and `HazardAt` see it.
- Other systems call `PlaygroundService:Reset()`, `Spots(kind)`, `Areas(kind)`, `HazardAt(position)`, `Bury(model)` and `Record(player, kind, value)`, and listen to `Best`, `Stunt`, `Gate` and `Kennel`.

## Known limitations

- Dummies boarded at height (slide, plank, scaffold, dive tower) appear at the top instead of climbing.
- Breakables throw budgeted chips instead of carving real holes.
- The kennel dog and paddock animals belong to the animal system; the park only opens gates and fires signals.
- Quicksand anchors its victims, so their `Thrash` flail clip cannot show; only the server's dig puffs do.
- Explosive barrels show a fuse plume only once damaged below the highest `Health` this client saw; there is no idle glow.
- News boxes show only captions this client received (streaming range) and event headlines.
