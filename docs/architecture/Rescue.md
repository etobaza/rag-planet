# Hospital, medics and ambulances

## Owns

- `src/server/Services/RescueService/Fleet.luau`: casualty scan, ambulance dispatch and each run's state machine (`src/shared/Rescue/Dispatch.luau`).
- `src/server/Services/RescueService/Crew.luau`: paramedic steps on scene: approach, treat, stretcher, load.
- `src/server/Services/RescueService/Ward.luau`: admission, discharge, hospital staff and player deliveries at the door.
- `src/server/Services/RescueService/Route.luau`: road routes for ambulances, reusing the law pursuit graph.
- `src/server/Services/RescueService/Gear.luau`: dresses crew and staff with the `Rescue` kit and builds the stretcher prop.
- `src/shared/Rescue/Triage.luau`: worst-first order, fleet size and the next treatment for a body.
- `src/server/Services/NpcService/Medic.luau`: the medic brain and `NpcService:Hire`/`:Direct`.
- `src/client/Controllers/RescueController/Beacons.luau`: ambulance lamps and siren.

## Outside the code

- Ambulance attributes: `Rescue`, `Lights`, `Siren` (sound `Rescue/<Siren>`), plus the shared `Chauffeur`, `Path`, `Cruise` driven by the law chauffeur client.
- Crew and staff carry `Medic = true`; the law service treats harming them as `MedicAssault`.
- Patient attributes: `Waiting` and `Busy` (`Rescue`, `Stretcher`, `Admitted`) while claimed; `Admitted` and `Despawn` while inside the hospital.
- Lamps are any parts named `Light*` on the ambulance model; names sorted alternate in two groups. The vehicle build dims `LightRed`/`LightBlue`, so `Beacons` lights them in bright colours by name.
- Routes: to the hospital `Curb.Road` → `Curb.Path` → the deepest free bay in `Bays`; away from it from the bay along `Exit.Path`, then a road plan from `Exit.Road`.
- The stretcher prop is pivoted on the ground under an invisible carrier; the patient lies supine on `Hips` and the medics hold `GripFoot` (rear medic) and `GripHead`.
- Ambulances never raise or count toward a `Pileup` trouble (`VehicleService/Dents.luau`); the scene's `Accident` trouble covers the run.
- Speech keys: `MakeWay`, `Assess`, `Lift`, `Handover`, `TakeCover`, `Discharged`.
- Sound key `Rescue/Wail` (looping wail, `Tier` Far; faster and lower than `Law/Siren`).
- Hospital geometry comes from `src/shared/World/Hospital.luau`; the vehicle row `Ambulance` and kit models `Rescue/<Name>` come from the hospital kit work.
- The `blender/Rescue` master publishes `Models.Rescue.<Name>`, with marks and gear offsets in the generated `src/shared/Rescue/Kit.luau`: vehicle `Ambulance`; props `Stretcher`, `DripStand`, `OxygenCart`, `Defibrillator` (wall box), `SceneCone`, `SceneSign`; gear `MedicCap` or `ScrubCap` (Head), `MedicVest` or `Stethoscope` (UpperTorso, never both), `MedicBag` (RightHand).
- Stretcher marks, in stretcher space with the origin at the bottom centre and the head toward -Z: `Head`, `Hips`, `GripHead`, `GripFoot`; the legs are a separate `Stretcher_Legs` mesh. Ambulance marks: `Stretcher` (loaded stretcher origin), `Bench`, `Doors`, `Lamp`.
- The `Ambulance` row (`Library = "Rescue"`, listed in `Vehicles.Rescue`, never on pads) seats driver, passenger and two box chairs; `tests/RescueVehicles.luau` keeps seats at least 2 + `Dispatch.Patients`.
- Kit colours are baked into the meshes, so never tint them. The wheelchair is `Vehicles/Wheelchair`.

## Invariants

- Caps: `Dispatch.PerPlayer` and `Dispatch.Global` runs, `Dispatch.Patients` per ambulance; a pile-up gets a second ambulance.
- Medics wait (`Hold`/`Cover`) while a wanted player is near the scene and never attack anyone.
- Treatments are real `NpcService:Treat` calls; patients in transit get the same care, because a rider who dies is thrown from the seat.
- Without an `Ambulance` row or a road route, two paramedics come on foot instead.
- Ambulances move only while a player holds them (`Vehicles.CoastReach`), so the planned route is cut to start within reach of a player and `Dispatch.Reach` stays near that range.
- A stolen or wrecked ambulance turns the run into a foot run; patients aboard are put down and an empty ambulance is removed.
- Far from any hospital, or out of every player's reach, patients aboard respawn as healthy city folk and the ambulance is removed.
- Admission respawns the patient (same identity, healthy) hidden and non-solid at a `Wait` spot; discharge restores collisions and relocates them outside the door. A patient who cannot be relocated (player-spawned) is discharged on the spot.
- Crew and nurses end an accident with the `Crew` ending (patient `Thanks`, watchers clap), so no `Self` relief follows.
- Nothing runs or costs at rest: the loop sleeps at `Rest` and the stretcher frame hook exists only while a stretcher does.

## Common changes

- Change timings or caps: `Dispatch`, `Crew` and `Hospital` in `src/shared/Config/Rescue.luau`.
- Change what medics do first: `Triage.Next` in `src/shared/Rescue/Triage.luau`, with `tests/Accidents.luau`.

## Known limitations

- Traffic only brakes for the ambulance as an obstacle; there is no siren pull-over, and a stopped traffic car beside a parked row can pin the ambulance for a while.
- An ambulance that drives beyond every player's reach (for example to the hospital while the player stays behind) ends the run and is removed in view.
- Medics walk beside the stretcher; they have no grip pose.
- No wheelchair fetch and no helicopter; the helipad is scenery.
- The stretcher is an invisible anchored carrier moved each frame; it does not collide.
- Patients ride in the box chairs; the ambulance `Stretcher` mark is unused.
