# Driving

The driver's client: input, camera, FOV, turret aim and recovery. Vehicles, seating and server rules are in [Vehicles](Vehicles.md).

## Owns

- `src/client/Controllers/VehicleController/Driver.luau`: per-drive state, `Drive.Apply` each Heartbeat, FOV, turret aim and fire, flip and unstick.
- `VehicleController/Chase.luau`, `Shake.luau`, `Inputs`: chase camera, undoable camera shake, the driving `InputContext`.

## Invariants

- The driver binds only a whole rig: every axle of the row plus the steer, grip and upright constraints it uses. A seat can replicate before its vehicle has arrived (a traffic take spawns and seats in one step), so `VehicleController` retries every 0.1 s; until it binds the driver is a passenger.
- Cockpit view uses the avatar's eye and shows the body below; scope mode views from above the tank hull.
- Driving input is the `Throttle`, `Steer`, `Stick`, `Gas`, `Reverse` actions in `VehicleController/Inputs` (raw, never camera-relative); the seat's `ThrottleFloat`/`SteerFloat` are a touch fallback.
- The sandbox camera never fades vehicle parts; seated, it hides the crosshair and the hint shows vehicle controls. Driving (`Camera.Ride`), it skips sprint zoom, shoulder, peek and root facing (which would turn the vehicle) and leaves FOV to the vehicle, easing back on exit.
- The driver's camera subject is a client-only anchored `VehicleEye` (`Chase.luau`) over the bounding box (+1.5, tank +3 so the turret never blocks aim), since the seat camera lags on slopes. After 1.2 s without look input above 4 studs/s, `Chase` swings behind and pitches with the slope (not tank, cockpit, scope).
- The engine camera keeps a rotation written after it, so camera effects undo themselves before the next update (vehicle `Shake`: apply Camera+4, undo Camera-2). Driving FOV = base + row `Camera[3]` × smoothstep of eased speed share.
- The tank ring is drawn where the barrel points (muzzle ray projected to the screen); barrel pitch is aimed from its hinge. Driving the tank locks and hides the mouse unless a menu is open.
- `src/client/Controllers/LawController/Chauffeur.luau` drives agent vehicles with the same `Drive.Bind` and `Drive.Apply`, so they handle like a player's.
- After `Timing.Flip` the driver's client rights an upside-down vehicle, and one stuck under held throttle with its chassis overlapping something or a wheel half sunk backs off 2.5 studs.

## Common changes

- Camera feel: `Chase` constants, and row `Camera` in the vehicles config (`[1]` zoom distance, `[3]` FOV gain at speed).
