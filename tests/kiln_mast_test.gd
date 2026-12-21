extends "res://tests/kiln_test.gd"

const Passage = Career.Passage
const Shift = Career.NightShift
var bumps := 0

func helm(power: float, lift: float, turn: float) -> void:
	tick(power, lift, turn)
	if scene.career.passage.impact:
		bumps += 1
		if bumps == 1:
			print("Carrier contact at ", scene.career.passage.pos)

func sail(target: Vector3, radius: float, speed: float) -> bool:
	var carrier = scene.career.passage
	for i in 60 * 80:
		var gap: Vector3 = target - carrier.pos
		if Vector2(gap.x, gap.z).length() < radius and absf(gap.y) < 5.0:
			return true
		var error := wrapf(atan2(gap.x, -gap.z) - carrier.yaw, -PI, PI)
		var desired := speed * maxf(0.0, cos(error))
		helm(clampf((desired / (Passage.MAX_SPEED * 0.86) - carrier.throttle) * 5.0, -1.0, 1.0),
			clampf(gap.y * 0.20 - carrier.heave * 0.26, -0.73, 0.73),
			clampf(error * 2.2 - carrier.turn_rate * 1.65, -1.0, 1.0))
	print("Unreached carrier waypoint ", target, ", carrier at ", carrier.pos)
	return false

func dock() -> void:
	var carrier = scene.career.passage
	for i in 60 * 40:
		if carrier.mooring_status(Passage.KILN).is_empty():
			break
		var gap: Vector3 = Region.KILN_MAST - carrier.pos
		var heading := PI / 2.0 + clampf(gap.z * 0.045, -0.34, 0.34)
		var error := wrapf(heading - carrier.yaw, -PI, PI)
		var desired := clampf(gap.x * 0.29, -3.0, 13.0) * maxf(0.0, cos(error))
		helm(clampf((desired / (Passage.MAX_SPEED * 0.86) - carrier.throttle) * 5.0, -1.0, 1.0),
			clampf(gap.y * 0.20 - carrier.heave * 0.26, -0.7, 0.7),
			clampf(error * 2.3 - carrier.turn_rate * 1.65, -1.0, 1.0))
	tap(KEY_U)
	check(carrier.berth == Passage.KILN and carrier.occupied(), "Slow eastbound approach secures Cormorant and Albatross")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	check(scene.no_save and scene.career.kiln.working(scene.career.clock), "Disposable fleet preview has Ada’s original workshop")
	scene.career.night_shift.stage = Shift.Stage.COMPLETE
	scene.career.night_shift.tow.custody = Tether.Custody.DELIVERED
	var opening_scrip: int = scene.career.scrip
	tap(KEY_Y)
	tap(KEY_F)
	check(scene.career.passage.occupied() and scene.career.night_shift.stage == Shift.Stage.BULK, "Hoist Albatross and load at Wren’s high mast")
	tap(KEY_B)
	check(scene.career.passage.occupied(), "Cannot lower the boat with bulk cargo aboard")
	tap(KEY_U)
	var departure: float = scene.career.clock
	for i in 60 * 20:
		if scene.career.passage.pos.y >= 132.0:
			break
		helm(0.0, 0.83, 0.0)
	check(sail(Vector3(249, 137, -248), 27.0, 19.0), "Climb clear of Wren’s before eastbound crossing")
	tap(KEY_L)
	check(scene.career.passage.occupied(), "Cannot launch from the loaded carrier underway")
	reload()
	check(scene.career.passage.occupied() and not scene.career.passage.moored()
		and scene.career.night_shift.stage == Shift.Stage.BULK, "Loaded carrier, hull position and trapeze survive an underway reload")
	check(sail(Vector3(860, 124, -246), 25.0, 23.0), "Loaded carrier clears the west cliffs")
	check(sail(Region.KILN_MAST - Vector3(65, 0, 0), 10.0, 10.0), "Align with Kiln’s high mast from the west")
	dock()
	check(bumps == 0, "No carrier contacts on the complete route")
	print("Loaded Cormorant Wren’s to Kiln mast: %.2fs, %d contacts" % [scene.career.clock - departure, bumps])
	await capture("cormorant-at-kiln", Region.KILN_MAST + Vector3(27, -17, -3), Vector3(-55, 31, 80))
	reload()
	check(scene.career.passage.berth == Passage.KILN and scene.career.night_shift.stage == Shift.Stage.BULK, "Reload the occupied Kiln mast before payout")
	tap(KEY_F)
	tap(KEY_F)
	reload()
	check(scene.career.scrip == opening_scrip + 210 and scene.career.night_shift.commissioned(), "One payout across repeat input and reload")
	tap(KEY_B)
	reload()
	check(scene.career.passage.berth == Passage.KILN and not scene.career.passage.occupied() and scene.sim.wet, "Lowered flying boat and distinct occupied mast both reload")
	tap(KEY_Y)
	check(scene.career.passage.occupied() and scene.career.passage.boat_id == Career.Service.ALBATROSS, "Hoist the same boat back from Kiln’s quay")
	DirAccess.remove_absolute(save_path)
	scene.free()
	print("Kiln high mast: %d failures." % failures)
	quit(0 if failures == 0 else 1)
