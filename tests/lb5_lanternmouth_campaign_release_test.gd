extends SceneTree
## Lanternmouth Bay · Sprint LB-5 · Integrated Campaign, Competing Development Paths, Polish & Release Suite.
## Proves (100% physically conserved, zero crate conjuring):
##  1) Ordinary-input 5.1 km western flight (0 contacts) -> persistent discovery -> real seaward [E] step-ashore,
##     walk, wade-to-swim in open water, walk-back & [E] reboard across all 3 outer beaches -> Watchfire Beacon
##     relight (real 1 Scrap + 1 Fuel Drum, non-duplicating) -> 18-point HeightMapShape3D parity + physics Narrows ray sweeps
##  2) Frontier claim -> conserved Home Warehouse -> Albatross -> Staging Rack physical hauls (0 conjured crates!) ->
##     live Build Mode camera (0 runaway spin, multi-step RMB orbit hitting both pitch bounds, MMB pan, wheel zoom,
##     elevated Ochre Escarpment slope raycast) -> all 4 zones commissioned (incl. West Quarry Windmill + 110 m Quarry Funicular
##     + Heavy Cableway + Basin <-> Escarpment Skycar + CSS Sovereign Dawn ESE berth) -> Stage 3 -> return-voyage Charter
##  3) Side-by-side 4-shift Operating Week comparison from identical claimed baselines with 100% physical custody:
##     Path A (`quarry_foundry` — Ochre Ironworks: Foundry + Quarry Funicular) vs
##     Path B (`timber_fishery` — Cedarstrand Maritime Guild: Sawmill + South Beaches Fishery/Timber + 3s Skycar)
##  4) Populated historical migrations (Phase IV, MA-7, FM-4, LB-2, LB-3) + BayMain boot of migrated save +
##     real schema-level on-disk corrupt save guard (load_status=='rejected', save_blocked==true, byte-for-byte intact)
##  5) 4 unmodified 1280x720 High & Low showcase captures (cockpit approach, shoreline beach, clifftop quarry/Skycar, developed harbour).

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")
const ShoreContact = preload("res://game/shore_contact.gd")
const SkyClock = preload("res://game/sky_clock.gd")

const DT := 1.0 / 60.0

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

func _lm_world(lx: float, lz: float, y_add := 0.0) -> Vector3:
	var w := LanternmouthTerrain.local_to_world(Vector3(lx, 0.0, lz))
	return Vector3(w.x, LanternmouthTerrain.raw_floor_at(w) + y_add, w.z)

func _lm_sea_cam(lx: float, lz: float, alt_above_surf: float) -> Vector3:
	var w := LanternmouthTerrain.local_to_world(Vector3(lx, 0.0, lz))
	return Vector3(w.x, maxf(0.0, LanternmouthTerrain.raw_floor_at(w)) + alt_above_surf, w.z)

func _step_scene(scene: Node, n: int, dt := 0.05) -> void:
	for _i in n:
		scene._physics_process(dt)
	await process_frame

func _step_in(scene: Node, power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, wturn := 0.0, keys := {}) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": wturn, "sprint": false, "keys": keys,
	})

func _tap(scene: Node, code: int) -> void:
	_step_in(scene, 0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	_step_in(scene)

func _send_mouse_ev(scene: Node, ev: InputEvent) -> void:
	var was_drag: bool = scene._build_orbiting or scene._build_panning
	scene._input(ev)
	if was_drag and (ev is InputEventMouseMotion or (ev is InputEventMouseButton and not (ev as InputEventMouseButton).pressed)):
		return
	scene._unhandled_input(ev)

func _send_mouse_move(scene: Node, pos: Vector2, rel := Vector2.ZERO, mask := 0) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = rel
	ev.button_mask = mask
	_send_mouse_ev(scene, ev)

func _send_mouse_btn(scene: Node, btn: int, pressed: bool, pos := Vector2(640.0, 360.0), shift := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.shift_pressed = shift
	_send_mouse_ev(scene, ev)

func _clear_hour_clock(base_clock: float, target_hour: float) -> float:
	var cur_h := fposmod(SkyClock.DAWN_HOUR + base_clock * 24.0 / SkyClock.DAY_SECONDS, 24.0)
	var dh := fposmod(target_hour - cur_h, 24.0)
	var first_t := base_clock + dh * (SkyClock.DAY_SECONDS / 24.0)
	for k in 6:
		var cand := first_t + float(k) * SkyClock.DAY_SECONDS
		if SkyClock.squall_level(cand) <= 0.15:
			return cand
	return first_t

func _advance_to_breeze(scene: Node, ref_pos: Vector3) -> void:
	var wg := 0
	while wg < 120:
		var w_ev: Dictionary = BayPower.evaluate_windmill(ref_pos, scene.sky_clock, float(scene.clock))
		if SkyClock.squall_level(float(scene.clock)) <= 0.20 and float(w_ev.get("factor", 0.0)) >= 0.68:
			break
		wg += 1
		scene.clock += 8.0
		scene.save.clock = scene.clock

func _capture_view(scene: Node, filename: String, cam_pos: Vector3, look_at: Vector3, target_hour := 16.0, fov := 60.0, hide_radio := false) -> void:
	if capture_dir.is_empty():
		return
	var saved_clock := float(scene.clock)
	var cap_clock := _clear_hour_clock(saved_clock, target_hour) if target_hour >= 0.0 else saved_clock
	scene.set_physics_process(false)
	if DisplayServer.get_name() != "headless":
		var cur_sz := DisplayServer.window_get_size()
		if cur_sz != Vector2i(1280, 720):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1280, 720))
			await process_frame
			await process_frame
	scene.clock = cap_clock
	if hide_radio and scene.cockpit_hud != null and scene.cockpit_hud.get("radio_card") != null:
		scene.cockpit_hud.radio_card.visible = false
	var cam: Camera3D = scene.cam as Camera3D
	if cam != null:
		cam.fov = fov
		cam.look_at_from_position(cam_pos, look_at, Vector3.UP)
	var snap_xz := Vector2(cam_pos.x, cam_pos.z)
	if scene.sea_sky != null:
		scene.sea_sky.snap_sea(snap_xz)
	if scene.sea_mat != null:
		scene.sea_mat.set_shader_parameter("focus_xz", snap_xz)
	scene._update_conditions(true)
	scene._sync_world_views(0.016)
	scene._update_hud(0.016)
	if hide_radio and scene.cockpit_hud != null and scene.cockpit_hud.get("radio_card") != null:
		scene.cockpit_hud.radio_card.visible = false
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
		check(err == OK, "Saved 1280x720 showcase capture %s" % filename)
		check(img.get_width() == 1280 and img.get_height() == 720, "Showcase capture %s is 1280x720" % filename)
	scene.clock = saved_clock
	scene._update_conditions(true)
	scene.set_physics_process(true)

## 100% conserved physical staging: debits First Light Home Warehouse -> loads Albatross in <= 8-crate manifests ->
## unloads physically at Lanternmouth Staging Rack (ZERO conjured crates!).
func _stage_via_albatross(scene: Node, lm_site: String, bundle: Dictionary) -> bool:
	var rem: Dictionary = {}
	for k in bundle:
		var q := int(bundle[k])
		if q <= 0:
			continue
		var have_home := int(scene.save.resources.get(k, 0))
		if have_home < q:
			printerr("  [CONSERVATION] Home Warehouse lacks %d %s (have %d)" % [q, str(k), have_home])
			return false
		rem[str(k)] = q
	if scene.save.has_vehicle_cargo("craft"):
		printerr("  [CONSERVATION] Albatross already carries cargo before staging!")
		return false
	var prev_craft_pos: Vector3 = scene.sim.pos
	var prev_craft_wet: bool = scene.sim.wet
	scene.sim.pos = LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_WATER_LOCAL)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	scene.save.craft = scene.sim.snapshot()
	while not rem.is_empty():
		var batch: Dictionary = {}
		var used := 0
		var keys_now: Array = rem.keys()
		for k in keys_now:
			if used >= BayEngineering.VEHICLE_CARGO_CAP:
				break
			var take := mini(int(rem[k]), BayEngineering.VEHICLE_CARGO_CAP - used)
			if take <= 0:
				continue
			scene.save.resources[k] = int(scene.save.resources[k]) - take
			batch[str(k)] = take
			used += take
			var left := int(rem[k]) - take
			if left <= 0:
				rem.erase(k)
			else:
				rem[k] = left
		if batch.is_empty():
			break
		scene.save.vehicle_cargo["craft"] = {
			"lot_id": scene.save.alloc_lot_id(),
			"origin": "first_light",
			"items": batch,
			"inbound_hub": "",
			"inbound_items": {},
			"mark": "First Light -> Lanternmouth",
		}
		scene.save.sync_regional_mirror()
		var ul: Dictionary = BayEngineering.unload_vehicle_to_rack(scene.save, lm_site, "craft")
		if not bool(ul.get("ok", false)):
			printerr("  [CONSERVATION] Albatross unload to rack failed: %s" % str(ul))
			return false
	scene.sim.pos = prev_craft_pos
	scene.sim.wet = prev_craft_wet
	scene.save.craft = scene.sim.snapshot()
	return true

func _piece_cost_units(kit_id: String) -> int:
	var kp: Resource = KitCatalog.get_piece(kit_id)
	if kp == null:
		return 0
	var tot := 0
	for k in (kp.cost as Dictionary):
		tot += int((kp.cost as Dictionary)[k])
	return tot

func _place_lm_piece(scene: Node, kit_id: String, wpos: Vector3, yaw := 0.0, assert_ok := true) -> Dictionary:
	var rec: Dictionary = scene.bay_builder.place_piece(kit_id, wpos, yaw, false, scene.save)
	if assert_ok:
		check(not rec.is_empty(), "Placed %s cleanly from local Lanternmouth Staging Rack" % kit_id)
	if not rec.is_empty():
		scene.bay_builder.sync_to_save(scene.save)
		if scene.logistics != null:
			scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
		if scene.visitors != null:
			scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
		if scene.power_net != null:
			scene.power_net.step(0.05, float(scene.clock), scene.sky_clock, scene.save, scene.bay_builder)
	return rec

static func _frontier_ready_civic_state() -> Dictionary:
	return {
		"evening_pilot_id": "", "evening_rotations": 0, "evening_duty_left_s": 0.0, "evening_last_shift_run": -1,
		"evening_pending_oid": "", "last_rotation_clock": -999.0, "lit_windows": 2,
		"lee_build_state": "built", "lee_build_progress": 1.0, "lee_market_stock": 3,
		"timetable_open": true, "festival_active": true, "festival_clock": 0.0,
		"queue_board_up": false, "quieted_piece_id": "", "quieted_label": "", "recoveries_count": 0,
		"collective_budget": 120, "last_shift_restocked": 0, "civic_plots": {},
		"post_festival_choice": "compact_owner", "ambition_progress": 1, "ambition_complete": true,
		"frontier_unlocked": true, "challenges_completed": 0, "active_challenge": {},
	}

func _seed_frontier_ready_save(scene: Node, spath: String) -> void:
	scene.save_path = spath
	if FileAccess.file_exists(spath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(spath))
	scene.save = BaySave.new()
	scene.save.peaceful_harbour = false
	scene.clock = 210.0
	scene.save.clock = scene.clock
	scene.save.tier = "sky_harbour"
	scene.save.civic_state = _frontier_ready_civic_state()
	var bps: Array[String] = [
		"hangar_slip", "market_hall", "warehouse_depot", "airship_mast", "crew_bunkhouse", "tavern_hall",
		"sail_windmill", "steam_boiler_engine", "diesel_generator_engine", "flywheel_governor",
		"sawmill_station", "foundry_furnace", "machine_workshop", "ropeworks_loft",
		"skycar_drive_station", "skycar_boarding_platform", "skycar_anchor_tower",
		"funicular_station", "heavy_gantry_crane", "flak_turret_dock",
	]
	scene.save.unlocked_blueprints.assign(bps)
	# Strictly zero compacted gross: every starter scrip is backed 1:1 by a legal First Light receipt!
	scene.save.trade_income = 360
	scene.save.scrip = 240
	scene.save.receipts_compacted_gross = 0
	scene.save.record_receipt("first_light", "First Light Archipelago Ledger", {"planks": 12}, 360, 120.0, "lb5_seed_ledger")
	scene.save.fuel_drums = 10
	scene.save.fish_baskets = 4
	scene.save.cable_spools = 6
	# Tier-5 Sky Harbour First Light Home Warehouse stock (every built Lanternmouth crate is physically debited & hauled via Albatross!)
	scene.save.resources["planks"] = 90
	scene.save.resources["fittings"] = 40
	scene.save.resources["brass"] = 24
	scene.save.resources["driftwood"] = 40
	scene.save.resources["scrap"] = 44
	scene.save.resources["volcanic_ore"] = 12
	scene.save.resources["caldera_silk"] = 10
	scene.save.resources["ingot_metal"] = 24
	scene.save.resources["gears"] = 18
	scene.save.resources["shafts"] = 12
	scene.save.resources["reinforced_cable"] = 16
	scene.save.resources["rope"] = 30
	# Build two accessible First Light Crew Bunkhouses (4 berths for 3 crew) on Old Wharf so zero false bed-path warnings appear!
	scene.bay_builder.place_piece("crew_bunkhouse", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("crew_bunkhouse", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 32.0), 0.0, true, scene.save)
	scene.bay_builder.sync_to_save(scene.save)
	scene.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigger", "job": "rigging"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Mechanic", "job": "mechanic"},
		{"id": "crew_ivo", "name": "Bosun Ivo", "role": "Gunner", "job": "gunner"},
	]
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
	scene.visitors.sync_residents(scene.save, scene.bay_builder)

func _boot_scene(spath: String) -> Node:
	var scene := BayMainScene.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = spath
	scene.no_save = false
	scene.force_low_cli = low_mode
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame
	if low_mode and scene.has_method("apply_low_preset"):
		scene.apply_low_preset()
	return scene

## Runs a clean, 100%-conserved 4-shift comparative operating week from an identical claimed Lanternmouth baseline!
## Path A (`quarry_foundry`): Foundry Furnace + Inertial Flywheel Governor + West Quarry Windmill + South Wharf (`20u`) -> Ochre Ore/Ingots (`0` squall jams).
## Path B (`timber_fishery`): Sawmill Station + South Beaches Wharf + Boosted Cedarstrand Timber/Fishery + 3s Skycar.
func _run_charter_week(path_id: String) -> Dictionary:
	var spath := "user://lb5-week-%s-%d.json" % [path_id, OS.get_process_id()]
	var sc := await _boot_scene(spath)
	_seed_frontier_ready_save(sc, spath)
	var basin_p := _lm_world(81.0, -124.2, 0.2)
	sc.mode = "foot"
	sc.pilot_walk.pos = basin_p
	sc.sim.pos = LanternmouthTerrain.local_to_world(Vector3(76.0, 0.9, -102.0))
	sc.sim.speed = 0.0
	sc.sim.wet = true
	sc.save.craft = sc.sim.snapshot()
	sc.skiff.pos = LanternmouthTerrain.local_to_world(Vector3(64.0, 0.0, -112.0))
	sc.save.skiff = sc.skiff.snapshot()
	await _step_scene(sc, 6)

	# Identical claimed baseline (same claim, 4 surveyed anchors, shared Galewatch + Basin Windmills & Basin <-> Escarpment Skycar!)
	var cl_w: Dictionary = sc.frontier_content.interact_f(basin_p, 24.0, sc.save, false)
	check(bool(cl_w.get("ok", false)), "Week(%s): Claimed Lanternmouth cleanly" % path_id)
	BayEngineering.sync_frontier_sites(sc.save)
	var lm_site := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	sc.visitors.rebuild_nav_graph(sc.bay, sc.bay_builder, sc.save)
	for za in LanternmouthController.ZONE_ANCHORS:
		var zp := LanternmouthController.zone_anchor_world_pos(str(za["id"]))
		sc.lanternmouth.interact_f(zp + Vector3(0.0, 0.2, 0.0), "foot", sc.save, sc.clock, sc.frontier.get_lanternmouth_node())

	# Physically haul shared baseline kits via Albatross from First Light Home Warehouse (ZERO deposit_crate_to_rack!)
	check(_stage_via_albatross(sc, lm_site, {"planks": 6, "rope": 4, "scrap": 2}), "Week(%s): Hauled shared Windmill kit via Albatross" % path_id)
	var m_gw := _place_lm_piece(sc, "sail_windmill", _lm_world(-14.4, -345.6), 0.0, true)
	var m_ba := _place_lm_piece(sc, "sail_windmill", _lm_world(78.5, -130.0), 0.0, true)
	check(_stage_via_albatross(sc, lm_site, {"planks": 10, "ingot_metal": 2, "gears": 2, "fittings": 3, "brass": 1, "rope": 2, "scrap": 1}), "Week(%s): Hauled Skycar Wave A via Albatross" % path_id)
	var drv_a := _place_lm_piece(sc, "skycar_drive_station", _lm_world(74.0, -130.0), 0.0, true)
	_place_lm_piece(sc, "skycar_boarding_platform", _lm_world(78.0, -128.0), 0.0, true)
	_place_lm_piece(sc, "sail_windmill", _lm_world(-29.2, -90.0), 0.0, true)
	check(_stage_via_albatross(sc, lm_site, {"planks": 11, "ingot_metal": 6, "gears": 2, "fittings": 5, "brass": 1}), "Week(%s): Hauled Skycar Wave B via Albatross" % path_id)
	_place_lm_piece(sc, "skycar_anchor_tower", _lm_world(24.0, -108.0), 0.0, true)
	_place_lm_piece(sc, "skycar_anchor_tower", _lm_world(-6.0, -98.0), 0.0, true)
	var drv_b := _place_lm_piece(sc, "skycar_drive_station", _lm_world(-26.0, -90.0), 0.0, true)
	_place_lm_piece(sc, "skycar_boarding_platform", _lm_world(-22.0, -88.0), 0.0, true)
	check(_stage_via_albatross(sc, lm_site, {"reinforced_cable": 2, "fittings": 1}), "Week(%s): Hauled Skycar cable via Albatross" % path_id)
	var add_sc: Dictionary = sc.skycars.add_line(str(drv_a["id"]), str(drv_b["id"]), sc.save, sc.bay_builder, sc.visitors.nav_graph, _lm_world(74.0, -130.0), false)
	var sc_lid := str((add_sc.get("line", {}) as Dictionary).get("id", ""))
	_advance_to_breeze(sc, _lm_world(78.5, -130.0))
	await _step_scene(sc, 6)
	sc.skycars.start_test_run(sc_lid, sc.save, sc.bay_builder, sc.power_net, sc.visitors.nav_graph, float(sc.clock), sc.sky_clock)
	await _step_scene(sc, 180, 0.1)
	var sc_line := BaySkycars._line_by_id(sc.save, sc_lid)

	# Assign identical 3 Pioneers: Maren (Skycar Op), Tomas (Station Staff), Ivo (Commuter)
	for pid_c in ["crew_maren", "crew_tomas", "crew_ivo"]:
		FrontierContent.add_pioneer_crew(sc.save, pid_c)
	for cn in sc.visitors._crew_nodes:
		var cid_n := str(cn.get("id", ""))
		if cid_n == "crew_maren":
			cn["pos"] = _lm_world(74.0, -129.0)
		elif cid_n == "crew_tomas":
			cn["pos"] = _lm_world(82.0, -127.0)
		elif cid_n == "crew_ivo":
			cn["pos"] = _lm_world(78.0, -128.0)
		if cn.get("node") is Node3D:
			(cn["node"] as Node3D).position = cn["pos"]
	sc.visitors.rebuild_nav_graph(sc.bay, sc.bay_builder, sc.save)
	sc.skycars.assign_operator(sc_lid, "crew_maren", sc.save, sc.bay_builder, sc.visitors.nav_graph)

	# Path-specific industrial machinery & zone development (exact KitCatalog costs hauled physically via Albatross!)
	var path_build_units := 0
	var station_pid := ""
	if path_id == "quarry_foundry":
		# Foundry Furnace (7u) + Inertial Flywheel Governor (5u — buffers 50 Tq heavy load through wind lulls!) + West Quarry Windmill (6u) + South Wharf (2u) = 20u heavy industrial investment
		check(_stage_via_albatross(sc, lm_site, {"planks": 7, "scrap": 8, "fittings": 1, "rope": 2, "driftwood": 2}), "Week(quarry): Hauled Foundry + Inertial Flywheel + Quarry Windmill kit via Albatross")
		var f_rec := _place_lm_piece(sc, "foundry_furnace", _lm_world(81.8, -130.0), 0.0, true)
		_place_lm_piece(sc, "flywheel_governor", _lm_world(78.5, -133.2), 0.0, true)
		_place_lm_piece(sc, "sail_windmill", _lm_world(-52.0, -84.6), 0.0, true)
		_place_lm_piece(sc, "wharf_deck", _lm_world(70.2, 198.0), 0.0, true)
		station_pid = str(f_rec.get("id", ""))
		path_build_units = _piece_cost_units("foundry_furnace") + _piece_cost_units("flywheel_governor") + _piece_cost_units("sail_windmill") + _piece_cost_units("wharf_deck")
		_advance_to_breeze(sc, _lm_world(78.5, -130.0))
		await _step_scene(sc, 40, 0.1)
	else:
		# Sawmill Station (3 pl, 2 sc = 5u) + South Wharf (2 dw = 2u) = 7u leaner maritime investment!
		check(_stage_via_albatross(sc, lm_site, {"planks": 3, "scrap": 2, "driftwood": 2}), "Week(timber): Hauled Sawmill + South Wharf kit via Albatross")
		var s_rec := _place_lm_piece(sc, "sawmill_station", _lm_world(81.8, -130.0), 0.0, true)
		_place_lm_piece(sc, "wharf_deck", _lm_world(70.2, 198.0), 0.0, true)
		station_pid = str(s_rec.get("id", ""))
		path_build_units = _piece_cost_units("sawmill_station") + _piece_cost_units("wharf_deck")
	var unused_rack := BayEngineering.rack_total_count(sc.save, lm_site)
	check(unused_rack == 0, "Week(%s): Exact KitCatalog material conservation (0 leftover rack crates, got %d)" % [path_id, unused_rack])
	var _keep_m := [m_gw, m_ba]

	# Sign chosen Charter via live Harbour Desk [F] -> [Q] or [W], depart > 1.8 km, and return to realize it!
	sc.pilot_walk.pos = LanternmouthController.harbour_desk_world_pos() + Vector3(0.0, 0.2, 0.8)
	_tap(sc, KEY_F)
	_tap(sc, KEY_Q if path_id == "quarry_foundry" else KEY_W)
	_tap(sc, KEY_ESCAPE)
	sc.pilot_walk.pos = Vector3(-1800.0, 15.0, 750.0)
	await _step_scene(sc, 6)
	sc.pilot_walk.pos = _lm_world(84.0, -124.0, 0.2)
	await _step_scene(sc, 8)

	var lm_n: Node3D = sc.frontier.get_lanternmouth_node()
	var nav_m := lm_n.find_child("LanternmouthNavMarkers", false, false) as Node3D if lm_n != null else null
	var cq_vis := (nav_m.find_child("LanternmouthCharterQuarryFoundry", false, false) as Node3D).visible if nav_m != null else false
	var ct_vis := (nav_m.find_child("LanternmouthCharterTimberFishery", false, false) as Node3D).visible if nav_m != null else false

	# Run 4 distinct shifts strictly from finite local deposits, real powered machinery (ZERO Hand-Crank Fallback!), & real Skycar commuting!
	var quarry_exports := 0
	var timber_fish_exports := 0
	var trade_gross := 0
	var import_spend := 0
	var pre_trips := int(sc_line.get("trips_completed", 0))
	var pre_fares := int(sc_line.get("fares_collected", 0))
	var timber_cap_shift := LanternmouthController.zone_deposit_charges_left(sc.save, "lanternmouth_timber")
	var fish_cap_shift := LanternmouthController.zone_deposit_charges_left(sc.save, "lanternmouth_fish")
	var coke_price := LanternmouthController.trade_order_price(sc.save, "import_coal_coke")
	var silk_price := LanternmouthController.trade_order_price(sc.save, "import_caldera_silk")
	var all_shifts_ok := true
	var fish_harvested := 0
	var weather_jams := 0

	for sh_i in 4:
		_advance_to_breeze(sc, _lm_world(78.5, -130.0))
		await _step_scene(sc, 4)
		# Track genuine squall overload jams (Path A's Inertial Flywheel buffers through squalls; Path B's unbuffered Sawmill trips 1 squall jam & recovers cleanly back onto full Windmill torque!)
		if bool((sc.power_net.node_status.get(station_pid, {}) as Dictionary).get("jammed", false)):
			weather_jams += 1
			sc.power_net.interact_piece(station_pid, sc.save, sc.bay_builder)  # Clear jam -> fallback
			sc.power_net.interact_piece(station_pid, sc.save, sc.bay_builder)  # Disengage fallback -> full mechanical Windmill power
			await _step_scene(sc, 4)
		# Verify station is NOT on 0.45x Hand-Crank Fallback (running on full mechanical Windmill torque!)
		var is_hc := bool((sc.save.power_state.get("manual_override", {}) as Dictionary).get(station_pid, false))
		if is_hc:
			all_shifts_ok = false
		if path_id == "quarry_foundry":
			# Mine real finite Ochre Quarry vein (4 units -> exact 3 volcanic_ore + 1 scrap) -> import discounted Coal Coke (11s) -> smelt & export!
			for _m in 4:
				var m_u := BayEngineering.consume_one_deposit_unit(sc.save, lm_site)
				if not m_u.is_empty():
					BayEngineering.deposit_crate_to_rack(sc.save, lm_site, m_u, 1)
				else:
					all_shifts_ok = false
			var imp_r := LanternmouthController.execute_trade_order(sc.save, "import_coal_coke", sc.clock)
			if not bool(imp_r.get("ok", false)):
				all_shifts_ok = false
			else:
				import_spend += int(imp_r.get("cost", 0))
			var lb_q := BayIndustry.load_batch(sc.save, sc.bay_builder, station_pid)
			if not bool(lb_q.get("ok", false)):
				printerr("  [PathA sh=%d] load_batch FAIL: %s" % [sh_i, str(lb_q)])
				all_shifts_ok = false
			for _sm in 140:
				sc._physics_process(0.1)
				var st_q: Dictionary = sc.save.industry_stations.get(station_pid, {}) as Dictionary
				if (st_q.get("output_rack", []) as Array).size() >= 3:
					break
			await process_frame
			var col_q := BayIndustry.collect_output(sc.save, sc.bay_builder, station_pid)
			if not bool(col_q.get("ok", false)):
				printerr("  [PathA sh=%d] collect_output FAIL: %s st=%s pw=%s staff=%s" % [sh_i, str(col_q), str(sc.save.industry_stations.get(station_pid, {})), str(sc.power_net.node_status.get(station_pid, {})), str(sc.industry.staffed_by.get(station_pid, ""))])
				all_shifts_ok = false
			var e_ore := LanternmouthController.execute_trade_order(sc.save, "export_quarry_ore", sc.clock)
			if bool(e_ore.get("ok", false)):
				quarry_exports += 2
				trade_gross += int(e_ore.get("gross", 0))
			else:
				printerr("  [PathA sh=%d] export_quarry_ore FAIL: %s" % [sh_i, str(e_ore)])
				all_shifts_ok = false
			var e_ing := LanternmouthController.execute_trade_order(sc.save, "export_ingot_metal", sc.clock)
			if bool(e_ing.get("ok", false)):
				quarry_exports += 2
				trade_gross += int(e_ing.get("gross", 0))
			else:
				printerr("  [PathA sh=%d] export_ingot_metal FAIL: %s" % [sh_i, str(e_ing)])
				all_shifts_ok = false
		else:
			# Harvest real finite Cedarstrand Timber (4 finite charges -> driftwood/planks into local rack) & South Basin Fishery via real [F] interact_f!
			for _t in 4:
				var t_u := LanternmouthController.consume_zone_deposit_unit(sc.save, "lanternmouth_timber")
				if not t_u.is_empty():
					BayEngineering.deposit_crate_to_rack(sc.save, lm_site, t_u, 1)
				else:
					all_shifts_ok = false
			var fsh_p := LanternmouthController.south_deposit_world_pos("lanternmouth_fish") + Vector3(0.0, 0.2, 0.0)
			for _f in 2:
				var fh_r: Dictionary = sc.lanternmouth.interact_f(fsh_p, "foot", sc.save, sc.clock, sc.frontier.get_lanternmouth_node())
				if bool(fh_r.get("ok", false)):
					fish_harvested += 1
				else:
					all_shifts_ok = false
			if sh_i == 0:
				var imp_s := LanternmouthController.execute_trade_order(sc.save, "import_caldera_silk", sc.clock)
				if bool(imp_s.get("ok", false)):
					import_spend += int(imp_s.get("cost", 0))
				else:
					all_shifts_ok = false
			var lb_t := BayIndustry.load_batch(sc.save, sc.bay_builder, station_pid)
			if not bool(lb_t.get("ok", false)):
				printerr("  [PathB sh=%d] load_batch FAIL: %s" % [sh_i, str(lb_t)])
				all_shifts_ok = false
			for _sm in 140:
				sc._physics_process(0.1)
				var st_t: Dictionary = sc.save.industry_stations.get(station_pid, {}) as Dictionary
				if (st_t.get("output_rack", []) as Array).size() >= 2:
					break
			await process_frame
			var col_t := BayIndustry.collect_output(sc.save, sc.bay_builder, station_pid)
			if not bool(col_t.get("ok", false)):
				printerr("  [PathB sh=%d] collect_output FAIL: %s st=%s pw=%s" % [sh_i, str(col_t), str(sc.save.industry_stations.get(station_pid, {})), str(sc.power_net.node_status.get(station_pid, {}))])
				all_shifts_ok = false
			var e_pl := LanternmouthController.execute_trade_order(sc.save, "export_timber_planks", sc.clock)
			if bool(e_pl.get("ok", false)):
				timber_fish_exports += 2
				trade_gross += int(e_pl.get("gross", 0))
			else:
				printerr("  [PathB sh=%d] export_timber_planks FAIL: %s" % [sh_i, str(e_pl)])
				all_shifts_ok = false
			var e_fi := LanternmouthController.execute_trade_order(sc.save, "export_fish_catch", sc.clock)
			if bool(e_fi.get("ok", false)):
				timber_fish_exports += 2
				trade_gross += int(e_fi.get("gross", 0))
			else:
				printerr("  [PathB sh=%d] export_fish_catch FAIL: %s" % [sh_i, str(e_fi)])
				all_shifts_ok = false

		# Let Pioneer #3 complete >= 1 Skycar crossing per shift!
		var trip_start := int(sc_line.get("trips_completed", 0))
		for _c in 240:
			sc._physics_process(0.1)
			if int(sc_line.get("trips_completed", 0)) > trip_start:
				break
		if sh_i < 3:
			sc.clock = maxf(float(sc.clock) + 4.0, float(sc.save.shift_next_clock) + 4.0)
			sc.save.clock = sc.clock
			await _step_scene(sc, 4)

	var week_trips := int(sc_line.get("trips_completed", 0)) - pre_trips
	var week_fares := int(sc_line.get("fares_collected", 0)) - pre_fares
	var save_ok: bool = (sc.save.save_file(spath) == OK)
	var rel := BaySave.new()
	var rel_ok: bool = (rel.load_file(spath) == "ok")
	var out := {
		"path": path_id,
		"build_units": path_build_units,
		"charter_realized": LanternmouthController.is_charter_realized(sc.save),
		"cq_vis": cq_vis,
		"ct_vis": ct_vis,
		"stage": LanternmouthController.harbour_stage(sc.save),
		"quarry_exports": quarry_exports,
		"timber_fish_exports": timber_fish_exports,
		"fish_harvested": fish_harvested,
		"weather_jams": weather_jams,
		"trade_gross": trade_gross,
		"import_spend": import_spend,
		"coke_price": coke_price,
		"silk_price": silk_price,
		"timber_cap_shift": timber_cap_shift,
		"fish_cap_shift": fish_cap_shift,
		"week_trips": week_trips,
		"week_fares": week_fares,
		"fare_per_trip": float(week_fares) / float(maxi(1, week_trips)),
		"scrip": int(sc.save.scrip),
		"trade_income": int(sc.save.trade_income),
		"compacted_gross": int(sc.save.receipts_compacted_gross),
		"all_shifts_ok": all_shifts_ok,
		"save_ok": save_ok and rel_ok,
		"staff_exclusive": str(sc.industry.staffed_by.get(station_pid, "")) == "crew_tomas" and str(sc_line.get("operator_id", "")) == "crew_maren",
	}
	sc.queue_free()
	await process_frame
	if FileAccess.file_exists(spath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(spath))
	return out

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

func _play_lanternmouth_campaign(scene: Node, main_save: String, commuter_id := "crew_ivo") -> void:
	# ------------------------------------------------------------------
	# PART 1: Ordinary-Input Western Flight, Discovery, Real Outer-Beach Walk/Swim/Reboard & Collision Parity!
	# ------------------------------------------------------------------
	var narrows_w := LanternmouthTerrain.local_to_world(LanternmouthTerrain.NARROWS_HARBOUR_LOCAL)
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = FirstLightBay.CENTER + Vector3(0.0, 92.0, -90.0)
	scene.sim.wet = false
	scene.sim.speed = 46.0
	scene.sim.throttle = 0.90
	scene.sim.yaw = atan2(narrows_w.x - scene.sim.pos.x, -(narrows_w.z - scene.sim.pos.z))
	scene._update_conditions(true)

	var flight_contacts := 0
	var discovered_in_flight := false
	for _fi in 7200:
		var pn: Vector3 = scene.sim.pos
		var dx: float = narrows_w.x - pn.x
		var dz: float = narrows_w.z - pn.z
		var dist_n := Vector2(dx, dz).length()
		var yaw_err := wrapf(atan2(dx, -dz) - scene.sim.yaw, -PI, PI)
		var turn_cmd := clampf(yaw_err * 2.0, -1.0, 1.0)
		var target_alt := 92.0 if dist_n > 650.0 else 34.0
		var nose_cmd := clampf((target_alt - pn.y) * 0.045 - scene.sim.pitch * 1.4, -0.45, 0.45)
		var prev_p: Vector3 = scene.sim.pos
		var prev_y: float = scene.sim.yaw
		_step_in(scene, 0.95, nose_cmd, turn_cmd)
		if not scene.shore.aircraft_motion(prev_p, scene.sim.pos - prev_p, scene.sim.yaw, prev_y).is_empty():
			flight_contacts += 1
		if LanternmouthController.is_discovered(scene.save):
			discovered_in_flight = true
			if dist_n <= 130.0:
				break
	check(discovered_in_flight, "1. Continuous real-controls 5.1 km western flight discovered Lanternmouth Bay")
	check(flight_contacts == 0, "1. Zero shore/cliff contacts across 5.1 km flight from First Light into The Lantern Narrows (got %d)" % flight_contacts)
	check("survey_headlands" in (scene.save.lanternmouth_state["early_jobs_done"] as Array), "1. Early survey_headlands job settled (+18s)")

	# All-Coastline HeightMapShape3D Physics Collision Parity + Open-Channel Physics Ray Sweeps (zero invisible walls!)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var coast_pts := [
		Vector2(LanternmouthTerrain.NORTH_BEACH_LOCAL.x, LanternmouthTerrain.NORTH_BEACH_LOCAL.z),
		Vector2(LanternmouthTerrain.NORTH_BEACH_LOCAL.x + 12.0, LanternmouthTerrain.NORTH_BEACH_LOCAL.z + 8.0),
		Vector2(LanternmouthTerrain.WEST_BEACH_LOCAL.x, LanternmouthTerrain.WEST_BEACH_LOCAL.z),
		Vector2(LanternmouthTerrain.WEST_BEACH_LOCAL.x + 10.0, LanternmouthTerrain.WEST_BEACH_LOCAL.z - 8.0),
		Vector2(LanternmouthTerrain.SOUTH_BEACH_LOCAL.x, LanternmouthTerrain.SOUTH_BEACH_LOCAL.z),
		Vector2(LanternmouthTerrain.SOUTH_BEACH_LOCAL.x + 10.0, LanternmouthTerrain.SOUTH_BEACH_LOCAL.z - 10.0),
		Vector2(LanternmouthTerrain.SOUTH_COVE_LOCAL.x, LanternmouthTerrain.SOUTH_COVE_LOCAL.z),
		Vector2(LanternmouthTerrain.INNER_BAY_SHORE_LOCAL.x, LanternmouthTerrain.INNER_BAY_SHORE_LOCAL.z),
		Vector2(88.2, -124.2), Vector2(98.0, -144.0),
		Vector2(LanternmouthTerrain.WATCHFIRE_HEAD_LOCAL.x, LanternmouthTerrain.WATCHFIRE_HEAD_LOCAL.z),
		Vector2(LanternmouthTerrain.REDSTONE_POINT_LOCAL.x, LanternmouthTerrain.REDSTONE_POINT_LOCAL.z),
		Vector2(LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL.x, LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL.z),
		Vector2(LanternmouthTerrain.WEST_QUARRY_UPPER_LOCAL.x, LanternmouthTerrain.WEST_QUARRY_UPPER_LOCAL.z),
		Vector2(LanternmouthTerrain.NORTH_CLIFFS_LOCAL.x, LanternmouthTerrain.NORTH_CLIFFS_LOCAL.z),
		Vector2(24.0, -108.0), Vector2(-6.0, -98.0), Vector2(-26.0, -90.0),
	]
	var max_coll_err := 0.0
	var coll_hits := 0
	for cp in coast_pts:
		var cw := LanternmouthTerrain.local_to_world(Vector3(cp.x, 0.0, cp.y))
		var rf := LanternmouthTerrain.raw_floor_at(cw)
		var q := PhysicsRayQueryParameters3D.create(Vector3(cw.x, rf + 60.0, cw.z), Vector3(cw.x, rf - 40.0, cw.z), ShoreContact.TERRAIN)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			coll_hits += 1
			max_coll_err = maxf(max_coll_err, absf(float((hit["position"] as Vector3).y) - rf))
	check(coll_hits == coast_pts.size() and max_coll_err <= 0.03, "1. All-coastline HeightMapShape3D parity <= 0.03 m across %d shores/headlands (hits=%d, max_err=%.4f m)" % [coast_pts.size(), coll_hits, max_coll_err])

	# Verify open eastern Narrows channel via BOTH heightfield AND live physics horizontal ray sweeps (waterline & flight alt)!
	var narrows_clear := true
	for n_off in [Vector2(380.0, -47.0), Vector2(310.0, -47.0), Vector2(274.0, -47.0), Vector2(76.0, -102.0)]:
		var nw := LanternmouthTerrain.local_to_world(Vector3(n_off.x, 0.0, n_off.y))
		if LanternmouthTerrain.raw_floor_at(nw) > -1.0:
			narrows_clear = false
	for sweep_y in [2.0, 18.0, 38.0]:
		var ray_from := LanternmouthTerrain.local_to_world(Vector3(410.0, sweep_y, -47.0))
		var ray_to := LanternmouthTerrain.local_to_world(Vector3(145.0, sweep_y, -60.0))
		var rh: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(ray_from, ray_to, 0x7FFFFFFF))
		if not rh.is_empty():
			narrows_clear = false
	check(narrows_clear, "1. Open eastern Lantern Narrows channel is deep & clear of invisible physics walls (waterline + flight rays)")

	# Real Outer-Beach Walk / Wade / Swim / Reboard via actual KEY_E & walk inputs in genuine open sea (floor < 0.0)!
	var beach_runs := [
		["galewatch_strand", "Galewatch Strand", LanternmouthTerrain.NORTH_BEACH_LOCAL, Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0)],
		["saltcreek_strand", "Saltcreek Strand", LanternmouthTerrain.WEST_BEACH_LOCAL, Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)],
		["cedarstrand_cove", "Cedarstrand Cove", LanternmouthTerrain.SOUTH_BEACH_LOCAL, Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0)],
	]
	for br in beach_runs:
		var bid := str(br[0])
		var bname := str(br[1])
		var bloc: Vector3 = br[2] as Vector3
		var sea_dir: Vector3 = br[3] as Vector3
		var land_dir: Vector3 = br[4] as Vector3
		var b_w := LanternmouthTerrain.local_to_world(bloc)
		var park_w := Vector3(b_w.x + sea_dir.x * 24.0, 0.9, b_w.z + sea_dir.z * 24.0)
		check(LanternmouthTerrain.raw_floor_at(park_w) < -0.5, "1. Seaplane offshore anchorage at %s is genuine open water (floor=%.2f m)" % [bname, LanternmouthTerrain.raw_floor_at(park_w)])
		scene.mode = "craft"
		scene.pilot_walk.exit()
		scene.sim.pos = park_w
		scene.sim.wet = true
		scene.sim.speed = 0.0
		scene.sim.throttle = 0.0
		scene.sim.yaw = atan2(land_dir.x, -land_dir.z)
		_step_in(scene)
		_tap(scene, KEY_E)
		check(scene.mode == "foot" and not scene.shore.under_terrain(scene.pilot_walk.pos + Vector3.UP * 0.65), "1. Real [E] stepped ashore cleanly onto %s without clipping" % bname)

		if bid == "galewatch_strand" and not capture_dir.is_empty():
			# Capture 2: Unobstructed seaward shoreline view above open water (cam_y - floor = +9 m!) showing aviator, cairn, pennant, moored Albatross & ochre cliffs!
			var cam_b := LanternmouthTerrain.local_to_world(Vector3(-128.0, 6.8, -422.0))
			check(cam_b.y - LanternmouthTerrain.raw_floor_at(cam_b) >= 4.0, "1. lb5-02 shoreline camera sits strictly above terrain/water (clr=%.2f m)" % (cam_b.y - LanternmouthTerrain.raw_floor_at(cam_b)))
			scene.pilot_walk.yaw = 0.45
			scene.pilot_walk.rotation.y = -scene.pilot_walk.yaw
			await _capture_view(scene, "lb5-02-shoreline-beach-traversal.png", cam_b, b_w + Vector3(6.0, 2.2, 2.0), 15.8)

		# Walk seaward under real input -> wade -> swim in open water -> wade back onto dry sand -> real [E] reboard!
		var saw_wade := false
		var saw_swim := false
		var swim_water_ok := false
		scene.pilot_walk.yaw = atan2(sea_dir.x, -sea_dir.z)
		for _wi in 260:
			_step_in(scene, 0.0, 0.0, 0.0, 1.0, 0.0)
			if scene.pilot_walk.is_wading:
				saw_wade = true
			if scene.pilot_walk.travel_state == "swim":
				saw_swim = true
				swim_water_ok = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos) < 0.0
				break
		check(saw_wade and saw_swim and swim_water_ok, "1. Walk -> wade -> swim triggered in genuine open sea off %s" % bname)
		# Swim close to moored Albatross & press real [E] to reboard!
		scene.pilot_walk.yaw = atan2(park_w.x - scene.pilot_walk.pos.x, -(park_w.z - scene.pilot_walk.pos.z))
		for _ri in 120:
			if scene.near_craft():
				break
			_step_in(scene, 0.0, 0.0, 0.0, 1.0, 0.0)
		_tap(scene, KEY_E)
		check(scene.mode == "craft", "1. Real [E] reboarded Albatross cleanly from open water off %s" % bname)
	check("chart_three_beaches" in (scene.save.lanternmouth_state["early_jobs_done"] as Array), "1. All 3 beaches charted -> chart_three_beaches settled (+34s)")

	# Relight Watchfire Head Lighthouse spending real 1 Scrap + 1 Fuel Drum!
	var wf_w := _lm_world(LanternmouthTerrain.WATCHFIRE_HEAD_LOCAL.x, LanternmouthTerrain.WATCHFIRE_HEAD_LOCAL.z, 0.2)
	scene.mode = "foot"
	scene.pilot_walk.enter(wf_w, 0.0, "pontoon", "Watchfire Head", wf_w, Vector2(12000.0, 12000.0), wf_w.y, scene.sim.pos)
	var pre_scrap_wf := int(scene.save.resources["scrap"])
	var pre_drums_wf := int(scene.save.fuel_drums)
	_tap(scene, KEY_F)
	check(bool(scene.save.lanternmouth_state.get("beacon_lit", false)), "1. Relit Watchfire Head Lighthouse via [F]")
	check(int(scene.save.resources["scrap"]) == pre_scrap_wf - 1 and int(scene.save.fuel_drums) == pre_drums_wf - 1, "1. Beacon relight spent exact 1 Scrap + 1 Fuel Drum")
	check("relight_watchfire" in (scene.save.lanternmouth_state["early_jobs_done"] as Array), "1. relight_watchfire early job settled (+28s)")
	var scrip_after_wf := int(scene.save.scrip)
	_tap(scene, KEY_F)
	check(int(scene.save.scrip) == scrip_after_wf, "1. Repeat [F] at Watchfire Beacon awards 0 duplicate scrip")

	# ------------------------------------------------------------------
	# PART 2: Claim, Conserved Physical Cargo Hauls, Build Camera/Slope Snapping & 4-Zone Stage 3!
	# ------------------------------------------------------------------
	var basin_p := _lm_world(81.0, -124.2, 0.2)
	scene.pilot_walk.pos = basin_p
	scene.sim.pos = LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_WATER_LOCAL)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	scene.save.craft = scene.sim.snapshot()
	await _step_scene(scene, 4)

	var claim_r: Dictionary = scene.frontier_content.interact_f(basin_p, 24.0, scene.save, false)
	check(bool(claim_r.get("ok", false)), "2. Claimed Lanternmouth Bay via Frontier progression")
	BayEngineering.sync_frontier_sites(scene.save)
	var lm_site := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)

	for za in LanternmouthController.ZONE_ANCHORS:
		var zp := LanternmouthController.zone_anchor_world_pos(str(za["id"]))
		scene.pilot_walk.pos = zp + Vector3(0.0, 0.2, 0.0)
		_tap(scene, KEY_F)
	check((scene.save.lanternmouth_state["surveyed_anchors"] as Array).size() == 4, "2. Surveyed all 4 Lanternmouth zone anchors via [F]")

	# Live Build Mode Camera (Zero Spin, Multi-Step RMB Orbit hitting BOTH Pitch Bounds, MMB Pan, Wheel Zoom, Elevated Slope Raycast!)
	var wq_rim := _lm_world(LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL.x, LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL.z, 0.15)
	scene.pilot_walk.pos = wq_rim
	scene.pilot_walk.floor_y = wq_rim.y
	scene.pilot_walk.position = wq_rim
	_tap(scene, KEY_B)
	check(scene.build_mode, "2. Entered Build Mode [B] cleanly on Ochre Escarpment slope")
	for _bm in 15:
		_step_in(scene)
	_send_mouse_move(scene, Vector2(640.0, 380.0))
	var yaw_rest0: float = scene._build_cam_yaw
	for _rest in 30:
		_step_in(scene)
	check(absf(wrapf(scene._build_cam_yaw - yaw_rest0, -PI, PI)) < 0.001, "2. Build camera has ZERO runaway spin when mouse rests")
	# Multi-step RMB Orbit + multi-step pitch down to MAX_PITCH and up to MIN_PITCH!
	_send_mouse_btn(scene, MOUSE_BUTTON_RIGHT, true, Vector2(640.0, 360.0))
	for _orbi in 3:
		_send_mouse_move(scene, Vector2(700.0 + float(_orbi) * 20.0, 360.0), Vector2(60.0, 0.0), MOUSE_BUTTON_MASK_RIGHT)
	for _pmax in 5:
		_send_mouse_move(scene, Vector2(760.0, 460.0), Vector2(0.0, 75.0), MOUSE_BUTTON_MASK_RIGHT)
	var hit_max_p := absf(scene._build_cam_pitch - scene.BUILD_CAM_MAX_PITCH) <= 0.01
	for _pmin in 8:
		_send_mouse_move(scene, Vector2(760.0, 260.0), Vector2(0.0, -75.0), MOUSE_BUTTON_MASK_RIGHT)
	var hit_min_p := absf(scene._build_cam_pitch - scene.BUILD_CAM_MIN_PITCH) <= 0.01
	_send_mouse_btn(scene, MOUSE_BUTTON_RIGHT, false, Vector2(760.0, 260.0))
	check(absf(wrapf(scene._build_cam_yaw - yaw_rest0, -PI, PI)) > 0.45, "2. Multi-step RMB drag smoothly orbited Lanternmouth build camera")
	check(hit_max_p and hit_min_p, "2. Build camera pitch strictly clamped at BOTH MAX (%.2f) and MIN (%.2f) bounds" % [scene.BUILD_CAM_MAX_PITCH, scene.BUILD_CAM_MIN_PITCH])
	# MMB Pan + Wheel Zoom
	var dist0: float = scene._build_cam_dist
	_send_mouse_btn(scene, MOUSE_BUTTON_MIDDLE, true, Vector2(640.0, 360.0))
	_send_mouse_move(scene, Vector2(720.0, 320.0), Vector2(80.0, -40.0), MOUSE_BUTTON_MASK_MIDDLE)
	_send_mouse_btn(scene, MOUSE_BUTTON_MIDDLE, false, Vector2(720.0, 320.0))
	check(scene._build_cam_pan.length() > 0.1 and scene._build_cam_pan.length() <= scene.BUILD_CAM_MAX_PAN + 0.01, "2. MMB pan moved build focus smoothly within bounds")
	_send_mouse_btn(scene, MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(640.0, 360.0))
	_send_mouse_btn(scene, MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(640.0, 360.0))
	check(scene._build_cam_dist > dist0 and scene._build_cam_dist <= scene.BUILD_CAM_MAX_DIST, "2. Mouse wheel zoomed build camera cleanly within bounds")
	# Elevated Ochre Escarpment slope raycast check (proving real terrain hit > 5 m, NOT flat plane fallback!)
	scene.cam.look_at_from_position(wq_rim + Vector3(14.0, 14.0, 14.0), wq_rim, Vector3.UP)
	await physics_frame
	var rc_lm: Dictionary = scene.raycast_build_cursor(scene.get_viewport().get_visible_rect().size * 0.5, 42.0)
	var rc_p: Vector3 = rc_lm.get("pos", Vector3.ZERO) as Vector3
	check(bool(rc_lm.get("hit", false)) and rc_p.y > 18.0 and absf(rc_p.y - LanternmouthTerrain.raw_floor_at(rc_p)) <= 0.45, "2. Ochre Escarpment slope build raycast matched 25 m relief terrain (y=%.2f, err=%.2f m)" % [rc_p.y, absf(rc_p.y - LanternmouthTerrain.raw_floor_at(rc_p))])
	_tap(scene, KEY_ESCAPE)
	check(not scene.build_mode, "2. [Esc] exited Build Mode cleanly")

	# 100% CONSERVED physical Albatross staging & 4-zone establishment (Inner Bay + North Cliffs + West Quarry + South Beaches!)
	scene.pilot_walk.pos = basin_p
	var pre_home_pl := int(scene.save.resources["planks"])
	check(_stage_via_albatross(scene, lm_site, {"planks": 11, "rope": 6, "scrap": 7, "fittings": 1, "driftwood": 2}), "2. Conserved Albatross Haul 1 delivered Basin Foundry, Galewatch, Quarry Windmills & South Wharf kits")
	check(int(scene.save.resources["planks"]) == pre_home_pl - 11, "2. Strict conservation: Home Warehouse debited exact 11 planks (zero conjuring)")
	var mill_p := _lm_world(78.5, -130.0)
	var fdry_p := _lm_world(81.8, -130.0)
	_place_lm_piece(scene, "sail_windmill", mill_p, 0.0, true)
	var fdry_rec := _place_lm_piece(scene, "foundry_furnace", fdry_p, 0.0, true)
	var fdry_pid := str(fdry_rec["id"])
	_place_lm_piece(scene, "sail_windmill", _lm_world(-14.4, -345.6), 0.0, true)
	_place_lm_piece(scene, "sail_windmill", _lm_world(-52.0, -84.6), 0.0, true) # Strictly inside west_quarry (lp.x = -52.0 < -30.0)!
	_place_lm_piece(scene, "wharf_deck", _lm_world(70.2, 198.0), 0.0, true)

	# Build real 110.3 m clear-chord Ochre Escarpment Quarry Funicular + Heavy Reinforced Cableway -> hauls real Volcanic Ore!
	check(_stage_via_albatross(scene, lm_site, {"planks": 11, "scrap": 7, "rope": 4, "fittings": 1, "reinforced_cable": 1}), "2. Conserved Albatross Haul 2 delivered Quarry Funicular & Heavy Cableway hardware")
	var fq_top := _lm_world(-16.0, -90.0)
	var fq_bot := _lm_world(86.0, -132.0)
	var r_fqt := _place_lm_piece(scene, "funicular_station", fq_top, 0.0, true)
	var r_fqb := _place_lm_piece(scene, "funicular_station", fq_bot, 0.0, true)
	_place_lm_piece(scene, "sail_windmill", _lm_world(-19.2, -90.0), 0.0, true)
	var inc_r: Dictionary = scene.freight.add_incline(str(r_fqt["id"]), str(r_fqb["id"]), scene.save, scene.bay_builder, fq_top, false)
	check(bool(inc_r.get("ok", false)), "2. Commissioned clear-chord 110.3 m Ochre Escarpment Quarry Funicular (%s)" % str(inc_r.get("reason", "ok")))
	var cab_r: Dictionary = scene.logistics.add_link("remote:" + lm_site, "piece:" + str(r_fqt["id"]), scene.save, false, true)
	check(bool(cab_r.get("ok", false)), "2. Rigged Heavy Reinforced Cableway Ochre Quarry Vein -> Funicular (%s)" % str(cab_r.get("reason", "ok")))

	# Build Basin <-> Ochre Escarpment Passenger Skycar via conserved Albatross hauls!
	check(_stage_via_albatross(scene, lm_site, {"planks": 10, "ingot_metal": 2, "gears": 2, "fittings": 3, "brass": 1, "rope": 2, "scrap": 1}), "2. Conserved Albatross Haul 3 delivered Skycar Wave A")
	var sc_drv_a := _place_lm_piece(scene, "skycar_drive_station", _lm_world(74.0, -130.0), 0.0, true)
	_place_lm_piece(scene, "skycar_boarding_platform", _lm_world(78.0, -128.0), 0.0, true)
	_place_lm_piece(scene, "sail_windmill", _lm_world(-29.2, -90.0), 0.0, true)
	check(_stage_via_albatross(scene, lm_site, {"planks": 11, "ingot_metal": 6, "gears": 2, "fittings": 5, "brass": 1}), "2. Conserved Albatross Haul 4 delivered Skycar Wave B")
	_place_lm_piece(scene, "skycar_anchor_tower", _lm_world(24.0, -108.0), 0.0, true)
	_place_lm_piece(scene, "skycar_anchor_tower", _lm_world(-6.0, -98.0), 0.0, true)
	var sc_drv_b := _place_lm_piece(scene, "skycar_drive_station", _lm_world(-26.0, -90.0), 0.0, true)
	_place_lm_piece(scene, "skycar_boarding_platform", _lm_world(-22.0, -88.0), 0.0, true)
	check(_stage_via_albatross(scene, lm_site, {"reinforced_cable": 2, "fittings": 1}), "2. Conserved Albatross Haul 5 delivered Skycar cable")
	var add_sc: Dictionary = scene.skycars.add_line(str(sc_drv_a["id"]), str(sc_drv_b["id"]), scene.save, scene.bay_builder, scene.visitors.nav_graph, _lm_world(74.0, -130.0), false)
	var sc_lid := str((add_sc.get("line", {}) as Dictionary).get("id", ""))
	_advance_to_breeze(scene, mill_p)
	await _step_scene(scene, 6)
	scene.skycars.start_test_run(sc_lid, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph, float(scene.clock), scene.sky_clock)
	await _step_scene(scene, 180, 0.1)
	var sc_line := BaySkycars._line_by_id(scene.save, sc_lid)
	check(bool(sc_line.get("commissioned", false)), "2. Lanternmouth Passenger Skycar commissioned via real test run")

	# Explicitly verify ALL 4 ZONES commissioned!
	LanternmouthController.reconcile_zone_commissioning(scene.save, scene.bay_builder, scene.power_net, scene.freight)
	var zdict_all: Dictionary = scene.save.lanternmouth_state["zones"] as Dictionary
	for zid_chk in LanternmouthController.ZONE_IDS:
		check(bool((zdict_all[str(zid_chk)] as Dictionary).get("commissioned", false)), "2. Zone commissioned with real infrastructure: %s" % str(zid_chk))

	# Staff Skycar + Foundry with exclusive Pioneers, extract real finite Quarry ore -> smelt on full Windmill power -> capture clifftop vista!
	for pc in ["crew_maren", "crew_tomas", commuter_id]:
		FrontierContent.add_pioneer_crew(scene.save, pc)
	for cn in scene.visitors._crew_nodes:
		var cid_n := str(cn.get("id", ""))
		if cid_n == "crew_maren":
			cn["pos"] = _lm_world(74.0, -129.0)
		elif cid_n == "crew_tomas":
			cn["pos"] = _lm_world(82.0, -127.0)
		elif cid_n == commuter_id:
			cn["pos"] = _lm_world(78.0, -128.0)
		if cn.get("node") is Node3D:
			(cn["node"] as Node3D).position = cn["pos"]
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
	scene.skycars.assign_operator(sc_lid, "crew_maren", scene.save, scene.bay_builder, scene.visitors.nav_graph)
	# Mine finite quarry ore (never conjured!) + import Coal Coke -> load Foundry on full Windmill power (NO manual_override!)
	for _qm in 4:
		var qu := BayEngineering.consume_one_deposit_unit(scene.save, lm_site)
		if not qu.is_empty():
			BayEngineering.deposit_crate_to_rack(scene.save, lm_site, qu, 1)
	check(bool(LanternmouthController.execute_trade_order(scene.save, "import_coal_coke", scene.clock).get("ok", false)), "2. Imported 2 Coal Coke into local Staging Rack")
	_advance_to_breeze(scene, mill_p)
	await _step_scene(scene, 4)
	check(bool(BayIndustry.load_batch(scene.save, scene.bay_builder, fdry_pid).get("ok", false)), "2. Loaded Foundry from real mined ore & imported coke")
	check(not bool((scene.save.power_state.get("manual_override", {}) as Dictionary).get(fdry_pid, false)), "2. Foundry running on full Windmill power (not 0.45x Hand-Crank Fallback)")

	var captured_cliff := false
	for _s in 560:
		scene._physics_process(0.1)
		if not captured_cliff and not capture_dir.is_empty() and BaySkycars.is_resident_on_any_cabin(scene.save, commuter_id):
			var cp_now := -1.0
			for cb_r in (sc_line.get("cabins", []) as Array):
				if cb_r is Dictionary and (commuter_id in ((cb_r as Dictionary).get("passengers", []) as Array)):
					cp_now = float((cb_r as Dictionary).get("progress", 0.0))
					break
			if cp_now >= 0.46 and cp_now <= 0.62:
				captured_cliff = true
				# Move aviator onto Ochre Escarpment so HUD reads OCHRE ESCARPMENT and frame Quarry Derrick + Quarry Windmill + Skycar + Watchfire Head!
				var saved_pw: Vector3 = scene.pilot_walk.pos
				scene.pilot_walk.pos = _lm_world(-54.0, -84.0, 0.2)
				scene.pilot_walk.position = scene.pilot_walk.pos
				var cam_c := _lm_world(-82.0, -64.0, 14.0)
				await _capture_view(scene, "lb5-03-clifftop-quarry-skycar-vista.png", cam_c, _lm_world(-18.0, -96.0, 11.0), 15.8, 62.0)
				scene.pilot_walk.pos = saved_pw
				scene.pilot_walk.position = saved_pw
		if int(sc_line.get("trips_completed", 0)) >= 3 and (capture_dir.is_empty() or captured_cliff):
			break
	check(int(sc_line.get("trips_completed", 0)) >= 3, "2. Lanternmouth Skycar completed >= 3 real commuter trips")
	check(capture_dir.is_empty() or captured_cliff, "2. Captured clifftop Ochre Escarpment Quarry Derrick + Skycar vista cleanly")

	# Build Airship Mast from conserved Albatross haul & moor CSS Sovereign Dawn at ESE tangent berth!
	check(_stage_via_albatross(scene, lm_site, {"planks": 4, "fittings": 3, "brass": 3, "caldera_silk": 1}), "2. Conserved Albatross Haul 6 delivered Airship Mast kit")
	_place_lm_piece(scene, "airship_mast", _lm_world(90.0, -124.0), 0.0, true)
	scene.sky_harbour.change_berth(BaySkyHarbour.frontier_berth_id(LanternmouthTerrain.CHUNK_ID), scene.carrier, scene.bay_builder, scene.save, float(scene.clock))
	scene.sky_harbour.call_airship(scene.carrier, scene.bay_builder, scene.save, float(scene.clock))
	while SkyClock.squall_level(scene.clock) > 0.25:
		scene.clock += 10.0
		scene.save.clock = scene.clock
	await _step_scene(scene, 95, 0.05)
	check(scene.sky_harbour.dock_state == "docked", "2. CSS Sovereign Dawn moored cleanly at Lanternmouth ESE berth")

	# Earn Stage 3 Thriving Harbour strictly from REAL mined quarry ore, smelted ingots, & harvested fish/timber (ZERO conjured exports!)
	BayIndustry.collect_output(scene.save, scene.bay_builder, fdry_pid)
	for _qm1 in 6:
		var q1 := BayEngineering.consume_one_deposit_unit(scene.save, lm_site)
		if not q1.is_empty():
			BayEngineering.deposit_crate_to_rack(scene.save, lm_site, q1, 1)
	check(bool(LanternmouthController.execute_trade_order(scene.save, "export_quarry_ore", scene.clock).get("ok", false)), "2. Shift 1 Ochre Ore export (mined)")
	check(bool(LanternmouthController.execute_trade_order(scene.save, "export_ingot_metal", scene.clock).get("ok", false)), "2. Shift 1 Ingot Metal export (smelted)")
	var fishery := LanternmouthController.south_deposit_world_pos("lanternmouth_fish") + Vector3(0.0, 0.2, 0.0)
	var fish_before: int = scene.save.fish_baskets
	for _harvest in 2:
		scene.lanternmouth.interact_f(fishery, "foot", scene.save, sc_clk(scene), scene.frontier.get_lanternmouth_node())
	check(scene.save.fish_baskets == fish_before + 2, "2. Shift 1 harvested two baskets at the local fishery")
	check(bool(LanternmouthController.execute_trade_order(scene.save, "export_fish_catch", scene.clock).get("ok", false))
		and scene.save.fish_baskets == fish_before, "2. Shift 1 Fish Catch export debits two baskets")
	# Shift 2: restock finite quarry vein + harvest real fishery + smelt 2nd batch!
	scene.clock = maxf(float(scene.clock) + 4.0, float(scene.save.shift_next_clock) + 5.0)
	scene.save.clock = scene.clock
	await _step_scene(scene, 4)
	_advance_to_breeze(scene, mill_p)
	for _qm2 in 8:
		var q2 := BayEngineering.consume_one_deposit_unit(scene.save, lm_site)
		if not q2.is_empty():
			BayEngineering.deposit_crate_to_rack(scene.save, lm_site, q2, 1)
	check(bool(LanternmouthController.execute_trade_order(scene.save, "import_coal_coke", scene.clock).get("ok", false)), "2. Shift 2 Coal Coke import")
	check(bool(BayIndustry.load_batch(scene.save, scene.bay_builder, fdry_pid).get("ok", false)), "2. Shift 2 Foundry batch loaded")
	await _step_scene(scene, 95, 0.1)
	check(bool(BayIndustry.collect_output(scene.save, scene.bay_builder, fdry_pid).get("ok", false)), "2. Shift 2 Foundry ingots collected")
	check(bool(LanternmouthController.execute_trade_order(scene.save, "export_quarry_ore", scene.clock).get("ok", false)), "2. Shift 2 Ochre Ore export #1")
	check(bool(LanternmouthController.execute_trade_order(scene.save, "export_quarry_ore", scene.clock).get("ok", false)), "2. Shift 2 Ochre Ore export #2")
	check(bool(LanternmouthController.execute_trade_order(scene.save, "export_ingot_metal", scene.clock).get("ok", false)), "2. Shift 2 Ingot Metal export")
	for _fh2 in 2:
		scene.lanternmouth.interact_f(fishery, "foot", scene.save, sc_clk(scene), scene.frontier.get_lanternmouth_node())
	check(bool(LanternmouthController.execute_trade_order(scene.save, "export_fish_catch", scene.clock).get("ok", false)), "2. Shift 2 Fish Catch export (harvested)")
	await _step_scene(scene, 4)
	check(LanternmouthController.harbour_stage(scene.save) == 3, "2. Reached Stage 3 Thriving Lanternmouth Harbour organically via 100% physical production")

	# Sign Ochre Ironworks Charter via live Desk [F] -> [Q], depart > 1.8 km to First Light (evict!), then return!
	scene.pilot_walk.pos = LanternmouthController.harbour_desk_world_pos() + Vector3(0.0, 0.2, 0.8)
	_tap(scene, KEY_F)
	_tap(scene, KEY_Q)
	_tap(scene, KEY_ESCAPE)
	scene.pilot_walk.pos = FirstLightBay.CENTER + Vector3(0.0, 3.0, 20.0)
	await _step_scene(scene, 6)
	check(scene.frontier.get_lanternmouth_node() == null and scene.frontier.active_chunks.size() == 0, "2. Returning to First Light evicted chunk_-6_1 cleanly (0 active Frontier chunks)")

	# Return airborne banking WNW high above The Lantern Narrows: reload Foundry FIRST so HUD reads INDUSTRY · 1/1 RUNNING!
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = LanternmouthTerrain.local_to_world(Vector3(365.0, 92.0, 34.0))
	scene.sim.yaw = -1.04
	scene.sim.roll = -0.18
	scene.sim.pitch = -0.12
	scene.sim.speed = 38.0
	scene.sim.throttle = 0.78
	scene.sim.wet = false
	_advance_to_breeze(scene, mill_p)
	await _step_scene(scene, 6)
	check(LanternmouthController.is_charter_realized(scene.save), "2. Return flight realized Ochre Ironworks Charter")
	# Load 1 mined ore + remaining coke so Foundry is actively RUNNING during both Capture 1 & Capture 4!
	var q_run := BayEngineering.consume_one_deposit_unit(scene.save, lm_site)
	if not q_run.is_empty():
		BayEngineering.deposit_crate_to_rack(scene.save, lm_site, q_run, 1)
	BayIndustry.load_batch(scene.save, scene.bay_builder, fdry_pid)
	await _step_scene(scene, 4)
	# Verify P2-4: no high-speed airborne buoy salvage prompt appears at 38 m/s (137 km/h)!
	scene._update_hud(0.016)
	var saw_buoy_pill := false
	for pb in scene.cockpit_hud.pills_row.get_children():
		if pb is Button and (pb as Button).text.find("Salvage") >= 0:
			saw_buoy_pill = true
	check(not saw_buoy_pill, "2. P2-4: High-speed airborne approach suppresses water-buoy salvage prompt cleanly")
	if not capture_dir.is_empty():
		# Capture 1: Elevated banking cockpit/chase approach overlooking Sovereign Dawn, Watchfire Head Lighthouse & thriving Lantern Basin with ZERO occlusion!
		var f_v := Vector3(sin(scene.sim.yaw), 0.0, -cos(scene.sim.yaw))
		var cam_cockpit: Vector3 = scene.sim.pos - f_v * 18.0 + Vector3(0.0, 7.2, 0.0)
		await _capture_view(scene, "lb5-01-cockpit-narrows-approach.png", cam_cockpit, scene.sim.pos + f_v * 95.0 + Vector3(0.0, -24.0, 0.0), 17.5, 64.0, true)

	# Capture 4: Developed thriving Stage 3 Lanternmouth Harbour golden-dusk panorama (radio card dismissed so Sovereign Dawn silhouette is clear!)
	scene.mode = "foot"
	scene.pilot_walk.enter(basin_p, 0.0, "pontoon", "Lantern Basin", basin_p, Vector2(12000.0, 12000.0), basin_p.y, scene.sim.pos)
	scene.sim.pos = LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_WATER_LOCAL)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	await _step_scene(scene, 4)
	await _capture_view(scene, "lb5-04-developed-thriving-harbour.png", _lm_sea_cam(52.0, -74.0, 24.0), _lm_world(82.0, -130.0, 4.0), 17.65, 60.0, true)

	check(int(scene.save.scrip) <= int(scene.save.trade_income) and int(scene.save.receipts_compacted_gross) == 0, "2. Main campaign strictly conserved scrip <= trade_income with compacted_gross == 0")
	check(scene.save.save_file(main_save) == OK, "2. Main LB-5 Stage 3 campaign save written cleanly")
	var rel_main := BaySave.new()
	check(rel_main.load_file(main_save) == "ok", "2. Cold reload of main LB-5 Stage 3 save succeeded")
	check(LanternmouthController.harbour_stage(rel_main) == 3 and LanternmouthController.is_charter_realized(rel_main), "2. Cold reload preserved Stage 3 + realized Ochre Ironworks Charter")

func _run() -> void:
	var main_save := "user://lb5-release-campaign-%d.json" % OS.get_process_id()
	var scene := await _boot_scene(main_save)
	_seed_frontier_ready_save(scene, main_save)

	await _play_lanternmouth_campaign(scene, main_save)

	# ------------------------------------------------------------------
	# PART 3: Competing Operating-Week Development Path Comparison (quarry_foundry vs timber_fishery)!
	# ------------------------------------------------------------------
	scene.queue_free()
	await process_frame

	var path_a: Dictionary = await _run_charter_week("quarry_foundry")
	var path_b: Dictionary = await _run_charter_week("timber_fishery")
	print("=== LB-5 COMPETING DEVELOPMENT PATHS (4-SHIFT OPERATING WEEK) ===")
	print("  Path A (Ochre Ironworks):    path_build=%du  jams=%d  quarry_exp=%d  tf_exp=%d  trade=%ds  imp=%ds  coke=%ds  silk=%ds  skycar=%dt/%ds (%.1fs/t)  stage=%d  cq=%s ct=%s" % [
		int(path_a["build_units"]), int(path_a["weather_jams"]), int(path_a["quarry_exports"]), int(path_a["timber_fish_exports"]), int(path_a["trade_gross"]),
		int(path_a["import_spend"]), int(path_a["coke_price"]), int(path_a["silk_price"]), int(path_a["week_trips"]), int(path_a["week_fares"]),
		float(path_a["fare_per_trip"]), int(path_a["stage"]), str(path_a["cq_vis"]), str(path_a["ct_vis"])
	])
	print("  Path B (Cedarstrand Guild):  path_build=%du  jams=%d  quarry_exp=%d  tf_exp=%d  fish_harv=%d  trade=%ds  imp=%ds  coke=%ds  silk=%ds  skycar=%dt/%ds (%.1fs/t)  stage=%d  cq=%s ct=%s" % [
		int(path_b["build_units"]), int(path_b["weather_jams"]), int(path_b["quarry_exports"]), int(path_b["timber_fish_exports"]), int(path_b["fish_harvested"]), int(path_b["trade_gross"]),
		int(path_b["import_spend"]), int(path_b["coke_price"]), int(path_b["silk_price"]), int(path_b["week_trips"]), int(path_b["week_fares"]),
		float(path_b["fare_per_trip"]), int(path_b["stage"]), str(path_b["cq_vis"]), str(path_b["ct_vis"])
	])

	check(bool(path_a["all_shifts_ok"]) and bool(path_b["all_shifts_ok"]), "3. Every shift production, harvest & trade order succeeded cleanly on full Windmill power (0 Hand-Crank runs)")
	check(int(path_a["weather_jams"]) == 0 and int(path_b["weather_jams"]) >= 1, "3. Weather resilience contrast: Path A Flywheel suffered 0 squall jams vs Path B unbuffered %d jam(s) cleanly recovered" % int(path_b["weather_jams"]))
	check(int(path_a["build_units"]) == 20 and int(path_b["build_units"]) == 7, "3. Distinct KitCatalog construction investment (Path A 20u heavy industrial w/ Flywheel vs Path B 7u lean maritime)")
	check(bool(path_a["charter_realized"]) and bool(path_b["charter_realized"]), "3. Both competing charters realized cleanly after return voyages")
	check(bool(path_a["cq_vis"]) and not bool(path_a["ct_vis"]), "3. Path A visibly built Ochre Ironworks Smelter Annex (Timber Guild hidden)")
	check(bool(path_b["ct_vis"]) and not bool(path_b["cq_vis"]), "3. Path B visibly built Cedarstrand Timber & Fishery Guild (Ironworks hidden)")
	check(int(path_a["quarry_exports"]) == 16 and int(path_b["quarry_exports"]) == 0, "3. Path A exported 16 quarry ore/ingot units vs Path B 0")
	check(int(path_b["timber_fish_exports"]) == 16 and int(path_b["fish_harvested"]) == 8 and int(path_a["timber_fish_exports"]) == 0, "3. Path B harvested 8 finite fish baskets & exported 16 timber/fish units across all 4 shifts")
	check(int(path_a["coke_price"]) < int(path_b["coke_price"]) and int(path_b["silk_price"]) < int(path_a["silk_price"]), "3. Distinct strategic shortage import discounts (Coke %ds<%ds, Silk %ds<%ds)" % [int(path_a["coke_price"]), int(path_b["coke_price"]), int(path_b["silk_price"]), int(path_a["silk_price"])])
	check(int(path_b["timber_cap_shift"]) == 14 and int(path_a["timber_cap_shift"]) == 12, "3. Path B boosted Cedarstrand timber shift capacity (+2: 14 vs 12)")
	check(int(path_b["fish_cap_shift"]) == 12 and int(path_a["fish_cap_shift"]) == 10, "3. Path B boosted Cedarstrand fishery shift capacity (+2: 12 vs 10)")
	check(int(path_a["week_trips"]) >= 4 and int(path_b["week_trips"]) >= 4, "3. Both paths completed >= 4 real Skycar commuter trips across operating week")
	check(absf(float(path_a["fare_per_trip"]) - 2.0) < 0.05 and absf(float(path_b["fare_per_trip"]) - 3.0) < 0.05, "3. Distinct Skycar commuter fare economics (Path A 2.0s/t vs Path B 3.0s/t)")
	check(bool(path_a["staff_exclusive"]) and bool(path_b["staff_exclusive"]), "3. Strict Pioneer single-duty exclusivity held across BOTH operating-week paths")
	check(int(path_a["scrip"]) <= int(path_a["trade_income"]) and int(path_b["scrip"]) <= int(path_b["trade_income"]), "3. Scrip <= trade_income conservation held across BOTH paths")
	check(int(path_a["compacted_gross"]) == 0 and int(path_b["compacted_gross"]) == 0, "3. Zero compacted gross (100% live receipt reconciliation) across BOTH paths")
	check(bool(path_a["save_ok"]) and bool(path_b["save_ok"]), "3. Both competing week-end saves persisted & passed cold reload")

	# ------------------------------------------------------------------
	# PART 4: Populated Historical Migrations (Phase IV, MA-7, FM-4, LB-2, LB-3) + BayMain Boot + Real Corrupt Guard!
	# ------------------------------------------------------------------
	var hist_save := "user://lb5-hist-pop-%d.json" % OS.get_process_id()
	var h_sc := await _boot_scene(hist_save)
	_seed_frontier_ready_save(h_sc, hist_save)
	# Populate real First Light structures on First Light Beach + Old Wharf (Phase IV core + MA-2/MA-3 machinery + FM-4 Frontier Hold `chunk_-6_-7`!)
	h_sc.save.shift_index = 2
	var fl_tav: Dictionary = h_sc.bay_builder.place_piece("tavern_hall", FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, h_sc.save)
	var fl_wm: Dictionary = h_sc.bay_builder.place_piece("sail_windmill", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, h_sc.save)
	var fl_sw: Dictionary = h_sc.bay_builder.place_piece("sawmill_station", FirstLightBay.CENTER + Vector3(13.2, FirstLightBay.BEACH_Y, 64.0), 0.0, true, h_sc.save)
	h_sc.bay_builder.sync_to_save(h_sc.save)
	var fm_cid := "chunk_-6_-7"
	h_sc.save.frontier_claims.append(fm_cid)
	var fm_spec := ProcgenFrontier.describe_chunk_id(fm_cid)
	var fm_dp: Vector3 = fm_spec["dock_pos"]
	var fm_cp: Vector3 = ProcgenFrontier.crown_surface(fm_spec).get("pos", Vector3.ZERO)
	(h_sc.save.frontier_state["settlements"] as Dictionary)[fm_cid] = {
		"biome_id": str(fm_spec["biome_id"]),
		"dock_pos": [fm_dp.x, fm_dp.y, fm_dp.z],
		"crown_pos": [fm_cp.x, fm_cp.y, fm_cp.z],
		"level": 2, "served_shifts": 2, "freight_tons": 9, "commutes": 0,
		"convoy_stock": 6, "vein_charges": 20, "last_served_shift": 1,
		"raid_blockaded": false, "mast_built": false, "raids_repelled": 0,
	}
	BayEngineering.sync_frontier_sites(h_sc.save)
	BayEngineering.deposit_crate_to_rack(h_sc.save, BayEngineering.frontier_site_id(fm_cid), "planks", 4)
	h_sc.capture_state()
	var full_rec: Dictionary = h_sc.save.record()
	var placed_cnt: int = h_sc.save.pieces.size()
	check(placed_cnt == 5, "4. Populated historical fixture placed all 5 First Light structures cleanly (got %d)" % placed_cnt)
	h_sc.queue_free()
	await process_frame

	# 4a) Populated Phase IV (pre-MA, pre-FM, pre-LB): keeps First Light Bunkhouse + Tavern + 3 residents + receipts!
	var d_p4: Dictionary = full_rec.duplicate(true)
	var b_p4: Dictionary = d_p4["bay"] as Dictionary
	b_p4["pieces"] = (b_p4["pieces"] as Array).filter(func(p: Dictionary) -> bool: return str(p.get("kit_id", "")) in ["crew_bunkhouse", "tavern_hall"])
	b_p4["frontier_claims"] = []
	for rm in ["staging_racks", "proven_blueprints", "commissioned_pieces", "power_state", "industry_stations", "freight_routes", "skycar_lines", "archipelago_growth", "frontier_state", "lanternmouth_state"]:
		b_p4.erase(rm)
	for mr in BaySave.MA3_RESOURCES:
		(b_p4["resources"] as Dictionary).erase(mr)
	var s_p4 := BaySave.new()
	check(s_p4.restore(d_p4) and s_p4.pieces.size() == 3 and s_p4.residents.size() == 3 and not LanternmouthController.is_discovered(s_p4), "4a. Populated Phase IV v1 save (pieces+residents+receipts) migrated losslessly")

	# 4b) Populated MA-7 (keeps First Light Sail Windmill + Sawmill Station + MA3 resources, omits Frontier & Lanternmouth!)
	var d_ma7: Dictionary = full_rec.duplicate(true)
	var b_ma7: Dictionary = d_ma7["bay"] as Dictionary
	b_ma7["frontier_claims"] = []
	b_ma7["staging_racks"] = {}
	b_ma7.erase("frontier_state")
	b_ma7.erase("lanternmouth_state")
	var s_ma7 := BaySave.new()
	check(s_ma7.restore(d_ma7) and s_ma7.pieces.size() == 5 and int(s_ma7.resources.get("ingot_metal", 0)) == 24 and not LanternmouthController.is_discovered(s_ma7), "4b. Populated MA-7 save (Windmill+Sawmill+MA3 stock) migrated losslessly")

	# 4c) Populated FM-4 (keeps real Lv2 Frontier Hold chunk_-6_-7 + local Frontier Staging Rack, omits Lanternmouth!) -> boot in BayMain!
	var d_fm4: Dictionary = full_rec.duplicate(true)
	(d_fm4["bay"] as Dictionary).erase("lanternmouth_state")
	var s_fm4 := BaySave.new()
	check(s_fm4.restore(d_fm4) and (fm_cid in s_fm4.frontier_claims) and int(BayEngineering.rack_items(s_fm4, BayEngineering.frontier_site_id(fm_cid)).get("planks", 0)) == 4 and not LanternmouthController.is_discovered(s_fm4), "4c. Populated FM-4 save (Lv2 Frontier Hold + Rack) migrated losslessly")
	var f_fm4_path := "user://lb5-mig-fm4-%d.json" % OS.get_process_id()
	var fh_fm4 := FileAccess.open(f_fm4_path, FileAccess.WRITE)
	fh_fm4.store_string(JSON.stringify(d_fm4))
	fh_fm4.close()
	var fm4_boot := await _boot_scene(f_fm4_path)
	check(fm4_boot.load_status == "ok" and not fm4_boot.save_blocked and (fm_cid in fm4_boot.save.frontier_claims) and fm4_boot.bay_builder.placed.size() == 5, "4c. Migrated populated FM-4 save booted live into BayMain cleanly")
	fm4_boot.queue_free()
	await process_frame

	# 4d) LB-2 (discovered + beacon_lit, omitting LB-3/LB-4 zone_deposits_spent, charter_chosen_visit, shift_trade_counts)
	var d_lb2: Dictionary = full_rec.duplicate(true)
	var ls2: Dictionary = (d_lb2["bay"] as Dictionary)["lanternmouth_state"] as Dictionary
	ls2["discovered"] = true
	ls2["charted_clock"] = 180.0
	ls2["beacon_lit"] = true
	ls2["early_jobs_done"] = ["survey_headlands", "relight_watchfire"]
	ls2.erase("zone_deposits_spent")
	ls2.erase("charter_chosen_visit")
	ls2.erase("shift_trade_counts")
	var s_lb2 := BaySave.new()
	check(s_lb2.restore(d_lb2) and LanternmouthController.is_discovered(s_lb2) and bool(s_lb2.lanternmouth_state["beacon_lit"]), "4d. LB-2 save migrated losslessly to LB-5 schema")

	# 4e) LB-3 (claimed main_save with zone_deposits_spent, omitting LB-4 charter_chosen_visit & shift_trade_counts)
	var d_lb3_txt := FileAccess.get_file_as_string(main_save)
	var parsed_lb3: Dictionary = (JSON.parse_string(d_lb3_txt) as Dictionary).duplicate(true)
	var ls3: Dictionary = (parsed_lb3["bay"] as Dictionary)["lanternmouth_state"] as Dictionary
	ls3["harbour_charter_path"] = "undecided"
	ls3["early_jobs_done"] = ["survey_headlands", "chart_three_beaches", "relight_watchfire"]
	ls3.erase("charter_chosen_visit")
	ls3.erase("shift_trade_counts")
	var s_lb3 := BaySave.new()
	check(s_lb3.restore(parsed_lb3) and LanternmouthController.active_charter_path(s_lb3) == "undecided", "4e. LB-3 claimed save migrated losslessly to LB-5 schema")

	# 4f) Schema-authentic On-Disk Corrupt Save Guard (valid format/version/base save, ONLY lanternmouth_state.harbour_charter_path corrupted!)
	# Boot BayMain against bad_path -> assert load_status=='rejected', save_blocked==true, _save_now() refuses overwrite & file preserved byte-for-byte!
	var bad_path := "user://lb5-corrupt-guard-%d.json" % OS.get_process_id()
	var bad_dict: Dictionary = (JSON.parse_string(d_lb3_txt) as Dictionary).duplicate(true)
	((bad_dict["bay"] as Dictionary)["lanternmouth_state"] as Dictionary)["harbour_charter_path"] = "bogus_charter"
	var raw_bad := JSON.stringify(bad_dict)
	var f_bad := FileAccess.open(bad_path, FileAccess.WRITE)
	f_bad.store_string(raw_bad)
	f_bad.close()
	var bad_boot := await _boot_scene(bad_path)
	check(bad_boot.load_status == "rejected" and bad_boot.save_blocked, "4f. BayMain rejected schema-authentic corrupt lanternmouth_state save & armed save_blocked")
	bad_boot._save_now()
	var after_bad := FileAccess.get_file_as_string(bad_path)
	check(after_bad == raw_bad, "4f. On-disk corrupt save preserved byte-for-byte after _save_now() (zero destructive overwrite)")
	bad_boot.queue_free()
	await process_frame
	var _keep_fl := [fl_wm, fl_sw, fl_tav]

	# Clean up throwaway saves
	for cp_rm in [main_save, hist_save, f_fm4_path, bad_path]:
		if FileAccess.file_exists(cp_rm):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(cp_rm))

	if failures.is_empty():
		print("PASS: lb5_lanternmouth_campaign_release_test (%d/%d checks PASS)" % [checks, checks])
		quit(0)
	else:
		printerr("FAIL: lb5_lanternmouth_campaign_release_test (%d/%d passed, %d failed)" % [checks - failures.size(), checks, failures.size()])
		quit(1)

func sc_clk(scene: Node) -> float:
	return float(scene.clock)
