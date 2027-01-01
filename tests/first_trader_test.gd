extends SceneTree
## Civilian replay from the actual new-game spawn. Uses the gameplay input dispatcher,
## build cursor and real save file. Run with a fresh XDG_DATA_HOME through play.sh.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const BayOutposts = preload("res://game/bay/bay_outposts.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const DT := 0.05

var _capture_dir := ""
var _failures := 0
var _working_harbour := false
var _trade_journey := false
var _sky_harbour := false

func _step_craft(scene, inp: Dictionary) -> void:
	scene.step_input(DT, inp)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg == "--working-harbour":
			_working_harbour = true
		elif arg == "--trade-journey":
			_working_harbour = true
			_trade_journey = true
		elif arg == "--sky-harbour":
			_working_harbour = true
			_trade_journey = true
			_sky_harbour = true
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		root.size = Vector2i(1280, 720)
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

func _build(scene, point: Vector3, kit_id: String) -> void:
	var pieces := KitCatalog.all_pieces()
	var slot := pieces.find(KitCatalog.get_piece(kit_id))
	var page_count := ceili(float(pieces.size()) / 10.0)
	var page := int(scene.build_idx / 10)
	_key(scene, KEY_B)
	for i in posmod(int(slot / 10) - page, page_count):
		_key(scene, KEY_TAB)
	_key(scene, KEY_0 if slot % 10 == 9 else KEY_1 + slot % 10)
	var aim := InputEventMouseMotion.new()
	aim.position = scene.cam.unproject_position(point)
	if scene.cockpit_hud.build_panel.get_global_rect().has_point(aim.position):
		# Pan the target out from behind the build inspector using the normal middle-button control.
		var pan := InputEventMouseButton.new()
		pan.button_index = MOUSE_BUTTON_MIDDLE
		pan.position = root.get_visible_rect().get_center()
		pan.pressed = true
		scene._unhandled_input(pan)
		var drag := InputEventMouseMotion.new()
		drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
		drag.relative = Vector2(0, -70)
		for _drag_step in 3:
			scene._unhandled_input(drag)
		pan.pressed = false
		scene._unhandled_input(pan)
		for _frame in 12:
			scene.step_input(DT, {})
		aim.position = scene.cam.unproject_position(point)
	scene._unhandled_input(aim)
	if not scene._build_mouse_active:
		_check(false, "Build target for %s is obscured at %s" % [kit_id, aim.position])
		_key(scene, KEY_B)
		return
	_key(scene, KEY_F)
	var found := false
	for placed in scene.bay_builder.placed:
		found = found or placed["kit_id"] == kit_id
	_check(found, "Placed %s with build mode, aim and F (%s)" % [kit_id, scene.flash_text])
	_key(scene, KEY_B)

func _snap(scene, filename: String, eye := Vector3(-22.0, 12.0, 41.0), target := Vector3(2.0, 1.3, 11.0)) -> void:
	if _capture_dir.is_empty():
		return
	var previous_view: Transform3D = scene.cam.global_transform
	var eye_w := FirstLightBay.CENTER + eye
	scene.cam.global_position = eye_w
	scene.cam.look_at(FirstLightBay.CENTER + target)
	if scene.sea_sky != null:
		scene.sea_sky.snap_sea(Vector2(eye_w.x, eye_w.z))
	if scene.sea_mat != null:
		scene.sea_mat.set_shader_parameter("focus_xz", Vector2(eye_w.x, eye_w.z))
	if _sky_harbour:
		for _f in 2:
			await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(_capture_dir.path_join(filename)) == OK, "Captured " + filename)
	scene.cam.global_transform = previous_view

func _snap_world(scene, filename: String, eye_world: Vector3, target_world: Vector3) -> void:
	if _capture_dir.is_empty():
		return
	var previous_view: Transform3D = scene.cam.global_transform
	scene.cam.global_position = eye_world
	scene.cam.look_at(target_world)
	if scene.sea_sky != null:
		scene.sea_sky.snap_sea(Vector2(eye_world.x, eye_world.z))
	if scene.sea_mat != null:
		scene.sea_mat.set_shader_parameter("focus_xz", Vector2(eye_world.x, eye_world.z))
	for _f in 3:
		await process_frame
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
	if not _working_harbour:
		await _snap(scene, "first-light-before.png")
	var t0: float = scene.clock
	var c := FirstLightBay.CENTER
	_walk_to(scene, c + Vector3(-0.5, FirstLightBay.DECK_Y, 57.0))
	var beach_charges := 2 if _working_harbour else 4
	for pickup in beach_charges:
		_key(scene, KEY_F)
	_check(scene.save.resources["driftwood"] == 6 * beach_charges, "Collected driftwood charges with F")
	if not _working_harbour:
		_key(scene, KEY_F)
		_check(scene.save.resources["driftwood"] == 24, "Depleted pile gave no extra driftwood")
	_walk_to(scene, c + Vector3(13.0, FirstLightBay.BEACH_Y, 72.0))
	_key(scene, KEY_F)
	_check(scene.save.resources["scrap"] == 4, "Collected boiler scrap with F")
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 19.0))
	_build(scene, c + Vector3(-4.0, FirstLightBay.DECK_Y, 16.0), "workbench_shed")
	var first_piece: float = scene.clock - t0
	_build(scene, c + Vector3(5.0, FirstLightBay.DECK_Y, 14.0), "fuel_pump_dock")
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
	if not _working_harbour:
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
	_check(int(pile["charges"]) == FirstLightBay.SALVAGE_CHARGES - beach_charges
		and pile["node"].visible == _working_harbour, "Driftwood charges and pile visibility survived reload")
	_check(int(resumed.bay.salvage_nodes[4]["charges"]) == 3, "Partially harvested boiler stayed depleted by one charge")
	_check(resumed.bay._tier1_group.is_visible_in_tree(), "Reload restored the Fishing Slip visuals")
	for tick in 40:
		resumed.step_input(0.25, {})
		if resumed.visitors.visitor_state == "docked":
			break
	_check(resumed.visitors.visitor_state == "docked" and resumed.visitors._plane_root.is_visible_in_tree(),
		"Reload reopened the established harbour to trader traffic")
	if _working_harbour and _failures == 0:
		await _continue_harbour(resumed)
	else:
		resumed.free()
	if _failures == 0:
		print("PASS: first_trader_test (first_piece=%.2fs, first_visitor=%.2fs, trade=22 scrip, built_pieces=2, reload=ok)" % [first_piece, first_visitor])
	quit(0 if _failures == 0 else 1)

func _continue_harbour(scene) -> void:
	var c := FirstLightBay.CENTER
	var wharf := c + Vector3(-1.0, FirstLightBay.DECK_Y, 16.0)
	var pylon := c + Vector3(0.0, FirstLightBay.DECK_Y, 37.0)
	var beach := c + Vector3(-0.5, FirstLightBay.DECK_Y, 57.0)
	_key(scene, KEY_T)
	_key(scene, KEY_5)
	_key(scene, KEY_1)
	_key(scene, KEY_4)
	_check(scene.save.scrip == 9 and scene.save.trade_income == 44, "Hired Maren and bought building plans with earned scrip")
	_check(scene.save.residents.size() == 1 and scene.save.residents[0]["id"] == "crew_maren", "Maren joined the crew")
	_key(scene, KEY_ESCAPE)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(scene, c + Vector3(13.0, FirstLightBay.BEACH_Y, 72.0))
	_key(scene, KEY_F)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(scene, pylon)
	_build(scene, pylon + Vector3(-1.5, 0.0, 0.0), "pylon_post")
	_walk_to(scene, wharf)
	_key(scene, KEY_F)
	_key(scene, KEY_2)
	_key(scene, KEY_2)
	_key(scene, KEY_4)
	_check(scene.save.cable_spools == 2 and scene.save.resources["rope"] == 5 and scene.save.resources["driftwood"] == 0,
		"Workbench crafted two cable spools and used the last hand-salvaged timber for rope")
	_key(scene, KEY_ESCAPE)

	_walk_to(scene, beach)
	_key(scene, KEY_R)
	_check(scene.rig_anchor_id == "node:bay_dw_beach", "R anchored the line to the beach salvage bollard")
	_walk_to(scene, pylon)
	_key(scene, KEY_R)
	_key(scene, KEY_R)
	_walk_to(scene, wharf)
	_key(scene, KEY_R)
	_check(scene.logistics.links.size() == 2 and scene.save.cable_spools == 0, "Linked beach, pylon and bench using exactly two spools")
	var rig_start: float = scene.clock
	var timber: int = scene.save.resources["driftwood"]
	_key(scene, KEY_F)
	_check(scene.workbench_open, "F opens the bench after rigging with the hook still equipped")
	_key(scene, KEY_ESCAPE)
	var cargo_mesh: Node3D
	for tick in 1200:
		scene.step_input(DT, {})
		for link in scene.logistics.links:
			var carrier_mesh: Node3D = scene.logistics._link_nodes[link["id"]]["crate"]
			if not str(link["carrying"]).is_empty() and carrier_mesh.is_visible_in_tree():
				cargo_mesh = carrier_mesh
		if scene.logistics.delivered_total >= 2:
			break
	var rig_time: float = scene.clock - rig_start
	_check(cargo_mesh != null and rig_time <= 60.0, "Visible cable cargo reached the bench within the loop target")
	_check(scene.logistics.delivered_total == 2 and scene.save.resources["driftwood"] == timber + 2, "Two hauled crates credited exactly two timber")
	_check(scene.logistics.delivered_total + scene.logistics.total_buffered_and_in_transit() == scene.logistics.produced_total,
		"Source production equals delivered, buffered and moving cargo")
	_check("Delivered +1 Driftwood" in scene.cockpit_hud.logistics_badge.text, "HUD identifies the delivered resource")
	_check(scene.visitors.crew_status_summary(0)["stationed"] and "Manning" in scene.visitors.crew_status_summary(0)["task"]
		and scene.visitors._crew_nodes[0]["node"].is_visible_in_tree(), "Maren visibly works at the pylon")
	if not _sky_harbour:
		await _snap(scene, "working-line.png", Vector3(-10.0, 6.2, 45.0), Vector3(-1.0, 2.8, 30.0))

	_key(scene, KEY_F)
	_key(scene, KEY_1)
	_check(scene.save.resources["driftwood"] == 0 and scene.save.resources["planks"] == 4, "Workbench milled four planks using only cable-delivered timber")
	_key(scene, KEY_ESCAPE)
	for tick in 1200:
		scene.step_input(DT, {})
		if scene.save.resources["driftwood"] >= 2:
			break
	_key(scene, KEY_F)
	_key(scene, KEY_1)
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_T)
	_key(scene, KEY_1)
	_key(scene, KEY_ESCAPE)
	_check(scene.save.scrip == 31 and scene.save.trade_income == 66, "A third sale earned the second resident's wages")
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0))
	_build(scene, c + Vector3(-6.0, FirstLightBay.BEACH_Y, 69.0), "crew_bunkhouse")
	_check(scene.save.tier == "seaplane_wharf" and scene.bay._tier2_group.is_visible_in_tree(), "Built bunkhouse and earned the visible Seaplane Wharf tier")
	_key(scene, KEY_T)
	_key(scene, KEY_5)
	_key(scene, KEY_ESCAPE)
	_check(scene.save.scrip == 11 and scene.save.residents.size() == 2, "Hired Tomas using trade income and new berths")
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(scene, wharf)
	for tick in 600:
		scene.step_input(DT, {})
		var task: String = scene.visitors.crew_status_summary(1)["task"]
		if "Tending" in task:
			break
	_check("Tending" in scene.visitors.crew_status_summary(1)["task"] and scene.visitors._crew_nodes[1]["node"].is_visible_in_tree(),
		"Tomas walks to and visibly tends the workbench")

	# Close and cold-boot during a haul. A moving crate must remain in exactly one place.
	var cargo_live := false
	for tick in 150:
		scene.step_input(DT, {})
		for link in scene.logistics.links:
			cargo_live = cargo_live or (not str(link["carrying"]).is_empty() and float(link["progress"]) > 0.2)
		if cargo_live:
			break
	_check(cargo_live, "Closing during a live shipment")
	var stock: Dictionary = scene.save.resources.duplicate()
	var cargo_before: int = scene.logistics.total_buffered_and_in_transit()
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var saved_links: Array = scene.save.rig_links.duplicate(true)
	var saved_buffers: Dictionary = scene.save.node_buffers.duplicate(true)
	var save_payload: Dictionary = scene.save.record()
	var validator := BaySave.new()
	save_payload["bay"]["rig_links"][0]["carrying"] = "imaginary_cargo"
	_check(not validator.restore(save_payload), "Save validator rejects unknown cable cargo")
	scene.free()
	await process_frame

	var loaded = Bay.instantiate()
	loaded.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(loaded)
	_check(loaded.load_status == "ok" and loaded.save.tier == "seaplane_wharf"
		and loaded.bay._tier2_group.is_visible_in_tree() and loaded.bay_builder.count_with_tag("bunkhouse") == 1, "Cold reload kept tier, visuals and bunkhouse")
	_check(loaded.save.scrip == 11 and loaded.save.trade_income == 66 and loaded.save.residents.size() == 2, "Cold reload kept paid crew and balance")
	_check(loaded.save.resources == stock and loaded.logistics.node_buffers == saved_buffers
		and loaded.logistics.total_buffered_and_in_transit() == cargo_before, "Cold reload neither lost nor refilled crate stock")
	_check(loaded.logistics.links.size() == saved_links.size(), "Cold reload restored both cable spans")
	for i in mini(loaded.logistics.links.size(), saved_links.size()):
		_check(loaded.logistics.links[i]["carrying"] == saved_links[i]["carrying"]
			and loaded.logistics.links[i]["progress"] == saved_links[i]["progress"], "Cold reload kept the cargo and its position on span %d" % i)
	for tick in 600:
		loaded.step_input(DT, {})
		if loaded.logistics.delivered_total > 0 and "Tending" in loaded.visitors.crew_status_summary(1)["task"]:
			break
	_check(loaded.logistics.delivered_total > 0 and loaded.save.resources["driftwood"] == stock["driftwood"] + loaded.logistics.delivered_total,
		"Restored line resumed crediting exactly one timber per delivery")
	_check("Tending" in loaded.visitors.crew_status_summary(1)["task"], "Restored crew returned to the bench")
	if not _sky_harbour:
		await _snap(loaded, "seaplane-wharf-reloaded.png", Vector3(-16.0, 7.5, 43.0), Vector3(-4.0, 1.8, 62.0))
	if _failures == 0:
		print("PASS: working harbour (two-span delivery=%.2fs, two working residents, tier 2, in-flight cargo reload)" % rig_time)
	if _trade_journey and _failures == 0:
		await _continue_trade_journey(loaded)
	else:
		loaded.free()

func _motor_to(scene, target: Vector3, radius := 3.5) -> void:
	for tick in 2600:
		var offset: Vector3 = target - scene.skiff.pos
		var distance := Vector2(offset.x, offset.z).length()
		if distance < radius:
			break
		var heading_error := wrapf(atan2(offset.x, -offset.z) - scene.skiff.yaw, -PI, PI)
		var power := clampf(distance / 12.0, 0.25, 1.0) if absf(heading_error) < 0.45 else 0.0
		scene.step_input(DT, {"walk": power, "walk_turn": clampf(heading_error * 3.0, -1.0, 1.0), "sprint": distance > 30.0})
	for tick in 25:
		scene.step_input(DT, {})
	_check(scene.skiff.pos.distance_to(target) < radius + 2.5, "Motored to %s (reached %s)" % [target, scene.skiff.pos])

func _continue_trade_journey(scene) -> void:
	var c := FirstLightBay.CENTER
	var bench := c + Vector3(-1.0, FirstLightBay.DECK_Y, 16.0)
	var shed := "warehouse_depot"
	# The fitting Jack buys comes from beach salvage and the player-built bench.
	_walk_to(scene, c + Vector3(0, FirstLightBay.DECK_Y, 57))
	_walk_to(scene, c + Vector3(0, FirstLightBay.BEACH_Y, 75))
	_walk_to(scene, c + Vector3(-24, FirstLightBay.BEACH_Y, 77))
	_key(scene, KEY_1)
	_key(scene, KEY_F)
	_check(scene.save.resources["brass"] == 1, "Salvaged the west beach's brass with the hammer equipped")
	_walk_to(scene, c + Vector3(0, FirstLightBay.BEACH_Y, 75))
	_walk_to(scene, c + Vector3(0, FirstLightBay.DECK_Y, 57))
	_walk_to(scene, bench)
	for tick in 600:
		if scene.save.resources["driftwood"] >= 2:
			break
		scene.step_input(DT, {})
	_key(scene, KEY_F)
	_key(scene, KEY_1)
	_key(scene, KEY_3)
	_key(scene, KEY_ESCAPE)
	_check(scene.save.scrip == 11 and scene.save.trade_income == 66 and scene.save.resources["fittings"] == 2,
		"Beach brass and scrap were forged into two fittings without awarding scrip")
	_key(scene, KEY_E)
	_check(scene.mode == "boat" and scene.skiff.seated, "Boarded the actual Harbour Skiff from the Old Wharf")
	if scene.mode != "boat":
		scene.free()
		return
	var fittings_pre_load: int = scene.save.resources["fittings"]
	var rope_pre_load: int = scene.save.resources["rope"]
	_key(scene, KEY_L)
	_check(scene.cargo_load_open and scene.cargo_load_vehicle == "skiff", "L opened First Light Pier Loading Manifest for the moored skiff")
	_key(scene, KEY_9)  # Seal Mixed Parcel: 1 Fitting + 1 Rope aboard Harbour Skiff
	_key(scene, KEY_ESCAPE)
	_check(scene.save.resources["fittings"] == fittings_pre_load - 1 and scene.save.resources["rope"] == rope_pre_load - 1
		and scene.save.vehicle_items("skiff") == {"fittings": 1, "rope": 1}
		and scene.skiff._cargo_crate_vis.is_visible_in_tree(),
		"Loading mixed parcel (1 Fitting + 1 Rope) physically removed both from home stock onto the visible skiff deck")
	_check("W/S Motor" in scene.cockpit_hud.control_hint.text and "N Port" in scene.cockpit_hud.control_hint.text,
		"Skiff footer shows motor and navigation controls")
	_key(scene, KEY_N)
	_check("Barnacle Jack" in scene._active_compass_target()["name"], "N charts the nearest trading port")
	var start: float = scene.clock
	# Leave to the west of the T-head, then cross the shoals to Jack's pier.
	_motor_to(scene, c + Vector3(-12, 0, -13))
	_motor_to(scene, Vector3(-2.0, 0, 26))
	_check("Trade at Barnacle Jack" in scene.cockpit_hud._last_pill_sig, "Dockside HUD offers the trade interaction")
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "jacks", "F opens Barnacle Jack's dockside board from the skiff")
	if not scene.hub_open:
		scene.free()
		return
	var timber: int = scene.save.resources["driftwood"]
	var rope_home_at_jacks: int = scene.save.resources["rope"]
	_key(scene, KEY_1)
	_check(scene.save.regional_loads == {"skiff": "jacks"} and scene.save.resources["rope"] == rope_home_at_jacks
		and scene.save.vehicle_items("skiff") == {"fittings": 1, "driftwood": 4}
		and scene.save.resources["driftwood"] == timber, "One rope aboard pays for four timber in the skiff locker alongside the fitting, outside the bay stockpile")
	_key(scene, KEY_1)
	_check(scene.save.resources["rope"] == rope_home_at_jacks and "locker full" in scene.flash_text,
		"A second press cannot lose rope or double-load a full locker")
	var payout: int = scene.hubs.trade_payout("jacks", scene.clock, scene.save)["payout"]
	_key(scene, KEY_2)
	_check(scene.save.resources["fittings"] == fittings_pre_load - 1 and scene.save.vehicle_items("skiff") == {"driftwood": 4}
		and scene.save.scrip == 11 + payout and scene.save.trade_income == 66 + payout
		and bool(scene.save.hub_states.get("jacks", {}).get("washer_repaired", false)),
		"Jack paid the live stock-curve quote for the fitting aboard and repaired the timber washer")
	_key(scene, KEY_3)
	if not _sky_harbour:
		await _snap(scene, "jacks-timber-trade.png", Vector3(308, 6.5, -587), Vector3(307, 1.0, -605))
	_key(scene, KEY_3)
	var balance := 11 + payout - 18
	_check(shed in scene.save.unlocked_blueprints and scene.save.scrip == balance and scene.save.trade_income == 66 + payout,
		"One 18-scrip purchase unlocks the warehouse without issuing new scrip")
	_key(scene, KEY_ESCAPE)
	_check(scene.skiff._cargo_crate_vis.is_visible_in_tree() and scene._active_compass_target()["name"] == "First Light Bay",
		"Cargo appears aboard and the compass points home")
	_motor_to(scene, Vector3(-83, 0, 150))
	var skiff_at_sea: Vector3 = scene.skiff.pos
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var validator := BaySave.new()
	var payload: Dictionary = scene.save.record()
	_check(validator.restore(payload), "Loaded skiff save validates")
	validator.resources["driftwood"] = 99998
	var full_stock: Dictionary = scene.hubs.unload_specialty(validator, "skiff")
	_check(not full_stock["ok"] and validator.resources["driftwood"] == 99998 and validator.regional_loads == {"skiff": "jacks"},
		"Full stock rejects the whole consignment and leaves it aboard")
	payload["bay"]["regional_loads"] = {"skiff": "unnamed_hub"}
	_check(not validator.restore(payload), "Invalid cargo source is rejected")
	var legacy_loaded := payload.duplicate(true)
	legacy_loaded["bay"]["regional_loads"] = {"skiff": "jacks"}
	legacy_loaded["bay"].erase("vehicle_cargo")
	legacy_loaded["bay"].erase("hub_states")
	legacy_loaded["bay"].erase("trade_receipts")
	legacy_loaded["bay"].erase("completed_ops")
	_check(validator.restore(legacy_loaded) and validator.vehicle_items("skiff") == {"driftwood": 4},
		"Legacy v1 save with regional_loads migrates cleanly into physical skiff manifest")
	payload["bay"].erase("regional_loads")
	payload["bay"].erase("vehicle_cargo")
	_check(validator.restore(payload) and validator.regional_loads.is_empty() and validator.vehicle_cargo.is_empty(),
		"Legacy v1 saves open with empty regional lockers")
	scene.free()
	await process_frame

	var returned = Bay.instantiate()
	returned.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(returned)
	returned.step_input(0.0, {})
	_check(returned.load_status == "ok" and returned.mode == "boat" and returned.skiff.seated
		and returned.skiff.pos.is_equal_approx(skiff_at_sea) and returned.save.regional_loads == {"skiff": "jacks"}
		and returned.skiff._cargo_crate_vis.is_visible_in_tree() and returned.save.scrip == balance,
		"Cold reload at sea restores the loaded skiff, berth aboard and balance")
	if returned.mode != "boat":
		returned.free()
		return
	_motor_to(returned, c + Vector3(-13, 0, -12))
	_motor_to(returned, FirstLightBay.SKIFF_MOORING)
	if not _sky_harbour:
		await _snap(returned, "first-light-loaded-skiff.png", Vector3(-12, 5, 22), Vector3(-1, 1, 14))
	var stock_before: int = returned.save.resources["driftwood"]
	var delivered_before: int = returned.logistics.delivered_total
	_key(returned, KEY_F)
	_check(returned.save.regional_loads.is_empty() and not returned.skiff._cargo_crate_vis.visible
		and returned.save.resources["driftwood"] == stock_before + 4 + returned.logistics.delivered_total - delivered_before,
		"F unloads exactly four timber into home stock and clears the visible crate (dw=%d->%d, flash='%s', loads=%s)" % [
			stock_before, returned.save.resources["driftwood"], returned.flash_text, str(returned.save.regional_loads)])
	_check("First Light stockpile received 4 Driftwood" in returned.cockpit_hud.cue.text, "Home HUD reports the actual delivered timber")
	if not _sky_harbour:
		await _snap(returned, "first-light-timber-delivery.png", Vector3(-12, 5, 22), Vector3(-1, 1, 14))
	_key(returned, KEY_F)
	_check(returned.save.resources["driftwood"] == stock_before + 4 + returned.logistics.delivered_total - delivered_before,
		"Repeated unload grants no duplicate timber")
	var trip_time: float = returned.clock - start
	_key(returned, KEY_E)
	_check(returned.mode == "foot" and returned.pilot_walk.surface_name == "Old Wharf", "E steps from the skiff onto the home wharf")
	_walk_to(returned, bench)
	while returned.save.resources["planks"] < 3:
		var previous: int = returned.save.resources["planks"]
		_key(returned, KEY_F)
		_key(returned, KEY_1)
		_key(returned, KEY_ESCAPE)
		if returned.save.resources["planks"] == previous:
			break
	_walk_to(returned, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(returned, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0))
	var timber_before_build: int = returned.save.resources["driftwood"]
	_build(returned, c + Vector3(7.0, FirstLightBay.BEACH_Y, 69.0), shed)
	_check(returned.bay_builder.count_with_tag("warehouse") == 1 and returned.save.resources["driftwood"] == timber_before_build - 4,
		"Build Kit spends four timber on the dockside blueprint's real warehouse")
	_check(returned.save.tier == "seaplane_wharf" and "hangar plans" in returned._first_harbour_hint(),
		"Trading Port guidance advances to the remaining hangar plans")
	var completed := BaySave.new()
	_check(completed.load_file() == "ok" and completed.regional_loads.is_empty()
		and completed.scrip == balance and completed.pieces.any(func(piece: Dictionary) -> bool: return piece["kit_id"] == shed),
		"Saved state durably records the warehouse, paid balance and empty locker")
	if not _capture_dir.is_empty() and not _sky_harbour:
		# Wait in place for dawn to show the warehouse's seaward face.
		for tick in 1600:
			returned.step_input(DT, {})
	if not _sky_harbour:
		await _snap(returned, "first-light-warehouse.png", Vector3(16, 7, 59), Vector3(7, 2.4, 69))
	if _failures == 0:
		print("PASS: trade journey (Jack's round trip %.2fs, 1 Rope for 4 Driftwood, fitting sold for %d, 18-scrip plans, scrip=%d/%d, warehouse built, loaded skiff reload)" % [trip_time, payout, balance, 66 + payout])
	if _sky_harbour and _failures == 0:
		await _continue_sky_harbour(returned)
	else:
		returned.free()

func _runway_spec(rw_id: String) -> Dictionary:
	for rw in NavBeacons.RUNWAYS:
		if str(rw["id"]) == rw_id:
			return rw
	return {}

func _takeoff_heading(scene, heading: float, climb_alt := 68.0, max_ticks := 1600) -> void:
	for _t in max_ticks:
		var err := wrapf(heading - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.8, -1.0, 1.0)
		if scene.sim.wet:
			var aligned := absf(err) < 0.04
			var power := 1.0 if aligned else -1.0
			var nose := 0.85 if (aligned and scene.sim.speed >= 21.0) else 0.0
			_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
		else:
			if scene.sim.pos.y >= climb_alt:
				break
			var nose := clampf((climb_alt + 12.0 - scene.sim.pos.y) * 0.04 - scene.sim.vs * 0.08, 0.15, 0.85)
			_step_craft(scene, {"power": 1.0, "nose": nose, "turn": turn})
	_check(not scene.sim.wet and scene.sim.pos.y >= climb_alt - 10.0,
		"Took off on heading %.2f to %.1fm (wet=%s, y=%.1fm, contacts=%d)" % [heading, climb_alt, str(scene.sim.wet), scene.sim.pos.y, scene.contacts])

func _fly_waypoint(scene, wp: Vector3, radius := 45.0, cruise_spd := 48.0, max_ticks := 4000, alt_tol := 22.0) -> void:
	for _t in max_ticks:
		var dx := wp.x - float(scene.sim.pos.x)
		var dz := wp.z - float(scene.sim.pos.z)
		var dist_xz := Vector2(dx, dz).length()
		if dist_xz <= radius and absf(float(scene.sim.pos.y) - wp.y) <= alt_tol:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.4, -1.0, 1.0)
		var alt_err := wp.y - float(scene.sim.pos.y)
		var nose := clampf(alt_err * 0.045 - float(scene.sim.vs) * 0.14, -0.70, 0.85)
		var power := 1.0 if float(scene.sim.speed) < cruise_spd else -0.6
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
	var end_d := Vector2(wp.x - float(scene.sim.pos.x), wp.z - float(scene.sim.pos.z)).length()
	_check(end_d <= radius + 35.0, "Flew to waypoint %s (reached %s, dist=%.1fm, contacts=%d)" % [wp, scene.sim.pos, end_d, scene.contacts])

func _land_on_runway(scene, rw_id: String, cruise_alt := 95.0, capture_approach := "") -> bool:
	var rw := _runway_spec(rw_id)
	_check(not rw.is_empty(), "Found lantern runway spec " + rw_id)
	if rw.is_empty():
		return false
	var start: Vector3 = rw["start"]
	var end_p: Vector3 = rw["end"]
	var flat_dir := Vector3(end_p.x - start.x, 0.0, end_p.z - start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	var rw_yaw := atan2(dir.x, -dir.z)
	# High cruise fix (380m clear of adjacent mesas) -> outer final fix aligned straight down the lantern runway
	var high_fix := start - dir * 380.0 + Vector3(0.0, cruise_alt, 0.0)
	var final_fix := start - dir * 290.0 + Vector3(0.0, 14.0, 0.0)
	_fly_waypoint(scene, high_fix, 44.0, 40.0, 4500, 22.0)
	_fly_waypoint(scene, final_fix, 24.0, 22.0, 2400, 22.0)

	var guidance_seen := false
	var captured_app := false
	for _t in 1800:
		var rel: Vector3 = scene.sim.pos - start
		var along := rel.x * dir.x + rel.z * dir.z
		var lat := rel.x * right.x + rel.z * right.z
		var look_along := clampf(along + 65.0, -140.0, rw_len + 80.0)
		var aim_pt := start + dir * look_along - right * clampf(lat * 1.15, -20.0, 20.0)
		var want_yaw := atan2(aim_pt.x - scene.sim.pos.x, -(aim_pt.z - scene.sim.pos.z))
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.6, -1.0, 1.0)
		var ag: Dictionary = scene.nav_beacons.approach_guidance(scene.sim.pos, scene.sim.yaw, scene.sim.speed, scene.sim.wet)
		if bool(ag.get("active", false)) and str(ag.get("runway_id", "")) == rw_id and str(rw["name"]).to_upper() in str(ag.get("text", "")):
			guidance_seen = true
			if not capture_approach.is_empty() and not captured_app and along >= -330.0 and scene.sim.pos.y <= 20.0:
				captured_app = true
				await _snap_world(scene, capture_approach, scene.sim.pos - dir * 22.0 + right * 7.5 + Vector3(0.0, 7.5, 0.0), end_p + Vector3(0.0, 3.0, 0.0))
		if scene.sim.wet:
			break
		var target_y := lerpf(12.0, 0.9, clampf((along + 280.0) / 160.0, 0.0, 1.0))
		var nose := 0.22 if scene.sim.pos.y < 5.0 else clampf((target_y - float(scene.sim.pos.y)) * 0.06 - float(scene.sim.vs) * 0.16, -0.55, 0.60)
		var power := -1.0 if float(scene.sim.speed) >= 15.0 else 0.25
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
	# Decelerate straight along the runway centerline after splashdown
	for _t in 360:
		var rel_w: Vector3 = scene.sim.pos - start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var aim_w := start + dir * clampf(along_w + 45.0, 0.0, rw_len + 80.0)
		var err := wrapf(atan2(aim_w.x - scene.sim.pos.x, -(aim_w.z - scene.sim.pos.z)) - float(scene.sim.yaw), -PI, PI)
		_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": clampf(err * 2.0, -1.0, 1.0)})
		var ag_w: Dictionary = scene.nav_beacons.approach_guidance(scene.sim.pos, scene.sim.yaw, scene.sim.speed, scene.sim.wet)
		if bool(ag_w.get("active", false)) and str(ag_w.get("runway_id", "")) == rw_id and str(rw["name"]).to_upper() in str(ag_w.get("text", "")):
			guidance_seen = true
		if scene.sim.speed <= 4.2:
			break
	_check(scene.sim.wet, "Touched down cleanly on %s (y=%.1fm, spd=%.1f, contacts=%d)" % [str(rw["name"]), scene.sim.pos.y, scene.sim.speed, scene.contacts])
	_check(guidance_seen, "Lantern runway HUD approach guidance activated for %s" % str(rw["name"]))
	return guidance_seen

func _taxi_to(scene, target: Vector3, stop_radius := 26.0, max_speed := 4.8, max_ticks := 2400) -> void:
	for _t in max_ticks:
		var dx := target.x - float(scene.sim.pos.x)
		var dz := target.z - float(scene.sim.pos.z)
		var dist := Vector2(dx, dz).length()
		if dist <= stop_radius and float(scene.sim.speed) <= max_speed:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 3.0, -1.0, 1.0)
		var want_spd := 0.0 if dist <= stop_radius else (clampf(dist * 0.28, 3.0, 11.0) if absf(err) < 0.35 else 0.0)
		var power := 0.8 if float(scene.sim.speed) < want_spd else -1.0
		_step_craft(scene, {"power": power, "nose": 0.0, "turn": turn})
	for _b in 40:
		if float(scene.sim.speed) <= max_speed:
			break
		_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": 0.0})
	var end_d := Vector2(target.x - float(scene.sim.pos.x), target.z - float(scene.sim.pos.z)).length()
	_check(end_d <= stop_radius + 8.0 and float(scene.sim.speed) <= max_speed + 0.5,
		"Taxied to %s (dist=%.1fm, spd=%.1fm/s, contacts=%d)" % [target, end_d, scene.sim.speed, scene.contacts])

func _continue_sky_harbour(scene) -> void:
	var c := FirstLightBay.CENTER
	var bench := c + Vector3(-1.0, FirstLightBay.DECK_Y, 16.0)
	var wharf_entry := c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0)
	var wharf_east := c + Vector3(5.5, FirstLightBay.DECK_Y, 10.0)
	var beach_mid := c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0)

	# 1. Mill >= 2 planks at Workbench (from cable-delivered driftwood), then board the moored Albatross!
	_walk_to(scene, wharf_entry)
	_walk_to(scene, bench)
	for _wait in 600:
		if scene.save.resources["planks"] >= 2 or scene.save.resources["driftwood"] >= 2:
			break
		scene.step_input(DT, {})
	if scene.save.resources["planks"] < 2:
		_key(scene, KEY_F)
		_key(scene, KEY_1)
		_key(scene, KEY_ESCAPE)
	_check(scene.save.resources["planks"] >= 2, "Prepared >= 2 Planks for Wren's Grotto trade")

	_walk_to(scene, wharf_east)
	_check(scene.near_craft() and "Board Albatross" in scene.cockpit_hud._last_pill_sig, "Wharf T-Head offers [E] Board Albatross")
	_key(scene, KEY_E)
	_check(scene.mode == "craft" and scene.active_craft_name() == "Albatross", "Boarded moored Albatross with E")
	if scene.mode != "craft":
		scene.free()
		return
	# Physically load 2 Planks into Albatross before flying to Wren's Grotto
	_key(scene, KEY_L)
	_key(scene, KEY_4)
	_key(scene, KEY_4)
	_key(scene, KEY_ESCAPE)
	_check(scene.save.vehicle_items("craft") == {"planks": 2} and scene._regional_cargo_node.is_visible_in_tree(),
		"Physically loaded 2 Planks into Albatross cargo parcel before departure")
	# Cycle compass to Wren's Grotto (First Light -> Jack's -> Wren's)
	_key(scene, KEY_N)
	_key(scene, KEY_N)
	_check("Wren" in str(scene._active_compass_target()["name"]), "N charts Wren's Grotto on compass")

	# 2. LEG 1: Fly Albatross North out First Light Bay -> Wren's Grotto along wrens lantern runway!
	var flight_t0: float = scene.clock
	_takeoff_heading(scene, 0.0, 72.0)
	await _land_on_runway(scene, "wrens", 76.0, "01-wrens-lantern-runway-approach.png")
	_taxi_to(scene, Vector3(112.0, 0.9, -310.0), 34.0, 5.2)
	_check("Trade / Load at Wren's Grotto" in scene.cockpit_hud._last_pill_sig, "Wren's Grotto dockside trade pill offered")
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "wrens", "F opens Wren's Grotto dockside board from Albatross")
	_key(scene, KEY_1)  # Load +2 Caldera Silk (free sample / cargo locker)
	_check(scene.save.regional_loads == {"craft": "wrens"} and scene._regional_cargo_node.is_visible_in_tree(),
		"Loaded +2 Caldera Silk onto Albatross and visible regional cargo bundle appeared")
	var wrens_pay: int = scene.hubs.trade_payout("wrens", scene.clock, scene.save)["payout"]
	var scrip_before_wrens: int = scene.save.scrip
	var inc_before_wrens: int = scene.save.trade_income
	_key(scene, KEY_2)  # Sell 2 Planks for scrip
	_check(scene.save.scrip == scrip_before_wrens + wrens_pay and scene.save.trade_income == inc_before_wrens + wrens_pay,
		"Sold 2 Planks at Wren's Grotto for %d scrip" % wrens_pay)
	_key(scene, KEY_3)  # Buy Twin-Door Seaplane Hangar blueprint (20 scrip)
	_check("hangar_slip" in scene.save.unlocked_blueprints and scene.save.scrip == scrip_before_wrens + wrens_pay - 20,
		"Bought Twin-Door Seaplane Hangar plans (20 scrip)")
	_key(scene, KEY_ESCAPE)

	# Mid-flight loaded-aircraft cold save/reload verification!
	_taxi_to(scene, Vector3(118.0, 0.9, -314.0), 12.0, 4.0)
	_takeoff_heading(scene, PI * 0.5, 36.0)  # Lift cleanly East down center of Wren's channel, well west of Kiln!
	var air_pos: Vector3 = scene.sim.pos
	var air_scrip: int = scene.save.scrip
	var air_inc: int = scene.save.trade_income
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var v_air := BaySave.new()
	var air_payload: Dictionary = scene.save.record()
	_check(v_air.restore(air_payload), "Airborne loaded-craft save validates")
	air_payload["bay"]["regional_loads"] = {"craft": "ghost_port"}
	_check(not v_air.restore(air_payload), "Validator rejects bogus craft regional cargo source")
	scene.free()
	await process_frame

	var resumed = Bay.instantiate()
	resumed.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(resumed)
	resumed.step_input(0.0, {})
	_check(resumed.load_status == "ok" and resumed.mode == "craft"
		and resumed.sim.pos.is_equal_approx(air_pos)
		and resumed.save.regional_loads == {"craft": "wrens"}
		and resumed._regional_cargo_node.is_visible_in_tree()
		and resumed.save.scrip == air_scrip and resumed.save.trade_income == air_inc,
		"Cold reload mid-flight restored airborne Albatross, visible Caldera Silk cargo & hangar plans")
	if resumed.mode != "craft":
		resumed.free()
		return

	# 3. Return to First Light Bay via First Light Lantern Runway & unload Caldera Silk afloat!
	_fly_waypoint(resumed, Vector3(180.0, 95.0, -40.0), 60.0, 48.0, 2400)
	await _land_on_runway(resumed, "first_light", 105.0)
	_taxi_to(resumed, c + Vector3(19.0, 0.9, 8.5), 5.0, 4.8)
	_check("Unload 2 Caldera Silk" in resumed.cockpit_hud._last_pill_sig, "First Light berth offers afloat Caldera Silk unload")
	_key(resumed, KEY_F)
	_check(resumed.save.regional_loads.is_empty() and not resumed._regional_cargo_node.visible
		and resumed.save.resources["caldera_silk"] == 2,
		"Unloaded +2 Caldera Silk into First Light stockpile and cleared belly cargo bundle")

	# 4. LEG 2: Physically load 2 Caldera Silk aboard Albatross & Fly to Port Orlov -> Export Silk & Buy Market Hall!
	_key(resumed, KEY_L)
	_key(resumed, KEY_7)
	_key(resumed, KEY_7)
	_key(resumed, KEY_ESCAPE)
	_check(resumed.save.vehicle_items("craft") == {"caldera_silk": 2} and resumed.save.resources["caldera_silk"] == 0,
		"Loaded 2 Caldera Silk aboard Albatross before Port Orlov run")
	_taxi_to(resumed, c + Vector3(32.0, 0.9, 14.0), 6.0, 3.0)
	_takeoff_heading(resumed, 0.0, 118.0)
	await _land_on_runway(resumed, "orlov_water", 118.0, "02-port-orlov-lantern-runway-approach.png")
	_taxi_to(resumed, Vector3(-1162.0, 0.9, -1362.0), 34.0, 5.2)
	_key(resumed, KEY_F)
	_check(resumed.hub_open and resumed.active_hub_id == "orlov", "F opens Port Orlov Citadel dockside board")
	var orlov_pay: int = resumed.hubs.trade_payout("orlov", resumed.clock, resumed.save)["payout"]
	var scrip_pre_orlov: int = resumed.save.scrip
	var inc_pre_orlov: int = resumed.save.trade_income
	_key(resumed, KEY_2)  # Export 2 Caldera Silk (+48 or +65 boom scrip)
	_check(resumed.save.resources["caldera_silk"] == 0 and resumed.save.scrip == scrip_pre_orlov + orlov_pay
		and resumed.save.trade_income == inc_pre_orlov + orlov_pay,
		"Exported 2 Caldera Silk at Port Orlov for %d scrip" % orlov_pay)
	_key(resumed, KEY_3)  # Buy Trading Market Hall blueprint (22 scrip)
	_check("market_hall" in resumed.save.unlocked_blueprints and resumed.save.scrip == scrip_pre_orlov + orlov_pay - 22,
		"Bought Trading Market Hall plans at Port Orlov (22 scrip)")
	_key(resumed, KEY_ESCAPE)

	# 5. LEG 3: Fly Port Orlov -> Kiln Bay via kiln_water lantern runway -> Load Volcanic Ore & Buy Sky Mast Charter!
	_takeoff_heading(resumed, PI * 0.75, 132.0)  # Climb SE out open Port Orlov basin well above all islands
	_fly_waypoint(resumed, Vector3(320.0, 128.0, -260.0), 85.0, 56.0, 4800)
	await _land_on_runway(resumed, "kiln_water", 98.0)
	_taxi_to(resumed, Vector3(1122.0, 0.9, -258.0), 34.0, 5.2)
	await _snap_world(resumed, "03-kiln-bay-caldera-trade.png", Vector3(1078.0, 14.0, -224.0), Vector3(1145.0, 6.0, -262.0))
	_key(resumed, KEY_F)
	_check(resumed.hub_open and resumed.active_hub_id == "kiln", "F opens Kiln Bay Furnace Slip board")
	_key(resumed, KEY_1)  # Load +2 Volcanic Ore into Albatross locker
	_check(resumed.save.regional_loads == {"craft": "kiln"} and resumed._regional_cargo_node.is_visible_in_tree(),
		"Loaded +2 Volcanic Ore at Kiln Bay")
	var scrip_pre_kiln: int = resumed.save.scrip
	_key(resumed, KEY_3)  # Buy Airship Sky Mast Charter (24 scrip)
	_check("airship_mast" in resumed.save.unlocked_blueprints and resumed.save.scrip == scrip_pre_kiln - 24,
		"Bought Airship Sky Mast Charter at Kiln Bay (24 scrip)")
	_key(resumed, KEY_ESCAPE)

	# 6. Return Kiln Bay -> First Light Bay, step ashore FIRST, then verify on-foot F unload of Volcanic Ore!
	_takeoff_heading(resumed, -PI * 0.5, 118.0)  # Take off West cleanly out Kiln Caldera mouth
	_fly_waypoint(resumed, c + Vector3(18.0, 112.0, -520.0), 80.0, 54.0, 4800)
	await _land_on_runway(resumed, "first_light", 105.0)
	_taxi_to(resumed, c + Vector3(24.0, 0.9, -12.0), 10.0, 4.0)
	_taxi_to(resumed, c + Vector3(20.5, 0.9, 7.5), 5.0, 2.4)
	_check(resumed.can_step_ashore(), "Albatross moored slowly enough alongside Wharf T-Head to step ashore")
	_key(resumed, KEY_E)  # Step ashore BEFORE unloading to test Friction #2 on-foot unload!
	_check(resumed.mode == "foot" and resumed.save.regional_loads == {"craft": "kiln"},
		"Stepped ashore from loaded Albatross with Volcanic Ore still aboard")
	if resumed.mode != "foot":
		resumed.free()
		return
	_check("Unload 2 Volcanic Ore from Albatross" in resumed.cockpit_hud._last_pill_sig,
		"On-foot Wharf HUD offers [F] Unload 2 Volcanic Ore from Albatross")
	_key(resumed, KEY_F)
	_check(resumed.save.regional_loads.is_empty() and resumed.save.resources["volcanic_ore"] == 2
		and not resumed._regional_cargo_node.visible,
		"On-foot F unloaded +2 Volcanic Ore from moored Albatross without re-boarding")
	_check(resumed.contacts == 0, "Zero shore contacts across Wren's Grotto + Port Orlov + Kiln Bay flying circuit (contacts=%d)" % resumed.contacts)

	# 7. Smelt Volcanic Ore, craft Planks/Fittings/Spools, Build Hangar Slip -> Tier 3 Trading Port!
	_walk_to(resumed, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(resumed, bench)
	# Wait briefly if driftwood < 6 so we have plenty of planks (cableway delivers continuously)
	for _w in 900:
		if resumed.save.resources["driftwood"] >= 6:
			break
		resumed.step_input(DT, {})
	_key(resumed, KEY_F)
	_key(resumed, KEY_6)  # Smelt 1 Volcanic Ore -> +2 Brass, +3 Scrap
	_key(resumed, KEY_6)  # Smelt 1 Volcanic Ore -> +2 Brass, +3 Scrap (Total: +4 Brass, +6 Scrap)
	_key(resumed, KEY_3)  # Forge Fittings (2 Scrap + 1 Brass -> +2 Fittings)
	_key(resumed, KEY_3)  # Forge Fittings (2 Scrap + 1 Brass -> +2 Fittings) -> >= 5 Fittings, >= 2 Brass
	_key(resumed, KEY_1)  # Mill Planks (+4)
	_key(resumed, KEY_1)  # Mill Planks (+4) -> >= 8 Planks
	_key(resumed, KEY_4)  # Wind Cable Spools (+2) for Outpost aerial cableway
	_key(resumed, KEY_ESCAPE)
	_check(resumed.save.resources["planks"] >= 8 and resumed.save.resources["fittings"] >= 4
		and resumed.save.resources["brass"] >= 2 and resumed.save.cable_spools >= 2,
		"Smelted Kiln Ore & forged Planks/Fittings/Spools at Workbench (pl=%d, ft=%d, br=%d, sp=%d)" % [
			resumed.save.resources["planks"], resumed.save.resources["fittings"], resumed.save.resources["brass"], resumed.save.cable_spools])

	_walk_to(resumed, wharf_entry)
	_walk_to(resumed, c + Vector3(14.0, FirstLightBay.BEACH_Y, 69.0))
	_build(resumed, c + Vector3(18.5, FirstLightBay.BEACH_Y, 69.0), "hangar_slip")
	resumed.step_input(DT, {})
	_check(resumed.save.tier == "trading_port" and resumed.bay._tier3_group.is_visible_in_tree(),
		"Built Twin Seaplane Hangar and promoted bay to Tier 3 Trading Port!")
	_check("Fleet Hangar" in resumed._first_harbour_hint(), "Tier 3 coach guides player to Fleet Hangar [G]")

	# 8. Open Fleet Hangar [G]: Commission Moth (30 scrip) & Dispatch AI Supply Pilots!
	_key(resumed, KEY_G)
	_check(resumed.hangar_open, "G opens Fleet Hangar panel")
	_check(resumed.save.scrip >= 30, "Trade-earned scrip >= 30 to commission Moth (scrip=%d)" % resumed.save.scrip)
	var scrip_pre_moth: int = resumed.save.scrip
	_key(resumed, KEY_2)  # Commission Moth (30 scrip) -> switches active slip to Moth!
	_check("moth" in resumed.save.owned_craft and resumed.save.craft_id == "moth"
		and resumed.save.scrip == scrip_pre_moth - 30,
		"Commissioned Moth with trade-earned scrip and switched slip to Moth")
	_key(resumed, KEY_5)  # Dispatch AI Pilot: Moth <-> Wren's Grotto (+2 Caldera Silk; keeps Albatross as playable hull!)
	_check(resumed.save.supply_routes.size() == 1
		and "RUNNING" in (resumed.hangar_panel._btns["route:moth:wrens"] as Button).text,
		"Dispatched Moth (Wren's Silk) AI supply pilot with RUNNING status shown (keeping 1 playable hull free)")
	_key(resumed, KEY_ESCAPE)
	# Let Moth launch outbound (>10% progress), then schedule clean relief on return so home planks stay stocked!
	for _launch in 90:
		resumed.step_input(DT, {})
	_key(resumed, KEY_G)
	_key(resumed, KEY_R)
	_key(resumed, KEY_ESCAPE)

	# Wait for Moth's finite Wren's rotation to deliver +2 Caldera Silk and relieve pilot!
	for _ai in 1200:
		resumed.step_input(DT, {})
		if resumed.save.resources["caldera_silk"] >= 2 and resumed.fleet.deliveries_total >= 1 and resumed.fleet.ai_pilots.is_empty():
			break
	# Mill planks (gathering 1 charge from South Beach Driftwood if empty) & trade 1 lot to Mara if scrip < 18!
	if resumed.save.scrip < 18 or resumed.save.resources["planks"] < 6:
		if resumed.save.resources["driftwood"] < 4:
			_walk_to(resumed, c + Vector3(0.0, FirstLightBay.BEACH_Y, 80.5))
			_walk_to(resumed, c + Vector3(-10.0, FirstLightBay.BEACH_Y, 80.5))
			_key(resumed, KEY_F)
			_walk_to(resumed, c + Vector3(0.0, FirstLightBay.BEACH_Y, 80.5))
		_walk_to(resumed, wharf_entry)
		_walk_to(resumed, bench)
		for _wd in 600:
			if resumed.save.resources["driftwood"] >= 4:
				break
			resumed.step_input(DT, {})
		_key(resumed, KEY_F)
		_key(resumed, KEY_1)  # +4 Planks
		_key(resumed, KEY_1)  # +4 Planks
		_key(resumed, KEY_ESCAPE)
		if resumed.save.scrip < 18:
			for _wm in 1500:
				if resumed.visitors.visitor_state == "docked":
					break
				resumed.step_input(DT, {})
			_key(resumed, KEY_T)
			_key(resumed, KEY_1)  # Sell 2 Planks -> +22 scrip
			_key(resumed, KEY_ESCAPE)
		_walk_to(resumed, wharf_entry)
		_walk_to(resumed, c + Vector3(14.0, FirstLightBay.BEACH_Y, 69.0))
	# Wait for Kiln's next real shift rollover if its quiet-shift ore bins were emptied by our earlier manual run!
	for _ks in 12000:
		var khs_cur: Dictionary = NeighbourHubs.ensure_hub_state(resumed.save, "kiln", resumed.clock)
		if int(khs_cur.get("ore_bins", 0)) >= 2:
			break
		resumed.step_input(DT, {})
	# Now select Moth onto active slip for our Outpost expedition and dispatch Albatross <-> Kiln Bay (+2 Volcanic Ore)!
	_key(resumed, KEY_G)
	_key(resumed, KEY_2)  # Select Moth onto active slip
	_key(resumed, KEY_6)  # Dispatch Albatross <-> Kiln Bay (+2 Volcanic Ore; Moth stays free as playable hull!)
	_key(resumed, KEY_ESCAPE)
	for _launch2 in 90:
		resumed.step_input(DT, {})
	_key(resumed, KEY_G)
	_key(resumed, KEY_R)
	_key(resumed, KEY_ESCAPE)
	for _ai2 in 1200:
		resumed.step_input(DT, {})
		if resumed.save.resources["volcanic_ore"] >= 2 and resumed.fleet.deliveries_total >= 2 and resumed.fleet.ai_pilots.is_empty():
			break
	_check(resumed.fleet.deliveries_total >= 2 and resumed.save.resources["caldera_silk"] >= 2 and resumed.save.resources["volcanic_ore"] >= 2,
		"AI Supply Pilots completed live round trips delivering Caldera Silk & Volcanic Ore (deliveries=%d, silk=%d, ore=%d)" % [
			resumed.fleet.deliveries_total, resumed.save.resources["caldera_silk"], resumed.save.resources["volcanic_ore"]])

	# Build Trading Market Hall on West Beach (ensure 4 Planks + 2 Fittings at bench if raid repairs/Moth dispatch used stock)!
	if resumed.save.resources["planks"] < 4 or resumed.save.resources["fittings"] < 2:
		_walk_to(resumed, wharf_entry)
		_walk_to(resumed, bench)
		_key(resumed, KEY_F)
		if resumed.save.resources["planks"] < 4 and resumed.save.resources["driftwood"] >= 2:
			_key(resumed, KEY_1)
		if resumed.save.resources["fittings"] < 2:
			if resumed.save.resources["brass"] < 1 or resumed.save.resources["scrap"] < 2:
				if resumed.save.resources["volcanic_ore"] >= 1:
					_key(resumed, KEY_6)
			_key(resumed, KEY_3)
		_key(resumed, KEY_ESCAPE)
		_walk_to(resumed, wharf_entry)
	_walk_to(resumed, c + Vector3(-13.0, FirstLightBay.BEACH_Y, 69.0))
	_build(resumed, c + Vector3(-17.5, FirstLightBay.BEACH_Y, 69.0), "market_hall")
	_check(resumed.bay_builder.count_with_tag("market") == 1, "Built Trading Market Hall on West Beach")
	await _snap(resumed, "04-tier3-trading-port-hangar-market.png", Vector3(-28.0, 14.5, 42.0), Vector3(4.0, 2.5, 67.0))

	# 9. Prepare materials (if finite beach pile ran dry, gather 1 charge from South Beach Driftwood!) & Fly Moth to North Sea-Stack Outpost!
	if resumed.save.resources["driftwood"] < 4:
		_walk_to(resumed, c + Vector3(-10.0, FirstLightBay.BEACH_Y, 80.5))
		_key(resumed, KEY_F)
	_walk_to(resumed, wharf_entry)
	_walk_to(resumed, bench)
	for _w2 in 600:
		if resumed.save.resources["driftwood"] >= 4:
			break
		resumed.step_input(DT, {})
	_key(resumed, KEY_F)
	_key(resumed, KEY_1)  # +4 Planks
	_key(resumed, KEY_1)  # +4 Planks
	if resumed.save.resources["volcanic_ore"] >= 1:
		_key(resumed, KEY_6)  # +2 Brass, +3 Scrap
	if resumed.save.resources["fittings"] < 4 and resumed.save.resources["brass"] >= 1 and resumed.save.resources["scrap"] >= 2:
		_key(resumed, KEY_3)  # +2 Fittings
	_key(resumed, KEY_ESCAPE)
	_check(resumed.save.resources["planks"] >= 6 and resumed.save.resources["scrap"] >= 2 and resumed.save.resources["brass"] >= 1,
		"Stocked outpost claim + Sky Mast materials")

	_walk_to(resumed, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(resumed, wharf_east)
	_check("Board Moth" in resumed.cockpit_hud._last_pill_sig, "Wharf HUD dynamically shows [E] Board Moth after commissioning")
	_key(resumed, KEY_E)
	_check(resumed.mode == "craft" and resumed.active_craft_name() == "Moth", "Boarded Moth to fly outpost expedition")
	_takeoff_heading(resumed, 0.0, 48.0)
	var reef_pos: Vector3 = BayOutposts.SITES[2]["pos"]  # outpost_reef_stack: CENTER + (-114, 12, -76)
	# Approach cleanly from open North-East sea heading West-North-West (well clear of MouthStackWest at local (-80, 38, -62)!)
	_fly_waypoint(resumed, Vector3(reef_pos.x + 80.0, 48.0, reef_pos.z - 80.0), 28.0, 36.0, 1800)
	_fly_waypoint(resumed, Vector3(reef_pos.x, 26.0, reef_pos.z - 28.0), 12.0, 26.0, 1400)
	_key(resumed, KEY_F)  # Claim North Sea-Stack Silk Extractor!
	_check("outpost_reef_stack" in resumed.save.claimed_outposts, "Claimed North Sea-Stack Silk Extractor from Moth [F]")
	_key(resumed, KEY_R)  # Anchor aerial cableway to Outpost!
	_check(resumed.rig_anchor_id == "outpost:outpost_reef_stack", "Anchored inter-island aerial cableway at Outpost [R]")
	await _snap_world(resumed, "05-claimed-outpost-aerial-rig.png", reef_pos + Vector3(26.0, 12.0, -24.0), reef_pos + Vector3(0.0, 3.0, 0.0))

	# Climb clear North-West over open sea, fly a clean base leg to line up straight South down First Light's lantern runway!
	_fly_waypoint(resumed, Vector3(reef_pos.x - 90.0, 48.0, reef_pos.z - 160.0), 42.0, 42.0, 1600)
	_fly_waypoint(resumed, c + Vector3(18.0, 46.0, -680.0), 42.0, 42.0, 2400)
	await _land_on_runway(resumed, "first_light", 36.0)
	_taxi_to(resumed, c + Vector3(19.0, 0.9, 8.5), 5.0, 2.4)
	_key(resumed, KEY_E)
	_check(resumed.mode == "foot" and resumed.rig_anchor_id == "outpost:outpost_reef_stack",
		"Cableway anchor survived landing & stepping ashore")
	_walk_to(resumed, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(resumed, bench)
	_key(resumed, KEY_R)  # Link inter-island cableway into Workbench Depot!
	_check(resumed.logistics.links.size() == 3 and resumed.rig_anchor_id.is_empty(),
		"Completed long-span inter-island cableway from North Sea-Stack Outpost -> First Light Workbench!")
	var silk_before_rig: int = resumed.save.resources["caldera_silk"]
	var brass_before_rig: int = resumed.save.resources["brass"]
	var deliv_before_rig: int = resumed.logistics.delivered_total
	for _haul in 600:
		resumed.step_input(DT, {})
		if resumed.logistics.delivered_total >= deliv_before_rig + 2 and (
			resumed.save.resources["caldera_silk"] > silk_before_rig or resumed.save.resources["brass"] > brass_before_rig):
			break
	_check(resumed.save.resources["caldera_silk"] > silk_before_rig or resumed.save.resources["brass"] > brass_before_rig,
		"Inter-island outpost cableway visibly hauled Caldera Silk / Brass into First Light Bay!")

	# 10. Ensure Sky Mast + Charter materials, Build #21 Airship Mooring Mast -> Tier 5 Sky Harbour!
	for _stock_w in 900:
		resumed.step_input(DT, {})
		if resumed.save.resources["volcanic_ore"] >= 3 and resumed.save.resources["caldera_silk"] >= 2 and resumed.save.resources["driftwood"] >= 2:
			break
	_key(resumed, KEY_F)
	_check(resumed.workbench_open, "F opens Workbench even if another bay structure took raid damage")
	while resumed.save.resources["planks"] < 4 and resumed.save.resources["driftwood"] >= 2:
		_key(resumed, KEY_1)
	while resumed.save.resources["brass"] < 4 and resumed.save.resources["volcanic_ore"] >= 1:
		_key(resumed, KEY_6)
	while resumed.save.resources["fittings"] < 3 and resumed.save.resources["brass"] >= 1 and resumed.save.resources["scrap"] >= 2:
		_key(resumed, KEY_3)
	while resumed.save.resources["brass"] < 3 and resumed.save.resources["volcanic_ore"] >= 1:
		_key(resumed, KEY_6)
	_key(resumed, KEY_ESCAPE)
	_check(resumed.save.resources["planks"] >= 4 and resumed.save.resources["fittings"] >= 3
		and resumed.save.resources["brass"] >= 3 and resumed.save.resources["caldera_silk"] >= 1,
		"Prepared Airship Mast build materials (pl=%d, ft=%d, br=%d, silk=%d)" % [
			resumed.save.resources["planks"], resumed.save.resources["fittings"], resumed.save.resources["brass"], resumed.save.resources["caldera_silk"]])

	_walk_to(resumed, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_build(resumed, c + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), "airship_mast")
	resumed.step_input(DT, {})
	_check(resumed.save.tier == "sky_harbour" and resumed.bay._tier4_group.is_visible_in_tree(),
		"Built Airship Mooring Mast on Wharf T-Head -> Tier 5 Sky Harbour promoted!")
	_check("CSS Sovereign Dawn" in resumed._first_harbour_hint(), "Tier 5 coach guides player to hail CSS Sovereign Dawn [K]")

	# 11. Hail & Dock 310 m CSS Sovereign Dawn -> Sky-Foundry Refit + Bulk Charter + Walk Her Moored Flight Deck!
	_key(resumed, KEY_K)
	_check(resumed.sky_harbour_open, "K opens Tier 5 Sky Harbour panel")
	_key(resumed, KEY_1)  # Hail & dock CSS Sovereign Dawn
	_check(resumed.sky_harbour.dock_state == "approaching", "CSS Sovereign Dawn descending from sky patrol to Mooring Mast")
	_key(resumed, KEY_ESCAPE)
	for _dock_t in 120:  # 6.0 s arrival
		resumed.step_input(DT, {})
		if resumed.sky_harbour.dock_state == "docked":
			break
	_check(resumed.sky_harbour.dock_state == "docked" and resumed.sky_harbour._bridge_root.is_visible_in_tree(),
		"310 m CSS Sovereign Dawn moored fast to First Light Mast with glowing gangway & hawser!")
	await _snap(resumed, "06-tier5-sky-harbour-sovereign-dawn.png", Vector3(112.0, 68.0, 122.0), Vector3(0.0, 26.0, -24.0))

	# Wait briefly if we need 1 extra ore/silk from AI pilots so BOTH Sky-Foundry AND Bulk Charter succeed!
	if resumed.save.resources["volcanic_ore"] < 3:
		# Dispatch one finite Albatross -> Kiln Bay rotation if Kiln's next shift restocked ore_bins!
		for _ks2 in 12000:
			var khs2: Dictionary = NeighbourHubs.ensure_hub_state(resumed.save, "kiln", resumed.clock)
			if int(khs2.get("ore_bins", 0)) >= 2:
				break
			resumed.step_input(DT, {})
		if resumed.save.scrip < 18 and resumed.save.resources["planks"] >= 2:
			for _wm2 in 1500:
				if resumed.visitors.visitor_state == "docked":
					break
				resumed.step_input(DT, {})
			_key(resumed, KEY_T)
			_key(resumed, KEY_1)
			_key(resumed, KEY_ESCAPE)
		_key(resumed, KEY_G)
		_key(resumed, KEY_6)  # Albatross -> Kiln Bay (+2 Volcanic Ore)
		_key(resumed, KEY_ESCAPE)
		for _la3 in 90:
			resumed.step_input(DT, {})
		_key(resumed, KEY_G)
		_key(resumed, KEY_R)
		_key(resumed, KEY_ESCAPE)
	for _mat_w in 1200:
		resumed.step_input(DT, {})
		if resumed.save.resources["volcanic_ore"] >= 3 and resumed.save.resources["caldera_silk"] >= 1 and resumed.save.resources["scrap"] >= 1:
			break
	# Wait out any passing open-sea squall wind-hold before Mast Lift & Bulk Buyer loading!
	for _sq_w in 2400:
		if not BaySkyHarbour.is_wind_held(resumed.clock):
			break
		resumed.step_input(DT, {})
	var scrip_pre_charter: int = resumed.save.scrip
	var inc_pre_charter: int = resumed.save.trade_income
	var expected_fee: int = 0 if int(resumed.save.fuel_drums) >= 1 else 10
	_key(resumed, KEY_K)
	# Sprint 08: Hoist yard materials up into Sovereign Dawn's finite onboard workshop stores until >=2 Ore & >=1 Scrap are aboard!
	for _hoist in 24:
		var sh_st_h: Dictionary = BaySkyHarbour.ensure_state(resumed.save)
		var onb_h: Dictionary = sh_st_h["onboard_stores"]
		if int(onb_h.get("volcanic_ore", 0)) >= 2 and int(onb_h.get("scrap", 0)) >= 1:
			break
		_key(resumed, KEY_0)
	var fit_pre_sky: int = resumed.save.resources["fittings"]
	var pl_pre_sky: int = resumed.save.resources["planks"]
	_key(resumed, KEY_2)  # Start finite Sky-Foundry Refit (2 Ore + 1 Scrap -> +4 Fittings + 3 Planks via Mast Lift)
	_key(resumed, KEY_4)  # Launch Factor Ilyana Bulk Buyer Barge contract (+65 gross, 1 Fuel Drum or 10s fee)
	_check(resumed.sky_harbour.charter_active, "Bulk Archipelago Charter launched aboard moored CSS Sovereign Dawn")
	_key(resumed, KEY_5)  # Board Moored 310 m CSS Sovereign Dawn Flight Deck!
	_check(resumed.mode == "foot" and resumed.pilot_walk.surface_kind == "carrier" and not resumed.sky_harbour_open,
		"Stepped aboard moored 310 m CSS Sovereign Dawn Flight Deck!")

	# Walk forward along the 310 m flight deck while Bulk Charter & Onboard Sky-Workshop run!
	var deck_start: Vector3 = resumed.pilot_walk.pos
	for _walk_d in 30:
		resumed.step_input(DT, {"walk": 1.0})
	_check(resumed.pilot_walk.pos.distance_to(deck_start) > 4.0 and resumed.pilot_walk.surface_kind == "carrier",
		"Walked freely along the moored 310 m CSS Sovereign Dawn flight deck")
	for _ch_w in 400:
		resumed.step_input(DT, {})
		if resumed.sky_harbour.charters_completed >= 1 and not bool(BaySkyHarbour.ensure_state(resumed.save)["workshop_job"].get("active", false)):
			break
	_check(resumed.sky_harbour.charters_completed >= 1 and resumed.save.scrip == scrip_pre_charter + 65 - expected_fee
		and resumed.save.trade_income == inc_pre_charter + 65 and resumed.save.scrip <= resumed.save.trade_income,
		"Bulk Sky Charter settled +65 trade-backed scrip (net +%d after %ds fee, scrip=%d/%d)" % [
			65 - expected_fee, expected_fee, resumed.save.scrip, resumed.save.trade_income])
	await _snap_world(resumed, "07-sovereign-dawn-moored-deck-walk.png",
		resumed.pilot_walk.pos + Vector3(10.0, 5.5, -14.0), FirstLightBay.CENTER + Vector3(0.0, 14.0, 42.0))

	# Ride Mooring Mast lift back down to First Light Wharf & collect all 7 Sky-Foundry crates from the Mast Ground Pad!
	_key(resumed, KEY_K)
	_key(resumed, KEY_5)
	_check(resumed.pilot_walk.surface_kind == "pontoon" and resumed.walkable_at(resumed.pilot_walk.pos),
		"Rode Mooring Mast lift safely back to walkable First Light Wharf ground")
	for _drain in 320:
		resumed.step_input(DT, {})
		if BaySkyHarbour.pad_crate_count(resumed.save) > 0:
			_key(resumed, KEY_K)
			_key(resumed, KEY_0)
			_key(resumed, KEY_ESCAPE)
		var sh_d: Dictionary = BaySkyHarbour.ensure_state(resumed.save)
		if (sh_d["lift_out_queue"] as Array).is_empty() and not bool((sh_d["lift_in_transit"] as Dictionary).get("active", false)) and BaySkyHarbour.pad_crate_count(resumed.save) == 0:
			break
	_check(resumed.save.resources["fittings"] == fit_pre_sky + 4 and resumed.save.resources["planks"] == pl_pre_sky + 3,
		"Moored Sky-Foundry Refit forged +4 Fittings + 3 Planks via Mast Cargo Lift & Ground Transfer Pad")

	# 12. Final Cold Save & Reload Verification across the ENTIRE Tier 5 Sky Harbour!
	var final_scrip: int = resumed.save.scrip
	var final_inc: int = resumed.save.trade_income
	var final_pieces: int = resumed.bay_builder.placed.size()
	var total_loop_time: float = resumed.clock - flight_t0
	var total_contacts: int = resumed.contacts
	_check(total_contacts == 0, "Zero shore contacts across entire Tier 2->5 flying loop & Outpost expedition (contacts=%d)" % total_contacts)
	resumed.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	resumed.free()
	await process_frame

	var final_bay = Bay.instantiate()
	final_bay.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(final_bay)
	final_bay.step_input(0.0, {})
	_check(final_bay.load_status == "ok" and final_bay.save.tier == "sky_harbour"
		and final_bay.bay._tier4_group.is_visible_in_tree()
		and final_bay.bay_builder.placed.size() == final_pieces
		and final_bay.bay_builder.count_with_tag("hangar") >= 1
		and final_bay.bay_builder.count_with_tag("market") >= 1
		and final_bay.bay_builder.count_with_tag("airship_mast") >= 1
		and "moth" in final_bay.save.owned_craft
		and final_bay.save.supply_routes.size() == 2
		and "outpost_reef_stack" in final_bay.save.claimed_outposts
		and final_bay.logistics.links.size() == 3
		and final_bay.sky_harbour.dock_state == "docked"
		and final_bay.sky_harbour._bridge_root.is_visible_in_tree()
		and final_bay.save.scrip == final_scrip and final_bay.save.trade_income == final_inc
		and final_bay.save.scrip <= final_bay.save.trade_income,
		"Final cold reload restored Tier 5 Sky Harbour, moored Sovereign Dawn, fleet, outpost cableway & trade-only balance")
	final_bay.free()
	if _failures == 0:
		print("PASS: sky harbour flying loop (tier2->5=%.1fs, contacts=%d, scrip=%d/%d, pieces=%d, ai_routes=2, outpost_rig=live, sovereign_dawn=moored, reload=ok)" % [
			total_loop_time, total_contacts, final_scrip, final_inc, final_pieces])
