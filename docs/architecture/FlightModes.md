# Flight modes

## Owns

- `src/client/Controllers/FlightController/Soar.luau`: flies the real character in low flight: attitude, velocity and the lift that cancels gravity.
- `src/client/Controllers/FlightController/Controls.luau`: camera-relative steering, the action set per mode and the fly dash input.
- `src/client/Controllers/FlightController/Motion.luau`: puppet flight prediction and reconciliation.
- `src/client/Controllers/FlightController/Poses.luau`: procedural poses (hover, armed, cruise, dash, streamline, landing, tumble) on per-joint springs.
- `src/client/Controllers/FlightController/Fliers.luau`: poses other players' low flight on this client.
- `src/client/Controllers/FlightController/Wingmates.luau`: copies of other puppet flyers.
- `src/server/Services/FlightService`: decides the mode, follows low flyers, charges dash power and judges hero landings.

## Outside the code

- Player attributes set by the server: `Walking` while the avatar is the real body (on foot or flying low), `Flying` while airborne in either mode.

## Invariants

- Below `Planet.WalkCeiling` (800 m) and inside `WalkRange`, flight is embodied: the real character flies under client physics (state `Flying`), so tools, sandbox posture and real ragdolls keep working and it replicates like walking. Above, the anchored puppet flies.
- Handoff is automatic: up past 800 m or out of range, down under `AirCeiling` (760 m) with no course. A course always switches to the puppet.
- Snapshot course `Flight.WalkCourse` and `AirCourse` (255/254) mark embodied ground and air. The client predicts a Walk/Air switch for 1.2 s before the snapshot agrees, and changes controls, camera and avatar only on the mode it resolves.
- `Walking` stays true in low flight, so every server tool check holds in the air.
- The server follows a low flyer in `walk()`: speed capped by its own dash power, altitude by `MaxAltitude`, towers swept at `ImpactSpeed` and above. For 1.5 s after a handoff down it keeps the state ballistic until the character replicates near it.
- The server keeps the last dive sample, so a `SlamAction` hero landing is shocked and scored only after a real fast dive. A slam always lands the pilot.
- Fly dash: power charges while held (`Flight.Charge`, `DashChargeSeconds`) and fades over `DashFadeSeconds` on release; speed is `Flight.DashSpeed`. With no move input and power left, `Flight.Thrust` coasts along the current velocity instead of braking, so the camera can look back.
- The touch Dash button is a toggle: each tap moves to the next cap in `Planet.DashGears` (the first is about a third of the second's dash speed, near 200 m/s low down), then off. The client sends the gear index in `FlightInput`, the server looks the cap up itself, and `Flight.Charge` holds power at it. Landing, a ragdoll or losing focus clears the gear. Both sides charge their own copy; others derive it with `Flight.PowerAt`.
- Top speed is `Flight.DashTop`: `DashLowTop` up to the ceiling, climbing by `DashTopClimb` per metre above it. Puppet descent is capped at `DiveBase` + `DiveRate` × altitude per second (`Flight.Brake`, both sides), so dives slow near the ground.
- Engaged low flight disables the humanoid's `FallingDown` and `Ragdoll` states, so a flat dash never tips it over.
- The server sweeps towers for a low flyer only while the replicated body velocity is at `ImpactSpeed`; position deltas arrive in bursts and would crush towers during a slow cruise. The client drops its colliders at that speed and, slowing down, skips the rebuild while the body overlaps one. Below it, the drive slides along walls (spherecast ahead, into-wall part removed) instead of pushing into them. The ground probe respects `CanCollide`, so pooled idle colliders are never hit.
- With its colliders dropped a low flyer has no ground, so the drive keeps the body above `Flight.Floor` on land and the walking shelf at sea: it levels out and skims, and moves the root back up by position if it is under (an upward velocity would be read back as momentum).
- Nothing tumbles by itself. Touching the ground never lands a flyer (land with the Flight action); only a fast dive steeper than 30° into the ground is a hero landing; ragdolls come from C or sandbox hits, and only the puppet has the tumble action.
- A ragdoll in low flight drops the drive and falls for real. Getting up in the air resumes flight; getting up near the ground lands.
- Nothing moves a limp body's limbs in free fall, so a ragdoll that starts aloft tumbles and `Avatar.luau` gives each limb its own gusting air drag (`AirDrag` per second, `AirGust`) instead of the `Ragdoll.MaxSpeed` clamp, so it keeps its airspeed. Colliders drop at `ImpactSpeed` as in a dash; the drive holds the body on the floor until they are back and lifts one that still gets under the ground.
- Holding a strafe at speed banks the whole body (`Soar.Strafe`, up to `Soar.Tilt`); it is part of the root attitude, so it replicates in low flight. Bank in `Soar.Attitude` is positive to the right: strafe, side slip and turn all bank into the motion, upright and laid out alike.
- In flight, sandbox `Posture` fades out its waist twist and head pitch and limits head yaw to `FlyNeckYaw`.
- Poses sit under the root attitude from `Soar.Attitude`. `SandboxController` calls `FlightController:Pose` first in its `PreSimulation` step, so tool posture layers on top. The puppet is posed there too: the Animator clears an AnimationConstraint transform written in a render step before the joints are solved, so the render step only places its root (`Pilot.Place`).
- Joint writes do not replicate: each client poses other low flyers within `Poses.Range` and the puppet copies itself.
- Puppet flight: manual thrust predicts locally on each rendered frame and reconciles against timestamped server positions, projected forward by the round trip (up to 0.5 s) with the client's own current input. The server advances it on a fixed timestep and catches up at most 0.5 s after a hitch.
- Puppet tumble carries momentum through swept tower contacts and lasts until recovery or a new course.
- In both flight modes `Walker.Raise` sets the humanoid's `CameraOffset` so the camera pivots a fixed height above the root in world space, whatever the body's attitude; it fades out when zoomed into first person.
- The camera is Roblox's default in every mode. Puppet lens effects (bank, pressure shake, FOV) are applied after the camera and undone before the next frame; low flight goes through the sandbox camera's rush and shake, and shockwave and collapse jolts become sandbox shake. The sandbox camera skips ledge peek and sprint FOV while the humanoid flies.

## Common changes

- Bind flight actions in `src/shared/FlightInputs.model.json`. `Controls.luau` enables a subset per mode; gamepad dash is the sandbox L3 sprint on foot and in low flight.
- The sandbox hint line hides in any flight; the strip above the hotbar belongs to the dash gauge (see [Interface](Interface.md)).
- The on-demand shockwave (Q) is a paid perk ([Shop](Shop.md)).
- Puppet flight shows the same HUD as low flight: legend rows marked `High` in `Hud/Legend.luau`, the touch cluster's Dash gears and Tumble in `Hud/Touch.luau`, and the default thumbstick. The hotbar hides, since tools need the real body. FlightHud keeps only the dash gauge, waypoints, Land/Shock buttons and the tumble recovery hint; courses start from the Travel menu.
- Raise or lower the flight camera with `rise` in `Walker.luau`.
- Tune the low-flight attitude in `Soar.luau`, poses in `Poses.luau`, dash feel with the `Dash*` values and handoff heights with `WalkCeiling` and `AirCeiling` in `src/shared/Config/Planet.luau`.

## Known limitations

- A modified client can fly its body anywhere below the ceiling at dash speed; the server caps only speed and altitude.
- Others' dash power is derived from speed, so a fast cruise and a weak dash look alike.
- Poses were tuned on the blocky R15 body only; R6 avatars fly unposed.
