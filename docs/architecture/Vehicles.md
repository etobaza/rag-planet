# Vehicles

## Owns

- `src/shared/Config/Vehicles.luau`: one row per vehicle (speeds, mass, health, camera, steering, ram and crash numbers, geometry, seats, sounds, paints), the gun, pads, rider lanes, caps and timings.
- `src/shared/Sandbox/Drive.luau`: binds a vehicle's wheel constraints and drives them; used by the driving client and by the server for riders and wheelchairs.
- `src/server/Services/VehicleService`: builds and pools vehicles, pads, seating for players and dummies, driver validation, rams, crushes, dodges, crash damage, wreck stages, the tank gun, NPC riders and wheelchairs.
- `src/client/Controllers/VehicleController`: local driving, chase camera and FOV, turret aim, touch pad, and presentation of nearby vehicles (engine and skid sounds, skid and track marks, smoke and fire, turret and fork joints, shell tracers).
- `blender/Vehicles`: the six vehicle models, built by `blender/Vehicles/Tools/build_all.py` with axle and panel checks and published as `Models.Vehicles.<Kind>`.

## Outside the code

- Vehicle models load at runtime through `src/server/Utils/ModelLibrary.luau`; until they are synced, vehicles show their plain physics parts.
- Sounds are read from `SoundService.Sfx.Vehicle` keys `CarEngine`, `TruckEngine`, `TankEngine`, `MopedEngine`, `Skid`, `Horn`, `Bell`, `Crash`, `Thud` and `Cannon`; a missing key is skipped.
- Vehicle model attributes (server-set): `Kind`, `Health`, `Stage` (0 to 3), `Wrecked`, `Driver` (UserId), `Yaw` and `Pitch` (tank turret, degrees), `Dressed`, `Full`.
- NPC attributes set here: `Riding` (vehicle kind while seated), `Dodge` (server time a car side-step ends), `Task` (`Push` while helping with a wheelchair), `Wheelchair` (vehicle id fetching it).
- Collision groups `VehicleBody`, `VehicleWheel` and `VehicleRider`; seated dummies use `VehicleRider` so their limbs never fight the chassis.

## Invariants

- A wheel's hub local X axis follows the tire axle. Its cylindrical constraint slides along the chassis mount's suspension axis, and steering rotates the mount around that axis.
- Suspension uses springs when enabled. The bicycle and scooter use a rigid fork, with the axle mount and fork joint sharing a raked steering axis through the hub. Bikes stay upright with an align constraint, and tracked vehicles turn with yaw torque.
- The car and truck's optional `Steering` mesh is centered on the handwheel pivot. Nearby clients animate it from the front axle angle.
- The sedan and monster truck seat two people side by side in the front cabin. The sedan's rear bench is cabin trim. Each other vehicle seats one.
- Road door meshes carry their own `Frame` and `Glass` children. The fixed `Glass` mesh contains the front and rear windows.
- A detached panel stays welded and hidden on the server (it carries a `Chunk` index); clients fly a copy with its children through `SandboxRubble` (see [Breakables.md](Breakables.md)), and repair shows the original again.
- Cockpit view uses the seated avatar's eye position and the standard camera controls, with the driver's body visible below the eye. Scope mode uses its own view above the tank hull.
- Vehicle axle, seat and visual pivot positions agree with the [Blender fit](../../blender/Vehicles/References/Fit.json). The tank offsets its engine seat weld down to match the tested R15 crown height. Seated players and dummies use VehicleRider collision.
- Clients pose R15 drivers' hands on the grips and seated players' feet on the pedals, floor or rests. Cycle forks and pedals, chair casters and tank rollers articulate locally. Nearby moving tanks circulate tread shoes over the authored path.
- The driver's client owns the whole vehicle and simulates it; the server checks speed and jumps every 0.1 s, takes the vehicle back after repeated breaches, and re-asserts the driver's ownership.
- Idle vehicles are server-owned and sleep; a vehicle abandoned outside the playground is anchored at once, because the server has no city collision there, and is removed after its timeout.
- Rams, crushes, crash damage and wrecks are decided on the server from replicated motion; players are only knocked (`SandboxKnock`), dummies are hurt through `NpcService:Hit`.
- Damage from any tool lands in the model's `Health` attribute (through `Hits.Prop`) and goes through the same wreck stages as crash damage.
- A dummy dropped within 6 studs of a free seat is seated; a downed dummy rides as a welded ragdoll and sits up when it recovers.

## Common changes

- Retune live vehicles in the vehicles config. The [rework references](../../blender/Vehicles/References/Readme.md) describe the meshes and mounts. Rebuild with `python blender/Vehicles/Tools/build_all.py --save`, run `./scripts/qa-vehicles.ps1`, then stage with `./scripts/export-models.ps1 -Stage Vehicles`.
- When changing the tank belt profile, keep the tread path in `src/client/Controllers/VehicleController/TankTreads.luau` aligned with the authored belt. The samples are the first ring of each shoe at 0.45 shoe of travel before the uniform tank scale in `special_rework.py`. The client scales the path and shoes by the physical wheel radius.
- Move the pad row or rider lanes: call `VehicleService:Pad(kind, cframe)` or `VehicleService:Lane(points)` before or after start; the first `Pad` call replaces the default pads.
- Other systems read `VehicleController:IsDriving()`, `:IsRiding()`, `:Kind()`, `:Scoped()` and `:Press(name)`, and server code calls `VehicleService:Eject(player)` before teleporting a player.

## Known limitations

- Truck and tank are free; there are no vehicle passes.
- Wheelchair helpers walk behind a self-propelled chair; they do not physically push it.
- A dummy thrown out of a vehicle outside the playground has no server ground under it.
