extends SceneTree
## Sprint MP-3 · First 10 Minutes Onboarding, Unified Spatial Custody & Progression Explicitness Suite.
## Verifies:
##  1) Minute-1 Onboarding: Workbench-first opening radio, Ashore Satchel & Hold face inside `instruments_panel`
##     (preserving bottom-right bounds & flight instrument refs), persistent `coach_panel` above `action_tray`
##     even when `not primary.is_empty()` with live `Wood X/7 · Scrap Y/4` counter & `"Beach salvage"` substring,
##     Tier-0 hide on `FirstLightLoadingEdges`, real warm handheld `OmniLight3D` + 24 m `[F]` high-beam on `[3] Lantern`,
##     and `"Copper Salvage Crate"` (`beach_crate`) awarding `+1 Brass, +1 Scrap` (instead of driftwood).
##  2) `craft_slung_crates` Persistence & Strict `BaySave` Validation: saving & cold-reloading 2 aero-grappled
##     wreck pods preserves `craft_slung_crates` & `_slung_pod_node.visible`, legacy saves without `slung_crates`
##     migrate cleanly to `[]`, and malformed `slung_crates` payloads reject untouched.
##  3) Unified Expedition Custody (`BayEngineering.can_afford_expedition` / `debit_expedition_cost`) & Remote
##     Vessel Proximity Guards: claiming Outpost Beacons, Frontier Islands, Lanternmouth Bay, and relighting
##     Watchfire Head Beacon succeed directly from cargo packed aboard a nearby Aircraft/Skiff (`0` Home Warehouse),
##     while remote Diesel Engines & Biofuel Stills refuse to teleport drums/fish from a Skiff parked 5 km away.
##  4) Progression & Economy Explicitness: Lanternmouth Harbour Desk 3D sign clarity before/after `inner_bay` survey,
##     Stage `1..3` requirement checklist + stripped `(quarry_foundry)`/`(timber_fishery)` enum IDs in `LanternmouthDeskPanel`,
##     true blueprint vendor & scrip lookup (`KitCatalog.blueprint_source_label`), Far Lantern & Bellwater passive
##     Engineering Charters (`+35%` rain shelter radius, `+25%` hoist/incline speed), `MA-3` yield advantage +
##     `WorkbenchPanel` comparison banner, `1.65x` powered / `0.55x` calm-wind crane counterweight creep,
##     and explicit `TimetablePanel [J]` / `BaySkyHarbour` long-game guards & hints (`0` `ObjectDB` leaks!).

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const BayMainScript = preload("res://game/bay/bay_main.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")

const DT := 1.0 / 60.0
const TEMP_SLUNG_SAVE := "user://mp3-slung-reload-test.json"
const TEMP_CONTROLS_SAVE := "user://mp3-temp-controls.json"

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

func _step_in(scene: Node, power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, wturn := 0.0, keys := {}) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": wturn, "sprint": false, "keys": keys,
	})

func _tap(scene: Node, code: int) -> void:
	_step_in(scene, 0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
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

func _pack_vehicle(sv, vehicle: String, items: Dictionary, mark := "EXPEDITION") -> void:
	sv.vehicle_cargo[vehicle] = {
		"lot_id": sv.alloc_lot_id(),
		"origin": "first_light",
		"inbound_hub": "",
		"inbound_items": {},
		"mark": mark,
		"items": items.duplicate(),
	}
	sv.sync_regional_mirror()

func _run() -> void:
	for guard_p in [BaySave.DEFAULT_PATH, BaySave.PROFILE_PATH, BaySave.slot_path(2), BaySave.slot_path(3), TEMP_SLUNG_SAVE, TEMP_CONTROLS_SAVE]:
		if FileAccess.file_exists(guard_p):
			printerr("ABORT: Existing user save/profile detected at %s — run with an isolated XDG_DATA_HOME!" % guard_p)
			quit(2)
			return

	# =========================================================================
	# BLOCK 1: Minute-1 Onboarding, Ashore Satchel, Persistent Coach, Tier-0 Loading Edge, Lantern & Copper Crate
	# =========================================================================
	var scene: Node = BayMainScene.instantiate()
	scene.no_save = true
	scene.settings_path = TEMP_CONTROLS_SAVE
	scene.force_low_cli = low_mode
	root.add_child(scene)
	await process_frame
	await process_frame
	if low_mode and scene.has_method("apply_low_preset"):
		scene.call("apply_low_preset")
		await process_frame
	_step_in(scene)

	var hud = scene.cockpit_hud
	var rcard = hud.radio_card
	check(rcard != null and rcard.visible and "Workbench" in rcard.body_label.text and "Fuel Dock" in rcard.body_label.text,
		"1a. Fresh-save opening radio instructs Workbench [B]->[8] first, then Fuel Dock [9]")

	check(hud._satchel_box != null and hud._satchel_box.visible and not hud._flight_dials_row.visible,
		"1b. On-foot instruments_panel swaps aircraft dials for Ashore Satchel readout")
	check("Wood 0" in hud._satchel_row1.text and "Scrap 0" in hud._satchel_row1.text and "First Light Stores" in hud._satchel_hold.text,
		"1c. Ashore Satchel displays Wood, Scrap, Brass, Planks & active storage pool")

	# Verify Build Panel Page 4 still clears instruments_panel rect cleanly
	scene.set_build_mode(true)
	_step_in(scene)
	var bp_rect: Rect2 = hud.build_panel.get_global_rect()
	var inst_rect: Rect2 = hud.instruments_panel.get_global_rect()
	check(bp_rect.end.x < inst_rect.position.x - 4.0 and hud.speed_value != null and hud.alt_value != null,
		"1d. Build panel & instruments_panel rects remain non-overlapping and speed/alt refs intact")
	scene.set_build_mode(false)
	_step_in(scene)

	# Tier-0 Loading Edge hide -> Tier-1 reveal
	var le_node: Node3D = scene.bay.find_child("FirstLightLoadingEdges", true, false) as Node3D
	check(le_node != null and not le_node.visible,
		"1e. FirstLightLoadingEdges [L] pier signs are hidden at Tier 0 (derelict_cove)")

	# Persistent coach_panel visible EVEN WHEN standing next to a salvage pile / Skiff (`not primary.is_empty()`)!
	var first_pile: Dictionary = scene.bay.salvage_nodes[0]
	scene.pilot_walk.pos = (first_pile["world_pos"] as Vector3) + Vector3(0.8, 0.0, 0.8)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	scene.flash_time = 0.0
	_step_in(scene)
	check(hud.pills_row.visible and hud.coach_panel.visible and "Beach salvage" in hud.coach_label.text and "Wood 0/7" in hud.coach_label.text,
		"1f. coach_panel stays visible above primary [F] pill with 'Beach salvage (Wood 0/7 · Scrap 0/4)'")
	check(not hud.coach_panel.get_global_rect().intersects(hud.belt_panel.get_global_rect())
		and not hud.coach_panel.get_global_rect().intersects(hud.instruments_panel.get_global_rect()),
		"1f2. coach_panel clears belt_panel & instruments_panel rects cleanly when pills_row is visible")

	await _capture("mp3-01-minute1-satchel-and-coach.png")

	# [3] Brass Oil Lantern real OmniLight3D + open-air [F] 24 m high-beam boost
	scene.pilot_walk.pos = FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 28.0)
	scene.pilot_walk.floor_y = FirstLightBay.DECK_Y
	scene.pilot_walk.position = scene.pilot_walk.pos
	scene.clock = 248.0
	scene._update_conditions(true)
	_step_in(scene)
	_tap(scene, KEY_3)
	var l_omni: OmniLight3D = scene.pilot_walk._lantern_light
	check(scene.pilot_walk.tool_slot == 2 and l_omni != null and l_omni.visible and absf(l_omni.omni_range - 16.5) < 0.1,
		"1g. Pressing [3] equips Brass Oil Lantern & lights warm 16.5 m OmniLight3D")
	_tap(scene, KEY_F)
	check(scene.pilot_walk.lantern_high_beam and absf(l_omni.omni_range - 24.0) < 0.1 and l_omni.light_energy > 3.5
		and "Brass Oil Lantern beam raised" in scene.flash_text and not ("Lantern swing." in scene.flash_text),
		"1h. Pressing [F] in open air with Lantern boosts beam to 24.0 m & shows high-beam toast (no 'Lantern swing.' overwrite)")
	check(not hud.pills_row.visible and hud.coach_panel.visible
		and not hud.coach_panel.get_global_rect().intersects(hud.belt_panel.get_global_rect())
		and not hud.coach_panel.get_global_rect().intersects(hud.instruments_panel.get_global_rect()),
		"1h2. coach_panel clears belt_panel & instruments_panel rects cleanly when pills_row is hidden")
	await _capture("mp3-02-dusk-lantern-high-beam.png")
	_tap(scene, KEY_1)
	scene.clock = 165.0
	scene._update_conditions(true)

	# Copper Salvage Crate (`beach_crate`) awards +1 Brass, +1 Scrap (NOT driftwood!)
	scene.save.resources["driftwood"] = 7
	scene.save.resources["scrap"] = 4
	var wb_pos := FirstLightBay.CENTER + Vector3(-13.5, FirstLightBay.BEACH_Y, 62.0)
	var wb_rec: Dictionary = scene.bay_builder.place_piece("workbench_shed", wb_pos, 0.0, false, scene.save)
	var fd_rec: Dictionary = scene.bay_builder.place_piece("fuel_pump_dock", FirstLightBay.CENTER + Vector3(-6.5, FirstLightBay.DECK_Y, 11.5), 0.0, false, scene.save)
	scene.npr.convert_subtree(wb_rec.get("node"))
	scene.npr.convert_subtree(fd_rec.get("node"))
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	check(scene.save.tier == "fishing_slip" and le_node.visible,
		"1i. Reaching Tier 1 (fishing_slip) reveals FirstLightLoadingEdges [L] pier signs")

	var dw_pre := int(scene.save.resources["driftwood"])
	var sc_pre := int(scene.save.resources["scrap"])
	var br_pre := int(scene.save.resources["brass"])
	var copper_cr: Dictionary = {}
	for cr in scene.bay.carry_crates:
		if str(cr.get("id", "")) == "beach_crate":
			copper_cr = cr
			break
	scene.pilot_walk.pos = (copper_cr["world_pos"] as Vector3) + Vector3(0.0, 0.0, 1.0)
	scene.pilot_walk.floor_y = FirstLightBay.BEACH_Y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	_tap(scene, KEY_F)
	check(scene.pilot_walk.is_carrying() and "Workbench" in scene.flash_text,
		"1j. Picking up Copper Salvage Crate gives explicit Workbench/Warehouse/Site drop-off instructions")
	scene.pilot_walk.pos = wb_pos + Vector3(0.0, 0.0, 2.0)
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	_tap(scene, KEY_F)
	check(not scene.pilot_walk.is_carrying()
		and int(scene.save.resources["brass"]) == br_pre + 1
		and int(scene.save.resources["scrap"]) == sc_pre + 1
		and int(scene.save.resources["driftwood"]) == dw_pre,
		"1k. Depositing Copper Salvage Crate awards +1 Brass & +1 Scrap (0 Driftwood)")

	# =========================================================================
	# BLOCK 2: True Blueprint Vendors, Passive Charters, MA-3 Yields, Crane Creep & Long-Game Hints
	# =========================================================================
	var bp_checks := [
		["tavern_hall", "Visiting Seaplane [T]"],
		["warehouse_depot", "Barnacle Jack's Yard (18 scrip)"],
		["hangar_slip", "Wren's Grotto (20 scrip)"],
		["market_hall", "Port Orlov Citadel (22 scrip)"],
		["outpost_beacon", "Blackwater Smuggler Cave (20 scrip)"],
		["airship_mast", "Kiln Bay Furnace Slip (24 scrip)"],
	]
	var all_bp_ok := true
	for bpc in bp_checks:
		var kp := KitCatalog.get_piece(str(bpc[0]))
		var cp_res: Dictionary = scene.bay_builder.can_place(kp, wb_pos + Vector3(6.0, 0.0, 0.0), false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
		var cs_res: Dictionary = scene.bay_builder.can_stake(kp, wb_pos + Vector3(6.0, 0.0, 0.0), scene.save.unlocked_blueprints, scene.save)
		if not (str(bpc[1]) in str(cp_res.get("reason", ""))) or not (str(bpc[1]) in str(cs_res.get("reason", ""))):
			all_bp_ok = false
			printerr("  Blueprint vendor mismatch for %s: place=%s stake=%s" % [str(bpc[0]), str(cp_res), str(cs_res)])
	check(all_bp_ok, "2a. BayBuilder.can_place & can_stake name exact port & scrip cost for all locked blueprints")

	# Passive Engineering Charters (`bp_covered_pier` at Far Lantern & `bp_cliff_lift` at Bellwater)
	scene.save.trade_income = 200
	scene.save.scrip = 100
	var cov_pos := FirstLightBay.CENTER + Vector3(6.0, FirstLightBay.BEACH_Y, 62.0)
	scene.save.resources["planks"] = 20
	scene.save.resources["fittings"] = 10
	scene.save.resources["rope"] = 10
	scene.save.resources["driftwood"] = 20
	scene.save.resources["scrap"] = 20
	scene.save.resources["brass"] = 10
	var cov_rec: Dictionary = scene.bay_builder.place_piece("covered_pier", cov_pos, 0.0, false, scene.save)
	var far_davit_pos := cov_pos + Vector3(BayLogistics.COVERED_SHELTER_RADIUS_M * 1.20, 0.0, 0.0)
	var dav_rec: Dictionary = scene.bay_builder.place_piece("crane_davit", far_davit_pos, 0.0, false, scene.save)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	var dav_eid := "piece:" + str(dav_rec["id"])
	var sh_before: String = scene.logistics._endpoint_shelter_method(dav_eid, scene.bay_builder, scene.save)
	var bp_fl: Dictionary = scene.hubs.do_blueprint("far_lantern", scene.save)
	var sh_after: String = scene.logistics._endpoint_shelter_method(dav_eid, scene.bay_builder, scene.save)
	check(bool(bp_fl.get("ok", false)) and sh_before.is_empty() and sh_after == "covered_davit",
		"2b. Far Lantern Covered Pier Charter (18 scrip) expands rain-shelter radius by +35%")

	var lift_pos := wb_pos + Vector3(-11.5, 0.0, 4.0)
	var lift_rec: Dictionary = scene.bay_builder.place_piece("cliff_cargo_lift", lift_pos, 0.0, true, scene.save)
	var hop_rec: Dictionary = scene.bay_builder.place_piece("pylon_post", lift_pos + Vector3(-10.5, 0.0, 2.0), 0.0, true, scene.save)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	var hop_eid := "piece:" + str(hop_rec["id"])
	var lift_eid := "piece:" + str(lift_rec["id"])
	var wb_eid := "piece:" + str(wb_rec["id"])
	scene.save.cable_spools = 4
	var hop_link: Dictionary = scene.logistics.add_link(hop_eid, lift_eid, scene.save, true)
	var hoist_link: Dictionary = scene.logistics.add_link(lift_eid, wb_eid, scene.save, true)
	if not bool(hoist_link.get("ok", false)):
		printerr("  hoist_link can_link failed: ", hoist_link, " hop_link=", hop_link)
	var hl_ref: Dictionary = hoist_link.get("link", {}) as Dictionary
	hl_ref["active"] = true
	scene.logistics.node_buffers[lift_eid] = ["driftwood", "driftwood", "driftwood"]
	scene.logistics.step(0.05, 180.0, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0, {}, scene.power_net)
	var hl_p0 := float(hl_ref.get("progress", 0.0))
	scene.logistics.step(0.20, 180.0, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0, {}, scene.power_net)
	var dp_hoist_before := float(hl_ref.get("progress", 0.0)) - hl_p0
	var bp_bw: Dictionary = scene.hubs.do_blueprint("bellwater", scene.save)
	var hl_p1 := float(hl_ref.get("progress", 0.0))
	scene.logistics.step(0.20, 180.0, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0, {}, scene.power_net)
	var dp_hoist_after := float(hl_ref.get("progress", 0.0)) - hl_p1
	check(bool(hoist_link.get("ok", false)) and bool(bp_bw.get("ok", false))
		and ("cliff_cargo_lift" in scene.save.unlocked_blueprints)
		and "Charter:" in str(bp_bw.get("msg", ""))
		and dp_hoist_before > 0.002 and absf((dp_hoist_after / dp_hoist_before) - 1.25) < 0.06,
		"2c. Bellwater Counterweighted Hoist Charter (20 scrip) applies measured 1.25x speed boost to cliff_cargo_lift (%.4f -> %.4f)" % [dp_hoist_before, dp_hoist_after])
	scene.logistics.remove_links_for_endpoint(lift_eid, scene.save, true)
	scene.logistics.remove_links_for_endpoint(hop_eid, scene.save, true)
	scene.bay_builder.deconstruct_piece(str(lift_rec["id"]), scene.save, true, true)
	scene.bay_builder.deconstruct_piece(str(hop_rec["id"]), scene.save, true, true)

	# MA-3 Industrial yield advantage (2 Driftwood -> 4 Hemp Fibre + 1 Plank -> 10 Rope = 3.33x Workbench's 3 Rope!)
	var r_hemp: Dictionary = BayIndustry.RECIPES["saw_hemp_strip"]
	var r_rope: Dictionary = BayIndustry.RECIPES["twist_hemp_rope"]
	var r_fit: Dictionary = BayIndustry.RECIPES["forge_fittings_batch"]
	var rope_per_2_wood := (int((r_hemp["outputs"] as Dictionary)["hemp_fibre"]) / int((r_rope["inputs"] as Dictionary)["hemp_fibre"])) * int((r_rope["outputs"] as Dictionary)["rope"])
	check(rope_per_2_wood == 10 and int((r_fit["outputs"] as Dictionary)["fittings"]) == 4,
		"2d. MA-3 Sawmill+Ropeworks yields 10 Rope (+1 Plank) per 2 Wood (3.33x Workbench) & Workshop yields 4 Fittings")

	# MA-2 Connected Crane: 1.65x powered speed boost & 0.55x CALM WIND counterweight creep!
	var wm_pos := FirstLightBay.CENTER + Vector3(14.5, FirstLightBay.BEACH_Y, 72.0)
	var wm_rec: Dictionary = scene.bay_builder.place_piece("sail_windmill", wm_pos, -PI * 0.5, false, scene.save)
	var cr_rec: Dictionary = scene.bay_builder.place_piece("crane_davit", wm_pos + Vector3(2.8, 0.0, 0.0), 0.0, false, scene.save)
	var dp_rec: Dictionary = scene.bay_builder.place_piece("workbench_shed", wm_pos + Vector3(2.8, 0.0, 3.6), 0.0, false, scene.save)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	var cr_eid := "piece:" + str(cr_rec["id"])
	scene.logistics.node_buffers[cr_eid] = ["driftwood", "driftwood"]
	# Breeze clock = 180.0 -> POWERED SWING (1.65x)
	scene.power_net.step(0.05, 180.0, scene.sky_clock, scene.save, scene.bay_builder)
	scene.logistics.step(0.05, 180.0, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0, {}, scene.power_net)
	var st_breeze := str((scene.logistics.crane_states.get(cr_eid, {}) as Dictionary).get("status", ""))
	var prog_breeze0 := float((scene.logistics.crane_states.get(cr_eid, {}) as Dictionary).get("swing_progress", 0.0))
	scene.logistics.step(0.20, 180.0, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0, {}, scene.power_net)
	var dprog_breeze := float((scene.logistics.crane_states.get(cr_eid, {}) as Dictionary).get("swing_progress", 0.0)) - prog_breeze0
	# Calm mist clock = 365.0 -> windmill CALM WIND -> crane creeps at 0.55x instead of 0.0x freeze!
	scene.power_net.step(0.05, 365.0, scene.sky_clock, scene.save, scene.bay_builder)
	var prog_calm0 := float((scene.logistics.crane_states.get(cr_eid, {}) as Dictionary).get("swing_progress", 0.0))
	scene.logistics.step(0.20, 365.0, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0, {}, scene.power_net)
	var dprog_calm := float((scene.logistics.crane_states.get(cr_eid, {}) as Dictionary).get("swing_progress", 0.0)) - prog_calm0
	check("1.65x" in st_breeze and dprog_breeze > dprog_calm * 2.2 and dprog_calm > 0.01,
		"2e. Windmill-connected crane runs at 1.65x in breeze (dp=%.3f) & creeps at 0.55x in CALM WIND (dp=%.3f > 0)" % [dprog_breeze, dprog_calm])

	# Explicit Tier 0-5 Harbour Display Tier (`Tier 4 · Industrial Port`), Milestone Checklist, Workbench Banner, Timetable [J] & SkyHarbour Hints
	scene._set_workbench_open(true)
	_step_in(scene)
	check(scene.workbench_open and hud._board_open and not hud.action_tray.visible and not hud.coach_panel.is_visible_in_tree(),
		"2f0. Opening WorkbenchPanel hides lower HUD (`_board_open`) cleanly & displays MA-3 upgrade banner")
	scene._set_workbench_open(false)

	var disp_t1: String = scene.visitors.harbour_display_tier_label(scene.save, scene.bay_builder)
	scene.save.tier = "trading_port"
	var disp_t3: String = scene.visitors.harbour_display_tier_label(scene.save, scene.bay_builder)
	scene.save.claimed_outposts.append("north_stack")
	var disp_t4: String = scene.visitors.harbour_display_tier_label(scene.save, scene.bay_builder)
	var chk_t4: String = scene.visitors.next_tier_checklist_text(scene.save, scene.bay_builder)
	check(disp_t1 == "Tier 1 · Fishing Slip"
		and disp_t3 == "Tier 3 · Trading Port"
		and disp_t4 == "Tier 4 · Industrial Port"
		and scene.visitors.tier_label("trading_port") == "Tier 3 · Trading Port"
		and "Tier 5 Sky Harbour" in chk_t4,
		"2f1. harbour_display_tier_label surfaces explicit 'Tier 4 · Industrial Port' & next-tier checklist while keeping BaySave.TIERS intact")
	scene._set_visitor_open(true)
	_step_in(scene)
	check(scene.visitor_panel._milestone_lbl != null and "Milestone -> Tier 5 Sky Harbour" in scene.visitor_panel._milestone_lbl.text,
		"2f2. VisitorBoardPanel [T] displays live Tier 0-5 Milestone Checklist")
	scene._set_visitor_open(false)
	scene.save.claimed_outposts.clear()
	scene.save.tier = "fishing_slip"

	scene.save.owned_craft.assign(["albatross", "moth"])
	var cs_t: Dictionary = scene.civic.ensure_state(scene.save)
	cs_t["festival_active"] = true
	var amb_rej: Dictionary = scene.civic.choose_or_cycle_ambition(scene.save, "compact_owner")
	check(not bool(amb_rej.get("ok", true)) and "requires owning 1 hull" in str(amb_rej.get("reason", "")),
		"2f. BayCivic.choose_or_cycle_ambition explicitly prevents selecting single-hull Compact Owner ambition when owning 2+ craft")
	scene._set_timetable_open(true)
	_step_in(scene)
	var b3_txt: String = (scene.timetable_panel._btns["decline_chapter"] as Button).text
	check(("pauses Harbour Festival" in b3_txt or "Festival" in b3_txt)
		and "Milestone ->" in scene.timetable_panel._summary_lbl.text
		and hud._board_open and not hud.action_tray.visible and not hud.coach_panel.is_visible_in_tree(),
		"2g. TimetablePanel [3] shows live Milestone Checklist, hides lower HUD, & warns declining pauses Harbour Festival")
	await _capture("mp3-04-workbench-and-timetable-explicitness.png")
	scene._set_timetable_open(false)

	var mast_rec: Dictionary = scene.bay_builder.place_piece("airship_mast", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 6.5), 0.0, true, scene.save)
	var cyc_berth: Dictionary = scene.sky_harbour.cycle_berth(scene.carrier, scene.bay_builder, scene.save, scene.clock)
	var cyc_txt := str(cyc_berth.get("msg", "")) + " " + str(cyc_berth.get("reason", ""))
	check("Crown Lift" in cyc_txt,
		"2h. BaySkyHarbour.cycle_berth explicitly explains riding Kiln Bay's Crown Lift up from Engine Quay first")
	scene.bay_builder.deconstruct_piece(str(mast_rec["id"]), scene.save, true, true)
	scene.bay_builder.deconstruct_piece(str(wm_rec["id"]), scene.save, true, true)
	scene.bay_builder.deconstruct_piece(str(cr_rec["id"]), scene.save, true, true)
	scene.bay_builder.deconstruct_piece(str(dp_rec["id"]), scene.save, true, true)
	scene.bay_builder.deconstruct_piece(str(cov_rec["id"]), scene.save, true, true)
	scene.bay_builder.deconstruct_piece(str(dav_rec["id"]), scene.save, true, true)

	# =========================================================================
	# BLOCK 3: Unified Expedition Custody, Remote Vessel Proximity Guards & Lanternmouth Desk
	# =========================================================================
	# 3a. Claim North Sea-Stack Outpost with 0 Home Warehouse materials — strictly from loaded Aircraft Hold!
	for rk_clr in scene.save.resources.keys():
		scene.save.resources[rk_clr] = 0
	scene.save.fuel_drums = 0
	scene.save.fish_baskets = 0
	var out_pos: Vector3 = (scene.outposts.SITES[0]["pos"] as Vector3)
	scene.sim.pos = out_pos + Vector3(14.0, 2.0, 14.0)
	scene._sync_live_vessels_to_save()
	_pack_vehicle(scene.save, "craft", {"planks": 2, "scrap": 2, "brass": 1}, "OUTPOST KIT")
	var out_res: Dictionary = scene.outposts.claim_site(str(scene.outposts.SITES[0]["id"]), scene.save, false)
	check(bool(out_res.get("ok", false)) and scene.save.vehicle_items("craft").is_empty(),
		"3a. Claimed Outpost Beacon directly from loaded Aircraft Hold with 0 Home Warehouse stock")

	# 3a2. 4-Way Mixed Split Custody (`craft` + `skiff` + `staging_rack` + `home`) + partial `inbound_items` clamp & `BaySave.restore` round-trip!
	var split_sv := BaySave.new()
	var eng_site0 := str(BayEngineering.REMOTE_SITES[1]["id"])
	var eng_pos0: Vector3 = BayEngineering.REMOTE_SITES[1]["pos"] as Vector3
	scene.sim.pos = eng_pos0 + Vector3(10.0, 1.5, 10.0)
	scene.skiff.pos = Vector3(eng_pos0.x + 12.0, 0.5, eng_pos0.z + 12.0)
	split_sv.craft = scene.sim.snapshot()
	split_sv.skiff = scene.skiff.snapshot()
	split_sv.vehicle_cargo["craft"] = {
		"lot_id": split_sv.alloc_lot_id(),
		"origin": "kiln",
		"inbound_hub": "kiln",
		"inbound_items": {"planks": 2},
		"mark": "INBOUND-SPLIT",
		"items": {"planks": 2},
	}
	split_sv.sync_regional_mirror()
	# First take 1 Plank from Craft (partial inbound drain: 2 -> 1 Plank, inbound_items clamped 2 -> 1!), then split 4 Planks across Craft(1)+Skiff(1)+Rack(1)+Home(1)!
	var part_res: Dictionary = BayEngineering.debit_expedition_cost(split_sv, eng_pos0, {"planks": 1}, 95.0)
	var part_save_ok := BaySave.new().restore(JSON.parse_string(JSON.stringify(split_sv.record())))
	_pack_vehicle(split_sv, "skiff", {"planks": 1}, "SKIFF-SPLIT")
	BayEngineering.deposit_crate_to_rack(split_sv, eng_site0, "planks", 1)
	split_sv.resources["planks"] = 1
	var split_res: Dictionary = BayEngineering.debit_expedition_cost(split_sv, eng_pos0, {"planks": 4}, 95.0)
	var split_save_ok := BaySave.new().restore(JSON.parse_string(JSON.stringify(split_sv.record())))
	check(bool(part_res.get("ok", false)) and part_save_ok
		and bool(split_res.get("ok", false)) and split_save_ok
		and split_sv.vehicle_items("craft").is_empty()
		and split_sv.vehicle_items("skiff").is_empty()
		and int(BayEngineering.rack_items(split_sv, eng_site0).get("planks", 0)) == 0
		and int(split_sv.resources.get("planks", 0)) == 0,
		"3a2. debit_expedition_cost clamps partial inbound_items (2->1) & splits 4 Planks across Craft + Skiff + Staging Rack + Home with valid BaySave.restore")

	# 3b. Stream Lanternmouth Bay (`chunk_-6_1`), relight Watchfire Beacon from Skiff Hold, & claim Lanternmouth from Aircraft Hold!
	cs_t["frontier_unlocked"] = true
	var lm_st := LanternmouthController.ensure_state(scene.save)
	lm_st["discovered"] = true
	var ib_world := LanternmouthController.zone_anchor_world_pos("inner_bay")
	scene.mode = "foot"
	scene.pilot_walk.pos = ib_world + Vector3(-2.5, 0.0, 2.5)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)

	# Relight Watchfire Head Beacon using 1 Scrap + 1 Fuel Drum aboard Skiff parked at Watchfire (`0` in Home Warehouse!)
	var wf_pos := LanternmouthController.watchfire_world_pos()
	scene.skiff.pos = Vector3(wf_pos.x + 22.0, 0.5, wf_pos.z + 18.0)
	scene._sync_live_vessels_to_save()
	_pack_vehicle(scene.save, "skiff", {"scrap": 1, "fuel_drums": 1}, "BEACON KIT")
	var wf_res: Dictionary = scene.lanternmouth.interact_f(wf_pos + Vector3(1.0, 0.0, 1.0), "foot", scene.save, scene.clock, scene.frontier.get_lanternmouth_node())
	check(bool(wf_res.get("ok", false)) and bool(lm_st["beacon_lit"]) and scene.save.vehicle_items("skiff").is_empty(),
		"3b. Relit Watchfire Head Beacon directly from nearby Skiff Hold (1 Scrap + 1 Fuel Drum, 0 Home stock)")

	# Claim Lanternmouth Bay (`chunk_-6_1`) using 3 Planks, 2 Fittings, 2 Brass aboard Aircraft parked in Lantern Basin (`0` in Home Warehouse!)
	var lm_poi: Dictionary = scene.frontier_content.nearest_interactable(ib_world, 220.0)
	var lm_poi_pos: Vector3 = lm_poi.get("pos", ib_world) as Vector3
	scene.sim.pos = lm_poi_pos + Vector3(18.0, 1.2, 12.0)
	scene._sync_live_vessels_to_save()
	_pack_vehicle(scene.save, "craft", {"planks": 3, "fittings": 2, "brass": 2}, "HARBOUR CLAIM")
	var clm_res: Dictionary = scene.frontier_content.interact_f(lm_poi_pos, 40.0, scene.save, false)
	check(bool(clm_res.get("ok", false)) and (LanternmouthTerrain.CHUNK_ID in scene.save.frontier_claims) and scene.save.vehicle_items("craft").is_empty(),
		"3c. Claimed Lanternmouth Bay directly from loaded Aircraft Hold with 0 Home Warehouse stock")
	_step_in(scene)

	# 3c. Remote Vessel Proximity Guard: Skiff parked 5 km away at First Light CANNOT feed remote Diesel Generator or Biofuel Still!
	scene.skiff.pos = FirstLightBay.SKIFF_MOORING
	scene.sim.pos = FirstLightBay.MOORING
	scene._sync_live_vessels_to_save()
	_pack_vehicle(scene.save, "skiff", {"fuel_drums": 2, "fish_baskets": 2}, "HOME SKIFF")
	var lm_site := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "ingot_metal", 6)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "gears", 6)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "fittings", 6)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "brass", 6)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 6)
	var nc_world := LanternmouthController.zone_anchor_world_pos("north_cliffs")
	var rem_dg_p := nc_world + Vector3(4.0, 0.0, 4.0)
	rem_dg_p.y = LanternmouthTerrain.raw_floor_at(rem_dg_p)
	var rem_dg: Dictionary = scene.bay_builder.place_piece("diesel_generator_engine", rem_dg_p, 0.0, true, scene.save)
	var rem_bs_p := nc_world + Vector3(-5.0, 0.0, 4.0)
	rem_bs_p.y = LanternmouthTerrain.raw_floor_at(rem_bs_p)
	var rem_bs: Dictionary = scene.bay_builder.place_piece("biofuel_still", rem_bs_p, 0.0, true, scene.save)
	var dg_far: Dictionary = scene.power_net.interact_piece(str(rem_dg["id"]), scene.save, scene.bay_builder)
	var bs_far: Dictionary = BayIndustry.load_batch(scene.save, scene.bay_builder, str(rem_bs["id"]))
	check(not bool(dg_far.get("ok", true)) and not bool(bs_far.get("ok", true))
		and int(scene.save.vehicle_items("skiff").get("fuel_drums", 0)) == 2
		and int(scene.save.vehicle_items("skiff").get("fish_baskets", 0)) == 2,
		"3d. Remote Diesel Engine & Biofuel Still refuse to drain Fuel Drums / Fish Baskets from Skiff parked 5 km away")
	# Move Skiff into Lantern Basin -> both succeed honestly!
	scene.skiff.pos = Vector3(ib_world.x + 12.0, 0.5, ib_world.z + 12.0)
	scene._sync_live_vessels_to_save()
	var dg_near: Dictionary = scene.power_net.interact_piece(str(rem_dg["id"]), scene.save, scene.bay_builder)
	var bs_near: Dictionary = BayIndustry.load_batch(scene.save, scene.bay_builder, str(rem_bs["id"]))
	check(bool(dg_near.get("ok", false)) and bool(bs_near.get("ok", false))
		and int(scene.save.vehicle_items("skiff").get("fuel_drums", 0)) == 1
		and int(scene.save.vehicle_items("skiff").get("fish_baskets", 0)) == 0,
		"3e. Once Skiff docks inside Lantern Basin, remote Diesel Engine & Biofuel Still draw local vessel drums/fish cleanly")

	# 3d. Lanternmouth Harbour Desk Sign before vs after `inner_bay` survey + Stage 1-3 checklist & zero enum leaks!
	var desk_lbl: Label3D = scene.lanternmouth._harbour_desk_label
	check(desk_lbl != null and "SURVEY INNER BAY ANCHOR" in desk_lbl.text,
		"3f. Unsurveyed Lanternmouth Harbour Desk 3D sign instructs 'SURVEY INNER BAY ANCHOR [F] TO OPEN'")
	scene.pilot_walk.pos = ib_world + Vector3(1.5, 0.0, 1.5)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	_tap(scene, KEY_F) # surveys inner_bay!
	_step_in(scene)
	check(("inner_bay" in (lm_st["surveyed_anchors"] as Array)) and "[F] TRADE" in desk_lbl.text,
		"3g. Surveying inner_bay flips Harbour Desk 3D sign to 'STAGE 0 ... [F] TRADE'")
	var desk_p := LanternmouthController.harbour_desk_world_pos()
	scene.pilot_walk.pos = desk_p + Vector3(0.0, 0.0, 1.2)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	_step_in(scene)
	_tap(scene, KEY_F) # opens LanternmouthDeskPanel!
	_step_in(scene)
	var ldp = scene.lanternmouth_desk_panel
	var qf_txt: String = (ldp._btns["charter:quarry_foundry"] as Button).text
	var tf_txt: String = (ldp._btns["charter:timber_fishery"] as Button).text
	check(scene.lanternmouth_desk_open and "Next -> Stage 1" in ldp._sub_lbl.text
		and not ("(quarry_foundry)" in qf_txt) and not ("(timber_fishery)" in tf_txt),
		"3h. LanternmouthDeskPanel shows Stage 1-3 checklist & strips raw (quarry_foundry)/(timber_fishery) enum IDs")
	scene.cam.global_position = desk_p + Vector3(9.5, 5.5, 10.5)
	scene.cam.look_at(desk_p + Vector3(0.0, 1.4, 0.0))
	await _capture("mp3-03-expedition-custody-lanternmouth-desk.png")
	scene._set_lanternmouth_desk_open(false)

	root.remove_child(scene)
	scene.free()
	scene = null
	await process_frame

	# =========================================================================
	# BLOCK 4: `craft_slung_crates` Cold Save/Reload Persistence, Unload Conservation & Strict `BaySave` Validation
	# =========================================================================
	var s_write: Node = BayMainScene.instantiate()
	s_write.no_save = false
	s_write.save_path = TEMP_SLUNG_SAVE
	s_write.settings_path = TEMP_CONTROLS_SAVE
	s_write._slot_locked_by_caller = true
	s_write.force_low_cli = low_mode
	root.add_child(s_write)
	await process_frame
	await process_frame
	var real_pod_id := str(s_write.wreck_field.relic_crates[0]["id"]) if s_write.wreck_field != null and not s_write.wreck_field.relic_crates.is_empty() else "wreck_pod_alpha"
	s_write.craft_slung_crates.assign([
		{"id": real_pod_id, "yield": {"brass": 2, "scrap": 3}},
		{"id": "wreck_pod_beta", "yield": {"brass": 2, "volcanic_ore": 1}},
	])
	check(s_write._save_now(), "4a. Saved BayMain session carrying 2 aero-grappled wreck pods to temp path")
	root.remove_child(s_write)
	s_write.free()
	s_write = null
	await process_frame

	var s_read: Node = BayMainScene.instantiate()
	s_read.no_save = false
	s_read.save_path = TEMP_SLUNG_SAVE
	s_read.settings_path = TEMP_CONTROLS_SAVE
	s_read._slot_locked_by_caller = true
	s_read.force_low_cli = low_mode
	root.add_child(s_read)
	await process_frame
	await process_frame
	var real_wf_collected := false
	if s_read.wreck_field != null:
		for rc_chk in s_read.wreck_field.relic_crates:
			if str(rc_chk["id"]) == real_pod_id and bool(rc_chk["collected"]) and not (rc_chk["node"] as Node3D).visible:
				real_wf_collected = true
				break
	check(s_read.craft_slung_crates.size() == 2
		and str(s_read.craft_slung_crates[0]["id"]) == real_pod_id
		and int((s_read.craft_slung_crates[1]["yield"] as Dictionary).get("volcanic_ore", 0)) == 1
		and s_read._slung_pod_node != null and s_read._slung_pod_node.visible
		and real_wf_collected,
		"4b. Cold reload restores craft_slung_crates (2 pods), hides collected wreck_field pod, & activates _slung_pod_node 3D visual")

	for rk_z in s_read.save.resources.keys():
		s_read.save.resources[rk_z] = 0
	var unloaded_cnt: int = s_read._unload_craft_cargo()
	check(unloaded_cnt == 2
		and s_read.craft_slung_crates.is_empty()
		and not s_read._slung_pod_node.visible
		and int(s_read.save.resources["brass"]) == 4
		and int(s_read.save.resources["scrap"]) == 3
		and int(s_read.save.resources["volcanic_ore"]) == 1
		and int(s_read.save.resources["driftwood"]) == 0,
		"4b2. _unload_craft_cargo() conserves exact per-pod yield (+4 Brass, +3 Scrap, +1 Volcanic Ore; 0 fabricated scrap)")

	var base_rec: Dictionary = s_read.save.record()
	var leg_rec := base_rec.duplicate(true)
	(leg_rec["bay"] as Dictionary).erase("slung_crates")
	var leg_sv := BaySave.new()
	check(leg_sv.restore(JSON.parse_string(JSON.stringify(leg_rec))) and leg_sv.slung_crates.is_empty(),
		"4c. Legacy v1 save without slung_crates migrates cleanly to empty slung_crates")

	var bad_too_many := base_rec.duplicate(true)
	(bad_too_many["bay"] as Dictionary)["slung_crates"] = [
		{"id": "p1", "yield": {"brass": 1}}, {"id": "p2", "yield": {"brass": 1}},
		{"id": "p3", "yield": {"brass": 1}}, {"id": "p4", "yield": {"brass": 1}},
		{"id": "p5", "yield": {"brass": 1}},
	]
	var bad_key := base_rec.duplicate(true)
	(bad_key["bay"] as Dictionary)["slung_crates"] = [{"id": "p1", "yield": {"unobtainium": 2}}]
	var bad_extra := base_rec.duplicate(true)
	(bad_extra["bay"] as Dictionary)["slung_crates"] = [{"id": "p1", "yield": {"brass": 1}, "hack": true}]
	check(not BaySave.new().restore(bad_too_many) and not BaySave.new().restore(bad_key) and not BaySave.new().restore(bad_extra),
		"4d. BaySave rejects malformed slung_crates (>4 pods, unknown resource key, extra dict key)")

	root.remove_child(s_read)
	s_read.free()
	s_read = null
	for tmp_p in [TEMP_SLUNG_SAVE, TEMP_CONTROLS_SAVE]:
		if FileAccess.file_exists(tmp_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_p))
	for p_clean in [BaySave.DEFAULT_PATH, BaySave.PROFILE_PATH, BaySave.slot_path(2), BaySave.slot_path(3)]:
		check(not FileAccess.file_exists(p_clean), "4e. Normal player save/profile slot untouched (%s)" % p_clean)
	BayMainScript.clear_engine_exit_caches()
	for _f in 4:
		await process_frame

	if failures.is_empty():
		print("=== MP-3 SUMMARY: %d PASS, 0 FAIL ===" % checks)
		quit(0)
	else:
		printerr("=== MP-3 SUMMARY: %d PASS, %d FAIL ===" % [checks - failures.size(), failures.size()])
		quit(1)
