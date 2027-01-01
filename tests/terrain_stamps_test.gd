extends SceneTree
## Sprint W1 verification suite (headless & native 1280x720 captures).
## Verifies modular TerrainStamp kit (Sea Stacks, Cave Mesa, Sea Arch, Cliff Shelves & Build Plateaus),
## First Light Bay cliff rebuild with walkable cliff-top build terraces, climbing Cargo Net to build
## on the Cliff Bluff Terrace, flying Albatross through First Light Sea Arch, Skiff inside West Cove
## Grotto cave pocket, and cold save persistence.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const TerrainStamp = preload("res://game/terrain/terrain_stamp.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://w1-terrain-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, walk_turn := 0.0, keys := {}, sprint := false) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": walk_turn, "sprint": sprint, "keys": keys,
	})

func tap(code: int) -> void:
	step(0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	step()

func steer_walk(target: Vector3, max_ticks := 360, sprint := true, stop_dist := 1.0) -> void:
	for _i in max_ticks:
		var d: Vector3 = target - scene.pilot_walk.pos
		if Vector2(d.x, d.z).length() <= stop_dist:
			break
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(0.0, 0.0, 0.0, 1.0 if absf(err) < 0.7 else 0.25, clampf(err * 2.6, -1.0, 1.0), {KEY_SHIFT: true} if sprint else {}, sprint)

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)

func _frame_cam(look_at_pos: Vector3, cam_pos: Vector3) -> void:
	if capture_dir.is_empty() or scene.cam == null:
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)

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

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)

	# 1. Verify TerrainStamp registration of walkable cliff build plateaus & sockets
	check(FirstLightBay.extra_surfaces.size() >= 3 and FirstLightBay.extra_sockets.size() >= 6, "First Light Bay stamped >=3 walkable cliff plateaus and >=6 clifftop build sockets")
	var high_plat_pos: Vector3 = FirstLightBay.CENTER + Vector3(-62.0, 24.0, 82.0)
	var fy_west: float = FirstLightBay.walkable_floor(high_plat_pos)
	check(is_equal_approx(fy_west, 24.0) and FirstLightBay.surface_name(high_plat_pos) == "West Overlook Plateau", "West Overlook Plateau registered cleanly as walkable build terrace at y=24m")

	# Gather driftwood & scrap on beach -> Climb Cliff Net -> Walk onto First Light Bluff Terrace (y=10.6m) & Build!
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 320, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.2), 180, true, 1.0)
	for _i in 3: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 320, true, 1.2)
	for _i in 3: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(12.0, FirstLightBay.BEACH_Y, 84.0), 300, true, 1.4)
	tap(KEY_F)
	check(scene.pilot_walk.travel_state == "climb", "Latched onto Cliff Cargo Net")
	for _i in 190:
		step(0.0, 0.0, 0.0, 1.0)
	check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.pos.y >= 10.2, "Climbed onto Cliff Lookout cleanly")

	# Walk south across Lookout Deck onto stamped First Light Bluff Terrace & build Watch Shack onto clifftop socket!
	steer_walk(FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.LOOKOUT_Y, 88.5), 180, false, 0.8)
	scene.pilot_walk.yaw = PI  # facing south toward clifftop socket (13.5, 92.5)!
	tap(KEY_B)
	tap(KEY_0)  # watch_lantern_shack (4 dw, 2 sc)
	tap(KEY_F)
	var lookout_pieces: Array = scene.bay_builder.pieces_with_tag("lookout")
	check(lookout_pieces.size() == 1, "Placed Harbour Watch Shack directly on stamped Cliff Bluff Terrace")
	tap(KEY_B)
	if not lookout_pieces.is_empty():
		var cliff_piece: Vector3 = lookout_pieces[0]["pos"]
		check(cliff_piece.y >= 10.0, "Clifftop build piece grounded at Lookout Bluff altitude (%.1fm)" % cliff_piece.y)
		_frame_cam(cliff_piece + Vector3(0, 2.0, 0), cliff_piece + Vector3(-14.0, 7.0, -18.0))
		await capture("w1-01-bluff-terrace-cliff-build")

	# 2. Verify high West Overlook Plateau (y=24m) walkability + Town Author cliff base placement
	scene.town_author = true
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(-62.0, 24.0, 76.0), PI, "pontoon", "West Overlook Plateau", FirstLightBay.CENTER, Vector2(12000, 12000), 24.0, scene.sim.pos)
	step()
	tap(KEY_B)
	tap(KEY_TAB)
	tap(KEY_4)  # tavern_hall on high West Overlook Plateau!
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("tavern") == 1 and float(scene.bay_builder.pieces_with_tag("tavern")[0]["pos"].y) >= 23.5,
		"Built clifftop Slipway Tavern on high West Overlook Plateau (y=24m)")
	_frame_cam(FirstLightBay.CENTER + Vector3(-62.0, 25.0, 81.0), FirstLightBay.CENTER + Vector3(-24.0, 32.0, 46.0))
	await capture("w1-02-high-overlook-plateau-town")

	# 3. Navigate Harbour Skiff into West Cove Grotto Sea Cave mouth!
	scene.mode = "boat"
	scene.skiff.pos = FirstLightBay.CENTER + Vector3(-42.0, 0.0, 16.0)
	scene.skiff.yaw = -PI * 0.5  # forward = (-1, 0, 0) West into east-facing cave mouth!
	for _i in 260:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.skiff.pos.x < FirstLightBay.CENTER.x - 62.0, "Harbour Skiff glided deep inside glowing West Cove Grotto (x=%.1f)" % (scene.skiff.pos.x - FirstLightBay.CENTER.x))
	_frame_cam(FirstLightBay.CENTER + Vector3(-68.0, 4.0, 16.0), FirstLightBay.CENTER + Vector3(-34.0, 5.5, 11.0))
	await capture("w1-03-west-cove-sea-cave-grotto")

	# 4. Fly Albatross smoothly straight through First Light Sea Arch with zero collisions!
	var arch_center := FirstLightBay.CENTER + Vector3(92.0, 13.0, -108.0)
	var arch_fwd := Vector3(sin(0.35), 0.0, -cos(0.35))
	scene.mode = "craft"
	scene.sim.pos = arch_center - arch_fwd * 62.0
	scene.sim.yaw = 0.35
	scene.sim.speed = 34.0
	scene.sim.throttle = 0.72
	scene.sim.wet = false
	var c_before: int = scene.contacts
	for _i in 120:
		step(0.72, 0.0, 0.0)
	check(scene.contacts == c_before, "PROOF: Albatross flew smoothly through First Light Sea Arch with 0 collisions")
	_frame_cam(arch_center, arch_center + Vector3(-28.0, 4.0, -32.0))
	await capture("w1-04-albatross-sea-arch-pass")

	# 5. Cold Save Reload keeps clifftop built structures intact!
	scene.town_author = false
	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot(false)
	check(scene.bay_builder.count_with_tag("lookout") == 1 and scene.bay_builder.count_with_tag("tavern") == 1,
		"Cold save reload preserved both clifftop TerrainStamp plateau builds")

	print("PASS: terrain_stamps_test (3 plateaus, clifftop Bluff + 24m Overlook build, West Cove sea cave, Sea Arch 0-hit pass, cold reload)") if failures == 0 else push_error("terrain_stamps_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
