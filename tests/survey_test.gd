extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Region = Career.Region
const Survey = Career.Survey
const DT := 1.0 / 60.0

var scene
var failures := 0
var contacts := 0
var capture_dir := ""
var save_path := "user://outer-proof-%d.json" % OS.get_process_id()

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
	tap(KEY_7)
	tap(key)

func start_scene() -> void:
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	check(scene.no_save and scene.career.can_assign_survey(), "Normal launcher starts with the optional peaceful offer")

func initial_round_trip() -> void:
	choose(KEY_X)
	check(not scene.career.survey.active() and not scene.escort_view.corsair.visible, "Read and decline without activating anything")
	tap(KEY_ESCAPE)
	tap(KEY_F)
	check(scene.career.dispatch_sent and not scene.career.dispatch_paid, "Send the existing Grotto courier through the normal action")
	choose(KEY_3)
	check(scene.career.survey.job == Survey.Job.FINALE and scene.career.survey.crew == Survey.Crew.IONA
		and scene.career.cargo_mass() == 115.0, "Iona takes the lee duty and one survey folio is loaded")
	check(not scene.career.handle_survey(Region.RAFT_DESK, 0.0, true).begins_with("Far Lantern"), "Early arrival cannot exchange the folio")
	tap(KEY_1)
	check(scene.career.charter.accepted == Career.Charter.NONE, "Cargo authority rejects another piloted job")
	reload()
	check(scene.career.survey.active() and not scene.career.survey.crew_ready(scene.career.clock)
		and not scene.career.dispatch_paid, "Reload restores both jobs on their original clocks")
	var start: float = scene.career.clock
	check(cruise(Region.OUTER_GATE, 36.0), "Take off at Wren’s and clear the outer pilot gate")
	check(cruise(Region.RAFT_LEE, 38.0), "Follow the lee around the separated stack")

	check(cruise(Region.RAFT_DESK, 445.0), "Line up with the long strip of clear water east of the quay")
	check(splash(Region.RAFT_DESK) and gap(Region.RAFT_DESK) > 37.0, "Splash down outside the raft gangways")
	if not capture_dir.is_empty():
		check(water(Region.RAFT_DESK, 79.0), "Reach the inner pilot lamps on the water")
		await capture("far-lantern-approach", Region.RAFT_DESK + Vector3(-22, 22, -16), Vector3(17, 22, 23))
	check(water(Region.RAFT_DESK, 13.0), "Taxi into the signed chart berth")
	check(scene.far_lantern.approach_lamps.visible and scene.career.dispatch_paid and scene.career.scrip == 45,
		"Iona’s lamps come on while the independent lift courier pays once")
	print("Wren’s to Far Lantern: %.2f simulated seconds, %d contacts." % [scene.career.clock - start, contacts])
	tap(KEY_Z)
	check(scene.career.survey.stage == Survey.Stage.RETURN and scene.career.cargo_mass() == 68.0
		and scene.career.scrip == 45, "Change to signed soundings with settlement still pending")
	tap(KEY_H)
	check(scene.sim.steam >= 0.999 and scene.career.recovery_mooring == Region.RAFT_ID, "Guest berth offers useful steam and tow service")
	reload()
	tap(KEY_R)
	check(gap(Region.RAFT_DESK) < 1.0 and scene.career.cargo_mass() == 68.0, "Cold tow recovery keeps the same returned folio")
	check(scene.career.handle_survey(Region.RAFT_DESK, 0.0, true).is_empty(), "The quay cannot issue the same reply twice")
	for i in 60 * 9:
		if absf(steer(Region.RAFT_ENTRY)) < 0.09:
			break
		tick(0, 0, steer(Region.RAFT_ENTRY))
	start = scene.career.clock
	check(cruise(Region.RAFT_ENTRY, 32.0), "Depart between the lamps")
	check(cruise(Region.RAFT_LEE, 40.0), "Use the sheltered west approach on the return")
	check(cruise(Region.OUTER_GATE, 44.0), "Cross back to the starter archipelago")
	var home := Career.Service.STAFF_SLIP
	var home_water := Vector3(45, 0.9, -302)
	check(cruise(home_water, 175.0), "Reach the marked south approach to Wren’s")
	check(water(home_water, 16.0), "Splash down short of Iona’s pier")
	check(water(home, 12.0), "Reach Iona’s final handoff")
	print("Far Lantern to Wren’s: %.2f simulated seconds, %d total contacts." % [scene.career.clock - start, contacts])
	tap(KEY_Z)
	check(scene.career.survey.finished() and scene.far_lantern.home_chart.visible
		and scene.career.scrip == 45 + Survey.FINALE_PAY and scene.career.cargo_mass() == 0.0,
		"Iona mounts the outer chart and settles the finale exactly once")
	await capture("chart-home-at-wrens", Career.Service.STAFF_SLIP + Vector3(6, 5, -8), Vector3(-17, 8, 19))
	reload()
	tap(KEY_Z)
	check(scene.far_lantern.home_chart.visible and scene.career.scrip == 45 + Survey.FINALE_PAY,
		"Reload reconstructs the chart and cannot settle again")

func later_work() -> void:
	tap(KEY_J)
	tap(KEY_1)
	check(scene.career.charter.accepted == Career.Charter.MAIL and not scene.escort_view.corsair.visible,
		"Peaceful mail remains on the board after the ending")
	# Water approach fixtures cover subsequent offer and custody edges.
	scene.sim = Flight.new()
	scene.sim.pos = Career.Charter.HARBOR + Vector3(17, 0, 10)
	tap(KEY_F)
	check(scene.career.charter.accepted == Career.Charter.NONE, "Settle post-finale Lampwick mail")
	scene.sim = Flight.new()
	scene.sim.pos = Career.Service.STAFF_SLIP
	scene.career.tick(22.0)
	choose(KEY_4)
	check(scene.career.survey.job == Survey.Job.SURVEY and scene.career.survey.crew == Survey.Crew.PLOVER,
		"Repeat survey uses the faster crew launch and the crosswind course")
	var start: float = scene.career.clock
	scene.sim.yaw = face(Region.OUTER_GATE)
	check(cruise(Region.OUTER_GATE, 36.0), "Repeat survey clears the pilot gate")
	check(cruise(Region.RAFT_REACH, 32.0), "Fly the shorter exposed route past the crosswind stack")
	check(scene.far_lantern.watch.visible and scene.career.survey.crew_ready(scene.career.clock),
		"Plover’s launch takes up its marked station")
	# Align with the pilot lights before starting the same long water approach.
	check(cruise(Region.RAFT_DESK, 445.0), "Line up with the water approach from the northeast")
	check(splash(Region.RAFT_DESK), "Set down in the open reach")
	check(water(Region.RAFT_DESK, 13.0, 55), "Open reach connects to the chart desk")
	print("Wren’s to Far Lantern via the open reach: %.2f simulated seconds, %d total contacts." % [scene.career.clock - start, contacts])
	tap(KEY_Z)
	scene.sim = Flight.new()
	scene.sim.pos = Career.Service.STAFF_SLIP
	tap(KEY_Z)
	check(not scene.career.survey.active(), "Repeat sheet can be settled independently")
	choose(KEY_8)
	check(scene.career.survey.job == Survey.Job.SALVAGE and scene.career.cargo_mass() == 0.0, "Open one recoverable gauge job")
	scene.career.tick(Survey.LEE_TIME)
	scene.sim.pos = Region.RAFT_FLOAT
	tick()
	check(scene.far_lantern.gauge.visible, "Spawn the actual floating gauge")
	tap(KEY_Z)
	reload()
	check(not scene.far_lantern.gauge.visible and scene.career.cargo_mass() == 140.0, "Recovered gauge does not duplicate on reload")
	scene.sim.pos = Career.Service.STAFF_SLIP
	tap(KEY_Z)
	var scrip: int = scene.career.scrip
	check(scrip == 45 + Survey.FINALE_PAY + Survey.SURVEY_PAY + Survey.SALVAGE_PAY,
		"Survey and salvage pay their own repeat fares")
	tap(KEY_Z)
	check(scene.career.scrip == scrip, "Repeated gauge handoff cannot pay twice")
	tap(KEY_J)
	tap(KEY_6)
	tap(KEY_X)
	check(not scene.career.escort.underway() and not scene.escort_view.corsair.visible, "Repeat escort still requires opt-in")
	tap(KEY_6)
	tap(KEY_3)
	reload()
	check(scene.career.escort.underway() and scene.escort_view.stores.visible and scene.far_lantern.home_chart.visible,
		"Recurring escort can start without losing either permanent harbour payoff")

func campaign_checkpoints() -> void:
	# Keep one career from the fresh Jack's start through the previous chapter
	# handoffs. The separate chapter suites fly the intervening control legs.
	var career := Career.new()
	check(not career.can_assign_survey(), "Fresh Jack’s logbook cannot see the finale")
	career.act(Career.HOME, 0.0, true)
	career.act(Career.CROWN, 36.0, false)
	career.act(Career.GROTTO, 0.0, true)
	career.act(Career.GROTTO, 0.0, true)
	career.tick(career.window_seconds() + 0.03)
	career.act(Career.BLINK, 0.0, true)
	career.act(Career.BLINK, 0.0, true)
	career.lanterns.tick_tow(1.0, Career.BLINK)
	check(career.stow_pod(Career.BLINK, 0.0, true), "Reel and stow the original archive pod")
	career.act(Career.GROTTO, 0.0, true)
	career.service.accept(Career.Service.Route.LEE)
	career.tick(career.service.until_night(career.clock) + 0.03)
	career.attend_rescue(Career.Service.PUNT, 0.0, true)
	career.attend_rescue(Career.Service.STAFF_SLIP, 0.0, true)
	var carrier = career.passage
	var plane := Flight.new()
	plane.wet = false
	plane.yaw = carrier.yaw
	plane.speed = 22.0
	plane.pos = carrier.hook_position() - carrier.heading() * 3.0
	check(carrier.capture(plane, career.service.active, career.clock) and carrier.cast_off(),
		"Catch the Crown rig and cast off")
	carrier.speed = 22.0
	carrier.release(career.clock)
	career.tick(1.0)
	plane.pos = carrier.hook_position() - carrier.heading() * 4.0
	check(carrier.capture(plane, career.service.active, career.clock), "Catch the moving rig")
	carrier.pos = Career.Passage.WREN_POS
	carrier.yaw = Career.Passage.WREN_YAW
	carrier.speed = 0.0
	check(carrier.moor(Career.Passage.WREN), "Commission the Wren’s high berth")
	carrier.release(career.clock)
	check(not career.can_assign_survey(), "The offer waits until after Last Light")
	var escort = career.escort
	escort.accept(Career.Escort.Route.LEE)
	escort.rally(Career.Escort.MUSTER_POINT, true)
	for i in 60 * 30:
		career.tick(DT)
		escort.tick(DT, career.clock, escort.sample(escort.traveled))
	check(not career.escort_debrief().is_empty() and career.can_assign_survey(), "Last Light unlocks Far Lantern")
	# The payload predates Sprint 5. Every chapter and the staffed berth survive.
	var original := career.record()
	original.erase("outer_survey")
	original["last_light_escort"].erase("stores_open")
	var migrated := Career.new()
	check(migrated.restore(original) and migrated.can_assign_survey()
		and migrated.scrip == 455 and migrated.service.staffed(), "Migrate a completed S4 logbook and unlock the finale")
	check(career.survey.assign(Survey.Job.FINALE, Survey.Crew.PLOVER, career.clock), "Commission the open reach from the carried career")
	var bad := career.record()
	bad["outer_survey"]["stage"] = 1.5
	check(not migrated.restore(bad), "Reject malformed survey state before mutating the logbook")
	career.tick(Survey.OPEN_TIME)
	check(not career.handle_survey(Region.RAFT_DESK, 0.0, true).is_empty()
		and not career.handle_survey(Career.Service.STAFF_SLIP, 0.0, true).is_empty(),
		"Close the carried career at the Wren’s desk")
	check(career.survey.finished() and career.scrip == 635 and career.routes_flown == 5,
		"One career preserves the Crown, Lanterns, rescue, escort and finale settlements")
	check(migrated.restore(career.record()) and migrated.survey.finished(), "Cold-read the completed campaign")
	print("Jack’s through Wren’s checkpoint continuity verified.")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	campaign_checkpoints()
	start_scene()
	await physics_frame
	await physics_frame
	await initial_round_trip()
	later_work()
	check(contacts == 0, "Both outward routes and the lee return cleared solid terrain")
	# A fixture aims at the main barge itself after the playable water approaches.
	scene.sim = Flight.new()
	scene.sim.pos = Region.RAFT_DESK + Vector3(-12, 1.0, -13)
	scene.sim.wet = false
	scene.sim.speed = 69.0
	scene.sim.yaw = 0.0
	var balance: int = scene.career.scrip
	scene.step_controls(0.30, 0, 0, 0, false, {})
	check(scene.sim.hard_strike and scene.career.scrip == balance, "Swept contact stops a fast strike at the chart barge")
	DirAccess.remove_absolute(save_path)
	scene.free()
	await process_frame
	print("Far Lantern: %d failures." % failures)
	quit(1 if failures else 0)
