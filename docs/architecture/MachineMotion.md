# Machine motion

## Owns

- `src/shared/Utils/Glide.luau`: curves, segments, the track text and sampling; tested by `tests/Glide.luau`.
- `src/server/Utils/GlideRig.luau`: rigs on anchored parts, welds or two poses, `Play`, `Apply`, `Value`, `Rate`, `Spin`, `Snap` and `Release`.
- `src/client/Components/Glide.luau`: poses every running track on the client.
- Users: playground toys (see [Playground.md](Playground.md)), NPC bench sit and stand (`src/server/Services/NpcService/Benches.luau`) and banana peel slides (`src/server/Services/GadgetService/Peels.luau`).

## Outside the code

- Targets carry the `Glide` tag and the attributes `GlidePivot`, `GlideAxis`, `GlideTurn`, `GlideOffset`, optional `GlideLerp`, `GlideGrow` and `GlideSize`.
- The `Glide` attribute holds the track as `start|curve,duration,from,to,a,b|...` with the start in server time, so late joiners and streamed-in parts resume mid-motion.
- A `GlideRam` ObjectValue under a weld target links a factory ram that clients stretch with the stroke.

## Invariants

- Moving machine parts never step on the server. A toy plays one track per motion with every keyframe up front.
- Clients pose running tracks on PreSimulation and the first render step, only within 450 studs, and keep posing the end for 1 s so late server writes cannot snap it.
- Parts welded to a rig's part follow it on every client, riders and strapped dummies included.
- The server copy moves only where gameplay reads it: the toy applies keyframes itself or passes a bounded sync rate (elevator car and harness, factory tipper, castle float).
- Hit sweeps, launches, fan wind and door ejects sample the track instead of reading part positions.
- A rig on a body part (zombie rise, bench sit, quicksand sink) is released when its motion ends.
- Riders of moving machines (elevator, crash car) weld to an invisible harness part whose rig replays the machine's track, never to a visible part such as the floor, which a displaced rider could drag.
- A dummy strapped to a seat or sling gets a held pose (`Crowd.Strap` `pose`, played through `NpcService:Emote`) instead of a limp ragdoll; a limp strap that should hold limbs adds `Crowd.Cuff` ball sockets (gyro wrists and ankles, spike wall nails).
- A ragdolled dummy strapped to a moving part (gyro cage, slingshot draw) has its limbs leased to the operating player through `Crowd.Lease` until it is unstrapped. That player's client then simulates the limbs against the posed torso.
- Car wash dummies ride a `WashSled` Glide track through its stations; the `Mouth` sensor boards thrown-in dummies and starts the belt for players and vehicles.
- Quicksand anchors only the victim's torso and welds every loose limb to it as it hangs, so one torso rig sinks the whole body.

## Common changes

- Animate a part: make a rig with `GlideRig.Group`, `Joint`, `new` or `Between` at build, `Play` segments from `Glide`, and `Apply` the pose wherever server queries or collisions need it.

## Known limitations

- The mixer drum still runs a server-owned constraint, because it tumbles ragdolls physically.
- Quicksand moves the server copy of the body only when the sink rate changes (thrash toggles, the 1.8-stud rate change, being swallowed).
- While the revolving door spins its server copy stays still, so pushes come from moving bodies inside its cylinder each 0.25 s tick.
- Clients pose anchored parts by CFrame, so a player standing on a moving surface is not carried along.
