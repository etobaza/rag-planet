# Patrols, trouble and police boats

Police answering trouble among dummies, ambient patrols, and police boats. The chase they join is [Wanted](Wanted.md); their cars and helicopters are [Law vehicles](LawVehicles.md).

## Owns

- `src/server/Services/LawService/Trouble.luau`: trouble records behind `LawService:Trouble`, `Settle` and `Status`: dispatch by kind and severity, challenge, surrender, cuffing, escort, scene posts, zombie outbreaks and clearing.
- `src/server/Services/LawService/Patrol.luau`: ambient patrols near walking players: a cruiser rolling past (`Cruise`), a parked stop (`Stop`) and a pair of beat cops on foot (`Beat`).
- `src/shared/Law/Triage.luau`: pure rules for both: fleet rows by severity, merging, helicopter threshold, surrender rolls, street projection, scene posts, beat waypoints and the seeded patrol schedule.
- `src/server/Services/LawService/Marine.luau`: police boats: tides, hunt, relay, deck fire, beaching, quay cover (`order.Bank`) and water trouble visits. Boats live in `context.Cars` with `Boat = true`; `Motor` skips them.
- `src/shared/Law/Marine.luau`: pure water maths (berths ahead and behind, clear water, boxing, relay, bank and landing points) and the boat chase tuning `Course` and `Hunt` the chauffeur uses for hulls.
- `src/shared/Config/Law.luau`: `Trouble` (kinds, budget, timings, `Posts`, `Thanks`), `Patrol`, `Marine` (boat fleet and tides per star), `Retire` (removal out of sight) and `Tip` (dummy witness tips).
- Lune tests: `tests/Triage.luau`, `tests/Marine.luau`.

## Outside the code

- Law vehicle attribute `Duty`: `Patrol` (lights and siren off), `Trouble` (answering a call), or nil while chasing a wanted player.
- A culprit that gives up carries `Task = "Arrest"` and the `HandsUp` hold; once cuffed it carries `Cuffed = "Back"` until it rides away or the trouble clears.
- Dummies with `Medic == true` are medics: a player hurting one commits `MedicAssault`.
- Lines `CopHalt`, `CopScene`, `CopClear`, `Surrender` and `CopThanks` in `src/shared/Sandbox/Lines.luau`; the `Citizen` stunt in `src/shared/Config/Progress.luau`; the `Citizen` notice shows as a toast.

## Invariants

- Other systems report trouble through `LawService:Trouble`; anything a player does stays `LawService:Crime`. Reports inside the park, or with no walking player within `Trouble.Reach`, are refused.
- A report within `Merge` of an open record joins it: the higher-ranked kind wins and severity adds up to `Cap`. At most `Limit` records are open at once.
- Response scales with severity: each kind's `Fleet` rows unlock at its `At` thresholds, and from its `Air` severity an unowned helicopter circles the scene.
- Trouble and patrols leave `Reserve` units and two vehicles free for wanted waves.
- A wave that finds the budget full drafts busy trouble or patrol units nearby instead of adding more: the car, its crew and any unowned trouble helicopter take the player as their quarry and turn lights and siren on.
- A culprit is challenged within `Challenge`, then rolls to surrender every `Think` seconds; refusals raise the chance and zombies never give up. One that gives up is cuffed, walked to a stopped car with a free seat and driven away in it.
- An unarmed culprit is never shot: only stun-armed units tase one, after repeated refusals. An armed culprit is fired on only once reported again after its challenge, meaning it kept shooting.
- A culprit beyond `Escape` from the scene is let go. Knocked out or killed, it counts as subdued.
- The player is a bystander: hurting or killing an active culprit is no crime. Subduing a culprit or reviving a fallen officer earns the `Citizen` notice, heat relief down to the current star's floor, the stunt and a thank-you line, at most once per `Thanks.Gap`.
- Guard kinds post officers round the scene facing traffic and the crowd, waving and pointing. Other kinds end `Linger` seconds after the scene is calm.
- A trouble ends when settled, at its kind's `Hold`, after `Expire` with no unit on scene, or once calm. Units then clear the scene, board and drive off.
- A unit told to leave that is not in a car is removed only out of sight: no player within `Retire.Near`, and none with a clear line within `Sight`. After `Cap` seconds it goes regardless.
- Patrols follow a seeded schedule (`Patrol.Seed`, `Gap`, `Weights`), one player at a time in turn, at most `Patrol.Limit` at once. Beat cops spawn only at hidden sidewalk spots and walk the player's block.
- Every lawful unit is a witness, so patrols and trouble crews see crimes like wave units.
- `LawService:Report(player, position, reason)` (dummy witnesses) only moves the last sighting of a player who is already wanted and out of sight, at most once per `Tip.Gap` and within `Tip.Reach` of where they were. It never adds heat; crimes stay with their own witness reports.
- Each per-tick law step runs isolated: an error is logged once per step and the loop goes on.
- A wanted player is afloat (`Sea`) while seated in a vehicle whose row has a `Hull`. Seated players keep `Walking`, so one in a boat holds patrol boats as a driver holds cars. A swimmer is flying: boats leave, helicopters stay.
- Afloat, `Marine.Tides[stars]` sends up to `Boats` boats, one per `Gap`, on open water in `Ring`: ahead of the quarry with chance `Front`, always when it is slow or after a relay. Ground units go to a road node within `Quay`, not into the water.
- Hulls ignore the boosted chase row, so boats rubber-band by relay: one over `Relay.Behind` astern of a quarry faster than `Relay.Speed` for `Relay.Seconds` is removed once out of sight, and the next spawns ahead.
- The server re-plans boat paths every `Reroute` seconds with a direct line over clear water, else `Water.Route` at most once per `Plan` seconds across all boats.
- From `Fire.Stars`, gun-armed passengers fire from the deck within `Fire.Range` with a clear line from the head, each every `Fire.Gap` seconds, hit chance from `Tactics.Chance` with `Fire.Aim`.
- A quarry under `Slow` with every hunting boat within `Box` (two suffice) is cuffed after `Hold` seconds, then ejected and busted.
- Land units near an afloat quarry stand at `order.Bank`, the last dry point `Bank` studs short of the water toward it, and fire from there.
- When the quarry steps ashore within `Shore` of the water, a boat with passengers runs in and lands them `Land` studs inland, then leaves. Otherwise boats leave once the quarry is off the water, heading `Leave` studs from the nearest player until out of sight or `Retire.Cap`.
- Trouble reported on water gets one `Visit` boat that moors within `Moor` and leaves when the trouble clears.

## Common changes

- New trouble kind: a row in `Config.Trouble.Kinds` and a caller of `LawService:Trouble`.
- Patrol mix and frequency: `Config.Patrol`.
- Boat fleet, tides and tuning: `Config.Law.Marine`.
- Play probes: `LawService:Trouble(kind, position, culprit, severity)`, `LawService:Patrol(player, kind)`, `LawService:Boat(player, name?)` (a boat at the player, hunting when wanted) and `LawService:Stats()`, which counts `Troubles`, `Patrols` and `Boats`.

## Known limitations

- Deck fire is rolled by the server for seated passengers; they do not aim their guns. Boat spawns are checked for open water, not for sight.
- A cuffed culprit walks to the car in its normal gait; there is no escorted pose.
- Trouble comes only from explicit reports, zombies near walkers and bodies with no killer. Dummy gunfire, crashes and wrecks reach the police only when their owners call `Trouble`.
- Patrol cars are full agent vehicles, so they exist only near a walking player who can hold them. Traffic never carries police cars.
