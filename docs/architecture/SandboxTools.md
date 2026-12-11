# Sandbox tools

The melee, gun, throw, launcher and explosive tool families of the [Ragdoll sandbox](Sandbox.md), and the tool catalogue every family reads.

## Owns

- `src/shared/Sandbox/Tools.luau`: the catalogue (every reference tool plus extras); id is the row index, rows are only appended.
- `src/shared/Sandbox/Combat.luau`: pure combat and feel numbers (charge codec, hit-stop, trauma, FOV punch, haptic tier, blast falloff and fling, pellet pattern, swing push, boomerang loop), tested by `tests/Combat.luau`.
- `src/shared/Sandbox/ToolArt.luau`: part-built held, projectile and charge models with `Grip`, `Muzzle` and `Tip` attachments, and the gold variant.
- `src/server/Services/CombatService/Families/Melee.luau`, `Gun.luau`, `Throw.luau`, `Launcher.luau`, `Explosive.luau`: server validation and outcomes per family.
- `src/server/Services/CombatService/Held.luau`, `Charges.luau`, `Zones.luau`, `Stuck.luau`, `Shots.luau`: held model, placed explosives, fire pools and gas clouds, stuck and pinned items, projectile landing helpers; `Projectiles.luau` and `Hits.luau` are shared with the core.
- `src/client/Controllers/SandboxController/Families/Melee.luau`, `Gun.luau`, `Throw.luau`, `Launcher.luau`, `Explosive.luau`, with `Strike.luau` (hit confirmation, pose actions, sounds, prediction, scope zoom) and `Lob.luau` (arc preview and throws).
- `src/shared/Sandbox/Stance.luau`: pure pose maths. Hold poses per stance class (`Hold` third person, `View` first person) and action paths timed by tool phases: arcs around a pivot for swings and throws, a thrust for the jab, an alternating-leg kick, use, slam and shove, each with torso `Turn` and `Lean`.
- `Stance.Transforms` is the two-bone solver, continuous by construction: soft reach, elbow placed behind the wrist along the grip, a smooth body keep-out field, wrist bend clamped with twist left free.
- Guns keep the exact aim; melee grips roll about the tool axis to suit the forearm (`Wrist`); the support hand has its own rule (`Assist`) and slides back along the tool when it cannot reach (`Slide`).
- Stance classes follow purpose: `Spear` carries the javelin level over the shoulder, `Staff` plants the storm staff upright, `Saw` carries the chainsaw like a gun, `Low` points shovels, mops and clubs at the ground. A swing sets `Pose.Edge`, which firms the grip so the tool axis stays on its arc and the edge turns toward the travel as far as the wrist allows.
- The second swing of blades and bats is a diagonal forehand cut, not a backhand, so the edge leads on both.
- `tests/Stance.luau` and `tests/Clipping.luau`: the second fails when a hold puts an arm inside the body, misses its hand target, points a gun off the aim, lets the support hand leave the tool, or makes a joint jump while the aim sweeps. Retune poses against it; `lune run scripts/pose-sheet.luau holds [raised] [keys]` or `<Key> [side]` draws them to `.cache/pose-*.png`.
- `src/client/Controllers/SandboxController/Posture.luau`: procedural upper body and kick legs for every player character, written to joint `Transform` in `PreSimulation` over the walk animation; bare hands leave the arms to the animation. Solved joints are blended over a few frames, and a joint counts as still ours when it is within rounding of what was written.
- `Viewmodel.luau`: first-person forearms, hands, kick leg and a smaller tool copy, posed from `Stance.View` with the same action clock; `Viewmodel.Muzzle` gives shots and flashes their first-person origin.
- First person has its own grip rules in `Stance` (`ViewWrist`, `ViewSupport`, `ViewShoulder`, `ViewTool`): upright melee tools are held with the forearm pointing forward and the hands stacked along the handle; `scripts/pose-sheet.luau` draws its first-person panel with the same rules.
- `src/shared/Sandbox/Joints.luau`: one view over `Motor6D` and `AnimationConstraint` joints (player avatars use the upgraded `AnimationConstraint` rig).

## Outside the code

- `ReplicatedStorage.ToolModels.<Key>` (optional, published from Blender) replaces the part-built model; it needs a `Grip` attachment and, for guns and blades, `Muzzle` or `Tip`. Flight visuals also look up `Arrow`, `Bolt`, `Nail`, `Pebble`, `Shell` and `HarpoonHead`.
- The held tool is a character child `HeldTool` (tag `HeldTool`, attribute `Tool`) welded to `RightHand.RightGripAttachment`.
- Player attribute `Gold`, set by the owner of the VIP pass and the gold setting, gilds held models.
- Humanoid attribute `ToolSpeed` is the client-set walk multiplier for tool weight, melee charge and bow draw; the walker multiplies it in.
- Client-only player attribute `Scoped` is true while the sniper is at least 60% zoomed: the HUD scope overlay shows, the crosshair lines hide and the camera glides to first person (`Camera.Scope`), back out on release unless the player was already zoomed in.
- `workspace.Sandbox.Charges` holds placed explosives (model attributes `Charge`, `Owner`, `Arms`, `Ends`), `Zones` fire pools and gas clouds, `Lines` harpoon ropes. A pinned dummy has attribute `Pinned`; pin sockets are tagged `StuckPin`.
- Player tool poses use no clips. The local upper body aims at the point under the cursor (`Aim.Focus`), kept at least `FocusAhead` studs in front of the character so a cursor over the hotbar still turns it.
- Character attributes `Aim` (Vector2 pitch, yaw in degrees, set by the server from `AvatarAim`) and `Act` (counter bumped on each accepted `ToolFire`, and on Hand/Medic hits) let other clients pose remote players. Held models are scaled by `Sandbox.HeldScale`. Sound keys are under `Hit`, `Gun`, `Gadget`, `Blast`, `World` and `UI` in the family modules; missing clips and keys are skipped.

## Invariants

- Alt actions travel as `ToolFire` with the alt bit of `Combat.Pack`; the packed charge also carries power (melee charge, draw, throw speed) and an extra value (grenade cook).
- A melee hit counts only inside a swing the server recorded from `ToolFire` (active window plus ping slack), once per body, at most `Combat.Bodies` bodies, within reach plus slack.
- A gun hit claim must match one of the sender's last six shots: inside the spread cone plus slack, within range and pellet budget, and not behind a wall thicker than the tool's penetration allows.
- Thrown and launched items fly on the server in `Projectiles`; clients only draw them (`FxController:Projectile` for the shooter, `SandboxShot` for others). Gun shots reach other players as `Wire.Shot`.
- Blasts follow `Combat.BlastDamage` and `Combat.BlastSpeed` with a per-tool fling cap; they knock players down but never damage them.
- Placed charges and zones are server parts with engine particles for blinks and flames; no per-frame server loop runs for them, only timers, a short fireworks thrust loop and `Touched` on armed mines.

## Common changes

- Add a tool: append a row to `specs` and an `extras` entry in `Tools.luau` (never reorder; saved loadouts hold ids), add a recipe in `ToolArt.luau`, then behaviour in its family on both sides.
- Catalogue rows give impulse as the push on a mass-14 dummy (the reference's unit); the catalogue converts it to the studs/s x40 the server expects. Gun pushes on dummies scale by the shooter's `BulletForce` (`Sandbox.BulletForce`), on the server and in the client's predicted push; players never.
- Tune shared feel in `Combat.luau`; per-tool numbers live only in the catalogue.

## Known limitations

- Moving gun parts (slide, pump, cylinder, minigun barrels) and the bow bend are not animated.
- Remote players skip the swing wind-up (the server learns of a swing at release) and do not show grab reach or charging.
- Beams, gadgets and the bottle do not aim ([On foot](OnFoot.md)); the first-person hands use the avatar's own arm parts, slimmed, with the upper arm hidden.
- With short blocky arms the support hand often rests nearer the grip than the model's `Support` marker, and two-handed swings rely on the torso turning.
