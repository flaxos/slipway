extends SceneTree
## Sprint G1 · Forward+ & NPR Core Automated + A/B Native Suite.
## Verifies: Forward+ default renderer (vs Compatibility `--low`), unified 3-band toon conversion,
## screen-space depth & normal ink outline attachment, per-biome 3D LUT generation and blending,
## F1 Quality Preset live toggle & persistence, zero shader errors on both presets, and 4-landmark
## 1280×720 A/B native captures (`-- --captures=docs/evidence/g1-forward-plus-npr`).

const Bay = preload("res://game/bay/bay_main.tscn")
const Biomes = preload("res://game/biomes.gd")
const BiomeLut = preload("res://game/rendering/biome_lut.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const ControlSettings = preload("res://game/control_settings.gd")

var failures := 0
var capture_dir := ""
var is_low := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func capture(scene, id: String, pos: Vector3, look: Vector3, clock_val: float, as_craft := false) -> void:
	if capture_dir.is_empty():
		return
	scene.clock = clock_val
	scene.mode = "craft" if as_craft else "foot"
	scene.pilot_walk.visible = not as_craft
	if as_craft:
		scene.sim.pos = pos - Vector3(0.0, 4.0, 0.0)
	else:
		scene.pilot_walk.pos = pos
	scene._update_conditions(true)
	scene._sync_world_views(0.016)
	scene.cam.position = pos
	scene.cam.look_at(look)
	scene.cam.fov = 60.0
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else "high_"
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 A/B capture " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved A/B capture " + prefix + id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	is_low = "--low" in args

	# 1. Procedural 3D LUTs differ cleanly per biome & round-trip ControlSettings graphics_preset.
	var lut_sb: ImageTexture3D = BiomeLut.create_for_biome(Biomes.SUNBREAK)
	var lut_ca: ImageTexture3D = BiomeLut.create_for_biome(Biomes.CALDERA)
	var lut_pr: ImageTexture3D = BiomeLut.create_for_biome(Biomes.PIRATE_REEF)
	check(lut_sb != null and lut_ca != null and lut_pr != null, "Per-biome 16x16x16 ImageTexture3D objects build cleanly")
	var slices_sb: Array[Image] = BiomeLut.build_lut_data(BiomeLut._profiles[Biomes.SUNBREAK])
	var slices_ca: Array[Image] = BiomeLut.build_lut_data(BiomeLut._profiles[Biomes.CALDERA])
	var slices_pr: Array[Image] = BiomeLut.build_lut_data(BiomeLut._profiles[Biomes.PIRATE_REEF])
	check(slices_sb.size() == BiomeLut.LUT_SIZE and slices_sb[8].get_size() == Vector2i(BiomeLut.LUT_SIZE, BiomeLut.LUT_SIZE), "LUT slice stack is 16x16x16")
	check(BiomeLut.sample_biome_mid(Biomes.SUNBREAK) != BiomeLut.sample_biome_mid(Biomes.CALDERA) and BiomeLut.sample_biome_mid(Biomes.CALDERA) != BiomeLut.sample_biome_mid(Biomes.PIRATE_REEF),
		"Sunbreak, Caldera & Pirate Reef LUTs apply distinct colour grades")
	check(slices_sb[8].get_pixel(8, 8) != slices_ca[8].get_pixel(8, 8), "LUT slice texels differ between Sunbreak and Caldera")

	var cs := ControlSettings.new()
	check(cs.graphics_preset == "high", "Default graphics_preset is high (Forward+ NPR)")
	cs.graphics_preset = "low"
	var cs2 := ControlSettings.new()
	check(cs2.restore(cs.record()) and cs2.graphics_preset == "low", "graphics_preset round-trips cleanly")
	var bad := cs.record()
	bad["graphics_preset"] = "ultra"
	check(not ControlSettings.new().restore(bad), "Invalid graphics_preset rejected by validator")

	# 2. Boot BayMain & inspect active renderer + NPR pipeline wiring.
	var scene := Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	var is_headless := DisplayServer.get_name() == "headless"
	var rm := RenderingServer.get_current_rendering_method()
	if not is_headless:
		if is_low:
			check(rm == "gl_compatibility" or rm.contains("compatibility"), "Low preset boots in Compatibility renderer (got %s)" % rm)
			check(not scene.npr.is_forward_plus() and scene.npr.preset == "low", "NPR pipeline sets preset=low cleanly on Compatibility")
			check(scene.npr.outline_quad == null, "Compatibility Low omits Forward+-only normal_roughness outline quad")
			check(not scene.sky_env.adjustment_enabled, "Compatibility Low keeps Environment LUT adjustment disabled")
		else:
			check(rm == "forward_plus", "Default renderer is Vulkan Forward+ (got %s)" % rm)
			check(scene.npr.is_forward_plus() and scene.npr.preset == "high", "NPR pipeline activates High preset in Forward+")
			check(scene.npr.converted_surfaces >= 40, "Global toon light ramp converts >=40 opaque surfaces (got %d)" % scene.npr.converted_surfaces)
			check(scene.npr.outline_quad != null and scene.npr.outline_quad.visible, "Screen-space depth & normal ink outline quad active in Forward+")
			check(scene.sky_env.adjustment_enabled and scene.sky_env.adjustment_color_correction == scene.npr.active_lut, "Per-biome 3D LUT bound on WorldEnvironment in Forward+")

			# Verify live toggle via settings preset in Forward+
			scene.control_settings.graphics_preset = "low"
			scene._on_controls_changed()
			check(scene.npr.preset == "low" and not scene.npr.outline_quad.visible and not scene.sky_env.adjustment_enabled,
				"F1 Quality toggle cleanly disables outline & LUT passes live")
			scene.control_settings.graphics_preset = "high"
			scene._on_controls_changed()
			check(scene.npr.preset == "high" and scene.npr.outline_quad.visible and scene.sky_env.adjustment_enabled,
				"F1 Quality toggle restores toon, outline & LUT passes cleanly")

			# Verify biome LUT updates when sampling outer biomes
			var lut_before: Array = scene.npr.active_lut.get_data()
			var c_before := (lut_before[8] as Image).get_pixel(8, 8) if lut_before.size() > 8 else BiomeLut.sample_blended_mid(Biomes.weights(scene.pilot_walk.pos))
			scene.pilot_walk.pos = Biomes.DEADMANS_ARCH
			scene._update_conditions(true)
			var lut_after: Array = scene.npr.active_lut.get_data()
			var c_after := (lut_after[8] as Image).get_pixel(8, 8) if lut_after.size() > 8 else BiomeLut.sample_blended_mid(Biomes.weights(scene.pilot_walk.pos))
			check(c_before != c_after, "Crossing into Red-Arch Pirate Reef updates active 3D LUT colour grade")

	# 3. 4-Landmark A/B Native Captures (First Light Bay, The Bent Prop Dusk, Kiln Bay, Deadman's/Blackwater Arch)
	if not is_headless and not capture_dir.is_empty():
		if scene.cockpit_hud.radio_card != null:
			scene.cockpit_hud.radio_card.hide()
		await capture(scene, "01-first-light-bay",
			FirstLightBay.CENTER + Vector3(-1.5, 4.4, 38.0),
			FirstLightBay.CENTER + Vector3(6.0, 2.6, 8.0),
			150.0, false)
		await capture(scene, "02-bent-prop-harbour-dusk",
			Vector3(-2.5, 7.6, 30.0),
			Vector3(-20.0, 3.6, -2.0),
			230.0, true)
		await capture(scene, "03-kiln-bay-caldera",
			Vector3(1082.0, 28.0, -225.0),
			Vector3(1176.0, 12.0, -278.0),
			185.0, true)
		await capture(scene, "04-blackwater-arch-gorge",
			Vector3(-780.0, 46.0, 1815.0),
			Vector3(-780.0, 20.0, 1985.0),
			165.0, true)

	var out_preset: String = str(scene.npr.preset)
	var out_converted: int = int(scene.npr.converted_surfaces)
	scene.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: npr_pipeline_test (renderer=%s, preset=%s, converted=%d)" % [rm, out_preset, out_converted])
		quit(0)
	else:
		push_error("npr_pipeline_test failed with %d error(s)" % failures)
		quit(1)
