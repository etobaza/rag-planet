# Ambience

Every looping background sound: weather, nature and city beds that follow the camera, and positional loops on landmarks and street furniture.

## Owns

| Path | Role |
| --- | --- |
| `src/client/Controllers/AmbienceController` | The one tick. `Beds.luau` eases, caps and plays the beds; `Emitters.luau` surveys cells, picks the nearest emitters and plays them |
| `src/shared/World/Soundscape.luau` | Pure maths: place weights of a spot (urban, busy, industrial, shore, nature) and the level of every bed. Tested by `tests/Ambience.luau` |
| `src/shared/Config/Ambience.luau` | Tick, caps, fade ranges, district weights, mix shares, and which landmark or street module carries which emitter |

## Outside the code

- Bed keys under `SoundService.Sfx.Ambience`, stereo loops with no `Tier`: `Dawn`, `Birds`, `Crickets`, `RainLight`, `RainHeavy`, `Breeze`, `Gale`, `Snow`, `CityHum`, `CityStreet`, `Industrial`, `Shore`.
- Emitter keys in the same folder, mono loops that need a `Tier` attribute: `Stadium`, `Port`, `Airport`, `PowerPlant`, `Ferry`, `Steam`, `Subway`, `FoodCart`, `Signal`, `Cafe`, `Buzz`, `Pond`. An emitter key without a `Tier` never plays, because its range is unknown.
- Flight rush keys under `SoundService.Sfx.Flight` (Sfx bus): `Rush`, `Sonic`, `Hyper`, stereo loops.
- A missing key is skipped and asked for again every few seconds; the audio controller remembers a missing key for the session, so a key added during Play needs a new session.
- The instance `Volume` is the trim of a key; code levels run from 0 to 1 on top of it and of the `Ambience` bus. Beds are mastered near -20 LUFS, so the bus trim (`Mix.BusTrim.Ambience`, 0.35) keeps several of them under the sound effects.
- The `LowMode` setting lowers both voice caps.

## Invariants

- `AmbienceController` is the only owner of looping ambience. Weather keeps its particles, grades and thunder ([World events](Events.md)) and hands over its eased weather and time weights through `EventController:Climate`.
- Morning is the sky with no time override: `EventController:Climate` reports its weight as what the dusk, day and night overrides leave, so the soundscape's leftover share is the dusk override.
- One tick at the config rate does everything; nothing runs per frame. Place weights and the emitter choice are recomputed only after the camera moves past the config distance, or when the downed or blast sets change.
- Place weights blend the four cells around the camera, so they never step at a cell edge. City weights fall to zero toward the middle of the park clearing.
- A bed level only eases toward its goal, slower near silence, so a change of district, weather or setting never jumps. A bed under the audible level is stopped, not left playing at zero.
- At most the config number of beds play; the loudest goals win and a playing bed gets a bonus so two beds near the cap do not swap back and forth. A bed that loses its place fades out first.
- Weather beds use the same altitude reach as the weather particles, read from the same config range.
- Emitters are heard through the listener at the camera: a landmark emitter sits over the centre of its footprint, a prop emitter on its street module, a pond emitter on the middle tile of a park cell that has a pond.
- Prop emitters come from `Street.Visit` for the nine cells around the camera, one cell surveyed a tick, own cell first, and only below the prop ceiling. The visit order is the prop index, so a prop in the client's downed set or inside a shockwave footprint is left out ([Street props](StreetProps.md)).
- An emitter starts inside its tier range and stops at its edge, where it is silent anyway. The nearest few by distance over range play, with a per-key limit; one that is pushed out by a nearer one fades.
- The tick allocates nothing while it is settled. Surveying a cell and starting a voice allocate.
- `Rush.luau` is the listener's own speed: its own loop reads `FlightController:GetFocus()` at `Rush.Tick` while any layer is wanted, else at `Rush.Idle`. Each layer ramps in by speed (m/s) and thins with altitude toward its `Floor`, so space is quiet but never silent. It is separate from the per-body flight loops in [Planet flight](PlanetFlight.md)'s aura.

## Common changes

- Retune a bed formula: `Soundscape.Levels`, with its shares in the `Mix` table of the config. Retune where it is heard: the district tables and `Fades` in the config.
- Add a bed: its key in `Beds` in the config and a level in `Soundscape.Levels`; the test fails a bed without a level.
- Put a loop on a street module: a row in `Props` and in `Emitters` in the config. On a landmark: a row in `Landmarks`, keyed by its id in the landmark table of `src/shared/World/CityLayout.luau`, and in `Emitters`.
- Change how far an emitter carries: the `Tier` attribute on its key. Loudness: the instance `Volume`.
- Retune flight speed sound: `Rush.Layers` in the config (speed range, air floor, pitch range); loudness is the instance `Volume`.
- Change the caps or the tick: `BedVoices`, `EmitterVoices` and `Tick` in the config; the second number of each cap is for `LowMode`.

## Known limitations

- Levels move in steps of one tick, not per frame.
- A landmark has one emitter at its centre, so the far ends of the airport are out of its range.
- Emitters keep sounding on a landmark whose pieces are destroyed, and plaza fountains and playground pools have none.
- The survey repeats the street placement that the furniture pool and the walking colliders already keep, because those lists are private to the flight controller.
- Nothing is occluded: a bed or an emitter sounds the same indoors, behind a tower or under water.
- Open sea inside the city bounds counts as shore, so gulls and quay water are heard far from land.
