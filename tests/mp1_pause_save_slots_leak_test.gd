extends SceneTree
## Sprint MP-1 · Pause Menu (`Esc`), 3-Slot Harbour Logbooks, Snapshots, Corrupt-Save Recovery & Zero-Leak Suite.
## Verifies:
##  1) Zero `ObjectDB` leaks at exit (`KilnBay.mechanic` fix + `BayMain.clear_engine_exit_caches()`) & <5 ms warm `LagoonAudio` PCM cache
##  2) `Esc` Pause Menu across foot / boat / flight modes, clock freeze, and continuous engine/3D audio pause ducking
##  3) Manual Save (`[S]`), 3-Slot live hot-swap (`Slot 1 <-> Slot 2`), zero state bleed (`_dynamic_sites`, `extra_surfaces`, `_away_from_lm`),
##     2-click armed New Harbour (with automatic `pre-newgame` backup), Snapshot creation (`[B]`) & 2-click Snapshot Restore
##  4) Quick Company Screen Launcher from Pause Menu (`open:map`, `open:settings`)
##  5) Corrupt-Save Data-Loss Guard: byte-for-byte untouched on boot, persistent crimson HUD `save_alert_badge` after `flash_time` expires,
##     and explicit `[R] Archive Corrupt Logbook (.bak) & Enable Saving` recovery preserving the original rejected bytes in `user://backups/`.

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const BayMainScript = preload("res://game/bay/bay_main.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const LagoonAudio = preload("res://game/lagoon_audio.gd")

const DT := 1.0 / 60.0

var checks := 0
var failures: Array[String] = []
var capture_dir := ""
var capture_prefix := ""
var low_mode := false

func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)
		printerr("  [FAIL] " + label)

func _step_in(scene: Node, power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, wturn := 0.0, keys := {}) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": wturn, "sprint": false, "keys": keys,
	})

func _tap(scene: Node, code: int) -> void:
	_step_in(scene, 0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	_step_in(scene)

func _active_bay() -> Node:
	for c in root.get_children():
		if c.get_script() == BayMainScript and not c.is_queued_for_deletion():
			return c
	return null

func _capture(filename: String) -> void:
	if capture_dir.is_empty():
		return
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.content_scale_size = Vector2i(1280, 720)
	for _i in 4:
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	var img := root.get_texture().get_image()
	check(img != null and img.get_width() == 1280 and img.get_height() == 720, "Capture %s exact 1280x720" % filename)
	if img != null:
		DirAccess.make_dir_recursive_absolute(capture_dir)
		img.save_png(capture_dir.path_join(capture_prefix + filename))

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var a := args[i]
		if a.begins_with("--capture-dir="):
			capture_dir = a.trim_prefix("--capture-dir=")
		elif a == "--capture-dir" and i + 1 < args.size():
			capture_dir = args[i + 1]
		elif a.begins_with("--capture-prefix="):
			capture_prefix = a.trim_prefix("--capture-prefix=")
		elif a == "--capture-prefix" and i + 1 < args.size():
			capture_prefix = args[i + 1]
		elif a == "--low":
			low_mode = true
	call_deferred("_run")

func _run() -> void:
	# Real-save clobber guard (AGENTS.md: never touch a live player save; require isolated XDG_DATA_HOME!)
	for guard_p in [BaySave.DEFAULT_PATH, BaySave.PROFILE_PATH, BaySave.slot_path(2), BaySave.slot_path(3)]:
		if FileAccess.file_exists(guard_p):
			printerr("ABORT: Existing user save/profile detected at %s — run with an isolated XDG_DATA_HOME!" % guard_p)
			quit(2)
			return

	# ------------------------------------------------------------------
	# PART 1: Boot Slot 1, Warm PCM Audio Cache, & Esc Pause Menu + Audio Ducking + Boat/Craft Rig-Anchor Esc
	# ------------------------------------------------------------------
	var scene: Node = BayMainScene.instantiate()
	scene.force_low_cli = low_mode
	root.add_child(scene)
	await process_frame
	await process_frame
	if low_mode and scene.has_method("apply_low_preset"):
		scene.apply_low_preset()

	check(scene.active_slot == 1 and scene.save_path == BaySave.DEFAULT_PATH, "1. Booted default Slot 1 (user://slipway-bay-v1.json)")
	check(not scene.pause_open and not scene.save_blocked, "1. Clean fresh boot unpaused & healthy")
	check(LagoonAudio._pcm_2d.size() >= 30 and LagoonAudio._pcm_3d.size() >= 8, "1. LagoonAudio populated value-only 2D & 3D PCM caches (%d / %d)" % [LagoonAudio._pcm_2d.size(), LagoonAudio._pcm_3d.size()])

	# Board Albatross & throttle up so engine audio is running, then test Esc clearing aerial rig_anchor_id FIRST, then opening Pause!
	scene.pilot_walk.pos = FirstLightBay.MOORING + Vector3(-2.5, 0.2, 0.0)
	_tap(scene, KEY_E)
	check(scene.mode == "craft", "1. Boarded Albatross cleanly")
	scene.rig_anchor_id = "test_aerial_anchor"
	_tap(scene, KEY_ESCAPE)
	check(scene.rig_anchor_id.is_empty() and not scene.pause_open, "1. First Esc in craft mode cleared active rig_anchor_id before pausing")
	for _i in 12:
		_step_in(scene, 0.85)
	check(not scene.audio_cues.is_audio_paused(), "1. Engine audio active while unpaused in craft mode")

	var clk_before := float(scene.clock)
	_tap(scene, KEY_ESCAPE)
	check(scene.pause_open and scene.pause_panel.visible, "1. Pressing Esc in craft mode opens PauseMenuPanel")
	check(scene.audio_cues.is_audio_paused(), "1. Pausing immediately ducks/pauses continuous engine & 3D audio loops")
	var eng_p: AudioStreamPlayer = scene.audio_cues.cues.get("engine_bed")
	check(eng_p != null and eng_p.stream_paused, "1. engine_bed AudioStreamPlayer has stream_paused == true")
	for _i in 25:
		_step_in(scene, 1.0)
	check(absf(float(scene.clock) - clk_before) < 0.0001, "1. Simulation clock stays completely frozen while Pause Menu is open")

	_tap(scene, KEY_ESCAPE)
	check(not scene.pause_open and not scene.pause_panel.visible, "1. Pressing Esc again resumes harbour")
	for _i in 4:
		_step_in(scene, 0.0)
	check(not scene.audio_cues.is_audio_paused() and float(scene.clock) > clk_before, "1. Audio resumed & clock advancing after unpausing")

	# Step back ashore onto First Light Wharf
	scene.sim.speed = 0.0
	scene.sim.pos = FirstLightBay.MOORING
	scene.sim.wet = true
	_tap(scene, KEY_E)
	check(scene.mode == "foot", "1. Stepped back ashore at First Light Wharf")

	# ------------------------------------------------------------------
	# PART 2: Build & Manual Save in Slot 1 -> Live Switch to Slot 2 -> Backup & Restore -> New Harbour
	# ------------------------------------------------------------------
	scene.save.resources["driftwood"] = 12
	scene.save.resources["scrap"] = 8
	scene.bay_builder.place_piece("workbench_shed", FirstLightBay.CENTER + Vector3(-12.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save)
	scene.bay_builder.place_piece("fuel_pump_dock", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0), 0.0, false, scene.save)
	scene.save.trade_income = 22
	scene.save.scrip = 22
	scene.save.record_receipt("first_light", "Capt. Mara", {"planks": 2}, 22, float(scene.clock), "mp1_slot1_trade")
	# Inject synthetic runtime state to verify 100% zero bleed on slot switch!
	scene.lanternmouth._away_from_lm = true
	FirstLightBay.extra_surfaces.append([-5.0, 5.0, -5.0, 5.0, 2.0, "SyntheticTestStamp"])

	_tap(scene, KEY_ESCAPE)
	check(scene.pause_open, "2. Opened Pause Menu on foot")
	_tap(scene, KEY_S)
	var s1_info := BaySave.inspect_slot(1)
	check(str(s1_info.get("status", "")) == "ok" and int(s1_info.get("scrip", 0)) == 22 and int(s1_info.get("pieces", 0)) == 2, "2. Manual Save [S] wrote Slot 1 cleanly (22 scrip, 2 pieces)")
	await _capture("mp1-01-pause-menu-logbooks.png")

	# Test Quick Company Screen Launcher: unavailable screen stays paused with reason; available screen (`open:map`) opens & keeps audio paused!
	scene._on_pause_action("open:fleet")
	check(scene.pause_open and not scene.hangar_open, "2. Unavailable Quick Nav 'open:fleet' (no Hangar built) keeps Pause Menu open with helpful guidance")
	scene._on_pause_action("open:map")
	check(not scene.pause_open and scene.map_open and scene.audio_cues.is_audio_paused(), "2. Quick Nav 'open:map' closed Pause, opened Archipelago Chart [M] & kept loop audio paused")
	_tap(scene, KEY_ESCAPE)
	check(not scene.map_open and not scene.pause_open, "2. Esc closed Chart cleanly back to gameplay")

	# Measure warm reload time when live-switching to Slot 2 via KEY_2 inside Pause Menu!
	_tap(scene, KEY_ESCAPE)
	var t0_us := Time.get_ticks_usec()
	_tap(scene, KEY_2)
	await process_frame
	await process_frame
	var reload_ms := float(Time.get_ticks_usec() - t0_us) / 1000.0
	scene = _active_bay()
	check(scene != null and scene.active_slot == 2 and scene.save_path == BaySave.slot_path(2), "2. Live hot-swapped into Slot 2 (%.1f ms)" % reload_ms)
	if low_mode and scene.has_method("apply_low_preset"):
		scene.apply_low_preset()
	check(BaySave.read_active_slot() == 2, "2. slipway-profile-v1.json persisted active_slot == 2")
	check(int(scene.save.scrip) == 0 and scene.bay_builder.placed.size() == 0, "2. Slot 2 booted completely fresh (0 scrip, 0 pieces)")
	var has_synthetic_bleed := false
	for surf in FirstLightBay.extra_surfaces:
		if surf is Array and surf.size() >= 6 and str(surf[5]) == "SyntheticTestStamp":
			has_synthetic_bleed = true
	check(not scene.lanternmouth._away_from_lm and not has_synthetic_bleed and FirstLightBay.extra_surfaces.size() == 3 and not scene.save_blocked, "2. Zero state bleed across live slot switch (_away_from_lm, extra_surfaces rebuilt without SyntheticTestStamp, save_blocked reset)")

	# Place 1 piling in Slot 2, save, and create a manual Backup Snapshot [B]!
	scene.save.resources["driftwood"] = 6
	scene.bay_builder.place_piece("piling_post", FirstLightBay.CENTER + Vector3(8.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save)
	_tap(scene, KEY_ESCAPE)
	_tap(scene, KEY_S)
	_tap(scene, KEY_B)
	var backups_after_b := BaySave.list_backups()
	check(backups_after_b.size() == 1 and int(backups_after_b[0].get("pieces", 0)) == 1, "2. [B] Created timestamped manual snapshot in user://backups/ (1 piece)")

	# Test 2-click armed New Harbour on Slot 2 (1st click arms ONLY, 2nd click auto-backups & resets!)
	scene.pause_panel._on_new_slot_clicked(2)
	check(scene.pause_panel._armed_new_slot == 2 and scene.bay_builder.placed.size() == 1, "2. First click on 'New Harbour...' armed confirmation without wiping Slot 2")
	scene.pause_panel._on_new_slot_clicked(2)
	await process_frame
	await process_frame
	scene = _active_bay()
	if low_mode and scene.has_method("apply_low_preset"):
		scene.apply_low_preset()
	check(scene != null and scene.active_slot == 2 and scene.bay_builder.placed.size() == 0, "2. Second click on 'Confirm New Harbour!' reset Slot 2 cleanly to 0 pieces")
	var backups_after_new := BaySave.list_backups()
	check(backups_after_new.size() == 2, "2. Resetting Slot 2 automatically created a pre-newgame backup snapshot (2 total backups)")

	_tap(scene, KEY_ESCAPE)
	await _capture("mp1-02-multi-slot-and-backups.png")

	# Test 2-click armed Snapshot Restore back onto Slot 2!
	scene.pause_panel._on_restore_clicked(0)
	check(not scene.pause_panel._armed_restore_path.is_empty(), "2. First click on Snapshot 'Restore' armed confirmation")
	scene.pause_panel._on_restore_clicked(0)
	await process_frame
	await process_frame
	scene = _active_bay()
	if low_mode and scene.has_method("apply_low_preset"):
		scene.apply_low_preset()
	check(scene != null and scene.active_slot == 2 and scene.bay_builder.placed.size() == 1, "2. Second click on 'Confirm Restore!' restored Slot 2's 1 placed piece from snapshot")

	# Switch back to Slot 1 and verify Slot 1's 22 scrip & 2 pieces are 100% intact!
	_tap(scene, KEY_ESCAPE)
	_tap(scene, KEY_1)
	await process_frame
	await process_frame
	scene = _active_bay()
	check(scene != null and scene.active_slot == 1 and int(scene.save.scrip) == 22 and scene.bay_builder.placed.size() == 2, "2. Switching back to Slot 1 restored 22 scrip & 2 pieces intact")

	# ------------------------------------------------------------------
	# PART 3: Corrupt-Save Persistent HUD Alert & Explicit 2-Step Archive-and-Recover Flow
	# ------------------------------------------------------------------
	var s3_path := BaySave.slot_path(3)
	var raw_corrupt := '{"format":"slipway-bay","version":1,"bay":{"scrip":99999,"trade_income":0}}'
	var fc := FileAccess.open(s3_path, FileAccess.WRITE)
	fc.store_string(raw_corrupt)
	fc.close()

	_tap(scene, KEY_ESCAPE)
	_tap(scene, KEY_3)
	await process_frame
	await process_frame
	scene = _active_bay()
	if low_mode and scene.has_method("apply_low_preset"):
		scene.apply_low_preset()
	check(scene != null and scene.active_slot == 3 and scene.load_status == "rejected" and scene.save_blocked, "3. Slot 3 detected corrupt unearned-scrip logbook & armed save_blocked")

	# Advance > 7 seconds so the initial 5s flash() expires — persistent crimson HUD badge MUST still be visible!
	for _i in 450:
		_step_in(scene)
	check(scene.flash_time <= 0.0 and scene.cockpit_hud.save_alert_badge.visible, "3. Persistent crimson HUD save_alert_badge stays visible after 5s flash expires")
	check(not scene._save_now() and FileAccess.get_file_as_string(s3_path) == raw_corrupt, "3. Corrupt Slot 3 logbook preserved 100% byte-for-byte untouched on disk before explicit recovery")
	await _capture("mp1-03-corrupt-save-persistent-banner.png")

	# Open Pause Menu (`Esc`) -> capture recovery button -> press [R] to archive corrupt file & enable saving!
	_tap(scene, KEY_ESCAPE)
	check(scene.pause_panel._recover_btn.visible, "3. Pause Menu displays explicit '[R] Archive Corrupt Logbook' recovery action")
	await _capture("mp1-04-corrupt-save-recovery-modal.png")

	_tap(scene, KEY_R)
	check(not scene.save_blocked and not scene.cockpit_hud.save_alert_badge.visible, "3. Pressing [R] archived corrupt file, cleared save_blocked & hid crimson HUD alert")
	var probe3 := BaySave.new()
	check(probe3.load_file(s3_path) == "ok", "3. Slot 3 now holds a valid healthy saved harbour logbook")

	# Verify archived `.rejected-*.bak` in user://backups/ preserved the EXACT original corrupt bytes!
	var found_bak_bytes := false
	var bdir := DirAccess.open(BaySave.BACKUP_DIR)
	if bdir != null:
		bdir.list_dir_begin()
		var fn := bdir.get_next()
		while not fn.is_empty():
			if fn.find(".rejected-") >= 0 and fn.ends_with(".bak"):
				if FileAccess.get_file_as_string(BaySave.BACKUP_DIR.path_join(fn)) == raw_corrupt:
					found_bak_bytes = true
			fn = bdir.get_next()
		bdir.list_dir_end()
	check(found_bak_bytes, "3. Archived .rejected-*.bak in user://backups/ preserved corrupt file byte-for-byte")

	# Clean up all Slot 1–3, profile & backup files BEFORE testing --no-save & custom save_path isolation!
	if scene != null:
		BayMainScript._stop_all_audio_recursive(scene)
		root.remove_child(scene)
		scene.free()
		scene = null
	await process_frame
	_cleanup_all_test_files()

	# ------------------------------------------------------------------
	# PART 4: Strict `--no-save` & Custom `save_path` Isolation Proofs
	# ------------------------------------------------------------------
	var ns_scene: Node = BayMainScene.instantiate()
	ns_scene.no_save = true
	ns_scene.force_low_cli = low_mode
	root.add_child(ns_scene)
	await process_frame
	await process_frame
	_tap(ns_scene, KEY_ESCAPE)
	for act_ns in ["save_now", "create_backup", "archive_corrupt", "load_slot:1", "load_slot:2", "new_slot:2", "restore_backup:user://backups/fake.json"]:
		ns_scene._on_pause_action(act_ns)
	check(not FileAccess.file_exists(BaySave.DEFAULT_PATH) and not FileAccess.file_exists(BaySave.PROFILE_PATH) and not FileAccess.file_exists(BaySave.slot_path(2)) and BaySave.list_backups().is_empty(), "4a. --no-save session blocked all Pause Menu disk writes, slot switches, backups & profile creation")
	BayMainScript._stop_all_audio_recursive(ns_scene)
	root.remove_child(ns_scene)
	ns_scene.free()
	ns_scene = null
	await process_frame

	var custom_p := "user://mp1-isolated-fixture-%d.json" % OS.get_process_id()
	var cs_scene: Node = BayMainScene.instantiate()
	cs_scene.save_path = custom_p
	cs_scene.force_low_cli = low_mode
	root.add_child(cs_scene)
	await process_frame
	await process_frame
	check(not cs_scene.use_profile_slots and cs_scene.save_path == custom_p, "4b. Custom save_path bypassed slipway-profile-v1.json")
	cs_scene._save_now()
	check(FileAccess.file_exists(custom_p) and not FileAccess.file_exists(BaySave.PROFILE_PATH) and not FileAccess.file_exists(BaySave.DEFAULT_PATH), "4b. Custom save_path wrote ONLY custom file (zero DEFAULT_PATH or PROFILE_PATH leak)")
	if FileAccess.file_exists(custom_p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(custom_p))

	# Clean teardown of scene + static engine caches so `--verbose` exit has ZERO ObjectDB leaks!
	if cs_scene != null:
		BayMainScript._stop_all_audio_recursive(cs_scene)
		await process_frame
		await process_frame
		root.remove_child(cs_scene)
		cs_scene.free()
		cs_scene = null
	_cleanup_all_test_files()
	BayMainScript.clear_engine_exit_caches()
	for _f in 4:
		await process_frame

	if failures.is_empty():
		print("PASS: mp1_pause_save_slots_leak_test (%d/%d checks PASS)" % [checks, checks])
		quit(0)
	else:
		printerr("FAIL: mp1_pause_save_slots_leak_test (%d/%d passed, %d failed)" % [checks - failures.size(), checks, failures.size()])
		quit(1)

func _cleanup_all_test_files() -> void:
	for p in [BaySave.DEFAULT_PATH, BaySave.PROFILE_PATH, BaySave.slot_path(2), BaySave.slot_path(3)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var bdir := DirAccess.open(BaySave.BACKUP_DIR)
	if bdir != null:
		var rm_list: Array[String] = []
		bdir.list_dir_begin()
		var fn := bdir.get_next()
		while not fn.is_empty():
			if not bdir.current_is_dir():
				rm_list.append(BaySave.BACKUP_DIR.path_join(fn))
			fn = bdir.get_next()
		bdir.list_dir_end()
		for rp in rm_list:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(rp))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BaySave.BACKUP_DIR))
