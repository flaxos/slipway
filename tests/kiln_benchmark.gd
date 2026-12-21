extends SceneTree
## Run on the normal display with --disable-vsync. Log renderer identity externally.
const Lagoon = preload("res://game/lagoon.tscn")
const SHOTS := [
	["Far Lantern", Vector3(-1048, 29, -514), Vector3(-1190, 20, -576)],
	["Kiln Bay", Vector3(1067, 45, -239), Vector3(1176, 13, -302)],
]
const TRACK := [Vector3(805, 28, -252), Vector3(1030, 14, -247)]
var frames := 600
var repeats := 3
var warmup := 300

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Kiln comparison requires a graphical Godot renderer.")
		quit(1)
		return
	if "--smoke" in OS.get_cmdline_user_args():
		frames = 30
		repeats = 1
		warmup = 10
	root.unfocusable = true
	var world := Lagoon.instantiate()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	world.hud_panel.hide()
	world.plane.hide()
	for shot in SHOTS:
		world.sim.pos = shot[1]
		world.career.clock = 203.0
		world.last_sky_sample = -100.0
		world.update_conditions()
		world.cam.position = shot[1]
		world.cam.look_at(shot[2])
		await measure(shot[0], world, false)
	world.plane.show()
	await measure("Kiln chase camera sweep", world, true)
	quit()

func measure(name: String, world, moving: bool) -> void:
	for i in warmup:
		if moving:
			set_track(world, float(i) / warmup)
		await RenderingServer.frame_post_draw
	for run_index in repeats:
		var times: Array[float] = []
		var draw_calls := 0.0
		var primitives := 0.0
		for i in frames:
			if moving:
				set_track(world, float(i) / frames)
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			times.append((Time.get_ticks_usec() - start) / 1000.0)
			draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		times.sort()
		print("%s run %d: median %.2f ms, p95 %.2f ms, %.0f calls, %.0f primitives" % [
			name, run_index + 1, times[frames / 2], times[ceili(float(frames) * 0.95) - 1],
			draw_calls / frames, primitives / frames])

func set_track(world, progress: float) -> void:
	world.sim.pos = TRACK[0].lerp(TRACK[1], progress)
	world.plane.position = world.sim.pos
	world.plane.rotation.y = -PI / 2.0
	world.cam.position = world.sim.pos + Vector3(-20, 7, 6)
	world.cam.look_at(world.sim.pos + Vector3(12, 1, 0))
