# Dummy settings

## Owns

- `src/server/Services/NpcService/Prefs.luau`: reads the spawner's dummy settings for each spawn and respawn and paints the rig; `dress` in `NpcService/init.luau` applies the rest.
- `src/shared/Sandbox/Shapes.luau`: body type proportions, applied to the rig before `Ragdoll.Build` on the server and in the window preview. It also scales the rig's `OriginalSize` and `OriginalPosition` values, or the Humanoid's automatic scaling (any `ScaleTo`) restores the standard shape.
- `src/client/Controllers/UIController/Screens/Dummies.luau`: the Dummies window (My dummies and Everyone settings, a live preview of body type and colours, spawn, revive and clear).
- `src/client/Controllers/NpcController/Weapon.luau`: the held weapon. Rest faces are the `Rest` presets and `Faces.Rests` in `NpcController/Faces.luau`.
- Choices are `BodyTypes` and `DummyFaces` in `src/shared/Config/Progress.luau`; shapes and armed numbers are in `src/shared/Config/Npc.luau`.

## Outside the code

- Model attributes: `Role` `Armed`, `Weapon` (a tool key, drawn with `ToolArt.Held`) and `Face` (index into `DummyFaces`, nil for the rig's own face).

## Invariants

- Settings are saved player data validated by `src/server/Services/ProgressService/Settings.luau`; a skin must be owned. The server reads them only when it spawns or respawns a dummy.
- Mixed body types and faces pick per dummy id, so a respawn keeps its look. Brutes keep their own size.
- The head takes the skin colour, else the outfit colour; the body takes the outfit colour, else the skin.
- `Armed`: every third non-Brute is armed per `ArmedWith` (clubs from `ArmedWeapons`, any owned tool, an owned family or one owned tool), Brutes take heavy melee and first-aiders a medic tool; armed dummies retaliate after one hit. Use is in [Tool use](DummyArms.md). Players are still only shoved. The weapon shows only while the dummy lives and keeps its right arm.
- `Bystanders` off: the spawner's dummies ignore alerts and stimuli.
- `CantDie` (`Body.Immortal`, also set by `SetNoDeath`): no death of any cause. The head and torso cannot be severed (`Body.Severable`), blasts, crushes and frost never gib or shatter, and acid, lava and animals never dissolve, ash or swallow the body; a fatal injury knocks it out instead and caps the damage just short of death.
- No dummy loses a limb or its head: `NpcService` sets `Body.Severing` off for every dummy, so cuts wound and bleed instead of severing or halving, and a neck cut still kills. The severing paths in `Body`, `Ragdoll` and `Cuts.luau` are dormant and the saved `Severing` setting has no consumer.
- Acid skips its limb and head stages and melts the whole body at the end. A hand shake wounds the held limb (`ShakeRip`), and the Robot Limb (`Prosthetic`) mends a broken arm or leg.
- `Graves` off: the crowd does not bury the spawner's dead; the player's shovel still does.
- `KeepBodies`: dead bodies are never restocked, cleared or removed for room; the per-player cap still replaces the oldest dummy.
- `Helpers` is the player's own rule in the Settings window: off, no dummy treats that player.
- `Fighters` and `Brawl` are per player: fighters rally only against a player who has `Fighters` on; a dummy brawls only if its spawner has `Brawl` on (an unowned dummy follows the nearest player), and only with dummies that may brawl too.
- The Lab's click spawn works in the city too, through `CityFolkService:Ground` and `Summon` per ring spot, or sends `NoGround`; Lab barrels stay in the park.
- Spawning in the city is in [City folk](CityFolk.md).

## Common changes

- New body type: a row in `Shapes` and its name in `BodyTypes` before `Mixed`.
- New rest face: a `Rest` preset and its `Faces.Rests` entry, and its name appended to `DummyFaces`.
- New club for the default `ArmedWith`: a melee tool key in `ArmedWeapons`.

## Known limitations

- A change reaches only dummies spawned or respawned after it.
