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
var save_path := "user://crew-ferry-proof-%d.json" % OS.get_process_id()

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

func authority_cases() -> void:
	var baseline: Dictionary = scene.career.record()
	var old := Career.new()
	check(old.restore(baseline) and old.service.parked_at_wrens() and old.service.parked["id"] == Service.MOTH,
		"Pre-transfer logbooks keep their original Wren’s slot")
	check(not old.service.exchange(Service.WATER, 0.44).is_empty() and old.service.active == Service.MOTH
		and old.service.parked["id"] == Service.ALBATROSS, "The other named hull can occupy the water cradle")
	check(old.service.send_to_kiln(old.clock) and old.service.parked["from"] == Service.WATER
		and old.service.parked["id"] == Service.ALBATROSS, "Either named hull can depart from the appropriate local berth")
	var moving: Dictionary = old.record()
	var restored := Career.new()
	check(restored.restore(moving) and restored.service.parked["id"] == Service.ALBATROSS
		and restored.service.parked["steam"] == 0.44 and restored.service.transferring(), "The water cradle origin survives restore")
	check(restored.service.exchange(Service.HANGAR, 1.0).is_empty()
		and restored.service.exchange(Service.KILN, 1.0).is_empty(), "Neither harbour can launch a hull still under crew")
	var duplicate := moving.duplicate(true)
	duplicate["wrens_service"]["active"] = Service.ALBATROSS
	check(not Career.new().restore(duplicate), "Reject the same boat as piloted and in transit")
	var invalid_time := moving.duplicate(true)
	invalid_time["wrens_service"]["parked"]["departed"] = old.clock + 10.0
	check(not Career.new().restore(invalid_time), "Reject a transfer from a future clock")
	var locked := moving.duplicate(true)
	locked.erase("kiln_recovery")
	check(not Career.new().restore(locked), "Reject an impossible reservation before the Kiln workshop opens")
	old.tick(Service.TRANSFER_SECONDS + 0.02)
	check(old.service.parked_at_kiln() and not old.service.send_to_kiln(old.clock)
		and old.service.exchange(Service.WATER, 1.0).is_empty(), "A filled Kiln berth blocks another departure and remote retrieval")
	var high_berth: Dictionary = baseline.duplicate(true)
	high_berth["crown_passage"]["boat"] = Service.ALBATROSS
	check(Career.new().restore(high_berth), "Existing high-berth occupancy still restores with two named boats")

func check_ferry_tracks() -> void:
	# The sealed endpoints are checked during the actual handoffs. This samples
	# the free path with the same fuselage and wing probes the pilot uses.
	scene.shore.set_airframe_scale(1.0)
	for origin in [Service.WATER, Service.HANGAR]:
		var path: Curve3D = scene.rescue_view.ferry_tracks[origin]
		var length := int(path.get_baked_length())
		for metres in range(24, length - 8, 6):
			var pos := path.sample_baked(metres)
			var next := path.sample_baked(metres + 4.0) - pos
			if scene.shore.inside_shore(pos, atan2(next.x, -next.z)):
				check(false, "Crew route from %s overlaps at %s" % [origin, pos])
				break

func send_and_follow() -> void:
	scene.sim.steam = 0.62
	scene.career.service.parked["steam"] = 0.48
	tap(KEY_K)
	check(scene.board_view.heading.text.contains("Fleet") and scene.board_view.rows.any(
		func(row): return row.visible and row.text.contains("Moth") and row.text.contains(Service.FERRY_CREW)), "The fleet board names the boat, pilot and destination")
	tap(KEY_3)
	var departure: float = scene.career.service.parked["departed"]
	check(scene.career.service.transferring() and scene.career.service.parked["from"] == Service.HANGAR
		and scene.career.service.active == Service.ALBATROSS and scene.rescue_view.pilots[Service.MOTH].visible
		and scene.chart_kiln, "Dispatch releases the stored Moth to the crew and leaves Albatross with the player")
	tap(KEY_3)
	tap(KEY_1)
	check(scene.career.service.parked["departed"] == departure and scene.career.service.active == Service.ALBATROSS,
		"Duplicate dispatch and a remote swap do not change the reserved hull")
	tap(KEY_K)
	check(cruise(Region.KILN_GATE, 34.0), "Fly Albatross from Wren’s through the east pilot gate")
	var before: Vector3 = scene.rescue_view.stored_boats[Service.MOTH].position
	check(scene.career.service.transferring() and before.x > 280 and before.y > 10, "Nell is visibly flying the named boat over the east reach")
	var remaining: float = scene.career.service.transfer_remaining(scene.career.clock)
	await reload()
	var after: Vector3 = scene.rescue_view.stored_boats[Service.MOTH].position
	check(scene.career.service.transferring() and before.distance_to(after) < 3.0
		and absf(scene.career.service.transfer_remaining(scene.career.clock) - remaining) < 0.1
		and scene.rescue_view.stored_hulls[Service.MOTH].collision_layer == 0,
		"Cold scene reload restores the boat in transit at the original ETA")
	await capture("nell-ferries-moth", after + Vector3(-24, 14, 31), after + Vector3(6, -0.4, 0))
	check(cruise(Region.KILN_MOUTH, 185.0), "Line up for the sheltered caldera entrance")
	check(splash(Region.KILN_SLIP + Vector3(160, 0, 0)), "Splash down inside the marked reach")
	check(water(Region.KILN_SLIP, 14.0, 75), "Taxi to Kiln Bay’s public slip in the original Albatross")
	print("Wren’s to Kiln Bay fleet slip: %.2f simulated seconds, %d contacts." % [scene.career.clock - departure, contacts])
	check(scene.career.service.parked_at_kiln() and scene.career.service.parked["id"] == Service.MOTH
		and scene.career.service.parked["steam"] == 0.48 and scene.career.service.active == Service.ALBATROSS
		and scene.career.scrip == 0, "Nell moors the same Moth exactly once without using the player’s balance or aircraft")
	await reload()
	var dock := Region.KILN_GUEST_BERTH
	var moved: Vector3 = scene.rescue_view.stored_boats[Service.MOTH].position
	check(scene.career.service.parked_at_kiln() and moved.distance_to(dock) < 0.14
		and scene.rescue_view.stored_hulls[Service.MOTH].collision_layer != 0
		and scene.rescue_view.ferry_hand.visible and scene.rescue_view.mooring_lines.visible
		and not scene.rescue_view.pilots[Service.MOTH].visible,
		"A freshly loaded scene reconstructs the occupied physical berth and Nell on the jetty")
	for i in 60 * 8:
		if not scene.fleet_port().is_empty():
			break
		tick(-1.0)
	await capture("moth-moored-at-kiln", dock + Vector3(-34, 14, 24), dock + Vector3(-9, 2.4, -12))
	check(contacts == 0, "Live flight, docking, and cold arrival are clear of the new guest cradle")

func local_pickup() -> void:
	tap(KEY_K)
	check(scene.board_view.heading.text.contains("Kiln Bay") and scene.board_view.rows[0].text.contains("Moth"), "Local fleet board shows the same moored boat")
	var outgoing_steam: float = scene.sim.steam
	tap(KEY_1)
	check(scene.career.service.active == Service.MOTH and scene.career.service.parked["id"] == Service.ALBATROSS
		and scene.career.service.parked_at_kiln() and absf(scene.sim.steam - 0.48) < 0.004
		and absf(float(scene.career.service.parked["steam"]) - outgoing_steam) < 0.005,
		"Local handoff launches Moth and parks Albatross while preserving both boilers")
	await reload()
	check(scene.moth_model.visible and not scene.albatross_model.visible
		and scene.rescue_view.stored_boats[Service.ALBATROSS].visible and not scene.rescue_view.stored_boats[Service.MOTH].visible
		and scene.career.passage.berth == Career.Passage.WREN, "Reload keeps one hull at the Kiln berth and the separate Cormorant high berth")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	make_scene()
	await physics_frame
	await physics_frame
	tick()
	check(scene.no_save and scene.career.kiln.working(scene.career.clock), "Normal launcher opens a disposable fleet preview")
	authority_cases()
	check_ferry_tracks()
	await send_and_follow()
	await local_pickup()
	DirAccess.remove_absolute(save_path)
	scene.free()
	await process_frame
	print("Crew ferry: %d failures." % failures)
	quit(1 if failures else 0)
