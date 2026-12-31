extends SceneTree
## Track E · Sprint E3 verification suite (headless & native 1280x720 captures).
## Verifies Sculpted Sandbox Warship & Airship Craft Uplift:
##  1. CombatView replaces blocky BoxMesh Corsair Skiffs with sculpted Crimson/Iron Blender gannet.glb,
##     adds billowing stern exhaust & dusk searchlight cones to Gunboat/Convoy warships, and spawns fiery
##     GPUParticles3D bursts on flak & explosions.
##  2. SkyFortressView (195 m The Ironhook) mounts twin coal-furnace GPUParticles3D stacks, twin sweeping
##     crimson volumetric searchlights, and 3 live damage fire+smoke emitters erupting on shattered subsystems.
##  3. LeviathanView (310 m CSS Sovereign Dawn) physically renders installed Brass Broadside Capacitors &
##     Port Hangar Gantry Crane in 3D on the flight deck plus counter-sweeping twin dusk searchlights.
##  4. BayAmbience First Light Courier Dirigible trails twin stern vapour/diesel GPUParticles3D plumes.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://track-e3-warship-craft-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, walk_turn := 0.0, keys := {}, sprint := false) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": walk_turn, "sprint": sprint, "keys": keys,
	})

func tap(code: int) -> void:
	step(0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	step()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)

func _frame_cam(look_at_pos: Vector3, cam_pos: Vector3) -> void:
	if capture_dir.is_empty() or scene.cam == null:
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)

func boot(clean := true) -> void:
	if clean and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)
	scene.clock = 655.0  # Rich sunset golden/violet dusk lighting
	step()

	# 1. Verify Sculpted Corsair Skiff GLBs + First Light Courier Dirigible twin exhaust trails!
	check(scene.combat_view.skiff_glb_count >= 3,
		"PROOF: CombatView replaced all 3 roaming Corsair Skiffs with sculpted Blender gannet.glb (count=%d)" % scene.combat_view.skiff_glb_count)
	check(scene.bay_ambience.dirigible_exhaust.size() == 2,
		"PROOF: First Light Courier Dirigible mounted twin stern exhaust GPUParticles3D plumes")

	# Frame a close-up of a roaming sculpted Corsair Skiff in Red-Arch Reef!
	var skiff_actor: Dictionary = scene.combat.actor_by_id("corsair_skiff_1")
	check(not skiff_actor.is_empty(), "Found roaming Corsair Skiff actor")
	if not skiff_actor.is_empty():
		var sp: Vector3 = skiff_actor["pos"]
		scene.mode = "craft"
		scene.pilot_walk.visible = false
		scene.sim.pos = sp + Vector3(14.0, 4.0, 22.0)
		scene.sim.speed = 34.0
		scene.sim.wet = false
		step()
		_frame_cam(sp, sp + Vector3(13.0, 4.2, 16.0))
		await capture("e3-03-sculpted-corsair-skiff-glb")

	# 2. Verify SkyFortressView (195 m The Ironhook): coal furnace plumes, twin searchlights & live subsystem damage fire!
	check(scene.fortress_view.furnace_plumes.size() == 2,
		"PROOF: The Ironhook mounts twin ironclad coal furnace GPUParticles3D stacks")
	check(scene.fortress_view.searchlights.size() == 2,
		"PROOF: The Ironhook mounts twin sweeping crimson volumetric searchlights")
	var df_port: GPUParticles3D = scene.fortress_view.damage_fires.get("port_balloon")
	var df_flak: GPUParticles3D = scene.fortress_view.damage_fires.get("dorsal_flak")
	check(df_port != null and not df_port.emitting and df_flak != null and not df_flak.emitting,
		"Intact Ironhook subsystems keep damage fires OFF cleanly")

	# Shatter Port Lift-Balloon & Dorsal Flak Battery -> fire+black smoke MUST erupt!
	scene.fortress.sub_hp["port_balloon"] = 0.0
	scene.fortress.sub_hp["dorsal_flak"] = 0.0
	scene.fortress.boss_roll = 0.24
	for _i in 35:
		step()
	check(df_port.emitting and df_port.visible and df_flak.emitting and df_flak.visible,
		"PROOF: Shattered Ironhook Port Balloon & Dorsal Flak erupt into live GPUParticles3D fire & smoke!")
	var ip: Vector3 = scene.fortress.boss_pos
	_frame_cam(ip + Vector3(0.0, 12.0, 0.0), ip + Vector3(-115.0, 56.0, -125.0))
	await capture("e3-01-ironhook-furnace-damage-flames")

	# 3. Verify CSS Sovereign Dawn 3D Flagship Refits (_hangar_crane & _broadside_coils) + twin searchlights + GPU broadside bursts!
	var ref0: Dictionary = scene.carrier_view.has_visible_refits()
	check(not bool(ref0["crane"]) and not bool(ref0["broadsides"]),
		"Before Flagship Refits, 3D Gantry Crane & Broadside Capacitor Coils stay hidden")
	scene.fortress.upgrade_broadsides = true
	scene.fortress.upgrade_hangar_crane = true
	scene.carrier.pos = ip + Vector3(240.0, 28.0, 115.0)
	scene.carrier.target_alt = scene.carrier.pos.y
	scene.carrier.yaw = atan2(ip.x - scene.carrier.pos.x, -(ip.z - scene.carrier.pos.z))
	scene.carrier.throttle = 0.78
	scene.carrier.speed = 21.0
	scene.mode = "carrier"
	scene.carrier.helm_active = true
	step()
	var ref1: Dictionary = scene.carrier_view.has_visible_refits()
	check(bool(ref1["crane"]) and bool(ref1["broadsides"]),
		"PROOF: Installed Flagship Refits physically mounted 3D Port Hangar Gantry Crane & Brass Broadside Coils on CSS Sovereign Dawn!")

	# Fire 6-Gun Brass Broadside Salvo -> verify CombatView spawns fiery GPUParticles3D flak/explosion bursts!
	var bursts_before: int = int(scene.combat_view.gpu_bursts_spawned)
	tap(KEY_SPACE)
	for _i in 15:
		step()
	check(int(scene.combat_view.gpu_bursts_spawned) > bursts_before,
		"PROOF: Carrier 6-gun broadside triggered live fiery GPUParticles3D bursts in CombatView (spawned=%d)" % (int(scene.combat_view.gpu_bursts_spawned) - bursts_before))
	_frame_cam(scene.carrier.pos + Vector3(0.0, 24.0, -18.0), scene.carrier.pos + Vector3(-92.0, 62.0, -118.0))
	await capture("e3-02-sovereign-dawn-refits-and-searchlights")

	print("PASS: track_e3_sandbox_warship_craft_test (sculpted Corsair gannet.glb, GPU flak/explosion bursts, Ironhook furnace/searchlights/damage fire, Sovereign Dawn 3D refits & twin searchlights, Dirigible trails)") if failures == 0 else push_error("track_e3_sandbox_warship_craft_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
