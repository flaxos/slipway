extends SceneTree

const C = preload("res://game/career.gd")
const S = C.Lanterns
const Lagoon = preload("res://game/lagoon.tscn")
const DT := 1.0 / 60.0
var failures := 0
var route_contacts := 0
var scene
var capture_dir := ""
var cue_recording: AudioEffectRecord
var save_path := "user://opening-replay-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func start_scene() -> void:
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	if cue_recording != null:
		scene.audio_cues.process_mode = Node.PROCESS_MODE_ALWAYS

func controls(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)
	if scene.sim.impact_speed > 0.0:
		route_contacts += 1
		if route_contacts < 5: print("Opening contact ", scene.sim.pos, " leg ", scene.career.leg)

func tap(code: int) -> void:
	controls(0, 0, 0, {code: true})
	controls()

func steer(target: Vector3) -> float:
	var p: Vector3 = scene.sim.pos
	var bearing := atan2(target.x - p.x, -(target.z - p.z))
	return clampf(wrapf(bearing - scene.sim.yaw, -PI, PI) * 2.8, -1.0, 1.0)

func approach_water(target: Vector3, reach: float, towing := false) -> bool:
	for i in 60 * 65:
		var gap: float = scene.career.horizontal_distance(scene.sim.pos, target)
		if gap < reach and scene.sim.wet and scene.sim.speed < 11.7:
			return true
		var speed := minf(10.5 if towing else 12.5, maxf(3.0, gap * 0.28))
		var throttle := 0.0 if not scene.sim.wet or scene.sim.speed > speed else speed * (0.15 + speed * 0.00175) / 6.2
		controls(clampf((throttle - scene.sim.throttle) * 8.0, -1.0, 1.0), -0.37 if not scene.sim.wet else 0.0, steer(target))
	print("Missed water approach ", target, " actual ", scene.sim.pos)
	return false

func dusk_flight() -> void:
	# Use the east-to-west water run, then shed speed on the open side of the buoy.
	var approach := Vector3(-470, 0.9, -366)
	for i in 60 * 23:
		controls(1.0, 0.90, steer(approach), {}, scene.sim.wet and scene.sim.speed > 15.0)
		if scene.sim.has_flown:
			break
	# Hold the departure track until slow. Turning toward the buoy at
	# touchdown speed cuts into the shoal and the western soundings jetty.
	for i in 60 * 25:
		controls(-1.0, -0.55 if not scene.sim.wet else 0.18, steer(approach))
		if scene.sim.wet and scene.sim.speed < 10.0:
			break

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func cruise(target: Vector3, reach: float) -> bool:
	for i in 60 * 50:
		if not scene.sim.wet and scene.career.horizontal_distance(scene.sim.pos, target) < reach:
			return true
		var nose := 0.94 if scene.sim.wet else clampf((32.0 - scene.sim.pos.y - 2.1 * scene.sim.vs) * 0.052 + 0.23, -0.85, 0.9)
		controls(1.0 if scene.sim.wet or scene.sim.speed < 44 else -0.23, nose, steer(target), {}, scene.sim.wet and scene.sim.speed > 23.0)
	return false

func pair(id: String) -> void:
	await capture(id + "-chase")
	tap(KEY_C)
	for i in 27:
		controls()
	await capture(id + "-postcard")
	tap(KEY_C)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		cue_recording = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, cue_recording)
		cue_recording.set_recording_active(true)
	start_scene()
	await physics_frame
	await physics_frame
	check(scene.career.leg == C.Leg.LOAD and scene.sim.pos.distance_to(C.HOME) < 1, "Fresh Jack’s departure")
	tap(KEY_F)
	for i in 60 * 45:
		if scene.career.can_act(scene.sim.pos, scene.sim.speed, scene.sim.wet):
			break
		var nose := 0.90 if scene.sim.wet else clampf((30.0 - scene.sim.pos.y - 2 * scene.sim.vs) * 0.05 + 0.25, -0.85, 0.95)
		controls(1.0 if scene.sim.wet or scene.sim.speed < 45 else -0.22, nose, steer(C.CROWN), {}, scene.sim.wet and scene.sim.speed > 23.0)
		if i == 720:
			await pair("jack-dawn")
			if cue_recording != null:
				await create_timer(0.6).timeout
	tap(KEY_F)
	check(scene.career.leg == C.Leg.GROTTO_RUN, "Airborne Crown handoff gives the regulator")
	check(cruise(Vector3(69, 29, -446), 32.0), "Turn through open air east of the relay")
	var south := Vector3(92, 0.9, -282)
	for i in 60 * 12:
		if scene.sim.wet:
			break
		controls(-1, -0.53, steer(south))
	check(approach_water(Vector3(64, 0.9, -309), 17), "Land and slow in open water off Wren’s")
	if cue_recording != null:
		await create_timer(0.65).timeout
	check(approach_water(Vector3(82, 0.9, -320), 7), "Taxi to the lift handoff")
	tap(KEY_F)
	check(scene.career.leg == C.Leg.LANTERNS_OFFER, "Install the regulator in the same career")
	for i in 60 * 9:
		controls(-1)
	tap(KEY_J)
	check(scene.board_view.visible and scene.board_view.rows[1].text.contains("Dusk tide"), "Board briefs peaceful dusk tide and handoff")
	if not capture_dir.is_empty():
		await process_frame
		check(scene.board_view.get_global_rect().end.y <= 720 and scene.hud_panel.get_global_rect().end.x <= 1280, "Board and HUD fit 1280×720")
	tap(KEY_ENTER)
	check(scene.career.leg == C.Leg.BLINK_RUN, "Board accepts the existing Lanterns job")
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Checkpoint departure before the tide")
	tap(KEY_T)
	for i in 60 * 75:
		controls()
	check(scene.career.missed_windows >= 1, "Miss a window with the same recoverable pod")
	scene.career = C.new()
	scene.load_career()
	while scene.career.window_seconds() > 55.0:
		controls(-1)
	var departure := Vector3(-470, 0.9, -366)
	for i in 60 * 18:
		if absf(steer(departure)) < 0.09:
			break
		controls(-1, 0, steer(departure))
	dusk_flight()
	check(approach_water(Vector3(-128, 0.9, -343), 12), "Line up south of the rising shelf")
	var lee := Vector3(-127, 0.9, -354)
	check(approach_water(lee, 11.0), "Stop south of the exposed pod without crossing its shelf")
	var open_water := Vector3(25, 0.9, -348)
	for i in 60 * 15:
		if absf(steer(open_water)) < 0.12 and scene.sim.speed < 2.7:
			break
		controls(-1, 0, steer(open_water))
	for i in 60 * 135:
		if scene.career.window_open():
			break
		controls(-1)
	check(scene.career.lanterns.can_hook(scene.sim.pos, scene.sim.speed, scene.sim.wet, scene.career.window_open()), "Approach the exposed pod from clear water")
	tap(KEY_F)
	for i in 60 * 5:
		controls(clampf((0.43 - scene.sim.throttle) * 9.0, -1.0, 1.0), 0, steer(open_water))
	check(scene.career.lanterns.custody == S.Custody.TOWED and scene.rope.visible, "Physical line carries the dusk load")
	await pair("loaded-tow")
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Checkpoint the physical tow")
	scene.career = C.new()
	scene.load_career()
	controls()
	check(scene.career.lanterns.custody == S.Custody.TOWED, "Cold-load the same tow")
	# Exercise assisted recovery against the disposable checkpoint, then resume the same tow.
	tap(KEY_R)
	check(scene.career.lanterns.custody == S.Custody.FLOATING and scene.career.scrip == 90,
		"Assisted recovery leaves the unpaid archive afloat")
	scene.career = C.new()
	scene.load_career()
	controls()
	tap(KEY_G)
	check(scene.career.lanterns.custody == S.Custody.FLOATING, "Recover from a dropped load")
	tap(KEY_F)
	check(approach_water(Vector3(85, 0.9, -332), 7, true), "Tow the load back to Wren’s")
	tap(KEY_F)
	if not scene.career.mast_powered():
		for i in 60 * 8:
			controls(-1)
		tap(KEY_F)
	check(scene.career.mast_powered() and scene.career.scrip == 225, "Wren lights the mast and settles once")
	await pair("wrens-night")
	tap(KEY_F)
	check(scene.career.scrip == 225 and scene.career.dispatch_sent, "Repeated handoff starts the courier, never a second salvage payment")
	for i in 60 * 33:
		controls(-1)
	check(scene.career.dispatch_paid and scene.career.scrip == 270, "First post-restoration job runs on the same career clock")
	check(route_contacts == 0, "Fresh opening route clears solid shoreline")
	print("Opening replay: %d shore contacts, %d failures." % [route_contacts, failures])
	if cue_recording != null:
		await create_timer(0.7).timeout
		cue_recording.set_recording_active(false)
		var recording := cue_recording.get_recording()
		check(recording != null and recording.data.size() > 16000, "Native mixer captured working effects")
		if recording != null:
			recording.save_to_wav(capture_dir.path_join("opening-mix.wav"))
	DirAccess.remove_absolute(save_path)
	quit(0 if failures == 0 else 1)
