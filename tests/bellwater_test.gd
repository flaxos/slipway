extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Region = Career.Region
const Charter = Career.Charter
const DT := 1.0 / 60.0

var scene
var failures := 0
var contacts := 0
var capture_dir := ""
var save_path := "user://bellwater-proof-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false, dt := DT) -> void:
	scene.step_controls(dt, power, nose, turn, boost, keys)
	if scene.sim.impact_speed > 0:
		contacts += 1

func tap(code: int) -> void:
	tick(0, 0, 0, {code: true})
	tick()

func face(target: Vector3) -> float:
	return atan2(target.x - scene.sim.pos.x, scene.sim.pos.z - target.z)

func steer(target: Vector3) -> float:
	return clampf(wrapf(face(target) - scene.sim.yaw, -PI, PI) * 2.2, -1, 1)

func range_to(target: Vector3) -> float:
	return scene.career.horizontal_distance(scene.sim.pos, target)

func cruise_to(target: Vector3, approach_range: float) -> bool:
	for i in 60 * 100:
		if range_to(target) < approach_range and scene.sim.has_flown:
			return true
		var nose := 1.0 if scene.sim.wet else clampf((31.0 - scene.sim.pos.y - scene.sim.vs * 2.1) * 0.052 + 0.23, -0.9, 0.9)
		tick(1.0 if scene.sim.speed < 43 or scene.sim.wet else -0.38, nose, steer(target),
			{}, scene.sim.wet and scene.sim.speed > 22.0)
	return false

func water_to(target: Vector3, reach: float, timeout: int) -> bool:
	for i in 60 * timeout:
		var gap := range_to(target)
		if gap < reach and scene.sim.wet and scene.sim.speed < 8.0:
			return true
		var desired := clampf(gap * 0.23, 2.7, 10.5)
		var throttle := desired * (0.15 + desired * 0.00175) / 6.2 if scene.sim.wet and scene.sim.speed <= desired else 0.0
		tick(clampf((throttle - scene.sim.throttle) * 7.0, -1.0, 1.0), -0.48 if not scene.sim.wet else 0.0, steer(target))
	return false

func save_and_reload() -> void:
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Write isolated flight and packet custody")
	scene.career = Career.new()
	scene.load_career()
	tick()

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	check(scene.no_save and scene.sim.pos.is_equal_approx(Region.BASIN_PREVIEW), "Basin preview launches in the live main scene")
	check(scene.basin.cottage_count >= 65 and scene.basin.traffic.size() == 3, "Connected port has terraces, a second district and three working boats")
	await physics_frame
	await physics_frame

	# Open water east of the Lampwick shoals, within handoff range.
	scene.sim = Flight.new()
	scene.sim.pos = Charter.HARBOR + Vector3(25, 0, 24)
	scene.sim.yaw = face(Region.BASIN_GATE)
	scene.career.clock = 152.0
	tap(KEY_V)
	check(scene.career.packet == Career.Packet.OUTBOUND and scene.career.cargo_mass() == 105.0, "Lampwick issues one physical packet")
	var start: float = scene.career.clock
	check(cruise_to(Region.BASIN_GATE + Vector3(0, 0, -37), 42.0), "Fly through Bellwater’s marked gate from the starter coast")
	var open_water := Vector3(-216.0, 0.9, -2275.0)
	check(cruise_to(open_water, 210.0), "Cross the basin under control")
	check(water_to(open_water, 27.0, 44), "Splash down in open basin water")
	check(water_to(Region.BELLWATER, 11.0, 40), "Taxi into Bellwater’s working berth")
	print("Lampwick to Bellwater: %.2f s, %d contacts, approach %s" % [scene.career.clock - start, contacts, scene.sim.pos])
	check(contacts == 0 and scene.sim.landed, "Outbound route lands with zero shore contacts")
	tap(KEY_V)
	check(scene.career.packet == Career.Packet.REPLY and scene.career.cargo_mass() == 45.0 and scene.career.scrip == 0,
		"Quaymaster replaces the packet with a reply")
	scene.sim.steam = 0.3
	tap(KEY_H)
	check(scene.career.recovery_mooring == Region.BELLWATER_ID and scene.sim.steam >= 0.999, "Bellwater public slip replenishes steam and sets recovery")
	save_and_reload()
	check(scene.career.packet == Career.Packet.REPLY and scene.career.recovery_mooring == Region.BELLWATER_ID, "Reply and tow point survive cold reload")
	tap(KEY_R)
	check(range_to(Region.BELLWATER) < 1.0 and scene.career.cargo_mass() == 45.0, "Tow recovery stays clear of quay and keeps the reply")
	for i in 60 * 10:
		if absf(steer(Region.BASIN_GATE)) < 0.14:
			break
		tick(0.0, 0.0, steer(Region.BASIN_GATE))
	contacts = 0
	start = scene.career.clock
	check(cruise_to(Region.BASIN_GATE + Vector3(0, 0, 50), 49.0), "Depart Bellwater and fly through the gate southbound")
	var lee := Vector3(-75, 0.9, -756)
	check(cruise_to(lee, 207.0), "Fly back along the starter coast")
	check(water_to(lee, 25.0, 45), "Splash down east of Lampwick’s crane")
	check(water_to(Charter.HARBOR + Vector3(24, 0, 16), 11.0, 37), "Return to Lampwick’s water desk")
	print("Bellwater to Lampwick: %.2f s, %d contacts, approach %s" % [scene.career.clock - start, contacts, scene.sim.pos])
	check(contacts == 0 and scene.sim.landed, "Reply flight lands with zero shore contacts")
	tap(KEY_V)
	check(scene.career.packet == Career.Packet.COMPLETE and scene.career.scrip == Career.PACKET_PAY, "Lampwick pays one round-trip fare")
	save_and_reload()
	tap(KEY_V)
	check(scene.career.packet == Career.Packet.COMPLETE and scene.career.scrip == Career.PACKET_PAY, "Reloaded round trip cannot pay again")
	var lamp := Region.BASIN_GATE + Vector3(-147, 8.0, -42)
	scene.sim.pos = lamp + Vector3(0, 0, 13)
	scene.sim.wet = false
	scene.sim.speed = 72.0
	scene.sim.yaw = 0.0
	tick(1, 0, 0, {}, false, 0.34)
	check(scene.sim.hard_strike and scene.sim.pos.z > lamp.z and scene.career.scrip == Career.PACKET_PAY, "New lighthouse is swept-solid at full speed")
	if not capture_dir.is_empty():
		await pictures()
	DirAccess.remove_absolute(save_path)
	scene.free()
	await process_frame
	print("Bellwater: %d failures." % failures)
	quit(0 if failures == 0 else 1)

func capture(id: String, eye: Vector3, target: Vector3, clock: float) -> void:
	scene.sim.pos = eye
	scene.career.clock = clock
	scene.update_conditions()
	scene.basin.update_traffic(clock)
	scene.cam.position = eye
	scene.cam.look_at(target)
	for i in 18:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 basin view")
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)
	print("%s: %d native render primitives" % [id, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func pictures() -> void:
	scene.hud_panel.visible = false
	scene.plane.visible = false
	scene.wake.visible = false
	await capture("bellwater-basin", Vector3(195, 247, -1740), Vector3(-112, 102, -2440), 205.0)
	scene.plane.visible = true
	scene.plane.position = Vector3(-12, 75, -2004)
	scene.plane.rotation = Vector3(0.015, 0.58, -0.065)
	await capture("bellwater-approach", Vector3(8, 82, -1984), Vector3(-223, 45, -2390), 218.0)
	scene.plane.visible = false
	await capture("bellwater-quays", Vector3(-291, 19, -2210), Vector3(-427, 24, -2350), 243.0)
	await capture("east-cut-at-night", Vector3(289, 35, -2315), Vector3(429, 21, -2480), 277.0)
