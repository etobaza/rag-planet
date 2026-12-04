# Traffic

NPC sedans, bicycles and scooters on the streets, parked cars to drive away, and taking, ramming and shooting traffic. See also [City streets](CityStreets.md), [Vehicles](Vehicles.md), [City folk](CityFolk.md) and [Street props](StreetProps.md).

## Owns

- `src/shared/World/Roads.luau`: the street plan's lane graph: lanes, junctions, signals, signs, exits, legs and turn curves. Pure; `tests/Roads.luau`.
- `src/shared/Traffic/Roster.luau`: who drives where: each car id's closed circuit of legs and its timetable. Pure; `tests/Roster.luau`.
- `src/shared/Traffic/Fleet.luau`: the driver simulation along a circuit: schedule keeping, following, right of way, obstacles, hazards, moods and wrecks. Pure; `tests/Fleet.luau`.
- `src/shared/Config/Traffic.luau`: vehicles, personalities, density, per-tier budgets, tunables.
- `src/shared/Traffic/Slots.luau`: which kit modules are parked cars, their paint and the pose a real car takes in their slot.
- `src/client/Controllers/TrafficController`: `Host.luau` fills the fleet from the roster, steps and prunes it; `Show.luau` draws it in two tiers and ranks who gets a full model; `Rigs.luau` builds full models with crew, wheels and lamps; `Cast.luau` bakes the fallback boxes; `Take.luau` aims the take prompt; `Voices.luau` voices the nearest full models; `init.luau` feeds obstacles and hazards and handles knocks, rams, driver hits and hand-overs.
- `src/server/Services/TrafficService.luau`: validates takes, promotions and dummy hits, spawns the real vehicle through `VehicleService`, places the driver and publishes the detail and far models.

## Outside the code

- `ReplicatedStorage.TrafficModels` holds a static copy of each dressed real vehicle model (painted parts carry `Paint`) and the far models `CarLod`, `BicycleLod`, `ScooterLod`, each with `Ready`. `Refused` names the last refused request and why.
- Client parts live in `workspace.Traffic`, whose attributes `StepMs`, `PeakMs`, `SimMs`, `DrawMs`, `Agents`, `Detail`, `Fluid` cover the last 2 s.
- Packets: requests `TrafficTake` (car id, pose) and `TrafficPark`, answered with a boolean; events `TrafficCrash` (car id, pose, velocity, token, harm 0 ram, 1 heavy car hit, 2 driver hit, 3 hard driver hit) and `TrafficHit` (car id, dummy, speed).
- A real vehicle made from a traffic car carries `TrafficId`; a promoted wreck also `Traffic` (token) and `TrafficOwner` (UserId).

## Invariants

- Each client simulates and draws ambient traffic at no server cost, all deriving the same cars from the roster: a car id is a street segment and a slot; kind, paint, driver, circuit and timetable are pure functions of the city seed.
- A circuit is the shortest closed route from the car's home segment on the lane graph, with some turns hidden per car so circuits differ. The timetable is periodic: a signal circuit starts when its last signal turns green and lasts whole signal cycles, so a car's scheduled spot is a pure function of server time.
- A client adds a car when its scheduled spot enters reach, unless it would land on or cut off another car, and drops it beyond. The car chases its schedule, so clients that built it at different times converge: within 8 m for ~90% of cars; queued cars differ until they catch up.
- A car stops at a signal where its timetable stops, even on a green about to end, and leaves with it. It stops on amber if it can brake in time; a bold driver may run it. One a cycle late slips its schedule by a cycle.
- Signal phases are a pure function of server time. A junction with three or more arms is controlled: signals where an avenue or wide street meets, else all-way stops, one axis at a time, that let a waiting cross street in.
- Following looks along the route, so a car stopped round a corner is seen. On one street the car behind yields to one merging into or across its lane.
- A car enters a controlled junction only when its path clears the remaining path of each car inside from another approach; a left turn also waits for close oncoming straight cars until waved through. A car boxed in a junction for seconds ignores crossing cars.
- A car moves sideways only while moving forward; a stopped one never slides.
- Obstacles: walking players, dummies and real vehicles at street level. Hazards: shockwaves, tower hits and a fast low pilot; cars inside a blast are wrecked and thrown, cars near one flee or stop, and a car waits at a junction whose exit is closed.
- A car driving into a dummy in its lane claims `TrafficHit`; the server rechecks roster, range, lane and rate at the dummy's spot, caps the speed and rams it like a real vehicle, credited to whoever handled it within 6 s.
- The simulation runs at a fixed low rate; drawing extrapolates each visible car, unseen cars slowly. Full models move every frame, easing out tick corrections (`Mend`).
- Drawing has two pooled tiers: the far model out to the tier's reach, and full models for the top-ranked cars by camera distance now and a moment ahead, cars out of view ranked later and holders kept by a margin. One spare per kind in use is built ahead.
- Only full models are heard: the tier's top `Voices.Count` in rank each hold a pooled loop (row `Voice`, `AudioController:Drone`), kept `Keep` ranks longer, faded before a drop and at the tier's reach. Wrecked, empty and taken cars lose it; pitch and level follow speed.
- Every kind's far mesh is a published two-mesh model: `_Body` takes the paint, `_Trim` keeps its colours and holds the cycle rider. It is placed from its `_Trim` bounds. Until one replicates that kind uses baked box meshes.
- A full model is preloaded and built in the background inside its parented shell, so no part falls at the hidden depth. Only a finished one is placed, so collision never precedes the visible car.
- The shell carries the vehicle's real mass and is unanchored with the car's velocity before the player's vehicle touches it. A car only passed re-anchors and blends back to its lane; one knocked off its path or tipped is a wreck.
- A wreck is promoted: the client sends `TrafficCrash`; the server checks the roster (car exists, near its schedule, no real twin), range, lane, rate and caps, then spawns a real vehicle lent to that client, which hides it until owned, then copies its local pose and velocity onto it.
- Clients drop an ambient car while a real vehicle with its `TrafficId` exists and a while after; it returns only out of sight.
- Local shots and swings are traced against full models; a cycle also by its rider's box (`Ram.Rider`), a driver hit. A light body hit makes the driver flee by car; a driver or heavy hit promotes the car with harm set: it stops as a real car and the driver flees or tumbles out, taking the tool's damage on a driver hit.
- No dummy sits in a traffic vehicle on the server; the driver is adopted beside it (`Driver.Door`; cycles `Dismount`).
- The server decides takes: a walking player in reach, not in a vehicle and under the caps, and a car passing the roster checks.
- A taken parked car is hidden with `StreetPropService:Hide` for the parked time.
- Kit parked cars use the `CarLod` meshes in the pool; beyond it they are baked quads in the stand mesh (City streets).

## Common changes

- Add a vehicle: a traffic config row, a `<Model>Lod` builder in `blender/Vehicles/Tools/lod_rework.py` and a box list in `Cast.luau`; the model must exist in the vehicles config.
- Car count: `Roster.Density`; the per-tier counts only shrink the reach. Circuit length or variety: `Roster.Hops`, `Span`, `Shuffle`.
- Traffic reaches real vehicles only through `VehicleService:Spawn`, `:Seat`, `:Lend`, `:Remove`, `:Showpiece`, `:Strike`; dummies through `CityFolkService:Adopt` and `NpcService:Culprit`.

## Known limitations

- Cars ignore far walkers; only pooled signal poles show the phase.
- Only local shots and swings at full models count; explosions reach traffic only as shockwaves.
- Far riders are grey; cycle riders never bail; no buses or parking manoeuvres.
