# City folk

## Owns

- `src/server/Services/CityFolkService`: real dummies around every walking player outside the park, the server collision they stand on, and long throws. `Floor.luau` builds and pools the collision cells, `Routes.luau` plans walking legs, `Arcs.luau` flies, splats and smashes thrown bodies.
- `src/server/Services/NpcService/City.luau`: the city extension of `NpcService`: `NpcService:Home(model, home)` supplies sidewalk legs, escape points and physics ownership; `NpcService:Remove(model)` removes one silently.
- `src/client/Controllers/FlightController/Footpaths.luau`: the walk network of a cell (sidewalk lanes, corners, crossings, park and plaza paths, bench seats), built from the street plan and furniture placements. Tested by `tests/Footpaths.luau`.
- `src/client/Controllers/FlightController/Solids.luau`: the collision boxes of a cell (slabs, tower, works, furniture), shared by the player's colliders and the server floor.
- `src/client/Controllers/FlightController/Streets.luau`: far walkers (instanced copies of the dummy rig's meshes, built by `Mannequin.luau`); cars are in [Traffic](Traffic.md).
- `src/client/Controllers/CityFolkController.luau`: draws bodies in flight from their arc attributes.
- `src/shared/Sandbox/Toss.luau`: the arc formula and its attributes; `src/shared/Config/CityFolk.luau`: budgets and numbers.

## Outside the code

- Model attributes: `City` (a city dummy), `Despawn` (fade out, read by the NPC controller), and `ArcFrame`, `ArcVelocity`, `ArcFall`, `ArcSpin`, `ArcTime` while a body flies an arc (server time).
- The `CityFloor` collision group collides with NPC bodies but not with `Pilots`. Its parts live in `workspace.Sandbox.CityFloor`, whose `Live` and `Made` attributes give the part counts.
- The server requires `Solids` and `Footpaths` from `StarterPlayer.StarterPlayerScripts`, because the city kit they read lives with the client. They are pure and deterministic.
- `FlightService:Ruin(city, x, z)` returns a standing wreck, so the floor and arcs see the same damaged towers as clients.

## Invariants

- Near players the city shares the park's greetings, conversations, injury reactions, witnessing, surrender and care. Those behaviors take priority over sidewalk routes. Playground errands and burials stay in the park.
- City dummies count against `NpcLimit`; the service keeps `Reserve` slots free for players' own spawns and fades the farthest out when the park needs them.
- Each walking player gets up to `PerPlayer` dummies, faded out beyond `Keep` from every walking player. A new one stands 120 to 230 studs away only when a tower hides it; otherwise it starts in the `SpawnOpen` ring, where its fade cannot be read.
- A far walker that comes within `Promote` of the local walking player asks the server (`FolkPromote`) to become a real dummy at its spot; the server checks the distance, the walk node and the caps, retires that player's farthest city dummy if full, and the walker fades out as the dummy fades in.
- A refused walker fades out too, and none is drawn within `WalkerClose` of the local walking player, so no stand-in is seen at walking distance. A city dummy that fades out is replaced by a far walker at the same spot.
- A player's own spawn outside the park needs city floor under the point (built on demand), `SummonRoom` headroom and a height within `SummonStep` of the cell's walk network (no roofs), or sends `NoGround`. It joins the city folk and counts toward the nearby player's `PerPlayer`, keeps the spawner's cap and settings, and is not restored once removed.
- Dummies walk only between nodes of built cells and within reach of a player. They cross at drawn crossings, enter parks and plazas by their gates, pause at corners and hubs, and sit 30 to 45 s on benches.
- A city bench admits one sitter. It uses the park's seated pose, anchored root and stand-up transition even when its street furniture is streamed out.
- The physics owner of a calm city dummy is the nearest walking player within `OwnerReach` (kept until another is `OwnerSwitch` closer), whose own colliders cover it, or the server. A grab lease or a get-up is never overridden.
- The server builds collision only for cells near walking players, around every NPC outside the park, and in pockets where a body lands. Cells and furniture expire after `Linger` seconds without demand; parts are pooled and capped at `Parts`, and furniture stops first.
- The server floor uses the same boxes as the walking player's colliders, damaged towers included, so a body behaves the same whichever side simulates it.
- A body leaving the park, stranded over unbuilt cells, or faster than `ArcSpeed` becomes an arc: anchored on the server, traced once against towers, works, the park, slabs and the sea, and drawn by clients from five attributes. It is released into physics just before it lands, inside a pocket built there.
- A facade hit under `SplatSpeed` splats, slides down, bounces off the awning height and lands; a faster one smashes in, thuds three times and comes out of the lobby door. A sea landing splashes and removes the body.
- Far walkers are client-only. They stay visible around the local player and are hidden only within `WalkerHide` of other walking players. They keep the rig's face, start ahead of the pilot's velocity, outside the camera's view or beyond `WalkerOpen`, and follow the same walk network, so they never enter towers.
- A far walker's head is a plain Part carrying the rig head's mesh and face texture, never a copy of the skinned MeshPart: moving or fading a skinned part rebuilds its render cluster, which cost several milliseconds a frame when walkers recycle at boost speed.

## Common changes

- Hand a body to the city: `CityFolkService:Launch(model, velocity)`; listen to `CityFolkService.Landed(model, kind, point)` with kinds Ground, Park, Sea, Splat (a slow facade hit, before the slide), Smash and Caught. `CityFolkService:Pocket(position, seconds)` builds a floor on demand; `CityFolkService:Floored(position)` says whether one exists. `CityFolkService:Adopt(position)` spawns a city dummy at a spot, as traffic does for an ousted driver.
- A player's city spawn: `CityFolkService:Ground(point)` finds the spot, `Summon(spot, player)` spawns there.
- Change crowd size, spawn ring, budgets or arc numbers in `src/shared/Config/CityFolk.luau`.
- Change where dummies may walk or sit in `Footpaths.luau`; the test fails a node or path that stands in a tower or furniture, floats over the road or a crossing that leads nowhere.
- `CityFolkService:Stats()` reports cells, furniture, parts, dummies and arcs.

## Known limitations

- The server floor skips knocked street props but not blast footprints, so a body can hit furniture that a shockwave hid on clients. It uses merged heap boxes without skirt or wall remnants and sheds heap detail first under its part cap.
- Vehicle collision groups ignore the server floor; vehicles in the city collide only on the driving client.
- Smashing through a facade does not carve the window cell.
- Far walkers use seven stretched meshes of the dummy rig and only the walk gait; real dummies replace them near players.
