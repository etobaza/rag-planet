# NPC presentation

How clients show sandbox dummies: clips, procedural layers, bubbles, voice, status looks, fades and scan data. The server state it reads is in [Sandbox.md](Sandbox.md).

## Owns

- `src/client/Controllers/NpcController`: tracks models in `workspace.Sandbox.Npcs` and runs one PreSimulation loop for all of them; one module per layer (`Gait`, `Poses`, `Flinch`, `LookAt`, `Aim` ([Wanted](Wanted.md)), `Feet`, `Bubbles`, `Voice`, `Status`, `Fade`, `Scan`).
- `src/client/Controllers/NpcController/Summary.luau` and `Moods.luau`: pure scan summary and mood table, tested by `tests/NpcLook.luau`.
- `src/shared/Config/NpcLook.luau`: LOD distances, caps, blend times, colours.
- `src/shared/Sandbox/Names.luau`: stable display name and voice set per `Npc` id.

## Outside the code

- Clips come from `ReplicatedStorage.Rigs.Animations` by name; a missing clip falls back along the chain in `Clips.luau` or is skipped.
- The dummy's skinned head exposes `FaceControls`. Its face is a `SurfaceAppearance` (Overlay), not `TextureID`: a textured head ignores `Color` outside a Humanoid (severed heads, traffic crews, ghosts) and shows white. Speech uses voice loudness when audible and text timing for silent dialogue. Expressions, blinks and gaze share the face distance budget.
- Voices are `SoundService.Sfx.Voice.<Set><Mood>` (`Set` is Male, Female or Zombie; moods in `Moods.luau`), falling back to `Voice.<Mood>`; missing voices are silent. Lines voiced `Chatter` (calm talk) play no sound: only the bubble and mouth move.
- Optional NPC attributes the client also reads: `Pose` (clip name, `Dance` picks one of three per dummy), `HitPart` (struck part name), `HitPower` (0-100), `HitFrom` (impulse direction Vector3) and `HitBy` (UserId), all set before `Hit` is bumped.
- More optional attributes: `Poison` and `Scald` (numbers or booleans), `Pain` and `Oxygen` (scan rows), `Despawn` (true at least 0.3 s before the server removes the model, for the fade), `Scale` (re-read on change).
- A negative `Look` is the id of another NPC to look at.
- `Face` sets the rest expression and `Weapon` a held tool model; see [Dummy settings](DummySettings.md).
- Playground attributes: `Thrash` plays the looping `Flail` clip as an action until cleared; `Xray` (server time) shows the x-ray highlights for `NpcLook.XrayPulse` seconds unless the scan x-ray already holds that dummy.

## Invariants

- Clients only read NPC state; nothing here writes attributes or sends packets.
- Animation LOD: full within 90 studs (at most 16 dummies), reduced to 220 (at most 40 animated), frozen beyond. Both animated tiers retain loop smoothing and posture corrections.
- Procedural layers write Motor6D transforms once per motor per frame through `Joints.luau`, after the Animator.
- Gaits, held poses and one-shot actions cache their tracks separately. `LoopBlend.luau` smooths mismatched loop endpoints inside the existing animation tiers. Get-ups blend from the last physical pelvis and limb poses.
- Walk, run, panic, idle, dance and conversation variants use the place's own clips. Bites and pounces follow the server's `Act` cue.
- Idle foot planting measures terrain against the humanoid's standing floor height so a fading stride cannot feed back into the knees.
- Ground sitting aligns the pelvis with the floor and rests the arms on the lap. Surrender keeps the face forward as the hands rise.
- Crawling keeps the chest, pelvis and head above the floor at both animated distances.
- Bubbles are 10 pooled Vide BillboardGuis under PlayerGui, one per head.
- Bones are never shown constantly: `Internals.luau` flashes the limb whose bone just broke (glass limb, bone inside, about 1.3 s, at most 3 bodies at once) and shows the whole skeleton only while that dummy is scanned; the `XrayBones` setting turns both off.
- The server's `Anatomy` attribute is one code per `Innards` slot; the scan figure in `src/client/Controllers/UIController/Screens/Scan/Figure.luau` (scan panel and hit card) and the x-ray both read it.
- Status particles, body tints and the ice look belong to `src/client/Controllers/FxController/Status.luau` and `Marks.luau`; this controller adds only the shock flash, bone flashes, mend glow, x-ray and fire light, as pooled Highlights and PointLights capped in `NpcLook.luau`, and never writes part colours.

## Common changes

- Bubble text, tone, voice and duration come from the packed line in `Lines.luau`. The `Emoji` setting off strips emoji from bubble text; a line left empty shows no bubble.
- New hit reaction: add the part's chain in `Flinch.luau` and its clutch clip in `Poses.luau`.

## Known limitations

- Ragdolled bodies are physics only; flails and get-up clips play only while motors are on.
