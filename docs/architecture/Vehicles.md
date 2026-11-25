# Vehicles

## Owns

- `src/shared/Config/Vehicles.luau`: one row per vehicle (speeds, mass, health, camera, steering, ram and crash numbers, geometry, seats, sounds, paints), the gun, pads, rider lanes, caps and timings.
- `src/shared/Sandbox/Drive.luau`: binds a vehicle's wheel constraints and drives them; used by the driving client and by the server for riders and wheelchairs.
- `src/server/Services/VehicleService`: builds and pools vehicles, pads, seating for players and dummies, driver validation, rams, crushes, dodges, crash damage, wreck stages, the tank gun, NPC riders and wheelchairs.
- `src/client/Controllers/VehicleController`: local driving, chase camera and FOV, turret aim, touch pad, and presentation of nearby vehicles (engine and skid sounds, skid and track marks, smoke and fire, turret and fork joints, shell tracers).
- `blender/Vehicles`: the six vehicle models, built by `blender/Vehicles/Tools/build_all.py` and published as `Models.Vehicles.<Kind>`.

## Outside the code

- Vehicle models load at runtime through `src/server/Utils/ModelLibrary.luau`; until they are synced, vehicles show their plain physics parts.
- Sounds are read from `SoundService.Sfx.Vehicle` keys `CarEngine`, `TruckEngine`, `TankEngine`, `MopedEngine`, `Skid`, `Horn`, `Bell`, `Crash`, `Thud` and `Cannon`; a missing key is skipped.
- Vehicle model attributes (server-set): `Kind`, `Health`, `Stage` (0 to 3), `Wrecked`, `Driver` (UserId), `Yaw` and `Pitch` (tank turret, degrees), `Dressed`, `Full`.
- NPC attributes set here: `Riding` (vehicle kind while seated), `Dodge` (server time a car side-step ends), `Task` (`Push` while helping with a wheelchair), `Wheelchair` (vehicle id fetching it).
- Collision groups `VehicleBody`, `VehicleWheel` and `VehicleRider`; seated dummies use `VehicleRider` so their limbs never fight the chassis.

## Invariants

- Wheels are constraint physics: one cylindrical constraint per wheel (suspension slide, motor and steering by rotating its mount attachment) plus one spring; bikes add an upright align, tracked vehicles a yaw torque.
- The driver's client owns the whole vehicle and simulates it; the server checks speed and jumps every 0.1 s, takes the vehicle back after repeated breaches, and re-asserts the driver's ownership.
- Idle vehicles are server-owned and sleep; a vehicle abandoned outside the playground is anchored at once, because the server has no city collision there, and is removed after its timeout.
- Rams, crushes, crash damage and wrecks are decided on the server from replicated motion; players are only knocked (`SandboxKnock`), dummies are hurt through `NpcService:Hit`.
- Damage from any tool lands in the model's `Health` attribute (through `Hits.Prop`) and goes through the same wreck stages as crash damage.
- A dummy dropped within 6 studs of a free seat is seated; a downed dummy rides as a welded ragdoll and sits up when it recovers.

## Common changes

- Retune a vehicle: its row in the vehicles config; add one by adding a row, a model collection in `blender/Vehicles/Tools/vehicles.py`, and rebuilding and publishing.
- Move the pad row or rider lanes: call `VehicleService:Pad(kind, cframe)` or `VehicleService:Lane(points)` before or after start; the first `Pad` call replaces the default pads.
- Other systems read `VehicleController:IsDriving()`, `:IsRiding()`, `:Kind()`, `:Scoped()` and `:Press(name)`, and server code calls `VehicleService:Eject(player)` before teleporting a player.

## Known limitations

- Truck and tank are free; there are no vehicle passes.
- Wheelchair helpers walk behind a self-propelled chair; they do not physically push it.
- A dummy thrown out of a vehicle outside the playground has no server ground under it.
