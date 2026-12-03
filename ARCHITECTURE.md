# Architecture

Systems this game adds on top of the framework in [AGENTS.md](AGENTS.md).

Read this index, then only the docs of the areas you change. [The guide](docs/agents/architecture-docs.md) says what an area doc holds and when to update it.

## Areas

- [Planet flight](docs/architecture/PlanetFlight.md) covers orbital travel, city streaming, street life and impacts.
- [Island](docs/architecture/Island.md) covers the coast, strait, bridges, districts, the sea surface and the loop that keeps pilots near the island.
- [Landmarks](docs/architecture/Landmarks.md) covers the stadium, port, airport, power plant, lighthouse and ferry terminal, and the breakable pieces of landmarks and bridges.
- [On foot](docs/architecture/OnFoot.md) covers player avatars, the switch between flying and walking, and walking collision.
- [City streets](docs/architecture/CityStreets.md) covers the street plan, lots, ground meshes and street furniture.
- [City kit](docs/architecture/CityKit.md) covers the text-authored facade modules, their verifier, the textured shells drawn from them at every distance and the instance pool next to the pilot.
- [Ragdoll sandbox](docs/architecture/Sandbox.md) covers the park playground, its NPCs, tools, toys, gore and sandbox HUD.
- [City folk](docs/architecture/CityFolk.md) covers real dummies around walking players in the city, their server floor, long throws and the far walkers.
- [Dummies](docs/architecture/Dummies.md) and [settings](docs/architecture/DummySettings.md) cover bodies, brains, care, zombies, fights, talk, medic tools and graves.
- [Ring bouts](docs/architecture/RingBouts.md) covers dummy boxing in the fight ring; written but auto bouts are off until dummies can reach the mat.
- [NPC presentation](docs/architecture/NpcPresentation.md) covers how clients animate, voice and show sandbox dummies, and the scan data.
- [Sandbox effects and sound](docs/architecture/SandboxFx.md) covers client gore, particles, marks, projectiles in flight and the sound engine.
- [Sandbox gadgets and Lab](docs/architecture/SandboxGadgets.md) covers beam and gadget tools, darts, Lab click modes and local time controls.
- [Sandbox tools](docs/architecture/SandboxTools.md) covers the tool catalogue and the melee, gun, throw, launcher and explosive families.
- [Tool models](docs/architecture/ToolModels.md) covers the Blender-built held and projectile models, their rig table and runtime loading.
- [Playground](docs/architecture/Playground.md) covers the park layout, its machines, hazard beds, pools, pits, props and the helpers they share.
- [Machine motion](docs/architecture/MachineMotion.md) covers server-timed motion clients play for machines, benches and peels.
- [Breakables](docs/architecture/Breakables.md) covers the chunked buildings and walls, legacy breakable props, debris and rebuilds.
- [Playground kit](docs/architecture/PlaygroundKit.md) covers the procedural Blender kit of playground toys, structures, hazards and props, its generated data and the server spawner.
- [Progression and economy](docs/architecture/Progress.md) covers KOs and unlocks, milestones, daily tests, calendar, gifts, stunts and stickers, saved data, leaderboards, passes and products.
- [World events](docs/architecture/Events.md) covers one-tap park events, weather and time-of-day grades, and server headlines.
- [Interface](docs/architecture/Interface.md) covers every screen, the HUD per device, windows, toasts, icon atlases and the PvP opt-in.
- [Traffic](docs/architecture/Traffic.md) and [Street props](docs/architecture/StreetProps.md) cover NPC cars and breakable furniture.
- [Vehicles](docs/architecture/Vehicles.md) and [Driving](docs/architecture/Driving.md) cover the six drivable vehicles, pads, NPC riders, wheelchairs, wrecks and the driver's client.
- [Animals and pets](docs/architecture/Animals.md) covers the pen predators and their staged meals, rescues, opt-in attacks on players, the guard dog, event animals and the cat and dog pets.
