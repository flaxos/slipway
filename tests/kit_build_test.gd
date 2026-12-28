extends SceneTree
## Sprint P2 verification suite (headless & native 1280x720 captures).
## Verifies: KitPiece + 10 starter modules, socket snapping, ghost build mode + pull-back camera,
## 100%-refund deconstruct, fresh-save first placed piece under 3 minutes, 12-piece walkable wharf
## build replay, Dev Town Author [F9] prefab round-trip, and BaySave strict persistence.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p2-build-%d.json" % OS.get_process_id()
var prefab_path := "user://p2-town-prefab-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(walk := 0.0, turn := 0.0, keys := {}, sprint := false) -> void:
	scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": walk, "walk_turn": turn, "sprint": sprint, "keys": keys})

func tap(code: int) -> void:
	step(0.0, 0.0, {code: true})
	step()

func steer_to(target: Vector3, max_ticks := 420, sprint := true, stop_dist := 1.2) -> void:
	for _i in max_ticks:
		var delta: Vector3 = target - scene.pilot_walk.pos
		var flat := Vector2(delta.x, delta.z)
		if flat.length() <= stop_dist:
			break
		var want := atan2(delta.x, -delta.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(1.0 if absf(err) < 0.7 else 0.25, clampf(err * 2.6, -1.0, 1.0), {KEY_SHIFT: true} if sprint else {}, sprint)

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

	check(KitCatalog.all_pieces().size() >= 10, "KitCatalog provides all 10+ starter pieces")
	for req in KitCatalog.STARTER_IDS:
		check(KitCatalog.get_piece(req) != null, "KitCatalog contains " + req)

	await boot(true)
	var start_clock: float = scene.clock

	# 1. Loop Metric: Fresh save -> walk down Old Wharf onto Beach -> salvage driftwood -> place first wharf piece UNDER 3 MINUTES!
	steer_to(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 320, true)
	steer_to(FirstLightBay.CENTER + Vector3(-3.8, FirstLightBay.BEACH_Y, 58.2), 180, true)
	tap(KEY_F)
	tap(KEY_F)
	check(int(scene.save.resources["driftwood"]) >= 6, "Salvaged driftwood on First Light Beach (%d)" % int(scene.save.resources["driftwood"]))

	# Walk back up Old Wharf to west Wharf T-Head socket, open Build Mode [B], check build camera & place first piece!
	steer_to(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 56.5), 180, true)
	steer_to(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 11.5), 360, true, 0.8)
	steer_to(FirstLightBay.CENTER + Vector3(-3.2, FirstLightBay.DECK_Y, 11.5), 160, false, 0.8)
	scene.pilot_walk.yaw = -PI * 0.5  # face west socket (-6.5, 11.5)
	tap(KEY_B)
	check(scene.build_mode, "B activates Build Mode")
	for _i in 36:
		step()
	check(scene.cam.global_position.y > 7.5, "Build camera pulls high overhead for clear placement (y=%.2f)" % scene.cam.global_position.y)
	check(scene._build_ghost_snapped and scene._build_ghost_valid, "Ghost snaps cleanly to starter Wharf T-Head socket")
	await capture("p2-01-build-mode-ghost-snap")

	tap(KEY_F)
	check(scene.bay_builder.placed.size() == 1, "F places snapped Wharf Deck Bay cleanly")
	var first_time: float = scene.clock - start_clock
	check(first_time < 180.0, "LOOP METRIC: First placed piece under 3 min (actual=%.1fs)" % first_time)

	# 2. Deconstruct with 100% Refund [X]
	var dw_before: int = int(scene.save.resources["driftwood"])
	tap(KEY_X)
	check(scene.bay_builder.placed.is_empty(), "X deconstructs built piece cleanly")
	check(int(scene.save.resources["driftwood"]) == dw_before + 2, "Deconstruct refunds 100% of resource cost")

	# 3. Salvage remaining beach driftwood, rope & scrap, then construct a 12-PIECE WHARF REPLAY!
	tap(KEY_B)  # exit build mode for fast beach sprint
	steer_to(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 12.5), 180, false, 0.4)
	steer_to(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5), 360, true, 0.8)
	steer_to(FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 300, true)
	for _i in 4:
		tap(KEY_F)
	steer_to(FirstLightBay.CENTER + Vector3(-25.5, FirstLightBay.BEACH_Y, 76.5), 420, true)
	for _i in 4:
		tap(KEY_F)
	steer_to(FirstLightBay.CENTER + Vector3(-30.5, FirstLightBay.BEACH_Y, 72.0), 260, true)
	steer_to(FirstLightBay.CENTER + Vector3(-26.5, FirstLightBay.BEACH_Y, 64.5), 320, true)
	for _i in 4:
		tap(KEY_F)
	check(int(scene.save.resources["driftwood"]) >= 20 and int(scene.save.resources["scrap"]) >= 16 and int(scene.save.resources["rope"]) >= 4, "Collected full salvage haul from bay piles")

	# Snap a 12-piece expanded First Light waterfront (wharf extension, pilings, stairs, bridge, crane, workbench, fuel dock, watch shack)
	var layout := [
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["wharf_deck", FirstLightBay.CENTER + Vector3(-12.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["piling_post", FirstLightBay.CENTER + Vector3(-15.6, FirstLightBay.DECK_Y, 11.5), 0.0],
		["walkway_ramp", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 15.5), 0.0],
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 19.5), 0.0],
		["rope_bridge", FirstLightBay.CENTER + Vector3(-11.5, FirstLightBay.DECK_Y, 19.5), -PI * 0.5],
		["wharf_deck", FirstLightBay.CENTER + Vector3(-16.5, FirstLightBay.DECK_Y, 19.5), 0.0],
		["pylon_post", FirstLightBay.CENTER + Vector3(-12.5, FirstLightBay.DECK_Y, 9.5), 0.0],
		["crane_davit", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["fuel_pump_dock", FirstLightBay.CENTER + Vector3(-16.5, FirstLightBay.DECK_Y, 19.5), 0.0],
		["stairs_flight", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 7.5), 0.0],
		["workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
	]
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.DECK_Y, 11.5), -PI * 0.5, "pontoon", "Wharf T-Head", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.DECK_Y, scene.sim.pos)
	for entry in layout:
		var rec: Dictionary = scene.bay_builder.place_piece(str(entry[0]), entry[1], float(entry[2]), false, scene.save)
		check(not rec.is_empty(), "Placed %s in 12-piece replay" % str(entry[0]))
		scene.npr.convert_subtree(rec.get("node"))
	check(scene.bay_builder.placed.size() == 12, "12-piece waterfront built cleanly with earned salvage")
	check(scene.save.scrip == 0, "Zero scrip awarded during salvage and building")

	# Walk across newly built wharf deck & climb newly built Timber Boarding Stairs!
	steer_to(FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 260, true)
	check(scene.walkable_at(scene.pilot_walk.pos) and scene.pilot_walk.pos.x < FirstLightBay.CENTER.x - 7.0, "Aviator walks onto newly placed Wharf Deck Bay")
	_frame_cam(FirstLightBay.CENTER + Vector3(-11.5, 1.5, 13.5), FirstLightBay.CENTER + Vector3(-2.5, 7.2, 26.5))
	await capture("p2-02-twelve-piece-wharf-built")

	# Walk all the way up Timber Boarding Stairs
	steer_to(FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 10.2), 200, false, 0.5)
	steer_to(FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 5.8), 220, false, 0.25)
	check(scene.pilot_walk.pos.y >= FirstLightBay.DECK_Y + 1.8, "Timber Boarding Stairs elevate aviator cleanly (y=%.2f)" % scene.pilot_walk.pos.y)

	# Capture Workbench Shed on beach
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.BEACH_Y, 59.5), PI, "pontoon", "First Light Beach", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	step()
	_frame_cam(FirstLightBay.CENTER + Vector3(-10.0, 2.2, 64.0), FirstLightBay.CENTER + Vector3(-4.0, 4.2, 57.5))
	await capture("p2-03-workbench-shed-beach")

	# 4. Dev Town Author Mode [F9] + Prefab Save/Load Round Trip + Cold Save Reload
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 59.5), PI, "pontoon", "First Light Beach", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	step()
	var dw_before_ta: int = int(scene.save.resources["driftwood"])
	tap(KEY_F9)
	check(scene.town_author and scene.build_mode, "F9 enters Dev Town Author Mode")
	# Select watch_lantern_shack (KEY_0 -> index 9) and place free piece clear of workbench!
	tap(KEY_0)
	step()
	tap(KEY_F)
	check(scene.bay_builder.placed.size() == 13 and int(scene.save.resources["driftwood"]) == dw_before_ta, "Town Author places piece freely without consuming stockpile")
	_frame_cam(scene.pilot_walk.pos + Vector3(0.0, 1.5, 4.0), scene.pilot_walk.pos + Vector3(7.5, 6.5, -6.5))
	await capture("p2-04-town-author-prefab")

	check(scene.save_town_prefab("first_light_authored", prefab_path, FirstLightBay.CENTER) == OK, "Saved Town Author prefab cleanly")
	var expected_cnt: int = scene.bay_builder.placed.size()
	scene.bay_builder.clear_all()
	check(scene.bay_builder.placed.is_empty(), "Cleared pieces before Town Author prefab reload")
	var loaded_cnt: int = scene.load_town_prefab(prefab_path, FirstLightBay.CENTER, 0.0, true)
	check(loaded_cnt == expected_cnt and scene.bay_builder.placed.size() == expected_cnt, "Town Author prefab round-trip restored all %d pieces" % expected_cnt)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefab_path))

	# Cold save reload persists built wharf + resources + scrip == 0
	scene._save_now()
	scene.queue_free()
	await process_frame
	await process_frame
	await boot(false)
	check(scene.load_status == "ok" and scene.bay_builder.placed.size() == expected_cnt, "Cold reload restored all %d built KitPieces" % expected_cnt)
	check(scene.save.scrip == 0, "Cold reload keeps 0 scrip")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures > 0:
		push_error("kit_build_test failed with %d error(s)" % failures)
		quit(1)
		return
	print("PASS: kit_build_test (10 KitPieces, socket snap, <3m first piece=%.1fs, 100%% refund, 12-piece walkable wharf+stairs, Town Author prefab round-trip, save reload)" % first_time)
	quit(0)
