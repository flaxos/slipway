extends SceneTree
## Sprint P5 verification suite (headless & native 1280x720 captures).
## Verifies Visitors & Residents (Tiers 1-2): Tier 0 -> Tier 1 Fishing Slip (relights wharf & moors
## fishing dory), scripted Visiting Seaplane arriving < 15 min on Fuel Dock, strict Trade-only Scrip
## (zero non-trade scrip), Blueprint purchase -> Tavern & Crew Bunkhouse, Resident Crew hiring &
## bustling dock avatars, Tier 2 Seaplane Wharf promotion visuals, and cold save persistence.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p5-visitors-%d.json" % OS.get_process_id()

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
	var t0: float = scene.clock
	check(scene.save.tier == "derelict_cove" and scene.save.scrip == 0 and scene.save.trade_income == 0, "Fresh save starts Tier 0 Derelict Cove with 0 scrip")

	# 1. Salvage beach piles (driftwood, scrap, rope, brass) & build Workbench + Fuel Pump Dock
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 320, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.2), 180, true, 1.0)
	for _i in 4: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(-27.0, FirstLightBay.BEACH_Y, 63.5), 320, true, 1.5)
	for _i in 4: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(-17.5, FirstLightBay.BEACH_Y, 72.0), 240, true, 1.5)
	steer_walk(FirstLightBay.CENTER + Vector3(-25.5, FirstLightBay.BEACH_Y, 77.5), 260, true, 1.5)
	for _i in 4: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 420, true, 1.5)
	for _i in 4: tap(KEY_F)
	check(int(scene.save.resources["driftwood"]) >= 20 and int(scene.save.resources["scrap"]) >= 16 and int(scene.save.resources["brass"]) >= 2, "Salvaged ample materials across beach piles")

	# Build Workbench (-10, 64) & Fuel Pump Dock (+10, 64) -> triggers Tier 1 Fishing Slip!
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 59.5), 340, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_B)
	tap(KEY_8)  # workbench_shed
	tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 59.5), 320, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_9)  # fuel_pump_dock
	tap(KEY_F)
	tap(KEY_B)
	check(scene.save.tier == "fishing_slip" and scene.bay._tier1_group.visible, "Tier 1 Fishing Slip unlocked & visibly relit wharf + moored dory")

	# Craft Planks, Rope, Brass Fittings at Workbench before trading!
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.5), 320, true, 2.2)
	tap(KEY_F)
	check(scene.workbench_open, "Opened Shipwright Workbench")
	for k in [KEY_1, KEY_1, KEY_1, KEY_2, KEY_3]:
		tap(k)
	tap(KEY_ESCAPE)

	# Verify strictly ZERO scrip before first trade + blueprint lock prevents Tavern before purchase
	check(scene.save.scrip == 0 and scene.save.trade_income == 0, "Strictly 0 scrip prior to visitor trade")
	var tavern_kp: Resource = KitCatalog.get_piece("tavern_hall")
	var chk_lock: Dictionary = scene.bay_builder.can_place(tavern_kp, FirstLightBay.CENTER + Vector3(10, FirstLightBay.BEACH_Y, 76), false, scene.save.resources, scene.save.unlocked_blueprints)
	check(not bool(chk_lock["ok"]), "Slipway Tavern blueprint stays locked until purchased from visitor")

	# 2. Step onto Wharf & watch Visiting Seaplane approach & splashdown (< 15 min loop metric!)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 56.5), 260, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 20.0), 460, true, 1.0)
	for _i in 240:
		step()  # 4s scenic approach over cove!
	check(scene.visitors.visitor_state == "approaching" or scene.visitors.visitor_state == "docked", "Visiting Seaplane spawned on Fuel Dock beacon")
	_frame_cam(scene.visitors.visitor_pos, FirstLightBay.CENTER + Vector3(16.0, 9.0, 12.0))
	await capture("p5-01-tier1-fishing-slip-arrival")

	for _i in 360:
		if scene.visitors.visitor_state == "docked":
			break
		step()
	var arrival_elapsed: float = scene.clock - t0
	check(scene.visitors.visitor_state == "docked" and arrival_elapsed < 900.0, "PROOF: Visiting Seaplane docked well under 15 min (%.1fs)" % arrival_elapsed)

	# 3. Open Visitor Trade & Crew Board [T] -> Trade goods for scrip -> Unlock Tavern & Bunkhouse Blueprint -> Hire Maren!
	tap(KEY_T)
	check(scene.visitor_open, "T opens Visitor Trade & Crew Board")
	tap(KEY_1)  # Sell 2 Milled Planks -> +22 scrip
	tap(KEY_2)  # Sell 1 Rope + 1 Fitting -> +28 scrip
	check(scene.save.scrip == 50 and scene.save.trade_income == 50, "Visitor trades awarded 50 scrip strictly matching trade_income")
	await capture("p5-02-visitor-trade-board-docked")
	tap(KEY_4)  # Buy Tavern & Bunkhouse Blueprint (15 scrip -> 35 scrip)
	check("tavern_hall" in scene.save.unlocked_blueprints and "crew_bunkhouse" in scene.save.unlocked_blueprints, "Unlocked Slipway Lantern Tavern & Crew Bunkhouse blueprints")
	tap(KEY_5)  # Recruit Maren (20 scrip -> 15 scrip)
	check(scene.save.residents.size() == 1 and str(scene.save.residents[0]["name"]) == "Maren", "Recruited resident crew Maren onto First Light Wharf")
	tap(KEY_ESCAPE)

	# 4. Walk to Beach & Build Crew Bunkhouse + Slipway Lantern Tavern -> Tier 2 Seaplane Wharf!
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 56.5), 520, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 300, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_B)
	tap(KEY_TAB)  # Page 2 -> 10:winch, 11:pier, 12:lift, 13:tavern_hall, 14:crew_bunkhouse
	tap(KEY_5)    # crew_bunkhouse
	tap(KEY_F)
	check(scene.bay_builder.count_with_tag("bunkhouse") == 1, "Built Harbour Crew Bunkhouse (+2 berths)")

	steer_walk(FirstLightBay.CENTER + Vector3(16.0, FirstLightBay.BEACH_Y, 74.0), 320, true, 1.0)
	scene.pilot_walk.yaw = PI
	tap(KEY_4)    # tavern_hall
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("tavern") == 1, "Built Slipway Lantern Tavern")
	check(scene.save.tier == "seaplane_wharf" and scene.bay._tier2_group.visible, "Tier 2 Seaplane Wharf promoted & visibly illuminated channel buoys + wharf pennant!")

	# Sell 1 more salvage batch & hire 2nd resident Tomas!
	tap(KEY_T)
	tap(KEY_3)  # Sell 2 Scrap + 1 Brass -> +24 scrip (39 scrip)
	tap(KEY_5)  # Recruit Tomas (-20 scrip -> 19 scrip)
	tap(KEY_ESCAPE)
	check(scene.save.residents.size() == 2 and scene.visitors._crew_nodes.size() == 2, "Hired 2 active resident crew avatars walking harbour docks")

	for _i in 60:
		step()
	_frame_cam(FirstLightBay.CENTER + Vector3(2.0, 2.2, 54.0), FirstLightBay.CENTER + Vector3(-22.0, 12.0, 12.0))
	await capture("p5-03-tier2-seaplane-wharf-tavern")

	# 5. Cold Save Reload Persistence Verification
	var snap_scrip: int = scene.save.scrip
	var snap_inc: int = scene.save.trade_income
	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot(false)
	check(scene.save.tier == "seaplane_wharf" and scene.bay._tier2_group.visible, "Cold save reload restored Tier 2 Seaplane Wharf visuals & progression")
	check(scene.save.scrip == snap_scrip and scene.save.trade_income == snap_inc and scene.save.residents.size() == 2, "Cold save reload preserved trade scrip (%d/%d) and 2 residents" % [snap_scrip, snap_inc])
	_frame_cam(FirstLightBay.CENTER + Vector3(0.0, 2.0, 32.0), FirstLightBay.CENTER + Vector3(20.0, 11.0, 4.0))
	await capture("p5-04-cold-reload-thriving-harbour")

	print("PASS: visitors_residents_test (Tier 0->1->2 visible upgrades, visitor dock=%.1fs < 15m, trade-only scrip=%d/%d, bp unlock, 2 residents, cold reload)" % [
		arrival_elapsed, snap_scrip, snap_inc,
	]) if failures == 0 else push_error("visitors_residents_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
