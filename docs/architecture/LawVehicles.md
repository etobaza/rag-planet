# Law vehicles

The ground vehicles and helicopters that carry the units of [Wanted](Wanted.md).

## Owns

- `src/server/Services/LawService/Motor.luau`: sends, routes, parks, recalls and removes ground vehicles, seats their crews and runs the chase of a driving player.
- `src/server/Services/LawService/Blocks.luau`: roadblocks and their spike strips.
- `src/server/Services/LawService/Air.luau`: helicopter flight round towers, damage zones, rams and crashes.
- `src/shared/Law/Chase.luau`: the driver's maths: path following (`Steer`) and the chase of a moving vehicle by role (`Slot`, `Hunt`); `Pursuit.luau` finds where a vehicle is on its path.
- `src/client/Controllers/LawController/Chauffeur.luau`: drives the law vehicles lent to this client.
- `src/client/Controllers/LawController/Beacons.luau`: lightbars and sirens.
- `src/client/Controllers/LawController/Air.luau`: helicopter model, glass, seated crew, damage smoke, crash motion.
- `src/shared/Sandbox/Seated.luau`: the seated pose used for drawn crew.
- `src/shared/Config/Law.luau`: `Fleet` crews, `Chase` driving, `Hunt` chase and `Hunt.Block` roadblocks, `Air` zones; handling, seats and health are the `Vehicles.Law` rows of `src/shared/Config/Vehicles.luau`.

## Outside the code

- Ground vehicles are real vehicles in `workspace.Sandbox.Vehicles` (see [Vehicles](Vehicles.md)) with `Law` (fleet name), `Lights`, `Siren`, while driven `Chauffeur`, `Path`, `Cruise`, and while chasing `Hunt` (the quarry's user id) and `Role`.
- `workspace.Sandbox.Law`: spike strip props, and one invisible anchored hit box per helicopter with `Model`, `Paint`, `Air`, `State`, `Target`, `Spot`, `Breakable` (hull), `Stage`, `Canopy`, `Pilot`, and when going down `Crash`, `Land`, `Until`.
- `ReplicatedStorage.LawModels`: the helicopter and street props replicated from the `Law` Blender kit. Ground vehicle kits load through `VehicleService` like any vehicle.
- Lightbar lamps are the kit meshes named `LightRed` and `LightBlue`.

## Invariants

- A law vehicle is a normal physical vehicle: it collides, rams, takes [part damage](VehicleDamage.md), burns and wrecks. Its crew are real units in its seats; the first is the driver.
- How a lent vehicle treats other vehicles is in [Lent driving](LentDriving.md).
- A player taking the driver seat steals it (`CarTheft`): the crew gets out and it becomes an ordinary car.
- The server has no city ground, so a law vehicle moves only while a nearby walking player's client holds it. That client follows `Path`, slows and veers for what its rays see ahead, reverses when stuck and rights itself when flipped.
- With no holder for `Chase.Lost` seconds a driving vehicle is removed, and the wave sends another from a road near the target; while its quarry flies it stops instead and the crew gets out. Nothing moves kinematically.
- A vehicle stops when it arrives, makes no progress for `Chase.Stall` seconds, loses its driver or catches fire; the crew then gets out. The route is replanned when the target moves `Chase.Shift` studs.
- A parked vehicle is recalled when its crew lost the target far away: the crew walks back, boards and drives on. A wave recalls a parked vehicle whose fleet it does not list, so higher stars replace lower tiers. Vehicles stop `Spacing` studs apart.
- Damage by a player is `LawAssault`, a wreck `LawWreck`; gang vehicles earn a notice instead.
- While the wanted player drives, vehicles chase instead of parking (`Hunt`): the holder follows a road `Path` re-planned every `Hunt.Reroute` seconds until it sees the quarry within `Hunt.Direct`, then steers at it by `Role`: 1 rams and eases off in contact (`Touch`, `Ease`), 2 and 3 flank and cut in, 4 passes and brakes. Chasing vehicles drive a boosted copy of their row (`Boost`, `Surge`), with catch-up top speed (`Rubber`, `Cap`) when more than `Near` behind.
- A chase vehicle facing away from its slot, as after the quarry passes head-on, brakes before it turns at full lock (`Hunt.Turn`), and slows for sharp bends.
- Until the heat is searching, dispatch and routes use the driver's live position (`Motor.Known`), not the last sighting.
- Chase vehicles spawn inside holder reach: in `Hunt.Ring`, or with no road node there further out, entering the route part way (`Pursuit.Tail`). About `Hunt.Front` of them come from ahead; the rest start behind in `Hunt.Tail`, already rolling (`Launch`, `LaunchAt`) with `VehicleService:Ease` holding off crash damage for `Fresh` seconds.
- A quarry slower than `Hunt.Slow` within `Hunt.Box` is boxed in by role slots, each from the side it is already on (`Flip`); after `Hunt.Hold` the crews get out. A driver slower than `Hunt.Crawl` with a lawful vehicle within `Box`, or an arresting officer within reach plus `Door`, fills the cuff meter at any star level and is busted. A quarry that drives off again recalls the crews.
- A vehicle with its driver aboard and a clear line from above its roof counts as seeing the player.
- From `Hunt.Block.Stars`, two vehicles park across the road `Block.Near` to `Far` ahead with solid spike strips in the gaps; any player vehicle crossing a strip has `Tyres` tyres popped once through `VehicleService:Puncture`. A quarry on a flat tyre is boxed from a higher speed and rammed rather than eased off (`Hunt.Flat`). Their crews (`Block.Crew` each) are outside the wave budget. The vehicles join the chase once the quarry is within `Pass` studs or the block times out.
- Helicopters are moved by the server and hit through `LawService:Shot`. Cockpit hits break the canopy, then the pilot (dive); tail hits end in a spin; engine hits count extra; an empty hull falls. Blasts hit the hull. Each crash ends in an explosion at the landing point.
- The spotlight beam is drawn by each client and ends at the first surface between the helicopter and the player. It follows the hit box's `Spot`, eased on clients: the player while seen, else the last sighting, then a widening spiral round it while the search runs (`Air.Search`).
- A helicopter carries no gun: it spots. It never enters a tower box: it slides along faces, shrinks its orbit in street canyons and climbs over towers lower than `Air.Over`, or any tower when stuck.
- A helicopter speeds up by `Air.Accel` and, once near its target, holds station: its orbit centre follows at `Follow` to `Speed` by distance (`Catch`) and its height eases by `Lift`. That is what lets a flying player reach it.
- A player whose path crosses a helicopter box faster than `Air.Ram.Speed` destroys it (`LawWreck`).

## Common changes

- New fleet row: `Config.Fleet` with a `Model` from `Vehicles.Law`. New vehicle model: a row in the vehicles config with `Library = "Law"` and the model in the `Law` Blender kit, named like the other vehicle kits.
- Driving feel: `Config.Chase`; top speed and grip are the vehicle row's.

## Known limitations

- Off a road route a chasing vehicle only steers at a quarry it can see; behind buildings it follows roads. Barriers are unused.
- Vehicles follow roads only; one that cannot reach the player stops short and its crew continues on foot.
- Around a player who only flies high no client holds the vehicles, so they stop where they are and the crews continue on foot.
- Helicopter crew are drawn by clients and cannot be hit as bodies; the pilot is a cockpit zone.
- Sirens play for the nearest two to four moving vehicles, by device tier.
