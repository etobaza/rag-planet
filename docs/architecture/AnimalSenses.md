# Animal senses

## Owns

- `src/server/Services/AnimalService/Senses.luau`: the stimulus queue per awake pen, hearing, reactions as timed states, mood and focus attributes, and the hooks into other services.
- `src/server/Services/AnimalService/Watch.luau`: surveys players, pet owners, dummies near fences, vehicles and running events, and turns them into stimuli.
- `src/server/Services/AnimalService/Moves.luau`: how a reacting animal moves (face, back off, bolt for shelter, stalk the fence, approach, lunge or ram the bars, surface, sink, throw dirt).
- `src/server/Services/AnimalService/Temper.luau`: pure temperament maths (habituation, drives, mood hysteresis, focus choice), tested by `tests/AnimalTemper.luau`.
- `src/shared/Config/AnimalSenses.luau`: stimulus kinds, reactions, per-species rules and tempers, moods, event happenings, voices, tool classes and all survey and look numbers.
- `src/client/Controllers/AnimalController`: `Gaze` (what the head looks at), `Turn` (damped head spring, tested by `tests/AnimalGaze.luau`), `Expression` (flinch jolt, mood breathing, overlay reactions) and `Startle` (local flinches from effect, shot and vehicle packets).

## Outside the code

- Anchor attributes written only on change: `Mood` (absent when calm), `Focus` (quantised point of interest), `React` then `ReactAt` (server time of a short overlay such as `Flinch`, `Growl`, `Snort`, `Hop`). Reactions that move use the normal `State`, `Act`, `At` and `Look`.
- Hooks added to other systems, all optional and guarded: `FxService:Tap(callback)`, a fourth `direction` argument on `CombatService.Fired`, `VehicleService.Honked(model, position, bell)` and `EventService.Began(key, center, radius, lead, length)`.
- Signals it listens to: `NpcService.Stirred` when present, `NpcService.Knocked`, `Killed` and `Struck`, `VehicleService.Struck` and `Wrecked`.
- Player facts it reads: character attributes `Tool`, `Ragdoll` and `Cape`, player attribute `Flying`, the humanoid's health and floor, and an upper torso coloured red.
- `AnimalService:Sense(kind, position, loudness, source)` lets any server system push a stimulus.

## Invariants

- Only awake pens hear anything; a stimulus is culled by squared distance to each pen before it is queued, and each pen keeps a small merged queue drained once per brain tick.
- An animal reacts only from one of its species' calm states (or to beat a weaker reaction already running), never while holding prey, and hands back to its brain through the species exit state when the reaction ends.
- Effects and NPC stimuli raised while animals think are muted, so an animal's own dust or roars never feed back; voiced reactions push their own stimulus instead.
- Mood scales hunting range through `Data.Bold`; an afraid animal does not hunt or strike.
- Overlays, gaze, breathing and flinches are client-only and add no instances; poses still write one batched `BulkMoveTo` per frame.
- A pet's owner is the last player to command it; rules named `Owner<Kind>` apply only to that player's stimuli.
- Roars, rears, bellows and snaps scare dummies through `NpcService:Scare`; barks, beats and howls report through `Incident`. Players are only hit by the existing opted-in strike rules.

## Common changes

- Tune how a species reacts: its rule table and temper row in `src/shared/Config/AnimalSenses.luau`.
- Add a stimulus: a `Kinds` row, rules for the species that care, and a push from `Watch`, a signal in `Senses.Start`, or `AnimalService:Sense`.
- Add a reaction: a `Reactions` row, a move in `Moves` if none fits, pose lines for its state in `Poses/`, and a cue row in `Cues`.
- Make an event stir animals: an entry in `Events` keyed by the event's key.

## Known limitations

- Rigs have no ears, eyes or hackles; mood shows through head tilt, tail carriage, breathing and posture only.
- Players cannot sneak: slow walking near a pen counts as sneaking.
- Stare and point use the character's facing, not the camera.
- Pets cannot hear players talk (no player talk hook exists), and they stay inside their pen circle when rushing to an owner.
- The gorilla throws dirt as effects, not a physical object.
