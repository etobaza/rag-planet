# Ring bouts

Dummy boxing in the fight ring. Dummy brains are in [Dummies.md](Dummies.md) and the ring toy is in [Playground.md](Playground.md).

## Owns

- `src/server/Services/NpcService/Ring.luau`: a bout (walk in, bell, fight, count-out, win), the boxer step (hold distance, circle, lunge, jab or hook, dodge or guard by skill, stagger), punch landing and ringside watchers.
- `src/server/Services/PlaygroundService/Toys/FightRing.luau`: picks or spawns two fighters, rings the bell, captions, confetti and the round timer.
- `src/shared/Config/Npc.luau`, table `Ring`: every boxing number, taken from the reference game's ring rules.
- `src/server/Services/NpcService/Types.luau`: `Boxer` and `Ringside`, the per-dummy bout state.

## Outside the code

- The kit needs `Center` and numbered `Approach`, `Landing`, `Gate` and `Corner` markers. Each entrance has a broad stair and an open rope gap.
- The ring bleachers register first-row `Watch` markers as spectator seats. Their aisle and upper rows also remain walkable.
- Strike clips come from `ReplicatedStorage.Rigs.Animations`: `Jab` (both jabs), `Hook`, `FightStance`, `Stumble`, `Cheer`; dodges and guards are gestures in `src/client/Controllers/NpcController/Gestures.luau`.

## Invariants

- A bout is server state only; clients see it through `Mode`, `State` (`RingWalk`, `Ring`, `RingWin`, `RingWatch`), `Pose` and `Act`.
- A boxer is never calm (`Brain.Calm`), takes no hit reactions and cannot be provoked; `NpcService` steps it through `Ring.Think` before fights and orders.
- A fighter is beaten when dead, unconscious, or down for the count seconds in a row; knockouts come from the head-blow rule in `src/shared/Sandbox/Body.luau`, not from a separate health bar.
- The toy never marks boxers `Busy`: a busy dummy skips its brain and would stand still.
- The bell starts the fight when both boxers have climbed and reached their corners. An obstructed walk-in times out, and boxers entering or leaving use the same physical route.
- Ringside dummies reserve their seat after walking to its approach. The bout releases their seat and standing pose when it closes.

## Common changes

- Turn auto bouts on: set `Ring.Auto` in `src/shared/Config/Npc.luau`; a bout then starts `RoundGap` seconds after the last while a player is within `Audience` studs.
- Start one by hand: the ring's bell prompt, or `NpcService:RingPair` then `NpcService:RingBout` with an arena table.
- Retune the exchange: `Ring.Swings` (hit time, length, power, head chance per swing) and the distance numbers beside it.

## Known limitations

- No dedicated clips for left and right jabs, stepping footwork, backing off or the win pose; `Jab`, plain walking and `Cheer` stand in.
- Matches are between dummies. Players can walk into the ring and use the bell.
