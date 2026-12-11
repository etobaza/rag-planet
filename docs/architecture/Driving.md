# Driving

The driver's client and the handling model: input, camera, FOV, turret aim, recovery, and how `Drive` turns input into wheel motors and assist forces. Vehicles, seating and server rules are in [Vehicles](Vehicles.md).

## Owns

- `src/client/Controllers/VehicleController/Driver.luau`: per-drive state, `Drive.Apply` each Heartbeat, steering input shaping, FOV, turret aim and fire, flip and unstick, jolt nods.
- `VehicleController/Chase.luau`, `Shake.luau`, `Inputs`: chase camera, undoable camera shake and nod, the driving `InputContext`.
- `src/shared/Sandbox/Handling.luau`: pure handling maths (power curve, gears, grip-limited lock, traction budget, brake and reverse modes, yaw excess, countersteer, load transfer, flat drag, lean), tested by `tests/Handling.luau`.
- The handling half of `src/shared/Sandbox/Drive.luau`; global constants in `Vehicles.Handling`, per-row feel in the row's `Accel`, `Brake`, `Feel`, `YawRate` and steering fields.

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
- Wheel motors target a quantised lead above road speed with a force cap, so wheelspin and replicated motor writes stay bounded; torque and force writes are skipped when they change by a few percent or less.
- Throttle against the direction of travel is an analogue brake, shared by dynamic axle load and capped per wheel under tyre grip (ABS) and by the traction circle while cornering. Reverse engages only after a short hold at a stop; with no input below creep speed the wheels hold.
- `Brake` (the handbrake) holds every wheel at walking pace; above it, it drags the rear axle below tyre grip (`Brakes.Hand` × `Brake`, so a pull at 50 keeps about 60% of the speed and the tail still steps out) and steers yaw toward `Steer` × row `YawRate`. AI drivers should brake with negative throttle at speed and send `Brake` only to stop or to slide on purpose.
- Steering lock shrinks with speed so lateral demand stays near grip (`Feel.Slip` lets it pass a little for slides); counter-phase rear steer (Truck) fades out with speed.
- Every vehicle gets a `Turn` torque from `Build`. Wheeled rows use it to resist yaw beyond the steered rate (never understeer) except while the handbrake is held, and when airborne to level pitch and roll and give gentle steered yaw. Automatic countersteer follows rear-axle slip above a dead angle.
- Every assist gain goes through `Handling.Gain`, so the server's bike riders (0.1 s steps) and wheelchair helpers (0.5 s) stay stable.
- A `Flat` axle loses friction and drags in proportion to its load and speed: one flat costs a little top speed and pulls, two cost much more. Flat wheels keep driving.
- Engine gear bands and shift cuts come from `Handling.Gear`, the same bands as the engine sound's `Engine.Gear` (tested equal).
- Steering input passes a deadzone and curve before `Drive.Apply`; keyboard still reaches full lock.
- The chase eye's height is low-passed with a capped lag to swallow kerb jolts; follow aims partly along the travel direction in slides and leads by yaw rate, and slope pitch is smoothed. A sharp vertical jolt adds an undoable pitch nod (`Shake.Bump`).

## Common changes

- Camera feel: `Chase` constants, and row `Camera` in the vehicles config (`[1]` zoom distance, `[3]` FOV gain at speed).
- One vehicle's feel: row `Accel`, `Brake`, `Reverse`, `Feel` (`Knee` power knee share of top, `Coast` drag, `Damp` suspension damping ratio, `Slip` steering grip share), `YawRate` (handbrake and pivot rate), `SteerIn`, `SteerOut`, `SteerMax`. Every row needs a `Feel`, boats included.
- Handling for all vehicles: `Vehicles.Handling`; keep `tests/Handling.luau` targets in step (0 to 90%, flat-tyre speeds, ABS headroom, lock within grip).

## Known limitations

- Sedan rows' authored suspension travel is shorter than the city kerb, so kerb strikes still bottom out; the camera filter and nod hide most of it. A square 0.5-stud kerb at 60 lifts a Car about 3 studs and 16°, and it lands upright.
- The tank's in-place pivot settles near 80% of `YawRate` (proportional yaw torque against track scrub).
