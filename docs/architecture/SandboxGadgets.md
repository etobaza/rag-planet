# Sandbox gadgets and Lab

Beam and Gadget tools, darts, the Lab click modes and the local time controls of the [Ragdoll sandbox](Sandbox.md). Visuals and sounds go through [Sandbox effects and sound](SandboxFx.md).

## Owns

- `src/server/Services/GadgetService`: server side of every Beam and Gadget tool and the four darts, persistent gadgets (fire patches, taser wires, gravity holds, voids, magnet fields, balloons, ropes, lassos, cuffs, portals, stuck darts, bubble wrap, capes, signs, peels, barrels) and Lab clicks. One Heartbeat scheduler with a profile scope per module.
- `src/server/Services/CombatService/Families/Beam.luau` and `Gadget.luau`: forward `ToolFire` and `ToolHit` to `GadgetService`.
- `src/server/Services/NpcService/Cuts.luau`: laser cuts at the struck joint, behind `NpcService:Cut`; `NpcService:Despawn` removes one dummy for the Lab.
- `src/client/Controllers/GadgetController`: tool input and prediction (`Tools/`), pooled rays, bolt segments, flights, rings and highlights (`Visuals.luau`), `GadgetFx` handling (`Effects.luau`), dressing of server gadget parts (`Decor.luau`), other players' beams (`Remote.luau`), owner-side forces, portal crossing and peel slips (`Forces.luau`), Lab clicks (`Lab.luau`) and local time (`Time.luau`).
- `src/client/Controllers/SandboxController/Families/Beam.luau` and `Gadget.luau`: forward to `GadgetController`.
- `src/shared/Config/Gadgets.luau` (tunables), `src/shared/Sandbox/Gadgets.luau` (verb, fx, Lab and notice ids, beam styles, megaphone orders), `src/shared/Sandbox/Fields.luau` (pure pull, cone, chain, scale, portal and bolt maths, tested by `tests/Fields.luau`).
- `src/shared/Sandbox/LabInputs.model.json`: `Click` context (priority 3500, sinks) enabled while a Lab mode is on, and `Time` context with `Slow` on M.

## Outside the code

- Packets: `GadgetUse` (tool, verb, target, point, direction), `GadgetFx` (kind, subject, a, b) and `LabClick` (mode, target, point), which needs the `Lab` perk, or `Barrels` for the barrel mode.
- Server parts live in `workspace.Sandbox.Gadgets` with a `Gadget` attribute (`Fire`, `Void`, `Field`, `Portal`, `Balloon`, `Peel`, `Barrel`); clients dress them and read `Ends`, `Radius`, `Pull`, `MaxSpeed`, `Opened`, `Slot`, `Owner` and `Air`.
- Character attribute `Beam` (end point of a held beam, cleared 0.3 s after the last tick).
- NPC model attributes set here: `Cuffed` (Front or Back), `Chained`, `Wrapped` (bubbles left), `Cape`, `KickMe`, `Scale`, and `Order`, `OrderAt`, `OrderBy` from the megaphone.
- `SandboxNotice` codes 40 to 44 from `Gadgets.Notices` (world full, not yours, not alone, too far, no ground).
- Client-local `workspace.GadgetFx` folder, `Lighting.GadgetFlash` and the `TimeScale` attribute on `workspace`.

## Invariants

- The server decides every outcome; clients only predict visuals and their own character, and apply forces to assemblies they simulate.
- Void and magnet pulls run on whichever peer simulates each body, from low-rate spatial scans; the server never streams pull impulses.
- Persistent links are real constraints (ropes, winched lasso, cuffs, balloon lift), so physics owners simulate them with no loops.
- Caps: 1 void per player and 4 live, 6 balloons per player and 24 live, 6 ropes per player and 36 live, 6 cuffs per player and 24 live, 2 portals per player, 24 fire patches, 16 stuck darts, 8 wraps, 8 peels per player, 12 barrels, 64 bolt segments, 6 glows.
- Slow motion, freeze time and Lab gravity are local to one client and only allowed while no other player is within 900 studs; they switch off with a toast when someone arrives. The saved `Gravity` setting is the wanted value (`Time.Wanted`) and returns whenever the player is alone and walking again.

## Common changes

- Add a gadget: a row in `src/shared/Sandbox/Tools.luau` with family Beam or Gadget, a server module in `GadgetService` listed in its `handlers` and `schedule`, and a client module listed in `GadgetController/init.luau`.
- New one-shot visual: an id in `Gadgets.Fx` and a handler in `GadgetController/Effects.luau`.

## Known limitations

- Wrapped dummies still take damage until `NpcService:Hit` honours `Wrapped`.
- Megaphone orders, cape errands, kick-me pranks and cuffed struggling need the brain and NPC presentation to read the attributes above.
- Boiling water uses the fire damage kind until the body model has a scald kind.
