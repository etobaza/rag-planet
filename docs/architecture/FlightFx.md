# Flight effects

Client-only flight visuals and sound for every flyer near the camera: wind and speed lines, the vapor cone near Mach, the fireball at full dash power, ground and sea wakes, scorch scars, slam bursts, and the own flyer's tower breaches. Flight itself is in [flight modes](FlightModes.md).

## Owns

- `src/client/Controllers/FlightController/Aura/init.luau`: `New`, `Step`, `Burst`, `Breach` and `Destroy`; binds flyers to pooled slots, picks a detail level by distance, and moves every hull in one `BulkMoveTo`.
- `src/client/Controllers/FlightController/Breach.luau`: predicts when the own fast low flyer enters and leaves a tower and plays the entry, plough and exit effects, camera shake and FOV punch at once.
- `Aura/Rig.luau`: one slot per flyer: stage levels (air, vapor, blaze, dirt, wet, skid), emitter rates, limb trails, ground wakes and scars, looped sounds, and the Boom and Ignite triggers.
- `Aura/Shell.luau`: beam rings for the vapor cone and plasma sheath, the fire and smoke trails and the fireball light.
- `Aura/Marks.luau`: pooled scorch scars, foam wakes, dust and spray curtains, and slam craters, faded on a coarse tick.
- `Aura/Bursts.luau`: pooled one-shot emitters and sounds for Boom, Ignite, Slam, Smash and the breach entry, plough and exit.
- `Aura/Recipes.luau`: every particle recipe (hull, nose, kick and burst groups). `Aura/Aim.luau`: frame and ramp helpers. `Aura/Sounds.luau`: voices cloned from `SoundService.Sfx.Flight`.
- `src/client/Controllers/UIController/Screens/Rush.luau`: screen speed lines, heat edges and the Mach flash, read from `FlightController:GetDash()`.
- `assets/images/Flight`: AirLines, SpeedLines, FlameTongues, Vapor, Plasma, Scar and Crater; fireball, flare, spark, dust, debris, shock ring and water sheets are shared from `assets/images/Effects`.

## Outside the code

- Sounds are `SoundService.Sfx.Flight.<Key>` holders whose child Sounds are variants: loops `Wind`, `Roar`, `Scrape`, `Spray`; one-shots `Ignite`, `Boom`, `Slam`, `Smash`. Variant `Volume` and `PlaybackSpeed` are the base gain and pitch; looped variants need `Looped`. Missing keys are skipped.
- The FlightController core owns the body list and calls the API; Aura reads only the `Body.luau` fields. It sends the own body, low flyers posed by `Fliers.luau` and puppet copies, none above `Planet.AuraCeiling`, and bursts a slam on a hero landing or a fast sea entry and a smash when a tower hit near the own fast body arrives, unless a breach played within the last second.

## Invariants

- Everything is client-only and pooled at `New`: slots, burst emitters, sound voices, scars and craters scale with `Pace.Tier()`, and emission scales with `Pace.Scale`. Nothing is created per frame.
- `Step` runs every render frame after bodies move, and returns at once with no flyers, no busy slots and no live marks.
- A released slot that has already faded is cleared at once, so no emitter is left on at a trickle. A slot whose body jumps (teleport, reuse) clears its trails instead of streaking across the gap.
- Flyers beyond the reach in `init.luau` get no slot unless local; when slots run out, the farthest remote flyer gives its slot to a nearer one. The local flyer is never evicted.
- Detail by camera distance (`detail` in `init.luau`): close adds speed streaks, the fireball light and limb trails; mid adds vapor, flame and ember particles, ground wakes, scars and looped sound; far keeps the cone and sheath beams, fire and smoke trails, and the fireball.
- Stage thresholds live in `Rig.luau`: vapor ramps in just under `Flight.Mach`, blaze ramps in near full dash power and thins the cone, ground effects need low altitude and speed.
- Beam and Trail textures run lengthwise along the image's vertical axis; `VelocityParallel` particles stretch along the texture's horizontal axis, so line textures carry a `Turn` of ±90 in their recipe.
- Bursts cull visuals by distance from the current camera, but always play their sound.
- Marks fade through quantised transparency sequences shared by every beam, so fading never allocates. Scar textures never scroll (`TextureSpeed` 0); only spray curtains do.
- Hull attachments (limb trails, kick) are set in the hull's local space against the frame it is about to be moved to, so they stay on the body at any speed.
- A scar chain restarts instead of bridging a vertical jump in the ground probe (tree tops, roofs).
- Breach traces the same tower boxes and standing cells the server sweeps (`CityLayout.Contact`, `Structure.Trace`), only in Air mode at `ImpactSpeed` or more and under `BreachCeiling`. It sends nothing and never carves; the server's carve, rebake and debris still arrive a round trip later.
- Until that carve arrives a tower's inside is not drawn, so the plough fills the path with puffs and the entry raises the collapse murk, rather than predicting cells. An exit bursts only through standing cells, so leaving by an old hole is quiet.
- Breach sprays carry the flyer's speed (`Carry` in `Recipes.luau`) so debris and dust stay ahead of the camera, and take the tower's wall colour. They use the burst bank, collapse cues and the collapse debris parts (thrown without trails); the plough interval stretches on lower tiers and a lower load scale.

## Common changes

- Tune a stage: its ramp in `Rig.luau` `stages`, its rates in `Rig.luau`, its look in `Recipes.luau`.
- New particle: a recipe in `Recipes.luau` (group `Hull`, `Nose`, `Kick` or `Burst`) and a `rate` or `Bursts.Emit` call.
- New one-shot: a key in the `shots` table in `Bursts.luau`, a composer function there, and a holder under `SoundService.Sfx.Flight`.
- New image: add it under `assets/images/Flight` and run `scripts/sync-assets.ps1`; draw beam and trail art with the length running top to bottom.
- Tune breaches: the `Breach*` keys in `src/shared/Config/Planet.luau` (ceiling, chain window, shake, punch, murk, plough puff interval) and the `Shrapnel`, `Splinters`, `Tracers` and `Gust` recipes.

## Known limitations

- Aura sounds bypass `AudioController` buses and its low-effects mode.
- Atlas grids used here are not registered in `src/shared/Utils/ParticleTexture.luau`.
- Scars and craters are local to each client and are not replayed to players who arrive later.
- Breaches cover towers only; landmarks and bridges still get just the late smash. Other players see only the server's carve effects of someone else's breach.
- Breach effects have not been seen on a phone or at the lower tiers.
