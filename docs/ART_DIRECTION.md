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

### Scanned normal & roughness surface pass (archipelago-wide)

To add tactile stone and weathered-metal grain without adding heavy geometry or replacing the locked stylised colour palette, the archipelago’s volcanic mesa cliffs, dressed stone masonry, sea caves, and Kiln Bay’s gantry crane pair our existing code-driven colours with CC0 1K scanned normal (`nor_gl`) and roughness (`rough`) maps from Poly Haven via shared world-space triplanar GPU materials (`Archipelago.shared_rock_material()`, `Archipelago.shared_masonry_material()`, [kiln_rock.gdshader](../game/terrain/kiln_rock.gdshader), [kiln_steel.gdshader](../game/terrain/kiln_steel.gdshader)). No photorealistic diffuse/albedo textures are imported.

| Asset ID | Source | Author | Licence | Resolution & Maps | Import Path | Status |
|---|---|---|---|---|---|---|
| `seaside_rock` | https://polyhaven.com/a/seaside_rock | Dimitrios Savva | CC0 1.0 | 1K JPG `nor_gl`, `rough` | `game/assets/textures/polyhaven/seaside_rock_{nor_gl,rough}_1k.jpg` | Active archipelago-wide via shared GPU shader material across VerdigrisCoast, Kiln Bay, Bellwater Ranges, Port Orlov mesas, sea caves & retaining masonry |
| `rusty_metal_sheet` | https://polyhaven.com/a/rusty_metal_sheet | Amal Kumar | CC0 1.0 | 1K JPG `nor_gl`, `rough` | `game/assets/textures/polyhaven/rusty_metal_sheet_{nor_gl,rough}_1k.jpg` | Active on Kiln Bay gantry crane, hoist block & signal/mooring towers |

### Monumental earth-and-basalt mesas, sea caves & buildable Crown plateaus (Archipelago standard)

Replacing thin vertical spires across **VerdigrisCoast** (Wren’s Grotto, Boiling Kettle, Lampwick, Needlehaven), **Kiln Bay**, **Bellwater Ranges**, and **Port Orlov** with interlocking volcanic mesa headlands (`mesa_landform()`, `mesa_cluster()`, and `shared_crag_meshes()` in [archipelago.gd](../game/terrain/archipelago.gd)) gives every harbour genuine geological weight, coastal nooks, navigable sea caves, and genuinely flat green buildable land up top while staying well under the triangle & LOD budgets (`38,656` full / `2,416` LOD tris across `55` VerdigrisCoast formations):
- **Continuous stepped volume**: Broad coastal skirts flare into the sea, climb through two stepped volcanic earth-and-basalt terrace ledges with angular buttress ribs (strictly monotonic taper — no mushroom undercuts), and top out in flat lush Ghibli sage-meadow plateaus (`kiln_rock.gdshader`, with `grass_amount = 0.0` for dressed stone viaducts and retaining walls).
- **Organic caves & arches**: Navigable sea caves (**Kiln Caldera Grotto Cave**, **Wren’s Smuggler Cave**, **Bellwater East Sea-Cave**, **East Fuel Cavern**, and **Port Orlov’s Sea-Cave Slipway**) plus natural coastal sea-arches are sculpted from overlapping outward-wound volcanic crag meshes blended directly into recessed cliff nooks, with hidden `Contact.LAYER` colliders tucked inside the stone so aircraft sweeps collide cleanly without triggering false `under_terrain()` water checks inside caves.
- **Grounded & landable Crown landmarks**: All settlements, public hilltop airfields (**Kiln Crown Airfield**, **Wren’s Crown Airfield**, **Orlov Crown Airfield**), player-buildable Crown Outpost plateaus (**Kiln NW Mesa**, **Kettle Rim**, **Bellwater Bluff**), viaduct retaining walls, lighthouse mesas, and coastal approach signal towers seat solidly inside flat plateau footprints or deep into cliff slopes — zero floating or overhanging geometry — while keeping every established harbour, tow, ferry, high-mast, and ridge flight corridor clear.

## 22 December 2026 Grand Reboot · Engine-Driven Multi-Biome Palette & Burnished Brass UI

Superseding the single mint-and-pastel colour lock, the visual direction now pairs **epic multi-kilometre warmth and slight fantasy** (*Porco Rosso / Treasure Planet / Sea of Thieves*) with an engine-driven spatial biome palette (`game/biomes.gd`) blending sky, sun warmth, clouds, ocean, beaches, and cliffs continuously across four grand regions:

| Region | Sky & Atmosphere | Ocean & Shallows | Landmass & Signature Landmarks |
|---|---|---|---|
| **Sunbreak Shoals** (Center/South) | Vivid azure blue zenith `#1E78D2` → sunlit warm horizon `#AEE3FF` | Sparkling emerald-turquoise shallows `#1FB89A` / Adriatic teal `#0E5D75` + white surf foam | Warm yellow-gold sand beaches `#E8CA7A`, lush olive-sage terraced mesas, swaying rope-strung wooden pontoon homes |
| **Caldera Hot Springs** (East) | Golden-amber geothermal sky `#2C69A6` → peach-gold mist `#F5C17A` | Glowing mineral-turquoise hot springs `#38E8D4` over volcanic teal `#145266` | Towering 380–460 m basalt walls, steaming vents, colossal stitched **thermal-silk balloons** holding multi-tier wooden sky-platforms & docked airships |
| **Red-Arch Pirate Reef** (West) | Crisp cobalt-gold sky `#1A5BA8` → warm coral horizon `#F0A66A` | Deep cobalt-sapphire sea `#0F3A7A` / turquoise reef shoals `#2785A8` | 220–360 m sun-baked terracotta sandstone arches `#B85A3A`, ochre coves, shipwreck spires, hidden Corsair sea caves |
| **Cloud-Deck Citadel** (North) | Alpine sapphire `#104088` above a billowing cloud sea (`260–320 m`) | Storm-indigo deep ocean `#0D254D` / slate whitecaps `#245B7D` | 480–580 m slate-and-brass fortress spires, high sunlight above clouds, colossal 300 m+ cruising carrier airships |

**Interface Materiality:** Replace soft pastel rounded pills with **riveted dark-iron (`#15181C`), burnished brass trim (`#C9974A` / `#F0C674`), warm parchment/blueprint chart surfaces (`#E8DAC0` / `#1A2630`), amber glass analog dial arcs, and sharp angular chamfered frames** (`corner_radius = 2–3 px`, distinct brass corner rivets & inner dividers).
