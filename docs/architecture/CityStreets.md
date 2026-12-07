# City streets

## Owns

- `src/shared/World/CityLayout.luau`: the street plan and the lots. It decides which cell is a tower, park, plaza or water, the class of every street segment, and where each tower sits and how wide it is. Server collision and all rendering read it.
- `src/client/Controllers/FlightController/Kit/Ground.luau`: turns one cell into ground quads: carriageways, markings, kerbs, sidewalks, yards, parks and plazas, plus a cheap far version.
- `src/client/Controllers/FlightController/Kit/Street.luau`: where street furniture stands in a cell, and the far boxes that stand in for it.
- Street-socket modules under `src/client/Controllers/FlightController/Kit/Modules`: trees, lamps, signals, shelters and the rest. Each carries its own colours, materials and far boxes.
- `src/client/Controllers/FlightController/Lots.luau`: the client's tower position and facade plan for a cell.
- `tests/Ground.luau`: the ground and furniture verifier. `scripts/city-sheet.luau`: a top-down PNG of any part of the plan, written under the cache folder.

## Invariants

- A street runs along a cell boundary. Its class (none, alley, street, wide street, avenue) sets the carriageway half width and the sidewalk width, and both neighbours read the same class, so the two halves always meet. Lanes are 6 m, parking strips 3.6 m and sidewalks 7 to 9 m, wider than real streets, so vehicle models and avatars have room. Cells are 96 m so lots keep their size.
- Avenues run north to south at uneven spacing and are never interrupted except inside the great park and at the coast. Water cells, quays and bridges are in [Island](Island.md). Other segments vary along their line, which is what makes T-junctions, alleys and merged blocks.
- A tower stands on the lot line of its highest-class street and fills most of that frontage. Where there is no street between two cells the towers may touch; the touching side is drawn as a blank wall.
- Shopfronts and the entrance appear only on tower sides that face a street. Sides facing an alley or a yard get a service bay and ordinary windows.
- Plazas, terraces and service yards are laid out by rule, not scattered: tree and lantern rows on a plaza's rim, benches facing its centre, café tables in rows beside the building, dumpsters only against a wall.
- Only trees and café furniture turn off the street grid: trees take one of 16 headings, café sets sway, and their far boxes turn with them. Everything else stands square to its kerb, path or wall.
- Placements are settled per cell after every rule has run. A prop is dropped if its footprint, measured separately below and above 2.4 m, overlaps one already kept or leaves the cell. Fixed furniture is kept first, then café furniture, then trees.
- A tree crown stays 1.7 m clear of every tower wall, its own cell's or a neighbour's, more than any facade attachment sticks out.
- Parking and service yards lie at road level, kerbed on every side but one, for a step-free way in. Landmark drives and playground gates follow this too. Along an alley the whole shared edge is open. On a street the sidewalk is cut by a 7 m driveway, in line with the lot's aisle where the aisle ends at that street; a lot prefers its lowest-class street. A yard beside neither becomes a garden or paving.
- A parking lot repeats rows of 3.6 m by 7 m stalls and aisles of at least 8 m across its whole depth. About half of the stalls and of the kerbside parking slots hold a parked car, chosen per cell. Kerb furniture, parked cars and tree pits keep out of driveways, and cars off T-junction crossings.
- Where a street turns a corner instead of meeting another street, its lanes end without a stop line or a crossing.
- Park paths follow the cell centre lines and are switched per shared edge, so they always join across cells without forming a lattice. Benches, lamps and bins stand beside a path and face it.
- A tower never leaves its cell, so the server's cell trace still finds every tower. Tower size, height and position come only from the shared layout.
- Each cell draws only its own square from its own four edge classes. Nothing is drawn across a cell boundary, so chunks never need their neighbours.
- Markings are cut into the road surface, never laid on top, so they never flicker.
- Near ground is one mesh per chunk and material, baked after that chunk's towers. The far ground is a separate flat mesh that every chunk keeps; it sits a few centimetres lower, so the detailed ground covers it and no hole can show while layers load.
- The far ground keeps what reads from the air: block shape, yard use, park paths and ponds, bus and bike lanes and the wide crossings. Lane lines and small marks exist only near the pilot.
- Ground and furniture layers bake as meshes of at most 3,000 quads; larger ones hitch. A chunk leaving the near reach hides its detailed meshes at once and destroys them a few per frame.
- Furniture has three forms from one placement list: real modules from the pool next to the pilot, far boxes baked per 2x2-cell stand of a near chunk, nothing beyond. Both show near the pilot, so far boxes are shrunk 2 cm when baked and must lie inside their model; the kit test fails one that pokes out or sits on its surface. Parked cars use far quads (`Shell`) inside the `CarLod` hull instead.
- Pooled signal poles light the lamp of their street's `Roads.Phase` ([Traffic](Traffic.md)).
- A shockwave near the ground removes the furniture and parked cars inside its footprint until towers rebuild: `src/client/Controllers/FlightController/Blasts.luau` keeps the footprints, the pool throws its pieces, and the touched stands are rebaked without them. Local presentation only.
- Cleared park cells cut their ground and walk slabs around `Site.Pits`, and the far ground lines each pit so no void shows ([Playground](Playground.md)).
- The verifier fails if sampled near ground has a hole or overlapping quads, a quad leaves its cell, a wall faces away from its normal, a chunk layer exceeds its budget, a yard has no way in, or furniture stands in a tower, a driveway, off its cell, on other furniture or in the wrong socket.

## Common changes

- See the plan: `lune run scripts/city-sheet.luau <x> <z> <cells> <pixels per metre>`; add `far` as a fifth argument for the far version. Furniture shows as coloured squares with a white dot on the side it faces.
- Change street widths: the half and walk tables in the shared layout, then the lane sections in the ground file, which must add up to the same half width.
- Change how often streets merge, turn into alleys or become parks: the meridian, parallel and kind functions in the shared layout.
- Change how much of its frontage a tower fills: the plot function in the shared layout. The test in `tests/CityLayout.luau` bounds the footprint.
- Add a yard use: add a fill in the ground file, a furnish function in the street file and a far colour.
- Add furniture: add a street-socket module with a finish and, if it is tall, far boxes or faces inside its model; list it in the catalog; place it from the street file.
- Retune ground colours: the tone table in the ground file. Near meshes multiply these with built-in materials; the far mesh shows them flat.

## Known limitations

- Streets are axis aligned, with no diagonal avenue.
- The ground collides only for a walking player ([On foot](OnFoot.md)); flying pilots stop at a fixed floor height.
- Furniture reacts to shockwaves and [street prop](StreetProps.md) hits, not to falling towers; rubble never spills onto the street.
- Furniture is not drawn beyond the near reach, so distant streets are bare; nor are driveways in the far ground.
- A lot that opens onto an alley has its alley-side stalls entered straight from the alley, with one 7 m gap in that row leading to the aisle.
- The pool fills at a fixed clone rate, so far forms show for a few seconds on arriving somewhere new.
- Moving cars are in [Traffic](Traffic.md), pedestrians in [City crowd](CityCrowd.md).
