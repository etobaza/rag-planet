# Street props

Knocking over and breaking the kit furniture of city streets: lamps, signs, hydrants, bins, trees, shelters, kit parked cars. Placement and far boxes are in [City streets](CityStreets.md); park breakables are in [Breakables](Breakables.md).

## Owns

- `src/shared/Config/StreetProps.luau`: one class (toughness, mass, speed loss, carry) and break kind per street module, mover weights, caps and timings.
- `src/shared/World/PropHits.luau`: the pure hit rules (sweep lead, falls, granted claim speed, speed cut, peak decay), tested by `tests/Knock.luau`.
- `src/shared/World/PropLedger.luau`: prop ids, the downed set with expiry order, and the byte layout of the packets. Tested by `tests/PropLedger.luau`.
- `src/client/Controllers/FlightController/Kit/Knock.luau`: pure footprints of a cell's props, circle, sweep and ray tests against them, and the collider blocks of a knocked piece. Tested by `tests/Knock.luau`.
- `src/server/Services/StreetPropService`: decides every knock. `Fields.luau` caches cell footprints, `Movers.luau` polls vehicles, walkers, pilots and thrown dummies.
- `src/server/Utils/StreetLedger.luau`: the server's downed set, shared with the NPC floor so bodies do not hit props that are down.
- `src/client/Controllers/FlightController/Props.luau`: prediction for the local mover, physics pieces, effects and sound. `Downed.luau` is the client's downed set, read by the pool, the walking colliders and the far-box bake.

## Outside the code

- Packets `StreetProps` (kind byte plus buffer: downs with a launch velocity, ups) `StreetPropSync` (a rate-limited request for the whole downed set at start) and `StreetPropHit` (a client's claim that its own character or vehicle knocked one prop: id and velocity).
- Collision group `StreetProps` for piece colliders: it never collides with `VehicleBody`, `VehicleWheel`, `VehicleRider` or `CityFloor`.
- A prop id is its cell and its index in `Street.Visit` order, the same index the pool and the colliders use.
- Sounds are the existing `World/Break*` keys, chosen per break kind in the config.
- `workspace.Sandbox.StreetProps` is an empty folder whose `Down` and `Last` attributes give the server's downed count and the id it knocked last.

## Invariants

- The server is the only authority. It keeps downed props as ids with an expiry, at most the config limit; a new knock past the limit raises the oldest.
- Power is the mover's flat speed times its weight. A prop falls when its class toughness is under that power; the server uses a lenient factor and the predicting client a strict one.
- A sweep reaches the mover's half length plus a speed-scaled lead ahead of its centre, so a prop is down before the bumper touches its collider. Prediction reads props from the walking colliders' own cells, so every prop that has a collider can be predicted.
- A walking or driving player's knocks are decided from its client's claim, not from a later server sweep: the server grants at most the peak speed it saw for that mover in the last moments (with slack), checks the mover is within reach of the prop, and rate limits claims. The server does not sweep vehicles that have a player driver.
- Sweeps start from where the mover really was at the last poll, so a hitch leaves no gap; a jump longer than 0.6 s of travel counts as a teleport and is not swept.
- Hit sources on the server: claims, driverless and dummy-driven vehicles in `workspace.Sandbox.Vehicles` (swept every poll), low pilots (anything not taller than their flight line), fast or landing dummies, explosions through `Hits.Explode`, gun shots through the fire handler, and `StreetPropService:Strike` for other systems.
- The client predicts only for its own character, the vehicle it sits in and its own low flight. An unconfirmed prediction is rolled back after the predict window.
- A rollback or a server restore never puts a prop back while the local character or vehicle stands within the clear distance of it; it waits, and a new hit on a waiting prop is claimed again.
- Pieces never collide with vehicles, so nothing can wedge under or inside a car; a driven vehicle passing over a resting piece kicks it instead.
- A knocked prop is promoted to physics only on a walking client, inside the nine cells its colliders cover, up to the tier's piece cap; the oldest piece is retired first. Elsewhere it is flung kinematically and sinks away, or is just removed.
- A piece is a pooled rig of one root and two spare blocks joined by welds that are never re-made; a knock only resizes the blocks and moves the weld offsets, because re-enabling weld constraints costs several frames of render cluster rebuilds. The rigs are made one per frame at start, so a contact frame creates nothing.
- The pooled module meshes follow the rig root through one bulk move a frame and only while it moves. Nothing is cloned per knock.
- Pieces never anchor while their ground exists; they sleep. A piece outside the collider cells, or while the player flies, is frozen in place.
- A downed prop is skipped by the pool, loses its walking collider at once, and its far box is rebaked out. Far boxes are baked per stand of two by two cells, so a knock rebakes one stand, after a per-tier delay that coalesces a burst. A prop the pool was showing flushes the burst at once. Rebakes run in their own lane (`mend` in `Skyline.luau`), nearest first.
- A knocked prop's pooled meshes stay standing until that stand's rebake lands (`Skyline.Settled`, capped by `RebakeWait`), then fly, so the far box inside them never shows; the prediction lead hides the wait. A shockwave's cells wait the same way, capped by `ShockWait`.
- A rebaked stand swaps its mesh into the existing part with `ApplyMesh`; adding and destroying mesh parts costs two rounds of cluster rebuilds. A prop whose module has no far box triggers no rebake.
- The server restores a prop after the restore time, and only once no walking player is within the clear distance; a hidden prop restores on its own timer.
- `Hide` removes a prop silently on every client for a caller-chosen time; traffic uses it when a kit parked car becomes a real vehicle. It overrides a predicted knock of the same prop and retires its piece.
- The walking colliders shed the collider of every downed prop whenever the downed set changes, whoever changed it, so a downed or hidden prop never keeps or regains a collider; only restores wait for a clear footprint.
- A driver's vehicle loses the class share of its speed through one impulse per frame, capped below the crash speed, so a knocked prop is never a crash.
- A hydrant or standpipe gushes for a few seconds from one of two pooled streams.

## Common changes

- Make a prop tougher, lighter or fixed: its row in the config; `tests/Knock.luau` fails a street module without a row.
- Add a hit source: call `StreetPropService:Strike(point, radius, velocity, by, weight)` or `:Blast(center, radius, by)`; both return the number knocked.
- Hide or restore one prop: `StreetPropService:Hide(x, z, index, seconds)`, `:Restore(x, z, index)`, `:Down(x, z, index)`; `:Stats()` reports the downed count and cached cells.
- Change how a piece collides: the block picker in the knock module (stem plus the two largest blocks, or the whole bounds).

## Known limitations

- Pieces exist per client: server bodies and vehicles pass through them, and resting poses differ per player.
- Melee and thrown tools do not hit props; guns, explosions, vehicles, bodies and pilots do.
- A prop too tough for the mover's speed still stands as its static collider. A knocked prop the pool was not showing keeps its far box until its stand rebake lands, after the per-tier delay; one whose rebake misses `RebakeWait` shows its far box until it lands.
- A piece stays rigid; props do not split.
- A restored prop pops back for flying players in view; only walkers hold it down.
- Shockwaves still clear furniture by footprint, not through the ledger, so those props return with the towers.
