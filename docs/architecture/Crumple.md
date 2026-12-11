# Crumpling

Vehicles dent and crumple where they are hit. [Vehicle damage](VehicleDamage.md) still owns health, wreck stages and piece loss; this area only shapes the body.

## Owns

- `src/server/Services/VehicleService/Dents.luau`: turns crashes, rams, tool hits, blasts and `VehicleService:Dent` strikes into dents, writes the `Dents` attribute, clears it, and reports pileups.
- `src/shared/Sandbox/Crumple.luau`: pure dent maths shared by server, client and `tests/Crumple.luau`: encoding, merging, sizing, impact location, the deformation field and the cabin keep-out.
- `src/shared/Config/Crumple.luau`: every tunable.
- `src/client/Controllers/VehicleController/Crumple.luau`: tracks tagged models, predicts dents on cars this client simulates, picks which cars get mesh dents, runs the one mesh worker and the per-frame ease.
- `src/client/Controllers/VehicleController/CrumpleMesh.luau`: EditableMesh link (copied from a kept per-mesh template), incremental aim, eased steps, scrape tint and restore of one panel.
- `src/client/Controllers/VehicleController/CrumpleHang.luau`: hoods, doors, bumpers and lids hanging wrong, wheels out of true, bike forks bent.
- `src/client/Controllers/VehicleController/CrumpleFx.luau`: sparks, paint chips, radiator steam, crunch sound and driver shake on a new dent.
- `blender/Vehicles/Tools/vehiclekit.py` `DENT_GRIDS`: which panels are densified so they can bend, for hero vehicles and the law ground vehicles (`blender/Law/Tools/lawkit.py` passes `dense` for kind `vehicle`).

## Outside the code

- Tag `Crumple`: every VehicleService vehicle (`Build.Create`) and the playground crash car (`src/server/Services/PlaygroundService/Toys/CrashCar.luau`).
- Attribute `Dents` on the tagged model: 15 characters per dent, up to `Limit` dents, written only on impact and coalesced for `Flush` seconds, nil when pristine.
- Sound key `Vehicle/Crunch` (three variants), played through the vehicle audio hook.
- EditableMesh needs the experience setting "Allow Mesh / Image APIs" (Creator Dashboard, Configure, Settings; or Studio Game Settings, Security). Without it every link fails and clients fall back to hangs only.
- `src/server/Services/TrafficService.luau` dents a car promoted by a ram through `VehicleService:Dent`.

## Invariants

- The server decides every dent through the attribute, so every client ends on the same shape and nothing is sent per frame. A client that simulates a car (its driver) guesses that car's dent from its own physics with the same `Crumple.Jolt` and `Crumple.Impact`; a guess is dropped once a server dent covers it, or after `Expire`.
- A crash is the velocity change over `Jolt` seconds from the first big jump, rebound excluded, on the server and the guessing client alike. `Dents.Crash` samples every fast tick, before the moving check.
- New dents ease in over `Ease` (fast out, `Overshoot`); corrections and guess refinements ease over `Settle`. FX fire on the impact frame. A new hit blends from the shape on screen.
- The deformation is a function of position in the vehicle frame only, so neighbouring panels, glass and trim move together and never poke through each other.
- No vertex is pushed into the cabin cell (seats plus `Margin`); the cabin side gives less than the crumple zones (`Cabin`, `Zone`).
- Physical parts never move or resize. Wheels tilt through their `WheelMesh` weld, hangs swap a panel's WeldConstraint for a client `CrumpleHang` Weld, and a linked panel's collision is rebuilt from the undeformed mesh.
- `Wreck.Repair` clears dents, which covers respawn, pool reuse and retire; clients put the original mesh back.
- Mesh dents are capped by `Slots` per `Pace.Tier`, nearest first within `Range` (kept until `Keep`). The vehicle the player is in takes the first slot and is linked whole before any hit. Tier 1 gets hangs only.
- The first link of a mesh downloads it (0.4 to 0.65 s); later links copy the kept template (about 1 ms), which lives while any panel of that mesh is linked and `Hold` seconds after. Link starts, aim and ease steps all yield within `Budget` per frame, and only vertices within `Crumple.Reach` of a changed dent are recomputed.
- A nil EditableMesh (memory budget) pauses mesh dents for `Retry`; three failing cars in a row disable them for the session. Nothing retries per frame.
- A linked panel hidden for debris stops deforming and is never destroyed by restore: its flying copy shares the EditableMesh, which is freed once the copy is gone.
- Bullets never dent. Law vehicles never report a pileup.
- A hard crash (at least `CrashSpeed`) of two vehicles within `Pileup` reports one `LawService:Trouble("Pileup")`.

## Common changes

- Dent sizes per source: `Crash`, `Tool`, `Blast`, `Ram` and `Shapes` in `src/shared/Config/Crumple.luau`.
- How much a kind gives: `Give` (the tank barely dents); bikes, scooters and wheelchairs only bend (`Bend`).
- Hang angles: `Hang`. Mesh dent slots per tier: `Slots`.
- A new vehicle deforms smoothly only if its panels are dense: add them to `DENT_GRIDS` and rebuild; parts named `Hood`, `Trunk`, `Tailgate`, `Bumper*`, `Door*`, `Gate*` also hang by name.
- A new damage source: pass it through `VehicleService:Hit` or `:Blast`, or call `VehicleService:Dent(model, from, speed)`.

## Known limitations

- The truck is over the 15,000 hero triangle budget after densifying; law ground vehicles sit under the 11,000 law budget.
- Ambient traffic never dents; a car dents once it is promoted to a real vehicle.
- Helicopters are not tagged and never dent.
- Cars this client does not simulate dent when the server's `Dents` arrives (about 0.35 s after impact in Studio), plus about 0.1 s to link, or the download time on the first link of that mesh.
- A guess can sit up to about 0.2 studs off the server dent at corners; the difference eases over `Settle`.
