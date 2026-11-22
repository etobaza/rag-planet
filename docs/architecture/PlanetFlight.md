# Planet flight

## Owns

- Perigee is a flight sandbox. Every pilot starts above Hudson Reach and can steer freely or follow a course to a city, the Atlantic shelf, Earth orbit or a celestial destination.
- `src/shared/Config/Planet.luau` owns city anchors, world scale and streaming budgets. World coordinates use radians and metres. Local +X is east and −Z is north.
- `src/shared/World/CityLayout.luau` defines the deterministic structure shared by rendering and hit detection.

## Invariants

- Manual thrust predicts locally on each rendered frame and reconciles against timestamped server positions. The server advances flight on a fixed timestep. A pilot sends thrust, boost and navigation intent. The server sweeps the path through city plots and decides which structures collapse.
- Destruction is shared within the running server. Entering a district replays its active ruins. Ordered changes are batched by district, and each hit can evict the oldest ruin in constant time. Nearby suits use bounded, spatially filtered snapshots. Street actors, articulated suit motion and debris are local presentation.
- Low-altitude geometry lives in a bounded tangent frame. Orbital geometry uses scaled space. Neither depends on loading a planet-sized Workspace.
- Street detail preloads along the flight path. Baked skyline chunks represent the same seeded plots and setbacks as the street models. Impacts replace only affected chunks with geometry that omits ruined plots. Distant landmarks follow the city bearing to the geometric horizon. HUD pins continue to guide manual flight.
- The server times boost under thrust. Tumbling carries momentum through swept tower contacts. Manual tumble lasts until recovery or a new course.

## Outside the code

- `Workspace.Rig` can override the white R15 pilot stored in `ServerStorage.FlightRig`. The server supplies the pilot to all clients and generates a standard R15 if both sources are missing.

## Common changes

- Run `scripts/benchmark-flight.luau` in the Studio command bar during Play. The client measures a climb and boost from spawn. The server measures isolated collision sweeps.

- Modify the city catalog to change destinations and procedural seeds. Update both `src/client/Controllers/FlightController/CityBlocks.luau` and the shared layout when changing solid building dimensions.
- Set the cosmic seed in the planet config. `src/shared/World/Universe.luau` keeps Solar System destinations fixed and generates the distant groups.
- Bind flight actions in `src/shared/FlightInputs.model.json`. Touch buttons and telemetry belong to the FlightDeck screen.

## Known limitations

- The globe uses approximate coastlines and a spherical Earth. Detailed surface simulation is concentrated around the three city anchors.
- Traffic and pedestrians follow procedural routes. They have no persistent identities. Buildings regenerate after the repair interval or when the shared ruin budget is full.
- Celestial destinations are flybys. Galaxy spacing and interstellar travel speeds are compressed for the demo.
- Window materials, sky and globe support a fallback for places with editable image access disabled.
