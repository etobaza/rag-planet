# Architecture

Systems this game adds on top of the framework in [AGENTS.md](AGENTS.md).

Read this index, then only the docs of the areas you change. [The guide](docs/agents/architecture-docs.md) says what an area doc holds and when to update it.

## Areas

- [Planet flight](docs/architecture/PlanetFlight.md): orbital travel, city streaming, street life, impacts.
- [Island](docs/architecture/Island.md): coast, strait, bridges, districts, sea surface and the loop that keeps pilots near the island.
- [Landmarks](docs/architecture/Landmarks.md): stadium, port, airport, power plant, lighthouse, ferry terminal, and the breakable pieces of landmarks and bridges.
- [On foot](docs/architecture/OnFoot.md): avatars, walking collision. [Flight modes](docs/architecture/FlightModes.md): low and puppet flight, dash, poses. [Flight effects](docs/architecture/FlightFx.md): cone, fireball, wakes, scars, sounds. [Clouds](docs/architecture/Clouds.md): sky clouds.
- [City streets](docs/architecture/CityStreets.md): the street plan, lots, ground meshes and street furniture.
- [City kit](docs/architecture/CityKit.md): text-authored facade modules, their verifier, the textured shells drawn from them and the instance pool near the pilot.
- [Ragdoll sandbox](docs/architecture/Sandbox.md): park playground, its NPCs, tools, toys, gore and sandbox HUD.
- [City folk](docs/architecture/CityFolk.md): city dummies, their server floor, long throws. [City crowd](docs/architecture/CityCrowd.md): far walkers.
- [Dummies](docs/architecture/Dummies.md) and [settings](docs/architecture/DummySettings.md) cover bodies, brains, care, zombies, fights, talk, medic tools and graves.
- [Ring bouts](docs/architecture/RingBouts.md): dummy boxing.
- [NPC presentation](docs/architecture/NpcPresentation.md): how clients animate, voice and show sandbox dummies, and the scan data.
- [Sandbox effects and sound](docs/architecture/SandboxFx.md): gore, particles, marks, projectiles and the sound engine.
- [Sandbox gadgets and Lab](docs/architecture/SandboxGadgets.md): beam and gadget tools, darts, Lab click modes and local time controls.
- [Sandbox tools](docs/architecture/SandboxTools.md): tool catalogue and melee, gun, throw, launcher and explosive families.
- [Tool models](docs/architecture/ToolModels.md): Blender-built held and projectile models, their rig table and runtime loading.
- [Playground](docs/architecture/Playground.md): park layout, its machines, hazard beds, pools, pits, props and the helpers they share.
- [Machine motion](docs/architecture/MachineMotion.md): server-timed motion clients play for machines, benches and peels.
- [Breakables](docs/architecture/Breakables.md): chunked buildings and walls, legacy breakable props, debris and rebuilds.
- [Playground kit](docs/architecture/PlaygroundKit.md): the Blender kit of playground pieces, its data, spawner and far form.
- [Progression and economy](docs/architecture/Progress.md) covers KOs, unlocks, milestones, daily tests, calendar, gifts, stunts, [flight feats](docs/architecture/FlightFeats.md), stickers, saved data, boards, passes and products.
- [World events](docs/architecture/Events.md): one-tap park events, weather and time grades, headlines. [Ambience](docs/architecture/Ambience.md): sound beds and emitters.
- [Interface](docs/architecture/Interface.md): every screen, the HUD per device, windows, toasts, icon atlases. [Multiplayer](docs/architecture/Multiplayer.md): own servers, game list, rooms, codes, invites, PvP.
- [Traffic](docs/architecture/Traffic.md) and [Street props](docs/architecture/StreetProps.md) cover NPC cars and breakable furniture.
- [Vehicles](docs/architecture/Vehicles.md) and [Driving](docs/architecture/Driving.md) cover six drivable vehicles, pads, NPC riders, wheelchairs, wrecks and the driver's client.
- [Animals and pets](docs/architecture/Animals.md) covers pen predators and their staged meals, rescues, opt-in attacks on players, the guard dog, event animals and cat and dog pets.
