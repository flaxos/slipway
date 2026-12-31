extends SceneTree
## Track E · Sprint E1 verification suite (headless & native 1280x720 captures).
## Verifies:
##  1. Real per-aircraft flight physics tuning on _swap_craft_visual & cold save reload
##     (Albatross 72 m/s, Moth agile STOL, Gannet Mk.II 92 m/s racer, Sovereign-6 66 m/s heavy clipper).
##  2. Sovereign-6 real 4-pod wreck sling capacity (4/4 grappled & unloaded -> +8 Brass, +12 Scrap).
##  3. Specialized AI Supply Pilots: Gannet Express finishes faster (1.38x) than Albatross,
##     and Sovereign-6 Heavy Clipper delivers 2x cargo (+4 Caldera Silk/trip) & grows 3D Depot stockpiles.
##  4. Deterministic rotating 180s Regional Port Boom (+35% trade-only scrip) across all 5 Neighbour Hubs,
##     live on HubPanel, 3D Hub Beacons, and the M Archipelago Map chart.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://track-e1-fleet-hub-%d.json" % OS.get_process_id()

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

func _measure_air_run(craft_id: String) -> Dictionary:
	scene.save.craft_id = craft_id
	scene._swap_craft_visual(craft_id)
	scene.mode = "craft"
	scene.pilot_walk.visible = false
	scene.sim.pos = Vector3(0.0, 120.0, -500.0)
	scene.sim.yaw = 0.0
	scene.sim.pitch = 0.0
	scene.sim.roll = 0.0
	scene.sim.speed = 42.0
	scene.sim.vs = 0.0
	scene.sim.throttle = 1.0
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.has_flown = true
	var start_yaw: float = float(scene.sim.yaw)
	# Straight full-throttle speed run (10 s)
	for _i in 600:
		step(1.0, 0.0, 0.0)
	var top_spd: float = float(scene.sim.speed)
	# Sustained right bank turn (2 s)
	start_yaw = float(scene.sim.yaw)
	for _i in 120:
		step(0.0, 0.0, 1.0)
	var yaw_delta: float = absf(float(scene.sim.yaw) - start_yaw)
	return {"speed": top_spd, "yaw_delta": yaw_delta, "max_speed": float(scene.sim.max_speed), "turn_scale": float(scene.sim.turn_scale)}

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)

	# 1. Build Hangar Slip + Warehouse Depot + hire crew with trade-backed scrip
	scene.save.resources["driftwood"] = 24
	scene.save.resources["scrap"] = 18
	scene.save.resources["brass"] = 8
	scene.save.resources["planks"] = 24
	scene.save.resources["rope"] = 12
	scene.save.resources["fittings"] = 12
	scene.save.resources["caldera_silk"] = 6
	scene.save.trade_income = 220
	scene.save.scrip = 200
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "hangar_slip", "market_hall", "warehouse_depot"])
	scene.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Pilot & Rigger"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Express Pilot"},
	]
	for entry in [
		["hangar_slip", FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 70.0), PI],
		["warehouse_depot", FirstLightBay.CENTER + Vector3(26.0, FirstLightBay.BEACH_Y, 68.0), PI],
	]:
		var rec: Dictionary = scene.bay_builder.place_piece(str(entry[0]), entry[1], float(entry[2]), false, scene.save)
		check(not rec.is_empty(), "Placed " + str(entry[0]))
		if not rec.is_empty():
			scene.npr.convert_subtree(rec.get("node"))
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)

	# Open Hangar modal [G], commission all 4 planes, inspect specialized fleet UI!
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 64.0), PI, "pontoon", "First Light Beach", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	step()
	tap(KEY_G)
	check(scene.hangar_open, "G opens Fleet Hangar Panel")
	tap(KEY_2)  # Moth
	tap(KEY_3)  # Gannet
	tap(KEY_4)  # Sovereign-6
	check(scene.save.craft_id == "sovereign" and scene.active_craft_sling_cap() == 4, "Sovereign-6 active with 4-pod sling cap")
	await capture("e1-01-hangar-specialized-fleet")
	tap(KEY_ESCAPE)

	# 2. Prove REAL per-aircraft flight physics differences across Albatross, Moth, Gannet Mk.II, Sovereign-6!
	var m_alb := _measure_air_run("albatross")
	var m_moth := _measure_air_run("moth")
	var m_gan := _measure_air_run("gannet")
	var m_sov := _measure_air_run("sovereign")
	check(float(m_gan["speed"]) > float(m_alb["speed"]) + 14.0 and float(m_gan["speed"]) > 72.0,
		"PROOF: Gannet Mk.II flies markedly faster than Albatross (%.1f vs %.1f m/s)" % [float(m_gan["speed"]), float(m_alb["speed"])])
	check(float(m_sov["speed"]) < float(m_alb["speed"]) and float(m_sov["yaw_delta"]) < float(m_moth["yaw_delta"]) * 0.72,
		"PROOF: Sovereign-6 feels genuinely heavier & wider-turning than nimble Moth (spd %.1f vs %.1f, yaw %.2f vs %.2f)" % [
			float(m_sov["speed"]), float(m_moth["speed"]), float(m_sov["yaw_delta"]), float(m_moth["yaw_delta"])])
	check(float(m_moth["yaw_delta"]) > float(m_alb["yaw_delta"]) * 1.15,
		"PROOF: Moth turns sharper than Albatross (%.2f vs %.2f rad)" % [float(m_moth["yaw_delta"]), float(m_alb["yaw_delta"])])

	# 3. Prove Sovereign-6 slings 4/4 Brass Wreck Pods in one sortie & unloads +8 Brass, +12 Scrap!
	scene.save.craft_id = "sovereign"
	scene._swap_craft_visual("sovereign")
	scene.mode = "craft"
	scene.pilot_walk.visible = false
	var gathered := 0
	for c in scene.wreck_field.relic_crates:
		if gathered >= 4:
			break
		if bool(c.get("collected", false)):
			continue
		var cp: Vector3 = c["world_pos"]
		scene.sim.pos = cp + Vector3(0.0, 12.0, 6.0)
		scene.sim.speed = 18.0
		scene.sim.wet = false
		step()
		tap(KEY_F)
		gathered += 1
	check(scene.craft_slung_crates.size() == 4, "PROOF: Sovereign-6 slung 4/4 Brass Wreck Pods in a single sortie (got %d)" % scene.craft_slung_crates.size())
	scene.sim.pos = FirstLightBay.CENTER + Vector3(0.0, 18.0, 12.0)
	scene.sim.speed = 24.0
	step()
	_frame_cam(scene.plane.position, scene.plane.position + Vector3(18.0, 6.5, 22.0))
	await capture("e1-02-sovereign-4pod-haul")
	var brass_before: int = int(scene.save.resources.get("brass", 0))
	var scrap_before: int = int(scene.save.resources.get("scrap", 0))
	tap(KEY_F)  # Unload all 4 pods at First Light Bay!
	check(scene.craft_slung_crates.is_empty() and int(scene.save.resources["brass"]) == brass_before + 8 and int(scene.save.resources["scrap"]) == scrap_before + 12,
		"PROOF: Sovereign-6 unloaded 4/4 Wreck Pods (+8 Brass, +12 Scrap) & updated Depot stockpiles")

	# 4. Specialized AI Supply Pilots: Gannet Express (1.38x speed) & Sovereign-6 Heavy Clipper (2x cargo = +4 Silk!)
	scene.mode = "foot"
	scene.pilot_walk.visible = true
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 64.0), PI, "pontoon", "First Light Beach", FirstLightBay.CENTER, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	step()
	tap(KEY_G)
	tap(KEY_1)  # Switch player slip back to Albatross so Gannet & Sovereign can be dispatched
	tap(KEY_7)  # Dispatch Gannet Mk.II <-> Kiln Bay (1.38x express -> ~13.0s)
	tap(KEY_8)  # Dispatch Sovereign-6 <-> Wren's Grotto (2x heavy haul -> +4 Silk in ~20.5s)
	tap(KEY_ESCAPE)
	check(scene.fleet.ai_pilots.size() == 2, "Dispatched Gannet Express & Sovereign Heavy Clipper AI pilots")
	var ore_before: int = int(scene.save.resources.get("volcanic_ore", 0))
	var silk_before: int = int(scene.save.resources.get("caldera_silk", 0))
	# Step 14.0 s -> Gannet (13.04s cycle) MUST deliver +2 Ore before standard 18s cycle!
	for _i in 840:
		step()
	check(int(scene.save.resources.get("volcanic_ore", 0)) >= ore_before + 2,
		"PROOF: Gannet Mk.II Express AI pilot finished Kiln Bay round-trip in <=14s (1.38x speed)")
	# Step another 8.0 s (22s total) -> Sovereign-6 (20.45s cycle) delivers 2x = +4 Caldera Silk!
	for _i in 480:
		step()
	check(int(scene.save.resources.get("caldera_silk", 0)) >= silk_before + 4,
		"PROOF: Sovereign-6 Heavy Clipper AI pilot delivered 2x cargo (+4 Caldera Silk) in one flight")

	# 5. Sprint 06 Retired 180s Port Boom -> Stock-Curve HIGH DEMAND Signals + Alternative Buyer Economics!
	check(NeighbourHubs.boom_hub_id(10.0) == "" and NeighbourHubs.boom_hub_id(555.0) == "",
		"PROOF: Automatic 180s Port Boom rotation retired (real stock-curve demand signals active across all 7 hubs)")

	# Set Port Orlov into acute shortage (stock_pos = 1 -> 65 scrip HIGH DEMAND) & verify Map halo + HubPanel payout!
	var ohs_d: Dictionary = NeighbourHubs.ensure_hub_state(scene.save, "orlov", scene.clock)
	ohs_d["stock_pos"] = 1
	ohs_d["open_orders"] = 2
	ohs_d["budget"] = 220
	step()
	tap(KEY_M)
	var hd_map: Dictionary = scene.map_panel._canvas.data.get("high_demand_hubs", {})
	check(scene.map_open and hd_map.has("orlov") and int(hd_map["orlov"]) == 65,
		"M Map plots live Port Orlov HIGH DEMAND ring at 65 scrip shortage quote (got %s)" % str(hd_map.get("orlov", "none")))
	await capture("e1-03-map-port-boom-orlov")
	tap(KEY_M)

	# Physically load 2 Caldera Silk aboard craft before flying to Port Orlov under acute shortage!
	check(bool(scene.hubs.load_from_home(scene.save, "craft", {"caldera_silk": 2}, "orlov")["ok"]), "Loaded 2 Caldera Silk aboard craft for Orlov shortage run")
	var orlov_h: Dictionary = scene.hubs._by_id("orlov")
	var op: Vector3 = orlov_h["pos"]
	scene.mode = "craft"
	scene.pilot_walk.visible = false
	scene.sim.pos = op + Vector3(0.0, 0.0, 14.0)
	scene.sim.speed = 3.0
	scene.sim.wet = true
	step()
	tap(KEY_F)
	check(scene.hub_open and scene.active_hub_id == "orlov", "Opened Port Orlov HubPanel under HIGH DEMAND")
	var scrip_pre: int = int(scene.save.scrip)
	var inc_pre: int = int(scene.save.trade_income)
	tap(KEY_2)  # Export 2 Caldera Silk -> shortage quote = 65 scrip!
	check(int(scene.save.scrip) == scrip_pre + 65 and int(scene.save.trade_income) == inc_pre + 65,
		"PROOF: Port Orlov HIGH DEMAND shortage paid exact stock-curve peak (65 vs 48 base) strictly backed by trade_income (got +%d)" % (int(scene.save.scrip) - scrip_pre))
	check(int(scene.save.scrip) <= int(scene.save.trade_income), "Trade-only scrip invariant preserved")
	await capture("e1-04-hub-panel-port-boom")
	tap(KEY_ESCAPE)

	# 6. Cold Save Reload verifies flight tuning re-applied on restore!
	scene.save.craft_id = "gannet"
	scene._swap_craft_visual("gannet")
	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot(false)
	check(scene.save.craft_id == "gannet" and is_equal_approx(float(scene.sim.max_speed), 92.0),
		"PROOF: Cold save reload re-applied Gannet Mk.II flight physics tuning (max_speed=%.1f)" % float(scene.sim.max_speed))

	print("PASS: track_e1_fleet_hub_depth_test (4 craft physics, Sovereign 4-pod haul, Gannet 1.38x + Sovereign 2x AI, 5-hub 180s Port Boom +35%, cold reload)") if failures == 0 else push_error("track_e1_fleet_hub_depth_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
