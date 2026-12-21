extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
var scene
var out_dir := ""
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func capture(label: String) -> void:
	if out_dir.is_empty():
		return
	var intervals := PackedFloat64Array()
	for i in 60:
		await process_frame
		if i > 8:
			intervals.append(root.get_process_delta_time() * 1000.0)
	await RenderingServer.frame_post_draw
	intervals.sort()
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native viewport size")
	check(frame.save_png(out_dir.path_join(label + ".png")) == OK, "Write " + label)
	print("%s: %d primitives, %d draws, %.2f ms median, %.2f ms p95 (frame interval)" % [
		label, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		intervals[intervals.size() / 2], intervals[int(intervals.size() * 0.95)]])

func cockpit_fixture() -> void:
	scene.career.clock = 240.0
	scene.sim.pos = Career.GROTTO + Vector3(-34, -0.15, 33)
	scene.sim.speed = 6.0
	scene.sim.throttle = 0.19
	var target := Career.GROTTO + Vector3(5.5, 5.0, -6.0)
	var route: Vector3 = target - scene.sim.pos
	scene.sim.yaw = atan2(route.x, -route.z)
	for i in 45:
		scene.step_controls(1.0 / 60.0, 0, 0, 0, false, {})
	var forward := Vector3(sin(scene.sim.yaw), 0, -cos(scene.sim.yaw))
	# A pilot-eye proof shot in the live world. The production camera stays chase/postcard.
	scene.cam.position = scene.sim.pos + forward * 0.46 + Vector3.UP * 1.54
	scene.cam.look_at(target)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			out_dir = arg.trim_prefix("--captures=")
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	check(scene.no_save and scene.career.leg == Career.Leg.LANTERNS_OFFER, "Disposable restored-lift preview")
	var rig: Node3D = scene.grotto_buildings
	for path in ["workshop/Structure", "lift_walkways/Structure", "LiftCage/lift_cage/Structure"]:
		var node: Node = rig.get_node_or_null(path)
		check(node is MeshInstance3D and node.mesh != null, "Integrated GLB structure " + path)
	for detail in rig.find_children("CloseDetail*", "MeshInstance3D", true, false):
		check(detail.visibility_range_end == 115.0, "Separate close geometry has a distance cutoff")
	check(rig.find_children("CloseDetail*", "MeshInstance3D", true, false).size() == 3, "All detailed prefab surfaces are present")
	check(rig.find_children("*", "CollisionShape3D", true, false).size() == 7, "Simple structure and cage proxies")

	scene.career.leg = Career.Leg.GROTTO_RUN
	scene.career.lift_working = false
	scene.sim.pos = Career.GROTTO
	scene.sim.speed = 0.0
	scene.career.clock = 238.0 + 8.5
	scene.step_controls(1.0 / 60, 0, 0, 0, false, {})
	var parked: float = rig.cage.position.y
	var parked_rope: float = rig.cable.scale.y
	scene.step_controls(1.0 / 60, 0, 0, 0, false, {})
	check(is_equal_approx(parked, rig.cage.position.y), "Unrepaired cage remains parked")
	scene.step_controls(1.0 / 60, 0, 0, 0, false, {KEY_F: true})
	check(scene.career.lift_working and rig.cage.position.y > parked + 10 and rig.cable.scale.y < parked_rope - 10,
		"Normal regulator delivery powers the real cage and moving cable")
	var saved_state: Dictionary = scene.career.record()
	var restored := Career.new()
	check(restored.restore(saved_state), "Repair state still loads from career data")
	rig.set_lift_state(restored.clock, restored.lift_working)
	check(rig.cage.position.y > parked + 10.0, "Restored repair state drives the cage")

	if not out_dir.is_empty():
		cockpit_fixture()
		await capture("wrens-workshop-cockpit")
		scene.hud_panel.visible = false
		scene.career.clock = 246.75
		scene.update_conditions()
		scene.update_career(0.0, {})
		scene.cam.position = Career.GROTTO + Vector3(23, 11, 12)
		scene.cam.look_at(Career.GROTTO + Vector3(5.0, 8.0, -6.4))
		await capture("wrens-lift-and-cliff-walk")
		scene.cam.position = Career.GROTTO + Vector3(17.2, 15.1, 2.6)
		scene.cam.look_at(Career.GROTTO + Vector3(10.7, 14.5, -5.0))
		await capture("wrens-cage-close")
	scene.free()
	await process_frame
	print("Grotto models: %d failures." % failures)
	quit(1 if failures else 0)
