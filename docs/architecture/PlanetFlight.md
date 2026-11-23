# Planet flight

## Owns

- Perigee is a flight sandbox. Every pilot starts above Hudson Reach and can steer freely or follow a course to a city, the Atlantic shelf, Earth orbit or a celestial destination.
- `src/shared/Config/Planet.luau` owns city anchors, world scale, impact sizes and streaming budgets. World coordinates use radians and metres. Local +X is east and −Z is north.
- `src/shared/World/CityLayout.luau` defines the deterministic structure shared by rendering and hit detection, including the structural lattice every tower snaps to.
- `src/shared/World/Structure.luau` owns the damage cells of one tower: carving, support, tracing and merged boxes. `src/shared/World/ImpactWire.luau` owns the byte layout of impact packets.
- Close-up facades are a separate area: [City kit](CityKit.md).

## Invariants

- Manual thrust predicts locally on each rendered frame and reconciles against timestamped server positions. The server advances flight on a fixed timestep. A pilot sends thrust, boost and navigation intent. The server sweeps the path through city plots and decides which cells break.
- Damage is per structural cell, never per mesh. The server keeps one bit per cell for each damaged tower and creates no geometry. A hit carves cells, then unsupported or overloaded cells fall.
- The server replicates each hit as its shape, quantized before it is applied. Clients run the same carve and support code on the same numbers, so both sides hold identical cells. Full cell masks travel only when a pilot enters a district.
- A pilot can fly through cells that are gone. A tower with a damage record collides by its cells, an intact tower by its box.
- Destruction is shared within the running server. Changes are batched by district in order. A new hit refreshes a tower's repair timer, and the oldest damaged tower is evicted in constant time when the budget is full.
- Nearby suits use bounded, spatially filtered snapshots. Street actors, articulated suit motion and debris are local presentation.
- Low-altitude geometry lives in a bounded tangent frame. Orbital geometry uses scaled space. Neither depends on loading a planet-sized Workspace.
- Towers are baked chunk meshes at every distance; the levels of detail are in [City kit](CityKit.md). Street blocks stream only ground, parks and street detail. An impact rebakes the affected chunk meshes from the standing cells and swaps them whole. Received hits and their debris effects queue and are applied a few per frame, in order. Distant landmarks follow the city bearing to the geometric horizon. HUD pins continue to guide manual flight.
- The server times boost under thrust. Tumbling carries momentum through swept tower contacts. Manual tumble lasts until recovery or a new course.

## Outside the code

- `Workspace.Rig` can override the white R15 pilot stored in `ServerStorage.FlightRig`. The server supplies the pilot to all clients and generates a standard R15 if both sources are missing.

## Common changes

- Run `scripts/benchmark-flight.luau` in the Studio command bar during Play. The client measures a climb and boost from spawn. The server measures isolated collision sweeps.
- Modify the city catalog to change destinations and procedural seeds. Change solid building dimensions only in the shared layout; rendering and collision both read it.
- Change how much a hit removes with the punch and shock values in the planet config. Change when a weakened tower collapses with its collapse strength.
- Change the wire layout only in `src/shared/World/ImpactWire.luau`; the server and client both read it from there, and `tests/ImpactWire.luau` covers the round trip.
- Set the cosmic seed in the planet config. `src/shared/World/Universe.luau` keeps Solar System destinations fixed and generates the distant groups.
- Bind flight actions in `src/shared/FlightInputs.model.json`. Touch buttons and telemetry belong to the FlightDeck screen.

## Known limitations

- The globe uses approximate coastlines and a spherical Earth. Detailed surface simulation is concentrated around the three city anchors.
- Traffic and pedestrians follow procedural routes. They have no persistent identities. Towers regenerate whole after the repair interval or when the shared damage budget is full.
- Falling storeys are presentation only: they sink through what stands below and do not damage it.
- A tower whose record expires while a pilot hovers inside it rebuilds around them.
- Celestial destinations are flybys. Galaxy spacing and interstellar travel speeds are compressed for the demo.
- Sky and globe support a fallback for places with editable image access disabled. Towers fall back to plain boxes.
