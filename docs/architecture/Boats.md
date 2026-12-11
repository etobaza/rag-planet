# Boats

## Owns

- `src/shared/Sandbox/Sail.luau`: hull physics (float points, prop thrust, planing, banking, keel grip, swell and wake chop). `Drive.Bind/Apply/Park` hand any row with `Hull` to it, so players and computer drivers use the same calls.
- `src/shared/Config/Boats.luau`: hull tuning (`Hulls`), swell, wake, water routing, marina layout, take limits, server checks and slap sounds.
- `src/shared/World/Water.luau`: pure open-water queries (`Over`, `Shore`, `Level`, `Bound`) and the sea router `Route`, for boats and police launches.
- `src/shared/World/Marina.luau`: which piers carry a marina, the landing, gangway, pontoon and berth boxes, and berth boats. A pier carries one unless a longer pier lies within `Marina.Space` cells; the harbor nearest the park (`Boats.Marina.Harbor`) always does.
- `src/server/Services/MarinaService.luau`: answers `BoatTake` and turns one moored boat real at its berth. It also replicates moored kinds to `ReplicatedStorage.BoatModels`.
- `src/server/Services/VehicleService/Marine.luau`: server legality for hulls (over open water, under the hop ceiling) and the pontoon exit spot.
- `src/client/Controllers/FlightController/Moorings.luau`: the client-drawn marina in two levels. Within `Marina.Show`: landing, railed gangway, pontoon, dock props and bobbing moored copies with the take prompt. Out to `Marina.Far`: the three decks and box stand-ins for free berths.
- `src/client/Controllers/VehicleController/Helm.luau`: bow spray, prop wash, wake marks, hull slap, the helm hint, and floating owned hulls nobody drives.
- `blender/Boats`: the procedural kit for `Speedboat`, `PatrolBoat` (`boats.py`) and the `Dock*` props (`docks.py`), published as `Models.Boats.<Name>`; QA sheets in `blender/Boats/QA`.
- The `Speedboat` and `PatrolBoat` rows in `src/shared/Config/Vehicles.luau`.

## Outside the code

- Moored boats are cloned from `ReplicatedStorage.BoatModels.<Kind>`, which `MarinaService` fills from the model library at start.
- Dock props are cloned from the same folder (`MarinaService` replicates every `Boats.Marina.Props` key). Each value is the centre of the prop's main part from `Boats.json`; update it after a rebuild.
- A boat spawned from a berth carries the `Berth` attribute (`"x,z,index"`); clients hide that berth's moored copy while it exists.
- Hull meshes follow the vehicle kit names: `<Kind>_Body` is the frame and anchor, `Bow`/`SideL`/`SideR`/`Transom` are dentable panels, `Glass`, `TailL`/`TailR` nav lamps, `LampMast`, `LightRed`/`LightBlue` bar lamps on the patrol boat, and `Steering` for the helm pose.
- Sound keys `Vehicle/OutboardIdle`, `OutboardRun`, `InboardIdle`, `InboardRun` (engine layers, `Rpm` 700, 4200, 650, 3600) and `Vehicle/HullSlap` (two variants).

## Invariants

- The kit's model space is the vehicle space: keel bottom at y = 0, bow toward -z. Row `Seats` equal the kit seat markers, `Anchor` is the `Body` bounding-box centre, and `Hulls.*.Prop` is the kit prop marker. Update them together after a rebuild (`blender/Boats/Source/Boats.json`).
- Every hull `Points` entry shares one height, so a boat floats level at `Points[1][2] + Draft` above its keel.
- Sail forces apply only where the chassis is simulated. The holder calls `Drive.Apply` or `Drive.Park` every frame, and `Helm` floats any owned hull left unapplied for 0.1 s.
- The server never trusts the client's water: a driven hull off open water (`Water.Over` with a shore margin) or above `Water.Level + Check.Hop` earns strikes like an overspeed.
- `BoatTake` is rate limited and checked against the berth: whole cell and berth numbers, a walking unseated player within `Take.Reach` of the berth, and a free berth.
- Marinas are found by a spiral scan of `Marina.Scan` new cells per half second, so far ones appear a moment after arriving. A near marina missing a prop template is rebuilt once all have replicated.
- The boat build skips the vehicle dent grid (`RIGID_KINDS` in `build_boats.py`), and `Body` allows the `poke` check because the white deck liner in `Trim` encloses the painted deck.
- Moored copies are presentation only: no collision, nothing replicated, and they reappear only when the camera is over `Marina.Hide` from the berth.
- A seated player never flies: `FlightController` treats any `Humanoid.SeatPart` as walking (no hover, no sea switch), and `FlightService` lands the pilot when the server seats it, so every vehicle prompt works from low flight.
- Leaving a hull tries, in order: firm ground above `Water.Level` beside it, the pontoon (`Marine.Exit`), then the chassis deck. A deck exit uses the `Deck` cue in chassis space and carries the boat's velocity, so the player rides a coasting boat.
- An empty boat is not abandoned while its last driver is within `Check.Stay` (`Marine.Tended`).
- Every marina fits at least two berths: on a short pier the pontoon starts up to 1.6 m past the tip. `tests/Water.luau` checks each marina's quay footway, landing, gangway and pontoon clear of other land, berth water, way out past the tip and spacing.
- Marinas cost the server nothing until a take: `MarinaService` has no loop, and a taken boat counts against `Vehicles.Caps.Global` plus `Marina.Most` room.

## Common changes

- Retune a hull: edit `Boats.Hulls`, then run `lune run tests/Sail.luau`, which reports rest, top speed, turns, drops, wakes and wrecks for both hulls at 20 and 60 Hz.
- Add a hull kind: add a model to `blender/Boats/Tools/boats.py`, run `blender/Boats/Tools/build_all.py` in background Blender, publish with `scripts/export-models.ps1` (`-Publish Boats`), then add a `Vehicles` row with `Library = "Boats"` and a `Hull`.
- Moor another kind: add it to `Boats.Marina.Kinds`.
- Route a computer-driven boat: cache `Water.Route(from, to)` once, then steer with `Drive.Apply` toward each waypoint.

## Known limitations

- Pontoons and gangways are client parts, so other players' characters and server raycasts do not see them. Exits use `Marine.Exit` to land on the pontoon.
- An abandoned boat coasts while its last driver's client holds it, then freezes in place, and is removed `AbandonOutside` after that driver moves beyond `Check.Stay`. It does not tow itself back to the berth.
- Freezing a client-owned hull that is still moving leaves the client's copy where it was, a ping's travel ahead of the server's, so hulls coast to rest instead of freezing on exit.
- A wrecked boat sinks only while a client simulates it. Once frozen, it waits at its depth until the wreck timer removes it.
- Pontoons do not ride the swell. Moored copies bob on `Sail.Swell` but ignore wake chop.
