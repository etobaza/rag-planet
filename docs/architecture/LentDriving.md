# Lent driving

How a vehicle the server lends to a client (police, ambulances, police boats) behaves among other vehicles. The routes and the chase are in [Law vehicles](LawVehicles.md); who may hold a vehicle is in [Vehicle damage](VehicleDamage.md).

## Owns

- `src/shared/Law/Yield.luau`: what the driver does about the vehicles round it: speed cap, steer push, backing out, and passing (`Read`, `Decide`, `Shift`, `Aim`). Pure.
- `tests/Yield.luau`: drives it through parked, askew, oncoming, crossing, convoy, slow-leader and boat cases and fails when two vehicles touch.
- `src/client/Controllers/LawController/Chauffeur.luau`: gathers the vehicles (`snapshot`, `mingle`) and applies the result to the route or chase steering.
- `src/server/Services/VehicleService/Pairing.luau`: which client should hold a lent vehicle that is close to another simulated vehicle. Pure; `tests/Pairing.luau`.
- `src/shared/Config/Law.luau`: `Yield`, and `Marine.Yield` for boats; `Loose.Pair` and `Keep` in `src/shared/Config/Vehicles.luau`.

## Invariants

- Lent vehicles stay solid to each other and to everything else; nothing passes through.
- The driver sees every real vehicle in `workspace.Sandbox.Vehicles` on its level and, on roads, the ambient traffic cars of its own client (`TrafficController:Near`). A vehicle another client simulates is read ahead of its replicated spot by the holder's ping (`Lag`, `LagMax`).
- It follows a leader at a gap, slows by how little side room it has, gives way to crossing traffic from its right, steers off oncoming vehicles, and never reverses into a vehicle behind.
- It passes a standing vehicle by shifting its lane (route) or aiming beside and beyond it (direct chase): at once when seen from `Room` out, else after `Patience`, backing up first when stopped at its bumper. A leader slower than `Slow` of the wanted speed is passed the same way after `Patience`. The shift is held while a standing vehicle is alongside.
- Within `Settle` of its route end, or while boxing a quarry in, it only queues and never passes.
- In a chase the gap is `Tight`, passes start after `Hurry`, and the quarry itself is exempt, so ramming and boxing work as in Law vehicles. A driver that ends up more than `Sunk` inside the quarry backs out.
- Boats use the same rules with `Marine.Yield` and see only real boats.
- `VehicleService:Chauffeur` hands a lent vehicle to the client that already simulates the vehicle it is about to meet: the driver of a player's car within `Pair`, else the holder of an older lent vehicle within `Pair`, kept out to `Keep`. Contacts are then resolved on one client.

## Common changes

- Gaps, patience and pass feel: `Config.Yield`; boats: `Marine.Yield`.
- A new kind of obstacle for the driver: append it to the list in `mingle`.

## Known limitations

- Ambient traffic differs slightly per client, so a driver avoiding its holder's traffic can look off to another player.
- Pairing needs the other client within `CoastReach` of the vehicle; beyond that two holders can still meet.
- Tuned in the test's simple steering model, not in the game's physics.
