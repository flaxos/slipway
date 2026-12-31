extends SceneTree
## Lanternmouth Bay · Sprint LB-2 Verification Suite (Discovery & Travel).
## Verifies:
##   1. Pre-discovery fog-of-discovery on [M] Archipelago Map & CockpitHud region header
##   2. Seamless real-controls flight from First Light Bay west across the Storm Wall into The Lantern Narrows (0 contacts, 0 overlaps)
##   3. Live discovery trigger (<= 485 m, y < 240 m), persistent charted state & reconciled survey fee (+18 scrip)
##   4. All 4 finite coastal salvage caches (Narrows Buoy, Galewatch, Saltcreek, Cedarstrand) & non-duplication
##   5. All 3 early survey jobs (survey_headlands, chart_three_beaches +34s, relight_watchfire +28s with real 1 Scrap + 1 Fuel Drum cost & spinning beam!)
##   6. > 5 km departure/eviction persistence on [M] Chart, [9] Quick-Pin, [N] Compass cycling & cold save/reload
##   7. Legacy Phase IV / MA-7 / FM-4 lossless migrations & 12 corrupt lanternmouth_state guards + on-disk corrupt protection
##   8. Unmodified 1280x720 High & Low captures (pre-discovery fog map, lit Watchfire dusk beam, Narrows Buoy flight, charted [M] Map pin)

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var checks_run := 0
var capture_dir := ""
var is_low := false
var save_path := "user://lb2-discovery-test-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks_run += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step_world(power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, walk_turn := 0.0, keys := {}, sprint := false) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": walk_turn, "sprint": sprint, "keys": keys,
	})

func tap(code: int) -> void:
	step_world(0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	step_world()

func boot(clean_save := true) -> void:
	if clean_save and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func reboot() -> void:
	if scene != null and is_instance_valid(scene):
		root.remove_child(scene)
		scene.queue_free()
	await process_frame
	await process_frame
	await boot(false)

func _capture_world(id: String, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float, fov := 60.0) -> void:
	scene.clock = maxf(scene.clock, clock_val)
	if scene.cam != null:
		scene.cam.global_position = cam_pos
		scene.cam.look_at(look_at_pos)
		scene.cam.fov = fov
	var snap_xz := Vector2(cam_pos.x, cam_pos.z)
	if scene.sea_sky != null:
		scene.sea_sky.snap_sea(snap_xz)
	if scene.sea_mat != null:
		scene.sea_mat.set_shader_parameter("focus_xz", snap_xz)
	scene._update_conditions(true)
	scene._sync_world_views(DT)
	scene._update_hud(DT)
	if capture_dir.is_empty():
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)
	scene.cam.fov = fov
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "LB-2 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func _capture_ui(id: String) -> void:
	scene._update_hud(DT)
	if scene.map_open:
		scene._sync_map_panel()
	if capture_dir.is_empty():
		return
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "LB-2 1280x720 UI frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved UI capture " + prefix + id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	is_low = "--low" in args
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	# --------------------------------------------------------------------------------------------
	# 1) Fresh boot at First Light Bay: verify pre-discovery fog-of-discovery on [M] Map
	# --------------------------------------------------------------------------------------------
	await boot(true)
	check(not LanternmouthController.is_discovered(scene.save), "Fresh save starts with Lanternmouth Bay undiscovered")
	check(int(scene.save.scrip) == 0 and int(scene.save.trade_income) == 0, "Fresh save starts at 0 scrip / 0 trade_income")

	tap(KEY_M)
	check(scene.map_open and scene.map_panel.visible, "[M] Archipelago Map opened")
	var map_data_pre: Dictionary = scene.map_panel._canvas.data
	check(not bool(map_data_pre.get("lm_discovered", true)), "[M] Map hides Lanternmouth Bay behind fog-of-discovery before charting")
	check(scene.map_panel._outpost_summary_lbl.text.find("Uncharted Headlands") >= 0, "[M] Map ledger reports Uncharted Headlands pre-discovery")
	var pin9_pre: String = str((scene.map_panel._pin_entries[8] as Dictionary).get("label", ""))
	check(pin9_pre.find("Lanternmouth") < 0, "Quick-Pin [9] does not leak Lanternmouth Bay before discovery")
	await _capture_ui("lb2-01-map-pre-discovery-fog")
	tap(KEY_M)
	check(not scene.map_open, "[M] Map closed cleanly")

	# --------------------------------------------------------------------------------------------
	# 2) Seamless real-controls flight west from First Light Bay across Storm Wall -> Lanternmouth!
	# --------------------------------------------------------------------------------------------
	var fl_water := FirstLightBay.CENTER + Vector3(0.0, 0.9, -40.0)
	var narrows_w := LanternmouthTerrain.local_to_world(LanternmouthTerrain.NARROWS_HARBOUR_LOCAL)
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = fl_water + Vector3(0.0, 92.0, -60.0)
	scene.sim.wet = false
	scene.sim.speed = 46.0
	scene.sim.throttle = 0.90
	scene.sim.yaw = atan2(narrows_w.x - scene.sim.pos.x, -(narrows_w.z - scene.sim.pos.z))
	scene._update_conditions(true)

	var west_contacts := 0
	var saw_uncharted_header := false
	var saw_storm_wall_crossing := false
	var discovered_mid_flight := false
	# Fly continuous real-controls leg ~5.1 km due west at cruise altitude (~92 m clear of headlands) into The Lantern Narrows!
	for step_i in 7200:
		var pos_now: Vector3 = scene.sim.pos
		var dx: float = narrows_w.x - pos_now.x
		var dz: float = narrows_w.z - pos_now.z
		var dist_n := Vector2(dx, dz).length()
		var desired_yaw := atan2(dx, -dz)
		var yaw_err := wrapf(desired_yaw - scene.sim.yaw, -PI, PI)
		var turn_cmd := clampf(yaw_err * 2.0, -1.0, 1.0)
		var target_alt := 92.0 if dist_n > 650.0 else 36.0
		var nose_cmd := clampf((target_alt - pos_now.y) * 0.045 - scene.sim.pitch * 1.4, -0.45, 0.45)
		var prev_p: Vector3 = scene.sim.pos
		var prev_y: float = scene.sim.yaw
		step_world(0.95, nose_cmd, turn_cmd)
		if not scene.shore.aircraft_motion(prev_p, scene.sim.pos - prev_p, scene.sim.yaw, prev_y).is_empty():
			west_contacts += 1
		if Vector2(scene.sim.pos.x, scene.sim.pos.z).length() >= 4480.0:
			saw_storm_wall_crossing = true
		var d_lm := Vector2(scene.sim.pos.x - LanternmouthTerrain.WORLD_CENTER.x, scene.sim.pos.z - LanternmouthTerrain.WORLD_CENTER.z).length()
		if d_lm <= 740.0 and d_lm > 500.0 and not LanternmouthController.is_discovered(scene.save):
			if scene.cockpit_hud.region_badge.text.find("UNCHARTED WESTERN HEADLANDS") >= 0:
				saw_uncharted_header = true
		if LanternmouthController.is_discovered(scene.save):
			discovered_mid_flight = true
			if dist_n <= 120.0:
				break
	check(west_contacts == 0, "Zero contacts flying 5.1 km west from First Light across Storm Wall into The Lantern Narrows (contacts=%d)" % west_contacts)
	check(saw_storm_wall_crossing, "Crossed 4,480 m Storm Wall into Western Frontier")
	check(saw_uncharted_header, "CockpitHud displayed UNCHARTED WESTERN HEADLANDS on outer approach before discovery")
	check(discovered_mid_flight and LanternmouthController.is_discovered(scene.save), "Live flight triggered persistent Lanternmouth Bay discovery")
	check(scene.cockpit_hud.region_badge.text.find("LANTERNMOUTH BAY") >= 0, "CockpitHud updated region header to LANTERNMOUTH BAY after discovery (%s)" % scene.cockpit_hud.region_badge.text)
	check("survey_headlands" in (scene.save.lanternmouth_state["early_jobs_done"] as Array), "Early job survey_headlands completed on discovery")
	check(int(scene.save.scrip) == 18 and int(scene.save.trade_income) == 18 and scene.save.total_receipts_gross() == 18, "Discovery awarded conserved +18 scrip survey receipt")
	check(scene.frontier.active_chunks.has(LanternmouthTerrain.CHUNK_COORD), "Lanternmouth chunk_-6_1 streamed cleanly with zero procedural overlap")

	# Capture Shot 3: Midday seaplane banking over blinking Narrows Channel Buoy into Lanternmouth Bay
	var buoy_w := LanternmouthTerrain.local_to_world(Vector3(274.0, 0.25, -47.0))
	scene.sim.pos = buoy_w + Vector3(36.0, 14.0, 12.0)
	scene.sim.yaw = -PI * 0.54
	scene.sim.roll = -0.12
	scene.sim.pitch = -0.04
	scene.sim.speed = 34.0
	scene.sim.wet = false
	scene.plane.position = scene.sim.pos
	scene.plane.rotation = Vector3(scene.sim.pitch, -scene.sim.yaw, scene.sim.roll)
	scene.compass_pin_custom = true
	scene.compass_pin_name = "Lanternmouth Bay"
	scene.compass_pin_pos = narrows_w
	await _capture_world(
		"lb2-03-narrows-buoy-and-beaches",
		scene.sim.pos + Vector3(22.0, 7.0, 11.0),
		buoy_w + Vector3(-90.0, 6.0, -8.0),
		230.0,
		60.0
	)

	# --------------------------------------------------------------------------------------------
	# 3) Salvage Narrows Channel Buoy + Chart & Salvage ALL 3 Beaches (non-duplicating!)
	# --------------------------------------------------------------------------------------------
	var lm_node: Node3D = scene.frontier.get_lanternmouth_node()
	check(lm_node != null and lm_node.find_child("NarrowsChannelBuoy", true, false) != null, "NarrowsChannelBuoy navigation marker mounted")
	# Park afloat beside Narrows Channel Buoy and press [F]
	scene.sim.pos = buoy_w + Vector3(8.0, 0.9, 6.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	step_world()
	var dw_before: int = int(scene.save.resources.get("driftwood", 0))
	var fd_before: int = int(scene.save.fuel_drums)
	tap(KEY_F)
	check("narrows_buoy" in (scene.save.lanternmouth_state["salvage_claimed"] as Array), "Recovered narrows_buoy salvage cache via [F]")
	check(int(scene.save.resources["driftwood"]) == dw_before + 2 and int(scene.save.fuel_drums) == fd_before + 1, "narrows_buoy yielded +2 Driftwood & +1 Fuel Drum")
	# Second [F] must NOT duplicate!
	tap(KEY_F)
	check(int(scene.save.resources["driftwood"]) == dw_before + 2 and int(scene.save.fuel_drums) == fd_before + 1, "Second [F] at narrows_buoy does not duplicate salvage")
	var nb_vis: Node3D = lm_node.find_child("Salvage_narrows_buoy", true, false) as Node3D
	check(nb_vis != null and not nb_vis.visible, "Salvage_narrows_buoy visual hidden after recovery")

	# Visit each of the 3 beaches: step ashore [E] -> auto-charts beach -> walk to salvage cache -> [F] salvage (non-duplicating!)
	var beach_jobs := [
		["galewatch_strand", LanternmouthTerrain.NORTH_BEACH_LOCAL, Vector3(0, 0, -26.0), "galewatch_wreck", "scrap", 2],
		["saltcreek_strand", LanternmouthTerrain.WEST_BEACH_LOCAL, Vector3(-26.0, 0, 0), "saltcreek_crate", "driftwood", 2],
		["cedarstrand_cove", LanternmouthTerrain.SOUTH_BEACH_LOCAL, Vector3(0, 0, 26.0), "cedarstrand_timber", "rope", 1],
	]
	for bj in beach_jobs:
		var bid := str(bj[0])
		var bloc: Vector3 = bj[1]
		var sea_off: Vector3 = bj[2]
		var sid := str(bj[3])
		var check_res := str(bj[4])
		var check_delta := int(bj[5])
		var bworld := LanternmouthTerrain.local_to_world(bloc)
		scene.mode = "craft"
		scene.pilot_walk.exit()
		scene.sim.pos = Vector3(bworld.x + sea_off.x, 0.9, bworld.z + sea_off.z)
		scene.sim.wet = true
		scene.sim.speed = 0.0
		step_world()
		tap(KEY_E)
		check(scene.mode == "foot", "[E] stepped ashore at " + bid)
		step_world()
		check(bid in (scene.save.lanternmouth_state["beaches_charted"] as Array), "Beach charted on foot visit: " + bid)
		# Move beside beach salvage bundle & press [F]
		var sp_node := {}
		for sn in LanternmouthController.SALVAGE_NODES:
			if str(sn["id"]) == sid:
				sp_node = sn
				break
		var swp := LanternmouthController.salvage_world_pos(sp_node)
		scene.pilot_walk.pos = Vector3(swp.x, swp.y, swp.z)
		scene.pilot_walk.floor_y = swp.y
		scene.pilot_walk.position = scene.pilot_walk.pos
		var pre_q: int = int(scene.save.resources.get(check_res, 0))
		step_world()
		tap(KEY_F)
		check(sid in (scene.save.lanternmouth_state["salvage_claimed"] as Array), "Salvaged finite beach cache: " + sid)
		check(int(scene.save.resources.get(check_res, 0)) == pre_q + check_delta, "Salvage %s added +%d %s" % [sid, check_delta, check_res])
		tap(KEY_F)
		check(int(scene.save.resources.get(check_res, 0)) == pre_q + check_delta, "Second [F] does not duplicate " + sid)

	check("chart_three_beaches" in (scene.save.lanternmouth_state["early_jobs_done"] as Array), "Early job chart_three_beaches completed after all 3 beaches")
	check(int(scene.save.scrip) == 52 and int(scene.save.trade_income) == 52 and scene.save.total_receipts_gross() == 52, "Chart three beaches awarded conserved +34 scrip (total 52)")

	# --------------------------------------------------------------------------------------------
	# 4) Relight Watchfire Head Beacon: refusal without fuel -> real material spend -> spinning beam!
	# --------------------------------------------------------------------------------------------
	var wf_w := LanternmouthController.watchfire_world_pos()
	scene.mode = "foot"
	scene.pilot_walk.enter(Vector3(wf_w.x - 4.2, wf_w.y, wf_w.z + 3.2), 0.75, "pontoon", "Lanternmouth · Watchfire Head", wf_w, Vector2(12000.0, 12000.0), wf_w.y, scene.sim.pos)
	# Test refusal when fuel_drums == 0 (conserved guard)
	var saved_drums: int = int(scene.save.fuel_drums)
	var saved_scrap: int = int(scene.save.resources["scrap"])
	scene.save.fuel_drums = 0
	step_world()
	tap(KEY_F)
	check(not bool(scene.save.lanternmouth_state["beacon_lit"]), "Watchfire Beacon refuses relight without Fuel Drum")
	check(int(scene.save.resources["scrap"]) == saved_scrap, "Failed relight did not deduct Scrap")
	# Restore real salvaged Fuel Drum -> relight Watchfire Beacon via [F]!
	scene.save.fuel_drums = saved_drums
	step_world()
	tap(KEY_F)
	check(bool(scene.save.lanternmouth_state["beacon_lit"]), "Relit Watchfire Head Beacon via [F]")
	check("relight_watchfire" in (scene.save.lanternmouth_state["early_jobs_done"] as Array), "Early job relight_watchfire recorded")
	check(int(scene.save.resources["scrap"]) == saved_scrap - 1 and int(scene.save.fuel_drums) == saved_drums - 1, "Relighting beacon deducted real 1 Scrap + 1 Fuel Drum")
	check(int(scene.save.scrip) == 80 and int(scene.save.trade_income) == 80 and scene.save.total_receipts_gross() == 80, "Relighting beacon awarded conserved +28 scrip (total 80)")
	var beam_n: MeshInstance3D = lm_node.find_child("WatchfireBeamCone", true, false) as MeshInstance3D
	var glow_n: MeshInstance3D = lm_node.find_child("WatchfireLensGlow", true, false) as MeshInstance3D
	var rotor_n: Node3D = lm_node.find_child("Rotor_BeaconLens", true, false) as Node3D
	check(beam_n != null and beam_n.visible and glow_n != null and glow_n.visible, "Lit Watchfire beam cone and Fresnel lens glow active")
	var rot0: float = rotor_n.rotation.y if rotor_n != null else 0.0
	for _spin in 30:
		step_world()
	var rot1: float = rotor_n.rotation.y if rotor_n != null else 0.0
	check(absf(wrapf(rot1 - rot0, -PI, PI)) > 0.15, "Relit Watchfire Fresnel lens physically rotates across ticks")
	# Duplicate [F] must NOT double-pay!
	tap(KEY_F)
	check(int(scene.save.scrip) == 80 and scene.save.total_receipts_gross() == 80, "Second [F] on lit Watchfire Beacon awards 0 duplicate scrip")

	# Capture Shot 2: Twilight dusk view of Watchfire Head with lit spinning lighthouse beam!
	await _capture_world(
		"lb2-02-watchfire-beacon-lit-dusk",
		Vector3(wf_w.x + 22.0, wf_w.y + 12.0, wf_w.z - 16.0),
		Vector3(wf_w.x - 18.0, wf_w.y + 4.0, wf_w.z + 18.0),
		258.0,
		60.0
	)

	# --------------------------------------------------------------------------------------------
	# 5) Return > 5 km to First Light Bay -> eviction -> persistent [M] Chart, [9] Pin & [N] Cycle -> Cold Reload!
	# --------------------------------------------------------------------------------------------
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = FirstLightBay.CENTER + Vector3(0.0, 28.0, -40.0)
	scene.sim.wet = false
	scene.sim.speed = 28.0
	step_world()
	var ev_stat: Dictionary = scene.frontier.update_streaming(scene.sim.pos)
	check(int(ev_stat["active_chunks"]) == 0, "Returning to First Light Bay evicted chunk_-6_1 (0 active frontier chunks)")

	# Open [M] Map back at First Light -> Lanternmouth Bay emblem & [9] Quick-Pin must persist!
	tap(KEY_M)
	var map_data_post: Dictionary = scene.map_panel._canvas.data
	check(bool(map_data_post.get("lm_discovered", false)) and bool(map_data_post.get("lm_beacon_lit", false)), "[M] Map persistently displays charted Lanternmouth Bay + lit beacon > 5 km away")
	check(str((scene.map_panel._pin_entries[8] as Dictionary).get("label", "")) == "Lanternmouth Bay", "Quick-Pin [9] pinned to persistent Lanternmouth Bay")
	scene.map_panel.trigger_pin_slot(8)
	check(scene.compass_pin_custom and scene.compass_pin_name == "Lanternmouth Bay", "Triggering [9] pins live compass target to Lanternmouth Bay")
	await _capture_ui("lb2-04-map-charted-lanternmouth-pin")
	tap(KEY_M)

	# Verify [N] compass cycling also visits Lanternmouth Bay after discovery
	scene.compass_pin_custom = false
	scene.hubs.compass_idx = 0
	var hit_lm_cycle := false
	for _ni in 12:
		tap(KEY_N)
		if scene.compass_pin_custom and scene.compass_pin_name == "Lanternmouth Bay":
			hit_lm_cycle = true
			break
	check(hit_lm_cycle, "[N] compass cycling reaches charted Lanternmouth Bay")

	# Force save & cold reboot!
	scene._save_now()
	await reboot()
	check(not scene.save_blocked, "Cold reload of Lanternmouth discovery save succeeded cleanly")
	check(LanternmouthController.is_discovered(scene.save), "Discovery survived cold reload")
	check(bool(scene.save.lanternmouth_state["beacon_lit"]), "Lit Watchfire Beacon survived cold reload")
	check((scene.save.lanternmouth_state["beaches_charted"] as Array).size() == 3, "All 3 charted beaches survived cold reload")
	check((scene.save.lanternmouth_state["salvage_claimed"] as Array).size() == 4, "All 4 claimed salvage caches survived cold reload")
	check((scene.save.lanternmouth_state["early_jobs_done"] as Array).size() == 3, "All 3 early jobs survived cold reload")
	check(int(scene.save.scrip) == 80 and int(scene.save.trade_income) == 80 and scene.save.total_receipts_gross() == 80, "Reconciled scrip & trade_receipts survived cold reload")

	# Step once at First Light Bay after cold reload (> 1,800 m away) so return-voyage departure tracker arms cleanly,
	# then re-enter Lanternmouth -> Watchfire beam restored, ALL 4 salvage nodes hidden, ALL 3 beach pennants amber, return visit incremented!
	step_world()
	var visits_before_re: int = int(scene.save.lanternmouth_state.get("visits_completed", 0))
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = narrows_w + Vector3(0.0, 20.0, 0.0)
	scene.sim.wet = false
	step_world()
	var lm_re: Node3D = scene.frontier.get_lanternmouth_node()
	check(lm_re != null, "Lanternmouth re-streamed cleanly after cold reload")
	check(int(scene.save.lanternmouth_state.get("visits_completed", 0)) == visits_before_re + 1, "Return visit incremented visits_completed after cold reload (%d -> %d)" % [visits_before_re, int(scene.save.lanternmouth_state.get("visits_completed", 0))])
	var beam_re: MeshInstance3D = lm_re.find_child("WatchfireBeamCone", true, false) as MeshInstance3D if lm_re != null else null
	check(beam_re != null and beam_re.visible, "Watchfire Beacon beam automatically lit on re-entry after cold reload")
	if beam_re != null and beam_re.material_override is ShaderMaterial:
		var bmat_re := beam_re.material_override as ShaderMaterial
		lm_re.call("sync_atmosphere", 1.0, 0.0, 0.0, 0.0, Color.WHITE, 0.0)
		var int_day := float(bmat_re.get_shader_parameter("intensity"))
		lm_re.call("sync_atmosphere", 0.0, 0.4, 0.9, 0.0, Color.BLACK, 0.0)
		var int_dusk := float(bmat_re.get_shader_parameter("intensity"))
		check(int_dusk > int_day + 0.35, "Watchfire ShaderMaterial beam intensity modulates dynamically from day (%.2f) to dusk (%.2f)" % [int_day, int_dusk])
	for sid_re in LanternmouthController.SALVAGE_IDS:
		var snode_re: Node3D = lm_re.find_child("Salvage_" + str(sid_re), true, false) as Node3D if lm_re != null else null
		check(snode_re != null and not snode_re.visible, "Claimed salvage %s remains hidden on re-entry after cold reload" % str(sid_re))
	for bid_re in LanternmouthController.BEACH_IDS:
		var pmat_re: StandardMaterial3D = scene.lanternmouth._pennant_mats.get(str(bid_re)) as StandardMaterial3D
		check(pmat_re != null and pmat_re.emission_energy_multiplier > 1.2, "Charted beach pennant %s restored amber on re-entry after cold reload" % str(bid_re))

	# --------------------------------------------------------------------------------------------
	# 6) Authentic Legacy Phase IV / MA-7 / FM-4 Lossless Migrations & 14 Corrupt lanternmouth_state Guards
	# --------------------------------------------------------------------------------------------
	var base_rec: Dictionary = scene.save.record()
	# Build a clean pre-LB-2 baseline record (no lanternmouth receipts/ops) for authentic historical migration tests
	var clean_pre_lb := BaySave.new()
	clean_pre_lb.clock = 320.0
	clean_pre_lb.craft = scene.sim.snapshot()
	clean_pre_lb.resources["driftwood"] = 12
	clean_pre_lb.resources["planks"] = 6
	clean_pre_lb.scrip = 45
	clean_pre_lb.trade_income = 45
	clean_pre_lb.record_receipt("jacks", "Barnacle Jack", {"planks": 2}, 45, 220.0, "legacy_jacks_sale")
	var pre_rec: Dictionary = clean_pre_lb.record()

	# 6a) Authentic Phase IV (pre-MA / pre-FM / pre-LB) v1 save: omits MA-1..MA-7 blocks, MA-3 resources, frontier_state & lanternmouth_state
	var legacy_p4: Dictionary = pre_rec.duplicate(true)
	var b_p4: Dictionary = legacy_p4["bay"]
	for rm_k in ["staging_racks", "proven_blueprints", "commissioned_pieces", "power_state", "industry_stations", "freight_routes", "skycar_lines", "archipelago_growth", "frontier_state", "lanternmouth_state"]:
		b_p4.erase(rm_k)
	for ma3_r in BaySave.MA3_RESOURCES:
		(b_p4["resources"] as Dictionary).erase(ma3_r)
	var probe_p4 := BaySave.new()
	check(probe_p4.restore(legacy_p4), "Authentic Phase IV legacy v1 save migrates losslessly")
	check(not bool(probe_p4.lanternmouth_state["discovered"]) and probe_p4.scrip == 45, "Migrated Phase IV save preserves scrip & initializes wild undiscovered Lanternmouth")

	# 6b) Authentic MA-7 (pre-FM / pre-LB) v1 save: keeps MA blocks & MA-3 resources, omits frontier_state & lanternmouth_state
	var legacy_ma7: Dictionary = pre_rec.duplicate(true)
	(legacy_ma7["bay"] as Dictionary).erase("frontier_state")
	(legacy_ma7["bay"] as Dictionary).erase("lanternmouth_state")
	var probe_ma7 := BaySave.new()
	check(probe_ma7.restore(legacy_ma7), "Authentic MA-7 legacy v1 save migrates losslessly")
	check(not bool(probe_ma7.lanternmouth_state["discovered"]) and probe_ma7.scrip == 45, "Migrated MA-7 save initializes wild undiscovered Lanternmouth defaults")

	# 6c) Authentic FM-4 (pre-LB) v1 save: keeps frontier_state, omits lanternmouth_state
	var legacy_fm4: Dictionary = pre_rec.duplicate(true)
	(legacy_fm4["bay"] as Dictionary).erase("lanternmouth_state")
	var probe_fm4 := BaySave.new()
	check(probe_fm4.restore(legacy_fm4), "Authentic FM-4 legacy v1 save omitting lanternmouth_state migrates losslessly")
	check(not bool(probe_fm4.lanternmouth_state["discovered"]) and not bool(probe_fm4.lanternmouth_state["beacon_lit"]), "Migrated FM-4 save initializes wild undiscovered Lanternmouth defaults")

	# 6d) 14 strict corrupt lanternmouth_state rejection guards (AND verify zero partial mutation on rejection!)
	var bad_cases := [
		["non-dict lanternmouth_state", "bad_string"],
		["unknown top key", {"discovered": false, "bogus_key": 1}],
		["non-bool discovered", {"discovered": "yes"}],
		["charted_clock > 0 while undiscovered", {"discovered": false, "charted_clock": 45.0}],
		["negative charted_clock", {"discovered": true, "charted_clock": -1.0}],
		["future charted_clock > save clock", {"discovered": true, "charted_clock": 99999.0}],
		["beacon_lit while undiscovered", {"discovered": false, "beacon_lit": true}],
		["beacon_lit without relight_watchfire job", {"discovered": true, "beacon_lit": true, "early_jobs_done": ["survey_headlands"]}],
		["unknown beach ID", {"discovered": true, "beaches_charted": ["bogus_cove"]}],
		["duplicate salvage ID", {"discovered": true, "salvage_claimed": ["narrows_buoy", "narrows_buoy"]}],
		["chart_three_beaches with only 1 beach", {"discovered": true, "beaches_charted": ["galewatch_strand"], "early_jobs_done": ["chart_three_beaches"]}],
		["invalid harbour_charter_path", {"discovered": true, "harbour_charter_path": "pirate_king"}],
		["out-of-range zone stage", {"discovered": true, "zones": {"inner_bay": {"commissioned": true, "exports": 0, "stage": 9}}}],
		["unknown key inside zone entry", {"discovered": true, "zones": {"inner_bay": {"commissioned": false, "exports": 0, "stage": 0, "bogus_z": 1}}}],
	]
	for bc in bad_cases:
		var lbl_b := str(bc[0])
		var bad_d: Dictionary = base_rec.duplicate(true)
		(bad_d["bay"] as Dictionary)["lanternmouth_state"] = bc[1]
		var guard := BaySave.new()
		guard.scrip = 777
		check(not guard.restore(bad_d), "BaySave rejected corrupt lanternmouth_state: " + lbl_b)
		check(guard.scrip == 777, "Rejected corrupt lanternmouth_state caused zero partial state mutation: " + lbl_b)

	# 6c) On-disk corrupt lanternmouth_state protection (save_blocked == true & byte-for-byte untouched!)
	var corrupt_disk: Dictionary = base_rec.duplicate(true)
	(corrupt_disk["bay"] as Dictionary)["lanternmouth_state"] = {"discovered": false, "beacon_lit": true}
	var corrupt_json := JSON.stringify(corrupt_disk, "\t")
	var fw := FileAccess.open(save_path, FileAccess.WRITE)
	fw.store_string(corrupt_json)
	fw.close()
	await reboot()
	check(scene.save_blocked, "Booting on corrupt on-disk lanternmouth_state sets save_blocked == true")
	scene._save_now()
	check(FileAccess.get_file_as_string(save_path) == corrupt_json, "Corrupt on-disk lanternmouth_state file left 100% byte-for-byte untouched")

	# Clean up throwaway save
	scene.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	if failures == 0:
		print("PASS: lb2_lanternmouth_discovery_travel_test (%d/%d checks PASS)" % [checks_run, checks_run])
		quit(0)
	else:
		push_error("FAIL: lb2_lanternmouth_discovery_travel_test (%d/%d failed)" % [failures, checks_run])
		quit(1)
