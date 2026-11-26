# Ring bouts

Handoff for dummy boxing in the fight ring: the rules are written and wired, but auto bouts are switched off until dummies can physically enter the ring. Dummy brains are in [Dummies.md](Dummies.md); the ring toy is in [Playground.md](Playground.md).

## Owns

- `src/server/Services/NpcService/Ring.luau`: a bout (walk in, bell, fight, count-out, win), the boxer step (hold distance, circle, lunge, jab or hook, dodge or guard by skill, stagger), punch landing and ringside watchers.
- `src/server/Services/PlaygroundService/Toys/FightRing.luau`: picks or spawns two fighters, rings the bell, captions, confetti and the round timer.
- `src/shared/Config/Npc.luau`, table `Ring`: every boxing number, taken from the reference game's ring rules.
- `src/server/Services/NpcService/Types.luau`: `Boxer` and `Ringside`, the per-dummy bout state.

## Outside the code

- The ring model needs `Center`, `Corner1` and `Corner2` attachments on its root; the mat is a square of half-size 14 studs around `Center`, at `Center` height.
- The placed ring is raised about 4 studs with ropes and no steps, so a walking dummy cannot reach the mat.
- Strike clips come from `ReplicatedStorage.Rigs.Animations`: `Jab` (both jabs), `Hook`, `FightStance`, `Stumble`, `Cheer`; dodges and guards are gestures in `src/client/Controllers/NpcController/Gestures.luau`.

## Invariants

- A bout is server state only; clients see it through `Mode`, `State` (`RingWalk`, `Ring`, `RingWin`, `RingWatch`), `Pose` and `Act`.
- A boxer is never calm (`Brain.Calm`), takes no hit reactions and cannot be provoked; `NpcService` steps it through `Ring.Think` before fights and orders.
- A fighter is beaten when dead, unconscious, or down for the count seconds in a row; knockouts come from the head-blow rule in `src/shared/Sandbox/Body.luau`, not from a separate health bar.
- The toy never marks boxers `Busy`: a busy dummy skips its brain and would stand still.
- Fighters walk to a door point just outside their corner; on arrival, or when stalled, they are placed on the mat, and a boxer off the mat during the fight is placed back at its corner.

## Common changes

- Turn auto bouts on: set `Ring.Auto` in `src/shared/Config/Npc.luau`; a bout then starts `RoundGap` seconds after the last while a player is within `Audience` studs.
- Start one by hand: the ring's bell prompt, or `NpcService:RingPair` then `NpcService:RingBout` with an arena table.
- Retune the exchange: `Ring.Swings` (hit time, length, power, head chance per swing) and the distance numbers beside it.

## Known limitations

- Untested end to end: the last Play test ran before the door-point and place-on-mat fix, and showed both fighters stuck on the ground outside a corner, trading almost no punches because lunges aim inside the mat.
- Needs a ladder, steps or a ground-level mat so the walk-in is real; until then entry is a placement, not a climb.
- No watcher was assigned in that test; check `ringside` in `Ring.luau` finds calm dummies within `CallRadius` once fighters reach the mat.
- No dedicated clips for left and right jabs, stepping footwork, backing off or the win pose; `Jab`, plain walking and `Cheer` stand in.
- The loser only walks to the exit point; the reference also sends it out through a gate.
- A player standing in the ring is ignored; the reference lets boxers fight the player there.
