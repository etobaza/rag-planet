# Playground

## Owns

- `src/shared/Sandbox/Layout.luau`: every zone on the park in site-local studs (toys, hazards, pools, pits, structures, props, breakables), the occupancy and edge checks, open-lawn spawn and wander points, rider lanes, lawn tiling and `Sunken()` hole rectangles(`tests/PlaygroundLayout.luau`).
- `src/shared/Sandbox/Surfaces.luau`: physical properties and materials per surface (grass, wood, dirt, concrete, tile, sand, rock, metal, ice, rubber, goo, honey, slide, foam, glass).
- `src/server/Services/PlaygroundService`: `init.luau` (gravity, base, zone builds, one job scheduler, `Reset`, spots, areas, graves, signals); `Base` (lawn tiles, border ramps); `Structures` (static pieces, seats, boards, pads, paddock gate); `Stray` (a dummy wanders into a hazard every 70-140 s).
- Shared helpers there: `Shape` (stand-in parts, kit spawn, markers, prompts), `Motion` (moving-part groups, the mixer's constraint drive, rail wheels), `Controls` (button and lever posts), `Crowd` (body queries, launches, hurts, player knocks, captions, fetching a dummy, straps, limb leases, flight bests), `Jobs`, `Sfx`.
- `Toys/` (one module per machine), `Hazards/` (`Bed` runtime, `Water` swim and drown, `Stages` pure timings tested by `tests/PlaygroundHazards.luau`) and `Props/` (loose props, explosive barrels, trees; breakable buildings and debris are in [Breakables.md](Breakables.md)).
- `src/client/Controllers/PlaygroundController`: `Captions` (4 pooled caption billboards, nearest first), `Readouts` (`Score` plates, crane beam `Number` stencils), `Smoulder` (pooled smoke, fire and fuse plumes).
- Client components in `src/client/Components`: `SandboxBoard`, `SandboxHeadstone`, `SandboxLiquid`, `SandboxShowcase` (spins an unowned paid tool from `ToolModels` at `Item`; prompt buys `Tool.<Key>`), with `Markers` for kit marker lookups.
- Hazard walking for players is `src/client/Controllers/SandboxController/Footing.luau` (see [Sandbox.md](Sandbox.md)).

## Outside the code

- Kit models come from [PlaygroundKit.md](PlaygroundKit.md); until a model is synced its module builds a part stand-in with the same part names, moving-part attributes and markers.
- Pool surfaces are transparent parts tagged `SandboxLiquid`. Server basin volumes govern swimming, drowning, rescues and shocks.
- Models tagged `SandboxCaption` carry `Caption` and `CaptionAt` (server time); clients float the line briefly.
- Other tags: `SandboxBoard` (`Board`), `SandboxShowcase` (`DisplayStand`s at the plaza's `Stand` markers), `SandboxHeadstone` (`Name`, `Epitaph`).
- Character attributes `Hazard`, `HazardSlow` and `HazardSink` while a player stands in a bed; dummy attributes `Busy` (Errand, Strapped, Hazard, Fight, Rise...), `Hazard`, `HazardStage`, `Thrash`, `Char`, `Acid`, `Xray`, `Paint`, and `Dissolved` on parts.
- Model attributes clients may show: `Score` (target board), `Number` (crane beam), `Wrecked`, `Smoking`, `Explosive`.
- `SandboxKnock` carries a machine knockdown (velocity, down speed, stumble speed, shake, lag) to the knocked player's client, which runs `SandboxController:Knock` unless riding.
- `Crowd.Shake` sends `Wire.Shake` (trauma × 100); clients shake by distance.
- Signs are SurfaceGuis on invisible anchor parts at the kit markers `Screen` (board) and `Name` (headstone).
- Record boards scroll a top 100 from the `Boards` replica (`BoardFeed`) above a pinned live-rank row. SurfaceGui input needs PlayerGui parenting and a `CanQuery` adornee.

## Invariants

- The seesaw flips on a hard landing and tips slowly to the heavier end; the graveyard lever rests 300 s after a rise.
- Machines knock players down or bounce them but never damage them; only lava (8/s) and acid (4/s) surfaces hurt players.
- Idle machines run no jobs: work starts from a prompt, a sensor touch or an attribute change and stops when done; active jobs tick at 10 Hz or less with capped body counts.
- Machine parts move by server-timed tracks that clients play; see [MachineMotion.md](MachineMotion.md).
- Cannon recoil follows a bounded weld stroke. It releases riders ahead of the bore, uncollidable with the cannon until clear.
- Rocket riders carry the `RocketRiding` character attribute from boarding to release; camera and on-foot controls leave their orientation to the server-owned flight assembly.
- The rocket, gantry and deck scale together; the harness fits the character at original size and the launch button sits on the deck.
- The slingshot launches on an early release or a full draw; a separate overstretch prompt keeps the snapped-band stunt.
- The tower slide and the dive tower use climb markers and fitted TrussParts along the visible ladder. A slide launch needs motion along the chute and a body inside the lip. The dive board uses bounded flex and projects the launch into the nearest reachable pool along its facing.
- The elevator keeps cabin collision through its full stroke. Cabin parts weld to the car root and door leaves slide on welds to it. Riders weld to an invisible `Harness` part replaying the car's track, never to the floor, which a displaced rider could drag. Doors close before ascent and reopen at ground. Cable cuts start from the current height and velocity, and a rider's stand height is measured from their rig before harnessing.
- The border is a lipless ramp (`Sandbox.Ramp`) down to road level, for vehicles. `Ground.Gates` cuts sidewalk driveways where no zone blocks the lawn behind; `tests/Pits.luau` checks both.
- Zones never overlap and stay 8 studs inside the border. `Layout.Sunken()` defines the cuts for the server lawn, walking slabs and far pit lining. Both city ground meshes stop at the playground boundary so the persistent playground lawn renders alone. A hole's `Depth` must match its pit floor.
- The client far ground lines each pit: a floor 0.15 m under `Depth` and inward walls 5 cm behind the hole edge, hidden by the pit model and seen only where that is not drawn. `tests/Pits.luau` checks cuts, slabs and lining.
- Toys damage breakables by lowering a model's `Health` attribute or through `Props.Damage`; kit `Collision` boxes carry the `Breakable` watch too, since hits land on them.
- Car wash dummies ride a `WashSled` Glide track through its stations; the `Mouth` sensor boards thrown-in dummies and starts the belt for players and vehicles.
- Each explosive barrel carries its lid and four shell fragments as hidden welded `Chunk` parts; detonating it flies client copies as brief rubble (see [Breakables.md](Breakables.md)). The intact prop respawns after one second.
- Rocket wreckage is `Wire.Wreckage` (amount = piece count): client `Hull` pieces, never server parts.
- Client playground presentation is event-driven: tags, attribute signals and one-shot timers; the only loops are `Smoulder`'s 1 Hz distance check while a plume exists, the machine-motion pose step while a track runs and the far form's and shadows' paced steps ([PlaygroundKit.md](PlaygroundKit.md)).

## Common changes

- Add a machine: a zone line in `Layout.luau` (run the layout test), then `Toys/<Module>.luau` returning `Build(context, zone)` with a stand-in and a `Reset`.
- Add a hazard bed: a zone, then a module that configures `Hazards/Bed.luau`; register it with `Shape.Area` as deadly so wandering dummies and `HazardAt` see it.
- Other systems call `PlaygroundService:Reset()`, `Spots(kind)`, `Areas(kind)`, `HazardAt(position)` and `Bury(model)`, and listen to `Best`, `Stunt`, `Gate` and `Kennel`.

## Known limitations

- The scaffold stages dummies directly at height. The dive board's upper control may create a volunteer up there.
- The animal system owns the kennel dog and paddock animals; the park only opens gates and fires signals.
- Quicksand welds a ragdolled victim's limbs to its anchored torso, so their `Thrash` flail clip cannot show; only the server's dig puffs do.
- Explosive barrels show a fuse plume only once damaged below the highest `Health` this client saw; there is no idle glow.
