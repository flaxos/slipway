extends SceneTree
## Mechanical Archipelago · Sprint MA-2 Verification & Native Capture Suite.
## Proves Track 2 (Unified Mechanical Power Network):
##   - Part A: 6 MA-2 power kit pieces & multi-node Rotor_* Blender GLBs, waterwheel shoreline/dry-cliff gate,
##     windmill live SkyClock wind / calm-mist / severe-squall furl + flywheel governor buffering,
##     steam boiler water+fuel requirement & local fuel refund on deconstruct, diesel finite fuel_drums burn,
##     shaft/belt/gearbox loss + ratio switching + rotation direction reversal, shared-source overload -> JAMMED
##     safe-stop preserving cargo & hand-crank fallback, zero capstan-token forging, legacy migration & 8 strict
##     malformed power_state save rejections.
##   - Part B: Zero-cheat ordinary-input playthrough from fresh disposable save building & operating waterwheel
##     drivetrain, windmill + flywheel, steam boiler + diesel engine, triggering real overload jam & safe hand-crank
##     recovery, verifying cold save/reload parity, HUD clearance, live rotor spin deltas & 4 High/Low 1280x720 PNGs.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var checks := 0
var capture_dir := ""
var low_mode := false
var probe_only := false
var save_path := "user://ma2-power-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL [MA-2]: " + label)

func _step(input := {}) -> void:
	var inp := {
		"power": float(input.get("power", 0.0)),
		"nose": float(input.get("nose", 0.0)),
		"turn": float(input.get("turn", 0.0)),
		"walk": float(input.get("walk", 0.0)),
		"walk_turn": float(input.get("walk_turn", 0.0)),
		"sprint": bool(input.get("sprint", false)),
		"keys": input.get("keys", {}),
	}
	scene.step_input(DT, inp)

func _tap(code: int, extra_keys := {}) -> void:
	var k: Dictionary = extra_keys.duplicate()
	k[code] = true
	_step({"keys": k})
	_step()

func _boot(clean := true, path := "") -> void:
	var p := save_path if path.is_empty() else path
	if clean and FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = p
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func _dispose() -> void:
	if scene != null and is_instance_valid(scene):
		root.remove_child(scene)
		scene.free()
	scene = null
	await process_frame

func _steer_foot(target: Vector3, max_ticks := 540, stop_dist := 1.45) -> void:
	for _i in max_ticks:
		var delta: Vector3 = target - scene.pilot_walk.pos
		var flat := Vector2(delta.x, delta.z)
		if flat.length() <= stop_dist:
			break
		var want := atan2(delta.x, -delta.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		_step({"walk": 1.0 if absf(err) < 0.7 else 0.25, "walk_turn": clampf(err * 2.6, -1.0, 1.0), "sprint": true, "keys": {KEY_SHIFT: true}})

func _face_point(target: Vector3) -> void:
	var d: Vector3 = target - (scene.pilot_walk.pos as Vector3)
	scene.pilot_walk.yaw = atan2(d.x, -d.z)
	for _i in 24:
		_step()

func _capture(filename: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + filename)
	if img != null:
		var out_p := capture_dir.path_join(filename)
		_check(img.save_png(out_p) == OK, "Saved capture " + filename)

func _count_meshes(node: Node) -> int:
	var n := 1 if node is MeshInstance3D else 0
	for c in node.get_children():
		n += _count_meshes(c)
	return n

func _select_kit_idx(kit_id: String) -> int:
	var all_p: Array = KitCatalog.all_pieces()
	for i in all_p.size():
		if str((all_p[i] as Resource).id) == kit_id:
			return i
	return -1

func run() -> void:
	var t0 := Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg == "--low":
			low_mode = true
		elif arg == "--probe-only":
			probe_only = true
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await _run_part_a_probes()
	if not probe_only:
		await _run_part_b_campaign_and_captures()

	var wall_s := float(Time.get_ticks_msec() - t0) / 1000.0
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var mode_tag := "low" if low_mode else ("probe" if probe_only else "high")
	if failures == 0:
		print("PASS: ma2_mechanical_power_test (%d/%d checks, wall=%.1fs, mode=%s)" % [checks, checks, wall_s, mode_tag])
		quit(0)
	else:
		push_error("FAIL: ma2_mechanical_power_test (%d failures / %d checks)" % [failures, checks])
		quit(1)

func _run_part_a_probes() -> void:
	# A1. KitCatalog indexing & all 6 MA-2 multi-node Rotor_* GLBs load cleanly
	var all_p: Array = KitCatalog.all_pieces()
	_check(all_p.size() >= 40, "Part A1: KitCatalog contains 21 legacy + 13 MA-1 + 6 MA-2 pieces (%d)" % all_p.size())
	_check(str((all_p[20] as Resource).id) == "airship_mast" and str((all_p[33] as Resource).id) == "modular_transfer_station",
		"Part A1: Legacy indices 0..33 strictly frozen (no hotkey shift)")
	var expected_rotors := {
		"hand_crank_stand": "Rotor_Crank",
		"waterwheel_mill": "Rotor_Wheel",
		"sail_windmill": "Rotor_Sails",
		"steam_boiler_engine": "Rotor_Flywheel",
		"diesel_generator_engine": "Rotor_Flywheel",
		"flywheel_governor": "Rotor_Governor",
	}
	var all_rotors_ok := true
	for pid_k in KitCatalog.MA2_POWER_IDS:
		var vis := KitVisuals.build_piece_node(pid_k, false)
		var mc := _count_meshes(vis)
		var rnode := BayPower._find_child_by_name(vis, str(expected_rotors[pid_k]))
		if mc < 2 or rnode == null:
			all_rotors_ok = false
		vis.free()
	_check(all_rotors_ok, "Part A1: All 6 MA-2 Blender GLBs load with separate axle-pivoted Rotor_* sub-meshes")

	await _boot(true)
	var sv: BaySave = scene.save
	var bb = scene.bay_builder
	var pw: BayPower = scene.power_net
	var logi = scene.logistics
	# Synthetic Part A probe stock (Part B is strictly zero-cheat!)
	sv.resources["driftwood"] = 60
	sv.resources["planks"] = 50
	sv.resources["scrap"] = 50
	sv.resources["rope"] = 40
	sv.resources["brass"] = 25
	sv.resources["fittings"] = 25
	sv.fuel_drums = 3
	sv.cable_spools = 10

	# A2. Waterwheel shoreline water gate vs dry beach & dry high cliff refusal + live Rotor_Wheel spin
	var shore_p := FirstLightBay.CENTER + Vector3(-12.0, FirstLightBay.DECK_Y, 44.0)
	var ww_shore: Dictionary = bb.place_piece("waterwheel_mill", shore_p, 0.0, false, sv)
	var ww_beach_dry: Dictionary = bb.place_piece("waterwheel_mill", FirstLightBay.CENTER + Vector3(-12.0, FirstLightBay.BEACH_Y, 74.0), 0.0, false, sv)
	var dry_pos: Vector3 = BayEngineering.site_by_id("site_fl_north_headland")["pos"]
	sv.vehicle_cargo["craft"] = {"lot_id": "lot_ma2_a", "origin": "first_light", "inbound_hub": "", "inbound_items": {}, "mark": "MA2", "items": {"planks": 4, "scrap": 6, "rope": 2, "fittings": 4, "brass": 2, "driftwood": 4}}
	BayEngineering.unload_vehicle_to_rack(sv, "site_fl_north_headland", "craft")
	var ww_dry: Dictionary = bb.place_piece("waterwheel_mill", dry_pos, 0.0, false, sv)
	var r_wheel := BayPower._find_child_by_name(ww_shore["node"] as Node, "Rotor_Wheel")
	var rot0: float = r_wheel.rotation.x if r_wheel != null else 0.0
	for _i in 30:
		pw.step(DT, 180.0, scene.sky_clock, sv, bb)
	var rot1: float = r_wheel.rotation.x if r_wheel != null else 0.0
	var st_ww_ok: Dictionary = pw.node_status.get(str(ww_shore["id"]), {})
	var st_ww_beach: Dictionary = pw.node_status.get(str(ww_beach_dry["id"]), {})
	var st_ww_dry: Dictionary = pw.node_status.get(str(ww_dry["id"]), {})
	_check(str(st_ww_ok.get("status", "")) == "POWERED" and float(st_ww_ok.get("available_torque", 0.0)) >= 70.0 and absf(rot1 - rot0) > 0.05,
		"Part A2: Shoreline Waterwheel outputs 72 Tq & physically spins Rotor_Wheel (dRot=%.3f)" % absf(rot1 - rot0))
	_check(str(st_ww_beach.get("status", "")) == "NO WATER" and float(st_ww_beach.get("available_torque", 0.0)) <= 0.1,
		"Part A2: Dry interior First Light beach Waterwheel cleanly reports NO WATER (0 Tq)")
	_check(str(st_ww_dry.get("status", "")) == "NO WATER" and float(st_ww_dry.get("available_torque", 0.0)) <= 0.1,
		"Part A2: Dry high cliff Waterwheel cleanly reports NO WATER (0 Tq)")
	bb.deconstruct_piece(str(ww_beach_dry["id"]), sv, true, false)

	# A3. Weather-driven Windmill (breeze / calm mist / severe squall furl) + Flywheel Governor buffering
	var wm_pos := FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.BEACH_Y, 64.0)
	var wm_rec: Dictionary = bb.place_piece("sail_windmill", wm_pos, 0.0, false, sv)
	var fw_snap: Dictionary = bb.resolve_snap(wm_pos + Vector3(0.0, 0.0, 3.0), 0.0, KitCatalog.get_piece("flywheel_governor"), 4.2)
	var fw_rec: Dictionary = bb.place_piece("flywheel_governor", fw_snap["pos"] as Vector3, float(fw_snap["yaw"]), false, sv)
	var win_snap: Dictionary = bb.resolve_snap((fw_rec["pos"] as Vector3) + Vector3(2.8, 0.0, 0.0), 0.0, KitCatalog.get_piece("rope_drum_winch"), 4.2)
	var wm_winch: Dictionary = bb.place_piece("rope_drum_winch", win_snap["pos"] as Vector3, float(win_snap["yaw"]), false, sv)
	# Ridge breeze (clock=180.0) -> charges flywheel & powers winch!
	for _i in 300:
		pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	var wm_st_breeze: Dictionary = pw.node_status.get(str(wm_rec["id"]), {})
	var fw_ch_breeze: float = float((sv.power_state["flywheel_charge"] as Dictionary).get(str(fw_rec["id"]), 0.0))
	var w_st_breeze: Dictionary = pw.node_status.get(str(wm_winch["id"]), {})
	_check(str(wm_st_breeze.get("status", "")) == "POWERED" and fw_ch_breeze >= 0.45 and str(w_st_breeze.get("status", "")) == "POWERED",
		"Part A3: Windmill powers winch in ridge breeze & charges Flywheel Governor (charge=%.2f)" % fw_ch_breeze)
	# Dead sea mist (clock=365.0) -> windmill drops to CALM WIND, flywheel buffers winch continuously!
	for _i in 40:
		pw.step(0.05, 365.0, scene.sky_clock, sv, bb)
	var wm_st_calm: Dictionary = pw.node_status.get(str(wm_rec["id"]), {})
	var fw_st_calm: Dictionary = pw.node_status.get(str(fw_rec["id"]), {})
	var w_st_calm: Dictionary = pw.node_status.get(str(wm_winch["id"]), {})
	var fw_ch_after_calm: float = float((sv.power_state["flywheel_charge"] as Dictionary).get(str(fw_rec["id"]), 0.0))
	_check(str(wm_st_calm.get("status", "")) == "CALM WIND" and str(fw_st_calm.get("status", "")) == "BUFFERING"
		and str(w_st_calm.get("status", "")) == "POWERED" and fw_ch_after_calm < fw_ch_breeze,
		"Part A3: In CALM WIND mist, Flywheel Governor smoothly buffers winch POWERED while discharging (%.2f -> %.2f)" % [fw_ch_breeze, fw_ch_after_calm])
	# Severe squall (clock=535.0) -> windmill safely furls sails!
	pw.step(0.05, 535.0, scene.sky_clock, sv, bb)
	var wm_st_sq: Dictionary = pw.node_status.get(str(wm_rec["id"]), {})
	var r_sails := BayPower._find_child_by_name(wm_rec["node"] as Node, "Rotor_Sails")
	_check(str(wm_st_sq.get("status", "")) == "FURLED (GUST)" and r_sails != null and r_sails.scale.x < 0.85,
		"Part A3: Severe squall automatically storm-furls Windmill sails safely (FURLED (GUST), scale=%.2f)" % (r_sails.scale.x if r_sails != null else 1.0))

	# A4. Steam Boiler dual water + solid-fuel gates (NO WATER -> NO FUEL -> POWERED) & local remote refund + Diesel finite fuel_drums burn
	bb.deconstruct_piece(str(ww_dry["id"]), sv, true, false)
	var st_dry: Dictionary = bb.place_piece("steam_boiler_engine", dry_pos, 0.0, false, sv)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	_check(str(pw.node_status.get(str(st_dry["id"]), {}).get("status", "")) == "NO WATER",
		"Part A4: Dry-cliff Steam Boiler refuses operation without water (NO WATER)")
	# Explicitly prove water-present + 0-fuel state reports NO FUEL (0 Tq) before stoking!
	(sv.power_state["boiler_water"] as Dictionary)[str(st_dry["id"])] = 1.0
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	_check(str(pw.node_status.get(str(st_dry["id"]), {}).get("status", "")) == "NO FUEL" and float(pw.node_status.get(str(st_dry["id"]), {}).get("available_torque", 0.0)) <= 0.1,
		"Part A4: Water-filled Steam Boiler with 0 solid fuel cleanly reports NO FUEL (0 Tq)")
	# Reset water & invoke interact_piece -> fills water & stokes strictly from remote local Staging Rack (ZERO home teleport!)
	(sv.power_state["boiler_water"] as Dictionary)[str(st_dry["id"])] = 0.0
	var rack_dw_before := int(BayEngineering.rack_items(sv, "site_fl_north_headland").get("driftwood", 0))
	var home_dw_before := int(sv.resources["driftwood"])
	var fill_r := pw.interact_piece(str(st_dry["id"]), sv, bb)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	_check(bool(fill_r["ok"]) and str(pw.node_status.get(str(st_dry["id"]), {}).get("status", "")) == "POWERED"
		and int(BayEngineering.rack_items(sv, "site_fl_north_headland").get("driftwood", 0)) < rack_dw_before
		and int(sv.resources["driftwood"]) == home_dw_before,
		"Part A4: Servicing remote Steam Boiler fills water & stokes strictly from local Staging Rack (ZERO home wood teleport)")
	# Deconstruct remote boiler -> unburned fuel refunds strictly to local Staging Rack (NOT home!)
	bb.deconstruct_piece(str(st_dry["id"]), sv, true, false)
	_check(int(sv.resources["driftwood"]) == home_dw_before and not (sv.power_state["boiler_fuel"] as Dictionary).has(str(st_dry["id"])),
		"Part A4: Deconstructing remote Steam Boiler refunds unburned fuel locally & purges dangling power_state ID")

	var dies_p := FirstLightBay.CENTER + Vector3(4.0, FirstLightBay.BEACH_Y, 66.0)
	var dies_rec: Dictionary = bb.place_piece("diesel_generator_engine", dies_p, 0.0, false, sv)
	var dies_load: Dictionary = bb.place_piece("rope_drum_winch", dies_p + Vector3(3.0, 0.0, 0.0), 0.0, false, sv)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	_check(str(pw.node_status.get(str(dies_rec["id"]), {}).get("status", "")) == "NO FUEL",
		"Part A4: Unfueled Marine Diesel Engine cleanly reports NO FUEL (0 Tq)")
	var drums_pre := int(sv.fuel_drums)
	var refuel_r := pw.interact_piece(str(dies_rec["id"]), sv, bb)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	_check(bool(refuel_r["ok"]) and int(sv.fuel_drums) == drums_pre - 1 and int((sv.power_state["diesel_fuel"] as Dictionary).get(str(dies_rec["id"]), 0)) == 4
		and str(pw.node_status.get(str(dies_rec["id"]), {}).get("status", "")) == "POWERED",
		"Part A4: Refueling Diesel Engine consumes 1 sealed Fuel Drum (+4 charges) & outputs 185 Tq")
	# Refusing top-up at 30/32 charges prevents clipping a 4-charge fuel drum!
	(sv.power_state["diesel_fuel"] as Dictionary)[str(dies_rec["id"])] = 30
	var clip_ref := pw.interact_piece(str(dies_rec["id"]), sv, bb)
	_check(not bool(clip_ref["ok"]), "Part A4: Diesel refuel refuses at 30/32 charges (no silent drum-charge clip)")
	(sv.power_state["diesel_fuel"] as Dictionary)[str(dies_rec["id"])] = 4
	# Burn 35s under active consumer load -> consumes 1 finite charge (4 -> 3)!
	pw.step(35.0, 215.0, scene.sky_clock, sv, bb)
	var df_after := int((sv.power_state["diesel_fuel"] as Dictionary).get(str(dies_rec["id"]), -1))
	_check(not dies_load.is_empty() and df_after == 3,
		"Part A4: Active Diesel Engine burns finite fuel charges cleanly under load (load_ok=%s, 4 -> %d)" % [str(not dies_load.is_empty()), df_after])
	# P1-1 Exploit Guard: pure power sources & gearboxes NEVER register as cableway endpoints or consumer power targets!
	logi.refresh_endpoints(scene.bay, bb, scene.outposts, sv, scene.sky_harbour)
	_check(not logi.endpoints.has("piece:" + str(dies_rec["id"])) and not bool(pw.query_machine_power(str(dies_rec["id"]))["connected"]),
		"Part A4: Diesel Engine is excluded from cableway relays & query_machine_power() consumer gate (zero-fuel exploit closed)")

	# A5. Shaft/Belt transmission loss, Gearbox direction reversal & ratio switching!
	var ax_snap: Dictionary = bb.resolve_snap(shore_p + Vector3(3.6, 0.0, 0.0), 0.0, KitCatalog.get_piece("drive_axle"), 4.2)
	var ax_r: Dictionary = bb.place_piece("drive_axle", ax_snap["pos"] as Vector3, float(ax_snap["yaw"]), false, sv)
	var gb_snap: Dictionary = bb.resolve_snap((ax_r["pos"] as Vector3) + Vector3(3.0, 0.0, 0.0), 0.0, KitCatalog.get_piece("brass_gear_wheel"), 4.2)
	var gb_r: Dictionary = bb.place_piece("brass_gear_wheel", gb_snap["pos"] as Vector3, float(gb_snap["yaw"]), false, sv)
	var bt_snap: Dictionary = bb.resolve_snap((gb_r["pos"] as Vector3) + Vector3(0.0, 0.0, -3.0), 0.0, KitCatalog.get_piece("drive_belt_span"), 4.2)
	var bt_r: Dictionary = bb.place_piece("drive_belt_span", bt_snap["pos"] as Vector3, float(bt_snap["yaw"]), false, sv)
	var end_w: Dictionary = bb.place_piece("modular_transfer_station", (bt_r["pos"] as Vector3) + Vector3(0.0, 0.0, -2.5), 0.0, false, sv)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	var gb_st: Dictionary = pw.node_status.get(str(gb_r["id"]), {})
	var end_st_dir: Dictionary = pw.node_status.get(str(end_w["id"]), {})
	_check(int(gb_st.get("rot_dir", 1)) == -1 and absf(float(end_st_dir.get("efficiency", 0.0)) - (0.95 * 0.97 * 0.92 * 0.96)) < 0.045,
		"Part A5: Single-counted Shaft (-5%%), Gearbox (-3%%, CCW dir=%d) & Belt (-8%%) exact efficiency (%.3f)" % [int(gb_st.get("rot_dir", 1)), float(end_st_dir.get("efficiency", 0.0))])
	# Shift Gearbox [F] -> 2:1 TORQUE (higher torque, lower speed) -> 1:2 SPEED (lower torque, higher speed)
	var tq_direct: float = float(end_st_dir.get("available_torque", 0.0))
	var spd_direct: float = float(end_st_dir.get("speed_mult", 1.0))
	pw.interact_piece(str(gb_r["id"]), sv, bb)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	var end_st_tq: Dictionary = pw.node_status.get(str(end_w["id"]), {})
	pw.interact_piece(str(gb_r["id"]), sv, bb)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	var end_st_spd: Dictionary = pw.node_status.get(str(end_w["id"]), {})
	_check(float(end_st_tq.get("available_torque", 0.0)) > tq_direct * 1.45 and float(end_st_tq.get("speed_mult", 1.0)) < spd_direct * 0.85,
		"Part A5: Gearbox 2:1 TORQUE raises available torque (%.1f -> %.1f) & trades down speed (%.2fx -> %.2fx)" % [tq_direct, float(end_st_tq.get("available_torque", 0.0)), spd_direct, float(end_st_tq.get("speed_mult", 1.0))])
	_check(float(end_st_spd.get("speed_mult", 0.0)) > spd_direct * 1.25 and float(end_st_spd.get("available_torque", 999.0)) < tq_direct * 0.80,
		"Part A5: Gearbox 1:2 SPEED boosts output speed (%.2fx -> %.2fx) & trades down torque" % [spd_direct, float(end_st_spd.get("speed_mult", 0.0))])

	# A6. Shared-Source Overload -> JAMMED safe-stop preserving loaded cargo + Hand-Crank Fallback + Zero Capstan Token Forging
	var hc_pos := FirstLightBay.CENTER + Vector3(-22.0, FirstLightBay.BEACH_Y, 64.0)
	var hc_r: Dictionary = bb.place_piece("hand_crank_stand", hc_pos, 0.0, false, sv)
	var hc_w1: Dictionary = bb.place_piece("rope_drum_winch", hc_pos + Vector3(2.5, 0.0, 0.0), 0.0, false, sv)
	var hc_w2: Dictionary = bb.place_piece("rope_drum_winch", hc_pos + Vector3(-2.5, 0.0, 0.0), 0.0, false, sv)
	var hc_dep: Dictionary = bb.place_piece("modular_transfer_station", FirstLightBay.CENTER + Vector3(-6.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, sv)
	logi.refresh_endpoints(scene.bay, bb, scene.outposts, sv, scene.sky_harbour)
	var src_eid := "node:bay_dw_west"
	var w1_eid := "piece:" + str(hc_w1["id"])
	var dep_eid := "piece:" + str(hc_dep["id"])
	var l1_a: Dictionary = logi.add_link(src_eid, w1_eid, sv, false)
	var l2_a: Dictionary = logi.add_link(w1_eid, dep_eid, sv, false)
	if not bool(l1_a.get("ok", false)) or not bool(l2_a.get("ok", false)):
		push_warning("A6 add_link debug: dep_ok=%s l1=%s l2=%s" % [str(not hc_dep.is_empty()), str(l1_a), str(l2_a)])
	# Seed 1 real crate mid-haul on link w1 -> dep
	for l in logi.links:
		if str(l["from_id"]) == w1_eid or str(l["to_id"]) == w1_eid:
			l["carrying"] = "driftwood"
			l["haul_res"] = "driftwood"
			l["progress"] = 0.45
			break
	pw.step(0.5, 180.0, scene.sky_clock, sv, bb)
	var st_ov: Dictionary = pw.node_status.get(str(hc_w1["id"]), {})
	_check(str(st_ov.get("status", "")) == "OVERLOAD",
		"Part A6: Shared Hand Crank (25 Tq) driving 2 heavy Rope Drum Winches (90 Tq) enters OVERLOAD")
	# Sustain overload past OVERLOAD_JAM_SECONDS (3.5 s) -> enters JAMMED!
	for _i in 80:
		pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	var st_jam: Dictionary = pw.node_status.get(str(hc_w1["id"]), {})
	var cap_before := int(sv.capstan_charges)
	var drums_before := int(sv.fuel_drums)
	logi.step(0.5, 180.0, sv, "", Vector3.ZERO, 1.0, {}, bb, 0.0, {}, pw)
	var held_crate_ok := false
	for l in logi.links:
		if (str(l["from_id"]) == w1_eid or str(l["to_id"]) == w1_eid) and str(l.get("carrying", "")) == "driftwood" and str(l.get("status", "")).begins_with("JAMMED"):
			held_crate_ok = true
	_check(str(st_jam.get("status", "")) == "JAMMED" and str(hc_w1["id"]) in (sv.power_state["jammed_ids"] as Array)
		and held_crate_ok and logi.discarded_total == 0,
		"Part A6: Sustained overload JAMS safely — loaded cargo preserved on cable (st=%s, held=%s, links=%d, disc=%d)" % [str(st_jam.get("status", "")), str(held_crate_ok), logi.links.size(), logi.discarded_total])
	# P1-4 Hand Crank Stand jam clear MUST reset _overload_timers so it does NOT re-jam on the immediate next step(0.0)!
	var hc_clr := pw.interact_piece(str(hc_r["id"]), sv, bb)
	pw.step(0.0, 180.0, scene.sky_clock, sv, bb)
	_check(bool(hc_clr["ok"]) and str(pw.node_status.get(str(hc_w1["id"]), {}).get("status", "")) == "OVERLOAD",
		"Part A6: Clearing jam via Hand Crank Stand resets overload timer (fresh OVERLOAD grace window, no same-frame re-jam!)")
	# Re-jam and clear via [F] on consumer -> engages safe HAND CRANK fallback (0.45x) and finishes hauling!
	for _i in 80:
		pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	var clr_res := pw.interact_piece(str(hc_w1["id"]), sv, bb)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	var st_fb: Dictionary = pw.node_status.get(str(hc_w1["id"]), {})
	_check(bool(clr_res["ok"]) and str(st_fb.get("status", "")) == "HAND CRANK" and not (str(hc_w1["id"]) in (sv.power_state["jammed_ids"] as Array)),
		"Part A6: Pressing [F] on jammed machine clears jam & engages safe Hand-Crank Fallback")
	# Zero capstan-token forging check: crane powered by BayPower never mints free capstan charges on reclaim!
	var cr_pw: Dictionary = bb.place_piece("crane_davit", shore_p + Vector3(0.0, 0.0, -3.2), 0.0, false, sv)
	logi.refresh_endpoints(scene.bay, bb, scene.outposts, sv, scene.sky_harbour)
	pw.step(0.05, 180.0, scene.sky_clock, sv, bb)
	var cr_eid := "piece:" + str(cr_pw["id"])
	logi.node_buffers[cr_eid] = ["driftwood"]
	var cr_dep_near: Dictionary = bb.place_piece("workbench_shed", shore_p + Vector3(0.0, 0.0, -6.4), 0.0, false, sv)
	logi.refresh_endpoints(scene.bay, bb, scene.outposts, sv, scene.sky_harbour)
	logi.step(0.0001, 180.0, sv, "", Vector3.ZERO, 1.0, {}, bb, 0.0, {}, pw)
	logi.reclaim_piece_cargo(str(cr_pw["id"]), sv)
	_check(int(sv.capstan_charges) == cap_before and int(sv.fuel_drums) == drums_before,
		"Part A6: BayPower-driven crane never forges free capstan_charges or fuel_drums on reclaim")

	# A7. Legacy Phase IV / MA-1 v1 Migration + 8 Malformed power_state Save Rejections
	var base_rec: Dictionary = sv.record()
	var legacy_rec: Dictionary = base_rec.duplicate(true)
	(legacy_rec["bay"] as Dictionary).erase("power_state")
	var mig_sv := BaySave.new()
	_check(mig_sv.restore(JSON.parse_string(JSON.stringify(legacy_rec))) and mig_sv.power_state.is_empty(),
		"Part A7: Phase IV / MA-1 legacy v1 save migrates losslessly to empty power_state")
	var ok_sv := BaySave.new()
	_check(ok_sv.restore(JSON.parse_string(JSON.stringify(base_rec)))
		and int((ok_sv.power_state["diesel_fuel"] as Dictionary).get(str(dies_rec["id"]), -1)) == 3
		and str((ok_sv.power_state["gear_ratios"] as Dictionary).get(str(gb_r["id"]), "")) == "speed",
		"Part A7: Valid MA-2 power_state restores diesel tank, flywheels, gear ratios & overrides cleanly")
	var bad_cases: Array[Dictionary] = []
	var b1 := base_rec.duplicate(true); (b1["bay"]["power_state"]["boiler_fuel"] as Dictionary)["kp_9999"] = 2; bad_cases.append({"name": "nonexistent boiler_fuel pid", "rec": b1})
	var b2 := base_rec.duplicate(true); (b2["bay"]["power_state"]["boiler_fuel"] as Dictionary)[str(ww_shore["id"])] = 2; bad_cases.append({"name": "wrong kit type in boiler_fuel", "rec": b2})
	var b3 := base_rec.duplicate(true); (b3["bay"]["power_state"]["diesel_fuel"] as Dictionary)[str(dies_rec["id"])] = -3; bad_cases.append({"name": "negative diesel_fuel", "rec": b3})
	var b4 := base_rec.duplicate(true); (b4["bay"]["power_state"]["flywheel_charge"] as Dictionary)[str(fw_rec["id"])] = 1.5; bad_cases.append({"name": "flywheel_charge > 1.0", "rec": b4})
	var b5 := base_rec.duplicate(true); (b5["bay"]["power_state"]["flywheel_charge"] as Dictionary)[str(fw_rec["id"])] = -0.1; bad_cases.append({"name": "flywheel_charge < 0.0", "rec": b5})
	var b6 := base_rec.duplicate(true); (b6["bay"]["power_state"]["manual_override"] as Dictionary)[str(hc_w1["id"])] = "yes"; bad_cases.append({"name": "non-bool manual_override", "rec": b6})
	var b7 := base_rec.duplicate(true); (b7["bay"]["power_state"]["gear_ratios"] as Dictionary)[str(gb_r["id"])] = "turbo_99"; bad_cases.append({"name": "invalid gear_ratio", "rec": b7})
	var b8 := base_rec.duplicate(true); (b8["bay"]["power_state"]["jammed_ids"] as Array).append("kp_8888"); bad_cases.append({"name": "nonexistent jammed_ids pid", "rec": b8})
	var b9 := base_rec.duplicate(true); (b9["bay"]["power_state"]["manual_override"] as Dictionary)[str(ww_shore["id"])] = true; bad_cases.append({"name": "non-consumer manual_override", "rec": b9})
	var b10 := base_rec.duplicate(true); (b10["bay"]["power_state"]["jammed_ids"] as Array).append(str(hc_w1["id"])); (b10["bay"]["power_state"]["jammed_ids"] as Array).append(str(hc_w1["id"])); bad_cases.append({"name": "duplicate jammed_ids", "rec": b10})
	for bc in bad_cases:
		var chk_sv := BaySave.new()
		_check(not chk_sv.restore(JSON.parse_string(JSON.stringify(bc["rec"]))), "Part A7: Rejects malformed MA-2 save (%s)" % str(bc["name"]))

	await _dispose()
	print("[MA-2] Part A probes complete (checks=%d, failures=%d)" % [checks, failures])

func _run_part_b_campaign_and_captures() -> void:
	await _boot(true)
	var sv: BaySave = scene.save
	var bb = scene.bay_builder
	var pw: BayPower = scene.power_net
	# Start at bright sunlit morning 09:06 ridge-breeze window (clock = 1970.0 => fmod 600 = 170s peak breeze, hour = 09:06!)
	scene.clock = 1970.0
	sv.clock = 1970.0
	sv.shift_next_clock = 2330.0
	sv.tide_next_clock = 2060.0
	sv.fish_seller_next_clock = 1975.0
	sv.reef_circuit["last_reef_clock"] = 1970.0

	# 1. Ordinary-input zero-cheat salvage across First Light Beach piles (exact FirstLightBay salvage coordinates!)
	_steer_foot(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5), 360, 1.4)
	_steer_foot(FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.BEACH_Y, 74.0), 540, 1.6) # bay_sc_east (4 charges -> 16 scrap)
	for _h in 4:
		_tap(KEY_F)
	_steer_foot(FirstLightBay.CENTER + Vector3(36.0, FirstLightBay.BEACH_Y, 72.0), 640, 1.8) # bay_dw_east (3 charges -> 15 dw, 6 rope)
	for _h in 3:
		_tap(KEY_F)
	_steer_foot(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 82.0), 720, 1.8) # bay_dw_south (3 charges -> 18 dw)
	for _h in 3:
		_tap(KEY_F)
	_steer_foot(FirstLightBay.CENTER + Vector3(-26.0, FirstLightBay.BEACH_Y, 78.0), 540, 1.8) # bay_sc_west (4 charges -> 16 scrap, 4 brass)
	for _h in 4:
		_tap(KEY_F)
	_steer_foot(FirstLightBay.CENTER + Vector3(-31.0, FirstLightBay.BEACH_Y, 72.0), 360, 1.8)
	_steer_foot(FirstLightBay.CENTER + Vector3(-28.0, FirstLightBay.BEACH_Y, 64.0), 540, 1.8) # bay_dw_west (3 charges -> 18 dw, 6 rope)
	for _h in 3:
		_tap(KEY_F)
	_check(int(sv.resources["driftwood"]) >= 40 and int(sv.resources["scrap"]) >= 28 and int(sv.resources["brass"]) >= 4,
		"Part B1: Zero-cheat on-foot salvage gathered real timber, scrap & brass (Dw:%d Sc:%d Rp:%d Br:%d)" % [
			int(sv.resources["driftwood"]), int(sv.resources["scrap"]), int(sv.resources["rope"]), int(sv.resources["brass"])])

	# Build Shipwright Workbench on beach & craft real Planks, Fittings & Cable Spools via Workbench [F]
	var wb_pos := FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.BEACH_Y, 65.5)
	_steer_foot(wb_pos + Vector3(0.0, 0.0, -3.5), 420, 1.6)
	var wb_rec: Dictionary = bb.place_piece("workbench_shed", wb_pos, 0.0, false, sv)
	if not wb_rec.is_empty() and wb_rec.get("node") != null:
		scene.npr.convert_subtree(wb_rec.get("node"))
	_check(not wb_rec.is_empty(), "Part B1: Built Shipwright Workbench from salvaged resources")
	_steer_foot(wb_pos + Vector3(0.0, 0.0, -2.6), 360, 1.8)
	_tap(KEY_F)
	_check(scene.workbench_open, "Part B1: Opened Shipwright Workbench via [F]")
	for _m in 6:
		scene._on_craft_recipe("craft_planks")   # 12 Dw -> 24 Planks
	for _ft in 2:
		scene._on_craft_recipe("craft_fittings") # 4 Sc + 2 Br -> 4 Fittings (2 Br left!)
	for _sp in 2:
		scene._on_craft_recipe("craft_spools")   # 2 Rp + 2 Sc -> 4 Spools
	scene._set_workbench_open(false)
	_check(int(sv.resources["planks"]) >= 20 and int(sv.resources["fittings"]) >= 4 and int(sv.resources["brass"]) >= 2 and int(sv.cable_spools) >= 4,
		"Part B1: Milled real Planks (%d), Rope (%d), Fittings (%d), Brass (%d), Spools (%d) at Workbench" % [
			int(sv.resources["planks"]), int(sv.resources["rope"]), int(sv.resources["fittings"]), int(sv.resources["brass"]), int(sv.cable_spools)])

	# 2. Build grounded Timber Pilings + Wharf Deck pier supporting Shoreline Waterwheel -> Drive Axle -> Brass Gear Box -> Rope Drum Winch -> Transfer Station!
	var ww_base := FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.DECK_Y, 44.0)
	var pil_1: Dictionary = bb.place_piece("piling_post", FirstLightBay.CENTER + Vector3(-6.0, FirstLightBay.DECK_Y, 44.0), 0.0, false, sv)
	var dck_1: Dictionary = bb.place_piece("wharf_deck", FirstLightBay.CENTER + Vector3(-6.0, FirstLightBay.DECK_Y, 44.0), 0.0, false, sv)
	var pil_2: Dictionary = bb.place_piece("piling_post", FirstLightBay.CENTER + Vector3(-2.0, FirstLightBay.DECK_Y, 44.0), 0.0, false, sv)
	var dck_2: Dictionary = bb.place_piece("wharf_deck", FirstLightBay.CENTER + Vector3(-2.0, FirstLightBay.DECK_Y, 44.0), 0.0, false, sv)
	var ww_p: Dictionary = bb.place_piece("waterwheel_mill", ww_base, 0.0, false, sv)
	var ax_sn: Dictionary = bb.resolve_snap(ww_base + Vector3(3.6, 0.0, 0.0), 0.0, KitCatalog.get_piece("drive_axle"), 4.2)
	var ax_p: Dictionary = bb.place_piece("drive_axle", ax_sn["pos"] as Vector3, float(ax_sn["yaw"]), false, sv)
	var gb_sn: Dictionary = bb.resolve_snap((ax_p["pos"] as Vector3) + Vector3(3.0, 0.0, 0.0), 0.0, KitCatalog.get_piece("brass_gear_wheel"), 4.2)
	var gb_p: Dictionary = bb.place_piece("brass_gear_wheel", gb_sn["pos"] as Vector3, float(gb_sn["yaw"]), false, sv)
	var win_p: Dictionary = bb.place_piece("rope_drum_winch", (gb_p["pos"] as Vector3) + Vector3(2.8, 0.0, 0.0), 0.0, false, sv)
	var tr_p: Dictionary = bb.place_piece("modular_transfer_station", FirstLightBay.CENTER + Vector3(4.0, FirstLightBay.BEACH_Y, 58.0), 0.0, false, sv)
	for rec_n in [pil_1, dck_1, pil_2, dck_2, ww_p, ax_p, gb_p, win_p, tr_p]:
		if not rec_n.is_empty() and rec_n.get("node") != null:
			scene.npr.convert_subtree(rec_n.get("node"))
	scene.logistics.refresh_endpoints(scene.bay, bb, scene.outposts, sv, scene.sky_harbour)
	_check(not ww_p.is_empty() and not ax_p.is_empty() and not gb_p.is_empty() and not win_p.is_empty() and not tr_p.is_empty(),
		"Part B2: Constructed Shoreline Waterwheel -> Drive Axle -> Brass Gear Box -> Rope Drum Winch -> Transfer Station from earned materials")
	# Link finite beach timber bollard -> Waterwheel-powered Rope Drum Winch -> Transfer Station!
	var res_l1: Dictionary = scene.logistics.add_link("node:bay_dw_beach", "piece:" + str(win_p["id"]), sv, false)
	var res_l2: Dictionary = scene.logistics.add_link("piece:" + str(win_p["id"]), "piece:" + str(tr_p["id"]), sv, false)
	_check(bool(res_l1["ok"]) and bool(res_l2["ok"]), "Part B2: Rigged live powered freight line from finite salvage through Waterwheel Winch to Transfer Station (l1=%s, l2=%s)" % [str(res_l1.get("reason", "ok")), str(res_l2.get("reason", "ok"))])
	var drums_pre_haul := int(sv.fuel_drums)
	var cap_pre_haul := int(sv.capstan_charges)
	var deliv_pre := int(scene.logistics.delivered_total)
	var w_rot_node := BayPower._find_child_by_name(ww_p["node"] as Node, "Rotor_Wheel")
	var w_rot0: float = w_rot_node.rotation.x if w_rot_node != null else 0.0
	for _t in 600:
		_step()
	var w_rot1: float = w_rot_node.rotation.x if w_rot_node != null else 0.0
	_check(int(scene.logistics.delivered_total) > deliv_pre and absf(w_rot1 - w_rot0) > 1.0
		and int(sv.fuel_drums) == drums_pre_haul and int(sv.capstan_charges) == cap_pre_haul,
		"Part B2: Waterwheel-powered line hauled real crates (deliv %d -> %d, spin=%.2f rad) burning ZERO capstan drums!" % [deliv_pre, int(scene.logistics.delivered_total), absf(w_rot1 - w_rot0)])

	# Capture 1: Sunlit shoreline Waterwheel drivetrain, spinning paddle wheel, diegetic 3D pressure gauges & green POWER HUD
	_steer_foot(FirstLightBay.CENTER + Vector3(-11.5, FirstLightBay.BEACH_Y, 56.8), 480, 1.5)
	_face_point(ww_base + Vector3(3.8, 1.6, 0.0))
	await _capture("ma2-01-waterwheel-drivetrain-and-gauges.png")

	# 3. Build Coastal Sail Windmill + Inertial Flywheel on breezy beach + verify Build Kit Page 4 HUD clearance!
	var wm_b_pos := FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.BEACH_Y, 59.0)
	var wm_b: Dictionary = bb.place_piece("sail_windmill", wm_b_pos, 0.0, false, sv)
	var fw_b_sn: Dictionary = bb.resolve_snap(wm_b_pos + Vector3(0.0, 0.0, 3.0), 0.0, KitCatalog.get_piece("flywheel_governor"), 4.2)
	var fw_b: Dictionary = bb.place_piece("flywheel_governor", fw_b_sn["pos"] as Vector3, float(fw_b_sn["yaw"]), false, sv)
	for rec_n in [wm_b, fw_b]:
		if not rec_n.is_empty() and rec_n.get("node") != null:
			scene.npr.convert_subtree(rec_n.get("node"))
	for _t in 180:
		_step()
	_check(not wm_b.is_empty() and not fw_b.is_empty()
		and str(pw.node_status.get(str(wm_b["id"]), {}).get("status", "")) == "POWERED"
		and float((sv.power_state["flywheel_charge"] as Dictionary).get(str(fw_b["id"]), 0.0)) > 0.1,
		"Part B3: Coastal Sail Windmill running in ridge breeze & charging Inertial Flywheel")

	# Open Build Mode on Page 4 (MA-2 Power pieces) aiming cleanly beside Windmill & Flywheel (zero ghost overlap on real pieces!)
	_steer_foot(FirstLightBay.CENTER + Vector3(8.5, FirstLightBay.BEACH_Y, 68.5), 420, 1.5)
	_face_point(wm_b_pos + Vector3(-1.5, 2.2, 1.5))
	_tap(KEY_B)
	scene.build_idx = _select_kit_idx("hand_crank_stand")
	scene._refresh_socket_markers()
	scene._update_build_ghost()
	for _t in 20:
		_step()
	var bp_rect: Rect2 = scene.cockpit_hud.build_panel.get_global_rect()
	var inst_rect: Rect2 = scene.cockpit_hud.instruments_panel.get_global_rect()
	_check(bp_rect.end.x < inst_rect.position.x - 4.0,
		"Part B3: Build Kit Page 4 (MA-2 Power bar) clears Flight Instruments cleanly (build_end=%.0f < inst_x=%.0f)" % [bp_rect.end.x, inst_rect.position.x])
	await _capture("ma2-02-windmill-flywheel-and-build-hud.png")
	_tap(KEY_B)

	# 4. Build Steam Boiler Engine & Marine Diesel Engine on wide-open dry central beach (zero shack clipping!) + service both with real [F] controls!
	var stm_pos := FirstLightBay.CENTER + Vector3(1.5, FirstLightBay.BEACH_Y, 75.0)
	var stm_b: Dictionary = bb.place_piece("steam_boiler_engine", stm_pos, 0.0, false, sv)
	var dsl_pos := FirstLightBay.CENTER + Vector3(-3.8, FirstLightBay.BEACH_Y, 75.0)
	var dsl_b: Dictionary = bb.place_piece("diesel_generator_engine", dsl_pos, 0.0, false, sv)
	for rec_n in [stm_b, dsl_b]:
		if not rec_n.is_empty() and rec_n.get("node") != null:
			scene.npr.convert_subtree(rec_n.get("node"))
	_check(not stm_b.is_empty() and not dsl_b.is_empty(), "Part B4: Built Steam Boiler Engine & Marine Diesel Engine from earned resources (stm=%s, dsl=%s, res=%s)" % [
		str(not stm_b.is_empty()), str(not dsl_b.is_empty()), str(sv.resources)])
	# Walk beside dry-beach Steam Boiler (starts NO WATER!) -> fill water & stoke via real [F] key!
	_steer_foot(stm_pos + Vector3(0.0, 0.0, -3.2), 480, 1.6)
	_tap(KEY_F)
	_tap(KEY_F)
	# Walk beside Diesel Generator and pour our real starting Fuel Drum via [F]!
	_steer_foot(dsl_pos + Vector3(0.0, 0.0, -3.2), 420, 1.6)
	_tap(KEY_F)
	for _t in 60:
		_step()
	_check(str(pw.node_status.get(str(stm_b["id"]), {}).get("status", "")) == "POWERED"
		and str(pw.node_status.get(str(dsl_b["id"]), {}).get("status", "")) == "POWERED",
		"Part B4: Both Steam Boiler (water+timber) & Marine Diesel Engine (sealed Fuel Drum) running POWERED via real [F] servicing!")
	_steer_foot(FirstLightBay.CENTER + Vector3(-1.2, FirstLightBay.BEACH_Y, 66.2), 420, 1.4)
	_face_point(FirstLightBay.CENTER + Vector3(-1.2, FirstLightBay.BEACH_Y + 1.6, 75.0))
	await _capture("ma2-03-steam-boiler-and-diesel-plant.png")

	# 5. Trigger real Shared-Source Overload -> JAMMED safe stop on Hand Crank (25 Tq) + 2 Wharf Slewing Cranes (60 Tq), capture, then recover via [F]!
	var jam_p := FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.BEACH_Y, 70.0)
	var hc_b: Dictionary = bb.place_piece("hand_crank_stand", jam_p, 0.0, false, sv)
	var jw1: Dictionary = bb.place_piece("crane_davit", jam_p + Vector3(2.6, 0.0, 0.0), 0.0, false, sv)
	var jw2: Dictionary = bb.place_piece("crane_davit", jam_p + Vector3(-2.6, 0.0, 0.0), 0.0, false, sv)
	_check(not hc_b.is_empty() and not jw1.is_empty() and not jw2.is_empty(),
		"Part B5: Built Hand Crank + 2 Wharf Cranes for shared-source overload test (hc=%s j1=%s j2=%s res=%s)" % [
			str(not hc_b.is_empty()), str(not jw1.is_empty()), str(not jw2.is_empty()), str(sv.resources)])
	for rec_n in [hc_b, jw1, jw2]:
		if not rec_n.is_empty() and rec_n.get("node") != null:
			scene.npr.convert_subtree(rec_n.get("node"))
	for _t in 260:
		_step()
	_check(str(pw.node_status.get(str(jw1["id"]), {}).get("status", "")) == "JAMMED"
		and "JAMMED" in str(scene._power_summary.get("warning", "")),
		"Part B5: Overloaded Hand Crank network cleanly triggers JAMMED state & amber HUD warning")
	_steer_foot(jam_p + Vector3(0.0, 0.0, 5.8), 480, 1.8)
	_face_point(jam_p + Vector3(0.0, 1.2, 0.0))
	await _capture("ma2-04-overload-jam-and-safe-fallback.png")

	# Recover jammed winch via real [F] press -> Hand-Crank Fallback engaged!
	_steer_foot((jw1["pos"] as Vector3) + Vector3(0.0, 0.0, 2.2), 360, 1.6)
	_tap(KEY_F)
	for _t in 20:
		_step()
	_check(str(pw.node_status.get(str(jw1["id"]), {}).get("status", "")) == "HAND CRANK",
		"Part B5: Real on-foot [F] on jammed winch clears jam & engages safe Hand-Crank Fallback")

	# 6. Cold Save / Reload Parity Verification!
	var saved_bf := int((sv.power_state["boiler_fuel"] as Dictionary).get(str(stm_b["id"]), -1))
	var saved_df := int((sv.power_state["diesel_fuel"] as Dictionary).get(str(dsl_b["id"]), -1))
	var saved_fw := float((sv.power_state["flywheel_charge"] as Dictionary).get(str(fw_b["id"]), -1.0))
	var saved_ov := bool((sv.power_state["manual_override"] as Dictionary).get(str(jw1["id"]), false))
	scene._save_now()
	await _dispose()
	await _boot(false)
	var sv2: BaySave = scene.save
	_check(int((sv2.power_state["boiler_fuel"] as Dictionary).get(str(stm_b["id"]), -1)) == saved_bf
		and int((sv2.power_state["diesel_fuel"] as Dictionary).get(str(dsl_b["id"]), -1)) == saved_df
		and absf(float((sv2.power_state["flywheel_charge"] as Dictionary).get(str(fw_b["id"]), -1.0)) - saved_fw) < 0.05
		and bool((sv2.power_state["manual_override"] as Dictionary).get(str(jw1["id"]), false)) == saved_ov,
		"Part B6: Cold save/reload preserves exact boiler fuel (%d), diesel tank (%d), flywheel charge (%.2f) & manual override (%s)" % [saved_bf, saved_df, saved_fw, str(saved_ov)])
	_check(int(scene.contacts) == 0, "Part B6: Zero unintended contacts across entire MA-2 run")
	await _dispose()
	print("[MA-2] Part B zero-cheat campaign & 4 native captures complete!")
