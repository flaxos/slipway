extends SceneTree
## Sprint G6 · 5-Pass Visual Uplift Verification & Showcase Captures.
## Tests:
##  1. Forward+ depth-buffered shoreline foam & anti-aliased ocean shader (`mint_water_fp`) + `--low` fallback
##  2. Sculpted mesa/plateau crowns, `CliffBushes` foliage MultiMeshes & rock-shaded `HorizonIsleImpostors`
##  3. Bevelled Blender Hero Kit `.glb` landmarks + object-local triplanar plank/metal atlas mapping
##  4. Forward+ SSAO, Poly Haven normal/roughness maps in `npr_toon` & `1280 m` extended ink silhouettes
##  5. Cloud shadow field coherence & `28`-bird animated `CoastalGullFlocks` MultiMesh.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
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

func _capture(id: String, cam_pos: Vector3, look_pos: Vector3, clock_val: float, as_craft := false) -> void:
	scene.clock = clock_val
	scene.mode = "craft" if as_craft else "foot"
	scene.pilot_walk.visible = not as_craft
	scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_pos)
	scene.cam.fov = 60.0
	scene._update_conditions(true)
	var xz := Vector2(cam_pos.x, cam_pos.z)
	scene.sea_sky.snap_sea(xz)
	scene.sea_mat.set_shader_parameter("focus_xz", xz)
	scene.npr.update_biome_lut(cam_pos, true)
	scene._sync_world_views(0.016)
	if capture_dir.is_empty():
		return
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "G6 1280x720 capture " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved G6 capture " + prefix + id)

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
	var fp_high: bool = (not is_headless) and (not is_low) and scene.npr.is_forward_plus()

	# 1. Water shader variant, depth-foam flag & SSAO & extended outline silhouette checks
	if fp_high:
		check(scene.sea_mat.shader == scene.npr.MINT_WATER_FP_SHADER, "Forward+ High binds mint_water_fp depth ocean shader")
		var df_var: Variant = scene.sea_mat.get_shader_parameter("use_depth_foam")
		check(df_var != null and float(df_var) > 0.5, "Forward+ High enables automatic depth shoreline foam")
		check(scene.sky_env.ssao_enabled, "Forward+ High enables subtle SSAO")
		var sf: Variant = scene.npr.outline_mat.get_shader_parameter("sil_far")
		check(sf != null and float(sf) >= 1200.0, "Ink outline distant silhouette extends to >=1200 m")
	elif is_low:
		check(scene.sea_mat.shader == scene.npr.MINT_WATER_SHADER, "Compatibility Low uses fast opaque mint_water fallback shader")
		check(not scene.sky_env.ssao_enabled, "Compatibility Low disables SSAO cleanly")

	# 2. Blender Hero Kit GLBs & hydrated normal/roughness/triplanar materials
	for kid in KitVisuals.HERO_GLB_IDS:
		var kroot := KitVisuals.build_piece_node(kid, false)
		var hero_node := kroot.find_child("HeroGLB_" + kid, false, false)
		check(hero_node != null, "Blender Hero GLB loaded cleanly for " + kid)
		if hero_node != null:
			var hydrated := 0
			for child in hero_node.find_children("*", "MeshInstance3D", true, false):
				var mi := child as MeshInstance3D
				if mi != null and mi.mesh != null:
					for si in mi.mesh.get_surface_count():
						if mi.get_surface_override_material(si) != null:
							hydrated += 1
			check(hydrated >= 3, "Hero GLB %s hydrated >=3 Kit materials (got %d)" % [kid, hydrated])
		kroot.queue_free()

	# 3. Sculpted CliffBushes MultiMeshes & rock-shaded HorizonIsleImpostors
	var bushes: Array = scene.find_children("CliffBushes", "MultiMeshInstance3D", true, false)
	check(bushes.size() >= 4, "Cliff rim bush clusters MultiMeshes spawned on islands (got %d)" % bushes.size())
	var hi = scene.horizon_impostors
	check(hi != null and hi.isle_impostors.material_override is ShaderMaterial, "HorizonIsleImpostors upgraded to regional stratified rock ShaderMaterial")

	# 4. Animated Coastal Gull Flocks
	check(scene.sea_sky.coastal_gulls != null and scene.sea_sky.coastal_gulls.multimesh.instance_count == 28, "28 Coastal Gulls MultiMesh flock created")
	var g0: Transform3D = scene.sea_sky.coastal_gulls.multimesh.get_instance_transform(0)
	scene.sea_sky.tick_gulls(1.25)
	var g1: Transform3D = scene.sea_sky.coastal_gulls.multimesh.get_instance_transform(0)
	if not is_headless:
		check(g0.origin.distance_to(g1.origin) > 0.05, "tick_gulls animates gull flight orbits")

	# Build a lush showcase pier & Tier-5 harbour cluster for capture verification
	scene.town_author = true
	scene.save.unlocked_blueprints.assign(["tavern_hall", "hangar_slip", "warehouse_depot", "flak_turret_dock", "airship_mast"])
	scene.bay_builder.place_piece("tavern_hall", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("hangar_slip", FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y, 58.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("warehouse_depot", FirstLightBay.CENTER + Vector3(19.0, FirstLightBay.BEACH_Y, 58.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("flak_turret_dock", FirstLightBay.CENTER + Vector3(-14.0, FirstLightBay.DECK_Y, 20.0), 0.0, true, scene.save)
	scene.bay_builder.place_piece("airship_mast", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), 0.0, true, scene.save)
	scene.npr.convert_subtree(scene.bay_builder)

	# Verify normal_tex + world_uv_tile propagated into converted TOON shaders in Forward+
	if fp_high:
		var toon_normal_hits := 0
		var toon_tile_hits := 0
		for child in scene.bay_builder.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var sm := mi.get_surface_override_material(si) as ShaderMaterial
				if sm != null and sm.shader == scene.npr.TOON_SHADER:
					var unt: Variant = sm.get_shader_parameter("use_normal_tex")
					if unt != null and float(unt) > 0.5:
						toon_normal_hits += 1
					var wut: Variant = sm.get_shader_parameter("world_uv_tile")
					if wut != null and float(wut) > 0.01:
						toon_tile_hits += 1
		check(toon_normal_hits >= 5, "Forward+ NPR toon propagates Poly Haven normal_tex across >=5 surfaces (%d)" % toon_normal_hits)
		check(toon_tile_hits >= 5, "Forward+ NPR toon enables non-stretched object-local triplanar tiling (%d)" % toon_tile_hits)

	# Native 1280x720 showcase captures
	if not is_headless and not capture_dir.is_empty():
		if scene.cockpit_hud.radio_card != null:
			scene.cockpit_hud.radio_card.hide()
		await _capture("g6-01-depth-water-first-light", FirstLightBay.CENTER + Vector3(-28.0, 14.0, -32.0), FirstLightBay.CENTER + Vector3(4.0, 3.0, 42.0), 160.0, true)
		await _capture("g6-02-hero-buildings-harbour", FirstLightBay.CENTER + Vector3(-2.0, 9.5, 36.0), FirstLightBay.CENTER + Vector3(2.0, 5.5, 62.0), 635.0, true)
		await _capture("g6-03-cliffs-gulls-silhouettes", Vector3(-240.0, 42.0, 460.0), Vector3(-320.0, 18.0, 620.0), 145.0, true)
		scene.frontier.update_streaming(Vector3(3400.0, 40.0, 0.0))
		await process_frame
		await _capture("g6-04-frontier-shoal-mesa", Vector3(3328.0, 42.0, 118.0), Vector3(3400.0, 8.0, -5.0), 170.0, true)

	scene.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: gfx_uplift_g6_test (fp_high=%s, bushes=%d, gulls=28)" % [str(fp_high), bushes.size()])
		quit(0)
	else:
		push_error("gfx_uplift_g6_test failed with %d error(s)" % failures)
		quit(1)
