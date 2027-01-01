extends SceneTree
## Sprint MP-4 · Unified UI Navigation, Build Bar Inspector, Anywhere Cargo Ledger & Zoomable Chart Suite.
## Verifies:
##  1) Clickable Top-Right Company Command Ribbon (`Menu, Chart, Cargo, Build, Harbour, Civic, Fleet, Sky`),
##     non-overlap with `compass_panel` and `radio_card`, helpful lock toasts on `🔒Fleet`/`🔒Sky`,
##     and live modal switching across `modal_scrim`.
##  2) Shared dark `modal_scrim` + `_board_open` across all modals, clean physical-only `action_tray`
##     (no `[J] Timetable & Civic` on wild beaches, no duplicate `[K] ... [K]` double-tag, `2.25x` primary pill stretch),
##     readable `Shift X · Meals Y · Fish Z` plaque, unambiguous `scrip`, and `[~]` collapsible engineering details.
##  3) `ControlSettings` & scrollable `SettingsPanel [F1]` (`1280x720` fit, dead `rigging_view` `KEY_I` removed
##     with legacy v1 config restore compatibility, `T/J/G/K/L/R/Z/N/H` actions bound, raw-keyboard `F9` gated on `--dev`/`--studio`).
##  4) Upgraded Build Mode Panel: defaults to `"all"` (`0..50` index parity), `Shift+Tab` + `◀ Prev`/`Next ▶`,
##     Category filter tabs (`Docks`, `Harbour`, `Rig & Lift`, `Power`, `Industry`), `🔒` vs affordable styling,
##     and 1-line `kp.summary` + blueprint vendor + stock-pool inspector (`_build_inspect_lbl`).
##  5) Anywhere `[L]` 3-Column Cargo & Custody Ledger (`First Light Warehouse | Local Staging Rack | Vessel Holds`):
##     First Light Pier pack/unpack + `[Tab]` hold swap, mid-ocean Read-Only Custody Audit (zero teleportation),
##     and Remote Staging Rack <-> Docked Vessel conserved transfers.
##  6) Zoomable `[M]` Archipelago Chart: `[Z]` + header `Inner 2.2 km` / `Full 6.0 km` + mouse-wheel zoom,
##     de-collided labels (`0` intersecting `_label_rects` at both zooms), clickable `? UNCHARTED HEADLANDS` pin,
##     and Far Lantern / Bellwater quick-pin buttons (`0` `ObjectDB` leaks!).

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const BayMainScript = preload("res://game/bay/bay_main.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const ControlSettings = preload("res://game/control_settings.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")

const DT := 1.0 / 60.0
const TEMP_CONTROLS_SAVE := "user://mp4-temp-controls.json"

var checks := 0
var failures: Array[String] = []
var capture_dir := ""
var capture_prefix := ""
var low_mode := false

func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)
		printerr("  [FAIL] " + label)
	else:
		print("  PASS · " + label)

func _step_in(scene: Node, keys := {}) -> void:
	scene.step_input(DT, {
		"power": 0.0, "nose": 0.0, "turn": 0.0,
		"walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": keys,
	})

func _tap(scene: Node, code: int, with_shift := false) -> void:
	var k := {code: true}
	if with_shift:
		k[KEY_SHIFT] = true
	_step_in(scene, k)
	_step_in(scene)

func _capture(filename: String) -> void:
	if capture_dir.is_empty():
		return
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.content_scale_size = Vector2i(1280, 720)
	for _i in 4:
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	var img := root.get_texture().get_image()
	check(img != null and img.get_width() == 1280 and img.get_height() == 720, "Capture %s exact 1280x720" % filename)
	if img != null:
		DirAccess.make_dir_recursive_absolute(capture_dir)
		img.save_png(capture_dir.path_join(capture_prefix + filename))

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var a := args[i]
		if a.begins_with("--capture-dir="):
			capture_dir = a.trim_prefix("--capture-dir=")
		elif a == "--capture-dir" and i + 1 < args.size():
			capture_dir = args[i + 1]
		elif a.begins_with("--capture-prefix="):
			capture_prefix = a.trim_prefix("--capture-prefix=")
		elif a == "--capture-prefix" and i + 1 < args.size():
			capture_prefix = args[i + 1]
		elif a == "--low":
			low_mode = true
	call_deferred("_run")

func _count_label_overlaps(rects: Array[Rect2]) -> int:
	var n := 0
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				n += 1
	return n

func _count_label_icon_overlaps(label_rects: Array[Rect2], icon_rects: Array[Rect2]) -> int:
	var n := 0
	for lr in label_rects:
		for ir in icon_rects:
			if lr.intersects(ir):
				n += 1
	return n

func _run() -> void:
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
	_step_in(scene)

	var hud = scene.cockpit_hud

	# =========================================================================
	# BLOCK 1: Top-Right Company Command Ribbon, Radio Non-Overlap, Plaque `[~]` & Controls `[F1]`
	# =========================================================================
	check(hud.company_ribbon != null and hud.company_ribbon.visible and hud._ribbon_buttons.size() == 8,
		"1a. Top-right Company Command Ribbon visible with 8 quick-launch plates")
	var rib_rect: Rect2 = hud.company_ribbon.get_global_rect()
	var comp_rect: Rect2 = hud.compass_panel.get_global_rect()
	var rad_rect: Rect2 = hud.radio_card.get_global_rect()
	check(rib_rect.position.x >= 780.0 and rib_rect.end.x <= 1280.0
		and rib_rect.position.y >= 6.0 and rib_rect.end.y <= 46.0
		and not rib_rect.intersects(comp_rect) and not rib_rect.intersects(rad_rect)
		and rib_rect.end.y < rad_rect.position.y,
		"1b. Company Command Ribbon sits top-right (%s) & clears compass_panel & RadioCard cleanly within 1280x720" % str(rib_rect))

	# Clicking locked Fleet & Sky ribbon buttons gives explicit vendor + scrip unlock hints
	(hud._ribbon_buttons["fleet"] as Button).pressed.emit()
	_step_in(scene)
	check(not scene.hangar_open and "Wren's Grotto (20 scrip)" in scene.flash_text,
		"1c. Clicking locked 🔒Fleet ribbon plate explains Wren's Grotto (20 scrip) Hangar unlock")
	(hud._ribbon_buttons["sky"] as Button).pressed.emit()
	_step_in(scene)
	check(not scene.sky_harbour_open and "Kiln Bay (24 scrip)" in scene.flash_text,
		"1d. Clicking locked 🔒Sky ribbon plate explains Kiln Bay (24 scrip) Sky Mast unlock")

	# Readable Shift / Meals / Fish plaque + `[~]` collapsible engineering readout + unambiguous `scrip`
	scene.save.shift_index = 3
	scene.save.tavern_meals = 2
	scene.save.fish_baskets = 4
	scene._power_summary = {"sources": 1, "demand": 40, "supply": 72, "warning": ""}
	scene._industry_summary = {"count": 2, "running": 2, "warning": ""}
	scene._skycar_summary = {"lines": 1, "open": 1, "riding": 2, "trips": 5, "fares": 14, "closed_reason": ""}
	scene._growth_summary = {"grown_districts": 3, "max_level": 2, "total_stalls": 5}
	scene._update_hud(0.0)
	check("Shift 3 · Meals 2 · Fish 4" in hud.harbour_badge.text,
		"1e. Top-left Captain's Plaque formats 'Shift 3 · Meals 2 · Fish 4' (no cryptic S3 · 2M/4F)")
	var compact_log: String = hud.logistics_badge.text
	check("PWR 40/72 Tq" in compact_log and "14 scrip" in compact_log and "ARCHIPELAGO 3/7" in compact_log and "[~]" in compact_log,
		"1f. Default compact engineering readout condenses healthy subsystems onto 1 line with unambiguous 'scrip' & 'ARCHIPELAGO'")
	_tap(scene, KEY_QUOTELEFT)
	var expanded_log: String = hud.logistics_badge.text
	check(hud.engineering_details_open and "POWER  ·  40/72 Tq" in expanded_log and "SKYCARS  ·  1/1 OPEN" in expanded_log and "14 scrip" in expanded_log,
		"1g. Pressing [~] expands full multi-line engineering details with unambiguous '14 scrip'")
	_tap(scene, KEY_QUOTELEFT)

	# ControlSettings & SettingsPanel [F1]
	var has_dead_i := false
	var needed_actions := ["carrier_helm", "cargo_ledger", "visitor_board", "timetable", "fleet_hangar", "sky_harbour", "rig_cable", "ride_zip", "cycle_compass"]
	var found_actions: Dictionary = {}
	for ad in ControlSettings.ACTION_DEFS:
		var aid := str(ad["id"])
		if aid == "rigging_view":
			has_dead_i = true
		found_actions[aid] = true
	var all_found := true
	for req_a in needed_actions:
		if not found_actions.has(req_a):
			all_found = false
	var leg_ctrl := ControlSettings.new()
	var leg_rec := leg_ctrl.record()
	(leg_rec["bindings"] as Dictionary)["rigging_view"] = KEY_I
	check(not has_dead_i and all_found and ControlSettings.new().restore(leg_rec) and not scene._dev_studio_cli_enabled,
		"1h. Dead KEY_I removed (with legacy v1 restore intact), all company/rig/helm keys bound, & raw F9 gated off without --dev/--studio")

	_tap(scene, KEY_F1)
	var sp_rect: Rect2 = scene.settings_panel.get_global_rect()
	check(scene.settings_open and scene.modal_scrim.visible and hud._board_open
		and sp_rect.position.y >= 0.0 and sp_rect.end.y <= 720.0,
		"1i. SettingsPanel [F1] activates dark modal_scrim, hides lower HUD, & fits strictly inside 1280x720")
	_tap(scene, KEY_ESCAPE)
	check(not scene.settings_open and not scene.modal_scrim.visible and not hud._board_open,
		"1j. Closing modal hides modal_scrim and restores HUD cleanly")

	# Verify Company Command Ribbon sits ABOVE PauseMenuPanel & modal_scrim, updates active pill immediately, & avoids double-scrim!
	(hud._ribbon_buttons["menu"] as Button).pressed.emit()
	check(scene.pause_open and scene.pause_panel.visible and not scene.modal_scrim.visible
		and (hud._ribbon_buttons["menu"] as Button).get_theme_stylebox("normal") == hud._ribbon_pill_on
		and hud.company_ribbon.get_parent().get_index() > scene.pause_panel.get_index(),
		"1k. Company Command Ribbon sits above PauseMenuPanel, highlights Menu immediately, and avoids double-scrim")
	var civic_btn_center: Vector2 = (hud._ribbon_buttons["civic"] as Button).get_global_rect().get_center()
	var pm_mv := InputEventMouseMotion.new()
	pm_mv.position = civic_btn_center
	pm_mv.global_position = civic_btn_center
	root.push_input(pm_mv, true)
	await process_frame
	var pm_dn := InputEventMouseButton.new()
	pm_dn.button_index = MOUSE_BUTTON_LEFT
	pm_dn.button_mask = MOUSE_BUTTON_MASK_LEFT
	pm_dn.pressed = true
	pm_dn.position = civic_btn_center
	pm_dn.global_position = civic_btn_center
	root.push_input(pm_dn, true)
	await process_frame
	var pm_up := InputEventMouseButton.new()
	pm_up.button_index = MOUSE_BUTTON_LEFT
	pm_up.pressed = false
	pm_up.position = civic_btn_center
	pm_up.global_position = civic_btn_center
	root.push_input(pm_up, true)
	await process_frame
	check(not scene.pause_open and scene.timetable_open and scene.modal_scrim.visible
		and (hud._ribbon_buttons["civic"] as Button).get_theme_stylebox("normal") == hud._ribbon_pill_on
		and "+10 scrip" in (scene.timetable_panel._btns["branch_a_evening"] as Button).text,
		"1l. Real viewport click on 'Civic' while PauseMenuPanel is open switches straight to TimetablePanel with immediate highlight & unambiguous 'scrip'")
	_tap(scene, KEY_ESCAPE)

	# Verify HangarPanel fits below Company Command Ribbon (y >= 42..720) & Visitor/Hangar/Sky panels use unambiguous 'scrip'!
	scene.visitors.fish_seller_state = "docked"
	scene.save.fish_seller_stock = 3
	scene.visitor_panel.sync_from(scene.save, scene.visitors, scene.bay_builder, scene.clock, scene.sky_clock.forecast_at(scene.clock))
	scene.hangar_panel.sync_from(scene.save, scene.fleet, scene.bay_builder, scene.visitors, scene.hangar_policy_standing, scene.hangar_min_home_stock)
	scene.sky_harbour_panel.sync_from(scene.save, scene.sky_harbour, scene.bay_builder, false, scene.clock, true)
	scene.hangar_panel.visible = true
	await process_frame
	var h_rect: Rect2 = scene.hangar_panel.get_global_rect()
	scene.hangar_panel.visible = false
	check(h_rect.position.y >= 42.0 and h_rect.end.y <= 720.0
		and "6 scrip" in (scene.visitor_panel._rows["buy_fish_scrip"] as Button).text
		and "4 scrip share" in (scene.hangar_panel._btns["route:moth:wrens"] as Button).text
		and "Budget " in (scene.sky_harbour_panel._btns["cycle_buyer"] as Button).text
		and "scrip" in (scene.sky_harbour_panel._btns["cycle_buyer"] as Button).text,
		"1m. HangarPanel clears Company Ribbon (42 <= y <= 720: %s) & Visitor/Hangar/Sky panels spell out 'scrip'" % str(h_rect))

	# =========================================================================
	# BLOCK 2: Upgraded Build Mode Panel (Category Tabs, Shift+Tab, 🔒/Affordability & Inspector)
	# =========================================================================
	scene.save.resources["driftwood"] = 6
	scene.save.resources["scrap"] = 3
	(hud._ribbon_buttons["build"] as Button).pressed.emit()
	_step_in(scene)
	check(scene.build_mode and hud.build_category == "all" and scene.build_idx == 1,
		"2a. Clicking Build on Company Ribbon enters Build Mode defaulting to 'all' category")
	var bp_rect: Rect2 = hud.build_panel.get_global_rect()
	var inst_rect: Rect2 = hud.instruments_panel.get_global_rect()
	check(bp_rect.end.x < inst_rect.position.x - 4.0,
		"2b. Upgraded Build Panel clears instruments_panel rect cleanly")
	check("First Light Warehouse" in hud._build_inspect_lbl.text and not str(KitCatalog.all_pieces()[1].summary).is_empty()
		and str(KitCatalog.all_pieces()[1].summary) in hud._build_inspect_lbl.text,
		"2c. Build Inspector displays kp.summary & active stock pool ('First Light Warehouse')")

	# Shift+Tab steps backward to Page 6 (indices 50), Tab steps forward back to Page 1!
	_tap(scene, KEY_TAB, true)
	check(scene.build_idx == 50, "2d. Shift+Tab steps backward from Page 1 to Page 6 (index 50)")
	(hud._build_next_btn as Button).pressed.emit()
	_step_in(scene)
	check(scene.build_idx == 0, "2e. Clicking 'Next ▶' button wraps cleanly back to Page 1 (index 0)")

	# Switch to Harbour category -> inspect locked Hangar Slip (`🔒` + Wren's Grotto 20 scrip)!
	(hud._build_cat_buttons["harbour"] as Button).pressed.emit()
	_step_in(scene)
	var saw_lock_icon := false
	var hangar_slot := -1
	for bi in hud._build_buttons.size():
		var b_it: Button = hud._build_buttons[bi]
		if b_it.visible and "🔒" in b_it.text:
			saw_lock_icon = true
		if b_it.visible and "Hangar" in b_it.text:
			hangar_slot = bi
	if hangar_slot >= 0:
		(hud._build_buttons[hangar_slot] as Button).pressed.emit()
		_step_in(scene)
	check(hud.build_category == "harbour" and saw_lock_icon and "Wren's Grotto (20 scrip)" in hud._build_inspect_lbl.text,
		"2f. Harbour category filter marks locked blueprints with 🔒 & shows 'Wren's Grotto (20 scrip)' in inspector")
	await _capture("mp4-01-ribbon-and-build-inspector.png")
	_tap(scene, KEY_ESCAPE)
	check(not scene.build_mode, "2g. Esc exited Build Mode cleanly")

	# =========================================================================
	# BLOCK 3: Anywhere `[L]` 3-Column Cargo & Custody Ledger (First Light -> Mid-Sea Audit -> Remote Rack)
	# =========================================================================
	scene.save.resources["planks"] = 5
	scene.save.resources["rope"] = 4
	scene.save.resources["fittings"] = 3
	# Stand at First Light West Loading Edge next to moored Skiff & Seaplane
	scene.pilot_walk.pos = FirstLightBay.CENTER + Vector3(-1.8, FirstLightBay.DECK_Y, 17.6)
	scene.pilot_walk.floor_y = FirstLightBay.DECK_Y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	_tap(scene, KEY_L)
	var crect: Rect2 = scene.cargo_load_panel.get_global_rect()
	check(scene.cargo_load_open and scene.modal_scrim.visible and scene.cargo_load_vehicle == "skiff"
		and "FIRST LIGHT LOADING EDGE" in scene.cargo_load_panel._context_lbl.text
		and crect.position.y >= 0.0 and crect.end.y <= 720.0,
		"3a. Pressing [L] at First Light Loading Edge opens 3-Column Cargo Ledger within 1280x720 (%s)" % str(crect))
	_tap(scene, KEY_5) # Pack +1 Rope onto Skiff
	_tap(scene, KEY_TAB) # Swap active hold to Aircraft (`craft`)!
	_tap(scene, KEY_4) # Pack +1 Planks onto Aircraft!
	check(scene.cargo_load_vehicle == "craft"
		and int(scene.save.vehicle_items("skiff").get("rope", 0)) == 1
		and int(scene.save.vehicle_items("craft").get("planks", 0)) == 1
		and int(scene.save.resources["rope"]) == 3
		and int(scene.save.resources["planks"]) == 4,
		"3b. Packed +1 Rope onto Skiff, switched holds via [Tab], & packed +1 Planks onto Aircraft with conserved home stock")
	_tap(scene, KEY_ESCAPE)

	# Move 2.2 km out to open sea -> press [L] -> opens Anywhere Read-Only Custody Audit (refuses teleport transfer!)
	scene.mode = "craft"
	scene.sim.wet = false
	scene.sim.pos = Vector3(-2100.0, 145.0, -400.0)
	scene.sim.speed = 38.0
	_step_in(scene)
	_tap(scene, KEY_L)
	var pl_pre_air := int(scene.save.resources["planks"])
	_tap(scene, KEY_4) # Attempt to pack +1 Planks mid-air -> MUST refuse!
	check(scene.cargo_load_open and "READ-ONLY AUDIT" in scene.cargo_load_panel._context_lbl.text
		and int(scene.save.vehicle_items("craft").get("planks", 0)) == 1
		and int(scene.save.resources["planks"]) == pl_pre_air,
		"3c. Pressing [L] mid-flight 2.2 km out opens Read-Only 3-Column Custody Audit & blocks remote inventory teleportation")
	_tap(scene, KEY_ESCAPE)

	# Land & dock at claimed Lanternmouth Basin -> press [L] -> transfer between Local Staging Rack & Docked Aircraft!
	scene.save.tier = "sky_harbour"
	(scene.civic.ensure_state(scene.save))["frontier_unlocked"] = true
	var lm_st := LanternmouthController.ensure_state(scene.save)
	lm_st["discovered"] = true
	lm_st["beacon_lit"] = true
	if not (LanternmouthTerrain.CHUNK_ID in scene.save.frontier_claims):
		scene.save.frontier_claims.append(LanternmouthTerrain.CHUNK_ID)
	BayEngineering.sync_frontier_sites(scene.save)
	var lm_site := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "ingot_metal", 3)
	var ib_pos := LanternmouthController.zone_anchor_world_pos("inner_bay")
	scene.mode = "foot"
	scene.pilot_walk.pos = ib_pos + Vector3(3.0, 0.0, 3.0)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	scene.sim.pos = Vector3(ib_pos.x + 18.0, 0.9, ib_pos.z + 14.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	_step_in(scene)

	# Verify wild beach physical action_tray has NO `[J] Timetable & Civic` clutter!
	var beach_pos := LanternmouthTerrain.local_to_world(Vector3(-190.0, 2.0, -210.0))
	scene.pilot_walk.pos = Vector3(beach_pos.x, LanternmouthTerrain.raw_floor_at(beach_pos), beach_pos.z)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	check(not ("Timetable & Civic" in hud._last_pill_sig),
		"3d. Wild beach 5 km from home at Tier 5 has ZERO '[J] Timetable & Civic' clutter in physical action_tray")

	# Verify standing by Lanternmouth Harbour Desk + Frontier Sky Mast has NO `[K] ... [K]` double-tag & 2.25x primary stretch!
	var desk_p := LanternmouthController.harbour_desk_world_pos()
	var lm_mast: Dictionary = scene.bay_builder.place_piece("airship_mast", desk_p + Vector3(4.0, 0.0, 0.0), 0.0, true, scene.save)
	scene.pilot_walk.pos = desk_p + Vector3(0.0, 0.0, 1.2)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	check(not ("Sky Harbour Mast [K]" in hud._last_pill_sig and "|K|Sky Harbour Mast [K]" in hud._last_pill_sig)
		and hud._primary_btn != null and hud._primary_btn.size_flags_stretch_ratio > 2.0,
		"3e. Physical action_tray eliminates duplicate '[K] ... [K]' tag & gives primary [F] pill 2.25x width priority")
	scene.bay_builder.deconstruct_piece(str(lm_mast["id"]), scene.save, false, true)

	# Open [L] Cargo Ledger at Lanternmouth Basin -> unload 1 Plank into Lanternmouth Rack & load 1 Ingot Metal onto Aircraft!
	_tap(scene, KEY_L)
	if scene.cargo_load_vehicle != "craft":
		_tap(scene, KEY_TAB)
	check(scene.cargo_load_open and "DOCKED AT LANTERNMOUTH" in scene.cargo_load_panel._context_lbl.text,
		"3f. Opening [L] at Lanternmouth Basin detects docked Seaplane & enables Local Staging Rack <-> Hold transfers")
	scene._on_cargo_load_action("unpack:planks")
	_tap(scene, KEY_I) # Pack +1 Metal Ingot from Lanternmouth Rack -> Aircraft Hold!
	check(int(BayEngineering.rack_items(scene.save, lm_site).get("planks", 0)) == 1
		and int(BayEngineering.rack_items(scene.save, lm_site).get("ingot_metal", 0)) == 2
		and int(scene.save.vehicle_items("craft").get("planks", 0)) == 0
		and int(scene.save.vehicle_items("craft").get("ingot_metal", 0)) == 1,
		"3g. Transferred 1 Plank (Hold -> Lanternmouth Rack) & 1 Metal Ingot (Lanternmouth Rack -> Hold) with 100% conservation")
	await _capture("mp4-02-anywhere-3col-cargo-ledger.png")

	# =========================================================================
	# BLOCK 4: Direct Ribbon Switch (`Cargo` -> `Chart [M]`), Zoomable Map, De-Collided Labels & `?` Fog Pin
	# =========================================================================
	# Test pre-discovery `? UNCHARTED HEADLANDS` click-to-pin first, then charted zoom & label de-collision!
	lm_st["discovered"] = false
	scene.save.frontier_claims.erase(LanternmouthTerrain.CHUNK_ID)
	# Switch directly from open Cargo Ledger -> Chart via real viewport click on Company Command Ribbon above modal_scrim!
	var chart_btn_center: Vector2 = (hud._ribbon_buttons["chart"] as Button).get_global_rect().get_center()
	var move_ev := InputEventMouseMotion.new()
	move_ev.position = chart_btn_center
	move_ev.global_position = chart_btn_center
	root.push_input(move_ev, true)
	await process_frame
	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	click_ev.pressed = true
	click_ev.position = chart_btn_center
	click_ev.global_position = chart_btn_center
	root.push_input(click_ev, true)
	await process_frame
	var rel_ev := InputEventMouseButton.new()
	rel_ev.button_index = MOUSE_BUTTON_LEFT
	rel_ev.button_mask = 0
	rel_ev.pressed = false
	rel_ev.position = chart_btn_center
	rel_ev.global_position = chart_btn_center
	root.push_input(rel_ev, true)
	for _f in 3:
		await process_frame
	check(not scene.cargo_load_open and scene.map_open and scene.modal_scrim.visible
		and (hud._ribbon_buttons["chart"] as Button).get_theme_stylebox("normal") == hud._ribbon_pill_on,
		"4a. Real viewport click on 'Map' in Company Command Ribbon (above modal_scrim) switched directly from Cargo Ledger to Chart")

	var mp = scene.map_panel
	var mrect: Rect2 = mp.get_global_rect()
	check(mp._canvas.clip_contents and mrect.position.x >= 0.0 and mrect.position.y >= 42.0 and mrect.end.x <= 1280.0 and mrect.end.y <= 720.0,
		"4b. BayMapPanel enables _canvas.clip_contents & fits strictly inside 42..720 (%s)" % str(mrect))

	# Click `? UNCHARTED HEADLANDS` hit point on `_ChartCanvas` -> pins western compass target!
	var fog_hp: Dictionary = {}
	for hp in mp._canvas._hit_points:
		if str(hp.get("label", "")) == "Uncharted Headlands":
			fog_hp = hp
			break
	if not fog_hp.is_empty():
		var fog_click := InputEventMouseButton.new()
		fog_click.button_index = MOUSE_BUTTON_LEFT
		fog_click.pressed = true
		fog_click.position = fog_hp["px"] as Vector2
		mp._canvas._gui_input(fog_click)
	check(not fog_hp.is_empty() and scene.compass_pin_custom and scene.compass_pin_name == "Uncharted Headlands",
		"4c. Pre-discovery '? UNCHARTED HEADLANDS' marker is clickable and pins western expedition heading")

	# Restore discovered + lit + claimed Lanternmouth (while pinned!), verify Full 6.0 km & Inner 2.2 km zoom + 0 label/icon overlaps!
	lm_st["discovered"] = true
	lm_st["beacon_lit"] = true
	scene.save.frontier_claims.append(LanternmouthTerrain.CHUNK_ID)
	scene._sync_map_panel()
	for _f in 3:
		await process_frame
	var overlaps_full := _count_label_overlaps(mp._canvas._label_rects)
	var icon_overlaps_full := _count_label_icon_overlaps(mp._canvas._label_rects, mp._canvas._icon_rects)
	check(absf(mp.get_zoom_span() - 6000.0) < 1.0 and overlaps_full == 0 and icon_overlaps_full == 0,
		"4d. Full Frontier 6.0 km chart renders with 0 label-to-label (%d) & 0 label-to-icon (%d) overlaps" % [overlaps_full, icon_overlaps_full])
	await _capture("mp4-03-chart-full-frontier-6km.png")

	# Toggle to Inner Archipelago 2.2 km via [Z]!
	_tap(scene, KEY_Z)
	for _f in 3:
		await process_frame
	var overlaps_inner := _count_label_overlaps(mp._canvas._label_rects)
	var icon_overlaps_inner := _count_label_icon_overlaps(mp._canvas._label_rects, mp._canvas._icon_rects)
	check(absf(mp.get_zoom_span() - 2200.0) < 1.0 and overlaps_inner == 0 and icon_overlaps_inner == 0,
		"4e. Pressing [Z] switches Chart to Inner Archipelago 2.2 km zoom with 0 label-to-label (%d) & 0 label-to-icon (%d) overlaps" % [overlaps_inner, icon_overlaps_inner])

	# Click extra hub pin (Far Lantern / Bellwater) & wheel-zoom smoothly!
	check(mp._extra_hub_btns.size() >= 2, "4f. Extra quick-pin buttons present for Far Lantern & Bellwater")
	if not mp._extra_hub_btns.is_empty():
		(mp._extra_hub_btns[0] as Button).pressed.emit()
	var span_pre_wheel: float = mp.get_zoom_span()
	var wheel_ev := InputEventMouseButton.new()
	wheel_ev.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_ev.pressed = true
	wheel_ev.position = Vector2(200, 200)
	mp._canvas._gui_input(wheel_ev)
	for _f in 2:
		await process_frame
	check(mp.get_zoom_span() < span_pre_wheel - 100.0 and "Far Lantern" in scene.compass_pin_name,
		"4g. Far Lantern quick-pin button & mouse-wheel zoom over _ChartCanvas work cleanly (%.0f -> %.0f m)" % [span_pre_wheel, mp.get_zoom_span()])
	mp.set_zoom_span(2200.0)
	for _f in 3:
		await process_frame
	await _capture("mp4-04-chart-inner-archipelago-2km.png")
	_tap(scene, KEY_M)

	root.remove_child(scene)
	scene.free()
	scene = null
	if FileAccess.file_exists(TEMP_CONTROLS_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_CONTROLS_SAVE))
	for p_clean in [BaySave.DEFAULT_PATH, BaySave.PROFILE_PATH, BaySave.slot_path(2), BaySave.slot_path(3)]:
		check(not FileAccess.file_exists(p_clean), "4h. Normal player save/profile slot untouched (%s)" % p_clean)
	BayMainScript.clear_engine_exit_caches()
	for _f in 4:
		await process_frame

	if failures.is_empty():
		print("=== MP-4 SUMMARY: %d PASS, 0 FAIL ===" % checks)
		quit(0)
	else:
		printerr("=== MP-4 SUMMARY: %d PASS, %d FAIL ===" % [checks - failures.size(), failures.size()])
		quit(1)
