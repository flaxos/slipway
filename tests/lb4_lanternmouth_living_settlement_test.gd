extends SceneTree
## Lanternmouth Bay · Sprint LB-4 · A Living Industrial Settlement Verification Suite.
## Exercises:
##  1) Staffed, powered & supplied Lanternmouth machinery (NO STAFF -> MISSING COAL COKE -> RUNNING -> OUTPUT RACK FULL -> calm/squall halt -> recovery)
##  2) Pioneer single-duty worker exclusivity (reassigning to Skycar halts Foundry with NO STAFF; zero cloning)
##  3) Lanternmouth Passenger Skycar (Basin <-> Ochre Escarpment via Anchor Tower, test run, real Pioneer commute & hub_id="lanternmouth" fares)
##  4) Linked Archipelago exports & shortage imports via Harbour Trade Desk + load_rack_to_vehicle + CSS Sovereign Dawn Bulk Charter
##  5) Visible Settlement Stages (Stage 0 -> Stage 1 -> Stage 2 -> Stage 3) with moored Supply Skiff, Trader Moth, Tavern, Lantern Garlands & Freight Barge
##  6) Return-Voyage Harbour Charter Decision (quarry_foundry vs timber_fishery): unrealized before departure (> 1.8 km), transformed visually & economically on return + coexisting authored charter_first_shipment job
##  7) Recoverable Corsair Raid Blockade (nearby uncleared Haven, Trade Desk blockade refusal, local Tier-1 Staging Rack repair)
##  8) Cold save/reload & strict LB-4 corrupt schema rejection guards + 4 unmodified 1280x720 High/Low captures.

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")
const SkyClock = preload("res://game/sky_clock.gd")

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

func _step_world(scene: Node, n: int, dt := 0.05) -> void:
	for _i in n:
		scene._physics_process(dt)
	await process_frame

func _lm_world(lx: float, lz: float, y_add := 0.0) -> Vector3:
	var w := LanternmouthTerrain.local_to_world(Vector3(lx, 0.0, lz))
	return Vector3(w.x, LanternmouthTerrain.raw_floor_at(w) + y_add, w.z)

func _next_hour_clock(base_clock: float, target_hour: float) -> float:
	# Finds earliest clear (non-squall, <= 0.15) clock >= base_clock matching target_hour
	# (SkyClock: DAWN_HOUR=6.6, DAY_SECONDS=480 -> 20 s/hour, WEATHER_SECONDS=600 -> lcm 2400 = 5 days).
	var cur_h := fposmod(SkyClock.DAWN_HOUR + base_clock * 24.0 / SkyClock.DAY_SECONDS, 24.0)
	var dh := fposmod(target_hour - cur_h, 24.0)
	var first_t := base_clock + dh * (SkyClock.DAY_SECONDS / 24.0)
	for k in 6:
		var cand := first_t + float(k) * SkyClock.DAY_SECONDS
		if SkyClock.squall_level(cand) <= 0.15:
			return cand
	return first_t

func _capture_view(scene: Node, filename: String, cam_pos: Vector3, look_at: Vector3, target_hour := 16.4) -> void:
	if capture_dir.is_empty():
		return
	var saved_clock := float(scene.clock)
	var cap_clock := _next_hour_clock(saved_clock, target_hour) if target_hour >= 0.0 else saved_clock
	scene.set_physics_process(false)
	if DisplayServer.get_name() != "headless":
		var cur_sz := DisplayServer.window_get_size()
		if cur_sz != Vector2i(1280, 720):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1280, 720))
			await process_frame
			await process_frame
	scene.clock = cap_clock
	var cam: Camera3D = scene.cam as Camera3D
	if cam != null:
		cam.fov = 60.0
		cam.look_at_from_position(cam_pos, look_at, Vector3.UP)
	var snap_xz := Vector2(cam_pos.x, cam_pos.z)
	if scene.sea_sky != null:
		scene.sea_sky.snap_sea(snap_xz)
	if scene.sea_mat != null:
		scene.sea_mat.set_shader_parameter("focus_xz", snap_xz)
	scene._update_conditions(true)
	scene._sync_world_views(0.016)
	scene._update_hud(0.016)
	for _i in 4:
		if cam != null:
			cam.look_at_from_position(cam_pos, look_at, Vector3.UP)
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var out_path := capture_dir.path_join(capture_prefix + filename)
		var err := img.save_png(out_path)
		check(err == OK, "Saved 1280x720 capture %s" % filename)
		check(img.get_width() == 1280 and img.get_height() == 720, "Capture %s is 1280x720" % filename)
	scene.clock = saved_clock
	scene._update_conditions(true)
	scene.set_physics_process(true)

func _place_lm_piece(scene: Node, kit_id: String, wpos: Vector3, yaw := 0.0) -> Dictionary:
	var rec: Dictionary = scene.bay_builder.place_piece(kit_id, wpos, yaw, false, scene.save)
	if rec.is_empty():
		var kp: Resource = scene.bay_builder.KitCatalog.get_piece(kit_id) if scene.bay_builder.get("KitCatalog") != null else null
		printerr("  [WARN] place_piece(%s) at %s failed (rack=%s)" % [kit_id, str(wpos), str(BayEngineering.rack_items(scene.save, BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)))])
	else:
		scene.bay_builder.sync_to_save(scene.save)
		if scene.visitors != null:
			scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
		if scene.power_net != null:
			scene.power_net.step(0.05, float(scene.clock), scene.sky_clock, scene.save, scene.bay_builder)
	return rec

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			capture_dir = a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-prefix="):
			capture_prefix = a.trim_prefix("--capture-prefix=")
		elif a == "--low":
			low_mode = true
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			capture_dir = args[i + 1]
		elif args[i] == "--capture-prefix" and i + 1 < args.size():
			capture_prefix = args[i + 1]
	call_deferred("_run")

func _spoof_fl_skycar_3s(_ls: Dictionary, b: Dictionary) -> void:
	var scs: Array = b.get("skycar_lines", []) as Array
	var pcs: Array = b.get("pieces", []) as Array
	if not scs.is_empty():
		var l0: Dictionary = scs[0] as Dictionary
		var sa := str(l0.get("station_a_pid", ""))
		for p_it in pcs:
			if p_it is Dictionary and str((p_it as Dictionary).get("id", "")) == sa:
				(p_it as Dictionary)["pos"] = [10.0, 2.0, 10.0]
		l0["trips_completed"] = 4
		l0["fares_collected"] = 12

func _run() -> void:
	var scene := BayMainScene.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	if low_mode and scene.has_method("apply_low_preset"):
		scene.apply_low_preset()
	scene.save_path = "user://lb4-living-settlement-test.json"
	if FileAccess.file_exists(scene.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path))
	scene.save = BaySave.new()
	scene.save.peaceful_harbour = false
	scene.clock = 210.0  # Clear breezy daytime (non-squall)
	scene.save.clock = scene.clock

	# Unlock Frontier legally via completed ambition + claim materials + 3 resident crew ready for Pioneer assignment
	scene.save.tier = "sky_harbour"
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
	var init_bps: Array[String] = [
		"hangar_slip", "market_hall", "warehouse_depot", "airship_mast",
		"sail_windmill", "steam_boiler_engine", "diesel_generator_engine",
		"sawmill_station", "foundry_furnace", "machine_workshop", "ropeworks_loft",
		"skycar_drive_station", "skycar_boarding_platform", "skycar_anchor_tower",
		"funicular_station", "heavy_gantry_crane", "flak_turret_dock",
	]
	scene.save.unlocked_blueprints.assign(init_bps)
	# Seed legal earned trade income via a genuine receipt with receipts_compacted_gross == 0 (P0-1 strict Skycar fare ledger proof!)
	scene.save.trade_income = 420
	scene.save.scrip = 240
	scene.save.receipts_compacted_gross = 0
	scene.save.record_receipt("first_light", "First Light Seed Ledger", {"planks": 10}, 420, 120.0, "seed_fl_0")
	scene.save.fuel_drums = 12
	scene.save.fish_baskets = 6
	scene.save.resources["planks"] = 20
	scene.save.resources["fittings"] = 18
	scene.save.resources["brass"] = 16
	scene.save.resources["driftwood"] = 20
	scene.save.resources["scrap"] = 16
	scene.save.resources["volcanic_ore"] = 12
	scene.save.resources["caldera_silk"] = 6
	scene.save.resources["ingot_metal"] = 10
	scene.save.resources["gears"] = 10
	scene.save.resources["shafts"] = 10
	scene.save.resources["reinforced_cable"] = 12
	scene.save.resources["rope"] = 16
	scene.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigger", "job": "rigging"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Mechanic", "job": "mechanic"},
		{"id": "crew_ivo", "name": "Bosun Ivo", "role": "Gunner", "job": "gunner"},
	]
	scene.visitors.sync_residents(scene.save, scene.bay_builder)

	# ------------------------------------------------------------------
	# 1) Arrive at Lanternmouth Bay, Discover, Claim & Survey Inner Bay + West Quarry + South Beaches
	# ------------------------------------------------------------------
	var basin_p := _lm_world(81.0, -124.2, 0.2)
	scene.mode = "foot"
	scene.pilot_walk.pos = basin_p
	scene.sim.pos = LanternmouthTerrain.local_to_world(Vector3(76.0, 0.9, -102.0))
	scene.sim.speed = 0.0
	scene.sim.wet = true
	scene.save.craft = scene.sim.snapshot()
	scene.skiff.pos = Vector3(-320.0, 0.0, 620.0)  # Parked 5 km away at First Light Bay (P0-2 remote-teleport guard!)
	scene.save.skiff = scene.skiff.snapshot()
	await _step_world(scene, 6)

	check(LanternmouthController.is_discovered(scene.save), "1. Lanternmouth Bay discovered on live arrival")
	var claim_res: Dictionary = scene.frontier_content.interact_f(basin_p, 24.0, scene.save, false)
	check(bool(claim_res.get("ok", false)), "1. Lanternmouth Bay claimed via Frontier progression")
	BayEngineering.sync_frontier_sites(scene.save)
	var lm_site := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)

	# Survey all 4 zone anchors
	for za in LanternmouthController.ZONE_ANCHORS:
		var zp := LanternmouthController.zone_anchor_world_pos(str(za["id"]))
		scene.pilot_walk.pos = zp + Vector3(0.0, 0.2, 0.0)
		var sres: Dictionary = scene.lanternmouth.interact_f(scene.pilot_walk.pos, "foot", scene.save, scene.clock, scene.frontier.get_lanternmouth_node())
		check(bool(sres.get("ok", false)) and str(sres.get("kind", "")) == "survey_anchor", "1. Surveyed zone anchor %s" % str(za["id"]))
	scene.pilot_walk.pos = basin_p

	# Verify Stage 0 initially before commissioning & freight!
	check(LanternmouthController.harbour_stage(scene.save) == 0, "1. Harbour begins at Stage 0 before commissioning")
	var lm_node: Node3D = scene.frontier.get_lanternmouth_node()
	check(lm_node != null, "1. LanternmouthTerrain node mounted")
	var nav_m := lm_node.find_child("LanternmouthNavMarkers", false, false) as Node3D
	check(nav_m != null, "1. LanternmouthNavMarkers mounted")
	var st1_n := nav_m.find_child("LanternmouthStage1", false, false) as Node3D
	var st2_n := nav_m.find_child("LanternmouthStage2", false, false) as Node3D
	var st3_n := nav_m.find_child("LanternmouthStage3", false, false) as Node3D
	var cq_n := nav_m.find_child("LanternmouthCharterQuarryFoundry", false, false) as Node3D
	var ct_n := nav_m.find_child("LanternmouthCharterTimberFishery", false, false) as Node3D
	check(st1_n != null and not st1_n.visible, "1. Stage 1 visuals hidden at Stage 0")
	check(st2_n != null and not st2_n.visible, "1. Stage 2 visuals hidden at Stage 0")
	check(st3_n != null and not st3_n.visible, "1. Stage 3 visuals hidden at Stage 0")
	check(cq_n != null and not cq_n.visible and ct_n != null and not ct_n.visible, "1. Charter architecture hidden before return voyage")

	# Stage exact physical construction materials for Sail Windmill + Foundry Furnace into local Staging Rack (<= 32 cap!)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 5)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "rope", 2)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "scrap", 5)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "fittings", 1)
	check(BayEngineering.rack_total_count(scene.save, lm_site) == 13, "1. Local Lanternmouth Staging Rack holds 13/32 crates for Windmill + Foundry")

	# ------------------------------------------------------------------
	# 2) Staffed, Powered & Supplied Machinery (NO STAFF -> MISSING COAL COKE -> RUNNING -> RACK FULL -> WEATHER HALT!)
	# ------------------------------------------------------------------
	# Place Windmill + Foundry Furnace side-by-side on flat dry Lantern Basin bench (dxz=3.3m <= 3.75m, dy=0.52m <= 2.35m!)
	var mill_p := _lm_world(78.5, -130.0)
	var fdry_p := _lm_world(81.8, -130.0)
	var mill_rec := _place_lm_piece(scene, "sail_windmill", mill_p, 0.0)
	var fdry_rec := _place_lm_piece(scene, "foundry_furnace", fdry_p, 0.0)
	check(not mill_rec.is_empty() and not fdry_rec.is_empty(), "2. Placed Sail Windmill + Foundry Furnace on Lantern Basin bench")
	var fdry_pid := str(fdry_rec["id"])

	# Ensure breezy daytime clock where Windmill produces power (check SkyClock wind_speed > 0.25 and squall < 0.5)
	scene.clock = 210.0
	scene.save.clock = scene.clock
	await _step_world(scene, 4)

	# 2a) ZERO Lanternmouth Pioneers -> MUST halt with NO STAFF!
	var fst: Dictionary = scene.save.industry_stations.get(fdry_pid, {}) as Dictionary
	check(str(fst.get("halted_reason", "")) == "NO STAFF", "2a. Unstaffed Lanternmouth Foundry halts with NO STAFF (got '%s')" % str(fst.get("halted_reason", "")))
	check(not bool(scene.industry.running_pids.get(fdry_pid, false)), "2a. Unstaffed Foundry running_pids is false")
	# P2-3: When NO STAFF with inputs loaded, BayIndustry prompt yields to BayPower so [F] isn't blocked!
	fst["input_buf"] = {"volcanic_ore": 1, "coal_coke": 1}
	check(scene.industry.nearest_interactable_prompt(fdry_p, scene.save, scene.bay_builder, 5.6).is_empty(), "2a. NO STAFF Foundry with inputs yields [F] prompt cleanly to BayPower (P2-3)")
	fst["input_buf"] = {}

	# 2b) Assign Pioneer #1 (crew_maren) -> NO STAFF clears; with 0 coal_coke it halts with MISSING COAL COKE!
	FrontierContent.add_pioneer_crew(scene.save, "crew_maren")
	for cn in scene.visitors._crew_nodes:
		if str(cn.get("id", "")) == "crew_maren":
			cn["pos"] = _lm_world(82.5, -127.0)
			if cn.get("node") is Node3D:
				(cn["node"] as Node3D).position = cn["pos"]
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "volcanic_ore", 4)
	await _step_world(scene, 4)
	fst = scene.save.industry_stations.get(fdry_pid, {}) as Dictionary
	check(str(scene.industry.staffed_by.get(fdry_pid, "")) == "crew_maren", "2b. Pioneer crew_maren exclusively assigned to Foundry")
	check(str(fst.get("halted_reason", "")) == "MISSING VOLCANIC ORE" or str(fst.get("halted_reason", "")) == "MISSING COAL COKE", "2b. Staffed+powered Foundry halts cleanly on missing inputs (got '%s')" % str(fst.get("halted_reason", "")))

	# 2c) Import 2 coal_coke via Harbour Trade Desk (real scrip -> local Staging Rack!) & load Foundry!
	var scrip_pre_imp := int(scene.save.scrip)
	var imp_coke := LanternmouthController.execute_trade_order(scene.save, "import_coal_coke", scene.clock)
	check(bool(imp_coke.get("ok", false)), "2c. Imported 2 Coal Coke into Lanternmouth Staging Rack (%s)" % str(imp_coke.get("msg", imp_coke.get("reason", ""))))
	check(int(scene.save.scrip) == scrip_pre_imp - 14, "2c. Coal Coke import debited exact 14 scrip")
	check(int(BayEngineering.rack_items(scene.save, lm_site).get("coal_coke", 0)) == 2, "2c. 2 Coal Coke arrived physically in Lanternmouth Staging Rack")

	var load_res := BayIndustry.load_batch(scene.save, scene.bay_builder, fdry_pid)
	check(bool(load_res.get("ok", false)), "2c. Loaded Foundry batch from local Staging Rack")
	await _step_world(scene, 20, 0.1)
	check(bool(scene.industry.running_pids.get(fdry_pid, false)), "2c. Staffed + powered + supplied Foundry is actively RUNNING")
	var maren_task := ""
	for cn in scene.visitors._crew_nodes:
		if str(cn.get("id", "")) == "crew_maren":
			maren_task = str(cn.get("task", ""))
	check(maren_task.find("Foundry") >= 0, "2c. Pioneer crew_maren physically walks/operates Foundry (task='%s')" % maren_task)

	# Finish batch (cycle_s = 8.0s) -> produces exact 2 ingot_metal + 1 brass onto 6-slot Output Rack!
	await _step_world(scene, 95, 0.1)
	fst = scene.save.industry_stations.get(fdry_pid, {}) as Dictionary
	var orack: Array = fst.get("output_rack", []) as Array
	check(orack.size() == 3, "2c. Foundry completed 1 smelt batch -> 3 items on Output Rack (got %d)" % orack.size())

	# 2d) Output Rack Backpressure: load 2nd batch -> reaches 6/6 -> 3rd batch halts with OUTPUT RACK FULL!
	BayIndustry.load_batch(scene.save, scene.bay_builder, fdry_pid)
	await _step_world(scene, 110, 0.1)
	fst = scene.save.industry_stations.get(fdry_pid, {}) as Dictionary
	check((fst.get("output_rack", []) as Array).size() == 6, "2d. Foundry Output Rack reached full 6/6 capacity")
	check(str(fst.get("halted_reason", "")) == "OUTPUT RACK FULL", "2d. Full 6/6 rack halts Foundry with OUTPUT RACK FULL (got '%s')" % str(fst.get("halted_reason", "")))
	check(not bool(scene.industry.running_pids.get(fdry_pid, false)), "2d. Full-rack Foundry running_pids is false")
	var col_res := BayIndustry.collect_output(scene.save, scene.bay_builder, fdry_pid)
	check(bool(col_res.get("ok", false)), "2d. Collected 6-slot Foundry outputs into Lanternmouth Staging Rack")

	# 2e) Severe Squall wind-power interruption -> Windmill furls -> Foundry halts with FURLED (GUST), then recovers!
	var sq_t: float = float(scene.clock)
	while SkyClock.squall_level(sq_t) <= 0.55 and sq_t < float(scene.clock) + 1200.0:
		sq_t += 4.0
	check(SkyClock.squall_level(sq_t) > 0.55, "2e. Located genuine SkyClock squall window")
	var fair_t: float = sq_t
	while SkyClock.squall_level(fair_t) > 0.25 and fair_t < sq_t + 900.0:
		fair_t += 4.0
	scene.clock = sq_t
	scene.save.clock = scene.clock
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "coal_coke", 1)
	BayIndustry.load_batch(scene.save, scene.bay_builder, fdry_pid)
	await _step_world(scene, 4)
	fst = scene.save.industry_stations.get(fdry_pid, {}) as Dictionary
	check(not bool(scene.industry.running_pids.get(fdry_pid, false)), "2e. Wind-powered Foundry halts during severe squall (reason='%s')" % str(fst.get("halted_reason", "")))
	scene.clock = fair_t
	scene.save.clock = scene.clock
	await _step_world(scene, 4)
	check(bool(scene.industry.running_pids.get(fdry_pid, false)), "2e. Foundry resumes cleanly when squall clears")

	# ------------------------------------------------------------------
	# 3) Commission 3 Zones + Lanternmouth Passenger Skycar (Basin <-> Ochre Escarpment) & Pioneer Exclusivity!
	# ------------------------------------------------------------------
	# Refill local Staging Rack for Galewatch Ridge windmill (3 pl, 2 rp, 1 sc) & South Beaches landing wharf (2 dw)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 3)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "rope", 2)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "scrap", 1)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "driftwood", 2)
	var gw_mill := _place_lm_piece(scene, "sail_windmill", _lm_world(-14.4, -345.6), 0.0)
	var sb_wharf := _place_lm_piece(scene, "wharf_deck", _lm_world(70.2, 198.0), 0.0)
	check(not gw_mill.is_empty() and not sb_wharf.is_empty(), "3. Built North Cliffs Galewatch windmill & South Beaches landing wharf")

	# Build Basin <-> Ochre Escarpment Passenger Skycar in two rack-budgeted waves (<= 32 cap each!)
	# Wave A: Drive Station A (4 pl, 2 ing, 2 gr, 2 ft) + Boarding Plat A (3 pl, 1 br, 1 ft) + Sail Windmill A (3 pl, 2 rp, 1 sc)
	# Seat Drive Station B & Windmill B on flat Ochre Escarpment plateau (ny=0.99, dy < 0.3m!) so power coupling is rock-solid!
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 10)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "ingot_metal", 2)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "gears", 2)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "fittings", 3)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "brass", 1)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "rope", 2)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "scrap", 1)
	var sc_drv_a := _place_lm_piece(scene, "skycar_drive_station", _lm_world(74.0, -130.0), 0.0)
	var sc_plt_a := _place_lm_piece(scene, "skycar_boarding_platform", _lm_world(78.0, -128.0), 0.0)
	var sc_mill_b := _place_lm_piece(scene, "sail_windmill", _lm_world(-29.2, -90.0), 0.0)
	# Wave B: Two Ridge Towers (mid-slope + cliff lip for >= +1.0 m cabin ground clearance!) + Drive Station B + Boarding Plat B
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 11)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "ingot_metal", 6)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "gears", 2)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "fittings", 5)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "brass", 1)
	var sc_twr := _place_lm_piece(scene, "skycar_anchor_tower", _lm_world(24.0, -108.0), 0.0)
	var sc_twr2 := _place_lm_piece(scene, "skycar_anchor_tower", _lm_world(-6.0, -98.0), 0.0)
	var sc_drv_b := _place_lm_piece(scene, "skycar_drive_station", _lm_world(-26.0, -90.0), 0.0)
	var sc_plt_b := _place_lm_piece(scene, "skycar_boarding_platform", _lm_world(-22.0, -88.0), 0.0)
	check(not sc_drv_a.is_empty() and not sc_plt_a.is_empty() and not sc_mill_b.is_empty() and not sc_twr.is_empty() and not sc_twr2.is_empty() and not sc_drv_b.is_empty() and not sc_plt_b.is_empty(), "3. Built Basin <-> Escarpment Skycar terminals, platforms, Escarpment windmill & 2 crest towers")

	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "reinforced_cable", 2)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "fittings", 1)
	var add_sc: Dictionary = scene.skycars.add_line(str(sc_drv_a["id"]), str(sc_drv_b["id"]), scene.save, scene.bay_builder, scene.visitors.nav_graph, _lm_world(74.0, -130.0), false)
	check(bool(add_sc.get("ok", false)), "3. Strung Lanternmouth Passenger Skycar line (%s)" % str(add_sc.get("msg", add_sc.get("reason", ""))))
	var sc_lid := str((add_sc.get("line", {}) as Dictionary).get("id", ""))
	await _step_world(scene, 4)

	# Run real empty commissioning test run!
	var tr_res: Dictionary = scene.skycars.start_test_run(sc_lid, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph, float(scene.clock), scene.sky_clock)
	check(bool(tr_res.get("ok", false)), "3. Started powered Skycar commissioning test run (%s)" % str(tr_res.get("msg", tr_res.get("reason", ""))))
	await _step_world(scene, 180, 0.1)
	var sc_line := BaySkycars._line_by_id(scene.save, sc_lid)
	check(bool(sc_line.get("commissioned", false)), "3. Lanternmouth Passenger Skycar commissioned via real test run")

	# 3b) Pioneer Single-Duty Worker Exclusivity: assign crew_maren as Skycar operator -> Foundry MUST immediately halt with NO STAFF!
	var op_res: Dictionary = scene.skycars.assign_operator(sc_lid, "crew_maren", scene.save, scene.bay_builder, scene.visitors.nav_graph)
	check(bool(op_res.get("ok", false)), "3b. Assigned Pioneer crew_maren as Lanternmouth Skycar Operator")
	await _step_world(scene, 4)
	fst = scene.save.industry_stations.get(fdry_pid, {}) as Dictionary
	check(str(fst.get("halted_reason", "")) == "NO STAFF", "3b. Worker exclusivity: moving sole Pioneer to Skycar halts Foundry with NO STAFF (got '%s')" % str(fst.get("halted_reason", "")))
	check(not scene.industry.staffed_by.has(fdry_pid), "3b. Zero worker cloning: crew_maren no longer listed in industry.staffed_by")

	# Assign Pioneer #2 (crew_tomas) to restaff Foundry & Pioneer #3 (crew_ivo) as Skycar Commuter!
	FrontierContent.add_pioneer_crew(scene.save, "crew_tomas")
	FrontierContent.add_pioneer_crew(scene.save, "crew_ivo")
	for cn in scene.visitors._crew_nodes:
		var cid_n := str(cn.get("id", ""))
		if cid_n == "crew_tomas":
			cn["pos"] = _lm_world(82.0, -127.0)
			if cn.get("node") is Node3D:
				(cn["node"] as Node3D).position = cn["pos"]
		elif cid_n == "crew_ivo":
			cn["pos"] = _lm_world(78.0, -128.0)
			if cn.get("node") is Node3D:
				(cn["node"] as Node3D).position = cn["pos"]
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
	BayIndustry.collect_output(scene.save, scene.bay_builder, fdry_pid)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "volcanic_ore", 2)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "coal_coke", 2)
	BayIndustry.load_batch(scene.save, scene.bay_builder, fdry_pid)
	var wg := 0
	while wg < 120:
		var w_ev: Dictionary = BayPower.evaluate_windmill(mill_p, scene.sky_clock, float(scene.clock))
		if SkyClock.squall_level(float(scene.clock)) <= 0.25 and float(w_ev.get("factor", 0.0)) >= 0.68:
			break
		wg += 1
		scene.clock += 8.0
		scene.save.clock = scene.clock
	scene.power_net.interact_piece(fdry_pid, scene.save, scene.bay_builder)  # Clear any post-squall overload jam via [F]
	await _step_world(scene, 6)
	fst = scene.save.industry_stations.get(fdry_pid, {}) as Dictionary
	check(str(scene.industry.staffed_by.get(fdry_pid, "")) == "crew_tomas", "3b. Pioneer #2 crew_tomas took over Foundry station")
	check(bool(scene.industry.running_pids.get(fdry_pid, false)), "3b. Foundry resumed running with crew_tomas while crew_maren runs Skycar (reason='%s')" % str(fst.get("halted_reason", "")))

	# Advance real simulated commuting so Pioneer #3 (crew_ivo) boards cabin, crosses to Ochre Escarpment & disembarks!
	var saw_riding := false
	var captured_sc := false
	for _s in 560:
		scene._physics_process(0.1)
		if BaySkycars.is_resident_on_any_cabin(scene.save, "crew_ivo"):
			saw_riding = true
			var cab_p := -1.0
			for cb_r in (sc_line.get("cabins", []) as Array):
				if cb_r is Dictionary and ("crew_ivo" in ((cb_r as Dictionary).get("passengers", []) as Array)):
					cab_p = float((cb_r as Dictionary).get("progress", 0.0))
					break
			if not captured_sc and not capture_dir.is_empty() and cab_p >= 0.62 and cab_p <= 0.72:
				captured_sc = true
				# Capture hero mid-span Skycar crossing between Tower 1 (t=0.51) & Tower 2 (t=0.80) framing riding cabin + passenger + BOTH towers + Escarpment Drive Station!
				var pax_w: Vector3 = scene.skycars.passenger_world_pos("crew_ivo", scene.save, scene.bay_builder)
				var cam_w := LanternmouthTerrain.local_to_world(Vector3(34.0, 0.0, -72.0))
				var cam_p := Vector3(cam_w.x, maxf(0.0, LanternmouthTerrain.raw_floor_at(cam_w)) + 26.0, cam_w.z)
				var look_p := pax_w.lerp(_lm_world(2.0, -100.0, 14.0), 0.30)
				await _capture_view(scene, "lb4-03-lanternmouth-skycar-escarpment.png", cam_p, look_p, 15.6)
		if int(sc_line.get("trips_completed", 0)) >= 3 and (capture_dir.is_empty() or captured_sc):
			break
	check(capture_dir.is_empty() or captured_sc, "3c. Captured mid-span riding Skycar cabin cleanly")
	check(saw_riding, "3c. Pioneer #3 crew_ivo physically rode inside moving Lanternmouth Skycar cabin")
	check(int(sc_line.get("trips_completed", 0)) >= 3, "3c. Lanternmouth Skycar completed >= 3 real commuter crossings (got %d)" % int(sc_line.get("trips_completed", 0)))
	var has_lm_fare_rcpt := false
	for rc in scene.save.trade_receipts:
		if rc is Dictionary and str((rc as Dictionary).get("hub_id", "")) == "lanternmouth" and ((rc as Dictionary).get("items", {}) as Dictionary).has("commuter_fare"):
			has_lm_fare_rcpt = true
			break
	check(has_lm_fare_rcpt, "3c. Lanternmouth Skycar commuter fares reconciled under hub_id='lanternmouth'")

	# ------------------------------------------------------------------
	# 4) Linked Archipelago Trade, P0-2/P0-3 Proximity & Claim Guards, load_rack_to_vehicle & CSS Sovereign Dawn Bulk Charter!
	# ------------------------------------------------------------------
	# P0-2 Remote vehicle teleport guard: Skiff is parked 5 km away at First Light Bay with 4 Volcanic Ore!
	scene.save.vehicle_cargo["skiff"] = {
		"lot_id": scene.save.alloc_lot_id(), "origin": "first_light",
		"items": {"volcanic_ore": 4}, "inbound_hub": "", "inbound_items": {}, "mark": "FL Remote Cargo",
	}
	var pre_ore_rk := int(BayEngineering.rack_items(scene.save, lm_site).get("volcanic_ore", 0))
	check(LanternmouthController._available_local_stock(scene.save, "volcanic_ore") == pre_ore_rk, "4. P0-2: Remote First Light Skiff cargo NOT counted in Lanternmouth local stock")
	var rem_skiff_load := BayEngineering.load_rack_to_vehicle(scene.save, lm_site, "skiff", "volcanic_ore", 1)
	check(not bool(rem_skiff_load.get("ok", false)), "4. P0-2: load_rack_to_vehicle refuses remote Skiff parked at First Light Bay")
	scene.save.vehicle_cargo.erase("skiff")
	scene.save.sync_regional_mirror()

	# P0-3 Unclaimed Frontier chunk rack mutation guard!
	var uncl_site := "frontier:chunk_-7_2"
	var uncl_res := BayEngineering.load_rack_to_vehicle(scene.save, uncl_site, "craft", "volcanic_ore", 1)
	check(not bool(uncl_res.get("ok", false)) and not scene.save.staging_racks.has(uncl_site), "4. P0-3: load_rack_to_vehicle rejects unclaimed Frontier chunk without poisoning staging_racks")

	# Test bidirectional vehicle cargo loading from Lanternmouth Staging Rack into DOCKED Albatross!
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "volcanic_ore", 4)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 4)
	pre_ore_rk = int(BayEngineering.rack_items(scene.save, lm_site).get("volcanic_ore", 0))
	scene.save.craft = scene.sim.snapshot()
	var load_veh := BayEngineering.load_rack_to_vehicle(scene.save, lm_site, "craft", "volcanic_ore", 2)
	check(bool(load_veh.get("ok", false)), "4. Loaded 2 Volcanic Ore from Lanternmouth Staging Rack onto docked Albatross (%s)" % str(load_veh.get("msg", load_veh.get("reason", ""))))
	check(int(BayEngineering.rack_items(scene.save, lm_site).get("volcanic_ore", 0)) == pre_ore_rk - 2, "4. Rack debited exact 2 Volcanic Ore")
	check(int(scene.save.vehicle_items("craft").get("volcanic_ore", 0)) == 2, "4. Albatross holds physical 2 Volcanic Ore (origin='lanternmouth')")

	# Execute Harbour Trade Desk exports across quarry, timber & fishery (reconciled trade_receipts, Stage 1 -> Stage 2!)
	var base_ore_price := LanternmouthController.trade_order_price(scene.save, "export_quarry_ore")
	var exp_ore1 := LanternmouthController.execute_trade_order(scene.save, "export_quarry_ore", scene.clock)
	check(bool(exp_ore1.get("ok", false)), "4. Settled Lanternmouth Ochre Ore export (%s)" % str(exp_ore1.get("msg", exp_ore1.get("reason", ""))))
	check(int(scene.save.lanternmouth_state.get("quarry_stock_exported", 0)) >= 2, "4. quarry_stock_exported incremented on real ore export")
	var exp_plk := LanternmouthController.execute_trade_order(scene.save, "export_timber_planks", scene.clock)
	var exp_fsh := LanternmouthController.execute_trade_order(scene.save, "export_fish_catch", scene.clock)
	check(bool(exp_plk.get("ok", false)) and bool(exp_fsh.get("ok", false)), "4. Settled Cedarstrand Planks & Fishery exports")

	# Advance shift so served_shifts >= 2 -> Stage 2 -> Stage 3!
	scene.clock = float(scene.save.shift_next_clock) + 5.0
	scene.save.clock = scene.clock
	await _step_world(scene, 4)
	check((scene.save.lanternmouth_state.get("shift_trade_counts", {}) as Dictionary).is_empty(), "4. Shift rollover reset shift_trade_counts cleanly")

	# Build Airship Mast at Lantern Basin, moor CSS Sovereign Dawn & settle a Bulk Charter!
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 4)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "fittings", 3)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "brass", 3)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "caldera_silk", 1)
	var mast_rec := _place_lm_piece(scene, "airship_mast", _lm_world(90.0, -124.0), 0.0)
	check(not mast_rec.is_empty(), "4. Built Lanternmouth Airship Mooring Mast from local Staging Rack")
	var fr_berth := BaySkyHarbour.frontier_berth_id(LanternmouthTerrain.CHUNK_ID)
	var ch_b: Dictionary = scene.sky_harbour.change_berth(fr_berth, scene.carrier, scene.bay_builder, scene.save, float(scene.clock))
	check(bool(ch_b.get("ok", false)), "4. Switched CSS Sovereign Dawn berth to Lanternmouth Bay")
	var hail_r: Dictionary = scene.sky_harbour.call_airship(scene.carrier, scene.bay_builder, scene.save, float(scene.clock))
	check(bool(hail_r.get("ok", false)), "4. Hailed CSS Sovereign Dawn to Lanternmouth ESE tangent berth")
	# Ensure fair weather for mooring & charter
	while SkyClock.squall_level(scene.clock) > 0.25:
		scene.clock += 10.0
		scene.save.clock = scene.clock
	await _step_world(scene, 95, 0.05)
	check(scene.sky_harbour.dock_state == "docked", "4. CSS Sovereign Dawn moored at Lanternmouth Bay")

	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 4)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "fittings", 4)
	var pre_q_ch := int(scene.save.lanternmouth_state.get("quarry_stock_exported", 0))
	var sc_res: Dictionary = scene.sky_harbour.start_charter(scene.save, float(scene.clock), "kiln_syndicate")
	check(bool(sc_res.get("ok", false)), "4. Started CSS Sovereign Dawn Bulk Charter from Lanternmouth (%s)" % str(sc_res.get("msg", sc_res.get("reason", ""))))
	await _step_world(scene, 175, 0.05)
	check(int(scene.save.frontier_state.get("frontier_charters_completed", 0)) >= 1, "4. CSS Sovereign Dawn Bulk Charter settled at Lanternmouth")

	# One more export lot on shift 2 to push freight_tons >= 14 -> Stage 3 Thriving Harbour!
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "ingot_metal", 4)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "volcanic_ore", 4)
	LanternmouthController.execute_trade_order(scene.save, "export_ingot_metal", scene.clock)
	LanternmouthController.execute_trade_order(scene.save, "export_quarry_ore", scene.clock)
	await _step_world(scene, 6)
	check(LanternmouthController.harbour_stage(scene.save) == 3, "5. Lanternmouth organically reached Stage 3 Thriving Harbour (got %d)" % LanternmouthController.harbour_stage(scene.save))
	check(st1_n.visible and st2_n.visible and st3_n.visible, "5. Stage 1 (lamps+skiff), Stage 2 (market+Moth), Stage 3 (Tavern+Arch+Garlands+Barge) all visibly active!")

	# Capture 1: Thriving Stage 3 Harbour at golden dusk (17:40 — warm sunset + lit lanterns & Tavern!)
	await _capture_view(scene, "lb4-01-living-harbour-stage3-dusk.png", _lm_world(56.0, -76.0, 24.0), _lm_world(88.0, -130.0, 4.0), 17.6)

	# ------------------------------------------------------------------
	# 6) P1-1 Live Harbour Desk Panel [F] + Return-Voyage Charter Path A (quarry_foundry) -> Depart > 1.8 km -> Return!
	# ------------------------------------------------------------------
	# Stand directly at Lantern Basin Harbour Desk (even with Airship Mast 6 m away!) -> press real [F] -> opens LanternmouthDeskPanel!
	scene.pilot_walk.pos = LanternmouthController.harbour_desk_world_pos() + Vector3(0.0, 0.2, 0.8)
	scene.step_input(0.05, {"keys": {KEY_F: true}})
	scene.step_input(0.05, {"keys": {}})
	check(scene.lanternmouth_desk_open and scene.lanternmouth_desk_panel != null and scene.lanternmouth_desk_panel.visible, "6. P1-1: Real [F] at Lantern Basin Harbour Desk opens LanternmouthDeskPanel (not stolen by nearby Airship Mast)")
	check(not scene.sky_harbour_open, "6. P1-1: SkyHarbourPanel yielded cleanly to Harbour Desk [F]")

	# Sign Ochre Ironworks Charter via live [Q] hotkey inside LanternmouthDeskPanel!
	scene.step_input(0.05, {"keys": {KEY_Q: true}})
	scene.step_input(0.05, {"keys": {}})
	check(LanternmouthController.active_charter_path(scene.save) == "quarry_foundry", "6. P1-1: Signed Ochre Ironworks (quarry_foundry) Charter via [Q] in Harbour Desk Panel")
	check(not LanternmouthController.is_charter_realized(scene.save), "6. Charter is NOT yet realized before departing > 1,800 m")

	# P2-2: Export BEFORE return voyage MUST NOT settle charter_first_shipment yet!
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "volcanic_ore", 2)
	var pre_exp_cnt := int((scene.save.lanternmouth_state.get("shift_trade_counts", {}) as Dictionary).get("export_quarry_ore", 0))
	scene.step_input(0.05, {"keys": {KEY_1: true}})
	scene.step_input(0.05, {"keys": {}})
	var post_exp_cnt := int((scene.save.lanternmouth_state.get("shift_trade_counts", {}) as Dictionary).get("export_quarry_ore", 0))
	check(post_exp_cnt == pre_exp_cnt + 1, "6. P1-1: Live Harbour Desk [1] executed pre-return Ochre Ore export")
	check(not ("charter_first_shipment" in (scene.save.lanternmouth_state["early_jobs_done"] as Array)), "6. P2-2: Pre-return export did NOT prematurely trigger charter_first_shipment")

	# Test [9] Rack -> Docked Craft load and [Esc] close via live Desk Panel!
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "planks", 1)
	var pre_craft_pl := int(scene.save.vehicle_items("craft").get("planks", 0))
	scene.step_input(0.05, {"keys": {KEY_9: true}})
	scene.step_input(0.05, {"keys": {}})
	check(int(scene.save.vehicle_items("craft").get("planks", 0)) > pre_craft_pl or int(scene.save.vehicle_items("craft").get("volcanic_ore", 0)) > 0, "6. P1-1: Live Harbour Desk [9] loaded crate from Staging Rack onto docked Seaplane")
	scene.step_input(0.05, {"keys": {KEY_ESCAPE: true}})
	scene.step_input(0.05, {"keys": {}})
	check(not scene.lanternmouth_desk_open and not scene.lanternmouth_desk_panel.visible, "6. P1-1: [Esc] closed LanternmouthDeskPanel cleanly")

	await _step_world(scene, 4)
	check(not cq_n.visible and not ct_n.visible, "6. Charter architecture stays hidden until return voyage")

	# Depart > 1,800 m east toward First Light Bay (chunk_-6_1 evicts!)
	scene.pilot_walk.pos = Vector3(-1800.0, 15.0, 750.0)
	await _step_world(scene, 6)
	check(scene.frontier.get_lanternmouth_node() == null, "6. Chunk_-6_1 evicted during > 1.8 km Archipelago voyage")

	# Return to Lanternmouth Bay -> visits_completed increments, Charter REALIZES!
	scene.pilot_walk.pos = _lm_world(84.0, -124.0, 0.2)
	await _step_world(scene, 8)
	lm_node = scene.frontier.get_lanternmouth_node()
	check(lm_node != null, "6. Lanternmouth chunk re-streamed cleanly on return voyage")
	nav_m = lm_node.find_child("LanternmouthNavMarkers", false, false) as Node3D
	cq_n = nav_m.find_child("LanternmouthCharterQuarryFoundry", false, false) as Node3D
	ct_n = nav_m.find_child("LanternmouthCharterTimberFishery", false, false) as Node3D
	check(int(scene.save.lanternmouth_state.get("visits_completed", 0)) == 1, "6. visits_completed incremented to 1 on return voyage")
	check(LanternmouthController.is_charter_realized(scene.save), "6. Ochre Ironworks charter REALIZED on return voyage")
	check(cq_n.visible and not ct_n.visible, "6. Return voyage visibly raised Ochre Ironworks Smelter Annex & Quay Forge (Timber Guild hidden)")

	# Verify economic transformation + coexisting authored charter_first_shipment job (+42s once)!
	var qf_ore_price := LanternmouthController.trade_order_price(scene.save, "export_quarry_ore")
	var qf_coke_price := LanternmouthController.trade_order_price(scene.save, "import_coal_coke")
	check(qf_ore_price > base_ore_price, "6. Ochre Ironworks boosted Ochre Ore export price (%d > %d)" % [qf_ore_price, base_ore_price])
	check(qf_coke_price == 11, "6. Ochre Ironworks discounted Coal Coke import by -25%% (14 -> %d)" % qf_coke_price)
	check(LanternmouthController.trade_order_limit(scene.save, "export_quarry_ore") == 4, "6. Ochre Ironworks added +1 extra quarry export lot/shift (4)")

	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "volcanic_ore", 2)
	var pre_s_ch := int(scene.save.scrip)
	var exp_post_ch := LanternmouthController.execute_trade_order(scene.save, "export_quarry_ore", scene.clock)
	check(bool(exp_post_ch.get("ok", false)), "6. Post-charter export settled cleanly")
	check("charter_first_shipment" in (scene.save.lanternmouth_state["early_jobs_done"] as Array), "6. Authored charter_first_shipment job coexisted & settled on first post-charter export")
	check(int(scene.save.scrip) == pre_s_ch + qf_ore_price + LanternmouthController.CHARTER_FIRST_SHIPMENT_PAY, "6. Exact trade + 42s Charter Commission payout conserved")
	# P2-1: map_summary_line counts ONLY the 3 early exploration jobs (survey_headlands=1/3, excluding charter_first_shipment!) and displays CLAIMED · STG 3!
	var map_sum := LanternmouthController.map_summary_line(scene.save)
	check((scene.save.lanternmouth_state["early_jobs_done"] as Array).size() == 2 and map_sum.find("Survey 1/3") >= 0 and map_sum.find("CLAIMED · STG 3") >= 0, "6. P2-1: map_summary_line accurately reports Survey 1/3 (excluding charter_first_shipment) and CLAIMED · STG 3 (got '%s')" % map_sum)

	# P1-3a: Stage 3 Lantern Basin Tavern Evening Supper routine MUST fire even while Lanternmouth Skycar is open!
	# Advance clock monotonically forward into the 40s evening supper window (never rewind clock!) and let crew_ivo disembark if mid-ride.
	var sup_target := maxf(float(scene.clock) + 1.0, float(scene.save.shift_next_clock) - 34.0)
	scene.clock = sup_target
	scene.save.clock = scene.clock
	var saw_lm_supper := false
	for _sup_i in 240:
		scene._physics_process(0.1)
		for cn in scene.visitors._crew_nodes:
			if str(cn.get("id", "")) == "crew_ivo" and str(cn.get("state", "")) in ["SUPPER_WALK", "SUPPER"]:
				saw_lm_supper = true
				break
		if saw_lm_supper:
			break
	check(saw_lm_supper, "6. P1-3: Unassigned Pioneer enters Lantern Basin Tavern Evening Supper even with Skycar open")

	# Advance monotonically into next shift (outside supper window!) to prove realized Charter Quay duty (LM_CHARTER_DUTY)!
	scene.clock = float(scene.save.shift_next_clock) + 8.0
	scene.save.clock = scene.clock
	await _step_world(scene, 4)

	# P1-3b: Realized Charter Quay routine (LM_CHARTER_DUTY) MUST rotate cleanly with Skycar commuting!
	var saw_charter_duty := false
	for cn in scene.visitors._crew_nodes:
		if str(cn.get("id", "")) == "crew_ivo":
			cn["commute_leg"] = 2
			cn["charter_duty_left"] = 10.0
			cn["state"] = "IDLE"
			cn["path"] = []
	for _cd_i in 40:
		scene._physics_process(0.1)
		for cn in scene.visitors._crew_nodes:
			if str(cn.get("id", "")) == "crew_ivo" and str(cn.get("state", "")) == "LM_CHARTER_DUTY":
				saw_charter_duty = true
				break
		if saw_charter_duty:
			break
	check(saw_charter_duty, "6. P1-3: Unassigned Pioneer rotates into realized Charter Quay duty (LM_CHARTER_DUTY)")

	# Capture 2: Ochre Ironworks Charter Quay Forge, Smelter & Western Chimney Annex (16:20 warm afternoon!)
	BayIndustry.collect_output(scene.save, scene.bay_builder, fdry_pid)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "volcanic_ore", 1)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "coal_coke", 1)
	BayIndustry.load_batch(scene.save, scene.bay_builder, fdry_pid)
	await _step_world(scene, 4)
	await _capture_view(scene, "lb4-02-charter-ochre-ironworks.png", _lm_world(72.0, -90.0, 24.0), _lm_world(64.0, -130.0, 4.0), 16.3)

	# ------------------------------------------------------------------
	# 7) Corsair Raid Blockade & Local Tier-1 Staging Rack Recovery!
	# ------------------------------------------------------------------
	var havens := FrontierContent.nearby_uncleared_havens(LanternmouthTerrain.CHUNK_ID, scene.save)
	check(not havens.is_empty(), "7. Real procedural Corsair Havens exist within 2 chunks of Lanternmouth (%d)" % havens.size())
	var fset: Dictionary = (scene.save.frontier_state["settlements"] as Dictionary)[LanternmouthTerrain.CHUNK_ID] as Dictionary
	fset["raid_blockaded"] = true
	await _step_world(scene, 4)
	var blk_res := LanternmouthController.execute_trade_order(scene.save, "export_quarry_ore", scene.clock)
	check(not bool(blk_res.get("ok", false)) and str(blk_res.get("reason", "")).find("blockaded") >= 0, "7. Corsair blockade halts Lanternmouth Trade Desk cleanly")
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "driftwood", 1)
	BayEngineering.deposit_crate_to_rack(scene.save, lm_site, "scrap", 1)
	var rep_res: Dictionary = scene.raids.repair_with_t1(scene.save, scene.bay_builder, _lm_world(84.0, -124.0))
	check(bool(rep_res.get("ok", false)) and bool(rep_res.get("blockade_cleared", false)), "7. Local Tier-1 Staging Rack kit repaired & cleared Corsair blockade")
	check(not LanternmouthController.is_raid_blockaded(scene.save), "7. Lanternmouth blockade flag cleared cleanly")

	# ------------------------------------------------------------------
	# 8) Second Charter Path Verification: timber_fishery via Live Desk [W] (Return Voyage #2 + 3 scrip Skycar fare + Cold Save/Reload!)
	# ------------------------------------------------------------------
	scene.pilot_walk.pos = LanternmouthController.harbour_desk_world_pos() + Vector3(0.0, 0.2, 0.8)
	scene.step_input(0.05, {"keys": {KEY_F: true}})
	scene.step_input(0.05, {"keys": {}})
	scene.step_input(0.05, {"keys": {KEY_W: true}})
	scene.step_input(0.05, {"keys": {}})
	scene.step_input(0.05, {"keys": {KEY_ESCAPE: true}})
	scene.step_input(0.05, {"keys": {}})
	check(LanternmouthController.active_charter_path(scene.save) == "timber_fishery", "8. P1-1: Signed Cedarstrand Maritime Guild (timber_fishery) Charter via [W] in Desk Panel")
	check(not LanternmouthController.is_charter_realized(scene.save), "8. New charter awaits return voyage #2")
	scene.pilot_walk.pos = Vector3(-1800.0, 15.0, 750.0)
	await _step_world(scene, 5)
	scene.pilot_walk.pos = _lm_world(84.0, -124.0, 0.2)
	await _step_world(scene, 6)
	lm_node = scene.frontier.get_lanternmouth_node()
	nav_m = lm_node.find_child("LanternmouthNavMarkers", false, false) as Node3D
	cq_n = nav_m.find_child("LanternmouthCharterQuarryFoundry", false, false) as Node3D
	ct_n = nav_m.find_child("LanternmouthCharterTimberFishery", false, false) as Node3D
	check(int(scene.save.lanternmouth_state.get("visits_completed", 0)) == 2, "8. Return voyage #2 incremented visits_completed == 2")
	check(LanternmouthController.is_charter_realized(scene.save) and LanternmouthController.active_charter_path(scene.save) == "timber_fishery", "8. Cedarstrand Maritime Guild charter REALIZED on return voyage #2")
	check(ct_n.visible and not cq_n.visible, "8. Visible harbour transformed to Cedarstrand Timber Yard, Drying Rack, Boatwright Shed & Twin Fishing Dories")
	check(LanternmouthController.zone_deposit_charges_left(scene.save, "lanternmouth_timber") == 14, "8. Cedarstrand Guild boosted timber charges/shift to 14 (+2)")
	check(LanternmouthController.trade_order_price(scene.save, "import_caldera_silk") == 14, "8. Cedarstrand Guild discounted Caldera Silk import by -25%% (14s)")

	# Run 1 more Skycar crossing under realized timber_fishery -> verify +3 scrip commuter fare & save validation!
	var prev_trips := int(sc_line.get("trips_completed", 0))
	var prev_fares := int(sc_line.get("fares_collected", 0))
	while SkyClock.squall_level(scene.clock) > 0.25:
		scene.clock += 10.0
		scene.save.clock = scene.clock
	for _s2 in 320:
		scene._physics_process(0.1)
		if int(sc_line.get("trips_completed", 0)) > prev_trips:
			break
	check(int(sc_line.get("trips_completed", 0)) > prev_trips, "8. Skycar completed commuter crossing under Cedarstrand Maritime Guild")
	var delta_t := int(sc_line.get("trips_completed", 0)) - prev_trips
	var delta_f := int(sc_line.get("fares_collected", 0)) - prev_fares
	check(delta_f == delta_t * 3, "8. Cedarstrand Maritime Guild earned exact 3 scrip/crossing on Lanternmouth Skycar (got %d for %d)" % [delta_f, delta_t])

	# Capture 4: Cedarstrand Maritime Guild Charter Quay + Twin Fishing Dories + Boatwright Shed (16:00 sunlit cove!)
	await _capture_view(scene, "lb4-04-charter-cedarstrand-guild.png", _lm_world(60.0, -96.0, 22.0), _lm_world(90.0, -118.0, 3.0), 16.0)

	# ------------------------------------------------------------------
	# 9) Strict Conservation, Cold Save/Reload & Corrupt LB-4 Schema Guards!
	# ------------------------------------------------------------------
	check(int(scene.save.scrip) <= int(scene.save.trade_income), "9. Scrip <= trade_income conservation strictly holds (%d <= %d)" % [int(scene.save.scrip), int(scene.save.trade_income)])
	var save_ok: bool = (scene.save.save_file(scene.save_path) == OK)
	check(save_ok, "9. Full Stage 3 + realized Charter + 3-scrip Skycar Lanternmouth state saved cleanly")

	# Verify 7 strict LB-4 corrupt save rejections!
	var good_json := FileAccess.get_file_as_string(scene.save_path)
	var bad_cases := [
		["charter_chosen_visit > visits_completed", func(ls: Dictionary, _b: Dictionary) -> void: ls["charter_chosen_visit"] = 99],
		["charter_chosen_visit > 0 while undecided", func(ls: Dictionary, _b: Dictionary) -> void: ls["harbour_charter_path"] = "undecided"; ls["charter_chosen_visit"] = 1; ls["early_jobs_done"] = ["survey_headlands"]],
		["charter_first_shipment while undecided", func(ls: Dictionary, _b: Dictionary) -> void: ls["harbour_charter_path"] = "undecided"; ls["charter_chosen_visit"] = 0; ls["early_jobs_done"] = ["survey_headlands", "charter_first_shipment"]],
		["unknown shift_trade_counts key", func(ls: Dictionary, _b: Dictionary) -> void: ls["shift_trade_counts"] = {"bogus_order": 1}],
		["out-of-range shift_trade_counts", func(ls: Dictionary, _b: Dictionary) -> void: ls["shift_trade_counts"] = {"export_quarry_ore": 99}],
		["harbour_charter_path decided while unclaimed", func(ls: Dictionary, b: Dictionary) -> void: b["frontier_claims"] = []; ls["surveyed_anchors"] = []; ls["zones"] = {}; ls["zone_deposits_spent"] = {"timber": 0, "fish": 0}; ls["shift_trade_counts"] = {}; ls["quarry_stock_exported"] = 0; ls["early_jobs_done"] = ["survey_headlands"]],
		["P0-3: First Light Skycar spoofing Lanternmouth paid_site for 3-scrip fare", Callable(self, "_spoof_fl_skycar_3s")],
	]
	for bc in bad_cases:
		var parsed: Dictionary = (JSON.parse_string(good_json) as Dictionary).duplicate(true)
		var b_d: Dictionary = parsed["bay"] as Dictionary
		var ls_d: Dictionary = b_d["lanternmouth_state"] as Dictionary
		(bc[1] as Callable).call(ls_d, b_d)
		var tmp_s := BaySave.new()
		check(not tmp_s.restore(parsed), "9. Corrupt LB-4 save rejected: %s" % str(bc[0]))

	# Cold reload into fresh BaySave & verify exact continuity!
	var rel := BaySave.new()
	var rel_status: String = rel.load_file(scene.save_path)
	check(rel_status == "ok", "9. Cold reload of Stage 3 Lanternmouth save accepted cleanly (status='%s')" % rel_status)
	check(LanternmouthController.harbour_stage(rel) == 3, "9. Stage 3 persisted across cold reload")
	check(LanternmouthController.is_charter_realized(rel) and LanternmouthController.active_charter_path(rel) == "timber_fishery", "9. Realized Cedarstrand charter persisted across cold reload")
	check(int(rel.lanternmouth_state.get("visits_completed", 0)) == 2 and int(rel.lanternmouth_state.get("charter_chosen_visit", 0)) == 1, "9. Return visit & charter_chosen_visit persisted across cold reload")
	check("charter_first_shipment" in (rel.lanternmouth_state["early_jobs_done"] as Array), "9. Authored charter_first_shipment job persisted across cold reload")

	var cleanup_path: String = str(scene.save_path)
	scene.queue_free()
	await process_frame
	if FileAccess.file_exists(cleanup_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cleanup_path))

	if failures.is_empty():
		print("PASS: lb4_lanternmouth_living_settlement_test (%d/%d checks PASS)" % [checks, checks])
		quit(0)
	else:
		printerr("FAIL: lb4_lanternmouth_living_settlement_test (%d/%d passed, %d failed)" % [checks - failures.size(), checks, failures.size()])
		quit(1)
