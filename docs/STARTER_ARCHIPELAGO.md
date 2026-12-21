# Verdigris Caldera

The starter map is a low-water working circuit with a high relay above it. Coordinates are Godot metres in the form `(x, z)`. North is negative Z, and water is at Y=0. The Albatross spans 13.4 m, Wren’s workshop is 12 m wide, and the high ridge rises about 100 m. These anchors set the proportions for channels, boats, docks and inlet buildings.

| Place | Anchor | Reading the approach |
| --- | --- | --- |
| Barnacle Jack’s | (0, 10) | Leave room off the timber quay, then head up the main north channel. Jack’s is the default tow destination. |
| Wren’s Grotto | (106, −343) | Tall cliff and workshop windows identify the sheltered home. Approach from the open water to the south or southwest. The outer pair of pilot lights illuminates when the Kettle relay powers the mast. |
| Boiling Kettle | (−126, −370) | Amber soundings hut, then the exposed shoal and the original pod buoy. The nearby reef is a separate ring of cays. Its northeast break leads into the lagoon. For salvage, splash down east of the reef and taxi to the pod buoy. |
| Needlehaven public slip | (−35, −483) | Look west from the Wren’s–Crown reach for a low pier at the foot of twin stacks and a paired marker in open water. Set down, slow below 29 km/h, and press **H** in the marked water to top up steam and make this your **R** tow destination. A local tender circles outside the slip approach. |
| Crown Relay | (0, −575), Y=33 | The high relay, cliff and moored airship set the skyline. Keep the load drop on the water side of the relay structure. The tender houses and work platforms are east of the relay. |
| Lampwick | Inlet (−150, −685), crane (−127, −731), Y=26 | A low, stepped weigh quay sits in the lee. Splash down outside the mouth and taxi between the markers for mail. The high crane is farther east on exposed water with a different approach and wind. |

## Distance and timing baseline

Before shore contact, direct horizontal distances were 585 m from Jack’s to Crown, 369 m from Jack’s to Wren’s, 255 m from Crown to Wren’s, 234 m from Wren’s to the Kettle, and 427/453 m from Wren’s to the two Lampwick targets. The same flight model tops out at 72 m/s and typically cruises around 40–49 m/s. Existing baseline tests reached an empty takeoff in 14.05 simulated seconds and a loaded takeoff in 18.38. The loaded Crown approach entered its handoff zone at 84.3 m range and the original heavy crane fixture reached its zone in 16 seconds. Distances to the centre of a place, handoff times, and door-to-door routes with water landings describe different things. The region pass keeps mission coordinates, fares and exposure rules at their existing scale.

## Place a new zone

- Put named harbour, landmark and channel anchors in `game/region.gd`. Give locations a stable ID where saves reference them. Let the career and charter ledgers continue to own contracts, cargo and the shared clock.
- Plot the chart route, a turning/takeoff lane and an alternate approach before placing terrain. Mark channels with paired buoys outside the hull path. Put moored or working traffic away from the intended handoff. Preserve clear water in the immediate approach even when the walls rise high around it.
- Group full-detail rock and dock structure in the foreground, cluster smaller shoulders and houses at mid-distance, and use simpler silhouettes behind them. Reuse the terrain scene and material, workshop geometry, modular pier, light and buoy pieces. Give substantial solids tight collision from matching geometry. Use contact tests against both the solids and the planned gaps.
- Prove each harbour with a native approach capture and a fixed-step run that starts away from the dock. Record direct distance, takeoff or touchdown conditions, actual route time and any contact. Check that the same saved cargo can still be delivered after recovery.

## Expansion connections

| Dependency | Chart edge and use |
| --- | --- |
| Working harbour and rescue | Build out Wren’s cliff hangar and sheltered sea slip first. Run the rescue along the eastern shoulder between Wren’s and the Crown, with Needlehaven as a useful alternate recovery point. Keep the existing Kettle tow and Lampwick mail lanes in operation. |
| Crown airship passage | Use the existing Crown high mast and Wren’s powered mast as departure and return anchors. Extend along the high northern Crown ridge beyond Z −625 for relative-motion rigging, with the sea-level tenders showing the route below. |
| Contested escort | Reuse the Kettle work lane outside the neutral markers between the shoal and Wren’s. Leave the atoll mouth and Needlehaven slip available as peaceful alternatives. |
| Outer harbour and campaign close | Extend the Lampwick line northwest beyond the current storage ledge near (−198, −741) toward a sheltered raft collective. The Kettle’s west rim beyond the current stacks leaves a separate volcanic approach for later expansion. New shoreline positions stay provisional until clear approaches and native frame counts are proved. |

[Bellwater Basin](BELLWATER_BASIN.md) now extends the northbound route from Lampwick through its pilot gate to a terraced town and the East Cut works. The Kettle and Crown routes still use the original starter reach.
