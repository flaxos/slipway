extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Flight = preload("res://game/flight.gd")
const Career = preload("res://game/career.gd")
const Charter = Career.Charter
const Region = Career.Region
const Coast = preload("res://game/terrain/archipelago.gd")
const DT := 1.0 / 60.0
var scene
var failures := 0
var hits := 0
var max_impact := 0.0
var save_path := "user://shore-proof-%d.json" % OS.get_process_id()
var capture_dir := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func place(pos: Vector3, yaw := 0.0, speed := 0.0, wet := true) -> void:
	scene.sim = Flight.new()
	scene.sim.pos = pos
	scene.sim.wet = wet
	scene.sim.yaw = yaw
	scene.sim.speed = speed
	scene.cam.position = pos + Vector3(0, 7, 22)
	hits = 0
	max_impact = 0.0

func bearing(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, from.z - to.z)

func step(power := 0.0, pitch := 0.0, steer := 0.0, keys := {}, dt := DT, boost := false) -> void:
	scene.step_controls(dt, power, pitch, steer, boost, keys)
	if scene.sim.impact_speed > 0.0:
		hits += 1
		max_impact = maxf(max_impact, scene.sim.impact_speed)

func tap(key: int) -> void:
	step(0, 0, 0, {key: true})
	step()

func steer_to(destination: Vector3) -> float:
	return clampf(wrapf(bearing(scene.sim.pos, destination) - scene.sim.yaw, -PI, PI) * 2.6, -1, 1)

func capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native region frame")
	if frame != null:
		check(frame.save_png(capture_dir.path_join(name + ".png")) == OK, "Capture " + name)

func strike_tests() -> void:
	# Old saves and quest settlements only care about custody, never impact position.
	scene.career.leg = Career.Leg.RETURN_RELIC
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.ABOARD
	place(Vector3(78, 18, -373), PI / 2, 39, false)
	for i in 120:
		step(0.33 if scene.sim.throttle < 0.53 else 0.0, 0.21, 0.0, {KEY_F: true})
		if scene.sim.hard_strike:
			break
	check(scene.sim.hard_strike and scene.sim.speed < 1.0 and scene.sim.pos.x < 128.0, "Head-on Wren cliff stops the aircraft outside the rock")
	check(scene.career.lanterns.custody == Career.Lanterns.Custody.ABOARD and scene.career.scrip == 0, "Hard strike preserves aboard pod and cannot settle")
	print("Cliff strike: %.1f m/s normal impact, stopped at %s" % [max_impact, scene.sim.pos])

	# A thin industrial support still intercepts a single oversized 72 m/s update.
	var stanchion := Career.CROWN + Vector3(7, -19, 0)
	place(stanchion + Vector3(0, 0, 12), 0, 72, false)
	step(1, -0.75, 0, {}, 0.36)
	check(scene.sim.hard_strike and scene.sim.pos.z > stanchion.z, "Maximum-speed swept strike cannot cross a thin Crown support")
	print("Long-step strike: %.1f m/s normal impact before Crown support" % max_impact)

	# Skim the workshop's south face at a shallow angle. The wing meets the
	# facade first and the aircraft retains the motion along it.
	place(Career.GROTTO + Vector3(0, 3.2, 1.4), 1.36, 15, false)
	for i in 100:
		step(0.0, 0.3)
		if hits > 0:
			break
	check(hits > 0 and not scene.sim.hard_strike and scene.sim.speed > 4.0,
		"Shallow workshop glance leaves tangent speed instead of a hard stop")
	print("Workshop glance: %.1f m/s normal impact, %.1f m/s retained" % [max_impact, scene.sim.speed])

	place(Career.GROTTO + Vector3(0, -0.2, -0.1), 0.0, 10, true)
	step(0, 0, 0, {KEY_F: true}, 0.22)
	check(hits > 0 and scene.career.lanterns.custody == Career.Lanterns.Custody.ABOARD and scene.career.scrip == 0,
		"Contact cannot trigger a handover even in the berth interaction radius")

	place(Vector3(128, 18, -375), PI / 2, 0, false)
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Write an old pose inside a newly solid headland")
	scene.load_career()
	step()
	check(scene.sim.pos.distance_to(Career.HOME) < 1.0 and scene.career.cargo_mass() == Career.Lanterns.MASS,
		"Recover a buried legacy pose without deleting the stowed pod")

	place(Vector3(-14.5, 0.9, 22.5), 0.0, 26, true)
	scene.career.leg = Career.Leg.BLINK_RUN
	scene.career.lanterns.custody = Career.Lanterns.Custody.TOWED
	scene.career.lanterns.pod = Vector3(-14.5, 0.9, 32.5)
	scene.career.lanterns.line = 13.0
	var afloat_pod: Vector3 = scene.career.lanterns.pod
	for i in 90:
		step()
		if scene.sim.hard_strike:
			break
	check(scene.sim.hard_strike and scene.career.lanterns.custody == Career.Lanterns.Custody.FLOATING
		and scene.career.lanterns.pod.distance_to(afloat_pod) < 3.0
		and not scene.shore.pod_inside_shore(scene.career.lanterns.pod), "Hard strike drops the actual tow without losing it")
	tap(KEY_R)
	check(scene.sim.pos.distance_to(Career.HOME) < 1.0 and scene.career.scrip == 0, "Assisted recovery returns to safe water without paying")

func water_approach(destination: Vector3, radius: float, max_seconds: int) -> bool:
	for i in max_seconds * 60:
		var gap: float = scene.career.horizontal_distance(scene.sim.pos, destination)
		if gap <= radius and scene.sim.wet and scene.sim.speed <= 7.9:
			return true
		var aim_speed := clampf(gap * 0.26, 2.8, 9.5)
		var thrust := aim_speed * (0.15 + aim_speed * 0.00175) / 6.2 if scene.sim.wet and scene.sim.speed <= aim_speed else 0.0
		step(clampf((thrust - scene.sim.throttle) * 8.0, -1.0, 1.0), -0.40 if not scene.sim.wet else 0.0, steer_to(destination))
	return false

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	check(scene.no_save and scene.career.leg == Career.Leg.LANTERNS_OFFER, "Normal launcher loads isolated Lanterns scene")
	await physics_frame
	await physics_frame
	strike_tests()

	var reef_center := Vector3(Coast.REEF_CENTER.x, 0.9, Coast.REEF_CENTER.y)
	var reef_outer := reef_center + Vector3(cos(Coast.REEF_MOUTH), 0.0, sin(Coast.REEF_MOUTH)) * 58.0
	place(reef_outer, bearing(reef_outer, reef_center), 8.0)
	var reef_start: float = scene.career.clock
	check(water_approach(reef_center, 5.0, 14) and hits == 0, "Plane passes through the marked atoll opening into the lagoon")
	print("Reef mouth: %.2f s simulated across at least 53 m, no contact" % (scene.career.clock - reef_start))

	# Set down at the public slip after an actual water approach from outside.
	place(Region.NEEDLE_CHANNEL, bearing(Region.NEEDLE_CHANNEL, Region.NEEDLEHAVEN), 8.0)
	check(water_approach(Region.NEEDLEHAVEN, 7.0, 15) and hits == 0, "Needlehaven visitor lane is clear")
	scene.sim.steam = 0.20
	tap(KEY_H)
	check(scene.sim.steam >= 0.999 and scene.career.recovery_mooring == Region.NEEDLEHAVEN_ID, "Public slip services the aircraft")
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Save serviced mooring and floating pod")
	scene.career = Career.new()
	scene.load_career()
	tap(KEY_R)
	check(scene.sim.pos.distance_to(Region.NEEDLEHAVEN) <= 1.0 and scene.career.recovery_mooring == Region.NEEDLEHAVEN_ID,
		"Reload keeps the chosen recovery destination")
	check(scene.career.lanterns.custody == Career.Lanterns.Custody.FLOATING and scene.career.scrip == 0,
		"Reload keeps dropped cargo and proceeds")

	# Fly the charter with the same keys and motion path as the normal scene.
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.clock = 164.0
	var outer_slip := Career.GROTTO + Vector3(-14, 0, 11)
	place(outer_slip, bearing(outer_slip, Charter.HARBOR))
	tap(KEY_1)
	check(scene.career.charter.accepted == Charter.MAIL, "Pick up mail from Wren’s")
	var landing := Charter.HARBOR + Vector3(19, 0, 24)
	var touchdown_mark := Charter.HARBOR + Vector3(34, 0, 53)
	var departure: float = scene.career.clock
	for i in 60 * 38:
		var gap: float = scene.career.horizontal_distance(scene.sim.pos, touchdown_mark)
		if scene.sim.has_flown and gap <= 208:
			break
		var nose := 1.0 if scene.sim.wet else clampf((25.0 - scene.sim.pos.y - scene.sim.vs * 1.8) * 0.06 + 0.27, -0.9, 0.9)
		step(1.0 if scene.sim.speed < 41.0 or scene.sim.wet else -0.35, nose, steer_to(touchdown_mark))
	check(scene.sim.has_flown, "Wren’s water lane allows a loaded takeoff")
	if not capture_dir.is_empty():
		await capture("grotto-to-lampwick-in-flight")
	var splashed := water_approach(touchdown_mark, 17.0, 40)
	var made_inlet := water_approach(landing, 7.5, 20)
	check(splashed and scene.sim.landed, "Use open water outside the Lampwick bluff for splashdown")
	check(made_inlet and scene.sim.landed and hits == 0, "Between-port flight splashes down safely at Lampwick")
	var range_m: float = scene.career.horizontal_distance(scene.sim.pos, Charter.HARBOR)
	print("Wren’s to Lampwick mail: %.2f s simulated, %.1f m from inlet, %d shore contacts" % [scene.career.clock - departure, range_m, hits])
	tap(KEY_F)
	check(scene.career.charter.total_paid == 65, "Deliver the mail for exactly one full fare")
	tap(KEY_F)
	check(scene.career.charter.total_paid == 65, "Second handover does not pay again")
	check(scene.region_dressing.signal_powered, "Mast payoff lights the outer channel")

	pump_run()
	crown_run()
	if not capture_dir.is_empty():
		await scenery()
	DirAccess.remove_absolute(save_path)
	for player in scene.audio_cues.cues.values():
		player.stop()
	scene.free()
	await process_frame
	print("Shore and region: %d failures." % failures)
	quit(1 if failures else 0)

func pump_run() -> void:
	scene.career = Career.new()
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.clock = 75.0
	var water_lane := Career.GROTTO + Vector3(-14, 0, 11)
	place(water_lane, bearing(water_lane, Charter.CRANE))
	tap(KEY_2)
	check(scene.career.charter.accepted == Charter.PUMPS, "Load the crane freight")
	var departure: float = scene.career.clock
	for i in 60 * 45:
		var nose := 1.0 if scene.sim.wet else clampf((28.0 - scene.sim.pos.y - scene.sim.vs * 1.8) * 0.058 + 0.26, -0.83, 0.9)
		step(1.0 if scene.sim.wet or scene.sim.speed < 49.0 else -0.25, nose, steer_to(Charter.CRANE), {}, DT, scene.sim.wet and scene.sim.speed > 28.0)
		if scene.career.charter.may_deliver(scene.sim.pos, scene.sim.speed, scene.sim.wet):
			break
	check(hits == 0 and not scene.sim.wet, "Crane approach still clears terrain under load")
	print("Wren’s to Lampwick crane: %.2f s simulated, %d shore contacts" % [scene.career.clock - departure, hits])
	tap(KEY_F)
	check(scene.career.charter.total_paid == 130, "Heavy charter still pays the full one-time fare")

func crown_run() -> void:
	scene.career = Career.new()
	place(Career.HOME)
	tap(KEY_F)
	var departure: float = scene.career.clock
	for i in 60 * 55:
		var nose := 1.0 if scene.sim.wet else clampf((32.0 - scene.sim.pos.y - scene.sim.vs * 2.0) * 0.06 + 0.26, -0.9, 1.0)
		step(1.0 if scene.sim.wet or scene.sim.speed < 48.0 else -0.12, nose, steer_to(Career.CROWN))
		if scene.career.can_act(scene.sim.pos, scene.sim.speed, scene.sim.wet):
			break
	check(hits == 0 and scene.sim.has_flown, "Loaded normal Crown corridor clears shore contact")
	print("Jack’s to Crown handoff: %.2f s simulated, %d shore contacts" % [scene.career.clock - departure, hits])
	tap(KEY_F)
	check(scene.career.leg == Career.Leg.GROTTO_RUN and scene.career.scrip == 90, "Normal game pays the Crown handoff")

func scenery() -> void:
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.update_salvage_view(0.0)
	scene.hud_panel.visible = false
	scene.career.clock = 247.0
	scene.update_conditions()
	scene.cam.position = Region.NEEDLE_CHANNEL + Vector3(12, 13, 18)
	scene.cam.look_at(Region.NEEDLEHAVEN + Vector3(-13, 3.8, -4))
	await capture("needlehaven-public-slip")
	scene.career.clock = 213.0
	scene.update_conditions()
	scene.cam.position = Region.CROWN_LANDING + Vector3(-32, 25, 63)
	scene.cam.look_at(Region.CROWN_LANDING + Vector3(-6, 20, -3))
	await capture("crown-tenders-and-relay")
	scene.career.clock = 236.0
	scene.update_conditions()
	scene.cam.position = Region.LAMPWICK_QUAYS + Vector3(-39, 21, 48)
	scene.cam.look_at(Region.LAMPWICK_QUAYS + Vector3(19, 5.0, -6))
	await capture("lampwick-working-shore")
	scene.career.clock = 246.0
	scene.update_conditions()
	scene.cam.position = Vector3(-116, 43, -387)
	scene.cam.look_at(Vector3(-188, 4, -321))
	await capture("kettle-reef-opening")
	scene.career.leg = Career.Leg.BLINK_RUN
	scene.career.lanterns.custody = Career.Lanterns.Custody.SHOAL
	scene.career.lanterns.opening = 228.0
	scene.career.clock = 240.0
	scene.update_career(5.5, {})
	scene.update_conditions()
	scene.update_salvage_view(0.0)
	scene.cam.position = Vector3(-91, 17, -342)
	scene.cam.look_at(Vector3(-152, 5, -388))
	await capture("kettle-soundings")
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.clock = 291.0
	scene.update_conditions()
	scene.update_salvage_view(0.0)
	scene.cam.position = Career.GROTTO + Vector3(-81, 15, 46)
	scene.cam.look_at(Career.GROTTO + Vector3(-18, 10, -7))
	await capture("wrens-lit-channel")
