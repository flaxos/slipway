extends SceneTree
## Sprint W3 verification suite (headless & native 1280x720 captures).
## Finds deterministic Rare Abyssal Wreck, Frontier Pirate Haven & Claimable Frontier Island
## chunks beyond the Storm Wall, exercises salvage (+4 Brass +2 Silk +2 Ore), Corsair intercept &
## neutralization (+3 Brass +3 Scrap +2 Fittings, respecting Peaceful Harbour), Frontier Island
## claim + automated convoy yield, and cold save reload preserving looted/cleared/claimed flags!

const Bay = preload("res://game/bay/bay_main.tscn")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var is_low := false
var save_path := "user://w3-frontier-content-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(keys := {}) -> void:
	scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": keys})

func tap(code: int) -> void:
	step({code: true})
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

func _find_chunk_of_poi(want: String) -> Dictionary:
	for cx in range(-12, 13):
		for cz in range(-12, 13):
			if not ProcgenFrontier.is_frontier_chunk(cx, cz):
				continue
			var sp := ProcgenFrontier.describe_chunk(cx, cz)
			if str(sp.get("poi", "")) == want:
				return sp
	return {}

func _move_craft_near(p: Vector3, yaw := 0.0) -> void:
	scene.mode = "craft"
	scene.pilot_walk.visible = false
	scene.sim.pos = p
	scene.sim.yaw = yaw
	scene.sim.speed = 24.0
	scene.sim.wet = false
	scene._update_conditions(true)
	scene._sync_world_views(0.016)

func _capture_at(id: String, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float) -> void:
	scene.clock = clock_val
	scene._update_conditions(true)
	step()
	scene._sync_world_views(0.016)
	if capture_dir.is_empty():
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)
	scene.cam.fov = 62.0
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "W3 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			is_low = true
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	var sp_wreck := _find_chunk_of_poi("wreck")
	var sp_haven := _find_chunk_of_poi("haven")
	var sp_outpost := _find_chunk_of_poi("outpost")
	check(not sp_wreck.is_empty() and not sp_haven.is_empty() and not sp_outpost.is_empty(), "Found deterministic Frontier Wreck, Pirate Haven & Claimable Outpost chunks")

	await boot(true)
	scene.save.resources["planks"] = 10
	scene.save.resources["fittings"] = 8
	scene.save.resources["brass"] = 6
	# Unlock Sprint 09 Post-Festival Frontier gate for this isolated W3 Frontier unit suite!
	scene.save.civic_state = {
		"evening_pilot_id": "", "evening_rotations": 0, "evening_duty_left_s": 0.0, "evening_last_shift_run": -1,
		"evening_pending_oid": "", "last_rotation_clock": -999.0, "lit_windows": 2,
		"lee_build_state": "built", "lee_build_progress": 1.0, "lee_market_stock": 3,
		"timetable_open": true, "festival_active": true, "festival_clock": 0.0,
		"queue_board_up": false, "quieted_piece_id": "", "quieted_label": "", "recoveries_count": 0,
		"collective_budget": 120, "last_shift_restocked": 0, "civic_plots": {},
		"post_festival_choice": "compact_owner", "ambition_progress": 1, "ambition_complete": true,
		"frontier_unlocked": true, "challenges_completed": 0, "active_challenge": {},
	}
	var fc = scene.frontier_content
	check(fc != null, "FrontierContent manager mounted")

	# 1) Salvage Rare Abyssal Shipwreck
	var w_dock: Vector3 = sp_wreck["dock_pos"]
	var w_isle: Vector3 = sp_wreck["island_pos"]
	var w_dir := Vector3(w_dock.x - w_isle.x, 0.0, w_dock.z - w_isle.z).normalized()
	var w_pos := w_dock * Vector3(1, 0, 1) + w_dir * 42.0
	_move_craft_near(w_pos + Vector3(-18.0, 14.0, 22.0), 0.7)
	var b0 := int(scene.save.resources["brass"])
	var s0 := int(scene.save.resources["caldera_silk"])
	await _capture_at("w3-01-abyssal-wreck-salvage", w_pos + Vector3(-38.0, 18.0, 42.0), w_pos + Vector3(0.0, 2.0, 0.0), 595.0)
	tap(KEY_F)
	check(scene.save.frontier_wrecks_looted.has(str(sp_wreck["id"])), "Salvaged Abyssal Wreck persisted in save")
	check(int(scene.save.resources["brass"]) == b0 + 4 and int(scene.save.resources["caldera_silk"]) == s0 + 2, "Wreck awarded +4 Brass and +2 Caldera Silk")
	# Tapping F again yields nothing (exact-once!)
	tap(KEY_F)
	check(int(scene.save.resources["brass"]) == b0 + 4, "Salvaged wreck cannot be re-looted")

	# 2) Neutralize Frontier Pirate Haven with [Ctrl] nose guns (respects Peaceful Harbour toggle!)
	var h_dock: Vector3 = sp_haven["dock_pos"]
	var h_isle: Vector3 = sp_haven["island_pos"]
	var h_dir := Vector3(h_dock.x - h_isle.x, 0.0, h_dock.z - h_isle.z).normalized()
	var h_pos := h_dock * Vector3(1, 0, 1) + h_dir * 26.0
	_move_craft_near(h_pos + Vector3(26.0, 22.0, -34.0), -0.6)
	await _capture_at("w3-02-pirate-haven-corsair-wing", h_pos + Vector3(68.0, 32.0, -76.0), h_pos + Vector3(0.0, 12.0, 0.0), 642.0)
	# Peaceful check suppresses intercept
	scene.save.peaceful_harbour = true
	tap(KEY_CTRL)
	check(not scene.save.frontier_havens_cleared.has(str(sp_haven["id"])), "Peaceful Harbour suppresses Frontier Corsair combat")
	scene.save.peaceful_harbour = false
	var sc_before := int(scene.save.resources["scrap"])
	tap(KEY_CTRL)
	tap(KEY_CTRL)
	check(scene.save.frontier_havens_cleared.has(str(sp_haven["id"])), "2 gun salvos cleared Frontier Pirate Haven")
	check(int(scene.save.resources["scrap"]) == sc_before + 3, "Cleared Haven rewarded +3 Scrap")

	# 3) Claim Frontier Island Outpost & verify automated convoy income!
	var o_pos: Vector3 = (sp_outpost["dock_pos"] as Vector3) * Vector3(1, 0, 1)
	_move_craft_near(o_pos + Vector3(-20.0, 16.0, 24.0), 0.5)
	var pre_ore := int(scene.save.resources["volcanic_ore"])
	tap(KEY_F)
	check(scene.save.frontier_claims.has(str(sp_outpost["id"])), "Claimed Frontier Island Outpost with [F]")
	await _capture_at("w3-03-claimed-frontier-island", o_pos + Vector3(-54.0, 28.0, 58.0), o_pos + Vector3(0.0, 5.0, 0.0), 555.0)
	for _i in 750:  # 12.5 s -> triggers FRONTIER_CONVOY_INTERVAL = 12.0s!
		step()
	check(int(scene.save.resources["volcanic_ore"]) > pre_ore and fc.convoy_deliveries >= 1, "Claimed Frontier Island delivered passive regional convoy cargo")
	check(scene.save.scrip == 0, "Zero scrip invented without trade")

	# 4) Cold save reload preserves looted wreck, cleared haven & claimed frontier island visuals!
	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot(false)
	check(scene.load_status == "ok", "Cold W3 save reloaded cleanly")
	check(scene.save.frontier_wrecks_looted.has(str(sp_wreck["id"])), "Reload preserved looted wreck")
	check(scene.save.frontier_havens_cleared.has(str(sp_haven["id"])), "Reload preserved cleared haven")
	check(scene.save.frontier_claims.has(str(sp_outpost["id"])), "Reload preserved claimed frontier island")
	_move_craft_near(o_pos + Vector3(-20.0, 16.0, 24.0), 0.5)
	await _capture_at("w3-04-cold-reload-claimed-frontier", o_pos + Vector3(-58.0, 30.0, 62.0), o_pos + Vector3(0.0, 6.0, 0.0), 615.0)
	scene.queue_free()

	if failures == 0:
		print("PASS: frontier_content_test (Abyssal Wreck salvage, Pirate Haven intercept + Peaceful gate, Claimable Frontier Island convoy, cold reload)")
		quit(0)
	else:
		push_error("FAIL: frontier_content_test had %d failures" % failures)
		quit(1)
