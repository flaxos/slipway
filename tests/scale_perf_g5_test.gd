extends SceneTree
## Sprint G5 · Scale, MultiMesh Horizon Impostors, HLOD Pass, Final Color Grade & Stress Check.
## Verifies MultiMesh isle/cloud impostor counts (2 draw calls total), HLOD distance tagging across
## remote hub clutter, NPR final contrast/saturation grading on Forward+, streaming chunk budget,
## and captures final Tier-5 dusk & Storm-Wall Horizon Impostor vistas.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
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

func _capture_at(id: String, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float) -> void:
	scene.clock = clock_val
	scene._update_conditions(true)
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
	check(img != null and img.get_size() == Vector2i(1280, 720), "G5 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			is_low = true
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

	var hi = scene.horizon_impostors
	check(hi != null, "HorizonImpostors mounted inside BayMain")
	check(hi.isle_impostors != null and hi.isle_impostors.multimesh.instance_count == 32, "32 Horizon Isle impostors batched into 1 MultiMeshInstance3D")
	check(hi.cloud_impostors != null and hi.cloud_impostors.multimesh.instance_count == 48, "48 Horizon Cloud impostors batched into 1 MultiMeshInstance3D")
	check(hi.hlod_tagged_count >= 20, "HLOD distance pass tagged %d hub sub-meshes cleanly" % hi.hlod_tagged_count)

	if scene.npr.is_forward_plus() and not is_low:
		check(absf(scene.sky_env.adjustment_contrast - 1.04) < 0.01 and absf(scene.sky_env.adjustment_saturation - 1.06) < 0.01, "Final Forward+ NPR color balance active (1.04 contrast / 1.06 sat)")

	# Build complete Tier-5 Sky Harbour + moored carrier showcase for final color pass capture
	scene.town_author = true
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "hangar_slip", "market_hall", "warehouse_depot", "outpost_beacon", "airship_mast"])
	scene.bay_builder.place_piece("workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("fuel_pump_dock", FirstLightBay.CENTER + Vector3(-6.0, FirstLightBay.DECK_Y, 12.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("tavern_hall", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("hangar_slip", FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 58.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("market_hall", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 44.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("warehouse_depot", FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 60.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("airship_mast", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), 0.0, true, scene.save)
	scene.save.trade_income = 120
	scene.save.scrip = 120
	scene.sky_harbour.call_airship(scene.carrier, scene.bay_builder, scene.save)
	for _i in 240:
		scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)
	scene.npr.convert_subtree(scene.bay_builder)

	await _capture_at("g5-01-tier5-harbour-final-color", FirstLightBay.CENTER + Vector3(-84.0, 68.0, 84.0), FirstLightBay.CENTER + Vector3(0.0, 26.0, -44.0), 642.0)

	# Horizon Impostors + Outer Frontier view at high altitude
	scene.mode = "craft"
	scene.pilot_walk.visible = false
	scene.sim.pos = Vector3(2400.0, 280.0, -520.0)
	scene.sim.yaw = -1.45
	await _capture_at("g5-02-horizon-impostor-sunset", Vector3(2450.0, 315.0, -470.0), Vector3(5400.0, 95.0, -520.0), 622.0)

	scene.sim.pos = Vector3(4950.0, 95.0, 0.0)
	scene.sim.yaw = -1.55
	await _capture_at("g5-03-frontier-storm-wall-scale", Vector3(5120.0, 128.0, 145.0), Vector3(5400.0, 28.0, 0.0), 595.0)
	check(scene.frontier.active_chunks.size() <= 9, "Frontier streaming stays strictly <= 9 chunks (%d)" % scene.frontier.active_chunks.size())

	var hlod_n: int = hi.hlod_tagged_count
	scene.queue_free()
	await process_frame

	if failures == 0:
		print("PASS: scale_perf_g5_test (impostors=32+48 in 2 draws, hlod=%d, final color grade, streaming bounded)" % hlod_n)
		quit(0)
	else:
		push_error("FAIL: scale_perf_g5_test had %d failures" % failures)
		quit(1)
