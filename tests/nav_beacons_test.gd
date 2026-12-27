extends SceneTree
## Verification suite for Functional Spinning Lighthouses & POI Lantern Landing Runways.
## Exercises all 11 archipelago lighthouses + player-built Outpost Signal Mast spinning beams,
## dynamic nearest-2 SpotLight3D sweep pool, dusk/night intensity scaling, all 12 zero-collision
## POI lantern runways (emerald threshold, sequential amber running-rabbit pulse, red rollout),
## live HUD approach guidance, and a real zero-contact seaplane approach down First Light Lane.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Region = preload("res://game/region.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var low_mode := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			low_mode = true
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(power := 0.0, nose := 0.0, turn := 0.0) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {},
	})

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var prefix := "low_" if low_mode else ""
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func _brightest_amber_bucket(nb: NavBeacons) -> int:
	var best_i := 0
	var best_e := -1.0
	for i in nb._amber_pulse_mats.size():
		var e: float = nb._amber_pulse_mats[i].emission_energy_multiplier
		if e > best_e:
			best_e = e
			best_i = i
	return best_i

func run() -> void:
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	scene.force_low_cli = low_mode
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	var nb: NavBeacons = scene.nav_beacons
	check(nb != null, "NavBeacons mounted cleanly in BayMain")
	check(nb.lighthouses.size() == 11, "All 11 archipelago lighthouses & aerodrome beacons built (%d)" % nb.lighthouses.size())
	check(nb.runways.size() == NavBeacons.RUNWAYS.size() and nb.runways.size() >= 13, "All %d POI lantern landing runways built (incl. Wren's Crown Strip)" % nb.runways.size())

	# 1. Verify zero StaticBody3D colliders inside PoiLanternRunways (100% safe wingspan clearance!)
	var rw_bodies := nb._rw_root.find_children("*", "StaticBody3D", true, false)
	check(rw_bodies.is_empty(), "POI Lantern Runways have zero collision bodies inside approach envelopes (%d)" % rw_bodies.size())

	# 2. Verify every lighthouse spins smoothly & matches rpm*dt + dynamic SpotLight3D lockstep!
	var yaws_before := []
	for lh in nb.lighthouses:
		yaws_before.append((lh["rotor"] as Node3D).rotation.y)
	var peak0 := _brightest_amber_bucket(nb)
	for _i in 60:  # 1.0 s advance
		step()
	var all_spun := true
	for i in nb.lighthouses.size():
		var lh: Dictionary = nb.lighthouses[i]
		var dy: float = absf(wrapf((lh["rotor"] as Node3D).rotation.y - float(yaws_before[i]), -PI, PI))
		if absf(dy - float(lh["rpm"])) > 0.08:
			all_spun = false
	check(all_spun, "All 11 lighthouses spun continuously at their configured angular speeds")
	var peak1 := _brightest_amber_bucket(nb)
	check(peak1 != peak0, "Lantern runway sequential running-rabbit pulse wave advanced (%d -> %d)" % [peak0, peak1])

	# Verify First Light Lighthouse dynamic SpotLight3D is active and locked to rotor rotation
	var fl_lh: Dictionary = nb.lighthouses[0]
	check(nb._spot_pool.size() == 2 and nb._spot_pool[0].visible, "Nearest lighthouse dynamic SpotLight3D active at First Light Bay")
	check(nb._spot_pool[0].global_position.distance_to(fl_lh["world_pos"] as Vector3) < 0.2,
		"SpotLight3D #0 targeted First Light Headland Lighthouse")
	var spot_err := absf(wrapf(nb._spot_pool[0].rotation.y - (fl_lh["rotor"] as Node3D).rotation.y, -PI, PI))
	check(spot_err < 0.02, "Dynamic SpotLight3D rotates in exact lockstep with volumetric lighthouse beam (err=%.4f)" % spot_err)

	# 3. Verify atmosphere boost scales cleanly from noon -> golden dusk / twilight!
	scene.clock = 110.0  # bright midday (~12:06)
	scene._update_conditions(true)
	var noon_boost: float = nb._atmo_boost
	scene.clock = 246.0  # rich golden-violet dusk (~18:54)
	scene._update_conditions(true)
	var dusk_boost: float = nb._atmo_boost
	check(dusk_boost > noon_boost + 0.25, "Lighthouse beam intensity scales cleanly from day (%.2f) to dusk (%.2f)" % [noon_boost, dusk_boost])

	# 4. Verify player-built `outpost_beacon` automatically gets a spinning miniature lighthouse beam!
	var b_res: Dictionary = scene.bay_builder.place_piece("outpost_beacon", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, scene.save)
	check(not b_res.is_empty() and not str(b_res.get("id", "")).is_empty(), "Placed player Outpost Signal Mast cleanly")
	check(nb.player_beacons.size() == 1, "Player-built Outpost Signal Mast auto-mounted spinning miniature Fresnel beam")
	var pb_yaw0: float = (nb.player_beacons[0]["rotor"] as Node3D).rotation.y
	for _i in 30:
		step()
	var pb_dy: float = absf(wrapf((nb.player_beacons[0]["rotor"] as Node3D).rotation.y - pb_yaw0, -PI, PI))
	check(pb_dy > 0.4, "Player-built Outpost Signal Mast beam spins smoothly (dy=%.2f rad)" % pb_dy)
	scene.bay_builder.deconstruct_piece(str(b_res["id"]), scene.save)
	check(nb.player_beacons.is_empty(), "Deconstructing Outpost Signal Mast cleanly removed its spinning beam")

	# 5. Capture Dusk Wide View of First Light Headland Lighthouse sweeping across First Light Bay + Lantern Runway!
	scene.clock = 248.0  # dramatic golden-amber/violet dusk (~19:00)
	scene._update_conditions(true)
	# Orient First Light lighthouse beam nicely broadside across the bay mouth for visual inspection
	(fl_lh["rotor"] as Node3D).rotation.y = 1.65
	nb._spot_pool[0].rotation = Vector3(-float(fl_lh["tilt_rad"]), 1.65, 0.0)
	scene.cam.global_position = FirstLightBay.CENTER + Vector3(-58.0, 56.0, -210.0)
	scene.cam.look_at(FirstLightBay.CENTER + Vector3(38.0, 26.0, -18.0))
	await capture("nav-01-first-light-lighthouse-and-runway-dusk")

	# 6. Verify Live Approach Guidance + Real Zero-Contact Albatross Landing Down First Light Lantern Runway!
	scene.mode = "craft"
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.pos = FirstLightBay.CENTER + Vector3(18.0, 26.0, -280.0)
	scene.sim.yaw = PI  # heading South (+Z) straight into First Light Bay Lantern Runway!
	scene.sim.pitch = -0.05
	scene.sim.speed = 32.0
	scene.sim.throttle = 0.25
	scene.contacts = 0
	step(0.25, -0.03, 0.0)
	var ag_center: Dictionary = nb.approach_guidance(scene.sim.pos, scene.sim.yaw, scene.sim.speed, scene.sim.wet)
	check(bool(ag_center["active"]) and bool(ag_center["aligned"]) and "FIRST LIGHT BAY LANE" in str(ag_center["text"]),
		"Aligned approach into First Light Bay triggers emerald glidepath guidance (%s)" % str(ag_center["text"]))
	check(scene.cockpit_hud.landing_panel.visible and "FIRST LIGHT BAY LANE" in scene.cockpit_hud.landing_label.text,
		"Cockpit HUD displays live lantern runway approach panel")
	# Check right-of-centerline steering cue (heading South -> West/-X is RIGHT -> must steer LEFT!)
	var ag_right: Dictionary = nb.approach_guidance(FirstLightBay.CENTER + Vector3(-18.0, 24.0, -240.0), PI, 32.0, false)
	check(bool(ag_right["active"]) and "LEFT" in str(ag_right["text"]),
		"Right-of-centerline approach cues Steer LEFT (%s)" % str(ag_right["text"]))
	var ag_left: Dictionary = nb.approach_guidance(FirstLightBay.CENTER + Vector3(46.0, 24.0, -240.0), PI, 32.0, false)
	check(bool(ag_left["active"]) and "RIGHT" in str(ag_left["text"]),
		"Left-of-centerline approach cues Steer RIGHT (%s)" % str(ag_left["text"]))

	# Snap chase camera behind Albatross on final dusk approach & capture!
	scene._snap_camera()
	(fl_lh["rotor"] as Node3D).rotation.y = 0.72
	nb._spot_pool[0].rotation = Vector3(-float(fl_lh["tilt_rad"]), 0.72, 0.0)
	await capture("nav-02-albatross-final-approach-guidance")

	# Fly Albatross smoothly down the lantern runway onto the water with zero contacts!
	var touched_down := false
	for _i in 360:
		var want_pitch := -0.08 if scene.sim.pos.y > 6.5 else 0.04
		var nose_in := clampf((want_pitch - scene.sim.pitch) * 3.0, -1.0, 1.0)
		step(0.0, nose_in, 0.0)
		if scene.sim.wet:
			touched_down = true
			break
	check(touched_down and scene.contacts == 0,
		"Albatross landed cleanly inside First Light Lantern Runway with 0 contacts (pos=%s)" % scene.sim.pos)

	# 7. Verify dynamic SpotLight3D retargets to Kiln Mouth Lighthouse + capture Kiln Bay & Far Lantern at dusk!
	scene.sim.pos = Vector3(680.0, 52.0, -252.0)
	scene.sim.yaw = PI * 0.5  # heading East (+X) into Kiln Caldera Lane
	step(0.3, 0.0, 0.0)
	var ag_kiln: Dictionary = nb.approach_guidance(scene.sim.pos, scene.sim.yaw, 34.0, false)
	check(bool(ag_kiln["active"]) and "KILN CALDERA LANE" in str(ag_kiln["text"]),
		"Kiln Bay Caldera Lantern Runway guidance active (%s)" % str(ag_kiln["text"]))
	var kiln_lh: Dictionary = nb.lighthouses[6]  # kiln_mouth_lh
	check(nb._spot_pool[0].visible and nb._spot_pool[0].global_position.distance_to(kiln_lh["world_pos"] as Vector3) < 0.2,
		"Dynamic SpotLight3D seamlessly retargeted to Kiln Mouth Lighthouse")
	(kiln_lh["rotor"] as Node3D).rotation.y = -0.75
	nb._spot_pool[0].rotation = Vector3(-float(kiln_lh["tilt_rad"]), -0.75, 0.0)
	scene.cam.global_position = Vector3(695.0, 68.0, -335.0)
	scene.cam.look_at(Vector3(885.0, 42.0, -195.0))
	await capture("nav-03-kiln-mouth-lighthouse-and-caldera-lane")

	# Capture Far Lantern Sea-Caisson Lighthouse & Raft Harbour Lantern Runway at dusk!
	scene.sim.pos = Vector3(-865.0, 32.0, -540.0)
	scene.sim.yaw = -PI * 0.5  # heading West (-X) into Far Lantern Lane
	step(0.3, 0.0, 0.0)
	var ag_flan: Dictionary = nb.approach_guidance(scene.sim.pos, scene.sim.yaw, 30.0, false)
	check(bool(ag_flan["active"]) and "FAR LANTERN LANE" in str(ag_flan["text"]),
		"Far Lantern Raft Harbour Lantern Runway guidance active (%s)" % str(ag_flan["text"]))
	var flan_lh: Dictionary = nb.lighthouses[3]  # far_lantern_lh
	(flan_lh["rotor"] as Node3D).rotation.y = 2.45
	nb._spot_pool[0].rotation = Vector3(-float(flan_lh["tilt_rad"]), 2.45, 0.0)
	scene.cam.global_position = Vector3(-900.0, 44.0, -495.0)
	scene.cam.look_at(Vector3(-1115.0, 14.0, -545.0))
	await capture("nav-04-far-lantern-sea-lighthouse-and-lane")

	print("PASS: nav_beacons_test (11 spinning lighthouses + player outpost beacon, dynamic SpotLight3D pool, 12 zero-collision POI lantern runways, sequential pulse, HUD glidepath guidance & 0-contact dusk landing)") if failures == 0 else push_error("nav_beacons_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
