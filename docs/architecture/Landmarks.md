# Landmarks

## Owns

- `src/client/Controllers/FlightController/Kit/Landmarks.luau`: the stadium, port, airport, power plant, lighthouse and ferry terminal, each authored once in metres from its footprint's north-west corner as painted ground, faces, walking boxes, drives and kit props.
- `src/client/Controllers/FlightController/Kit/Hull.luau`: shared solid geometry for landmarks and bridges: outward-facing polygons and beams, the lighting normal of a face and clipping a face to a cell.
- `src/shared/World/Works.luau`: the breakable pieces of every landmark and bridge cell, shared by server and client: carving, support, flight tracing and piece boxes.
- `scripts/works-table.luau` regenerates the piece table in the shared works file from the kit; `tests/Works.luau` fails when the two drift apart.
- Footprints and the causeway line live in the shared layout; bridges themselves are in [Island](Island.md).

## Invariants

- A landmark occupies a fixed block of cells in the landmark table of `src/shared/World/CityLayout.luau`. Its land cells are plazas with no streets between them, its water cells stay water, and every cell draws only the part of the landmark inside its own lot. Faces whose lowest point is above 5.5 m may cross a street, so skybridges and roofs can span one.
- Painted ground is applied in list order, later rectangles cutting into earlier ones, so markings never lie on top. A low object cuts a hole in the paint and fills it with its own top, which keeps the ground exactly one layer thick.
- Every face carries a detail level: both tiers, near only or far only. A far-only stand-in must stay inside its near version, because near the pilot both are drawn; far faces are pulled back along their normal and lowered a little.
- Landmark and bridge structure is drawn as separate works meshes per chunk, apart from the flat ground. The far works mesh is always present; the near one, which casts shadows, appears and goes with the chunk's near ground.
- Every face belongs to a piece. A piece is permanent, rests on the ground or rests on another piece, and falls when what holds it falls. Decks, quays, islands, slips and pier legs are permanent.
- Damage to works uses the tower damage system: hits travel in the existing impact packets keyed by the site's anchor cell, share the tower registry, budget and repair timer, and clients replay the same carve and collapse. The site mask is one bit per piece.
- Broken pieces throw debris, bake one falling mesh, leave rubble where they stood on the ground, and are left out when the chunk's works meshes are rebuilt.
- Flying pilots hit works by each piece's box; permanent pieces stop a pilot without breaking.
- Walking collision is a list of oriented boxes per cell, dropped with their pieces, plus a climbable box for each rubble heap.
- Each landmark has real ways in: driveways across the sidewalk with kerb cuts, gates, booths and barrier arms for vehicles, and doors, canopies, steps or ramps for people. Drives also keep street furniture and walking collision out of their path.
- Street props around a landmark are real kit modules placed through the street placer, so they get the kit's far boxes, pooling and collision.
- Glass on landmarks uses the reflective glass ground layer.

## Common changes

- Add or move a landmark: its footprint in the landmark table of the shared layout, then its builder in the landmarks file, then `lune run scripts/works-table.luau`.
- Change what a piece rests on or how it breaks: its piece and support in the landmarks file, then regenerate the works table.
- Check a change offline: `lune run tests/Ground.luau` for holes, overlaps and budgets, `lune run tests/Works.luau` for the piece table, and `scripts/city-sheet.luau` for a top-down view.
- Retune landmark colours: the smooth and glass palettes in `src/client/Controllers/FlightController/Kit/Ground.luau`.

## Known limitations

- A shockwave flattens every breakable piece in range, so a whole landmark side can go in one blast.
- Flight collision uses piece boxes with a small margin, not the exact shape.
- A destroyed suspension tower leaves its cables standing.
- Terminal halls and other buildings are solid inside.
- Faces are flat-coloured geometry without textures; windows are glass panels and mullions, not facade tiles.
- Aircraft, boats and the berthed ship are simple box models pending the vehicle pass.
