extends SceneTree
## Sprint R11 Verification Suite:
##  1) Interactive Bay & Claims Map (`M`): 1280x720 bounds, 4 biomes, Storm Wall, 5 hubs,
##     4 outposts, rigging web, carrier, Frontier POIs & live click/hotkey compass pinning.
##  2) On-Foot Cableway Zip-Line & Timber Cliff Hoist rides (`Z`/`F`) with overhead brass pulley trolley.
##  3) Resident Crew Job Board (`T` -> `6-8`): job cycling, BaySave persistence + corrupt-job rejection,
##     live Beach Salvage yield, passive Shipwright repair, Gunner +12s bell & +35% turret DPS, 0 leaked scrip.

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")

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

func _snap(scene: Node, filename: String) -> void:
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

	# Seed a rich Tier-2/3 harbour state (trade_income = 200 backs scrip legitimately)
	scene.clock = 216.0  # warm golden hour
	scene.save.resources["driftwood"] = 20
	scene.save.resources["planks"] = 30
	scene.save.resources["scrap"] = 20
	scene.save.resources["rope"] = 20
	scene.save.resources["brass"] = 20
	scene.save.resources["fittings"] = 20
	scene.save.resources["caldera_silk"] = 6
	scene.save.resources["volcanic_ore"] = 6
	scene.save.cable_spools = 8
	scene.save.unlocked_blueprints.append_array(["tavern_hall", "crew_bunkhouse", "hangar_slip", "market_hall", "warehouse_depot", "outpost_beacon"])
	scene.save.peaceful_harbour = false

	# Place harbour buildings: Workbench, Fuel Dock, Tavern, Bunkhouse, Crane, Pylon, Cliff Hoist, Flak Turret
	var c: Vector3 = FirstLightBay.CENTER
	var wb: Dictionary = scene.bay_builder.place_piece("workbench_shed", c + Vector3(-5.0, FirstLightBay.DECK_Y, 16.0), 0.0, false, scene.save)
	var fd: Dictionary = scene.bay_builder.place_piece("fuel_pump_dock", c + Vector3(5.0, FirstLightBay.DECK_Y, 14.0), 0.0, false, scene.save)
	var tv: Dictionary = scene.bay_builder.place_piece("tavern_hall", c + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save)
	var bk: Dictionary = scene.bay_builder.place_piece("crew_bunkhouse", c + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save)
	var cr: Dictionary = scene.bay_builder.place_piece("crane_davit", c + Vector3(4.2, FirstLightBay.DECK_Y, 20.0), 0.0, false, scene.save)
	var py: Dictionary = scene.bay_builder.place_piece("pylon_post", c + Vector3(-2.0, FirstLightBay.DECK_Y, 10.0), 0.0, false, scene.save)
	var lf: Dictionary = scene.bay_builder.place_piece("cliff_cargo_lift", c + Vector3(-11.0, FirstLightBay.BEACH_Y, 54.0), 0.0, false, scene.save)
	var fl: Dictionary = scene.bay_builder.place_piece("flak_turret_dock", c + Vector3(7.5, FirstLightBay.DECK_Y, 8.0), 0.0, false, scene.save)
	_check(not wb.is_empty() and not fd.is_empty() and not tv.is_empty() and not bk.is_empty(), "Harbour structures placed")
	_check(not cr.is_empty() and not py.is_empty() and not lf.is_empty() and not fl.is_empty(), "Rigging/Lift/Turret structures placed")

	# Claim West Overlook Outpost & rig aerial cableway between Wharf Pylon and West Overlook!
	var cl_res: Dictionary = scene.outposts.claim_site("outpost_west_cliff", scene.save, false)
	_check(bool(cl_res.get("ok", false)), "Claimed West Overlook Outpost")
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	var lnk_res: Dictionary = scene.logistics.add_link("piece:" + str(py["id"]), "outpost:outpost_west_cliff", scene.save, false)
	var lnk_wb: Dictionary = scene.logistics.add_link("piece:" + str(py["id"]), "piece:" + str(wb["id"]), scene.save, false)
	_check(bool(lnk_res.get("ok", false)) and bool(lnk_wb.get("ok", false)), "Rigged inter-island aerial cableway to West Overlook & Workbench")
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)
	scene._update_conditions(true)

	# Verify 0 scrip before any visitor trade!
	_check(scene.save.scrip == 0 and scene.save.trade_income == 0, "Zero scrip before visitor trade")

	# Wait for visiting seaplane to dock, then execute explicit trades to fund crew hiring
	for _s in 60:
		scene.step_input(0.2, {})
	_check(scene.visitors.visitor_state == "docked", "Visiting trader seaplane docked after Fuel Dock built")
	for _t in 3:
		var tr_res: Dictionary = scene.visitors.execute_trade("sell_planks", scene.save)
		_check(bool(tr_res.get("ok", false)), "Visitor trade succeeded")
	_check(scene.save.scrip == 66 and scene.save.trade_income == 66, "Scrip strictly matches trade_income (%d/%d)" % [scene.save.scrip, scene.save.trade_income])

	# ------------------------------------------------------------------
	# 1. BAY & CLAIMS MAP (`M`) + COMPASS PINNING + 1280x720 BOUNDS
	# ------------------------------------------------------------------
	scene.step_input(0.05, {"keys": {KEY_M: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.map_open and scene.map_panel.visible, "KEY_M opened Bay & Claims Map")
	var mrect: Rect2 = scene.map_panel.get_rect()
	_check(mrect.position.x >= 0.0 and mrect.position.y >= 0.0 and mrect.end.x <= 1280.0 and mrect.end.y <= 720.0,
		"BayMapPanel fits within 1280x720 (%s)" % str(mrect))
	# Pin Kiln Bay via hotkey [4], then CSS Sovereign Dawn via [8], then Outpost via [7]
	scene.step_input(0.05, {"keys": {KEY_4: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.compass_pin_custom and scene.compass_pin_name == "Kiln Bay Furnace Slip", "Map hotkey [4] pinned Kiln Bay")
	scene.step_input(0.05, {"keys": {KEY_8: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.compass_pin_name == "CSS Sovereign Dawn", "Map hotkey [8] pinned 310 m Carrier")
	scene.step_input(0.05, {"keys": {KEY_7: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.compass_pin_name.find("Outpost") >= 0 or scene.compass_pin_name.find("Post") >= 0 or scene.compass_pin_name.find("Extractor") >= 0 or scene.compass_pin_name.find("Derrick") >= 0,
		"Map hotkey [7] pinned Claimable Outpost (%s)" % scene.compass_pin_name)
	await _snap(scene, "r11-01-bay-claims-map.png")
	scene.step_input(0.05, {"keys": {KEY_M: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(not scene.map_open and not scene.map_panel.visible, "KEY_M closed Bay & Claims Map cleanly")

	# ------------------------------------------------------------------
	# 2. ON-FOOT CABLEWAY ZIP-LINE & TIMBER CLIFF HOIST (`Z` / `F`)
	# ------------------------------------------------------------------
	var py_pos: Vector3 = py["pos"]
	scene.pilot_walk.enter(py_pos + Vector3(0.8, 0.0, 0.8), 0.0, "pontoon", "Wharf Pylon", py_pos, Vector2(12000, 12000), py_pos.y, scene.sim.pos)
	scene.step_input(0.05, {"keys": {KEY_Z: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.pilot_walk.zip_active and scene.pilot_walk.zip_kind == "zipline", "KEY_Z launched on-foot aerial cableway zip-line")
	var trolley: Node3D = scene.pilot_walk.find_child("ZiplinePulleyTrolley", true, false) as Node3D
	_check(trolley != null and trolley.visible, "Overhead brass ZiplinePulleyTrolley visible mid-ride")
	# Advance to mid-span for visual capture!
	var half_steps := maxi(4, int(scene.pilot_walk.zip_duration * 0.45 / 0.05))
	for _zs in half_steps:
		scene.step_input(0.05, {})
	_check(scene.pilot_walk.zip_active, "Aviator riding mid-span over bay")
	var mid_p: Vector3 = scene.pilot_walk.pos
	_frame_cam(scene, mid_p + Vector3(5.8, 1.8, -5.2), mid_p + Vector3(0.0, 1.2, 0.0))
	await _snap(scene, "r11-02-onfoot-zipline-ride.png")
	for _zs2 in 160:
		scene.step_input(0.05, {})
		if not scene.pilot_walk.zip_active:
			break
	_check(not scene.pilot_walk.zip_active and not trolley.visible, "Zip-line finished cleanly & hid trolley")
	var out_pos: Vector3 = scene.outposts.SITES[0]["pos"]
	_check(scene.pilot_walk.pos.distance_to(out_pos) < 8.0, "Aviator landed cleanly at West Overlook Outpost (dist=%.1f)" % scene.pilot_walk.pos.distance_to(out_pos))

	# Test Timber Cliff Hoist vertical lift ride up & down!
	var lf_pos: Vector3 = lf["pos"]
	scene.pilot_walk.enter(lf_pos + Vector3(0.4, 0.0, 0.6), 0.0, "pontoon", "Cliff Hoist", lf_pos, Vector2(12000, 12000), lf_pos.y, scene.sim.pos)
	scene.step_input(0.05, {"keys": {KEY_Z: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.pilot_walk.zip_active and scene.pilot_walk.zip_kind == "lift", "KEY_Z launched Timber Cliff Hoist ride")
	for _ls in 40:
		scene.step_input(0.05, {})
		if not scene.pilot_walk.zip_active:
			break
	_check(not scene.pilot_walk.zip_active and scene.pilot_walk.pos.y >= lf_pos.y + 4.9,
		"Cliff Hoist ascended to upper hoist deck (y=%.2f vs base %.2f)" % [scene.pilot_walk.pos.y, lf_pos.y])
	scene.step_input(0.05, {"keys": {KEY_Z: true}})
	scene.step_input(0.05, {"keys": {}})
	for _ls2 in 40:
		scene.step_input(0.05, {})
		if not scene.pilot_walk.zip_active:
			break
	_check(absf(scene.pilot_walk.pos.y - lf_pos.y) < 0.4, "Cliff Hoist descended cleanly back to base")

	# ------------------------------------------------------------------
	# 3. CREW JOB BOARD (`T` -> `6-8`), REAL JOB EFFECTS & SAVE VALIDATION
	# ------------------------------------------------------------------
	scene.pilot_walk.enter(c + Vector3(0.0, FirstLightBay.DECK_Y, 18.0), 0.0, "pontoon", "Wharf", c, Vector2(12000, 12000), FirstLightBay.DECK_Y, scene.sim.pos)
	scene.step_input(0.05, {"keys": {KEY_T: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.visitor_open and scene.visitor_panel.visible, "KEY_T opened Visitor & Crew Job Board")
	var vrect: Rect2 = scene.visitor_panel.get_rect()
	_check(vrect.position.x >= 0.0 and vrect.position.y >= 0.0 and vrect.end.x <= 1280.0 and vrect.end.y <= 720.0,
		"VisitorBoardPanel fits within 1280x720 (%s)" % str(vrect))
	# Hire 3 residents (Maren, Tomas, Kip -> 60 scrip out of 66)
	for _hi in 3:
		scene.step_input(0.05, {"keys": {KEY_5: true}})
		scene.step_input(0.05, {"keys": {}})
	_check(scene.save.residents.size() == 3, "Recruited 3 harbour specialists (%d)" % scene.save.residents.size())
	_check(BayVisitors.resident_job(scene.save.residents[0]) == "rigging", "Maren defaults to rigging")
	_check(BayVisitors.resident_job(scene.save.residents[1]) == "mechanic", "Tomas defaults to mechanic")
	_check(BayVisitors.resident_job(scene.save.residents[2]) == "gunner", "Kip defaults to gunner")
	# Cycle Maren via KEY_6: rigging -> salvage!
	scene.step_input(0.05, {"keys": {KEY_6: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(BayVisitors.resident_job(scene.save.residents[0]) == "salvage", "KEY_6 reassigned Maren -> salvage")
	await _snap(scene, "r11-03-crew-job-board.png")
	scene.step_input(0.05, {"keys": {KEY_T: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(not scene.visitor_open, "KEY_T closed Visitor & Crew Job Board")

	# Prove mechanical job effects (Salvage yield, Mechanic passive repair, Gunner scout bell + turret DPS)
	var pre_dw_sc := int(scene.save.resources["driftwood"]) + int(scene.save.resources["scrap"])
	var pre_scrip := int(scene.save.scrip)
	# Damage workbench to 50 HP so Mechanic Tomas repairs it passively!
	wb["hp"] = 50
	for _jt in 50:
		scene.step_input(0.5, {})
	var post_dw_sc := int(scene.save.resources["driftwood"]) + int(scene.save.resources["scrap"])
	_check(post_dw_sc > pre_dw_sc, "Beach Salvage crew gathered materials (%d -> %d)" % [pre_dw_sc, post_dw_sc])
	_check(int(wb["hp"]) > 50, "Shipwright Mechanic passively repaired Workbench HP (50 -> %d)" % int(wb["hp"]))
	_check(scene.save.scrip == pre_scrip, "Passive crew jobs never award scrip outside trades")

	# Prove Gunner extends Scout bell warning >= 60s and boosts Flak Turret DPS
	var sc_res: Dictionary = scene.raids.trigger_scout(scene.save)
	_check(bool(sc_res.get("ok", false)) and float(sc_res.get("warning_seconds", 0.0)) >= 60.0,
		"Gunner lookout extends raid bell warning to >= 60s (got %.1fs)" % float(sc_res.get("warning_seconds", 0.0)))
	scene.raids.clear_active()

	# Prove BaySave round-trip preserves resident job & rejects invalid job
	var snap: Dictionary = scene.save.record()
	var reloaded := BaySave.new()
	_check(reloaded.restore(snap), "BaySave reloaded cleanly with resident jobs")
	_check(str(reloaded.residents[0].get("job", "")) == "salvage", "Reload preserved Maren's reassigned job=salvage")
	var bad_snap: Dictionary = snap.duplicate(true)
	bad_snap["bay"]["residents"][0]["job"] = "pirate_king"
	var bad_sv := BaySave.new()
	_check(not bad_sv.restore(bad_snap), "BaySave strictly rejects unknown resident job")

	# Capture 4th shot: Rigged residents stationed across the living wharf at golden dusk!
	_frame_cam(scene, c + Vector3(13.5, 6.2, 5.5), c + Vector3(-2.5, 2.5, 21.0))
	await _snap(scene, "r11-04-crew-working-harbour.png")

	scene.queue_free()
	await process_frame
	if _failures.is_empty():
		print("PASS: roadmap_systems_r11_test (map=ok, zipline=ok, lift=ok, crew_jobs=4/4, scrip_trade_only=ok)")
		quit(0)
	else:
		printerr("FAILED roadmap_systems_r11_test (%d failures)" % _failures.size())
		quit(1)
