# City kit

## Owns

- `src/client/Controllers/FlightController/Kit/Mesh.luau`: the geometry kernel. A module starts from one face and may only split, inset, extrude, paint, or add blocks and beams.
- `src/client/Controllers/FlightController/Kit/Modules`: one file per kit module, listed in `src/client/Controllers/FlightController/Kit/Catalog.luau`. `src/client/Controllers/FlightController/Kit/Parts.luau` holds shared pieces such as windows, courses and broken slab edges.
- `src/client/Controllers/FlightController/Kit/Recipes.luau`: which module a facade tile, corner, overlay, roof cell or cut face gets, and the palettes.
- `src/client/Controllers/FlightController/Kit/Dress.luau`: where each placement sits on a tower, in tower-local metres.
- `src/client/Controllers/FlightController/Kit/Swatch.luau`: draws a module into a flat tile image, from the front or, for roof-socket modules, from above. `src/client/Controllers/FlightController/Atlas.luau` packs those tiles into one texture per palette and one damage texture at startup.
- `src/client/Controllers/FlightController/Kit/Sheath.luau`: turns a tower and its standing cells into textured wall, cut-face, floor and roof quads, and its destroyed cells into a rubble heap and standing wall remnants.
- `src/client/Controllers/FlightController/CityMesh.luau` and `src/client/Controllers/FlightController/Skyline.luau`: bake those quads into chunk meshes and decide which chunks get the tile-exact version.
- `src/client/Controllers/FlightController/Foundry.luau`: bakes every module into one mesh per material slot at startup.
- `src/client/Controllers/FlightController/Dressing.luau`: the pool that places those meshes on the facades, cut faces, exposed floors and rubble next to the pilot.
- `src/client/Controllers/FlightController/Pace.luau`: the device tier and the load scale every budget reads.
- `tests/Kit.luau` and `tests/Sheath.luau`: the verifier. `scripts/kit-sheet.luau`: the headless contact sheet.

## Invariants

- Every level of detail comes from the same modules and the same recipe, so a tower looks the same building at any distance, standing or wrecked.

| Range | Drawn as | Cost |
| --- | --- | --- |
| Next to the pilot | Real module geometry from the pool | Instances, capped per device tier |
| Nearby chunks | Tile-exact textured shell, one mesh per chunk and palette, plus one damage mesh per damaged chunk | About 250 triangles a tower |
| Rest of the city | Flat shell with a window pattern in the tower's true colour; a wreck adds one flat mound | 20 triangles a tower |

- A facade tile is one structural cell face: two bays by two storeys, 6 by 6 metres. Tower footprints and heights are whole cells, so tiles on the main volume are never stretched. A destroyed cell takes its tiles with it.
- Tile columns repeat down a wall through texture wrapping, so a column of identical storeys is one quad however tall the tower is. Each atlas column is one tile wide and the full texture tall; keep it that way.
- A generated mesh shows its texture multiplied by vertex colour. Texture alpha and part colour are ignored, which is why each palette has its own texture.
- Damage geometry (cut faces, exposed floors and undersides, rubble) uses one palette-neutral texture, tinted toward each tower's wall colour by vertex colour. A damaged chunk's damage mesh is rebuilt before its facade meshes, so a hole never shows without its cut faces.
- A rubble heap's height comes from the number of destroyed cells. The same mound function shapes the shell's heap and seats the real rubble modules next to the pilot.
- Wall remnants stand only where a whole column of cells is gone, so they never fill a hole a pilot punched.
- Kit files are pure Luau with relative requires, so the same code runs in Roblox and in the Lune verifier. They never touch `game`, `script` or Roblox types.
- Module geometry is closed by construction. The only open side is the socket the module sits on.
- The verifier fails the check when a module exceeds its triangle or slot budget, leaves its socket envelope, shows the wall through, sits closer than the clearance to the wall, has an edge under the minimum, has two same-facing faces overlapping closer than the flicker distance, or leaves holes in its tile image.
- The verifier also fuzzes recipes and shells: every name must exist with the right socket, facades must be fully tiled, every exposed cut face and floor must be drawn once, a damaged tower must leave rubble, and the smallest view must fit the lowest instance budget.
- The pool never releases a placed instance. It reuses the stalest one of the same mesh, clones only up to its cap, and moves and clones at most the per-tick budgets in the planet config. Above the dress speed it only fills the minimum radius.
- Chunk meshes are baked off the frame budget and swapped whole. Nothing is staged with temporary parts.
- A chunk gains the tile-exact shell only if it is inside the near reach now and will still be after the near dwell time in the planet config at the pilot's current velocity, so no chunk is baked that the pilot is about to leave. A chunk that already has it keeps it until it leaves the reach, so speed never removes detail. A chunk's tile-exact meshes stay hidden until all of them are baked, then replace the flat shell in one frame.
- Slots map to built-in materials and take their colour from the tower's palette, so the kit needs no uploads.

## Common changes

- Add a module: add a file under the modules folder, add one line to the catalog, run the check, then run `lune run scripts/kit-sheet.luau <name>` and look at the PNG it writes under the cache folder.
- See what the far view shows: `lune run scripts/kit-sheet.luau atlas`; the last row is the damage texture. See a whole tower: `lune run scripts/kit-sheet.luau building <seed>`.
- Use a module on facades: return its name from the right function in the recipes file and add it to the tile list in the swatch file. The verifier rejects a name in the wrong socket.
- Add an interior: add a wound-socket module, add it to the ruin tile list in the swatch file and return it from the wound recipe.
- Give a city its own look: make the plan pick from a palette set chosen by city.
- Tune for weaker devices: the dress budgets, moves, clones and near reach in the planet config each have one value per tier. A longer near dwell bakes fewer detailed chunks at speed.
- Fix a `[defect]` line: it names the module file and what to change. Never raise a budget or lower a threshold in the verifier to pass.

## Known limitations

- All three cities share one recipe and palette set.
- Corner quoins, fire escapes and roof plant exist only as real geometry next to the pilot. Shells show flat roofs.
- The flat far shell uses one window pattern for every style. Style differences start at the tile-exact range.
- Interiors are a relief on the cut face, not rooms with depth. Real floor furniture is placed only below a tower's setback.
- Wall remnants and rubble have no collision, and remnants exist only in the tile-exact shell.
- Published games need the experience setting that allows mesh and image APIs. Without it towers are plain coloured boxes.
- Costs were measured in desktop Studio. They have not been measured on a phone.
