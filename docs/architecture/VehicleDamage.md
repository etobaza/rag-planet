# Vehicle damage

How tools and blasts hurt the vehicles of [Vehicles](Vehicles.md), the cars of [Traffic](Traffic.md), and city towers.

## Owns

- `src/server/Services/VehicleService/Parts.luau`: the pieces of a vehicle (panels, glass panes, lamps, tyres), their health, and what a hit or blast does to them.
- `src/server/Services/VehicleService/Wreck.luau`: health, wreck stages, burning and the explosion.
- `src/server/Services/CombatService/Hits.luau`: routes every tool hit and explosion on a vehicle to `VehicleService:Hit` and `:Blast`.
- `src/server/Utils/CityCast.luau`: where a server projectile meets towers, sturdy street props and city ground, which have no server parts.
- `src/client/Controllers/VehicleController/Views.luau`: stage smoke and fire, rim sparks under a flat tyre.

## Outside the code

- A popped wheel's `Axle` carries `Flat`; `src/shared/Sandbox/Drive.luau` drags that wheel.
- Agent vehicles carry `Chauffeur` (UserId of the client driving it), `Path` and `Cruise`.

## Invariants

- A hit harms the piece under it. Glass and lamps shatter at once, a panel has its own health and flies off, a tyre pops only under piercing damage.
- Only panel and bare-body hits reach `Health`, more within reach of the `Engine` mark. Glass, lamp and tyre hits never do.
- A detached panel stays welded and hidden on the server (it carries a `Chunk` index); clients fly a copy with its children through `SandboxRubble` (see [Breakables](Breakables.md)), and repair shows the original again.
- A blast breaks pieces by distance and pushes the chassis from below its near side, so vehicles lift and roll; lighter vehicles fly further. One explosion pushes a vehicle once, however many parts it overlaps.
- Bullets alone never detonate a vehicle: at zero health it burns (stage 3) and the fire finishes it. Any other damage at zero health explodes it at once.
- Pushes on a client-owned vehicle go through `VehiclePush`; an anchored one is woken first (`Loose.Release`).
- Wheels are not raycast targets; shots land on the wheel mesh, which is the tyre piece. A flat is shown by shrinking that mesh and shortening the wheel's spring. Never resize the physical wheel: a resized wheel makes the car gain energy and tumble without end.
- An agent vehicle (`VehicleService:Chauffeur`, `:Idle`, `:Release`, `:Board`, `:Alight`) is never retired for being empty. `Chauffeur` lends it to the nearest walking player's client; with no such client it is parked or anchored.
- `Hits.Explode` is the one way a blast reaches the city: it calls `FlightService:Blast` (towers) and `TrafficService:Blast`. Guns, fire and blasts under `Demolition.Power` leave towers alone.
- The server knows neither where ambient cars are nor simulates loose vehicles, so each blast has one keeper: its owner if near, else the nearest walking player. The nearest kit parked cars become real vehicles lent to the keeper and take the blast a moment later.
- The keeper alone claims ambient cars, by `TrafficCrash` with harm `Blown`, checked against the blasts the server remembers. `TrafficBlast` tells every client near: claims past the caps and other clients' cars are only charred locally.
- Rockets and tank shells pass through ambient cars on the server. The firing client sends `TrafficShell` when its copy hits one, and the server detonates its own projectile there if that is close to its path.
- Cars made real by damage count toward the traffic caps and are removed after a while unless a player took one.
- Tool hits (not bullets or tyre hits), blasts, crashes and rams also dent the body ([Crumpling](Crumple.md)); dents never change health or piece loss.
- `VehicleService.Struck`, `Wrecked` and `Driven` tell the owning system about damage, destruction and a player taking the driver seat. [Wanted](Wanted.md) is the only user.

## Common changes

- Piece health, shares, blast reach and push: `Parts` and `Blast` in `src/shared/Config/Vehicles.luau`.
- What levels towers and how far it reaches: `Demolition` in `src/shared/Config/Planet.luau`. How many cars one blast wrecks: `Blast` in `src/shared/Config/Traffic.luau`.
- A new breakable piece: name the mesh as a panel, `Glass`, or lamp in the vehicle kit; `Build.luau` sorts pieces by name.

## Known limitations

- Ramming a parked car knocks it as a street prop; only shots and blasts make it a real vehicle.
