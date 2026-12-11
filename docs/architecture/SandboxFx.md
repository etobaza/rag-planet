# Sandbox effects and sound

Client gore, effects and sound playback for the [Ragdoll sandbox](Sandbox.md): particles, pools, splats, body marks and tints, gibs and debris, tracers, projectiles in flight, stuck items, status effects on dummies, and the pooled sound engine.

## Owns

- `src/client/Controllers/FxController`: one Heartbeat loop; `init.luau` decodes `SandboxFx`, `SandboxMark` and `SandboxShot`, maps each `Wire` kind to a handler and exposes the API tools call to predict effects (`Play`, `Mark`, `Burst`, `Hold`/`Free`, `Tracer`, `Muzzle`, `Projectile`, `Bolt`, `Trail`, `Beam`, `Unstick`, `Wipe`, `Pulse`, `SetLow`, `SetGore`, `SetColor`, `Swatches`, `Jolted`).
- `Recipes.luau` (particle recipes), `Emitters.luau` (emitters pooled per recipe and quarter-step scale, live-particle budget), `Flats.luau` (pooled flat primitives and fades), `Pools.luau`, `Splats.luau`, `Marks.luau`, `Status.luau`, `Pieces.luau`, `Shots.luau`, `Shapes.luau`, `Stuck.luau`, `Goo.luau`, `Impacts.luau`, `Blasts.luau`.
- `src/client/Controllers/FxController/GoreRules.luau`: pure gore numbers (pool growth and merge, mop, bruise steps, burn and acid ramps, hole and slash sizes, jolt falloff, red-band check), tested by `tests/GoreRules.luau`.
- `src/client/Controllers/FxController/Cues.luau`: every sound key the effects play.
- `src/client/Controllers/AudioController`: pooled voices from `SoundService.Sfx`, rolloff tiers, buses, loops, levelled 2D beds (`Bed`, `SetLevel`), caller-tuned positional loops (`Drone`, `SetPitch`), a key's tier range (`Reach`); category defaults in `Mix.luau`. A bus plays at its `Mix.BusTrim` times the player's volume setting, so the settings never undo the mix.
- `src/client/Components/ShowcaseGlow.luau`: the pillar, twinkles, motes and stand ring around a `SandboxShowcase` tool, tinted by its price tier; tiers and reach in `Sandbox.Showcase`.
- `assets/images/Goo` (spray and drop sheets) and the `HitStar`, `Lightning`, `Muzzle` and `Sparkle` sheets in `assets/images/Effects`, all white so code tints them.

## Outside the code

- Sounds are `SoundService.Sfx.<Category>.<Key>`: a Sound, or a holder whose child Sounds are variants. Optional attributes on the key: `Tier` (Close, Mid, Far, Huge), `Limit`, `Gap`, `Vary`. Missing keys are skipped.
- Clips made for this game live in `assets/sounds/<Category>/<Key><n>.ogg`; after `sync-assets.ps1`, put the id from `src/shared/Assets/Sounds.luau` on the matching `Sfx` variant. Variant `Volume` evens out loudness within a key.
- A store clip with leading silence plays from `PlaybackRegion` (`PlaybackRegionsEnabled`) so it lands on its cue.
- `AudioController:Play` takes `"Category/Key", at, volume, pitch` or the older `category, key, at, options`.
- Gibs and debris use the `SandboxDebris` collision group when the server has registered it.
- Status effects read the NPC attributes `Burning`, `Frozen`, `Shocked`, `Zombie`, `Poison` and `Scald` on models in `workspace.Sandbox.Npcs`.
- A full revive increments `Restored` to clear the body's marks, drips, tints and stuck items on clients.
- Revive All sends `Wire.Reset` to every client, clearing accumulated world stains, debris and lodged items before new effects arrive.
- `Status` also reads the playground's `Char` and `Acid` (0-100 tint levels), `Paint` (a Color3 that becomes the tint base), and `HazardStage` with `Hazard` (a burst and cue per stage; acid stages clear marks and stuck items from parts flagged `Dissolved`).
- Each client makes a local `workspace.SandboxFx` folder and a `Lighting.SandboxFlash` colour correction for blast flashes.

## Invariants

- Everything here is client-only, pooled and capped (pools 30, splats 30, world holes 40, ground marks 8, body marks 180, gore pieces 60, debris 40, casings 24, stuck items 40/30 nails/16 stars, flights 24, tracers 32, bolt segments 64, live particles 450); low-effects mode halves them.
- A showcase glow has at most four emitters or beams and runs only within `Sandbox.Showcase.Reach` of the camera; one shared 2 Hz check toggles every glow and stops when none exist.
- Gore surfaces are tinted primitives sharing one material, never decals, so they instance; no FX casts shadows.
- Tint marks (`Bruise` to `Infect` in `Wire.luau`) carry their level in the offset's X; bruise is per part, the rest are body-wide.
- `Wire.Shot` carries the tool id as its amount; `Wire.Break` carries a `Wire.Debris` material plus 16 times a size step.
- Replays follow the server's flight: a boomerang's velocity is its heading times its loop distance (drawn with `Combat.Boomerang`), and Rocket and Fireworks gain 160 studs/s² up to 180 studs/s.
- The `Wire.Unstick` mark removes stuck items from a part for everyone: a zero offset pulls all of them, otherwise the one nearest that local point.
- A head-destroying hit severs the head (it stays as a loose part) and sends `Shards` at its position: small chips at 0.4 of the nearest head's size, in its colour. No part is hidden or removed.
- A stump (`Wire.Stump`) is one black disc on the cut face; gore colour changes leave it black.
- Goo is never red: `SetColor` rejects red, brown and wine hues; gore off turns goo grey and fluids clear and replaces gibs with a puff.
- The camera owner listens to `FxController.Jolted(trauma, fov)` for blast shake and punch.
- `Wire.Shake` is a camera shake: amount is trauma × 100, attenuated from the camera by `GoreRules.Rumble`, and played through `Jolted`.
- `Wire.Cue` plays sound `Cues.Arms[amount]` at its position; servers name it with `Wire.Cues` (armed dummies' reload, pin, charge beep, detonator, chainsaw, lasso, blink, megaphone, dropped-tool clatter).

## Common changes

- New effect: a recipe in `Recipes.luau`, a composer in `Goo`, `Impacts` or `Blasts`, a kind in `src/shared/Sandbox/Wire.luau` and a line in the handler table in `init.luau`.
- Register new particle atlas grids in `src/shared/Utils/ParticleTexture.luau`, shared by sandbox, vehicle, event and flight effects.
- Use single-frame textures from `assets/images/Effects` for beams.
- New sound key for an effect: add it to `Cues.luau` and author it under `SoundService.Sfx`.

## Known limitations

- Marks and stuck items are not replayed to players who arrive later.
- Body tints assume the part colours a dummy spawns with.
