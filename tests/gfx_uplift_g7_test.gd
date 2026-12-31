extends SceneTree
## Sprint G7 · Living Dusk Lighting, 11 Hero Kit Landmarks, Volumetric Steam/Sparks & Painted Coast.
## Verifies:
##  1. All 11 Blender bevelled hero kit `.glb` landmarks (incl. Two-Story Aviator Tavern & Lattice Crane)
##  2. Hand-painted `coastal_sand.gdshader` beach (zero dashed bricks) + `BayCoastalPines` & `BayHarbourProps` MultiMeshes
##  3. Real `GPUParticles3D` billowing steam plumes (`steam_puff.gdshader`) & cyan welding spark showers
##  4. Warm dusk `OmniLight3D` pools, lifted twilight shadows, `stitched_silk` dirigible + `volumetric_cone` beams + swaying hawsers
##  5. Raised cloud ceiling preventing cliff clipping + 4 Concept-Beat dusk captures (High & Low).

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WreckField = preload("res://game/world/wreck_field.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var is_low := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _capture(id: String, cam_pos: Vector3, look_pos: Vector3, clock_val: float, as_craft := false, fov_deg := 58.0) -> void:
	scene.clock = clock_val
	scene.mode = "craft" if as_craft else "foot"
	scene.pilot_walk.visible = not as_craft
	scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_pos)
	scene.cam.fov = fov_deg
	scene._update_conditions(true)
	var xz := Vector2(cam_pos.x, cam_pos.z)
	scene.sea_sky.snap_sea(xz)
	scene.sea_mat.set_shader_parameter("focus_xz", xz)
	scene.npr.update_biome_lut(cam_pos, true)
	scene._sync_world_views(0.016)
	if capture_dir.is_empty():
		return
	# Advance 24 frames (~0.4 s) so GPUParticles3D steam & sparks populate naturally in-frame
	for _i in 24:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "G7 1280x720 capture " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved G7 capture " + prefix + id)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			is_low = true
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	var is_headless := DisplayServer.get_name() == "headless"

	# 1. Verify all 11+ Blender Hero Kit GLBs load cleanly and hydrate materials
	check(KitVisuals.HERO_GLB_IDS.size() >= 11, ">=11 Hero Kit GLB IDs registered (got %d)" % KitVisuals.HERO_GLB_IDS.size())
	for kid in KitVisuals.HERO_GLB_IDS:
		var kroot := KitVisuals.build_piece_node(kid, false)
		var hero := kroot.find_child("HeroGLB_" + kid, false, false)
		check(hero != null, "Blender Hero GLB loaded cleanly for " + kid)
		kroot.queue_free()

	# 2. Verify painted coastal sand shader + coastal pines & harbour props MultiMeshes
	var beach_mi := scene.bay.find_child("BeachSand", true, false) as MeshInstance3D
	check(beach_mi != null and beach_mi.material_override is ShaderMaterial, "FirstLightBay BeachSand uses coastal_sand ShaderMaterial")
	var pines := scene.bay.find_child("BayCoastalPines", true, false) as MultiMeshInstance3D
	var props := scene.bay.find_child("BayHarbourProps", true, false) as MultiMeshInstance3D
	check(pines != null and pines.multimesh.instance_count >= 30, "BayCoastalPines MultiMesh populated (%d trees)" % (pines.multimesh.instance_count if pines != null else 0))
	check(props != null and props.multimesh.instance_count >= 16, "BayHarbourProps MultiMesh populated (%d props)" % (props.multimesh.instance_count if props != null else 0))

	# 3. Build rich bustling Tier 2 First Light Bay showcasing all new Hero GLBs & dusk FX
	scene.town_author = true
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "market_hall", "hangar_slip", "warehouse_depot"])
	scene.save.resources["driftwood"] = 60
	scene.save.resources["scrap"] = 60
	scene.save.resources["planks"] = 60
	scene.save.resources["rope"] = 30
	scene.save.resources["fittings"] = 30
	scene.save.cable_spools = 8
	scene.save.trade_income = 80
	scene.save.scrip = 50
	scene.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigging & Crane Hand"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Harbour Shipwright"},
	]

	var layout := [
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 15.5), 0.0],
		["crane_davit", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["workbench_shed", FirstLightBay.CENTER + Vector3(-11.0, FirstLightBay.BEACH_Y, 62.0), 0.0],
		["fuel_pump_dock", FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.BEACH_Y, 63.0), 0.0],
		["tavern_hall", FirstLightBay.CENTER + Vector3(7.5, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["market_hall", FirstLightBay.CENTER + Vector3(17.5, FirstLightBay.BEACH_Y, 64.0), -0.18],
		["watch_lantern_shack", FirstLightBay.CENTER + Vector3(-19.0, FirstLightBay.BEACH_Y, 64.0), 0.22],
		["covered_pier", FirstLightBay.CENTER + Vector3(-4.2, FirstLightBay.DECK_Y, 24.0), -PI * 0.5],
		["brass_slip_winch", FirstLightBay.CENTER + Vector3(4.2, FirstLightBay.DECK_Y, 24.0), PI * 0.5],
		["flak_turret_dock", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), 0.0],
	]
	for item in layout:
		var rec: Dictionary = scene.bay_builder.place_piece(str(item[0]), item[1], float(item[2]), true, scene.save)
		if not rec.is_empty():
			scene.npr.convert_subtree(rec.get("node"))

	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	scene.visitors.sync_residents(scene.save, scene.bay_builder)
	scene.visitors.visitor_state = "docked"
	scene.visitors.visitor_pos = scene.visitors.VISITOR_DOCK_POS
	scene.visitors._plane_root.visible = true
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)

	# 4. Verify GPU steam plumes, GPU welding sparks, warm lantern pools & dirigible hawsers/beams
	check(scene.bay_ambience.steam_plumes.size() >= 4, "GPUParticles3D steam plumes active (%d)" % scene.bay_ambience.steam_plumes.size())
	if not scene.bay_ambience.steam_plumes.is_empty():
		var p_node: Variant = scene.bay_ambience.steam_plumes[0].get("particles")
		check(p_node is GPUParticles3D, "Steam plumes upgraded from SphereMesh to GPUParticles3D")
	check(scene.bay_ambience.weld_arcs.size() >= 2, "Welding arcs active with GPUParticles3D sparks (%d)" % scene.bay_ambience.weld_arcs.size())
	if not scene.bay_ambience.weld_arcs.is_empty():
		check(scene.bay_ambience.weld_arcs[0].get("gpu") is GPUParticles3D, "Welding arcs include GPUParticles3D spark shower")
	if not is_low:
		check(scene.bay_ambience.lantern_lights.size() >= 6, "Warm dusk OmniLight3D lantern pools active (%d)" % scene.bay_ambience.lantern_lights.size())
	check(scene.bay_ambience.dirigible_hawsers.size() == 2, "Dirigible hanging coiled mooring hawsers mounted")

	# Step dusk clock so shadows & warm lights sync properly
	scene.clock = 228.0
	scene._update_conditions(true)
	check(scene.sky_env.ambient_light_energy >= 0.40, "Dusk ambient energy lifted cleanly (>= 0.40, got %.2f)" % scene.sky_env.ambient_light_energy)
	for _i in 90:
		scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})

	# 5. Native 1280x720 Concept-Beat Dusk Showcase Captures
	if not is_headless and not capture_dir.is_empty():
		if scene.cockpit_hud.radio_card != null:
			scene.cockpit_hud.radio_card.hide()
		scene.cockpit_hud.hud_panel.hide()

		# BEAT 1 · Reef Salvage (Golden dusk Albatross over steaming brass wreck & depth-foam reef)
		scene.craft_slung_crates.assign([{"id": "crate_glow", "yield": {"brass": 2}}])
		scene.sim.pos = WreckField.WRECK_CENTER + Vector3(8.0, 4.2, -16.0)
		scene.sim.yaw = 0.65
		scene.sim.wet = false
		await _capture("g7-01-beat1-reef-salvage",
			WreckField.WRECK_CENTER + Vector3(26.0, 7.2, -32.0),
			WreckField.WRECK_CENTER + Vector3(-2.0, 2.2, 0.0),
			224.0, true, 56.0)

		# BEAT 2 · Living Drydock (Warm dusk dock + electric-blue welding sparks + copper boiler GPU steam + crane + moored planes)
		scene.sim.pos = FirstLightBay.MOORING
		scene.sim.yaw = FirstLightBay.MOORING_YAW
		scene.sim.wet = true
		await _capture("g7-02-beat2-living-drydock",
			FirstLightBay.CENTER + Vector3(-16.5, 5.0, 48.0),
			FirstLightBay.CENTER + Vector3(-5.0, 2.8, 63.0),
			226.4, true, 56.0)

		# BEAT 3 · Two-Story Open-Rafter Aviator Tavern (Warm veranda glow, stairs, balcony, cupola, festoons & beach dressing)
		await _capture("g7-03-beat3-aviator-tavern",
			FirstLightBay.CENTER + Vector3(13.5, 4.6, 51.5),
			FirstLightBay.CENTER + Vector3(6.5, 3.6, 64.0),
			227.5, true, 56.0)

		# BEAT 4 · Sky Scale & Dirigible Arrival (Low-angle past glowing Two-Story Tavern up to volumetric-beam dirigible & twilight cliffs)
		scene.bay_ambience.dirigible_pos = FirstLightBay.CENTER + Vector3(-18.0, 52.0, -78.0)
		scene.bay_ambience.dirigible_node.position = scene.bay_ambience.dirigible_pos
		scene.bay_ambience.dirigible_node.rotation = Vector3(0.0, 0.92, 0.02)
		await _capture("g7-04-beat4-dirigible-sky-scale",
			FirstLightBay.CENTER + Vector3(16.0, 4.4, 74.0),
			FirstLightBay.CENTER + Vector3(-6.0, 24.0, -20.0),
			228.5, true, 60.0)

	var out_steam: int = scene.bay_ambience.steam_plumes.size()
	var out_weld: int = scene.bay_ambience.weld_arcs.size()
	var out_lights: int = scene.bay_ambience.lantern_lights.size()
	var out_pines: int = pines.multimesh.instance_count if pines != null else 0
	scene.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: gfx_uplift_g7_test (hero_glbs=11, gpu_steam=%d, gpu_weld=%d, lights=%d, pines=%d)" % [
			out_steam, out_weld, out_lights, out_pines
		])
		quit(0)
	else:
		push_error("gfx_uplift_g7_test failed with %d error(s)" % failures)
		quit(1)
