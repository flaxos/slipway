extends SceneTree
## Frontier Mechanical Expansion · Sprint FM-1 Verification Suite (headless & native 1280x720 High/Low).
## Proves:
##   1. Claimed Frontier Islands register dynamically into BayEngineering ("frontier:<chunk_id>") with
##      solid walkable/buildable coastal Wharf + high Crown Plateau surfaces and [E] step-ashore/board.
##   2. Strict local Frontier Staging Rack custody (zero Home Warehouse teleport) — physical Albatross
##      grapple-drop [F] unloading, 100% conserved deconstruction refund to local Rack, and Crown Vein mining.
##   3. Biome-aware Frontier Power: Caldera Geothermal Vent +25% (90 Tq) Waterwheel, Dry Crown NO WATER
##      refusal, and Citadel High-Crown +25% Exposed Gale Ridge Windmill + safe squall furling.
##   4. Finite shift-bounded Frontier Convoy stock (6/shift, zero infinite printing, restocks on shift
##      rollover, pauses cleanly under raid_blockaded).
##   5. Chunk eviction hides distant Frontier piece meshes cleanly (0 visible at First Light Bay) and
##      re-hydrates them on return; cold reload + Phase IV / MA-7 v1 migration + negative save rejections.

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const Biomes = preload("res://game/biomes.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var checks_passed := 0
var capture_dir := ""
var is_low := false
var save_path := "user://fm1-frontier-staging-power-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok:
		checks_passed += 1
	else:
		failures += 1
		push_error("FAIL: " + label)

func step(keys := {}) -> void:
	scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": keys})

func tap(code: int) -> void:
	step({code: true})
	step()

func boot(clean := true) -> void:
	if clean and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func _find_frontier_outpost(want_biome: String) -> Dictionary:
	for cx in range(-10, 11):
		for cz in range(-10, 11):
			if not ProcgenFrontier.is_frontier_chunk(cx, cz):
				continue
			var sp := ProcgenFrontier.describe_chunk(cx, cz)
			if str(sp.get("poi", "")) == "outpost" and str(sp.get("biome_id", "")) == want_biome:
				return sp
	return {}

func _move_craft(p: Vector3, yaw := 0.0, wet := true, spd := 0.0) -> void:
	scene.mode = "craft"
	scene.pilot_walk.active = false
	scene.pilot_walk.visible = false
	scene.sim.pos = p
	scene.sim.yaw = yaw
	scene.sim.speed = spd
	scene.sim.wet = wet
	scene._update_conditions(true)
	scene._sync_world_views(0.016)

func _find_frontier_landform(want_kind: String) -> Dictionary:
	for cx in range(-10, 11):
		for cz in range(-10, 11):
			if not ProcgenFrontier.is_frontier_chunk(cx, cz):
				continue
			var sp := ProcgenFrontier.describe_chunk(cx, cz)
			var sts: Array = sp.get("stamps", [])
			if not sts.is_empty() and str((sts[0] as Dictionary).get("kind", "")) == want_kind:
				return sp
	return {}

func _visible_rack_crates(cid: String) -> int:
	if scene == null or scene.frontier_content == null:
		return 0
	var pois: Dictionary = scene.frontier_content._pois
	if not pois.has(cid):
		return 0
	var crates: Array = (pois[cid] as Dictionary).get("rack_crates", [])
	var n := 0
	for c in crates:
		if is_instance_valid(c) and (c as Node3D).visible:
			n += 1
	return n

func _rack_label_text(cid: String) -> String:
	if scene == null or scene.frontier_content == null:
		return ""
	var pois: Dictionary = scene.frontier_content._pois
	if not pois.has(cid):
		return ""
	var lbl: Variant = (pois[cid] as Dictionary).get("rack_label")
	return (lbl as Label3D).text if (lbl != null and is_instance_valid(lbl)) else ""

func _capture_at(id: String, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float) -> void:
	scene.clock = clock_val
	scene._update_conditions(true)
	if scene.cockpit_hud != null:
		scene.cockpit_hud.tick_radio(15.0)
	step()
	scene._sync_world_views(0.016)
	if capture_dir.is_empty():
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)
	scene.cam.fov = 58.0
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "FM-1 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func _find_squall_clock() -> float:
	for i in 240:
		var t := 120.0 + float(i) * 7.5
		if float(scene.sky_clock.squall_at(t)) > 0.65:
			return t
	return -1.0

func _find_clear_breeze_clock(pos: Vector3) -> float:
	for i in 180:
		var t := 180.0 + float(i) * 6.0
		if float(scene.sky_clock.squall_at(t)) < 0.20 and float(scene.sky_clock.mist_at(t)) < 0.20:
			var ev := BayPower.evaluate_windmill(pos, scene.sky_clock, t)
			if str(ev["status"]) == "POWERED" and float(ev["factor"]) >= 0.45:
				return t
	return 210.0

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			is_low = true
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	# 1. Deterministic biome Frontier outposts + parse_chunk_id sanity
	var sp_cal := _find_frontier_outpost(Biomes.CALDERA)
	var sp_cit := _find_frontier_outpost(Biomes.CITADEL)
	check(not sp_cal.is_empty() and not sp_cit.is_empty(), "Found deterministic Caldera & Citadel Frontier Outpost chunks")
	var cal_cid := str(sp_cal["id"])
	var cit_cid := str(sp_cit["id"])
	var cal_sid := BayEngineering.frontier_site_id(cal_cid)
	var cit_sid := BayEngineering.frontier_site_id(cit_cid)
	check(bool(ProcgenFrontier.parse_chunk_id(cal_cid).get("ok", false)), "parse_chunk_id accepts valid Frontier chunk")
	check(not bool(ProcgenFrontier.parse_chunk_id("chunk_0_0").get("ok", false)), "parse_chunk_id rejects inner Bay chunk_0_0")
	check(not bool(ProcgenFrontier.parse_chunk_id("bogus_id").get("ok", false)), "parse_chunk_id rejects malformed chunk ID")
	# P0 Crown surface parity across all 3 rendered Frontier landform archetypes!
	var sp_mesa := _find_frontier_landform("carved_mesa")
	var sp_plat := _find_frontier_landform("plateau")
	var sp_arch := _find_frontier_landform("sea_arch")
	check(not sp_mesa.is_empty() and not sp_plat.is_empty() and not sp_arch.is_empty(), "Found carved_mesa, plateau & sea_arch Frontier archetypes")
	var cr_mesa := ProcgenFrontier.crown_surface(sp_mesa)
	var cr_plat := ProcgenFrontier.crown_surface(sp_plat)
	var cr_arch := ProcgenFrontier.crown_surface(sp_arch)
	check(absf(float(cr_mesa["yaw"])) < 0.001 and str(cr_mesa["shape"]) == "ellipse", "carved_mesa crown matches unrotated rendered oval (yaw=0)")
	check(absf(float(cr_plat["yaw"])) < 0.001 and str(cr_plat["shape"]) == "ellipse", "plateau crown matches unrotated rendered top (yaw=0)")
	check(str(cr_arch["shape"]) == "box" and float((cr_arch["half"] as Vector2).y) <= 7.0, "sea_arch crown half-Z stays strictly inside vaulted rock arch (<= 7.0 m)")

	await boot(true)
	# Seed isolated Frontier unlock & starting warehouse stores for claiming + real cargo packing
	scene.save.civic_state = {
		"evening_pilot_id": "", "evening_rotations": 0, "evening_duty_left_s": 0.0, "evening_last_shift_run": -1,
		"evening_pending_oid": "", "last_rotation_clock": -999.0, "lit_windows": 2,
		"lee_build_state": "built", "lee_build_progress": 1.0, "lee_market_stock": 3,
		"timetable_open": true, "festival_active": true, "festival_clock": 0.0,
		"queue_board_up": false, "quieted_piece_id": "", "quieted_label": "", "recoveries_count": 0,
		"collective_budget": 120, "last_shift_restocked": 0, "civic_plots": {},
		"post_festival_choice": "compact_owner", "ambition_progress": 1, "ambition_complete": true,
		"frontier_unlocked": true, "challenges_completed": 0, "active_challenge": {},
	}
	scene.save.resources["planks"] = 24
	scene.save.resources["driftwood"] = 24
	scene.save.resources["fittings"] = 18
	scene.save.resources["brass"] = 18
	scene.save.resources["scrap"] = 18
	scene.save.resources["rope"] = 18

	var cal_dock: Vector3 = sp_cal["dock_pos"]
	var cal_crown_info: Dictionary = ProcgenFrontier.crown_surface(sp_cal)
	var cal_crown: Vector3 = cal_crown_info["pos"]
	var cal_geo: Vector3 = ProcgenFrontier.frontier_geothermal_pos(sp_cal)
	check(cal_geo != Vector3.ZERO, "Caldera Frontier outpost defines a coastal Geothermal Vent position")
	check(cal_crown.y >= 26.0, "Caldera Frontier Crown plateau elevated >= 26 m (got %.1f)" % cal_crown.y)

	# 2. Before claiming: Frontier island cannot be built on or stepped ashore as an engineering site
	_move_craft(cal_dock + Vector3(-16.0, 0.35, 16.0), 0.5, true, 0.0)
	check(not scene.bay_builder.is_in_buildable_zone(cal_dock, scene.save), "Unclaimed Frontier Dock rejected for building")
	check(not scene.bay_builder.is_in_buildable_zone(cal_crown, scene.save), "Unclaimed Frontier Crown rejected for building")
	check(BayEngineering.site_at_pos(cal_dock).is_empty(), "Unclaimed Frontier Island absent from BayEngineering")

	# 3. Claim Caldera Frontier Island via real [F] interaction
	tap(KEY_F)
	check(scene.save.frontier_claims.has(cal_cid), "Claimed Caldera Frontier Island via [F]")
	check(BayEngineering.site_at_pos(cal_dock) == cal_sid, "Claimed Frontier Dock dynamically registered in BayEngineering")
	check(BayEngineering.site_at_pos(cal_crown) == cal_sid, "Claimed Frontier Crown dynamically registered in BayEngineering")
	check(scene.bay_builder.is_in_buildable_zone(cal_dock, scene.save) and scene.bay_builder.is_in_buildable_zone(cal_crown, scene.save), "Both Frontier Dock & High Crown unlocked for construction")
	var cal_rec: Dictionary = (scene.save.frontier_state["settlements"] as Dictionary).get(cal_cid, {})
	check(int(cal_rec.get("convoy_stock", -1)) == FrontierContent.BASE_SHIFT_CONVOY_STOCK, "Claimed Frontier seeded finite convoy_stock = 6")
	check(int(cal_rec.get("vein_charges", -1)) == 14 and int(cal_rec.get("level", -1)) == 0, "Claimed Frontier seeded vein_charges = 14, level = 0")

	# 4. Strict local Frontier Staging Rack custody (ZERO Home Warehouse teleport!)
	var home_planks_before := int(scene.save.resources["planks"])
	var home_brass_before := int(scene.save.resources["brass"])
	var unstaged_try: Dictionary = scene.bay_builder.place_piece("waterwheel_mill", cal_geo + Vector3(3.2, 0.0, 1.5), 0.0, false, scene.save)
	check(unstaged_try.is_empty(), "Unstaged Frontier build rejected despite abundant Home Warehouse stores (zero teleport)")
	# P1-2: High-Y above Frontier site cannot bypass BayEngineering into Home Warehouse!
	var high_y_chk: Dictionary = scene.bay_builder.can_place(preload("res://game/kit/kit_catalog.gd").get_piece("watch_lantern_shack"), cal_crown + Vector3(0.0, 52.0, 0.0), false, scene.save.resources, [], scene.save)
	check(not bool(high_y_chk["ok"]), "High-Y position above Frontier Crown cannot fall through to Home Warehouse")
	check(int(scene.save.resources["planks"]) == home_planks_before and int(scene.save.resources["brass"]) == home_brass_before, "Rejected unstaged Frontier build left Home Warehouse 100% untouched")

	# 5. Physical Albatross cargo haul & grapple-drop [F] into Frontier Staging Rack (100% conservation!)
	scene.save.vehicle_cargo["craft"] = {
		"lot_id": scene.save.alloc_lot_id(),
		"origin_hub": "first_light",
		"mark": "FL -> FRONTIER",
		"items": {"planks": 8, "scrap": 8, "rope": 6, "fittings": 4, "brass": 4},
	}
	tap(KEY_F)
	var cal_rack_tot := BayEngineering.rack_total_count(scene.save, cal_sid)
	check(cal_rack_tot == 30, "Albatross [F] physically staged all 30 units into Caldera Frontier Rack (got %d)" % cal_rack_tot)
	check(not scene.save.has_vehicle_cargo("craft"), "Albatross cargo hold emptied atomically upon Frontier staging")
	check(int(scene.save.resources["planks"]) == home_planks_before, "Home Warehouse untouched by physical Frontier offload")

	# 6. [E] Step Ashore at claimed Frontier Dock + walkable surfaces (Dock, Geothermal, High Crown) + Crown Vein mining!
	check(scene.can_step_ashore(), "Albatross moored off claimed Frontier Dock can step ashore [E]")
	tap(KEY_E)
	check(scene.mode == "foot", "Pressing [E] at claimed Frontier Dock stepped ashore on foot")
	var dist_from_beacon := Vector2(scene.pilot_walk.pos.x - cal_dock.x, scene.pilot_walk.pos.z - cal_dock.z).length()
	check(dist_from_beacon >= 3.5 and dist_from_beacon <= 9.0, "Aviator stepped onto clear dock apron beside outpost_beacon (dist=%.1f m)" % dist_from_beacon)
	check(scene._walk_floor_query(cal_dock, cal_dock.y) > 0.5, "Frontier Dock apron walkable floor query valid")
	check(scene._walk_floor_query(cal_geo, cal_geo.y) > 0.5, "Caldera Geothermal bench walkable floor query valid")
	check(absf(scene._walk_floor_query(cal_crown, cal_crown.y) - cal_crown.y) <= 0.6, "Frontier High Crown plateau walkable floor query matches crown_y")
	var cal_chalf: Vector2 = cal_crown_info["half"]
	var off_ellipse_pt := cal_crown + Vector3(cal_chalf.x * 0.92, 0.0, cal_chalf.y * 0.92)
	check(BayEngineering.walkable_floor_near(off_ellipse_pt, cal_crown.y) < -100.0, "Corner outside elliptical Frontier Crown rejects air-walking")

	# Capture Shot 1: Caldera Frontier Staging Rack with physical crates, Survey Pylon, Albatross & standing aviator on clear dock apron!
	var cal_rack_p := BayEngineering.rack_world_pos(cal_sid)
	var cal_out := Vector3(cal_dock.x - cal_crown.x, 0.0, cal_dock.z - cal_crown.z).normalized()
	if cal_out.length_squared() < 0.01:
		cal_out = Vector3.FORWARD
	var cal_side := Vector3(-cal_out.z, 0.0, cal_out.x)
	await _capture_at("fm1-01-caldera-staging-and-survey", cal_rack_p + cal_out * 14.5 - cal_side * 9.5 + Vector3(0.0, 5.8, 0.0), cal_rack_p.lerp(scene.pilot_walk.pos, 0.35) + Vector3(0.0, 1.8, 0.0), 562.0)

	# Mine 1 unit from Frontier Crown Vein on foot -> adds +1 ore/scrap directly to Frontier Staging Rack & decrements vein_charges!
	var cal_dep_p := BayEngineering.deposit_world_pos(cal_sid)
	scene.pilot_walk.pos = cal_dep_p + Vector3(1.8, 0.0, 0.0)
	scene.pilot_walk.position = scene.pilot_walk.pos
	scene.pilot_walk.floor_y = cal_dep_p.y
	# P1-5: Standing on the high Crown 60+ m away from moored Albatross MUST NOT allow teleport boarding!
	check(not scene.near_craft(), "Standing on Frontier High Crown cannot teleport-board moored Albatross at dock")
	var pre_rack_mine := BayEngineering.rack_total_count(scene.save, cal_sid)
	var pre_vein := BayEngineering.deposit_charges_left(scene.save, cal_sid)
	tap(KEY_F)
	check(BayEngineering.rack_total_count(scene.save, cal_sid) == pre_rack_mine + 1, "On-foot Crown Vein mining [F] added +1 material to Frontier Staging Rack")
	check(BayEngineering.deposit_charges_left(scene.save, cal_sid) == pre_vein - 1, "Crown Vein deposit charges decremented strictly by 1")
	check(int(((scene.save.frontier_state["settlements"] as Dictionary)[cal_cid] as Dictionary).get("vein_charges", -1)) == pre_vein - 1, "frontier_state.vein_charges stays synchronized with deposit_charges_left")

	# Step back to Dock and re-board Albatross with [E]
	scene.pilot_walk.pos = cal_dock
	scene.pilot_walk.position = cal_dock
	scene.pilot_walk.floor_y = cal_dock.y
	check(scene.near_craft(), "Aviator standing on Frontier Dock can re-board moored Albatross")
	tap(KEY_E)
	check(scene.mode == "craft", "Pressing [E] from claimed Frontier Dock cleanly re-boarded Albatross")

	# 7. Caldera Frontier Geothermal Vent +25% (90 Tq) Waterwheel vs Dry Crown NO WATER refusal + local refund!
	var wp_geo := BayPower.water_site_profile(cal_geo + Vector3(4.6, 0.0, 2.2))
	var wp_dry := BayPower.water_site_profile(cal_crown)
	check(bool(wp_geo["ok"]) and str(wp_geo["kind"]) == "frontier_geothermal" and absf(float(wp_geo["torque_mult"]) - 1.25) < 0.01, "Caldera Frontier Geothermal Vent gives +25% waterwheel profile")
	check(not bool(wp_dry["ok"]) and str(wp_dry["kind"]) == "dry_cliff", "Dry High Frontier Crown refuses waterwheel (NO WATER)")

	var rack_pre_ww := BayEngineering.rack_total_count(scene.save, cal_sid)
	var ww_geo: Dictionary = scene.bay_builder.place_piece("waterwheel_mill", cal_geo + Vector3(4.6, 0.0, 2.2), 0.0, false, scene.save)
	check(not ww_geo.is_empty(), "Placed Waterwheel Mill beside Caldera Geothermal Vent paid from Frontier Rack")
	check(int(scene.save.resources["planks"]) == home_planks_before, "Frontier Waterwheel drew zero Home Warehouse planks")
	var rack_after_ww := BayEngineering.rack_total_count(scene.save, cal_sid)
	check(rack_after_ww < rack_pre_ww, "Frontier Waterwheel debited strictly from local Frontier Staging Rack")

	# Place a dry Crown Waterwheel to verify NO WATER refusal, then deconstruct to prove 100% local Rack refund!
	var ww_dry: Dictionary = scene.bay_builder.place_piece("waterwheel_mill", cal_crown + Vector3(-3.5, 0.0, -2.5), 0.0, false, scene.save)
	check(not ww_dry.is_empty(), "Placed test Waterwheel on dry Frontier Crown to verify NO WATER power status")
	scene.power_net.step(0.1, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	var st_geo: Dictionary = scene.power_net.node_status.get(str(ww_geo.get("id", "")), {})
	var st_dry: Dictionary = scene.power_net.node_status.get(str(ww_dry.get("id", "")), {})
	check(str(st_geo.get("status", "")) == "POWERED" and absf(float(st_geo.get("available_torque", 0.0)) - 90.0) <= 0.5, "Caldera Geothermal Waterwheel delivers 90.0 Tq (+25%% boost, got %.1f)" % float(st_geo.get("available_torque", 0.0)))
	check(str(st_dry.get("status", "")) == "NO WATER" and float(st_dry.get("available_torque", -1.0)) == 0.0, "Dry Frontier Crown Waterwheel cleanly reports NO WATER (0 Tq)")
	var dec_ok: bool = (not ww_dry.is_empty()) and scene.bay_builder.deconstruct_piece(str(ww_dry["id"]), scene.save, true, false)
	check(dec_ok and BayEngineering.rack_total_count(scene.save, cal_sid) == rack_after_ww, "Deconstructing Frontier Crown piece refunded 100% back into local Frontier Staging Rack")
	check(int(scene.save.resources["planks"]) == home_planks_before, "Deconstructing Frontier piece leaked zero materials into Home Warehouse")

	# Capture Shot 2: Caldera Geothermal Vent Flume GLB + spinning 90 Tq Waterwheel Mill
	if scene.frontier_content != null:
		scene.frontier_content.sync_from_save(scene.save)
	scene.power_net.step(0.25, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	await _capture_at("fm1-02-caldera-geothermal-waterwheel", cal_geo + cal_out * 14.5 + cal_side * 11.5 + Vector3(0.0, 6.4, 0.0), cal_geo + Vector3(2.2, 2.2, 1.0), 592.0)

	# 8. Citadel Frontier High-Crown +25% Exposed Gale Ridge Windmill & safe Squall Furling!
	var cit_dock: Vector3 = sp_cit["dock_pos"]
	var cit_crown: Vector3 = ProcgenFrontier.crown_surface(sp_cit)["pos"]
	_move_craft(cit_dock + Vector3(16.0, 0.35, -16.0), -0.4, true, 0.0)
	tap(KEY_F)
	check(scene.save.frontier_claims.has(cit_cid), "Claimed Citadel Frontier Island via [F]")
	scene.save.vehicle_cargo["craft"] = {
		"lot_id": scene.save.alloc_lot_id(),
		"origin_hub": "first_light",
		"mark": "FL -> CITADEL FR",
		"items": {"planks": 6, "scrap": 6, "rope": 6, "fittings": 4, "brass": 4},
	}
	tap(KEY_F)
	check(BayEngineering.rack_total_count(scene.save, cit_sid) == 26, "Staged 26 construction units into Citadel Frontier Rack via Albatross [F]")
	var cit_wm: Dictionary = scene.bay_builder.place_piece("sail_windmill", cit_crown + Vector3(-8.5, 0.0, -4.5), 0.0, false, scene.save)
	check(not cit_wm.is_empty(), "Built Sail Windmill on high Citadel Frontier Crown (y=%.1f m) from local Rack" % cit_crown.y)

	var breeze_t := _find_clear_breeze_clock(cit_crown)
	var ev_cit := BayPower.evaluate_windmill(cit_crown, scene.sky_clock, breeze_t)
	var ev_cove := BayPower.evaluate_windmill(Vector3(-320.0, 1.05, 620.0), scene.sky_clock, breeze_t)
	var ev_inner_cit := BayPower.evaluate_windmill(Biomes.HIGHSPIRE_CITADEL + Vector3(0.0, 30.0, 0.0), scene.sky_clock, breeze_t)
	check(str(ev_cit["topo_tag"]) == "FRONTIER GALE RIDGE (+25%)" and absf(float(ev_cit["ridge_bonus"]) - 0.25) < 0.01, "Citadel High-Crown Windmill carries FRONTIER GALE RIDGE (+25%) bonus")
	check(str(ev_inner_cit["topo_tag"]) != "FRONTIER GALE RIDGE (+25%)", "Inner Highspire Citadel does not falsely receive Frontier Gale Ridge tag")
	check(float(ev_cit["factor"]) > float(ev_cove["factor"]), "Citadel High-Crown Windmill outperforms sheltered First Light Cove (%.2f > %.2f)" % [float(ev_cit["factor"]), float(ev_cove["factor"])])
	var sq_t := _find_squall_clock()
	check(sq_t > 0.0, "Found deterministic squall window for Frontier windmill furling test")
	if sq_t > 0.0:
		var ev_sq := BayPower.evaluate_windmill(cit_crown, scene.sky_clock, sq_t)
		check(str(ev_sq["status"]) == "FURLED (GUST)" and float(ev_sq["factor"]) == 0.0, "Citadel Frontier Windmill safely furls during squall gusts")

	# Capture Shot 3: Citadel High-Crown Windmill & Crown Vein overlooking Frontier clouds
	scene.clock = breeze_t
	scene.power_net.step(0.25, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	var cit_out := Vector3(cit_dock.x - cit_crown.x, 0.0, cit_dock.z - cit_crown.z).normalized()
	if cit_out.length_squared() < 0.01:
		cit_out = Vector3.FORWARD
	var cit_side := Vector3(-cit_out.z, 0.0, cit_out.x)
	await _capture_at("fm1-03-citadel-crown-windmill", cit_crown + cit_out * 21.0 + cit_side * 12.0 + Vector3(0.0, 11.5, 0.0), cit_crown + Vector3(-3.5, 5.5, -2.0), breeze_t)

	# 9. Finite Shift-Bounded Frontier Convoy Stock & Shift Rollover Restock (plus raid_blockaded pause!)
	var fc = scene.frontier_content
	var ore_start := int(scene.save.resources["volcanic_ore"])
	var deliv_start := int(fc.convoy_deliveries)
	# Step 10 x 12.2 s = 122 s directly on frontier_content without advancing shift_next_clock!
	for _ci in 10:
		fc.step(FrontierContent.FRONTIER_CONVOY_INTERVAL + 0.1, scene.clock, cit_dock, scene.save)
	var deliv_delta := int(fc.convoy_deliveries) - deliv_start
	var cal_stk_after := int(((scene.save.frontier_state["settlements"] as Dictionary)[cal_cid] as Dictionary).get("convoy_stock", -1))
	var cit_stk_after := int(((scene.save.frontier_state["settlements"] as Dictionary)[cit_cid] as Dictionary).get("convoy_stock", -1))
	check(deliv_delta == FrontierContent.BASE_SHIFT_CONVOY_STOCK * 2, "2 Frontier Islands delivered exact shift cap (%d == 12) then halted (zero infinite printing)" % deliv_delta)
	check(int(scene.save.resources["volcanic_ore"]) == ore_start + deliv_delta, "Volcanic Ore conserved exact 1:1 with finite convoy deliveries")
	check(cal_stk_after == 0 and cit_stk_after == 0, "Both Frontier settlements depleted convoy_stock to 0 until shift rollover")
	# Mark Citadel blockaded, trigger real shift rollover via visitors -> Caldera restocks to 6, Citadel stays 0!
	((scene.save.frontier_state["settlements"] as Dictionary)[cit_cid] as Dictionary)["raid_blockaded"] = true
	var pre_shift := int(scene.save.shift_index)
	scene.clock = float(scene.save.shift_next_clock) + 1.0
	step()
	check(int(scene.save.shift_index) == pre_shift + 1, "Shift rollover advanced shift_index via normal BayVisitors clock")
	check(int(((scene.save.frontier_state["settlements"] as Dictionary)[cal_cid] as Dictionary).get("convoy_stock", -1)) == FrontierContent.BASE_SHIFT_CONVOY_STOCK, "Shift rollover restocked unblocked Caldera Frontier convoy_stock to 6")
	check(BayEngineering.deposit_charges_left(scene.save, cal_sid) == 14, "Shift rollover refreshed Caldera Crown Vein to 14 charges")
	check(int(((scene.save.frontier_state["settlements"] as Dictionary)[cit_cid] as Dictionary).get("convoy_stock", -1)) == 0, "raid_blockaded Citadel Frontier skipped convoy restock cleanly")
	((scene.save.frontier_state["settlements"] as Dictionary)[cit_cid] as Dictionary)["raid_blockaded"] = false

	# 10. Chunk Eviction & Return Re-Hydration Piece + PowerGauge + Staging Rack Visual Lifecycle
	_move_craft(Vector3(-320.0, 28.0, 620.0), 0.0, false, 24.0)
	var vis_at_bay: Dictionary = scene.bay_builder.sync_frontier_piece_visibility(scene.frontier)
	var gvis_at_bay: Dictionary = scene.power_net.sync_gauge_visibility(scene.bay_builder)
	check(scene.frontier.active_chunks.is_empty(), "Returning to First Light Bay evicted all Frontier chunks")
	check(int(vis_at_bay["frontier_pieces"]) >= 2 and int(vis_at_bay["visible_frontier_pieces"]) == 0, "All placed Frontier pieces hidden cleanly while at First Light Bay (0 stray meshes)")
	check(int(gvis_at_bay["total_gauges"]) >= 2 and int(gvis_at_bay["visible_gauges"]) == 0, "All Frontier PowerGauge_<pid> nodes hidden cleanly when chunks evicted (0 floating gauges)")

	# Fly back to Caldera Frontier -> Caldera piece + gauge visible AND Staging Rack hydrates stacked crates on re-entry!
	_move_craft(cal_dock + Vector3(-16.0, 0.35, 16.0), 0.5, true, 0.0)
	var vis_at_cal: Dictionary = scene.bay_builder.sync_frontier_piece_visibility(scene.frontier)
	var gvis_at_cal: Dictionary = scene.power_net.sync_gauge_visibility(scene.bay_builder)
	check(int(vis_at_cal["visible_frontier_pieces"]) == 1, "Returning to Caldera Frontier restored only Caldera piece visibility (1/%d)" % int(vis_at_cal["frontier_pieces"]))
	check(int(gvis_at_cal["visible_gauges"]) == 1, "Returning to Caldera Frontier restored only Caldera PowerGauge visibility (1/%d)" % int(gvis_at_cal["total_gauges"]))
	check(_visible_rack_crates(cal_cid) >= 6 and _rack_label_text(cal_cid).find("(%d/32)" % BayEngineering.rack_total_count(scene.save, cal_sid)) >= 0, "Re-entering evicted Caldera chunk hydrated physical stacked crates & green rack count immediately")

	# 11. Cold Save/Reload preserving Frontier pieces, Staging Rack, frontier_state & 90 Tq Geothermal power!
	var saved_cal_rack := BayEngineering.rack_total_count(scene.save, cal_sid)
	var saved_cit_rack := BayEngineering.rack_total_count(scene.save, cit_sid)
	scene._save_now()
	scene.queue_free()
	await process_frame

	await boot(false)
	check(scene.load_status == "ok", "Cold FM-1 Frontier save reloaded cleanly")
	check(scene.save.frontier_claims.has(cal_cid) and scene.save.frontier_claims.has(cit_cid), "Cold reload preserved both Frontier claims")
	check(BayEngineering.rack_total_count(scene.save, cal_sid) == saved_cal_rack and BayEngineering.rack_total_count(scene.save, cit_sid) == saved_cit_rack, "Cold reload preserved exact Frontier Staging Rack inventories")
	_move_craft(cal_dock + Vector3(-18.0, 0.35, 18.0), 0.5, true, 0.0)
	scene.power_net.step(0.2, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	check(_visible_rack_crates(cal_cid) >= 6 and _rack_label_text(cal_cid).find("(%d/32)" % saved_cal_rack) >= 0, "Cold reload hydrated physical stacked crates & persisted (%d/32) label on Frontier Staging Rack" % saved_cal_rack)
	var reloaded_ww_ok := false
	for p in scene.bay_builder.placed:
		if str(p["kit_id"]) == "waterwheel_mill" and (p["pos"] as Vector3).distance_to(cal_geo) <= 12.0:
			var r_st: Dictionary = scene.power_net.node_status.get(str(p["id"]), {})
			if str(r_st.get("status", "")) == "POWERED" and absf(float(r_st.get("available_torque", 0.0)) - 90.0) <= 0.5:
				reloaded_ww_ok = true
	check(reloaded_ww_ok, "Cold reload re-hydrated Caldera Geothermal Waterwheel at 90.0 Tq")

	# Capture Shot 4: Post-cold-reload overview of persisted Caldera Frontier Hold at warm golden dusk
	await _capture_at("fm1-04-cold-reload-frontier-hold", cal_dock + cal_out * 28.0 + cal_side * 16.0 + Vector3(0.0, 14.5, 0.0), cal_dock.lerp(cal_geo, 0.5) + Vector3(0.0, 3.0, 0.0), 618.0)

	# 12. Legacy Phase IV & MA-7 v1 lossless migration + Negative malformed frontier_state / staging_racks rejections!
	var valid_dict: Dictionary = scene.save.record()
	# Legacy MA-7 v1 save (omits frontier_state, keeps archipelago_growth & staging_racks)
	var ma7_legacy: Dictionary = valid_dict.duplicate(true)
	(ma7_legacy["bay"] as Dictionary).erase("frontier_state")
	var chk_ma7 := BaySave.new()
	check(chk_ma7.restore(ma7_legacy), "Authentic MA-7 v1 save (without frontier_state) migrates losslessly")
	check((chk_ma7.frontier_state["settlements"] as Dictionary).is_empty(), "Migrated MA-7 save defaults cleanly to empty frontier_state")

	# Legacy Phase IV v1 save (omits all MA-1..MA-6 + FM-1 blocks)
	var p4_legacy: Dictionary = valid_dict.duplicate(true)
	var p4_bay: Dictionary = p4_legacy["bay"]
	for drop_k in ["staging_racks", "proven_blueprints", "commissioned_pieces", "power_state", "industry_stations", "freight_routes", "skycar_lines", "archipelago_growth", "frontier_state"]:
		p4_bay.erase(drop_k)
	p4_bay["pieces"] = []
	var chk_p4 := BaySave.new()
	check(chk_p4.restore(p4_legacy), "Authentic Phase IV v1 save migrates losslessly with empty FM-1 defaults")

	# Negative 1: Unclaimed frontier staging rack rejected
	var bad_unclaimed_rk: Dictionary = valid_dict.duplicate(true)
	(bad_unclaimed_rk["bay"]["staging_racks"] as Dictionary)["frontier:chunk_7_7"] = {"pos": [6300.0, 1.0, 6300.0], "items": {"planks": 2}, "cap": 32, "deposit_spent": 0}
	check(not BaySave.new().restore(bad_unclaimed_rk), "Rejected unclaimed frontier:<chunk> key in staging_racks")

	# Negative 2: Non-frontier inner chunk_0_0 in staging_racks rejected even if inserted into claims
	var bad_inner_rk: Dictionary = valid_dict.duplicate(true)
	(bad_inner_rk["bay"]["frontier_claims"] as Array).append("chunk_0_0")
	(bad_inner_rk["bay"]["staging_racks"] as Dictionary)["frontier:chunk_0_0"] = {"pos": [0.0, 1.0, 0.0], "items": {"planks": 1}, "cap": 32, "deposit_spent": 0}
	check(not BaySave.new().restore(bad_inner_rk), "Rejected non-frontier chunk_0_0 in staging_racks")

	# Negative 3: Forged level=3 in frontier_state rejected
	var bad_lvl: Dictionary = valid_dict.duplicate(true)
	((bad_lvl["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary)["level"] = 3
	check(not BaySave.new().restore(bad_lvl), "Rejected forged level=3 in frontier_state.settlements")

	# Negative 4: Unclaimed settlement key in frontier_state rejected
	var bad_set: Dictionary = valid_dict.duplicate(true)
	(bad_set["bay"]["frontier_state"]["settlements"] as Dictionary)["chunk_8_8"] = ((bad_set["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary).duplicate(true)
	check(not BaySave.new().restore(bad_set), "Rejected unclaimed chunk key in frontier_state.settlements")

	# Negative 5: Wrong biome_id mismatch rejected
	var bad_bio: Dictionary = valid_dict.duplicate(true)
	((bad_bio["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary)["biome_id"] = Biomes.SUNBREAK
	check(not BaySave.new().restore(bad_bio), "Rejected mismatched biome_id in frontier_state.settlements")

	# Negative 6: Out-of-range convoy_stock=99 rejected
	var bad_stk: Dictionary = valid_dict.duplicate(true)
	((bad_stk["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary)["convoy_stock"] = 99
	check(not BaySave.new().restore(bad_stk), "Rejected out-of-range convoy_stock=99 in frontier_state")

	# Negative 7: Impossible served_shifts > last_served_shift + 1 rejected
	var bad_sh: Dictionary = valid_dict.duplicate(true)
	var bsd: Dictionary = (bad_sh["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid]
	bsd["served_shifts"] = 1
	bsd["last_served_shift"] = -1
	check(not BaySave.new().restore(bad_sh), "Rejected impossible served_shifts > 0 with last_served_shift = -1")

	# Negative 8: Unknown pioneer_crew resident ID rejected
	var bad_crew: Dictionary = valid_dict.duplicate(true)
	(bad_crew["bay"]["frontier_state"]["pioneer_crew"] as Array).append("ghost_pioneer_99")
	check(not BaySave.new().restore(bad_crew), "Rejected orphan pioneer_crew resident ID in frontier_state")

	# Negative 9: deposit_spent vs vein_charges cross-field mismatch rejected
	var bad_vein_drift: Dictionary = valid_dict.duplicate(true)
	(bad_vein_drift["bay"]["staging_racks"][cal_sid] as Dictionary)["deposit_spent"] = 4
	((bad_vein_drift["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary)["vein_charges"] = 14
	check(not BaySave.new().restore(bad_vein_drift), "Rejected deposit_spent (4) vs vein_charges (14) drift in frontier_state")

	# Negative 10: served_shifts == 0 with non-zero freight_tons rejected
	var bad_zero_sh: Dictionary = valid_dict.duplicate(true)
	((bad_zero_sh["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary)["freight_tons"] = 5
	check(not BaySave.new().restore(bad_zero_sh), "Rejected freight_tons > 0 with served_shifts == 0 in frontier_state")

	# Negative 11: Tampered dock_pos shifted off deterministic chunk coordinates rejected
	var bad_dpos: Dictionary = valid_dict.duplicate(true)
	var old_dp: Array = ((bad_dpos["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary)["dock_pos"]
	((bad_dpos["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary)["dock_pos"] = [float(old_dp[0]) + 25.0, float(old_dp[1]), float(old_dp[2])]
	check(not BaySave.new().restore(bad_dpos), "Rejected tampered dock_pos off deterministic Frontier chunk spec")

	# Negative 12: Over-cap convoy_stock > 6 on Lv 0 settlement rejected
	var bad_cs_cap: Dictionary = valid_dict.duplicate(true)
	((bad_cs_cap["bay"]["frontier_state"]["settlements"] as Dictionary)[cal_cid] as Dictionary)["convoy_stock"] = 12
	check(not BaySave.new().restore(bad_cs_cap), "Rejected over-cap convoy_stock=12 on Lv 0 Frontier settlement")

	scene.queue_free()
	await process_frame

	if failures == 0:
		print("PASS: fm1_frontier_staging_power_test (%d/%d checks PASS · Caldera=%s geo=90Tq, Citadel=%s ridge=+25%%, finite convoys, eviction/re-entry+gauges+crates, cold reload, v1 migration & 12 negative guards)" % [checks_passed, checks_passed, cal_cid, cit_cid])
		quit(0)
	else:
		push_error("FAIL: fm1_frontier_staging_power_test had %d failures (%d passed)" % [failures, checks_passed])
		quit(1)
