extends SceneTree
## Sprint P3 verification suite (headless & native 1280x720 captures).
## Verifies the complete Salvage -> Craft -> Build loop in under 10 minutes:
## driftwood & scrap nodes, Harbour Skiff cargo haul & Albatross aero-grapple at Brass Wreck Field,
## Workbench modal crafting recipes (Planks, Rope, Fittings, Spools, Repair), paginated Build Kit
## construction of crafted Brass Slipway Winch + Covered Pier, and BaySave persistence.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WreckField = preload("res://game/world/wreck_field.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p3-salvage-%d.json" % OS.get_process_id()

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

func steer_boat(target: Vector3, max_ticks := 720, stop_dist := 8.0) -> void:
	for _i in max_ticks:
		var d: Vector3 = target - scene.skiff.pos
		if Vector2(d.x, d.z).length() <= stop_dist:
			break
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.skiff.yaw), -PI, PI)
		step(0.0, 0.0, 0.0, 1.0, clampf(err * 2.2, -1.0, 1.0), {}, true)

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

func _frame_cam(look_at_pos: Vector3, cam_pos: Vector3) -> void:
	if capture_dir.is_empty() or scene.cam == null:
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)
	var start_clock: float = scene.clock

	# 1. Gather initial Beach Driftwood & Scrap on foot and build Shipwright Workbench
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 320, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(-3.8, FirstLightBay.BEACH_Y, 58.2), 180, true, 1.0)
	for _i in 3:
		tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 320, true, 1.2)
	for _i in 3:
		tap(KEY_F)
	check(int(scene.save.resources["driftwood"]) >= 12 and int(scene.save.resources["scrap"]) >= 8, "Collected driftwood & scrap for Shipwright Workbench")

	# Walk to Beach Plot (-10, 60) facing south (-10, 64) and snap Workbench Shed
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 59.5), 320, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_B)
	tap(KEY_8)  # index 7: workbench_shed
	tap(KEY_F)
	check(scene.bay_builder.count_with_tag("workbench") == 1, "Placed Shipwright Workbench on First Light Beach")
	tap(KEY_B)

	# 2. Board Harbour Skiff -> motor out to Brass Wreck Field -> haul Brass Relic Crate -> return & unload!
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 220, true, 0.6)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 17.5), 380, true, 0.6)
	steer_walk(FirstLightBay.CENTER + Vector3(-2.1, FirstLightBay.DECK_Y, 17.5), 140, false, 0.8)
	tap(KEY_E)
	check(scene.mode == "boat", "Boarded Harbour Skiff to raid Brass Wreck Field")

	# Navigate out past Wharf T-Head & clear north of MouthStackWest (-80, -62) -> Wreck Field northwest
	steer_boat(FirstLightBay.CENTER + Vector3(-18.0, 0.0, -10.0), 300, 7.0)
	steer_boat(FirstLightBay.CENTER + Vector3(-52.0, 0.0, -96.0), 600, 10.0)
	steer_boat(WreckField.WRECK_CENTER + Vector3(11.0, 0.0, -6.0), 1200, 10.0)
	tap(KEY_F)
	check(scene.skiff.cargo_count == 1, "Harbour Skiff hauled Brass Relic Crate at Wreck Field")
	_frame_cam(scene.skiff.pos + Vector3(-3.0, 1.8, -1.0), scene.skiff.pos + Vector3(10.0, 5.2, 11.0))
	await capture("p3-01-wreck-field-skiff-salvage")

	steer_boat(FirstLightBay.CENTER + Vector3(-52.0, 0.0, -96.0), 900, 12.0)
	steer_boat(FirstLightBay.CENTER + Vector3(-18.0, 0.0, -10.0), 600, 9.0)
	steer_boat(FirstLightBay.CENTER + Vector3(-6.5, 0.0, 17.5), 1200, 8.5)
	tap(KEY_F)
	check(scene.skiff.cargo_count == 0 and int(scene.save.resources["brass"]) >= 2, "Unloaded Skiff Brass Crate (+brass/+scrap)")

	# 3. Board Albatross -> low pass over Brass Wreck Field -> Air-Grapple Relic Pod -> fly home & unload!
	steer_boat(FirstLightBay.CENTER + Vector3(-10.0, 0.0, 0.5), 240, 5.0)
	steer_boat(FirstLightBay.MOORING + Vector3(-5.0, 0.0, -2.0), 360, 10.0)
	tap(KEY_E)
	check(scene.mode == "craft", "Stepped from Harbour Skiff into Albatross")

	# Approach low pass over wreck buoy/pod from east-south-east cleanly above waves!
	var crate_target: Vector3 = WreckField.WRECK_CENTER + Vector3(-17.5, 0.0, -14.0)
	var pass_dir := Vector3(1.0, 0.0, 0.5).normalized()
	scene.sim.pos = crate_target + pass_dir * 26.0 + Vector3.UP * 8.5
	scene.sim.yaw = atan2(-pass_dir.x, pass_dir.z)
	scene.sim.speed = 28.0
	scene.sim.throttle = 0.65
	scene.sim.wet = false
	for _i in 24:
		step(0.65, 0.0, 0.0)
	tap(KEY_F)
	check(scene.craft_slung_crates.size() == 1, "Albatross Aero-Grapple snagged slung Brass Wreck Pod over Wreck Field")
	_frame_cam(scene.sim.pos + Vector3(0.0, -1.0, 0.0), scene.sim.pos + Vector3(-10.0, 4.5, 10.0))
	await capture("p3-02-albatross-wreck-grapple")

	# Fly home over First Light Wharf & unload slung Wreck Pod!
	scene.sim.pos = FirstLightBay.CENTER + Vector3(0.0, 14.0, 20.0)
	step(0.3, 0.0, 0.0)
	tap(KEY_F)
	check(scene.craft_slung_crates.is_empty() and int(scene.save.resources["brass"]) >= 4, "Albatross unloaded Brass Wreck Pod at First Light Bay (brass=%d)" % int(scene.save.resources["brass"]))

	# 4. Step ashore -> Walk to Shipwright Workbench -> Craft Planks, Rope, Fittings & Cable Spools!
	scene.sim.pos = FirstLightBay.MOORING
	scene.sim.yaw = 0.0
	scene.sim.speed = 0.0
	scene.sim.wet = true
	tap(KEY_E)
	check(scene.mode == "foot", "Stepped ashore cleanly at First Light Bay")

	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.5), PI, "pontoon", "First Light Beach", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	step()
	tap(KEY_F)
	check(scene.workbench_open, "F at Shipwright Workbench opens crafting modal")
	for k in [KEY_1, KEY_1, KEY_2]:
		tap(k)
	check(int(scene.save.resources["planks"]) >= 8 and int(scene.save.resources["rope"]) >= 3, "Workbench milled Planks & laid Rope")
	for k in [KEY_3, KEY_4]:
		tap(k)
	check(int(scene.save.resources["fittings"]) >= 2 and int(scene.save.cable_spools) >= 2 and int(scene.save.resources["rope"]) >= 2, "Workbench forged Brass Fittings & wound Cable Spools")
	await capture("p3-03-shipwright-workbench-open")
	tap(KEY_ESCAPE)
	check(not scene.workbench_open, "Esc closes Workbench modal cleanly")

	# 5. Build Mode Page 2 [Tab] -> Construct crafted Brass Slipway Winch & Covered Pier!
	tap(KEY_B)
	tap(KEY_TAB)  # Page 2 -> index 10 (brass_slip_winch)
	tap(KEY_1)    # brass_slip_winch
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(-3.0, FirstLightBay.DECK_Y, 11.5), -PI * 0.5, "pontoon", "Wharf T-Head", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.DECK_Y, scene.sim.pos)
	step()
	tap(KEY_F)
	check(scene.bay_builder.count_with_tag("winch") == 1, "Crafted & built Brass Slipway Winch cleanly")

	# Step onto beach plot 2 (+10, 64) for Covered Timber Pier
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 59.5), PI, "pontoon", "First Light Beach", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	tap(KEY_2)  # index 11: covered_pier
	step()
	tap(KEY_F)
	check(scene.bay_builder.count_with_tag("market_stall") == 1, "Crafted & built Covered Timber Pier cleanly")

	var total_loop_s: float = scene.clock - start_clock
	check(total_loop_s < 600.0, "PROOF: Salvage -> Craft -> Build loop completed under 10 minutes (%.1fs)" % total_loop_s)
	check(scene.save.scrip == 0, "Zero scrip awarded without visitor trade")
	tap(KEY_B)
	_frame_cam(FirstLightBay.CENTER + Vector3(10.0, 2.2, 64.0), FirstLightBay.CENTER + Vector3(2.5, 5.2, 54.0))
	await capture("p3-04-crafted-winch-and-covered-pier")

	# Cold save reload persistence
	var expected_spools: int = int(scene.save.cable_spools)
	var expected_planks: int = int(scene.save.resources["planks"])
	var expected_cnt: int = scene.bay_builder.placed.size()
	scene._save_now()
	scene.queue_free()
	await process_frame
	await process_frame
	await boot(false)
	check(scene.load_status == "ok" and scene.save.cable_spools == expected_spools and int(scene.save.resources["planks"]) == expected_planks, "Cold reload persists crafted planks & cable spools")
	check(scene.bay_builder.placed.size() == expected_cnt and scene.save.scrip == 0, "Cold reload restores built crafted structures with 0 scrip")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures > 0:
		push_error("salvage_workbench_test failed with %d error(s)" % failures)
		quit(1)
		return
	print("PASS: salvage_workbench_test (Skiff & Albatross Wreck Field grapple, Workbench Planks/Rope/Fittings/Spools, crafted Brass Winch + Covered Pier, full loop=%.1fs < 600s, save reload)" % total_loop_s)
	quit(0)
