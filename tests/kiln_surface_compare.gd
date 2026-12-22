extends SceneTree
## Reproducible native 1280x720 dusk comparison capture for Kiln Bay cliffs & crane.
## Run with --tag=before or --tag=after and --captures=docs/evidence/kiln-polyhaven-surfaces

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Region = preload("res://game/region.gd")
const Kiln = preload("res://game/kiln_recovery.gd")
const DT := 1.0 / 60.0

var scene
var out_dir := ""
var tag := "before"

func _initialize() -> void:
	call_deferred("run")

func shoot(name_id: String, cam_pos: Vector3, look_at_pos: Vector3) -> void:
	scene.cam.position = cam_pos
	scene.cam.look_at(look_at_pos)
	scene.cam.fov = 56.0
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null and not out_dir.is_empty():
		var path := out_dir.path_join("%s-%s.png" % [name_id, tag])
		var err := img.save_png(path)
		print("Saved ", path, " (", img.get_size(), ", err=", err, ")")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			out_dir = arg.trim_prefix("--captures=")
		elif arg.begins_with("--tag="):
			tag = arg.trim_prefix("--tag=")

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame

	# Seed a crisp dusk arrival into restored Kiln Bay (clock = 247.0: warm golden-apricot raking dusk sun!)
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.service.accept(Career.Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.survey.home_watch = Career.Survey.Crew.IONA
	scene.career.kiln.start()
	scene.career.kiln.deliver(120.0)
	scene.career.night_shift.call_ferry(120.0)
	scene.career.clock = 246.0
	scene.last_sky_sample = -100.0
	scene.postcard = true
	scene.hud_panel.visible = false

	# Place Albatross flying the classic west dusk approach inside Kiln Bay mouth
	scene.sim = Flight.new()
	scene.sim.pos = Vector3(955.0, 22.0, -252.0)
	scene.sim.yaw = PI * 0.5 - 0.08
	scene.sim.pitch = -0.02
	scene.sim.roll = 0.06
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 46.0
	scene.sim.throttle = 0.58
	scene.step_controls(DT, 0.58, 0.0, 0.0, false, {})
	# Keep HUD hidden cleanly for pure surface comparison
	scene.postcard = true
	scene.hud_panel.visible = false
	scene.update_world_signs()

	# Shot 1: Classic dusk approach through Kiln Bay mouth — framing Albatross, caldera cliffs & Ada's quay/crane
	await shoot("dusk-approach", Vector3(910.0, 29.0, -242.0), Vector3(1148.0, 24.0, -295.0))

	# Shot 2: Close raking dusk pass along Kiln Bay's north/west caldera cliffs (directly tests seaside_rock normal+roughness)
	await shoot("dusk-cliffs-close", Vector3(975.0, 48.0, -320.0), Vector3(1095.0, 56.0, -455.0))

	# Shot 3: Close dusk view of Ada's gantry crane, boom, cross-braces & hoist block against caldera wall (tests rusty_metal_sheet)
	var slip := Region.KILN_SLIP
	var crane_focus := slip + Vector3(-7.0, 10.5, -18.5)
	await shoot("dusk-crane-close", slip + Vector3(-24.0, 12.5, -1.5), crane_focus)

	if tag == "redesigned":
		# Switch to sunlit golden late afternoon (clock = 216.0) to showcase the massive green mesas, town, airfield & caves clearly!
		scene.career.clock = 216.0
		scene.last_sky_sample = -100.0
		scene.step_controls(DT, 0.58, 0.0, 0.0, false, {})
		scene.postcard = true
		scene.hud_panel.visible = false
		scene.update_world_signs()

		# Shot 4: Aerial overview of Grand North Crown Mesa — Crown Town, Clocktower, Windmills, Arched Viaduct, Grounded Airfield & East Outpost
		await shoot("crown-mesa-town-airfield", Vector3(950.0, 195.0, -290.0), Vector3(1155.0, 112.0, -515.0))

		# Shot 5: Sea-level view of the sculpted basalt Caldera Grotto Cave behind The Lashings & craggy cliff rising above
		await shoot("sea-cave-grotto", Vector3(1038.0, 11.5, -312.0), Vector3(1048.0, 11.0, -384.0))

		# Shot 6: Wide caldera mouth framing SW Lighthouse Mesa, Natural Basalt Sea-Arch, Grounded South Beacons & Crown Town behind
		await shoot("mouth-lighthouse-arch", Vector3(620.0, 68.0, -255.0), Vector3(1080.0, 66.0, -290.0))

	print("Kiln surface compare [%s] done." % tag)
	quit(0)
