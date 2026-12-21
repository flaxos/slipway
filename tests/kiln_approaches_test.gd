extends "res://tests/kiln_test.gd"

func leg_to(target: Vector3, seconds: int, radius: float = 19.0) -> bool:
	for i in seconds * 60:
		if scene.sim.pos.distance_to(target) < radius:
			return true
		var nose := clampf((target.y - scene.sim.pos.y - scene.sim.vs * 2.2) * 0.051 + 0.24, -0.84, 0.92)
		tick(1.0 if scene.sim.speed < 43.0 else -0.36, nose, steer(target))
	return false

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	start_scene()
	await physics_frame
	await physics_frame
	scene.career.clock = 280.0
	await fly_in()
	check(contacts == 0, "Night west approach clears the shoreline")
	scene.career.service.exchange(Career.Service.WATER, 1.0)
	scene.career.clock = 190.0
	scene.sim = Flight.new()
	scene.sim.pos = Region.KILN_SOUTH_LEAD - Vector3(0, 0, -120)
	scene.sim.wet = false
	scene.sim.speed = 43.0
	scene.sim.throttle = 0.52
	scene.sim.yaw = face(Region.KILN_SOUTH_SLOT)
	check(Kiln.south_open(190) and not Kiln.south_open(265) and not Kiln.south_open(76), "Daylight, dense plume and darkness gate the south shoulder")
	check(leg_to(Region.KILN_SOUTH_SLOT, 15), "Moth crosses the south shoulder")
	await capture("south-shoulder", Region.KILN_SOUTH_EXIT, Vector3(-22, 10, 27))
	check(leg_to(Region.KILN_SOUTH_EXIT, 15, 29.0), "Moth descends into the protected basin")
	check(contacts == 0, "South flight and west night approach remain clear")
	reload()
	check(scene.career.service.active == Career.Service.MOTH and scene.sim.pos.y > 65.0, "Airborne position and fleet survive reload")
	DirAccess.remove_absolute(save_path)
	check(scene.career.kiln.tow.custody == Tether.Custody.SHOAL, "Graybox does not change legacy job custody")
	print("Kiln approaches: %d failures" % failures)
	quit(1 if failures else 0)
