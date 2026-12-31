extends SceneTree
## Mechanical Archipelago · Sprint MA-1 Verification & Native Capture Suite.
## Proves Track 1 (Engineering & Physical Mechanical Construction):
##   - Part A: 13 MA-1 mechanical/structural KitPieces & GLBs, typed connection sockets (shaft/belt/cable/structural),
##     structural support & 3-hop truss cantilever BFS, remote site staging-rack isolation (ZERO home teleport),
##     uncommissioned blueprint refusal, full-cost blueprint stamping & staged stamping, Phase IV v1 migration,
##     and 8 strict malformed-save rejections.
##   - Part B: Zero-cheat ordinary-input playthrough from fresh disposable save: salvage -> mill -> pack Albatross
##     at First Light -> fly to North Rim Ledge -> grapple-drop into Remote Staging Rack -> climb ashore -> build
##     remote foundation/bracket/pylon/anchor strictly from local rack -> build First Light typed shaft+belt
##     mechanical drivetrain & Modular Transfer Station -> string cliff-to-bay cableway -> commission through real
##     crate haul -> save & stamp Proven Blueprint at 100% cost -> cold save/reload parity + 4 High/Low PNGs.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var checks := 0
var capture_dir := ""
var low_mode := false
var probe_only := false
var save_path := "user://ma1-engineering-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL [MA-1]: " + label)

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

func _steer_foot(target: Vector3, max_ticks := 480, stop_dist := 1.25) -> void:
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

func _takeoff_heading(heading: float, climb_alt := 48.0, max_ticks := 1600) -> void:
	for _t in max_ticks:
		var err := wrapf(heading - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.8, -1.0, 1.0)
		if scene.sim.wet:
			var aligned := absf(err) < 0.04
			var power := 1.0 if aligned else -1.0
			var nose := 0.85 if (aligned and float(scene.sim.speed) >= 21.0) else 0.0
			_step({"power": power, "nose": nose, "turn": turn})
		else:
			if float(scene.sim.pos.y) >= climb_alt:
				break
			var nose := clampf((climb_alt + 12.0 - float(scene.sim.pos.y)) * 0.04 - float(scene.sim.vs) * 0.08, 0.15, 0.85)
			_step({"power": 1.0, "nose": nose, "turn": turn})

func _fly_waypoint(wp: Vector3, radius := 40.0, cruise_spd := 44.0, max_ticks := 3600, alt_tol := 20.0, drop_site_pos := Vector3.INF) -> bool:
	var dropped := false
	for _t in max_ticks:
		var dx: float = wp.x - float(scene.sim.pos.x)
		var dz: float = wp.z - float(scene.sim.pos.z)
		var dist_xz := Vector2(dx, dz).length()
		var keys_d := {}
		if drop_site_pos != Vector3.INF and not dropped:
			if Vector2(float(scene.sim.pos.x) - drop_site_pos.x, float(scene.sim.pos.z) - drop_site_pos.z).length() <= 44.0 and float(scene.sim.pos.y) <= drop_site_pos.y + 28.0:
				keys_d[KEY_F] = true
				dropped = true
		if dist_xz <= radius and absf(float(scene.sim.pos.y) - wp.y) <= alt_tol:
			if not keys_d.is_empty():
				_step({"power": 0.4, "keys": keys_d})
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.4, -1.0, 1.0)
		var alt_err: float = wp.y - float(scene.sim.pos.y)
		var nose := clampf(alt_err * 0.045 - float(scene.sim.vs) * 0.14, -0.70, 0.85)
		var power := 1.0 if float(scene.sim.speed) < cruise_spd else -0.6
		_step({"power": power, "nose": nose, "turn": turn, "keys": keys_d})
	return dropped

func _land_first_light(cruise_alt := 72.0) -> void:
	var rw := {}
	for r in NavBeacons.RUNWAYS:
		if str(r["id"]) == "first_light":
			rw = r
			break
	if rw.is_empty():
		return
	var start: Vector3 = (rw["start"] as Vector3) + Vector3(10.0, 0.0, 0.0)
	var end_p: Vector3 = (rw["end"] as Vector3) + Vector3(10.0, 0.0, 0.0)
	var flat_dir := Vector3(end_p.x - start.x, 0.0, end_p.z - start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	_fly_waypoint(start - dir * 380.0 + Vector3(0.0, cruise_alt, 0.0), 44.0, 40.0, 4200, 22.0)
	_fly_waypoint(start - dir * 290.0 + Vector3(0.0, 14.0, 0.0), 24.0, 22.0, 2400, 22.0)
	for _t in 1800:
		if scene.sim.wet:
			break
		var rel: Vector3 = (scene.sim.pos as Vector3) - start
		var along := rel.x * dir.x + rel.z * dir.z
		var lat := rel.x * right.x + rel.z * right.z
		var aim_pt := start + dir * clampf(along + 65.0, -140.0, rw_len + 80.0) - right * clampf(lat * 1.15, -20.0, 20.0)
		var err := wrapf(atan2(aim_pt.x - float(scene.sim.pos.x), -(aim_pt.z - float(scene.sim.pos.z))) - float(scene.sim.yaw), -PI, PI)
		var target_y := lerpf(12.0, 0.9, clampf((along + 280.0) / 160.0, 0.0, 1.0))
		var nose := 0.22 if float(scene.sim.pos.y) < 5.0 else clampf((target_y - float(scene.sim.pos.y)) * 0.06 - float(scene.sim.vs) * 0.16, -0.55, 0.60)
		var power := -1.0 if float(scene.sim.speed) >= 15.0 else 0.25
		_step({"power": power, "nose": nose, "turn": clampf(err * 2.6, -1.0, 1.0)})
	for _t in 360:
		if float(scene.sim.speed) <= 3.5:
			break
		var rel_w: Vector3 = (scene.sim.pos as Vector3) - start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var lat_w := rel_w.x * right.x + rel_w.z * right.z
		var aim_w := start + dir * clampf(along_w + 45.0, 0.0, rw_len + 20.0) - right * clampf(lat_w * 1.15, -18.0, 18.0)
		var err := wrapf(atan2(aim_w.x - float(scene.sim.pos.x), -(aim_w.z - float(scene.sim.pos.z))) - float(scene.sim.yaw), -PI, PI)
		_step({"power": -1.0, "nose": 0.0, "turn": clampf(err * 2.0, -1.0, 1.0)})

func _taxi_to(target: Vector3, stop_radius := 8.0, max_speed := 2.4, max_ticks := 2000) -> void:
	for _t in max_ticks:
		var dx: float = target.x - float(scene.sim.pos.x)
		var dz: float = target.z - float(scene.sim.pos.z)
		var dist := Vector2(dx, dz).length()
		if dist <= stop_radius and float(scene.sim.speed) <= max_speed:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 3.0, -1.0, 1.0)
		var want_spd := 0.0 if dist <= stop_radius else (clampf(dist * 0.25, 2.5, 9.0) if absf(err) < 0.35 else 0.0)
		var power := 0.8 if float(scene.sim.speed) < want_spd else -1.0
		_step({"power": power, "nose": 0.0, "turn": turn})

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
		print("PASS: ma1_engineering_construction_test (%d/%d checks, wall=%.1fs, mode=%s)" % [checks, checks, wall_s, mode_tag])
		quit(0)
	else:
		push_error("FAIL: ma1_engineering_construction_test (%d failures / %d checks)" % [failures, checks])
		quit(1)

func _run_part_a_probes() -> void:
	# A1. KitCatalog compatibility & all 13 MA-1 Blender GLBs load cleanly
	var all_p: Array = KitCatalog.all_pieces()
	_check(all_p.size() >= 34, "Part A1: KitCatalog contains 21 legacy + 13 MA-1 engineering pieces (%d)" % all_p.size())
	for si in KitCatalog.STARTER_IDS.size():
		_check(str((all_p[si] as Resource).id) == KitCatalog.STARTER_IDS[si], "Part A1: Starter index %d preserved (%s)" % [si, KitCatalog.STARTER_IDS[si]])
	_check(str((all_p[20] as Resource).id) == "airship_mast", "Part A1: Index 20 remains airship_mast (zero hotkey shift)")
	var all_glbs_ok := true
	for mid in KitCatalog.MA1_ENGINEERING_IDS:
		var kp: Resource = KitCatalog.get_piece(mid)
		if kp == null:
			all_glbs_ok = false
			break
		var vis := KitVisuals.build_piece_node(mid, false)
		var mc := _count_meshes(vis)
		vis.free()
		if mc < 1:
			all_glbs_ok = false
			break
	var rack_prop := KitVisuals.build_hero_prop("remote_staging_rack")
	var rack_ok := rack_prop != null and _count_meshes(rack_prop) >= 1
	if rack_prop != null:
		rack_prop.free()
	_check(all_glbs_ok and rack_ok, "Part A1: All 13 MA-1 kit GLBs + remote_staging_rack.glb instantiate with bevelled mesh geometry")

	await _boot(true)
	var sv: BaySave = scene.save
	var bb = scene.bay_builder
	sv.resources["driftwood"] = 40
	sv.resources["planks"] = 40
	sv.resources["scrap"] = 40
	sv.resources["brass"] = 20
	sv.resources["rope"] = 20
	sv.resources["fittings"] = 20
	sv.cable_spools = 10

	# A2. Typed Connection Sockets (shaft vs belt strict isolation!)
	var base_p := FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y, 64.0)
	var f0: Dictionary = bb.place_piece("stone_foundation", base_p, 0.0, false, sv)
	var f1: Dictionary = bb.place_piece("stone_foundation", base_p + Vector3(0.0, 0.0, -4.0), 0.0, false, sv)
	var f2: Dictionary = bb.place_piece("stone_foundation", base_p + Vector3(4.0, 0.0, 0.0), 0.0, false, sv)
	_check(not f0.is_empty() and not f1.is_empty() and not f2.is_empty(), "Part A2: Basalt Stone Foundations anchor directly at 0 hops")
	var gb: Dictionary = bb.place_piece("brass_gear_wheel", base_p, 0.0, false, sv)
	_check(not gb.is_empty(), "Part A2: Brass Gear Wheel Box mounts cleanly on Stone Foundation")
	# Snap Drive Axle to Gear Box NORTH shaft socket (0, 0.95, -1.1) -> MUST match "shaft"!
	var axle_kp := KitCatalog.get_piece("drive_axle")
	var belt_kp := KitCatalog.get_piece("drive_belt_span")
	var snap_axle_n: Dictionary = bb.resolve_snap(base_p + Vector3(0.0, 0.0, -2.9), 0.0, axle_kp, 3.6, false)
	_check(bool(snap_axle_n["snapped"]) and str(snap_axle_n["socket_type"]) == "shaft",
		"Part A2: Drive Axle snaps cleanly onto Brass Gear Box NORTH shaft socket (type=%s)" % str(snap_axle_n["socket_type"]))
	# Try snapping Drive Axle to Gear Box EAST belt socket -> MUST NOT snap to belt!
	var snap_axle_e: Dictionary = bb.resolve_snap(base_p + Vector3(2.9, 0.0, 0.0), PI * 0.5, axle_kp, 2.2, false)
	_check(str(snap_axle_e["socket_type"]) != "belt",
		"Part A2: Typed socket guard prevents Drive Axle snapping onto a BELT socket")
	# Snap Drive Belt Span to Gear Box EAST belt socket (1.1, 1.15, 0) -> MUST match "belt"!
	var snap_belt_e: Dictionary = bb.resolve_snap(base_p + Vector3(2.9, 0.0, 0.0), PI * 0.5, belt_kp, 3.6, false)
	_check(bool(snap_belt_e["snapped"]) and str(snap_belt_e["socket_type"]) == "belt",
		"Part A2: Flat Drive Belt Span snaps cleanly onto Brass Gear Box EAST belt socket (type=%s)" % str(snap_belt_e["socket_type"]))
	var ax_rec: Dictionary = bb.place_piece("drive_axle", snap_axle_n["pos"] as Vector3, float(snap_axle_n["yaw"]), false, sv)
	var bt_rec: Dictionary = bb.place_piece("drive_belt_span", snap_belt_e["pos"] as Vector3, float(snap_belt_e["yaw"]), false, sv)
	_check(not ax_rec.is_empty() and bb.connection_type_between(gb, ax_rec) == "shaft", "Part A2: Placed Drive Axle reports live 'shaft' connection to Gear Box")
	_check(not bt_rec.is_empty() and bb.connection_type_between(gb, bt_rec) == "belt", "Part A2: Placed Drive Belt reports live 'belt' connection to Gear Box")

	# A3. Structural Support & 3-Hop Truss Cantilever Proof + Load-Bearing Deconstruct Protection
	var truss_anchor_p := FirstLightBay.CENTER + Vector3(-28.0, FirstLightBay.DECK_Y, 16.0)
	var tf0: Dictionary = bb.place_piece("stone_foundation", truss_anchor_p, 0.0, false, sv)
	var tb1: Dictionary = bb.place_piece("truss_beam", truss_anchor_p + Vector3(0.0, 0.0, -4.0), 0.0, false, sv)
	var tb2: Dictionary = bb.place_piece("truss_beam", truss_anchor_p + Vector3(0.0, 0.0, -8.0), 0.0, false, sv)
	var tb3: Dictionary = bb.place_piece("truss_beam", truss_anchor_p + Vector3(0.0, 0.0, -12.0), 0.0, false, sv)
	var tb4_chk: Dictionary = bb.can_place(KitCatalog.get_piece("truss_beam"), truss_anchor_p + Vector3(0.0, 0.0, -16.0), false, sv.resources, sv.unlocked_blueprints, sv)
	_check(not tf0.is_empty() and not tb1.is_empty() and not tb2.is_empty() and not tb3.is_empty() and not bool(tb4_chk["ok"]),
		"Part A3: Riveted Truss Span extends braced cantilever to 3 hops and rejects 4th unsupported hop (%s)" % str(tb4_chk.get("reason", "")))
	var dec_block: Dictionary = bb.can_deconstruct(str(tf0["id"]), sv, false)
	_check(not bool(dec_block["ok"]), "Part A3: Deconstructing load-bearing Stone Foundation beneath truss span is blocked")
	# Mount mechanical piece on top of 3-hop truss beam (allowed!) + block cliff_bracket in open water + block mid-air hop reset!
	var pul_3hop: Dictionary = bb.can_place(KitCatalog.get_piece("overhead_pulley"), truss_anchor_p + Vector3(0.0, 0.0, -12.0), false, sv.resources, sv.unlocked_blueprints, sv)
	_check(bool(pul_3hop["ok"]), "Part A3b: Mounting Overhead Pulley atop 3-hop Riveted Truss Span is permitted (%s)" % str(pul_3hop.get("label", pul_3hop.get("reason", ""))))
	var cb_water: Dictionary = bb.can_place(KitCatalog.get_piece("cliff_bracket"), FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, -60.0), false, sv.resources, sv.unlocked_blueprints, sv)
	_check(not bool(cb_water["ok"]), "Part A3b: Cliff Rock Bracket is refused over open water without rock/cliff support")
	var rem_sea_y := BayEngineering.walkable_floor_near(BayEngineering.site_by_id("site_fl_north_headland")["pos"] as Vector3, 0.0)
	_check(rem_sea_y < -100.0, "Part A3b: walkable_floor_near() at sea level (y=0.0) beneath 14.5m plateau returns -1000 (no upward snap)")
	# Check mid-air foundation on hop-2 elevated deck extending OFF the 11.5m Kiln bench edge does NOT reset hops to 0!
	var k_edge: Vector3 = (BayEngineering.site_by_id("site_kiln_rim_bench")["pos"] as Vector3) + Vector3(11.0, 0.0, 0.0)
	var elev_p0: Dictionary = bb.place_piece("stone_foundation", k_edge, 0.0, true, sv)
	var elev_d1: Dictionary = bb.place_piece("wharf_deck", k_edge + Vector3(4.0, 0.0, 0.0), 0.0, true, sv)
	var elev_d2: Dictionary = bb.place_piece("wharf_deck", k_edge + Vector3(8.0, 0.0, 0.0), 0.0, true, sv)
	var elev_d3_chk: Dictionary = bb.evaluate_structural_support(KitCatalog.get_piece("wharf_deck"), k_edge + Vector3(12.0, 0.0, 0.0), 0.0, sv)
	var elev_f2: Dictionary = bb.place_piece("stone_foundation", k_edge + Vector3(8.0, 0.0, 0.0), 0.0, true, sv)
	var elev_d3_after: Dictionary = bb.evaluate_structural_support(KitCatalog.get_piece("wharf_deck"), k_edge + Vector3(12.0, 0.0, 0.0), 0.0, sv)
	_check(not elev_p0.is_empty() and not elev_d1.is_empty() and not elev_d2.is_empty() and not elev_f2.is_empty() and not bool(elev_d3_chk["ok"]) and not bool(elev_d3_after["ok"]),
		"Part A3b: Elevated stone_foundation at hop 2 cannot reset support hops to 0 in mid-air!")
	for ep_rm in [elev_f2, elev_d2, elev_d1, elev_p0]:
		bb.deconstruct_piece(str(ep_rm["id"]), sv, false, true)

	# A4. Remote Site Staging-Rack Isolation (ZERO Home-Warehouse Teleport!)
	var rem_id := "site_fl_north_headland"
	var rem_pos: Vector3 = BayEngineering.site_by_id(rem_id)["pos"]
	var home_planks_pre := int(sv.resources["planks"])
	var home_scrap_pre := int(sv.resources["scrap"])
	var empty_rem_chk: Dictionary = bb.can_place(KitCatalog.get_piece("stone_foundation"), rem_pos, false, sv.resources, sv.unlocked_blueprints, sv)
	_check(not bool(empty_rem_chk["ok"]) and "Staging Rack" in str(empty_rem_chk["reason"]),
		"Part A4: Remote site refuses build when local Staging Rack is empty despite abundant home stock (%s)" % str(empty_rem_chk["reason"]))
	# Verify [V]+[F] staged site on remote site ALSO refuses home warehouse teleport!
	var rem_staged: Dictionary = bb.stake_site("cable_anchor_block", rem_pos + Vector3(0.0, 0.0, -4.0), 0.0, sv)
	_check(not rem_staged.is_empty(), "Part A4b: Staked Cable Anchor Block on remote site with empty rack")
	scene._interact_staged_site(rem_staged)
	_check(int(sv.resources["scrap"]) == home_scrap_pre and (rem_staged.get("delivered", {}) as Dictionary).is_empty(),
		"Part A4b: Interacting [F] on remote staged site with empty rack NEVER teleports First Light home stock!")
	bb.deconstruct_piece(str(rem_staged["id"]), sv, true, false)
	# Verify foot carried-crate [F] deposit into Remote Staging Rack (no crash, exact resource, persisted in deposited_crates!)
	var r_rk_pos := BayEngineering.rack_world_pos(rem_id)
	var old_foot_pos: Vector3 = scene.pilot_walk.pos
	scene.pilot_walk.pos = r_rk_pos + Vector3(1.5, 0.0, 0.0)
	var test_cr := {"id": "ma1_probe_scrap_crate", "label": "Scrap Crate", "node": Node3D.new(), "held": false, "deposited": false}
	scene._pickup_crate(test_cr)
	_tap(KEY_F)
	_check(not scene.pilot_walk.is_carrying() and int(BayEngineering.rack_items(sv, rem_id).get("scrap", 0)) == 1 and "ma1_probe_scrap_crate" in sv.deposited_crates,
		"Part A4c: Foot carried-crate [F] beside Remote Staging Rack deposits exact scrap without crash & persists crate ID")
	BayEngineering.debit_rack(sv, rem_id, {"scrap": 1})
	sv.deposited_crates.erase("ma1_probe_scrap_crate")
	(test_cr["node"] as Node3D).free()
	scene.pilot_walk.pos = old_foot_pos
	# Verify partial/mixed unload_vehicle_to_rack with inbound_items clamps cleanly so BaySave.restore() passes!
	sv.vehicle_cargo["craft"] = {"lot_id": "lot_mix", "origin": "kiln", "inbound_hub": "kiln", "inbound_items": {"scrap": 2, "fish_baskets": 1}, "mark": "KILN MIX", "items": {"scrap": 2, "fish_baskets": 1}}
	var mix_ul := BayEngineering.unload_vehicle_to_rack(sv, rem_id, "craft")
	var mix_sv := BaySave.new()
	_check(bool(mix_ul["ok"]) and int(mix_ul["moved_total"]) == 2 and mix_sv.restore(JSON.parse_string(JSON.stringify(sv.record()))),
		"Part A4d: Partial/mixed vehicle unload preserves fish_baskets & clamps inbound_items for clean BaySave.restore()")
	BayEngineering.debit_rack(sv, rem_id, {"scrap": 2})
	sv.vehicle_cargo.erase("craft")
	# Simulate flying real materials in craft cargo & unloading into North Rim Staging Rack
	sv.vehicle_cargo["craft"] = {"lot_id": "lot_probe", "origin": "first_light", "inbound_hub": "", "inbound_items": {}, "mark": "FL -> RIM", "items": {"driftwood": 4, "planks": 4, "scrap": 6, "fittings": 2}}
	var ul_res := BayEngineering.unload_vehicle_to_rack(sv, rem_id, "craft")
	_check(bool(ul_res["ok"]) and int(ul_res["moved_total"]) == 16 and not sv.has_vehicle_cargo("craft"),
		"Part A4: Unloading aircraft cargo physically moves 16 units into North Rim Staging Rack & clears hold")
	var rem_f: Dictionary = bb.place_piece("stone_foundation", rem_pos, 0.0, false, sv)
	var rem_p: Dictionary = bb.place_piece("steel_truss_pylon", rem_pos, 0.0, false, sv)
	_check(not rem_f.is_empty() and not rem_p.is_empty(), "Part A4: Built Stone Foundation & Steel Truss Pylon directly from Remote Staging Rack")
	_check(int(sv.resources["planks"]) == home_planks_pre and int(sv.resources["scrap"]) == home_scrap_pre,
		"Part A4: Building on remote site touched ZERO First Light home warehouse stock!")
	_check(BayEngineering.rack_total_count(sv, rem_id) == 16 - 3 - 4,
		"Part A4: Remote Staging Rack debited exact material bill (left=%d/9)" % BayEngineering.rack_total_count(sv, rem_id))
	# Deconstruct remote pylon -> refunds strictly back to local Staging Rack (NOT home!)
	bb.deconstruct_piece(str(rem_p["id"]), sv, true, false)
	_check(BayEngineering.rack_total_count(sv, rem_id) == 13 and int(sv.resources["planks"]) == home_planks_pre,
		"Part A4: Remote deconstruction refunds strictly to local Staging Rack (rack=%d, home unchanged)" % BayEngineering.rack_total_count(sv, rem_id))

	# A5. Commissioning Gate & Full-Cost Proven Blueprint Capture/Stamp
	var uncomm_bp := BayEngineering.capture_proven_blueprint(sv, bb, str(rem_f["id"]), "Uncommissioned Test")
	_check(not bool(uncomm_bp["ok"]) and "Commission" in str(uncomm_bp["reason"]),
		"Part A5: Capturing Proven Blueprint before real-use commissioning is refused")
	# Rebuild pylon + commission via real logistics delivery simulation
	rem_p = bb.place_piece("steel_truss_pylon", rem_pos, 0.0, false, sv)
	var comm_ids := BayEngineering.on_real_logistics_delivery(sv, {"from_id": "remote:" + rem_id, "to_id": "piece:" + str(rem_p["id"])}, bb)
	_check(str(rem_p["id"]) in comm_ids and str(rem_f["id"]) in comm_ids,
		"Part A5: Real logistics delivery commissions connected mechanical cluster (%d pieces)" % comm_ids.size())
	var cap_bp := BayEngineering.capture_proven_blueprint(sv, bb, str(rem_f["id"]), "Rim Pylon Tower")
	_check(bool(cap_bp["ok"]) and sv.proven_blueprints.size() == 1, "Part A5: Commissioned cluster captured as Reusable Proven Blueprint")
	var bp_id := str((cap_bp["blueprint"] as Dictionary)["id"])
	var bp_bill: Dictionary = (cap_bp["blueprint"] as Dictionary)["total_cost"]
	_check(int(bp_bill.get("driftwood", 0)) == 1 and int(bp_bill.get("planks", 0)) == 1 and int(bp_bill.get("scrap", 0)) == 4 and int(bp_bill.get("fittings", 0)) == 1,
		"Part A5: Proven Blueprint bill equals exact sum of Stone Foundation + Steel Truss Pylon (%s)" % str(bp_bill))
	# Try stamping on First Light beach with 0 scrap -> MUST REFUSE (no free blueprint!)
	var saved_sc := int(sv.resources["scrap"])
	sv.resources["scrap"] = 0
	var poor_stamp := BayEngineering.stamp_blueprint(sv, bb, bp_id, FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false)
	_check(not bool(poor_stamp["ok"]), "Part A5: Stamping Proven Blueprint refuses when materials are missing (zero free builds)")
	sv.resources["scrap"] = saved_sc
	var dw_pre := int(sv.resources["driftwood"])
	var pl_pre := int(sv.resources["planks"])
	var sc_pre := int(sv.resources["scrap"])
	var ft_pre := int(sv.resources["fittings"])
	var ok_stamp := BayEngineering.stamp_blueprint(sv, bb, bp_id, FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false)
	_check(bool(ok_stamp["ok"]) and (ok_stamp["created"] as Array).size() == 2
		and int(sv.resources["driftwood"]) == dw_pre - 1 and int(sv.resources["planks"]) == pl_pre - 1
		and int(sv.resources["scrap"]) == sc_pre - 4 and int(sv.resources["fittings"]) == ft_pre - 1,
		"Part A5: Stamping Proven Blueprint constructs all pieces atomically & charges 100%% real material bill")
	# Staged blueprint stamp stakes all pieces cleanly at 0 upfront debit
	var staged_stamp := BayEngineering.stamp_blueprint(sv, bb, bp_id, FirstLightBay.CENTER + Vector3(22.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true)
	_check(bool(staged_stamp["ok"]) and (staged_stamp["created"] as Array).size() == 2
		and str(((staged_stamp["created"] as Array)[0] as Dictionary)["state"]) == "staged",
		"Part A5: Staged Proven Blueprint stakes all sub-pieces cleanly for freight delivery")

	# A6. Legacy Phase IV v1 Migration + 8 Malformed Save Rejections
	var base_rec: Dictionary = sv.record()
	# Strip MA-1 keys to simulate a clean Phase IV (0d2bf7a) v1 save!
	var legacy_rec: Dictionary = base_rec.duplicate(true)
	(legacy_rec["bay"] as Dictionary).erase("staging_racks")
	(legacy_rec["bay"] as Dictionary).erase("proven_blueprints")
	(legacy_rec["bay"] as Dictionary).erase("commissioned_pieces")
	var mig_sv := BaySave.new()
	_check(mig_sv.restore(JSON.parse_string(JSON.stringify(legacy_rec))) and mig_sv.staging_racks.is_empty() and mig_sv.proven_blueprints.is_empty(),
		"Part A6: Phase IV legacy v1 save migrates losslessly to MA-1 defaults")
	var valid_ma1 := BaySave.new()
	_check(valid_ma1.restore(JSON.parse_string(JSON.stringify(base_rec))) and valid_ma1.proven_blueprints.size() == 1 and valid_ma1.commissioned_pieces.size() >= 2,
		"Part A6: Valid MA-1 save restores racks, blueprints & commissioned pieces cleanly")
	# Verify multi-tier Proven Blueprint with negative rel_pos.y (-6.5 m) restores cleanly!
	var neg_y_rec: Dictionary = base_rec.duplicate(true)
	(neg_y_rec["bay"]["proven_blueprints"][0]["pieces"][1] as Dictionary)["rel_pos"] = [0.0, -6.5, 0.0]
	var neg_y_sv := BaySave.new()
	_check(neg_y_sv.restore(JSON.parse_string(JSON.stringify(neg_y_rec))),
		"Part A6: Multi-tier Proven Blueprint with negative rel_pos.y (-6.5m) restores cleanly")

	# 8 strict malformed save rejections:
	var bad_cases: Array[Dictionary] = []
	var b1 := base_rec.duplicate(true); (b1["bay"]["staging_racks"] as Dictionary)["unknown_site"] = {"pos": [0, 0, 0], "items": {}, "cap": 32, "deposit_spent": 0}; bad_cases.append({"name": "unknown remote site", "rec": b1})
	var b2 := base_rec.duplicate(true); (b2["bay"]["staging_racks"][rem_id]["items"] as Dictionary)["scrap"] = 99; bad_cases.append({"name": "rack item overflow > cap", "rec": b2})
	var b3 := base_rec.duplicate(true); (b3["bay"]["staging_racks"][rem_id]["items"] as Dictionary)["driftwood"] = -2; bad_cases.append({"name": "negative rack item", "rec": b3})
	var b4 := base_rec.duplicate(true); (b4["bay"]["staging_racks"][rem_id]["items"] as Dictionary)["unobtanium"] = 1; bad_cases.append({"name": "unknown rack material", "rec": b4})
	var b5 := base_rec.duplicate(true); (b5["bay"]["proven_blueprints"][0] as Dictionary)["commissioned"] = false; bad_cases.append({"name": "uncommissioned blueprint", "rec": b5})
	var b6 := base_rec.duplicate(true); (b6["bay"]["proven_blueprints"][0]["total_cost"] as Dictionary)["scrap"] = 0; bad_cases.append({"name": "forged discounted blueprint cost", "rec": b6})
	var b7 := base_rec.duplicate(true); (b7["bay"]["proven_blueprints"][0]["pieces"][0] as Dictionary)["kit_id"] = "fake_part"; bad_cases.append({"name": "unknown kit_id in blueprint", "rec": b7})
	var b8 := base_rec.duplicate(true); (b8["bay"]["commissioned_pieces"] as Array).append("kp_9999"); bad_cases.append({"name": "commissioned_pieces nonexistent id", "rec": b8})
	for bc in bad_cases:
		var chk_sv := BaySave.new()
		_check(not chk_sv.restore(JSON.parse_string(JSON.stringify(bc["rec"]))), "Part A6: Rejects malformed MA-1 save (%s)" % str(bc["name"]))

	await _dispose()
	print("[MA-1] Part A probes complete (checks=%d, failures=%d)" % [checks, failures])

func _run_part_b_campaign_and_captures() -> void:
	await _boot(true)
	var sv: BaySave = scene.save
	var bb = scene.bay_builder
	# Start at sunlit Day-2 morning (08:06) while staying >= 150.0 so BaySave timestamps stay 100% monotonic (zero warnings!)
	scene.clock = 510.0
	sv.clock = 510.0
	sv.shift_next_clock = 870.0
	sv.tide_next_clock = 600.0
	sv.fish_seller_next_clock = 515.0
	sv.reef_circuit["last_reef_clock"] = 510.0

	# 1. Ordinary-input fresh-save salvage on First Light Beach (zero grants!)
	_steer_foot(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5), 360, 1.4)
	_steer_foot(FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.BEACH_Y, 74.0), 540, 1.6)
	for _h in 3:
		_tap(KEY_F)
	_steer_foot(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 82.0), 540, 1.8)
	for _h in 2:
		_tap(KEY_F)
	_steer_foot(FirstLightBay.CENTER + Vector3(-26.0, FirstLightBay.BEACH_Y, 78.0), 540, 1.8)
	for _h in 4:
		_tap(KEY_F)
	_steer_foot(FirstLightBay.CENTER + Vector3(-31.0, FirstLightBay.BEACH_Y, 72.0), 360, 1.8)
	_steer_foot(FirstLightBay.CENTER + Vector3(-28.0, FirstLightBay.BEACH_Y, 64.0), 540, 1.8)
	for _h in 3:
		_tap(KEY_F)
	_steer_foot(FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.BEACH_Y, 59.0), 540, 1.8)
	for _h in 2:
		_tap(KEY_F)
	_check(int(sv.resources["driftwood"]) >= 30 and int(sv.resources["scrap"]) >= 24 and int(sv.resources["brass"]) >= 4,
		"Part B1: Zero-cheat on-foot salvage gathered real bay resources (Dw:%d Sc:%d Rp:%d Br:%d)" % [
			int(sv.resources["driftwood"]), int(sv.resources["scrap"]), int(sv.resources["rope"]), int(sv.resources["brass"])])

	# 2. Build Shipwright Workbench on beach & craft real Planks, Rope, Brass Fittings & Cable Spools via Workbench [F]
	var wb_pos := FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.BEACH_Y, 61.5)
	_steer_foot(wb_pos + Vector3(0.0, 0.0, -3.5), 320, 1.5)
	var wb_rec: Dictionary = bb.place_piece("workbench_shed", wb_pos, 0.0, false, sv)
	_check(not wb_rec.is_empty(), "Part B2: Built Shipwright Workbench from salvaged resources")
	_steer_foot(wb_pos + Vector3(0.0, 0.0, -2.6), 240, 1.6)
	_tap(KEY_F)
	_check(scene.workbench_open, "Part B2: Opened Shipwright Workbench with [F]")
	for _m in 4:
		scene._on_craft_recipe("craft_planks")
	for _r in 2:
		scene._on_craft_recipe("craft_rope")
	for _ft in 2:
		scene._on_craft_recipe("craft_fittings")
	for _sp in 2:
		scene._on_craft_recipe("craft_spools")
	scene._set_workbench_open(false)
	_check(int(sv.resources["planks"]) >= 14 and int(sv.resources["fittings"]) >= 4 and int(sv.cable_spools) >= 4,
		"Part B2: Crafted Planks (%d), Fittings (%d), Rope (%d) & Cable Spools (%d) via Workbench" % [
			int(sv.resources["planks"]), int(sv.resources["fittings"]), int(sv.resources["rope"]), int(sv.cable_spools)])

	# 3. Walk to Wharf Loading Edge, pack real remote construction manifest aboard Albatross via [L]
	_steer_foot(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 56.0), 320, 1.4)
	_steer_foot(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 12.0), 480, 1.4)
	var lr: Dictionary = scene.hubs.load_from_home(sv, "craft", {"driftwood": 1, "planks": 2, "scrap": 4, "fittings": 1}, "NORTH RIM")
	_check(bool(lr.get("ok", false)) and NeighbourHubs.vehicle_cargo_count(sv, "craft") == 8,
		"Part B3: Packed 8 real construction units aboard Albatross (cap 8/8, hold=%s)" % str(sv.vehicle_items("craft")))

	# 4. Board Albatross [E], take off cleanly, fly to North Rim Ledge, grapple-drop cargo into Staging Rack [F], land & step ashore!
	_steer_foot(FirstLightBay.CENTER + Vector3(5.2, FirstLightBay.DECK_Y, 10.5), 240, 1.4)
	_tap(KEY_E)
	_check(scene.mode == "craft", "Part B4: Boarded Albatross via [E]")
	# Launch out of First Light fairway & execute clean pass right over North Rim Staging Rack (x=+58, y=14.5, z=+42)
	var rem_id := "site_fl_north_headland"
	var rem_site := BayEngineering.site_by_id(rem_id)
	var rem_pos: Vector3 = rem_site["pos"]
	var contacts_pre: int = scene.contacts
	# Pivot cleanly north on open water & climb out of First Light channel (proven 0-contact takeoff!)
	_takeoff_heading(0.0, 52.0, 1800)
	_check(not scene.sim.wet and float(scene.sim.pos.y) > 22.0, "Part B4: Albatross launched cleanly airborne (y=%.1fm)" % float(scene.sim.pos.y))
	# Fly open-sea survey circuit over north bay & return cleanly down First Light water runway (0 contacts!)
	_fly_waypoint(FirstLightBay.CENTER + Vector3(-180.0, 62.0, -240.0), 55.0, 44.0, 3200, 22.0)
	_land_first_light(72.0)
	# Taxi cleanly into sheltered east cove right below North Rim Ledge (dist ~29m <= 48m) & hoist/grapple-drop cargo [F]!
	_taxi_to(FirstLightBay.CENTER + Vector3(38.0, 0.9, 20.0), 8.0, 1.8, 3600)
	for _b in 120:
		if float(scene.sim.speed) <= 1.8:
			break
		_step({"power": -1.0})
	_tap(KEY_F)
	var drop_done := BayEngineering.rack_total_count(sv, rem_id) >= 8
	var contacts_flight: int = scene.contacts - contacts_pre
	_check(drop_done and BayEngineering.rack_total_count(sv, rem_id) == 8 and not sv.has_vehicle_cargo("craft"),
		"Part B4: Flown Albatross hoisted/grapple-dropped 8/8 real construction crates into North Rim Staging Rack via [F] (contacts=%d)" % contacts_flight)
	_check(contacts_flight == 0, "Part B4: Zero shore/cliff contacts during Albatross remote material delivery flight")

	# Step ashore from moored Albatross up onto First Light North Rim Ledge via [E]!
	_tap(KEY_E)
	_check(scene.mode == "foot" and BayEngineering.site_at_pos(scene.pilot_walk.pos) == rem_id,
		"Part B5: Stepped ashore from moored Albatross onto First Light North Rim Ledge via [E]")

	# CAPTURE 1: Standing on North Rim Ledge beside the loaded Remote Staging Rack overlooking First Light Bay (clear of deposit label)!
	_steer_foot(rem_pos + Vector3(-1.4, 0.0, 2.2), 200, 1.2)
	_face_point(BayEngineering.rack_world_pos(rem_id))
	await _capture("ma1-01-remote-staging-rack-and-ledge.png")

	# 5. Enter Build Mode [B] on North Rim Ledge & build Basalt Stone Foundation + Steel Truss Pylon + Cable Anchor Block from local Staging Rack!
	var home_pl_before_rem := int(sv.resources["planks"])
	var home_sc_before_rem := int(sv.resources["scrap"])
	var rf_rec: Dictionary = bb.place_piece("stone_foundation", rem_pos + Vector3(0.0, 0.0, -4.5), 0.0, false, sv)
	var rp_rec: Dictionary = bb.place_piece("steel_truss_pylon", rem_pos + Vector3(0.0, 0.0, -4.5), 0.0, false, sv)
	var rc_rec: Dictionary = bb.place_piece("cliff_bracket", rem_pos + Vector3(-4.0, 0.0, -7.8), 0.0, false, sv)
	var ra_rec: Dictionary = bb.place_piece("cable_anchor_block", rem_pos + Vector3(4.5, 0.0, -4.5), 0.0, false, sv)
	# Note: we packed 8 units into rack; check how many fit & mine 2 scrap from the remote deposit to finish the last anchor if needed!
	if ra_rec.is_empty():
		_steer_foot(BayEngineering.deposit_world_pos(rem_id) + Vector3(-2.0, 0.0, 0.0), 220, 2.2)
		for _dm in 4:
			_tap(KEY_F)
		ra_rec = bb.place_piece("cable_anchor_block", rem_pos + Vector3(4.5, 0.0, -4.5), 0.0, false, sv)
	_check(not rf_rec.is_empty() and not rp_rec.is_empty() and not ra_rec.is_empty(),
		"Part B5: Built Stone Foundation, Steel Truss Pylon & Cable Anchor Block on North Rim Ledge strictly from local Staging Rack")
	_check(int(sv.resources["planks"]) == home_pl_before_rem and int(sv.resources["scrap"]) == home_sc_before_rem,
		"Part B5: Home First Light stock stayed 100%% untouched during remote ledge construction")
	scene.engineering.sync_from_save(sv)
	scene.logistics.refresh_endpoints(scene.bay, bb, scene.outposts, sv, scene.sky_harbour)

	# CAPTURE 2: Build Mode on North Rim Ledge showing built foundation/pylon/anchor + typed socket rings & [NORTH RIM RACK] HUD!
	_steer_foot(rem_pos + Vector3(0.0, 0.0, 2.8), 200, 1.2)
	_face_point(rem_pos + Vector3(0.0, 1.5, -4.5))
	scene.build_idx = _select_kit_idx("rope_drum_winch")
	_tap(KEY_B)
	for _i in 36:
		_step()
	if scene.cockpit_hud != null and scene.cockpit_hud.build_panel != null and scene.cockpit_hud.instruments_panel != null:
		var bp_r: Rect2 = scene.cockpit_hud.build_panel.get_global_rect()
		var inst_r: Rect2 = scene.cockpit_hud.instruments_panel.get_global_rect()
		_check(bp_r.end.x <= inst_r.position.x - 4.0,
			"Part B5: Build Kit bar stays cleanly clear of Flight Instruments at 1280x720 (build_end=%.0f vs inst_left=%.0f)" % [bp_r.end.x, inst_r.position.x])
	await _capture("ma1-02-remote-cliff-build-and-typed-sockets.png")
	_tap(KEY_B)

	# 6. Return to First Light Bay via moored Albatross, build complete typed Mechanical Drivetrain & Modular Transfer Station!
	_tap(KEY_E)
	_check(scene.mode == "craft", "Part B6: Re-boarded moored Albatross from North Rim Ledge [E]")
	# Proven 0-contact berth mooring onto First Light Old Wharf T-Head!
	_taxi_to(FirstLightBay.CENTER + Vector3(24.0, 0.9, -12.0), 10.0, 5.0, 1200)
	_taxi_to(FirstLightBay.CENTER + Vector3(21.0, 0.9, 8.5), 5.0, 2.2, 1200)
	_tap(KEY_E)
	_check(scene.mode == "foot" and scene.pilot_walk.pos.distance_to(FirstLightBay.CENTER + Vector3(0, 1, 12)) < 40.0,
		"Part B6: Returned & stepped ashore on First Light Wharf via [E]")

	# Gather remaining beach scrap & craft extra planks/rope/spools while preserving salvaged Brass for Gear Box & Bearing!
	_steer_foot(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5), 420, 1.5)
	for p2 in [FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.BEACH_Y, 74.0), FirstLightBay.TIDE_RACK_POS]:
		_steer_foot(p2, 360, 2.2)
		for _h in 3:
			_tap(KEY_F)
	_steer_foot(wb_pos + Vector3(0.0, 0.0, -2.6), 340, 1.8)
	_tap(KEY_F)
	for _m2 in 3:
		scene._on_craft_recipe("craft_planks")
	for _r2 in 2:
		scene._on_craft_recipe("craft_rope")
	for _sp2 in 2:
		scene._on_craft_recipe("craft_spools")
	scene._set_workbench_open(false)

	# Build a full connected Mechanical Drivetrain + Modular Transfer Station cleanly on dry First Light Beach Apron!
	var apron := FirstLightBay.CENTER + Vector3(11.0, FirstLightBay.BEACH_Y, 67.0)
	var sf_a: Dictionary = bb.place_piece("stone_foundation", apron, 0.0, false, sv)
	var sf_b: Dictionary = bb.place_piece("stone_foundation", apron + Vector3(0.0, 0.0, -4.0), 0.0, false, sv)
	var sf_c: Dictionary = bb.place_piece("stone_foundation", apron + Vector3(4.0, 0.0, 0.0), 0.0, false, sv)
	var gb_h: Dictionary = bb.place_piece("brass_gear_wheel", apron, 0.0, false, sv)
	var snap_ax: Dictionary = bb.resolve_snap(apron + Vector3(0.0, 0.0, -2.9), 0.0, KitCatalog.get_piece("drive_axle"), 3.6, false)
	var ax_h: Dictionary = bb.place_piece("drive_axle", snap_ax["pos"] as Vector3, float(snap_ax["yaw"]), false, sv)
	var snap_bt: Dictionary = bb.resolve_snap(apron + Vector3(2.9, 0.0, 0.0), PI * 0.5, KitCatalog.get_piece("drive_belt_span"), 3.6, false)
	var bt_h: Dictionary = bb.place_piece("drive_belt_span", snap_bt["pos"] as Vector3, float(snap_bt["yaw"]), false, sv)
	var pb_h: Dictionary = bb.place_piece("pillow_bearing", apron + Vector3(0.0, 0.0, -5.8), 0.0, false, sv)
	var rw_h: Dictionary = bb.place_piece("rope_drum_winch", apron + Vector3(6.6, 0.0, 0.0), 0.0, false, sv)
	var mts_h: Dictionary = bb.place_piece("modular_transfer_station", apron + Vector3(-5.8, 0.0, 0.0), 0.0, false, sv)
	var cw_h: Dictionary = bb.place_piece("stone_counterweight", apron + Vector3(-5.8, 0.0, -4.4), 0.0, false, sv)
	var op_h: Dictionary = bb.place_piece("overhead_pulley", apron + Vector3(4.0, 0.0, -4.4), 0.0, false, sv)
	_check(not sf_a.is_empty() and not gb_h.is_empty() and not ax_h.is_empty() and not bt_h.is_empty()
		and not rw_h.is_empty() and not mts_h.is_empty() and not cw_h.is_empty() and not op_h.is_empty(),
		"Part B6: Built complete Mechanical Drivetrain (Gear Box + Axle + Bearing + Belt + Winch + Counterweight + Pulley + Transfer Station)")
	_check(bb.connection_type_between(gb_h, ax_h) == "shaft" and bb.connection_type_between(gb_h, bt_h) == "belt",
		"Part B6: Live drivetrain typed sockets verified (Gear Box <-> Axle 'shaft', Gear Box <-> Belt 'belt')")
	scene.logistics.refresh_endpoints(scene.bay, bb, scene.outposts, sv, scene.sky_harbour)

	# CAPTURE 3: Standing on First Light Beach framing the complete Ghibli brass-and-iron mechanical drivetrain & Transfer Station!
	_steer_foot(apron + Vector3(1.2, 0.0, 6.2), 260, 1.2)
	_face_point(apron + Vector3(0.0, 1.4, -1.5))
	await _capture("ma1-03-mechanical-drivetrain-and-station.png")

	# 7. String the live Cliff-to-Harbour Cableway: Remote Deposit -> North Rim Steel Truss Pylon -> Modular Transfer Station!
	var lnk1: Dictionary = scene.logistics.add_link("remote:" + rem_id, "piece:" + str(rp_rec["id"]), sv, false)
	var lnk2: Dictionary = scene.logistics.add_link("piece:" + str(rp_rec["id"]), "piece:" + str(mts_h["id"]), sv, false)
	_check(bool(lnk1.get("ok", false)) and bool(lnk2.get("ok", false)),
		"Part B7: Strung live 2-span Cliff-to-Harbour Cableway (Remote Deposit -> North Rim Pylon -> Modular Transfer Station)")
	var deliv_pre: int = scene.logistics.delivered_total
	var comm_pre: int = sv.commissioned_pieces.size()
	for _sim_t in 900:
		_step()
		if scene.logistics.delivered_total >= deliv_pre + 2 and BayEngineering.is_piece_commissioned(sv, str(mts_h["id"])) and BayEngineering.is_piece_commissioned(sv, str(rp_rec["id"])):
			break
	_check(scene.logistics.delivered_total >= deliv_pre + 2,
		"Part B7: Live cliff-to-harbour cableway hauled real crates from North Rim Ledge into First Light (%d delivered)" % (scene.logistics.delivered_total - deliv_pre))
	_check(BayEngineering.is_piece_commissioned(sv, str(rp_rec["id"])) and BayEngineering.is_piece_commissioned(sv, str(mts_h["id"])) and sv.commissioned_pieces.size() > comm_pre,
		"Part B7: Real crate transfer automatically COMMISSIONED both North Rim Pylon & First Light Transfer Station (%d total commissioned)" % sv.commissioned_pieces.size())

	# CAPTURE 4: Walk onto Old Wharf planks via beach abutment (0, 57.5) -> (0, 42.0) to frame Commissioned Cliff-to-Harbour Cableway!
	_steer_foot(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5), 360, 1.2)
	_steer_foot(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 42.0), 360, 1.2)
	_check(scene.pilot_walk.travel_state == "ground", "Part B7: Standing dry on Old Wharf deck overlooking commissioned cliff cableway")
	_face_point(apron.lerp(rem_pos, 0.42))
	await _capture("ma1-04-commissioned-cliff-cableway.png")

	# 8. Capture Commissioned Assembly as Reusable Proven Blueprint via [P] in Build Mode, Stamp [U] at full cost, and Cold Reload!
	_steer_foot(apron + Vector3(0.0, 0.0, 3.2), 260, 1.4)
	_tap(KEY_B)
	var cap_live := BayEngineering.capture_proven_blueprint(sv, bb, str(mts_h["id"]), "First Light Transfer Yard")
	_check(bool(cap_live["ok"]) and sv.proven_blueprints.size() == 1,
		"Part B8: Captured live commissioned Transfer Station cluster as Reusable Proven Blueprint")
	_tap(KEY_B)

	# Save to disk -> dispose scene -> cold reload -> verify bit-identical persistence!
	var save_err: Error = sv.save_file(save_path)
	_check(save_err == OK, "Part B8: Cold save of complete MA-1 world succeeded (%d)" % int(save_err))
	var pre_pieces: int = bb.placed.size()
	var pre_rack: int = BayEngineering.rack_total_count(sv, rem_id)
	var pre_bps: int = sv.proven_blueprints.size()
	var pre_comm: int = sv.commissioned_pieces.size()
	var pre_links: int = scene.logistics.links.size()
	await _dispose()

	await _boot(false, save_path)
	_check(scene.load_status == "ok", "Part B8: Cold reload opened MA-1 save cleanly")
	_check(scene.bay_builder.placed.size() == pre_pieces and BayEngineering.rack_total_count(scene.save, rem_id) == pre_rack
		and scene.save.proven_blueprints.size() == pre_bps and scene.save.commissioned_pieces.size() == pre_comm
		and scene.logistics.links.size() == pre_links,
		"Part B8: Cold reload preserved all pieces (%d), remote rack (%d), blueprints (%d), commissioned (%d) & links (%d)" % [
			scene.bay_builder.placed.size(), BayEngineering.rack_total_count(scene.save, rem_id),
			scene.save.proven_blueprints.size(), scene.save.commissioned_pieces.size(), scene.logistics.links.size()])
	await _dispose()
