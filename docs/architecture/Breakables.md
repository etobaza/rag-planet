# Breakables

## Owns

- `src/server/Services/PlaygroundService/Props/Structures.luau`: chunked buildings (Shed, BrickWall, ConcreteWall, WoodFence, StoneTower): damage, splash, blasts, body and vehicle crashes, collapse, tower toppling, rebuild; the ref-derived numbers live at its top.
- `src/server/Services/PlaygroundService/Props/Support.luau`: pure support graph (kinds, links, `all`/`any`/`hang`, closure, clusters, tower courses); tested by `tests/PlaygroundProps.luau`.
- `src/server/Services/PlaygroundService/Props/Chunked.luau`: part stand-ins with the same chunk names, used until the kit is published.
- `src/server/Services/PlaygroundService/Props/Breakables.luau` and `Pieces.luau`: legacy named-piece breakables (OldCar, Crate, BuildingFrame, IceBlock, trees) with fire, frost and acid status.
- `src/server/Services/PlaygroundService/Props/Trees.luau`: tree topple direction and the timed landing hit.
- `src/server/Utils/Rubble.luau`: marks rubble sources and batches `SandboxRubble` groups per model per frame; also used by barrel fragments and vehicle panels.
- `src/client/Controllers/FxController/Rubble.luau` (flying pieces, shards, caps, fades) and `Topple.luau` (tree falls).
- `PlaygroundService:Damage`, `:Blast` and `:Structural`, which `src/server/Services/CombatService/Hits.luau` calls for anchored prop hits and explosions.

## Outside the code

- Kit models `<Name>` (one mesh per section) and `<Name>Chunks` (one part per chunk named `Section_KindN`); see [PlaygroundKit.md](PlaygroundKit.md).
- Hit parts carry a `Breakable` attribute, which client melee and guns treat as hittable even when anchored; models carry `Health`, `HitBy` and `HitKind`.

## Invariants

- The server decides every break; clients only see replicated parts and `Wire.Break` and `Wire.Dust` effects.
- An intact section is one mesh; its chunks stay parented but hidden (no collision, query or touch) so clients already hold their meshes and the swap shows no gap.
- All falling pieces are client-only: the server hides the parts and queues a group (source indices from the `Chunk` attribute, velocity, spin, flags); one `SandboxRubble` event per model per frame carries every group, and clients clone and simulate them, so no debris physics runs on the server.
- Rubble sources are direct children of the model with a `Chunk` byte index and, if see-through, an `Alpha` attribute; clients copy BasePart descendants (vehicle windows) and strip joints.
- Group flags: split on landing, sticky (stays until rebuild), brief (4 s), shatter (wedge shards cut from the source, count in the high nibble).
- Legacy pieces fly whole; brittle or frozen pieces shatter; burning pieces turn to ash.
- A broken trunk sends one `SandboxTopple` event (indices, pivot, rotation vector, seconds); clients swing the tree anchored and the server lands its hit on the same timer.
- A group that falls together flies welded and splits when it lands hard; the server crushes under it on a timer from the fall height.
- Support comes from chunk kinds and bounds: timber falls at once as welded clusters, masonry crumbles in short waves, and a tower course that loses most of its stone drops the storeys above as tipping clusters.
- Damage lands near the hit: blunt splash, per-chunk blast falloff and a mass·speed² crash budget for bodies and vehicles.
- Landing clusters crush dummies under them and only knock players down.
- Client rubble anchors once still and fades on a timer; tower rubble and fallen trees stay until the model's `Build` attribute changes on rebuild.
- Client caps in `Rubble.luau` count only pieces not yet fading: a total cap and a smaller one for staying pieces, each evicting oldest settled first; when full, or past the full-detail camera range, a group shows a pooled chip burst instead, and beyond the far range nothing.
- Brittle chunks and pieces always shatter into client shards, on every break path.
- The `SandboxRubble` collision group ignores `SandboxDebris` and the ragdoll down, loose and crawl groups, and collides with itself on every setting.
- A broken structure rebuilds on a timer once no player is near and no dummy stands inside.
- A collapse of large legacy pieces buries bodies once the pieces have had time to fall.

## Common changes

- Add a chunked breakable: a chunk list plus `<Name>`/`<Name>Chunks` models in a batch using `fracture.py`, a stand-in in `Chunked.luau`, and new kinds in `Support.luau`.

## Known limitations

- Chunks are pre-cut; nothing carves arbitrary holes.
- Structures ignore fire, frost and acid status, and bodies are not slowed by what they smash.
- Fallen pieces and trees exist only on clients: server bodies and dummies pass through them, and they cannot be hit again.
- The old published intact models fall back to legacy `Breakables` until `<Name>Chunks` is published.
