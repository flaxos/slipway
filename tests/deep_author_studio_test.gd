extends SceneTree
## Sprint D4 Verification Suite:
##  1) F9 World & Town Studio + Free-Fly Author Camera (WASD/Space/Arrows) without moving grounded player.
##  2) Live TerrainStampManager authoring (Plateau, Carved Mesa, Sea Arch), ShoreContact colliders,
##     walkable plateau tops, BayBuilder structural anchoring (0 hops), BayNavGraph registration & removal.
##  3) Unified JSON v2 Prefabs (stamps + pieces): 4 curated starter prefabs in game/prefabs/,
##     Studio Save-to-JSON v2 round-trip & rotated re-stamping at a new bay coordinate.
##  4) BaySave terrain_stamps persistence & strict corruption rejection.
##  5) Prefab-driven ProcgenFrontier loading & stamping authored game/prefabs/*.json prefabs!

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")

var _failures: Array[String] = []
var _capture_dir := ""
var _low_mode := false

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("FAIL: " + msg)

func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			_capture_dir = args[i + 1]
		elif args[i].begins_with("--capture-dir="):
			_capture_dir = args[i].trim_prefix("--capture-dir=")
		elif args[i] == "--low":
			_low_mode = true

func _snap(filename: String) -> void:
	if _capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	for _i in 6:
		await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	var prefix := "low_" if _low_mode else ""
	var out := _capture_dir.path_join(prefix + filename)
	var err := img.save_png(out)
	_check(err == OK, "Capture %s saved cleanly" % out)

func _frame_cam(scene: Node, pos: Vector3, look: Vector3) -> void:
	var cam: Camera3D = scene.cam
	if cam != null:
		cam.global_position = pos
		cam.look_at(look, Vector3.UP)

func _has_static_collider(node: Node) -> bool:
	if node is StaticBody3D:
		return true
	for ch in node.get_children():
		if _has_static_collider(ch):
			return true
	return false

func _initialize() -> void:
	_parse_args()
	_run.call_deferred()

func _run() -> void:
	var scene := Bay.instantiate()
	scene.no_save = true
	scene.force_low_cli = _low_mode
	get_root().add_child(scene)
	await process_frame
	await process_frame
	scene.process_mode = Node.PROCESS_MODE_DISABLED

	var c: Vector3 = FirstLightBay.CENTER
	scene.clock = 216.0

	# ------------------------------------------------------------------
	# 1. F9 WORLD & TOWN STUDIO + FREE-FLY CAMERA
	# ------------------------------------------------------------------
	var foot_start: Vector3 = scene.pilot_walk.pos
	scene.step_input(0.05, {"keys": {KEY_F9: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.town_author and scene.build_mode and scene.studio_panel.visible,
		"KEY_F9 opened World & Town Studio Drawer cleanly")
	var cam_start: Vector3 = scene.studio_cam_pos
	for _i in 15:
		scene.step_input(0.1, {"walk": 1.0, "walk_turn": 0.4, "sprint": true, "keys": {KEY_SPACE: true, KEY_RIGHT: true}})
	_check(scene.studio_cam_pos.distance_to(cam_start) > 25.0 and scene.studio_cam_pos.y > cam_start.y + 10.0,
		"Free-Fly Studio Camera flew smoothly (dist=%.1f m, y=%.1f -> %.1f)" % [
			scene.studio_cam_pos.distance_to(cam_start), cam_start.y, scene.studio_cam_pos.y])
	_check(scene.pilot_walk.pos.distance_to(foot_start) < 0.05,
		"Flying Studio Camera kept grounded aviator safely stationary on wharf")

	# ------------------------------------------------------------------
	# 2. LIVE TERRAIN STAMP AUTHORING -> COLLIDER + WALKABLE + SUPPORT + NAVGRAPH
	# ------------------------------------------------------------------
	scene.studio_panel.select_tab("stamps")
	_check(scene.studio_tab == "stamps", "Switched Studio Drawer to Landforms (stamps) tab")
	# Scale up via KEY_BRACKETRIGHT -> 1.2x
	scene.step_input(0.05, {"keys": {KEY_BRACKETRIGHT: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(absf(scene.studio_scale_w - 1.2) < 0.05 and absf(scene.studio_scale_h - 1.2) < 0.05,
		"KEY_BRACKETRIGHT scaled Terrain Stamp to 1.2x (%.2f, %.2f)" % [scene.studio_scale_w, scene.studio_scale_h])

	# Place authored Basalt Plateau at open cove west (-54, 0, -28)
	var plat_pos := c + Vector3(-54.0, 0.0, -28.0)
	var plat_rec: Dictionary = scene.terrain_stamps.place_stamp("plateau", plat_pos, 0.25, 1.2, 1.2, scene.save)
	_check(not plat_rec.is_empty(), "Stamped authored Basalt Build Plateau live in cove")
	var plat_top_y: float = float(plat_rec["top_y"])
	var plat_top := Vector3(plat_pos.x, plat_top_y, plat_pos.z)
	_check(_has_static_collider(plat_rec["node"]), "Authored Plateau mounted real ShoreContact StaticBody3D terrain collider")
	_check(absf(scene.terrain_stamps.walkable_floor_near(plat_top, plat_top_y) - plat_top_y) < 0.1,
		"Authored Plateau registered live walkable top (y=%.1f m)" % plat_top_y)
	_check(absf(scene.bay_builder.ground_support_y(plat_top, scene.save) - plat_top_y) < 0.2,
		"BayBuilder ground_support_y recognizes authored Plateau immediately")

	# Place Watch Shack & Flak Turret directly on the newly stamped Plateau -> 0-hop anchored!
	var p_shack: Dictionary = scene.bay_builder.place_piece("watch_lantern_shack", plat_top + Vector3(-3.0, 0.0, 1.5), 0.2, true, scene.save)
	var p_tur: Dictionary = scene.bay_builder.place_piece("flak_turret_dock", plat_top + Vector3(4.0, 0.0, -2.5), 0.0, true, scene.save)
	_check(not p_shack.is_empty() and int(p_shack["support_hops"]) == 0 and not p_tur.is_empty() and int(p_tur["support_hops"]) == 0,
		"Built Watch Shack & Flak Turret anchored (0 hops) directly on live-authored Plateau!")
	_check(scene.visitors.nav_graph.nearest_node(plat_top) >= 0,
		"BayNavGraph auto-registered walkable nodes on authored Plateau")

	# Also place Carved Sea-Cave Mesa & Sea Arch -> verify remove_nearest deletes Sea Arch cleanly!
	var mesa_rec: Dictionary = scene.terrain_stamps.place_stamp("carved_mesa", c + Vector3(-92.0, 0.0, -44.0), -0.4, 1.0, 1.0, scene.save)
	var arch_pos := c + Vector3(-26.0, 0.0, -64.0)
	var arch_rec: Dictionary = scene.terrain_stamps.place_stamp("sea_arch", arch_pos, 0.3, 0.9, 0.9, scene.save)
	_check(not mesa_rec.is_empty() and not arch_rec.is_empty() and scene.terrain_stamps.placed.size() == 3,
		"Stamped Carved Sea-Cave Mesa & Volcanic Sea Arch (count=%d)" % scene.terrain_stamps.placed.size())

	scene.npr.convert_subtree(scene.bay_builder)
	scene._sync_studio_panel()
	scene._update_conditions(true)
	_frame_cam(scene, plat_pos + Vector3(32.0, 26.0, 42.0), plat_pos + Vector3(-12.0, 10.0, -6.0))
	await _snap("d4-01-studio-terrain-stamp-authoring.png")

	# Delete the Sea Arch cleanly
	var rm_res: Dictionary = scene.terrain_stamps.remove_nearest(arch_pos, 25.0, scene.save)
	_check(bool(rm_res.get("ok", false)) and scene.terrain_stamps.placed.size() == 2,
		"Removed authored Sea Arch cleanly (remaining=%d)" % scene.terrain_stamps.placed.size())

	# ------------------------------------------------------------------
	# 3. JSON v2 PREFAB LIBRARY (4 CURATED + SAVE/RE-STAMP ROTATED ROUND-TRIP)
	# ------------------------------------------------------------------
	var curated := ProcgenFrontier.load_authored_prefabs()
	_check(curated.size() == 4, "All 4 curated starter JSON v2 prefabs loaded from game/prefabs/ (got %d)" % curated.size())

	# Save current Studio bay (2 Terrain Stamps + 2 Kit Pieces) -> JSON v2 file!
	var custom_path := "user://d4-studio-v2-%d.json" % OS.get_process_id()
	_check(scene.save_town_prefab("d4_custom_bastion", custom_path, c) == OK, "Exported Studio JSON v2 prefab cleanly")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(custom_path))
	_check(parsed is Dictionary and int((parsed as Dictionary).get("version", 0)) == 2
		and ((parsed as Dictionary).get("stamps", []) as Array).size() == 2
		and ((parsed as Dictionary).get("pieces", []) as Array).size() == 2,
		"Exported JSON v2 prefab contains version=2, 2 terrain stamps & 2 kit pieces")

	# Switch Studio Drawer to Prefabs tab & stamp curated cliffside_watch_bastion rotated PI/2 at East Cove!
	scene.studio_panel.select_tab("prefabs")
	var bastion_origin := c + Vector3(68.0, 0.0, -34.0)
	var stamped_cnt: int = scene.load_town_prefab("res://game/prefabs/cliffside_watch_bastion.json", bastion_origin, PI * 0.5, false)
	_check(stamped_cnt == 3 and scene.terrain_stamps.placed.size() == 3,
		"Stamped curated cliffside_watch_bastion.json rotated 90 deg (+1 plateau stamp, +3 pieces)")

	scene.npr.convert_subtree(scene.bay_builder)
	scene._sync_studio_panel()
	scene._update_conditions(true)
	_frame_cam(scene, bastion_origin + Vector3(-28.0, 22.0, 32.0), bastion_origin + Vector3(0.0, 11.0, 0.0))
	await _snap("d4-02-studio-prefab-library-stamp.png")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(custom_path))
	scene.set_town_author(false)

	# ------------------------------------------------------------------
	# 4. BAYSAVE terrain_stamps ROUND-TRIP & CORRUPTION REJECTION
	# ------------------------------------------------------------------
	var rec: Dictionary = scene.save.record()
	var s2 := BaySave.new()
	_check(s2.restore(rec) and s2.terrain_stamps.size() == 3,
		"BaySave restored all 3 authored terrain_stamps cleanly")
	var bad_rec: Dictionary = rec.duplicate(true)
	bad_rec["bay"]["terrain_stamps"] = [{"id": "bad_1", "kind": "floating_moon", "pos": [0, 0, 0], "yaw": 0.0, "scale_w": 99.0, "scale_h": 1.0}]
	_check(not s2.restore(bad_rec) and s2.terrain_stamps.size() == 3,
		"BaySave rejected corrupt terrain_stamps without overwriting valid save")

	# ------------------------------------------------------------------
	# 5. PREFAB-DRIVEN PROCGEN FRONTIER ("ONE KIT, THREE USERS")
	# ------------------------------------------------------------------
	var f_spec: Dictionary = ProcgenFrontier.describe_chunk(6, 0)
	_check(not str(f_spec.get("prefab_source", "")).is_empty() and str(f_spec.get("prefab_source", "")).begins_with("res://game/prefabs/"),
		"ProcgenFrontier chunk (6,0) stamped authored JSON prefab: %s (%s)" % [
			str(f_spec.get("prefab_id", "")), str(f_spec.get("prefab_source", ""))])
	var f_pos: Vector3 = f_spec["dock_pos"]
	scene.frontier.update_streaming(f_pos, true)
	_check(scene.frontier.active_chunks.has(Vector2i(6, 0)), "Frontier chunk (6,0) streamed live with authored prefab structures")
	scene._update_conditions(true)
	_frame_cam(scene, f_pos + Vector3(38.0, 22.0, 42.0), f_pos + Vector3(0.0, 4.0, 0.0))
	await _snap("d4-03-procgen-authored-prefab-island.png")

	scene.queue_free()
	await process_frame
	if _failures.is_empty():
		print("PASS: deep_author_studio_test (free_fly=ok, terrain_stamps=ok, v2_prefabs=4, save_validate=ok, procgen_prefab=%s)" % str(f_spec.get("prefab_id", "")))
		quit(0)
	else:
		printerr("FAILED deep_author_studio_test (%d failures)" % _failures.size())
		quit(1)
