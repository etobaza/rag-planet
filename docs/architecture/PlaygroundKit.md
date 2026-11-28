# Playground kit

## Owns

- `blender/Playground/Tools`: the procedural Blender kit; one spec module per batch in `batches/`, `build_all.py` builds every batch in parallel, runs QA, merges the generated master `blender/Playground/Source/Playground.blend` with its data `Playground.json`, then writes the Luau data.
- `blender/Playground/Source/Tripo`: stored Tripo P2.0 GLBs that a batch imports, voxel-remeshes, decimates and cuts at build time (`benches.py`).
- `tools/blender/propkit.py`: shared primitives, Manifold union and cut, mesh cleanup, the QA hook and batch previews.
- `src/shared/Sandbox/PlaygroundKit.luau`: generated per-model data (part material, colour, collide mode, centre, pivot, axis, range, markers, collision boxes, hole, depth, breakable), checked by `tests/PlaygroundKit.luau`.
- `src/server/Services/PlaygroundService/Kit.luau`: `Spawn`, `Has`, `Info` and `Preload` for kit models.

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

## Common changes

- Add or change a model: edit a `@model` function in a batch, run `python blender/Playground/Tools/build_all.py <batch>`, look at `.cache/playground-build/<batch>.png`, then publish with `scripts/export-models.ps1` (`-Publish Playground`) and upload with `scripts/sync-assets.ps1`.
- Reuse a site-wide colour or material from `PALETTE` in `tools/blender/propkit.py` so repeated props share materials.

## Known limitations

- The Open Cloud FBX import is assumed to bake node transforms into the meshes; only a cube was measured.
- Changing a model's geometry uploads it again and changes its asset id.
