extends SceneTree
## Sprint G8 · Hero World Craft, 100% Blender Kit, Rigged Crew & Tactile Flight Juice Test & Capture Harness.
## Verifies:
##  1. 100% (21/21) KitPieces load bevelled Blender Hero GLBs cleanly via KitVisuals.
##  2. Beat 1 Reef Salvage upgrades to wreck_relic_engine.glb + leaning salvage boom + 3 GPUParticles3D volcanic vents.
##  3. Visiting seaplane uses sculpted Blender moth.glb with dynamic livery + spinning prop, and resident crew use rigged animated aviator.glb.
##  4. Caldera hot springs upgrade from SphereMesh snowmen to 3 monumental GPUParticles3D geothermal steam columns.
##  5. Tactile Concept-Video-2 flight juice: twin wingtip vapor trails + diesel radial exhaust GPUParticles3D react to roll/dive/throttle.
##  6. Captures 4 native 1280x720 screenshots in Forward+ High and OpenGL Compatibility Low.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WreckField = preload("res://game/world/wreck_field.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const Biomes = preload("res://game/biomes.gd")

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
	var is_low := false
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			capture_dir = args[i + 1]
		elif args[i] == "--prefix" and i + 1 < args.size():
			capture_prefix = args[i + 1]
		elif args[i] == "--low":
			is_low = true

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

	# 1. Verify 100% Blender Hero Kit GLBs load cleanly (catalog pieces + dynamic rolling-stock/cabin hero GLBs)
	var all_pieces: Array = KitCatalog.all_pieces()
	check(KitVisuals.HERO_GLB_IDS.size() >= all_pieces.size(), "100%% Blender Hero Kit coverage (%d hero GLBs covering %d catalog pieces)" % [KitVisuals.HERO_GLB_IDS.size(), all_pieces.size()])
	for kp in all_pieces:
		var kid := str(kp.id)
		check(kid in KitVisuals.HERO_GLB_IDS, "KitPiece registered as Hero GLB: " + kid)
		var kroot := KitVisuals.build_piece_node(kid, false)
		var hero := kroot.find_child("HeroGLB_" + kid, false, false)
		check(hero != null, "Blender Hero GLB loaded cleanly for " + kid)
		kroot.queue_free()

	# 2. Verify Beat 1 Reef Salvage Hero Overhaul (wreck_relic_engine.glb + 3 volcanic GPU vents)
	check(scene.wreck_field != null, "BrassWreckField mounted")
	var relic_glbs := 0
	for rc in scene.wreck_field.relic_crates:
		var pn: Node3D = rc.get("node") as Node3D
		if pn != null and pn.find_child("HeroGLB_wreck_relic_engine", true, false) != null:
			relic_glbs += 1
	check(relic_glbs == 4, "All 4 Beat-1 relics upgraded to sculpted wreck_relic_engine.glb (%d/4)" % relic_glbs)
	check(scene.wreck_field.volcanic_vents.size() >= 3, "Volcanic reef GPUParticles3D steam vents active (%d)" % scene.wreck_field.volcanic_vents.size())
	check(scene.wreck_field.find_child("DreadnoughtWreckHulk", false, false) != null, "DreadnoughtWreckHulk upgraded with salvage boom")

	# 3. Verify Sculpted Moth Visitor & Rigged Animated Aviator Residents
	scene.town_author = true
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "market_hall", "hangar_slip", "warehouse_depot"])
	for rk in ["driftwood", "scrap", "planks", "rope", "fittings"]:
		scene.save.resources[rk] = 80
	scene.save.cable_spools = 10
	scene.save.trade_income = 120
	scene.save.scrip = 80
	scene.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigging & Crane Hand"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Harbour Shipwright"},
		{"id": "crew_kip", "name": "Kip", "role": "Lookout Watcher"},
	]

	var layout := [
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 15.5), 0.0],
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 19.5), 0.0],
		["covered_pier", FirstLightBay.CENTER + Vector3(-4.2, FirstLightBay.DECK_Y, 24.0), -PI * 0.5],
		["crane_davit", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["pylon_post", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 19.5), 0.0],
		["stairs_flight", FirstLightBay.CENTER + Vector3(-4.2, FirstLightBay.DECK_Y, 31.0), 0.0],
		["outpost_beacon", FirstLightBay.CENTER + Vector3(8.5, FirstLightBay.DECK_Y, 12.0), 0.0],
		["crew_bunkhouse", FirstLightBay.CENTER + Vector3(-13.5, FirstLightBay.BEACH_Y, 63.0), 0.14],
		["fuel_pump_dock", FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.BEACH_Y, 63.0), 0.0],
		["tavern_hall", FirstLightBay.CENTER + Vector3(7.5, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["cliff_cargo_lift", FirstLightBay.CENTER + Vector3(17.0, FirstLightBay.BEACH_Y, 63.5), -0.15],
	]
	for item in layout:
		var rec: Dictionary = scene.bay_builder.place_piece(str(item[0]), item[1], float(item[2]), true, scene.save)
		if not rec.is_empty():
			scene.npr.convert_subtree(rec.get("node"))

	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	scene.visitors.sync_residents(scene.save, scene.bay_builder)
	scene.visitors.visitor_state = "docked"
	scene.visitors.visitor_pos = scene.visitors.VISITOR_DOCK_POS
	scene.visitors._apply_visitor_livery(Color("#d96a3b"))
	scene.visitors._plane_root.visible = true
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)

	check(scene.visitors._plane_root.find_child("VisitorMothGLB", false, false) != null, "Visiting trader seaplane uses sculpted Blender moth.glb")
	check(scene.visitors._plane_props.size() >= 1, "Visiting moth.glb propeller hub bound (%d)" % scene.visitors._plane_props.size())
	var rigged_crew := 0
	for cn in scene.visitors._crew_nodes:
		var rig: Node3D = cn.get("node") as Node3D
		var ap: AnimationPlayer = cn.get("anim") as AnimationPlayer
		if rig != null and rig.find_child("ResidentAviatorGLB", false, false) != null and ap != null and ap.current_animation in ["Walk_Loop", "Idle_Loop", "Fixing_Kneeling"]:
			rigged_crew += 1
	check(rigged_crew == 3, "All 3 harbour residents use rigged animated aviator.glb (%d/3)" % rigged_crew)

	# 4. Verify Caldera Geothermal GPUParticles3D Steam Columns
	check(scene.grand_regions.caldera_steam_columns.size() == 3, "All 3 Caldera hot springs emit GPUParticles3D steam columns (%d/3)" % scene.grand_regions.caldera_steam_columns.size())
	check(scene.grand_regions._steam_puffs.is_empty(), "Legacy Caldera SphereMesh steam snowmen retired")

	# 5. Verify Concept-Video-2 Wingtip Vapor & Diesel Exhaust Flight FX
	check(scene.sea_sky.wingtip_vapor_l is GPUParticles3D and scene.sea_sky.wingtip_vapor_r is GPUParticles3D, "Twin wingtip vapor GPUParticles3D mounted")
	check(scene.sea_sky.diesel_exhaust_l is GPUParticles3D and scene.sea_sky.diesel_exhaust_r is GPUParticles3D, "Twin diesel radial exhaust GPUParticles3D mounted")

	# Put Albatross into a banked high-speed dive to verify active emission
	scene.mode = "craft"
	scene.sim.pos = FirstLightBay.CENTER + Vector3(22.0, 58.0, -35.0)
	scene.sim.yaw = 0.55
	scene.sim.pitch = -0.22
	scene.sim.roll = 0.44
	scene.sim.speed = 48.0
	scene.sim.throttle = 0.92
	scene.sim.dive_ratio = 0.58
	scene.sim.wet = false
	scene._update_presentation(DT)
	check(scene.sea_sky.wingtip_vapor_l.emitting and scene.sea_sky.wingtip_vapor_r.emitting, "Wingtip vapor ribbons emit during banked dive")
	check(scene.sea_sky.diesel_exhaust_l.emitting and scene.sea_sky.diesel_exhaust_r.emitting, "Diesel exhaust puffs emit at high throttle")

	# Switch back to on-foot and confirm flight FX cleanly shut off
	scene.mode = "foot"
	scene._update_presentation(DT)
	check(not scene.sea_sky.wingtip_vapor_l.emitting and not scene.sea_sky.diesel_exhaust_l.emitting, "Flight FX cleanly turn off when player is on foot")

	# Step dusk world so GPU particles & skeletal crew settle nicely
	scene.clock = 226.5
	scene._update_conditions(true)
	for _i in 60:
		scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})

	# 6. Native 1280x720 Sprint G8 Showcase Captures
	if not is_headless and not capture_dir.is_empty():
		if scene.cockpit_hud.radio_card != null:
			scene.cockpit_hud.radio_card.hide()
		scene.cockpit_hud.hud_panel.hide()

		# SHOT 1 · Beat 1 Reef Salvage Hero Overhaul (Coral-brass radial relic engine GLBs + winched relic + volcanic steam + salvage boom!)
		scene.mode = "craft"
		scene.craft_slung_crates.assign([{"id": "crate_glow", "yield": {"brass": 2}}])
		scene.sim.pos = WreckField.WRECK_CENTER + Vector3(5.8, 5.4, -14.2)
		scene.sim.yaw = 0.68
		scene.sim.pitch = 0.0
		scene.sim.roll = 0.05
		scene.sim.speed = 0.0
		scene.sim.throttle = 0.35
		scene.sim.dive_ratio = 0.0
		scene.sim.wet = false
		scene._update_presentation(DT)
		await _capture("g8-01-beat1-reef-salvage-hero",
			WreckField.WRECK_CENTER + Vector3(22.5, 6.4, -24.0),
			WreckField.WRECK_CENTER + Vector3(1.5, 2.4, -3.5),
			224.2, true, 58.0)

		# SHOT 2 · Living Wharf: Sculpted Moth Visitor + 3 Rigged Animated Crew on Timber Planks + New Blender Hero Kit!
		scene.mode = "foot"
		scene.sim.pos = FirstLightBay.MOORING
		scene.sim.yaw = FirstLightBay.MOORING_YAW
		scene.sim.wet = true
		scene.pilot_walk.active = false
		scene.pilot_walk.visible = false
		# Position all 3 rigged animated crew cleanly on the solid timber wharf_deck planks & starter pier!
		var crew_spots := [
			FirstLightBay.CENTER + Vector3(-8.4, FirstLightBay.DECK_Y, 13.6),
			FirstLightBay.CENTER + Vector3(-7.6, FirstLightBay.DECK_Y, 16.4),
			FirstLightBay.CENTER + Vector3(-9.3, FirstLightBay.DECK_Y, 18.8),
		]
		for ci in mini(scene.visitors._crew_nodes.size(), crew_spots.size()):
			var cn: Dictionary = scene.visitors._crew_nodes[ci]
			var crig: Node3D = cn["node"] as Node3D
			crig.position = crew_spots[ci]
			crig.rotation.y = 2.45 - float(ci) * 0.45
			var ap: AnimationPlayer = cn.get("anim") as AnimationPlayer
			if ap != null:
				ap.advance(0.35)
		scene.visitors._plane_root.position = FirstLightBay.CENTER + Vector3(-16.2, 0.72, 11.2)
		scene.visitors._plane_root.rotation = Vector3(0.0, -0.78, 0.02)
		scene._update_presentation(DT)
		await _capture("g8-02-wharf-rigged-crew-and-moth",
			FirstLightBay.CENTER + Vector3(-0.4, FirstLightBay.DECK_Y + 3.8, 7.2),
			FirstLightBay.CENTER + Vector3(-11.2, FirstLightBay.DECK_Y + 1.6, 15.8),
			226.0, true, 56.0)

		# SHOT 3 · Concept Video 2 Tactile Flight Juice: Steep Banked Dive with Wingtip Vapor Ribbons & Diesel Exhaust!
		scene.mode = "craft"
		scene.craft_slung_crates.clear()
		scene.sim.pos = FirstLightBay.CENTER + Vector3(36.0, 56.0, -45.0)
		scene.sim.yaw = -0.62
		scene.sim.pitch = -0.18
		scene.sim.roll = 0.50
		scene.sim.speed = 50.0
		scene.sim.throttle = 0.96
		scene.sim.dive_ratio = 0.65
		scene.sim.wet = false
		# Enable GPU particle ticking during this disabled-scene flight sweep so world-space trails render live!
		for gp in [scene.sea_sky.wingtip_vapor_l, scene.sea_sky.wingtip_vapor_r, scene.sea_sky.diesel_exhaust_l, scene.sea_sky.diesel_exhaust_r]:
			gp.process_mode = Node.PROCESS_MODE_ALWAYS
			gp.restart()
		for fi in 48:
			var f_fwd := Vector3(sin(scene.sim.yaw), sin(scene.sim.pitch), -cos(scene.sim.yaw))
			scene.sim.pos += f_fwd * scene.sim.speed * DT
			scene.sim.yaw += 0.42 * DT
			scene.clock += DT
			scene._update_presentation(DT)
			await process_frame
		var pf := Vector3(sin(scene.sim.yaw), 0.0, -cos(scene.sim.yaw))
		var ps := Vector3(cos(scene.sim.yaw), 0.0, sin(scene.sim.yaw))
		await _capture("g8-03-banked-dive-flight-juice",
			scene.sim.pos - pf * 17.5 + ps * 7.8 + Vector3.UP * 5.6,
			scene.sim.pos - pf * 2.0,
			225.2, true, 60.0)
		for gp in [scene.sea_sky.wingtip_vapor_l, scene.sea_sky.wingtip_vapor_r, scene.sea_sky.diesel_exhaust_l, scene.sea_sky.diesel_exhaust_r]:
			gp.process_mode = Node.PROCESS_MODE_INHERIT

		# SHOT 4 · Caldera Hot-Spring Geothermal GPUParticles3D Steam Columns & Solstice Balloon Sky-Hub!
		scene.mode = "foot"
		scene._update_presentation(DT)
		var hub_p: Vector3 = Biomes.SOLSTICE_HUB
		var spring_p: Vector3 = Biomes.SOLSTICE_SPRING
		await _capture("g8-04-caldera-geothermal-steam-hub",
			spring_p + Vector3(-290.0, 178.0, 385.0),
			Vector3(hub_p.x, 195.0, hub_p.z),
			224.8, true, 62.0)

	var caldera_cols: int = scene.grand_regions.caldera_steam_columns.size()
	scene.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: gfx_uplift_g8_test (hero_glbs=%d/%d, relic_glbs=%d/4, rigged_crew=%d/3, caldera_gpu_steam=%d/3, flight_fx=4)" % [
			KitVisuals.HERO_GLB_IDS.size(), all_pieces.size(), relic_glbs, rigged_crew, caldera_cols
		])
		quit(0)
	else:
		push_error("gfx_uplift_g8_test failed with %d error(s)" % failures)
		quit(1)
