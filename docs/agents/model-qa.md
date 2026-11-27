# Model QA lessons

Use this checklist during the first blockout and again on the assembled model before export. The [vehicle close-ups](../../blender/Vehicles/QA/Readme.md) show how to save and repeat the same views.

## Set the reference and fit

- Generated views can disagree on proportions or smaller parts. Pick the primary view, record dimensions and pivots in studs, and render matching orthographic views from the measured mesh.
- Use the project's actual character size for any occupied model. Put a posed proxy in the blockout and check seat support, headroom, shoulders, hands and feet before building trim.
- Assemble every repeated or mirrored part for review. Export templates can contain one wheel or one side of a mechanism. Check the complete assembly and verify the direction of a small positive rotation after axis conversion.

## Defects found in production

| What showed up | Build fix | Repeatable check |
| --- | --- | --- |
| Daylight at windshield corners and across the cowl, even though the individual meshes were closed | Shape the opening, pane and gasket from matching loops. Build a continuous cowl behind the hood seam. | Zoom to both corners and the full lower edge. View from the cabin and outside against a contrasting background. |
| White slots around a truck bed, wheelhouse or trunk lid | Carry the tub floor into the wheel arches and inner walls. Back removable seams with a recessed flange. | Look into the recess from both ends and from underneath. Cast a ray through a suspicious slit to confirm the intended backing. |
| A scalloped edge where a round shaft met its collar | Match the ring segment count and phase. Size the collar bore and return so neither set of facets breaks the intended edge. | Inspect the joint close up, along and across the axis. |
| Handles, brackets or tube ends looked unfinished at full size | Seat the visible ends in a socket, cover or continuous molded transition. Put bevels where highlights define the joint. | Compare secondary forms with the concept and inspect the back of each attachment. |
| A dark crease looked like a hole in a panel or tub | Join and smooth the transition where the surface is meant to flow. | Change the light or view angle and ray-test the mark. A hit on the intended surface confirms the geometry is present. |
| A tire, mudguard or caster cleared at rest and clipped a frame, shield or footplate during motion | Change the fixed cutout or moving envelope to preserve clearance. Keep deliberate bearing and axle contact local. | Sweep the assembled meshes with any coupled degrees of freedom together, such as steer, roll and suspension travel. Check both sides, endpoints and intermediate poses. |
| A control cleared its Blender sweep but overshot its stop in Studio | Bound cosmetic motion to the authored path. For physics-driven parts, tune the actuator or increase clearance for the expected extra travel. | Before export, sweep through both stops with a margin for overshoot and rebound. Spot-check the actual extrema, return pose and hinge drift during Studio integration. |
| A technically clear wheel opening looked empty and left a paper-thin fender | Set the opening around the static tire, then tune tire radius, usable suspension travel and fender depth together. | Measure crown clearance and panel thickness at loaded ride height, then repeat the full sweep. |
| Recessed door seams passed a straight ray but still leaked daylight diagonally into the cabin | Fit continuous overlapping jambs behind the seams and close the sill and floor into the wheelhouses. | Inspect toward both cabin corners from a seated eye. Check the rear bench, wheel tubs, parcel shelf and door cards together. |
| A destroyed door left its side glass suspended in the roof | Give the door its own window frame and glass. Keep the structural roof and its fixed glazing separate. | Break and restore each door in-game. Confirm its window follows it as debris and seats back in its opening on repair. |
| The fork and bars rose out of their bearing when the wheel hit a bump | Match the physical and visible steering axes. Isolate real suspension travel to its intended moving members. | Steer and roll the occupied rig over a bump. Check that the hub and steering bearing keep their authored relationship. |
| A seated avatar or camera clipped trim even though the cabin looked fine from outside | Align controls and the camera to the posed avatar. Recheck grip and foot targets after a resize. | Test forward, sideways and rear views from the seated eye in Studio with the actual rig and glass settings. |
| A rotating part passed through the driver during combined traverse and pitch | Reposition the occupied bay or pivot and clear the full motion envelope. | Sweep the part against the posed character and hull in world space. Test tight regions at finer steps and keep a measured clearance margin. |
| Glazing looked solid in the geometry sheet or grainy in the lit preview | Retain separate glass meshes and verify their transparency under the intended material settings. | Use an opaque view for seams and normals. Use Material Preview to check tint, cabin readability, and transparency artifacts. |
| A pale line ran around a painted rolled rim | Give the lip, bevel and inner return continuous albedo color and seat the lid in its recess. | Inspect the circle from above and at a grazing angle. Change the lighting to distinguish a material seam from an intended highlight. |
| A warning sign looked like a raised plate | Use the surface's UVs for painted signage and keep the markings in the albedo. | Rotate to a grazing angle and check for a flush silhouette. In Studio, verify the texture is assigned and the marking is readable at gameplay size. |
| Straight ribs and tucked-away fittings inflated the mesh budget | Remove redundant segments from straight spans. Keep the geometry that defines visible edges, contact points, silhouette and motion. | Recheck triangle counts and close-ups after simplifying. |

When a new defect escapes review, keep a reproducible check with the model. Save the close-up angle for visual failures or add a pose or mesh assertion for measurable failures. Record the affected mesh pair, view or pose, and the intended clearance or contact.

## Motion preflight

- Run `blender -b <scratch.blend> --python-exit-code 1 -P scripts/qa-model-motion.py -- --moving ButtonPost_Cap --fixed ButtonPost_Collar --axis 0 0 -1 --range 0 .35 --step .005`. Use Blender world coordinates. Add `--pivot X Y Z` to check a hinge in degrees, or `--extra-travel` to extend both ends of the sweep. Choose mesh pairs that must stay clear and inspect intended contacts separately.
- The push button clears its .35-stud stroke. A margin sweep of .04 studs exposes collar contact at .37 before export. Use both sweeps to decide whether to bound the animation or make space for physical overshoot. Sample close to each stop and include coupled motion in the assembly check. [Control close-ups](../../blender/Playground/QA/ControlPosts.png)
- During Studio integration, spot-check actual poses from actuation through settling relative to the fixed mount. Measure the motion on each physics step if it drifts, overshoots or clips. Blender verifies clearance for the sampled poses, while Studio measures what the actuator reaches.
