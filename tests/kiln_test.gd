extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Region = Career.Region
const Kiln = Career.Kiln
const Tether = Career.Lanterns
const DT := 1.0 / 60.0

var scene
var failures := 0
var contacts := 0
var capture_dir := ""
var save_path := "user://kiln-proof-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)
	if scene.sim.impact_speed > 0.0:
		contacts += 1
		if contacts <= 12:
			print("contact ", contacts, " at ", scene.sim.pos, " speed ", scene.sim.impact_speed)

func tap(code: int) -> void:
	tick(0, 0, 0, {code: true})
	tick()

func face(target: Vector3) -> float:
	return atan2(target.x - scene.sim.pos.x, scene.sim.pos.z - target.z)

func steer(target: Vector3) -> float:
	return clampf(wrapf(face(target) - scene.sim.yaw, -PI, PI) * 2.2, -1.0, 1.0)

func gap(target: Vector3) -> float:
	return scene.career.horizontal_distance(scene.sim.pos, target)

func cruise(target: Vector3, radius: float) -> bool:
	for i in 60 * 95:
		if gap(target) < radius and not scene.sim.wet:
			return true
		var nose := 1.0 if scene.sim.wet else clampf((34.0 - scene.sim.pos.y - scene.sim.vs * 2.1) * 0.052 + 0.23, -0.9, 0.9)
		var power := 1.0 if scene.sim.speed < 43.0 or scene.sim.wet else -0.38
		tick(power, nose, steer(target), {}, scene.sim.wet and scene.sim.speed > 22.0)
	push_error("Cruise target %s, final at %s" % [target, scene.sim.pos])
	return false

func splash(towards: Vector3) -> bool:
	for i in 60 * 14:
		if scene.sim.wet:
			return true
		tick(-1.0, -0.62, steer(towards))
	return false

func water(target: Vector3, radius: float, timeout := 48) -> bool:
	for i in 60 * timeout:
		if gap(target) < radius and scene.sim.wet and scene.sim.speed < 8.0:
			return true
		var wanted := clampf(gap(target) * 0.23, 2.7, 10.5)
		var throttle := wanted * (0.15 + wanted * 0.00175) / 6.2 if scene.sim.wet and scene.sim.speed <= wanted else 0.0
		tick(clampf((throttle - scene.sim.throttle) * 7.0, -1, 1), -0.48 if not scene.sim.wet else 0.0, steer(target))
	push_error("Water target %s, final at %s, speed %.1f" % [target, scene.sim.pos, scene.sim.speed])
	return false

func reload() -> void:
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Write isolated world and flight")
	scene.career = Career.new()
	scene.load_career()
	tick()

func capture(name: String, target: Vector3, offset: Vector3) -> void:
	if capture_dir.is_empty():
		return
	scene.cam.position = scene.sim.pos + offset
	scene.cam.look_at(target)
	for i in 15:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 " + name)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(name + ".png")) == OK, "Capture " + name)
	print("%s: %d rendered primitives" % [name, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func choose(key: int) -> void:
	tap(KEY_J)
	tap(KEY_8)
	tap(key)

func start_scene() -> void:
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	check(scene.no_save and scene.career.can_start_kiln(), "Normal launcher opens the disposable Kiln Bay offer")

func prepare() -> void:
	var migrated: Dictionary = scene.career.record()
	migrated.erase("kiln_recovery")
	var older := Career.new()
	check(older.restore(migrated) and older.can_start_kiln() and not older.kiln.accepted, "Completed S5 logbook receives an opt-in job")
	choose(KEY_X)
	check(not scene.career.kiln.active() and not scene.kiln_bay.cradle.visible, "Decline keeps the engine in the wreck")
	tap(KEY_ESCAPE)
	choose(KEY_8)
	check(scene.career.kiln.active() and scene.kiln_bay.cradle.visible, "Explicitly accept the peaceful wreck recovery")
	choose(KEY_X)
	tap(KEY_ESCAPE)
	check(not scene.career.kiln.active() and scene.kiln_bay.cradle.visible, "Stand down leaves the same cradle recoverable")
	choose(KEY_8)
	tap(KEY_1)
	check(scene.career.charter.accepted == Career.Charter.NONE, "An accepted wreck job excludes other piloted manifests")
	reload()
	check(scene.career.kiln.active() and scene.career.kiln.tow.pod == Region.KILN_WRECK, "One cradle survives cold reload")
	check(Kiln.wind(Region.KILN_VENT + Vector3.UP * 55, 199.0).y > 3.0
		and Kiln.wind(Region.KILN_MOUTH, 199.0).length() < 0.01, "The rim lifts a climbing aircraft and the marked water stays calm")

func fly_in() -> void:
	var start: float = scene.career.clock
	check(cruise(Region.KILN_GATE, 33.0), "Take off from Wren’s east slip and fly through the pilot gate")
	check(cruise(Region.KILN_MOUTH, 184.0), "Line up from the western approach to the caldera mouth")
	await capture("kiln-mouth", Region.KILN_WRECK + Vector3(23, 20, -35), Vector3(-20, 10, 19))
	check(splash(Region.KILN_WRECK + Vector3(180, 0, 1)), "Make a real low-water approach between the pilot lights")
	check(water(Region.KILN_WRECK + Vector3(14, 0, 0), 5.0, 55), "Taxi past the cradle into position to tow it east")
	print("Wren’s to Kiln Bay: %.2f simulated seconds, %d contacts." % [scene.career.clock - start, contacts])

func tow_home() -> void:
	tap(KEY_F)
	check(scene.career.kiln.tow.custody == Tether.Custody.TOWED and scene.rope.visible, "Hook the actual engine cradle and render the line")
	var point: Vector3 = scene.career.kiln.tow.pod
	tap(KEY_G)
	reload()
	check(scene.career.kiln.tow.custody == Tether.Custody.FLOATING and scene.career.kiln.tow.pod.is_equal_approx(point)
		and not scene.rope.visible, "Release and reload keep the cradle at its actual position")
	tap(KEY_F)
	check(scene.career.kiln.tow.line > 8.0, "Leave a visible working span before reeling")
	var start: float = scene.career.clock
	var taut := false
	for i in 60 * 55:
		var tow = scene.career.kiln.tow
		if scene.career.kiln.at_crane(scene.sim.pos, scene.sim.speed, scene.sim.wet):
			break
		var target := Region.KILN_SLIP
		var power := 0.39 if gap(target) > 17.0 else 0.12
		tick(clampf((power - scene.sim.throttle) * 9.0, -1, 1), 0.0, steer(target))
		if not taut and tow.tension > 0.20 and scene.career.horizontal_distance(point, tow.pod) > 8.0:
			taut = true
			await capture("brindle-engine-tow", scene.sim.pos.lerp(tow.pod, 0.48) + Vector3.UP * 1.7, Vector3(0, 10, 22))
			tap(KEY_F)
			check(scene.career.kiln.tow.reeling, "F starts the real winch")
			reload()
			check(scene.career.kiln.tow.custody == Tether.Custody.TOWED and scene.rope.visible,
				"An underway reload keeps physical tow custody")
	check(taut and scene.career.kiln.at_crane(scene.sim.pos, scene.sim.speed, scene.sim.wet), "Pull the engine all the way into Ada’s berth")
	print("Engine tow: %.2f simulated seconds, %d total contacts." % [scene.career.clock - start, contacts])
	tap(KEY_F)
	check(scene.career.kiln.delivered() and scene.career.scrip == Kiln.PAY and not scene.rope.visible
		and not scene.kiln_bay.cradle.visible and not scene.kiln_service_available(), "Crane settlement consumes one load and schedules workshop time")
	reload()
	tap(KEY_F)
	tap(KEY_H)
	check(scene.career.scrip == Kiln.PAY and scene.career.recovery_mooring != Region.KILN_ID, "Reload and early service cannot repeat settlement or skip fitting")
	for i in 60 * 20:
		if scene.kiln_service_available():
			break
		tick(-1.0, 0.0, 0.0)
	check(scene.kiln_service_available() and scene.kiln_bay.lit_windows.visible, "Real clock opens the workshop and lights its windows")
	reload()
	scene.sim.steam = 0.2
	tap(KEY_H)
	check(scene.career.recovery_mooring == Region.KILN_ID and scene.sim.steam > 0.999, "Workshop provides a useful steam top-up and local tow berth")
	var tied: Vector3 = scene.kiln_bay.tender.position
	for i in 60 * 14:
		tick()
	check(tied.distance_to(scene.kiln_bay.tender.position) > 20.0, "Restored Brindle actually leaves the quay")
	await capture("adas-works", Region.KILN_SLIP + Vector3(31, 8, -33), Vector3(-15, 16, 36))
	reload()
	tap(KEY_R)
	check(gap(Region.KILN_SLIP) < 1.0 and scene.career.scrip == Kiln.PAY and scene.kiln_bay.lit_windows.visible,
		"Cold tow recovery reaches the restored slip with the original settlement")
	check(contacts == 0, "Approach, landing, engine tow and recovery stay clear of solid terrain")

func check_impact() -> void:
	scene.sim = Flight.new()
	scene.sim.wet = false
	scene.sim.pos = Region.KILN_SLIP + Vector3(10, -0.12, 7)
	scene.sim.speed = 69.0
	scene.sim.yaw = 0.0
	scene.step_controls(0.62, 0, 0, 0, false, {})
	print("Quay strike: ", scene.sim.impact_speed, " m/s at ", scene.sim.pos)
	check(scene.sim.hard_strike and scene.career.scrip == Kiln.PAY, "A maximum-speed swept strike actually stops at the quay")
	tap(KEY_R)
	check(gap(Region.KILN_SLIP) < 1.0, "Recovery from the strike uses safe water")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	start_scene()
	await physics_frame
	await physics_frame
	prepare()
	await fly_in()
	await tow_home()
	check_impact()
	DirAccess.remove_absolute(save_path)
	scene.free()
	await process_frame
	print("Kiln Bay: %d failures." % failures)
	quit(1 if failures else 0)
