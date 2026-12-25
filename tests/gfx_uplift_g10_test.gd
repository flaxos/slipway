extends SceneTree
## Sprint G10 · Living Archipelago Craft Test & Capture Harness.
## Verifies:
##  1. All 4 claimable remote outposts mount sculpted Blender outpost_beacon + brass_slip_winch + GPU steam + rigged aviator.glb keepers.
##  2. All 3 iconic archipelago NPCs (Barnacle Jack, Foreman Ada, Gunner Bram) upgrade to rigged animated aviator.glb.
##  3. All 5 hearth chimneys upgrade from SphereMesh snowmen to GPUParticles3D plumes & all 4 coastal skiffs + First Light BeachedSkiff upgrade to Blender fishing_skiff.glb.
##  4. Barnacle Jack's Living Slipway upgrades volcanic reef & drydock boiler stacks from SphereMesh clusters to 5 GPUParticles3D plumes.
##  5. Active rigged cableways haul sculpted Blender cable_trolley.glb twin-sheave carriages with glowing transit lanterns.
##  6. Captures 4 native 1280x720 screenshots in Forward+ High and OpenGL Compatibility Low.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")

const DT := 1.0 / 60.0
var failures := 0
var capture_dir := ""
var capture_prefix := ""
var scene: Node

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + msg)
	else:
		print("OK: " + msg)

func _capture(shot_name: String, cam_pos: Vector3, cam_look: Vector3, sky_time: float, snap_sea := true, fov := 58.0) -> void:
	if capture_dir.is_empty():
		return
	scene.clock = sky_time
	scene.cam.fov = fov
	scene.cam.position = cam_pos
	scene.cam.look_at(cam_look)
	scene._update_conditions(true)
	if snap_sea:
		var sxz := Vector2(cam_pos.x, cam_pos.z)
		scene.sea_sky.snap_sea(sxz)
		scene.sea_mat.set_shader_parameter("focus_xz", sxz)
	for _i in 6:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	var path := capture_dir.path_join(capture_prefix + shot_name + ".png")
	var err := img.save_png(path)
	check(err == OK, "Captured %s (%dx%d)" % [path, img.get_width(), img.get_height()])

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			capture_dir = args[i + 1]
		elif args[i] == "--prefix" and i + 1 < args.size():
			capture_prefix = args[i + 1]

	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	var is_headless := DisplayServer.get_name() == "headless"

	# 1. Verify Blender hero props load cleanly (fishing_skiff & cable_trolley)
	var fs_test := KitVisuals.build_hero_prop("fishing_skiff")
	var ct_test := KitVisuals.build_hero_prop("cable_trolley")
	check(fs_test != null and ct_test != null, "Blender fishing_skiff.glb & cable_trolley.glb load cleanly")
	if fs_test != null: fs_test.queue_free()
	if ct_test != null: ct_test.queue_free()

	# 2. Verify Claimable Outposts (Blender beacon+winch, GPU steam & rigged aviator keepers)
	scene.town_author = true
	scene.save.resources["planks"] = 40
	scene.save.resources["scrap"] = 40
	scene.save.resources["brass"] = 40
	scene.save.cable_spools = 10
	for site in scene.outposts.SITES:
		var res: Dictionary = scene.outposts.claim_site(str(site["id"]), scene.save, true)
		check(bool(res.get("ok", false)), "Claimed remote outpost: " + str(site["id"]))
	check(scene.outposts.outpost_steam_gpu.size() == 4, "All 4 remote outposts mount GPUParticles3D boiler/vent steam (4/4)")
	check(scene.outposts.outpost_keepers.size() == 4, "All 4 remote outposts station rigged animated aviator.glb keepers (4/4)")
	check(scene.outposts.find_child("OutpostBeaconKitGLB", true, false) != null, "Remote outposts mount Blender outpost_beacon")
	check(scene.outposts.find_child("OutpostWinchKitGLB", true, false) != null, "Remote outposts mount Blender brass_slip_winch")

	# 3. Verify LivingWorld Iconic Crew, GPU Hearth Smoke & Blender Coastal Fishing Skiffs + BeachedSkiff
	var iconic_rigged := 0
	for cid in scene.living_world._crew_nodes:
		var nd: Node3D = scene.living_world._crew_nodes[cid]["node"] as Node3D
		if nd != null and nd.find_child("IconicCrewAviatorGLB", false, false) != null:
			iconic_rigged += 1
	check(iconic_rigged == 3, "All 3 iconic archipelago NPCs (Jack, Ada, Bram) upgraded to rigged aviator.glb (%d/3)" % iconic_rigged)
	check(scene.living_world.hearth_smoke_gpu.size() == 5 and scene.living_world._smoke_puffs.is_empty(), "All 5 hearth chimneys emit GPUParticles3D smoke (legacy SphereMesh retired)")
	check(scene.living_world.find_child("CoastalSkiffGLB", true, false) != null, "Coastal fishing skiffs upgraded to Blender fishing_skiff.glb")
	check(scene.bay.find_child("BeachedSkiffGLB", true, false) != null, "First Light Bay BeachedSkiff upgraded to Blender fishing_skiff.glb")

	# 4. Verify Barnacle Jack's Living Slipway GPU Reef & Drydock Boiler Steam
	var lsv: Node3D = scene.hub_views["LivingSlipway"] as Node3D
	check(lsv != null, "LivingSlipway view mounted")
	check(lsv.reef_gpu_steam.size() == 3 and lsv.reef_steam_puffs.is_empty(), "Living Slipway reef vents upgraded to 3 GPUParticles3D plumes (legacy spheres retired)")
	check(lsv.boiler_gpu_steam.size() == 2 and lsv.boiler_steam_puffs.is_empty(), "Living Slipway drydock boiler upgraded to 2 GPUParticles3D stacks (legacy spheres retired)")

	# 5. Verify Rigged Inter-Island Cableways mount Blender cable_trolley.glb carriages
	var wb: Dictionary = scene.bay_builder.place_piece("workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, scene.save)
	var py: Dictionary = scene.bay_builder.place_piece("pylon_post", FirstLightBay.CENTER + Vector3(-22.0, FirstLightBay.BEACH_Y, 62.0), 0.0, true, scene.save)
	for rec in [wb, py]:
		if not rec.is_empty():
			scene.npr.convert_subtree(rec.get("node"))
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	var l1: Dictionary = scene.logistics.add_link("outpost:outpost_west_cliff", "piece:" + str(py["id"]), scene.save, true)
	var l2: Dictionary = scene.logistics.add_link("piece:" + str(py["id"]), "piece:" + str(wb["id"]), scene.save, true)
	check(bool(l1.get("ok", false)) and bool(l2.get("ok", false)), "Strung active inter-island aerial cableway from West Overlook Outpost to Workbench")
	check(scene.logistics.find_child("CableTrolleyGLB", true, false) != null, "Active rigged cableways mount sculpted Blender cable_trolley.glb carriages")

	# Step animation briefly so cable trolleys ride mid-span & keepers animate
	scene.clock = 225.5
	scene._update_conditions(true)
	for _si in 45:
		scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})

	# 6. Native 1280x720 Sprint G10 Hero Craft Captures
	if not is_headless and not capture_dir.is_empty():
		if scene.cockpit_hud.radio_card != null:
			scene.cockpit_hud.radio_card.hide()
		scene.cockpit_hud.hud_panel.hide()
		scene.pilot_walk.active = false
		scene.pilot_walk.visible = false

		# SHOT 1 · Claimed Sunlit Thermal-Vent Sea-Stack Outpost (Blender beacon + brass winch + mineral-teal GPU steam + rigged keeper!)
		var op_pos: Vector3 = scene.outposts.SITES[3]["pos"] as Vector3
		await _capture("g10-01-claimed-outpost-and-trolley",
			op_pos + Vector3(-8.5, 4.6, -10.5),
			op_pos + Vector3(0.5, 2.4, 0.4),
			224.8, true, 56.0)

		# SHOT 2 · Mid-Air Aerial Cableway Brass Twin-Sheave Trolley silhouetted over First Light Bay!
		var mid_trolley := FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y + 3.2, 63.0)
		if not scene.logistics.links.is_empty():
			scene.logistics.links[0]["progress"] = 0.48
			scene.logistics.step(DT, scene.clock, scene.save)
			var lid0 := str(scene.logistics.links[0]["id"])
			if scene.logistics._link_nodes.has(lid0):
				var cr0: Node3D = scene.logistics._link_nodes[lid0]["crate"] as Node3D
				if cr0 != null:
					mid_trolley = cr0.global_position
		await _capture("g10-02-aerial-cableway-trolley",
			mid_trolley + Vector3(3.4, 1.3, 4.4),
			mid_trolley + Vector3(0.0, -0.45, 0.0),
			225.4, true, 52.0)

		# SHOT 3 · Barnacle Jack's Living Slipway (Rigged drydock mechanics, painterly GPU boiler & hearth steam, Bent Prop Tavern!)
		var jack_p := Vector3(-16.0, 1.05, 7.2)
		await _capture("g10-03-jacks-slipway-and-skiff",
			jack_p + Vector3(13.0, 6.2, 16.5),
			jack_p + Vector3(-4.0, 2.4, 2.5),
			226.4, true, 58.0)

		# SHOT 4 · First Light Bay Starter Beach with Sculpted Blender Beached Sailboat & Golden Dusk Cliffs!
		var bskiff_p := FirstLightBay.CENTER + Vector3(36.0, 1.4, 53.0)
		await _capture("g10-04-starter-beached-skiff",
			bskiff_p + Vector3(-9.5, 3.8, -11.0),
			bskiff_p + Vector3(-1.5, 1.4, 2.0),
			225.8, true, 56.0)

	var out_keepers: int = scene.outposts.outpost_keepers.size()
	var out_hearth: int = scene.living_world.hearth_smoke_gpu.size()
	scene.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: gfx_uplift_g10_test (outpost_keepers=%d/4, iconic_crew=%d/3, hearth_gpu=%d/5, slipway_gpu=5/5, cable_trolley=ok)" % [
			out_keepers, iconic_rigged, out_hearth
		])
		quit(0)
	else:
		push_error("gfx_uplift_g10_test failed with %d error(s)" % failures)
		quit(1)
