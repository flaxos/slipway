extends "res://tests/kiln_test.gd"

const Shift = Career.NightShift
const Service = Career.Service

func fleet_preview() -> void:
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	check(scene.no_save and scene.career.kiln.working(scene.career.clock), "Disposable fleet preview at Iona’s slip")

func fly_to(target: Vector3, radius: float, timeout: int) -> bool:
	for i in timeout * 60:
		if scene.sim.pos.distance_to(target) < radius and not scene.sim.wet:
			return true
		var nose := 1.0 if scene.sim.wet else clampf((target.y - scene.sim.pos.y - scene.sim.vs * 2.2) * 0.051 + 0.24, -0.84, 0.92)
		tick(1.0 if scene.sim.wet or scene.sim.speed < 43.0 else -0.36, nose, steer(target), {}, scene.sim.wet and scene.sim.speed > 22.0)
	push_error("Air mark %s missed at %s" % [target, scene.sim.pos])
	return false

func wait_for_lull() -> bool:
	for i in 60 * 490:
		if Kiln.south_open(scene.career.clock):
			return true
		tick(-1.0)
	return false

func face_afloat(target: Vector3) -> void:
	for i in 60 * 22:
		if absf(steer(target)) < 0.1 and scene.sim.speed < 2.0:
			return
		tick(-1.0, 0.0, steer(target))

func westbound_return() -> void:
	face_afloat(Region.KILN_MOUTH)
	check(cruise(Region.KILN_MOUTH, 32.0), "Fly through the western mouth")
	check(cruise(Region.KILN_GATE, 110.0), "Cross the westbound pilot gate")
	check(splash(Vector3(-800, 0.9, -250)), "Splash down east of Wren’s")
	check(water(Vector3(338, 0.9, -250), 18.0, 65), "Slow in open water")
	check(water(Vector3(218, 0.9, -308), 13.0, 44), "Follow the east approach")
	check(water(Service.STAFF_SLIP + Vector3(0, 0, 13), 8.0, 50), "Taxi south of the cradle")
	check(water(Service.STAFF_SLIP, 11.0), "Reach Iona’s slip")

func exposed_run() -> void:
	var starting_scrip: int = scene.career.scrip
	choose(KEY_1)
	check(scene.career.night_shift.stage == Shift.Stage.PARTS, "Accept Albatross’s actual boiler-parts job")
	check(cruise(Region.KILN_GATE, 33.0) and cruise(Region.KILN_MOUTH, 184.0), "Fly the loaded route from Wren’s")
	check(splash(Vector3(1217, 0.9, -255)), "Land inside the west pilot lights")
	check(water(Region.KILN_SLIP, 14.0, 65), "Taxi to Ada with the parts")
	tap(KEY_F)
	check(scene.career.scrip == starting_scrip + 105, "Parts delivered before the exposed offer")
	for i in 60 * 5:
		tick(-1.0)
	check(wait_for_lull(), "Wait at the quay for a real daylight lull")
	choose(KEY_4)
	check(scene.career.night_shift.exposed and scene.career.current_tether().pod.is_equal_approx(Shift.EXPOSED), "Opt into the actual exposed cradle")
	var start: float = scene.career.clock
	face_afloat(Vector3(1090, 0.9, -247))
	check(water(Vector3(1090, 0.9, -247), 10.0, 32), "Taxi clear of Ada’s quay before takeoff")
	face_afloat(Region.KILN_MOUTH)
	check(cruise(Region.KILN_MOUTH, 25.0) and cruise(Vector3(650, 0.9, -250), 20.0), "Fly west through the mouth and past the exposed cradle")
	check(splash(Vector3(220, 0.9, -250)), "Set down on the outside of the caldera")
	face_afloat(Shift.EXPOSED)
	check(water(Shift.EXPOSED + Vector3(7.0, 0, 0), 7.0, 95), "Taxi back to the exposed pickup in the real cross-drift")
	tap(KEY_F)
	check(scene.career.current_tether().custody == Tether.Custody.TOWED and scene.rope.visible, "Hook the original condenser and see its line")
	var taut := false
	var restored := false
	for i in 60 * 135:
		var tow = scene.career.current_tether()
		if tow.custody != Tether.Custody.TOWED:
			break
		if gap(Region.KILN_SLIP) <= 15.0 and scene.career.horizontal_distance(tow.pod, Region.KILN_SLIP) <= 21.0 and scene.sim.speed <= 6.0:
			break
		var target := Region.KILN_MOUTH if scene.sim.pos.x < 870.0 else Region.KILN_SLIP
		var throttle := 0.44 if gap(Region.KILN_SLIP) > 35.0 else 0.18
		tick(clampf((throttle - scene.sim.throttle) * 9.0, -1.0, 1.0), 0.0, steer(target))
		if not taut and tow.tension > 0.22 and tow.pod.x > Shift.EXPOSED.x + 15.0:
			taut = true
			await capture("exposed-condenser-on-the-line", scene.sim.pos.lerp(tow.pod, 0.5) + Vector3.UP, Vector3(-12, 9, 19))
		if not restored and tow.pod.x > Region.KILN_MOUTH.x + 8.0:
			restored = true
			var anchor: Vector3 = tow.pod
			reload()
			check(scene.career.night_shift.exposed and scene.career.current_tether().custody == Tether.Custody.TOWED
				and scene.career.current_tether().pod.distance_to(anchor) < 0.5, "The same exposed load and line survive a mid-tow disk reload")
	check(taut and restored, "Tow carries a working load and clears the mouth before reload")
	print("Exposed crane arrival: ", scene.sim.pos, " load ", scene.career.current_tether().pod, " speed ", scene.sim.speed)
	tap(KEY_F)
	check(scene.career.scrip == starting_scrip + 235 and "+130 scrip" in scene.flash_text, "Ada shows the exposed payout at handoff")
	await capture("exposed-condenser-paid", Region.KILN_SLIP + Vector3(5, 6, -20), Vector3(-20, 8, 22))
	tap(KEY_F)
	reload()
	tap(KEY_F)
	check(scene.career.night_shift.stage == Shift.Stage.FOLIO and scene.career.night_shift.tow.custody == Tether.Custody.DELIVERED
		and scene.career.scrip == starting_scrip + 235, "Ada pays the exposed rate of 130 once, including after reload")
	westbound_return()
	tap(KEY_F)
	reload()
	tap(KEY_F)
	check(scene.career.night_shift.commissioned() and scene.career.scrip == starting_scrip + 295, "Original exposed career returns its folio and commissions the covered slip once")
	print("Exposed acceptance through commissioning: %.2f simulated seconds, %d contacts" % [scene.career.clock - start, contacts])

func gauge_run() -> void:
	# Seed commissioning only. All aircraft exchanges, route legs and job handoffs follow from the preview.
	scene.career.night_shift.stage = Shift.Stage.COMPLETE
	scene.career.night_shift.tow.custody = Tether.Custody.DELIVERED
	var starting_scrip: int = scene.career.scrip
	tap(KEY_K)
	tap(KEY_2)
	check(scene.career.service.active == Service.MOTH, "Swap to Moth at Wren’s fleet board")
	choose(KEY_2)
	check(scene.career.night_shift.stage == Shift.Stage.GAUGE and scene.career.cargo_mass() == 85.0, "Load the 85 kg gauge manifest")
	face_afloat(Region.KILN_GATE)
	check(wait_for_lull(), "Wait for the day shoulder at Wren’s slip")
	tap(KEY_Q)
	check(scene.chart_south, "Use the normal Q shoulder chart")
	var start: float = scene.career.clock
	check(fly_to(Vector3(447, 90, -239), 32.0, 42), "Take off from Iona’s via the east gate")
	check(fly_to(Vector3(755, 150, 62), 31.0, 34), "Climb clear and approach the shoulder from the south")
	check(fly_to(Vector3(897, 152, 95), 30.0, 16), "Set up the shoulder turn")
	check(fly_to(Region.KILN_SOUTH_LEAD, 25.0, 18), "Cross the south lead")
	check(fly_to(Region.KILN_SOUTH_SLOT, 22.0, 18), "Cross the marked slot over the volcanic rim")
	print("Moth at the slot: clock %.2f, position %s, chart %s" % [scene.career.clock, scene.sim.pos, scene.chart_south])
	check(scene.chart_south and Kiln.south_open(scene.career.clock), "Fly through the slot under live shoulder guidance in the daylight lull")
	await capture("moth-gauges-over-south-shoulder", Region.KILN_SOUTH_EXIT, Vector3(-22, 10, 27))
	check(fly_to(Region.KILN_SOUTH_EXIT, 26.0, 16), "Descend into the inner basin from the shoulder")
	for i in 60 * 26:
		if scene.sim.wet:
			break
		tick(-1.0, -0.68, steer(Vector3(475, 0.9, -230)))
	check(scene.sim.wet, "Splash down in open water after the shoulder descent")
	print("Gauge touchdown: ", scene.sim.pos)
	var west_line := Vector3(757, 0.9, -250)
	face_afloat(west_line)
	check(water(west_line, 12.0, 55), "Line up on the west lights before taxiing back inside")
	check(water(Region.KILN_MOUTH, 12.0, 45), "Taxi through the clear entrance")
	check(water(Vector3(1055, 0.9, -268), 12.0, 60), "Taxi from the rollout toward the gauge landing")
	check(water(Region.KILN_GAUGE, 11.0, 38), "Reach Mara’s gauge landing")
	tap(KEY_F)
	check(scene.career.night_shift.stage == Shift.Stage.GAUGE_HOME and scene.career.cargo_mass() == 16.0
		and scene.career.scrip == starting_scrip and scene.sim.has_flown, "Mara takes the gauges and signs the return without paying early")
	reload()
	check(scene.career.night_shift.stage == Shift.Stage.GAUGE_HOME and scene.career.service.active == Service.MOTH
		and scene.career.cargo_mass() == 16.0 and gap(Region.KILN_GAUGE) < 16.0, "Resume the same Moth and signed readings at Kiln")
	print("Moth outbound to Mara: %.2f simulated seconds" % (scene.career.clock - start))
	var turnout := Vector3(1072, 0.9, -260)
	face_afloat(turnout)
	check(water(turnout, 9.0, 28), "Taxi clear of the old wreck before turning west with the signed readings")
	westbound_return()
	tap(KEY_F)
	check(scene.career.scrip == starting_scrip + 55 and "+55 scrip" in scene.flash_text, "Iona shows the gauge payout on arrival")
	check(not scene.chart_kiln, "Settling the signed readings clears the completed crossing chart")
	await capture("moth-gauges-home-at-wrens", Service.STAFF_SLIP + Vector3(2, 4, -13), Vector3(-21, 10, 23))
	if not capture_dir.is_empty():
		check(scene.notice.get_global_rect().end.x <= root.size.x, "The gauge payout and harbour actions fit the native viewport")
	tap(KEY_F)
	reload()
	tap(KEY_F)
	check(scene.career.night_shift.commissioned() and scene.career.service.active == Service.MOTH
		and scene.career.scrip == starting_scrip + 55 and scene.career.cargo_mass() == 0.0, "Iona logs Moth’s signed readings exactly once in the same career")
	print("Moth gauge round trip: %.2f simulated seconds, %d contacts" % [scene.career.clock - start, contacts])

func run() -> void:
	var gauge := "--gauge" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	fleet_preview()
	await physics_frame
	await physics_frame
	if gauge:
		await gauge_run()
	else:
		await exposed_run()
	check(contacts == 0, "Complete route without shore contact")
	DirAccess.remove_absolute(save_path)
	scene.free()
	print("Kiln %s proof: %d failures." % ["gauge" if gauge else "exposed", failures])
	quit(1 if failures else 0)
