extends SceneTree
## Sprint D1 Verification Suite:
##  1) Structural Support Graph: seabed piling anchor (0 hops), max 2-tile deep-water cantilever,
##     rejection of 3rd cantilevered tile until piling_post added, rejection of floating & deep-water buildings.
##  2) Safe Deconstruction: refuses to orphan supported buildings/spans with plain-English reasons;
##     succeeds cleanly with 100% refund once dependent pieces are removed.
##  3) Mouse-Raycast Build Cursor + PageUp/PageDown elevation nudge.
##  4) Multi-Site Building: allows full Kit construction on claimed Outposts & claimed Frontier Islands (>4.8 km).
##  5) Storm Wall Map Scale Bugfix: BayMapPanel STORM_WALL_M == 4480.0, WORLD_SPAN == 6000.0.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayMapPanel = preload("res://game/bay/bay_map_panel.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")

var _failures: Array[String] = []
var _capture_dir := ""
var _low_mode := false

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("FAIL: " + msg)

func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			_capture_dir = args[i + 1]
		elif args[i].begins_with("--capture-dir="):
			_capture_dir = args[i].trim_prefix("--capture-dir=")
		elif args[i] == "--low":
			_low_mode = true

func _snap(filename: String) -> void:
	if _capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	for _i in 6:
		await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	var prefix := "low_" if _low_mode else ""
	var out := _capture_dir.path_join(prefix + filename)
	var err := img.save_png(out)
	_check(err == OK, "Capture %s saved cleanly" % out)

func _frame_cam(scene: Node, pos: Vector3, look: Vector3) -> void:
	var cam: Camera3D = scene.cam
	if cam != null:
		cam.global_position = pos
		cam.look_at(look, Vector3.UP)

func _initialize() -> void:
	_parse_args()
	_run.call_deferred()

func _run() -> void:
	var scene := Bay.instantiate()
	scene.no_save = true
	scene.force_low_cli = _low_mode
	get_root().add_child(scene)
	await process_frame
	await process_frame
	scene.process_mode = Node.PROCESS_MODE_DISABLED

	var c: Vector3 = FirstLightBay.CENTER
	scene.clock = 212.0
	scene.save.resources["driftwood"] = 60
	scene.save.resources["scrap"] = 40
	scene.save.resources["planks"] = 40
	scene.save.resources["rope"] = 30
	scene.save.resources["brass"] = 20
	scene.save.resources["fittings"] = 20
	scene.save.unlocked_blueprints.append_array(["tavern_hall", "crew_bunkhouse", "outpost_beacon"])

	# ------------------------------------------------------------------
	# 1. FLOATING & DEEP-WATER REJECTION
	# ------------------------------------------------------------------
	var tav_kp := KitCatalog.get_piece("tavern_hall")
	var wb_kp := KitCatalog.get_piece("workbench_shed")
	var deck_kp := KitCatalog.get_piece("wharf_deck")
	var chk_float: Dictionary = scene.bay_builder.can_place(tav_kp, c + Vector3(0.0, 9.5, 16.0), false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
	_check(not bool(chk_float["ok"]) and str(chk_float["reason"]).find("Floating") >= 0,
		"Rejected mid-air floating Tavern (%s)" % str(chk_float["reason"]))

	var deep_pt := c + Vector3(-42.0, FirstLightBay.DECK_Y, -10.0)  # > 35 m from shore/wharf
	var chk_deep: Dictionary = scene.bay_builder.can_place(wb_kp, deep_pt, false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
	_check(not bool(chk_deep["ok"]) and str(chk_deep["reason"]).find("Deep water") >= 0,
		"Rejected unsupported deep-water Workbench (%s)" % str(chk_deep["reason"]))

	# ------------------------------------------------------------------
	# 2. CANTILEVER LIMIT (MAX 2 HOPS) + PILING ANCHORING + SAFE DECONSTRUCT
	# ------------------------------------------------------------------
	# Build pier westwards from shallow-cove edge (x=-22 is 15.5m from wharf edge x=-6.5 -> anchored 0 hops)
	var d0: Dictionary = scene.bay_builder.place_piece("wharf_deck", c + Vector3(-22.0, FirstLightBay.DECK_Y, 10.0), 0.0, false, scene.save)
	var d1: Dictionary = scene.bay_builder.place_piece("wharf_deck", c + Vector3(-26.0, FirstLightBay.DECK_Y, 10.0), 0.0, false, scene.save)
	var d2: Dictionary = scene.bay_builder.place_piece("wharf_deck", c + Vector3(-30.0, FirstLightBay.DECK_Y, 10.0), 0.0, false, scene.save)
	_check(not d0.is_empty() and int(d0["support_hops"]) == 0, "Shallow shore-edge deck d0 anchored (hops=%d)" % int(d0.get("support_hops", -9)))
	_check(not d1.is_empty() and int(d1["support_hops"]) == 1, "Deck d1 cantilevered 1/2 (hops=%d)" % int(d1.get("support_hops", -9)))
	_check(not d2.is_empty() and int(d2["support_hops"]) == 2, "Deck d2 cantilevered 2/2 (hops=%d)" % int(d2.get("support_hops", -9)))

	# 3rd cantilevered tile MUST be rejected until a Timber Piling Post is driven beneath d2!
	var d3_pos := c + Vector3(-34.0, FirstLightBay.DECK_Y, 10.0)
	var chk_d3: Dictionary = scene.bay_builder.can_place(deck_kp, d3_pos, false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
	_check(not bool(chk_d3["ok"]) and str(chk_d3["reason"]).find("cantilever") >= 0,
		"3rd cantilevered deck rejected cleanly (%s)" % str(chk_d3["reason"]))

	# Drive seabed Timber Piling Post under d2 -> anchors d2 to 0 hops, unlocking d3 + shack on top!
	var pil: Dictionary = scene.bay_builder.place_piece("piling_post", c + Vector3(-30.0, FirstLightBay.DECK_Y, 10.0), 0.0, false, scene.save)
	_check(not pil.is_empty() and int(d2["support_hops"]) == 0, "Piling Post reset d2 to anchored 0 hops (d2=%d)" % int(d2.get("support_hops", -9)))
	var d3: Dictionary = scene.bay_builder.place_piece("wharf_deck", d3_pos, 0.0, false, scene.save)
	_check(not d3.is_empty() and int(d3["support_hops"]) == 1, "d3 succeeded after piling support (hops=%d)" % int(d3.get("support_hops", -9)))
	var shack: Dictionary = scene.bay_builder.place_piece("watch_lantern_shack", d3_pos, 0.0, false, scene.save)
	_check(not shack.is_empty() and int(shack["support_hops"]) == 1, "Watch Lantern Shack supported on d3 (hops=%d)" % int(shack.get("support_hops", -9)))

	# Safe Deconstruction: removing load-bearing piling_post OR d3 under shack MUST be blocked!
	var blk_pil: Dictionary = scene.bay_builder.deconstruct_piece(str(pil["id"]), scene.save, true, false)
	_check(bool(blk_pil.get("blocked", false)), "Blocked deconstruction of load-bearing Piling Post (%s)" % str(blk_pil.get("reason", "")))
	var blk_d3: Dictionary = scene.bay_builder.deconstruct_piece(str(d3["id"]), scene.save, true, false)
	_check(bool(blk_d3.get("blocked", false)), "Blocked deconstruction of Wharf Deck supporting Watch Shack (%s)" % str(blk_d3.get("reason", "")))

	# Capture cantilevered deep-water pier + build mode structural HUD
	scene.pilot_walk.enter(c + Vector3(-22.0, FirstLightBay.DECK_Y, 10.0), -PI * 0.5, "pontoon", "Pier", c, Vector2(12000, 12000), FirstLightBay.DECK_Y, scene.sim.pos)
	scene.set_build_mode(true)
	scene.build_idx = 1  # wharf_deck
	scene._update_build_ghost()
	scene._update_conditions(true)
	scene._update_hud(0.05)
	_frame_cam(scene, c + Vector3(-16.0, 9.5, -6.5), c + Vector3(-30.0, 2.2, 10.0))
	await _snap("d1-01-cantilever-pier-and-piling.png")

	# ------------------------------------------------------------------
	# 3. MOUSE-RAYCAST PLACEMENT & PAGEUP/PAGEDOWN ELEVATION NUDGE
	# ------------------------------------------------------------------
	var rc: Dictionary = scene.raycast_build_cursor(Vector2(640.0, 400.0), 40.0)
	_check(bool(rc.get("hit", false)), "Mouse-raycast cursor intersected valid build plane (%s)" % str(rc.get("pos")))
	scene.step_input(0.05, {"keys": {KEY_PAGEUP: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(absf(scene.build_y_offset - 1.2) < 0.05, "KEY_PAGEUP nudged build elevation +1.2 m (%.2f)" % scene.build_y_offset)
	scene.step_input(0.05, {"keys": {KEY_PAGEDOWN: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(absf(scene.build_y_offset) < 0.05, "KEY_PAGEDOWN restored build elevation to 0.0 m")
	scene.set_build_mode(false)

	# Now deconstruct cleanly in reverse dependency order (shack -> d3 -> pil) with 100% refund
	var pre_dw := int(scene.save.resources["driftwood"])
	var ok_sh: Dictionary = scene.bay_builder.deconstruct_piece(str(shack["id"]), scene.save, true, false)
	var ok_d3: Dictionary = scene.bay_builder.deconstruct_piece(str(d3["id"]), scene.save, true, false)
	var ok_pil: Dictionary = scene.bay_builder.deconstruct_piece(str(pil["id"]), scene.save, true, false)
	_check(not bool(ok_sh.get("blocked", false)) and not bool(ok_d3.get("blocked", false)) and not bool(ok_pil.get("blocked", false)),
		"Reverse-order deconstruction succeeded cleanly")
	_check(int(scene.save.resources["driftwood"]) == pre_dw + 4 + 2 + 1, "100%% driftwood refunded on deconstruction")

	# ------------------------------------------------------------------
	# 4. MULTI-SITE CONSTRUCTION ON CLAIMED OUTPOST & FRONTIER ISLAND (> 4.8 km)
	# ------------------------------------------------------------------
	var f_pos := Vector3(0.0, 14.0, -4950.0)
	scene.frontier.update_streaming(f_pos)
	var test_cid := ""
	var test_poi_pos := f_pos
	for cid in scene.frontier_content._pois:
		var p: Dictionary = scene.frontier_content._pois[cid]
		if p.has("pos"):
			test_cid = str(cid)
			test_poi_pos = p["pos"] as Vector3
			break
	if test_cid.is_empty():
		test_cid = "chunk_0_-6"
		scene.frontier_content._pois[test_cid] = {"id": test_cid, "kind": "outpost", "pos": test_poi_pos}
	_check(not scene.bay_builder.is_in_buildable_zone(test_poi_pos, scene.save), "Unclaimed Frontier Island >4.8km rejected for building")
	scene.save.frontier_claims.append(test_cid)
	scene.frontier_content.sync_from_save(scene.save)
	_check(scene.bay_builder.is_in_buildable_zone(test_poi_pos, scene.save), "Claimed Frontier Island >4.8km unlocked for Kit building")
	# FM-1: Claimed Frontier Islands strictly require physical Frontier Staging Rack custody (no home-warehouse teleport!)
	var f_sid := "frontier:" + test_cid
	var unstaged_f: Dictionary = scene.bay_builder.place_piece("watch_lantern_shack", test_poi_pos, 0.0, false, scene.save)
	_check(unstaged_f.is_empty(), "Unstaged Frontier build rejected until materials are staged into local Frontier Rack")
	const BayEngD1 = preload("res://game/bay/bay_engineering.gd")
	BayEngD1.deposit_crate_to_rack(scene.save, f_sid, "scrap", 2)
	BayEngD1.deposit_crate_to_rack(scene.save, f_sid, "driftwood", 4)
	var f_shack: Dictionary = scene.bay_builder.place_piece("watch_lantern_shack", test_poi_pos, 0.0, false, scene.save)
	_check(not f_shack.is_empty(), "Placed Watch Lantern Shack directly on claimed Frontier Island >4.8km away from local Frontier Staging Rack")

	# Claim Thermal Vent Outpost & build a real Crane + Watch Shack on its remote plateau!
	var cl_v: Dictionary = scene.outposts.claim_site("outpost_thermal_vent", scene.save, false)
	_check(bool(cl_v.get("ok", false)), "Claimed Thermal Vent Ore Derrick")
	var vpos: Vector3 = scene.outposts.SITES[3]["pos"]
	var v_shack: Dictionary = scene.bay_builder.place_piece("watch_lantern_shack", vpos + Vector3(3.8, 0.0, 2.2), 0.4, false, scene.save)
	var v_crane: Dictionary = scene.bay_builder.place_piece("crane_davit", vpos + Vector3(-3.8, 0.0, -2.5), 0.0, false, scene.save)
	_check(not v_shack.is_empty() and not v_crane.is_empty(), "Built Watch Shack & Crane right on claimed Thermal Vent Outpost plateau")
	scene.npr.convert_subtree(scene.bay_builder)
	scene._update_conditions(true)
	_frame_cam(scene, vpos + Vector3(16.5, 9.5, 16.5), vpos + Vector3(0.0, 3.0, 0.0))
	await _snap("d1-02-outpost-remote-construction.png")

	# ------------------------------------------------------------------
	# 5. STORM WALL CHART SCALE BUGFIX (4,480 m / WORLD_SPAN = 6,000 m)
	# ------------------------------------------------------------------
	_check(absf(BayMapPanel.STORM_WALL_M - 4480.0) < 0.1, "BayMapPanel STORM_WALL_M fixed to 4480.0 m (got %.1f)" % BayMapPanel.STORM_WALL_M)
	_check(absf(BayMapPanel.WORLD_SPAN - 6000.0) < 0.1, "BayMapPanel WORLD_SPAN expanded to 6000.0 m (got %.1f)" % BayMapPanel.WORLD_SPAN)
	scene.step_input(0.05, {"keys": {KEY_M: true}})
	scene.step_input(0.05, {"keys": {}})
	scene.step_input(0.05, {"keys": {KEY_9: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(Vector2(scene.compass_pin_pos.x, scene.compass_pin_pos.z).length() >= 4750.0,
		"Map [9] Frontier pin targets beyond 4,750 m Frontier boundary (r=%.0f m)" % Vector2(scene.compass_pin_pos.x, scene.compass_pin_pos.z).length())
	await _snap("d1-03-fixed-storm-wall-map.png")

	scene.queue_free()
	await process_frame
	if _failures.is_empty():
		print("PASS: deep_structural_build_test (support_graph=ok, cantilever_2=ok, safe_deconstruct=ok, raycast=ok, outpost_frontier_build=ok, map_4480m=ok)")
		quit(0)
	else:
		printerr("FAILED deep_structural_build_test (%d failures)" % _failures.size())
		quit(1)
