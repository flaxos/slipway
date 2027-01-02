# Slipway & Spire — start here

Slipway & Spire is a **harbour-builder adventure** (24 Dec 2026 pivot, deepened under the **Living Archipelago**, **Mechanical Archipelago**, **Frontier Mechanical**, and **Lanternmouth Bay** expansions): restore First Light Bay from a neglected slipway into a bustling maritime enterprise, physically load and haul cargo across interconnected settlements, build working docks and powered mechanical transport lines, welcome commuters and crew, expand up to Tier-5 Sky Harbour docking `310 m CSS Sovereign Dawn`, and fly `5.1 km` due west across the Storm Wall to chart and develop handcrafted **Lanternmouth Bay** (`chunk_-6_1`). See [HARBOUR.md](docs/HARBOUR.md), [SPRINTS.md](docs/SPRINTS.md), [BASELINE.md](docs/BASELINE.md), [MECHANICAL_ARCHIPELAGO.md](docs/MECHANICAL_ARCHIPELAGO.md), [FRONTIER_MECHANICAL_EXPANSION.md](docs/FRONTIER_MECHANICAL_EXPANSION.md), [LANTERNMOUTH_BAY.md](docs/LANTERNMOUTH_BAY.md), [CREATIVE_DIRECTION.md](docs/CREATIVE_DIRECTION.md), and [CAMPAIGN_PLAN.md](docs/CAMPAIGN_PLAN.md). The archived pilot-adventure build lives at git tag `v-pilot-adventure-final`.

## Play

    ~/games/slipway-and-spire/play.sh
    ./play.sh --low             # Compatibility Low preset (OpenGL, skips Forward+ outlines/LUTs)
    ./play.sh -- --no-save      # disposable session: nothing is read from or written to your bay save
    ./play.sh -- --boss         # start with Boss Mode ON (free build & all blueprints; toggle anytime with F8)

You start **on foot** on the rotten wharf of **First Light Bay**, south-west of Barnacle Jack's, with your battered Albatross moored at the T-head and the Harbour Skiff alongside. Follow the wharf inland for driftwood and boiler scrap. Use **B**, then **8** for the Shipwright Workbench or **9** for the Fuel Dock. Aim near the existing wharf or on the beach, then press **F** or click when the preview turns mint. When the trader docks, mill driftwood into planks at the workbench and open the trade board with **T**.

Use the Visitor Board to hire Maren (**5**, 20 scrip) and buy the Tavern and Bunkhouse plans (**4**, 15 scrip; once owned, row **4** shows the next regional blueprint vendor and pins it on your Compass, starting with **Twin Seaplane Hangar** at **Wren's Grotto** for 20 scrip or **Port Orlov**'s Trading Port Pack for 22 scrip). The Fuel Dock has the first crew berth. At the workbench, lay rope with **2** and wind cable spools with **4**. Press **R** at a salvage bollard and again at the workbench to rig a haul line, with a Rigging Winch Pylon (**B**, **6**) if you want Maren to staff an intermediate station. Watch the crates arrive, then mill the timber at the bench. A resident and a Tavern, or a resident and a Bunkhouse after a trade, advance a Fishing Slip with a Fuel Dock to Seaplane Wharf. In Build Mode (**B**), click the **★ Milestone** pill in the top bar (or **🔨Fleet** in the top-right Company Ribbon once Hangar plans are purchased) to select your next progression structure in one click.

| Where | Keys |
|---|---|
| On foot | **W/S** walk/climb, **Shift** sprint/fast-swim, **A/D** turn, **Space** jump/release, **F** workbench/salvage/tide rack/fish skiff/staged site/crane hook/claim/boards/climb/remote deposit/Lanternmouth Harbour Trade & Charter Desk/skycar test-run & operator (**Shift+F** relieve skycar operator), **Z** ride cableway zip-line / cliff hoist, **B** Build Kit Mode (**RMB** orbit, **MMB / Shift+RMB** pan, **Wheel** zoom, **Q/E** or **Shift+Wheel** 90° rot, **Alt** free place, **LMB/F** place, **V** stake staged site, **P** save Proven Blueprint, **U / Shift+U** stamp / stage Proven Blueprint, **Y** cycle blueprints, **X** cursor refund, **C** recenter cam, **PgUp/PgDn** elev, **Tab / Shift+Tab** next / previous page, **B/Esc** exit), **R** rig cableway / funicular incline / passenger skycar (**Shift+R** upgrade cableway to Heavy Freight), **T** Visitors, Fish Seller, Meals & Crew Board (**6–8** assign jobs, **9/0** buy fish, **O** cook meals, **Y/U/I** commuter settlement), **J** Company Timetable & Civic Ledger (**1–3** evening crossing / Lee Interchange, **4–6** civic plot consent, **7** service challenge, **8–9** post-festival ambition, **0** Peaceful toggle), **G** Fleet Hangar, **K** Sky Harbour Mast, **H** Carrier Helm (aboard Sovereign Dawn), **1/2/3/Q** tool belt, **F9** Free-Fly World & Town Studio with `--dev` or `--studio` (**RMB/Arrows** look, **MMB** pan, **Wheel** dolly, Kit, Terrain Stamps, JSON v2 Prefabs), **E** board Skiff / Aircraft |
| Boat (`Harbour Skiff`) | **W/S** motor forward/back, **A/D** steer, **Shift** surge, **F** salvage/claim/trade/unload, **R** aerial cable anchor, **E** board Albatross / step ashore |
| Flying | **W/S** throttle, **↑/↓** pitch, **A/D** bank and turn, **Ctrl** nose guns (Corsairs, Frontier Havens & The Ironhook), **Shift** Multi-Purpose Harpoon (The Ironhook balloons/vault, Corsair tether, long-range wreck grapple & aerial rig anchor), **H** take Carrier Helm (on deck), **F** salvage/wreck/trade/claim, **R** aerial cable anchor, **N** cycle compass hubs, **U** pirate tribute |
| Carrier Helm (`CSS Sovereign Dawn`) | **W/S** throttle, **A/D** rudder, **↑/↓** altitude (`160–450 m`), **Space / Ctrl** 6-Gun Brass Broadside Salvo (Truce-locked in Sunbreak Shoals), **E** launch parked seaplane from deck, **H** step out onto flight deck |
| Afloat / On Carrier Deck | Taxi alongside a dock, or land on **CSS Sovereign Dawn** deck (`50 m` moored or airborne), slow down and press **E** to step ashore |
| Anywhere | **Esc** Pause Menu (save slots, snapshots, **F8 ★ Boss** & **★ Supply Crate**), **F8** toggle Boss Mode (waives build material costs & blueprint locks while keeping real ground/water/structural snapping; `[X]` skips refund on boss-free pieces), **L** Cargo & Custody Ledger (transfers at First Light Loading Edge or a local staging site with a docked vessel), **M** Archipelago Chart (**Z** toggles 2.2 / 6 km, **Wheel** zoom, **1–9** or click to pin compass), **F1** controls, axes, `Peaceful Harbour` toggle, Boss Mode toggle & Quality Preset (`High (Forward+ NPR)` / `Low (Compatibility)`) |

Your bay saves to `user://slipway-bay-v1.json` when you salvage from the beach, board, step ashore, land, build, claim sites, every few seconds, and on a normal window close. Corrupted files are rejected untouched. Control preferences live separately in `user://slipway-controls-v1.json`.

## Tests

Replay the first trader from a new disposable save:

    XDG_DATA_HOME="$(mktemp -d)" ./play.sh --headless --script tests/first_trader_test.gd

Continue that replay through recruitment, cable hauling, the Seaplane Wharf, and cold reload:

    XDG_DATA_HOME="$(mktemp -d)" ./play.sh --headless --script tests/first_trader_test.gd -- --working-harbour

Continue through Barnacle Jack's skiff trade, mid-sea cold reload, and building the Harbour Supply Warehouse:

    XDG_DATA_HOME="$(mktemp -d)" ./play.sh --headless --script tests/first_trader_test.gd -- --trade-journey

Play the full zero-cheat Tier 0 → Tier 5 flying loop from the new-game wharf spawn through Wren's Grotto, Port Orlov, Kiln Bay (along the lantern runways with zero shore contacts), Hangar + Market Hall (`Trading Port`), Moth commission + live AI supply pilots, North Sea-Stack Outpost claim + inter-island cableway, and mooring/boarding 310 m `CSS Sovereign Dawn` (`Sky Harbour`) with mid-flight and final cold reloads:

    XDG_DATA_HOME="$(mktemp -d)" ./play.sh --headless --script tests/first_trader_test.gd -- --sky-harbour

Always use an isolated user-data folder so your real bay save is never touched:

    export XDG_DATA_HOME=$(mktemp -d)
    for t in flight_test reusable_tech_test bay_boot_test npr_pipeline_test g2_sea_sky_test aviator_traversal_test \
             kit_build_test build_camera_and_snap_test nav_beacons_test salvage_workbench_test rigging_logistics_test visitors_residents_test \
             raids_defense_test g3_bay_showcase_test terrain_stamps_test neighbour_hubs_test \
             trading_port_fleet_test outposts_rigging_test sky_harbour_test g4_regional_art_test \
             procgen_frontier_test frontier_content_test scale_perf_g5_test gfx_uplift_g6_test \
             gfx_uplift_g7_test gfx_uplift_g8_test gfx_uplift_g9_test gfx_uplift_g10_test \
             roadmap_systems_r11_test campaign_loop_metrics_test deep_structural_build_test \
             deep_logistics_economy_test deep_crew_navgraph_test deep_author_studio_test \
             deep_sandbox_wiring_test track_e1_fleet_hub_depth_test \
             track_e2_flagship_raid_stakes_test track_e3_sandbox_warship_craft_test \
             sprint01_fitting_custody_test sprint02_hook_waits_test sprint03_room_and_phase1_review_test \
             sprint04_cloth_from_wall_test sprint05_caldera_breathes_test \
             sprint06_shared_crossing_and_phase2_review_test shore_traversal_and_clipping_test \
             sprint07_two_wakes_test sprint08_workshop_over_bay_phase3_review_test \
             sprint09_last_ferry_week_test ma1_engineering_construction_test \
             ma2_mechanical_power_test ma3_industrial_economy_test ma4_freight_infrastructure_test \
             ma5_passenger_skycars_test ma6_connected_archipelago_test \
             ma7_mechanical_archipelago_campaign_test fm1_frontier_staging_power_test \
             fm2_frontier_industry_skycars_test fm3_frontier_growth_airship_raids_test \
             fm4_frontier_expansion_campaign_test \
             lb1_lanternmouth_terrain_scale_test lb2_lanternmouth_discovery_travel_test \
             lb3_lanternmouth_harbour_establishment_test lb4_lanternmouth_living_settlement_test \
             lb5_lanternmouth_campaign_release_test \
             mp1_pause_save_slots_leak_test mp2_performance_optimization_test \
             mp3_onboarding_custody_progression_test mp4_ui_navigation_build_map_test \
             mp5_visual_antislop_craft_test mp6_mega_polish_release_test \
             uat_twin_hangar_blueprint_ux_test; do
      XDG_DATA_HOME="$(mktemp -d)" ./play.sh --headless --script tests/${t}.gd || exit 1
    done
    # Native 1280x720 RTX 3060 GPU benchmarks (Forward+ High & OpenGL Compatibility Low):
    ./play.sh --audio-driver Dummy --resolution 1280x720 --disable-vsync --script tests/bay_benchmark.gd -- --smoke
    ./play.sh --low --audio-driver Dummy --resolution 1280x720 --disable-vsync --script tests/bay_benchmark.gd -- --low --smoke

The [campaign ledger](docs/CAMPAIGN_LEDGER.md) records every sprint's files, results, native evidence and deferred human playtests. Imported and generated assets are listed in [ASSET_LICENCES.md](docs/ASSET_LICENCES.md).
