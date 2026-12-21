extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Workshop = preload("res://game/workshop.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const Region = Career.Region
const Service = Career.Service
const Tether = Career.Lanterns
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://chart-dispatch-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func press_once(code: int) -> void:
	tick(0.0, 0.0, 0.0, {code: true})
	tick(0.0, 0.0, 0.0, {})

func capture(id: String, cam_pos := Vector3.ZERO, cam_look := Vector3.ZERO) -> void:
	if capture_dir.is_empty():
		return
	if cam_pos != Vector3.ZERO:
		scene.cam.position = cam_pos
		scene.cam.look_at(cam_look)
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func seed_full_hub(c: Career) -> void:
	c.leg = Career.Leg.COMPLETE
	c.lift_working = true
	c.lanterns.custody = Tether.Custody.DELIVERED
	c.service = Service.new()
	c.service.accept(Service.Route.LEE)
	c.service.bring_home()
	c.passage.owned = true
	c.passage.caught_underway = true
	c.passage.delivered_to_wren = true
	c.passage.berth = Career.Passage.WREN
	c.passage.pos = Career.Passage.WREN_POS
	c.passage.yaw = Career.Passage.WREN_YAW
	c.escort.accept(Career.Escort.Route.LEE)
	c.escort.traveled = c.escort.route_length()
	c.escort.truce_seen = true
	c.escort.stage = Career.Escort.Stage.SAFE_RETURN
	c.escort.debrief()
	c.survey.home_watch = Career.Survey.Crew.IONA
	c.clock = 186.0
	c.kiln.start()
	c.kiln.deliver(150.0)
	c.scrip = 850

func test_save_migration_and_validation() -> void:
	var c := Career.new()
	seed_full_hub(c)
	var pre_e1: Dictionary = c.record()
	pre_e1.erase("fleet_dispatch")
	var restored := Career.new()
	check(restored.restore(pre_e1) and restored.fleet.owned_bases.is_empty() and not restored.fleet.active(),
		"Pre-E1 v2 save restores cleanly without fleet_dispatch block")

	# Reject overspent base upgrades
	var bad_spend := c.record()
	bad_spend["fleet_dispatch"]["spent_base"] = 5000
	check(not Career.new().restore(bad_spend), "Rejects save where base + workshop spend exceeds gross income")

	# Reject dispatch for active player craft (craft duplication!)
	var bad_craft := c.record()
	bad_craft["fleet_dispatch"]["active_route"] = "lampwick_mail"
	bad_craft["fleet_dispatch"]["craft_id"] = Service.ALBATROSS  # player is piloting Albatross!
	bad_craft["fleet_dispatch"]["origin_berth"] = Service.HANGAR
	bad_craft["fleet_dispatch"]["departed"] = 180.0
	bad_craft["fleet_dispatch"]["duration"] = 65.0
	bad_craft["fleet_dispatch"]["pending_pay"] = 50
	check(not Career.new().restore(bad_craft), "Rejects dispatch attempting to duplicate active player craft")

	# Reject unknown base upgrade ID
	var bad_base := c.record()
	bad_base["fleet_dispatch"]["owned_bases"] = ["orbital_laser"]
	check(not Career.new().restore(bad_base), "Rejects unknown Wren's base upgrade ID")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_save_migration_and_validation()

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame

	seed_full_hub(scene.career)
	scene.sim = Flight.new()
	scene.sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
	scene.sim.yaw = -0.68
	for _i in 12:
		tick()

	# 1. Open Interactive Archipelago Chart Table via M, verify layout & click-to-pin
	press_once(KEY_M)
	check(scene.board_mode == "chart" and scene.chart_view.visible and not scene.board_view.visible,
		"M opens Archipelago Chart Table cleanly in plane mode")
	scene.chart_view.pin_requested.emit("kiln_bay")
	tick()
	check(scene.chart_pin_id == "kiln_bay" and scene.chart_pin_name == "Kiln Bay",
		"Clicking port on Chart Table pins custom compass bearing")
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		var cr: Rect2 = scene.chart_view.get_global_rect()
		var comp_r: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var foot_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		var inst_r: Rect2 = scene.cockpit_hud.instruments_panel.get_global_rect()
		check(cr.position.y >= comp_r.end.y + 4.0 and cr.end.y <= foot_r.position.y + 2.0,
			"Chart Table clears top compass & bottom controls (y %.0f..%.0f)" % [cr.position.y, cr.end.y])
		check(foot_r.end.x < inst_r.position.x - 10.0,
			"Controls footer with M Chart still clears instruments (%.0f < %.0f)" % [foot_r.end.x, inst_r.position.x])
	await capture("chart-table-open")

	# Clear pin with KEY_0, re-pin Bellwater, close chart, verify arrival auto-clears pin
	press_once(KEY_0)
	check(scene.chart_pin_id.is_empty(), "KEY_0 clears active chart pin")
	scene.chart_view.pin_requested.emit("bellwater")
	press_once(KEY_M)
	check(scene.board_mode.is_empty() and not scene.chart_view.visible, "M closes Chart Table")
	check(scene.cockpit_hud.compass_target.text.contains("Bellwater"),
		"Compass tape guides toward custom chart pin (%s)" % scene.cockpit_hud.compass_target.text)
	var old_pos: Vector3 = scene.sim.pos
	scene.sim.pos = Region.BELLWATER + Vector3(0, 0, 30.0)
	tick()
	check(scene.chart_pin_id.is_empty() and scene.flash_text.contains("Arrived at Bellwater"),
		"Arriving within 48m auto-clears custom chart pin")
	scene.sim.pos = old_pos
	tick()

	# 2. Wren's Grotto Base Upgrades & Optical Horizon Gyro-Sphere (Tab -> 9)
	press_once(KEY_TAB)
	check(scene.board_mode == "workshop", "Tab opens Workshop")
	press_once(KEY_9)
	check(scene.board_mode == "base", "KEY_9 switches to Wren's Base Upgrades & Gyro panel")
	await process_frame
	await process_frame
	await capture("wrens-base-board")

	# 2a. Build Geothermal Boiler Tap (140 scrip) -> 3D rig visible & auto-pressurizes steam at Wren's
	var bal0: int = scene.career.balance()
	press_once(KEY_1)
	check(scene.career.fleet.has_base(FleetDispatch.GEOTHERMAL) and scene.career.balance() == bal0 - 140,
		"Built Geothermal Boiler Tap (-140 scrip)")
	check(scene.grotto_buildings.geothermal_rig.visible, "Geothermal copper riser & steam tap appear in 3D on Wren's")
	scene.sim.steam = 0.25
	tick()
	check(is_equal_approx(scene.sim.steam, 1.0), "Geothermal Boiler Tap auto-pressurizes steam to 100% afloat at Wren's")

	# 2b. Build Submerged Marine Railway (165 scrip) -> 3D rails visible, 50% repair discount, free +15% berth touch-up
	var bal1: int = scene.career.balance()
	press_once(KEY_2)
	check(scene.career.fleet.has_base(FleetDispatch.RAILWAY) and scene.career.balance() == bal1 - 165,
		"Built Submerged Marine Railway (-165 scrip)")
	check(scene.grotto_buildings.railway_rig.visible, "Marine Railway slipway rails & floodlights appear in 3D at Wren's")
	scene.career.workshop.hull = 0.60
	var full_c: int = scene.career.workshop.repair_cost(false)
	var disc_c: int = scene.career.workshop.repair_cost(true)
	check(disc_c * 2 == full_c, "Marine Railway halves hull repair cost (%d vs %d)" % [disc_c, full_c])
	scene.berth_at_staff_slip()
	check(is_equal_approx(scene.career.workshop.hull, 0.75),
		"Marine Railway applies +15%% free hull touch-up on berthing at Wren's (%.2f)" % scene.career.workshop.hull)
	scene.career.workshop.hull = 1.0
	scene.sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
	scene.sim.yaw = -0.68
	press_once(KEY_TAB)
	press_once(KEY_9)

	# 2c. Build Seismic & Barometric Array (190 scrip) -> 3D rotating crown visible & +25% Nell payout
	var kiln_pay_before: int = scene.career.fleet.route_payout("kiln_freight")
	var bal2: int = scene.career.balance()
	press_once(KEY_3)
	check(scene.career.fleet.has_base(FleetDispatch.SEISMIC) and scene.career.balance() == bal2 - 190,
		"Built Seismic & Barometric Array (-190 scrip)")
	check(scene.grotto_buildings.seismic_rig.visible, "Seismic Array rotating crown appears atop Wren's upper lift")
	var spin0: float = scene.grotto_buildings.seismic_spinner.rotation.y
	for _i in 12:
		tick()
	check(scene.grotto_buildings.seismic_spinner.rotation.y > spin0, "Seismic anemometer spins smoothly")
	check(scene.career.fleet.route_payout("kiln_freight") == roundi(float(kiln_pay_before) * 1.25),
		"Seismic Array boosts Nell dispatch payouts by +25%% (%d -> %d)" % [kiln_pay_before, scene.career.fleet.route_payout("kiln_freight")])

	# 2d. Fit Optical Horizon Gyro-Sphere (145 scrip) -> golden dome visible & 65% crosswind damping
	var bal3: int = scene.career.balance()
	press_once(KEY_4)
	check(scene.career.workshop.is_equipped(Workshop.GYRO) and scene.career.balance() == bal3 - 145,
		"Installed Optical Horizon Gyro-Sphere (-145 scrip)")
	var gyro_dome := scene.albatross_model.get_node_or_null("GyroDomeFit") as Node3D
	check(gyro_dome != null and gyro_dome.visible, "Optical Horizon Gyro-Sphere dome visibly mounts atop fuselage")
	check(scene.cockpit_hud.outfit_badge.text.contains("GYRO"), "Cockpit HUD shows GYRO fitted tag")
	# Mechanical crosswind damping proof: compare flight_tuning wind_damp_scale
	check(is_equal_approx(float(scene.career.workshop.flight_tuning()["wind_damp_scale"]), 0.35),
		"Gyro-Sphere dampens 65% of crosswind & thermal drift")
	press_once(KEY_ESCAPE)

	# Capture upgraded Wren's Grotto showing Geothermal Tap, Marine Railway, Seismic Array & Gyro Dome on Albatross
	scene.career.clock = 196.0
	for _i in 16:
		tick()
	await capture("wrens-base-upgraded", Career.GROTTO + Vector3(-24.0, 12.5, 29.0), Career.GROTTO + Vector3(4.0, 7.5, -5.0))

	# 3. Nell's Live Crew Dispatch (true single-location craft ownership + Chart Table arc + cold reload + exact-once pay)
	check(scene.rescue_view.stored_boats[Service.MOTH].visible,
		"Moth is visibly parked in Wren's cliff hangar before dispatch")
	press_once(KEY_M)
	press_once(KEY_3)  # Kiln Bay Steam Freight (+138 scrip in 80s)
	check(scene.career.fleet.active() and scene.career.fleet.craft_id == Service.MOTH,
		"Dispatched Nell in Moth on Kiln Bay Steam Freight")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "nell",
		"Dispatching Nell triggers Nell's Radio Card")
	tick()
	check(not scene.rescue_view.stored_boats[Service.MOTH].visible,
		"Moth physically vacates Wren's cliff hangar while Nell is flying it (no craft duplication)")

	# Attempt swap while Nell is out -> must block cleanly
	scene.exchange_at_fleet_berth(Service.HANGAR)
	check(scene.career.service.active == Service.ALBATROSS and scene.flash_text.contains("Nell is out"),
		"Cannot swap into Moth while Nell is flying a dispatch")

	# Advance 32s -> capture live Chart Table showing Nell halfway to Kiln Bay!
	for _i in 60 * 32:
		tick()
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		var cr2: Rect2 = scene.chart_view.get_global_rect()
		var foot_r2: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(cr2.end.y <= foot_r2.position.y + 2.0,
			"Live dispatch Chart Table clears bottom controls (%.0f <= %.0f)" % [cr2.end.y, foot_r2.position.y])
	await capture("chart-dispatch-live")

	# Cold reload mid-dispatch on disposable save_path
	scene.no_save = false
	scene.save_career()
	var mid_rem: float = scene.career.fleet.remaining(scene.career.clock)
	var mid_bal: int = scene.career.balance()
	scene.queue_free()
	await process_frame
	await process_frame

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	tick()
	check(scene.career.fleet.active() and absf(scene.career.fleet.remaining(scene.career.clock) - mid_rem) < 0.2,
		"Cold reload mid-dispatch preserves exact remaining ETA (%.1f s)" % scene.career.fleet.remaining(scene.career.clock))
	check(not scene.rescue_view.stored_boats[Service.MOTH].visible,
		"After cold reload mid-dispatch, Moth stays absent from cliff hangar")
	check(scene.grotto_buildings.geothermal_rig.visible and scene.grotto_buildings.railway_rig.visible
		and scene.grotto_buildings.seismic_rig.visible,
		"Cold reload preserves all 3 physical Wren's Grotto base structures")
	check(scene.albatross_model.get_node("GyroDomeFit").visible,
		"Cold reload preserves fitted Optical Horizon Gyro-Sphere dome")

	# Advance 52s -> Nell completes run, credits +138 scrip exact-once, Moth returns to hangar!
	var scrip_ledger_before: int = scene.career.scrip
	for _i in 60 * 52:
		tick()
	check(not scene.career.fleet.active() and scene.career.fleet.completed_runs == 1,
		"Nell completes dispatch run on shared clock")
	check(scene.career.balance() == mid_bal + 138 and scene.career.scrip == scrip_ledger_before,
		"Dispatch pays +138 scrip into balance without altering legacy story scrip ledger (%d -> %d)" % [mid_bal, scene.career.balance()])
	check(scene.rescue_view.stored_boats[Service.MOTH].visible,
		"Moth physically reappears in Wren's cliff hangar upon Nell's return")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "nell"
		and scene.cockpit_hud.radio_card.current_line.contains("+138 scrip"),
		"Nell's return fires celebration Radio Card with exact payout")

	# Reload again after settlement -> verify no duplicate payout
	var settled_bal: int = scene.career.balance()
	scene.save_career()
	scene.queue_free()
	await process_frame
	await process_frame
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	for _i in 10:
		tick()
	check(scene.career.balance() == settled_bal and not scene.career.fleet.active() and scene.career.fleet.completed_runs == 1,
		"Settled dispatch never replays payout after cold reload")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("Phase E1 chart, dispatch & base suite: %d failures." % failures)
	quit(1 if failures > 0 else 0)
