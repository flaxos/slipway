# Asset licence ledger

Every imported or generated asset is listed here. Agents may import from the **pre-approved sources** without asking; anything else needs a stated reason and approval first.

## Pre-approved sources (24 Dec 2026)

| Source | Use | Licence |
|---|---|---|
| Poly Haven (polyhaven.com) | PBR textures, normal/roughness maps, HDRIs | CC0 |
| Quaternius (quaternius.com) | Character bases, rigs, animation sets, props | CC0 |
| Kenney (kenney.nl) | Props, animation sets, UI icons | CC0 |
| Project Blender pipeline (`art/`) | Scripted kit pieces, aircraft, buildings | Original (project) |
| AI image generation (Nano Banana via image-generator) | Concept sheets, hand-painted texture atlases, decals | Original (project), generated |

Rules: download at the smallest resolution that works (1K maps by default), keep originals out of `game/` unless they're used at runtime, and record placeholders so they can be replaced before a showcase capture.

## Imported assets

| Asset | Source / generator | Author | Licence | Import path | Placeholder? |
|---|---|---|---|---|---|
| Seaside rock normal + roughness (1K) | Poly Haven `seaside_rock` | Poly Haven | CC0 | `game/assets/textures/polyhaven/seaside_rock_*` | No |
| Rusty metal sheet normal + roughness (1K) | Poly Haven `rusty_metal_sheet` | Poly Haven | CC0 | `game/assets/textures/polyhaven/rusty_metal_sheet_*` | No |
| Albatross, Moth, Gannet, Sovereign aircraft | Project Blender pipeline | Project | Original | `game/assets/aircraft/*.glb` | No |
| Wren's Grotto and Kiln expansion models | Project Blender pipeline | Project | Original | `game/assets/wrens-grotto/`, `game/assets/kiln-expansion/` | No |
| Universal Animation Library (Godot Standard humanoid base rig + 46 animations) | Quaternius (`J-Ponzo/gltf-universal-animation-library`) | Quaternius | CC0 | `art/aviator/quaternius/AnimationLibrary_Godot_Standard.gltf` (source only) | No |
| Stylized Aviator character + bespoke Ghibli outfit & 21 clips | Project Blender pipeline (`art/aviator/build.py`) + Quaternius base rig | Project / Quaternius | CC0 + Original | `game/assets/aviator/aviator.glb` | No |
| Hand-painted Kit Texture Atlas (planks, rope, riveted brass, terracotta) | Nano Banana (`image-generator`) | Project (generated) | Original (generated) | `game/assets/textures/kit_atlas_painted.png` | No |
| Bevelled Hero Kit Landmark GLBs (`21/21` KitPieces: `tavern_hall` two-story, `hangar_slip`, `warehouse_depot`, `flak_turret_dock`, `airship_mast`, `crane_davit`, `fuel_pump_dock`, `workbench_shed`, `market_hall`, `watch_lantern_shack`, `brass_slip_winch`, `piling_post`, `wharf_deck`, `walkway_ramp`, `rope_bridge`, `stairs_flight`, `pylon_post`, `covered_pier`, `cliff_cargo_lift`, `crew_bunkhouse`, `outpost_beacon`) + 4 Hero Props (`wreck_relic_engine`, `corsair_gunboat`, `fishing_skiff`, `cable_trolley`) | Project Blender pipeline (`art/kit-buildings/build.py`) | Project | Original | `game/assets/kit/*.glb` | No |
| Living Archipelago Sprint 01 Hero Props (`timber_washer`, `timber_carriage`, `sealed_parcel_crate`) | Project Blender pipeline (`art/living-archipelago/build_s1.py`) | Project | Original | `game/assets/kit/{timber_washer,timber_carriage,sealed_parcel_crate}.glb` | No |
| Living Archipelago Sprint 02 Hero Props (`tide_catch_rack`, `switchback_cottage_shell`, `site_scaffold_frame`) | Project Blender pipeline (`art/living-archipelago/build_s2.py`) | Project | Original | `game/assets/kit/{tide_catch_rack,switchback_cottage_shell,site_scaffold_frame}.glb` | No |
| Living Archipelago Sprint 03 Hero Props (`dry_passenger_shelter`, `fish_seller_skiff`, `commuter_awning_window`) | Project Blender pipeline (`art/living-archipelago/build_s3.py`) | Project | Original | `game/assets/kit/{dry_passenger_shelter,fish_seller_skiff,commuter_awning_window}.glb` | No |
| Living Archipelago Sprint 04 Hero Props (`wrens_high_loom`, `wrens_silk_drying_frame`, `wrens_funicular_station`) | Project Blender pipeline (`art/living-archipelago/build_s4.py`) | Project | Original | `game/assets/kit/{wrens_high_loom,wrens_silk_drying_frame,wrens_funicular_station}.glb` | No |
| Living Archipelago Sprint 05 Hero Props (`kiln_ore_incline_skip`, `kiln_feed_pump_casting`, `kiln_fuel_hulk_still`) | Project Blender pipeline (`art/living-archipelago/build_s5.py`) | Project | Original | `game/assets/kit/{kiln_ore_incline_skip,kiln_feed_pump_casting,kiln_fuel_hulk_still}.glb` | No |
| Living Archipelago Sprint 06 Hero Props (`far_lantern_kitchen_table`, `far_lantern_hinged_brow`, `atoll_reef_canoe_rack`) | Project Blender pipeline (`art/living-archipelago/build_s6.py`) | Project | Original | `game/assets/kit/{far_lantern_kitchen_table,far_lantern_hinged_brow,atoll_reef_canoe_rack}.glb` | No |
| Living Archipelago Sprint 07 Hero Props (`hangar_maint_trestle`, `kiln_crown_lift_headhouse`, `fleet_dispatch_chart_board`) | Project Blender pipeline (`art/living-archipelago/build_s7.py`) | Project | Original | `game/assets/kit/{hangar_maint_trestle,kiln_crown_lift_headhouse,fleet_dispatch_chart_board}.glb` | No |
| Living Archipelago Sprint 08 Hero Props (`mast_ground_transfer_pad`, `airship_deck_workshop`, `bulk_buyer_barge`) | Project Blender pipeline (`art/living-archipelago/build_s8.py`) | Project | Original | `game/assets/kit/{mast_ground_transfer_pad,airship_deck_workshop,bulk_buyer_barge}.glb` | No |
| Living Archipelago Sprint 09 Hero Props (`festival_lantern_arch` 1,288 polys, `lee_interchange_pier` 1,278 polys, `civic_market_pavilion` 1,610 polys — downward-pitched gable roofs, wharf-fitted arch piers, north-facing open interchange) | Project Blender pipeline (`art/living-archipelago/build_s9.py`) | Project | Original | `game/assets/kit/{festival_lantern_arch,lee_interchange_pier,civic_market_pavilion}.glb` | No |
| Mechanical Archipelago Sprint MA-1 Engineering & Mechanical Kit GLBs (`stone_foundation` 850p, `truss_beam` 1,452p, `cliff_bracket` 434p, `cable_anchor_block` 376p, `steel_truss_pylon` 1,246p, `drive_axle` 382p, `pillow_bearing` 150p, `brass_gear_wheel` 922p, `overhead_pulley` 446p, `rope_drum_winch` 382p, `drive_belt_span` 476p, `stone_counterweight` 538p, `modular_transfer_station` 1,026p, `remote_staging_rack` 334p) | Project Blender pipeline (`art/mechanical-archipelago/build_ma1.py`) | Project | Original | `game/assets/kit/{stone_foundation,truss_beam,cliff_bracket,cable_anchor_block,steel_truss_pylon,drive_axle,pillow_bearing,brass_gear_wheel,overhead_pulley,rope_drum_winch,drive_belt_span,stone_counterweight,modular_transfer_station,remote_staging_rack}.glb` | No |
| Mechanical Archipelago Sprint MA-2 Power Network GLBs (`hand_crank_stand`, `waterwheel_mill`, `sail_windmill`, `steam_boiler_engine`, `diesel_generator_engine`, `flywheel_governor` — multi-node GLBs with seabed-rooted piers & true axle-pivoted `Rotor_*` sub-meshes) | Project Blender pipeline (`art/mechanical-archipelago/build_ma2.py`) | Project | Original | `game/assets/kit/{hand_crank_stand,waterwheel_mill,sail_windmill,steam_boiler_engine,diesel_generator_engine,flywheel_governor}.glb` | No |
| Mechanical Archipelago Sprint MA-3 Industrial Station GLBs (`sawmill_station` 1,490p, `foundry_furnace` 908p, `ropeworks_loft` 1,118p, `machine_workshop` 1,392p, `biofuel_still` 802p — multi-node GLBs with integrated 6-slot output racks & true axle-pivoted `Rotor_*` sub-meshes) | Project Blender pipeline (`art/mechanical-archipelago/build_ma3.py`) | Project | Original | `game/assets/kit/{sawmill_station,foundry_furnace,ropeworks_loft,machine_workshop,biofuel_still}.glb` | No |
| Mechanical Archipelago Sprint MA-4 Freight Infrastructure GLBs (`rail_track_segment`, `funicular_station`, `funicular_ore_cart` 1,314p, `heavy_gantry_crane` 2,402p — multi-node GLBs with normalized `[0.02, 0.98]` UVs & true axle-pivoted `Rotor_Roller`/`Rotor_Drum`/`Rotor_Sheave`/`Rotor_WheelsF`/`Rotor_WheelsR`/`Rotor_Winch` sub-meshes) | Project Blender pipeline (`art/mechanical-archipelago/build_ma4.py`) | Project | Original | `game/assets/kit/{rail_track_segment,funicular_station,funicular_ore_cart,heavy_gantry_crane}.glb` | No |
