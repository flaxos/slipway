extends "res://tests/kiln_test.gd"

const Shift = Career.NightShift

func station(pos: Vector3) -> void:
	scene.sim = Flight.new()
	scene.sim.pos = pos
	tick()

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	check(scene.no_save and scene.career.kiln.working(scene.career.clock), "Fleet preview seeds the finished Brindle prologue")
	await physics_frame
	await physics_frame
	var legacy: Dictionary = scene.career.record()
	legacy.erase("kiln_night_shift")
	check(Career.new().restore(legacy), "Previous v2 logbook opens without an expansion field")
	choose(KEY_1)
	check(scene.career.night_shift.stage == Shift.Stage.PARTS and scene.career.cargo_mass() == 480, "Board issues one loaded boiler-parts consignment")
	tap(KEY_K)
	tap(KEY_2)
	tap(KEY_ESCAPE)
	check(scene.career.service.active == Career.Service.ALBATROSS and scene.career.cargo_mass() == 480.0, "Fleet exchange cannot move heavy cargo into Moth")
	reload()
	await fly_in()
	check(water(Region.KILN_SLIP, 14.0, 65), "Loaded Albatross taxis to the working quay")
	var expected: int = scene.career.scrip + 105
	tap(KEY_F)
	tap(KEY_F)
	check(scene.career.scrip == expected and scene.career.night_shift.stage == Shift.Stage.RECOVERY_OFFER, "Parts pay once")
	station(Region.KILN_SLIP)
	scene.career.clock = 265
	choose(KEY_4)
	check(scene.career.night_shift.stage == Shift.Stage.RECOVERY_OFFER, "Closed plume blocks exposed opt-in")
	tap(KEY_ESCAPE)
	scene.career.clock = 198
	choose(KEY_4)
	check(scene.career.night_shift.exposed and scene.career.night_shift.tow.pod.is_equal_approx(Shift.EXPOSED), "Exposed cradle needs explicit choice")
	check(scene.career.night_shift.exposed_drift(Shift.EXPOSED, 265).length() > scene.career.night_shift.exposed_drift(Shift.EXPOSED, 198).length()
		and scene.career.night_shift.exposed_drift(Shift.LEE, 265).is_zero_approx(), "Exposed work gains cross-drift as the lull closes while the lee stays protected")
	choose(KEY_X)
	tap(KEY_ESCAPE)
	check(not scene.career.night_shift.exposed and scene.career.night_shift.tow.pod.is_equal_approx(Shift.LEE), "Wave-off brings the same cradle into the lee")
	scene.sim.yaw = face(Shift.LEE)
	check(water(Shift.LEE, 8.0, 42), "Taxi to the lee cradle")
	tap(KEY_F)
	for i in 60 * 18:
		if absf(steer(Region.KILN_SLIP)) < 0.12 and scene.sim.speed < 2.0:
			break
		tick(-1, 0, steer(Region.KILN_SLIP))
	check(scene.career.night_shift.tow.custody == Tether.Custody.TOWED, "Grapple the expansion cradle")
	reload()
	check(scene.career.night_shift.tow.custody == Tether.Custody.TOWED, "Expansion tow survives reload")
	check(water(Region.KILN_SLIP, 14.0, 54), "Tow to Ada’s engine quay")
	tap(KEY_F)
	if scene.career.night_shift.stage == Shift.Stage.RECOVERY:
		for i in 60 * 10:
			tick(-1.0)
		tap(KEY_F)
	check(scene.career.night_shift.stage == Shift.Stage.FOLIO and scene.career.scrip == expected + 85, "Lee crane handoff pays once")
	reload()
	for i in 60 * 19:
		if absf(steer(Region.KILN_MOUTH)) < 0.12:
			break
		tick(-1.0, 0, steer(Region.KILN_MOUTH))
	check(cruise(Region.KILN_MOUTH, 32.0), "Fly the folio through the western mouth")
	check(cruise(Region.KILN_GATE, 110.0), "Reach the westbound pilot gate")
	check(splash(Vector3(-800, 0.9, -250)), "Splash down well east of Wren’s")
	check(water(Vector3(338, 0.9, -250), 18.0, 65), "Slow in open water")
	check(water(Vector3(218, 0.9, -308), 13.0, 44), "Follow the east approach")
	check(water(Career.Service.STAFF_SLIP + Vector3(0, 0, 13), 8.0, 50), "Taxi south of the cradle")
	check(water(Career.Service.STAFF_SLIP, 11.0), "Meet Iona in the same aircraft")
	tap(KEY_F)
	var bill: int = scene.career.scrip
	tap(KEY_F)
	reload()
	check(scene.career.night_shift.commissioned() and bill == expected + 145 and scene.career.scrip == bill, "Folio opens berth with no duplicate payout")
	station(Region.KILN_COVERED + Vector3(0, 0, 38))
	scene.career.clock = 265
	scene.sim.yaw = face(Region.KILN_COVERED)
	check(water(Region.KILN_COVERED, 6.0, 22), "Taxi from the basin into the covered slip")
	check(scene.covered_service_available(), "Commissioning enables the covered slip")
	tap(KEY_H)
	reload()
	tap(KEY_R)
	check(scene.sim.pos.distance_to(Region.KILN_COVERED) < 1.0, "Covered tow berth survives reload")
	await capture("commissioned-slip", Region.KILN_COVERED + Vector3(0, 4, -6), Vector3(-29, 12, 31))
	if not capture_dir.is_empty():
		await capture_port_mix()
		station(Vector3(1045, 0.9, -304))
		await capture("lashings-night", Vector3(1047, 3.2, -330), Vector3(-22, 10, 19))
	station(Region.KILN_SLIP)
	choose(KEY_3)
	check(scene.career.night_shift.recovering() and scene.career.night_shift.commissioned(), "Workshop repeat tow leaves the earned berth open")
	reload()
	check(scene.career.current_tether().pod.is_equal_approx(Shift.LEE), "Repeat tow starts with one persisted cradle")
	var repeat_save: Dictionary = scene.career.record()
	var moth_shift := Career.new()
	repeat_save["kiln_night_shift"]["stage"] = Shift.Stage.COMPLETE
	repeat_save["kiln_night_shift"]["condenser"]["custody"] = Tether.Custody.DELIVERED
	check(moth_shift.restore(repeat_save) and moth_shift.service.exchange(Career.Service.HANGAR, 1.0).size() > 0, "Build independent Moth sortie from a commissioned logbook")
	scene.career = moth_shift
	station(Career.Service.STAFF_SLIP)
	choose(KEY_2)
	check(scene.career.cargo_mass() == 85, "Moth accepts its own light gauge manifest")
	station(Region.KILN_GAUGE)
	tap(KEY_F)
	reload()
	check(scene.career.night_shift.stage == Shift.Stage.GAUGE_HOME and scene.career.cargo_mass() == 16.0 and scene.career.scrip == bill, "Kiln returns signed readings without an early payout")
	station(Career.Service.STAFF_SLIP)
	tap(KEY_F)
	tap(KEY_F)
	reload()
	check(scene.career.night_shift.commissioned() and scene.career.scrip == bill + 55, "Moth’s signed readings settle once at Wren’s")
	var upright := Region.KILN_COVERED + Vector3(-10, 3.8, 10)
	station(upright + Vector3(0, 0, 17))
	scene.sim.wet = false
	scene.sim.yaw = 0.0
	scene.sim.speed = 72.0
	scene.step_controls(0.36, 1.0, 0.4, 0.0, false, {})
	check(scene.sim.hard_strike and scene.sim.pos.z > upright.z and scene.career.scrip == bill + 55,
		"A maximum-speed approach cannot cross a covered-slip support or trigger a handoff")
	DirAccess.remove_absolute(save_path)
	scene.free()
	print("Night Shift: %d failures." % failures)
	quit(1 if failures else 0)

func capture_port_mix() -> void:
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	var bay = scene.kiln_bay
	for sound in [bay.boiler_audio, bay.vent_audio, bay.crane_audio]:
		sound.process_mode = Node.PROCESS_MODE_ALWAYS
	scene.career.clock = 276
	tick()
	check(bay.boiler_audio.playing and bay.vent_audio.playing and bay.crane_audio.playing, "Night shift drives the three spatial port sources")
	await create_timer(1.9).timeout
	recorder.set_recording_active(false)
	var mix := recorder.get_recording()
	check(mix != null and mix.data.count(0) < mix.data.size(), "Native port mix contains sound")
	if mix != null and not mix.data.is_empty():
		check(mix.save_to_wav(capture_dir.path_join("kiln-night-mix.wav")) == OK, "Save native port mix")
	AudioServer.remove_bus_effect(0, 0)
