extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Workshop = preload("res://game/workshop.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const Orlov = preload("res://game/orlov_chapter.gd")
const Region = Career.Region
const Service = Career.Service
const Passage = Career.Passage
const Tether = Career.Lanterns
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://port-orlov-%d.json" % OS.get_process_id()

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

func seed_orlov_hub(c: Career) -> void:
	c.leg = Career.Leg.COMPLETE
	c.lift_working = true
	c.dispatch_sent = true
	c.dispatch_paid = true
	c.lanterns.custody = Tether.Custody.DELIVERED
	c.service = Service.new()
	c.service.accept(Service.Route.LEE)
	c.service.bring_home()
	c.passage.owned = true
	c.passage.caught_underway = true
	c.passage.delivered_to_wren = true
	c.passage.berth = Passage.ORLOV
	c.passage.pos = Region.ORLOV_MAST
	c.passage.yaw = c.passage.port_heading(Passage.ORLOV)
	c.escort.accept(Career.Escort.Route.LEE)
	c.escort.traveled = c.escort.route_length()
	c.escort.truce_seen = true
	c.escort.stage = Career.Escort.Stage.SAFE_RETURN
	c.escort.debrief()
	c.survey.home_watch = Career.Survey.Crew.IONA
	c.kiln.start()
	c.kiln.deliver(150.0)
	c.scrip = 620
	c.fleet.owned_bases = [FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC]
	c.clock = 212.0  # Clear golden afternoon sunlight

func test_save_migration_and_validation() -> void:
	var c := Career.new()
	seed_orlov_hub(c)
	var pre_e3: Dictionary = c.record()
	pre_e3.erase("orlov")
	pre_e3["workshop"].erase("green_throttle_charge")
	pre_e3["crown_passage"]["berth"] = Passage.WREN
	pre_e3["crown_passage"]["pos"] = [Passage.WREN_POS.x, Passage.WREN_POS.y, Passage.WREN_POS.z]
	var restored := Career.new()
	check(restored.restore(pre_e3) and not restored.orlov.visited and not restored.orlov.active()
		and is_zero_approx(restored.workshop.green_throttle_charge),
		"Pre-E3 v2 save restores cleanly without orlov block or green_throttle_charge")

	var bad_contract := c.record()
	bad_contract["orlov"]["active_contract"] = 99
	check(not Career.new().restore(bad_contract), "Rejects invalid orlov active_contract")

	var bad_mast := c.record()
	bad_mast["orlov"]["active_contract"] = Orlov.Contract.MAST_BULK  # Cormorant unoccupied!
	check(not Career.new().restore(bad_mast), "Rejects Orlov MAST_BULK contract while Cormorant is unoccupied")

	var bad_gt := c.record()
	bad_gt["workshop"]["green_throttle_charge"] = 1.75
	check(not Career.new().restore(bad_gt), "Rejects out-of-range green_throttle_charge")

	var bad_earn := c.record()
	bad_earn["orlov"]["total_earned"] = -50
	check(not Career.new().restore(bad_earn), "Rejects negative orlov total_earned")

	# Valid Port Orlov recovery mooring + Orlov mast berth restore cleanly
	var good_orlov := c.record()
	good_orlov["recovery_mooring"] = Region.ORLOV_ID
	var restored_orlov := Career.new()
	check(restored_orlov.restore(good_orlov) and restored_orlov.recovery_mooring == Region.ORLOV_ID
		and restored_orlov.passage.berth == Passage.ORLOV,
		"Restores Port Orlov recovery mooring and Cormorant Orlov high-mast berth")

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

	seed_orlov_hub(scene.career)
	scene.sim = Flight.new()
	scene.sim.pos = Region.ORLOV_SLIP + Vector3(14.0, 0.0, 18.0)
	scene.sim.yaw = -0.58
	for _i in 10:
		tick()

	# 1. Verify Port Orlov discovery, Factor Vance welcome card, funicular motion & Cormorant high mast hawsers
	check(scene.career.orlov.visited, "Approaching Port Orlov marks citadel visited")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "vance",
		"Arriving at Port Orlov triggers Factor Vance's welcome Radio Card")
	check(scene.port_orlov.mast_hawsers.visible, "Cormorant moored at Orlov Crown mast shows mooring hawsers")
	var car_a0: Vector3 = scene.port_orlov.car_a.position
	var car_b0: Vector3 = scene.port_orlov.car_b.position
	var wheel0: float = scene.port_orlov.funicular_wheel.rotation.z
	for _i in 45:
		tick()
	check(not scene.port_orlov.car_a.position.is_equal_approx(car_a0) and not scene.port_orlov.car_b.position.is_equal_approx(car_b0),
		"Twin-track steam funicular cars move smoothly up/down basalt cliff")
	check(scene.port_orlov.funicular_wheel.rotation.z > wheel0, "Funicular winding wheel rotates")

	# Verify public slip & tow mooring at Port Orlov
	scene.sim.steam = 0.35
	press_once(KEY_H)
	check(scene.career.recovery_mooring == Region.ORLOV_ID and is_equal_approx(scene.sim.steam, 1.0),
		"Port Orlov sea-cave public slip tops up steam and sets recovery mooring")

	# Capture monumental Port Orlov basalt crescent, sea cave, funicular, Crown citadel & Cormorant overhead!
	await capture("port-orlov-citadel",
		Region.ORLOV_SLIP + Vector3(68.0, 32.0, 88.0),
		Region.ORLOV_SLIP + Vector3(-8.0, 44.0, -54.0))

	# 2. Port Orlov Job Board (`J`), Spark-Spiked Green-Throttle (`3`), & 100% Peaceful Contract (`1`)
	press_once(KEY_J)
	check(scene.board_mode == "jobs" and scene.board_view.visible, "J opens Port Orlov Job Board")
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		var br: Rect2 = scene.board_view.get_global_rect()
		var hr: Rect2 = scene.cockpit_hud.hud_panel.get_global_rect()
		var fr: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(br.position.y >= hr.end.y + 4.0 and br.end.y <= fr.position.y + 2.0,
			"Port Orlov Job Board clears HUD header & bottom controls (y %.0f..%.0f)" % [br.position.y, br.end.y])
	await capture("port-orlov-board")

	# Buy Spark-Spiked Green-Throttle (-35 scrip)
	var bal_gt: int = scene.career.balance()
	press_once(KEY_3)
	check(scene.career.workshop.has_green_throttle() and scene.career.balance() == bal_gt - 35,
		"Purchased Spark-Spiked Green-Throttle (-35 scrip)")
	check(scene.cockpit_hud.outfit_badge.text.contains("GREEN-THROTTLE"),
		"Cockpit HUD surfaces GREEN-THROTTLE badge (%s)" % scene.cockpit_hud.outfit_badge.text)
	check(is_equal_approx(float(scene.career.workshop.flight_tuning()["green_boost_scale"]), 1.18),
		"Green-Throttle applies +18%% emerald boost thrust tuning")

	# Verify mechanical Green-Throttle speed gain in Flight directly (stock vs doped)
	var f_stock := Flight.new()
	var f_green := Flight.new()
	f_green.apply_tuning({"green_boost_scale": 1.18})
	for f in [f_stock, f_green]:
		f.wet = false
		f.pos = Vector3(0, 45, 0)
		f.speed = 32.0
		f.throttle = 1.0
	for _i in 60:
		f_stock.tick(DT, 0.0, 0.0, 0.0, true)
		f_green.tick(DT, 0.0, 0.0, 0.0, true)
	check(f_green.speed > f_stock.speed + 0.8,
		"Green-Throttle measurably outperforms stock Flash-Steam boost (%.2f vs %.2f m/s)" % [f_green.speed, f_stock.speed])

	# Peaceful Contract (`1`): ZERO Red-Pennant Corsairs!
	press_once(KEY_1)
	tick()
	check(scene.career.orlov.active_contract == Orlov.Contract.NAPHTHA_PEACEFUL and is_equal_approx(scene.career.cargo_mass(), 380.0),
		"Accepted Peaceful Naphtha Valve Manifest (380 kg)")
	check(not scene.career.orlov.corsair_threat_active() and not scene.corsair_view.threat_live(),
		"Peaceful Port Orlov contract spawns zero hostile Corsairs")
	# Stand down peaceful run so we can exercise explicit opt-in Blockade Run
	press_once(KEY_J)
	press_once(KEY_X)
	check(not scene.career.orlov.active() and is_equal_approx(scene.career.cargo_mass(), 0.0),
		"Standing down Orlov contract clears cargo cleanly")

	# 3. Explicit Opt-In Red-Pennant Blockade Run (`KEY_2`) + Chart Table (`M`) with Port Orlov & Corsair icon!
	press_once(KEY_2)
	tick()
	check(scene.career.orlov.active_contract == Orlov.Contract.BLOCKADE_CONTESTED
		and is_equal_approx(scene.career.cargo_mass(), 320.0) and scene.corsair_view.threat_live(),
		"Opt-in Red-Pennant Blockade Run activates Captain Sera outside the truce buoys")

	press_once(KEY_M)
	await process_frame
	await process_frame
	check(scene.chart_view.dispatch_buttons.size() == 4 and not scene.chart_view.dispatch_buttons[3].disabled,
		"Chart Table unlocks 4th Nell dispatch route (Port Orlov Naphtha Shuttle) once visited")
	if not capture_dir.is_empty():
		var cr: Rect2 = scene.chart_view.get_global_rect()
		var comp_r: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var foot_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(cr.position.y >= comp_r.end.y + 4.0 and cr.end.y <= foot_r.position.y + 2.0,
			"Chart Table with 4 routes clears compass & bottom controls (y %.0f..%.0f)" % [cr.position.y, cr.end.y])
	await capture("chart-orlov-corsair")
	press_once(KEY_M)

	# 4. Airborne beyond Slipway Truce buoys -> Sera hails -> Launch Nell (`U`) -> Cycle to INTERCEPT (`U`) + Emerald Green-Throttle!
	var open_air := Region.ORLOV_SLIP + Vector3(310.0, 48.0, 290.0)
	check(not scene.career.orlov.in_truce_zone(open_air, Career.GROTTO, Career.HOME),
		"Open corridor SE of Port Orlov is outside neutral Slipway Truce zones")
	scene.sim.pos = open_air
	scene.sim.yaw = atan2(Career.GROTTO.x - open_air.x, -(Career.GROTTO.z - open_air.z))
	scene.sim.wet = false
	scene.sim.speed = 36.0
	scene.sim.throttle = 0.85
	scene.sim.steam = 0.95
	scene.corsair_view.pos = open_air + Vector3(32.0, 7.0, 24.0)
	for _i in 6:
		tick(0.0, 0.0, 0.0, {}, true)
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "sera",
		"Captain Sera hails pilot over radio outside neutral truce ring")
	var exh_mat := scene.exhaust.mesh.material as StandardMaterial3D
	check(exh_mat != null and exh_mat.albedo_color.g > exh_mat.albedo_color.r + 0.35,
		"Green-Throttle tints Flash-Steam exhaust vivid emerald while firing")

	# Launch Nell Wingman (`U`) -> Cycle to `INTERCEPT` (`U`)!
	press_once(KEY_U)
	press_once(KEY_U)
	check(scene.wingman_view.active() and scene.wingman_view.mode == scene.wingman_view.Mode.INTERCEPT,
		"Cycling Wingman during Red-Pennant encounter enters INTERCEPT mode")
	check(not scene.rescue_view.stored_boats[Service.MOTH].visible,
		"Moth vacates Wren's cliff hangar while Nell intercepts Captain Sera")

	# Frame the iconic 3-craft aerial encounter (Albatross emerald boost + Nell Moth Intercept + Sera Crimson Skimmer!)
	var fwd := Vector3(sin(scene.sim.yaw), 0.0, -cos(scene.sim.yaw))
	var right := Vector3(cos(scene.sim.yaw), 0.0, sin(scene.sim.yaw))
	scene.corsair_view.pos = scene.sim.pos + fwd * 22.0 + right * 14.0 + Vector3.UP * 5.0
	scene.wingman_view.pos = scene.sim.pos + fwd * 8.0 + right * 24.0 + Vector3.UP * 8.5
	scene.wingman_view.flare_timer = 0.05
	for _i in 18:
		tick(0.0, 0.0, 0.0, {}, true)
	if not capture_dir.is_empty():
		for _f in 6:
			await process_frame
	await capture("corsair-wingman-intercept")

	# Advance 3.6s -> Nell forces Sera to peel off!
	for _i in 60 * 4:
		tick()
	check(scene.corsair_view.disengaged and scene.career.orlov.intercepted_by_nell,
		"Nell Wingman INTERCEPT drives Captain Sera away and earns escort bonus")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "nell",
		"Nell reports Sera peeling off over Radio Card")

	# Cold reload mid-return on disposable save_path -> preserves Blockade contract, Nell intercept flag & Green-Throttle!
	scene.no_save = false
	scene.save_career()
	var gt_saved: float = scene.career.workshop.green_throttle_charge
	var bal_before_del: int = scene.career.balance()
	var scrip_before_del: int = scene.career.scrip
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
	check(scene.career.orlov.active_contract == Orlov.Contract.BLOCKADE_CONTESTED
		and scene.career.orlov.intercepted_by_nell and is_equal_approx(scene.career.cargo_mass(), 320.0),
		"Cold reload mid-return preserves Blockade Run, Nell Intercept flag & 320 kg cargo")
	check(absf(scene.career.workshop.green_throttle_charge - gt_saved) < 0.02,
		"Cold reload preserves remaining Green-Throttle charge")

	# Deliver Blockade Run at Wren's Grotto -> +250 scrip exact-once (215 + 35 Nell Intercept bonus!)
	scene.sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	check(scene.cockpit_hud._primary_btn != null and scene.cockpit_hud._primary_btn.text.contains("Deliver Port Orlov"),
		"Unified F prompt offers Port Orlov manifest delivery at Wren's")
	press_once(KEY_F)
	check(not scene.career.orlov.active() and scene.career.orlov.completed_blockade == 1,
		"Delivered Port Orlov Blockade Run at Wren's Grotto")
	check(scene.career.balance() == bal_before_del + 250 and scene.career.scrip == scrip_before_del,
		"Blockade Run pays exact +250 scrip (215 + 35 Nell bonus) without touching legacy scrip (%d -> %d)" % [
			bal_before_del, scene.career.balance()])
	press_once(KEY_F)
	check(scene.career.balance() == bal_before_del + 250, "Repeated F never double-pays Orlov Blockade Run")

	# 5. Cormorant 4th High Mast at Port Orlov -> Load +240 scrip Crown Bulk -> Deliver at Wren's Mast!
	scene.sim.pos = Region.ORLOV_SLIP + Vector3(14.0, 0.0, 18.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	press_once(KEY_Y)  # Hoist aboard Cormorant moored at Orlov Crown mast!
	check(scene.career.passage.occupied() and scene.career.passage.berth == Passage.ORLOV,
		"Y at Port Orlov sea-cave slip hoists flying boat aboard Cormorant at Orlov Crown mast")
	check(scene.cockpit_hud._primary_btn != null and scene.cockpit_hud._primary_btn.text.contains("Orlov Crown Bulk"),
		"Moored Cormorant at Orlov Crown mast offers F Load Orlov Crown Bulk (+240 scrip)")
	await capture("cormorant-orlov-mast",
		Region.ORLOV_MAST + Vector3(88.0, 28.0, 96.0),
		Region.ORLOV_MAST + Vector3(-6.0, -8.0, -10.0))

	var bal_mast: int = scene.career.balance()
	press_once(KEY_F)  # Load Crown Bulk (+240 scrip)
	check(scene.career.orlov.mast_bulk_active() and scene.mast_target == Passage.WREN,
		"Loading Orlov Crown Bulk activates mast bulk contract and targets Wren's high mast")
	# Cast off (`U`), arrive at Wren's high mast, moor (`F`), deliver (`F`)!
	press_once(KEY_U)
	scene.career.passage.pos = Passage.WREN_POS
	scene.career.passage.yaw = Passage.WREN_YAW
	scene.career.passage.speed = 0.0
	scene.career.passage.heave = 0.0
	press_once(KEY_F)  # Moor at Wren's mast
	check(scene.career.passage.moored() and scene.career.passage.berth == Passage.WREN,
		"Cormorant moors cleanly at Wren's high mast with Orlov bulk consignment")
	press_once(KEY_F)  # Deliver Orlov Crown Bulk (+240 scrip!)
	check(not scene.career.orlov.active() and scene.career.orlov.completed_mast == 1
		and scene.career.balance() == bal_mast + 240,
		"Cormorant Orlov Crown Bulk pays exact +240 scrip at Wren's mast")
	press_once(KEY_F)
	check(scene.career.balance() == bal_mast + 240, "Repeated F at Wren's mast never double-pays Orlov Crown Bulk")

	# Lower flying boat (`B`) at Wren's, then dispatch Nell on 4th Chart Route (`orlov_naphtha` -> +156 scrip!)
	press_once(KEY_B)
	check(not scene.career.passage.occupied(), "B lowers flying boat back to Wren's slip")
	var bal_disp: int = scene.career.balance()
	press_once(KEY_M)
	press_once(KEY_4)
	check(scene.career.fleet.active() and scene.career.fleet.active_route == "orlov_naphtha"
		and scene.career.fleet.pending_pay == 156,
		"KEY_4 in Chart Table dispatches Nell on Port Orlov Naphtha Shuttle (+156 scrip with Seismic Array)")
	press_once(KEY_M)
	for _i in 60 * 76:
		tick()
	check(not scene.career.fleet.active() and scene.career.balance() == bal_disp + 156,
		"Nell completes Port Orlov Naphtha Shuttle for exact +156 scrip")

	scene.queue_free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures == 0:
		print("Port Orlov citadel, Red-Pennant Corsairs, Green-Throttle, and Orlov mast checks passed.")
	quit(failures)
