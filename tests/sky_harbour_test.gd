extends SceneTree
## Sprint P10 verification suite (headless & native 1280x720 captures).
## Verifies #21 Airship Mooring Mast, Tier 5 Sky Harbour promotion & beacons, calling/mooring
## colossal 310 m CSS Sovereign Dawn to First Light Mast, Sky-Foundry & High-Alt Cordage bulk refits,
## Bulk Archipelago Charter (+65 scrip trade-backed settlement), boarding/disembarking moored carrier
## flight deck via Mast lift, cast-off patrol resume, and cold reload persistence.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://p10-sky-harbour-%d.json" % OS.get_process_id()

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

func _move_foot_to(pos: Vector3, floor_y: float, yaw := 0.0) -> void:
	scene.mode = "foot"
	scene.pilot_walk.travel_state = "ground"
	scene.pilot_walk.active = true
	scene.pilot_walk.visible = true
	scene.pilot_walk.grounded = true
	scene.pilot_walk.surface_kind = "pontoon"
	scene.pilot_walk.pos = pos
	scene.pilot_walk.floor_y = floor_y
	scene.pilot_walk.yaw = yaw
	scene.pilot_walk.position = pos
	step()

func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captures="):
			capture_dir = a.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	await boot(true)
	scene.clock = 640.0  # Rich sunset golden dusk lighting

	# 1) Seed Trading Port prerequisites + Kiln-unlocked Airship Mast charter + regional ore/silk stock
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "hangar_slip", "market_hall", "warehouse_depot", "outpost_beacon", "airship_mast"])
	scene.save.resources["driftwood"] = 24
	scene.save.resources["scrap"] = 18
	scene.save.resources["planks"] = 24
	scene.save.resources["rope"] = 14
	scene.save.resources["brass"] = 14
	scene.save.resources["fittings"] = 14
	scene.save.resources["caldera_silk"] = 8
	scene.save.resources["volcanic_ore"] = 8
	scene.save.trade_income = 80
	scene.save.receipts_compacted_gross = 80
	scene.save.scrip = 80
	scene.save.residents.assign([{"id": "crew_bran", "name": "Stoker Bran", "role": "Boiler Engineer"}])

	check(not scene.bay_builder.place_piece("workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save).is_empty(), "Placed Workbench")
	check(not scene.bay_builder.place_piece("fuel_pump_dock", FirstLightBay.CENTER + Vector3(-6.0, FirstLightBay.DECK_Y, 12.0), 0.0, false, scene.save).is_empty(), "Placed Fuel Dock")
	check(not scene.bay_builder.place_piece("tavern_hall", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save).is_empty(), "Placed Tavern Hall")
	check(not scene.bay_builder.place_piece("hangar_slip", FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 58.0), 0.0, false, scene.save).is_empty(), "Placed Hangar Slip")
	check(not scene.bay_builder.place_piece("market_hall", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 44.0), 0.0, false, scene.save).is_empty(), "Placed Market Hall")
	check(not scene.bay_builder.place_piece("warehouse_depot", FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 60.0), 0.0, false, scene.save).is_empty(), "Placed Warehouse Depot")
	step()
	check(scene.save.tier == "trading_port", "Bay promoted to Tier 3 Trading Port before Sky Mast")

	# 2) Build #21 Airship Mooring Mast on North Wharf T-Head -> Tier 5 Sky Harbour!
	var mast_wpos := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 5.5)
	_move_foot_to(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 10.5), FirstLightBay.DECK_Y, 0.0)
	tap(KEY_B)
	tap(KEY_TAB)  # Page 2
	tap(KEY_TAB)  # Page 3 -> [1] Sky Mast
	tap(KEY_1)
	check(scene.build_idx == 20, "Build Page 3 Slot [1] selected #21 Airship Mooring Mast")
	tap(KEY_B)  # Place deterministically at clean wharf head socket below
	check(not scene.bay_builder.place_piece("airship_mast", mast_wpos, 0.0, false, scene.save).is_empty(), "Built #21 Airship Mooring Mast on Wharf Head")
	step()
	check(scene.save.tier == "sky_harbour", "Bay promoted to Tier 5 sky_harbour!")
	check(BayVisitors.tier_label(scene.save.tier) == "Tier 5 · Sky Harbour", "HUD label reads Tier 5 · Sky Harbour")
	var t4_group: Node3D = scene.bay.get_node_or_null("Tier5SkyHarbour")
	check(t4_group != null and t4_group.visible, "Tier 5 Sky Harbour channel beacons & pennants visible")

	# 3) Walk near Mast, press [F] to open SkyHarbourPanel & inspect modal
	_move_foot_to(mast_wpos + Vector3(0.0, 0.0, 4.5), FirstLightBay.DECK_Y, 0.0)
	tap(KEY_F)
	check(scene.sky_harbour_open, "[F] at Airship Mast opened SkyHarbourPanel")
	_frame_cam(mast_wpos + Vector3(0.0, 12.0, 0.0), mast_wpos + Vector3(-24.0, 16.0, 28.0))
	await capture("p10-01-mast-and-sky-harbour-panel")

	# 4) Press [1] to hail & dock 310 m CSS Sovereign Dawn!
	tap(KEY_1)
	check(scene.sky_harbour.dock_state == "approaching", "Carrier entered approaching state cleanly")
	tap(KEY_K)  # close modal to watch arrival cleanly
	for _i in 240:  # 4.0 s arrival
		step()
	check(scene.sky_harbour.dock_state == "docked", "CSS Sovereign Dawn moored cleanly to First Light Mast")
	check(scene.carrier.pos.distance_to(scene.sky_harbour.target_dock_pos(scene.bay_builder)) <= 0.6, "Carrier aligned accurately at mast dock pos")
	var bridge: Node3D = scene.sky_harbour.get_node_or_null("SkyMastDockBridge")
	check(bridge != null and bridge.visible, "Glowing Mooring Gangway & Hawser connecting Mast -> Carrier Flight Deck")
	_frame_cam(mast_wpos + Vector3(0.0, 42.0, -56.0), mast_wpos + Vector3(76.0, 74.0, 62.0))
	await capture("p10-02-moored-sovereign-dawn-bay")

	# 5) Test Onboard Sky-Workshop -> Physical Mast Lift -> Ground Pad & Named Funded Bulk Buyer (+65 scrip!)
	var fit0 := int(scene.save.resources["fittings"])
	var sp0 := int(scene.save.cable_spools)
	var sc0 := int(scene.save.scrip)
	var inc0 := int(scene.save.trade_income)
	tap(KEY_K)
	tap(KEY_2)  # Start Sky-Foundry Refit (2 Ore + 1 Scrap -> 4 Fittings + 3 Planks via Mast Lift -> Ground Pad)
	tap(KEY_4)  # Start Named Funded Bulk Buyer Contract (Factor Ilyana · 1 Silk + 1 Ore -> +65 scrip, 1 Fuel Drum fee)
	check(scene.sky_harbour.charter_active, "Named Bulk Buyer contract launched cleanly")
	tap(KEY_K)
	# Step 4.5s for Sky-Foundry forge + first 2 crates to descend 48 m Mast Lift onto Ground Transfer Pad, then run High-Alt Cordage!
	for _i in 270:
		step()
	tap(KEY_K)
	tap(KEY_3)  # Start High-Alt Cordage (2 Silk -> +4 Spools + 2 Rope via Lift)
	tap(KEY_K)
	for _i in 420:  # Finish cordage + Bulk Buyer loading -> transit -> handoff (+65 scrip)
		step()
	# Collect crates off Mast Ground Transfer Pad until fittings settle into yard!
	for _cp in 10:
		var cr: Dictionary = scene.sky_harbour.collect_pad_crate(scene.save)
		if not bool(cr.get("ok", false)):
			for _wait_l in 90:
				step()
			scene.sky_harbour.collect_pad_crate(scene.save)
	check(int(scene.save.resources["fittings"]) >= fit0 + 4, "Sky-Foundry physical lift delivered +4 Fittings to yard (%d -> %d)" % [fit0, int(scene.save.resources["fittings"])])
	check(int(scene.save.cable_spools) == sp0 + 4, "High-Alt Cordage spun +4 Cable Spools")
	check(int(scene.save.scrip) == sc0 + 65, "Named Bulk Buyer paid +65 scrip (got %d vs %d)" % [int(scene.save.scrip), sc0 + 65])
	check(int(scene.save.trade_income) == inc0 + 65 and scene.save.scrip <= scene.save.trade_income, "Bulk Buyer payout backed by trade_income invariant")
	# Drain any remaining lift/pad crates cleanly before cast-off safety check
	for _dr in 12:
		for _w2 in 90:
			step()
		scene.sky_harbour.collect_pad_crate(scene.save)

	# 6) Step up Mast lift onto moored CSS Sovereign Dawn Dorsal Flight Deck!
	tap(KEY_K)
	tap(KEY_5)  # board_carrier
	check(not scene.sky_harbour_open, "Boarding closes SkyHarbourPanel automatically")
	check(scene.pilot_walk.surface_kind == "carrier", "Aviator standing directly aboard moored carrier deck")
	check(scene.pilot_walk.pos.y > 22.0, "Moored carrier flight deck elevation verified (%.1f m)" % scene.pilot_walk.pos.y)
	_frame_cam(scene.pilot_walk.pos + Vector3(0.0, 2.0, 12.0), scene.pilot_walk.pos + Vector3(12.0, 8.5, -24.0))
	await capture("p10-03-aboard-moored-carrier-deck")

	# 7) Disembark back down lift -> Cast off patrol -> Re-dock & Cold Save Reload!
	tap(KEY_K)
	tap(KEY_5)  # Ride lift down to wharf
	check(scene.pilot_walk.surface_kind == "pontoon", "Disembarked Mast lift back onto First Light Wharf")
	tap(KEY_K)
	tap(KEY_1)  # Cast off
	check(scene.sky_harbour.dock_state == "patrol" and not scene.carrier.external_control, "Carrier resumed autopilot sky patrol on cast-off")
	tap(KEY_1)  # Re-dock for cold reload check
	tap(KEY_K)  # close modal so simulation ticks carrier approach
	for _i in 240:
		step()
	check(scene.sky_harbour.dock_state == "docked" and scene.save.sky_harbour_docked, "Save records sky_harbour_docked = true")
	scene._save_now()
	scene.queue_free()
	await process_frame

	await boot(false)
	check(scene.load_status == "ok", "Cold Tier-5 save reloaded cleanly")
	check(scene.save.tier == "sky_harbour", "Cold reload preserved Tier 5 sky_harbour")
	check(scene.sky_harbour.dock_state == "docked" and scene.carrier.external_control, "Cold reload restored CSS Sovereign Dawn moored to First Light Mast")
	_frame_cam(mast_wpos + Vector3(0.0, 42.0, -48.0), mast_wpos + Vector3(-74.0, 68.0, 52.0))
	await capture("p10-04-cold-reload-tier5-harbour")
	scene.queue_free()

	if failures == 0:
		print("PASS: sky_harbour_test (Tier 5 Sky Harbour, #21 Mooring Mast, 310m Sovereign Dawn moored & boarded, bulk refit +65 scrip charter, cold reload)")
		quit(0)
	else:
		push_error("FAIL: sky_harbour_test had %d failures" % failures)
		quit(1)
