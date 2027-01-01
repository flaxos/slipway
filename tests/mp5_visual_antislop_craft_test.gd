extends SceneTree
## MP-5 asset wiring, badge inspection states and streaming ropeway geometry.
## Native: ./play.sh [--low] --resolution 1280x720 --script tests/mp5_visual_antislop_craft_test.gd -- --capture-dir=/tmp/mp5

const BayFreight := preload("res://game/bay/bay_freight.gd")
const Bay := preload("res://game/bay/bay_main.tscn")
const FirstLight := preload("res://game/bay/first_light_bay.gd")
const FreightRig := preload("res://game/bay/bay_logistics.gd")
const RadioCard := preload("res://game/radio_card.gd")
const WorldSign := preload("res://game/rendering/world_sign.gd")

var passes := 0
var failures := 0
var capture_dir := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("PASS: ", what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _shot(bay, filename: String, where: Vector3, focus: Vector3) -> void:
	if capture_dir.is_empty():
		return
	bay.cam.global_position = where
	bay.cam.look_at(focus)
	for node in bay.find_children("*", "Label3D", true, false):
		if node is WorldSign:
			node.refresh_for_camera(bay.cam)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var saved := frame.save_png(capture_dir.path_join(filename))
	_check(frame.get_size() == Vector2i(1280, 720) and saved == OK, "Captured " + filename)

func _frontier_segments(cable: MultiMeshInstance3D, rope: Dictionary) -> Array[PackedVector3Array]:
	var segments: Array[PackedVector3Array] = []
	for i in cable.multimesh.instance_count:
		if DisplayServer.get_name() == "headless":
			# The dummy renderer does not retain MultiMesh instance transforms.
			var count := cable.multimesh.instance_count
			segments.append(PackedVector3Array([
				FreightRig._frontier_catenary(rope["p0"], rope["p1"], rope["sag"], float(i) / count),
				FreightRig._frontier_catenary(rope["p0"], rope["p1"], rope["sag"], float(i + 1) / count),
			]))
		else:
			var segment := cable.global_transform * cable.multimesh.get_instance_transform(i)
			var offset := segment.basis.y / 2.0
			segments.append(PackedVector3Array([segment.origin - offset, segment.origin + offset]))
	return segments

func _check_loaded_trolleys(bay, line: Dictionary, rope: Dictionary, samples: Array,
		cable: MultiMeshInstance3D = null) -> void:
	var segments: Array[PackedVector3Array] = []
	var rope_radius := 0.0
	if cable != null:
		segments = _frontier_segments(cable, rope)
		rope_radius = (cable.multimesh.mesh as CylinderMesh).top_radius
	var step_s := 0.1
	var travel: float = step_s * BayFreight.HEAVY_LINK_SPEED_MULT / bay.logistics.span_seconds(line)
	var maximum_error := 0.0
	for sample in samples:
		line["flow_forward"] = sample[3]
		line["progress"] = sample[1]
		line["progress_2"] = sample[2]
		bay.logistics.step(step_s, 7.0, null)
		if cable == null:
			segments.clear()
			for seg: MeshInstance3D in rope["segs"]:
				var offset := seg.global_basis.y / 2.0
				segments.append(PackedVector3Array([seg.global_position - offset, seg.global_position + offset]))
				rope_radius = (seg.mesh as CylinderMesh).top_radius * seg.scale.x
		_check(is_equal_approx(line["progress"], sample[1] + travel)
			and is_equal_approx(line["progress_2"], sample[2] + travel)
			and line["carrying"] == "driftwood" and line["carrying_2"] == "planks",
			"Both loaded trolleys advance at freight speed (%s)" % sample[0])
		var seated := true
		var p0: Vector3 = rope["p0"]
		var run: Vector3 = rope["p1"] - p0
		run.y = 0.0
		for key in ["crate", "crate_2"]:
			var trolley: Node3D = rope[key]
			var progress: float = line["progress"] if key == "crate" else line["progress_2"]
			var expected := progress if sample[3] else 1.0 - progress
			var shown := (trolley.global_position - p0).dot(run) / run.length_squared()
			seated = seated and absf(shown - expected) < 0.03
			var wheels := trolley.find_children("TrolleyWheel*", "MeshInstance3D", true, false)
			seated = seated and trolley.visible and wheels.size() == 2
			for wheel: MeshInstance3D in wheels:
				var closest := Vector3.ZERO
				var minimum := INF
				for segment in segments:
					var point := Geometry3D.get_closest_point_to_segment(wheel.global_position, segment[0], segment[1])
					var distance := point.distance_to(wheel.global_position)
					if distance < minimum:
						minimum = distance
						closest = point
				# The mesh is a 12-sided, bevelled wheel of nominal radius 0.22 m.
				var error := absf(minimum - (0.22 + rope_radius))
				maximum_error = maxf(maximum_error, error)
				seated = seated and error <= 0.018
				seated = seated and absf((closest - wheel.global_position).dot(trolley.global_basis.x)) < 0.025
			var load := trolley.find_child("CargoCrate", true, false) as Node3D
			seated = seated and load != null and load.global_basis.y.normalized().dot(Vector3.UP) > 0.99
		_check(seated, "Both wheels on both trolleys sit on the cable with hanging cargo (%s)" % sample[0])
	print("MP-5 maximum wheel contact error: %.2f cm" % (maximum_error * 100.0))

func _run() -> void:
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
	var bay = Bay.instantiate()
	bay.no_save = true
	bay.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(bay)
	await process_frame

	var rock := bay.frontier._rock_mats.get("caldera") as ShaderMaterial
	_check(rock != null and float(rock.get_shader_parameter("frontier_wet_rock")) == 1.0
		and (rock.get_shader_parameter("base_tint") as Color).r > 0.4,
		"Caldera material binds the warm coastal rock and shadow floor")
	var grove := bay.bay.find_child("BayCoastalPines", true, false) as MultiMeshInstance3D
	_check(grove != null and grove.multimesh.instance_count == 34 and grove.multimesh.mesh.get_surface_count() == 1
		and (grove.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0,
		"First Light coastal grove retains 34 placements with one vertex-painted instanced surface")
	var apron := bay.bay.find_child("FirstLightApronAndSwitchback", true, false) as Node3D
	_check(apron != null and apron.find_children("*mp5_coastal_sleeper*", "MeshInstance3D", true, false).size() == 10,
		"Both First Light stair runs use five modeled treads")
	var envelope := bay.carrier_view.find_child("SovereignEnvelopePort", true, false) as Node3D
	_check(envelope != null and bay.carrier_view.has_node("SovereignEnvelopeStarboard")
		and bay.carrier_view.find_children("*mp5_sovereign_fins*", "MeshInstance3D", true, false).size() == 2,
		"Sovereign Dawn uses twin ribbed envelopes and two bespoke tail assemblies")

	var origin := FirstLight.CENTER + Vector3(11.0, 2.2, 65.0)
	var rec := {"pos": origin, "kit_id": "foundry_furnace"}
	var running := {"output_rack": ["ingot_metal", "planks", "coal_coke", "brass"], "progress": 0.35,
		"recipe_id": "smelt_ore_ingots", "maintenance_wear": 0.1}
	var power := {"status": "POWERED", "torque": 90.0, "speed_mult": 1.0}
	var gauge: Dictionary = bay.power_net._ensure_gauge("mp5_fixture", rec)
	bay.industry._sync_station_visual("mp5_fixture", rec, running, true, power)
	var industry_vis: Dictionary = bay.industry._station_visuals["mp5_fixture"]
	var badge := industry_vis["label"] as WorldSign
	_check(gauge["needle"] != null and gauge["label"] == null and badge.visibility_range_end == 26.0,
		"Industry and power share one machine badge and keep the analog gauge")
	var slots: Array = industry_vis["crates"]
	_check(slots[0].get_meta(&"cargo_prop") == "ingots" and slots[1].get_meta(&"cargo_prop") == "planks"
		and slots[2].get_meta(&"cargo_prop") == "crate" and slots[3].get_meta(&"cargo_prop") == "brass"
		and slots[3].position.y > slots[0].position.y and not slots[4].visible,
		"Occupied rack slots display the appropriate parcels and stack on the lower row")
	var first_parcel: Node = slots[0].get_child(0)
	bay.industry._sync_station_visual("mp5_fixture", rec, running, true, power)
	_check(slots[0].get_child(0) == first_parcel, "An unchanged output does not rebuild cargo geometry")
	running["output_rack"] = ["planks"]
	bay.industry._sync_station_visual("mp5_fixture", rec, running, true, power)
	_check(slots[0].get_meta(&"cargo_prop") == "planks" and not slots[1].visible,
		"Collecting or changing cargo resyncs the visible rack")

	bay.cam.global_position = badge.global_position + Vector3(0, 0, 12)
	bay.cam.look_at(badge.global_position)
	badge.refresh_for_camera(bay.cam)
	_check(badge.text.contains("Powered · 90 Tq") and badge.text.contains("Wear 10%") and badge.text.ends_with("[F]"),
		"Nearby inspection reports production, torque and interaction details")
	bay.cam.look_at(badge.global_position + Vector3(25, 0, 0))
	badge.refresh_for_camera(bay.cam)
	_check(badge.text == "Foundry Furnace · Running", "Looking away keeps the badge concise")
	bay.cam.set_meta(&"building", true)
	badge.refresh_for_camera(bay.cam)
	_check(badge.text.contains("Wear"), "Build camera can inspect the same badge")
	bay.cam.remove_meta(&"building")
	bay.cam.global_position = badge.global_position + Vector3(0, 0, 23)
	badge.refresh_for_camera(bay.cam)
	_check(badge.modulate.a > 0.0 and badge.modulate.a < 1.0, "Badge fades smoothly inside the final eight metres")
	bay.cam.global_position = badge.global_position + Vector3(0, 0, 32)
	badge.refresh_for_camera(bay.cam)
	_check(is_zero_approx(badge.modulate.a) and is_zero_approx(badge.outline_modulate.a), "Text and outline fade out together")

	var p0 := Vector3(6200, 6, 0)
	var p1 := Vector3(6150, 38, 10)
	var mid := FreightRig._frontier_catenary(p0, p1, 3.0, 0.5)
	_check(FreightRig._frontier_catenary(p0, p1, 3.0, 0.0) == p0
		and FreightRig._frontier_catenary(p0, p1, 3.0, 1.0) == p1
		and mid.y < p0.lerp(p1, 0.5).y - 2.5
		and mid.is_equal_approx(FreightRig._frontier_catenary(p1, p0, 3.0, 0.5)),
		"Steel span follows the same sagging catenary in both travel directions")
	bay.logistics.endpoints["mp5_a"] = {"anchor": p0, "pos": p0}
	bay.logistics.endpoints["mp5_b"] = {"anchor": p1, "pos": p1}
	var line := {"id": "mp5_rope", "from_id": "mp5_a", "to_id": "mp5_b", "heavy": true,
		"active": true, "carrying": "driftwood", "carrying_2": "planks"}
	bay.logistics.links.append(line)
	bay.logistics.rebuild_visuals()
	var rope: Dictionary = bay.logistics._link_nodes["mp5_rope"]
	var cable := (rope["root"] as Node3D).get_node("FrontierSteelCatenary") as MultiMeshInstance3D
	_check(cable.multimesh.instance_count == FreightRig.FRONTIER_ROPE_SEGMENTS
		and (rope["crate"] as Node3D).has_node("CableTrolleyGLB")
		and (rope["crate_2"] as Node3D).get_child_count() > 0,
		"Frontier line batches its steel span and both loads have pulley trolleys")
	_check_loaded_trolleys(bay, line, rope, [
		["uphill", 0.85, 0.65, true],
		["downhill", 0.30, 0.05, false],
	], cable)
	var level_end := Vector3(p1.x, p0.y, p1.z)
	bay.logistics.endpoints["mp5_b"] = {"anchor": level_end, "pos": level_end}
	bay.logistics.rebuild_visuals()
	rope = bay.logistics._link_nodes["mp5_rope"]
	cable = (rope["root"] as Node3D).get_node("FrontierSteelCatenary") as MultiMeshInstance3D
	_check_loaded_trolleys(bay, line, rope, [["sag", 0.49, 0.54, true]], cable)
	bay.logistics.sync_frontier_visual_visibility(bay.frontier)
	_check(not (rope["root"] as Node3D).visible, "Unloaded Frontier chunks hide the whole rig")

	var local_a := Vector3(5.0, 3.0, 5.0)
	var local_b := Vector3(17.0, 6.0, 7.0)
	bay.logistics.endpoints["mp5_a"] = {"anchor": local_a, "pos": local_a}
	bay.logistics.endpoints["mp5_b"] = {"anchor": local_b, "pos": local_b}
	bay.logistics.rebuild_visuals()
	rope = bay.logistics._link_nodes["mp5_rope"]
	_check_loaded_trolleys(bay, line, rope, [["swaying local cable", 0.44, 0.26, true]])
	(rope["root"] as Node3D).hide()

	var radio = bay.cockpit_hud.radio_card
	var seen := {}
	for id: String in RadioCard.CAST:
		radio.show_beat(id, "Test call", "FIRST LIGHT")
		seen[radio.portrait.cell] = true
	_check(seen.size() == RadioCard.CAST.size() and seen.size() == 17
		and RadioCard.PORTRAIT_ATLAS.get_size() == Vector2(384, 768),
		"Each radio speaker selects a unique painted portrait")
	if not capture_dir.is_empty():
		(industry_vis["root"] as Node3D).hide()
		(gauge["root"] as Node3D).hide()
		bay.clock = 170.0
		bay._update_conditions(true)
		bay._sync_world_views(0.016)
		bay.show_radio("Welcome to First Light Bay. The beach steps are just ahead.")
		await _shot(bay, "first-light-steps-and-radio.png", FirstLight.CENTER + Vector3(14.8, 4.55, 49.5),
			FirstLight.CENTER + Vector3(11.5, 1.8, 61.3))
		radio.dismiss()
		await _shot(bay, "coastal-pines.png", FirstLight.CENTER + Vector3(-36.0, 6.8, 72.0),
			FirstLight.CENTER + Vector3(-31.0, 4.6, 84.0))
	bay.queue_free()
	await process_frame
	print("MP-5 RESULT: %d passed, %d failed" % [passes, failures])
	quit(1 if failures else 0)
