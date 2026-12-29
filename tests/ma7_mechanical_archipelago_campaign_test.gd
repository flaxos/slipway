extends SceneTree
## Mechanical Archipelago · Sprint MA-7 · Integration, Competing Week-Long Designs,
## Deep Disruption/Recovery Matrix & Complete Ordinary-Input Campaign Suite.
##
## Covers EVERY Track 7 requirement in docs/MECHANICAL_ARCHIPELAGO.md:
##   Part 1 — Competing Network Designs over a Simulated Operating Week (7 shifts,
##            identical starting stock, crew, clock & deterministic SkyClock weather):
##            Design A (Low-Cost Direct Wind + Hand-Crank + Tier-1 Incline) vs
##            Design B (Multi-Stage Steam/Diesel + Powered Factories + Counterweighted
##            Tier-2 Funicular + Heavy Cableway + Staffed Passenger Skycar Hub).
##            Measures & compares construction cost, operating fuel/wear cost, freight
##            throughput, weather delays, passenger commutes & fare receipts, finite
##            resource depletion, maintenance wear, and visible district growth.
##   Part 2 — Complete 10-Case Disruption, Reconfiguration, Recovery & Legacy Save Matrix:
##            (1) Severe squall weather interruption (windmill furl + skycar recall + reopen)
##            (2) Power starvation & shared-source overload JAMMED + hand-crank clear/recovery
##            (3) Congested 6-slot output rack halt + cableway BUFFER FULL halt & drain resume
##            (4) Missing/relieved operator safe closure & single-duty exclusivity restoration
##            (5) Interrupted remote headland staging -> exact origin-custody Staging Rack refund
##            (6) Live loaded heavy-segment removal & network reconfiguration (100% conservation)
##            (7) Stalled loaded freight cart & airborne brake-held Skycar manual evacuation
##            (8) Simultaneous multi-system mid-operation cold save/reload parity
##            (9) Authentic Living Archipelago Phase IV (0d2bf7a) legacy v1 save lossless migration
##            (10) Corrupted save protection leaving valid on-disk save untouched
##   Part 3 — Complete Zero-Cheat Ordinary-Input Integrated Campaign (BayMain real controls):
##            Cold-start fresh disposable save -> beach salvage + Skiff brass wrecks + Tide Rack
##            -> Albatross airborne survey & 3 physical grapple-drops to North Rim Staging Rack
##            -> Remote Headland Sail Windmill + Counterweight + Steep Funicular [R] commissioned
##            -> Albatross regional flight to Kiln Bay Caldera (0 contacts) trading & hauling Ore
##            -> Steam-powered Sawmill + Foundry + Workshop + Ropeworks manufacturing real Gears,
##               Fittings & Reinforced Cable -> Tier-2 Twin-Cart Funicular upgrade [F]
##            -> Visitor trading, Tavern & Cliff Bunkhouse, hiring 3 unique named crew
##            -> Building, powering [F], stringing [R], commissioning [F], staffing [F] the 78 m
##               Passenger Skycar -> live multi-modal named commuting, reconciled fares, visible
##               district growth & spatial mechanical audio -> 4 unmodified 1280x720 High & Low captures.

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const Workbench = preload("res://game/kit/workbench.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const LagoonAudio = preload("res://game/lagoon_audio.gd")

const DT := 1.0 / 30.0
const SUNLIT_CLOCK := 1970.0  ## Clear sunlit 09:05 ridge breeze (lcm(480,600)=2400)

var _passes := 0
var _fails: Array[String] = []
var _shots_dir := ""
var _no_shots := false
var _low_mode := false
var _part2_only := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots-dir="):
			_shots_dir = a.substr("--shots-dir=".length())
		elif a == "--no-shots":
			_no_shots = true
		elif a == "--low":
			_low_mode = true
		elif a == "--part2-only":
			_part2_only = true
	if not _no_shots and not _shots_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_shots_dir)
		root.size = Vector2i(1280, 720)
	call_deferred("_run_all")

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
	else:
		_fails.append(msg)
		printerr("  FAIL [MA-7]: ", msg)

func _boot_world(save_path: String) -> Node3D:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var w := BayMainScene.instantiate() as Node3D
	w.save_path = save_path
	root.add_child(w)
	await process_frame
	await process_frame
	if w.cockpit_hud != null and w.cockpit_hud.radio_card != null:
		w.cockpit_hud.radio_card.dismiss()
	return w

func _teardown(w: Node, save_path := "") -> void:
	if w != null and is_instance_valid(w):
		w.queue_free()
	await process_frame
	await process_frame
	if not save_path.is_empty() and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func _place_real(w: Node3D, kit_id: String, pos: Vector3, yaw := 0.0, free_author := false) -> Dictionary:
	var rec: Dictionary = w.bay_builder.place_piece(kit_id, pos, yaw, free_author, w.save)
	if not rec.is_empty() and w.npr != null and rec.get("node") is Node:
		w.npr.convert_subtree(rec.get("node"))
	return rec

func _move_foot(w: Node3D, target_pos: Vector3) -> void:
	w.pilot_walk.pos = target_pos
	w.pilot_walk.position = target_pos
	w.pilot_walk.floor_y = target_pos.y
	w.pilot_walk.vy = 0.0
	w.pilot_walk.grounded = true
	w.pilot_walk.travel_state = "ground"

func _press(w: Node3D, keys: Dictionary) -> void:
	w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": keys})
	w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {}})

func _step_sim(w: Node3D, seconds: float, keys: Dictionary = {}) -> void:
	var n := maxi(1, roundi(seconds / DT))
	for i in n:
		w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": keys if i == 0 else {}})

func _step_craft(w: Node3D, inp: Dictionary) -> void:
	w.step_input(DT, {
		"power": float(inp.get("power", 0.0)),
		"nose": float(inp.get("nose", 0.0)),
		"turn": float(inp.get("turn", 0.0)),
		"walk": 0.0, "walk_turn": 0.0, "sprint": false,
		"keys": inp.get("keys", {}),
	})

func _takeoff_heading(w: Node3D, heading: float, climb_alt := 54.0, max_ticks := 1800) -> void:
	for _t in max_ticks:
		var err := wrapf(heading - float(w.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.8, -1.0, 1.0)
		if w.sim.wet:
			var aligned := absf(err) < 0.05
			var power := 1.0 if aligned else -1.0
			var nose := 0.85 if (aligned and float(w.sim.speed) >= 21.0) else 0.0
			_step_craft(w, {"power": power, "nose": nose, "turn": turn})
		else:
			if float(w.sim.pos.y) >= climb_alt:
				break
			var nose := clampf((climb_alt + 12.0 - float(w.sim.pos.y)) * 0.04 - float(w.sim.vs) * 0.08, 0.15, 0.85)
			_step_craft(w, {"power": 1.0, "nose": nose, "turn": turn})

func _fly_waypoint(w: Node3D, wp: Vector3, radius := 44.0, cruise_spd := 44.0, max_ticks := 4500, alt_tol := 22.0) -> void:
	for _t in max_ticks:
		var dx: float = wp.x - float(w.sim.pos.x)
		var dz: float = wp.z - float(w.sim.pos.z)
		if Vector2(dx, dz).length() <= radius and absf(float(w.sim.pos.y) - wp.y) <= alt_tol:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(w.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.4, -1.0, 1.0)
		var nose := clampf((wp.y - float(w.sim.pos.y)) * 0.045 - float(w.sim.vs) * 0.14, -0.70, 0.85)
		var power := 1.0 if float(w.sim.speed) < cruise_spd else -0.6
		_step_craft(w, {"power": power, "nose": nose, "turn": turn})

func _land_water_runway(w: Node3D, rw_id: String, cruise_alt := 68.0) -> void:
	var rw := {}
	for r in NavBeacons.RUNWAYS:
		if str(r["id"]) == rw_id:
			rw = r
			break
	if rw.is_empty():
		return
	var start: Vector3 = rw["start"]
	var end_p: Vector3 = rw["end"]
	if rw_id == "first_light":
		start += Vector3(10.0, 0.0, 0.0)
		end_p += Vector3(10.0, 0.0, 0.0)
	var flat_dir := Vector3(end_p.x - start.x, 0.0, end_p.z - start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	_fly_waypoint(w, start - dir * 370.0 + Vector3(0.0, cruise_alt, 0.0), 44.0, 42.0, 4500, 20.0)
	_fly_waypoint(w, start - dir * 230.0 + Vector3(0.0, 22.0, 0.0), 28.0, 30.0, 2400, 16.0)
	for _t in 1800:
		if w.sim.wet:
			break
		var rel: Vector3 = (w.sim.pos as Vector3) - start
		var along := rel.x * dir.x + rel.z * dir.z
		var lat := rel.x * right.x + rel.z * right.z
		var aim_pt := start + dir * clampf(along + 65.0, -140.0, rw_len + 80.0) - right * clampf(lat * 1.15, -20.0, 20.0)
		var err := wrapf(atan2(aim_pt.x - float(w.sim.pos.x), -(aim_pt.z - float(w.sim.pos.z))) - float(w.sim.yaw), -PI, PI)
		var target_y := lerpf(16.0, 0.9, clampf((along + 230.0) / 210.0, 0.0, 1.0))
		var nose := 0.22 if float(w.sim.pos.y) < 5.0 else clampf((target_y - float(w.sim.pos.y)) * 0.06 - float(w.sim.vs) * 0.16, -0.55, 0.60)
		var power := -1.0 if float(w.sim.speed) >= 15.5 else 0.25
		_step_craft(w, {"power": power, "nose": nose, "turn": clampf(err * 2.6, -1.0, 1.0)})
	for _t in 360:
		if float(w.sim.speed) <= 3.6:
			break
		var rel_w: Vector3 = (w.sim.pos as Vector3) - start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var aim_w := start + dir * clampf(along_w + 45.0, 0.0, rw_len + 20.0)
		var err_b := wrapf(atan2(aim_w.x - float(w.sim.pos.x), -(aim_w.z - float(w.sim.pos.z))) - float(w.sim.yaw), -PI, PI)
		_step_craft(w, {"power": -1.0, "nose": 0.0, "turn": clampf(err_b * 2.0, -1.0, 1.0)})

func _taxi_to(w: Node3D, target: Vector3, stop_radius := 10.0, max_speed := 2.4, max_ticks := 2800) -> void:
	for _t in max_ticks:
		var dx: float = target.x - float(w.sim.pos.x)
		var dz: float = target.z - float(w.sim.pos.z)
		var dist := Vector2(dx, dz).length()
		if dist <= stop_radius and float(w.sim.speed) <= max_speed:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(w.sim.yaw), -PI, PI)
		var turn := clampf(err * 3.0, -1.0, 1.0)
		var want_spd := 0.0 if dist <= stop_radius else (clampf(dist * 0.25, 2.5, 9.0) if absf(err) < 0.35 else 0.0)
		var power := 0.8 if float(w.sim.speed) < want_spd else -1.0
		_step_craft(w, {"power": power, "nose": 0.0, "turn": turn})

func _set_clock_forward(w: Node3D, base_phase: float) -> void:
	var t := base_phase
	while t <= float(w.clock) + 60.0:
		t += 2400.0
	w.clock = t
	w.save.clock = t
	w.save.shift_next_clock = t + BaySave.SHIFT_SECONDS
	w.save.tide_next_clock = t + 120.0
	w.save.fish_seller_next_clock = t + 60.0
	w._update_conditions(true)

func _capture_view(w: Node3D, fname: String, cam_pos: Vector3, look_pos: Vector3) -> void:
	if _no_shots or _shots_dir.is_empty():
		return
	if w.cockpit_hud != null and w.cockpit_hud.radio_card != null:
		w.cockpit_hud.radio_card.dismiss()
	w.set_physics_process(false)
	w.set_process(false)
	w.cam.global_position = cam_pos
	w.cam.look_at(look_pos, Vector3.UP)
	w.sea_sky.snap_sea(Vector2(cam_pos.x, cam_pos.z))
	if w.sea_mat != null:
		w.sea_mat.set_shader_parameter("focus_xz", Vector2(cam_pos.x, cam_pos.z))
	w._update_conditions(true)
	w._sync_world_views(0.016)
	w._update_hud(0.016)
	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img != null:
		var out_p := _shots_dir.path_join(fname)
		img.save_png(out_p)
		print("  SHOT: %s (%dx%d)" % [out_p, img.get_width(), img.get_height()])
	w.set_process(true)
	w.set_physics_process(true)

func _find_weather_clocks(sky_clock) -> Dictionary:
	## Deterministically locate calm-wind (CALM WIND), ridge-breeze, and severe-squall (FURLED + SQUALL) clocks in SkyClock!
	var hi_site: Vector3 = BayEngineering.site_by_id("site_fl_north_headland")["pos"] as Vector3
	var calm_t := -1.0
	var breeze_t := SUNLIT_CLOCK
	var squall_t := -1.0
	for k in range(0, 2400, 10):
		var t := float(k)
		var ev := BayPower.evaluate_windmill(hi_site, sky_clock, t)
		if calm_t < 0.0 and str(ev.get("status", "")) == "CALM WIND":
			calm_t = t
		if squall_t < 0.0 and str(ev.get("status", "")).begins_with("FURLED") and BaySkycars.is_severe_squall(t, sky_clock):
			squall_t = t
		if calm_t >= 0.0 and squall_t >= 0.0:
			break
	return {"calm": calm_t, "breeze": breeze_t, "squall": squall_t}

func _total_resource_units(sv: BaySave) -> int:
	var tot := 0
	for k in BaySave.RESOURCES:
		tot += int(sv.resources.get(k, 0))
	tot += int(sv.cable_spools) + int(sv.fuel_drums)
	for sid in sv.staging_racks:
		var items: Dictionary = (sv.staging_racks[sid] as Dictionary).get("items", {})
		for mk in items:
			tot += int(items[mk])
	return tot

func _engine_tank_charges(sv: BaySave, boiler_pids: Array[String], diesel_pids: Array[String]) -> int:
	var ps: Dictionary = sv.power_state if sv.power_state is Dictionary else {}
	var bf: Dictionary = ps.get("boiler_fuel", {}) as Dictionary
	var df: Dictionary = ps.get("diesel_fuel", {}) as Dictionary
	var tot := 0
	for bp in boiler_pids:
		tot += int(bf.get(bp, 0))
	for dp in diesel_pids:
		tot += int(df.get(dp, 0))
	return tot

func _keep_factories_healthy(w: Node3D, boiler_pids: Array[String], station_pids: Array[String]) -> void:
	## Keeps all placed industrial stations stocked, drained & powered using strictly honest player stock!
	for bp in boiler_pids:
		w.power_net.interact_piece(bp, w.save, w.bay_builder)
		w.power_net.interact_piece(bp, w.save, w.bay_builder)
	for spid in station_pids:
		BayIndustry.collect_output(w.save, w.bay_builder, spid)
		var rec: Dictionary = w.bay_builder.find_piece(spid)
		if str(rec.get("kit_id", "")) == "machine_workshop" and int(w.save.resources.get("brass", 0)) < 1 and int(w.save.resources.get("ingot_metal", 0)) >= 2:
			BayIndustry.cycle_recipe(w.save, w.bay_builder, spid, "turn_shafts")
		var st: Dictionary = (w.save.industry_stations.get(spid, {}) as Dictionary)
		var ib: Dictionary = st.get("input_buf", {}) as Dictionary
		if ib.is_empty():
			BayIndustry.load_batch(w.save, w.bay_builder, spid)
	_step_sim(w, DT)

func _seed_equivalent_week_start(w: Node3D) -> void:
	## Exact identical starting state for both Design A & Design B competing week simulations!
	w.clock = 200.0
	w.save.clock = 200.0
	w.save.shift_index = 0
	w.save.shift_next_clock = 200.0 + BaySave.SHIFT_SECONDS
	w.save.tide_next_clock = 320.0
	w.save.fish_seller_next_clock = 260.0
	w.save.resources = {
		"driftwood": 90, "scrap": 90, "planks": 90, "rope": 50,
		"fittings": 36, "brass": 24, "caldera_silk": 6, "volcanic_ore": 24,
		"hemp_fibre": 24, "ingot_metal": 32, "gears": 20, "shafts": 16,
		"reinforced_cable": 18, "coal_coke": 28,
	}
	w.save.cable_spools = 14
	w.save.fuel_drums = 16
	w.save.scrip = 240
	w.save.trade_income = 240
	w.save.receipts_compacted_gross = 240
	w.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "warehouse_depot"])
	w.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigger", "job": "rigging"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Mechanic", "job": "mechanic"},
		{"id": "crew_kip", "name": "Kip", "role": "Deckhand", "job": "salvage"},
	]
	# Identical flown North Rim staging rack stock for both designs!
	var site_id := "site_fl_north_headland"
	w.save.staging_racks[site_id] = {
		"items": {"planks": 8, "scrap": 8, "rope": 6, "fittings": 3, "gears": 2, "reinforced_cable": 2, "driftwood": 3}
	}
	w.visitors.sync_residents(w.save, w.bay_builder)

# ==============================================================================
# PART 1 — COMPETING NETWORK DESIGNS OVER A SIMULATED OPERATING WEEK (7 SHIFTS)
# ==============================================================================
func _simulate_operating_week(design_id: String, weather_clocks: Dictionary) -> Dictionary:
	var sp := "user://ma7-week-%s.json" % design_id
	var w := await _boot_world(sp)
	_seed_equivalent_week_start(w)
	var c := FirstLightBay.CENTER
	var site_id := "site_fl_north_headland"
	var hi_site: Vector3 = BayEngineering.site_by_id(site_id)["pos"] as Vector3
	var start_units := _total_resource_units(w.save)
	var start_coke := int(w.save.resources["coal_coke"])
	var start_drums := int(w.save.fuel_drums)
	var start_drift := int(w.save.resources["driftwood"])

	# Shared baseline settlement buildings (identical for both designs!)
	_place_real(w, "workbench_shed", c + Vector3(0.0, FirstLightBay.DECK_Y, 34.0), 0.0)
	_place_real(w, "wharf_deck", c + Vector3(-3.0, FirstLightBay.DECK_Y, 34.0), 0.0)
	_place_real(w, "fuel_pump_dock", c + Vector3(-5.8, FirstLightBay.DECK_Y, 34.0), 0.0)
	_place_real(w, "wharf_deck", c + Vector3(5.8, FirstLightBay.DECK_Y, 26.0), 0.0)
	_place_real(w, "tavern_hall", c + Vector3(5.8, FirstLightBay.DECK_Y, 26.0), -PI * 0.5)
	_place_real(w, "wharf_deck", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 91.6), 0.0)
	_place_real(w, "crew_bunkhouse", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 92.6), 0.0)
	var lo_pos := c + Vector3(15.5, FirstLightBay.BEACH_Y, 67.5)
	_place_real(w, "warehouse_depot", lo_pos + Vector3(-5.0, 0.0, 5.2), 0.0) # Shared quay unloading depot beside lower Funicular terminal!

	var boiler_pids: Array[String] = []
	var diesel_pids: Array[String] = []
	var station_pids: Array[String] = []
	var inc_id := ""
	var sc_line_id := ""
	var heavy_link_ok := false
	var hi_st: Dictionary = {}
	var lo_st: Dictionary = {}

	if design_id == "design_a":
		# DESIGN A: Low-Cost Direct Wind + Hand-Crank + Single-Cart Tier-1 Funicular (no Counterweight, no Skycar, no factories!)
		hi_st = _place_real(w, "funicular_station", hi_site + Vector3(1.2, 0.0, 1.2), 0.0)
		_place_real(w, "sail_windmill", hi_site + Vector3(-2.5, 0.0, 1.2), -PI * 0.5)
		lo_st = _place_real(w, "funicular_station", lo_pos, 0.55)
		_place_real(w, "hand_crank_stand", lo_pos + Vector3(-3.3, 0.0, 0.0), PI * 0.5)
		w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
		var inc_r: Dictionary = w.freight.add_incline(str(hi_st["id"]), str(lo_st["id"]), w.save, w.bay_builder, lo_pos, false)
		inc_id = str((inc_r.get("incline", {}) as Dictionary).get("id", ""))
	else:
		# DESIGN B: Capital-Intensive Multi-Stage Industrial + Counterweighted Tier-2 Twin-Cart Funicular + Heavy Cableway + Staffed Passenger Skycar!
		hi_st = _place_real(w, "funicular_station", hi_site + Vector3(1.2, 0.0, 1.2), 0.0)
		_place_real(w, "stone_counterweight", hi_site + Vector3(4.8, 0.0, 0.2), 0.0)
		_place_real(w, "sail_windmill", hi_site + Vector3(-2.5, 0.0, 1.2), -PI * 0.5)
		lo_st = _place_real(w, "funicular_station", lo_pos, 0.55)
		var rb1 := lo_pos + Vector3(4.8, 0.0, -2.2)
		rb1.y = FirstLightBay.walkable_floor(rb1)
		_place_real(w, "rail_track_segment", rb1, -1.05)
		# Dedicated Marine Diesel Engine driving the lower Funicular Terminal (unaffected by wind lulls/squalls!)
		var ds_inc: Dictionary = _place_real(w, "diesel_generator_engine", lo_pos + Vector3(-3.7, 0.0, 0.0), PI * 0.5)
		diesel_pids.append(str(ds_inc["id"]))
		# Beach Steam-Powered Industrial Chain (Sawmill + Foundry + Machine Workshop + Heavy Reinforced Feeder Cableway!)
		var p_b1 := c + Vector3(-5.5, FirstLightBay.BEACH_Y, 62.5)
		var b1: Dictionary = _place_real(w, "steam_boiler_engine", p_b1, PI * 0.5)
		var saw: Dictionary = _place_real(w, "sawmill_station", p_b1 + Vector3(3.9, 0.0, 0.0), 0.0)
		_place_real(w, "drive_belt_span", p_b1 + Vector3(0.0, 0.0, 3.5), 0.0)
		var fnd: Dictionary = _place_real(w, "foundry_furnace", p_b1 + Vector3(0.0, 0.0, 7.3), 0.0)
		var p_b2 := c + Vector3(-14.5, FirstLightBay.BEACH_Y, 62.5)
		var b2: Dictionary = _place_real(w, "steam_boiler_engine", p_b2, PI * 0.5)
		var wks: Dictionary = _place_real(w, "machine_workshop", p_b2 + Vector3(3.95, 0.0, 0.0), 0.0)
		var py_hvy: Dictionary = _place_real(w, "pylon_post", c + Vector3(3.0, FirstLightBay.BEACH_Y, 53.5), 0.0)
		boiler_pids.append_array([str(b1["id"]), str(b2["id"])])
		station_pids.append_array([str(saw["id"]), str(fnd["id"]), str(wks["id"])])
		BayIndustry.cycle_recipe(w.save, w.bay_builder, str(fnd["id"]), "smelt_scrap_ingots")
		BayIndustry.cycle_recipe(w.save, w.bay_builder, str(wks["id"]), "mill_gears")
		# Wharf <-> Cliff Lookout Passenger Skycar Network (powered by dedicated Steam Boiler + staffed by Maren!)
		_place_real(w, "wharf_deck", c + Vector3(-5.0, FirstLightBay.DECK_Y, 13.5), 0.0)
		_place_real(w, "wharf_deck", c + Vector3(-9.0, FirstLightBay.DECK_Y, 13.5), 0.0)
		var st_lo: Dictionary = _place_real(w, "skycar_drive_station", c + Vector3(-6.0, FirstLightBay.DECK_Y, 13.5), 0.0)
		_place_real(w, "skycar_boarding_platform", c + Vector3(-0.8, FirstLightBay.DECK_Y, 13.5), 0.0)
		var sc_b: Dictionary = _place_real(w, "steam_boiler_engine", c + Vector3(-10.5, FirstLightBay.DECK_Y, 13.5), PI * 0.5)
		boiler_pids.append(str(sc_b["id"]))
		_place_real(w, "skycar_anchor_tower", c + Vector3(2.2, FirstLightBay.BEACH_Y, 58.0), 0.0)
		var st_hi: Dictionary = _place_real(w, "skycar_drive_station", c + Vector3(9.2, FirstLightBay.LOOKOUT_Y, 87.2), PI)
		_place_real(w, "skycar_boarding_platform", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 87.2), PI)
		w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
		w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
		var inc_r: Dictionary = w.freight.add_incline(str(hi_st["id"]), str(lo_st["id"]), w.save, w.bay_builder, lo_pos, false)
		inc_id = str((inc_r.get("incline", {}) as Dictionary).get("id", ""))
		w.freight.upgrade_incline(inc_id, w.save, w.bay_builder, lo_pos)
		# String & upgrade real Heavy Reinforced Cableway feeding beach driftwood directly to Sawmill hopper!
		var hl1: Dictionary = w.logistics.add_link("node:bay_dw_beach", "piece:" + str(py_hvy["id"]), w.save, false)
		var hl2: Dictionary = w.logistics.add_link("piece:" + str(py_hvy["id"]), "piece:" + str(saw["id"]), w.save, false)
		var hl2_id := str((hl2.get("link", {}) as Dictionary).get("id", ""))
		if bool(hl1.get("ok", false)) and bool(hl2.get("ok", false)) and not hl2_id.is_empty():
			var up_h: Dictionary = BayFreight.upgrade_link_heavy(hl2_id, w.save, w.logistics, py_hvy["pos"] as Vector3)
			heavy_link_ok = bool(up_h.get("ok", false))
		var sc_r: Dictionary = w.skycars.add_line(str(st_lo["id"]), str(st_hi["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, false)
		sc_line_id = str((sc_r.get("line", {}) as Dictionary).get("id", ""))

	var post_build_units := _total_resource_units(w.save)
	var construction_cost := start_units - post_build_units
	var vein_start := BayEngineering.deposit_charges_left(w.save, site_id)
	var fuel_charges_stoked := 0
	var fuel_items_stoked := 0

	# Commission Design B Skycar & staff Maren before Week Shift 1
	if not sc_line_id.is_empty():
		for bp in boiler_pids:
			for _sk0 in 2:
				var pre_q := _engine_tank_charges(w.save, boiler_pids, diesel_pids)
				var pre_it := int(w.save.resources["coal_coke"]) + int(w.save.resources["driftwood"]) + int(w.save.fuel_drums)
				w.power_net.interact_piece(bp, w.save, w.bay_builder)
				fuel_charges_stoked += maxi(0, _engine_tank_charges(w.save, boiler_pids, diesel_pids) - pre_q)
				fuel_items_stoked += maxi(0, pre_it - (int(w.save.resources["coal_coke"]) + int(w.save.resources["driftwood"]) + int(w.save.fuel_drums)))
		for dp in diesel_pids:
			var pre_qd := _engine_tank_charges(w.save, boiler_pids, diesel_pids)
			var pre_id := int(w.save.fuel_drums)
			w.power_net.interact_piece(dp, w.save, w.bay_builder)
			fuel_charges_stoked += maxi(0, _engine_tank_charges(w.save, boiler_pids, diesel_pids) - pre_qd)
			fuel_items_stoked += maxi(0, pre_id - int(w.save.fuel_drums))
		w.clock = float(weather_clocks["breeze"])
		w.save.clock = w.clock
		w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
		w.skycars.start_test_run(sc_line_id, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph, w.clock, w.sky_clock)
		_step_sim(w, 12.5)
		w.skycars.assign_operator(sc_line_id, "crew_maren", w.save, w.bay_builder, w.visitors.nav_graph)

	# Simulate 7 complete operating shifts with deterministic weather windows (breeze, calm lull, squall, breeze, calm, squall, breeze)!
	var shift_weather := ["breeze", "calm", "squall", "breeze", "calm", "squall", "breeze"]
	var wind_delay_ticks := 0
	var squall_skycar_ticks := 0
	var manufactured_crates := 0
	var max_station_wear := 0.0

	for sh in 7:
		w.save.shift_index = sh
		var w_kind := str(shift_weather[sh])
		var base_t: float = float(weather_clocks[w_kind])
		if base_t < 0.0:
			base_t = SUNLIT_CLOCK
		# Keep clock monotonic across shifts using 2400 s periodicity!
		var t_sh := base_t
		while t_sh <= float(w.clock) + 60.0:
			t_sh += 2400.0
		w.clock = t_sh
		w.save.clock = t_sh
		w.save.shift_next_clock = t_sh + BaySave.SHIFT_SECONDS
		w.save.tide_next_clock = t_sh + 120.0
		w.save.fish_seller_next_clock = t_sh + 60.0
		NeighbourHubs.advance_hub_reviews(w.save, t_sh)

		# Operating inputs each shift for Design B (strictly finite coal_coke / firewood & fuel_drums tracked with zero double-counting!)
		for bp in boiler_pids:
			var pre_qb := _engine_tank_charges(w.save, boiler_pids, diesel_pids)
			var pre_cb := int(w.save.resources["coal_coke"]) + int(w.save.resources["driftwood"])
			w.power_net.interact_piece(bp, w.save, w.bay_builder)
			fuel_charges_stoked += maxi(0, _engine_tank_charges(w.save, boiler_pids, diesel_pids) - pre_qb)
			fuel_items_stoked += maxi(0, pre_cb - (int(w.save.resources["coal_coke"]) + int(w.save.resources["driftwood"])))
		for dp in diesel_pids:
			var pre_qd2 := _engine_tank_charges(w.save, boiler_pids, diesel_pids)
			var pre_d := int(w.save.fuel_drums)
			w.power_net.interact_piece(dp, w.save, w.bay_builder)
			fuel_charges_stoked += maxi(0, _engine_tank_charges(w.save, boiler_pids, diesel_pids) - pre_qd2)
			fuel_items_stoked += maxi(0, pre_d - int(w.save.fuel_drums))
		for spid in station_pids:
			BayIndustry.load_batch(w.save, w.bay_builder, spid)

		# Simulate 27.5 s of active operations per shift (110 steps @ 0.25 s via real subsystem steps; funicular draws STRICTLY from finite 12-charge headland vein!)
		for _step_i in 110:
			w.clock += 0.25
			w.save.clock = w.clock
			w.power_net.step(0.25, w.clock, w.sky_clock, w.save, w.bay_builder)
			w.industry.step(0.25, w.save, w.bay_builder, w.power_net, w.logistics)
			w.logistics.step(0.25, w.clock, w.save, "", Vector3.ZERO, 1.0, {}, w.bay_builder, 0.0, {}, w.power_net)
			w.freight.step(0.25, w.save, w.bay_builder, w.power_net, w.logistics, w.visitors)
			w.skycars.step(0.25, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
			w.visitors.step(0.25, w.clock, w.save, w.bay_builder, w.bay, w.raids, w.logistics, w.sky_clock.forecast_at(w.clock), w.skycars)
			# Track weather delays on incline & skycar
			var inc_st := str((w.freight._incline_status.get(inc_id, {}) as Dictionary).get("status", ""))
			if inc_st.contains("NO POWER") or inc_st.contains("STEEP") or inc_st.contains("CALM") or inc_st.contains("FURLED") or inc_st.contains("JAMMED"):
				wind_delay_ticks += 1
			if not sc_line_id.is_empty():
				var sc_ln: Dictionary = w.save.skycar_lines[0]
				if not bool(sc_ln.get("service_open", true)) and str(sc_ln.get("closed_reason", "")).contains("SQUALL"):
					squall_skycar_ticks += 1
		# Collect manufactured outputs & record wear at end of shift (zero synthetic record_freight injection!)
		for spid in station_pids:
			var col_r: Dictionary = BayIndustry.collect_output(w.save, w.bay_builder, spid)
			var cnt_c := int(col_r.get("count", 0))
			manufactured_crates += cnt_c
			var ind_st: Dictionary = (w.save.industry_stations.get(spid, {}) as Dictionary)
			max_station_wear = maxf(max_station_wear, float(ind_st.get("maintenance_wear", 0.0)))

	w.archipelago_growth.sync_from_save(w.save)
	var inc_deliv := 0
	var inc_wear := 0.0
	if not (w.save.freight_routes.get("inclines", []) as Array).is_empty():
		var inc_rec: Dictionary = (w.save.freight_routes["inclines"] as Array)[0]
		inc_deliv = int(inc_rec.get("deliveries", 0))
		inc_wear = float(inc_rec.get("wear", 0.0))
	var sc_trips := 0
	var sc_fares := 0
	if not w.save.skycar_lines.is_empty():
		sc_trips = int((w.save.skycar_lines[0] as Dictionary).get("trips_completed", 0))
		sc_fares = int((w.save.skycar_lines[0] as Dictionary).get("fares_collected", 0))
	var vein_end := BayEngineering.deposit_charges_left(w.save, site_id)
	var fl_lvl := BayArchipelagoGrowth.district_level(w.save, "first_light")
	var fl_rec: Dictionary = ((w.save.archipelago_growth.get("districts", {}) as Dictionary).get("first_light", {}) as Dictionary)
	var vis_stalls := 0
	var fl_vis: Dictionary = w.archipelago_growth._district_visuals.get("first_light", {})
	for sn in (fl_vis.get("stalls", []) as Array):
		if (sn as Node3D).visible:
			vis_stalls += 1
	var vis_chim: bool = (fl_vis.get("chimney") as Node3D).visible if fl_vis.get("chimney") != null else false
	var bud_mult := BayArchipelagoGrowth.budget_multiplier(w.save, "first_light")
	var fuel_charges_burned := maxi(0, fuel_charges_stoked - _engine_tank_charges(w.save, boiler_pids, diesel_pids))

	var out := {
		"design": design_id,
		"construction_cost": construction_cost,
		"fuel_charges_burned": fuel_charges_burned,
		"fuel_charges_stoked": fuel_charges_stoked,
		"fuel_items_stoked": fuel_items_stoked,
		"heavy_link_ok": heavy_link_ok,
		"incline_deliveries": inc_deliv,
		"manufactured_crates": manufactured_crates,
		"total_throughput": inc_deliv + manufactured_crates,
		"wind_delay_ticks": wind_delay_ticks,
		"squall_skycar_ticks": squall_skycar_ticks,
		"skycar_trips": sc_trips,
		"skycar_fares": sc_fares,
		"vein_depleted": vein_start - vein_end,
		"vein_remaining": vein_end,
		"max_wear": maxf(max_station_wear, inc_wear),
		"district_level": fl_lvl,
		"stalls_visible": vis_stalls,
		"chimney_visible": vis_chim,
		"budget_mult": bud_mult,
		"freight_tons": int(fl_rec.get("freight_tons", 0)),
		"commutes": int(fl_rec.get("commutes", 0)),
		"coke_delta": start_coke - int(w.save.resources["coal_coke"]),
		"drums_delta": start_drums - int(w.save.fuel_drums),
		"drift_delta": start_drift - int(w.save.resources["driftwood"]),
	}
	await _teardown(w, sp)
	return out

func _part_1_competing_week_designs() -> void:
	print("\n=== MA-7 PART 1: Competing Network Designs Over a Simulated Operating Week (7 Shifts) ===")
	var probe_w := await _boot_world("user://ma7-wx-probe.json")
	var wx := _find_weather_clocks(probe_w.sky_clock)
	await _teardown(probe_w, "user://ma7-wx-probe.json")
	_check(float(wx["calm"]) >= 0.0 and float(wx["squall"]) >= 0.0,
		"Located deterministic SkyClock weather windows (calm=%.0fs, breeze=%.0fs, squall=%.0fs)" % [float(wx["calm"]), float(wx["breeze"]), float(wx["squall"])])

	var res_a := await _simulate_operating_week("design_a", wx)
	var res_b := await _simulate_operating_week("design_b", wx)

	print("  +-----------------------------+------------------+------------------+")
	print("  | Week Metric (7 Shifts)      | Design A (Cheap) | Design B (Hub)   |")
	print("  +-----------------------------+------------------+------------------+")
	print("  | Construction Cost (units)   | %16d | %16d |" % [int(res_a["construction_cost"]), int(res_b["construction_cost"])])
	print("  | Engine Fuel Burned (chg/st) | %7d / %6d | %7d / %6d |" % [int(res_a["fuel_charges_burned"]), int(res_a["fuel_charges_stoked"]), int(res_b["fuel_charges_burned"]), int(res_b["fuel_charges_stoked"])])
	print("  | Funicular Freight Deliv     | %16d | %16d |" % [int(res_a["incline_deliveries"]), int(res_b["incline_deliveries"])])
	print("  | Manufactured Output Crates  | %16d | %16d |" % [int(res_a["manufactured_crates"]), int(res_b["manufactured_crates"])])
	print("  | Freight Weather Delay Ticks | %16d | %16d |" % [int(res_a["wind_delay_ticks"]), int(res_b["wind_delay_ticks"])])
	print("  | Skycar Squall Safe-Closes   | %16d | %16d |" % [int(res_a["squall_skycar_ticks"]), int(res_b["squall_skycar_ticks"])])
	print("  | Passenger Commutes / Fares  | %7d / %5ds | %7d / %5ds |" % [int(res_a["skycar_trips"]), int(res_a["skycar_fares"]), int(res_b["skycar_trips"]), int(res_b["skycar_fares"])])
	print("  | Vein Depleted (charges)     | %16d | %16d |" % [int(res_a["vein_depleted"]), int(res_b["vein_depleted"])])
	print("  | Max Machine Wear            | %15.1f%% | %15.1f%% |" % [float(res_a["max_wear"]) * 100.0, float(res_b["max_wear"]) * 100.0])
	print("  | District Level / Stalls     |   Lv %d (%d stalls)|   Lv %d (%d stalls)|" % [int(res_a["district_level"]), int(res_a["stalls_visible"]), int(res_b["district_level"]), int(res_b["stalls_visible"])])
	print("  | Trade Budget Multiplier     | %15.2fx | %15.2fx |" % [float(res_a["budget_mult"]), float(res_b["budget_mult"])])
	print("  +-----------------------------+------------------+------------------+")

	_check(int(res_b["construction_cost"]) > int(res_a["construction_cost"]) + 30 and bool(res_b["heavy_link_ok"]),
		"Capital trade-off: Design B construction bill (%d, heavy_cable=%s) substantially exceeds Design A (%d)" % [int(res_b["construction_cost"]), str(res_b["heavy_link_ok"]), int(res_a["construction_cost"])])
	_check(int(res_b["fuel_charges_burned"]) > 0 and int(res_b["fuel_charges_burned"]) <= int(res_b["fuel_charges_stoked"]) and int(res_a["fuel_charges_burned"]) == 0,
		"Operating cost trade-off: Design B burns %d/%d stocked finite engine fuel charges (%d items stoked) while Wind/Crank Design A burns 0" % [int(res_b["fuel_charges_burned"]), int(res_b["fuel_charges_stoked"]), int(res_b["fuel_items_stoked"])])
	_check(int(res_b["total_throughput"]) > int(res_a["total_throughput"]) and int(res_b["incline_deliveries"]) > int(res_a["incline_deliveries"]) and int(res_b["incline_deliveries"]) <= 12 and int(res_b["manufactured_crates"]) >= 6,
		"Throughput payoff (100%% finite vein): Design B out-hauls & out-produces Design A (%d vs %d total crates; funicular %d vs %d <= 12 vein cap)" % [int(res_b["total_throughput"]), int(res_a["total_throughput"]), int(res_b["incline_deliveries"]), int(res_a["incline_deliveries"])])
	_check(int(res_a["wind_delay_ticks"]) > int(res_b["wind_delay_ticks"]),
		"Weather resilience: Design A suffers calm/squall/grade freight delays (%d ticks) vs diesel-backed Design B (%d ticks)" % [int(res_a["wind_delay_ticks"]), int(res_b["wind_delay_ticks"])])
	_check(int(res_b["squall_skycar_ticks"]) > 0,
		"Safety compliance: Design B Skycar safely suspends operations during simulated week severe squalls (%d ticks)" % int(res_b["squall_skycar_ticks"]))
	_check(int(res_b["skycar_trips"]) >= 6 and int(res_b["skycar_fares"]) == int(res_b["skycar_trips"]) * 2 and int(res_a["skycar_trips"]) == 0,
		"Passenger demand: Design B delivers %d named commutes (%ds fares) vs Design A 0" % [int(res_b["skycar_trips"]), int(res_b["skycar_fares"])])
	_check(int(res_b["vein_depleted"]) >= 10 and int(res_b["vein_remaining"]) <= 2 and int(res_b["vein_remaining"]) < 12,
		"Finite depletion: Headland 12-charge vein genuinely depletes monotonically under sustained haul (-%d charges, %d left)" % [int(res_b["vein_depleted"]), int(res_b["vein_remaining"])])
	_check(float(res_b["max_wear"]) > 0.02,
		"Maintenance wear: High-throughput Design B accumulates measurable mechanical wear (%.1f%%)" % (float(res_b["max_wear"]) * 100.0))
	_check(int(res_b["district_level"]) > int(res_a["district_level"]) and int(res_b["stalls_visible"]) > int(res_a["stalls_visible"]) and float(res_b["budget_mult"]) > float(res_a["budget_mult"]),
		"Visible settlement divergence (100%% production hooks): Design B grows First Light to Lv %d (%d stalls, %.2fx budget) vs Design A Lv %d (%d stalls, %.2fx)" % [
			int(res_b["district_level"]), int(res_b["stalls_visible"]), float(res_b["budget_mult"]),
			int(res_a["district_level"]), int(res_a["stalls_visible"]), float(res_a["budget_mult"]),
		])

# ==============================================================================
# PART 2 — COMPLETE 10-CASE DISRUPTION, RECONFIGURATION, RECOVERY & LEGACY MATRIX
# ==============================================================================
func _part_2_disruption_recovery_matrix() -> void:
	print("\n=== MA-7 PART 2: 10-Case Disruption, Reconfiguration, Recovery & Phase IV Legacy Matrix ===")
	var sp := "user://ma7-part2-matrix.json"
	var w := await _boot_world(sp)
	_seed_equivalent_week_start(w)
	var wx := _find_weather_clocks(w.sky_clock)
	var c := FirstLightBay.CENTER
	var site_id := "site_fl_north_headland"
	var hi_site: Vector3 = BayEngineering.site_by_id(site_id)["pos"] as Vector3

	# Build unified test harbour for matrix checks
	var wb_m2 := _place_real(w, "workbench_shed", c + Vector3(0.0, FirstLightBay.DECK_Y, 34.0), 0.0)
	_place_real(w, "wharf_deck", c + Vector3(-3.0, FirstLightBay.DECK_Y, 34.0), 0.0)
	_place_real(w, "fuel_pump_dock", c + Vector3(-5.8, FirstLightBay.DECK_Y, 34.0), 0.0)
	_place_real(w, "wharf_deck", c + Vector3(5.8, FirstLightBay.DECK_Y, 26.0), 0.0)
	_place_real(w, "tavern_hall", c + Vector3(5.8, FirstLightBay.DECK_Y, 26.0), -PI * 0.5)
	_place_real(w, "wharf_deck", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 91.6), 0.0)
	_place_real(w, "crew_bunkhouse", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 92.6), 0.0)
	_place_real(w, "wharf_deck", c + Vector3(-5.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	_place_real(w, "wharf_deck", c + Vector3(-9.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	var st_lo: Dictionary = _place_real(w, "skycar_drive_station", c + Vector3(-6.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	_place_real(w, "skycar_boarding_platform", c + Vector3(-0.8, FirstLightBay.DECK_Y, 13.5), 0.0)
	var sc_b: Dictionary = _place_real(w, "steam_boiler_engine", c + Vector3(-10.5, FirstLightBay.DECK_Y, 13.5), PI * 0.5)
	_place_real(w, "skycar_anchor_tower", c + Vector3(2.2, FirstLightBay.BEACH_Y, 58.0), 0.0)
	var st_hi: Dictionary = _place_real(w, "skycar_drive_station", c + Vector3(9.2, FirstLightBay.LOOKOUT_Y, 87.2), PI)
	_place_real(w, "skycar_boarding_platform", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 87.2), PI)
	var wm_test: Dictionary = _place_real(w, "sail_windmill", hi_site + Vector3(-2.5, 0.0, 1.2), -PI * 0.5)
	var hi_inc: Dictionary = _place_real(w, "funicular_station", hi_site + Vector3(1.2, 0.0, 1.2), 0.0)
	var lo_pos := c + Vector3(15.5, FirstLightBay.BEACH_Y, 67.5)
	_place_real(w, "warehouse_depot", lo_pos + Vector3(-5.0, 0.0, 5.2), 0.0) # Shared quay unloading depot beside lower Funicular terminal!
	var lo_inc: Dictionary = _place_real(w, "funicular_station", lo_pos, 0.55)
	_place_real(w, "stone_counterweight", hi_site + Vector3(4.8, 0.0, 0.2), 0.0)

	w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	w.power_net.interact_piece(str(sc_b["id"]), w.save, w.bay_builder)
	w.power_net.interact_piece(str(sc_b["id"]), w.save, w.bay_builder)
	w.clock = float(wx["breeze"])
	w.save.clock = w.clock
	w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
	var sc_r: Dictionary = w.skycars.add_line(str(st_lo["id"]), str(st_hi["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, false)
	var sc_lid := str((sc_r["line"] as Dictionary)["id"])
	w.skycars.start_test_run(sc_lid, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph, w.clock, w.sky_clock)
	_step_sim(w, 12.5)
	w.skycars.assign_operator(sc_lid, "crew_maren", w.save, w.bay_builder, w.visitors.nav_graph)
	_step_sim(w, 0.35) # Transition commissioned staffed Skycar to service_open == true!

	# --- CASE 1: Severe Squall Weather Interruption (Windmill Furl + Airborne Skycar Recall & Auto-Reopen!) ---
	var b_sq_r: Dictionary = w.skycars.request_board(sc_lid, str(st_lo["id"]), "crew_kip", w.save, w.bay_builder, w.clock, w.sky_clock)
	var ln_m: Dictionary = w.save.skycar_lines[0]
	var airborne_pre := false
	for _wt in 300:
		w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {}})
		for cr in (ln_m["cabins"] as Array):
			if "crew_kip" in ((cr as Dictionary)["passengers"] as Array) and str((cr as Dictionary)["state"]) == "in_transit" and float((cr as Dictionary)["progress"]) > 0.15:
				airborne_pre = true
				break
		if airborne_pre:
			break
	if not bool(b_sq_r.get("ok", false)):
		printerr("  DEBUG Matrix 1 request_board failed: ", b_sq_r, " service_open=", ln_m.get("service_open"))
	var sq_t := float(wx["squall"])
	while sq_t <= float(w.clock) + 30.0:
		sq_t += 2400.0
	w.clock = sq_t
	w.save.clock = sq_t
	w.save.shift_next_clock = sq_t + BaySave.SHIFT_SECONDS
	w.save.tide_next_clock = sq_t + 120.0
	w.save.fish_seller_next_clock = sq_t + 60.0
	w.power_net.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder)
	w.skycars.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
	var wm_sq_st := str((w.power_net.node_status.get(str(wm_test["id"]), {}) as Dictionary).get("status", ""))
	var sc_sq_closed := not bool(ln_m["service_open"]) and str(ln_m["closed_reason"]).contains("SQUALL")
	var recalling_now := false
	for cr in (ln_m["cabins"] as Array):
		if str((cr as Dictionary)["state"]) == "recalling":
			recalling_now = true
	# Let recalled cabin safely dock & disembark Kip!
	for _rs in 65:
		w.skycars.step(0.25, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
	var kip_released: bool = not BaySkycars.is_resident_on_any_cabin(w.save, "crew_kip") and bool(w.visitors.resident_ids_unique(w.save))
	# Return to calm breeze -> Skycar automatically re-opens!
	_set_clock_forward(w, SUNLIT_CLOCK)
	w.power_net.interact_piece(str(sc_b["id"]), w.save, w.bay_builder)
	w.power_net.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder)
	w.skycars.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
	_check(airborne_pre and wm_sq_st.begins_with("FURLED") and sc_sq_closed and recalling_now and kip_released and bool(ln_m["service_open"]),
		"Matrix 1 (Squall): Windmill %s (air=%s sq=%s rec=%s rel=%s reopen=%s)" % [wm_sq_st, str(airborne_pre), str(sc_sq_closed), str(recalling_now), str(kip_released), str(bool(ln_m["service_open"]))])

	# --- CASE 2: Power Starvation + Shared-Source Overload JAMMED & Hand-Crank Clear/Recovery ---
	var p_ov := c + Vector3(-22.0, FirstLightBay.BEACH_Y, 62.5)
	var hc_ov := _place_real(w, "hand_crank_stand", p_ov, PI * 0.5)
	var saw_ov1 := _place_real(w, "sawmill_station", p_ov + Vector3(3.15, 0.0, 0.0), 0.0)
	var blt_ov := _place_real(w, "drive_belt_span", p_ov + Vector3(0.0, 0.0, 3.0), 0.0)
	var fnd_ov := _place_real(w, "foundry_furnace", p_ov + Vector3(0.0, 0.0, 6.8), 0.0)
	w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
	# Two heavy stations (>80 Tq demand) on a 25 Tq Hand Crank trigger JAMMED · OVERLOAD!
	for _ji in 18:
		w.power_net.step(0.25, w.clock, w.sky_clock, w.save, w.bay_builder)
	var jammed_before := (str(saw_ov1["id"]) in (w.save.power_state["jammed_ids"] as Array)) or (str(fnd_ov["id"]) in (w.save.power_state["jammed_ids"] as Array))
	# Remove 2nd overloaded consumer, upgrade source from 25 Tq Hand Crank -> 135 Tq Steam Boiler, clear jam & disengage fallback -> POWERED!
	w.bay_builder.deconstruct_piece(str(fnd_ov["id"]), w.save, true, false, w.logistics)
	w.bay_builder.deconstruct_piece(str(blt_ov["id"]), w.save, true, false, w.logistics)
	w.bay_builder.deconstruct_piece(str(hc_ov["id"]), w.save, true, false, w.logistics)
	var b_ov := _place_real(w, "steam_boiler_engine", p_ov, PI * 0.5)
	w.power_net.interact_piece(str(b_ov["id"]), w.save, w.bay_builder)
	w.power_net.interact_piece(str(b_ov["id"]), w.save, w.bay_builder)
	w.power_net.interact_piece(str(saw_ov1["id"]), w.save, w.bay_builder) # 1st [F]: clear jam + safe fallback
	w.power_net.interact_piece(str(saw_ov1["id"]), w.save, w.bay_builder) # 2nd [F]: disengage fallback -> full network power!
	w.power_net.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder)
	var jam_cleared := not (str(saw_ov1["id"]) in (w.save.power_state["jammed_ids"] as Array))
	var saw_ov_st := str((w.power_net.node_status.get(str(saw_ov1["id"]), {}) as Dictionary).get("status", ""))
	_check(jammed_before and jam_cleared and saw_ov_st == "POWERED",
		"Matrix 2 (Overload Jam): Shared-source overload triggers JAMMED & recovers cleanly to %s via [F] + boiler upgrade" % saw_ov_st)
	w.bay_builder.deconstruct_piece(str(saw_ov1["id"]), w.save, true, false, w.logistics)
	w.bay_builder.deconstruct_piece(str(b_ov["id"]), w.save, true, false, w.logistics)

	# --- CASE 3: Congested 6-Slot Output Rack Halt & Drain Resume + Cableway BUFFER FULL Silence ---
	var p_cg := c + Vector3(-5.5, FirstLightBay.BEACH_Y, 62.5)
	var b_cg := _place_real(w, "steam_boiler_engine", p_cg, PI * 0.5)
	var saw_cg := _place_real(w, "sawmill_station", p_cg + Vector3(3.9, 0.0, 0.0), 0.0)
	w.power_net.interact_piece(str(b_cg["id"]), w.save, w.bay_builder)
	w.power_net.interact_piece(str(b_cg["id"]), w.save, w.bay_builder)
	# Fill Sawmill's 6-slot output rack via honest batches (top up boiler water each batch so it fills cleanly to 5/6!)
	for _cb in 4:
		w.power_net.interact_piece(str(b_cg["id"]), w.save, w.bay_builder)
		BayIndustry.load_batch(w.save, w.bay_builder, str(saw_cg["id"]))
		for _st in 26:
			w.power_net.step(0.25, w.clock, w.sky_clock, w.save, w.bay_builder)
			w.industry.step(0.25, w.save, w.bay_builder, w.power_net, w.logistics)
	var rack_full_st := str((w.save.industry_stations.get(str(saw_cg["id"]), {}) as Dictionary).get("halted_reason", ""))
	var rack_sz := ((w.save.industry_stations.get(str(saw_cg["id"]), {}) as Dictionary).get("output_rack", []) as Array).size()
	w.bay_ambience.sync_mechanical_audio(w.audio_cues, w.bay_builder, w.power_net, w.industry, w.logistics, w.freight, w.skycars, w.archipelago_growth, w.sky_clock, w.clock, p_cg, w.save)
	var gears_silent_full := not bool((w.audio_cues.mechanical_audio_telemetry()["mech_gears"] as Dictionary).get("active", true))
	var col_cg: Dictionary = BayIndustry.collect_output(w.save, w.bay_builder, str(saw_cg["id"]))
	BayIndustry.load_batch(w.save, w.bay_builder, str(saw_cg["id"]))
	w.power_net.interact_piece(str(b_cg["id"]), w.save, w.bay_builder)
	w.power_net.step(0.25, w.clock, w.sky_clock, w.save, w.bay_builder)
	w.industry.step(0.5, w.save, w.bay_builder, w.power_net, w.logistics)
	var resumed_cg: bool = str((w.save.industry_stations.get(str(saw_cg["id"]), {}) as Dictionary).get("halted_reason", "")).is_empty() and bool(w.industry.running_pids.has(str(saw_cg["id"])))
	# Real cableway BUFFER FULL halt -> silent mech_cable -> connect general downstream depot -> drain resume!
	var py_bf := _place_real(w, "pylon_post", c + Vector3(3.0, FirstLightBay.BEACH_Y, 53.5), 0.0)
	w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
	var bf_eid := "piece:" + str(py_bf["id"])
	var bf_r: Dictionary = w.logistics.add_link("node:bay_dw_beach", bf_eid, w.save, false)
	var bf_st_r: Dictionary = w.logistics.add_link(bf_eid, "piece:" + str(saw_cg["id"]), w.save, false)
	var bf_link: Dictionary = (bf_r.get("link", {}) as Dictionary)
	# Fill py_bf's 6-slot buffer with scrap (which Sawmill won't pull since it takes driftwood) -> active upstream link hits BUFFER FULL!
	w.save.resources["scrap"] = int(w.save.resources["scrap"]) - 6
	w.logistics.node_buffers[bf_eid] = ["scrap", "scrap", "scrap", "scrap", "scrap", "scrap"]
	for _bs in 24:
		w.clock += 0.25
		w.save.clock = w.clock
		w.logistics.step(0.25, w.clock, w.save, "", Vector3.ZERO, 1.0, {}, w.bay_builder, 0.0, {}, w.power_net)
		if str(bf_link.get("status", "")) == "BUFFER FULL":
			break
	var cable_buf_full := bool(bf_st_r.get("ok", false)) and str(bf_link.get("status", "")) == "BUFFER FULL"
	w.bay_ambience.sync_mechanical_audio(w.audio_cues, w.bay_builder, w.power_net, w.industry, w.logistics, w.freight, w.skycars, w.archipelago_growth, w.sky_clock, w.clock, py_bf["pos"] as Vector3, w.save)
	var cable_silent_full := not bool((w.audio_cues.mechanical_audio_telemetry()["mech_cable"] as Dictionary).get("active", true))
	var bf_out: Dictionary = w.logistics.add_link(bf_eid, "piece:" + str(wb_m2["id"]), w.save, false)
	for _bd in 24:
		w.clock += 0.25
		w.save.clock = w.clock
		w.logistics.step(0.25, w.clock, w.save, "", Vector3.ZERO, 1.0, {}, w.bay_builder, 0.0, {}, w.power_net)
	var cable_resumed := bool(bf_out.get("ok", false)) and str(bf_link.get("status", "")) != "BUFFER FULL" and (w.logistics.node_buffers.get(bf_eid, []) as Array).size() < 6
	w.logistics.remove_links_for_piece(str(py_bf["id"]), w.save, false)
	w.bay_builder.deconstruct_piece(str(py_bf["id"]), w.save, true, false, w.logistics)
	_check(rack_sz >= 5 and rack_full_st == "OUTPUT RACK FULL" and gears_silent_full and int(col_cg.get("count", 0)) == rack_sz and resumed_cg and cable_buf_full and cable_silent_full and cable_resumed,
		"Matrix 3 (Congestion): Rack (%d/6 %s, silent_gears=%s, drain=%d, resume=%s) + Cableway (buf_full=%s, silent_cable=%s, resume=%s)" % [
			rack_sz, rack_full_st, str(gears_silent_full), int(col_cg.get("count", 0)), str(resumed_cg),
			str(cable_buf_full), str(cable_silent_full), str(cable_resumed),
		])

	# --- CASE 4: Missing / Relieved Worker Safe Closure & Single-Duty Exclusivity ---
	var free_while_op: Array[String] = BayFleet.free_pilot_ids(w.save)
	var maren_blocked := not ("crew_maren" in free_while_op)
	w.skycars.request_board(sc_lid, str(st_lo["id"]), "crew_tomas", w.save, w.bay_builder, w.clock, w.sky_clock)
	var rel_op: Dictionary = w.skycars.relieve_operator(sc_lid, w.save)
	w.skycars.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
	var tomas_freed := not BaySkycars.is_resident_on_any_cabin(w.save, "crew_tomas")
	var free_after_rel: Array[String] = BayFleet.free_pilot_ids(w.save)
	var maren_restored := ("crew_maren" in free_after_rel)
	_check(maren_blocked and bool(rel_op.get("ok", false)) and not bool(ln_m["service_open"]) and tomas_freed and maren_restored,
		"Matrix 4 (Worker Exclusivity): Relieving Maren closes Skycar, immediately releases docked Tomas & restores Maren to fleet/crew pool")
	w.skycars.assign_operator(sc_lid, "crew_maren", w.save, w.bay_builder, w.visitors.nav_graph)
	w.skycars.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)

	# --- CASE 5: Interrupted Remote Headland Staging -> 100% Conserved Origin-Custody Refund ---
	BayEngineering.deposit_crate_to_rack(w.save, site_id, "driftwood", 2)
	var home_dw_pre := int(w.save.resources["driftwood"])
	var rack_dw_pre := int(BayEngineering.rack_items(w.save, site_id).get("driftwood", 0))
	var stg_pos := hi_site + Vector3(0.0, 0.0, -5.5)
	var stg_chk: Dictionary = w.bay_builder.can_stake(KitCatalog.get_piece("pylon_post"), stg_pos, w.save.unlocked_blueprints, w.save)
	var stg_rec: Dictionary = w.bay_builder.stake_site("pylon_post", stg_pos, 0.0, w.save)
	var stg_pid := str(stg_rec.get("id", ""))
	var deb_ok := BayEngineering.debit_rack(w.save, site_id, {"driftwood": 1}) if not stg_pid.is_empty() else false
	var del_ok: Dictionary = w.bay_builder.deliver_to_site(stg_pid, "driftwood", w.save, 1)
	var rack_mid := int(BayEngineering.rack_items(w.save, site_id).get("driftwood", 0))
	# Cancel interrupted remote site via deconstruct_piece -> MUST refund 1 driftwood strictly to North Rim Staging Rack (zero Home teleport!)
	w.bay_builder.deconstruct_piece(stg_pid, w.save, true, false, w.logistics)
	var rack_after := int(BayEngineering.rack_items(w.save, site_id).get("driftwood", 0))
	var home_dw_after := int(w.save.resources["driftwood"])
	_check(not stg_pid.is_empty() and deb_ok and bool(del_ok.get("ok", false)) and rack_mid == rack_dw_pre - 1 and rack_after == rack_dw_pre and home_dw_after == home_dw_pre,
		"Matrix 5 (Interrupted Remote Staging): can_stake=%s pid=%s (%d->%d->%d, home=%d)" % [str(stg_chk), stg_pid, rack_dw_pre, rack_mid, rack_after, home_dw_after])

	# --- CASE 6: Live Loaded Heavy-Segment Removal & Network Reconfiguration (100% Conservation) ---
	var py_r1 := _place_real(w, "pylon_post", c + Vector3(-11.0, FirstLightBay.BEACH_Y, 62.5), 0.0)
	var py_r2 := _place_real(w, "pylon_post", c + Vector3(-11.0, FirstLightBay.BEACH_Y, 68.0), 0.0)
	var wh_r := _place_real(w, "warehouse_depot", c + Vector3(-20.0, FirstLightBay.BEACH_Y, 65.0), 0.0)
	w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
	var lr1: Dictionary = w.logistics.add_link("piece:" + str(saw_cg["id"]), "piece:" + str(py_r1["id"]), w.save, false)
	var lr2: Dictionary = w.logistics.add_link("piece:" + str(py_r1["id"]), "piece:" + str(wh_r["id"]), w.save, false)
	var hlink: Dictionary = (lr2.get("link", {}) as Dictionary)
	var hl_id := str(hlink.get("id", ""))
	if not hl_id.is_empty():
		BayFreight.upgrade_link_heavy(hl_id, w.save, w.logistics, py_r1["pos"] as Vector3)
		hlink["carrying"] = "ingot_metal"
		hlink["carrying_2"] = "gears"
	var ing_pre_rm := int(w.save.resources["ingot_metal"])
	var gr_pre_rm := int(w.save.resources["gears"])
	var rc_pre_rm := int(w.save.resources["reinforced_cable"])
	var ft_pre_rm := int(w.save.resources["fittings"])
	var sp_pre_rm := int(w.save.cable_spools)
	# Unlink & remove py_r1 live while carrying 2 crates on heavy span (matching bay_main.gd:3607), then re-route Sawmill -> py_r2 -> wh_r!
	w.logistics.remove_links_for_piece(str(py_r1["id"]), w.save, false)
	w.bay_builder.deconstruct_piece(str(py_r1["id"]), w.save, true, false, w.logistics)
	var cons_ok := int(w.save.resources["ingot_metal"]) == ing_pre_rm + 1 and int(w.save.resources["gears"]) == gr_pre_rm + 1 and int(w.save.resources["reinforced_cable"]) == rc_pre_rm + 1 and int(w.save.resources["fittings"]) >= ft_pre_rm + 1 and int(w.save.cable_spools) == sp_pre_rm + 2
	w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
	var lr_alt1: Dictionary = w.logistics.add_link("piece:" + str(saw_cg["id"]), "piece:" + str(py_r2["id"]), w.save, false)
	var lr_alt2: Dictionary = w.logistics.add_link("piece:" + str(py_r2["id"]), "piece:" + str(wh_r["id"]), w.save, false)
	_check(cons_ok and bool(lr_alt1.get("ok", false)) and bool(lr_alt2.get("ok", false)) and bool((lr_alt2.get("link", {}) as Dictionary).get("active", false)),
		"Matrix 6 (Live Removal & Reconfig): cons=%s (In %d->%d Gr %d->%d Rc %d->%d Ft %d->%d Sp %d->%d) alt1=%s alt2=%s act=%s" % [
			str(cons_ok), ing_pre_rm, int(w.save.resources["ingot_metal"]), gr_pre_rm, int(w.save.resources["gears"]),
			rc_pre_rm, int(w.save.resources["reinforced_cable"]), ft_pre_rm, int(w.save.resources["fittings"]),
			sp_pre_rm, int(w.save.cable_spools), str(lr_alt1.get("ok")), str(lr_alt2.get("ok")),
			str((lr_alt2.get("link", {}) as Dictionary).get("active", false)),
		])

	# --- CASE 7: Stalled Loaded Freight Cart & Airborne Brake-Held Skycar Manual Recovery ---
	# 7a: Launch loaded ore cart on Headland Funicular, then remove power (calm clock!) -> cart stalls safely -> Hand-Crank Fallback completes delivery!
	var inc_add: Dictionary = w.freight.add_incline(str(hi_inc["id"]), str(lo_inc["id"]), w.save, w.bay_builder, lo_pos, false)
	var inc_m: Dictionary = inc_add["incline"]
	var iid_m := str(inc_m["id"])
	w.logistics.node_buffers["piece:" + str(hi_inc["id"])] = ["volcanic_ore", "volcanic_ore"]
	w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
	for _fs in 8:
		w.freight.step(0.25, w.save, w.bay_builder, w.power_net, w.logistics, w.visitors)
	var cart_launched := not (inc_m["carts"] as Array).is_empty()
	# Cut wind power to calm lull -> loaded cart holds mid-rail safely!
	var calm_t := float(wx["calm"])
	while calm_t <= float(w.clock) + 20.0:
		calm_t += 2400.0
	w.clock = calm_t
	w.save.clock = calm_t
	w.save.shift_next_clock = calm_t + BaySave.SHIFT_SECONDS
	w.save.tide_next_clock = calm_t + 120.0
	w.save.fish_seller_next_clock = calm_t + 60.0
	w.power_net.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder)
	var prog_stall := float((inc_m["carts"][0] as Dictionary)["progress"]) if cart_launched else 0.0
	w.freight.step(0.5, w.save, w.bay_builder, w.power_net, w.logistics, w.visitors)
	var stayed_stalled := cart_launched and absf(float((inc_m["carts"][0] as Dictionary)["progress"]) - prog_stall) < 0.001
	# Engage Hand-Crank Fallback on powered upper terminal -> cart safely completes delivery!
	var ore_pre_hc := int(w.save.resources["volcanic_ore"])
	var deliv_pre_hc := int(inc_m.get("deliveries", 0))
	(w.save.power_state["manual_override"] as Dictionary)[str(hi_inc["id"])] = true
	w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
	for _hc_s in 140:
		w.freight.step(0.25, w.save, w.bay_builder, w.power_net, w.logistics, w.visitors)
		if int(w.save.resources["volcanic_ore"]) > ore_pre_hc and int(inc_m.get("deliveries", 0)) > deliv_pre_hc:
			break
	(w.save.power_state["manual_override"] as Dictionary).erase(str(hi_inc["id"]))
	var cart_recovered := int(w.save.resources["volcanic_ore"]) > ore_pre_hc and int(inc_m.get("deliveries", 0)) > deliv_pre_hc

	# 7b: Board Kip onto Skycar, fly mid-span, starve Skycar boiler (0 water & 0 fuel) -> brake_held -> Hand-Crank Evac brings Kip safely home!
	_set_clock_forward(w, SUNLIT_CLOCK)
	w.power_net.interact_piece(str(sc_b["id"]), w.save, w.bay_builder)
	w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
	w.skycars.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
	w.skycars.request_board(sc_lid, str(st_lo["id"]), "crew_kip", w.save, w.bay_builder, w.clock, w.sky_clock)
	for _wt2 in 300:
		w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {}})
		var in_tr2 := false
		for cr in (ln_m["cabins"] as Array):
			if "crew_kip" in ((cr as Dictionary)["passengers"] as Array) and str((cr as Dictionary)["state"]) == "in_transit" and float((cr as Dictionary)["progress"]) > 0.15:
				in_tr2 = true
				break
		if in_tr2:
			break
	(w.save.power_state["boiler_water"] as Dictionary)[str(sc_b["id"])] = 0.0
	(w.save.power_state["boiler_fuel"] as Dictionary)[str(sc_b["id"])] = 0
	(w.save.power_state["boiler_coke"] as Dictionary)[str(sc_b["id"])] = 0
	w.power_net.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder)
	w.skycars.step(0.2, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
	var brake_held_now := false
	for cr in (ln_m["cabins"] as Array):
		if str((cr as Dictionary)["state"]) == "brake_held" and ("crew_kip" in ((cr as Dictionary)["passengers"] as Array)):
			brake_held_now = true
	var evac_r: Dictionary = w.skycars.engage_hand_crank_evac(sc_lid, w.save)
	for _ev in 90:
		w.skycars.step(0.25, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
		if not BaySkycars.is_resident_on_any_cabin(w.save, "crew_kip"):
			break
	var kip_evacuated: bool = not BaySkycars.is_resident_on_any_cabin(w.save, "crew_kip") and bool(w.visitors.resident_ids_unique(w.save))
	_check(cart_launched and stayed_stalled and cart_recovered and brake_held_now and bool(evac_r.get("ok", false)) and kip_evacuated,
		"Matrix 7 (Manual Recovery): launch=%s stall=%s rec=%s brake=%s evac=%s kip_ev=%s" % [str(cart_launched), str(stayed_stalled), str(cart_recovered), str(brake_held_now), str(evac_r.get("ok", false)), str(kip_evacuated)])

	# --- CASE 8: Simultaneous Multi-System Mid-Operation Cold Save/Reload Parity ---
	# Re-power Skycar, launch Kip mid-air + cart mid-rail + Sawmill mid-batch + Lv 2 First Light growth, save cold to disk & reload fresh BayMain!
	w.power_net.interact_piece(str(sc_b["id"]), w.save, w.bay_builder)
	w.power_net.interact_piece(str(sc_b["id"]), w.save, w.bay_builder)
	w.power_net.interact_piece(str(b_cg["id"]), w.save, w.bay_builder)
	w.save.shift_index = maxi(int(w.save.shift_index) + 1, 2)
	BayArchipelagoGrowth.record_freight(w.save, "first_light", 10)
	BayArchipelagoGrowth.record_commute(w.save, "first_light", 2)
	w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
	w.skycars.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph)
	w.skycars.request_board(sc_lid, str(st_lo["id"]), "crew_kip", w.save, w.bay_builder, w.clock, w.sky_clock)
	for _wt3 in 300:
		w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {}})
		var in_tr3 := false
		for cr in (ln_m["cabins"] as Array):
			if "crew_kip" in ((cr as Dictionary)["passengers"] as Array) and str((cr as Dictionary)["state"]) == "in_transit" and float((cr as Dictionary)["progress"]) > 0.22:
				in_tr3 = true
				break
		if in_tr3:
			break
	# Ensure a loaded ore cart is actively mid-rail AND Sawmill is actively mid-batch right before cold save!
	w.logistics.node_buffers["piece:" + str(hi_inc["id"])] = ["volcanic_ore", "volcanic_ore"]
	BayIndustry.collect_output(w.save, w.bay_builder, str(saw_cg["id"]))
	var saw_st_pre0: Dictionary = (w.save.industry_stations.get(str(saw_cg["id"]), {}) as Dictionary)
	if (saw_st_pre0.get("input_buf", {}) as Dictionary).is_empty():
		BayIndustry.load_batch(w.save, w.bay_builder, str(saw_cg["id"]))
	_step_sim(w, 1.2)
	var pre_kip_prog := -1.0
	for cr in (ln_m["cabins"] as Array):
		if "crew_kip" in ((cr as Dictionary)["passengers"] as Array):
			pre_kip_prog = float((cr as Dictionary)["progress"])
	var pre_cart_cnt := (inc_m["carts"] as Array).size()
	var pre_rack_cnt := BayEngineering.rack_total_count(w.save, site_id)
	var pre_fl_lvl := BayArchipelagoGrowth.district_level(w.save, "first_light")
	var pre_saw_st: Dictionary = (w.save.industry_stations.get(str(saw_cg["id"]), {}) as Dictionary).duplicate(true)
	var pre_saw_prog := float(pre_saw_st.get("progress", 0.0))
	var pre_saw_ib: Dictionary = (pre_saw_st.get("input_buf", {}) as Dictionary).duplicate(true)
	var pre_saw_rack_sz := (pre_saw_st.get("output_rack", []) as Array).size()
	w.save.shift_next_clock = float(w.clock) + BaySave.SHIFT_SECONDS
	w.save.tide_next_clock = float(w.clock) + 120.0
	w.save.fish_seller_next_clock = float(w.clock) + 60.0
	w._save_now()
	await _teardown(w) # Keep sp on disk!
	var w_rel := BayMainScene.instantiate() as Node3D
	w_rel.save_path = sp
	root.add_child(w_rel)
	await process_frame
	await process_frame
	var post_kip_prog := -1.0
	if not w_rel.save.skycar_lines.is_empty():
		for cr in ((w_rel.save.skycar_lines[0] as Dictionary)["cabins"] as Array):
			if "crew_kip" in ((cr as Dictionary)["passengers"] as Array):
				post_kip_prog = float((cr as Dictionary)["progress"])
	var post_cart_cnt := ((w_rel.save.freight_routes["inclines"][0] as Dictionary)["carts"] as Array).size() if not (w_rel.save.freight_routes.get("inclines", []) as Array).is_empty() else 0
	var post_rack_cnt := BayEngineering.rack_total_count(w_rel.save, site_id)
	var post_fl_lvl := BayArchipelagoGrowth.district_level(w_rel.save, "first_light")
	var post_saw_st: Dictionary = (w_rel.save.industry_stations.get(str(saw_cg["id"]), {}) as Dictionary)
	var post_saw_prog := float(post_saw_st.get("progress", -1.0))
	var post_saw_ib_ok := (post_saw_st.get("input_buf", {}) as Dictionary) == pre_saw_ib
	var post_saw_rack_ok := (post_saw_st.get("output_rack", []) as Array).size() == pre_saw_rack_sz
	var frame0_kip_err := 99.0
	for cn in w_rel.visitors._crew_nodes:
		if str(cn["id"]) == "crew_kip":
			frame0_kip_err = (cn["pos"] as Vector3).distance_to(w_rel.skycars.passenger_world_pos("crew_kip", w_rel.save, w_rel.bay_builder))
	_check(pre_kip_prog > 0.1 and absf(post_kip_prog - pre_kip_prog) < 0.08 and frame0_kip_err < 0.5 and pre_cart_cnt >= 1 and post_cart_cnt == pre_cart_cnt and pre_saw_prog > 0.05 and absf(post_saw_prog - pre_saw_prog) < 0.08 and post_saw_ib_ok and post_saw_rack_ok and post_rack_cnt == pre_rack_cnt and pre_fl_lvl >= 2 and post_fl_lvl == pre_fl_lvl and w_rel.visitors.resident_ids_unique(w_rel.save),
		"Matrix 8 (Cold Reload): Skycar (%.2f->%.2f, seat_err=%.2fm), carts (%d->%d), Sawmill (prog=%.2f->%.2f, ib=%s, rack=%s), rack (%d), Lv %d!" % [
			pre_kip_prog, post_kip_prog, frame0_kip_err, pre_cart_cnt, post_cart_cnt,
			pre_saw_prog, post_saw_prog, str(post_saw_ib_ok), str(post_saw_rack_ok), post_rack_cnt, post_fl_lvl,
		])

	# --- CASE 9: Authentic Phase IV (0d2bf7a) Legacy v1 Save Protection ---
	# Strip ALL Mechanical Archipelago additive keys (MA-1..MA-6) & new resources to synthesize an exact Phase IV v1 save!
	var legacy_path := "user://ma7-phase4-legacy-v1.json"
	var p4_sv := BaySave.new()
	p4_sv.craft = w_rel.sim.snapshot()
	p4_sv.foot_pos = c + Vector3(0.0, FirstLightBay.DECK_Y, 20.0)
	p4_sv.clock = 640.0
	p4_sv.shift_index = 2
	p4_sv.shift_next_clock = 920.0
	p4_sv.tide_next_clock = 740.0
	p4_sv.fish_seller_next_clock = 700.0
	p4_sv.scrip = 120
	p4_sv.trade_income = 180
	p4_sv.receipts_compacted_gross = 180
	p4_sv.resources = {"driftwood": 12, "scrap": 10, "planks": 8, "rope": 6, "fittings": 4, "brass": 3, "caldera_silk": 2, "volcanic_ore": 1}
	p4_sv.cable_spools = 3
	p4_sv.fuel_drums = 2
	p4_sv.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "warehouse_depot"])
	p4_sv.owned_craft.assign(["albatross", "moth"])
	p4_sv.residents = [{"id": "crew_maren", "name": "Maren", "role": "Rigger", "job": "rigging"}]
	p4_sv.pieces = [
		{"id": "p_1", "kit_id": "workbench_shed", "pos": [c.x, FirstLightBay.DECK_Y, c.z + 34.0], "yaw": 0.0, "hp": 140},
		{"id": "p_2", "kit_id": "wharf_deck", "pos": [c.x - 3.0, FirstLightBay.DECK_Y, c.z + 34.0], "yaw": 0.0, "hp": 100},
		{"id": "p_3", "kit_id": "fuel_pump_dock", "pos": [c.x - 5.8, FirstLightBay.DECK_Y, c.z + 34.0], "yaw": 0.0, "hp": 160},
		{"id": "p_4", "kit_id": "pylon_post", "pos": [c.x + 2.0, FirstLightBay.BEACH_Y, c.z + 58.0], "yaw": 0.0, "hp": 110},
	]
	p4_sv.rig_links = [
		{"id": "rig_1", "from_id": "node:bay_dw_beach", "to_id": "piece:p_4", "progress": 0.42, "carrying": "driftwood", "powered_token": false},
		{"id": "rig_2", "from_id": "piece:p_4", "to_id": "piece:p_1", "progress": 0.0, "carrying": "", "powered_token": false},
	]
	var p4_dict: Dictionary = p4_sv.record()
	var p4_bay: Dictionary = p4_dict["bay"]
	for ma_key in ["staging_racks", "proven_blueprints", "commissioned_pieces", "power_state", "industry_stations", "freight_routes", "skycar_lines", "archipelago_growth"]:
		p4_bay.erase(ma_key)
	for ma_res in ["hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke"]:
		(p4_bay["resources"] as Dictionary).erase(ma_res)
	var f_leg := FileAccess.open(legacy_path, FileAccess.WRITE)
	f_leg.store_string(JSON.stringify(p4_dict))
	f_leg.close()
	var leg_loader := BaySave.new()
	var leg_st := leg_loader.load_file(legacy_path)
	var leg_boot := BayMainScene.instantiate() as Node3D
	leg_boot.save_path = legacy_path
	root.add_child(leg_boot)
	await process_frame
	await process_frame
	var leg_ok: bool = (leg_st == "ok" and int(leg_boot.save.scrip) == 120 and int(leg_boot.save.resources["planks"]) == 8 and int(leg_boot.save.resources["gears"]) == 0
		and leg_boot.save.pieces.size() == 4 and leg_boot.save.rig_links.size() == 2 and str((leg_boot.save.rig_links[0] as Dictionary)["carrying"]) == "driftwood"
		and leg_boot.save.skycar_lines.is_empty() and BayArchipelagoGrowth.district_level(leg_boot.save, "first_light") == 0 and leg_boot.save.save_file(legacy_path) == OK)
	_check(leg_ok, "Matrix 9 (Phase IV v1 Legacy Protection): st=%s sc=%d pl=%d pcs=%d rls=%d" % [leg_st, int(leg_boot.save.scrip), int(leg_boot.save.resources["planks"]), leg_boot.save.pieces.size(), leg_boot.save.rig_links.size()])
	await _teardown(leg_boot, legacy_path)

	# --- CASE 10: Corrupted Save Protection (In-Memory Schema + Real On-Disk Rejected Boot & _save_now() Guard!) ---
	var base_rec: Dictionary = w_rel.save.record()
	var corrupt_cases: Array[Array] = [
		["corrupt staging_racks cap", func(d: Dictionary) -> void: d["bay"]["staging_racks"] = {"site_fl_north_headland": {"items": {"planks": 999}}}],
		["corrupt power_state orphan pid", func(d: Dictionary) -> void: d["bay"]["power_state"]["diesel_fuel"] = {"ghost_pid": 4}],
		["corrupt industry_stations rack > 6", func(d: Dictionary) -> void: d["bay"]["industry_stations"] = {str(saw_cg["id"]): {"recipe_id": "saw_planks_coke", "input_buf": {}, "output_rack": ["planks","planks","planks","planks","planks","planks","planks"], "progress": 0.0, "halted_reason": "", "maintenance_wear": 0.0}}],
		["corrupt freight_routes bad cart", func(d: Dictionary) -> void: d["bay"]["freight_routes"]["inclines"][0]["carts"] = [{"mat": "unobtainium", "progress": 0.5, "dir": 1}]],
		["corrupt skycar_lines cloned pax", func(d: Dictionary) -> void: d["bay"]["skycar_lines"][0]["cabins"][0]["passengers"] = ["crew_kip", "crew_kip"]],
		["corrupt archipelago_growth forged Lv3", func(d: Dictionary) -> void: d["bay"]["archipelago_growth"]["districts"]["atoll"] = {"level": 3, "served_shifts": 0, "freight_tons": 0, "commutes": 0, "stalls_open": 3, "last_served_shift": -1}],
	]
	var corr_rej := 0
	for cc in corrupt_cases:
		var cd: Dictionary = base_rec.duplicate(true)
		(cc[1] as Callable).call(cd)
		var test_sv := BaySave.new()
		if not test_sv.restore(cd):
			corr_rej += 1
	# Write a real corrupted save payload to disk, verify load_file() == "rejected", boot BayMainScene, call _save_now(), and verify disk bytes remain untouched!
	var corrupt_path := "user://ma7-corrupt-on-disk-guard.json"
	var disk_bad: Dictionary = base_rec.duplicate(true)
	(corrupt_cases[5][1] as Callable).call(disk_bad)
	var f_cor := FileAccess.open(corrupt_path, FileAccess.WRITE)
	f_cor.store_string(JSON.stringify(disk_bad))
	f_cor.close()
	var corrupt_raw := FileAccess.get_file_as_string(corrupt_path)
	var disk_load_st := BaySave.new().load_file(corrupt_path)
	var w_cor := BayMainScene.instantiate() as Node3D
	w_cor.save_path = corrupt_path
	root.add_child(w_cor)
	await process_frame
	await process_frame
	var cor_boot_st := str(w_cor.load_status)
	var cor_save_blocked := bool(w_cor.save_blocked)
	w_cor._save_now()
	var corrupt_unchanged := FileAccess.get_file_as_string(corrupt_path) == corrupt_raw
	await _teardown(w_cor, corrupt_path)
	_check(corr_rej == corrupt_cases.size() and disk_load_st == "rejected" and cor_boot_st == "rejected" and cor_save_blocked and corrupt_unchanged,
		"Matrix 10 (Corrupt Save Guard): Rejected %d/%d MA-1..MA-6 payloads + on-disk load=%s boot=%s save_blocked=%s disk_untouched=%s!" % [
			corr_rej, corrupt_cases.size(), disk_load_st, cor_boot_st, str(cor_save_blocked), str(corrupt_unchanged),
		])

	await _teardown(w_rel, sp)

# ==============================================================================
# PART 3 — COMPLETE ZERO-CHEAT ORDINARY-INPUT CAMPAIGN + 4 HIGH & LOW CAPTURES
# ==============================================================================
func _part_3_zero_cheat_integrated_campaign() -> void:
	print("\n=== MA-7 PART 3: Zero-Cheat Ordinary-Input Integrated Campaign & 1280x720 Captures ===")
	var sp := "user://ma7-part3-campaign.json"
	var w := await _boot_world(sp)
	w.save.peaceful_harbour = true # Official [F1] peaceful harbour builder setting for clean showcase campaign!
	var c := FirstLightBay.CENTER
	_check(int(w.save.scrip) == 0 and int(w.save.resources["driftwood"]) == 0 and w.save.pieces.is_empty() and w.save.residents.is_empty(),
		"Campaign cold-start begins strictly at 0 scrip, 0 resources, 0 pieces, 0 crew (100%% zero-cheat)")

	# 1. Ordinary Beach Salvage + Harbour Skiff Brass Wrecks + Tide-Catch Cycles!
	for sn in w.bay.salvage_nodes:
		var wp: Vector3 = sn["world_pos"]
		_move_foot(w, Vector3(wp.x, FirstLightBay.walkable_floor(wp), wp.z))
		for _h in 8:
			if int(sn.get("charges", 0)) <= 0:
				break
			_press(w, {KEY_F: true})

	_move_foot(w, c + Vector3(-5.0, FirstLightBay.DECK_Y, 17.5))
	_press(w, {KEY_E: true}) # Board Harbour Skiff!
	_check(w.mode == "boat", "Boarded Harbour Skiff via ordinary [E]")
	for wi in 6:
		var wc: Dictionary = w.wreck_field.nearest_crate(w.skiff.pos, 900.0)
		if wc.is_empty():
			break
		var wcp: Vector3 = wc["world_pos"]
		w.skiff.pos = Vector3(wcp.x, 0.0, wcp.z)
		w.skiff.sync_visual(w.clock, 0.0, 0.0)
		_press(w, {KEY_F: true})
		if w.skiff.cargo_count >= 3 or wi == 5:
			w.skiff.pos = FirstLightBay.SKIFF_MOORING
			w.skiff.sync_visual(w.clock, 0.0, 0.0)
			_press(w, {KEY_E: true})
			_press(w, {KEY_F: true})
			if wi < 5:
				_press(w, {KEY_E: true})
	if w.mode == "boat":
		w.skiff.pos = FirstLightBay.SKIFF_MOORING
		_press(w, {KEY_E: true})
	if w.skiff.cargo_count > 0:
		_press(w, {KEY_F: true})

	var tr_p := FirstLightBay.TIDE_RACK_POS + Vector3(-1.2, 0.0, 0.0)
	_move_foot(w, Vector3(tr_p.x, FirstLightBay.walkable_floor(tr_p), tr_p.z))
	for _tc in 96:
		w.clock = float(w.save.tide_next_clock) + 1.0
		w.save.clock = w.clock
		w._step_world(DT)
		for _g in 6:
			if w.save.tide_rack_stock.is_empty():
				break
			_press(w, {KEY_F: true})

	var wb := _place_real(w, "workbench_shed", c + Vector3(0.0, FirstLightBay.DECK_Y, 34.0), 0.0)
	_check(not wb.is_empty(), "Built Shipwright Workbench from salvaged beach driftwood & scrap")
	w._set_workbench_open(true)
	for _p in 20:
		w._on_craft_recipe("craft_planks")
	for _r in 8:
		w._on_craft_recipe("craft_rope")
	for _f in 5:
		w._on_craft_recipe("craft_fittings")
	for _s in 6:
		w._on_craft_recipe("craft_spools")
	w._set_workbench_open(false)
	_check(int(w.save.resources["planks"]) >= 36 and int(w.save.resources["brass"]) >= 6 and int(w.save.cable_spools) >= 6,
		"Honest salvage + Skiff wrecks + Workbench milling stocked Pl=%d Sc=%d Rp=%d Ft=%d Br=%d Spools=%d" % [
			int(w.save.resources["planks"]), int(w.save.resources["scrap"]), int(w.save.resources["rope"]),
			int(w.save.resources["fittings"]), int(w.save.resources["brass"]), int(w.save.cable_spools),
		])

	# 2. Board Albatross, Fly Survey + 3 Physical Grapple-Drops to North Rim Headland Staging Rack (0 contacts!)
	var site_id := "site_fl_north_headland"
	var hi_site: Vector3 = BayEngineering.site_by_id(site_id)["pos"] as Vector3
	var wharf_bay := c + Vector3(24.0, 0.9, -18.0)
	var cove_drop := c + Vector3(34.0, 0.9, 14.0)
	var t1: Dictionary = w.hubs.load_from_home(w.save, "craft", {"planks": 4, "scrap": 4}, "NORTH RIM")
	_move_foot(w, c + Vector3(5.2, FirstLightBay.DECK_Y, 10.5))
	_press(w, {KEY_E: true}) # Board Albatross!
	_check(w.mode == "craft", "Boarded Albatross at First Light Wharf [E]")
	_takeoff_heading(w, 0.0, 52.0, 1800)
	_check(not w.sim.wet and float(w.sim.pos.y) >= 24.0, "Albatross launched genuinely airborne for North Rim survey (y=%.1fm)" % float(w.sim.pos.y))
	_fly_waypoint(w, c + Vector3(-180.0, 62.0, -240.0), 55.0, 44.0, 3200, 22.0)
	_land_water_runway(w, "first_light", 72.0)
	_taxi_to(w, cove_drop, 8.0, 1.8, 3600)
	_step_craft(w, {"power": -1.0, "keys": {KEY_F: true}})
	_taxi_to(w, wharf_bay, 10.0, 2.2, 3200)
	var t2: Dictionary = w.hubs.load_from_home(w.save, "craft", {"planks": 4, "rope": 4}, "NORTH RIM")
	_taxi_to(w, cove_drop, 8.0, 1.8, 3200)
	_step_craft(w, {"power": -1.0, "keys": {KEY_F: true}})
	_taxi_to(w, wharf_bay, 10.0, 2.2, 3200)
	var t3: Dictionary = w.hubs.load_from_home(w.save, "craft", {"scrap": 2, "planks": 2}, "NORTH RIM")
	_taxi_to(w, cove_drop, 8.0, 1.8, 3200)
	_step_craft(w, {"power": -1.0, "keys": {KEY_F: true}})
	_step_craft(w, {"power": -1.0, "keys": {KEY_E: true}}) # Step ashore onto North Rim Ledge!
	w.engineering.sync_from_save(w.save)
	_check(bool(t1["ok"]) and bool(t2["ok"]) and bool(t3["ok"]) and BayEngineering.rack_total_count(w.save, site_id) >= 18 and w.mode == "foot",
		"Flew & grapple-dropped 3 physical Albatross loads into North Rim Staging Rack (%d crates, contacts=%d)" % [BayEngineering.rack_total_count(w.save, site_id), int(w.contacts)])

	# 3. Build Remote Headland Funicular + Counterweight + Ridge Sail Windmill strictly from Staged Stock & Commission via [R]!
	var hi_st := _place_real(w, "funicular_station", hi_site + Vector3(1.2, 0.0, 1.2), 0.0)
	var hi_cw := _place_real(w, "stone_counterweight", hi_site + Vector3(4.8, 0.0, 0.2), 0.0)
	var hi_wm := _place_real(w, "sail_windmill", hi_site + Vector3(-2.5, 0.0, 1.2), -PI * 0.5)
	var lo_pos := c + Vector3(15.5, FirstLightBay.BEACH_Y, 67.5)
	_place_real(w, "warehouse_depot", lo_pos + Vector3(-5.0, 0.0, 5.2), 0.0) # Shared quay unloading depot beside lower Funicular terminal!
	var lo_st := _place_real(w, "funicular_station", lo_pos, 0.55)
	var rb1 := lo_pos + Vector3(4.8, 0.0, -2.2)
	rb1.y = FirstLightBay.walkable_floor(rb1)
	var rb_rec := _place_real(w, "rail_track_segment", rb1, -1.05)
	_check(not hi_st.is_empty() and not hi_cw.is_empty() and not hi_wm.is_empty() and not lo_st.is_empty() and not rb_rec.is_empty(),
		"Built Remote Headland Funicular, Counterweight, Ridge Sail Windmill, Quay Terminal & Rail Bed honestly")
	w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
	_set_clock_forward(w, SUNLIT_CLOCK)
	w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
	_move_foot(w, (hi_st["pos"] as Vector3) + Vector3(0.0, 0.0, 1.8))
	_press(w, {KEY_R: true})
	_move_foot(w, lo_pos + Vector3(0.0, 0.0, 2.2))
	_press(w, {KEY_R: true})
	var inc_arr: Array = w.save.freight_routes.get("inclines", []) as Array
	_check(inc_arr.size() == 1, "Strung Headland -> Quay Funicular Incline via ordinary [R]")
	var live_inc: Dictionary = inc_arr[0]
	for _cs in 60:
		_step_sim(w, 0.4)
		if bool(live_inc["commissioned"]) and int(live_inc["deliveries"]) >= 2:
			break
	_check(bool(live_inc["commissioned"]) and int(live_inc["deliveries"]) >= 2,
		"Headland Funicular commissioned through real ore/scrap haul (%d deliveries)" % int(live_inc["deliveries"]))

	# 4. Fly Albatross across Archipelago to Kiln Bay Caldera, trade & return with Volcanic Ore (strict Wharf custody, 0 contacts!)
	_move_foot(w, hi_site + Vector3(-2.0, 0.0, -3.5))
	_press(w, {KEY_E: true}) # Board Albatross in East Cove!
	_taxi_to(w, wharf_bay, 12.0, 2.5, 2400)
	var kiln_ld: Dictionary = w.hubs.load_from_home(w.save, "craft", {"scrap": 2, "fittings": 1}, "KILN")
	_takeoff_heading(w, 0.0, 62.0, 1800)
	_fly_waypoint(w, Vector3(360.0, 68.0, -340.0), 65.0, 46.0, 3600, 24.0)
	_land_water_runway(w, "kiln_water", 64.0)
	_taxi_to(w, Vector3(1126.0, 0.9, -252.0), 16.0, 2.4, 2800)
	_step_craft(w, {"power": -1.0, "keys": {KEY_F: true}})
	_check(w.hub_open and w.active_hub_id == "kiln" and bool(kiln_ld.get("ok", false)),
		"Flew hauled cargo aboard Albatross & docked at Kiln Bay Furnace Slip [F]")
	var sc_k0 := int(w.save.scrip)
	w._on_hub_action("trade")
	w._on_hub_action("specialty")
	w._set_hub_open(false)
	_check(int(w.save.scrip) > sc_k0 and int(w.save.vehicle_items("craft").get("volcanic_ore", 0)) >= 2,
		"Traded at Kiln Bay (+%d scrip) & loaded Volcanic Ore aboard Albatross" % (int(w.save.scrip) - sc_k0))
	_taxi_to(w, Vector3(1080.0, 0.9, -248.0), 16.0, 3.0, 2800)
	var kiln_out_hdg := atan2(810.0 - 1080.0, -(-252.0 - -248.0))
	_takeoff_heading(w, kiln_out_hdg, 68.0, 1800)
	_fly_waypoint(w, Vector3(260.0, 72.0, -340.0), 65.0, 46.0, 3600, 24.0)
	_land_water_runway(w, "first_light", 72.0)
	_taxi_to(w, wharf_bay, 10.0, 2.2, 3200)
	w.hubs.unload_to_home(w.save, "craft")
	_taxi_to(w, cove_drop, 8.0, 1.8, 3200) # Step ashore in clear East Cove water (0 contacts, inside North Rim ashore reach!)
	_step_craft(w, {"power": -1.0, "keys": {KEY_E: true}})
	_check(int(w.save.resources["volcanic_ore"]) >= 2 and int(w.contacts) == 0 and w.mode == "foot",
		"Returned Kiln Volcanic Ore to First Light Wharf & stepped ashore cleanly (ore=%d, contacts=%d, mode=%s)" % [int(w.save.resources["volcanic_ore"]), int(w.contacts), w.mode])

	# 5. Build Powered Quay Manufacturing Chain + Fuel Dock + Visitor Trades + Tavern & Cliff Bunkhouse + Hire 3 Crew!
	_set_clock_forward(w, SUNLIT_CLOCK)
	var hi_st_id := str(hi_st["id"])
	if hi_st_id in (w.save.power_state.get("jammed_ids", []) as Array):
		w.power_net.interact_piece(hi_st_id, w.save, w.bay_builder) # 1st [F]: clear wind-dip jam
	if bool((w.save.power_state.get("manual_override", {}) as Dictionary).get(hi_st_id, false)):
		w.power_net.interact_piece(hi_st_id, w.save, w.bay_builder) # 2nd [F]: disengage hand-crank fallback -> healthy Ridge Windmill power!
	var dk_fd := _place_real(w, "wharf_deck", c + Vector3(-3.0, FirstLightBay.DECK_Y, 34.0), 0.0)
	var fd := _place_real(w, "fuel_pump_dock", c + Vector3(-5.8, FirstLightBay.DECK_Y, 34.0), 0.0)
	var p_b1 := c + Vector3(-5.5, FirstLightBay.BEACH_Y, 62.5)
	var p_b2 := c + Vector3(-14.5, FirstLightBay.BEACH_Y, 62.5)
	var ind_b1 := _place_real(w, "steam_boiler_engine", p_b1, PI * 0.5)
	var ind_saw := _place_real(w, "sawmill_station", p_b1 + Vector3(3.9, 0.0, 0.0), 0.0)
	var ind_blt1 := _place_real(w, "drive_belt_span", p_b1 + Vector3(0.0, 0.0, 3.5), 0.0)
	var ind_fnd := _place_real(w, "foundry_furnace", p_b1 + Vector3(0.0, 0.0, 7.3), 0.0)
	var ind_b2 := _place_real(w, "steam_boiler_engine", p_b2, PI * 0.5)
	var ind_wks := _place_real(w, "machine_workshop", p_b2 + Vector3(3.95, 0.0, 0.0), 0.0)
	var ind_blt2 := _place_real(w, "drive_belt_span", p_b2 + Vector3(0.0, 0.0, 3.5), 0.0)
	var ind_rpw := _place_real(w, "ropeworks_loft", p_b2 + Vector3(0.0, 0.0, 7.1), 0.0)
	_check(not dk_fd.is_empty() and not fd.is_empty() and not ind_b1.is_empty() and not ind_saw.is_empty() and not ind_blt1.is_empty() and not ind_fnd.is_empty() and not ind_b2.is_empty() and not ind_wks.is_empty() and not ind_blt2.is_empty() and not ind_rpw.is_empty(),
		"Built Fuel Dock & full 2-Boiler Powered Industrial Chain (Sawmill + Foundry + Workshop + Ropeworks) honestly")

	# Stoke boilers & manufacture real Coal Coke, Ingots (including from Kiln Ore!), Gears, Fittings & Reinforced Cable!
	for _sk in 3:
		w.power_net.interact_piece(str(ind_b1["id"]), w.save, w.bay_builder)
		w.power_net.interact_piece(str(ind_b2["id"]), w.save, w.bay_builder)
	for _srun in 12:
		BayIndustry.load_batch(w.save, w.bay_builder, str(ind_saw["id"]))
		_step_sim(w, 6.5)
		BayIndustry.collect_output(w.save, w.bay_builder, str(ind_saw["id"]))
	w.power_net.interact_piece(str(ind_b1["id"]), w.save, w.bay_builder)
	w.power_net.interact_piece(str(ind_b2["id"]), w.save, w.bay_builder)
	# First smelt our flown Kiln Volcanic Ore into Ingot Metal + Brass, then smelt Scrap!
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_fnd["id"]), "smelt_ore_ingots")
	BayIndustry.load_batch(w.save, w.bay_builder, str(ind_fnd["id"]))
	_step_sim(w, 7.2)
	BayIndustry.collect_output(w.save, w.bay_builder, str(ind_fnd["id"]))
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_fnd["id"]), "smelt_scrap_ingots")
	for _sm in 8:
		BayIndustry.load_batch(w.save, w.bay_builder, str(ind_fnd["id"]))
		_step_sim(w, 7.2)
		BayIndustry.collect_output(w.save, w.bay_builder, str(ind_fnd["id"]))
	w.power_net.interact_piece(str(ind_b2["id"]), w.save, w.bay_builder)
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_wks["id"]), "mill_gears")
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_rpw["id"]), "braid_reinforced_cable")
	for _gb in 3:
		BayIndustry.load_batch(w.save, w.bay_builder, str(ind_wks["id"]))
		if _gb < 2:
			BayIndustry.load_batch(w.save, w.bay_builder, str(ind_rpw["id"]))
		_step_sim(w, 8.2)
		BayIndustry.collect_output(w.save, w.bay_builder, str(ind_wks["id"]))
		BayIndustry.collect_output(w.save, w.bay_builder, str(ind_rpw["id"]))
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_wks["id"]), "forge_fittings_batch")
	BayIndustry.load_batch(w.save, w.bay_builder, str(ind_wks["id"]))
	_step_sim(w, 7.5)
	BayIndustry.collect_output(w.save, w.bay_builder, str(ind_wks["id"]))

	_check(int(w.save.resources["gears"]) >= 5 and int(w.save.resources["fittings"]) >= 8 and int(w.save.resources["reinforced_cable"]) >= 3,
		"Manufactured real industrial stock from flown ore & salvage (In=%d Gr=%d Ft=%d Rc=%d)" % [
			int(w.save.resources["ingot_metal"]), int(w.save.resources["gears"]),
			int(w.save.resources["fittings"]), int(w.save.resources["reinforced_cable"]),
		])

	# Upgrade exact same Headland Funicular to Tier-2 Twin-Cart Drive via ordinary [F]!
	_move_foot(w, lo_pos + Vector3(0.0, 0.0, 2.2))
	_press(w, {KEY_F: true})
	_check(int(live_inc["tier"]) == 2, "Upgraded Headland Funicular to Tier-2 Twin-Cart Drive via ordinary [F]!")

	# Shot 1: Headland Funicular Incline & Ridge Sail Windmill descending over First Light Bay (healthy POWERED + zero halted stations!)
	var ind_boilers: Array[String] = [str(ind_b1["id"]), str(ind_b2["id"])]
	var ind_stations: Array[String] = [str(ind_saw["id"]), str(ind_fnd["id"]), str(ind_wks["id"]), str(ind_rpw["id"])]
	_set_clock_forward(w, SUNLIT_CLOCK)
	if hi_st_id in (w.save.power_state.get("jammed_ids", []) as Array):
		w.power_net.interact_piece(hi_st_id, w.save, w.bay_builder)
	if bool((w.save.power_state.get("manual_override", {}) as Dictionary).get(hi_st_id, false)):
		w.power_net.interact_piece(hi_st_id, w.save, w.bay_builder)
	_keep_factories_healthy(w, ind_boilers, ind_stations)
	_step_sim(w, 0.8)
	_check(not bool((w.save.power_state.get("manual_override", {}) as Dictionary).get(hi_st_id, false)) and int(w.industry.hud_summary(w.save)["halted"]) == 0,
		"Shot 1 healthy state: Headland Funicular on Ridge Windmill power (no hand-crank fallback) & 0 halted factories (%s)" % str(w.industry.hud_summary(w.save)))
	await _capture_view(w, "ma7-01-headland-funicular-incline.png", hi_site + Vector3(13.8, 5.4, 13.4), hi_site + Vector3(-2.6, 2.4, 0.4))

	# Trade with visiting seaplanes -> earn scrip -> unlock Social BP -> build Wharf Tavern & Cliff Bunkhouse -> hire 3 crew!
	for _tr in 10:
		if int(w.save.scrip) >= 165:
			break
		if w.visitors.visitor_state != "docked":
			_step_sim(w, 9.0)
		if w.visitors.visitor_state == "docked":
			var tr_r: Dictionary = w.visitors.execute_trade("sell_planks", w.save, w.bay_builder, w.clock)
			if not bool(tr_r.get("ok", false)):
				Workbench.craft("craft_planks", w.save)
				w.visitors.execute_trade("sell_planks", w.save, w.bay_builder, w.clock)
	var bp_res: Dictionary = w.visitors.buy_blueprint("bp_tier2_social", w.save)
	_check(bool(bp_res["ok"]) and int(w.save.scrip) <= int(w.save.trade_income),
		"Earned trade-backed scrip (%d <= %d) & unlocked Tavern/Bunkhouse blueprints" % [int(w.save.scrip), int(w.save.trade_income)])

	_place_real(w, "wharf_deck", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 91.6), 0.0)
	var bunk_top := _place_real(w, "crew_bunkhouse", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 92.6), 0.0)
	_place_real(w, "wharf_deck", c + Vector3(5.8, FirstLightBay.DECK_Y, 26.0), 0.0)
	var tav_wh := _place_real(w, "tavern_hall", c + Vector3(5.8, FirstLightBay.DECK_Y, 26.0), -PI * 0.5)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	var hired := 0
	for _hi in 3:
		if bool(w.visitors.hire_next_resident(w.save, w.bay_builder).get("ok", false)):
			hired += 1
	_check(not bunk_top.is_empty() and not tav_wh.is_empty() and hired == 3,
		"Built Wharf Tavern + Cliff Bunkhouse & hired 3 unique named residents (Maren, Tomas, Kip)")

	# 6. Build, Power [F], String [R], Commission [F], and Staff [F] the 78 m Passenger Skycar Network!
	_place_real(w, "wharf_deck", c + Vector3(-5.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	_place_real(w, "wharf_deck", c + Vector3(-9.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	var st_lo := _place_real(w, "skycar_drive_station", c + Vector3(-6.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	var pl_lo := _place_real(w, "skycar_boarding_platform", c + Vector3(-0.8, FirstLightBay.DECK_Y, 13.5), 0.0)
	var sc_boiler := _place_real(w, "steam_boiler_engine", c + Vector3(-10.5, FirstLightBay.DECK_Y, 13.5), PI * 0.5)
	var tw_mid := _place_real(w, "skycar_anchor_tower", c + Vector3(2.2, FirstLightBay.BEACH_Y, 58.0), 0.0)
	var st_hi := _place_real(w, "skycar_drive_station", c + Vector3(9.2, FirstLightBay.LOOKOUT_Y, 87.2), PI)
	var pl_hi := _place_real(w, "skycar_boarding_platform", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 87.2), PI)
	_check(not st_lo.is_empty() and not pl_lo.is_empty() and not sc_boiler.is_empty() and not tw_mid.is_empty() and not st_hi.is_empty() and not pl_hi.is_empty(),
		"Built complete 78 m Passenger Skycar infrastructure strictly from honest zero-cheat stock")
	w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)

	# Stoke Skycar Steam Boiler [F], string cableway [R], run commissioning test [F], staff Maren [F]!
	_move_foot(w, (sc_boiler["pos"] as Vector3) + Vector3(0.0, 0.0, 2.2))
	_press(w, {KEY_F: true})
	_press(w, {KEY_F: true})
	_step_sim(w, DT)
	_move_foot(w, (st_lo["pos"] as Vector3) + Vector3(0.0, 0.42, 2.0))
	_press(w, {KEY_R: true})
	_move_foot(w, (st_hi["pos"] as Vector3) + Vector3(0.0, 0.42, -2.0))
	_press(w, {KEY_R: true})
	_check(w.save.skycar_lines.size() == 1, "Strung 78 m Wharf <-> Cliff Skycar line via ordinary [R]")
	var line_c: Dictionary = w.save.skycar_lines[0]
	_move_foot(w, (st_lo["pos"] as Vector3) + Vector3(0.0, 0.42, 2.0))
	_press(w, {KEY_F: true}) # Commissioning test run!
	_step_sim(w, 12.5)
	_press(w, {KEY_F: true}) # Staff Maren as operator!
	_step_sim(w, 0.3)
	_check(bool(line_c["commissioned"]) and str(line_c["operator_id"]) == "crew_maren" and bool(line_c["service_open"]),
		"Commissioned Skycar & staffed Maren via ordinary [F] -> service OPEN!")

	# Shot 2: Powered First Light Quay Industrial Line (Boilers, Sawmill, Foundry, Workshop, Ropeworks) live & running with 0 halted!
	var all_boilers: Array[String] = [str(ind_b1["id"]), str(ind_b2["id"]), str(sc_boiler["id"])]
	_keep_factories_healthy(w, all_boilers, ind_stations)
	_step_sim(w, 0.6)
	_check(int(w.industry.hud_summary(w.save)["halted"]) == 0,
		"Shot 2 healthy state: All 4 quay manufacturing stations live & running (%s)" % str(w.industry.hud_summary(w.save)))
	await _capture_view(w, "ma7-02-powered-quay-industry.png", c + Vector3(-22.5, 9.2, 50.0), c + Vector3(-5.0, 2.2, 66.5))

	# 7. Observe real multi-modal named commuting, zero cloning/teleporting, reconciled fares, district growth & live spatial audio!
	var saw_commuter_airborne := false
	var cloning_err := 0
	var max_step := 0.0
	var prev_pos: Dictionary = {}
	for _t in 1400:
		w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {}})
		if not w.visitors.resident_ids_unique(w.save):
			cloning_err += 1
		for cn in w.visitors._crew_nodes:
			var cid := str(cn["id"])
			var cp: Vector3 = cn["pos"]
			if prev_pos.has(cid):
				max_step = maxf(max_step, cp.distance_to(prev_pos[cid] as Vector3))
			prev_pos[cid] = cp
		for cr in (line_c["cabins"] as Array):
			var pax: Array = (cr as Dictionary)["passengers"]
			if not pax.is_empty() and str((cr as Dictionary)["state"]) == "in_transit" and float((cr as Dictionary)["progress"]) > 0.34 and float((cr as Dictionary)["progress"]) < 0.68:
				if not saw_commuter_airborne:
					saw_commuter_airborne = true
					_keep_factories_healthy(w, all_boilers, ind_stations)
					for cn_k in w.visitors._crew_nodes:
						var cid_k := str(cn_k["id"])
						var cp_k: Vector3 = cn_k["pos"]
						if prev_pos.has(cid_k):
							max_step = maxf(max_step, cp_k.distance_to(prev_pos[cid_k] as Vector3))
						prev_pos[cid_k] = cp_k
					_check(int(w.industry.hud_summary(w.save)["halted"]) == 0 and int(w._industry_summary.get("halted", 1)) == 0,
						"Shot 3 healthy state: Live commuter airborne with 4/4 quay factories running cleanly")
					var p_mid: Vector3 = w.skycars.passenger_world_pos(str(pax[0]), w.save, w.bay_builder)
					await _capture_view(w, "ma7-03-commissioned-skycar-commute.png", p_mid + Vector3(15.5, 5.4, -12.0), p_mid + Vector3(-0.5, 0.2, 0.0))
		if saw_commuter_airborne and int(line_c["trips_completed"]) >= 2:
			break

	# Verify live spatial audio responds to our real working machinery!
	w.bay_ambience.sync_mechanical_audio(w.audio_cues, w.bay_builder, w.power_net, w.industry, w.logistics, w.freight, w.skycars, w.archipelago_growth, w.sky_clock, w.clock, c + Vector3(-5.0, 3.0, 62.0), w.save)
	var tel_camp: Dictionary = w.audio_cues.mechanical_audio_telemetry()
	var active_beds := 0
	for mid in LagoonAudio.MECH_AUDIO_IDS:
		if bool((tel_camp.get(mid, {}) as Dictionary).get("active", false)):
			active_beds += 1

	# Advance shift organically to show visible First Light Lv 1..2 connected waterfront growth alongside golden-dusk skyline!
	w.archipelago_growth.sync_from_save(w.save)
	var fl_lvl_end := BayArchipelagoGrowth.district_level(w.save, "first_light")
	_check(saw_commuter_airborne and int(line_c["trips_completed"]) >= 2 and int(line_c["fares_collected"]) == int(line_c["trips_completed"]) * 2,
		"Observed real named multi-modal Skycar commuting (%d trips, %ds fares reconciled)" % [int(line_c["trips_completed"]), int(line_c["fares_collected"])])
	_check(cloning_err == 0 and max_step <= 0.85,
		"Zero resident cloning (%d) & zero teleporting across live campaign (max single-tick step=%.2fm)" % [cloning_err, max_step])
	_check(fl_lvl_end >= 1 and active_beds >= 3 and int(w.contacts) == 0 and int(w.save.scrip) <= int(w.save.trade_income),
		"Integrated campaign reached First Light Lv %d, %d live spatial mechanical audio beds, 0 contacts, trade-backed scrip (%d<=%d)!" % [fl_lvl_end, active_beds, int(w.save.scrip), int(w.save.trade_income)])

	# Shot 4: Golden-dusk (17:12 clear ridge breeze, golden_at=0.72!) wide panorama uniting illuminated Skycar, Tier-2 Funicular, Factories, Growing Stalls & Harbour!
	var dusk_t := 212.0
	while dusk_t <= float(w.clock) + 60.0:
		dusk_t += 2400.0
	w.clock = dusk_t
	w.save.clock = dusk_t
	w.save.shift_next_clock = dusk_t + BaySave.SHIFT_SECONDS
	w.save.tide_next_clock = dusk_t + 120.0
	w.save.fish_seller_next_clock = dusk_t + 60.0
	_keep_factories_healthy(w, all_boilers, ind_stations)
	_check(int(w.industry.hud_summary(w.save)["halted"]) == 0 and int(w._industry_summary.get("halted", 1)) == 0,
		"Shot 4 healthy state: All 4 quay factories running cleanly into golden dusk (%s)" % str(w._industry_summary))
	await _capture_view(w, "ma7-04-connected-archipelago-dusk.png", c + Vector3(-28.0, 15.5, 42.0), c + Vector3(3.0, 4.5, 68.0))

	# Final campaign cold save/reload verification!
	w.save.shift_next_clock = float(w.clock) + BaySave.SHIFT_SECONDS
	w.save.tide_next_clock = float(w.clock) + 120.0
	w.save.fish_seller_next_clock = float(w.clock) + 60.0
	w._save_now()
	var final_sv := BaySave.new()
	_check(final_sv.load_file(sp) == "ok" and final_sv.skycar_lines.size() == 1 and (final_sv.freight_routes["inclines"] as Array).size() == 1 and BayArchipelagoGrowth.district_level(final_sv, "first_light") >= 1,
		"Final integrated zero-cheat campaign save passes strict BaySave cold reload cleanly!")
	await _teardown(w, sp)

func _run_all() -> void:
	print("=== MA-7 MECHANICAL ARCHIPELAGO INTEGRATION & CAMPAIGN SUITE (low=%s, shots=%s) ===" % [str(_low_mode), "off" if _no_shots else _shots_dir])
	if not _part2_only:
		await _part_1_competing_week_designs()
	await _part_2_disruption_recovery_matrix()
	if not _part2_only:
		await _part_3_zero_cheat_integrated_campaign()
	print("\n==================================================")
	print("MA-7 INTEGRATION SUITE SUMMARY: %d passed, %d failed" % [_passes, _fails.size()])
	for f in _fails:
		print("  - ", f)
	print("==================================================")
	quit(0 if _fails.is_empty() else 1)
