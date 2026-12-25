extends SceneTree
## Sprint G9 · Corsair Warships, Rigged Cave & Carrier Crew, Combat VFX & Frontier Hero POIs Test & Capture Harness.
## Verifies:
##  1. Corsair Scout & Float-Raiders use sculpted gannet.glb warpaint; Gun-Skiff uses Blender corsair_gunboat.glb + stack smoke.
##  2. Combat flak explosions (GPUParticles3D) fire on hits/splashes, and damaged structures emit GPUParticles3D fire/smoke until repaired.
##  3. Blackwater Smuggler's Cove upgrades all 4 cave mechanics to rigged animated aviator.glb + 6 GPU canyon mist + 2 cave boiler steam stacks.
##  4. 310 m CSS Sovereign Dawn upgrades with twin GPU funnel steam stacks, volumetric bridge searchlight cone, sculpted moth.glb escorts & 2 rigged deck crew.
##  5. Procedural Frontier POIs upgrade to sculpted wreck_relic_engine.glb + abyssal steam, Blender haven forts + Corsair gannet.glb + gunboat, and Blender claimed outpost beacons.
##  6. Captures 4 native 1280x720 screenshots in Forward+ High and OpenGL Compatibility Low.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")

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

func _find_chunk_of_poi(want: String) -> Dictionary:
	for cx in range(-12, 13):
		for cz in range(-12, 13):
			if not ProcgenFrontier.is_frontier_chunk(cx, cz):
				continue
			var sp := ProcgenFrontier.describe_chunk(cx, cz)
			if str(sp.get("poi", "")) == want:
				return sp
	return {}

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

	# 1. Verify Corsair Sculpted Warships, Gannet Raiders & Combat Fire/Explosion VFX
	check(scene.raids._scout_node.find_child("CorsairScoutGannetGLB", false, false) != null, "Corsair Scout uses sculpted gannet.glb")
	scene.town_author = true
	scene.save.resources["driftwood"] = 60
	scene.save.resources["scrap"] = 60
	scene.save.resources["planks"] = 60
	scene.save.resources["fittings"] = 40
	scene.save.resources["brass"] = 40
	var layout := [
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 15.5), 0.0],
		["flak_turret_dock", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), 0.0],
		["workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 63.0), 0.0],
		["tavern_hall", FirstLightBay.CENTER + Vector3(8.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
	]
	for item in layout:
		var rec: Dictionary = scene.bay_builder.place_piece(str(item[0]), item[1], float(item[2]), true, scene.save)
		if not rec.is_empty():
			scene.npr.convert_subtree(rec.get("node"))
	scene.save.tier = "seaplane_wharf"
	scene.raids._spawn_raid_wave(scene.save, scene.bay_builder)
	check(scene.raids.raiders.size() >= 2, "Spawned mixed Corsair Gun-Skiff + Float-Raider wave (%d)" % scene.raids.raiders.size())
	var gunboat_ok := false
	var gannet_raider_ok := false
	for r in scene.raids.raiders:
		var rn: Node3D = r.get("node") as Node3D
		if rn != null:
			if rn.find_child("CorsairGunboatGLB", false, false) != null:
				gunboat_ok = true
			if rn.find_child("CorsairRaiderGannetGLB", false, false) != null:
				gannet_raider_ok = true
	check(gunboat_ok, "Corsair Gun-Skiff upgraded to Blender corsair_gunboat.glb")
	check(gannet_raider_ok, "Corsair Float-Raider upgraded to sculpted gannet.glb")

	# Damage one kit piece and verify GPUParticles3D fire/smoke mounts & clears on repair
	var dmg_rec: Dictionary = scene.bay_builder.placed[3]
	dmg_rec["hp"] = 45
	scene.raids.sync_damage_visuals(scene.bay_builder)
	var dmg_node: Node3D = dmg_rec["node"] as Node3D
	check(dmg_node.find_child("DamageFireSmoke", false, false) is GPUParticles3D, "Damaged harbour kit structure emits GPUParticles3D fire & smoke")
	var burst: GPUParticles3D = scene.raids.spawn_explosion_burst(FirstLightBay.CENTER + Vector3(0.0, 8.0, -18.0), true) as GPUParticles3D
	check(burst is GPUParticles3D, "Flak explosion GPUParticles3D burst spawns cleanly")

	# 2. Verify Blackwater Smuggler's Cove Rigged Mechanics + GPU Canyon Mist & Cave Boiler Steam
	var bwc: Node3D = scene.hub_views["BlackwaterCove"] as Node3D
	check(bwc != null, "BlackwaterCove view mounted")
	check(bwc.rigged_cave_crew.size() == 4, "All 4 Blackwater cave mechanics upgraded to rigged aviator.glb (%d/4)" % bwc.rigged_cave_crew.size())
	check(bwc.canyon_mist_gpu.size() == 6, "Blackwater basalt canyon upgraded with 6 GPUParticles3D mist banks (%d/6)" % bwc.canyon_mist_gpu.size())
	check(bwc.cave_steam_gpu.size() == 2, "Blackwater cave slipways emit 2 GPUParticles3D boiler steam stacks (%d/2)" % bwc.cave_steam_gpu.size())
	check(bwc.canyon_mist_puffs.is_empty(), "Legacy SphereMesh canyon mist spheres retired")

	# 3. Verify 310 m CSS Sovereign Dawn Carrier Flagship Life
	var cv: Node3D = scene.carrier_view
	check(cv.funnel_steam.size() == 2, "CSS Sovereign Dawn mounts 2 GPUParticles3D funnel steam stacks (%d/2)" % cv.funnel_steam.size())
	check(cv.searchlight_beam != null, "CSS Sovereign Dawn mounts volumetric rotating bridge searchlight cone")
	check(cv.deck_crew.size() == 2, "CSS Sovereign Dawn mounts 2 rigged animated Charter deck crew (%d/2)" % cv.deck_crew.size())
	check(cv.find_child("CarrierEscortMothGLB", true, false) != null, "CSS Sovereign Dawn underslung escorts upgraded to sculpted moth.glb")

	# 4. Verify Procedural Frontier Hero POIs (Abyssal Wreck, Fortified Pirate Haven, Claimed Outpost)
	var sp_haven := _find_chunk_of_poi("haven")
	var sp_wreck := _find_chunk_of_poi("wreck")
	var sp_outpost := _find_chunk_of_poi("outpost")
	check(not sp_haven.is_empty() and not sp_wreck.is_empty() and not sp_outpost.is_empty(), "Found deterministic Frontier Haven, Wreck & Outpost chunks")

	var h_pos: Vector3 = sp_haven["dock_pos"] as Vector3
	scene.frontier.update_streaming(h_pos)
	var haven_meta: Dictionary = scene.frontier_content._pois.get(str(sp_haven["id"]), {})
	var haven_nd: Node3D = haven_meta.get("node") as Node3D
	check(haven_nd != null and haven_nd.find_child("FrontierHavenFortGLB", false, false) != null, "Frontier Pirate Haven upgraded to sculpted Blender fort")
	check(haven_nd != null and haven_nd.find_child("FrontierCorsairGannetGLB", true, false) != null, "Frontier Pirate Haven patrol upgraded to sculpted Corsair gannet.glb")
	check(haven_nd != null and haven_nd.find_child("HavenDockedGunboatGLB", true, false) != null, "Frontier Pirate Haven docks Blender corsair_gunboat.glb")

	var w_pos: Vector3 = sp_wreck["dock_pos"] as Vector3
	scene.frontier.update_streaming(w_pos)
	var wreck_meta: Dictionary = scene.frontier_content._pois.get(str(sp_wreck["id"]), {})
	var wreck_nd: Node3D = wreck_meta.get("node") as Node3D
	check(wreck_nd != null and wreck_nd.find_child("AbyssalRelicEngineGLB", true, false) != null, "Frontier Abyssal Wreck upgraded to sculpted wreck_relic_engine.glb")
	check(wreck_nd != null and wreck_nd.find_child("AbyssalWreckSteam", false, false) is GPUParticles3D, "Frontier Abyssal Wreck emits GPUParticles3D abyssal steam")

	var o_pos: Vector3 = sp_outpost["dock_pos"] as Vector3
	scene.frontier.update_streaming(o_pos)
	var out_meta: Dictionary = scene.frontier_content._pois.get(str(sp_outpost["id"]), {})
	var out_nd: Node3D = out_meta.get("node") as Node3D
	check(out_nd != null and out_nd.find_child("FrontierOutpostBeaconGLB", false, false) != null, "Frontier Claimable Outpost upgraded with Blender outpost_beacon + covered_pier")

	# 5. Native 1280x720 Sprint G9 Hero World Craft Captures
	if not is_headless and not capture_dir.is_empty():
		if scene.cockpit_hud.radio_card != null:
			scene.cockpit_hud.radio_card.hide()
		scene.cockpit_hud.hud_panel.hide()

		# SHOT 1 · Corsair Raid Combat VFX: Blender corsair_gunboat.glb + Gannet Raider + Flak Burst + Burning Wharf!
		scene.mode = "foot"
		scene.pilot_walk.active = false
		scene.pilot_walk.visible = false
		scene.sim.pos = FirstLightBay.MOORING
		scene.sim.yaw = FirstLightBay.MOORING_YAW
		scene.sim.wet = true
		# Stage the gunboat & raider dramatically in the cove mouth with flak tracer & fireball!
		var gb_pos := FirstLightBay.CENTER + Vector3(-11.0, 0.25, -14.0)
		var rf_pos := FirstLightBay.CENTER + Vector3(8.5, 9.5, -18.0)
		if scene.raids.raiders.size() >= 2:
			var r0: Node3D = scene.raids.raiders[0]["node"] as Node3D
			var r1: Node3D = scene.raids.raiders[1]["node"] as Node3D
			r0.position = gb_pos
			r0.rotation = Vector3(0.0, -0.52, 0.04)
			r1.position = rf_pos
			r1.rotation = Vector3(-0.08, -2.55, 0.36)
		scene.raids._spawn_tracer(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y + 2.2, 5.5), rf_pos)
		var live_burst: GPUParticles3D = scene.raids.spawn_explosion_burst(rf_pos + Vector3(-2.5, 0.8, 1.5), true) as GPUParticles3D
		if live_burst != null:
			live_burst.process_mode = Node.PROCESS_MODE_ALWAYS
			live_burst.restart()
			for _fi in 14:
				await process_frame
		scene._update_presentation(DT)
		await _capture("g9-01-corsair-raid-combat-vfx",
			FirstLightBay.CENTER + Vector3(11.5, FirstLightBay.DECK_Y + 6.2, 16.0),
			FirstLightBay.CENTER + Vector3(-4.5, 4.2, -14.0),
			225.4, true, 58.0)

		# Clear raids & restore undamaged state cleanly after Shot 1
		scene.raids.clear_active()
		var rep: Dictionary = scene.raids.repair_with_t1(scene.save, scene.bay_builder)
		check(bool(rep.get("ok", false)) and dmg_node.find_child("DamageFireSmoke", false, false) == null, "Tier-1 repair extinguishes damage fire/smoke cleanly")

		# SHOT 2 · Concept Art Video 2 Beat D: Blackwater Subterranean Cave Airbase with Rigged Crew & Glowing Wands!
		var cx := Blackwater.CORRIDOR_X
		var pz := Blackwater.BLAST_DOOR_POS.z
		scene.mode = "craft"
		scene.sim.pos = Vector3(cx, 0.9, pz + 72.0)
		scene.sim.yaw = PI
		scene.sim.pitch = 0.0
		scene.sim.roll = 0.0
		scene.sim.speed = 6.0
		scene.sim.wet = true
		bwc.sync(226.0, 0.05, Vector3(cx, 1.0, pz + 10.0))
		scene._update_presentation(DT)
		await _capture("g9-02-blackwater-canyon-and-cave",
			Vector3(cx - 8.5, 6.2, pz + 132.0),
			Vector3(cx + 8.0, 4.6, pz + 88.0),
			226.0, true, 62.0)

		# SHOT 3 · 310 m CSS Sovereign Dawn Carrier Flagship: Twin GPU Funnel Steam, Searchlight Cone & Rigged Deck Crew!
		scene.carrier.pos = FirstLightBay.CENTER + Vector3(0.0, 74.0, -340.0)
		scene.carrier.yaw = 0.55
		scene.carrier.speed = 12.0
		scene.carrier_view.sync(scene.carrier, 226.5, DT)
		for fsp in scene.carrier_view.funnel_steam:
			fsp.process_mode = Node.PROCESS_MODE_ALWAYS
			fsp.restart()
		for _fsi in 24:
			await process_frame
		var cp: Vector3 = scene.carrier.pos
		var dy: float = Leviathan.DECK_OFFSET_Y
		var cf := Vector3(sin(scene.carrier.yaw), 0.0, -cos(scene.carrier.yaw))
		var cs := Vector3(cos(scene.carrier.yaw), 0.0, sin(scene.carrier.yaw))
		await _capture("g9-03-sovereign-dawn-carrier-deck",
			cp + cf * 72.0 - cs * 48.0 + Vector3.UP * (dy + 34.0),
			cp + cs * 14.0 + Vector3.UP * (dy + 12.0),
			226.2, true, 58.0)
		for fsp in scene.carrier_view.funnel_steam:
			fsp.process_mode = Node.PROCESS_MODE_INHERIT

		# SHOT 4 · Frontier Pirate Haven Hero Fort + Sculpted Gunboat + Circling Corsair Gannet!
		scene.frontier.update_streaming(h_pos)
		var hm: Dictionary = scene.frontier_content._pois.get(str(sp_haven["id"]), {})
		var hp_w: Vector3 = hm.get("pos", h_pos) as Vector3
		var hr: Node3D = hm.get("raider") as Node3D
		if hr != null:
			hr.position = Vector3(14.0, 14.5, -12.0)
			hr.rotation = Vector3(-0.05, 0.72, 0.34)
		await _capture("g9-04-frontier-pirate-haven-wreck",
			hp_w + Vector3(-28.0, 14.0, 32.0),
			hp_w + Vector3(0.0, 6.0, 0.0),
			224.8, true, 58.0)
	else:
		scene.raids.clear_active()
		var rep_h: Dictionary = scene.raids.repair_with_t1(scene.save, scene.bay_builder)
		check(bool(rep_h.get("ok", false)) and dmg_node.find_child("DamageFireSmoke", false, false) == null, "Tier-1 repair extinguishes damage fire/smoke cleanly")

	var out_bwc_crew: int = bwc.rigged_cave_crew.size()
	var out_cv_crew: int = cv.deck_crew.size()
	var out_cv_steam: int = cv.funnel_steam.size()
	scene.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: gfx_uplift_g9_test (corsair_glbs=2, cave_crew=%d/4, carrier_crew=%d/2, carrier_steam=%d/2, frontier_pois=3/3)" % [
			out_bwc_crew, out_cv_crew, out_cv_steam
		])
		quit(0)
	else:
		push_error("gfx_uplift_g9_test failed with %d error(s)" % failures)
		quit(1)
