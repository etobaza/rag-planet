# Wanted

Stars for crimes in the city, the law units, vehicles and helicopters that answer them, and the street scenes around them.

## Owns

- `src/server/Services/LawService`: per-player heat, witnesses and reports, waves, arrest and bust, law damage to players. `Squad.luau` spawns and retires units, `Motor.luau` and `Air.luau` run vehicles and helicopters ([Law vehicles](LawVehicles.md)), `Scenes.luau` street scenes, `Gear.luau` worn gear and props. `Trouble.luau` and `Patrol.luau` answer trouble among dummies and patrol the streets ([Patrols and trouble](LawPatrol.md)).
- `src/server/Services/NpcService/Law.luau`: the brain of a law or gang dummy (teams, posts, cover, burst fire, melee, arrest walk, search); it replaces the civilian brain while `npc.Law` is set.
- `src/shared/Law`: `Heat.luau` (heat, stars, decay and search maths), `Pursuit.luau` (road routes, path encoding, sampling and locating on a path), `Shield.luau` (the block rule, shared with client prediction), `Tactics.luau` (arc slots, bounds, cover faces and scores, masked lines, sweeps), `Towers.luau` (tower boxes from the city seed), `Kit.luau` (generated model data; never edit).
- `src/shared/Config/Law.luau`: crimes, star thresholds, units and their `Role`, `Tactics`, vehicle crews, waves, scenes, notices.
- `src/server/Utils/Sightline.luau`: the one occlusion test (`Shot`, `Clear`, `Fits`) for witnesses, sight, shots and unit steering.
- `src/client/Controllers/LawController`: star, search and arrest sources for the HUD, notices, stings; `Cover.luau` reports cover only clients have.
- `src/client/Controllers/NpcController/Aim.luau`: the procedural aim layer for armed dummies.
- `src/client/Controllers/UIController/Screens/Wanted.luau`: stars, arrest meter, BUSTED and WASTED banner. Health is the stock Roblox bar.

## Outside the code

- Player attributes `Stars`, `Search` and `Cuff` (server times); dummy attributes `Law`, `Faction`, `Weapon`, `Aim`, `Shots`.
- Worn gear stays on the server and is welded onto units.
- `SoundService.Sfx.Law`: `Siren`, `SirenYelp`, `Chopper` (loops), `Star`, `Busted`, `Evaded`, `Radio` (squelch on a report).
- `assets/images/Law`: star and cuffs glyphs.

## Invariants

- Crimes count only in the city and only while the player's `Wanted` setting is on; the same switch gates law damage. Stars persist when a wanted player enters the park.
- The server decides every crime, shot, arrest and bust. `LawNotice` and `LawRocket` are server to client only.
- The one client packet is `LawCover`: the target names a unit whose line to it crosses geometry the server lacks (ambient traffic, street furniture, walking colliders), and that unit's line counts as blocked for `Sight.Veil` seconds. It can only spare its sender, who may switch law damage off anyway.
- Heat buys one star at a time: each star lasts at least its `Climb` seconds before banked heat buys the next, and a crime's heat stops at that crime's star ceiling (`Caps`).
- Destruction is charged by what broke: `FlightService.Wrecked` (the share of tower cells a shockwave or fly-through removed) and `StreetPropService.Knocked` pool into one `Demolish` report per `Rubble.Gap`. Its ceiling rises with the towers razed this chase (`Rubble.Tiers`); a shockwave that breaks nothing is no crime.
- A law unit is a normal dummy with a small `Hp` pool on top of its anatomy, so it drops far sooner than a civilian. Units are never immortal and never enter ring bouts.
- Units are told apart by gear only: no clothing and no body tint.
- Gear is held by `Weld` joints with fixed offsets. A `WeldConstraint` made before the body is parented captures the unsettled pose and floats.
- Only one-handed units carry a shield. It is welded to the torso at `Block.Hold`, and `Aim` reaches the left hand to it. It stops `Gun`, `Throw` and `Launcher` hits and unit gunfire from inside the front arc `Block.Arc` while the unit is up; lower legs, feet, blasts, fire and melee get through. `Block.Hits` blocked player hits (`LawService:Blocked`, counted on `Gear`) or losing the left arm drop it: the frame falls as debris for `Block.Loose` seconds and blocks nothing.
- Arresting units hold at their reach until the player yields (still and unarmed for `Arrest.Still` seconds, or ragdolled), then close in and cuff.
- A line is blocked by the nearest of three: a world ray, a ray against `Sandbox.Vehicles` bodies, and the tower boxes of the city seed (the server builds floor cells only near people). A vehicle does not block a target inside it, nor a muzzle within `Sight.Hood` studs. Ruined towers are left to the world ray.
- A unit starts a burst only with a clear chest-height line that no teammate stands in. Every shot is tested again: a blocked one sparks at the surface, does no damage and ends the burst. A witness needs the same clear line to the crime.
- Units with one quarry and faction form a team, ordered round the threat so paths do not cross. `Line` and `Support` take an arc slot or verified cover near it, peek and duck, and move in alternating bounds while in range; `Point` leads to `Tactics.Point` studs; `Close` stacks behind a shield, then rushes. A yielding target puts every role back on the arrest walk.
- A unit with no line for `Reposition` seconds probes for one, then pushes at the target. Units run from live charges, back off when badly hurt, and sweep outward from the last sighting while the search runs.
- Units steer by sweeps: they jump obstacles lower than `Vault.Lift` and walk around taller ones and all vehicles. In the park the nav grid leads and sweeps apply only once a unit is stuck. Within `Direct` studs of the goal they skip road routes.
- A shot's hit chance (`Tactics.Chance`, `Marksman`) falls with distance and the target's speed and starts low each time a unit raises its gun.
- Unit gunfire is scaled by `Shots`; melee is not. Player health regrows through `src/server/Services/CombatService/Vitals.luau` (`Regen` in the sandbox config: a base rate, faster after `Rest` seconds unhurt), which removes the stock `Health` script.
- Civilians do not come to help a wanted player. Dummy witness tips only move the last sighting ([Patrols and trouble](LawPatrol.md)).
- `Aim` poses arm joints only, blended by weight through `Joints`, and yields to rises, gestures and action clips.
- Agency names are generic: Police, SWAT, Bureau, Army.

## Common changes

- New crime: an entry in `Config.Crimes` and `Config.Caps`, and a `LawService:Crime` call from the system that sees it.
- New unit or wave: `Config.Units`, `Config.Fleet`, `Config.Waves`; gear names must exist in `Kit.luau`.
- New gear model: the `Law` Blender kit, then export; see [Tool models](ToolModels.md) for the export flow.
- New scene: a table in `Scenes.luau` and its entry in `Config.Scenes`.

## Known limitations

- The shield rule is an arc from the unit's facing, not the shield's shape.
- Cover is parked vehicles and tower corners only. A line that starts or ends inside a tower's footprint is judged by the world ray alone, and vehicle glass blocks like a panel.
- No fines or bribes: a bust or death clears the stars and respawns the player.
- `Vault.Power` is tuned for the place gravity of 60.
- One street scene runs at a time for the whole server.
- Vehicle and helicopter limits: [Law vehicles](LawVehicles.md).
