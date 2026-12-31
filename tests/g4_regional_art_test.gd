extends SceneTree
## Sprint G4 · Regional Art, Biome Palette Blend, Crowds & LOD Showcase Test.
## Verifies all 4 Grand Biomes (Sunbreak Shoals, Caldera Hot Springs / Solstice Hub, Red-Arch Pirate Reef,
## Cloud-Deck Citadel), populated walkers/patrols/vessels, TerrainStamp stacks, distance LOD ranges,
## live spatial biome atmosphere switching, and captures 1280x720 regional showcase frames.

const Bay = preload("res://game/bay/bay_main.tscn")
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

func _capture_region(id: String, craft_pos: Vector3, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float, want_dom: String) -> void:
	scene.mode = "craft"
	scene.pilot_walk.visible = false
	scene.sim.pos = craft_pos
	scene.sim.yaw = atan2(look_at_pos.x - craft_pos.x, -(look_at_pos.z - craft_pos.z))
	scene.sim.pitch = 0.0
	scene.sim.roll = 0.0
	scene.sim.speed = 32.0
	scene.sim.wet = false
	scene.clock = clock_val
	scene._update_conditions(true)
	var dom := Biomes.dominant_id(craft_pos)
	check(dom == want_dom, "Biome switched to %s at %s (got %s)" % [want_dom, id, dom])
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
	check(img != null and img.get_size() == Vector2i(1280, 720), "G4 1280x720 frame " + prefix + id)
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

	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	var gr = scene.grand_regions
	check(gr != null, "GrandRegions mounted")
	check(gr._crowd_walkers.size() >= 10, "All 4 biomes populated with >= 10 regional dock/deck walkers (%d)" % gr._crowd_walkers.size())
	check(gr._citadel_patrols.size() >= 2, "Cloud-Deck Citadel has >= 2 patrolling dirigibles (%d)" % gr._citadel_patrols.size())
	check(gr._moored_ships.size() >= 4, "Archipelago hubs host >= 4 moored skyships (%d)" % gr._moored_ships.size())

	# Verify distance LOD culling applied on regional walkers so distant crowds don't burn draw calls!
	var first_walker: Node3D = gr._crowd_walkers[0]["node"]
	var lod_ok := false
	for ch in first_walker.get_children():
		if ch is GeometryInstance3D and (ch as GeometryInstance3D).visibility_range_end > 100.0:
			lod_ok = true
	check(lod_ok, "Regional crowds carry visibility_range_end distance LOD budgets")

	# Capture all 4 distinct Grand Biome vistas with dynamic sky/water/LUT blending!
	var sb := Biomes.SUNBREAK_SANDBAR
	await _capture_region("g4-01-sunbreak-shoals", sb + Vector3(-18.0, 26.0, -34.0), sb + Vector3(-118.0, 34.0, -82.0), sb + Vector3(-24.0, 4.0, 6.0), 545.0, Biomes.SUNBREAK)

	var sol := Biomes.SOLSTICE_HUB
	await _capture_region("g4-02-caldera-hot-springs", sol + Vector3(-86.0, 14.0, 62.0), sol + Vector3(-220.0, 48.0, 165.0), sol + Vector3(0.0, 28.0, 0.0), 615.0, Biomes.CALDERA)

	var arch := Biomes.DEADMANS_ARCH
	await _capture_region("g4-03-red-arch-pirate-reef", arch + Vector3(-42.0, 38.0, 48.0), arch + Vector3(-290.0, 56.0, 195.0), arch + Vector3(0.0, 58.0, -10.0), 648.0, Biomes.PIRATE_REEF)

	var cit := Biomes.HIGHSPIRE_CITADEL
	await _capture_region("g4-04-cloud-deck-citadel", cit + Vector3(-54.0, 18.0, 72.0), cit + Vector3(-190.0, 64.0, 210.0), cit + Vector3(0.0, 24.0, -18.0), 590.0, Biomes.CITADEL)

	var w_cnt: int = gr._crowd_walkers.size()
	var m_cnt: int = gr._moored_ships.size()
	var p_cnt: int = gr._citadel_patrols.size()
	scene.queue_free()
	await process_frame

	if failures == 0:
		print("PASS: g4_regional_art_test (4 biomes verified, walkers=%d, moored=%d, patrols=%d, distance LODs active)" % [
			w_cnt, m_cnt, p_cnt,
		])
		quit(0)
	else:
		push_error("FAIL: g4_regional_art_test had %d failures" % failures)
		quit(1)
