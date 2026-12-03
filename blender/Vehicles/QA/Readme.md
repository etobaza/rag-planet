# Vehicle close-up QA

Run `./scripts/qa-vehicles.ps1` on the merged Blender master before staging exports. It runs the mesh suite, checks moving pivots, samples 360 wheel poses per road vehicle, checks tank driver and hull clearance at 360 yaw and 33 pitch positions, and renders four close-ups per kind. It also checks 81 bicycle, scooter and chair linkage poses and a full caster swivel in 5° steps. Use `-Kind Car,Truck` for targeted iterations.

| Vehicle | Top left | Top right | Bottom left | Bottom right |
| --- | --- | --- | --- | --- |
| [Car](Closeups/CarCloseups.png) | Windshield seals and cowl | Front wheelhouse and fender | Trunk flange, lamps and bumper | Doorsills and panel returns |
| [Truck](Closeups/TruckCloseups.png) | Glazing corners and cowl | Bed floor, wheel tubs and walls | Front axle, springs and steering | Rear wheelhouse and bed return |
| [Tank](Closeups/TankCloseups.png) | Driver hatch, floor and controls | Tube mount and turret seam | Track pads and wheel spacing | Rear deck, skirt and track return |
| [Bicycle](Closeups/BicycleCloseups.png) | Head tube, fork crown and bearings | Crank housing and pedal joins | Rear dropout and spokes | Saddle and control backs |
| [Scooter](Closeups/ScooterCloseups.png) | Headlight, mirror and handlebar joints | Leg shield, deck and trim seam | Rear cowl, axle and underside | Mudguard and front fork |
| [Wheelchair](Closeups/WheelchairCloseups.png) | Seat-back join and side guards | Rear handles, tube ends and supports | Caster swivel, fork and footrest bracket | Tire, hub spokes and handrim standoffs |

- Open the close-ups at 100%. Check seams in an opposing view in Blender when one side is occluded. Compare the overall silhouette and secondary shapes with the main concept view.
- Check opaque topology with backface culling. Inspect glazing and material changes in Material Preview. Look for daylight behind seals, floating brackets, coplanar surfaces, rendered holes, clipped corners, faceted transitions, and shading where parts meet.
- Look underneath visible recesses and open assemblies. Confirm wall thickness, caps, collars, flanges, and continuity across shell and liner joins. Confirm left/right duplicates and their orientation.
- Review the sedan [driver eye](Closeups/CarDriverEye.png) and [rear cabin](Closeups/CarCabinRear.png), and the truck [driver eye](Closeups/TruckDriverEye.png) and [rear cabin](Closeups/TruckCabinRear.png). Look along and across the seams. Repeat in Studio with the glass and seated avatar visible.
- Check road wheel openings at the parked ride height as well as in the sweep. Verify that the bicycle and scooter bearings stay fixed while the forks turn around the same axis as their front hubs.
- Check that each road door's frame overlaps its door rail, the pane seats in the frame, and the side opening clears when the assembly is removed. Exercise the damage and repair cycle after import.
- Scrub the assembly and inspect steering, travel, hinges, and the driver clearance. Enable **Seated R15** at frame 1 and inspect control reach, headroom, knee room and foot support.
- Fix the source, rerun the close-ups, and review the changed region and the fleet overview before staging. Keep a seam exemption local to the deliberate join it describes.
- `CarLod`, `BicycleLod` and `ScooterLod` are the two-mesh distance models (`lod_rework.py`): `_Body` takes paint, `_Trim` keeps its colours and, on the cycles, holds the rider. They have no assembly. The build fails unless `_Trim` rests on the ground, centred on X and between the axles, because the game places the pair from those bounds. Rebuild one with `python blender/Vehicles/Tools/build_all.py BicycleLod --update`, which replaces only that collection in the master. Render it beside the painted vehicle with `blender -b blender/Vehicles/Source/Vehicles.blend -P blender/Vehicles/Tools/compare_lod.py -- Bicycle blender/Vehicles/QA/BicycleLod.png` and check the pair ([car](CarLod.png), [bicycle](BicycleLod.png), [scooter](ScooterLod.png)) at both scales. Export with `./scripts/export-models.ps1 -Publish Vehicles -Collections BicycleLod`.
