# Island

## Owns

- `src/shared/World/CityLayout.luau`: the coast, the strait, the bridge lines and the districts, next to the street plan described in [City streets](CityStreets.md).
- `src/shared/World/Flight.luau`: the loop that returns a pilot to the island and the cone that guides a descent from orbit.
- `src/client/Controllers/FlightController/Sea.luau`: the animated water surface around the camera.
- `src/client/Controllers/FlightController/Kit/Ground.luau`: quay walls, parapets, coast corners, bridge decks, towers and cables, drawn as part of the ground meshes.
- `assets/images/Water`: the three tileable water textures.
- `src/client/Controllers/FlightController/Harbor.luau`: the tugs, ferries, sailing boats and freighter on the water.

## Invariants

- Hudson Reach is the only place. It is a long main island and a lower east borough, separated by a strait and surrounded by open sea. Every cell that is not land is a water cell.
- A street always runs between a land cell and a water cell, so the whole coast is a waterfront road with a sidewalk, a parapet and a quay wall on the water side. Where the coast turns a convex corner, the water cell diagonal to it draws the outer corner of the road.
- The sea is one flat surface at the sea level in the planet config, twelve metres under the streets, and every quay wall, pier, abutment and landmark base runs down past the sand drawn under a submerged pilot, to the bed depth in the ground file, which the landmarks file and `src/shared/World/Works.luau` repeat. Water cells draw no water of their own; a missing ground quad there is not a hole.
- A bridge is a wide street continued across water on a fixed set of street lines: the strait crossings and the causeway to the airport island. Each water cell beside the line draws its own half of the deck, piers and superstructure, so a bridge needs no object of its own. The shared layout gives each line its style: suspension, steel truss or plain viaduct.
- Both halves of a truss take the same end points from the streets of both rows, so its panels, portals and bracing meet at the centreline. A cable ends in an anchor block at the edge of the cross street, never over it.
- Bridge decks carry only street lamps: no trees, kerb clutter, roadworks or parked cars. Both tiers draw the deck and pier-cap undersides, and an abutment wall continues the quay line under each bridge end, so no view from the water sees through a deck.
- On straight stretches of coast away from landmarks, some water cells carry a pier: a deck at street level reaching out from the quay through a gap in the parapet, the longer ones with a shed. A pier belongs to its water cell, like every other waterfront piece.
- The water-side walk carries lanterns and benches along the parapet. Parapets are closed at their ends and joined by a post at corners.
- Near the pilot the far ground and the near ground are both drawn, so the far version of every wall sits a few centimetres behind the near one and far streets and sidewalks sit 0.2 m below it, on land and water alike; identical planes would flicker.
- A coast road ends in a sea wall only where no road continues round the corner; at a convex corner the diagonal water cell draws the turn.
- Water effects use the destruction emitter bank in `src/client/Controllers/FlightController/Effects.luau`: a splash when a pilot crosses the surface and spray when a shockwave reaches the water. Skimming wakes belong to [Flight effects](FlightFx.md).
- The southern crossing is a suspension bridge and the northern one a steel truss, so the two are never confused.
- Boats follow fixed routes computed from server time, so every player sees the same ferry. All of them move in one bulk call and are hidden above a few kilometres.
- Bridge and landmark structure, described in [Landmarks](Landmarks.md), is the only ground geometry above parapet height. The verifier treats quads above that height, quads well below street level and ceilings as structure, and does not count them as ground cover.
- District is a pure function of the cell: financial core, midtown, homes, worn blocks, housing projects, lofts, industrial shore and outskirts. It sets tower height in the shared layout, the facade style and palette set in `src/client/Controllers/FlightController/Kit/Recipes.luau`, and the mix of yard uses, the share of planted street trees and the share of parked cars in the ground file. Towers beside an avenue are taller than those mid-block.
- The skyline has two peaks, downtown near the south tip and midtown further north, each with one landmark tower. No tower exceeds 70 structural layers, which keeps every tower under the height the server's sweep and the instance pool cover.
- Flying away from the island at low altitude wraps the pilot to the opposite side of a circle around it, heading inward. The distant skyline fades out before that circle, and the sea looks the same everywhere, so the wrap cannot be seen. The client snaps its predicted position when the server wraps first.
- The circle widens with altitude into a cone. Above the wrap ceiling, and while descending above the walk ceiling, the pilot is held on the cone instead of wrapped, so coming down from orbit always ends near the island.
- A low flyer's body is never wrapped in place: past the walk range the server lifts it to puppet flight, which wraps, and hands it back only after `LiftSeconds`, so the client always sees the switch and lands the body at the new spot.
- The water surface is a small set of large parts that follow the camera in whole-tile steps, with scrolling textures whose tile sizes divide the part size, so the pattern never jumps. The lowest device tier gets one part and two layers.

## Common changes

- Reshape the island or the strait: the banks function in the shared layout. `tests/Ground.luau` then checks the coast cells it samples.
- Add or move a bridge: the bridge spacing or the causeway line in the shared layout. Retune towers and cables in the span and cable functions of the ground file.
- Retune a district's heights: the tower function in the shared layout. Retune its look: the zoning table in the recipes file. Retune its yards, trees and parked cars: the district tables in the ground file.
- Change how far a pilot can roam: the wrap radius, wrap ceiling and reach slope in `src/shared/Config/Planet.luau`.
- Regenerate the water textures: they are synthetic noise, made by a throwaway script; replace the files and run `./scripts/sync-assets.ps1`.

## Known limitations

- Bridges are level with the streets, twelve metres above the water; ships could not pass under them.
- Districts do not yet change lot size or the kinds of street furniture.
- Boats do not collide, are not affected by shockwaves and pass through bridge piers.
- The water is a flat textured surface with sky reflection. It has no waves or shore foam, and a walking player who drops into it is switched back to flight.
- Above the wrap ceiling the edge of the cone is a soft wall: the pilot keeps flying but stops moving outward.
- Cables and towers in the far ground are simplified; suspenders and pier detail exist only near the pilot.
