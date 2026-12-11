# Animals and pets

## Owns

- `src/server/Services/AnimalService`: pens, one brain per kind in `Brains/`, victim holds and staged meals (`Hold`), player attacks (`Strike`, combo rules in `Combo`, tested by `tests/Combo.luau`), pets, `Summon`.
- `src/client/Controllers/AnimalController`: rigs built from the mesh library or part stand-ins (`Rigs`), procedural CFrame poses in `Poses/`, distance LOD and one `BulkMoveTo` per frame, sound and shake cues (`Cues`), web, cocoons and silk lines (`Silk`), petting (`Petting`), event puppets.
- `src/shared/Config/Animals.luau`: every kind's numbers, the player attack table, pet timings and command ids.
- `src/client/Controllers/UIController/Screens/Pet.luau`: the docked pet window.
- `blender/Animals`: the segmented models (Tripo sources, build scripts, master).

## Outside the code

- `Models.Animals` is one uploaded model whose meshes are named `<Rig>_<Segment>` (plus `Spider_Femur`, `Spider_Tibia`, `Snake_Segment`, `Bee`, `Cocoon`, `Web`), vertex coloured and imported white; the server copies it to `ReplicatedStorage.AnimalModels` through `ModelLibrary`, and clients fall back to coloured parts until it arrives. Its meshes replicate over several frames, so the client rebuilds every view whenever more have arrived.
- Each animal is one anchored, non-colliding server part under `workspace.Sandbox.Animals`; its body collider is a client part in the view (group `Animals`, which collides only with `SandboxDown` ragdolls, like the reference). Attributes: `Kind`, `Id`, `State`, `Act`, `At` (server time the state began), `Victim` (NPC id), `Look`, `Cocoons`, `Owner`, `Leaving`, `Grunt`, `Home`, `Floor`, `Top`, `PenFrame`, `PenSize`, `Web`.
- The senses add anchor attributes `Mood`, `Focus`, `React` and `ReactAt`; see [Animal senses](AnimalSenses.md).
- Held NPCs get `Busy = "Strapped"`, collision group `AnimalPrey` and server network ownership; cocooned ones also get `Cocoon`. Kills set `Caption` on the animal part.
- Dummies held by a water hazard (`Busy = "Hazard"`) are still prey; the hazard bed lets go once an animal straps them.
- Pens come from `PlaygroundService:Areas("Animal")` named `Shark`, `Croc`, `Spider`, `Snake`, `Rex`, `Pen` (gorilla), `Dog`, `Bear` and `Bull`. Pets live beside the spawn deck and perch on `Seat` spots.
- `PlaygroundService.Kennel` calls the guard dog out through the kennel gate. The gate stays open until the dog returns through the doorway and settles inside. `PlaygroundService.Gate` lets the T-rex roam 70 studs past its paddock for 120 s.
- Settings read through `ProgressService:Setting`: `AnimalsAttack`, `Untouchable`, `SpiderFree` (pit spider becomes a bear), `SnakeFree` (trench snake becomes the trench dog).
- Sound keys tried in order, first found plays: `Animal/*` (SharkBite, CrocSnap, BearBite, SnakeStrike, Gulp, Chew, SilkWrap, GorillaRoar, BullBellow, Hoof, DogBite, DogGrowl, CatPurr, CatMeow and more in `Cues`), falling back to existing `Event/Rex*`, `Event/SnakeHiss`, `Hit/*`, `Body/*` keys.

## Invariants

- The server decides every hit, catch, bite and rescue; clients only animate. Brains tick at 10 Hz, and only for pens with a player within 420 studs or an animal holding a victim; anchors move by one batched `BulkMoveTo` and only when they changed.
- Hold targets are re-placed every Heartbeat, extrapolated from the animal's speed, so dragged victims move smoothly between 10 Hz ticks.
- Clients dead-reckon each anchor from its last two server poses and follow with a critically damped spring (rotation glides over the measured update interval). They cull by distance per kind and re-pose near animals every frame, far ones every 2 or 4 frames (moving the last pose with the root in between), and off-screen ones every 8. Spider, snake and bees always pose every frame within 160 studs.
- Brains with long snouts close in with `Act.Approach` (slow to turn, stop or back up so the mouth, not the root, reaches the prey).
- Nothing has a Humanoid or physics body except the client collider.
- Meals follow the shared order in `Animals.BiteOrder` with `NpcService:Hit` (`Tear` per limb, `Crush` finale); grabbing the victim (its `Mode` turning `Held`) frees it at once and reports `AnimalRescue` and `Rescue`; a fed dummy reports `Feed` to its last holder.
- Players are knocked through `SandboxKnock` only when they opted in; damage comes from a 15 HP burst budget and never takes them below 1 HP.
- A dummy kneels only by a pet it can reach. The pet stands facing its visitor (`Wait`, then `Petted`, both timed); danger, a player's command or a visitor that stops coming frees it.
- The kneeling dummy rechecks its reach every think through the target function passed to `NpcService:Emote`, and stands up once that returns nil.
- Event animals are client puppets on the events' seeded paths (`AnimalController:Puppet` through `EventController/Figures`); the events' server rules stay theirs.

## Common changes

- Tune an animal: its row in `src/shared/Config/Animals.luau`.
- Add a kind: a config row, a brain in `src/server/Services/AnimalService/Brains`, a layout in `Rigs`, a pose module, cue rows, and a pen plan in `Pens`.
- Spawn a free animal for a while: `AnimalService:Summon(kind, cframe, seconds, radius)`; add a fenced pen from code: `AnimalService:Pen(kind, cframe, size)`.

## Known limitations

- Phobia swaps are per pen: one nearby player with the setting swaps the animal for everyone.
- No island sea shark (no sea pen) and no ambient riders here; pet visits use `NpcService:Errand`.
- Sending the guard dog at a picked dummy needs the hand to call `AnimalController:SendDog`; until then it auto-targets the nearest dummy within 120 studs.
