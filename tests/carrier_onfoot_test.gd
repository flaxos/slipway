extends SceneTree
## Milestone R3 · Colossal 310 m Landable Moving Carrier Airship (CSS Sovereign Dawn) &
## Hybrid On-Foot Pilot Walk verification suite.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://carrier-onfoot-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("R3 FAIL: " + label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func tap(code: int) -> void:
	tick(0, 0, 0, {code: true})
	tick()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	# 1. Pre-R3 migration & strict v2 corruption rejection
	var mig := Career.new()
	var leg := mig.record()
	leg.erase("leviathan")
	check(mig.restore(leg), "Pre-R3 save without 'leviathan' migrates cleanly")

	var bad_pay := mig.record()
	bad_pay["leviathan"] = {"pos": [500, 265, -700], "yaw": 1.4, "qualified": false, "landings_count": 0, "total_earned": 500}
	check(not Career.new().restore(bad_pay), "Rejects tampered leviathan total_earned when unqualified")

	var bad_pos := mig.record()
	bad_pos["leviathan"] = {"pos": [500], "yaw": 1.4}
	check(not Career.new().restore(bad_pos), "Rejects malformed leviathan pos array")

	# 2. Boot scene cleanly
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame

	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.clock = 216.0
	scene.career.scrip = 1200

	# Position 310 m carrier CSS Sovereign Dawn cruising east at 265 m over Sunbreak/Caldera border
	scene.career.leviathan.pos = Vector3(680.0, 265.0, -780.0)
	scene.career.leviathan.yaw = PI * 0.5
	scene.career.leviathan.speed = Leviathan.CRUISE_SPEED

	# Frame dramatic astern approach onto the 310 m cruising carrier!
	scene.sim.pos = scene.career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 12.0, 172.0))
	scene.sim.yaw = scene.career.leviathan.yaw
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.has_flown = true
	scene.sim.speed = 36.0
	scene.sim.throttle = 0.45
	scene.sim.vs = 0.0
	scene.cam.position = scene.career.leviathan.local_to_world(Vector3(-24.0, Leviathan.DECK_OFFSET_Y + 26.0, 215.0))
	for _i in 12:
		tick()
	await capture("carrier-approach-310m")

	# 3. Live Moving-Deck ON RUNWAY Touchdown + Relative Lock + Qualification Bounty (+180 scrip)!
	var bal_before: int = scene.career.balance()
	scene.sim.pos = scene.career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 2.8, 52.0))
	scene.sim.yaw = scene.career.leviathan.yaw
	scene.sim.speed = 28.0
	scene.sim.throttle = 0.0
	scene.sim.vs = -1.8
	scene.sim.wet = false
	scene.sim.on_deck = false
	var contacts := 0
	for _i in 220:
		tick(-1.0, 0.0, 0.0)
		if scene.sim.impact_speed > 0.0:
			contacts += 1
	check(contacts == 0, "Moving-deck touchdown on 310 m carrier had 0 collision strikes")
	check(scene.sim.on_deck and scene.career.leviathan.is_on_deck(scene.sim.pos), "Aircraft landed cleanly ON RUNWAY atop cruising 310 m carrier")
	check(scene.career.leviathan.qualified and scene.career.balance() == bal_before + Leviathan.QUALIFICATION_PAY, "First moving-deck carrier landing awarded exact-once +180 scrip bounty")

	# Prove aircraft rides solidly WITH the cruising carrier across > 40 m of sky!
	var pos_t0: Vector3 = scene.sim.pos
	for _i in 180:
		tick()
	var traveled := pos_t0.distance_to(scene.sim.pos)
	check(traveled > 38.0 and scene.sim.on_deck and scene.career.leviathan.is_on_deck(scene.sim.pos), "Landed aircraft rides locked to cruising 310 m carrier (traveled %.1f m)" % traveled)

	# 4. Hybrid On-Foot Pilot Walk (E) on the MOVING 310 m Carrier Flight Deck!
	tap(KEY_E)
	check(scene.pilot_walk.active and scene.pilot_walk.surface_kind == "carrier", "KEY_E stepped pilot out on foot onto moving 310 m carrier deck")
	var walk_t0: Vector3 = scene.pilot_walk.pos
	for _i in 55:
		tick(1.0, 0.0, 0.0, {}, _i == 25)  # walk forward along moving flight deck + hop!
	check(scene.pilot_walk.pos.distance_to(walk_t0) > 6.0 and scene.career.leviathan.is_on_deck(scene.pilot_walk.pos), "On-foot pilot walked cleanly down moving 310 m flight deck")
	scene.cam.position = scene.career.leviathan.local_to_world(Vector3(-18.0, Leviathan.DECK_OFFSET_Y + 9.0, 42.0))
	for _i in 4:
		tick()
	await capture("onfoot-moving-carrier-deck")

	# 5. Take Flagship Carrier Helm (H) right from on foot, steer the 310 m airship & verify parked plane rides along!
	tap(KEY_H)
	check(scene.career.leviathan.helm_active and not scene.pilot_walk.active, "KEY_H took helm of 310 m CSS Sovereign Dawn")
	var alt_before: float = scene.career.leviathan.pos.y
	var yaw_before: float = scene.career.leviathan.yaw
	for _i in 90:
		tick(0.8, 1.0, 0.6)
	check(scene.career.leviathan.pos.y > alt_before + 10.0 and absf(wrapf(scene.career.leviathan.yaw - yaw_before, -PI, PI)) > 0.15, "Carrier helm climbs altitude and turns 310 m flagship")
	check(scene.career.leviathan.is_on_deck(scene.sim.pos), "Parked aircraft stays locked on dorsal flight deck during helm maneuvers")
	await capture("carrier-helm-310m")

	# Return from Carrier Helm back into cockpit on flight deck!
	tap(KEY_H)
	check(not scene.career.leviathan.helm_active and scene.sim.on_deck, "KEY_H returns cleanly to aircraft cockpit on flight deck")

	# 6. Hybrid On-Foot Pilot Walk on Barnacle Jack's Sunbreak Wooden Pontoon Village!
	scene.sim.pos = Vector3(4.0, 0.9, 10.0)
	scene.sim.yaw = -0.6
	scene.sim.wet = true
	scene.sim.on_deck = false
	scene.sim.speed = 0.0
	scene.sim.throttle = 0.0
	tick()
	tap(KEY_E)
	check(scene.pilot_walk.active and scene.pilot_walk.surface_kind == "pontoon", "KEY_E steps pilot ashore onto Sunbreak Wooden Pontoon Village")
	for _i in 50:
		tick(1.0, 0.0, 0.0)
	await capture("onfoot-wooden-pontoon-village")
	tap(KEY_ESCAPE)
	check(not scene.pilot_walk.active, "Cleanly climbs back into aircraft from pontoon walk")

	# 7. Cold-reload persistence
	var saved: Dictionary = scene.career.record()
	var reloaded := Career.new()
	check(reloaded.restore(saved), "Milestone R3 career save reloads cleanly")
	check(reloaded.leviathan.qualified and reloaded.leviathan.landings_count == 1 and reloaded.balance() == scene.career.balance(), "Carrier qualification & exact balance persist across cold reload")

	scene.free()
	await process_frame
	print("Milestone R3 Colossal 310 m Carrier & On-Foot Walk suite: %d failures." % failures)
	quit(1 if failures else 0)
