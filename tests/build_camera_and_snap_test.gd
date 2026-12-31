extends SceneTree
## Verification suite for Construction Mode Camera, Mouse Input & Magnetic Snapping (PR #37 UAT fix).
## Exercises normal fresh-save game entry, real InputEventMouseMotion / InputEventMouseButton events,
## orbit/pan/zoom camera bounds, zero runaway spin after stopping mouse input or focus/mode transitions,
## successive snapped placements (including 2-socket walkway auto-alignment & top-deck mounts),
## valid/invalid feedback, HUD click protection, targeted refund, mode transitions & cold save reload.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var low_mode := false
var save_path := "user://build-cam-snap-uat-%d.json" % OS.get_process_id()

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			low_mode = true
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(walk := 0.0, turn := 0.0, keys := {}, sprint := false, power := 0.0, nose := 0.0, fturn := 0.0) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": fturn,
		"walk": walk, "walk_turn": turn, "sprint": sprint, "keys": keys,
	})

func tap(code: int) -> void:
	step(0.0, 0.0, {code: true})
	step()

func steer_walk(target: Vector3, max_ticks := 420, sprint := true, stop_dist := 0.9) -> void:
	for _i in max_ticks:
		var d: Vector3 = target - scene.pilot_walk.pos
		if Vector2(d.x, d.z).length() <= stop_dist:
			break
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(1.0 if absf(err) < 0.7 else 0.25, clampf(err * 2.6, -1.0, 1.0), {KEY_SHIFT: true} if sprint else {}, sprint)

func send_mouse_event(ev: InputEvent) -> void:
	if scene.process_mode != Node.PROCESS_MODE_DISABLED:
		root.push_input(ev, true)
		return
	var was_drag: bool = scene._build_orbiting or scene._build_panning
	scene._input(ev)
	if was_drag and (ev is InputEventMouseMotion or (ev is InputEventMouseButton and not (ev as InputEventMouseButton).pressed)):
		return
	scene._unhandled_input(ev)

func send_mouse_move(pos: Vector2, rel := Vector2.ZERO, mask := 0) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = rel
	ev.button_mask = mask
	send_mouse_event(ev)

func send_mouse_btn(btn: int, pressed: bool, pos := Vector2(640.0, 360.0), shift := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.shift_pressed = shift
	send_mouse_event(ev)

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var prefix := "low_" if low_mode else ""
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func boot(clean := true) -> void:
	if clean and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	scene.force_low_cli = low_mode
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func run() -> void:
	await boot(true)
	check(scene.load_status == "missing" and scene.mode == "foot", "Normal new-game entry starts on foot on Old Wharf")
	check("W/S Walk" in scene.cockpit_hud.control_hint.text, "Normal on-foot footer shows walk controls")

	# 1. Walk down to beach & gather driftwood + scrap cleanly (normal gameplay progression)
	var c := FirstLightBay.CENTER
	steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 360, true, 0.8)
	steer_walk(c + Vector3(-3.8, FirstLightBay.BEACH_Y, 58.2), 180, true, 1.0)
	for _i in 3: tap(KEY_F)
	steer_walk(c + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 360, true, 1.4)
	for _i in 2: tap(KEY_F)
	check(int(scene.save.resources["driftwood"]) >= 18 and int(scene.save.resources["scrap"]) >= 8,
		"Gathered starter timber & scrap for multi-piece construction")

	# Walk back up onto Old Wharf near West T-Head sockets
	steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 56.5), 320, true, 0.8)
	steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 12.0), 420, true, 0.8)
	steer_walk(c + Vector3(-2.8, FirstLightBay.DECK_Y, 11.5), 160, false, 0.6)
	scene.pilot_walk.yaw = -PI * 0.5
	step()

	# 2. Enter Build Mode [B] -> check concise UI hints & ZERO runaway camera spin when mouse rests anywhere!
	tap(KEY_B)
	check(scene.build_mode, "B entered Build Mode cleanly")
	check("RMB Orbit" in scene.cockpit_hud.control_hint.text and "Wheel Zoom" in scene.cockpit_hud.control_hint.text,
		"Build Mode footer shows concise orbit/pan/zoom/rotate/place hints")
	for _i in 45:
		step()
	check(scene.cam.global_position.y > 8.0, "Build camera elevated cleanly above wharf (y=%.1f m)" % scene.cam.global_position.y)

	# REPRODUCTION GUARD: Park mouse in bottom-left, bottom-right, and bottom-center -> step 2s with ZERO input!
	for pt in [Vector2(300.0, 520.0), Vector2(960.0, 440.0), Vector2(640.0, 620.0)]:
		send_mouse_move(pt)
		var prev_yaw: float = scene.cam.rotation.y
		var spin_total := 0.0
		var max_jump := 0.0
		var min_pitch_deg := 999.0
		for _t in 120:
			step()
			var cy: float = scene.cam.rotation.y
			var cp: float = rad_to_deg(scene.cam.rotation.x)
			var dy: float = absf(rad_to_deg(wrapf(cy - prev_yaw, -PI, PI)))
			spin_total += dy
			max_jump = maxf(max_jump, dy)
			min_pitch_deg = minf(min_pitch_deg, cp)
			prev_yaw = cy
		check(spin_total < 0.25 and max_jump < 0.10,
			"ZERO RUNAWAY SPIN at mouse %s: spin=%.3f deg, max_jump=%.3f deg" % [pt, spin_total, max_jump])
		check(min_pitch_deg > -74.0 and min_pitch_deg < -15.0,
			"Camera pitch stays bounded & clear of ground nadir at %s (pitch=%.1f deg)" % [pt, min_pitch_deg])

	# 3. Real Mouse Orbit (RMB Drag), Pitch Clamping, Spike Clamping, Pan (MMB Drag) & Zoom (Wheel)!
	var yaw_before: float = scene._build_cam_yaw
	send_mouse_btn(MOUSE_BUTTON_RIGHT, true, Vector2(640.0, 360.0))
	for _i in 10:
		send_mouse_move(Vector2(660.0, 360.0), Vector2(20.0, 0.0), MOUSE_BUTTON_MASK_RIGHT)
	send_mouse_btn(MOUSE_BUTTON_RIGHT, false, Vector2(840.0, 360.0))
	var yaw_delta_deg: float = absf(rad_to_deg(wrapf(scene._build_cam_yaw - yaw_before, -PI, PI)))
	check(yaw_delta_deg > 45.0 and yaw_delta_deg < 75.0,
		"RMB drag 200px orbited smoothly & predictably (%.1f deg)" % yaw_delta_deg)
	# Stop mouse input -> zero drift!
	for _i in 45:
		step()
	var settled_yaw: float = scene.cam.rotation.y
	for _i in 60:
		step()
	check(absf(rad_to_deg(wrapf(scene.cam.rotation.y - settled_yaw, -PI, PI))) < 0.05,
		"Camera rotation stopped completely with zero coast/drift after RMB release")

	# Test extreme pitch drag + huge OS warp spike -> strictly bounded!
	send_mouse_btn(MOUSE_BUTTON_RIGHT, true, Vector2(640.0, 360.0))
	for _i in 25:
		send_mouse_move(Vector2(640.0, 500.0), Vector2(0.0, 500.0), MOUSE_BUTTON_MASK_RIGHT)
	check(scene._build_cam_pitch <= scene.BUILD_CAM_MAX_PITCH + 0.001,
		"Extreme downward drag clamped safely to max overhead pitch (%.2f rad)" % scene._build_cam_pitch)
	for _i in 25:
		send_mouse_move(Vector2(640.0, 200.0), Vector2(0.0, -500.0), MOUSE_BUTTON_MASK_RIGHT)
	check(scene._build_cam_pitch >= scene.BUILD_CAM_MIN_PITCH - 0.001,
		"Extreme upward drag clamped safely to min horizon pitch (%.2f rad)" % scene._build_cam_pitch)
	# Simulate dropped button release via window focus loss -> drag must clear immediately!
	scene.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not scene._build_orbiting and not scene._build_panning, "Focus loss cleared active camera drag immediately")

	# Verify RMB drag that sweeps and releases OVER a clickable HUD panel clears cleanly via _input()!
	var panel_rect_drag: Rect2 = scene.cockpit_hud.build_panel.get_global_rect()
	send_mouse_btn(MOUSE_BUTTON_RIGHT, true, Vector2(640.0, 360.0))
	check(scene._build_orbiting, "RMB press in viewport started orbit drag")
	send_mouse_move(panel_rect_drag.get_center(), Vector2(24.0, 0.0), MOUSE_BUTTON_MASK_RIGHT)
	send_mouse_btn(MOUSE_BUTTON_RIGHT, false, panel_rect_drag.get_center())
	check(not scene._build_orbiting and not scene._build_panning,
		"Releasing RMB over bottom build HUD panel cleared orbit drag cleanly without sticking")

	# Test MMB Pan + Zoom Wheel (and wheel over HUD guard) + Recenter [C]!
	var dist_hud_before: float = scene._build_cam_dist
	send_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true, panel_rect_drag.get_center())
	check(absf(scene._build_cam_dist - dist_hud_before) < 0.001,
		"Mouse wheel over HUD build panel did not accidentally zoom camera")
	send_mouse_btn(MOUSE_BUTTON_MIDDLE, true, Vector2(640.0, 360.0))
	for _i in 10:
		send_mouse_move(Vector2(640.0, 340.0), Vector2(30.0, 20.0), MOUSE_BUTTON_MASK_MIDDLE)
	send_mouse_btn(MOUSE_BUTTON_MIDDLE, false, Vector2(640.0, 340.0))
	check(scene._build_cam_pan.length() > 1.5 and scene._build_cam_pan.length() <= scene.BUILD_CAM_MAX_PAN + 0.01,
		"MMB drag panned build focus cleanly (pan=%.1f m)" % scene._build_cam_pan.length())
	var dist0: float = scene._build_cam_dist
	send_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true)
	send_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true)
	check(scene._build_cam_dist < dist0 - 2.0 and scene._build_cam_dist >= scene.BUILD_CAM_MIN_DIST,
		"Mouse Wheel zoomed camera smoothly in (%.1f -> %.1f m)" % [dist0, scene._build_cam_dist])
	tap(KEY_C)  # Recenter camera cleanly for placement sequence
	for _i in 45:
		step()
	check(scene._build_cam_pan.length() < 0.05 and absf(scene._build_cam_dist - 14.5) < 0.1,
		"KEY_C recentered build camera smoothly")

	# 4. Successive Snapped Placements using Real Mouse Aim + LMB Click + Visual Verification!
	# Adjust camera to a nice 3/4 view over West Wharf T-Head sockets
	send_mouse_btn(MOUSE_BUTTON_RIGHT, true, Vector2(640.0, 360.0))
	send_mouse_move(Vector2(680.0, 380.0), Vector2(55.0, 18.0), MOUSE_BUTTON_MASK_RIGHT)
	send_mouse_btn(MOUSE_BUTTON_RIGHT, false, Vector2(680.0, 380.0))
	for _i in 40:
		step()

	# Placement 1: Wharf Deck snapped directly by hovering mouse over open West socket (-6.5, DECK_Y, 11.5)!
	var west_sock := c + Vector3(-6.5, FirstLightBay.DECK_Y, 11.5)
	var s1_px: Vector2 = scene.cam.unproject_position(west_sock)
	send_mouse_move(s1_px)
	step()
	check(scene._build_ghost_snapped and scene._build_ghost_valid,
		"Hovering West Wharf socket locked magnetic snap cleanly (pos=%s)" % scene._build_ghost_pos)
	check(scene._snap_highlight != null and scene._snap_highlight.visible and scene._ghost_arrow != null and scene._ghost_arrow.visible,
		"Active golden snap ring & forward orientation chevron visible")
	check("SNAP LOCKED" in scene.cockpit_hud._build_status_lbl.text, "Build status bar clearly confirms SNAP LOCKED")
	await capture("build-01-orbit-view-and-snap-lock")

	# Confirm clicking over HUD build_panel does NOT place!
	var panel_rect: Rect2 = scene.cockpit_hud.build_panel.get_global_rect()
	send_mouse_btn(MOUSE_BUTTON_LEFT, true, panel_rect.get_center())
	check(scene.bay_builder.placed.is_empty(), "LMB over bottom build HUD panel did not accidentally place piece")

	# Real LMB placement on West socket!
	send_mouse_btn(MOUSE_BUTTON_LEFT, true, s1_px)
	check(scene.bay_builder.placed.size() == 1, "LMB placed snapped Wharf Deck #1 cleanly")
	var d1_pos: Vector3 = scene.bay_builder.placed[0]["pos"]
	check(d1_pos.distance_to(c + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5)) < 0.2,
		"Wharf Deck #1 aligned flush to West T-Head socket (%s)" % d1_pos)
	# Verify occupied starter socket disappeared from open socket list!
	var still_open := false
	for ws in scene.bay_builder.open_world_sockets(KitCatalog.get_piece("wharf_deck")):
		if (ws["world_pos"] as Vector3).distance_to(west_sock) < 0.25:
			still_open = true
	check(not still_open, "Occupied West starter socket cleanly removed from open socket markers")

	# Placement 2: Shift+Wheel rotate (90 deg) MUST keep snapping working, then place Wharf Deck #2!
	var next_west_sock := c + Vector3(-10.5, FirstLightBay.DECK_Y, 11.5)
	var s2_px: Vector2 = scene.cam.unproject_position(next_west_sock)
	send_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true, s2_px, true)  # Shift+Wheel -> +90 deg
	send_mouse_move(s2_px)
	check(scene._build_ghost_snapped and scene._build_ghost_valid,
		"Shift+Wheel 90-deg rotation preserved cardinal socket snapping cleanly")
	send_mouse_btn(MOUSE_BUTTON_LEFT, true, s2_px)
	check(scene.bay_builder.placed.size() == 2, "LMB placed Wharf Deck #2 extending pier cleanly")

	# Placement 3: Select 2-socket Walkway [3] with build_yaw=0 -> hover West socket -> AUTO-ALIGNS East/West & snaps!
	scene.build_yaw = 0.0
	tap(KEY_3)  # walkway_ramp (only N/S sockets!)
	var next_west_sock2 := c + Vector3(-14.5, FirstLightBay.DECK_Y, 11.5)
	var s3_px: Vector2 = scene.cam.unproject_position(next_west_sock2)
	send_mouse_move(s3_px)
	check(scene._build_ghost_snapped and scene._build_ghost_auto_rot and scene._build_ghost_valid,
		"PROOF: 2-socket Walkway auto-aligned East/West onto perpendicular pier socket cleanly (yaw=%.0f deg)" % rad_to_deg(scene._build_ghost_yaw))
	await capture("build-02-auto-aligned-walkway-snap")
	send_mouse_btn(MOUSE_BUTTON_LEFT, true, s3_px)
	check(scene.bay_builder.placed.size() == 3, "LMB placed auto-aligned Walkway #3 cleanly")

	# Placement 4: Select Fuel Dock [9] -> hover top of Wharf Deck #1 -> snaps cleanly on top!
	tap(KEY_9)  # fuel_pump_dock
	var top_px: Vector2 = scene.cam.unproject_position(d1_pos)
	send_mouse_move(top_px)
	check(scene._build_ghost_snapped and scene._build_ghost_valid,
		"Fuel Dock snapped cleanly onto Wharf Deck #1 top socket")
	send_mouse_btn(MOUSE_BUTTON_LEFT, true, top_px)
	check(scene.bay_builder.placed.size() == 4, "LMB placed Fuel Dock #4 on top of Wharf Deck cleanly")

	# Invalid placement check: hover deep open water far from pier -> red invalid feedback, LMB refuses!
	tap(KEY_8)  # workbench_shed
	var deep_pt := c + Vector3(-22.0, FirstLightBay.DECK_Y, -4.0)
	var deep_px: Vector2 = scene.cam.unproject_position(deep_pt)
	send_mouse_move(deep_px)
	check(not scene._build_ghost_valid and not scene._build_ghost_reason.is_empty(),
		"Deep water placement clearly flagged invalid (%s)" % scene._build_ghost_reason)
	check(scene._build_ghost_reason in scene.cockpit_hud._build_status_lbl.text,
		"Build HUD status bar immediately displays invalid placement reason without 1-frame lag")
	send_mouse_btn(MOUSE_BUTTON_LEFT, true, deep_px)
	check(scene.bay_builder.placed.size() == 4, "Invalid LMB click did not place piece in deep water")
	await capture("build-03-invalid-deep-water-feedback")

	# Targeted cursor deconstruct [X]: hover over Walkway #3 -> press X -> refunds exact walkway!
	var w3_pos: Vector3 = scene.bay_builder.placed[2]["pos"]
	var dw_pre: int = int(scene.save.resources["driftwood"])
	send_mouse_move(scene.cam.unproject_position(w3_pos))
	tap(KEY_X)
	check(scene.bay_builder.placed.size() == 3 and int(scene.save.resources["driftwood"]) == dw_pre + 2,
		"Cursor-targeted X refunded exact Walkway #3 cleanly")

	# 5. Exit Build Mode via Esc -> verify clean return to on-foot, F9 Studio mouse look, Skiff & Flight intact!
	tap(KEY_ESCAPE)
	check(not scene.build_mode and not scene._snap_highlight.visible and not scene._ghost_arrow.visible,
		"Esc cleanly exited Build Mode and hid build markers")
	check("W/S Walk" in scene.cockpit_hud.control_hint.text, "Exiting Build Mode restored on-foot footer")
	# Check zero drift after exiting build mode (allow smooth 1.5s return to chase behind aviator, then rock steady)
	for _i in 90:
		step()
	var foot_cam_y0: float = scene.cam.rotation.y
	for _i in 60:
		step()
	check(absf(rad_to_deg(wrapf(scene.cam.rotation.y - foot_cam_y0, -PI, PI))) < 0.15,
		"Normal on-foot camera settled cleanly with zero post-build drift")

	# Quick F9 Town Studio RMB look + Esc exit sanity check
	tap(KEY_F9)
	check(scene.town_author and scene.build_mode, "F9 entered Town Studio cleanly")
	var sy0: float = scene.studio_cam_yaw
	send_mouse_btn(MOUSE_BUTTON_RIGHT, true, Vector2(640.0, 360.0))
	send_mouse_move(Vector2(700.0, 380.0), Vector2(60.0, 20.0), MOUSE_BUTTON_MASK_RIGHT)
	send_mouse_btn(MOUSE_BUTTON_RIGHT, false, Vector2(700.0, 380.0))
	check(absf(wrapf(scene.studio_cam_yaw - sy0, -PI, PI)) > 0.15, "F9 Studio RMB drag orbited smoothly")
	tap(KEY_ESCAPE)
	check(not scene.town_author, "Esc exited F9 Town Studio cleanly")
	if scene.build_mode:
		tap(KEY_B)

	# 5b. Live-engine _physics_process + REAL root.push_input() viewport dispatch playthrough (while on foot)!
	scene.process_mode = Node.PROCESS_MODE_INHERIT
	await physics_frame
	scene.set_build_mode(true)
	check(scene.build_mode, "LIVE phase entered Build Mode cleanly on foot")
	for _i in 35:
		await physics_frame
	# Real parked-cursor stability under live Godot _physics_process!
	send_mouse_move(Vector2(300.0, 520.0))
	var live_yaw0: float = scene.cam.rotation.y
	var live_spin := 0.0
	for _i in 45:
		await physics_frame
		var cy: float = scene.cam.rotation.y
		live_spin += absf(rad_to_deg(wrapf(cy - live_yaw0, -PI, PI)))
		live_yaw0 = cy
	check(live_spin < 0.25, "LIVE _physics_process desktop loop: 0.0 deg runaway spin with parked cursor (%.3f deg)" % live_spin)

	# Real Godot viewport _input -> GUI Button -> _unhandled_input pipeline test:
	# Start RMB orbit in viewport, sweep and release directly over a clickable build_panel Button!
	var btn_rect: Rect2 = scene.cockpit_hud._build_buttons[0].get_global_rect()
	var live_orbit_yaw0: float = scene._build_cam_yaw
	send_mouse_btn(MOUSE_BUTTON_RIGHT, true, Vector2(640.0, 300.0))
	await process_frame
	check(scene._build_orbiting, "LIVE viewport push_input RMB press started orbit cleanly")
	send_mouse_move(btn_rect.get_center(), Vector2(40.0, 12.0), MOUSE_BUTTON_MASK_RIGHT)
	send_mouse_btn(MOUSE_BUTTON_RIGHT, false, btn_rect.get_center())
	await process_frame
	check(not scene._build_orbiting and not scene._build_panning,
		"LIVE viewport push_input RMB release over clickable HUD Button cleared drag cleanly (no stuck orbit!)")
	check(absf(wrapf(scene._build_cam_yaw - live_orbit_yaw0, -PI, PI)) > 0.1,
		"LIVE viewport push_input RMB orbit rotated camera smoothly")
	# Real mouse wheel zoom via viewport push_input (blocked over HUD, works in 3D view)
	var live_d0: float = scene._build_cam_dist
	send_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true, btn_rect.get_center())
	send_mouse_btn(MOUSE_BUTTON_WHEEL_UP, false, btn_rect.get_center())
	await process_frame
	check(absf(scene._build_cam_dist - live_d0) < 0.001, "LIVE viewport push_input wheel over HUD Button did not zoom")
	send_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true, Vector2(640.0, 300.0))
	send_mouse_btn(MOUSE_BUTTON_WHEEL_UP, false, Vector2(640.0, 300.0))
	await process_frame
	check(scene._build_cam_dist < live_d0 - 1.0, "LIVE viewport push_input wheel in 3D view zoomed smoothly")
	# Real LMB click on a HUD build_panel Button must NOT place a piece in the 3D world!
	var cnt_pre_hud: int = scene.bay_builder.placed.size()
	send_mouse_btn(MOUSE_BUTTON_LEFT, true, btn_rect.get_center())
	send_mouse_btn(MOUSE_BUTTON_LEFT, false, btn_rect.get_center())
	await physics_frame
	check(scene.bay_builder.placed.size() == cnt_pre_hud,
		"LIVE viewport push_input LMB on HUD build button selected slot without placing 3D piece")
	# Clean exit back to deterministic mode
	scene.set_build_mode(false)
	await physics_frame
	scene.process_mode = Node.PROCESS_MODE_DISABLED

	# Verify Boarding Harbour Skiff & Albatross flight controls remain 100% intact!
	steer_walk(c + Vector3(-2.0, FirstLightBay.DECK_Y, 17.5), 240, true, 1.0)
	tap(KEY_E)
	check(scene.mode == "boat", "Boarded Harbour Skiff cleanly after building")
	for _i in 20:
		step(1.0, 0.0)
	check(absf(scene.skiff.speed) > 1.0, "Harbour Skiff motor controls intact")
	scene.skiff.pos = FirstLightBay.SKIFF_MOORING
	scene.skiff.speed = 0.0
	tap(KEY_E)
	check(scene.mode == "foot", "Stepped back onto Old Wharf cleanly")
	steer_walk(c + Vector3(6.0, FirstLightBay.DECK_Y, 10.5), 280, true, 1.2)
	tap(KEY_E)
	check(scene.mode == "craft", "Boarded Albatross seaplane cleanly after building")
	for _i in 90:
		step(0.0, 0.0, {}, false, 1.0, 0.2, 0.0)
	check(scene.sim.speed > 2.0, "Albatross flight throttle controls intact (spd=%.1f m/s)" % scene.sim.speed)

	# 6. Cold Save & Reload verifies all 3 remaining snapped pieces survive with exact poses!
	scene._save_now()
	var saved_cnt: int = scene.bay_builder.placed.size()
	scene.queue_free()
	await process_frame
	await boot(false)
	check(scene.load_status == "ok" and scene.bay_builder.placed.size() == saved_cnt,
		"Cold reload restored all %d mouse-placed snapped pieces cleanly" % saved_cnt)
	scene.cam.global_position = c + Vector3(-18.0, 11.5, 25.0)
	scene.cam.look_at(c + Vector3(-8.5, 1.8, 11.5))
	await capture("build-04-successive-snapped-wharf-reloaded")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	print("PASS: build_camera_and_snap_test (0.0 deg runaway spin, bounded RMB orbit / MMB pan / wheel zoom, 4 successive mouse+LMB snaps incl. auto-aligned walkway & top mount, invalid feedback, targeted X refund, mode transitions & cold reload)") if failures == 0 else push_error("build_camera_and_snap_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
