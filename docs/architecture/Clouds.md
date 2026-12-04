# Clouds

Fair-weather cumulus over the island that the pilot can fly around and through. Client only; nothing is replicated or simulated on the server.

## Owns

| Path | Role |
| --- | --- |
| `src/shared/World/Clouds.luau` | Pure field: which cell holds a cloud, its centre, base, radius and height, and the size level for an altitude. Tested by `tests/Clouds.luau` |
| `src/client/Controllers/FlightController/Clouds.luau` | Slot pool, puff layout and shading, fades, the vapour level and the mist emitter |
| `src/client/Controllers/FlightController/Atmosphere.luau` | Turns the vapour level into fog and a small brightness lift |
| `src/shared/Config/Clouds.luau` | Every tunable: cover, sizes, reach, slot and puff counts per quality tier, fades, colours, mist and fog |

## Outside the code

- `assets/images/Clouds/Whole.png` (whole small cumulus, the silhouette puff) and `Puffs.png` (cloud fragments for every other puff) are photographic 4x4 sheets drawn through `ImageRectOffset`; `Mist.png` is a 2x2 particle flipbook registered in `src/shared/Utils/ParticleTexture.luau`.
- Sources are generated on black into the Git-ignored `codex-images/clouds` and converted by `scripts/prepare-sprites.py` in `wisp` mode, so alpha follows brightness and edges stay see-through. `cloud` mode makes interiors opaque and gave hard, dark lens shapes; do not use it for cloud sheets.
- Puff colours are multiplied by the flight `FlightGrade` tint after they are set, so the config colours are chosen whiter and cooler than they look on screen.
- Instances live in `workspace.Perigee.Clouds`: one invisible part per slot with an attachment and BillboardGui per puff, plus the `Mist` part.

## Invariants

- The field is a pure function of the seed, level and cell, so every client sees the same clouds without any network traffic.
- Clouds are BillboardGui puffs, not particles: they must show at any range and on the lowest graphics level, and a cloud must keep its shape while it is in view.
- Clouds exist only where render space is absolute and static. They fade out before the wrap radius, before the frame radius and toward the altitude ceiling, so no cloud ever has to move.
- Cell and cloud size double at each altitude level, so the number of clouds in reach stays bounded as speed grows. A level change retires every slot and fades the new level in.
- Slots and puffs are pooled and created on first use. Per frame the module only measures each slot; it writes a property only when a quantised alpha, detail or tone step changes.
- Puff alpha, colour and enabled state are owned by the paint step. The first puffs of a cloud form the far shape; the rest fade in with distance.
- Shading is unlit and computed here: the sun side of a cloud, the side of the sky it sits in, distance haze and the altitude dusk. The sun direction is read once at creation, after the flight lighting is set.
- A puff melts as the camera nears it, and every cloud dims with the vapour level, so the camera never looks through stacked full-screen quads.
- The vapour level is the only output. The atmosphere quantises it before touching fog.

## Common changes

- More or fewer clouds, or bigger ones: cover, clump, radius and height in the config; the test bounds follow the config.
- Cost on a device class: slots, puffs, far puffs, detail range and reach per tier.
- Look: the colour table, opacity, glow, tilt, haze and dusk; puff roles and placement are in the client module (first puff is the whole-cloud silhouette, base puffs are darker and slightly flattened).
- New art: replace a sheet with the same grid, then run `scripts/sync-assets.ps1`.

## Known limitations

- Puffs face the camera, so a cloud seen from straight above shows its side-view shapes.
- Clouds cast no shadows, are not lit by lightning or explosions, and do not react to weather events.
- Two overlapping puffs at nearly the same camera distance can swap draw order.
- There is no in-cloud sound.
