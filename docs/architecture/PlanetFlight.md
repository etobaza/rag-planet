# Planet flight

## Owns

- Perigee is a flight sandbox over one place. Every pilot starts above Hudson Reach and can steer freely, follow a course back to it or climb to Earth orbit to look at the planet. The island and its limits are in [Island](Island.md); walking is in [On foot](OnFoot.md).
- `src/shared/Config/Planet.luau` owns the city anchor, world scale, impact sizes and streaming budgets. World coordinates use radians and metres. Local +X is east and −Z is north.
- `src/shared/World/CityLayout.luau` defines the deterministic structure shared by rendering and hit detection, including the structural lattice every tower snaps to. Its street plan and lots are in [City streets](CityStreets.md).
- `src/shared/World/Structure.luau` owns the damage cells of one tower: carving, support, tracing and merged boxes. `src/shared/World/ImpactWire.luau` owns the byte layout of impact packets.
- Close-up facades are a separate area: [City kit](CityKit.md). How a pilot flies (low and puppet flight, fly dash, poses, controls) is [Flight modes](FlightModes.md).

## Invariants

- Damage is per structural cell, never per mesh. The server keeps one bit per cell for each damaged tower and creates no geometry. A hit carves cells, then unsupported or overloaded cells fall.
- The server replicates each hit as its shape, quantized before it is applied. Clients run the same carve and support code on the same numbers, so both sides hold identical cells. Full cell masks travel only when a pilot enters a district.
- A pilot can fly through cells that are gone. A tower with a damage record collides by its cells, an intact tower by its box.
- Destruction is shared within the running server. Changes are batched by district in order. A new hit refreshes a tower's repair timer, and the oldest damaged tower is evicted in constant time when the budget is full.
- Nearby suits use bounded, spatially filtered snapshots. Street actors, articulated suit motion and debris are local presentation.
- `src/server/Services/FlightService/Focus.luau` pins a fast puppet pilot's replication focus where it was, so nothing streams at boost, until the pilot walks or nearby streamed sandbox content needs it; it then rises, crosses high and descends on the pilot.
- A low flyer's focus is never pinned and jumps to the pilot on handoff: the engine stops simulating a client's own body about 1,000 studs from its focus, which froze a dash in mid-air.
- A puppet flyer's focus is a part where its client draws it (`Flight.Anchor`, shared by both sides; true height would leave the body outside its own focus above 850 m), followed without pinning above the 1,600-stud streaming ceiling. Its server character stays where it last walked.
- A walker's or low flyer's focus is the character once it has replicated within 400 studs of the pilot (half a second of travel at speed, for a wrap), and stays the character until the next puppet flight, so a teleport (Home) never strands the body. The place's `StreamingIntegrityMode` is `Disabled`: ground is client-built, so nothing needs a pause.
- The engine streams a cluster in one frame, so `Standins.luau` holds dummies and vehicles per player (`PersistentPerPlayer`), one a tick, none at boost. Far dummies are sent as poses and drawn as pooled `Mannequin.luau` bodies until the real one fades in.
- A pilot's character is held the same way for its snapshot readers (`Neighbors.luau`). Walkers read snapshots but are never sent.
- Low-altitude geometry lives in a bounded tangent frame. Orbital geometry uses scaled space. Neither depends on loading a planet-sized Workspace.
- Towers are baked chunk meshes at every distance; the levels of detail are in [City kit](CityKit.md). The ground is baked the same way ([City streets](CityStreets.md)). An impact rebakes the affected chunk meshes from the standing cells and swaps them whole. Received hits and their debris effects queue and are applied a few per frame, in order. Distant landmarks follow the city bearing to the geometric horizon. HUD pins continue to guide manual flight.
- Destruction effects come from `src/client/Controllers/FlightController/Effects.luau`: a fixed bank of particle emitters moved and told to emit, so a hit creates no instances. Counts scale with device tier and load scale. `src/client/Controllers/FlightController/Collapse.luau` schedules them and owns the few thrown debris parts.
- A thrown debris part lands on the walking colliders or the sea under it. Near a walking player it ends as a light physics part for a few seconds, then fades.
- Landmarks and bridge superstructure take damage through the same registry, budget, repair timer and impact packets as towers, keyed by the anchor cell of each site; see [Landmarks](Landmarks.md).
- Cells that fall are baked into one mesh by the skyline worker, from the same shell recipe as the tower, and released once the chunk underneath has been rebuilt without them. The mesh free-falls past the level it lands on and is then destroyed. A fall whose mesh is not ready within two seconds shows effects only (the late mesh is discarded), as does any fall beyond five at once.
- The collapse pool keeps a jolt (collapses within 1,500 studs) and a murk (within 500, or a [breach](FlightFx.md)); camera shake, dust haze and lens dust read only those two.
- Flight actions are disabled while the window is unfocused and enabled again on focus. Disabling resets their state, so a held key cannot stay stuck. The load scale skips unfocused frames, so a throttled background window is not read as a slow device.
- A city course (`Flight.Course`) climbs to `CourseLevel` (520 m, above the 420 m tallest tower) before moving, cruises, and descends vertically within `CourseApproach` of the landing point; any swept contact, move input or arrival clears it. `Flight.Here` hides a trip to where the pilot already is (HUD, Travel).

## Outside the code

- Effect textures live in `assets/images/Effects`. Each is generated on a black background and converted to real transparency by `scripts/prepare-sprites.py` before upload.

## Common changes

- Run `scripts/benchmark-flight.luau` in the Studio command bar during Play. The client measures a climb and boost from spawn. The server measures isolated collision sweeps.
- Change solid building dimensions only in the shared layout; rendering and collision both read it.
- Change how much a hit removes with the punch and shock values in the planet config. Change when a weakened tower collapses with its collapse strength.
- Change the wire layout only in `src/shared/World/ImpactWire.luau`; both sides read it there, and `tests/ImpactWire.luau` covers the round trip.
- Retune an effect in its recipe in the effects file. To change a sprite, rerun `scripts/prepare-sprites.py` on its source image, then `./scripts/sync-assets.ps1`.
- Set the cosmic seed in the planet config. `src/shared/World/Universe.luau` generates the bodies drawn in the sky from orbit; none of them is a destination.

## Known limitations

- The globe uses approximate coastlines and a spherical Earth, and does not show the island's own shape. Detailed surface simulation exists only around Hudson Reach.
- Street life is local presentation without persistent identities: cars are in [Traffic](Traffic.md), pedestrians in [City crowd](CityCrowd.md). Towers regenerate whole after the repair interval or when the shared damage budget is full.
- Falling storeys are presentation only: they sink through what stands below and do not damage it.
- A tower whose record expires while a pilot hovers inside it rebuilds around them.
- Particles have no soft edges, so dust shows a hard line where it meets a wall or the ground.
- Destruction sounds reuse two built-in clips at different pitches.
- Effects were tuned in desktop Studio at the highest tier; lower tiers have not been seen on a phone.
- Sky and globe support a fallback for places with editable image access disabled. Towers fall back to plain boxes.
