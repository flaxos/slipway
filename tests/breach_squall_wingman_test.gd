extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Workshop = preload("res://game/workshop.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const BlinkBreach = preload("res://game/blink_breach.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const Service = Career.Service
const Tether = Career.Lanterns
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://breach-squall-wingman-%d.json" % OS.get_process_id()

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

func seed_e2_hub(c: Career) -> void:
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
	c.kiln.start()
	c.kiln.deliver(960.0)
	c.scrip = 900
	c.fleet.owned_bases = [FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC]
	c.workshop.owned_relics = [Workshop.GYRO]
	c.workshop.equipped_relics = [Workshop.GYRO]
	c.workshop.owned_liveries = [Workshop.LIVERY_DEFAULT, Workshop.LIVERY_COBALT]
	c.workshop.active_livery = Workshop.LIVERY_COBALT
	c.clock = 1045.0  # Cycle 4 = Glassbell Guyot, phase 5s -> Seismic Array warning (30s before breach)

func test_save_migration_and_validation() -> void:
	var c := Career.new()
	seed_e2_hub(c)
	var pre_e2: Dictionary = c.record()
	pre_e2.erase("blink_breach")
	var restored := Career.new()
	check(restored.restore(pre_e2) and restored.breach.custody == BlinkBreach.Custody.NONE and restored.breach.vaults_cracked == 0,
		"Pre-E2 v2 save restores cleanly without blink_breach block")

	var bad_custody := c.record()
	bad_custody["blink_breach"]["custody"] = 99
	check(not Career.new().restore(bad_custody), "Rejects invalid blink_breach custody")

	var bad_cycle := c.record()
	bad_cycle["blink_breach"]["claimed_cycle"] = -5
	check(not Career.new().restore(bad_cycle), "Rejects negative blink_breach claimed_cycle")

	var bad_vaults := c.record()
	bad_vaults["blink_breach"]["vaults_cracked"] = -1
	check(not Career.new().restore(bad_vaults), "Rejects negative blink_breach vaults_cracked")

	var bad_spend := c.record()
	bad_spend["workshop"]["spent"] = 9999
	check(not Career.new().restore(bad_spend), "Rejects overspent career save even with blink_breach present")

func _primary_livery_color(model_root: Node, mat_name: String) -> Color:
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m != null and (m.resource_name == mat_name or mi.name.contains(mat_name)):
				return m.albedo_color
	return Color.BLACK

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

	seed_e2_hub(scene.career)
	scene.sim = Flight.new()
	scene.sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
	scene.sim.yaw = -0.68
	for _i in 6:
		tick()

	# 1. Seismic Array Early Warning at clock = 1045.0 (Cycle 4 = Glassbell Guyot)
	check(scene.career.breach.is_warning(scene.career.clock) and not scene.career.breach.is_active(scene.career.clock),
		"Clock 1045s is in Seismic Array pre-breach warning window for Glassbell Guyot")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "wren"
		and scene.cockpit_hud.radio_card.current_line.contains("Glassbell Guyot"),
		"Seismic Array triggers Wren's early warning Radio Card (%s: %s)" % [
			scene.cockpit_hud.radio_card.current_speaker, scene.cockpit_hud.radio_card.current_line])
	check(not scene.breach_view.visible, "Blink-Island 3D shoal stays submerged during pre-breach warning")

	press_once(KEY_M)
	check(scene.chart_view.intel_label.text.contains("TREMOR Glassbell Guyot"),
		"Chart Table displays Seismic Array tremor countdown (%s)" % scene.chart_view.intel_label.text)
	press_once(KEY_M)

	# 2. Advance to stormy afternoon (clock = 1112.0): Passing Squall + Active Glassbell Guyot Breach!
	scene.career.clock = 1112.0
	for _i in 8:
		tick()
	var sq: float = scene.sky_clock.squall_at(scene.career.clock)
	check(sq > 0.90, "Passing squall peaks near clock 1112s (got %.2f)" % sq)
	check(is_zero_approx(scene.sky_clock.squall_at(180.0)), "Existing calm morning window at 180s stays squall-free")
	check(scene.sky_clock.report_at(scene.career.clock).contains("passing squall"),
		"Weather report surfaces passing squall (%s)" % scene.sky_clock.report_at(scene.career.clock))
	check(scene.rain_particles.emitting, "Slanted rain particles emit during active squall")
	check(scene.audio_cues.cues["rain_bed"].playing, "Filtered rain audio loop plays during active squall")

	# Verify open-sea swell chop amplifies during squall without disturbing calm default (1.0)
	var open_xz := Vector2(490.0, -620.0)
	var calm_sw: Dictionary = OceanSwell.sample(open_xz, 1112.0, 1.0)
	var storm_sw: Dictionary = OceanSwell.sample(open_xz, 1112.0, 1.72)
	check(absf(float(storm_sw["height"])) > absf(float(calm_sw["height"])) or (storm_sw["slope"] as Vector2).length() > (calm_sw["slope"] as Vector2).length(),
		"Storm swell amplifies open-sea chop")

	# Verify squall wind & Blink-Island thermal updraft aloft
	var breach_site: Vector3 = scene.career.breach.current_site(scene.career.clock)["pos"]
	var sq_wind: Vector3 = scene.sky_clock.squall_wind_at(breach_site + Vector3(0, 32.0, 0), scene.career.clock)
	var therm: Vector3 = scene.career.breach.thermal_wind(breach_site + Vector3(12.0, 34.0, 0), scene.career.clock, true)
	check(sq_wind.length() > 1.2, "Passing squall produces noticeable aloft crosswind (%.2f m/s)" % sq_wind.length())
	check(therm.y > 2.5, "Active Blink-Island generates warm thermal updraft aloft (+%.2f m/s)" % therm.y)
	check(is_equal_approx(float(scene.career.workshop.flight_tuning()["wind_damp_scale"]), 0.35),
		"Optical Horizon Gyro-Sphere dampens 65%% of squall & thermal gusts")

	# Verify active Blink-Island 3D emergence & Iona's Radio Card
	check(scene.career.breach.is_active(scene.career.clock) and scene.breach_view.visible and scene.breach_view.vault_pod.visible,
		"Active Blink-Island rises from sea with glowing Pre-Surge Vault Capsule")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "iona"
		and scene.cockpit_hud.radio_card.current_line.contains("Glassbell Guyot"),
		"Active breach triggers Iona's Radio Card")

	# 3. Verify Workshop Livery Sync onto 3D Wingman & Launch Nell (`KEY_U`)
	var wing_moth_col: Color = _primary_livery_color(scene.wingman_view.models[Service.MOTH], "CourierSage")
	var expected_cobalt: Color = scene.career.workshop.active_livery_color(true)
	check(wing_moth_col.is_equal_approx(expected_cobalt),
		"Wingman Moth inherits active Cobalt Squadron Workshop livery")
	check(scene.rescue_view.stored_boats[Service.MOTH].visible,
		"Moth is visibly parked in Wren's cliff hangar before wingman launch")

	press_once(KEY_U)
	tick()
	check(scene.wingman_view.active() and scene.wingman_view.mode == scene.wingman_view.Mode.ECHELON,
		"KEY_U launches Nell in 3D Wingman Echelon mode")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "nell",
		"Launching Nell as 3D wingman triggers Nell's Radio Card")
	check(not scene.rescue_view.stored_boats[Service.MOTH].visible,
		"Moth physically vacates Wren's cliff hangar while Nell flies wingman (single-location rule)")

	# 4. Open Chart Table (`M`), pin Blink-Island Breach, verify dispatch disabled & 1280x720 bounds
	press_once(KEY_M)
	scene.chart_view.pin_requested.emit("blink_breach")
	tick()
	check(scene.chart_pin_id == "blink_breach" and scene.chart_pin_name == "Glassbell Guyot",
		"Clicking Blink-Island breach on Chart Table pins Glassbell Guyot")
	check(scene.chart_view.dispatch_buttons[0].disabled,
		"Off-screen Nell dispatch routes disable while Nell is flying 3D wingman")
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		var cr: Rect2 = scene.chart_view.get_global_rect()
		var comp_r: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var foot_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(cr.position.x >= 20.0 and cr.end.x <= 1260.0,
			"Chart Table header with Wingman pill stays centered within 1280px (x %.0f..%.0f)" % [cr.position.x, cr.end.x])
		check(cr.position.y >= comp_r.end.y + 4.0 and cr.end.y <= foot_r.position.y + 2.0,
			"Chart Table clears top compass & bottom controls (y %.0f..%.0f)" % [cr.position.y, cr.end.y])
	await capture("chart-breach-wingman")
	# Verify both off-screen dispatch and boat swap block cleanly while wingman is active
	press_once(KEY_1)
	check(not scene.career.fleet.active(), "Pressing 1 in Chart Table cannot start dispatch while Nell is flying wingman")
	press_once(KEY_M)
	scene.exchange_at_fleet_berth(Service.HANGAR)
	check(scene.career.service.active == Service.ALBATROSS and scene.flash_text.contains("wingman"),
		"Cannot swap into parked boat while Nell is flying wingman")
	check(scene.cockpit_hud.compass_target.text.contains("Glassbell Guyot"),
		"Compass tape guides toward pinned Blink-Island (%s)" % scene.cockpit_hud.compass_target.text)

	# 5. Airborne Squall Flight with Nell in Starboard Echelon -> capture `squall-wingman-echelon.png`
	var heading_to_breach := atan2(breach_site.x - 190.0, -(breach_site.z - (-340.0)))
	scene.sim.pos = Vector3(190.0, 42.0, -340.0)
	scene.sim.yaw = heading_to_breach
	scene.sim.wet = false
	scene.sim.speed = 34.0
	scene.sim.throttle = 0.72
	scene.sim.pitch = 0.02
	scene.sim.roll = 0.0
	scene.flash_time = 0.0
	var fwd := Vector3(sin(scene.sim.yaw), 0.0, -cos(scene.sim.yaw))
	var right := Vector3(cos(scene.sim.yaw), 0.0, sin(scene.sim.yaw))
	scene.wingman_view.pos = Vector3(scene.sim.pos.x, scene.sim.pos.y + 2.5, scene.sim.pos.z) + right * 16.5 + fwd * 5.0
	scene.wingman_view.vel = fwd * 34.0
	scene.wingman_view.yaw = scene.sim.yaw
	for _i in 22:
		tick(0.0, 0.0, 0.0)
	if not capture_dir.is_empty():
		for _f in 10:
			await process_frame
	await capture("squall-wingman-echelon")

	# 6. Splash down at Glassbell Guyot crater + Switch Nell to COVER orbit -> flare drop -> capture `blink-breach-cover-flare.png`
	scene.sim.pos = Vector3(breach_site.x + 11.0, Flight.WATERLINE, breach_site.z + 12.0)
	scene.sim.yaw = atan2(-11.0, 12.0)
	scene.sim.wet = true
	scene.sim.speed = 1.2
	scene.sim.throttle = 0.0
	scene.sim.pitch = 0.0
	scene.sim.roll = 0.0
	press_once(KEY_U)  # ECHELON -> COVER
	check(scene.wingman_view.mode == scene.wingman_view.Mode.COVER, "Second KEY_U switches Nell to COVER salvage orbit")
	scene.wingman_view.pos = Vector3(breach_site.x - 16.0, 18.5, breach_site.z - 16.0)
	scene.wingman_view.vel = Vector3(26.0, 0.0, -8.0)
	scene.wingman_view.flare_timer = 0.05
	for _i in 32:
		tick()
	check(scene.wingman_view.flare_node.visible, "Nell drops glowing amber illumination flare while orbiting in COVER mode")
	check(scene.cockpit_hud._primary_btn != null and scene.cockpit_hud._primary_btn.visible and scene.cockpit_hud._primary_btn.text.contains("Winch Pre-Surge Vault"),
		"Unified F primary prompt offers Pre-Surge Vault salvage (%s)" % (scene.cockpit_hud._primary_btn.text if scene.cockpit_hud._primary_btn != null else "null"))
	if not capture_dir.is_empty():
		for _f in 10:
			await process_frame
	await capture("blink-breach-cover-flare",
		Vector3(breach_site.x + 28.0, 12.0, breach_site.z + 36.0),
		Vector3(breach_site.x - 2.0, 8.5, breach_site.z - 5.0))

	# 7. Press F to winch Pre-Surge Vault Capsule (+260 kg, covered by Nell!) + Cold Reload mid-return
	press_once(KEY_F)
	check(scene.career.breach.custody == BlinkBreach.Custody.ABOARD and scene.career.breach.aboard_covered,
		"Winched Pre-Surge Vault Capsule aboard with Nell cover bonus flagged")
	check(is_equal_approx(scene.career.cargo_mass(), 260.0),
		"Pre-Surge Vault Capsule adds 260 kg to aircraft hold (%.0f kg)" % scene.career.cargo_mass())
	check(not scene.breach_view.vault_pod.visible, "Vault capsule disappears from crater once winched aboard")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "wren",
		"Salvaging vault triggers Wren's Radio Card")
	check(scene.cockpit_hud.compass_target.text.contains("Wren’s Grotto"),
		"Compass immediately directs home to Wren's Grotto with vault aboard")

	# Cold reload mid-return on disposable save_path
	scene.no_save = false
	scene.save_career()
	var cycle_saved: int = scene.career.breach.claimed_cycle
	var clock_saved: float = scene.career.clock
	var bal_before_crack: int = scene.career.balance()
	var scrip_ledger_before: int = scene.career.scrip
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
	check(scene.career.breach.custody == BlinkBreach.Custody.ABOARD and scene.career.breach.aboard_covered
		and scene.career.breach.claimed_cycle == cycle_saved,
		"Cold reload mid-return preserves vault custody, cover bonus, and claimed cycle")
	check(is_equal_approx(scene.career.cargo_mass(), 260.0),
		"Cold reload preserves 260 kg Pre-Surge Vault cargo weight")
	check(not scene.career.breach.vault_exposed(clock_saved),
		"Same Blink-Island cycle cannot be double-winched after cold reload")

	# 8. Deliver vault to Wren's Grotto -> +190 scrip exact-once (165 + 25 Nell Cover bonus!)
	scene.sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	check(scene.cockpit_hud._primary_btn != null and scene.cockpit_hud._primary_btn.visible and scene.cockpit_hud._primary_btn.text.contains("Crack Pre-Surge Vault"),
		"Unified F prompt offers cracking Pre-Surge Vault at Wren's")
	press_once(KEY_F)
	check(scene.career.breach.custody == BlinkBreach.Custody.NONE and scene.career.breach.vaults_cracked == 1,
		"Cracked Pre-Surge Vault at Wren's Grotto")
	check(scene.career.balance() == bal_before_crack + 190 and scene.career.scrip == scrip_ledger_before,
		"Vault pays exact +190 scrip (165 base + 25 Nell cover) without touching legacy scrip ledger (%d -> %d)" % [
			bal_before_crack, scene.career.balance()])
	check(is_equal_approx(scene.career.cargo_mass(), 0.0), "Cargo mass returns to 0 kg after vault delivery")

	# Idempotent on second F and after cold reload
	press_once(KEY_F)
	check(scene.career.balance() == bal_before_crack + 190, "Repeated F at Wren's never double-pays vault")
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
	tick()
	check(scene.career.balance() == bal_before_crack + 190 and scene.career.breach.vaults_cracked == 1,
		"Post-delivery cold reload preserves +190 vault payout exact-once")

	# 9. Wingman RTB lifecycle -> Moth physically returns to Wren's cliff hangar & swap re-enables!
	scene.sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	press_once(KEY_U)  # Launch ECHELON
	tick()
	check(not scene.rescue_view.stored_boats[Service.MOTH].visible, "Moth leaves hangar on wingman relaunch")
	press_once(KEY_U)  # COVER
	press_once(KEY_U)  # RTB
	check(scene.wingman_view.mode == scene.wingman_view.Mode.RTB, "Third KEY_U sends Nell RTB")
	for _i in 60 * 6:
		tick()
	check(not scene.wingman_view.active(), "Nell completes RTB docking back at Wren's berth")
	check(scene.rescue_view.stored_boats[Service.MOTH].visible, "Moth physically reappears in Wren's cliff hangar after RTB")
	scene.exchange_at_fleet_berth(Service.HANGAR)
	check(scene.career.service.active == Service.MOTH, "Swapping into Moth works again after Nell docks RTB")

	scene.queue_free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures == 0:
		print("Blink-Island breaches, passing squalls, and 3D wingman escort checks passed.")
	quit(failures)
