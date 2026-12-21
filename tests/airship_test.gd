extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Passage = Career.Passage
const Service = Career.Service
const DT := 1.0 / 60.0
var scene
var failures := 0
var bumps := 0
var output := ""
var save_path := "user://airship-replay-%d.json" % OS.get_process_id()
var recorder: AudioEffectRecord

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func tick(power := 0.0, lift := 0.0, turn := 0.0, keys := {}) -> void:
	scene.step_controls(DT, power, lift, turn, false, keys)
	if scene.career.passage.impact:
		bumps += 1

func press(code: int) -> void:
	tick(0, 0, 0, {code: true})
	tick()

func reload() -> void:
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Write an isolated logbook")
	scene.career = Career.new()
	scene.load_career()
	tick()

func capture(id: String) -> void:
	if output.is_empty():
		return
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 " + id)
	if frame != null:
		check(frame.save_png(output.path_join(id + ".png")) == OK, "Capture " + id)
	print(id, ": ", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " rendered primitives")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			output = arg.trim_prefix("--captures=")
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	if not output.is_empty():
		recorder = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, recorder)
		recorder.set_recording_active(true)
		scene.audio_cues.process_mode = Node.PROCESS_MODE_ALWAYS
	scene.save_path = save_path
	await physics_frame
	await physics_frame
	check(scene.no_save and scene.career.passage.berth == Passage.CROWN and scene.career.service.staffed(),
		"Normal launcher opens the disposable Crown approach")
	var prior: Dictionary = scene.career.record()
	prior.erase("crown_passage")
	var legacy := Career.new()
	check(legacy.restore(prior) and legacy.passage.berth == Passage.CROWN and not legacy.passage.owned,
		"Migrate a two-boat logbook with the unclaimed tender at Crown")
	legacy.service.rescue = Service.Rescue.AVAILABLE
	prior = legacy.record()
	prior["crown_passage"]["owned"] = true
	check(not Career.new().restore(prior), "A save cannot claim an airship before the staffed berth")
	for i in 60:
		tick(0, 0.55)
		if scene.career.passage.capture_status(scene.sim, scene.career.clock).is_empty():
			break
	check(scene.career.passage.capture_status(scene.sim, scene.career.clock).is_empty(), "Fly into the fixed Crown capture funnel")
	await capture("crown-rendezvous")
	press(KEY_Y)
	check(scene.career.passage.occupied() and scene.career.passage.owned and scene.career.passage.boat_id == Service.ALBATROSS,
		"Hook the only active flying boat and earn Cormorant")
	check(scene.career.service.parked.get("id") == Service.MOTH, "Moth remains in the reserved cliff hangar")
	reload()
	check(scene.career.passage.occupied() and scene.career.passage.berth == Passage.CROWN, "Reload while latched and moored at Crown")
	if recorder != null:
		await create_timer(0.45).timeout
	press(KEY_L)
	check(scene.career.passage.occupied(), "Launch is interlocked while on a mast")
	press(KEY_U)
	check(not scene.career.passage.moored() and scene.career.passage.occupied(), "Cast off with the boat on the trapeze")
	var start: float = scene.career.clock
	check(sail_to(Vector3(-92, 72, -492), 26.0, 24.0), "Helm the airship across the Crown reach")
	print("Crown departure transit: %.2f s, %s, %.1f km/h" % [scene.career.clock - start, scene.career.passage.pos, scene.career.passage.speed * 3.6])
	check(bumps == 0 and scene.career.passage.launch_status().is_empty(), "Reach steady launch speed under hand controls")
	# Use an actual active charter slot as cargo proof: the deck transfer
	# carries the same single manifest and does not settle it.
	check(scene.career.take_charter(Career.Charter.MAIL, Career.GROTTO, 0.0, true), "Load isolated cargo fixture on the active boat")
	press(KEY_L)
	check(not scene.career.passage.occupied() and scene.sim.cargo_kg == 260.0 and scene.sim.pos.y < Passage.STEAM_LIMIT,
		"Launch Albatross below the steam band with its charter cargo")
	await capture("launch-below-the-envelope")
	if recorder != null:
		await create_timer(0.38).timeout
	reload()
	check(not scene.career.passage.occupied() and not scene.career.passage.moored() and scene.career.cargo_mass() == 260.0,
		"Cold reload keeps independent carrier and aircraft positions and cargo")
	check(scene.career.passage.speed > 19.0, "Carrier continues on the same recovery course")
	var fast := preload("res://game/flight.gd").new()
	fast.pos = scene.career.passage.hook_position() - scene.career.passage.heading() * 3.0
	fast.wet = false
	fast.yaw = scene.career.passage.yaw
	fast.speed = 68.0
	check(not scene.career.passage.capture_status(fast, scene.career.clock + 2.0).is_empty(), "Fast closure must wave off")
	fast.speed = scene.career.passage.speed + 4.0
	fast.yaw += PI / 2
	check(not scene.career.passage.capture_status(fast, scene.career.clock + 2.0).is_empty(), "Misaligned flying boat must wave off")
	var trial := Passage.new()
	trial.berth = ""
	trial.pos = Passage.WREN_POS
	trial.yaw = Passage.WREN_YAW
	trial.speed = 14.0
	check(not trial.mooring_status(Passage.WREN).is_empty(), "Fast carrier cannot claim Wren’s mast")
	trial.speed = 0.0
	trial.yaw = Passage.CROWN_YAW
	check(not trial.mooring_status(Passage.WREN).is_empty(), "Wrong bearing cannot claim Wren’s mast")

	for i in 60 * 8:
		var rig: Vector3 = scene.career.passage.hook_position()
		var height_error: float = rig.y - scene.sim.pos.y
		var yaw_error := wrapf(atan2(rig.x - scene.sim.pos.x, scene.sim.pos.z - rig.z) - scene.sim.yaw, -PI, PI)
		var nose := clampf(0.31 + height_error * 0.072 - scene.sim.vs * 0.10, -0.85, 1.0)
		tick(0 if scene.sim.speed < 37 else -0.12, nose, clampf(yaw_error * 1.5, -0.58, 0.58))
		if scene.career.passage.capture_status(scene.sim, scene.career.clock).is_empty():
			break
	print("Recovery cue: ", scene.career.passage.capture_status(scene.sim, scene.career.clock),
		" plane ", scene.sim.pos, " hook ", scene.career.passage.hook_position(), " speed ", scene.sim.speed)
	check(scene.career.passage.capture_status(scene.sim, scene.career.clock).is_empty(), "Match the moving trapeze under aircraft controls")
	await capture("trapeze-relative-motion")
	press(KEY_Y)
	check(scene.career.passage.occupied() and scene.career.passage.caught_underway
		and scene.career.charter.accepted == Career.Charter.MAIL and scene.career.scrip == 0,
		"Catch underway, take the helm and keep the same unpaid manifest")
	if recorder != null:
		await create_timer(0.59).timeout
	reload()
	check(scene.career.passage.occupied() and not scene.career.passage.moored(), "Reload with Albatross latched underway")
	check(sail_to(Vector3(-65, Passage.WREN_POS.y, Passage.WREN_POS.z + 6), 26.0, 17.0),
		"Sail into Wren’s outer basin")
	check(moor_wren(), "Make a slow lined-up approach and secure Wren’s mast")
	await capture("cormorant-moored-at-wrens")
	if not output.is_empty():
		press(KEY_C)
		for i in 90:
			tick()
		await capture("cormorant-broadside")
		press(KEY_C)
	reload()
	check(scene.career.passage.berth == Passage.WREN and scene.career.passage.delivered_to_wren
		and scene.career.passage.boat_id == Service.ALBATROSS, "Reload Wren’s occupied high mast and stowed Albatross")
	check(scene.career.service.parked.get("id") == Service.MOTH and scene.career.service.parked.get("berth") == Service.HANGAR,
		"Cliff hangar remains occupied by the other named vessel")
	check(scene.career.charter.accepted == Career.Charter.MAIL and scene.career.cargo_mass() == 260.0, "Unsettled cargo returns in the original hold")
	press(KEY_B)
	check(not scene.career.passage.occupied() and scene.career.passage.berth == Passage.WREN \
		and scene.sim.wet and scene.sim.pos.distance_to(Service.STAFF_SLIP) < 1.0,
		"Lower the flying boat to Wren’s slip and leave Cormorant at its mast")
	reload()
	check(not scene.career.passage.occupied() and scene.career.passage.berth == Passage.WREN, "Cold reload of a detached boat and an occupied Wren’s berth")
	press(KEY_Y)
	check(scene.career.passage.occupied() and scene.career.passage.berth == Passage.WREN \
		and scene.career.cargo_mass() == 260.0, "Iona hoists the same flying boat to the berthed carrier")
	check(bumps == 0, "Passage clears the terrain and both harbour approaches")

	if recorder != null:
		recorder.set_recording_active(false)
		var sound := recorder.get_recording()
		check(sound != null and sound.data.count(0) < sound.data.size(), "Record an audible Godot mix from launch and recovery")
		if sound != null:
			check(sound.save_to_wav(output.path_join("rig-and-engine.wav")) == OK, "Write the native audio proof")
		AudioServer.remove_bus_effect(0, 0)
		recorder = null
	DirAccess.remove_absolute(save_path)
	for player in scene.audio_cues.cues.values():
		player.stop()
	scene.free()
	await process_frame
	print("Crown S3: %d failures." % failures)
	quit(0 if failures == 0 else 1)

func sail_to(target: Vector3, reach: float, requested_speed: float) -> bool:
	var passage = scene.career.passage
	if not passage.occupied():
		return false
	for i in 60 * 70:
		var gap: Vector3 = target - passage.pos
		if Vector2(gap.x, gap.z).length() < reach and absf(gap.y) < 6.0:
			return true
		var error := wrapf(atan2(gap.x, -gap.z) - passage.yaw, -PI, PI)
		var turn := clampf(error * 2.2 - passage.turn_rate * 1.65, -1.0, 1.0)
		var desired := requested_speed * maxf(0.0, cos(error))
		var power := clampf((desired / Passage.MAX_SPEED - passage.throttle) * 5.0, -1.0, 1.0)
		var lift := clampf(gap.y * 0.20 - passage.heave * 0.26, -0.73, 0.73)
		tick(power, lift, turn)
	return false

func moor_wren() -> bool:
	var passage = scene.career.passage
	if not passage.occupied():
		return false
	var staging := Passage.WREN_POS - Vector3(70, 0, 0)
	if not sail_to(staging, 11.0, 10.0):
		return false
	for i in 60 * 85:
		if passage.mooring_status(Passage.WREN).is_empty():
			break
		var gap: Vector3 = Passage.WREN_POS - passage.pos
		var heading_bias := clampf(gap.z * 0.045, -0.34, 0.34)
		var error := wrapf(Passage.WREN_YAW + heading_bias - passage.yaw, -PI, PI)
		var desired := clampf(gap.x * 0.29, -3.0, 13.0) * maxf(0.0, cos(error))
		tick(clampf((desired / Passage.MAX_SPEED - passage.throttle) * 5.0, -1.0, 1.0),
			clampf(gap.y * 0.2 - passage.heave * 0.26, -0.7, 0.7),
			clampf(error * 2.3 - passage.turn_rate * 1.65, -1.0, 1.0))
	print("Mooring cue: ", passage.mooring_status(Passage.WREN), " pose ", passage.pos, " speed ", passage.speed)
	press(KEY_U)
	return passage.berth == Passage.WREN and passage.occupied()
