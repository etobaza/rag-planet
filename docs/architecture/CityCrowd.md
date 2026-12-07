# City crowd

Far walkers: the drawn pedestrians of the streets, and how one becomes a real [city dummy](CityFolk.md).

## Owns

- `src/client/Controllers/FlightController/Streets.luau`: far walkers, seven instanced copies of the dummy rig's meshes each (`Mannequin.luau`), on the walk network of `Footpaths.luau`. `Pedestrian.luau` holds their types.
- `src/client/Controllers/FlightController/Heirs.luau`: which walkers ask to become real, and the swap.
- `src/client/Controllers/FlightController/Tumble.luau`: the fall of a struck walker. Pure; `tests/Tumble.luau`.
- `src/client/Controllers/CityFolkController.luau`: aim, shots, melee, rams and blasts against walkers.
- `src/server/Services/CityFolkService/Strikes.luau`: the server side of a hit on a walker; the caps and tunables are in `src/shared/Config/CityFolk.luau`.

## Outside the code

- Walker parts live in `workspace.Perigee.Surface.StreetLife`; the jointed suits of the closest walkers in `StreetCast`.
- Requests `FolkPromote` and `FolkStrike`, answered with the dummy's `Npc` id, or 0 when refused.
- Model attribute `Heir`: the UserId a dummy was cast for, cleared after `HeirSeconds`. That client shows it without the fade-in.

## Invariants

- Nobody in view near the player disappears. A walker leaves only unseen (behind the camera, behind a tower or past `WalkerOpen`), or in the frame its heir arrives at its spot; a granted request alone hides nothing. A city dummy that fades out upright is replaced by a walker.
- Walkers within `PromoteNear` of where the player walks, or in the lane of a driver, ask to become real. With `Crowd` real dummies already near, only those within `CrowdTouch` ask.
- The server checks distance, walk lane, `Elbow` room, rate and caps, and casts a pristine dummy nobody sees before it builds one. Builds are at least `CastGap` apart.
- A hit walker sends `FolkStrike`. The server casts a dummy at that spot (up to `StrikeExtra` over the quota, or after burying an unseen corpse) and deals the hit itself: a tool through `CombatService:Land` with its usual checks, a ram at the speed of the vehicle that player drives, a blast only if the server recorded one there.
- A refused or over-limit strike still drops the walker as a drawn body, removed once unseen.
- At most `BlastFolk` walkers of a blast become real; the rest fall, up to `Fallers` at once and `BlastStagger` apart, because toppling a crowd in one frame spiked phones.
- Parts moved a second are the cost of the crowd, more than the Luau. `WalkerSteps`, `WalkerPause` and `Suits` cap them per tier; raise none without measuring a phone.
- Suits are pooled and sewn `SuitStitch` parts a frame. No walker owns a connection or a raycast.
- A walker's head is a plain Part carrying the rig head's mesh and face, never a skinned MeshPart: moving or fading one rebuilds its render cluster, several milliseconds a frame at boost speed.
- Crossing 420 m reparents every walker part, so a fast pilot keeps only `RushWalkers` and tier 1 stays at 32.
- Only a spawn or teleport (`BurstSeconds`) fills the view at once. Walkers wasted behind the camera or towers are recycled to where the player looks, and leave the space within `WalkerHide` of other walking players.

## Common changes

- Hit walkers from a tool: `Strike.Folk` in the tool families, as guns, melee and the saw do.
- Blast walkers: any blast through `src/server/Services/CombatService/Hits.luau` reaches `CityFolkService:Blast` and the clients' `Wire.Blast` effect.

## Known limitations

- Thrown tools, beams, fire and launchers without a blast pass through a walker until it is real.
- With the street already full of visible bodies no slot is free: further victims fall as drawn bodies only their client sees and nothing can hit again.
- Plain walkers are stretched rig meshes with only the walk gait.
