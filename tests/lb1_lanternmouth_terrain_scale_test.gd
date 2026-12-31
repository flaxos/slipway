extends SceneTree
## Lanternmouth Bay · Sprint LB-1 Verification Suite (Terrain, Scale & Visual Identity).
## Verifies:
##   1. Strict fictional naming hygiene (zero real-world place names in runtime data or scene nodes)
##   2. Fixed Frontier chunk_-6_1 streaming, Multi-LOD relief meshes, HeightMapShape3D collision parity (< 0.03 m)
##   3. Zero floating landmarks or invisible barriers across Watchfire Head, 3 beaches & Lantern Basin
##   4. Open eastern entrance seaplane flight through The Lantern Narrows & calm basin splashdown (0 contacts)
##   5. [E] Step ashore, Swim <-> Wade <-> Walk, steep cliff block, zero headland clipping & [E] reboard on all 3 beaches
##   6. Day / Golden Dusk / Night / Squall shader integration & fast chunk eviction / warm re-stream
##   7. Unmodified 1280x720 High & Low captures (cockpit approach, beach walk, clifftop overlook, dusk panorama)

const Bay = preload("res://game/bay/bay_main.tscn")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const ShoreContact = preload("res://game/shore_contact.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var checks_run := 0
var capture_dir := ""
var is_low := false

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

func _capture(id: String, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float, fov := 60.0) -> void:
	scene.clock = clock_val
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
	check(img != null and img.get_size() == Vector2i(1280, 720), "LB-1 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)
		# Verify highlight balance (no Compatibility --low whiteout!)
		var white_px := 0
		var sampled_px := 0
		for py in range(0, 720, 4):
			for px in range(0, 1280, 4):
				var c := img.get_pixel(px, py)
				sampled_px += 1
				if c.r >= 0.98 and c.g >= 0.98 and c.b >= 0.98:
					white_px += 1
		var clip_pct := 100.0 * float(white_px) / maxf(1.0, float(sampled_px))
		check(clip_pct < 1.8, "Highlight clipping < 1.8%% on %s%s (got %.2f%%)" % [prefix, id, clip_pct])

func _contains_forbidden_real_name(text: String) -> bool:
	var low := text.to_lower()
	return low.find("sydney") >= 0 or low.find("manly") >= 0 or low.find("watson") >= 0 or low.find("bondi") >= 0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	is_low = "--low" in args
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	# 1) Pure blueprint & fictional naming audit
	var spec := ProcgenFrontier.describe_chunk(LanternmouthTerrain.CHUNK_COORD.x, LanternmouthTerrain.CHUNK_COORD.y)
	check(not spec.is_empty(), "chunk_-6_1 resolves as valid Frontier chunk")
	check(bool(spec.get("handcrafted", false)) and str(spec.get("handcrafted_id", "")) == "lanternmouth_bay", "chunk_-6_1 marked handcrafted lanternmouth_bay")
	check(str(spec.get("display_name", "")) == "Lanternmouth Bay", "Display name is strictly Lanternmouth Bay")
	check(not _contains_forbidden_real_name(JSON.stringify(spec)), "No real-world place names in chunk spec")
	check(not ProcgenFrontier.is_frontier_chunk(-5, 1) and not ProcgenFrontier.is_frontier_chunk(-5, 0), "Eastern approach sea (chunks -5,1 and -5,0) stays clear open water")
	for anc in LanternmouthTerrain.landing_anchors():
		check(not _contains_forbidden_real_name(str(anc["name"])), "Landing anchor uses fictional name: " + str(anc["name"]))
	# Scan raw binary JSON headers of ALL shipped Lanternmouth GLBs for zero real-world names (P0-1 guard!)
	for glb_p in [
		LanternmouthTerrain.LOD0_PATH, LanternmouthTerrain.LOD1_PATH, LanternmouthTerrain.LOD2_PATH,
		LanternmouthTerrain.FOLIAGE_PATH, LanternmouthTerrain.PROP_WATCHFIRE_BEACON,
		LanternmouthTerrain.PROP_DERELICT_CAIRN, LanternmouthTerrain.PROP_GUM_CLUSTER,
		LanternmouthTerrain.PROP_QUARRY_DERRICK, LanternmouthTerrain.PROP_SHIPYARD_SLIP,
	]:
		var raw_bytes := FileAccess.get_file_as_bytes(glb_p)
		check(raw_bytes.size() > 32, "GLB readable: " + glb_p)
		var hdr_len := mini(raw_bytes.size(), 8192)
		var hdr_text := raw_bytes.slice(0, hdr_len).get_string_from_ascii()
		check(not _contains_forbidden_real_name(hdr_text), "Zero real-world names in GLB metadata: " + glb_p)

	# Boot BayMain with isolated non-saving runtime
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	# 2) Stream Lanternmouth Bay & verify Multi-LOD, HeightMapShape3D & wild landmarks
	var approach_world := LanternmouthTerrain.local_to_world(LanternmouthTerrain.EASTERN_APPROACH_LOCAL)
	var narrows_world := LanternmouthTerrain.local_to_world(LanternmouthTerrain.NARROWS_HARBOUR_LOCAL)
	var basin_water := LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_WATER_LOCAL)
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = approach_world
	scene.sim.yaw = -PI * 0.5  ## Facing due west into The Lantern Narrows
	scene.sim.speed = 36.0
	scene.sim.wet = false
	scene.clock = 116.0
	scene._update_conditions(true)
	var t_stream0 := Time.get_ticks_usec()
	scene._sync_world_views(DT)
	var stream_ms := float(Time.get_ticks_usec() - t_stream0) / 1000.0
	await physics_frame
	await physics_frame

	var pf = scene.frontier
	check(pf.active_chunks.has(LanternmouthTerrain.CHUNK_COORD), "Lanternmouth Bay chunk_-6_1 streamed cleanly")
	var lm_node: Node3D = pf.get_lanternmouth_node()
	check(lm_node != null, "LanternmouthTerrain node mounted inside chunk_-6_1")
	check(lm_node.find_child("TerrainLOD0", true, false) != null, "TerrainLOD0 present")
	check(lm_node.find_child("TerrainLOD1", true, false) != null, "TerrainLOD1 present")
	check(lm_node.find_child("TerrainLOD2", true, false) != null, "TerrainLOD2 present")
	check(lm_node.find_child("LanternmouthFoliage", true, false) != null, "LanternmouthFoliage present")
	check(lm_node.find_child("WatchfireHeadBeacon", true, false) != null, "WatchfireHeadBeacon prop mounted")
	check(lm_node.find_child("Cairn_GalewatchStrand", true, false) != null, "Galewatch Strand derelict cairn mounted")
	check(lm_node.find_child("Cairn_SaltcreekStrand", true, false) != null, "Saltcreek Strand derelict cairn mounted")
	check(lm_node.find_child("Cairn_CedarstrandCove", true, false) != null, "Cedarstrand Cove derelict cairn mounted")
	check(lm_node.find_child("Cairn_LanternBasin", true, false) != null, "Lantern Basin derelict cairn mounted")
	for child_n in lm_node.find_children("*", "", true, false):
		check(not _contains_forbidden_real_name(child_n.name), "Node name strictly fictional: " + child_n.name)

	# 3) Exact analytical surface.bin vs Godot HeightMapShape3D physics raycast parity (< 0.03 m!)
	var sample_locals := [
		["Galewatch Strand", LanternmouthTerrain.NORTH_BEACH_LOCAL],
		["Saltcreek Strand", LanternmouthTerrain.WEST_BEACH_LOCAL],
		["Cedarstrand Cove", LanternmouthTerrain.SOUTH_BEACH_LOCAL],
		["Lantern Basin Shore", LanternmouthTerrain.INNER_BAY_SHORE_LOCAL],
		["Watchfire Head", LanternmouthTerrain.WATCHFIRE_HEAD_LOCAL + Vector3(-5.0, 0.0, 0.0)],
		["Redstone Point", LanternmouthTerrain.REDSTONE_POINT_LOCAL],
		["Galewatch Ridge", LanternmouthTerrain.NORTH_CLIFFS_LOCAL],
		["Ochre Escarpment", LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL],
		["Upper Quarry Bench", LanternmouthTerrain.WEST_QUARRY_UPPER_LOCAL],
		["Cedarstrand Terrace", LanternmouthTerrain.SOUTH_TIMBER_LOCAL],
		["South Basin Cove", LanternmouthTerrain.SOUTH_COVE_LOCAL],
		["Narrows Channel Seabed", LanternmouthTerrain.NARROWS_HARBOUR_LOCAL],
		["Lantern Basin Seabed", LanternmouthTerrain.INNER_BAY_WATER_LOCAL],
	]
	var max_parity_err := 0.0
	for sl in sample_locals:
		var lbl := str(sl[0])
		var wp := LanternmouthTerrain.local_to_world(sl[1] as Vector3)
		var analytical_y := LanternmouthTerrain.raw_floor_at(wp)
		var ray_hit: Dictionary = scene.shore.trace(Vector3(wp.x, 120.0, wp.z), Vector3(wp.x, -20.0, wp.z), ShoreContact.TERRAIN)
		check(not ray_hit.is_empty(), "HeightMapShape3D hit at " + lbl)
		if not ray_hit.is_empty():
			var hit_y := float((ray_hit["position"] as Vector3).y)
			var err := absf(hit_y - analytical_y)
			max_parity_err = maxf(max_parity_err, err)
			check(err <= 0.03, "Height parity <= 0.03m at %s (analytical=%.3f, physics=%.3f, err=%.4f)" % [lbl, analytical_y, hit_y, err])

	# Verify EVERY wild prop sits on flat terrain (8-point perimeter ring drop + normal check, zero floating!)
	var props_root := lm_node.find_child("WildCoastalLandmarks", true, false) as Node3D
	check(props_root != null and props_root.get_child_count() == 14, "All 14 wild coastal landmarks populated (%d)" % (props_root.get_child_count() if props_root != null else 0))
	if props_root != null:
		for pc in props_root.get_children():
			var p3 := pc as Node3D
			if p3 == null:
				continue
			var gp := p3.global_position
			var ground_y := LanternmouthTerrain.raw_floor_at(gp)
			var gn := LanternmouthTerrain.normal_at(gp)
			check(absf(gp.y - ground_y) <= 0.30, "Landmark %s center grounded cleanly (y=%.2f vs ground=%.2f)" % [p3.name, gp.y, ground_y])
			check(gn.y >= 0.92, "Landmark %s sits on flat ground (ny=%.3f >= 0.92)" % [p3.name, gn.y])
			var ring_r := 2.6 if p3.name.begins_with("Cairn_") or p3.name.begins_with("Watchfire") else 2.2
			var max_drop := 0.0
			for ri in 8:
				var ang := float(ri) * (TAU / 8.0)
				var rp := Vector3(gp.x + cos(ang) * ring_r, 0.0, gp.z + sin(ang) * ring_r)
				max_drop = maxf(max_drop, gp.y - LanternmouthTerrain.raw_floor_at(rp))
			var drop_lim := 0.35 if p3.name.begins_with("Cairn_") or p3.name.begins_with("Watchfire") else 0.55
			check(max_drop <= drop_lim, "Landmark %s perimeter drop <= %.2fm (got %.2fm)" % [p3.name, drop_lim, max_drop])

	# Capture Shot 1: Cockpit / Chase approach flying west through The Lantern Narrows!
	scene.sim.pos = LanternmouthTerrain.local_to_world(Vector3(385.0, 26.0, -44.0))
	scene.sim.yaw = -PI * 0.52
	scene.sim.roll = -0.14
	scene.sim.pitch = -0.05
	scene.sim.speed = 38.0
	scene.sim.wet = false
	scene.plane.position = scene.sim.pos
	scene.plane.rotation = Vector3(scene.sim.pitch, -scene.sim.yaw, scene.sim.roll)
	await _capture(
		"lb1-01-cockpit-narrows-approach",
		scene.sim.pos + Vector3(24.0, 8.0, 9.0),
		LanternmouthTerrain.local_to_world(Vector3(40.0, 12.0, -25.0)),
		116.0,
		62.0
	)

	# 4) Real seaplane flight west through The Lantern Narrows -> splashdown inside Lantern Basin (0 contacts!)
	scene.sim.pos = LanternmouthTerrain.local_to_world(Vector3(420.0, 28.0, -47.0))
	scene.sim.yaw = -PI * 0.5
	scene.sim.pitch = -0.04
	scene.sim.roll = 0.0
	scene.sim.speed = 36.0
	scene.sim.wet = false
	var mid_channel := LanternmouthTerrain.local_to_world(Vector3(165.0, 0.9, -47.0))
	var passed_narrows := false
	var flight_contacts := 0
	var splashed_in_basin := false
	for fi in 780:
		if not passed_narrows and scene.sim.pos.x <= mid_channel.x + 12.0:
			passed_narrows = true
		var target_w := basin_water if passed_narrows else mid_channel
		var dx: float = target_w.x - scene.sim.pos.x
		var dz: float = target_w.z - scene.sim.pos.z
		var dist_t := Vector2(dx, dz).length()
		var dist_basin := Vector2(basin_water.x - scene.sim.pos.x, basin_water.z - scene.sim.pos.z).length()
		var desired_yaw := atan2(dx, -dz)
		var yaw_err := wrapf(desired_yaw - scene.sim.yaw, -PI, PI)
		var turn_cmd := clampf(yaw_err * 2.2, -1.0, 1.0)
		var power_cmd := 0.55 if (dist_basin > 210.0 and not scene.sim.wet) else (0.35 if (scene.sim.wet and dist_basin > 65.0) else (-1.0 if scene.sim.wet else 0.0))
		var nose_cmd := -0.30 if (not scene.sim.wet and scene.sim.pos.y > 4.5 and dist_basin < 290.0) else (0.18 if (not scene.sim.wet and scene.sim.pos.y <= 4.5) else 0.0)
		var prev_p: Vector3 = scene.sim.pos
		var prev_y: float = scene.sim.yaw
		step_world(power_cmd, nose_cmd, turn_cmd)
		if not scene.shore.aircraft_motion(prev_p, scene.sim.pos - prev_p, scene.sim.yaw, prev_y).is_empty():
			flight_contacts += 1
		if scene.sim.wet and dist_basin < 95.0:
			splashed_in_basin = true
			if scene.sim.speed <= 4.5:
				break
	check(flight_contacts == 0, "Zero false contacts flying eastern entrance through The Lantern Narrows (contacts=%d)" % flight_contacts)
	check(splashed_in_basin and scene.sim.wet, "Seaplane splashed down cleanly inside sheltered Lantern Basin (wet=%s, pos=%s)" % [str(scene.sim.wet), str(scene.sim.pos)])

	# 5) Test [E] Step Ashore -> Swim <-> Wade <-> Walk -> Steep Cliff Block -> [E] Reboard across ALL THREE beaches + Basin!
	var beach_tests := [
		["Galewatch Strand", LanternmouthTerrain.NORTH_BEACH_LOCAL, Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0)],
		["Saltcreek Strand", LanternmouthTerrain.WEST_BEACH_LOCAL, Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)],
		["Cedarstrand Cove", LanternmouthTerrain.SOUTH_BEACH_LOCAL, Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0)],
	]
	for bt in beach_tests:
		var bname := str(bt[0])
		var bloc: Vector3 = bt[1]
		var sea_dir: Vector3 = bt[2]
		var land_dir: Vector3 = bt[3]
		var bworld := LanternmouthTerrain.local_to_world(bloc)
		# Park seaplane in clear offshore water outside beach apron
		var park_w := bworld + sea_dir * 26.0
		park_w.y = 0.9
		scene.mode = "craft"
		scene.pilot_walk.exit()
		scene.sim.pos = park_w
		scene.sim.wet = true
		scene.sim.speed = 0.0
		scene.sim.throttle = 0.0
		scene.sim.yaw = atan2(land_dir.x, -land_dir.z)
		step_world()
		check(scene.can_step_ashore(), "[E] can_step_ashore active offshore at " + bname)
		tap(KEY_E)
		check(scene.mode == "foot", "[E] stepped ashore cleanly onto " + bname)
		check(scene.pilot_walk.surface_name.find("Lanternmouth") >= 0, "Surface name identifies Lanternmouth at %s (%s)" % [bname, scene.pilot_walk.surface_name])
		check(not scene.shore.under_terrain(scene.pilot_walk.pos + Vector3.UP * 0.65), "Aviator not clipped under terrain at " + bname)

		if bname == "Galewatch Strand":
			# Capture Shot 2: Walking on Galewatch Strand beside the derelict cairn & sandstone headland
			scene.pilot_walk.yaw = -0.35
			scene.pilot_walk.rotation.y = -scene.pilot_walk.yaw
			await _capture(
				"lb1-02-galewatch-strand-walk",
				scene.pilot_walk.pos + Vector3(-11.5, 4.2, -13.5),
				scene.pilot_walk.pos + Vector3(6.0, 4.8, 12.0),
				118.0,
				58.0
			)

		# Walk seaward -> wade -> swim -> walk back onto dry beach!
		var saw_wade := false
		var saw_swim := false
		scene.pilot_walk.yaw = atan2(sea_dir.x, -sea_dir.z)
		for _wi in 240:
			step_world(0.0, 0.0, 0.0, 1.0, 0.0)
			if scene.pilot_walk.is_wading:
				saw_wade = true
			if scene.pilot_walk.travel_state == "swim":
				saw_swim = true
				break
		check(saw_wade, "Beach wade triggered walking seaward at " + bname)
		check(saw_swim, "Smooth transition from wade into swim at " + bname)

		# Swim back landward onto beach -> restores ground state cleanly
		scene.pilot_walk.yaw = atan2(land_dir.x, -land_dir.z)
		var returned_dry := false
		for _ri in 260:
			step_world(0.0, 0.0, 0.0, 1.0, 0.0)
			if scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.floor_y >= 0.35:
				returned_dry = true
				break
		check(returned_dry, "Swimmer waded smoothly back onto dry sand at " + bname)
		check(not scene.shore.under_terrain(scene.pilot_walk.pos + Vector3.UP * 0.65), "Zero terrain clipping after swim return at " + bname)

		# Walk directly toward the sheer sandstone escarpment behind the beach -> steep cliff must block climbing!
		var start_inland_y: float = scene.pilot_walk.pos.y
		var max_climbed_y := start_inland_y
		var clipped_cliff := false
		for _ci in 240:
			step_world(0.0, 0.0, 0.0, 1.0, 0.0)
			max_climbed_y = maxf(max_climbed_y, scene.pilot_walk.pos.y)
			if scene.shore.under_terrain(scene.pilot_walk.pos + Vector3.UP * 0.85):
				clipped_cliff = true
		check(not clipped_cliff, "Zero headland clipping walking into cliff escarpment at " + bname)
		check(max_climbed_y < 14.0, "Steep sandstone cliff blocked unrealistic vertical scaling at %s (max_y=%.2fm)" % [bname, max_climbed_y])

		# Real turnaround & walk back from cliff base toward the parked seaplane (ZERO teleporting!)
		for _bi in 260:
			var to_c := Vector2(park_w.x - scene.pilot_walk.pos.x, park_w.z - scene.pilot_walk.pos.z)
			scene.pilot_walk.yaw = atan2(to_c.x, -to_c.y)
			step_world(0.0, 0.0, 0.0, 1.0, 0.0)
			if scene.near_craft():
				break
		check(scene.near_craft(), "[E] near_craft reached organically on foot without wedging at " + bname)
		tap(KEY_E)
		check(scene.mode == "craft", "[E] reboarded seaplane cleanly from " + bname)

	# 5b) Mainland Lantern Basin Harbour Shore [E] step-ashore, inland walkability & Harbour Skiff [E] check!
	var ib_shore := LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_SHORE_LOCAL)
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = basin_water
	scene.sim.wet = true
	scene.sim.speed = 0.0
	scene.sim.throttle = 0.0
	scene.sim.yaw = 0.0
	step_world()
	check(scene.can_step_ashore(), "[E] can_step_ashore active in Lantern Basin harbour channel")
	tap(KEY_E)
	check(scene.mode == "foot" and scene.pilot_walk.pos.distance_to(ib_shore) <= 12.0, "[E] stepped onto mainland Lantern Basin shore")
	# Walk north inland up the gentle mainland harbour apron (proves NOT an isolated offshore sandbar!)
	scene.pilot_walk.yaw = 0.0  ## Due north (-Z)
	var ib_max_y: float = scene.pilot_walk.pos.y
	for _mi in 140:
		step_world(0.0, 0.0, 0.0, 1.0, 0.0)
		ib_max_y = maxf(ib_max_y, scene.pilot_walk.pos.y)
	check(scene.pilot_walk.travel_state == "ground" and ib_max_y >= 2.2, "Lantern Basin shore walks directly inland onto mainland (max_y=%.2fm)" % ib_max_y)
	# Walk south back to water's edge and reboard seaplane
	for _ri2 in 160:
		var to_b := Vector2(basin_water.x - scene.pilot_walk.pos.x, basin_water.z - scene.pilot_walk.pos.z)
		scene.pilot_walk.yaw = atan2(to_b.x, -to_b.y)
		step_world(0.0, 0.0, 0.0, 1.0, 0.0)
		if scene.near_craft():
			break
	check(scene.near_craft(), "[E] reboard reachable from Lantern Basin shore")
	tap(KEY_E)
	check(scene.mode == "craft", "[E] reboarded seaplane from Lantern Basin shore")

	# Harbour Skiff step_ashore_from_boat + near_skiff + reboard check in Lantern Basin
	if scene.skiff != null:
		scene.skiff.pos = basin_water + Vector3(8.0, 0.0, 0.0)
		scene.skiff.yaw = 0.0
		scene.skiff.speed = 0.0
		scene.mode = "boat"
		scene.skiff.seated = true
		step_world()
		check(scene.step_ashore_from_boat(), "Harbour Skiff stepped ashore cleanly onto Lantern Basin")
		check(scene.mode == "foot" and scene.pilot_walk.travel_state == "ground", "Skiff step-ashore placed aviator on dry Lantern Basin shore")
		check(scene.near_skiff(), "near_skiff active on Lantern Basin shore")
		check(scene.board_skiff(), "Re-boarded Harbour Skiff cleanly from Lantern Basin shore")
		scene.skiff.seated = false
		scene.mode = "craft"

	# 5c) Sheer sea-cliff swim haul-out rejection (P1-4): swimming beside a sheer sandstone cliff must NOT haul onto cliff face!
	var tested_sheer := false
	for sx_i in range(160, 310, 2):
		for sz_i in range(-220, -60, 2):
			var sp_w := LanternmouthTerrain.local_to_world(Vector3(float(sx_i), 0.0, float(sz_i)))
			var sh := LanternmouthTerrain.raw_floor_at(sp_w)
			var sn := LanternmouthTerrain.normal_at(sp_w)
			if sh >= 0.35 and sh <= 1.55 and sn.y < 0.55:
				check(LanternmouthTerrain.walkable_floor_y(sp_w, 1.35, true) < -100.0, "Sheer sea-cliff (h=%.2f, ny=%.2f) rejected from walkable_floor_y / swim haul-out" % [sh, sn.y])
				# Also verify actual BayMain._nearest_swim_haulout rejects climbing directly onto that sheer cliff!
				var sea_out := Vector3(sn.x, 0.0, sn.z).normalized()
				var swim_p := Vector3(sp_w.x + sea_out.x * 2.2, PilotWalk.SWIM_SURFACE_Y, sp_w.z + sea_out.z * 2.2)
				scene.mode = "foot"
				scene.pilot_walk.enter(swim_p, atan2(-sea_out.x, sea_out.z), "water", "Cove Water", swim_p, Vector2(12000.0, 12000.0), PilotWalk.SWIM_SURFACE_Y, scene.sim.pos)
				scene.pilot_walk.enter_swim(swim_p)
				var haul_cliff: Dictionary = scene._nearest_swim_haulout(swim_p, 3.8)
				check(haul_cliff.is_empty(), "BayMain._nearest_swim_haulout refuses sheer sea-cliff haul-out (got %s)" % str(haul_cliff))
				tested_sheer = true
				break
		if tested_sheer:
			break
	check(tested_sheer, "Located and verified sheer sea-cliff swim haul-out rejection")

	# 6) Capture Shot 3: Watchfire Head Clifftop Overlook (comparing epic scale & sheltered bay!)
	var wf_world := LanternmouthTerrain.local_to_world(LanternmouthTerrain.WATCHFIRE_HEAD_LOCAL)
	var wf_ground := LanternmouthTerrain.raw_floor_at(wf_world)
	scene.mode = "foot"
	scene.pilot_walk.enter(Vector3(wf_world.x - 8.5, wf_ground, wf_world.z + 6.5), -2.15, "pontoon", "Lanternmouth · Watchfire Head", wf_world, Vector2(12000.0, 12000.0), wf_ground, scene.sim.pos)
	scene.flash("Surveying Watchfire Head clifftop ruin above The Lantern Narrows.")
	scene.sim.pos = basin_water
	scene.sim.wet = true
	scene.sim.speed = 0.0
	scene.plane.position = basin_water
	await _capture(
		"lb1-03-watchfire-clifftop-overlook",
		Vector3(wf_world.x + 18.0, wf_ground + 11.5, wf_world.z - 14.0),
		LanternmouthTerrain.local_to_world(Vector3(-25.0, 14.0, 45.0)),
		122.0,
		60.0
	)

	# 7) Capture Shot 4: Golden Dusk Lantern Basin Panorama (day -> golden dusk -> night -> squall shader check!)
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = basin_water
	scene.sim.yaw = -0.35
	scene.sim.wet = true
	scene.sim.speed = 0.0
	scene.plane.position = scene.sim.pos
	scene.plane.rotation = Vector3(0.0, -scene.sim.yaw, 0.0)
	scene.flash("Moored inside sheltered Lantern Basin at golden dusk.")
	await _capture(
		"lb1-04-lantern-basin-golden-dusk",
		LanternmouthTerrain.local_to_world(Vector3(128.0, 20.0, -76.0)),
		LanternmouthTerrain.local_to_world(Vector3(56.0, 6.0, -114.0)),
		228.0,
		62.0
	)

	# Check SkyClock midday / golden dusk / night / squall atmosphere syncing on cliff shader
	var cmat: ShaderMaterial = lm_node.get("_cliff_mat") as ShaderMaterial
	check(cmat != null, "Lanternmouth cliff ShaderMaterial bound")
	if cmat != null:
		scene.clock = 120.0
		scene._update_conditions(true)
		var day_val := float(cmat.get_shader_parameter("daylight_factor"))
		scene.clock = 228.0
		scene._update_conditions(true)
		var gold_val := float(cmat.get_shader_parameter("golden_factor"))
		scene.clock = 320.0
		scene._update_conditions(true)
		var night_val := float(cmat.get_shader_parameter("daylight_factor"))
		scene.clock = 530.0
		scene._update_conditions(true)
		var sq_val := float(cmat.get_shader_parameter("squall_factor"))
		check(day_val > 0.85, "Midday daylight_factor active (%.2f)" % day_val)
		check(gold_val > 0.80, "Golden dusk golden_factor active (%.2f)" % gold_val)
		check(night_val < 0.15, "Night daylight_factor drops cleanly (%.2f)" % night_val)
		check(sq_val > 0.80, "Passing squall squall_factor active (%.2f)" % sq_val)

	# 8) Chunk eviction & fast warm re-stream verification (no memory leak, no streaming stall!)
	scene.sim.pos = Vector3(-320.0, 30.0, 620.0)
	var evict_stat: Dictionary = pf.update_streaming(scene.sim.pos)
	check(int(evict_stat["active_chunks"]) == 0, "Returning to First Light Bay evicts Lanternmouth cleanly (0 leaks)")
	var t_lm0 := Time.get_ticks_usec()
	pf._load_chunk(LanternmouthTerrain.CHUNK_COORD)
	var lm_warm_ms := float(Time.get_ticks_usec() - t_lm0) / 1000.0
	var t_warm0 := Time.get_ticks_usec()
	scene.sim.pos = basin_water
	pf.update_streaming(scene.sim.pos)
	var warm_ms := float(Time.get_ticks_usec() - t_warm0) / 1000.0
	check(pf.active_chunks.has(LanternmouthTerrain.CHUNK_COORD), "Lanternmouth re-streams cleanly on return")
	check(lm_warm_ms < 25.0, "Warm Lanternmouth single-chunk load fast (< 25 ms; got %.2f ms)" % lm_warm_ms)
	check(warm_ms < 160.0, "Warm 3x3 Frontier ring stream fast (< 160 ms; got %.2f ms)" % warm_ms)

	scene.queue_free()
	await process_frame

	if failures == 0:
		print("PASS: lb1_lanternmouth_terrain_scale_test (%d/%d checks, max_height_err=%.4fm, cold_stream=%.1fms, lm_warm=%.2fms, ring_warm=%.1fms)" % [
			checks_run, checks_run, max_parity_err, stream_ms, lm_warm_ms, warm_ms
		])
		quit(0)
	else:
		push_error("FAIL: lb1_lanternmouth_terrain_scale_test (%d/%d failed)" % [failures, checks_run])
		quit(1)
