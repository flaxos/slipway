# Slipway & Spire — Lanternmouth Bay (Frontier Harbour Expansion)

**Direction & Status (30 December 2026 — Sprints `LB-1`–`LB-5` COMPLETE, PR #43, `65/65` suites green):** Stacked cleanly atop the completed **Frontier Mechanical Expansion** (`feat/frontier-mechanical-expansion`, `59b6b3f`, PR #42 — Sprints `FM-1`–`FM-4`, `60/60` suites green) and **Mechanical Archipelago** (`5277c6c`, PR #41 — `MA-1`–`MA-7`). Integrates **Lanternmouth Bay** as Slipway & Spire's first major handcrafted, relief-derived, player-developable Frontier industrial harbour — NOT another generic procedural island.

> **Core Anti-Demo & Provenance Rules:**
> 1. **Zero competing abstractions:** Lanternmouth Bay plugs directly into the existing `ProcgenFrontier`, `FrontierContent`, `BayEngineering`, `BayBuilder`, `BayPower`, `BayIndustry`, `BayLogistics`, `BayFreight`, `BaySkycars`, `BayNavGraph`, `BayVisitors`, `BaySkyHarbour`, `BayRaids`, `BayAmbience`, `BayMapPanel`, `PilotWalk`, `ShoreContact`, and `BaySave` pipelines.
> 2. **Strict fictional naming:** All player-facing names, charts, compass pins, signs, radio cards, jobs, IDs, and lore use **Lanternmouth Bay** and original fictional place names. Real-world DEM/relief origin is recorded exclusively in [ASSET_LICENCES.md](ASSET_LICENCES.md).
> 3. **Source prototype untouched:** The external read-only coastal relief source files (recorded in [ASSET_LICENCES.md](ASSET_LICENCES.md)) are read-only inputs and must never be modified.

---

## 1. Geography, Fixed World Address & Fictional Place Naming Map

Lanternmouth Bay sits **due west of First Light Bay** at fixed Frontier chunk **`chunk_-6_1`** centered at **`Vector3(-5400.0, 0.0, 900.0)`** (`r = 5,474.5 m >= FRONTIER_MIN_R 4,750 m`; `5,088 m` due west of First Light Bay `(-320, 0, 620)` at bearing `267°`; completely clear of Deadman's Arch by `2,790 m` and Blackwater Cave by `4,850 m`, with open non-frontier sea immediately east in `chunk_-5_1` and `chunk_-5_0`, and visible inside the western chart margin of `[M]` Map `WORLD_SPAN = 6,000 m`).

- **Surveyed Relief Footprint:** `493 × 501` float32 heightfield (`surface.bin`, `STEP = 1.8 m` -> `885.6 × 900.0 m`, local sea level `Y = 0.0`, highest sandstone headland crest `46.59 m`).
- **Open Eastern Entrance (*The Lantern Narrows*):** Faces First Light Bay directly (`EasternApproach` local `(538, 87, -47)` -> world `(-4862, 87, 853)`; deep `-5.0 m` entrance channel `Harbour` local `(274, 0.9, -47)` -> world `(-5126, 0.9, 853)`).

| Player-Facing Fictional Name | Zone / Role | Local Coords (`m`) | World Coords (`m`) | Key Gameplay & Engineering Purpose |
|---|---|---|---|---|
| **Lanternmouth Bay** | Overall Frontier Harbour (`chunk_-6_1`) | `(0, 0, 0)` | `(-5400, 0, 900)` | Handcrafted relief-derived western Frontier harbour (wild initial state with traces of prior habitation). |
| **The Lantern Narrows** | Open Eastern Entrance Channel | `(274.0, 0.9, -47.0)` | `(-5126.0, 0.9, 853.0)` | Wide deep-water (`-5.0 m`) seaplane splashdown & skiff/barge channel entering the sheltered bay. |
| **Watchfire Head** | North Entrance Headland Beacon | `(268.2, 27.90, -145.8)` | `(-5131.8, 27.90, 754.2)` | Ancient weathered sandstone beacon tower ruin overlooking the northern jaw; relightable during early survey. |
| **Redstone Point** | South Entrance Headland Spire | `(171.0, 20.26, 160.2)` | `(-5229.0, 20.26, 1060.2)` | Towering southern sandstone cliff headland framing the mouth & harbour approach. |
| **Lantern Basin** (`inner_bay`) | Sheltered Mainland Inner Harbour & Wharf Shore | `(81.0, 1.15, -124.2)` (shore) / `(76.0, 0.9, -102.0)` (water) | `(-5319.0, 1.15, 775.8)` | Primary mainland-connected sheltered dock, Staging Rack, wharves, workshops, warehouses, shipyard, tavern & tangent `CSS Sovereign Dawn` berth. |
| **Galewatch Strand** | North Beach Approach (1 of 3) | `(-109.8, 1.14, -388.8)` | `(-5509.8, 1.14, 511.2)` | Northern sandy beach approach (`[E]` step ashore / wade / swim / reboard), derelict survey cairn & early salvage. |
| **Galewatch Ridge** (`north_cliffs`) | North Cliffs High Plateau | `(-14.4, 33.81, -345.6)` | `(-5414.4, 33.81, 554.4)` | Exposed `33.8–46.6 m` sandstone ridge (`+25%` wind power), elevated mooring platforms & high ridge footpaths. |
| **Saltcreek Strand** | West Beach Approach (2 of 3) | `(-394.2, 1.34, -207.0)` | `(-5794.2, 1.34, 693.0)` | Wild western beach landing & weathered sea-cave salvage cove. |
| **Ochre Escarpment** (`west_quarry`) | West Sandstone Quarry & Inner Rim | `(-55.8, 25.17, -84.6)` (rim) / `(-221.4, 29.54, -66.6)` (upper) | `(-5455.8, 25.17, 815.4)` | Finite Sandstone / Ochre Quarry deposit (`168 m` span, `24 m` drop straight to Lantern Basin for Funicular + Heavy Cableway + Skycar!). |
| **Cedarstrand Cove** (`south_beaches`) | South Beach Approach (3 of 3) & Timber Terrace | `(-111.6, 1.37, 388.8)` (beach) / `(-142.2, 12.59, 302.4)` (terrace) | `(-5511.6, 1.37, 1288.8)` | Southern sandy beach approach, coastal gum timber & fishing settlement terrace; SE sheltered cove at `(70.2, 3.35, 207.0)`. |

---

## 2. Additive Save Schema (`slipway-bay` v1 `bay.lanternmouth_state`) & Migration Rules

All Lanternmouth Bay state lives in a strictly validated, **optional additive** block `bay.lanternmouth_state` inside `user://slipway-bay-v1.json` (`format = "slipway-bay"`, `version = 1`). Legacy v1 saves from Phases I–IV (`0d2bf7a`), `MA-7` (`5277c6c`), and `FM-4` (`59b6b3f`) omit `lanternmouth_state` and load losslessly with the undiscovered wild default.

| Field | Type | Default | Validation & Conservation Invariants |
|---|---|---|---|
| `discovered` | `bool` | `false` | Persistent fog-of-discovery flag; flips `true` on entering Lanternmouth survey radius (`<= 485 m`, `y < 240 m`), survives cold reload. |
| `charted_clock` | `float` | `0.0` | Finite `>= 0.0` and `<= clock + 0.1`; `0.0` when `not discovered`. |
| `beacon_lit` | `bool` | `false` | Watchfire Head entrance beacon relit (`false` if `not discovered`, strictly paired with `relight_watchfire` job). |
| `surveyed_anchors` | `Array[String]` | `[]` | Unique whitelisted subset of `["inner_bay", "north_cliffs", "west_quarry", "south_beaches"]`; must be empty if `not discovered`. |
| `beaches_charted` | `Array[String]` | `[]` | Unique whitelisted subset of `["galewatch_strand", "saltcreek_strand", "cedarstrand_cove"]`; must be empty if `not discovered` and complete before `chart_three_beaches`. |
| `salvage_claimed` | `Array[String]` | `[]` | Unique whitelisted subset of `["narrows_buoy", "galewatch_wreck", "saltcreek_crate", "cedarstrand_timber"]`; prevents duplicate salvage. |
| `early_jobs_done` | `Array[String]` | `[]` | Unique whitelisted subset of `["survey_headlands", "relight_watchfire", "chart_three_beaches", "charter_first_shipment"]`; prevents duplicate job payouts (`trade_receipts` reconciled under whitelisted `hub_id = "lanternmouth"`; `charter_first_shipment` settles `+42s` once on the first export after the return-voyage charter realizes). |
| `zones` | `Dictionary` | 4 zone entries | Keys strictly `["inner_bay", "north_cliffs", "west_quarry", "south_beaches"]`, each `{commissioned: bool, exports: int (0..99999), stage: int (0..3)}`. |
| `harbour_charter_path` | `String` | `"undecided"` | Return-voyage civic/industrial decision (`"undecided" \| "quarry_foundry" \| "timber_fishery"`); `"undecided"` when unclaimed; materially alters active buildings, resident routines, demand/supply multipliers, and dock silhouettes once `visits_completed > charter_chosen_visit`. |
| `charter_chosen_visit` | `int` | `0` | Snapshot of `visits_completed` when `harbour_charter_path` was signed (`0 <= charter_chosen_visit <= visits_completed`; strictly `0` while `"undecided"`), gating realization until the player departs `> 1,800 m` and returns. |
| `visits_completed` | `int` | `0` | Bounded `0..99999`; increments when player departs `> 1,800 m` and returns to Lanternmouth (`> charter_chosen_visit` triggers return-voyage charter realization). |
| `quarry_stock_exported` | `int` | `0` | Bounded `0..99999`; tracks real exported stone/ore lots shipped out to the Archipelago. |
| `zone_deposits_spent` | `Dictionary` | `{timber: 0, fish: 0}` | Optional additive per-shift charge counters (`0..16` each) for South Beaches finite timber & fishery deposits; cross-field validated `== 0` whenever `chunk_-6_1` is unclaimed in `frontier_claims`, reset on shift rollover. |
| `shift_trade_counts` | `Dictionary` | `{}` | Per-shift fulfilled trade desk order counts (whitelisted `TRADE_ORDERS` keys, bounded `0..12`, strictly empty while unclaimed), reset cleanly on shift rollover. |

- **Additional `BaySave` Whitelist Seam:** Whitelist `"lanternmouth"` in `trade_receipts` `hub_id` (`bay_save.gd:807`) and `vehicle_cargo` `origin`/`inbound_hub` (`bay_save.gd:433, 470-475`), keeping strict `scrip <= trade_income` and `comp_gross + rcpt_sum <= trade_income` conservation intact.
- **No `frontier_state` duplication:** When claimed via Frontier progression, Lanternmouth registers as `chunk_-6_1` in `frontier_claims` and `frontier_state.settlements["chunk_-6_1"]`, reusing the exact `FM-1..FM-3` growth, staging rack (`"frontier:chunk_-6_1"`), Sky-Harbour berth, and Corsair raid validation with `match_radius = 460.0` / chunk-equality matching.

---

## 3. Blender Multi-LOD Art & Collision Pipeline

The raw isolated relief mesh (`435,524` tris, `50.2 MB`) is too heavy for streaming when `ProcgenFrontier` visits adjacent `chunk_-6_0` (`LOAD_RING = 1`). Therefore `LB-1` introduces a clean scripted Blender pipeline (`art/lanternmouth/build_lanternmouth.py` + `art/lanternmouth/build_lanternmouth_props.py`, logged in [ASSET_LICENCES.md](ASSET_LICENCES.md)):

1. **Exact Heightfield Parity:** Copies `surface.bin` (`493 × 501` float32, `STEP = 1.8 m`, `987 KB`) to `game/lanternmouth/surface.bin` so static analytical `LanternmouthTerrain.floor_at(world_pos)` and `normal_at(world_pos)` match the isolated prototype to `0.00 m`.
2. **Multi-LOD Relief Meshes (`game/lanternmouth/lanternmouth_lod{0,1,2}.glb` + `lanternmouth_foliage.glb`):**
   - **LOD0 (Near `< 860 m`):** Cleanly decimated/sculpted sandstone terrain (`115,559` tris) preserving all 3 beach approaches, sharp coastal cliffs, inner sheltered basin, and vertex colors (`Coast` layer) + enhanced `lanternmouth_cliff.gdshader` (multi-band ochre/honey/ironstone sandstone strata, `dFdx`/`dFdy` geometric steepness, crevice AO, wet tideline sheen, shimmering beach sand, animated coastal surf foam collar, clifftop heath/gum moss, full `SkyClock` dusk/dawn/fog + Compatibility `--low` parity).
   - **LOD1 (Mid `860..2,100 m`):** `22,092` tris silhouette-preserving headland mesh.
   - **LOD2 (Far `2,100..5,400 m`):** `5,438` tris distant sandstone landmark silhouette visible on approach from First Light & Deadman's Arch.
   - **Collision Shape:** Dedicated `HeightMapShape3D` (directly from `surface.bin` at `1.8 m` grid, O(1) memory & instant `< 2 ms` stream load — ZERO `50 MB` trimesh stall on `chunk_-6_0`!) on Slipway terrain layer `1 << 5` (`ShoreContact.TERRAIN`), verified `< 0.03 m` vertical parity against `floor_at` across all 3 beaches, cliffs, and inner basin!
   - **Reusable Handcrafted Props (`art/lanternmouth/build_lanternmouth_props.py` -> `game/assets/props/`):**
     - `lb_watchfire_beacon.glb` (weathered sandstone lighthouse ruin with brass lantern cage & `Rotor_BeaconLens` — dark initially, warm sweeping beam once relit!).
     - `lb_derelict_jetty_cairn.glb` (weathered broken timber pilings, mooring ring & salt-bleached stone survey cairn marking early habitation traces).
     - `lb_sandstone_quarry_derrick.glb` (ochre quarry gantry derrick with `Rotor_BoomSheave` & stone blocks for Ochre Escarpment).
     - `lb_coastal_gum_cluster.glb` (wind-bent coastal eucalyptus & sandstone talus boulder cluster with baked vertex colors & normalized UVs for NPR compatibility).
     - `lb_harbour_shipyard_slip.glb` (weathered timber drydock slipway cradle & crane gantry for Inner Bay Stage 2–3 development).

---

## 4. Executable 5-Sprint Roadmap (`LB-1` → `LB-5`)

### Sprint `LB-1` · Terrain, Scale & Visual Identity — COMPLETE (Round 2 Audit GO)
- **Prerequisite:** `FM-4` (`59b6b3f`, PR #42).
- **Deliverables:**
  - Scripted Blender multi-LOD export (`art/lanternmouth/build_lanternmouth.py`, `art/lanternmouth/build_lanternmouth_props.py`), `game/lanternmouth/surface.bin`, `lanternmouth_lod{0,1,2}.glb`, `lanternmouth_foliage.glb`, `lb_watchfire_beacon.glb`, `lb_derelict_jetty_cairn.glb`, `lb_coastal_gum_cluster.glb` logged in `docs/ASSET_LICENCES.md`.
  - `game/lanternmouth/lanternmouth_terrain.gd` (static `floor_at`, `normal_at`, `zone_at`, `step_ashore_spot`, `is_in_lanternmouth`, multi-LOD `Node3D` scene with instant `HeightMapShape3D` collision on layer `1 << 5`, wild prior-habitation traces at Watchfire Head & 3 beaches, full `SkyClock` day/dusk/night & weather integration).
  - `game/lanternmouth/lanternmouth_cliff.gdshader` (enhanced sandstone strata, wet tideline, coastal surf foam collar, Forward+ High & Compatibility `--low` parity).
  - Full `BayMain`, `PilotWalk`, `ShoreContact` wiring: `_walk_floor_query` (`-1000.0` sentinel + walkable slope clamp), `_beach_wade_floor`, `_surface_name_at`, `[E]` disembark/board on all 3 beaches & Inner Bay shore, zero headland clipping / floating terrain / invisible walls.
- **Test Gate (`tests/lb1_lanternmouth_terrain_scale_test.gd`):** Heightfield vs physics raycast parity (`< 0.03 m`) across all 3 beaches + cliffs + Inner Bay, swim -> wade -> walk -> climb-slope-block -> reboard loop on North/West/South beaches, seaplane splashdown & open eastern entrance flight clearance (`0` false contacts), day/dusk/night & squall shader checks, RTX 3060 High & Low GPU benchmark (`< 8.3 ms`), unmodified `1280×720` cockpit/walking/clifftop/dusk captures (visually compared with source prototype layout), `procgen_frontier_test` & `shore_traversal_and_clipping_test` green, Independent Audit `GO`.

### Sprint `LB-2` · Discovery & Travel — COMPLETE (Round 2 Audit GO)
- **Prerequisite:** `LB-1`.
- **Deliverables:**
  - Register `chunk_-6_1` as fixed handcrafted Lanternmouth Bay inside `ProcgenFrontier.describe_chunk` / `_load_chunk` / `crown_surface`, zero duplicate islands, zero procedural overlaps, open eastern sea corridor preserved, fast chunk streaming.
  - Persistent `lanternmouth_state` fog-of-discovery in `BaySave` (`slipway-bay` v1 additive schema, lossless migration for Phase IV/`MA-7`/`FM-4` saves, corrupt rejection).
  - `[M]` Archipelago Map icon, surveyed zone pins, relief mini-preview & compass target (hidden behind fog-of-discovery until charted; persistent even when unloaded > 5 km away); `CockpitHud` region header (`UNCHARTED WESTERN HEADLANDS` -> `LANTERNMOUTH BAY · <ZONE>`).
  - Early exploration & survey jobs accessible before full harbour claiming: **Survey the Headlands** (chart Lanternmouth from the air), **Relight Watchfire Beacon** (climb/land at Watchfire Head and light the sweeping beacon with local/hauled scrap+fuel), **Chart the Three Beaches & Coastal Salvage** (visit Galewatch Strand, Saltcreek Strand, Cedarstrand Cove, salvage finite derelict crates, reconciled `trade_receipts` under `hub_id = "lanternmouth"`).
- **Test Gate (`tests/lb2_lanternmouth_discovery_travel_test.gd`):** Seamless flight from First Light Bay west across the Storm Wall into The Lantern Narrows (`0` contacts), pre-discovery fog -> live discovery event -> persistent `[M]` Map icon & compass pin across cold reload + chunk eviction/re-entry, all 3 early survey/salvage jobs with non-duplicate payouts & conservation, legacy Phase IV/`MA-7`/`FM-4` save migrations & malformed `lanternmouth_state` rejections, High & Low `1280×720` captures, Audit `GO`.

### Sprint `LB-3` · Establish the Harbour — COMPLETE (Round 2 Audit GO)
- **Prerequisite:** `LB-2`.
- **Deliverables:**
  - Claim Lanternmouth Bay via existing Frontier progression (`frontier_unlocked == true`, `[F]` at Lantern Basin, registering `"frontier:chunk_-6_1"` in `BayEngineering` with `site_radius = 460.0` covering all 4 zones and multi-point beach/wharf unloading).
  - Wire `BayEngineering.walkable_floor_near`, `BayBuilder._dist_to_shore_anchor`, `BayMain.raycast_build_cursor` (`ShoreContact.TERRAIN` slope raycast!), `BayMain._built_step_ashore`, `BayPower.water_site_profile` (dry-sand refusal!), `FrontierContent.piece_matches_frontier_chunk`, and compact `BayNavGraph` zone lattices + coastal trails (avoiding `O(N²)` blowup!).
  - Survey 4 distinct zone anchors & commission physical infrastructure strictly from flown/sailed crates in local Staging Rack custody (zero teleporting, zero free money):
    - **Inner Bay (*Lantern Basin*):** Sheltered timber dock, repair workbench shelter, warehouses, shipyard slip (`lb_harbour_shipyard_slip.glb`) & tangent open-sea `CSS Sovereign Dawn` mooring mast.
    - **North Cliffs (*Galewatch Ridge*):** `+25%` wind power mills, elevated mooring platform & ridge paths.
    - **West Quarry (*Ochre Escarpment*):** Sandstone quarry derrick (`lb_sandstone_quarry_derrick.glb`), finite quarry deposit (`remote:lanternmouth_quarry`), steep cliff funicular & heavy freight cableway down to Lantern Basin.
    - **South Beaches (*Cedarstrand Cove*):** Coastal timber & fishing landing deposits (`remote:lanternmouth_timber`, `remote:lanternmouth_fish`).
- **Test Gate (`tests/lb3_lanternmouth_harbour_establishment_test.gd`):** Progression claim gate, survey all 4 zone anchors, zero-home-teleport staging refusal -> real Albatross/Skiff cargo hauls -> build across all 4 zones with slope raycast cursor -> commission Inner Bay dock + repair shelter, North Cliffs `+25%` windmill, West Quarry Funicular + Heavy Cableway, South Beaches timber/fish landing -> dry-sand waterwheel refusal -> chunk eviction/re-entry & cold reload -> High & Low `1280×720` captures -> Audit `GO`.

### Sprint `LB-4` · A Living Industrial Settlement — COMPLETE (Round 2 Audit GO)
- **Prerequisite:** `LB-3`.
- **Deliverables:**
  - Link Lanternmouth production & Archipelago demand: Quarry stone/ore, Cedarstrand timber & fish, and Lantern Basin refined metal/fittings/cables export meaningfully to First Light, Kiln Bay, Port Orlov, and Far Lantern while importing Lanternmouth shortages (coal coke, silk, fuel drums) via real vessel manifests, AI supply routes, and `CSS Sovereign Dawn` Bulk Charters (`hub_id = "lanternmouth"` / `"sky_harbour"`).
  - Staffed/powered/supplied machinery only (halting visibly when unstaffed, unpowered, or lacking input); Wharf ↔ Ochre Escarpment / Galewatch Ridge earned **Passenger Skycars** using existing `BaySkycars` + `BayNavGraph` + Pioneer Crew exclusivity (`0` cloning/teleporting).
  - Visible settlement stages (`Stage 0` wild -> `Stage 1` Camp & Dock Lamps -> `Stage 2` Working Quarry/Timber Yard, Market Stalls & Moored Craft -> `Stage 3` Thriving Industrial Harbour with Tavern glow, Shipyard Slip, Lantern Garlands, Arriving Traders & Animated Workers).
  - **Authored Return-Voyage Consequence:** Player chooses Lanternmouth's Harbour Charter (`"quarry_foundry"` Heavy Stone & Ironworks vs `"timber_fishery"` Maritime Timber & Fishery Guild); departing `> 1,800 m` and returning materially transforms Lanternmouth's visible docks/structures, active NPC routines, market supply/demand prices, and available free-enterprise contracts alongside authored jobs.
  - Recoverable operational tradeoffs: Galewatch calm/squall power drops, quarry/foundry shortages, output rack backpressure, Corsair raid stakes & local Tier-1 repairs.
- **Test Gate (`tests/lb4_lanternmouth_living_settlement_test.gd`):** Linked archipelago export/import custody, staffed/powered/supplied machinery gating, Lanternmouth Passenger Skycar commissioning & real Pioneer commuting, Stage 0 -> Stage 3 visual & economic progression, return-voyage charter consequence verified on revisit after `> 1,800 m` departure, weather/power/shortage/raid disruption & recovery, cold reload, High & Low `1280×720` captures, Audit `GO`.

### Sprint `LB-5` · Integrated Campaign, Polish & Release — COMPLETE (Round 2 Audit GO)
- **Prerequisite:** `LB-4`.
- **Deliverables:**
  - Authoritative end-to-end campaign & comparative suite (`tests/lb5_lanternmouth_campaign_release_test.gd`):
    1. Full zero-cheat ordinary-input loop: depart First Light -> discover Lanternmouth -> splashdown & walk/swim/reboard beaches -> survey sites -> haul real materials -> establish sheltered dock -> commission machinery across all 4 zones -> export goods -> reinvest in Skycar/Airship transport -> depart & return to a thriving neighbourhood.
    2. **Two Genuinely Different Development Paths Compared Side-by-Side:** **Path A (`quarry_foundry` — Ochre Quarry Heavy Industrial Port)** vs **Path B (`timber_fishery` — Cedarstrand Timber, Fishery & Skycar Maritime Port)** across a multi-shift operating week (comparing construction cost, power profile, cargo exports, commuter/trade revenue, weather resilience, and visible harbour transformation).
    3. Full conservation of inventory & scrip, zero duplicate rewards, Pioneer worker exclusivity, cold save/reload, legacy Phase IV / `MA-7` / `FM-4` save compatibility, construction camera/snapping verification on Lanternmouth slopes, collision checks at all coastlines, High & Low preset parity, chunk streaming & RTX 3060 GPU benchmarks (`< 8.3 ms` High median in First Light AND Lanternmouth!).
    4. Full repository regression sweep (`65 / 65` suites green, `0` failures), showcase `1280×720` High & Low screenshots (cockpit approach, shoreline beach, clifftop quarry/ridge, developed thriving harbour), reconciled roadmap/ledger/`ASSET_LICENCES.md`/`START_HERE.md`, clean commits, push `feat/lanternmouth-bay`, and stacked PR against `feat/frontier-mechanical-expansion`.
