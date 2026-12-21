extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Service = Career.Service
const Charter = Career.Charter
const DT := 1.0 / 60.0
var scene
var failures := 0
var hits := 0
var output := ""
var save_path := "user://harbour-s2-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func step(throttle := 0.0, nose := 0.0, turn := 0.0, buttons := {}) -> void:
	scene.step_controls(DT, throttle, nose, turn, false, buttons)
	if scene.sim.impact_speed > 0.0:
		hits += 1
		if hits <= 4: print("contact ", scene.sim.pos, " ", scene.sim.speed)

func press(code: int) -> void:
	step(0, 0, 0, {code: true})
	step()

func heading(target: Vector3) -> float:
	return atan2(target.x - scene.sim.pos.x, scene.sim.pos.z - target.z)

func range_to(target: Vector3) -> float:
	return scene.career.horizontal_distance(scene.sim.pos, target)

func taxi(target: Vector3, reach: float, seconds: int) -> bool:
	for i in 60 * seconds:
		var gap := range_to(target)
		if gap <= reach and scene.sim.wet and scene.sim.speed < 7.7:
			return true
		var error := wrapf(heading(target) - scene.sim.yaw, -PI, PI)
		var desired := clampf(gap * 0.24, 2.4, 9.8) * lerpf(0.19, 1.0, maxf(0.0, cos(error)))
		var throttle := desired * (0.15 + desired * 0.00175) / 6.2 if scene.sim.speed < desired and scene.sim.wet else 0.0
		step(clampf((throttle - scene.sim.throttle) * 8.0, -1.0, 1.0),
			-0.42 if not scene.sim.wet else 0.0, clampf(error * 2.3, -1.0, 1.0))
	return false

func reload() -> void:
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Write disposable S2 logbook")
	scene.career = Career.new()
	scene.load_career()
	step()

func capture(label: String) -> void:
	if output.is_empty():
		return
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native frame " + label)
	if frame != null:
		check(frame.save_png(output.path_join(label + ".png")) == OK, "Write " + label)

func legacy_fixtures() -> void:
	var prior := Career.new()
	prior.leg = Career.Leg.COMPLETE
	prior.lift_working = true
	prior.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	check(prior.charter.load(Charter.MAIL, Career.GROTTO, 0.0, true, 1.0), "Create active previous-version charter")
	var old := prior.record()
	old.erase("wrens_service")
	for version in [1, 2]:
		old["version"] = version
		var loaded := Career.new()
		check(loaded.restore(old) and loaded.charter.accepted == Charter.MAIL and loaded.service.active == Service.ALBATROSS
			and not loaded.service.staffed() and not loaded.can_accept_rescue(), "Migrate existing charter and default fleet v%d" % version)
	prior.charter.deliver(Charter.HARBOR, 0, true, 3)
	old = prior.record()
	old.erase("wrens_service")
	var settled := Career.new()
	check(settled.restore(old) and settled.charter.total_paid == 65 and settled.can_accept_rescue(), "Migrate settled charter and existing fare")
	var service := Service.new()
	service.accept(Service.Route.OPEN)
	check(service.wind(Vector3(65, 25, -451), 245).x > service.wind(Vector3(-15, 25, -451), 245).x + 2.0,
		"The sheltered shore avoids the open-reach crosswind")
	check(not service.can_pick_up(Service.PUNT, 0, true, 160), "Daylight signal is unavailable")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			output = arg.trim_prefix("--captures=")
	legacy_fixtures()
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame
	check(scene.no_save and scene.career.mast_powered() and not scene.career.service.staffed(),
		"Normal launcher opens disposable S2 at restored Wren’s")
	press(KEY_J)
	check(scene.board_view.visible and scene.board_view.rows[0].text.contains("Night Watch")
		and scene.board_view.rows[2].text.contains("Lampwick mail"), "Shared board presents story and both charters")
	check(not scene.rescue_view.punt.visible, "Unaccepted call does not spawn the punt")
	await capture("wrens-jobs")
	press(KEY_4)
	check(scene.career.service.route == Service.Route.OPEN and scene.rescue_view.punt.visible, "Explicit open-route opt-in")
	press(KEY_X)
	check(scene.career.service.rescue == Service.Rescue.AVAILABLE and not scene.rescue_view.punt.visible
		and scene.career.scrip == 0, "Decline removes the encounter and pays nothing")
	scene.career.clock = 207.0
	press(KEY_3)
	check(scene.career.service.route == Service.Route.LEE and not scene.rescue_view.distress.visible, "Can plan the lee route before dusk")
	press(KEY_T)
	check(scene.career.service.night(scene.career.clock) and scene.rescue_view.distress.visible, "Wait advances the weather clock and lights the beacon")
	press(KEY_J)
	var start: float = scene.career.clock
	check(taxi(Service.LEE_MARK, 19.0, 25) and scene.career.service.reached_mark, "Follow the sheltered marks in open water")
	reload()
	check(scene.career.service.route == Service.Route.LEE and scene.career.service.reached_mark
		and scene.rescue_view.distress.visible, "Cold reload resumes the accepted route and signal")
	check(taxi(Service.PUNT, 17.0, 20), "Approach Iona’s punt without entering a solid shore")
	await capture("night-watch-punt")
	press(KEY_F)
	check(scene.career.service.rescue == Service.Rescue.ABOARD and scene.career.cargo_mass() == Service.PASSENGER_MASS
		and scene.career.scrip == 0, "Pickup has one passenger and no premature payment")
	check(not scene.career.service.decline(), "An embarked passenger cannot be discarded from the board")
	reload()
	check(scene.career.service.rescue == Service.Rescue.ABOARD and not scene.rescue_view.punt.visible, "Passenger stays aboard on reload")
	check(taxi(Service.HOME_MARK, 16.0, 27), "Round the headland outside the workshop")
	check(taxi(Service.STAFF_SLIP, 17.0, 23), "Return to Wren’s sheltered slip")
	print("Night Watch lee water route: %.2f simulated seconds, %d shore contacts" % [scene.career.clock - start, hits])
	check(hits == 0, "Sheltered pickup and return route never contacts the shore")
	press(KEY_F)
	check(scene.career.service.staffed() and scene.career.scrip == Service.PAY and scene.rescue_view.harbour.visible,
		"Return staffs and lights the new slip and settles once")
	check(scene.career.service.parked.get("id") == Service.MOTH and scene.career.service.parked.get("berth") == Service.HANGAR
		and scene.rescue_view.stored_boats[Service.MOTH].visible, "Named Moth waits in the cliff hangar")
	press(KEY_F)
	check(scene.career.scrip == Service.PAY, "Repeated handover cannot pay again")
	check(not scene.career.service.can_park(Service.HANGAR) and not scene.career.service.can_park("airship")
		and scene.career.service.exchange("airship", 1.0).is_empty(), "Occupied and incompatible berths reject another claim")
	var invalid: Dictionary = scene.career.record()
	invalid["wrens_service"]["active"] = Service.MOTH
	check(not Career.new().restore(invalid), "Reject duplicate active and parked vessel claims")
	reload()
	check(scene.career.service.staffed() and scene.rescue_view.harbour.visible and scene.career.scrip == Service.PAY,
		"Staffing, lights and settlement survive cold reload")
	press(KEY_B)
	check(scene.sim.pos.distance_to(Service.STAFF_SLIP) < 0.2 and scene.sim.steam >= 0.99, "Iona’s staffed slip catches the aircraft and services the boiler")
	press(KEY_K)
	check(scene.board_view.visible and scene.board_view.rows[0].text.contains("Moth"), "Fleet board lists both names and the occupied berth")
	await capture("wrens-fleet")
	press(KEY_1)
	if not output.is_empty():
		scene.hud_panel.visible = false
		scene.cam.position = Service.STAFF_SLIP + Vector3(6, 11, 41)
		scene.cam.look_at(Service.STAFF_SLIP + Vector3(8, 2, -5))
		await capture("moth-and-albatross")
		scene.hud_panel.visible = true
	check(scene.career.service.active == Service.MOTH and scene.career.service.parked.get("id") == Service.ALBATROSS
		and scene.career.service.parked.get("berth") == Service.WATER, "Launch Moth and visibly park Albatross in the cradle")
	check(scene.rescue_view.stored_boats[Service.ALBATROSS].visible and not scene.rescue_view.stored_boats[Service.MOTH].visible
		and scene.moth_model.visible and not scene.albatross_model.visible, "One active model and one parked model")
	reload()
	check(scene.career.service.active == Service.MOTH and scene.career.service.parked.get("id") == Service.ALBATROSS,
		"Active craft and water-cradle occupant survive reload")
	press(KEY_2)
	check(scene.career.charter.accepted == Charter.NONE, "Moth cannot take the heavy crane load")
	var away := Vector3(200, 0.9, 1200)
	# Use the open southwest lane and break off the climb early so the
	# return can be made on the water without crossing the starter ridges.
	for i in 60 * 8:
		var delta := wrapf(heading(away) - scene.sim.yaw, -PI, PI)
		if absf(delta) < 0.12:
			break
		step(0, 0, clampf(delta * 2.3, -1, 1))
	for i in 60 * 22:
		step(1.0, 0.95, clampf(wrapf(heading(away) - scene.sim.yaw, -PI, PI) * 2.0, -1, 1))
		if scene.sim.has_flown:
			break
	check(scene.sim.has_flown and range_to(Service.STAFF_SLIP) > 34.0, "Take off in Moth from the open harbour lane")
	for i in 60 * 22:
		step(-1.0, -0.55 if not scene.sim.wet else 0.22, 0.0)
		if scene.sim.wet and scene.sim.speed < 8.0:
			break
	check(scene.sim.landed, "Splash down in Moth")
	check(taxi(Vector3(210, 0.9, -219), 14.0, 145), "Approach Wren’s from the open east reach in Moth")
	check(taxi(Vector3(125, 0.9, -239), 13.0, 27), "Round the outer stack south of the rocks before returning to the berth")
	check(taxi(Service.STAFF_SLIP, 17.0, 25), "Return in Moth to find the same parked Albatross")
	press(KEY_B)
	press(KEY_K)
	press(KEY_2)
	check(scene.career.service.active == Service.ALBATROSS and scene.career.service.parked.get("berth") == Service.HANGAR,
		"Bring Albatross back into service and hoist Moth to the cliff hangar")
	press(KEY_J)
	press(KEY_1)
	check(scene.career.charter.accepted == Charter.MAIL and scene.career.cargo_mass() == 260.0, "Select quiet Lampwick mail through the same board after rescue")
	check(hits == 0, "Sheltered slip and departure remain clear with a parked boat")
	if not output.is_empty():
		press(KEY_J)
		scene.hud_panel.visible = false
		scene.cam.position = Service.STAFF_SLIP + Vector3(-63, 23, 45)
		scene.cam.look_at(Service.STAFF_SLIP + Vector3(-7, 16, -16))
		await capture("staffed-sheltered-slip")
	DirAccess.remove_absolute(save_path)
	for player in scene.audio_cues.cues.values():
		player.stop()
	scene.free()
	await process_frame
	print("Harbour S2: %d failures." % failures)
	quit(1 if failures else 0)
