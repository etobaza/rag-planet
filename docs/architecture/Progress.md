# Progression and economy

## Owns

- `src/server/Services/ProgressService`: KO credit, unlocks, milestones, loadout persistence, settings, onboarding, daily tests, calendar, playtime gifts, stunts, stickers, trials, event charges, passes, product grants, gifts and leaderboards.
- `src/shared/Config/Progress.luau`: KO ladder for every tool key, milestones, titles, skins, swatches, events and free rotation, stunt kinds, daily pool, calendar, gifts, settings, timings, action and result codes.
- `src/shared/Config/Stickers.luau`: 10 sticker pages (140 stickers) and page rewards.
- `src/shared/Config/Store.luau`: 17 passes, every product with its Robux price, and the `Setup` id table.
- `src/shared/Progress`: pure ladder, daily and sticker logic shared by server and UI; tested by `tests/Progress.luau`.
- `src/server/Data/PlayerData.luau`: schema 2 (migration from 1 keeps veteran starters); tested by `tests/PlayerData.luau`.
- `src/server/Services/PurchaseService/Products.luau`: routes every configured product id to `ProgressService:Grant`.

## Outside the code

- Product and pass ids in `Store.Setup` are the live ones, on sale at the config prices; `tests/Progress.luau` fails on a missing or repeated id. Live names are buyer-facing (`Nuke x3`, `Gift: Tank`) and say `Knockouts`, because Roblox's filter hashes `KOs`. Config keys: `FirstEvent`, `TrialTool`, `TrialAll`, `Kos500`, `Kos1500`, `Kos4000`, `StarterPack`, `WelcomeBack`, `AllEvents`, `Skip.<ToolKey>`, `Tool.<ToolKey>`, `Event.<EventKey>.<1|3|6|10>`, `Gift.<PassKey>`.
- `Progress.GroupId` is 0, so the group reward refuses until it is set.
- OrderedDataStores `Board_<Name>` for `Time`, `VipTime`, `Kos`, `VipKos` and the park boards in `Progress.Boards.World` (data paths; a list means its best), plus `Board_FlingWeek_<week>`; suffix `_Studio` in Studio.
- Replica `Boards` (to everyone): rows (`UserId`, username, `Value`), top 10 (journal) or 100 (park), plus `Server` (best fling). Lists resend on change; deleted or banned users drop out.
- Player attributes: `Passes` (bitmask over `Store.Passes`, decode with `Ladder.Unmask`), `Gold` (VIP gold tools switched on) and `Title` (the equipped title's name). An earned title is equipped when it ranks above the current one; a player who never chose gets their best owned title on join.

## Invariants

- KOs are cumulative and never spent; crossing a ladder row adds the tool to `Tools.Owned` (and the hotbar when `AutoAdd`), so a ladder change never takes a tool away. Missing milestones are granted on join.
- Saved tools, loadouts and trials use tool keys, never catalogue ids; slot 1 is always `Hand`. UI shows `Name`s, never keys; rename names only.
- KOs come only from `NpcService.Knocked`/`Killed`, credited to `by`, once per dummy per `KoRepeatSeconds`, batched every `KoFlushSeconds`; the 2x KOs pass (`DoubleKos`) doubles earned KOs, never bought or reward KOs.
- NpcService, CityFolkService, PlaygroundService and VehicleService never call ProgressService (it listens to their signals). CombatService, GadgetService, FlightService and EventService call it.
- Stunt sources (all through `Stunts.Report`):

| Stunts | Reported by |
| --- | --- |
| Ko, `Ko<Tool>`, Kill; Chain (dummies one player fells in one server step) | `NpcService.Knocked`/`Killed` → `credit`, `Deeds.Felled` |
| Sever, Gib, Shatter; Burn, Poison, Shock, Freeze (onset), including toy damage credited to the operator | `NpcService.Struck` → `Deeds.Struck` |
| Combo (melee hits within cooldown + `ComboGap`), AxeLimb | `Melee.strike` → `:Melee` |
| Bandage, Splint, Stitch, Transfuse, Defib, Limb, Cure, Sleep, Zombie | `NpcService.Treated` via `Progress.TreatStunts` |
| Throw, FlingHands/Flight/Tool, Height, Bones, Juggle, HomeRun, PushLaunch; Lava, Quicksand, Honey, Ice, Acid, Drown (`Progress.HazardStunts`) | `Flights`, started by `:Thrown` (`GrabEnd`) and `:Launched` (`Hits.Apply`, tool blasts in `Hits.Explode`) |
| Catch, CatchScore | `:Grabbed` (`GrabStart` on a falling body) |
| Splat, SmashThrough | `CityFolkService.Landed`, credited to the last launcher within `Flight.Credit` s |
| FlingToy, toy Height | `PlaygroundService.Best` |
| Toys, vehicles, Kennel, PaddockGate, Grave (graveyard), Rescue (hazard pull-out) | `PlaygroundService.Stunt`/`VehicleService.Stunt` via `stuntAliases` |
| Cpr, Heart; ShakeRip; Pull, Grave (shovel); BowPin; HarpoonPull | CombatService `Medic`, `Hand.Tear`, `Melee.Alt`, `Shots.Pierce`, `Launcher.reel` |
| Portal, Giant, Shrink, BalloonLift, Singularity, Magnet, Arc, Lasso, Cuff | that tool's GadgetService module |
| HeroLanding, [feats](FlightFeats.md) | `FlightService` |
| Rescue, Revive / Event, `Event<Key>` | `:Rescue` (medic tools) / `:UseEvent` |
| Score, Alive, Crowd, Launch | derived in `Stunts` |

- Flights track at most `Flight.Limit` limp bodies, sampled every `Flight.Sample` s by one Heartbeat that idles when empty; a flight ends when the body rests, gets up, is grabbed, leaves or after `Flight.Seconds`. A hit on an airborne tracked body is a juggle.
- Product grants never yield. A gift is written to the buyer's `Gifting.Out` with the receipt, applied once to the receiver (deduped by `Gifting.In`) and removed from the outbox only after the receiver's save confirms it.
- Play time, gift minutes and trials fold into data every `FoldSeconds`, on claims, at trial expiry and on release, never per frame. Trials burn play seconds only.
- DataStore budget: 8 GetSortedAsync every 120 s (against 5 + 2 per player a minute); writes per player every 300 s on change (5 boards, 7 with VIP), early (throttled by `Early`) for a new weekly fling or record, and once on leave; calls keep `Reserve` budget.
- Client packets: `ProgressAction` (8 per 2 s) and `ProgressSetting` (30 per 3 s); every value is validated, settings are clamped and colours snap to swatches without the wardrobe pass.

## Common changes

- Add a tool: an unlock row in `Progress.Unlocks` (or `RobuxOnly`); `tests/Progress.luau` fails until every tool in `src/shared/Sandbox/Tools.luau` has one.
- Report deeds with `ProgressService:Stunt(player, kind, value, bonus?)`, where `kind` is a `Progress.Stunts` name. `bonus` takes `Witnesses`, `Late` (seconds before impact) and `Model` (land-it-alive check 5 s later) for scored kinds. Fling categories also feed `Launch`, the weekly board and the server best.
- Track a body a player sent flying: `ProgressService:Launched(player, model, speed, toolKey?)`, or `:Thrown(player, model)` for a hand release; pass the tool to `Hits.Explode` so its blasts are tracked.
- Rescues: snapshot `ProgressService:Trouble(model)` before treating, then call `ProgressService:Rescue(player, model, snapshot)`.
- Events call `ProgressService:UseEvent(player, key)`; it spends unlimited (`Ladder.Unlimited`: the Events perk, or a perk named after the event, such as the zombie pass's `ZombieOutbreak`), free daily, per-event charge, then any-charge.
- Gate lab, barrels, wardrobe and vehicles with `ProgressService:Perk(player, perk)`; a tool product for a tool already owned pays KOs instead; read other systems' settings from `DataService:GetData(player).Settings` (defaults in `Progress.Settings`).
- Rewarded ads call `ProgressService:AdWatched(player, "Trial" | "Event", key?)` after the ad pays out.

## Known limitations

- Gifts deliver only while buyer and receiver share a server; an undelivered gift waits in the buyer's outbox.
- The AdService prompt itself is not wired; only the reward hook and daily caps are.
- Likes and favourites cannot be verified, so the group reward checks membership only.
- The oxygen trouble rule applies once the body model exposes `Oxygen`.
- Not reported: Scan (client-only selection), Feed, AnimalRescue, DogFetch (no animal system), Ferry (arcs have no ferry landing); FlingFlight needs the unbuilt flying grab. Toy `Target` arrives as 1 because `PlaygroundService.Stunt` carries no value.
- `Flight` thresholds (Launch, HomeRun, Catch) are not yet tuned in Play.
