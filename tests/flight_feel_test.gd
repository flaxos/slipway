extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const Region = Career.Region
const Service = Career.Service
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var cue_recording: AudioEffectRecord
var save_path := "user://flight-feel-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	# 1. Verify OceanSwell boundedness and cove shelter damping
	var max_open := 0.0
	var max_cove := 0.0
	for i in 120:
		var t := float(i) * 0.37
		max_open = maxf(max_open, absf(OceanSwell.height_at(Vector2(280.0 + i * 7.0, -520.0 - i * 5.0), t)))
		max_cove = maxf(max_cove, absf(OceanSwell.height_at(Vector2(0.0, 10.0), t)))
	check(max_open > 0.04 and max_open <= 0.22, "Open ocean swell is lively and bounded (%.3f m)" % max_open)
	check(max_cove < max_open * 0.5, "Harbour cove damps swell compared to open sea (%.3f vs %.3f)" % [max_cove, max_open])

	if not capture_dir.is_empty():
		cue_recording = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, cue_recording)
		cue_recording.set_recording_active(true)

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	if cue_recording != null:
		scene.audio_cues.process_mode = Node.PROCESS_MODE_ALWAYS
	await physics_frame
	await physics_frame

	# 2. Verify Blender hero aircraft GLBs loaded with distinct meshes & spinning propeller hubs
	var alba_meshes: Array = scene.albatross_model.find_children("*", "MeshInstance3D", true, false)
	var moth_meshes: Array = scene.moth_model.find_children("*", "MeshInstance3D", true, false)
	check(alba_meshes.size() >= 8, "Albatross hero GLB loaded sculpted geometry (%d batched meshes)" % alba_meshes.size())
	check(moth_meshes.size() >= 6, "Moth hero GLB loaded distinct sculpted geometry (%d batched meshes)" % moth_meshes.size())
	check(scene.propellers.size() == 3, "Hero models registered 2 Albatross + 1 Moth animated prop hubs (%d)" % scene.propellers.size())

	# Capture settled hero view of Albatross at Barnacle Jack's dock with new water & clouds
	for i in 18:
		tick()
	await capture("albatross-dock-hero")

	var prop_before: float = scene.propellers[0].rotation.z
	tick(0.5)
	check(scene.propellers[0].rotation.z > prop_before, "Propeller hubs rotate smoothly around forward axis")

	# 3. Accelerate onto the step -> verify step_pop, twin spray ribbons, audio beds
	var saw_step := false
	for i in 60 * 14:
		tick(1.0, 0.12, 0.0)
		if scene.sim.just_stepped:
			saw_step = true
		if scene.sim.on_step and scene.sim.speed > 22.0:
			break
	check(saw_step and scene.sim.on_step, "Albatross transitions onto the step with tactile step_pop")
	check(scene.step_spray_left.emitting and scene.step_spray_right.emitting, "Twin hull-step spray emitters fire on the step")
	check(scene.audio_cues.cues["engine_bed"].playing and scene.audio_cues.cues["water_bed"].playing, "Radial engine and planing water audio beds active")
	await capture("albatross-on-step")

	# 4. Lift off with Flash-Steam boost -> verify dynamic FOV kick, steam plume, wind bed, and banking
	for i in 60 * 7:
		tick(1.0, 0.85, 0.0, {}, true)
		if not scene.sim.wet and scene.sim.pos.y > 16.0:
			break
	check(not scene.sim.wet and scene.sim.has_flown, "Albatross lifts cleanly into flight")
	check(scene.cam.fov > 62.5, "Flash-Steam boost widens chase camera FOV (%.1f)" % scene.cam.fov)
	check(scene.exhaust.emitting, "Flash-Steam boost fires twin exhaust plumes")
	check(scene.audio_cues.cues["wind_bed"].playing, "Airspeed wind-in-struts audio bed active aloft")

	# Bank into a sustained right turn -> verify expressive roll & wingtip vapor trails
	for i in 65:
		tick(0.4, 0.15, 0.9, {}, false)
	check(absf(scene.sim.roll) > 0.35, "Airborne turn banks expressively (%.2f rad)" % scene.sim.roll)
	check(scene.wing_vapor_left.emitting and scene.wing_vapor_right.emitting, "Banked turn triggers wingtip vapor trails")
	await capture("albatross-banked-flight")

	# Release turn -> verify gentle self-leveling
	var peak_roll: float = absf(float(scene.sim.roll))
	for i in 45:
		tick(0.2, 0.10, 0.0, {}, false)
	check(absf(scene.sim.roll) < peak_roll * 0.45, "Bank smoothly self-levels on release (%.2f -> %.2f)" % [peak_roll, absf(scene.sim.roll)])

	# 5. Landing quality grading: smooth flared touchdown vs heavy dive splashdown
	scene.sim = Flight.new()
	scene.sim.pos = Vector3(45, 1.6, -160)
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 32.0
	scene.sim.pitch = 0.14
	scene.sim.vs = -1.2
	scene.sim.throttle = 0.15
	var smooth_seen := false
	for i in 120:
		tick(-0.3, 0.25, 0.0)
		if scene.sim.landing_grade == "Smooth splashdown":
			smooth_seen = true
			break
	check(smooth_seen and scene.landing_badge_time > 0.0 and not scene.landing_badge_heavy,
		"Gentle touchdown grades as Smooth splashdown with calm HUD badge")

	scene.sim = Flight.new()
	scene.sim.pos = Vector3(60, 4.5, -180)
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 46.0
	scene.sim.vs = -8.5
	scene.sim.throttle = 0.0
	var heavy_seen := false
	for i in 120:
		tick(-1.0, -0.35, 0.0)
		if scene.sim.landing_grade == "Heavy splashdown":
			heavy_seen = true
			break
	check(heavy_seen and scene.landing_badge_heavy, "Steep fast touchdown grades as Heavy splashdown")
	if cue_recording != null:
		await create_timer(0.55).timeout

	# 6. Switch to Moth and capture hero courier silhouette + Kiln dusk water check
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.service.accept(Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.service.active = Service.MOTH
	scene.career.service.parked = {"id": Service.ALBATROSS, "berth": Service.WATER, "steam": 1.0}
	scene.career.clock = 188.0
	scene.sim = Flight.new()
	scene.sim.pos = Service.STAFF_SLIP + Vector3(-12, 16, 28)
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 38.0
	scene.sim.throttle = 0.65
	scene.sim.yaw = -0.85
	scene.sim.roll = 0.34
	scene.landing_badge_time = 0.0
	for i in 22:
		tick(0.3, 0.08, -0.55)
	check(scene.moth_model.visible and not scene.albatross_model.visible, "Moth hero model displays cleanly when active")
	await capture("moth-hero-flight")

	# Kiln dusk painterly water check (verifying polka-dot grid is gone)
	scene.career.kiln.start()
	scene.career.kiln.deliver(scene.career.clock - Career.Kiln.REBUILD_SECONDS - 5.0)
	scene.career.service.active = Service.ALBATROSS
	scene.career.clock = 248.0
	scene.sim = Flight.new()
	scene.sim.pos = Region.KILN_MOUTH + Vector3(38, 12, 8)
	scene.sim.wet = false
	scene.sim.speed = 34.0
	scene.sim.yaw = PI * 0.5
	for i in 28:
		tick(0.2, 0.0, 0.0)
	await capture("kiln-dusk-water")

	if cue_recording != null:
		await create_timer(0.4).timeout
		cue_recording.set_recording_active(false)
		var mix := cue_recording.get_recording()
		check(mix != null and mix.data.count(0) < mix.data.size(), "P2 native mixer captured rich soundscape signal")
		if mix != null:
			check(mix.save_to_wav(capture_dir.path_join("p2-flight-mix.wav")) == OK, "Save P2 native mixer recording")
		AudioServer.remove_bus_effect(0, 0)

	for player in scene.audio_cues.cues.values():
		player.stop()
	DirAccess.remove_absolute(save_path)
	scene.free()
	await process_frame
	print("P2 flight feel & art suite: %d failures." % failures)
	quit(0 if failures == 0 else 1)
