# City kit

## Owns

- `src/client/Controllers/FlightController/Kit/Mesh.luau`: the geometry kernel. A module starts from one face and may only split, inset, extrude, paint, or add blocks and beams.
- `src/client/Controllers/FlightController/Kit/Modules`: one file per kit module, listed in `src/client/Controllers/FlightController/Kit/Catalog.luau`. `src/client/Controllers/FlightController/Kit/Parts.luau` holds shared pieces such as windows and courses.
- `src/client/Controllers/FlightController/Kit/Recipes.luau`: which module a facade tile, corner, overlay or roof cell gets, and the palettes.
- `src/client/Controllers/FlightController/Kit/Dress.luau`: where each placement sits on a tower, in tower-local metres.
- `src/client/Controllers/FlightController/Kit/Swatch.luau`: draws a facade module into a flat tile image. `src/client/Controllers/FlightController/Atlas.luau` packs those tiles into one texture per palette at startup.
- `src/client/Controllers/FlightController/Kit/Sheath.luau`: turns a tower and its standing cells into textured wall, cut-face and roof quads.
- `src/client/Controllers/FlightController/CityMesh.luau` and `src/client/Controllers/FlightController/Skyline.luau`: bake those quads into chunk meshes and decide which chunks get the tile-exact version.
- `src/client/Controllers/FlightController/Foundry.luau`: bakes every module into one mesh per material slot at startup.
- `src/client/Controllers/FlightController/Dressing.luau`: the pool that places those meshes on the facades next to the pilot.
- `src/client/Controllers/FlightController/Pace.luau`: the device tier and the load scale every budget reads.
- `tests/Kit.luau` and `tests/Sheath.luau`: the verifier. `scripts/kit-sheet.luau`: the headless contact sheet.

## Invariants

- Every level of detail comes from the same modules and the same recipe, so a tower looks the same building at any distance.

| Range | Drawn as | Cost |
| --- | --- | --- |
| Next to the pilot | Real module geometry from the pool | Instances, capped per device tier |
| Nearby chunks | Tile-exact textured shell, one mesh per chunk and palette | About 250 triangles a tower |
| Rest of the city | Flat shell with a window pattern in the tower's true colour | 20 triangles a tower |

- A facade tile is one structural cell face: two bays by two storeys, 6 by 6 metres. Tower footprints and heights are whole cells, so tiles on the main volume are never stretched. A destroyed cell takes its tiles with it.
- Tile columns repeat down a wall through texture wrapping, so a column of identical storeys is one quad however tall the tower is. Each atlas column is one tile wide and the full texture tall; keep it that way.
- A generated mesh shows its texture multiplied by vertex colour. Texture alpha and part colour are ignored, which is why each palette has its own texture.
- Kit files are pure Luau with relative requires, so the same code runs in Roblox and in the Lune verifier. They never touch `game`, `script` or Roblox types.
- Module geometry is closed by construction. The only open side is the socket the module sits on.
- The verifier fails the check when a module exceeds its triangle or slot budget, leaves its socket envelope, shows the wall through, sits closer than the clearance to the wall, has an edge under the minimum, has two same-facing faces overlapping closer than the flicker distance, or leaves holes in its tile image.
- The verifier also fuzzes recipes and shells: every name must exist with the right socket, facades must be fully tiled, every exposed cut face must be drawn once, and the smallest view must fit the lowest instance budget.
- The pool never releases a placed instance. It reuses the stalest one of the same mesh, clones only up to its cap, and moves and clones at most the per-tick budgets in the planet config. Above the dress speed it only fills the minimum radius.
- Chunk meshes are baked off the frame budget and swapped whole. Nothing is staged with temporary parts. A damaged chunk is rebaked only once its hits have paused for the rebuild delay, with a pause between rebakes, and no nearby chunk is started above the near speed.
- Slots map to built-in materials and take their colour from the tower's palette, so the kit needs no uploads.

## Common changes

- Add a module: add a file under the modules folder, add one line to the catalog, run the check, then run `lune run scripts/kit-sheet.luau <name>` and look at the PNG it writes under the cache folder.
- See what the far view shows: `lune run scripts/kit-sheet.luau atlas`. See a whole tower: `lune run scripts/kit-sheet.luau building <seed>`.
- Use a module on facades: return its name from the right function in the recipes file and add it to the tile list in the swatch file. The verifier rejects a name in the wrong socket.
- Give a city its own look: make the plan pick from a palette set chosen by city.
- Tune for weaker devices: the dress budgets, moves, clones and near reach in the planet config each have one value per tier.
- Fix a `[defect]` line: it names the module file and what to change. Never raise a budget or lower a threshold in the verifier to pass.

## Known limitations

- All three cities share one recipe and palette set.
- Corner quoins, fire escapes and roof plant exist only as real geometry next to the pilot. Shells show flat roofs.
- The flat far shell uses one window pattern for every style. Style differences start at the tile-exact range.
- Exposed undersides of cut cells are a flat dark colour.
- Published games need the experience setting that allows mesh and image APIs. Without it towers are plain coloured boxes.
- Costs were measured in desktop Studio. They have not been measured on a phone.
