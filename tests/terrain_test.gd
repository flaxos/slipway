extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Coast = preload("res://game/terrain/archipelago.gd")
const Career = preload("res://game/career.gd")
var scene
var target_dir := ""
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func fixture(pos: Vector3, target: Vector3, clock: float) -> void:
	scene.sim.pos = pos
	scene.sim.yaw = atan2(target.x - pos.x, pos.z - target.z)
	scene.sim.wet = pos.y < 1.1
	scene.sim.speed = 0.0 if scene.sim.wet else 38.0
	scene.sim.throttle = 0.0 if scene.sim.wet else 0.44
	scene.sim.vs = 0.0
	scene.career.clock = clock
	scene.cam.position = pos + Vector3(0, 4, 14)
	for i in 60:
		scene.step_controls(1.0 / 60.0, 0, 0, 0, false, {})

func capture(label: String) -> void:
	if target_dir.is_empty():
		return
	var times := PackedFloat64Array()
	for i in 54:
		await process_frame
		if i >= 6:
			times.append(root.get_process_delta_time() * 1000.0)
	await RenderingServer.frame_post_draw
	times.sort()
	var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Expected a native 1280×720 frame")
	check(primitives > 0 and calls > 0, "Renderer reports native primitives and draw calls")
	if frame != null:
		check(frame.save_png(target_dir.path_join(label + ".png")) == OK, "Write " + label)
	print("%s: %d rendered primitives, %d draw calls, %.1f ms median frame interval" % [
		label, primitives, calls, times[times.size() / 2]])

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			target_dir = arg.trim_prefix("--captures=")
	scene = Lagoon.instantiate()
	scene.no_save = true
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	var coast := scene.get_node("VerdigrisCoast") as Coast
	var expected_mouth := Vector2(Career.BLINK.x, Career.BLINK.z) - Coast.REEF_CENTER
	check(absf(wrapf(expected_mouth.angle() - Coast.REEF_MOUTH, -PI, PI)) < Coast.REEF_HALF_GAP,
		"The clear atoll opening faces the Kettle")
	for feature in coast.get_children():
		var bound: AABB = feature.transform * feature.mesh.get_aabb()
		for point in [Career.HOME, Career.GROTTO, Career.SLIP, Career.BLINK, Career.CROWN]:
			check(not bound.has_point(point), "Terrain overlaps an existing working point: " + str(feature.name))
	check(coast.full_triangles < 55000 and coast.lod_triangles < coast.full_triangles / 10,
		"Scene has a bounded terrain budget and simpler distance indices")
	print("Terrain: %d formations, %d full detail triangles, %d lowest LOD triangles." % [
		coast.get_child_count(), coast.full_triangles, coast.lod_triangles])
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	fixture(Vector3(44, 0.9, -307), Career.GROTTO + Vector3(15, 4, -11), 234.0)
	await capture("wrens-dusk-approach")
	fixture(Vector3(115, 0.9, -326), Career.GROTTO + Vector3(31, 4, -22), 218.0)
	scene.step_controls(1.0 / 60.0, 0, 0, 0, false, {KEY_C: true})
	for i in 60:
		scene.step_controls(1.0 / 60.0, 0, 0, 0, false, {})
	await capture("wrens-strata")
	scene.career.leg = Career.Leg.BLINK_RUN
	scene.career.lanterns.custody = Career.Lanterns.Custody.SHOAL
	fixture(Vector3(-108, 57, -399), Vector3(-198, 0, -294), 217.0)
	await capture("kettle-reef-opening")
	scene.free()
	await process_frame
	print("Terrain checks: %d failures." % failures)
	quit(1 if failures else 0)
