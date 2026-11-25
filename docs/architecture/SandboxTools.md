# Sandbox tools

The melee, gun, throw, launcher and explosive tool families of the [Ragdoll sandbox](Sandbox.md), and the tool catalogue every family reads.

## Owns

- `src/shared/Sandbox/Tools.luau`: the catalogue (every reference tool plus extras); id is the row index, rows are only appended.
- `src/shared/Sandbox/Combat.luau`: pure combat and feel numbers (charge codec, hit-stop, trauma, FOV punch, haptic tier, blast falloff and fling, pellet pattern, swing push, boomerang loop), tested by `tests/Combat.luau`.
- `src/shared/Sandbox/ToolArt.luau`: part-built held, projectile and charge models with `Grip`, `Muzzle` and `Tip` attachments, and the gold variant.
- `src/server/Services/CombatService/Families/Melee.luau`, `Gun.luau`, `Throw.luau`, `Launcher.luau`, `Explosive.luau`: server validation and outcomes per family.
- `src/server/Services/CombatService/Held.luau`, `Charges.luau`, `Zones.luau`, `Stuck.luau`, `Shots.luau`: held model, placed explosives, fire pools and gas clouds, stuck and pinned items, projectile landing helpers; `Projectiles.luau` and `Hits.luau` are shared with the core.
- `src/client/Controllers/SandboxController/Families/Melee.luau`, `Gun.luau`, `Throw.luau`, `Launcher.luau`, `Explosive.luau`, with `Strike.luau` (hit confirmation, clips, sounds, prediction, aim-down-sights) and `Lob.luau` (arc preview and throws).

## Outside the code

- `ReplicatedStorage.ToolModels.<Key>` (optional, published from Blender) replaces the part-built model; it needs a `Grip` attachment and, for guns and blades, `Muzzle` or `Tip`. Flight visuals also look up `Arrow`, `Bolt`, `Nail`, `Pebble`, `Shell` and `HarpoonHead`.
- The held tool is a character child `HeldTool` (tag `HeldTool`, attribute `Tool`) welded to `RightHand.RightGripAttachment`.
- Player attribute `Gold`, set by the owner of the VIP pass and the gold setting, gilds held models.
- Humanoid attribute `ToolSpeed` is the client-set walk multiplier for tool weight, melee charge and bow draw; the walker multiplies it in.
- Client-only player attribute `Scoped` is true while the sniper is at least 60% zoomed, for the HUD scope overlay.
- `workspace.Sandbox.Charges` holds placed explosives (model attributes `Charge`, `Owner`, `Arms`, `Ends`), `Zones` fire pools and gas clouds, `Lines` harpoon ropes. A pinned dummy has attribute `Pinned`; pin sockets are tagged `StuckPin`.
- Clips used: `Punch`, `Kick`, `SwingOneHand`, `SwingTwoHand`, `Throw`, `Carry`, `AimPistol`, `AimRifle`, `HoldItem`. Sound keys are under `Hit`, `Gun`, `Gadget`, `Blast`, `World` and `UI` in the family modules; missing clips and keys are skipped.

## Invariants

- Alt actions travel as `ToolFire` with the alt bit of `Combat.Pack`; the packed charge also carries power (melee charge, draw, throw speed) and an extra value (grenade cook).
- A melee hit counts only inside a swing the server recorded from `ToolFire` (active window plus ping slack), once per body, at most `Combat.Bodies` bodies, within reach plus slack.
- A gun hit claim must match one of the sender's last six shots: inside the spread cone plus slack, within range and pellet budget, and not behind a wall thicker than the tool's penetration allows.
- Thrown and launched items fly on the server in `Projectiles`; clients only draw them (`FxController:Projectile` for the shooter, `SandboxShot` for others). Gun shots reach other players as `Wire.Shot`.
- Blasts follow `Combat.BlastDamage` and `Combat.BlastSpeed` with a per-tool fling cap; they knock players down but never damage them.
- Placed charges and zones are server parts with engine particles for blinks and flames; no per-frame server loop runs for them, only timers, a short fireworks thrust loop and `Touched` on armed mines.

## Common changes

- Add a tool: append a row to `specs` and an `extras` entry in `Tools.luau` (never reorder; saved loadouts hold ids), add a recipe in `ToolArt.luau`, then behaviour in its family on both sides.
- Catalogue rows give impulse as the push on a mass-14 dummy (the reference's unit); the catalogue converts it to the studs/s x40 the server expects.
- Tune shared feel in `Combat.luau`; per-tool numbers live only in the catalogue.

## Known limitations

- Moving gun parts (slide, pump, cylinder, minigun barrels) and the bow bend are not animated.
