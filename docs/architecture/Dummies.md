# Dummy minds and bodies

Server simulation of the sandbox dummies. Clients only read the attributes below; [NpcPresentation.md](NpcPresentation.md) covers how they are drawn.

## Owns

- `src/shared/Sandbox/Body.luau` and `src/shared/Sandbox/Anatomy.luau`: pure body model, tested by `tests/Body.luau`.
- `src/shared/Sandbox/Lines.luau`: the bubble line library, tested by `tests/Lines.luau`.
- `src/shared/Sandbox/Talk.luau`: the local free-text parser and the packed intent the `NpcTalk` packet carries, tested by `tests/Talk.luau`.
- `src/shared/Config/Npc.luau`: every brain, crowd, care, zombie and LOD number.
- `src/server/Services/NpcService`: `init.luau` (spawn, cap, physical states, scheduler, public API), `Brain` (calm and alert states, hurt reactions), `Care` (helpers, first aid, CPR, mourning, burial, seek medic, help the player), `Fight` (fight back, brawls, giants, zombies), `Orders` (talk replies and orders), `Memory`, `Hazards` (fear map, placed charges), `Haunts` (homes and watch spots), `Speech`, `Move`, `Space` (tested by `tests/Space.luau`), `Grid`, `Graves`.
- `City.luau`, `Cuts.luau` and `Prefs.luau` in `NpcService` belong to the city folk, gadget and [dummy settings](DummySettings.md) areas.
- `src/server/Services/CombatService/Families/Medic.luau` and `src/client/Controllers/SandboxController/Families/Medic.luau`: medic tools, the CPR session and the defibrillator charge.

## Outside the code

- Server-set `Mode`: Idle, Wander, Watch, Alert, Flee, Hurt, Help, Chase, Crawl, Stuck, Follow, Down, Held, Dead or Frozen; `State` names the detailed state.
- `Pose` is a clip name in `ReplicatedStorage.Rigs.Animations` (nil for locomotion); `Gait` is `Body.Gait`; `Status` and `Note` are `Body.Headlines` and `Body.Notes` keys.
- Other server-set attributes: `Heart`, `Oxygen`, `Pain`, `Poison`, `Scald`, `Role` (Brute, Puncher, Armed, Guide, Tourist), `Kit` (Medic or Defib), `Runner`, `Nickname`, `Scale`, plus those in [Sandbox.md](Sandbox.md).
- `Look` is a UserId, or minus an `Npc` id to look at another dummy; `Line` is a `Lines.Code` whose `{name}` the client fills from `Nickname`.
- Attributes other systems set and the brain obeys: `Pinned`, `Cuffed`, `Chained`, `Wrapped` (no damage), `Cape`, `KickMe`, `Order`/`OrderAt`/`OrderBy`, `Riding`, `Dodge`, `Task`, `Busy`, `City`.
- The character attribute `Pose` is `CPR` while its player runs a CPR session.
- Graves are anchored mound and headstone parts under `workspace.Sandbox.Graves`, with the dummy's name in the `Epitaph` attribute; placed charges are read from `workspace.Sandbox.Charges`.

## Invariants

- One Heartbeat runs everything: viewer snapshot every 0.1 s, spatial grid every 0.2 s, jobs every 1 s, pilot wake every 0.33 s, and at most 6 thinks per frame by distance LOD (0.1, 0.33 or 1 s).
- Each ambient park dummy owns a home from `Nav.Posts` (spread evenly), strolls around it and respawns there. It picks goals nobody stands at or heads for, and watches toys and pens from `Nav.Views`.
- Park benches stay reserved through the front approach, sit and stand. A grab, freeze or removal releases the seat immediately.
- Conversations alternate speakers and admit up to two nearby listeners. Interrupting either speaker releases the pair's slot.
- One helper at a time treats a wounded player in reach while others kneel; an interrupted treatment must regain contact to finish.
- The torso and feet wake playground touch sensors. Pool hazards own buoyancy and drowning damage, and their stage drives the swimmer's pose until exit.
- Every attribute write goes through a per-dummy cache, so unchanged values never replicate; vitals are rounded first.
- Settled limp bodies anchor every part (sleep) and wake on any hit, push, grab, treatment or rescue.
- A ragdolled humanoid sits in the Physics state with its state machine off; `Ragdoll.Set` turns both back. Climbing is disabled on every dummy, or walkers mount downed bodies and fly off. Disabled states do not replicate and a nearby client simulates walkers, so both sides apply `Ragdoll.QuietStates`.
- Upright dummies use `SandboxWalk`, downed bodies use `SandboxDown`, crawling limbs `SandboxCrawl` (collides with nothing) and detached limbs `SandboxLoose`. Body queries (aim, blasts, throws, projectiles) cast with `SandboxHit`, which copies `Default` and also sees crawling limbs. Detached limbs keep world collision and their own physics during recovery; limbs cut by a hit share its push.
- Upright dummies never collide, so they space themselves as they think: walkers step round people in the way and drop back from those ahead (`Move.Yield`), and idle ones step apart (`Move.Spread`). The lower `Id` keeps its course.
- Helpers take separate positions around a patient. One at a time can haul the body, with the lift or drag applying force only to the patient.
- Getting up needs a floor and headroom from `Ragdoll.StandSpot`, or the dummy stays down and retries (city dummies rise in place). The root is placed at standing height and anchored for the whole rise; the humanoid's own rise pops a body into the air at gravity 60.
- A dummy that loses leg support falls first. It crawls only after it settles and finds floor clearance, with world collision on the root so the moving limbs cannot lever it off the ground.
- Fast ragdoll limbs are swept ahead each step (`Ragdoll.Sweep`) on whichever side simulates them, so they cannot tunnel through anchored geometry.
- The player settings `Fighters`, `Brawl`, `FightBack` and `HurtMe` gate fighter roles, free brawling, one-hit retaliation and shoves on the player, each for that player only (see [settings](DummySettings.md)); all default off.
- At most 57 dummies; a new spawn first recycles the farthest downed body away from players, dead before downed, then the spawner's own oldest dummy, or is refused with a `WorldFull` notice.
- Player spawns: `SandboxAction` Spawn is limited to 2/s per player and only while walking; points 90+ studs away send `TooFar`; city points follow [CityFolk.md](CityFolk.md). Revive All is limited to one per 3 s.
- A death opens a 60 s revive window; brain, head-off, head wound, halved, shattered, dissolved, burns and gibbed are final.
- Revive All heals living dummies, replaces corpses and ruined rigs on safe ground, and clears graves and goo for everyone. Replacements keep their identity, size, spawner and city route. Buried or consumed summons return within the cap; deleted ones stay gone.
- Full treatment repairs a recoverable body in place. CPR and defibrillation keep injuries and use the recovery period.
- The server never damages players from dummy fights or bites; they only shove or knock down.
- Talk orders arrive as a parsed intent; the server checks range (24 studs times scale) and rate (3 per 2 s) and replies through `Line`.

## Common changes

- New line situation: add a key in `Lines.luau`, then say it with `Speech.Say` or `NpcService:Say`.
- New order: append it to `Talk.Orders` and its phrases, then add a pose row or an action in `Orders.luau`.
- New treatment: a function in the treatment table at the end of `Body.luau`, then a tool row whose key matches.
- Systems drive dummies with `NpcService:Errand`, `Emote`, `Scare`, `Incident`, `Stray`, `Shockwave`, `Wake`, `Resize`, `Brawl`, `Bury`, `Stimulus`, `Culprit`, `SetGraveyard` and `SetNoDeath`, and listen to `Knocked`, `Killed`, `Saved`, `Treated`, `Grabbed` and `Struck` (a player's damaging hit or cut: its `Body.Outcome` and the burn, poison, shock and frost before).
- Toys hold a strapped dummy in a pose with `NpcService:Hold` (kept through brain changes; lifts a conscious downed dummy; skips fall and impact checks) and give launches impact grace with `Throw`.

## Known limitations

- Slipstream wakes need `FlightService:Pilots()` (render-space `Position` and `Velocity`); until then only `NpcService:Wake` makes them.
- Sewing a held limb back on, superhero fans, the insurance adjuster, repair crews and queues are not built yet.
