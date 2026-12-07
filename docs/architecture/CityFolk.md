# City folk

## Owns

- `src/server/Services/CityFolkService`: real dummies around every walking player outside the park, the server collision they stand on, and long throws. `Floor.luau` builds and pools the collision cells, `Routes.luau` plans walking legs, `Arcs.luau` flies thrown bodies, `Strikes.luau` lands hits on far walkers.
- `src/server/Services/NpcService/City.luau`: the city extension of `NpcService`: `NpcService:Home(model, home)` supplies sidewalk legs, escape points and physics ownership; `NpcService:Remove(model)` removes one silently; `NpcService:Relocate(model, spot)` moves one that is `Pristine` (unhurt, unowned) instead.
- `src/client/Controllers/FlightController/Footpaths.luau`: the walk network of a cell (lanes, corners, crossings, park and plaza paths, bench seats), built from the street plan and furniture. Tested by `tests/Footpaths.luau`.
- `src/client/Controllers/FlightController/Solids.luau`: the collision boxes of a cell (slabs, tower, works, furniture), shared by the player's colliders and the server floor.
- `src/client/Controllers/CityFolkController.luau`: draws bodies in flight from their arc attributes. The far walkers it hits are in [City crowd](CityCrowd.md).
- `src/shared/Sandbox/Toss.luau`: the arc formula and its attributes; `src/shared/Config/CityFolk.luau`: crowd, spawn, budget and arc numbers.

## Outside the code

- Model attributes: `City` (a city dummy), `Despawn` (fade out, read by the NPC controller), and `ArcFrame`, `ArcVelocity`, `ArcFall`, `ArcSpin`, `ArcTime` while a body flies an arc (server time).
- The `CityFloor` collision group collides with NPC bodies but not with `Pilots`. Its parts live in `workspace.Sandbox.CityFloor`, whose `Live` and `Made` attributes give the part counts.
- The server requires `Solids` and `Footpaths`, pure and deterministic, from `StarterPlayer.StarterPlayerScripts`, where the city kit lives.
- `FlightService:Ruin(city, x, z)` returns a standing wreck, so the floor and arcs see clients' damaged towers.

## Invariants

- Near players the city shares the park's greetings, conversations, injury reactions, witnessing, surrender and care, which take priority over routes. Playground errands and burials stay in the park.
- City dummies count against `NpcLimit`; the service keeps `Reserve` slots free for players' own spawns. When the park needs slots, the farthest city dummy nobody can see fades out.
- Each walking player gets up to `PerPlayer` dummies, not counting the first `Bodies` fallen ones, or an equal share when slots run short, faded out beyond `Keep` from the line to where they are heading. A pristine one rests up to `RestSeconds` to be relocated rather than respawned, one per `SpawnGap`: building and destroying rigs stuttered the server during drives.
- A dummy starts on a sidewalk lane, ahead of a moving player, behind a tower or past `SpawnOpen`. Only for `ArriveSeconds` after a spawn or teleport may it start in the open from `ArriveNear`. Beyond `Gather` it avoids legs that lead away.
- A player's own spawn outside the park needs city floor under the point (built on demand), `SummonRoom` headroom and a height within `SummonStep` of the cell's walk network (no roofs), or sends `NoGround`. It joins the city folk and counts toward the nearby player's `PerPlayer`, keeps the spawner's cap and settings, and is not restored once removed.
- Dummies walk only between nodes of built cells within reach of a player; with no other way on, or blocked for 4 s, they turn back. They cross at drawn crossings, enter parks and plazas by their gates, pause at corners and hubs unless crowded, and sit 30 to 45 s on benches.
- Each dummy and far walker keeps its own `KeepRight` distance off the node line, within each node's `Room`, so opposite directions do not meet.
- A city bench admits one sitter, posed and anchored as in the park even when its furniture is streamed out.
- A dummy in a player's view is never relocated, shed or buried to free a slot: `unseen` needs a tower between, or the asking player's own view turned away.
- After an ownership change the server repeats the walk order (`handover`), or a new owner leaves the dummy standing for up to 4 s.
- The physics owner of a calm city dummy is the nearest walking player within `OwnerReach` (kept until another is `OwnerSwitch` closer), whose own colliders cover it, or the server. A grab lease or a get-up is never overridden.
- The server builds collision only for cells near walking players, around every NPC outside the park, and in pockets where a body lands. Cells and furniture expire after `Linger` seconds without demand; parts are pooled and capped at `Parts`, and furniture stops first.
- The server floor uses the walking player's collider boxes, damaged towers included, so both sides simulate a body alike.
- A body leaving the park, stranded over unbuilt cells, or faster than `ArcSpeed` becomes an arc: anchored on the server, traced once against towers, works, the park, slabs and the sea, and drawn by clients from five attributes. It is released into physics just before it lands, inside a pocket built there.
- A facade hit under `SplatSpeed` splats, slides down, bounces off the awning height and lands; a faster one smashes in, thuds three times and comes out of the lobby door. A sea landing splashes and removes the body.
- A cruising player (`src/shared/Utils/Cruising.luau`: flying above `FlyHeight` or faster than `FlySpeed`) gets no promotions, and no new dummies or server floor unless about to land (`LandSeconds`).

## Common changes

- Hand a body to the city: `CityFolkService:Launch(model, velocity)`; listen to `CityFolkService.Landed(model, kind, point)` with kinds Ground, Park, Sea, Splat (a slow facade hit, before the slide), Smash and Caught. `CityFolkService:Pocket(position, seconds)` builds a floor on demand; `CityFolkService:Floored(position)` says whether one exists. `CityFolkService:Adopt(position)` spawns a city dummy at a spot, as traffic does for an ousted driver.
- A player's city spawn: `CityFolkService:Ground(point)` finds the spot, `Summon(spot, player)` spawns there.
- Change where dummies may walk or sit in `Footpaths.luau`; the test fails a node or kept-right path in a tower or furniture or over the road, a bench nobody can leave, and a crossing that leads nowhere or through a parked car.
- `CityFolkService:Stats()` reports cells, furniture, parts, dummies and arcs.

## Known limitations

- The server floor skips knocked street props but not blast footprints, so a body can hit furniture that a shockwave hid on clients. It uses merged heap boxes without skirt or wall remnants and sheds heap detail first under its part cap.
- Vehicle collision groups ignore the server floor; vehicles in the city collide only on the driving client.
- Smashing through a facade does not carve the window cell.
