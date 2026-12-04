# Playground kit

## Owns

- `blender/Playground/Tools`: the procedural Blender kit; one spec module per batch in `batches/`, `build_all.py` builds every batch in parallel, runs QA, merges the generated master `blender/Playground/Source/Playground.blend` with its data `Playground.json`, then writes the Luau data.
- `blender/Playground/Source/Tripo`: stored Tripo P2.0 GLBs that a batch imports, voxel-remeshes, decimates and cuts at build time (`benches.py`). `Tools/tripo_albedo.py` also bakes a GLB's texture onto the reduced or profile-rebuilt mesh as a `<Name>Albedo` atlas in `assets/images/Playground` (`Leaderboard`, `DisplayStand`).
- `tools/blender/propkit.py`: shared primitives, Manifold union and cut, mesh cleanup, the QA hook and batch previews.
- `src/shared/Sandbox/PlaygroundKit.luau`: generated per-model data (part material, colour, collide mode, centre, pivot, axis, range, markers, collision boxes, hole, depth, breakable), checked by `tests/PlaygroundKit.luau`.
- `src/server/Services/PlaygroundService/Kit.luau`: `Spawn`, `Has`, `Info` and `Preload` for kit models.
- `src/client/Controllers/PlaygroundController/Far.luau`: the far form. Settled playground MeshParts are merged on the client into a few baked meshes per texture and material, drawn in place of the real parts once the camera leaves the park. Distances and budgets are `Far` in `src/shared/Config/Sandbox.luau`.
- `src/client/Controllers/PlaygroundController/Shadows.luau`: nearby-only shadows. A kit shadow caster casts only within its reach of the camera (`Shadows` in the same config: reach grows with part size, with a leave margin). The far form feeds it its parts and its movement poll; `PlaygroundController:ShadowStats()` reports casters and how many are off.

## Outside the code

- Published exports live in `assets/models/Playground` and upload through Asphalt as `Models.Playground.<Name>`; `src/server/Utils/ModelLibrary.luau` loads them with InsertService on the server.
- The master's scene property `export_split` makes `scripts/export-models.ps1` write one FBX per top-level collection.
- The model catalogue for gameplay code is `.cache/playground-kit.md` (git-ignored).
- `CrashCar` and `OldCar` are built by `blender/Playground/Tools/sedan_donor.py` from the drivable `Car` meshes in `blender/Vehicles/Source/Vehicles.blend`, with generated `CrashCarAlbedo` and `OldCarAlbedo` atlases; rebuild both after the car changes.

## Invariants

- The master and `PlaygroundKit.luau` are generated: change a batch spec and rebuild, never edit either by hand.
- Model space: origin at the ground contact point, +Y up, front -Z; `Kit` places each part from its data centre and the imported rotation, never from FBX positions.
- MeshPart collision fidelity cannot be set at runtime, so collision comes from data boxes welded to their owning part; meshes of `Boxes` and `None` parts never collide, query or touch.
- Moving parts carry `PivotOffset` at their hinge and `Motion`, `Axis` and `Range` attributes; their boxes are welded so they follow.
- Every batch builds with zero defects from `scripts/qa-models.ps1` checks before it is merged.
- Sunken models declare `Hole` and `Depth`; the lawn and the client ground must be open over that rectangle.
- Chunked breakables (`blender/Playground/Tools/fracture.py`): `<Name>` holds one mesh per section (`Collide = Boxes`), `<Name>Chunks` one `Mesh`-collide part per chunk named `Section_KindN`; both come from the same chunk list, chunks shrink 0.002 so they touch without merging, and per-chunk tints are vertex paint. `tests/PlaygroundKit.luau` checks the naming.
- Kit models, stand-ins and the base are `Persistent`: the playground itself never streams, so crossing the park at speed loads nothing of it. Dummies, vehicles and animals still stream.
- The far form bakes only parts that are opaque, rooted in an anchored assembly and free of decals and SurfaceAppearance; every other part stays real at any distance. A baked part that moves, resizes, turns transparent, is unanchored or removed breaks its batch back into real parts (transparency, anchoring and removal the same frame), and is baked again once it rests.
- The far form hides real parts with `LocalTransparencyModifier`, never `Transparency`, and swaps a few batches per frame, so replicated state is untouched and the swap never lands in one frame.
- Shadows switch off only on parts that have rested for `Rest` seconds; a part that moves gets its kit flag back and keeps it while it moves. Parts the kit marked shadowless are never touched, and bakes group by the kit flag (`Shadows.Casts`), never the live `CastShadow`.
- Cells of casters remember the camera travel that could flip any member, so a still camera costs nothing and a moving one re-checks only cells its rings cross, `Checks` parts a frame.
- Baked meshes keep every triangle, tint and texture of their sources. The far form saves draw calls, not triangles, and must stay indistinguishable from the real parts.

## Common changes

- Add or change a model: edit a `@model` function in a batch, run `python blender/Playground/Tools/build_all.py <batch>`, look at `.cache/playground-build/<batch>.png`, then publish with `scripts/export-models.ps1` (`-Publish Playground`) and upload with `scripts/sync-assets.ps1`.
- Reuse a site-wide colour or material from `PALETTE` in `tools/blender/propkit.py` so repeated props share materials.

## Known limitations

- The Open Cloud FBX import is assumed to bake node transforms into the meshes; only a cube was measured.
- Changing a model's geometry uploads it again and changes its asset id.
- The far form is baked in paced steps over about 40 s after joining; until then the real parts draw at every distance. `PlaygroundController:FarStats()` reports its batches, faces and breaks.
- A mesh over the far form's face or point cap, or one the client may not open as an EditableMesh, is never baked.
