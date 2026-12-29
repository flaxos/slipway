extends SceneTree
## Sprint P4 verification suite (headless & native 1280x720 captures).
## Verifies Rigging as Logistics: idle-line warning -> multi-hop catenary cableway linking with
## Cable Spools (Salvage Nodes <-> Pylon <-> Crane <-> Cliff Hoist <-> Shipwright Workbench),
## automated cargo delivery within < 60 s, Salvage -> Automated Haul -> Build loop, cold save
## reload preservation, and unlink / deconstruct spool refunds.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p4-rigging-%d.json" % OS.get_process_id()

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

func _ep_pos(kit_id: String, id_prefix := "") -> Vector3:
	for eid in scene.logistics.endpoints:
		var ep: Dictionary = scene.logistics.endpoints[eid]
		if not kit_id.is_empty() and str(ep["kit_id"]) == kit_id:
			return ep["pos"]
		if not id_prefix.is_empty() and str(eid).begins_with(id_prefix):
			return ep["pos"]
	return Vector3.ZERO

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)

	# 1. Collect Beach Driftwood & Scrap (+brass at west scrap pile) for Workbench + Spools + Relays
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 320, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.2), 180, true, 1.0)
	for _i in 4:
		tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 320, true, 1.2)
	for _i in 2:
		tap(KEY_F)  # Leave 2 finite charges in bay_sc_east so the cableway has genuine scrap left to haul!
	steer_walk(FirstLightBay.CENTER + Vector3(-25.5, FirstLightBay.BEACH_Y, 77.5), 420, true, 1.5)
	for _i in 3:
		tap(KEY_F)  # Leave 1 finite charge in bay_dw_west so the west driftwood cableway has real timber to haul!
	check(int(scene.save.resources["driftwood"]) >= 16 and int(scene.save.resources["scrap"]) >= 8 and int(scene.save.resources["brass"]) >= 2, "Harvested beach driftwood, scrap & brass salvage (leaving finite stock for cableways)")

	# 2. Build Workbench Shed, Rigging Pylon, Wharf Crane, and crafted Timber Cliff Hoist (P4 #13)
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 59.5), 360, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_B)
	tap(KEY_8)  # workbench_shed
	tap(KEY_F)
	check(scene.bay_builder.count_with_tag("workbench") == 1, "Placed Shipwright Workbench")

	# Place Pylon west on beach (-20, 66.8) & Wharf Crane on Wharf side
	steer_walk(FirstLightBay.CENTER + Vector3(-20.0, FirstLightBay.BEACH_Y, 62.0), 260, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_6)  # pylon_post
	tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 56.5), 560, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0), 560, true, 0.8)
	scene.pilot_walk.yaw = -PI * 0.5
	tap(KEY_7)  # crane_davit on Wharf side
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("crane") == 1 and scene.bay_builder.count_with_tag("rig_node") >= 2, "Built Rigging Pylon & Wharf Slewing Crane")

	# Walk to Workbench -> Craft Planks, Rope, Brass Fittings & 6 Cable Spools!
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 56.5), 560, true, 0.8)
	steer_walk(_ep_pos("workbench_shed"), 360, true, 2.2)
	tap(KEY_F)
	check(scene.workbench_open, "Opened Shipwright Workbench")
	for k in [KEY_1, KEY_2, KEY_2, KEY_3, KEY_4, KEY_4, KEY_4]:
		tap(k)
	check(int(scene.save.cable_spools) >= 6, "Wound 6+ Haul Cable Spools at Workbench (got %d)" % int(scene.save.cable_spools))
	tap(KEY_ESCAPE)

	# Build crafted Timber Cliff Hoist on Beach East toward Lookout
	steer_walk(FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 59.5), 320, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_B)
	tap(KEY_TAB)  # Page 2 -> 10: brass_slip_winch, 11: covered_pier, 12: cliff_cargo_lift
	tap(KEY_3)    # cliff_cargo_lift
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("lift") == 1, "Built Timber Cliff Hoist")

	# 3. Test IDLE LINE warning: connect Pylon <-> Wharf Crane with NO Salvage Source or Workbench yet!
	steer_walk(_ep_pos("pylon_post"), 360, true, 2.2)
	tap(KEY_2)  # Equip [2] Hook
	tap(KEY_R)  # Anchor at Pylon
	check(not scene.rig_anchor_id.is_empty(), "Anchored cable at Rigging Winch Pylon")

	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 56.5), 560, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0), 560, true, 1.2)
	tap(KEY_F)  # With Hook equipped, F links to Wharf Crane!
	var sum_idle: Dictionary = scene.logistics.hud_summary()
	check(int(sum_idle["total"]) == 1 and int(sum_idle["idle"]) == 1 and int(sum_idle["active"]) == 0, "Stub Pylon <-> Crane flagged as IDLE LINE")
	check(scene.cockpit_hud.logistics_badge.text.contains("IDLE LINE"), "HUD surfaced explicit IDLE LINE warning")

	# Start anchoring Wharf Crane -> walk partway to show live preview rope in idle warning shot
	tap(KEY_R)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 34.0), 220, true, 1.0)
	step()
	_frame_cam(FirstLightBay.CENTER + Vector3(-6.0, 3.0, 36.0), FirstLightBay.CENTER + Vector3(14.0, 9.5, 52.0))
	await capture("p4-01-idle-warning-preview")
	tap(KEY_ESCAPE)  # cancel preview anchor cleanly

	# 4. Complete full ground-to-dock multi-hop circuit -> ZERO IDLE LINES!
	# Link West Driftwood Bollard <-> Pylon <-> Workbench <-> Cliff Hoist <-> East Scrap Bollard!
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 56.5), 240, true, 0.8)
	steer_walk(_ep_pos("", "node:bay_dw_west"), 380, true, 2.2)
	tap(KEY_R)  # West Driftwood Bollard
	steer_walk(_ep_pos("pylon_post"), 260, true, 2.2)
	tap(KEY_R)  # -> Pylon
	tap(KEY_R)  # Anchor Pylon
	steer_walk(_ep_pos("workbench_shed"), 260, true, 2.2)
	tap(KEY_R)  # -> Workbench Shed (completes Source -> Pylon -> Workbench + Crane!)
	tap(KEY_R)  # Anchor Workbench Shed
	steer_walk(_ep_pos("cliff_cargo_lift"), 300, true, 2.2)
	tap(KEY_R)  # -> Cliff Hoist
	tap(KEY_R)  # Anchor Cliff Hoist
	steer_walk(_ep_pos("", "node:bay_sc_east"), 260, true, 2.2)
	tap(KEY_R)  # -> East Scrap Bollard!

	var sum_ok: Dictionary = scene.logistics.hud_summary()
	check(int(sum_ok["total"]) == 5 and int(sum_ok["idle"]) == 0 and int(sum_ok["active"]) == 5, "Zero idle lines: all 5 rigging links active (active=%d, idle=%d)" % [int(sum_ok["active"]), int(sum_ok["idle"])])
	check(scene.cockpit_hud.logistics_badge.text.contains("0 idle"), "HUD confirms active haul throughput & 0 idle")

	# 5. Let the automated network run for 8 s -> verify moving cargo delivers real resources!
	for _i in 480:
		step()
	check(scene.logistics.delivered_total >= 2, "PROOF: Rigging cableways delivered >= 2 batches inside 60 s (delivered=%d)" % scene.logistics.delivered_total)
	_frame_cam(FirstLightBay.CENTER + Vector3(-4.0, 2.4, 58.0), FirstLightBay.CENTER + Vector3(-22.0, 12.5, 42.0))
	await capture("p4-02-active-cableways-hauling")

	# 6. PROOF: Salvage -> Automated Haul -> Build purely from delivered resources!
	# Drain driftwood/scrap to zero intentionally to prove Workbench & Build rely strictly on incoming cableway crates!
	scene.save.resources["driftwood"] = 0
	scene.save.resources["scrap"] = 0
	var ticks_hauling := 0
	while (int(scene.save.resources["driftwood"]) < 4 or int(scene.save.resources["scrap"]) < 2) and ticks_hauling < 2400:
		step()
		ticks_hauling += 1
	check(int(scene.save.resources["driftwood"]) >= 4 and int(scene.save.resources["scrap"]) >= 2, "Automated cableway haul replenished >=4 driftwood & >=2 scrap purely from lines (ticks=%d)" % ticks_hauling)
	steer_walk(FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 72.0), 360, true, 1.0)
	scene.pilot_walk.yaw = PI
	tap(KEY_B)
	for _t in 10:
		if scene.build_idx < 10:
			break
		tap(KEY_TAB)  # Return from later pages back to Page 1 -> [0] watch_lantern_shack
	tap(KEY_0)    # watch_lantern_shack (costs 4 driftwood, 2 scrap)
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("lookout") == 1, "Built Harbour Watch Shack purely from automated cableway deliveries")
	_frame_cam(FirstLightBay.CENTER + Vector3(0.0, 2.6, 63.0), FirstLightBay.CENTER + Vector3(24.0, 8.5, 50.0))
	await capture("p4-03-cliff-hoist-to-workbench-haul")

	# 7. Save & Cold Reload persistence + Unlink Refund!
	check(scene.save.scrip == 0, "Zero scrip awarded without trade")
	scene._save_now()
	var saved_links: int = scene.logistics.links.size()
	var saved_spools: int = scene.save.cable_spools
	scene.queue_free()
	await process_frame
	await boot(false)
	check(scene.logistics.links.size() == saved_links and int(scene.logistics.hud_summary()["idle"]) == 0, "Cold save reload preserved all %d active rigging cableways" % saved_links)
	_frame_cam(FirstLightBay.CENTER + Vector3(-4.0, 3.0, 56.0), FirstLightBay.CENTER + Vector3(0.0, 18.0, 28.0))
	await capture("p4-04-cold-reload-persisted-rig")

	# Unlink via [2] Hook + [X] refunds 1 Cable Spool cleanly
	steer_walk(FirstLightBay.CENTER + Vector3(14.5, FirstLightBay.BEACH_Y, 73.5), 260, true, 2.5)
	tap(KEY_2)
	tap(KEY_X)
	check(int(scene.save.cable_spools) == saved_spools + 1 and scene.logistics.links.size() == saved_links - 1, "Unlinking cableway via Hook [X] refunded 1 Cable Spool cleanly")

	print("PASS: rigging_logistics_test (5 active lines, 0 idle, delivered=%d, auto-haul->build=WatchShack, cold reload=%d links)" % [
		saved_links, scene.logistics.links.size(),
	]) if failures == 0 else push_error("rigging_logistics_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
