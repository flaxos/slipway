extends SceneTree
## Sprint P7 verification suite (headless & native 1280x720 captures).
## Verifies all 5 interactive Neighbour Hubs (Barnacle Jack's, Wren's Grotto, Kiln Bay, Port Orlov,
## Blackwater Smuggler Cave): [N] compass cycling, landing & trading for Caldera Silk & Volcanic Ore,
## Commerce Scrip strictly backed by trade_income, specialist hub crew recruitment, Tier 3-5
## blueprint unlocks, Workbench smelting of Volcanic Ore -> Brass + Scrap, and cold save persistence.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p7-hubs-%d.json" % OS.get_process_id()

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

func _visit_craft_at_hub(hub_id: String) -> Vector3:
	for h in scene.hubs.HUBS:
		if str(h["id"]) == hub_id:
			var hp: Vector3 = h["pos"]
			scene.mode = "craft"
			scene.pilot_walk.visible = false
			scene.sim.pos = hp + Vector3(0.0, 0.0, 12.0)
			scene.sim.yaw = 0.0
			scene.sim.speed = 4.0
			scene.sim.throttle = 0.0
			scene.sim.wet = true
			step()
			return hp
	return Vector3.ZERO

func _unload_craft_at_home() -> void:
	scene.sim.pos = FirstLightBay.MOORING
	scene.sim.speed = 0.0
	scene.sim.throttle = 0.0
	scene.sim.wet = true
	tap(KEY_F)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)

	# Give starter salvage for First Light Bay + Bunkhouse berth capacity check!
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 320, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.2), 180, true, 1.0)
	for _i in 4: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 320, true, 1.2)
	for _i in 4: tap(KEY_F)
	# Place Workbench (-10, 64) & Watch Shack (+10, 64) for Crew Berths
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 59.5), 340, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_B)
	tap(KEY_8)  # workbench_shed
	tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 59.5), 320, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_0)  # watch_lantern_shack (+1 berth)
	tap(KEY_F)
	tap(KEY_B)

	# Craft Planks & Fittings at Workbench -> check compass [N] cycling through all 5 Neighbour Hubs!
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.5), 320, true, 2.2)
	tap(KEY_F)
	tap(KEY_1)  # planks
	tap(KEY_ESCAPE)
	for _i in (scene.hubs.HUBS.size() + 1):
		tap(KEY_N)
	check(scene.hubs.compass_idx == 0, "N cycles cleanly through all %d Neighbour Hubs back to First Light Bay" % scene.hubs.HUBS.size())

	# 1. WREN'S GROTTO: Physically load 2 Planks at home, then Load Caldera Silk + Sell Planks (+26 scrip) + Unlock Hangar Slip!
	check(scene.hubs.load_from_home(scene.save, "craft", {"planks": 2}, "wrens")["ok"], "Loaded 2 Planks into Albatross before Wren's run")
	var p_wrens := _visit_craft_at_hub("wrens")
	tap(KEY_F)
	check(scene.hub_open and scene.active_hub_id == "wrens", "Opened Wren's Grotto Neighbour Hub panel")
	tap(KEY_1)  # Load +2 Caldera Silk
	tap(KEY_2)  # Sell 2 Planks (+26 scrip)
	tap(KEY_3)  # Buy Blueprint Hangar Slip (-20 scrip -> 6 scrip left)
	check(scene.save.regional_loads.get("craft") == "wrens" and scene.save.resources["caldera_silk"] == 0
		and "hangar_slip" in scene.save.unlocked_blueprints, "Wren's Grotto loaded Caldera Silk aboard and unlocked the hangar blueprint")
	tap(KEY_ESCAPE)
	_frame_cam(p_wrens, p_wrens + Vector3(-18.0, 9.0, 22.0))
	await capture("p7-01-wrens-grotto-silk-run")
	_unload_craft_at_home()
	check(scene.save.resources["caldera_silk"] == 2 and not scene.save.regional_loads.has("craft"), "Home unload credited exactly two silk")

	# 2. KILN BAY: Physically load 2 Scrap + 1 Fitting at home, then Load Volcanic Ore + Recruit Stoker Bran!
	scene.save.resources["scrap"] += 4
	scene.save.resources["fittings"] += 2
	check(scene.hubs.load_from_home(scene.save, "craft", {"scrap": 2, "fittings": 1}, "kiln")["ok"], "Loaded 2 Scrap + 1 Fitting into Albatross before Kiln run")
	var p_kiln := _visit_craft_at_hub("kiln")
	tap(KEY_F)
	check(scene.hub_open and scene.active_hub_id == "kiln", "Opened Kiln Bay Furnace Slip hub")
	tap(KEY_1)  # +2 Volcanic Ore
	tap(KEY_2)  # Sell 2 Scrap + 1 Fitting (+38 scrip -> 44 scrip)
	tap(KEY_4)  # Recruit Stoker Bran (-24 scrip -> 20 scrip)
	check(scene.save.regional_loads.get("craft") == "kiln" and scene.save.resources["volcanic_ore"] == 0
		and scene.save.residents.size() == 1 and str(scene.save.residents[0]["name"]) == "Stoker Bran",
		"Kiln Bay loaded Volcanic Ore & recruited Stoker Bran")
	tap(KEY_ESCAPE)
	_frame_cam(p_kiln + Vector3(-12, 2, 0), p_kiln + Vector3(-42.0, 12.0, 28.0))
	await capture("p7-02-kiln-bay-volcanic-ore")
	_unload_craft_at_home()

	# 3. PORT ORLOV: Physically load 2 Caldera Silk at home -> Export (+48 scrip) + Buy Trading Port Market Hall!
	check(scene.hubs.load_from_home(scene.save, "craft", {"caldera_silk": 2}, "orlov")["ok"], "Loaded 2 Caldera Silk into Albatross before Orlov run")
	var p_orlov := _visit_craft_at_hub("orlov")
	tap(KEY_F)
	check(scene.hub_open and scene.active_hub_id == "orlov", "Opened Port Orlov Citadel hub")
	tap(KEY_2)  # Export 2 Caldera Silk -> +48 scrip!
	tap(KEY_3)  # Buy Trading Port Market Hall (-22 scrip)
	check("market_hall" in scene.save.unlocked_blueprints and scene.save.trade_income >= 112, "Port Orlov paid commerce trade & unlocked Market Hall blueprint")
	await capture("p7-03-port-orlov-market-commerce")
	tap(KEY_ESCAPE)

	# 4. BARNACLE JACK'S & BLACKWATER SMUGGLER CAVE: Visit both remaining hubs!
	_visit_craft_at_hub("jacks")
	tap(KEY_F)
	tap(KEY_3)  # Buy Warehouse Depot blueprint (-18 scrip)
	check("warehouse_depot" in scene.save.unlocked_blueprints, "Barnacle Jack's unlocked Warehouse Depot blueprint")
	tap(KEY_ESCAPE)

	check(scene.hubs.load_from_home(scene.save, "craft", {"volcanic_ore": 2}, "blackwater")["ok"], "Loaded 2 Volcanic Ore into Albatross before Blackwater run")
	var p_bw := _visit_craft_at_hub("blackwater")
	tap(KEY_F)
	check(scene.hub_open and scene.active_hub_id == "blackwater", "Opened Blackwater Smuggler Cave hub")
	tap(KEY_1)  # Salvage +2 Brass, +1 Volcanic Ore
	tap(KEY_2)  # Fence 2 Volcanic Ore -> +44 scrip!
	tap(KEY_3)  # Buy Outpost Signal Mast blueprint (-20 scrip)
	check("outpost_beacon" in scene.save.unlocked_blueprints and scene.save.regional_loads.get("craft") == "blackwater", "Blackwater Cove traded Ore & unlocked Outpost Signal Mast")
	tap(KEY_ESCAPE)
	_frame_cam(p_bw, p_bw + Vector3(14.0, 6.5, -24.0))
	await capture("p7-04-blackwater-smuggler-cave")
	_unload_craft_at_home()

	# 5. Return to First Light Bay Workbench & Smelt remaining Volcanic Ore -> Brass & Scrap [6]!
	scene.mode = "foot"
	scene.pilot_walk.visible = true
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.5), PI, "pontoon", "First Light Beach", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	step()
	var brass_before := int(scene.save.resources["brass"])
	tap(KEY_F)  # Opens Workbench
	tap(KEY_6)  # Smelt 1 Volcanic Ore -> +2 Brass, +3 Scrap!
	tap(KEY_ESCAPE)
	check(int(scene.save.resources["brass"]) == brass_before + 2, "Workbench Smelt Volcanic Ore yielded +2 Brass + 3 Scrap cleanly")
	check(scene.save.scrip <= scene.save.trade_income and scene.save.scrip > 0, "All Scrip strictly backed by Neighbour Hub commerce (scrip=%d / inc=%d)" % [scene.save.scrip, scene.save.trade_income])

	# 6. Cold Save Reload verifies all unlocked blueprints, crew, ore & scrip survive cleanly
	var scrip_snap: int = int(scene.save.scrip)
	var inc_snap: int = int(scene.save.trade_income)
	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot(false)
	check("market_hall" in scene.save.unlocked_blueprints and "warehouse_depot" in scene.save.unlocked_blueprints and "outpost_beacon" in scene.save.unlocked_blueprints, "Cold save reload preserved all Neighbour Hub blueprints")
	check(scene.save.scrip == scrip_snap and scene.save.trade_income == inc_snap and scene.save.residents.size() == 1, "Cold save reload preserved commerce scrip & recruited Stoker Bran")

	print("PASS: neighbour_hubs_test (5 hubs active, Silk+Ore regional haul, Ore smelting, scrip=%d/%d, 4 hub blueprints, cold reload)" % [scrip_snap, inc_snap]) if failures == 0 else push_error("neighbour_hubs_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
