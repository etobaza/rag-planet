# Architecture

Map of the systems this game adds on top of the framework in [AGENTS.md](AGENTS.md). Each area has one doc in the docs/architecture folder.

Read this index, then only the docs for the areas you are changing. [docs/agents/architecture-docs.md](docs/agents/architecture-docs.md) says what an area doc holds and when to update it.

## Areas

- [Planet flight](docs/architecture/PlanetFlight.md) covers orbital travel, city streaming, street life and impacts.
- [Island](docs/architecture/Island.md) covers the coast, strait, bridges, districts, the sea surface and the loop that keeps pilots near the island.
- [Landmarks](docs/architecture/Landmarks.md) covers the stadium, port, airport, power plant, lighthouse and ferry terminal, and the breakable pieces of landmarks and bridges.
- [On foot](docs/architecture/OnFoot.md) covers player avatars, the switch between flying and walking, and walking collision.
- [City streets](docs/architecture/CityStreets.md) covers the street plan, lots, ground meshes and street furniture.
- [City kit](docs/architecture/CityKit.md) covers the text-authored facade modules, their verifier, the textured shells drawn from them at every distance and the instance pool next to the pilot.
