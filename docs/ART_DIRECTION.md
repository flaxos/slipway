# First Light: mint and lanternlight

**Status:** mint and lanternlight approved. Reuse this look as the playable world expands. Scene: Barnacle Jack’s, first light.

The feeling is salt air and an early start, with the warm window of a place that knows you. The foreground says handmade and inhabited: low timber dock, tea-coloured roof, apricot lanterns, painted pennants, an ivory seaplane with vermilion tips. The distance says you can get lost here: moss over basalt, low banks of peach cloud, an open channel between layered spires. The water is sea-glass mint over deeper teal with broken glints, not a neon floor. Colour is strongest nearby and quietens with distance.

| Role | Palette |
| --- | --- |
| Sea glass / deep channel | #4FAD9C / #1F5E66 |
| Sky / first light | #77B1B5 / #FFDBB3 |
| Basalt / sage | #436460 / #849967 |
| Sailcloth / hand-painted vermilion | #F5E4BC / #AE553F |
| Lantern / cockpit ink | #FFBD6D / #183637 |

Use warm tones sparsely for human landmarks and cues. Keep open water legible against shore and the pale aircraft readable over mint. Reuse the same code palette in the next port; change the geology and atmosphere instead of adding extra accent colours. Treat the postcard camera as a way to look at the actual playable scene: C toggles a wider view and hides the controls. Prompt and signs take their typography and colour from travel journals, not a military HUD.

Review at the dock, at takeoff level and on approach. Can you find home after turning, read the buoy and horizon without the HUD, and still feel that same warmth in the normal chase view? Keep water and fog quiet enough that the plane silhouette holds. One decision before expansion: keep this palette/lighting or make it cooler/greener.

## After the art lock

Finish flight feel and collect native launch and landing evidence; build one freight contract where mass and elevation affect the flight; then restore one physical facility at Wren’s Grotto; prove one timed Blink-Island and its save/reload behaviour; then add routes, vehicles and chart-table dispatch against shared cargo/time rules. Compare the working game to the supplied GDD briefs before choosing the next expansion of scope.

## World scale from Wren’s to the Kettle

Build islands in groups. A working harbour sits beneath a headland with a ridge, secondary peaks, buttresses, lower surf-cut ledges and detached stacks. Repeat the geology across an island group at different sizes and offsets. Let outlying islands overlap through the haze so the archipelago reads from the air. Keep a clear channel in front of docks, lift approaches and mission buoys.

Use dense geometry for headlands and close passes. Put broken strata, deep joints, crest shapes and the shoreline into the mesh. Colour bands and moss follow the rock; distant views favour the shape of the ridge and the gaps between islands. Wren’s uses authored axial profiles with high-detail, half-resolution and quarter-resolution index buffers. Peat green and blue-grey stone keep the cliff soft in dusk light. Keep concentrated amber at lit windows and harbour hardware.

The Kettle reef has small staggered cays, a mint submerged shelf, deeper teal in the lagoon, and a break in the northeastern rim facing the Kettle. Show the break at an approach angle and check that there is a water lane through it. Reef colour describes geography rather than a new depth or damage rule.

Author terrain as reusable scene children with metres, water at local Y=0 and a predictable footprint. Original GLB pieces can later replace generated rock children at the same anchors. Give them matching roughness, a readable distance silhouette and documented asset provenance. Preserve world coordinates, the working flight lanes and save compatibility when swapping visuals.

### Wren’s built architecture

Use the [Blender kit](../art/wrens-grotto/README.md) for the working harbour baseline. Steel uprights and peened rivets carry the cage, timber knee braces support the cliff walks, and a narrow gabled workshop gives the shore a large amber cue from the seaplane. Put small hardware, seams and bleached board detail in the close model. Hang onto the roofline, rail silhouette and lit windows when that detail drops away.
