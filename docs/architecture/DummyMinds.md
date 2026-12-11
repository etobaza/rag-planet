# Dummy memory, reactions and talk

## Owns

- `src/server/Services/NpcService/Recall.luau`: the pure memory model (records, decay, salience eviction, moods, gossip share, recall answers, identity minds), tested by `tests/Recall.luau`.
- `src/server/Services/NpcService/Senses.luau`: pure perception (loudness, hearing, sight cone, reaction delay, snap choice, held-tool bearing, the ordered urgent queue), tested by `tests/Senses.luau`.
- `src/server/Services/NpcService/Alarm.luau`: the urgent burst queue that turns stimuli into snap reactions and immediate thinks.
- `src/server/Services/NpcService/Memory.luau`: server glue from deeds, witnesses, talk and gossip into records.
- `src/client/Controllers/TalkController.luau`: talk offer, target, prompt and open or close of the Talk window.
- `src/client/Controllers/UIController/Screens/Talk.luau`: quick and context chips, the full lists and free text.
- Tunables: the `Minds` block in `src/shared/Config/Npc.luau`; reply lines in `src/shared/Sandbox/Lines.luau`.

## Outside the code

- `TalkPrompt`, a client-made Custom-style ProximityPrompt (T, gamepad DPadUp) parented to the offered dummy's root; it draws no UI, the HUD Legend row and the touch Talk button show it.
- Dummy `Look` attribute names the player a reply addresses; clients fill `{you}` in lines from it.

## Invariants

- Memory is per server and per dummy identity (`Id`): a mind survives Respawn, Revive All and lost-summon returns, and is dropped when a dummy is removed for good. Death wipes nothing, so a revived dummy remembers its killer.
- Records are bounded: 8 players per dummy (least salient evicted), 3 episodes, 2 sightings, 96 minds (oldest dropped). Nothing about memory replicates except reply lines.
- Every stimulus goes through the one `stimulus` funnel in `NpcService/init.luau`, which fires `NpcService.Stirred` and raises `Alarm`; merged duplicates fire nothing.
- Alarm reacts at most 4 dummies per frame from a 32-slot queue ordered by reaction time (nearest, jumpiest and idle first); everything else waits for the normal scheduler.
- Snap reactions need no pathing: turn, startle, duck, freeze then run, hands up, dive aside. Screams, thuds, sirens and drawn weapons only turn heads, so panic never cascades.
- Talking needs no tool. The server keeps the same `NpcTalk` checks; an `Unknown` intent with zero words is the attend request that stops the dummy, faces the player and greets by mood.
- The held tool's family sets the talk bearing (`BearingFamilies`): gunpoint stammers and obeys more but counts as a threat, medic tools earn trust from hurt dummies, melee makes them wary.
- Police calls are guarded: a dummy with a fresh bad sighting or a deep grudge phones at most once per 60 s per dummy and once per deed, and calls `LawService:Report` only if it exists.

## Common changes

- New deed: append it to `Minds.Bad` or `Minds.Good` with a `Deeds` row, then add one matching line, in order, to `RecallBad` or `RecallGood` and `RecallSaw`; `tests/Recall.luau` checks the counts.
- New stimulus source: call `NpcService:Stimulus(kind, position, radius, by, loudness, source)`; give a new kind a `Loudness` row and, if it should snap, a case in `Senses.Snap`.
- New quick chip: add a row to `chips` in the Talk screen; the name must exist in `Talk.Orders`, `Socials` or `Questions`.
- Other systems read memory through `NpcService:Standing`, `Recall`, `Grudge` and `Witnesses`, and write it with `Remember`.

## Known limitations

- Ambient dummies restocked after death get a new identity, so their memory ends with them.
- A vehicle bearing down is left to the vehicle dodge in `VehicleService/Impacts.luau`; the `Car` kind and dive snap fire only when a caller sends it.
- The held tool stays raised while talking; no posture lowering.
- Gossip spreads standing only, not the episodes behind it.
