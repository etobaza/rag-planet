# Vehicles

## Owns

- `src/shared/Config/Vehicles.luau`: a row per vehicle (speeds, mass, health, camera, steering, ram/crash numbers, geometry, seats, sounds, paints), gun, pads, rider lanes, caps, timings.
- `src/shared/Sandbox/Drive.luau`: binds a vehicle's wheel constraints and drives them; used by the driving client and by the server for riders and wheelchairs.
- `src/server/Services/VehicleService`: builds and pools vehicles, pads, seating for players and dummies, driver validation, rams, crushes, dodges, crash damage, wreck stages, the tank gun, NPC riders and wheelchairs.
- `src/client/Controllers/VehicleController`: local driving (see [Driving](Driving.md)), touch pad; nearby vehicles' engine/skid sounds, marks, smoke, fire, turret and fork joints, tracers.
- `blender/Vehicles`: the six vehicle models, built by `blender/Vehicles/Tools/build_all.py` with axle and panel checks and published as `Models.Vehicles.<Kind>`.

## Outside the code

- Vehicle models load at runtime through `src/server/Utils/ModelLibrary.luau`; until they are synced, vehicles show their plain physics parts.
- Sounds come from `SoundService.Sfx.Vehicle` (engine loops `V8Idle`/`Low`/`Mid`/`High`/`Off`, `TankIdle`/`Drive`, `MopedLow`/`High`, `Pedal`; `Skid`, `Horn`, `Bell`, `Crash`, `Thud`, `Cannon`); a missing key is skipped. Engine loops carry `Rpm` (recorded RPM) and a loudness-evening `Volume`.
- Vehicle model attributes (server-set): `Kind`, `Health`, `Stage` (0 to 3), `Wrecked`, `Driver` (UserId), `Yaw` and `Pitch` (tank turret, degrees), `Dressed`, `Full`.
- NPC attributes set here: `Riding` (vehicle kind while seated), `Dodge` (server time a car side-step ends), `Task` (`Push` while helping with a wheelchair), `Wheelchair` (vehicle id fetching it).
- Collision groups `VehicleBody`, `VehicleWheel`, `VehicleRider` and `VehicleClear`; seated dummies use `VehicleRider` so their limbs never fight the chassis.

## Invariants

- A hub's local X follows the tire axle; its cylindrical constraint slides along the mount's suspension axis, and steering rotates the mount around it.
- Suspension uses springs when enabled. Bicycle and scooter use a rigid fork whose axle mount and fork joint share a raked steering axis through the hub; bikes stand by an align constraint (`Upright`), tracked vehicles turn with yaw torque.
- The car and truck's optional `Steering` mesh is centred on the handwheel pivot; nearby clients turn it from the front axle angle.
- Sedan and monster truck seat two in front (the sedan's rear bench is trim); the rest seat one.
- Road door meshes carry `Frame` and `Glass` children; the fixed `Glass` mesh holds the front and rear windows.
- A detached panel stays welded and hidden on the server (it carries a `Chunk` index); clients fly a copy with its children through `SandboxRubble` (see [Breakables.md](Breakables.md)), and repair shows the original again.
- Axle, seat and visual pivots agree with the [Blender fit](../../blender/Vehicles/References/Fit.json); the tank lowers its seat weld to the tested R15 crown height. Seated players and dummies use VehicleRider collision.
- Clients pose R15 hands on grips and feet on pedals, floor or rests; forks, pedals, casters and tank rollers articulate locally, and moving tanks circulate tread shoes.
- Engines are an RPM model (`Engine.Rpm`, `Engine.Mix`): row `Rpm` is idle to redline; loops are pitched by RPM over their recorded RPM and crossfaded by RPM and throttle; engines run only when manned or rolling.
- Bikes and scooters turn by a yaw controller toward the bicycle-model rate from the front wheel's real heading, with grip on the rear axle's slide; tracked vehicles get grip at the centre. Lean stays under about 10° (more makes the wheels scrub).
- Car and truck carry a non-colliding `Ballast` part low in the frame (row `Ballast` = share of body mass, height) so they do not roll over.
- The chassis has `RootPriority` 10, so a seat weld moves the rider onto the seat; with the rider's root as assembly root it yanked a light vehicle to the standing rider, wheels off their axles.
- Skid and track marks are trails on client markers raycast under the rear wheels, drawn only while a tyre touches the ground.
- The driver's client owns and simulates the vehicle; the server checks speed and jumps every 0.1 s, takes it back after repeated breaches and re-asserts ownership.
- Exits: the server picks a spot (`Seating.Exit`: seat side, other side, behind, front, 2 studs past the bounding box, on raycast ground with room for a character; else the roof), pivots there and cues the owner (`Exit`), whose client applies it once `SeatPart` is nil (else it snaps back).
- `Drive.Park` brakes every wheel and zeroes yaw torque and grip after its last `Apply` (left set, they spin a parked vehicle). The driver's client parks on leaving too, as its motor settings never reach the server. Takeoff waits until it is out of the seat, or flight lifts the vehicle.
- A left vehicle coasts: its last driver's client, which has the city's ground, keeps it for `Timing.Coast` while that player is walking or in low flight within `CoastReach`. Once it rests (or `Loose.Tumble` later) the server takes it, or anchors it where it has no ground (outside the playground). A hit, blast or oncoming vehicle wakes an anchored one (`Loose.Release`), lent to the hitter or nearest walker.
- `VehicleService/Loose.luau`: a bike that crashes, is hit or is left at speed loses `Upright` and falls on its invisible `Guard` bar, which collides only while fallen; mounting rights it. Server impulses on a client-owned vehicle go through `VehiclePush`.
- A pad refills only once its spawn box is empty.
- The server decides rams, crushes, crash damage and wrecks from replicated motion; players are knocked (`SandboxKnock`), dummies hurt via `NpcService:Hit`.
- Tool damage lands in `Health` (`Hits.Prop`) with the crash wreck stages.
- A dummy dropped within 6 studs of a free seat is seated; a downed one rides as a welded ragdoll and sits up on recovery. A hit (`Hit` attribute) or death unseats a rider: upright ones step out at the exit spot, limp ones tumble from it. Rider collision is `Ragdoll.Ride`, which ragdolling keeps.
- A thrown or tumbling rider spends its short clear window in `VehicleClear`, which ignores vehicles but not floors; `VehicleRider` ignores the server city floor, so a server-simulated body in it falls through the street.
- Models are pooled and reused, so per-use state on a model must be cleared on `VehicleService.Removed(model)` (fired on every despawn); `TrafficService` clears its tags and record there.

## Common changes

- Retune in the vehicles config; meshes and mounts: [rework references](../../blender/Vehicles/References/Readme.md). Rebuild with `python blender/Vehicles/Tools/build_all.py --save`, run `./scripts/qa-vehicles.ps1`, stage with `./scripts/export-models.ps1 -Stage Vehicles`.
- Changing the tank belt: keep the path in `VehicleController/TankTreads.luau` on the authored belt (first ring of each shoe at 0.45 shoe of travel, before the tank scale in `special_rework.py`); the client scales it by the wheel radius.
- Pads and rider lanes: `VehicleService:Pad(kind, cframe)` / `:Lane(points)` before or after start; the first `Pad` call replaces the defaults.
- Others read `VehicleController:IsDriving()`, `:IsRiding()`, `:Kind()`, `:Scoped()`, `:Press(name)`; server code calls `VehicleService:Eject(player)` before teleporting a player and `:Strike(dummy, kind, direction, speed, by)` to ram a dummy without a vehicle.

## Known limitations

- `Row.Pass` names the perk a driver needs: Truck `MonsterTruck`, Tank `Tank`. Without it the server refuses the driver seat and prompts the pass (a `Locked` notice while its id is 0), and the client relabels that Drive prompt `Unlock`. Passenger seats stay free.
- Wheelchair helpers walk behind a self-propelled chair; they don't push it.
- A dummy thrown from a vehicle outside the playground has no server ground.
