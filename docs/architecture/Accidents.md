# City accidents

## Owns

- `src/server/Services/RescueService/Scene.luau`: picks a pristine city dummy near a calm walker, stages the accident, gathers bystanders and decides the ending.
- `src/shared/Rescue/Accidents.luau`: the accident kinds, how each injures the real body, how it worsens and which treatments cure it.
- `src/shared/Rescue/Pacing.luau`: per-player pacing (first delay, gap, calm window, odds, global cap).
- `src/server/Services/RescueService/init.luau`: the director loop, signal wiring and probe methods `Force(kind?, model?)`, `Send(model?)`, `Stats()`.
- `src/client/Controllers/RescueController`: the alert scan and screen pin; `src/client/Controllers/UIController/Screens/Rescue.luau` draws it.
- Tunables live in `src/shared/Config/Rescue.luau` (`Pacing`, `Pick`, `Scene`, `Ping`).

## Outside the code

- Casualty attributes: `Accident` (kind name), `Alert` (drives the client pin), `Waiting` (keeps NPC helpers away during the grace window), `Busy` (`Accident`, holds the dummy still).
- Player settings `Accidents` and `AccidentPing` in `src/shared/Config/Progress.luau`; the stunt and feat `Lifesaver`.
- Speech keys added to `src/shared/Sandbox/Lines.luau`: `Ambulance`, `Lifesaver`, `WrongAid`, `Oops`, `Overwhelmed`, `Unwell`, `Stung` (and the crew keys listed in [Rescue](Rescue.md)).
- Sound key `Rescue/Ping` (soft two-note chime, 2D).
- Every lead and hold pose must exist in Studio's `ReplicatedStorage.Rigs.Animations`.

## Invariants

- Accidents start only for a walking player who is not cruising, wanted, driving or recently fighting, and only on a pristine city dummy nobody is touching.
- The server seeds and runs everything; the client only reads `Alert` and draws a pin.
- Injuries go through the real body model, so medic tools, `ProgressService:Rescue` and NPC memory react as for any other casualty.
- A cure from a player sets the helper; any wrong tool first costs the `Lifesaver` feat, though the casualty still thanks and remembers them.
- A panic attack is cured only by the `Calm` talk, through `NpcService.Talked`.
- The crossing accident only becomes a casualty if real traffic hits the dummy.
- No limbs come off: accident stages rely on `Severing` being off for dummies.

## Common changes

- Add a kind: add a `kind(...)` row and its stage in `src/shared/Rescue/Accidents.luau`, then extend `tests/Accidents.luau`.
- Make accidents rarer or busier: `Pacing` in `src/shared/Config/Rescue.luau`.

## Known limitations

- Bench accidents need a dummy already seated; Crossing needs a road node within `Pick.Road`.
