extends SceneTree
## Civilian replay from the actual new-game spawn. Uses the gameplay input dispatcher,
## build cursor and real save file. Run with a fresh XDG_DATA_HOME through play.sh.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const DT := 0.05

var _capture_dir := ""
var _failures := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: " + message)

func _key(scene, key: int) -> void:
	scene.step_input(DT, {"keys": {key: true}})
	scene.step_input(DT, {})

func _walk_to(scene, point: Vector3) -> void:
	var p: Vector3 = scene.pilot_walk.pos
	var yaw := atan2(point.x - p.x, p.z - point.z)
	var remaining := wrapf(yaw - scene.pilot_walk.yaw, -PI, PI)
	while absf(remaining) > 0.001:
		var turn := clampf(remaining / (PilotWalk.TURN_SPEED * DT), -1.0, 1.0)
		scene.step_input(DT, {"walk_turn": turn})
		remaining -= turn * PilotWalk.TURN_SPEED * DT
	for tick in ceili(Vector2(point.x - p.x, point.z - p.z).length() / (PilotWalk.WALK_SPEED * DT)):
		scene.step_input(DT, {"walk": 1.0})
	var end: Vector3 = scene.pilot_walk.pos
	_check(Vector2(end.x - point.x, end.z - point.z).length() < 0.6 and scene.pilot_walk.travel_state == "ground",
		"Walked to %s on foot (reached %s, %s)" % [point, end, scene.pilot_walk.travel_state])

func _build(scene, key: int, point: Vector3, kit_id: String) -> void:
	_key(scene, KEY_B)
	_key(scene, key)
	var aim := InputEventMouseMotion.new()
	aim.position = scene.cam.unproject_position(point)
	scene._unhandled_input(aim)
	_key(scene, KEY_F)
	var found := false
	for placed in scene.bay_builder.placed:
		found = found or placed["kit_id"] == kit_id
	_check(found, "Placed %s with build mode, aim and F (%s)" % [kit_id, scene.flash_text])
	_key(scene, KEY_B)

func _snap(scene, filename: String) -> void:
	if _capture_dir.is_empty():
		return
	var previous_view: Transform3D = scene.cam.global_transform
	scene.cam.global_position = FirstLightBay.CENTER + Vector3(-22.0, 12.0, 41.0)
	scene.cam.look_at(FirstLightBay.CENTER + Vector3(2.0, 1.3, 11.0))
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(_capture_dir.path_join(filename)) == OK, "Captured " + filename)
	scene.cam.global_transform = previous_view

func _run() -> void:
	if FileAccess.file_exists(BaySave.DEFAULT_PATH):
		printerr("Use a fresh XDG_DATA_HOME for the first trader replay.")
		quit(1)
		return
	var scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.step_input(0.0, {})
	_check(scene.load_status == "missing" and scene.mode == "foot", "Fresh game starts on the wharf")
	_check("Beach salvage" in scene.cockpit_hud.coach_label.text, "Fresh game points to beach salvage")
	_check("W/S Walk" in scene.cockpit_hud.control_hint.text, "On-foot footer shows walking controls")
	# Keep the wharf comparison framing identical before and after.
	await _snap(scene, "first-light-before.png")
	var t0: float = scene.clock
	var c := FirstLightBay.CENTER
	_walk_to(scene, c + Vector3(-0.5, FirstLightBay.DECK_Y, 57.0))
	for pickup in 4:
		_key(scene, KEY_F)
	_check(scene.save.resources["driftwood"] == 24, "Collected four driftwood charges with F")
	_key(scene, KEY_F)
	_check(scene.save.resources["driftwood"] == 24, "Depleted pile gave no extra driftwood")
	_walk_to(scene, c + Vector3(13.0, FirstLightBay.BEACH_Y, 72.0))
	_key(scene, KEY_F)
	_check(scene.save.resources["scrap"] == 4, "Collected boiler scrap with F")
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 19.0))
	_build(scene, KEY_8, c + Vector3(-4.0, FirstLightBay.DECK_Y, 16.0), "workbench_shed")
	var first_piece: float = scene.clock - t0
	_build(scene, KEY_9, c + Vector3(5.0, FirstLightBay.DECK_Y, 14.0), "fuel_pump_dock")
	for tick in 200:
		if scene.visitors.visitor_state == "docked":
			break
		scene.step_input(DT, {})
	var first_visitor: float = scene.clock - t0
	_check(first_piece < 180.0 and first_visitor < 900.0, "Met construction and visitor time targets")
	_check(scene.visitors.visitor_state == "docked" and scene.visitors._plane_root.is_visible_in_tree(), "First trader is visibly docked")
	_check(scene.save.tier == "fishing_slip" and scene.bay._tier1_group.is_visible_in_tree(), "New harbour tier visibly appears")
	_check(scene.save.scrip == 0, "Salvage and construction awarded no scrip")
	_walk_to(scene, c + Vector3(-1.0, FirstLightBay.DECK_Y, 16.0))
	_key(scene, KEY_F)
	_check(scene.workbench_open, "Opened the player-built workbench with F")
	_key(scene, KEY_1)
	_check(scene.save.resources["planks"] == 4, "Milled four planks through the workbench")
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_T)
	_check(scene.visitor_open, "Opened visitor board with T")
	_key(scene, KEY_1)
	_check(scene.save.scrip == 22 and scene.save.trade_income == 22 and scene.save.resources["planks"] == 2, "Paid trade consumed two planks and earned 22 scrip once")
	_key(scene, KEY_ESCAPE)
	_walk_to(scene, FirstLightBay.FOOT_SPAWN)
	scene.step_input(DT, {})
	await _snap(scene, "first-light-after.png")
	var old_save: Dictionary = scene.save.record()
	old_save["bay"].erase("salvage_spent")
	var legacy := BaySave.new()
	_check(legacy.restore(old_save) and legacy.salvage_spent.is_empty(), "Older v1 save opens with fresh piles")
	old_save["bay"]["salvage_spent"] = {"bay_dw_beach": FirstLightBay.SALVAGE_CHARGES + 1}
	_check(not legacy.restore(old_save), "Invalid saved salvage count rejected")
	scene.free()
	await process_frame

	var resumed = Bay.instantiate()
	resumed.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(resumed)
	_check(resumed.load_status == "ok" and resumed.bay_builder.placed.size() == 2, "Reload restored both player-built pieces")
	_check(resumed.save.scrip == 22 and resumed.save.trade_income == 22, "Reload restored the trade once")
	var pile: Dictionary = resumed.bay.salvage_nodes[0]
	_check(int(pile["charges"]) == 0 and not pile["node"].visible, "Spent driftwood stayed depleted and hidden")
	_check(int(resumed.bay.salvage_nodes[4]["charges"]) == 3, "Partially harvested boiler stayed depleted by one charge")
	_check(resumed.bay._tier1_group.is_visible_in_tree(), "Reload restored the Fishing Slip visuals")
	for tick in 40:
		resumed.step_input(0.25, {})
		if resumed.visitors.visitor_state == "docked":
			break
	_check(resumed.visitors.visitor_state == "docked" and resumed.visitors._plane_root.is_visible_in_tree(),
		"Reload reopened the established harbour to trader traffic")
	resumed.free()
	if _failures == 0:
		print("PASS: first_trader_test (first_piece=%.2fs, first_visitor=%.2fs, trade=22 scrip, built_pieces=2, reload=ok)" % [first_piece, first_visitor])
	quit(0 if _failures == 0 else 1)
