# Flight feats

## Owns

- `src/server/Services/FlightService/Feats.luau`: turns each airborne pilot's server state into feat checks; the FlightService core calls `Step` every step, `Smash` on struck towers and `Landed` on a hero landing.
- `src/shared/Progress/FeatLadder.luau`: pure feat detection, combo chain and points; tested by `tests/FeatLadder.luau`.
- `Progress.Feats` and `Progress.FeatRules` in `src/shared/Config/Progress.luau`: every feat's callout, tier and points, and every threshold, cooldown and combo value.
- `ProgressService:Feat` (`Stunts.Feat`): banks the points into `Stats.Score` and the `Score` stunt, counts the feat's stunt and fires `FlightFeat`.
- `src/client/Controllers/UIController/Screens/Feats.luau`: the one-line callout (name, count-up, multiplier), the combo line with its window bar, and sounds. Top centre; on touch in the top band, centred between the round row and the Fly button (`roundRow`, `flyButton` mirror the Hud sizes).

## Outside the code

- Sounds `SoundService.Sfx.UI.Feat`, `FeatBig` and `FeatBank` are saved in the place (toolbox ProSoundEffects).

## Invariants

- Feats read only server state: speed is capped by the pilot's own dash power, and power-gated feats read the server's charge.
- Each feat fires once per crossing, then must re-arm (drop back under its threshold or leave its band) and wait out its cooldown, so holding a threshold never farms points.
- Sea and ground runs and smash streaks pay each tier once per run; a run started within the cooldown of a paid run starts from zero.
- Landing impact is capped by the fall speed tracked in flight, so a fast landing report alone never reaches a high tier.
- Feat stunt rows score 0; feat points go only through `:Feat` with the combo multiplier, so nothing pays twice and no `StuntScored` hit line doubles a callout.
- The combo chain lives on the server; clients only show the feat, points and chain in `FlightFeat`, which is server-to-client only.
- Callouts follow the `HitLines` setting. `Step` allocates nothing; per-pilot state is made once by `Feats.New`.

## Common changes

- Add a feat: a row in `Progress.Feats` (plus a stunt row if it counts or keeps a best), its rules in `FeatRules`, its check in `FeatLadder` and a case in `tests/FeatLadder.luau`.
- Tune thresholds, cooldowns and the combo window in `FeatRules`; the screen reads the same combo window.

## Known limitations

- Thresholds, points and sounds are not yet tuned in Play.
- `Smash` counts towers struck per step, not cells.
