# Ragdoll sandbox

The playground in the cleared park cells, its NPCs ("dummies"), tools, toys, gore and HUD. Feature target: the clean-room spec in `.cache/ref-spec.md` (git-ignored); extra ideas in `.cache/fun-ideas.md`. Never read or port `Ref.rbxl` code, art, text or IDs.

## Owns

| Path | Role |
| --- | --- |
| `src/shared/Config/Sandbox.luau` | Tunables: gravity 60, NPC caps, ragdoll and impact thresholds, grab reach, goo colours, FX caps |
| `src/shared/Sandbox/Site.luau` | Playground rectangle in render space (studs), floor, spawn, `Pits(x, z)` (sunken holes per city cell, metres) |
| `src/shared/Sandbox/Body.luau` | Pure body model; details in [Dummies.md](Dummies.md) |
| `src/shared/Sandbox/Ragdoll.luau` | R15 rig: ball sockets beside Motor6Ds, `Set`, `Sever`, `Shove` (mass-weighted impulse) |
| `src/shared/Sandbox/Tools.luau` | Tool catalogue (id = index, family, damage kind, numbers, grip, unlock); the weapon families are in [SandboxTools.md](SandboxTools.md) |
| `src/shared/Sandbox/Wire.luau` | 17-byte FX records batched into `SandboxFx`; mark kinds for `SandboxMark` |
| `src/shared/Sandbox/Ballistics.luau`, `Lines.luau` | Shared projectile arcs; NPC bubble lines and emoji |
| `src/shared/SandboxInputs.model.json` | Walking-mode InputContext (Use, Alt, Fall, Revive, Home, Scan, Summon, View, Next, Previous, Cursor, Sprint, FreeCam, slots); it does not sink, so right-drag still orbits the camera |
| `src/shared/Sandbox/HeldInputs.model.json`, `FreeCamInputs.model.json` | Higher-priority sinking contexts, enabled only while holding something (distance, turn) and in the free camera |
| `src/server/Services/NpcService` | NPC spawn, body, brain, crowd, care, zombies, talk; see [Dummies.md](Dummies.md) |
| `src/server/Services/CombatService` | Loadouts, equip, hit and fire validation, projectiles, explosions, grab, sandbox actions; per-family handlers in `Families/` |
| `src/server/Services/FxService.luau` | Range-filtered, per-frame batched FX to clients |
| `src/server/Services/PlaygroundService` | Gravity, base ground, layout, toys, hazards, props; see [Playground.md](Playground.md) |
| `src/client/Controllers/SandboxController` | Walking input, hotbar, family dispatch, hand (grab, throw, shove, tear), own ragdoll and get-up, knockdowns (`SandboxKnock`), hazard footing (`Footing.luau`), camera effects, free camera, haptics, fades; feel numbers in `Feel.luau` (tested by `tests/Feel.luau`) |
| `src/client/Controllers/FxController`, `NpcController`, `AudioController` | Gore and effects, NPC presentation, sound playback |

## Outside the code

- `ReplicatedStorage.Rigs.Dummy` (Robloxian 2.0 R15, Man face, grey) and `ReplicatedStorage.Rigs.Animations` are authored in Studio and saved in the place.
- NPC model attributes (server-set, client-read): `Npc`, `Line` (see `Lines.Code`), `Look` (UserId), `Mode`, `Limbs` (6 chars `.hwbx`), `Blood`, `Alive`, `Awake`, `Burning`, `Frozen`, `Shocked`, `Zombie`, `Hit`, `GetUp`, `Gibbed`, `DiedAt`; the optional presentation ones are in [NpcPresentation.md](NpcPresentation.md).
- Character attributes `Tool` and `Ragdoll`; player attributes `Walking` and `Pvp`.
- Humanoid attribute `SpeedScale`, set by the owning client (hurt, swimming, free camera, `HazardSlow`) and applied by the walker's sprint function.
- No `Glass` material anywhere: glass is SmoothPlastic with transparency (playground and tool kit writers map it; city kit glass is opaque, 0.15 reflectance, painted on solid meshes). Impacts treat 0.25–0.95 transparent SmoothPlastic as glass.
- World gravity is `Sandbox.Gravity` (60, as in the Ref), so the player's `Avatar.JumpPower` is 24 like dummies (a 4.8-stud jump); Roblox's default 50 would jump 21 studs here.
- The giant fan sets a `Wind` character attribute (horizontal studs/s) while a walker is in its stream; `Footing.luau` drifts the walker with it unless seated or ragdolled.
- `Footing.luau` reads the character's `Hazard`, `HazardSlow` and `HazardSink`: it lowers `HipHeight` by up to `HazardSink` studs (quicksand at the server's dummy sink rates, honey as its stick grows over 8 s), cuts jump power, slides on ice by smoothing `Humanoid:Move` after the control module, and swaps footstep sounds; it binds a render step only while in a bed or rising out.
- The sandbox controller plays `Body`, `Hit`, `Goo`, `Gadget` and `UI` sound keys through `AudioController` and the `GetUpBack`, `GetUpFront` and `Limp` clips; a missing key or clip is skipped.

## Invariants

- The playground is real server geometry (Persistent base model under `workspace.Sandbox`) on the cleared cells `CityLayout.Clearing`; the client city draws plain lawn and no furniture there.
- Outside the park, bodies stand on the city floor and fly long throws as arcs; dummies near walking players and `CityFolkService:Launch` are in [City folk](CityFolk.md).
- Players spawn and respawn walking on the spawn deck.
- The server decides damage, death and treatment. NPC physics uses automatic network ownership; the server routes impulses to the owner (`SandboxPush`). A grab leases ownership to the grabber until the body rests; a hit that wakes a sleeping, still unowned body gives it to a hitter within `OwnerReach` for `OwnershipSeconds`.
- An owner client may apply its own impulse at once (`predicted`); the server skips it (not when the hit woke the body) and leaves that client out of the FX it predicted.
- Clients animate NPCs locally (no server animation). Gore, marks, gibs and debris are client-only, pooled and capped.
- Players are never harmed by machines or blasts beyond a knockdown; players cannot hurt each other unless both set `Pvp`.
- A player's own ragdoll is predicted on its client and sent as `SandboxAction` Ragdoll or GetUp, retried with backoff until the character's `Ragdoll` attribute agrees; after the retries the server's value wins.
- The grab spring exists only on the grabber's client and only after `GrabStart` succeeds; every release path (drop, throw, own ragdoll, flight, death) sends `GrabEnd`, which hands ownership back after `OwnershipSeconds`.
- `HandTear` asks to sever a limb of the body the sender is holding; the shake meter is client-side, the server checks only the hold and a rate limit.
- Pools are terrain water, so players and NPCs swim through the engine's `Swimming` state; the sandbox controller only slows swimmers.

## Common changes

- Add a tool: a row in `src/shared/Sandbox/Tools.luau`, then behaviour in its family handler on both sides. Server handlers in `src/server/Services/CombatService/Families` may define `Hit(context, fighter, tool, part, point, direction)` and `Fire(context, fighter, tool, origin, direction, charge)`; without them the tool deals generic damage or launches a ballistic projectile.
- Client handlers in `src/client/Controllers/SandboxController/Families` implement `Types.Family` (`Equip`, `Unequip`, `Use`, `Alt`, `Step`) against `Types.Context` (`Aim`, `Target`, `Muzzle`, `Character`, `Feedback`).
- Hurt or move things only through `NpcService:Hit`, `NpcService:Push`, `CombatService.Hits.Apply` and `Hits.Explode`, and send visuals through `FxService:Emit` and `FxService:Mark`.
- `Tool.Impulse` is studs/s times 40 (catalogue rows give the push on a mass-14 dummy and are converted); the server converts it with `ImpulseScale` and the target's mass.
- `Feedback.Kick` and `Feedback.Punch` take degrees; `Shake` adds trauma (0 to 1); `Stop` is hit-stop in seconds (capped at 0.15).
- Screens read the sandbox controller's `Get`/`Is` methods (Vide sources) and call its action methods (`Use`, `Alt`, `Fall`, `Nearer`, `Farther`, `Turn`, `Sprint`, `View`...) from touch buttons; a modal calls `SetBlocked` while open. Toys knock the player with `Knock`.

## Known limitations

- One map (our park); the reference's other maps become districts of the city later.
- Only the grabber sees the rope; others see the body move.
- The gamepad opens the free camera with Select, because D-pad up switches flight.
