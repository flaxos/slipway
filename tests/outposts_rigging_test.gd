extends SceneTree
## Sprint P9 verification suite (headless & native 1280x720 captures).
## Verifies claimable cliff-top & offshore Outposts (West Overlook cliff plateau, North Sea-Stack
## Silk Extractor, Thermal Vent Ore Derrick), Outpost Signal Mast placement, long-span inter-island
## aerial cableways (on foot, in Albatross, and in Harbour Skiff), real Caldera Silk & Volcanic Ore
## automated delivery in < 60 s, 0 idle lines, and cold save reload preservation.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p9-outposts-%d.json" % OS.get_process_id()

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

func _move_foot_to(pos: Vector3, floor_y: float, yaw := 0.0) -> void:
	scene.mode = "foot"
	scene.pilot_walk.travel_state = "ground"
	scene.pilot_walk.active = true
	scene.pilot_walk.visible = true
	scene.pilot_walk.grounded = true
	scene.pilot_walk.pos = pos
	scene.pilot_walk.floor_y = floor_y
	scene.pilot_walk.yaw = yaw
	scene.pilot_walk.position = pos
	step()

func _move_craft_to(pos: Vector3, yaw := 0.0, speed := 8.0, wet := false) -> void:
	scene.mode = "craft"
	scene.pilot_walk.active = false
	scene.pilot_walk.visible = false
	scene.sim.pos = pos
	scene.sim.yaw = yaw
	scene.sim.pitch = 0.0
	scene.sim.roll = 0.0
	scene.sim.speed = speed
	scene.sim.wet = wet
	scene.sim.on_deck = false
	step()

func _move_boat_to(pos: Vector3, yaw := 0.0) -> void:
	scene.mode = "boat"
	scene.pilot_walk.active = false
	scene.pilot_walk.visible = true
	scene.skiff.seated = true
	scene.skiff.pos = Vector3(pos.x, 0.35, pos.z)
	scene.skiff.yaw = yaw
	scene.skiff.speed = 0.0
	step()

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
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captures="):
			capture_dir = a.trim_prefix("--captures=")
		elif a.begins_with("--capture-dir="):
			capture_dir = a.trim_prefix("--capture-dir=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	await boot(true)
	scene.clock = 210.0  # Clear fair-weather golden daylight (outside 475..588s coastal rain squall)
	scene.save.capstan_charges = 12  # Powered winch capstan for full-speed aerial hauling

	check(scene.outposts != null, "BayOutposts manager mounted")
	check(scene.save.claimed_outposts.is_empty(), "Fresh save starts with 0 claimed outposts")

	# Stock construction materials earned from bay salvage/wharf & unlock outpost mast + cliff lift blueprints
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "outpost_beacon", "warehouse_depot", "market_hall", "hangar_slip"])
	scene.save.resources["driftwood"] = 22
	scene.save.resources["scrap"] = 20
	scene.save.resources["brass"] = 12
	scene.save.resources["planks"] = 20
	scene.save.resources["rope"] = 14
	scene.save.resources["fittings"] = 12
	scene.save.cable_spools = 8

	# Build Workbench, Covered Pier, Cliff Cargo Lift (at Lookout), and Warehouse Depot at First Light
	var wb_pos := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0)
	var wh_pos := FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.DECK_Y, 8.0)
	var lift_pos := FirstLightBay.CENTER + Vector3(12.0, FirstLightBay.LOOKOUT_Y, 89.0)
	check(not scene.bay_builder.place_piece("workbench_shed", wb_pos, 0.0, false, scene.save).is_empty(), "Placed Shipwright Workbench")
	check(not scene.bay_builder.place_piece("covered_pier", FirstLightBay.CENTER + Vector3(-12.0, FirstLightBay.DECK_Y, 14.0), 0.0, false, scene.save).is_empty(), "Placed Covered Pier")
	check(not scene.bay_builder.place_piece("warehouse_depot", wh_pos, 0.0, false, scene.save).is_empty(), "Placed Warehouse Depot")
	check(not scene.bay_builder.place_piece("cliff_cargo_lift", lift_pos, 0.0, false, scene.save).is_empty(), "Placed Cliff Cargo Lift")
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)

	# 1) Claim Outpost #1 (West Overlook Cliff Plateau) on foot + build #20 Outpost Signal Mast
	var w_site := FirstLightBay.CENTER + Vector3(-62.0, 24.0, 82.0)
	_move_foot_to(w_site + Vector3(2.2, 0.0, 2.0), 24.0, 0.7)
	check(not scene.outposts.nearest_unclaimed(scene.pilot_walk.pos, 10.5).is_empty(), "West Overlook Outpost detected on foot")
	var pre_planks := int(scene.save.resources["planks"])
	tap(KEY_F)
	check("outpost_west_cliff" in scene.save.claimed_outposts, "Claimed West Overlook Outpost on foot with [F]")
	check(int(scene.save.resources["planks"]) == pre_planks - 2, "Outpost claim spent 2 planks")

	# Place #20 outpost_beacon using Build Mode via unlocked bp_smuggler_mast
	var mast_rec: Dictionary = scene.bay_builder.place_piece("outpost_beacon", w_site + Vector3(4.5, 0.0, -3.5), 0.0, false, scene.save)
	check(not mast_rec.is_empty(), "Built #20 Outpost Signal Mast on West Overlook plateau")
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)

	# String cliff outpost -> Outpost Signal Mast -> Cliff Cargo Lift -> Warehouse Depot
	tap(KEY_R)  # anchors West Overlook Outpost
	check(not scene.rig_anchor_id.is_empty(), "Anchored cableway at West Overlook Outpost")
	_move_foot_to(w_site + Vector3(4.5, 0.0, -3.5), 24.0)
	tap(KEY_R)  # links outpost -> beacon mast
	check(scene.logistics.links.size() == 1, "Linked outpost -> signal mast (link #1)")

	tap(KEY_R)  # re-anchor at beacon mast
	_move_foot_to(lift_pos, FirstLightBay.LOOKOUT_Y)
	tap(KEY_R)  # long cliff-to-cliff span (~101 m) -> Cliff Cargo Lift
	check(scene.logistics.links.size() == 2, "Linked plateau signal mast -> Cliff Cargo Lift (link #2)")

	tap(KEY_R)  # re-anchor at Cliff Cargo Lift
	_move_foot_to(wh_pos, FirstLightBay.DECK_Y)
	tap(KEY_R)  # link Cliff Cargo Lift -> Warehouse Depot (activates chain!)
	check(scene.logistics.links.size() == 3, "Completed cliff outpost chain into Warehouse Depot")
	_frame_cam(w_site + Vector3(12.0, 2.0, -10.0), w_site + Vector3(-22.0, 14.0, -28.0))
	await capture("p9-01-cliff-outpost-rigging")

	# 2) Claim Outpost #2 (North Sea-Stack Silk Extractor) from Albatross seaplane & string aerial span > 145 m!
	var stack_pos := FirstLightBay.CENTER + Vector3(-114.0, 12.0, -76.0)
	_move_craft_to(stack_pos + Vector3(8.0, 4.0, 12.0), -0.6, 12.0, false)
	check(not scene.outposts.nearest_unclaimed(scene.sim.pos, 46.0).is_empty(), "Sea-stack outpost detected from Albatross")
	tap(KEY_F)
	check("outpost_reef_stack" in scene.save.claimed_outposts, "Claimed North Sea-Stack Outpost from Albatross")
	tap(KEY_R)  # anchors aerial cable at Sea-Stack Outpost in flight
	check(scene.rig_anchor_id == "outpost:outpost_reef_stack", "Anchored cable to Sea-Stack Outpost in Albatross")
	_move_craft_to(wh_pos + Vector3(0.0, 8.0, -10.0), 0.2, 12.0, false)
	tap(KEY_R)  # finishes ~153 m over-water aerial cableway right to Warehouse Depot!
	check(scene.logistics.links.size() == 4, "Completed long-span Sea-Stack -> Warehouse aerial line (link #4)")
	var span_stack := stack_pos.distance_to(wh_pos)
	check(span_stack > 145.0, "Sea-Stack aerial span exceeds 145 m grounded limit (%.1f m)" % span_stack)
	_frame_cam(stack_pos + Vector3(28.0, -2.0, 22.0), stack_pos + Vector3(-26.0, 16.0, -24.0))
	await capture("p9-02-sea-stack-aerial-line")

	# 3) Claim Outpost #3 (Thermal Vent Ore Derrick) from Harbour Skiff & link to Covered Pier / Warehouse!
	var vent_pos := FirstLightBay.CENTER + Vector3(132.0, 11.0, -148.0)
	_move_boat_to(vent_pos + Vector3(-10.0, 0.0, 12.0), 0.7)
	check(not scene.outposts.nearest_unclaimed(scene.skiff.pos, 32.0).is_empty(), "Thermal Vent outpost detected from Skiff")
	tap(KEY_F)
	check("outpost_thermal_vent" in scene.save.claimed_outposts, "Claimed Thermal Vent Ore Derrick from Skiff")
	tap(KEY_R)
	check(scene.rig_anchor_id == "outpost:outpost_thermal_vent", "Anchored cable at Thermal Vent in Skiff")
	_move_boat_to(wh_pos + Vector3(4.0, 0.0, -14.0), PI)
	tap(KEY_R)  # ~196 m volcanic vent -> Warehouse cableway!
	check(scene.logistics.links.size() == 5, "Completed long-span Thermal Vent -> Warehouse cableway (link #5)")
	_frame_cam(vent_pos + Vector3(-22.0, 1.0, 18.0), vent_pos + Vector3(28.0, 15.0, -26.0))
	await capture("p9-03-thermal-vent-cableway")

	# 4) Verify all 5 links are ACTIVE (0 idle) and actually haul Caldera Silk & Volcanic Ore in < 60 s!
	var sum0: Dictionary = scene.logistics.hud_summary()
	check(int(sum0["active"]) == 5 and int(sum0["idle"]) == 0, "All 5 cliff & inter-island links active with 0 idle")

	var silk0 := int(scene.save.resources["caldera_silk"])
	var ore0 := int(scene.save.resources["volcanic_ore"])
	var scrap0 := int(scene.save.resources["scrap"])
	var elapsed := 0.0
	for _i in 1500:  # 25.0 s < 60 s
		scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {}})
		elapsed += DT
	var silk_gain := int(scene.save.resources["caldera_silk"]) - silk0
	var ore_gain := int(scene.save.resources["volcanic_ore"]) - ore0
	var scrap_gain := int(scene.save.resources["scrap"]) - scrap0
	check(silk_gain >= 1, "Sea-Stack aerial line hauled Caldera Silk (+%d)" % silk_gain)
	check(ore_gain >= 2, "Thermal Vent aerial line hauled Volcanic Ore (+%d)" % ore_gain)
	check(scrap_gain >= 1, "West Overlook cliff cableway hauled Scrap (+%d)" % scrap_gain)

	scene.clock = 640.0  # Dusk glow for overview shot
	_frame_cam(FirstLightBay.CENTER + Vector3(0.0, 10.0, 0.0), FirstLightBay.CENTER + Vector3(-28.0, 56.0, -142.0))
	await capture("p9-04-inter-island-network-dusk")

	# 5) Cold save & reload verification in fresh Bay scene
	scene._save_now()
	scene.queue_free()
	await process_frame

	await boot(false)
	check(scene.load_status == "ok", "Cold P9 save reloaded cleanly")
	check(scene.save.claimed_outposts.size() == 3, "Cold reload preserved 3 claimed outposts")
	check(scene.logistics.links.size() == 5, "Cold reload preserved 5 inter-island & cliff cableway links")
	var sum2: Dictionary = scene.logistics.hud_summary()
	check(int(sum2["active"]) == 5 and int(sum2["idle"]) == 0, "Reloaded network still has 5 active / 0 idle lines")
	scene.queue_free()

	if failures == 0:
		print("PASS: outposts_rigging_test (3 claimed outposts, >150m aerial spans, +Silk=%d +Ore=%d +Scrap=%d in %.1fs, cold reload=5 active/0 idle)" % [silk_gain, ore_gain, scrap_gain, elapsed])
		quit(0)
	else:
		push_error("FAIL: outposts_rigging_test had %d failures" % failures)
		quit(1)
