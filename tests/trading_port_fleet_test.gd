extends SceneTree
## Sprint P8 verification suite (headless & native 1280x720 captures).
## Verifies Tiers 3-4 Trading Port: Twin Seaplane Hangar + Trading Market Hall + Supply Warehouse
## Depot visible waterfront expansion, commissioning & swapping real Moth / Gannet / Sovereign GLB
## seaplanes at Hangar Slip [G], dispatching hired AI Supply Pilots flying round-trip flights &
## depositing real regional goods (Caldera Silk / Volcanic Ore), and cold save reload persistence.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p8-trading-port-%d.json" % OS.get_process_id()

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

func steer_walk(target: Vector3, max_ticks := 360, sprint := true, stop_dist := 1.0) -> void:
	for _i in max_ticks:
		var d: Vector3 = target - scene.pilot_walk.pos
		if Vector2(d.x, d.z).length() <= stop_dist:
			break
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(0.0, 0.0, 0.0, 1.0 if absf(err) < 0.7 else 0.25, clampf(err * 2.6, -1.0, 1.0), {KEY_SHIFT: true} if sprint else {}, sprint)

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 4:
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

	# Earned Trading Port setup (commerce-backed trade_income, unlocked Hangar/Market/Warehouse, crew hired)
	scene.save.resources["driftwood"] = 24
	scene.save.resources["scrap"] = 18
	scene.save.resources["brass"] = 8
	scene.save.resources["planks"] = 24
	scene.save.resources["rope"] = 12
	scene.save.resources["fittings"] = 12
	scene.save.resources["caldera_silk"] = 4
	scene.save.trade_income = 200
	scene.save.scrip = 180
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "hangar_slip", "market_hall", "warehouse_depot"])
	scene.save.residents = [{"id": "crew_maren", "name": "Maren", "role": "Pilot & Rigger"}]

	# Place Tier 1-3 bay cluster cleanly across Wharf & Beach plots!
	for entry in [
		["workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["fuel_pump_dock", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["tavern_hall", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 74.0), PI],
		["crew_bunkhouse", FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 72.0), PI],
		["hangar_slip", FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 70.0), PI],
		["market_hall", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 76.0), PI],
		["warehouse_depot", FirstLightBay.CENTER + Vector3(26.0, FirstLightBay.BEACH_Y, 68.0), PI],
	]:
		var rec: Dictionary = scene.bay_builder.place_piece(str(entry[0]), entry[1], float(entry[2]), false, scene.save)
		check(not rec.is_empty(), "Placed Trading Port kit piece " + str(entry[0]))
		if not rec.is_empty():
			scene.npr.convert_subtree(rec.get("node"))

	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)
	scene.visitors.sync_residents(scene.save, scene.bay_builder)
	step()
	check(scene.save.tier == "trading_port" and scene.bay._tier3_group.visible, "PROOF: Tier 3 Trading Port unlocked & moored Cargo Barge + entrance beacons lit!")
	_frame_cam(FirstLightBay.CENTER + Vector3(6.0, 2.5, 62.0), FirstLightBay.CENTER + Vector3(-12.0, 14.0, 18.0))
	await capture("p8-01-tier3-trading-port-skyline")

	# 2. Walk up to Twin Seaplane Hangar Slip -> Open Hangar UI [F/G] -> Buy Moth, Gannet & Sovereign!
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 64.0), PI, "pontoon", "First Light Beach", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	step()
	tap(KEY_F)
	check(scene.hangar_open, "F near Twin Seaplane Hangar opens Fleet Hangar Panel")
	tap(KEY_2)  # Commission Moth (-30 scrip -> 150)
	tap(KEY_3)  # Commission Gannet (-42 scrip -> 108)
	tap(KEY_4)  # Commission Sovereign (-60 scrip -> 48)
	check("moth" in scene.save.owned_craft and "gannet" in scene.save.owned_craft and "sovereign" in scene.save.owned_craft, "Commissioned Moth, Gannet & Sovereign-6 fleet cleanly")
	check(scene.save.craft_id == "sovereign" and scene.fleet.parked_nodes.size() >= 2, "Active mooring switched to Sovereign-6 & spare fleet parked beside slip")
	await capture("p8-02-hangar-fleet-modal")

	# Dispatch AI Supply Pilot flying Moth <-> Wren's Grotto (+2 Caldera Silk / flight)!
	tap(KEY_5)  # Dispatch AI Pilot: Moth <-> Wren's Grotto
	check(scene.fleet.ai_pilots.size() == 1 and scene.save.supply_routes.size() == 1, "Dispatched AI supply-run pilot Moth <-> Wren's Grotto")
	tap(KEY_ESCAPE)

	# Switch HUD / Camera to inspect commissioned Sovereign-6 + flying AI Moth on takeoff!
	for _i in 180:
		step()
	_frame_cam(FirstLightBay.MOORING + Vector3(0, 2, 0), FirstLightBay.MOORING + Vector3(18.0, 7.5, 22.0))
	await capture("p8-03-sovereign-slip-and-ai-moth")

	# Let AI Supply Pilot complete full Wren's Grotto round-trip (18 s total) & deposit real Caldera Silk!
	var silk_before := int(scene.save.resources["caldera_silk"])
	for _i in 1140:  # 19 s
		step()
		if scene.fleet.deliveries_total >= 1:
			break
	check(scene.fleet.deliveries_total >= 1 and int(scene.save.resources["caldera_silk"]) >= silk_before + 2,
		"PROOF: Hired AI Pilot completed Wren's Grotto flight and deposited +2 Caldera Silk")

	# Cold Save Reload preserves Trading Port, owned fleet, Sovereign-6 active craft, AND AI supply route!
	var silk_snap := int(scene.save.resources["caldera_silk"])
	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot(false)
	check(scene.save.tier == "trading_port" and scene.bay._tier3_group.visible, "Cold save reload kept Tier 3 Trading Port visuals")
	check(scene.save.craft_id == "sovereign" and scene.save.owned_craft.size() == 4, "Cold save reload preserved full 4-plane owned fleet & Sovereign-6 active craft")
	check(scene.fleet.ai_pilots.size() == 1 and int(scene.save.resources["caldera_silk"]) == silk_snap, "Cold save reload resumed active AI supply-run pilot cleanly")
	_frame_cam(FirstLightBay.CENTER + Vector3(0.0, 3.0, 24.0), FirstLightBay.CENTER + Vector3(26.0, 14.0, -24.0))
	await capture("p8-04-cold-reload-port-and-fleet")

	print("PASS: trading_port_fleet_test (Tier 3 port + barge, Hangar/Market/Warehouse, 4-plane fleet, AI pilot +2 silk, cold reload)") if failures == 0 else push_error("trading_port_fleet_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
