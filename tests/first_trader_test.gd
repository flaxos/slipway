extends SceneTree
## Civilian replay from the actual new-game spawn. Uses the gameplay input dispatcher,
## build cursor and real save file. Run with a fresh XDG_DATA_HOME through play.sh.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 0.05

var _capture_dir := ""
var _failures := 0
var _working_harbour := false
var _trade_journey := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg == "--working-harbour":
			_working_harbour = true
		elif arg == "--trade-journey":
			_working_harbour = true
			_trade_journey = true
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
	scene._unhandled_input(aim)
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
	scene.cam.global_position = FirstLightBay.CENTER + eye
	scene.cam.look_at(FirstLightBay.CENTER + target)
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
	_check("W/S Motor" in scene.cockpit_hud.control_hint.text and "N Port" in scene.cockpit_hud.control_hint.text,
		"Skiff footer shows motor and navigation controls")
	_key(scene, KEY_N)
	_check("Barnacle Jack" in scene._active_compass_target()["name"], "N charts the nearest trading port")
	var start: float = scene.clock
	# Leave to the west of the T-head, then cross the shoals to Jack's pier.
	_motor_to(scene, c + Vector3(-12, 0, -13))
	_motor_to(scene, Vector3(-13, 0, 29))
	_check("Trade at Barnacle Jack" in scene.cockpit_hud._last_pill_sig, "Dockside HUD offers the trade interaction")
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "jacks", "F opens Barnacle Jack's dockside board from the skiff")
	if not scene.hub_open:
		scene.free()
		return
	var timber: int = scene.save.resources["driftwood"]
	var rope: int = scene.save.resources["rope"]
	_key(scene, KEY_1)
	_check(scene.save.regional_loads == {"skiff": "jacks"} and scene.save.resources["rope"] == rope - 1
		and scene.save.resources["driftwood"] == timber, "One rope pays for four timber in the skiff locker, outside the bay stockpile")
	_key(scene, KEY_1)
	_check(scene.save.resources["rope"] == rope - 1 and "locker full" in scene.flash_text,
		"A second press cannot lose rope or double-load a full locker")
	var payout: int = scene.hubs.trade_payout("jacks", scene.clock)["payout"]
	_key(scene, KEY_2)
	_check(scene.save.resources["fittings"] == 1 and scene.save.scrip == 11 + payout and scene.save.trade_income == 66 + payout,
		"Jack paid the posted price for exactly one brass fitting")
	_key(scene, KEY_3)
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
	payload["bay"].erase("regional_loads")
	_check(validator.restore(payload) and validator.regional_loads.is_empty(), "Legacy v1 saves open with empty regional lockers")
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
	await _snap(returned, "first-light-loaded-skiff.png", Vector3(-12, 5, 22), Vector3(-1, 1, 14))
	var stock_before: int = returned.save.resources["driftwood"]
	var delivered_before: int = returned.logistics.delivered_total
	_key(returned, KEY_F)
	_check(returned.save.regional_loads.is_empty() and not returned.skiff._cargo_crate_vis.visible
		and returned.save.resources["driftwood"] == stock_before + 4 + returned.logistics.delivered_total - delivered_before,
		"F unloads exactly four timber into home stock and clears the visible crate")
	_check("First Light stockpile received 4 Driftwood" in returned.cockpit_hud.cue.text, "Home HUD reports the actual delivered timber")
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
	if not _capture_dir.is_empty():
		# Wait in place for dawn to show the warehouse's seaward face.
		for tick in 1600:
			returned.step_input(DT, {})
	await _snap(returned, "first-light-warehouse.png", Vector3(16, 7, 59), Vector3(7, 2.4, 69))
	returned.free()
	if _failures == 0:
		print("PASS: trade journey (Jack's round trip %.2fs, 1 Rope for 4 Driftwood, fitting sold for %d, 18-scrip plans, scrip=%d/%d, warehouse built, loaded skiff reload)" % [trip_time, payout, balance, 66 + payout])
