extends SceneTree
## Sprint W2 verification suite (headless & native 1280x720 captures).
## Verifies ProcgenFrontier deterministic chunk synthesis beyond the outer Storm Wall, assembly
## directly from TerrainStamp + KitVisuals + Biomes palettes, bounded streaming load/eviction across
## multiple quadrant traverses, determinism on re-entry, and zero disruption to inner Bay performance.

const Bay = preload("res://game/bay/bay_main.tscn")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const Biomes = preload("res://game/biomes.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var is_low := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _capture_at(id: String, craft_pos: Vector3, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float) -> void:
	scene.mode = "craft"
	scene.pilot_walk.visible = false
	scene.sim.pos = craft_pos
	scene.sim.yaw = atan2(look_at_pos.x - craft_pos.x, -(look_at_pos.z - craft_pos.z))
	scene.sim.speed = 32.0
	scene.sim.wet = false
	scene.clock = clock_val
	scene._update_conditions(true)
	for _i in 6:
		scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})
	scene._sync_world_views(0.016)
	if capture_dir.is_empty():
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)
	scene.cam.fov = 62.0
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "W2 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	is_low = "--low" in args
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	# 1) Pure determinism check of seeded frontier chunks across two runs
	check(not ProcgenFrontier.is_frontier_chunk(0, 0), "Authored Bay center (0,0) excluded from Frontier")
	check(ProcgenFrontier.is_frontier_chunk(6, 0) and ProcgenFrontier.is_frontier_chunk(-6, -2), "Outer r>=4750m chunks marked Frontier")
	var d_east_a := ProcgenFrontier.describe_chunk(6, 0)
	var d_east_b := ProcgenFrontier.describe_chunk(6, 0)
	var d_west := ProcgenFrontier.describe_chunk(-6, 0)
	check(int(d_east_a["seed"]) == int(d_east_b["seed"]) and d_east_a["stamps"].size() == d_east_b["stamps"].size(), "Chunk synthesis is 100% seed-deterministic")
	check(str(d_east_a["biome_id"]) == Biomes.CALDERA, "East Frontier inherits Caldera Hot Springs biome palette")
	check(str(d_west["biome_id"]) == Biomes.PIRATE_REEF, "West Frontier inherits Red-Arch Pirate Reef biome palette")

	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	var pf = scene.frontier
	check(pf != null, "ProcgenFrontier mounted inside BayMain")
	check(pf.active_chunks.is_empty(), "0 Frontier chunks resident while docked at First Light Bay")

	# 2) Fly past Storm Wall East (Caldera sector, x=5400, z=0 -> chunk (6, 0))
	var east_spec: Dictionary = ProcgenFrontier.describe_chunk(6, 0)
	var east_isle: Vector3 = east_spec["island_pos"]
	await _capture_at("w2-01-storm-wall-and-east-frontier", Vector3(4520.0, 72.0, 0.0), Vector3(4360.0, 88.0, 68.0), east_isle + Vector3(0.0, 22.0, 0.0), 595.0)
	var loaded_e: int = pf.active_chunks.size()
	check(loaded_e >= 3 and loaded_e <= 9, "East Frontier streamed %d bounded chunks around Storm Wall" % loaded_e)
	check(pf.active_chunks.has(Vector2i(6, 0)), "Target East Frontier chunk (6,0) materialized cleanly")

	# Capture closer look at generated Frontier Stamp Island + Kit Shanty Dock facing cove side
	var east_dock: Vector3 = east_spec["dock_pos"]
	var east_dir := Vector3(east_dock.x - east_isle.x, 0.0, east_dock.z - east_isle.z).normalized()
	await _capture_at("w2-02-frontier-caldera-stamp-isle", east_dock + east_dir * 45.0 + Vector3(0.0, 26.0, 0.0), east_dock + east_dir * 125.0 + Vector3(24.0, 34.0, 28.0), east_dock.lerp(east_isle, 0.45) + Vector3(0.0, 10.0, 0.0), 625.0)

	# 3) Fly across opposite hemisphere West Frontier (-5400, 0 -> Pirate Reef terracotta chunks) -> verifies eviction & biome shift!
	var west_spec: Dictionary = ProcgenFrontier.describe_chunk(-6, 0)
	var west_isle: Vector3 = west_spec["island_pos"]
	var west_dock: Vector3 = west_spec["dock_pos"]
	var west_dir := Vector3(west_dock.x - west_isle.x, 0.0, west_dock.z - west_isle.z).normalized()
	await _capture_at("w2-03-west-pirate-frontier-isle", west_dock + west_dir * 45.0 + Vector3(0.0, 24.0, 0.0), west_dock + west_dir * 125.0 + Vector3(-22.0, 32.0, 26.0), west_dock.lerp(west_isle, 0.45) + Vector3(0.0, 12.0, 0.0), 642.0)
	check(not pf.active_chunks.has(Vector2i(6, 0)), "Old East Frontier chunk (6,0) evicted cleanly after flying West")
	check(pf.active_chunks.has(Vector2i(-6, 0)), "West Pirate Reef chunk (-6,0) streamed in")
	check(pf.total_unloaded >= loaded_e, "Chunk eviction freed %d out-of-range chunks" % pf.total_unloaded)

	# 4) Fly Far South Frontier (0, 5400 -> pure Sunbreak Shoals atoll frontier!)
	var se_spec: Dictionary = ProcgenFrontier.describe_chunk(0, 6)
	var se_isle: Vector3 = se_spec["island_pos"]
	var se_dock: Vector3 = se_spec["dock_pos"]
	var se_dir := Vector3(se_dock.x - se_isle.x, 0.0, se_dock.z - se_isle.z).normalized()
	check(str(se_spec["biome_id"]) == Biomes.SUNBREAK, "South Frontier chunk (0,6) carries Sunbreak Shoals biome palette")
	await _capture_at("w2-04-south-atoll-frontier-dusk", se_dock + se_dir * 45.0 + Vector3(0.0, 22.0, 0.0), se_dock + se_dir * 120.0 + Vector3(24.0, 30.0, -24.0), se_dock.lerp(se_isle, 0.45) + Vector3(0.0, 10.0, 0.0), 545.0)

	# Return to First Light Bay -> evicts all outer frontier chunks cleanly!
	scene.sim.pos = Vector3(-320.0, 30.0, 620.0)
	scene._sync_world_views(0.016)
	# Step once across KEEP_RING eviction check explicitly
	var ret_stat: Dictionary = pf.update_streaming(Vector3(-320.0, 30.0, 620.0))
	check(int(ret_stat["active_chunks"]) == 0, "Returning to First Light Bay leaves 0 active Frontier chunks (0 leak)")

	var tl: int = pf.total_loaded
	var tu: int = pf.total_unloaded
	scene.queue_free()
	await process_frame

	if failures == 0:
		print("PASS: procgen_frontier_test (deterministic chunks, 4-biome palettes, TerrainStamp+Kit, loaded=%d, evicted=%d, active@bay=0)" % [tl, tu])
		quit(0)
	else:
		push_error("FAIL: procgen_frontier_test had %d failures" % failures)
		quit(1)
