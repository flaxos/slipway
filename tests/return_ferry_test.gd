extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Region = Career.Region
const Service = Career.Service
const DT := 1.0 / 60.0

var scene
var failures := 0
var contacts := 0
var capture_dir := ""
var save_path := "user://return-ferry-proof-%d.json" % OS.get_process_id()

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

func make_scene() -> void:
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path

func reload() -> void:
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Write one isolated flight and fleet logbook")
	scene.free()
	make_scene()
	scene.load_career()
	await physics_frame
	await physics_frame
	tick()

func capture(name: String, eye: Vector3, target: Vector3) -> void:
	if capture_dir.is_empty():
		return
	scene.cam.position = eye
	scene.cam.look_at(target)
	for i in 15:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 " + name)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(name + ".png")) == OK, "Capture " + name)
	print("%s: %d rendered primitives." % [name, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func migration_cases() -> void:
	var career := Career.new()
	check(career.restore(scene.career.record()), "Read eastbound sprint’s settled Kiln berth")
	var east := Career.new()
	check(east.restore(scene.career.record()), "Read ready fleet")
	east.service.parked["berth"] = Service.HANGAR
	east.service.send_to_kiln(east.clock)
	var old_east := east.record()
	old_east["wrens_service"]["parked"].erase("to")
	check(Career.new().restore(old_east), "Pre-return eastbound saves need no destination field")
	check(career.service.send_to_wrens(Service.HANGAR, career.clock), "Reserve the cliff hangar")
	var invalid := career.record()
	invalid["wrens_service"]["parked"]["to"] = Service.KILN
	check(not Career.new().restore(invalid), "Reject a route with the same origin and destination")
	invalid = career.record()
	invalid["clock"] = career.clock + Service.TRANSFER_SECONDS + 1.0
	invalid.erase("kiln_recovery")
	check(not Career.new().restore(invalid), "Even an overdue return must come from a restored Kiln Bay")
	check(career.service.exchange(Service.HANGAR, 1.0).is_empty() and career.service.exchange(Service.KILN, 1.0).is_empty(),
		"Both harbours wait for the timed reservation to arrive")

func hangar_case() -> void:
	tap(KEY_K)
	check(scene.board_view.rows.any(func(row): return row.visible and row.text.contains("4") and row.text.contains("cliff hangar")),
		"Kiln’s fleet board exposes a separate hangar destination")
	tap(KEY_4)
	check(scene.career.service.transfer_destination() == Service.HANGAR and scene.career.service.active == Service.ALBATROSS,
		"Dispatch reserves the hangar without changing your active craft")
	scene.career.tick(13.0)
	await reload()
	check(scene.career.service.transfer_destination() == Service.HANGAR and scene.career.service.transferring(),
		"Cold reload retains the hangar reservation")
	scene.career.tick(24.0)
	tick()
	check(scene.career.service.parked["berth"] == Service.HANGAR
		and scene.rescue_view.stored_boats[Service.MOTH].position.is_equal_approx(Service.HANGAR_BAY),
		"Hangar arrival moves the actual Moth model to the cliff berth")
	await reload()
	check(scene.career.service.parked["berth"] == Service.HANGAR
		and scene.rescue_view.stored_boats[Service.MOTH].position.is_equal_approx(Service.HANGAR_BAY),
		"The named hangar occupant exists after a cold scene rebuild")

func water_return() -> void:
	scene.career.service.parked["steam"] = 0.57
	tap(KEY_K)
	tap(KEY_3)
	var departure: float = scene.career.service.parked["departed"]
	check(scene.chart_home and scene.chart_kiln and scene.career.service.transfer_destination() == Service.WATER
		and scene.career.service.parked["from"] == Service.KILN, "Dispatch from Kiln reserves Wren’s water cradle and charts the westbound route")
	tap(KEY_4)
	tap(KEY_1)
	check(scene.career.service.parked["departed"] == departure and scene.career.service.transfer_destination() == Service.WATER
		and scene.career.service.active == Service.ALBATROSS, "A second order cannot change the destination or swap the departing boat")
	tap(KEY_K)
	check(cruise(Region.KILN_MOUTH, 32.0), "Fly the player’s Albatross out through the caldera mouth")
	var before: Vector3 = scene.rescue_view.stored_boats[Service.MOTH].position
	var remaining: float = scene.career.service.transfer_remaining(scene.career.clock)
	await reload()
	var after: Vector3 = scene.rescue_view.stored_boats[Service.MOTH].position
	check(scene.chart_home and scene.career.service.transfer_destination() == Service.WATER and before.distance_to(after) < 3.0
		and absf(remaining - scene.career.service.transfer_remaining(scene.career.clock)) < 0.1,
		"Cold reload retains the moving westbound boat and the original ETA")
	await capture("nell-flies-home", after + Vector3(32, 13, 22), after - Vector3(5, 1, 0))
	check(cruise(Region.KILN_GATE, 110.0), "Follow the east gate westbound")
	check(splash(Vector3(-800, 0.9, -250)), "Splash down well east of Wren’s in the open approach")
	check(water(Vector3(338, 0.9, -250), 18.0, 65), "Bleed off speed in open water")
	check(water(Vector3(218, 0.9, -308), 13.0, 44), "Line up for the occupied harbour")
	check(water(Service.STAFF_SLIP + Vector3(0, 0, 13), 8.0, 50), "Taxi south of the occupied cradle")
	check(water(Service.STAFF_SLIP, 11.0), "Reach the staffed slip without contacting Moth")
	print("Kiln Bay to Wren’s fleet slip: %.2f simulated seconds, %d contacts." % [scene.career.clock - departure, contacts])
	check(scene.career.service.parked["berth"] == Service.WATER and scene.career.service.parked["id"] == Service.MOTH
		and scene.career.service.parked["steam"] == 0.57 and scene.career.service.active == Service.ALBATROSS,
		"The same Moth occupies the reserved berth with its saved boiler charge")
	await reload()
	var dock := Service.WATER_CRADLE
	check(scene.rescue_view.stored_boats[Service.MOTH].position.is_equal_approx(dock)
		and scene.rescue_view.stored_hulls[Service.MOTH].collision_layer != 0,
		"A rebuilt scene restores the physical water-cradle occupant")
	for i in 60 * 8:
		if not scene.fleet_port().is_empty():
			break
		tick(-1.0)
	await capture("moth-back-at-wrens", dock + Vector3(-23, 10, 22), dock + Vector3(-5, 2, -7))
	tap(KEY_K)
	tap(KEY_2)
	check(scene.career.service.active == Service.MOTH and scene.career.service.parked["id"] == Service.ALBATROSS
		and scene.career.service.parked["berth"] == Service.HANGAR and absf(scene.sim.steam - 0.57) < 0.005,
		"Local pickup launches Moth and places Albatross in the selected hangar")
	await reload()
	check(scene.career.service.active == Service.MOTH and scene.career.service.parked_at_wrens()
		and scene.career.passage.berth == Career.Passage.WREN and contacts == 0,
		"Pickup and the independent high berth survive reload on a clear approach")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	make_scene()
	await physics_frame
	await physics_frame
	tick()
	check(scene.no_save and scene.career.service.parked_at_kiln(), "The normal launcher starts Kiln’s disposable return ferry")
	migration_cases()
	await hangar_case()
	scene.free()
	make_scene()
	await physics_frame
	await physics_frame
	tick()
	await water_return()
	DirAccess.remove_absolute(save_path)
	scene.free()
	await process_frame
	print("Return ferry: %d failures." % failures)
	quit(1 if failures else 0)
