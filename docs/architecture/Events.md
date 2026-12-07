# World events

One-tap park events (the reference's 24 plus earthquake, lightning storm, firework show and rescue alarm), ambient weather and time-of-day grades, and server headlines.

## Owns

| Path | Role |
| --- | --- |
| `src/server/Services/EventService` | Request queue and cooldown, charges through `ProgressService:UseEvent`, seeds, 8 Hz server effects per event family, KO tally, headlines |
| `src/client/Controllers/EventController` | Deterministic visuals per event family in `Scenes/`, pooled parts and emitters (`Kit`), colour grade (`Grade`), weather (`Weather`), camera shake and FOV punch |
| `src/shared/Config/Events.luau` | Catalogue: keys, captions, lengths, radii, moods, loops and per-event `Tune` numbers |
| `src/shared/Sandbox/Seeded.luau` | Pure hash RNG and timeline helpers. Tested by `tests/Seeded.luau` |
| `src/shared/Sandbox/EventPlan.luau` | Shared deterministic plans: drops, bomb lines, funnel and wander paths, rings, wave front, giant and T-rex acts |
| `src/server/Services/EventService/Headlines.luau` | Deadpan headline templates. Tested by `tests/Headlines.luau` |

## Outside the code

- Sounds under `SoundService.Sfx`: `Event/<event key>` stingers, `Event/*` loops and one-shots named in the scenes (siren, thunder, quake, giant and T-rex steps, fireworks), `Blast/*`, `Animal/*`, `Music/Disco`, `Music/Fireworks`. A missing sound is skipped.
- The giant clones `ReplicatedStorage.Rigs.Dummy` and plays `Walk`, `Idle`, `Kick`, `Throw` and `SwingTwoHand` from `Rigs.Animations`.
- Without `NpcService` `Emote` and `Scare` methods, dance, cheer and scare set the NPC `Pose` attribute (`Dance`, `Cheer`, `Cower`) for their length.
- Player settings read on the client: `Weather` (1 Auto, 2 Clear, 3 Rain, 4 retired (was Fog, acts as Auto), 5 Storm, 6 Wind, 7 Snow; saved ids never shift; hidden while only Clear is enabled), `TimeOfDay` (1 Morning, the default and no override, 2 Dusk, 3 Day, 4 Night), `LowMode`, `SpiderFree`, `SnakeFree`.
- Studio Play tests use the `Workspace.OnlyGoodWeather` Boolean attribute. `true` forces clear weather and `false` restores normal weather selection.

## Invariants

- One `EventStart` packet (id, seed, start server time, centre, heading) per event; every client derives all positions and timings from `EventPlan`. Late joiners send `EventSync` and fast-forward up to 600 s.
- The server ticks events at 8 Hz and holds no Heartbeat when nothing is queued or running. The client loop runs only while a scene, weather, grade or shake is live; a 4 s poll wakes it for weather.
- Players are only toppled and pushed. Blasts pass the event owner as `by`, so a non-PvP player takes no damage and the owner gets the KOs.
- Flung bodies are steered to land inside the park (`Forces.Contain`), because the server has no city collision.
- Weather is a function of server time (420 s slots) unless the `Weather` setting picks one; an event can push its own weather until it ends. For now `Events.Weathers` holds only Clear, so the roll and the setting always give Clear; events still push their own weather (Fog, Storm, Snow), kept light so the view stays clear. Grades are an extra `ColorCorrectionEffect` plus a nudge on the flight `Atmosphere` that yields whenever flight lighting rewrites it.
- Weather plays no loops of its own, only thunder. `EventController:Climate` hands the eased weather and time weights to [Ambience](Ambience.md), which owns every rain, wind and nature bed; an event that pushes weather changes those beds through the same weights.
- Event keys match `Progress.Events`; the four extras not priced there start without a charge.
- Zero gravity scales the workspace gravity that was set when it began and restores it.

## Common changes

- Add an event: a row in the config, a server handler in one of `Strikes`, `Storms`, `Crowds` or `Packs` in the service, a client handler of the same key in `Scenes/`, any shared path in `EventPlan`, then a price row in `src/shared/Config/Progress.luau`.
- Tune an event: its `Tune` table in the config. Moods and weather looks: `Grade.Moods` in the controller.

## Known limitations

- No animal service exists, so animal events draw part-built animals on seeded paths and the server bites whatever is in reach of those paths.
- Dummy rain, mini dummies and the rescue alarm spawn real NPCs only up to `NpcLimit`, and despawn them 75 s after the event ends.
- Time of day is a colour grade over the fixed flight sky (morning clock, set in `src/client/Controllers/FlightController/Atmosphere.luau`), not a moving sun.
- Lightning chains pick their bodies separately on client and server and can differ by a body.
