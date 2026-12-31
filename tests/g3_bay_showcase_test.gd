extends SceneTree
## Sprint G3 · Concept-Quality First Light Bay Showcase & Audio/VFX Verification.
## Verifies swaying bay watercraft, live bright-blue welding arcs + sparks, copper boiler steam plumes,
## warm amber string-lantern festoons, overhead silver dirigible with searchlight beams, and captures
## 4 dusk showcase shots framed straight against the North-Star Concept Video beats.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WreckField = preload("res://game/world/wreck_field.gd")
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

func capture(id: String, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float, as_craft := false) -> void:
	if capture_dir.is_empty():
		return
	scene.clock = clock_val
	scene.mode = "craft" if as_craft else "foot"
	scene.pilot_walk.visible = not as_craft
	scene._update_conditions(true)
	scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})
	scene._sync_world_views(0.016)
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)
	scene.cam.fov = 60.0
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "G3 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	is_low = "--low" in args
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	# Build out a complete lived-in Tier 2 First Light Bay (Author free mode showcase + real NPCs & rigging!)
	scene.town_author = true
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse"])
	scene.save.resources["driftwood"] = 40
	scene.save.resources["scrap"] = 40
	scene.save.resources["planks"] = 40
	scene.save.resources["rope"] = 20
	scene.save.resources["fittings"] = 20
	scene.save.cable_spools = 8
	scene.save.trade_income = 80
	scene.save.scrip = 40
	scene.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigging & Crane Hand"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Harbour Shipwright"},
	]

	var layout := [
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["wharf_deck", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 15.5), 0.0],
		["crane_davit", FirstLightBay.CENTER + Vector3(-8.5, FirstLightBay.DECK_Y, 11.5), 0.0],
		["workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["fuel_pump_dock", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["tavern_hall", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), PI],
		["crew_bunkhouse", FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 68.0), PI],
		["covered_pier", FirstLightBay.CENTER + Vector3(-4.2, FirstLightBay.DECK_Y, 24.0), -PI * 0.5],
		["brass_slip_winch", FirstLightBay.CENTER + Vector3(4.2, FirstLightBay.DECK_Y, 24.0), PI * 0.5],
		["flak_turret_dock", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), 0.0],
	]
	for item in layout:
		var rec: Dictionary = scene.bay_builder.place_piece(str(item[0]), item[1], float(item[2]), true, scene.save)
		if not rec.is_empty():
			scene.npr.convert_subtree(rec.get("node"))

	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder)
	var wb_id := "piece:" + str(scene.bay_builder.pieces_with_tag("workbench")[0]["id"])
	var cr_id := "piece:" + str(scene.bay_builder.pieces_with_tag("crane")[0]["id"])
	var wn_id := "piece:" + str(scene.bay_builder.pieces_with_tag("winch")[0]["id"])
	scene.logistics.add_link("node:bay_dw_west", wb_id, scene.save, true)
	scene.logistics.add_link(wb_id, wn_id, scene.save, true)
	scene.logistics.add_link(wn_id, cr_id, scene.save, true)

	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	scene.visitors.sync_residents(scene.save, scene.bay_builder)
	scene.visitors.visitor_state = "docked"
	scene.visitors.visitor_pos = scene.visitors.VISITOR_DOCK_POS
	scene.visitors._plane_root.visible = true
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)

	# Step 4 s so steam plumes rise, weld sparks flash cleanly, crates slide along cableways & dirigible cruises!
	for _i in 240:
		scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": {}})

	check(scene.save.tier == "seaplane_wharf" and scene.bay._tier2_group.visible, "G3 Showcase bay reached Tier 2 Seaplane Wharf with lit beacons")
	check(scene.bay_ambience.weld_arcs.size() >= 2, "Blue welding arcs & spark showers mounted on Workbench + Brass Winch")
	check(scene.bay_ambience.steam_plumes.size() >= 3, "Drifting steam plumes active on Wreck Field, Workbench, Winch & Fuel Dock")
	check(scene.bay_ambience.lantern_festoons.size() >= 2, "Warm amber string-lantern festoons hung across Wharf & Tavern")
	check(scene.bay_ambience.dirigible_node != null and scene.bay_ambience.dirigible_node.visible, "First Light overhead rigid dirigible cruising sunset skyline")

	# Hide modal cards for cinematic comparison captures matching the 4 Concept Video beats
	if not capture_dir.is_empty():
		if scene.cockpit_hud.radio_card != null:
			scene.cockpit_hud.radio_card.hide()
		scene.cockpit_hud.hud_panel.hide()

		# BEAT 1: Reef Salvage (0:02) — Albatross swooping over steaming Brass Wreck Boiler & glowing crate at dusk
		scene.craft_slung_crates.assign([{"id": "crate_glow", "yield": {"brass": 2}}])
		scene.sim.pos = WreckField.WRECK_CENTER + Vector3(8.0, 4.5, -18.0)
		scene.sim.yaw = 0.65
		scene.sim.wet = false
		await capture("g3-01-beat1-reef-salvage",
			WreckField.WRECK_CENTER + Vector3(28.0, 7.5, -34.0),
			WreckField.WRECK_CENTER + Vector3(-2.0, 2.2, 0.0),
			226.0, true)

		# BEAT 2: Living Drydock (0:06) — Amber/violet dusk, blue weld sparks + boiler steam + crane + moored planes
		await capture("g3-02-beat2-living-drydock",
			FirstLightBay.CENTER + Vector3(-22.0, 6.2, 48.0),
			FirstLightBay.CENTER + Vector3(-8.0, 2.6, 64.0),
			228.5, false)

		# BEAT 3: Aviator Tavern (0:10) — Warm string-lantern festoons, glowing Slipway Tavern veranda, Wharf dory & crew
		await capture("g3-03-beat3-aviator-tavern",
			FirstLightBay.CENTER + Vector3(-16.0, 5.2, 52.0),
			FirstLightBay.CENTER + Vector3(2.0, 2.8, 70.0),
			230.0, false)

		# BEAT 4: Sky Scale & Dirigible Arrival (0:14) — Colossal illuminated dirigible + mooring lines silhouetted above tavern & cliff bay!
		var zep_p: Vector3 = scene.bay_ambience.dirigible_pos
		await capture("g3-04-beat4-dirigible-sky-scale",
			FirstLightBay.CENTER + Vector3(4.0, 4.8, 86.0),
			Vector3(zep_p.x * 0.65 + FirstLightBay.CENTER.x * 0.35, 36.0, zep_p.z),
			229.0, false)

	print("PASS: g3_bay_showcase_test (weld_arcs=%d, steam=%d, festoons=%d, dirigible=true, low=%s)" % [
		scene.bay_ambience.weld_arcs.size(),
		scene.bay_ambience.steam_plumes.size(),
		scene.bay_ambience.lantern_festoons.size(),
		str(is_low),
	]) if failures == 0 else push_error("g3_bay_showcase_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
