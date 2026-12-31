extends SceneTree
## GPU frame-time benchmark for the harbour-builder runtime. Run on a graphical display with
## `--disable-vsync`; pass `-- --smoke` for a quick 30-frame pass. Logs median/p95 frame time,
## draw calls and primitives for First Light Bay, Kiln Bay and a chase-camera sweep over the bay.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const SHOTS := [
	["First Light Bay", FirstLightBay.CENTER + Vector3(40.0, 22.0, -70.0), FirstLightBay.CENTER + Vector3(0.0, 8.0, 60.0)],
	["Kiln Bay", Vector3(1067, 45, -239), Vector3(1176, 13, -302)],
	["Far Lantern Raft (busy)", Vector3(-1112.0, 24.0, -540.0), Vector3(-1184.0, 4.0, -595.0)],
	["Lanternmouth Bay", Vector3(-5015.0, 28.0, 856.0), Vector3(-5360.0, 12.0, 875.0)],
]
var frames := 600
var repeats := 3
var warmup := 300

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("bay_benchmark requires a graphical Godot renderer.")
		quit(1)
		return
	if "--smoke" in OS.get_cmdline_user_args():
		frames = 30
		repeats = 1
		warmup = 10
	root.unfocusable = true
	var world := Bay.instantiate()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.no_save = true
	root.add_child(world)
	world.cockpit_hud.hud_panel.hide()
	world.clock = 203.0
	if world.far_lantern != null and world.far_lantern.has_method("sync_raft_state"):
		world.far_lantern.sync_raft_state(203.0, "ferry", true, 2, true)
	for shot in SHOTS:
		world.pilot_walk.pos = shot[1]
		if world.frontier != null:
			world.frontier.update_streaming(shot[1], Vector2((shot[1] as Vector3).x, (shot[1] as Vector3).z).length() > 3800.0)
		world._update_conditions(true)
		world.cam.position = shot[1]
		world.cam.look_at(shot[2])
		await measure(shot[0], world, false)
	await measure("First Light Bay chase sweep", world, true)
	quit()

func measure(label: String, world, moving: bool) -> void:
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
		print("%s run %d: median %.2f ms, p95 %.2f ms, max %.2f ms, %.0f calls, %.0f primitives" % [
			label, run_index + 1, times[frames / 2], times[ceili(float(frames) * 0.95) - 1],
			times[frames - 1], draw_calls / frames, primitives / frames])

func set_track(world, progress: float) -> void:
	var a: Vector3 = FirstLightBay.CENTER + Vector3(15.5, 18.0, -260.0)
	var b: Vector3 = FirstLightBay.CENTER + Vector3(15.5, 10.0, -20.0)
	world.sim.pos = a.lerp(b, progress)
	world.plane.position = world.sim.pos
	world.plane.rotation = Vector3(0.0, PI, 0.0)
	world.cam.position = world.sim.pos + Vector3(-6.0, 6.2, -18.0)
	world.cam.look_at(world.sim.pos + Vector3(0.0, 1.0, 12.0))
