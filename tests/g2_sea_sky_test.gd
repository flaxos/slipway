extends SceneTree
## Sprint G2 · Sea & Sky Verification + Noon/Dusk Concept-Comparison Captures.
## Tests: Gerstner ocean patch + seamless outer skirt snapping, curved hull V-wake + GPUParticles3D spray,
## painterly cumulonimbus horizon impostors & displaced volumes, Forward+ volumetric fog + sea-mist FogVolumes +
## crepuscular god-ray shafts, Compatibility Low fallback, and zero shader/script errors across noon & dusk.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")

const SHADERS := [
	"res://game/mint_water.gdshader",
	"res://game/dawn_sky.gdshader",
	"res://game/cloud_bank.gdshader",
	"res://game/shaders/cloud_impostor.gdshader",
	"res://game/shaders/hull_wake.gdshader",
	"res://game/shaders/spray_foam.gdshader",
	"res://game/shaders/god_rays.gdshader",
]

var failures := 0
var capture_dir := ""
var is_low := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func capture(scene, name: String, cam_pos: Vector3, look_pos: Vector3, clock_val: float, as_craft := false) -> void:
	if capture_dir.is_empty():
		return
	scene.clock = clock_val
	scene.mode = "craft" if as_craft else "foot"
	scene.pilot_walk.visible = not as_craft
	if not as_craft:
		scene.pilot_walk.pos = cam_pos
	scene.cam.position = cam_pos
	scene.cam.look_at(look_pos)
	scene.cam.fov = 62.0
	scene._update_conditions(true)
	scene._sync_world_views(0.016)
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "G2 1280x720 capture " + prefix + name)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + name + ".png")) == OK, "Saved G2 capture " + prefix + name)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	is_low = "--low" in args

	for sh_path in SHADERS:
		var sh := load(sh_path) as Shader
		check(sh != null and not sh.code.is_empty(), "Loaded G2 shader " + sh_path)

	# Sheltered First Light Bay vs Open Channel swell check
	var fl_shelter := OceanSwell.shelter_factor(Vector2(FirstLightBay.CENTER.x, FirstLightBay.CENTER.z + 15.0))
	var open_shelter := OceanSwell.shelter_factor(Vector2(-240.0, 240.0))
	check(fl_shelter < 0.45 and open_shelter > 0.90, "First Light Bay cove stays sheltered while open sea carries full swell")

	var scene := Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	# 1. Structural assertions: Gerstner sea + skirt, cumulonimbus impostors, GPU spray & V-wake, Volumetric fog + god rays
	check(scene.sea_sky.sea_near != null and scene.sea_sky.sea_skirt != null, "Gerstner sea patch and seamless outer skirt mounted")
	check(scene.sea_sky.cloud_impostors != null and scene.sea_sky.cloud_impostors.multimesh.instance_count == 30, "30-tower Cumulonimbus Horizon Impostor MultiMesh created")
	check(scene.spray is GPUParticles3D and scene.touchdown is GPUParticles3D, "Hydro-spray & touchdown splash migrated to GPUParticles3D")
	check(scene.sea_sky.fog_volumes.size() == (0 if is_low else 3) and scene.sea_sky.god_ray_pivots.size() == 5, "Local sea-mist FogVolumes and 5 crepuscular god-ray clusters match active renderer")

	# 2. Snapping test & focus sync
	scene.sea_sky.snap_sea(Vector2(-317.2, 623.9))
	check(is_equal_approx(scene.sea_sky.sea_root.position.x, -317.5) and is_equal_approx(scene.sea_sky.sea_root.position.z, 625.0), "Gerstner near-grid snaps cleanly to 2.5 m grid increments")

	# 3. Dynamic wake + GPU spray test under wet planing speed
	scene.sea_sky.update_wake_and_spray(Vector3(-220.0, 0.35, 320.0), 0.25, 31.0, 0.14, true, true)
	check(scene.wake.visible and scene.spray.emitting, "Step planing activates Kelvin V-wake ribbon and GPUParticles3D hydro-spray")
	scene.sea_sky.trigger_touchdown_burst(Vector3(-220.0, 0.35, 320.0))
	scene.sea_sky.update_wake_and_spray(FirstLightBay.MOORING, 0.0, 0.0, 0.0, true, false)
	check(not scene.wake.visible and not scene.spray.emitting, "Moored idle speed disables wake and spray cleanly")

	# 4. Forward+ Volumetric Fog, God Rays & Low preset fallback assertions (graphical renderers)
	var is_headless := DisplayServer.get_name() == "headless"
	var sky_mat := scene.sky_env.sky.sky_material as ShaderMaterial
	scene.clock = 100.0
	scene._update_conditions(true)
	var sun_noon: Vector3 = sky_mat.get_shader_parameter("sun_dir")
	scene.clock = 228.0
	scene._update_conditions(true)
	var sun_dusk: Vector3 = sky_mat.get_shader_parameter("sun_dir")
	check(sun_noon.y > sun_dusk.y + 0.12, "Sun elevation lowers sharply from Noon (%.2f) to Amber-Violet Dusk (%.2f)" % [sun_noon.y, sun_dusk.y])

	if not is_headless:
		if not is_low:
			check(scene.sky_env.volumetric_fog_enabled, "Forward+ High activates hardware VolumetricFog")
			check(scene.sea_sky.god_ray_group.visible, "Forward+ High activates crepuscular god-ray shafts")
			check(scene.sea_sky.fog_volumes[0].visible, "Forward+ High enables local coastal sea-mist FogVolumes")

			scene.control_settings.graphics_preset = "low"
			scene._on_controls_changed()
			check(not scene.sky_env.volumetric_fog_enabled and not scene.sea_sky.god_ray_group.visible and not scene.sea_sky.fog_volumes[0].visible,
				"Toggling Low preset cleanly disables VolumetricFog, FogVolumes and god-ray shafts")
			scene.control_settings.graphics_preset = "high"
			scene._on_controls_changed()
			check(scene.sky_env.volumetric_fog_enabled and scene.sea_sky.god_ray_group.visible,
				"Restoring High preset re-enables VolumetricFog and god-ray shafts")
		else:
			check(not scene.sky_env.volumetric_fog_enabled and not scene.sea_sky.god_ray_group.visible,
				"Compatibility --low keeps hardware VolumetricFog and god-ray shafts disabled cleanly")

	# 5. Native 1280x720 Noon, Amber-to-Violet Dusk & Planing Wake/Spray Showcase Captures
	if not is_headless and not capture_dir.is_empty():
		if scene.cockpit_hud.radio_card != null:
			scene.cockpit_hud.radio_card.hide()
		scene.cockpit_hud.hud_panel.hide()

		# Noon vista from First Light Bay bluff overlooking wharf, shore surf, swells & cumulonimbus horizon
		await capture(scene, "g2-01-first-light-noon",
			FirstLightBay.CENTER + Vector3(32.0, 15.0, 62.0),
			FirstLightBay.CENTER + Vector3(-42.0, 22.0, -240.0),
			100.0, false)

		# Amber-to-violet Dusk over First Light Bay cove facing the setting sun (god rays, sea mist, sunset glint trail)
		await capture(scene, "g2-02-first-light-dusk",
			FirstLightBay.CENTER + Vector3(95.0, 28.0, 92.0),
			FirstLightBay.CENTER + Vector3(-240.0, 32.0, -190.0),
			228.0, false)

		# Planing seaplane on open ocean swells showing Kelvin V-wake ribbon & active GPU hydro-spray
		scene.spray.process_mode = Node.PROCESS_MODE_ALWAYS
		scene.clock = 152.0
		scene.mode = "craft"
		scene.pilot_walk.visible = false
		scene.sim.pos = Vector3(-220.0, 0.28, 320.0)
		scene.sim.yaw = 0.35
		scene.sim.speed = 32.0
		scene.sim.wet = true
		scene.sim.on_step = true
		scene.sim.roll = 0.14
		scene.sim.pitch = 0.04
		scene._update_conditions(true)
		var f := Vector3(sin(scene.sim.yaw), 0.0, -cos(scene.sim.yaw))
		for _tick in 22:
			scene.sim.pos += f * 0.45
			scene.sea_sky.update_wake_and_spray(scene.sim.pos, scene.sim.yaw, scene.sim.speed, scene.sim.roll, true, true)
			scene.plane.position = scene.sim.pos
			scene.plane.rotation = Vector3(scene.sim.pitch, -scene.sim.yaw, scene.sim.roll)
			scene.cam.position = scene.sim.pos - f * 15.0 + Vector3(3.8, 4.4, 2.5)
			scene.cam.look_at(scene.sim.pos + f * 3.5 + Vector3(0.0, 1.2, 0.0))
			scene.cam.fov = 60.0
			var snap_xz := Vector2(scene.cam.global_position.x, scene.cam.global_position.z)
			scene.sea_sky.snap_sea(snap_xz)
			scene.sea_mat.set_shader_parameter("focus_xz", snap_xz)
			scene._sync_world_views(0.016)
			await process_frame
		await RenderingServer.frame_post_draw
		var wake_img := root.get_texture().get_image()
		var prefix := "low_" if is_low else ""
		check(wake_img != null and wake_img.save_png(capture_dir.path_join(prefix + "g2-03-planing-wake-spray.png")) == OK, "Saved G2 capture " + prefix + "g2-03-planing-wake-spray")
		scene.spray.process_mode = Node.PROCESS_MODE_INHERIT

		# Dusk Harbour Showpiece at Barnacle Jack's / Bent Prop looking toward sunset & towering clouds
		await capture(scene, "g2-04-harbour-dusk-showpiece",
			Vector3(14.0, 10.5, 42.0),
			Vector3(-36.0, 14.0, -24.0),
			228.0, false)

	if failures == 0:
		print("PASS: g2_sea_sky_test (gerstner=%s, gpu_spray=true, clouds=%d, vol_fog=%s, low=%s)" % [
			str(scene.sea_sky.sea_near != null),
			scene.sea_sky.cloud_impostors.multimesh.instance_count,
			str(scene.sky_env.volumetric_fog_enabled),
			str(is_low),
		])
		quit(0)
	else:
		push_error("g2_sea_sky_test failed with %d error(s)" % failures)
		quit(1)
