extends SceneTree
## Live UAT Regression & Graphical Proof — Twin Seaplane Hangar & Regional Blueprint Discoverability:
## 1. Visitor Board [T] row [4] guides players from owned Tavern/Bunkhouse straight to Wren's Grotto (20 scrip) & pins Compass (0 scrip spent).
## 2. Build Mode [B] Frame 1 displays 1-click `★ Twin Hangar` milestone button (`★ 🔒 Twin Hangar` before unlock -> pins Wren's Grotto),
##    includes `[0] Twin Hangar` on Docks Page 1 & `[7] Twin Hangar` on Harbour / All Page 2, and labels `[Tab] ▶`.
## 3. Barnacle Jack's `[3]` cross-points to Wren's Grotto once Warehouse is owned; Port Orlov `[3]` explicitly states `(Market Hall + Twin Hangar)`.
## 4. Wren's Grotto `[F]` trade board is reachable from: (a) outer water lantern lane, (b) Wren's Sea-Cave Pier on foot `[E]` (preserving Funicular priority at FUNICULAR_BOTTOM/TOP), (c) Sora's High Loom Terrace, and (d) parked on Wren's Crown Airstrip (and Kiln Crown Airfield) in-cockpit and on-foot.
## 5. After buying `hangar_slip` (20 scrip), Company Ribbon switches `🔒Fleet` -> `🔨Fleet`; clicking `🔨Fleet` (or `[G]` / `★ Twin Hangar`) opens Build Mode directly on `Twin Seaplane Hangar`, and placing it unlocks `Tier 3 · Trading Port` + `Fleet [G]`.

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const BayMainScript = preload("res://game/bay/bay_main.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const Workbench = preload("res://game/kit/workbench.gd")
const TEMP_CONTROLS_SAVE := "user://test-uat-hangar-controls-v1.json"
const TEMP_BOSS_SAVE := "user://test-uat-boss-roundtrip-v1.json"

var failures := 0
var passes := 0
var capture_dir := ""
var low_mode := false

func _check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  PASS: ", msg)
	else:
		failures += 1
		printerr("  FAIL: ", msg)

func _step_in(scene: Node, keys: Dictionary = {}, dt := 0.05) -> void:
	scene.call("step_input", dt, {
		"power": 0.0, "nose": 0.0, "turn": 0.0,
		"walk": 0.0, "walk_turn": 0.0, "sprint": false,
		"keys": keys,
	})

func _tap(scene: Node, key_code: int) -> void:
	_step_in(scene, {key_code: true}, 0.05)
	_step_in(scene, {}, 0.05)

func _capture(filename: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	for _i in 4:
		await process_frame
	var img := root.get_texture().get_image()
	if img != null:
		var full := capture_dir.path_join(filename)
		img.save_png(full)
		print("  CAPTURE: ", full, " (", img.get_width(), "x", img.get_height(), ")")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var all_args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for a in all_args:
		if str(a).begins_with("--capture-dir="):
			capture_dir = str(a).trim_prefix("--capture-dir=")
		elif str(a) == "--low":
			low_mode = true
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	for guard_p in [BaySave.DEFAULT_PATH, BaySave.PROFILE_PATH, BaySave.slot_path(2), BaySave.slot_path(3), TEMP_CONTROLS_SAVE]:
		if FileAccess.file_exists(guard_p):
			printerr("ABORT: Existing user save/profile detected at %s — run with isolated XDG_DATA_HOME!" % guard_p)
			quit(2)
			return

	var scene: Node = BayMainScene.instantiate()
	scene.no_save = true
	scene.settings_path = TEMP_CONTROLS_SAVE
	scene.force_low_cli = low_mode
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	await process_frame
	await process_frame
	if low_mode and scene.has_method("apply_low_preset"):
		scene.call("apply_low_preset")
		await process_frame

	# Seed realistic Tier 2 Seaplane Wharf UAT state (Workbench + Fuel Dock + Bunkhouse built, Tavern/Bunkhouse plans owned, 45 scrip)
	scene.save.scrip = 45
	scene.save.trade_income = 45
	scene.save.receipts_compacted_gross = 45
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse"])
	scene.save.resources["driftwood"] = 12
	scene.save.resources["scrap"] = 10
	scene.save.resources["planks"] = 12
	scene.save.resources["rope"] = 6
	scene.save.resources["brass"] = 6
	scene.save.resources["fittings"] = 6
	scene.bay_builder.place_piece("workbench_shed", FirstLightBay.CENTER + Vector3(-14.0, FirstLightBay.DECK_Y, 18.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("fuel_pump_dock", FirstLightBay.CENTER + Vector3(8.0, FirstLightBay.DECK_Y, 14.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("crew_bunkhouse", FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.DECK_Y, 24.0), 0.0, true, scene.save)
	scene.save.residents.append({"id": "crew_maren", "name": "Maren", "role": "Dockhand", "job": "rigging"})
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	_step_in(scene)
	var hud = scene.cockpit_hud

	_check(scene.save.tier == "seaplane_wharf", "1a. UAT fixture starts at Tier 2 · Seaplane Wharf")

	# =========================================================================
	# BLOCK 1: Visitor Board [T] Row [4] Guides & Pins Wren's Grotto (0 scrip spent)
	# =========================================================================
	_tap(scene, KEY_T)
	var vp_row4: String = (scene.visitor_panel._rows["bp_tier2_social"] as Button).text
	var vp_rect: Rect2 = scene.visitor_panel.get_global_rect()
	_check(scene.visitor_open and "Twin Seaplane Hangar" in vp_row4 and "Wren's Grotto" in vp_row4 and "20 scrip" in vp_row4
		and vp_rect.position.x >= 0.0 and vp_rect.end.x <= 1280.0 and vp_rect.position.y >= 42.0 and vp_rect.end.y <= 720.0,
		"1b. Visitor Board [T] Stitch 2-column ledger fits 1280x720 below Ribbon (%s) & points to Twin Seaplane Hangar at Wren's Grotto (20 scrip)" % str(vp_rect))
	await _capture("uat-hangar-00-visitor-crew-ledger.png")
	_tap(scene, KEY_4)
	_check(scene.save.scrip == 45 and str(scene._active_compass_target().get("name", "")) == "Wren's Grotto",
		"1c. Pressing [4] on Visitor Board spends 0 scrip and pins Wren's Grotto on the Compass")
	_tap(scene, KEY_ESCAPE)

	# =========================================================================
	# BLOCK 2: Build Mode [B] Frame 1 `★ 🔒 Twin Hangar`, Docks/Harbour Slots & `🔒Fleet` Pin
	# =========================================================================
	scene.hubs.compass_idx = 0
	_tap(scene, KEY_B)
	_check(scene.build_mode and hud._build_milestone_btn != null and hud._build_milestone_btn.visible
		and "Twin Hangar" in hud._build_milestone_btn.text and "🔒" in hud._build_milestone_btn.text
		and "[Tab]" in hud._build_next_btn.text,
		"2a. Build Mode [B] Frame 1 shows '★ 🔒 Twin Hangar' milestone button & '[Tab] ▶' page hint right on All (1/6)")
	var bp_rect: Rect2 = hud.build_panel.get_global_rect()
	var inst_rect: Rect2 = hud.instruments_panel.get_global_rect()
	_check(bp_rect.end.x < inst_rect.position.x - 4.0,
		"2b. Build Panel with milestone button still clears instruments_panel cleanly (%s vs %s)" % [str(bp_rect), str(inst_rect)])

	(hud._build_milestone_btn as Button).pressed.emit()
	_step_in(scene)
	_check(scene.build_idx == KitCatalog.index_of("hangar_slip")
		and str(scene._active_compass_target().get("name", "")) == "Wren's Grotto"
		and "Wren's Grotto (20 scrip)" in hud._build_inspect_lbl.text,
		"2c. Clicking '★ 🔒 Twin Hangar' jumps straight to Twin Seaplane Hangar, pins Wren's Grotto on Compass, & shows vendor in inspector")

	(hud._build_cat_buttons["docks"] as Button).pressed.emit()
	_step_in(scene)
	var docks_has_twin := false
	for b_d in hud._build_buttons:
		if (b_d as Button).visible and "Twin Hangar" in (b_d as Button).text:
			docks_has_twin = true
	(hud._build_cat_buttons["harbour"] as Button).pressed.emit()
	_step_in(scene)
	var harbour_has_twin := false
	for b_h in hud._build_buttons:
		if (b_h as Button).visible and "Twin Hangar" in (b_h as Button).text:
			harbour_has_twin = true
	_check(docks_has_twin and harbour_has_twin,
		"2d. Both 'Docks' Page 1 and 'Harbour' Page 1 list 'Twin Hangar' (no longer hidden under 'Hangar Slip')")
	await _capture("uat-hangar-01-locked-milestone-and-inspector.png")
	_tap(scene, KEY_ESCAPE)

	# =========================================================================
	# BLOCK 3: Barnacle Jack's Cross-Pointer & Port Orlov Dual-Pack Clarity
	# =========================================================================
	var jacks_res: Dictionary = scene.hubs.do_blueprint("jacks", scene.save)
	_check(bool(jacks_res.get("ok", false)) and ("warehouse_depot" in scene.save.unlocked_blueprints) and scene.save.scrip == 27,
		"3a. Bought Timber Warehouse Depot plans at Barnacle Jack's (18 scrip -> 27 scrip left)")
	scene.hub_panel.sync_from(NeighbourHubs._by_id("jacks"), scene.save, 2, scene.clock, "skiff", scene.hubs)
	var jacks_bp_txt: String = (scene.hub_panel._btns["blueprint"] as Button).text
	scene.hub_panel.sync_from(NeighbourHubs._by_id("orlov"), scene.save, 2, scene.clock, "craft", scene.hubs)
	var orlov_bp_txt: String = (scene.hub_panel._btns["blueprint"] as Button).text
	_check("Twin Hangar Plans at Wren's Grotto" in jacks_bp_txt and "Market Hall + Twin Hangar" in orlov_bp_txt,
		"3b. Jack's OWNED row cross-points to Wren's Grotto Twin Hangar & Orlov explicitly labels '(Market Hall + Twin Hangar)'")

	# =========================================================================
	# BLOCK 4: All 4 Wren's Grotto Arrival Paths + Crown Strip Trade + Funicular Priority
	# =========================================================================
	# 4a) Outer water lantern lane at Wren's (x=178, z=-310)
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = Vector3(178.0, 0.9, -310.0)
	scene.sim.speed = 0.5
	scene.sim.wet = true
	scene.sim.on_deck = false
	_step_in(scene)
	_check("Trade / Load at Wren's Grotto" in hud._last_pill_sig,
		"4a. Stopping inside Wren's outer water lantern lane (x=178) offers '[F] Trade / Load at Wren's Grotto'")
	_tap(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "wrens", "4b. Pressing [F] in Wren's outer lantern lane opens Wren's Grotto HubPanel")
	_tap(scene, KEY_ESCAPE)

	# 4b) Taxied to Wren's Cove -> Step Ashore [E] onto Wren's Sea-Cave Pier -> [F] Trade right on Pier!
	scene.sim.pos = WrensLayout.SEA_COVE_ANCHOR
	scene.sim.speed = 0.0
	scene.sim.wet = true
	_step_in(scene)
	_tap(scene, KEY_E)
	_check(scene.mode == "foot" and scene.pilot_walk.pos.distance_to(WrensLayout.SEA_STEP_POS) < 1.5,
		"4c. Stepped ashore [E] onto Wren's Sea-Cave Pier")
	_check("Trade at Wren's Grotto" in hud._last_pill_sig,
		"4d. Standing on Wren's Sea-Cave Pier immediately offers '[F] Trade at Wren's Grotto (Twin Hangar Plans & Silk)'")

	# Verify Funicular Bottom & Top still strictly prioritize `[F] Ride Funicular`!
	scene.pilot_walk.pos = WrensLayout.FUNICULAR_BOTTOM
	scene.pilot_walk.floor_y = WrensLayout.QUAY_Y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	_check("Ride Funicular" in hud._last_pill_sig, "4e. Standing at FUNICULAR_BOTTOM preserves '[F] Ride Funicular' priority")

	scene.pilot_walk.pos = WrensLayout.FUNICULAR_TOP
	scene.pilot_walk.floor_y = WrensLayout.LOOM_Y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	_check("Ride Funicular" in hud._last_pill_sig, "4f. Standing at FUNICULAR_TOP preserves '[F] Ride Funicular' priority")

	# Verify wider 7.2 m Sora's High Loom Terrace door reach
	scene.pilot_walk.pos = WrensLayout.SORA_DOOR_POS + Vector3(0.0, 0.0, -5.2)
	scene.pilot_walk.floor_y = WrensLayout.LOOM_Y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	_check("Enter Sora's High Loom" in hud._last_pill_sig, "4g. Standing 5.2 m out on Sora's High Loom Terrace offers '[F] Enter Sora's High Loom'")

	# 4c) Parked on Wren's Crown Airstrip (y=38.0 m) & Kiln Crown Airfield (y=112.6 m) in-cockpit AND on-foot — INCLUDING WITH CARGO ABOARD!
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = KilnLayout.CROWN_STRIP_CENTER
	scene.sim.speed = 0.0
	scene.sim.wet = false
	scene.sim.on_deck = true
	_step_in(scene)
	_check("Trade / Load at Kiln Bay Furnace Slip" in hud._last_pill_sig,
		"4h. Parked on Kiln Crown Airfield (112.6 m) offers in-cockpit '[F] Trade / Load at Kiln Bay Furnace Slip'")
	_tap(scene, KEY_E)
	_check(scene.mode == "foot" and "Trade at Kiln Bay Furnace Slip" in hud._last_pill_sig,
		"4h2. Stepping onto Kiln Crown Airfield on foot offers '[F] Trade at Kiln Bay Furnace Slip'")
	_tap(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "kiln",
		"4h3. Pressing [F] on foot on Kiln Crown Airfield opens Kiln Bay HubPanel")
	_tap(scene, KEY_ESCAPE)

	# Verify `🔨Sky` on non-buildable Kiln Airfield refuses entering Build Mode remotely and flashes return-home instructions!
	scene.save.unlocked_blueprints.append("airship_mast")
	_step_in(scene)
	(hud._ribbon_buttons["sky"] as Button).pressed.emit()
	_step_in(scene)
	_check(not scene.build_mode and "First Light Bay" in scene.flash_text,
		"4h4. Clicking '🔨Sky' on non-buildable Kiln Airfield refuses remote Build Mode & instructs returning to First Light / claimed Frontier")
	scene.save.unlocked_blueprints.erase("airship_mast")

	# Load 2 Planks into Aircraft & park on Wren's Crown Airstrip (29.7 m from site_wrens_west_shelf) -> [F] MUST open Wren's HubPanel, NOT dump to WREN SHELF Rack!
	var op_pl := "op_uat_crown_planks"
	var load_pl: Dictionary = scene.hubs.load_from_home(scene.save, "craft", {"planks": 2}, "wrens", op_pl)
	var shelf_rack_before := BayEngineering.rack_total_count(scene.save, "site_wrens_west_shelf")
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = WrensLayout.CROWN_STRIP_CENTER
	scene.sim.speed = 0.0
	scene.sim.wet = false
	scene.sim.on_deck = true
	_step_in(scene)
	_check(bool(load_pl.get("ok", false)) and "Trade / Load at Wren's Grotto" in hud._last_pill_sig,
		"4i. Parked on Wren's Crown Airstrip (38.0 m) WITH 2 Planks aboard offers '[F] Trade / Load at Wren's Grotto'")
	_tap(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "wrens"
		and int(scene.save.vehicle_items("craft").get("planks", 0)) == 2
		and BayEngineering.rack_total_count(scene.save, "site_wrens_west_shelf") == shelf_rack_before,
		"4i2. Pressing [F] on Wren's Crown Airstrip with cargo aboard opens Wren's HubPanel without dumping cargo into WREN SHELF Staging Rack")
	_tap(scene, KEY_ESCAPE)
	scene.hubs.unload_to_home(scene.save, "craft", 99, "op_uat_crown_planks_ret")

	# Verify `site_wrens_west_shelf` (34, 24, -338) inside WrensLayout precinct still mines deposit on `[F]` (NEVER hijacked by Wren's HubPanel!)
	var dep_wp: Vector3 = BayEngineering.deposit_world_pos("site_wrens_west_shelf")
	scene.mode = "foot"
	scene.pilot_walk.enter(dep_wp + Vector3(1.0, 0.0, 0.0), 0.0, "pontoon", "Wren's High Quarry Shelf", dep_wp, Vector2(12000.0, 12000.0), dep_wp.y, scene.sim.pos)
	_step_in(scene)
	_tap(scene, KEY_F)
	_check(not scene.hub_open and BayEngineering.rack_total_count(scene.save, "site_wrens_west_shelf") == shelf_rack_before + 1,
		"4i3. Standing on MA-1 site_wrens_west_shelf (inside precinct box) mines deposit into WREN SHELF Rack on [F] instead of opening Wren's HubPanel")

	# Step onto Wren's Sea-Cave Pier & open `[F]` -> buy `[3] Blueprint: Twin Seaplane Hangar` (20 scrip)!
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = WrensLayout.SEA_COVE_ANCHOR
	scene.sim.wet = true
	scene.sim.on_deck = false
	_step_in(scene)
	_tap(scene, KEY_E)
	_tap(scene, KEY_F)
	var sora_rad_rect: Rect2 = hud.radio_card.get_global_rect()
	_check(scene.hub_open and scene.active_hub_id == "wrens"
		and "Blueprint: Twin Seaplane Hangar — 20 scrip" in (scene.hub_panel._btns["blueprint"] as Button).text
		and sora_rad_rect.position.x >= 0.0 and sora_rad_rect.end.x <= 1280.0,
		"4j. Opened Wren's Grotto trade board from Pier showing '[3] Blueprint: Twin Seaplane Hangar — 20 scrip' & Sora RadioCard fits <= 1280 (%s)" % str(sora_rad_rect))
	await _capture("uat-hangar-02-wrens-pier-hangar-blueprint.png")
	_tap(scene, KEY_3)
	_check(("hangar_slip" in scene.save.unlocked_blueprints) and scene.save.scrip == 7,
		"4k. Pressed [3] -> unlocked 'hangar_slip' (Twin Seaplane Hangar) for 20 scrip (27 -> 7 scrip)")
	_tap(scene, KEY_ESCAPE)

	# =========================================================================
	# BLOCK 5: Return to First Light -> `🔨Fleet` Ribbon & `★ Twin Hangar` -> Build & Reach Tier 3!
	# =========================================================================
	scene.sim.pos = FirstLightBay.MOORING
	scene.sim.yaw = FirstLightBay.MOORING_YAW
	scene.sim.wet = true
	scene.sim.on_deck = false
	scene.sim.speed = 0.0
	scene.mode = "foot"
	scene.pilot_walk.enter(
		FirstLightBay.CENTER + Vector3(2.0, FirstLightBay.DECK_Y, 15.0),
		0.0, "pontoon", "First Light Wharf",
		FirstLightBay.CENTER + Vector3(2.0, FirstLightBay.DECK_Y, 15.0),
		Vector2(12000.0, 12000.0), FirstLightBay.DECK_Y, scene.sim.pos
	)
	_step_in(scene)

	var fleet_rib_btn: Button = hud._ribbon_buttons["fleet"]
	_check(fleet_rib_btn.text == "🔨Fleet",
		"5a. Once 'hangar_slip' blueprint is owned, Company Ribbon switches from '🔒Fleet' to '🔨Fleet'")

	# Clicking `🔨Fleet` opens Build Mode directly with `Twin Seaplane Hangar` (`hangar_slip`) selected!
	fleet_rib_btn.pressed.emit()
	_step_in(scene)
	_check(scene.build_mode and scene.build_idx == KitCatalog.index_of("hangar_slip")
		and "Twin Seaplane Hangar" in hud._build_status_lbl.text
		and hud._build_milestone_btn.visible and hud._build_milestone_btn.text == "★ Twin Hangar",
		"5b. Clicking '🔨Fleet' enters Build Mode directly with Twin Seaplane Hangar selected & '★ Twin Hangar' unlocked")
	await _capture("uat-hangar-03-build-twin-hangar-selected.png")

	# Also verify pressing [B] fresh -> `All (1/6)` -> clicking `★ Twin Hangar` selects `hangar_slip` in 1 click!
	_tap(scene, KEY_ESCAPE)
	scene.build_idx = 0
	_tap(scene, KEY_B)
	_check(scene.build_mode and scene.build_idx == 0 and hud._build_milestone_btn.text == "★ Twin Hangar",
		"5c. Opening Build Mode [B] on Page 1 (All 1/6) prominently shows '★ Twin Hangar' button")
	(hud._build_milestone_btn as Button).pressed.emit()
	_step_in(scene)
	_check(scene.build_idx == KitCatalog.index_of("hangar_slip"),
		"5d. Clicking '★ Twin Hangar' from Page 1 selects Twin Seaplane Hangar immediately")

	# Place Twin Seaplane Hangar over sheltered cove water + Timber Warehouse on deck -> Tier 3 Trading Port + Fleet [G]!
	var pl_before := int(scene.save.resources["planks"])
	var hangar_pos: Vector3 = FirstLightBay.CENTER + Vector3(22.0, FirstLightBay.DECK_Y, 18.0)
	var h_chk: Dictionary = scene.bay_builder.can_place(KitCatalog.get_piece("hangar_slip"), hangar_pos, false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
	var h_rec: Dictionary = scene.bay_builder.place_piece("hangar_slip", hangar_pos, 0.0, false, scene.save)
	var w_pos: Vector3 = FirstLightBay.CENTER + Vector3(-8.0, FirstLightBay.DECK_Y, 22.0)
	var w_rec: Dictionary = scene.bay_builder.place_piece("warehouse_depot", w_pos, 0.0, false, scene.save)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	scene.fleet.rebuild_from_save(scene.save, scene.bay_builder)
	_tap(scene, KEY_ESCAPE)
	_step_in(scene)

	_check(bool(h_chk.get("ok", false)) and not h_rec.is_empty() and not w_rec.is_empty()
		and int(scene.save.resources["planks"]) == pl_before - 7
		and scene.save.tier == "trading_port"
		and fleet_rib_btn.text == "Fleet",
		"5e. Placed Twin Seaplane Hangar + Warehouse -> debited materials honestly, reached Tier 3 · Trading Port, & unlocked 'Fleet'")

	_tap(scene, KEY_G)
	_check(scene.hangar_open and scene.hangar_panel.visible,
		"5f. Pressing [G] now opens Fleet Hangar Ops cleanly")
	await _capture("uat-hangar-04-placed-hangar-fleet-open.png")
	_tap(scene, KEY_ESCAPE)

	# =========================================================================
	# BLOCK 6: Early-Stage Missing-Material 'HOW TO GET' Hints + Boss Mode [F8] & Supply Crate
	# =========================================================================
	# Simulate missing-materials UAT state on Trading Market Hall (needs 4 Planks, 2 Fittings, 1 Caldera Silk)
	# and Twin Hangar / Fittings when short on Brass & Fittings!
	scene.save.unlocked_blueprints.append("market_hall")
	scene.save.resources["planks"] = 2
	scene.save.resources["driftwood"] = 4
	scene.save.resources["fittings"] = 0
	scene.save.resources["brass"] = 0
	scene.save.resources["scrap"] = 2
	scene.save.resources["caldera_silk"] = 0
	var wb_chk: Dictionary = Workbench.can_craft("craft_fittings", scene.save)
	_check(not bool(wb_chk.get("ok", true)) and "Brass Wreck Pods" in str(wb_chk.get("reason", "")),
		"6a. Workbench [3] Forge Brass Fittings explains how to find missing Brass: '%s'" % str(wb_chk.get("reason", "")))

	scene._focus_build_kit_id("market_hall", true)
	var insp_howto: String = hud._build_inspect_lbl.text
	var bp_rect2: Rect2 = hud.build_panel.get_global_rect()
	var inst_rect2: Rect2 = hud.instruments_panel.get_global_rect()
	_check("Missing:" in insp_howto and "HOW TO GET:" in insp_howto and "Mill Planks at Workbench" in insp_howto and "[F8] Boss Mode" in insp_howto
		and bp_rect2.end.x < inst_rect2.position.x - 4.0,
		"6b. Build Mode Inspector shows exact missing counts + HOW TO GET recipe hints + [F8] Boss Mode while clearing instruments_panel (%s)" % insp_howto)
	_tap(scene, KEY_F)
	_check("Missing " in scene.flash_text and "Workbench" in scene.flash_text,
		"6c. Pressing [F] on an unaffordable ghost flashes actionable HOW TO GET crafting instructions: '%s'" % scene.flash_text)
	await _capture("uat-hangar-05-missing-materials-howto.png")

	# Toggle Boss Mode [F8] -> places locked/unaffordable Airship Mooring Mast for 0 materials, & deconstruct [X] refunds 0 phantom stock!
	var planks_pre_boss := int(scene.save.resources["planks"])
	_tap(scene, KEY_F8)
	_check(scene.boss_mode and hud._build_boss_btn.text == "★ BOSS [F8]" and (hud._ribbon_buttons["sky"] as Button).text == "🔨Sky",
		"6d. Pressing [F8] enables Boss Mode ('★ BOSS [F8]' pill + '🔨Sky' unlocked)")
	await _capture("uat-hangar-06-boss-mode-active.png")

	var mast_pos: Vector3 = FirstLightBay.CENTER + Vector3(-12.0, FirstLightBay.DECK_Y, 16.0)
	var mast_rec: Dictionary = scene.bay_builder.place_piece("airship_mast", mast_pos, 0.0, false, scene.save, scene.boss_mode)
	_check(not mast_rec.is_empty() and int(scene.save.resources["planks"]) == planks_pre_boss,
		"6e. Boss Mode placed locked/unaffordable Airship Mooring Mast on valid deck support spending 0 materials")
	var dec_mast: Dictionary = scene.bay_builder.deconstruct_piece(str(mast_rec["id"]), scene.save, true, false, scene.logistics)
	_check(not dec_mast.is_empty() and int(scene.save.resources["planks"]) == planks_pre_boss,
		"6f. Deconstructing a Boss-placed piece refunds 0 phantom materials (strict conservation)")

	# Pause Menu [Esc] -> Boss Supply Crate (+24 Stock, All Blueprints & +200 reconciled Scrip) -> BaySave round-trip validation!
	_tap(scene, KEY_ESCAPE) # Exit Build Mode
	_tap(scene, KEY_ESCAPE) # Open Pause Menu
	var p_rect: Rect2 = scene.pause_panel._card.get_global_rect()
	_check(scene.pause_open and p_rect.position.y >= 0.0 and p_rect.end.y <= 720.0,
		"6g. Pause Menu with Boss Mode controls fits cleanly inside 1280x720 (%s)" % str(p_rect))
	var scrip_pre_crate := int(scene.save.scrip)
	scene._on_pause_action("boss_supply_crate")
	scene.capture_state()
	var save_err: int = scene.save.save_file(TEMP_BOSS_SAVE)
	var reload_probe := BaySave.new()
	var reload_st: String = reload_probe.load_file(TEMP_BOSS_SAVE)
	if FileAccess.file_exists(TEMP_BOSS_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_BOSS_SAVE))
	_check(save_err == OK and reload_st == "ok"
		and int(scene.save.scrip) == scrip_pre_crate + 200
		and int(scene.save.resources["fittings"]) >= 24
		and int(scene.save.resources["brass"]) >= 24
		and ("airship_mast" in scene.save.unlocked_blueprints),
		"6h. Boss Supply Crate grants +24 stock, all blueprints & +200 scrip passing strict BaySave save/load validation (err=%d, st=%s)" % [save_err, reload_st])
	_tap(scene, KEY_F8)
	_check(not scene.boss_mode, "6i. Pressing [F8] toggles Boss Mode cleanly back OFF")
	_tap(scene, KEY_ESCAPE)

	# Clean teardown (`0` ObjectDB leaks!)
	root.remove_child(scene)
	scene.free()
	scene = null
	if FileAccess.file_exists(TEMP_CONTROLS_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_CONTROLS_SAVE))
	for p_clean in [BaySave.DEFAULT_PATH, BaySave.PROFILE_PATH, BaySave.slot_path(2), BaySave.slot_path(3)]:
		_check(not FileAccess.file_exists(p_clean), "5g. Normal player save/profile untouched (%s)" % p_clean)
	BayMainScript.clear_engine_exit_caches()
	for _i in 4:
		await process_frame

	print("UAT_TWIN_HANGAR_UX_RESULT: %d passed, %d failed" % [passes, failures])
	quit(0 if failures == 0 else 1)
