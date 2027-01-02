# Slipway & Spire — Holistic Game Logic, UX/UI, Anti-Slop & Performance Audit + Mega Sprint Package (`MP-1`–`MP-6`)

**Date:** 31 December 2026  
**Branch:** `feat/mega-polish-and-ux` (stacked atop `feat/lanternmouth-bay`, `5b2ae7f`, PR #43)  
**Scope:** Full-codebase audit (`65,694` lines of GDScript across `game/`, shaders, assets, and recent native `1280×720` High & Low captures) covering **Session/Save UX**, **CPU/GPU/Memory Optimization**, **First 5–10 Minutes Onboarding**, **Mid-Game System Coherence**, **Long-Game Progression Gates**, **UI/UX Discoverability**, and **Visual "Anti-Slop" Craft**, compiled into an executable 6-sprint resolution package (**`MP-1` through `MP-6`**).

---

## Part I — Ruthless Holistic Audit Findings

### 1. Save Menu, Pause Lifecycle & Session Safety (`P0`)
- **`Esc` Does Nothing in Normal Gameplay (`bay_main.gd:2546-2726`):** `KEY_ESCAPE` only closes an already-open modal or exits Build/Rig sub-modes. Walking on foot, sailing the Skiff, or flying toward a cliff and pressing `Esc` does nothing — there is **no Pause Menu**, and when a modal *is* open, physics freezes while engine/boat loop audio drones indefinitely at frozen pitch.
- **No Save Manager, Slots, Backups, or New Game (`bay_save.gd:24`, `bay_main.gd:864-880, 6737-6748`):** The game silently boots `user://slipway-bay-v1.json` on frame 1. Players cannot manually save with feedback, switch between save slots, create or restore backups, start a second harbour without deleting files in a shell, or click *Save & Quit*.
- **Silent Corrupt-Save Data-Loss Trap (`bay_main.gd:867-880, 1006, 6739`):** If `save.load_file()` returns `"rejected"`, the corrupt file is preserved untouched (good invariant), `save_blocked = true` is armed, and a 5-second `flash()` toast displays — then disappears forever. With zero persistent HUD warning and zero recovery action, a player can play for hours and lose 100% of their progress on window close.
- **Reload State Bleed & `ObjectDB` Leaks (`kiln_bay.gd:24, 265`, `bay_fleet.gd:428`, `bay_main.gd:95, 186`, `lanternmouth_controller.gd:213`):**
  - `kiln_bay.gd:24` allocates `var mechanic := Node3D.new()` and overwrites it at line `265` without freeing, leaking a `Node3D` on every boot/exit (`WARNING: ObjectDB instances leaked at exit`).
  - Six `static var` resource caches (`archipelago.gd`, `lanternmouth_terrain.gd`, `kit_visuals.gd`, `kit_catalog.gd`, `ui_craft.gd`, `bay_visitors.gd`) outlive `RenderingServer` teardown on process exit.
  - `save_blocked`, `_away_from_home`, `lanternmouth._away_from_lm`, `BayEngineering._dynamic_sites`, and `FirstLightBay.extra_surfaces` are not reset across live reloads, causing false Return-Voyage Charter triggers or disabled saving on slot switch.

### 2. CPU, GPU, Physics & Boot Performance (`P0` / `P1`)
- **8× Duplicate `Archipelago._ready()` World Geometry & Trimeshes (`archipelago.gd:22, 119-154`):** Because `Archipelago` sets `build_default := true` and Godot 4 invokes `_ready()` up the inheritance chain, 6 subclasses (`kiln_bay`, `port_orlov`, `far_lantern`, `bellwater_ranges`, `grand_regions`, `procgen_frontier`) plus `TerrainStampManager._arch_helper` rebuild `VerdigrisCoast` **8 times on boot** — spawning **392 redundant coplanar `MeshInstance3D`s (~350k triangles + z-fighting)** and **392 redundant `ConcavePolygonShape3D` physics bodies**.
- **1,800–3,600 GDScript A* Searches/Sec in `BayVisitors` (`bay_visitors.gd:1413, 1457, 2040-2754`):** `bed_survey`, `evaluate_tier`, `active_*_ids`, and `_nearest_reachable_piece` A* searches run at 60 Hz even when topology is unchanged and crew are stationary in `WORKING`/`PATROL`/`SUPPER`.
- **60 Hz O(N²) Scans (`bay_main.gd:5936`, `bay_builder.gd:1010`, `bay_engineering.gd:205`, `bay_power.gd:530, 1012`):** `_sync_frontier_visibility()` scans 9 subsystems via O(N) `find_piece()` every frame even with zero chunk streaming; `sync_frontier_sites()` rebuilds Frontier specs 4–8×/frame; `BayPower` rebuilds O(N²) socket adjacency and runs 5 recursive `_find_child_by_name` walks per rotor every tick.
- **`LagoonAudio` Boot Synthesis (`lagoon_audio.gd:108-592`):** Synthesizes ~1.5M PCM samples in GDScript loops on every `BayMain` boot/reload (~250 ms blocking CPU) instead of caching value-type `PackedByteArray` buffers.
- **Unbatched Draw Calls & Unculled 3D Labels/Lights:** 108 individual cloud spheres, 80–160 Skycar cable cylinders/line, 64 funicular sleepers/incline, 72+ infinite-range `Label3D`s mutating `.text` every tick, and 65+ `OmniLight3D`s without `distance_fade_enabled`.

### 3. First 5–10 Minutes UX & Onboarding Logic (`P0` / `P1`)
- **Zero Persistent On-Foot Resource Readout + Aircraft Dials While Walking (`cockpit_hud.gd:296-402`):** Walking First Light Beach harvesting driftwood and scrap shows **aircraft gauges (`SPD 0 km/h`, `ALT 0 m`, `THR 0%`)** in the bottom-right instrument bezel and **no persistent wood/scrap/plank inventory** outside 5-second toasts.
- **Opening Radio Fuel-Dock Trap (`bay_main.gd:1009`):** Tells the player *"Build a fuel dock and we'll have our first trader"* without mentioning the **Shipwright Workbench** — building the Fuel Dock first summons Capt. Mara on a 95 s timer while the player has `0 Planks` and no bench to mill them.
- **Vanishing Objective Coach (`cockpit_hud.gd:921`, `bay_main.gd:6009, 6048`):** `coach_panel` hides whenever `not primary.is_empty()` (standing near any pile, boat, or bench erases the player's objective!), cuts off outside a `100×96 m` box, and silently waits for `7 Driftwood + 4 Scrap` without showing current progress (`Wood X/7 · Scrap Y/4`).
- **Minute-1 Traps:**
  - `"Copper Salvage Crate"` (`beach_crate`, `first_light_bay.gd:1362`, `bay_main.gd:2817, 4420`) awards `+2 Driftwood` instead of Brass/Scrap and gives no drop-off instructions.
  - Giant `LOADING EDGE [L]` 3D billboards on the starter pier (`first_light_bay.gd:669`) lure Tier-0 players into packing starter driftwood into the Skiff hold, making it disappear from `save.resources` so Build Mode says *"Need 3 Driftwood"*.
  - `[3] Lantern` tool-belt slot (`bay_main.gd:4725`) is a dummy no-op (`"Lantern swing"`) with no actual light.
  - All 51 `KitCatalog` pieces across 6 pages are exposed at minute 1 with cryptic 2-letter codes (`3Pl 2In 2Gr`), zero `🔒` lock icons, zero category tabs, and `kp.summary` completely unused.

### 4. Mid-Game Coherence, Spatial Custody & Long-Game Gates (`P0` / `P1`)
- **The Loaded-Aircraft Claim Trap (`frontier_content.gd:996`, `lanternmouth_controller.gd:1109, 1219`, `bay_outposts.gd:282`):** Remote building teaches players to pack materials into their Seaplane via `[L]`. Yet claiming an Outpost, Frontier Island, or Lanternmouth Bay (`3 Pl, 2 Ft, 2 Br`) and relighting Watchfire Beacon (`1 Sc, 1 Fuel`) **only check `save.resources` back at First Light** — punishing players who physically flew the materials out in their aircraft hold!
- **Global Remote Vessel Drain Bug (`bay_power.gd:318`, `bay_industry.gd:226-272`):** Remote Diesel Generators and Biofuel Stills pull/push `fuel_drums` and `fish_baskets` from `vehicle_cargo` **without checking `BayEngineering.is_vehicle_at_site()`**, teleporting stock from a Skiff parked 5 km away.
- **Lost Aero-Grappled Wreck Pods on Save/Reload (`bay_main.gd:203`):** `craft_slung_crates` is not persisted across save/reload.
- **Outright False Blueprint Prompt (`bay_builder.gd:940, 978`):** Every locked piece reports `"Buy Blueprint from Visiting Seaplane [T]"`, even though 5 of 7 blueprints are sold exclusively at Barnacle Jack's (`Warehouse 18s`), Wren's (`Hangar 20s`), Port Orlov (`Market 22s`), Blackwater (`Outpost Mast 20s`), and Kiln Bay (`Sky Mast 24s`).
- **Dead Paid Blueprints (`neighbour_hubs.gd:142, 153`):** Far Lantern (`bp_covered_pier`, `18s`) and Bellwater (`bp_cliff_lift`, `20s`) charge scrip for pieces already unlocked at minute 0.
- **Workbench vs `MA-3` Industry & `MA-2` Crane Penalty:** Manual `Workbench` crafts Planks/Rope/Brass in `0.0 s` with zero power/wear while `MA-3` `Sawmill`/`Ropeworks` require power networks, time, and maintenance for barely higher yield; connecting an `MA-2` windmill to a `BayLogistics` crane causes `0.0×` hard-halts in calm wind while unpowered pylons run at `1.0×` forever.
- **Hidden Long-Game Gates:**
  - HUD jumps `Tier 3 · Trading Port` → `Tier 5 · Sky Harbour` (missing Tier 4 explanation and missing next-tier checklist).
  - `LanternmouthHarbourDesk` (`lanternmouth_controller.gd:1176, 1394`) spawns on claim with an `[F] TRADE` sign that silently ignores `[F]` until `inner_bay` anchor (4 m away) is surveyed, and `LanternmouthDeskPanel` hides Stage `1..3` requirements.
  - `TimetablePanel [J]` `[3] Decline` says *"Zero Penalty"* while silently blocking Harbour Festival & `frontier_unlocked`; `compact_owner` can be selected after owning 2+ hulls; `BaySkyHarbour.cycle_berth()` silently skips `kiln_crown` without explaining the Kiln Crown Lift prerequisite.

### 5. UI Clutter, Keybind Bugs & Visual "Dev/AI Slop" Tells (`P0` / `P1` / `P2`)
- **Alphabet-Soup Modals & Broken Keybinds:** 12+ disconnected modal keys (`B, T, J, G, K, L, M, F1, R, Z, N, H`); `KEY_H` hardcoded at `bay_main.gd:2499` ignoring `control_settings.key_for("carrier_helm")`; dead `KEY_I` (`"Aerial Rigging View"`) shown in `[F1]`; unrestricted `KEY_F9` Dev Studio live on player saves; `[L]` Cargo panel refuses to open away from First Light Pier.
- **Action Pill Bugs (`lb5-02`, `lb4-02`, `04_fm4`):** `[J] Timetable & Civic` permanently injected into physical `action_tray` even on wild beaches 5 km from home (`bay_main.gd:6453`), stealing 210 px and truncating `[F]` prompts into `...`; duplicate `[K]  Sky Harbour Mast [K]` double-tags (`bay_main.gd:6426, 6440`); raw `(quarry_foundry)` / `(timber_fishery)` enum IDs in `LanternmouthDeskPanel`; `"s"` used ambiguously for both **seconds** and **scrip**.
- **2D Map Hairball & Sliced HUD (`04_fm4`, `bay_map_panel.gd:23`):** `WORLD_SPAN = 6000.0` piles 11+ inner-bay labels atop one another with no Inner/Full zoom toggle, and 7 of 10 modals omit backdrop scrims & `set_board_open(true)`.
- **Visual "Slop" Tells Confirmed in Screenshots:**
  1. **Pitch-Black `#000000` Frontier Terrain Void (`01_fm4`, `kiln_rock.gdshader:137-162`, `procgen_frontier.gd:70`):** Dead `"base_tint"` uniform + `0.06^2.2 = 0.002` wet-rock gamma crush turns Caldera shoals beneath bright wooden buildings pure black.
  2. **3D `Label3D` Text Soup (`ma7-02`, `01_fm4`, `lb5-04`):** `BayPower` + `BayIndustry` stack **two** 2-line billboards on every machine with infinite draw range, creating 10+ colliding text clouds across harbours.
  3. **Cableless Floating Cubes (`01_fm4`, `frontier_content.gd:742-751`):** Caldera aerial crates lerp across mid-air with **no rope/cable mesh** connecting the spans.
  4. **Programmer-Art Primitives:** Neon-cyan `BoxMesh` cubes on `BayIndustry` racks (`bay_industry.gd:873`), grey CSG `BoxMesh` beach slabs (`first_light_bay.gd:701`), 8×4 `SphereMesh` cotton-ball trees (`first_light_bay.gd:1101`), and faceted 24×14 stretched-sphere `CSS Sovereign Dawn` hull & slab tailfins (`leviathan_view.gd:89-112`).
  5. **Geometric Circle-and-Arc Stick Smiley Portraits (`lb5-02`, `lb4-02`, `radio_card.gd:347-436`):** Flat MS-Paint smiley faces clashing with forged brass `UiCraft` plates.

---

## Part II — Executable Mega Sprint Package (`MP-1` → `MP-6`)

> **Non-Negotiable Regression Guardrails (Preserving All 65 Existing Suites):**
> - Never reorder or shrink `KitCatalog.all_pieces()` (`0..50`) or break `KEY_B -> KEY_TAB -> KEY_1..0` slot indices.
> - Never add `requires_blueprint: true` to `covered_pier`, `cliff_cargo_lift`, or `MA-1..MA-5` pieces.
> - Keep direct frame-1 gameplay boot on `bay_main.tscn` (`Slot 1 = user://slipway-bay-v1.json`); bypass `slipway-profile-v1.json` whenever `no_save == true` or `save_path != BaySave.DEFAULT_PATH`; never overwrite a `"rejected"` save file without explicit user click.
> - Keep `"Beach salvage"` in fresh `coach_label.text`, `"W/S Walk"` in on-foot `control_hint.text`, `instruments_panel` bottom-right bounds (`bp_rect.end.x < inst_rect.position.x - 4.0`) + `speed_value`/`alt_value` refs, and `_build_buttons[0..9]` / `_build_status_lbl` refs.

### Sprint `MP-1` · Pause Menu, Multi-Slot Harbour Logbooks, Corrupt-Save Recovery & Zero-Leak Reload Safety
- **Scope:**
  - Fix `kiln_bay.gd:24` `Node3D` leak, `BayFleet.load_craft_model` orphan root, `_exit_tree()` Callable cycles, and add `BayMain.clear_engine_exit_caches()` (`0` `ObjectDB` leaks under `--verbose`!).
  - Cache `LagoonAudio` synthesized `PackedByteArray` PCM buffers in value-only `static var _pcm_cache` for instant `< 250 ms` live reloads.
  - Fix reload state resets (`save_blocked`, `_away_from_home`, `lanternmouth._away_from_lm`, `BayEngineering.clear_dynamic_sites()`, `FirstLightBay.extra_surfaces/sockets`).
  - Build forged brass `PauseMenuPanel` (`game/bay/pause_menu_panel.gd`) on `Esc`: audio ducking while paused, Quick Company Hub Launcher, Manual Save with timestamp toast, 3 Logbook Slots (`user://slipway-bay-v1.json`, `slot2`, `slot3`) with rich metadata cards & live hot-swap `BayMain` reload, New Harbour (with confirmation + auto `.pre-newgame` backup), Timestamped Snapshots (`user://backups/` Create & Restore), Save & Quit, and persistent `SAVE BLOCKED` HUD banner + 2-step `Archive Corrupt File & Enable Saving` recovery.
- **Verification:** `tests/mp1_pause_save_slots_leak_test.gd` (headless `--verbose` `0` `ObjectDB` leaks + native `1280×720` High & Low captures) + `bay_boot_test` & `lb5` regressions + Independent Audit `GO`.

### Sprint `MP-2` · Engine, CPU, GPU & Physics Optimization Pass
- **Scope:**
  - Fix 8× duplicate `Archipelago._ready()` world build (`archipelago.gd`, subclasses, `terrain_stamp_manager.gd` -> `-392` duplicate meshes & `-392` duplicate trimeshes).
  - Add `BayBuilder.topology_revision` & O(1) `_piece_by_id` lookup; eliminate 60 Hz `BayVisitors` A* storms on stationary crew & unchanged nav graphs; gate `_sync_frontier_visibility()` on actual stream/topology events; O(1) `BayEngineering.sync_frontier_sites` cache; cache `BayPower` socket graph & rotor `Node3D` pointers across `BayPower`/`BayFreight`/`BaySkycars`/`BayIndustry`; skip static/distant `BayLogistics` catenary matrix rebuilds.
  - Batch 108 clouds, Skycar span cables, Funicular sleepers & Build socket rings via `MultiMeshInstance3D` / merged `ArrayMesh`; add `NprPipeline` `instance_id` fast-path, `KitVisuals` template fast-path & `BayFleet` craft template cache; add `OmniLight3D` `distance_fade_enabled`, `FrontierContent` POI visibility ranges, and dirty-checked `CockpitHud` `_draw()` / 5 Hz modal sync.
- **Verification:** `tests/mp2_performance_optimization_test.gd` + uncapped RTX 3060 `1280×720` High & Low `bay_benchmark.gd` before/after comparison + `shore_traversal_and_clipping_test`, `flight_test`, `sprint03`, `ma2..ma7`, `fm4`, `lb1..lb5` green + Independent Audit `GO`.

### Sprint `MP-3` · First 10 Minutes Onboarding, Unified Spatial Custody & Progression Explicitness
- **Scope:**
  - Ashore Satchel & Compass face inside `instruments_panel` on foot (showing Wood, Scrap, Brass, Planks, Rope, Fittings, Fuel, Spools & Hold summary while preserving rect & node refs); fixed Workbench-first opening radio; persistent `coach_panel` stacked above `action_tray` with `Wood X/7 · Scrap Y/4` counter and continuous **Tier 0 → Tier 5 → Festival → Frontier → Lanternmouth** milestone guidance; fixed `"Copper Salvage Crate"` (`+1 Brass, +1 Scrap` + drop-off hint); saved `craft_slung_crates` across `_save_now()`; Tier-0 hide on `LOADING EDGE [L]` pier signs; real warm handheld `OmniLight3D` on `[3] Lantern`.
  - Unified expedition custody (`debit_expedition_cost` drawing from **Nearby Active Craft/Skiff Hold -> Local Staging Rack -> Home Warehouse**) across `BayOutposts`, `FrontierContent.claim_island`, and `LanternmouthController` Watchfire Beacon; `BayEngineering.is_vehicle_at_site` proximity check on remote Diesel Engines & Biofuel Stills; auto-chart `inner_bay` on Lanternmouth claim so Harbour Desk `[F]` works immediately + explicit Stage `1..3` checklist in `LanternmouthDeskPanel`.
  - True vendor & price lookup `KitCatalog.blueprint_source_label()` replacing false `"Buy Blueprint from Visiting Seaplane [T]"`; real passive Engineering Charter bonuses for `bp_covered_pier` & `bp_cliff_lift`; improved `MA-3` `Sawmill`/`Ropeworks` yield advantage over manual `Workbench`; graceful `0.55×` calm-wind counterweight creep + `1.65×` powered boost on `MA-2`-connected `BayLogistics` cranes; explicit `TimetablePanel [J]` decline/ambition guards & `BaySkyHarbour` Kiln Crown Lift hint; explicit Tier 0–5 Harbour Milestone Checklist (`Tier 4 · Industrial Port` / `Tier 5 · Sky Harbour` clarity).
- **Verification:** `tests/mp3_onboarding_custody_progression_test.gd` + `first_trader_test` (all 4 campaign modes!), `salvage_workbench_test`, `ma2`, `ma3`, `sprint08`, `sprint09`, `fm1..fm4`, `lb2..lb5` green + `1280×720` High & Low captures + Independent Audit `GO`.

### Sprint `MP-4` · Unified UI Navigation, Build Bar Inspector, Anywhere Cargo Ledger & Zoomable Chart
- **Scope:**
  - Clickable top-right **Company Command Ribbon** (`Menu, Chart, Harbour, Civic, Fleet, Sky, Cargo, Build`) with lock tooltips; clean physical-only `action_tray` (`[J]` removed from wild beaches, `[K] ... [K]` double-tag fixed, `2.2×` primary pill width priority eliminating `...` truncation); shared dark backdrop scrim + `set_board_open` across all modals; compact default Top-Left Captain's Plaque (`Shift 3 · Meals 0 · Fish 2`, collapsible `[~]` engineering details, unambiguous `scrip` vs `s` seconds, raw `(quarry_foundry)` enum leaks removed).
  - Control fixes: `control_settings.key_for("carrier_helm")` for `H`, dead `KEY_I` removed, `T/J/G/K/L/R/Z/N` bound in `ControlSettings`, raw-keyboard `F9` Dev Studio gated on `--dev`/`--studio`.
  - Upgraded **Build Mode Panel** (Category tabs, `< Page >` buttons, `Shift+Tab`, `🔒` vs affordable styling, 1-line `kp.summary` + vendor + stock-pool inspector); **Anywhere `[L]` 3-Column Cargo & Custody Ledger** (`First Light Warehouse | Local Staging Rack | Vessel Holds`); **Zoomable `[M]` Archipelago Chart** (`Inner 2.2 km` vs `Full Frontier 6.0 km` + wheel zoom, de-collided labels, Far Lantern/Bellwater pins, clickable `? Uncharted Headlands` pin).
- **Verification:** `tests/mp4_ui_navigation_build_map_test.gd` + `build_camera_and_snap_test`, `kit_build_test`, `roadmap_systems_r11_test`, `deep_author_studio_test` + `1280×720` High & Low captures + Independent Audit `GO`.

### Sprint `MP-5` · Anti-Slop Visual Craft Pass (Terrain Shader Fix, 3D Label Declutter, Handcrafted GLBs & Painted Portraits)
- **Scope:**
  - Fix `#000000` Frontier terrain shader crush (`kiln_rock.gdshader` `base_tint` uniform + warm volcanic wet-rock floor & ambient clamp).
  - Merge double `BayPower` + `BayIndustry` billboards into one concise proximity-faded badge (`visibility_range_end = 26.0`, full detail in `16 m` look-cone or Build Mode) and apply clean `visibility_range_end` self-fade across all 70+ world `Label3D`s.
  - Add sagging steel catenary cables + pulley hangers to Frontier Caldera aerial ropeway crates (`frontier_content.gd:742`); swap neon-cyan `BoxMesh` cubes on `BayIndustry` output racks for wooden crate / ingot / plank prop meshes.
  - Export & wire scripted Blender GLBs (`art/mega-polish/build_mp5_props.py`, logged in `docs/ASSET_LICENCES.md`) for First Light **Timber-Framed Coastal Sleeper Steps**, **Painterly Stylized Tree Clusters**, and **32-Ribbed `CSS Sovereign Dawn` Dirigible Hull & Tapered Fabric Tailfins**.
  - Generate a Studio Ghibli-inspired **Painted Maritime Character Portrait Atlas** (`image-generator`, logged in `docs/ASSET_LICENCES.md`) and wire `RadioCard` portraits replacing geometric circle-and-arc stick smileys.
- **Verification:** `tests/mp5_visual_antislop_craft_test.gd` + `npr_pipeline_test`, `g3_bay_showcase_test`, `fm4`, `ma7`, `lb5` + `1280×720` High & Low before/after captures + Independent Audit `GO`.

### Sprint `MP-6` · Civilian career integration and release verification

- Replay onboarding, pause and multiple logbooks, custody and blueprints, the Cargo Ledger and zoomable Chart, a Caldera Frontier claim, and Lanternmouth through Stage 3 and a cold reload. Use the same disposable career across the journey. Identify fixture setup separately from earned progression.
- Run all 71 repository suites using isolated saves and run uncapped High and Low benchmarks on the RTX 3060. Record failures, skips, leak diagnostics and any unavailable evidence in the campaign ledger.
- Open a new pull request against `main` after PR #45. Record independent review, migration acceptance and human UAT separately from automated and native checks.

---

## Part III — Completion & Audit Status (2 January 2027)

- **`MP-1` through `MP-6`:** **COMPLETE** on `main` (`ba7c2bd`, PRs #44, #45, #46), independently audited **`VERDICT: GO` (`0` P0/P1/P2)**, with `71/71` baseline suites green + `tests/uat_twin_hangar_blueprint_ux_test.gd` (`72/72` suites total).
- **Live UAT Follow-Up (`fix/uat-hangar-blueprint-ux-and-mp6-audit`, PR #47):** Added 1-click `★ Twin Hangar` (Tier 0–5 milestone quick-select) & `[Tab] ▶` on Frame 1 of `[B]` Build Mode, unified `"Twin Hangar"` naming across `Docks [0]`, `Harbour [7]`, Wren's `[3]`, and Port Orlov `[3]`, added `🔨Fleet` / `🔨Sky` blueprint-ready Company Ribbon actions, turned `[T]` Visitor Board row `[4]` into a live regional blueprint guide + Compass pin once Tavern/Bunkhouse are owned, enabled `[F]` Wren's Grotto / Kiln Crown trade access across Pier, outer lantern lane, and Crown Strips without encroaching on `MA-1..MA-6` remote engineering sites, and clamped `RadioCard` chapter headers cleanly inside `1280×720` (**Round 2 Independent Audit `GO`**).
