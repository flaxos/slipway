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
var save_path := "user://lanterns-replay-%d.json" % OS.get_process_id()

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

func tap(code: int) -> void:
	controls(0, 0, 0, {code: true})
	controls()

func steer(target: Vector3) -> float:
	var p: Vector3 = scene.sim.pos
	var bearing := atan2(target.x - p.x, -(target.z - p.z))
	return clampf(wrapf(bearing - scene.sim.yaw, -PI, PI) * 2.8, -1.0, 1.0)

func approach_water(target: Vector3, reach: float, towing := false) -> bool:
	for i in 60 * 105:
		var gap: float = scene.career.horizontal_distance(scene.sim.pos, target)
		if gap < reach and scene.sim.wet and scene.sim.speed < 11.7:
			return true
		var speed := minf(10.5 if towing else 12.5, maxf(3.0, gap * 0.28))
		var throttle := 0.0 if not scene.sim.wet or scene.sim.speed > speed else speed * (0.15 + speed * 0.00175) / 6.2
		controls(clampf((throttle - scene.sim.throttle) * 8.0, -1.0, 1.0), -0.37 if not scene.sim.wet else 0.0, steer(target))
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

func migrations() -> void:
	for leg in [C.Leg.GROTTO_RUN, C.Leg.BLINK_RUN, C.Leg.RETURN_RELIC, C.Leg.COMPLETE]:
		var old := C.new()
		old.leg = leg
		old.lift_working = leg != C.Leg.GROTTO_RUN
		old.clock = 89.0
		old.scrip = 225
		var data := old.record()
		data.erase(C.Lanterns.ID)
		data.erase("charter")
		data["version"] = 1
		var restored := C.new()
		check(restored.restore(data) and restored.leg == leg and restored.scrip == 225, "Migrate v1 leg %d" % leg)
		check(restored.mast_powered() == (leg == C.Leg.COMPLETE), "Legacy settlement unlock")
		if leg == C.Leg.BLINK_RUN:
			check(not restored.window_open() and is_equal_approx(restored.window_seconds(), 64.0), "Preserve active legacy tide phase")
		if leg == C.Leg.RETURN_RELIC:
			check(restored.cargo_mass() == S.MASS, "Preserve prepaid custody state")

func failure_fixtures() -> void:
	var c := C.new()
	c.leg = C.Leg.BLINK_RUN
	c.lift_working = true
	c.tick(C.CLOSE + 0.1)
	check(c.missed_windows == 1 and not c.window_open(), "Missed window counted once")
	c.tick(c.window_seconds() + 0.01)
	check(c.window_open(), "Next tide exposes the original pod")
	c.act(C.BLINK, 3.0, true)
	check(c.lanterns.tick_tow(DT, C.BLINK + Vector3(22, 0, 0)), "Overstretched tether breaks")
	check(c.lanterns.custody == S.Custody.FLOATING and c.lanterns.pod == C.BLINK, "Break leaves original pod afloat")
	c.tick(C.PERIOD)
	c.act(C.BLINK, 0, true)
	c.act(C.BLINK, 0, true)
	c.lanterns.tick_tow(1.0, C.BLINK)
	check(c.stow_pod(C.BLINK, 0, true) and c.cargo_mass() == S.MASS, "Reel and stow loads the aircraft")
	var light := preload("res://game/flight.gd").new()
	var laden := preload("res://game/flight.gd").new()
	laden.cargo_kg = c.cargo_mass()
	for i in 360:
		light.tick(DT, 1, 0, 0, false)
		laden.tick(DT, 1, 0, 0, false)
	check(light.speed > laden.speed, "Stowed weight changes acceleration")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		cue_recording = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, cue_recording)
		cue_recording.set_recording_active(true)
	migrations()
	failure_fixtures()
	start_scene()
	if "--lanterns-preview" not in OS.get_cmdline_user_args():
		check(false, "Run with --lanterns-preview")
		quit(1)
		return
	check(scene.no_save and scene.career.leg == C.Leg.LANTERNS_OFFER, "Normal scene starts its isolated preview")
	tap(KEY_F)
	check(scene.career.can_wait(scene.sim.pos, scene.sim.speed, scene.sim.wet), "Wait is offered before dusk")
	check(not scene.career.lanterns.can_hook(C.BLINK, 13, true, true), "Reject fast approach")
	tap(KEY_F)
	check(scene.career.lanterns.custody == S.Custody.SHOAL, "Out-of-range shot preserves custody")
	var departure: float = scene.career.clock
	route_contacts = 0
	dusk_flight()
	check(scene.sim.has_flown, "Depart under own power")
	check(approach_water(C.BLINK, 15.5), "Fly back, splash down and reach the pod under own control")
	print("Wren’s to Kettle flight: %.2f s simulated, %.1f m/s on final approach, %d shore contacts" % [
		scene.career.clock - departure, scene.sim.speed, route_contacts])
	check(route_contacts == 0, "Open-water route from Wren’s to the Kettle avoids the shore")
	# Wait afloat through a missed window if the arrival was late.
	for i in 60 * 135:
		if scene.career.window_open():
			break
		controls(-1.0, 0.14, 0.0)
	check(approach_water(C.BLINK, 15.5), "Reach the pod again after waiting")
	tap(KEY_F)
	check(scene.career.lanterns.custody == S.Custody.TOWED, "F attaches real line")
	var original_line: float = scene.career.lanterns.line
	var observed_tension := 0.0
	for i in 60 * 5:
		controls(clampf((0.45 - scene.sim.throttle) * 9.0, -1.0, 1.0), 0, steer(C.GROTTO))
		observed_tension = maxf(observed_tension, scene.career.lanterns.tension)
	check(scene.rope.visible and scene.rope.mesh.get_surface_count() == 1, "Attached line builds visible mesh")
	await capture("kettle-chase")
	tap(KEY_C)
	for i in 60:
		controls(0, 0, steer(C.GROTTO))
	await capture("kettle-postcard")
	tap(KEY_C)
	tap(KEY_F)
	check(scene.career.lanterns.reeling and scene.audio_cues.cues["winch"].playing, "F starts the winch and fires its cue")
	if cue_recording != null:
		await create_timer(0.20).timeout
	for i in 60 * 3:
		controls(0, 0, steer(C.GROTTO))
	check(scene.career.lanterns.line < original_line and observed_tension > 0.12, "Reeling shortens line and the moving load tensions it")
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Save physical tow")
	var loaded := C.new()
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	check(loaded.restore(payload) and loaded.lanterns.custody == S.Custody.TOWED and loaded.lanterns.pod.is_equal_approx(scene.career.lanterns.pod), "Cold tow position and custody")
	tap(KEY_G)
	check(scene.career.lanterns.custody == S.Custody.FLOATING, "Release leaves one floating pod")
	tap(KEY_F)
	check(scene.career.lanterns.custody == S.Custody.TOWED, "Reattach floating pod")
	var tow_departure: float = scene.career.clock
	route_contacts = 0
	check(approach_water(C.GROTTO, 19, true), "Tow home through real controls")
	check(route_contacts == 0, "Tow approach has clear water")
	print("Kettle to Wren’s tow: %.2f s simulated, %d shore contacts" % [scene.career.clock - tow_departure, route_contacts])
	var before: int = scene.career.scrip
	tap(KEY_F)
	check(scene.career.mast_powered() and scene.career.scrip == before + 135, "Tow settlement powers mast and pays once")
	if cue_recording != null:
		await create_timer(1.0).timeout
	check(scene.visitor.visible and scene.mast_lamps[0].visible and scene.mechanic.visible, "Harbour scene reflects settlement")
	var arrival_start: float = scene.career.visitor_started
	var approach_start: Vector3 = scene.visitor.position
	for i in 60 * 10:
		controls(-1.0, 0.22, steer(C.GROTTO))
	check(scene.visitor.position.distance_to(approach_start) > 10.0, "Visiting boat follows the mast in")
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Save during harbour arrival")
	var visitor_position: Vector3 = scene.visitor.position
	scene.queue_free()
	await process_frame
	start_scene()
	scene.load_career()
	scene.update_salvage_view(0.0)
	check(scene.visitor.position.is_equal_approx(visitor_position) and is_equal_approx(scene.career.visitor_started, arrival_start), "Reload resumes the same visitor arrival")
	for i in 60 * 28:
		controls()
	var berth: Vector3 = scene.visitor.position
	for i in 180:
		controls()
	check(scene.visitor.position == berth and is_equal_approx(scene.career.visitor_started, arrival_start), "Visiting boat stays berthed")
	tap(KEY_F)
	check(scene.career.scrip == before + 135, "Reload cannot settle pod again")
	if not capture_dir.is_empty():
		var channel := C.GROTTO + Vector3(-64, 0, 45)
		approach_water(channel, 3.5)
		for i in 60 * 9:
			controls(0.14 if scene.sim.throttle < 0.21 else 0.0, 0.0, steer(C.GROTTO + Vector3(-12, 0, -14)))
		await capture("grotto-chase")
		tap(KEY_C)
		for i in 70:
			controls(-0.2, 0, 0)
		await capture("grotto-postcard")
		approach_water(C.SLIP, 11.0)
		await capture("sea-slip")
	tap(KEY_B)
	check(scene.sim.pos.distance_to(C.SLIP) < 0.05, "Mechanic secures the plane at the slip")
	scene.career.leg = C.Leg.BLINK_RUN
	scene.career.lanterns.custody = S.Custody.FLOATING
	scene.career.lanterns.pod = C.SLIP
	tap(KEY_F)
	tap(KEY_R)
	check(scene.career.lanterns.custody == S.Custody.FLOATING and scene.sim.pos.distance_to(C.HOME) < 0.05, "Assisted tow drops the physical load before relocating")
	scene.career.leg = C.Leg.RETURN_RELIC
	scene.career.lanterns.custody = S.Custody.ABOARD
	tap(KEY_R)
	check(scene.sim.cargo_kg == S.MASS, "Assisted tow preserves stowed cargo")
	if cue_recording != null:
		cue_recording.set_recording_active(false)
		var clip := cue_recording.get_recording()
		check(clip != null and clip.data.count(0) < clip.data.size(), "Native mix contains audible signal")
		if clip != null:
			check(clip.save_to_wav(capture_dir.path_join("lanterns-cues.wav")) == OK, "Save native audio proof")
		AudioServer.remove_bus_effect(0, 0)
		cue_recording = null
	scene.free()
	await process_frame
	DirAccess.remove_absolute(save_path)
	print("Lanterns control replay: %d failures." % failures)
	quit(1 if failures else 0)
