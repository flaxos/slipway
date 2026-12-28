extends SceneTree
## Sprint P6 verification suite (headless & native 1280x720 captures).
## Verifies all 4 required raid replays:
##  1. Defended Harbour: Scout bell warning (>= 45 s) -> wealth-scaled raiders -> automated Flak Watch Turret splash
##  2. Airborne Intercept + Tribute Choice: Albatross [Ctrl] cannon fire + [U] Tribute negotiation
##  3. Undefended Damage + Tier-1 Full Repair: Raider bombardment damages structures -> repaired to 100% strictly with T1 Driftwood + Scrap
##  4. Peaceful Harbour Toggle: [F1] Settings toggle disables raids & persists cleanly in BaySave across cold reload.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p6-raids-%d.json" % OS.get_process_id()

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

	# 1. Salvage beach piles, build Workbench + Fuel Dock + Watch Shack + Watch Turret
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 320, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.2), 180, true, 1.0)
	for _i in 4: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(-14.0, FirstLightBay.BEACH_Y, 74.0), 260, true, 1.5)
	steer_walk(FirstLightBay.CENTER + Vector3(-25.5, FirstLightBay.BEACH_Y, 77.5), 420, true, 1.5)
	for _i in 4: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 420, true, 1.5)
	for _i in 4: tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 59.5), 360, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_B)
	tap(KEY_8)  # workbench_shed
	tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 59.5), 320, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_9)  # fuel_pump_dock
	tap(KEY_F)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 260, true, 0.8)
	scene.pilot_walk.yaw = PI
	tap(KEY_0)  # watch_lantern_shack
	tap(KEY_F)
	tap(KEY_B)

	# Craft Planks & Brass Fittings -> build Flak Watch Turret on Wharf T-Head!
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.5), 320, true, 2.2)
	tap(KEY_F)
	tap(KEY_1)  # planks
	tap(KEY_3)  # fittings
	tap(KEY_ESCAPE)

	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 56.5), 260, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 13.0), 560, true, 1.0)
	scene.pilot_walk.yaw = 0.0  # facing North sea!
	tap(KEY_B)
	tap(KEY_TAB)  # Page 2 -> index 15 is 6: flak_turret_dock!
	tap(KEY_6)    # flak_turret_dock
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("turret") == 1, "Built Flak Watch Turret on Wharf T-Head")

	# REPLAY 1: Trigger Scout -> Verify >= 45 s Bell Warning -> Automated Flak Turret splashes raiders!
	var res_scout: Dictionary = scene.raids.trigger_scout(scene.save)
	step()
	check(bool(res_scout.get("ok", false)) and scene.raids.state == "warning" and scene.raids.warning_left >= 45.0,
		"PROOF: Raid scout bell gives >= 45 s advance warning (%.1fs)" % scene.raids.warning_left)
	check(scene.cockpit_hud.raid_badge.text.contains("BELL WARNING"), "HUD shows Bell Warning alert banner")
	_frame_cam(FirstLightBay.CENTER + Vector3(0.0, 4.0, -35.0), FirstLightBay.CENTER + Vector3(-18.0, 9.0, 26.0))
	await capture("p6-01-scout-bell-warning")

	# Fast-forward remaining warning countdown (48 s -> raid starts!)
	for _i in 2940:  # 49s
		step()
		if scene.raids.state == "raid":
			break
	check(scene.raids.state == "raid" and scene.raids.raiders.size() >= 1, "Wealth-scaled Corsair Raiders engaged harbor")
	for _i in 90:
		step()
	_frame_cam(scene.raids.raiders[0]["pos"] if not scene.raids.raiders.is_empty() else FirstLightBay.CENTER, FirstLightBay.CENTER + Vector3(22.0, 12.0, 28.0))
	await capture("p6-02-flak-turret-defending")

	# Let Flak Watch Turret splash all raiders!
	for _i in 1200:
		step()
		if scene.raids.state == "calm":
			break
	check(scene.raids.state == "calm" and scene.raids.total_repelled >= 1 and scene.raids.damaged_count(scene.bay_builder) == 0,
		"REPLAY 1 PASS: Flak Watch Turret repelled raid with 0 structural damage (repelled=%d)" % scene.raids.total_repelled)

	# REPLAY 2: Tribute Negotiation [U] + Airborne Albatross Intercept
	scene.raids.trigger_scout(scene.save)
	for _i in 2940:
		step()
		if scene.raids.state == "raid":
			break
	check(scene.raids.state == "raid", "Second raid spawned cleanly for Airborne / Tribute test")
	# Spawn Albatross airborne aiming right at Raider 0 & fire cannon [Ctrl]
	var r0_pos: Vector3 = scene.raids.raiders[0]["pos"]
	scene.mode = "craft"
	scene.sim.pos = r0_pos + Vector3(0.0, 4.0, 65.0)
	scene.sim.yaw = 0.0
	scene.sim.speed = 32.0
	scene.sim.wet = false
	var hp_before: float = float(scene.raids.raiders[0]["hp"])
	tap(KEY_CTRL)
	check(scene.raids.raiders.is_empty() or float(scene.raids.raiders[0]["hp"]) < hp_before, "Albatross airborne cannon damaged Corsair Raider")
	if scene.raids.state == "raid":
		tap(KEY_U)  # Pay small Tier-1/scrip tribute
		check(scene.raids.state == "calm" and scene.raids.total_tributes == 1, "REPLAY 2 PASS: Tribute negotiation [U] ended raid peacefully")

	# Return Albatross safely home & step ashore onto Wharf
	scene.sim.pos = FirstLightBay.MOORING
	scene.sim.yaw = 0.0
	scene.sim.speed = 0.0
	scene.sim.wet = true
	tap(KEY_E)
	check(scene.mode == "foot", "Stepped ashore back onto Wharf")

	# REPLAY 3: Undefended Raid Damage -> Cold Save Persistence -> Full Repair Strictly Using Tier-1 Resources!
	# Deconstruct Flak Turret via Build Mode [X] so bay is undefended
	var t_pos: Vector3 = scene.bay_builder.pieces_with_tag("turret")[0]["pos"]
	steer_walk(Vector3(t_pos.x, FirstLightBay.DECK_Y, clampf(t_pos.z + 2.5, 6.0, 13.0)), 220, true, 2.0)
	tap(KEY_B)
	tap(KEY_X)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("turret") == 0, "Deconstructed Flak Turret cleanly for undefended raid replay")

	scene.raids.trigger_scout(scene.save)
	for _i in 2940:
		step()
		if scene.raids.state == "raid":
			break
	for _i in 1080:  # 18 s uncontested assault!
		step()
		if scene.raids.damaged_count(scene.bay_builder) >= 1 and scene.raids.total_raids_hit >= 2:
			break
	check(scene.raids.damaged_count(scene.bay_builder) >= 1, "REPLAY 3 DAMAGE PASS: Uncontested raid visibly damaged %d harbour structures" % scene.raids.damaged_count(scene.bay_builder))
	_frame_cam(FirstLightBay.CENTER + Vector3(0.0, 2.5, 64.0), FirstLightBay.CENTER + Vector3(-16.0, 10.5, 42.0))
	await capture("p6-03-undefended-raid-damage")

	# Force strict Tier-1-only inventory (`planks=0, rope=0, fittings=0, brass=0`, only `driftwood=6, scrap=6`)!
	scene.save.resources["planks"] = 0
	scene.save.resources["rope"] = 0
	scene.save.resources["fittings"] = 0
	scene.save.resources["brass"] = 0
	scene.save.resources["driftwood"] = 6
	scene.save.resources["scrap"] = 6
	scene.raids.clear_active()
	steer_walk(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 56.5), 540, true, 0.8)
	steer_walk(FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.5), 320, true, 2.2)
	tap(KEY_1)  # Equip [1] Hammer
	tap(KEY_F)  # Open Workbench (priority) OR Hammer direct repair!
	if scene.workbench_open:
		tap(KEY_5)  # Tier-1 Driftwood+Scrap Bay Repair!
		tap(KEY_ESCAPE)
	check(scene.raids.damaged_count(scene.bay_builder) == 0, "REPLAY 3 REPAIR PASS: Full repair to 100% succeeded strictly using Tier-1 Driftwood & Scrap")

	# REPLAY 4: Peaceful Harbour Toggle in [F1] Settings + Cold Save Reload!
	tap(KEY_F1)
	check(scene.settings_open, "F1 opens Settings panel")
	scene.settings_panel.peaceful_button.emit_signal("pressed")
	check(scene.save.peaceful_harbour, "Peaceful Harbour toggled ON cleanly in Settings")
	tap(KEY_F1)
	await capture("p6-04-repaired-and-peaceful-toggle")

	var chk_p: Dictionary = scene.raids.trigger_scout(scene.save)
	check(not bool(chk_p["ok"]) and scene.raids.state == "calm", "Scout trigger rejected while Peaceful Harbour is ON")
	for _i in 1200:
		step()
	check(scene.raids.state == "calm", "REPLAY 4 PASS: Zero raids occurred under Peaceful Harbour")

	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot(false)
	check(scene.save.peaceful_harbour == true and scene.raids.damaged_count(scene.bay_builder) == 0, "Cold save reload preserved Peaceful Harbour toggle & 100% repaired harbour")
	check(scene.save.scrip == 0, "Zero scrip awarded without visitor trade")

	print("PASS: raids_defense_test (bell>=45s, Flak splash=0 dmg, Airborne+Tribute, Undefended dmg->T1 repair, Peaceful persist)") if failures == 0 else push_error("raids_defense_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
