# Vehicle rework references

Open [Vehicles.blend](../Source/Vehicles.blend) and choose an **Assembly** scene. Frame 1 is the neutral pose. Scrub to frame 21 for axle roll and steering. The assembly scenes also demonstrate bicycle pedals, the tank's rollers, circulating treads and turret, and the wheelchair's caster swivels. Enable the scene's **Seated R15** collection to inspect the fit at frame 1.

Each measured sheet shows front three-quarter, side and front across the top, then plan, rear three-quarter and a seated fit study. The first five views share one scale per vehicle. The fit view is reframed and shows the cabin with its roof, glazing and doors removed.

| Vehicle | Image concept | Measured sheet | Assembled width × height × length, studs | Seats |
| --- | --- | --- | --- | --- |
| Sedan | [Car](../../../codex-images/VehicleRework/Car.png) | [Car](CarMeasured.png) | 10.56 × 6.43 × 19.74 | 2, front cabin |
| Monster truck | [Truck](../../../codex-images/VehicleRework/Truck.png) | [Truck](TruckMeasured.png) | 12.20 × 10.56 × 21.79 | 2, front cabin |
| Tank | [Tank](../../../codex-images/VehicleRework/Tank.png) | [Tank](TankMeasured.png) | 16.46 × 10.43 × 28.87 | 1 |
| Bicycle | [Bicycle](../../../codex-images/VehicleRework/Bicycle.png) | [Bicycle](BicycleMeasured.png) | 2.58 × 4.31 × 7.11 | 1 |
| Scooter | [Scooter](../../../codex-images/VehicleRework/Scooter.png) | [Scooter](ScooterMeasured.png) | 2.97 × 4.93 × 7.19 | 1 |
| Wheelchair | [Wheelchair](../../../codex-images/VehicleRework/Wheelchair.png) | [Wheelchair](WheelchairMeasured.png) | 4.08 × 4.09 × 4.39 | 1 |

[Fit.json](Fit.json) records axle, control and seat coordinates in Roblox studs with −Z forward. The fit proxies use the measured 4.00 × 5.19-stud Blocky R15 body and bent limbs. They are geometrical checks at the authored pose. The recessed tank driver clears a full traverse from −10° to +22° pitch in the sampled poses. See the [close-up QA sheets and workflow](../QA/Readme.md).

The six synced FBXs contain the reusable meshes. The full assemblies live in the Blender master. Runtime mounts and articulation are documented in [Vehicles](../../../docs/architecture/Vehicles.md).

## Image prompts

Built-in image generation. Use realistic recognizable silhouettes simplified for low-poly modeling, restrained bevels, satin color blocks, graphite trimming and a light neutral background. Show the same vehicle in a large front three-quarter view with supporting orthographic views. Omit riders, branding and text.

- Car. Burgundy 1990s Volvo-inspired four-door sedan with square lamps, thin pillars, a long hood and trunk, and two front seats.
- Truck. Burnt-orange square-body monster pickup with four chevron tires, visible suspension, two front seats and an empty bed.
- Tank. Olive fictional Abrams-inspired tracked vehicle with a low wedge, angular turret, separate closed decorative tube and one front-left driver bay.
- Bicycle. Petrol-green upright diamond-frame city bicycle with eight chunky spokes per wheel, opposed pedals and swept handlebars.
- Scooter. Seafoam step-through moped with a cream leg shield, broad footwell, inset round lamp and one short charcoal saddle.
- Wheelchair. Powder-blue rigid-frame manual chair with a charcoal seat, two outboard handrims, matching caster forks and two footplates.
