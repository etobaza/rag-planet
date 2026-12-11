# On foot

## Owns

- `src/client/Controllers/FlightController/Walker.luau`: the player's own avatar: held and posed in puppet flight, handed to the default Roblox character controls while walking or flying low (`Soar.luau`, see [Planet flight](PlanetFlight.md)).
- `src/client/Controllers/FlightController/Pilot.luau`: places a puppet avatar and poses it through `Poses.luau`.
- `src/client/Controllers/FlightController/Wingmates.luau`: other pilots in flight, drawn as copies of their avatars.
- `src/client/Controllers/FlightController/Colliders.luau`: the invisible collision around a walking player.
- `src/client/Controllers/FlightController/Kit/Footing.luau`: which rectangles of a cell are road, sidewalk or parapet.
- `src/server/Services/FlightService`: spawns avatars, switches a pilot between flying and walking, and follows a walking pilot.

## Outside the code

- `Flight` in `src/shared/FlightInputs.model.json` is the action that switches between flying and walking. The HUD button calls the same request.
- `default.project.json` turns off `StarterPlayer.EnableMouseLockOption`: Shift is boost, and the sandbox `Cursor` action is the only mouse lock.
- The server registers the `Pilots` collision group, which does not collide with itself.
- A player carries the `Walking` attribute while its real body is the avatar (on foot or flying low), and `Flying` while airborne.

## Invariants

- The pilot is the player's own avatar. The server loads it once the client has sent its first input, so the client is ready to hold it.
- In puppet flight the avatar's root is anchored on the owner's client and moved every frame; its position there is presentation only. The server's flight state stays authoritative.
- The server decides the mode. A client asks to walk or fly; the server allows walking only below the walk ceiling and inside the walk range in the planet config, then reports the mode in every flight snapshot. The client changes controls, camera and avatar only when that report changes.
- While walking, movement is ordinary client-owned character physics. The server reads the avatar's replicated position, moves the pilot's state toward it no faster than boost speed, and uses that state for damage sync and the shockwave.
- Other players' avatars are shown as they replicate while `Walking` (also flying low, posed locally by `Fliers.luau`) and hidden in puppet flight, when a copy posed from the flight snapshots stands in for them.
- A player collides only with collision built on its own client, only while walking, and only near the player: a shelf under the sea that follows the player, ground slabs and tower boxes for the nine cells around them, and boxes for nearby street furniture. Parts are pooled and reused. The boxes come from `src/client/Controllers/FlightController/Solids.luau`, which the server's NPC floor in [City folk](CityFolk.md) also uses; that floor ignores players.
- A new avatar is anchored on arrival (`Walker` `Held`) and released by the first collider update made at its own position, so a respawn far from the last body cannot fall before its cell exists. With no bound avatar the colliders stay where they were.
- Ground slabs of all nine cells are built before any tower or works boxes.
- Every collider update checks the avatar against `Colliders.Sunk`: a root below the slabs under it (`Footing.Floor`) is put back on the ground with its downward speed removed, unless seated; a dead body is anchored there. Pits and water have no slab, so nothing is lifted out of them.
- The engine gives a dead avatar's parts to the server, which has no city ground, so `FlightService` hands them back to the player on death and the body rests on that client's colliders.
- Ground slabs come from the same yard, driveway and quay rules as the drawn ground, so a kerb, a sunken lot and a parapet collide where they are drawn. They leave the park's sunken pits open, as the drawn ground does.
- A damaged tower collides by its standing cells, its rubble heap by one tilted slab per structural column that follows the drawn mound, skirt included, and its wall remnants by thin leaning boxes, so a player walks up a heap without steps. Heap slabs are solid down to the ground: a hollow heap trapped bodies inside.
- After damage only the towers and works whose wreck changed are rebuilt, nearest first; the old boxes stay solid until the new set is complete. Only the player's own cell is built at once. All other collider work shares the `FootingSlice` per frame, because low flight keeps colliders too and one wrecked tower is hundreds of boxes.
- Landmarks and bridges collide by oriented boxes authored with them, dropped when their piece breaks, plus a top box and four ramps per rubble pile that match the drawn frustum.
- Furniture collides by the blocks its module was authored from. A block that starts above four metres or is thinner than ten centimetres is skipped, so a player can walk under a scaffold and through a shelter's open side.
- Holding `Alt` with a gun, launcher or throwable aims (a toggle on touch): `Sight.luau` slows turning and swings to what a free cursor pointed at, and `Camera.luau` in the same controller goes over the shoulder. Scopes go to first person. `aimMode` in the sandbox controller decides it; call that when anything that ends aiming changes.
- Kick, shake and shoulder offsets are taken off the camera before the engine reads it each frame, also when the player panned in between (`Camera.Undo`); whatever stays in adds up.
- A ragdolled avatar is usually in `FallingDown`, not `Physics`. Check `Ragdoll.Limp` before turning the root, or it is flung away.
- Flight actions other than the mode switch, the shockwave and boost are disabled while walking; boost is the sprint. Low flight adds move and lift; tumble stays off (C is the sandbox ragdoll).
- On foot and in low flight, boost and lift lose their gamepad bindings (R2/R1 belong to tools); the sandbox `Sprint` action (L3) and the touch Run button (Dash while flying) stand in.

## Common changes

- Change where walking is allowed: the walk ceiling and range in `src/shared/Config/Planet.luau`.
- Change walking or sprint speed: the sprint function in the walker.
- Make a furniture module passable or solid: change the blocks it is built from, or the filter in the solids function of `src/client/Controllers/FlightController/Kit/Street.luau`.
- Change the flight poses: the pose tables in `Poses.luau`.

## Known limitations

- The server does not check a walking player against walls; a modified client can walk through buildings. It cannot move faster than a flying pilot.
- Facade attachments such as stoops, awnings and fire escapes do not collide; a tower collides as a box or as its damage cells.
- Falling tower sections and far pedestrians do not collide with the player; nearby traffic does, through the shells described in [Traffic](Traffic.md). Thrown debris chunks and knocked street props do, once they are physics parts near a walking player.
- A walking player cannot swim: below the sea surface the client asks to fly again.
- Avatars with an R6 rig fly without a pose.
- The camera can pass through buildings, because collision parts are invisible to the camera.
- Walking with several players has only been tested with one client.
