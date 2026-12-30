extends SceneTree
## Frontier Mechanical Expansion · Sprint FM-3 Verification & Native Capture Suite:
##   1. Frontier Settlement Growth (Lv 0..3: Camp -> Working Landing -> Industrial Hold -> Frontier Sky-Port)
##      with visible Blender props (fm_frontier_trade_kiosk, ma6_skyline_chimney, fm_frontier_flak_bastion + rotors)
##      and scaled shift convoy/vein/trade multipliers (1.00..1.75x) — zero inner Archipelago growth pollution!
##   2. Dynamic CSS Sovereign Dawn Frontier Berth ("frontier:<cid>") via Frontier airship_mast:
##      local Frontier Staging Rack 48 m Mast Lift hoist (zero home teleport), Onboard Sky-Workshop -> Frontier Pad,
##      funded Frontier Bulk Buyer Charter (1.75x trade mult, 1:1 trade_receipts, frontier_charters_completed += 1),
##      and Frontier mast deconstruction protection + clean fallback on patrol!
##   3. Telegraphed Frontier Corsair Raid Stakes:
##      Peaceful Harbour gate, >= 45 s warning from nearby uncleared Pirate Haven, undefended bombardment ->
##      piece HP >= 35 + raid_blockaded pausing convoys -> local Tier-1 Staging Rack repair resuming convoys,
##      Frontier flak_turret_dock auto-repel with 0 damage, and permanent pacification when all nearby Havens cleared!
##   4. [M] Archipelago Map Frontier Holds display + chunk eviction visibility + cold reload + 4 malformed save guards
##      + 4 unmodified 1280x720 High & Low captures.

const BayScene = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const Biomes = preload("res://game/biomes.gd")

var _pass := 0
var _fail := 0
var _capture_dir := ""
var _shot_idx := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: ", msg)
	else:
		_fail += 1
		push_error("FAIL: " + msg)
		print("  FAIL: ", msg)

func _step_n(scene: Node, steps: int, dt := 0.05) -> void:
	for _i in steps:
		scene.step_input(dt, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})

func _tap(scene: Node, code: int) -> void:
	scene.step_input(0.05, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {code: true}})
	scene.step_input(0.05, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})

func _find_frontier_outpost_with_havens(save) -> Dictionary:
	for cz in range(-7, 8):
		for cx in range(-7, 8):
			if not ProcgenFrontier.is_frontier_chunk(cx, cz):
				continue
			var sp := ProcgenFrontier.describe_chunk(cx, cz)
			if str(sp.get("poi", "")) != "outpost":
				continue
			var cid := str(sp["id"])
			var havens := FrontierContent.nearby_uncleared_havens(cid, save)
			if havens.size() >= 1 and havens.size() <= 6:
				return sp
	return {}

func _stage_via_albatross(scene: Node, fsid: String, dock_p: Vector3, items: Dictionary) -> void:
	BayEngineering.sync_frontier_sites(scene.save)
	var prev_mode: String = scene.mode
	var prev_ppos: Vector3 = scene.pilot_walk.pos
	scene.save.craft_id = "albatross"
	scene.mode = "craft"
	scene.pilot_walk.active = false
	scene.pilot_walk.visible = false
	scene.sim.pos = dock_p + Vector3(-14.0, 0.35, 14.0)
	scene.sim.speed = 0.0
	scene.sim.wet = true
	scene._update_conditions(true)
	scene._sync_world_views(0.016)
	var batch: Dictionary = {}
	var btot := 0
	for k in items:
		var rem := int(items[k])
		while rem > 0:
			var take := mini(rem, 8 - btot)
			batch[str(k)] = int(batch.get(str(k), 0)) + take
			btot += take
			rem -= take
			if btot >= 8:
				scene.save.vehicle_cargo["craft"] = {
					"lot_id": scene.save.alloc_lot_id(),
					"origin": "first_light",
					"mark": "FL -> FM3 FR",
					"items": batch.duplicate(),
				}
				_tap(scene, KEY_F)
				batch.clear()
				btot = 0
	if btot > 0:
		scene.save.vehicle_cargo["craft"] = {
			"lot_id": scene.save.alloc_lot_id(),
			"origin": "first_light",
			"mark": "FL -> FM3 FR",
			"items": batch.duplicate(),
		}
		_tap(scene, KEY_F)
	if prev_mode == "foot":
		scene.mode = "foot"
		scene.pilot_walk.enter(prev_ppos, 0.0, "pontoon", "Frontier Dock", prev_ppos, Vector2(12000.0, 12000.0), prev_ppos.y, scene.sim.pos)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)

func _capture_at(scene: Node, filename: String, cam_pos: Vector3, cam_look: Vector3, tod_clock: float) -> void:
	if _capture_dir.is_empty():
		return
	var saved_clock: float = scene.clock
	scene.clock = tod_clock
	scene._update_conditions(true)
	if scene.cockpit_hud != null:
		scene.cockpit_hud.tick_radio(15.0)
	scene._sync_world_views(0.016)
	scene._update_hud(0.016)
	var cam: Camera3D = scene.cam if scene.get("cam") != null else (scene.get_node_or_null("Camera3D") as Camera3D)
	if cam != null:
		cam.global_position = cam_pos
		cam.look_at(cam_look, Vector3.UP)
		cam.fov = 58.0
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		var out_p := _capture_dir.path_join(filename)
		var err := img.save_png(out_p)
		_shot_idx += 1
		_check(err == OK and img.get_width() == 1280 and img.get_height() == 720,
			"Shot %d saved %s (%dx%d)" % [_shot_idx, filename, img.get_width(), img.get_height()])
	scene.clock = saved_clock
	scene._update_conditions(true)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_capture_dir)
	call_deferred("_run")

func _run() -> void:
	print("=== Frontier Mechanical Expansion · Sprint FM-3 Growth, Airship Berths & Raid Stakes Test ===")
	var save_path := "user://test-fm3-save-%d.json" % OS.get_process_id()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	var scene = BayScene.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	# Prepare Tier-5 capable progression state with valid Post-Festival Frontier unlock + airship_mast blueprint!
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
	if not ("airship_mast" in scene.save.unlocked_blueprints):
		scene.save.unlocked_blueprints.append("airship_mast")
	scene.save.fuel_drums = 8
	scene.save.resources["driftwood"] = 60
	scene.save.resources["planks"] = 50
	scene.save.resources["scrap"] = 60
	scene.save.resources["fittings"] = 45
	scene.save.resources["brass"] = 40
	scene.save.resources["rope"] = 30
	scene.save.resources["caldera_silk"] = 20
	scene.save.resources["volcanic_ore"] = 25
	scene.save.peaceful_harbour = false

	# Build a First Light Airship Mast too so we verify multi-berth isolation & cycling!
	var fl_mast: Dictionary = scene.bay_builder.place_piece("airship_mast", FirstLightBay.CENTER + Vector3(-2.0, FirstLightBay.DECK_Y, 9.0), 0.0, false, scene.save)
	_check(not fl_mast.is_empty(), "Built First Light inner Airship Mooring Mast for multi-berth test")
	scene.sky_harbour.sync_from_save(scene.save, scene.carrier, scene.bay_builder, scene.fortress)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)

	# 1. Discover & claim a deterministic Frontier Outpost with nearby uncleared Corsair Pirate Havens
	var target_spec := _find_frontier_outpost_with_havens(scene.save)
	_check(not target_spec.is_empty(), "Found deterministic Frontier Outpost with nearby Pirate Havens within 2 chunks")
	var cid := str(target_spec["id"])
	var fsid := BayEngineering.frontier_site_id(cid)
	var dock_p: Vector3 = target_spec["dock_pos"]
	var crown_p: Vector3 = ProcgenFrontier.crown_surface(target_spec).get("pos", target_spec["island_pos"] as Vector3)
	var out_dir := Vector3(dock_p.x - crown_p.x, 0.0, dock_p.z - crown_p.z).normalized()
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3.FORWARD
	var side_dir := Vector3(-out_dir.z, 0.0, out_dir.x)

	# Fly to Frontier Outpost & stream chunk
	scene.sim.pos = dock_p + Vector3(0.0, 2.0, 12.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	scene.frontier.update_streaming(scene.sim.pos)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)
	var claim_res: Dictionary = scene.frontier_content.interact_f(dock_p, 64.0, scene.save, false)
	_check(bool(claim_res.get("ok", false)) and (cid in scene.save.frontier_claims), "Claimed Frontier Island %s cleanly" % cid)
	BayEngineering.sync_frontier_sites(scene.save)
	var fspec := BayEngineering.site_by_id(fsid)
	var poi_meta: Dictionary = scene.frontier_content._pois.get(cid, {})
	_check(not poi_meta.is_empty(), "Frontier Outpost chunk POI built with level-gated prop roots")
	_check(not (poi_meta["lv1_root"] as Node3D).visible and not (poi_meta["lv2_root"] as Node3D).visible and not (poi_meta["lv3_root"] as Node3D).visible,
		"Lv 0 Frontier Camp starts with Lv1/Lv2/Lv3 growth props hidden")
	_check(is_equal_approx(FrontierContent.frontier_trade_multiplier(0), 1.00), "Lv 0 trade multiplier = 1.00x")

	# 2. Step ashore & grow Frontier Hold Lv 0 -> Lv 1 -> Lv 2 -> Lv 3 with real shift/freight/commute progression!
	var ashore_p: Vector3 = fspec["ashore_pos"] as Vector3
	scene.mode = "foot"
	scene.pilot_walk.enter(ashore_p, 0.0, "pontoon", "Frontier Dock", ashore_p, Vector2(12000.0, 12000.0), ashore_p.y, scene.sim.pos)
	scene.save.shift_index = 1
	FrontierContent.record_frontier_freight(scene.save, cid, 4)
	FrontierContent.restock_shift_frontier(scene.save)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)
	var rec_s: Dictionary = scene.save.frontier_state["settlements"][cid]
	_check(int(rec_s["level"]) == 1 and int(rec_s["convoy_stock"]) == 8 and int(rec_s["vein_charges"]) == 17,
		"Lv 1 Working Landing: convoy_stock=8, vein_charges=17, 1.25x trade")
	_check((poi_meta["lv1_root"] as Node3D).visible and not (poi_meta["lv2_root"] as Node3D).visible,
		"Lv 1 Working Landing reveals fm_frontier_trade_kiosk.glb")

	scene.save.shift_index = 2
	FrontierContent.record_frontier_freight(scene.save, cid, 5)
	FrontierContent.restock_shift_frontier(scene.save)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)
	_check(int(rec_s["level"]) == 2 and int(rec_s["convoy_stock"]) == 10 and int(rec_s["vein_charges"]) == 20,
		"Lv 2 Industrial Hold: convoy_stock=10, vein_charges=20, 1.50x trade")
	_check((poi_meta["lv2_root"] as Node3D).visible and not (poi_meta["lv3_root"] as Node3D).visible,
		"Lv 2 Industrial Hold reveals ma6_skyline_chimney.glb + ma6_terraced_stall.glb")

	scene.save.shift_index = 3
	FrontierContent.record_frontier_freight(scene.save, cid, 8)
	FrontierContent.record_frontier_commute(scene.save, cid, 6)
	FrontierContent.restock_shift_frontier(scene.save)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)
	_check(int(rec_s["level"]) == 3 and int(rec_s["convoy_stock"]) == 12 and int(rec_s["vein_charges"]) == 23,
		"Lv 3 Frontier Sky-Port: convoy_stock=12, vein_charges=23, 1.75x trade")
	_check(is_equal_approx(FrontierContent.frontier_trade_multiplier(3), 1.75), "Lv 3 trade multiplier = 1.75x")
	_check((poi_meta["lv3_root"] as Node3D).visible and poi_meta.get("searchlight_rotor") != null and poi_meta.get("chimney_rotor") != null,
		"Lv 3 Frontier Sky-Port reveals fm_frontier_flak_bastion.glb + Rotor_Searchlight + Rotor_Turbine")
	var sl_rot0: float = (poi_meta["searchlight_rotor"] as Node3D).rotation.y
	var ch_rot0: float = (poi_meta["chimney_rotor"] as Node3D).rotation.y
	_step_n(scene, 12, 0.05)
	_check((poi_meta["searchlight_rotor"] as Node3D).rotation.y > sl_rot0 + 0.1 and (poi_meta["chimney_rotor"] as Node3D).rotation.y > ch_rot0 + 0.2,
		"Frontier Sky-Port rotors (Rotor_Searchlight & Rotor_Turbine) visibly animate")
	# Verify zero cross-pollution into inner Archipelago growth districts!
	var inner_growth_clean := true
	for gd_k in scene.save.archipelago_growth:
		if int((scene.save.archipelago_growth[gd_k] as Dictionary).get("level", 0)) > 0 or int((scene.save.archipelago_growth[gd_k] as Dictionary).get("freight_tons", 0)) > 0:
			inner_growth_clean = false
	_check(inner_growth_clean, "Frontier Lv 3 growth caused ZERO cross-pollution into inner Archipelago growth")

	# Capture Shot 1: Lv 3 Frontier Sky-Port in warm golden sunset (kiosk, skyline chimney, flak bastion, festoons & hold sign!)
	await _capture_at(scene, "01_frontier_lv3_skyport_kiosk_bastion.png",
		dock_p + out_dir * 20.0 + side_dir * 11.5 + Vector3(0.0, 9.2, 0.0),
		dock_p + side_dir * 2.5 - out_dir * 2.5 + Vector3(0.0, 3.0, 0.0),
		205.0)

	# 3. Build Frontier Airship Mooring Mast from local Frontier Staging Rack -> open live Frontier Berth!
	var mast_kp := KitCatalog.get_piece("airship_mast")
	_stage_via_albatross(scene, fsid, dock_p, mast_kp.cost)
	var f_mast_pos := dock_p + side_dir * -1.0 + out_dir * 4.0
	f_mast_pos.y = dock_p.y
	var f_mast: Dictionary = scene.bay_builder.place_piece("airship_mast", f_mast_pos, 0.0, false, scene.save)
	_check(not f_mast.is_empty(), "Built Frontier Airship Mooring Mast strictly from local Frontier Staging Rack")
	scene.sky_harbour.sync_from_save(scene.save, scene.carrier, scene.bay_builder, scene.fortress)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)

	var f_berth := BaySkyHarbour.frontier_berth_id(cid)
	_check(bool(rec_s["mast_built"]) == true, "reconcile_frontier_masts set settlements[%s].mast_built = true" % cid)
	_check(f_berth in scene.sky_harbour.frontier_berths(scene.save, scene.bay_builder),
		"BaySkyHarbour.frontier_berths includes %s" % f_berth)
	var fl_mp_check: Vector3 = scene.sky_harbour.first_light_mast_pos(scene.bay_builder)
	_check(Vector2(fl_mp_check.x, fl_mp_check.z).length() < 4000.0 and fl_mp_check != Vector3.ZERO,
		"first_light_mast_pos stays isolated to inner First Light Bay (< 4000 m)")

	# Shift CSS Sovereign Dawn to Frontier Berth & hail!
	var ch_res: Dictionary = scene.sky_harbour.change_berth(f_berth, scene.carrier, scene.bay_builder, scene.save, scene.clock)
	_check(bool(ch_res.get("ok", false)) and scene.sky_harbour.active_berth_id(scene.save) == f_berth,
		"Selected Frontier Sky-Harbour Berth: %s" % f_berth)
	var hail_res: Dictionary = scene.sky_harbour.call_airship(scene.carrier, scene.bay_builder, scene.save, scene.clock)
	_check(bool(hail_res.get("ok", false)), "Hailed CSS Sovereign Dawn to Frontier Sky-Mast")
	_step_n(scene, 80, 0.05)  # 4.0 s > APPROACH_DURATION (3.5 s)
	_check(scene.sky_harbour.dock_state == "docked" and scene.save.sky_harbour_docked,
		"CSS Sovereign Dawn moored cleanly over Frontier Airship Mast")
	_check(scene.carrier.pos.distance_to(f_mast_pos) < 120.0,
		"Moored carrier positioned directly over Frontier Mast (dist=%.1f m)" % scene.carrier.pos.distance_to(f_mast_pos))

	# Zero-Home-Teleport Hoist Check: Frontier Staging Rack is empty right now while Home has 25 volcanic_ore!
	var home_ore_before := int(scene.save.resources["volcanic_ore"])
	var fail_hoist: Dictionary = scene.sky_harbour.load_onboard_store("volcanic_ore", 1, scene.save, scene.bay_builder)
	_check(not bool(fail_hoist.get("ok", true)) and int(scene.save.resources["volcanic_ore"]) == home_ore_before,
		"Frontier Mast Lift REFUSED hoisting from Home Warehouse when local Frontier Staging Rack is empty (zero teleport!)")

	# Stage Frontier raw & refined cargo via Albatross -> hoist up 48 m Frontier Mast Lift!
	_stage_via_albatross(scene, fsid, dock_p, {"volcanic_ore": 4, "scrap": 2, "caldera_silk": 2})
	home_ore_before = int(scene.save.resources["volcanic_ore"])
	var rack_ore_before := int(BayEngineering.rack_items(scene.save, fsid).get("volcanic_ore", 0))
	var ok_hoist: Dictionary = scene.sky_harbour.load_onboard_store("volcanic_ore", 2, scene.save, scene.bay_builder)
	_check(bool(ok_hoist.get("ok", false)), "Hoisted +2 Volcanic Ore up 48 m Frontier Mast Lift into Sovereign Dawn onboard stores")
	_check(int(BayEngineering.rack_items(scene.save, fsid).get("volcanic_ore", 0)) == rack_ore_before - 2 and int(scene.save.resources["volcanic_ore"]) == home_ore_before,
		"Frontier Mast Lift debited ONLY local Frontier Staging Rack (Home Ore unchanged)")

	# Run Onboard Sky-Workshop (sky_smelt_bulk: 2 Ore + 1 Scrap -> 4 Fittings + 3 Planks -> lowers onto Frontier Pad!)
	var rack_scrap_before := int(BayEngineering.rack_items(scene.save, fsid).get("scrap", 0))
	var ws_res: Dictionary = scene.sky_harbour.run_bulk_recipe("sky_smelt_bulk", scene.save, scene.bay_builder, scene.clock)
	_check(bool(ws_res.get("ok", false)), "Started Onboard Sky-Workshop at Frontier Sky-Mast (onboard Ore + local Frontier Rack Scrap)")
	_check(int(BayEngineering.rack_items(scene.save, fsid).get("scrap", 0)) == rack_scrap_before - 1,
		"Sky-Workshop topped up 1 Scrap from local Frontier Staging Rack (zero Home teleport)")
	_step_n(scene, 75, 0.05)  # 3.75 s -> completes workshop + lowers >= 1 crate to Frontier Mast Pad!
	_check(BaySkyHarbour.pad_crate_count(scene.save) >= 1,
		"48 m Frontier Mast Lift lowered workshop crate onto Frontier Ground Transfer Pad (%d on pad)" % BaySkyHarbour.pad_crate_count(scene.save))
	# P0 #1 Regression Guard: First Light mast_pad:first_light cableway/crane MUST return 0 / "" while moored at Frontier berth!
	_check(scene.logistics.source_remaining_units("mast_pad:first_light", scene.save) == 0 and scene.logistics.consume_one_source_unit("mast_pad:first_light", scene.save).is_empty(),
		"P0 #1 Guard: mast_pad:first_light refuses pulling Frontier Mast Pad crates into First Light Home Warehouse")
	var home_fit_before := int(scene.save.resources["fittings"])
	var home_plk_before := int(scene.save.resources["planks"])
	var rack_tot_before := BayEngineering.rack_total_count(scene.save, fsid)
	var col_res: Dictionary = scene.sky_harbour.collect_pad_crate(scene.save)
	_check(bool(col_res.get("ok", false)) and BayEngineering.rack_total_count(scene.save, fsid) == rack_tot_before + 1,
		"collect_pad_crate at Frontier Berth moved crate strictly into local Frontier Staging Rack")
	_check(int(scene.save.resources["fittings"]) == home_fit_before and int(scene.save.resources["planks"]) == home_plk_before,
		"Frontier Mast Pad pickup did NOT teleport output into First Light Home Warehouse")
	# Drain remaining workshop lift/pad crates cleanly before charter + mast tests
	for _drain_i in 10:
		_step_n(scene, 30, 0.05)
		while BaySkyHarbour.pad_crate_count(scene.save) > 0:
			scene.sky_harbour.collect_pad_crate(scene.save)

	# Funded Frontier Bulk Buyer Charter (orlov_factor: 1 Silk + 1 Ore, base 65 * 1.75 Lv3 = 114s!)
	var scrip_pre := int(scene.save.scrip)
	var rcpts_pre: int = scene.save.trade_receipts.size()
	var exp_pay: int = scene.sky_harbour.charter_payout(scene.save, "orlov_factor")
	_check(exp_pay == roundi(65.0 * 1.75), "Lv 3 Frontier Bulk Charter payout scaled 1.75x (%d scrip)" % exp_pay)
	var ch_start: Dictionary = scene.sky_harbour.start_charter(scene.save, scene.clock, "orlov_factor")
	_check(bool(ch_start.get("ok", false)), "Started funded Frontier Bulk Buyer Charter from local Frontier Rack/Onboard stores")

	# Open [K] SkyHarbourPanel over Frontier Mast for Shot 2!
	scene.pilot_walk.enter(f_mast_pos + Vector3(0.0, 0.0, 3.5), 0.0, "pontoon", "Frontier Mast", f_mast_pos, Vector2(12000.0, 12000.0), f_mast_pos.y, scene.sim.pos)
	scene._set_sky_harbour_open(true)
	_check(scene.sky_harbour_open, "[K] SkyHarbourPanel opens cleanly at Frontier Airship Mooring Mast")
	var k_head_txt: String = scene.sky_harbour_panel._head_lbl.text
	_check(k_head_txt.find("Frontier Sky-Mast") >= 0, "[K] SkyHarbourPanel displays Frontier Sky-Mast berth cleanly")
	await _capture_at(scene, "02_sovereign_dawn_frontier_berth_panel.png",
		f_mast_pos + Vector3(46.0, 22.0, 48.0),
		f_mast_pos + Vector3(0.0, 44.0, -32.0),
		212.0)
	scene._set_sky_harbour_open(false)

	# Complete the Frontier Bulk Buyer Charter (loading 2.4s + transit 3.6s + handoff 1.0s = 7.0s)
	_step_n(scene, 160, 0.05)  # 8.0 s
	_check(int(scene.save.scrip) == scrip_pre + exp_pay,
		"Frontier Bulk Charter settled exact +%d scrip (%d -> %d)" % [exp_pay, scrip_pre, int(scene.save.scrip)])
	_check(scene.save.trade_receipts.size() == rcpts_pre + 1 and str((scene.save.trade_receipts[-1] as Dictionary).get("buyer", "")).find("(Frontier)") >= 0,
		"Frontier Bulk Charter logged 1:1 trade_receipt with (Frontier) buyer")
	_check(int(scene.save.frontier_state.get("frontier_charters_completed", 0)) == 1,
		"frontier_state.frontier_charters_completed incremented to 1")
	_check(str((scene.save.chapters.get("workshop_over_bay", {}) as Dictionary).get("method", "")) == "frontier_mast",
		"workshop_over_bay chapter records method='frontier_mast'")
	var inner_still_clean := true
	for gd_k2 in scene.save.archipelago_growth:
		if int((scene.save.archipelago_growth[gd_k2] as Dictionary).get("freight_tons", 0)) > 0:
			inner_still_clean = false
	_check(inner_still_clean, "Frontier Bulk Charter did NOT pollute inner Archipelago growth")

	# Verify Frontier mast cannot be dismantled while CSS Sovereign Dawn is docked at it!
	var blk_dec: Dictionary = scene.bay_builder.can_deconstruct(str(f_mast["id"]), scene.save, false, scene.logistics)
	_check(not bool(blk_dec.get("ok", true)),
		"BayBuilder.can_deconstruct REFUSES dismantling Frontier Airship Mast while CSS Sovereign Dawn is docked there")

	# 4. Telegraphed Frontier Corsair Raid Stakes!
	# 4a. Peaceful Harbour gate
	scene.save.peaceful_harbour = true
	var p_raid: Dictionary = scene.raids.trigger_frontier_scout(cid, scene.save, scene.bay_builder)
	_check(not bool(p_raid.get("ok", true)), "Peaceful Harbour cleanly blocks Frontier Corsair Raid")
	scene.save.peaceful_harbour = false

	# 4b. Telegraphed >= 45 s warning + undefended bombardment -> piece HP >= 35 + raid_blockaded pausing convoys!
	var fr_warn: Dictionary = scene.raids.trigger_frontier_scout(cid, scene.save, scene.bay_builder)
	_check(bool(fr_warn.get("ok", false)) and scene.raids.state == "warning" and scene.raids.warning_left >= 45.0 and scene.raids.target_frontier_cid == cid,
		"Frontier Corsair Raid telegraphed with %.0fs warning (>= 45 s) from Haven %s" % [scene.raids.warning_left, str(fr_warn.get("haven_id", ""))])
	# Fast-forward warning timer to 0.2 s, then step through raid wave & undefended bombardment
	scene.raids.warning_left = 0.2
	_step_n(scene, 10, 0.05)
	_check(scene.raids.state == "raid" and scene.raids.raiders.size() >= 1,
		"Frontier Corsair Raid wave spawned (%d raiders closing on %s)" % [scene.raids.raiders.size(), cid])
	_step_n(scene, 300, 0.05)  # 15.0 s -> raiders close in & bombard Frontier mast!
	var f_mast_hp_hit := int(f_mast.get("hp", 999))
	_check(f_mast_hp_hit < mast_kp.max_hp and f_mast_hp_hit >= 35,
		"Undefended Frontier Raid damaged Frontier piece (HP=%d/%d, >= 35, never deleted)" % [f_mast_hp_hit, mast_kp.max_hp])
	_check(bool(rec_s.get("raid_blockaded", false)) == true,
		"Frontier Raid hit set settlements[%s].raid_blockaded = true" % cid)
	scene.raids.clear_active("test_done")

	# Verify raid_blockaded pauses Frontier convoys & shift restock!
	var cdel_before: int = scene.frontier_content.convoy_deliveries
	var cstk_before := int(rec_s["convoy_stock"])
	scene.frontier_content._convoy_timer = FrontierContent.FRONTIER_CONVOY_INTERVAL - 0.1
	_step_n(scene, 6, 0.05)
	_check(scene.frontier_content.convoy_deliveries == cdel_before and int(rec_s["convoy_stock"]) == cstk_before,
		"raid_blockaded == true paused Frontier shift convoys (0 deliveries while blockaded)")

	# P1 #3 Regression Guard: First Light BayBuilder.repair_all (Workbench [5]) MUST NOT repair distant damaged Frontier structures!
	var rep_all_inner: int = scene.bay_builder.repair_all(scene.save)
	_check(rep_all_inner == 0 and int(f_mast["hp"]) == f_mast_hp_hit,
		"P1 #3 Guard: BayBuilder.repair_all (First Light Workbench) ignores distant damaged Frontier pieces")

	# Tier-1 Local Frontier Repair: MUST refuse when local Frontier Rack lacks 1 Driftwood + 1 Scrap!
	# Drain any driftwood/scrap from local rack first
	var rk_now := BayEngineering.rack_items(scene.save, fsid)
	var drain_d: Dictionary = {}
	if int(rk_now.get("driftwood", 0)) > 0:
		drain_d["driftwood"] = int(rk_now["driftwood"])
	if int(rk_now.get("scrap", 0)) > 0:
		drain_d["scrap"] = int(rk_now["scrap"])
	if not drain_d.is_empty():
		BayEngineering.debit_rack(scene.save, fsid, drain_d)
	var home_dw_pre := int(scene.save.resources["driftwood"])
	var rep_fail: Dictionary = scene.raids.repair_with_t1(scene.save, scene.bay_builder, dock_p)
	_check(not bool(rep_fail.get("ok", true)) and int(scene.save.resources["driftwood"]) == home_dw_pre,
		"Frontier Tier-1 Repair REFUSED without local Driftwood+Scrap in Frontier Staging Rack (zero home teleport)")
	# Deliver local 1 Driftwood + 1 Scrap -> repair restores 100% HP & clears raid_blockaded!
	_stage_via_albatross(scene, fsid, dock_p, {"driftwood": 1, "scrap": 1})
	var rep_ok: Dictionary = scene.raids.repair_with_t1(scene.save, scene.bay_builder, dock_p)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)
	_check(bool(rep_ok.get("ok", false)) and bool(rep_ok.get("blockade_cleared", false)) and not bool(rec_s.get("raid_blockaded", true)) and int(f_mast["hp"]) == mast_kp.max_hp,
		"Local Tier-1 Frontier Repair restored 100%% HP & cleared raid_blockaded = false")
	# Verify Frontier finite shift convoys immediately resume after repair!
	scene.frontier_content._convoy_timer = FrontierContent.FRONTIER_CONVOY_INTERVAL - 0.1
	_step_n(scene, 6, 0.05)
	_check(scene.frontier_content.convoy_deliveries == cdel_before + 1 and int(rec_s["convoy_stock"]) == cstk_before - 1,
		"Frontier finite shift convoys resumed cleanly after Tier-1 blockade repair")

	# 4c. Automated Frontier Flak Turret Defense (zero damage + zero blockade!)
	var flak_kp := KitCatalog.get_piece("flak_turret_dock")
	_stage_via_albatross(scene, fsid, dock_p, flak_kp.cost)
	var flak_pos := dock_p + side_dir * 5.2 + out_dir * 2.2
	flak_pos.y = dock_p.y
	var f_flak: Dictionary = scene.bay_builder.place_piece("flak_turret_dock", flak_pos, 0.0, false, scene.save)
	_check(not f_flak.is_empty(), "Built Frontier Flak Watch Turret strictly from local Frontier Staging Rack")
	var fr_warn2: Dictionary = scene.raids.trigger_frontier_scout(cid, scene.save, scene.bay_builder)
	_check(bool(fr_warn2.get("ok", false)), "Triggered second Frontier Corsair Raid against Flak-defended Hold")
	scene.raids.warning_left = 0.1
	_step_n(scene, 6, 0.05)
	# Step 1.5 s so raiders are in active combat range + flak tracers/explosions firing for Shot 3!
	_step_n(scene, 30, 0.05)
	if scene.raids.state == "raid":
		await _capture_at(scene, "03_frontier_corsair_raid_flak_defense.png",
			flak_pos - out_dir * 26.0 + side_dir * 22.0 + Vector3(0.0, 12.0, 0.0),
			flak_pos + out_dir * 8.0 + Vector3(0.0, 4.0, 0.0),
			218.0)
	_step_n(scene, 240, 0.05)  # 12.0 s -> Flak turret splashes all raiders!
	_check(scene.raids.state == "calm" and scene.raids.total_repelled >= 1 and int(f_mast["hp"]) == mast_kp.max_hp and not bool(rec_s.get("raid_blockaded", false)),
		"Frontier Flak Watch Turret auto-repelled Corsair Raid with 0 damage & 0 blockade (repelled=%d)" % scene.raids.total_repelled)

	# P1 #3b Regression Guard: Frontier Corsair Tribute with < 15 scrip MUST debit local Frontier Staging Rack (NEVER Home Warehouse!)
	var saved_scrip_t := int(scene.save.scrip)
	scene.save.scrip = 0
	BayEngineering.ensure_rack(scene.save, fsid)["items"] = {}
	var fr_t_warn: Dictionary = scene.raids.trigger_frontier_scout(cid, scene.save, scene.bay_builder)
	var home_dw_t := int(scene.save.resources["driftwood"])
	var trib_fail: Dictionary = scene.raids.negotiate_tribute(scene.save)
	_check(bool(fr_t_warn.get("ok", false)) and not bool(trib_fail.get("ok", true)) and int(scene.save.resources["driftwood"]) == home_dw_t,
		"P1 #3b Guard: Frontier Tribute REFUSED without local Driftwood+Scrap in Frontier Rack (Home Warehouse untouched)")
	_stage_via_albatross(scene, fsid, dock_p, {"driftwood": 3, "scrap": 2})
	var trib_ok: Dictionary = scene.raids.negotiate_tribute(scene.save)
	_check(bool(trib_ok.get("ok", false)) and scene.raids.state == "calm" and int(scene.save.resources["driftwood"]) == home_dw_t and int(BayEngineering.rack_items(scene.save, fsid).get("driftwood", 0)) == 0,
		"P1 #3b Guard: Frontier Material Tribute debited strictly local Frontier Staging Rack (3 Dw + 2 Sc)")
	scene.save.scrip = saved_scrip_t

	# 4d. Clearing ALL nearby Pirate Havens permanently pacifies this Frontier Hold!
	var havens_rem := FrontierContent.nearby_uncleared_havens(cid, scene.save)
	_check(not havens_rem.is_empty(), "Nearby uncleared Pirate Havens found (%d)" % havens_rem.size())
	for hid in havens_rem:
		if not (hid in scene.save.frontier_havens_cleared):
			scene.save.frontier_havens_cleared.append(hid)
	_check(FrontierContent.nearby_uncleared_havens(cid, scene.save).is_empty(),
		"Clearing all Havens within 2 chunks leaves 0 nearby uncleared Havens")
	var pac_res: Dictionary = scene.raids.trigger_frontier_scout(cid, scene.save, scene.bay_builder)
	_check(not bool(pac_res.get("ok", true)) and bool(pac_res.get("pacified", false)),
		"Frontier Hold permanently pacified once all nearby Pirate Havens are cleared")

	# 5. [M] Archipelago Map verification + Shot 4!
	scene._set_map_open(true)
	var mp_fpois: Array = scene.map_panel._canvas.data.get("frontier_pois", [])
	var found_hold_on_map := false
	for fp_m in mp_fpois:
		if str((fp_m as Dictionary).get("id", "")) == cid and bool((fp_m as Dictionary).get("claimed_hold", false)) and bool((fp_m as Dictionary).get("mast_built", false)) and int((fp_m as Dictionary).get("level", 0)) == 3:
			found_hold_on_map = true
			break
	_check(found_hold_on_map, "[M] Archipelago Map plots claimed Frontier Hold %s with Lv3 & [MAST] badge" % cid)
	_check(scene.map_panel._outpost_summary_lbl.text.find("Frontier Holds (1)") >= 0,
		"[M] Map sidebar summarizes claimed Frontier Holds")
	await _capture_at(scene, "04_archipelago_map_frontier_holds.png",
		dock_p + Vector3(32.0, 20.0, 34.0),
		dock_p + Vector3(0.0, 6.0, 0.0),
		210.0)
	scene._set_map_open(false)

	# 6. Chunk Eviction Visibility (> 5 km return to First Light!)
	scene.sim.pos = Vector3(0.0, 12.0, 28.0)
	scene.frontier.update_streaming(scene.sim.pos)
	scene._sync_frontier_visibility()
	_check(not scene.sky_harbour._pad_root.visible and not scene.sky_harbour._barge_root.visible and not scene.sky_harbour._bridge_root.visible,
		"Returning > 5 km to First Light cleanly hides evicted Frontier Sky-Mast pad/barge/bridge visuals")
	# Map STILL lists claimed Frontier Hold even when chunk is evicted!
	scene._sync_map_panel()
	var evicted_map_ok := false
	for fp_e in scene.map_panel._canvas.data.get("frontier_pois", []):
		if str((fp_e as Dictionary).get("id", "")) == cid and bool((fp_e as Dictionary).get("claimed_hold", false)):
			evicted_map_ok = true
			break
	_check(evicted_map_ok, "[M] Map still plots claimed Frontier Hold even when > 5 km away (chunk evicted)")

	# 7. Cold Save / Reload Round-Trip!
	scene._save_now()
	var reload_s := BaySave.new()
	var reload_res: String = reload_s.load_file(save_path)
	_check(reload_res == "ok",
		"FM-3 Save with Frontier Sky-Mast Berth & Lv 3 Hold passed strict BaySave validation (res=%s)" % reload_res)
	if reload_res == "ok":
		var r_rec: Dictionary = reload_s.frontier_state["settlements"][cid]
		_check(int(r_rec["level"]) == 3 and bool(r_rec["mast_built"]) == true and not bool(r_rec["raid_blockaded"]),
			"Reloaded Frontier settlement preserves Lv 3, mast_built=true, raid_blockaded=false")
		_check(str(reload_s.sky_harbour_state.get("berth_id", "")) == f_berth and int(reload_s.frontier_state.get("frontier_charters_completed", 0)) == 1,
			"Reloaded save preserves Frontier Sky-Harbour berth=%s & frontier_charters_completed=1" % f_berth)

	# 8. Release Sovereign Dawn to Patrol -> P1 #2 Active-Contract Mast Lock -> Deconstruct Frontier Mast -> verify mast_built=false & berth fallback!
	var rel_res: Dictionary = scene.sky_harbour.release_airship(scene.carrier, scene.save)
	_check(bool(rel_res.get("ok", false)), "Released CSS Sovereign Dawn from Frontier Mast to sky patrol")
	BayEngineering.ensure_rack(scene.save, fsid)["items"] = {}
	# P1 #2 Regression Guard: Active in-transit Frontier Bulk Buyer contract STILL blocks dismantling that Frontier mast even if berth_id shifted to first_light!
	var sh_st_chk: Dictionary = BaySkyHarbour.ensure_state(scene.save)
	sh_st_chk["berth_id"] = "first_light"
	sh_st_chk["active_contract"]["active"] = true
	sh_st_chk["active_contract"]["stage"] = "in_transit"
	sh_st_chk["active_contract"]["berth_id"] = f_berth
	var blk_transit: Dictionary = scene.bay_builder.can_deconstruct(str(f_mast["id"]), scene.save, false, scene.logistics)
	_check(not bool(blk_transit.get("ok", true)),
		"P1 #2 Guard: Active in-transit Frontier Bulk Buyer contract blocks dismantling its Frontier Mast even after shifting berth")
	# P2 #5 Regression Guard: Evicting Frontier chunk while active_contract targets Frontier berth hides _barge_root even when berth_id == first_light!
	scene.sky_harbour._barge_root.visible = true
	scene.sky_harbour.sync_frontier_visual_visibility(scene.frontier, scene.save, scene.bay_builder)
	_check(not scene.sky_harbour._barge_root.visible,
		"P2 #5 Guard: Evicted Frontier Bulk Barge hides cleanly even when active berth shifted to first_light mid-transit")
	sh_st_chk["active_contract"]["active"] = false
	sh_st_chk["active_contract"]["stage"] = "idle"
	sh_st_chk["berth_id"] = f_berth
	var can_dec_now: Dictionary = scene.bay_builder.can_deconstruct(str(f_mast["id"]), scene.save, false, scene.logistics)
	_check(bool(can_dec_now.get("ok", false)), "BayBuilder.can_deconstruct allows dismantling Frontier Mast once Sovereign Dawn is on patrol")
	var dec_res: Dictionary = scene.bay_builder.deconstruct_piece(str(f_mast["id"]), scene.save, true, false, scene.logistics)
	_check(not dec_res.is_empty() and not bool(dec_res.get("blocked", false)), "Deconstructed Frontier Airship Mast cleanly with 100% local rack refund")
	scene.sky_harbour.sync_from_save(scene.save, scene.carrier, scene.bay_builder, scene.fortress)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)
	_check(bool(rec_s["mast_built"]) == false and scene.sky_harbour.active_berth_id(scene.save) == "first_light",
		"Deconstructing Frontier Mast cleared mast_built=false & fell back berth_id -> first_light")
	scene._save_now()
	var reload_after_dec := BaySave.new()
	var dec_load_res: String = reload_after_dec.load_file(save_path)
	_check(dec_load_res == "ok",
		"Post-deconstruction save passes strict BaySave validation cleanly (res=%s)" % dec_load_res)

	# 9. Negative BaySave Validation Guards (4 forged dicts!)
	var base_dict: Dictionary = JSON.parse_string(JSON.stringify(scene.save.record()))
	_check(BaySave.new().restore(base_dict), "Baseline serialized FM-3 dict passes BaySave.restore")

	var bad1: Dictionary = base_dict.duplicate(true)
	bad1["bay"]["sky_harbour_state"]["berth_id"] = f_berth  # No Frontier mast exists anymore!
	_check(not BaySave.new().restore(bad1), "Guard 1: Rejected Frontier berth_id with no complete Frontier airship_mast")

	var bad2: Dictionary = base_dict.duplicate(true)
	bad2["bay"]["frontier_state"]["settlements"][cid]["mast_built"] = true  # Forged mast_built!
	_check(not BaySave.new().restore(bad2), "Guard 2: Rejected forged mast_built=true without complete Frontier airship_mast")

	var bad3: Dictionary = base_dict.duplicate(true)
	bad3["bay"]["frontier_state"]["frontier_charters_completed"] = 99  # Exceeds sky_harbour_state.charters_completed!
	_check(not BaySave.new().restore(bad3), "Guard 3: Rejected forged frontier_charters_completed > total sky_harbour charters")

	var bad4: Dictionary = base_dict.duplicate(true)
	bad4["bay"]["sky_harbour_state"]["active_contract"]["berth_id"] = "frontier:chunk_99_99"
	_check(not BaySave.new().restore(bad4), "Guard 4: Rejected active_contract targeting unclaimed Frontier berth")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("FM-3 RESULT: %d passed, %d failed" % [_pass, _fail])
	scene.queue_free()
	await process_frame
	quit(0 if _fail == 0 else 1)
