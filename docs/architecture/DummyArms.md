# Dummy tool use

## Owns

- `src/shared/Sandbox/Arms.luau`: pure tables and maths: one behaviour row per catalogue tool (use, range band, aim time, bursts, accuracy, magazine, safe distance, cook, combos), arcs and lead, line of fire, treatment choice, the `ArmedWith` choice codes.
- `src/server/Services/NpcService/Arms.luau`: who holds what (kits), intents (attack, guard, duel, hunt, show), positioning by range band, the active cap per LOD band, pickups, drops and the public calls behind `NpcService:Arm`, `Engage`, `Drop`, `Show`.
- `src/server/Services/NpcService/ArmsFire.luau`: executes each use through the player paths (`Hits`, `Projectiles`, `Charges`, `Shots`, `Throw.Splash`, `GadgetService`), with global and per-dummy rate limits.
- `src/server/Services/NpcService/ArmsGear.luau`: loose items on the ground and the spawn choice from the spawner's settings.
- `Fight.luau` hands armed fights to the layer and binds its hooks; `Care.luau` picks treatments with `Arms.Treatment` and shows the tool in hand.
- `src/client/Controllers/NpcController/Aim.luau`: holds every class when `Aim` is on and plays `Stance.Act` on `Use` at full LOD only.
- Run contracts for other agents: `.cache/run/N2/contracts.md`.

## Outside the code

- Dummy attributes: `Weapon` (held key), `Role` `Armed`, `Kit`, `Aim` (tool id while raised), `Shots` (recoil counter), `Use` (action counter).
- Loose items: models in `workspace.Sandbox.Loose` with a `Loose` attribute holding the tool key.
- Setting `ArmedWith` (appended to `Config/Progress.luau`): 0 clubs, 1 any owned tool, 2 to 9 a family, above 9 a tool id plus 9.

## Invariants

- Every catalogue key has a row; `tests/Arms.luau` fails when a tool is added without one.
- Dummy damage, blasts and projectiles carry no player (`by = nil`): no KOs, crimes or ownership credit for anyone, and AFK farming earns nothing.
- Players are only shoved or toppled, and only with `HurtMe` on; ranged and explosive tools aim but hold fire at a player without it.
- Dummies fight players only through `Fight.Provoke` and the `Fighters`, `FightBack`, `Brawl` rules; `Engage` with a player needs `FightBack` or `Fighters`.
- No shot crosses a wall (`Sightline.Shot`) or passes near another dummy or player on the line (`Arms.Fire`).
- Thrown, launched and placed blasts keep their safe distance from the thrower and from bystanders, are never aimed near a live charge, and the thrower runs after a throw.
- Law units (`npc.Law`) and duty medics (`npc.Medic`) never run the layer; law keeps its own weapon attributes.
- The window offers only owned tools and the server re-checks ownership in `ProgressService/Settings.luau`.

## Common changes

- New tool: add its row in `src/shared/Sandbox/Arms.luau`; use `Club` or `Fumble` when it needs no real behaviour.
- Tuning caps, ranges and timings: the `Arms` block in `src/shared/Config/Npc.luau`.
- New line: an `Arms*` key in `src/shared/Sandbox/Lines.luau`.

## Known limitations

- Knocked-down dummies drop their tool by chance; dead ones always do. The kit does not survive respawn.
- Over the LOD cap an armed dummy falls back to the old armed melee.
- Gadgets with no dummy effect on players (resize, balloon, lasso, sign) act only on dummies.
