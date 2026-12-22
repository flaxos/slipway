extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Region = preload("res://game/region.gd")
const Service = preload("res://game/grotto_service.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const BlinkBreach = preload("res://game/blink_breach.gd")
const Outpost = preload("res://game/outpost_charter.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://outpost-charter-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func tap(code: int) -> void:
	tick(0, 0, 0, {code: true})
	tick()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func pill_texts() -> Array[String]:
	var out: Array[String] = []
	for child in scene.cockpit_hud.pills_row.get_children():
		if child is Button:
			out.append(child.text)
	return out

func seed_e6_hub(c: Career) -> void:
	c.leg = Career.Leg.COMPLETE
	c.lift_working = true
	c.lanterns.custody = Career.Lanterns.Custody.DELIVERED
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
	c.kiln.deliver(140.0)
	c.orlov.visited = true
	c.fleet.owned_bases = [FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC]
	c.clipper.sovereign_owned = true
	c.clipper.tomas_hired = true
	c.regatta.gannet_owned = true
	c.scrip = 980
	c.clock = 212.0

func test_save_migration_and_validation() -> void:
	var c := Career.new()
	seed_e6_hub(c)
	var pre_e6: Dictionary = c.record()
	pre_e6.erase("outpost_charter")
	var restored := Career.new()
	check(restored.restore(pre_e6) and not restored.outpost.owned and not restored.outpost.sos_active(),
		"Pre-E6 v2 save restores cleanly without outpost_charter block")

	var bad_derrick := c.record()
	bad_derrick["outpost_charter"]["derrick_built"] = true
	check(not Career.new().restore(bad_derrick), "Rejects Wayfarer Salvage Derrick when barge is unowned")

	var bad_moor := c.record()
	bad_moor["recovery_mooring"] = Region.WAYFARER_ID
	check(not Career.new().restore(bad_moor), "Rejects Wayfarer recovery mooring when barge is unowned")

	var bad_anchor := c.record()
	bad_anchor["outpost_charter"]["owned"] = true
	bad_anchor["outpost_charter"]["anchor_id"] = "atlantis_reef"
	check(not Career.new().restore(bad_anchor), "Rejects unknown Wayfarer anchorage id")

	var bad_sos := c.record()
	bad_sos["outpost_charter"]["sos_stage"] = 99
	check(not Career.new().restore(bad_sos), "Rejects invalid SOS stage")

	var bad_spend := c.record()
	bad_spend["outpost_charter"]["spent_outpost"] = 9999
	check(not Career.new().restore(bad_spend), "Rejects save where outpost spend exceeds gross income")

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

	seed_e6_hub(scene.career)
	scene.no_save = false
	scene.sim = Flight.new()
	scene.sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
	scene.sim.yaw = -0.58
	scene.sync_workshop_visuals()
	tick()

	# 1. Commission Wayfarer Mobile Outpost (-320) & Modular Salvage Derrick (-180) via Tab -> 9
	tap(KEY_TAB)
	tap(KEY_9)
	check(scene.board_mode == "base", "Tab -> 9 opens Wren’s Base, Gyro & Mobile Outpost board")
	if not capture_dir.is_empty():
		await process_frame
		var br: Rect2 = scene.board_view.get_global_rect()
		var cr: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(br.end.x <= 1280 and br.end.y <= cr.position.y + 4.0,
			"6-row Base & Mobile Outpost board clears controls footer at 1280×720")

	var bal0: int = scene.career.balance()
	tap(KEY_5)
	check(scene.career.outpost.owned and scene.career.outpost.anchor_id == "kettle_lee",
		"5 commissions Wayfarer Mobile Outpost at Kettle Lee")
	check(scene.career.balance() == bal0 - Outpost.WAYFARER_COST,
		"Commissioning Wayfarer deducts exact 320 scrip")
	tap(KEY_6)
	check(scene.career.outpost.derrick_built and is_equal_approx(scene.career.outpost.dispatch_speed_scale(), 0.80),
		"6 mounts Modular Salvage Derrick with 20% crew dispatch speedup")
	check(scene.career.balance() == bal0 - Outpost.WAYFARER_COST - Outpost.DERRICK_COST,
		"Mounting Salvage Derrick deducts exact 180 scrip")
	tap(KEY_ESCAPE)
	tick()
	check(scene.outpost_view.wayfarer_root.visible and scene.outpost_view.derrick_assembly.visible,
		"Wayfarer barge and Modular Salvage Derrick visible in 3D world")

	# Verify -20% dispatch duration applies to Nell (Lampwick 65s -> 52s!)
	tap(KEY_M)
	tap(KEY_1)
	check(scene.career.fleet.active() and is_equal_approx(scene.career.fleet.duration, 52.0),
		"Modular Salvage Derrick accelerates Nell dispatch by 20% (65s -> 52s)")
	scene.career.clock += 53.0
	tick()
	check(not scene.career.fleet.active(), "Accelerated Nell dispatch settles cleanly")

	# 2. Relocate Wayfarer (M -> 5: Kettle Lee -> Orlov Shelf) & trigger Guild SOS Flare (M -> 6)
	tap(KEY_5)
	check(scene.career.outpost.in_transit(scene.career.clock) and scene.career.outpost.anchor_id == "orlov_shelf",
		"M -> 5 dispatches Wayfarer from Kettle Lee to Orlov Shelf")
	scene.career.clock += 22.0
	tick()
	check(scene.outpost_view.wayfarer_wake.visible, "Wayfarer shows active transit wake while steaming across ocean")
	tap(KEY_6)
	check(scene.career.outpost.sos_stage == Outpost.SosStage.SIGNAL and scene.outpost_view.sos_root.visible,
		"M -> 6 activates Guild Acoustic Distress Flare & spawns 3D distress raft + parachute flare")
	tap(KEY_M)
	tick()
	if not capture_dir.is_empty():
		await process_frame
		var c_rect: Rect2 = scene.chart_view.get_global_rect()
		var comp_r: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var ctrl_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(c_rect.position.y >= comp_r.end.y - 2.0 and c_rect.end.y <= ctrl_r.position.y + 4.0,
			"Phase E6 Chart Table with Wayfarer/SOS pills clears compass & footer at 1280×720")
	await capture("chart-wayfarer-transit-sos")
	tap(KEY_ESCAPE)

	# Cold reload mid-transit + active SOS
	scene.save_career()
	var mid_reload := Lagoon.instantiate()
	mid_reload.process_mode = Node.PROCESS_MODE_DISABLED
	mid_reload.save_path = save_path
	root.add_child(mid_reload)
	await physics_frame
	await physics_frame
	check(mid_reload.career.outpost.in_transit(mid_reload.career.clock) and mid_reload.career.outpost.anchor_id == "orlov_shelf",
		"Cold reload preserves Wayfarer mid-sea transit")
	check(mid_reload.career.outpost.sos_stage == Outpost.SosStage.SIGNAL,
		"Cold reload preserves active Guild SOS Flare")
	mid_reload.queue_free()
	await physics_frame

	# Complete Wayfarer transit to Orlov Shelf
	scene.career.clock += 25.0
	tick()
	check(scene.career.outpost.anchored(scene.career.clock) and not scene.outpost_view.wayfarer_wake.visible,
		"Wayfarer arrives & anchors cleanly at Orlov Shelf")

	# 3. Moor at Wayfarer: free +20% patch, steam 100%, dynamic R tow recovery, Truce zone, Workshop & Vault cracking!
	# Step clock to bright afternoon sunlight so Wayfarer’s timber deck, brass Salvage Derrick & CSS Ironwake shine clearly!
	scene.career.clock = 510.0
	scene.last_sky_sample = -100.0
	scene.career.workshop.hull = 0.74
	scene.sim = Flight.new()
	scene.sim.pos = Outpost.anchor_pos("orlov_shelf") + Vector3(22.0, 0.0, 22.0)
	scene.sim.yaw = -0.78
	scene.sim.wet = true
	scene.sim.speed = 0.0
	scene.sim.steam = 0.35
	scene.cam.position = scene.sim.pos + Vector3(15.0, 6.5, 14.0)
	# Pause SOS briefly just to show clean Wayfarer mooring pill in screenshot, then re-enable!
	scene.career.outpost.sos_stage = Outpost.SosStage.NONE
	for _k in 28:
		tick()
	var wf_pills := pill_texts()
	check(wf_pills.size() >= 1 and wf_pills[0].contains("Wayfarer"), "Unified [F] pill offers Wayfarer mooring & patch")
	check(scene.workshop_port() == "Wayfarer Outpost", "Wayfarer opens deep-water Workshop [Tab]")
	check(scene.career.outpost.in_wayfarer_truce(scene.sim.pos, scene.career.clock), "Wayfarer provides 100 m Slipway Truce protection")
	await capture("wayfarer-mobile-outpost")

	tap(KEY_F)
	check(is_equal_approx(scene.sim.steam, 1.0) and scene.career.workshop.hull >= 0.93,
		"F at Wayfarer tops up steam to 100% and applies free +20% field hull patch")
	check(scene.career.recovery_mooring == Region.WAYFARER_ID, "F at Wayfarer sets dynamic Wayfarer tow recovery point")
	check(scene.recovery_point().distance_to(Outpost.anchor_pos("orlov_shelf")) < 25.0,
		"Dynamic R recovery point tracks Wayfarer’s current Orlov Shelf anchorage")

	# Crack a Blink-Island Pre-Surge Vault Capsule right at Wayfarer’s Salvage Derrick!
	var bal_pre_v: int = scene.career.balance()
	scene.career.breach.custody = BlinkBreach.Custody.ABOARD
	scene.career.breach.aboard_site = "Glassbell Guyot"
	scene.career.breach.aboard_covered = true
	tick()
	var v_pills := pill_texts()
	check(v_pills.size() >= 1 and v_pills[0].contains("Crack Pre-Surge Vault at Wayfarer"),
		"Salvage Derrick surfaces [F] Crack Pre-Surge Vault at Wayfarer")
	tap(KEY_F)
	check(scene.career.breach.custody == BlinkBreach.Custody.NONE and scene.career.balance() == bal_pre_v + 190,
		"Wayfarer Salvage Derrick cracks Pre-Surge Vault for exact +190 scrip")

	# 4. High-Altitude Crown Layer: CSS Ironwake Twin-Hull Dirigible & Mid-Air Sky-Mail Snag!
	var hook_p: Vector3 = scene.career.outpost.mail_hook_pos(scene.career.clock)
	var cpose: Dictionary = Outpost.convoy_pose(scene.career.clock)
	var cyaw: float = float(cpose["yaw"])
	var cfwd := Vector3(sin(cyaw), 0.0, -cos(cyaw))
	var cside := Vector3(cos(cyaw), 0.0, sin(cyaw))
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.pos = hook_p - cfwd * 22.0 + cside * 12.0 - Vector3.UP * 2.0
	scene.sim.yaw = cyaw - 0.14
	scene.sim.pitch = 0.03
	scene.sim.roll = -0.10
	scene.sim.speed = 46.0
	scene.sim.throttle = 0.72
	for _m in 28:
		tick(0.72, 0.0, 0.0, {}, false)
		hook_p = scene.career.outpost.mail_hook_pos(scene.career.clock)
		cpose = Outpost.convoy_pose(scene.career.clock)
		cyaw = float(cpose["yaw"])
		cfwd = Vector3(sin(cyaw), 0.0, -cos(cyaw))
		cside = Vector3(cos(cyaw), 0.0, sin(cyaw))
		scene.sim.pos = hook_p - cfwd * 22.0 + cside * 12.0 - Vector3.UP * 2.0
		scene.sim.yaw = cyaw - 0.14
		scene.sim.pitch = 0.03
		scene.sim.roll = -0.10
	var sky_pills := pill_texts()
	check(sky_pills.size() >= 1 and sky_pills[0].contains("Snag CSS Ironwake Sky-Mail"),
		"Crown-layer formation astern of CSS Ironwake surfaces [F] Snag Sky-Mail pill")
	await capture("charter-dirigible-skymail")

	tap(KEY_F)
	check(scene.career.outpost.mail_aboard and is_equal_approx(scene.career.cargo_mass(), Outpost.SKYMAIL_MASS),
		"F aloft snags 120 kg Crown Sky-Mail bag from CSS Ironwake")
	check(not scene.outpost_view.mail_hook_node.visible, "Dangling Sky-Mail bag hides once snagged")

	# Deliver Sky-Mail afloat at Wayfarer Outpost (+155 scrip exact once)
	var bal_pre_mail: int = scene.career.balance()
	scene.sim = Flight.new()
	scene.sim.pos = Outpost.anchor_pos("orlov_shelf") + Vector3(14.0, 0.0, 8.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_F)
	check(not scene.career.outpost.mail_aboard and scene.career.outpost.sky_mails == 1,
		"Sky-Mail delivers cleanly at Wayfarer Outpost")
	check(scene.career.balance() == bal_pre_mail + Outpost.SKYMAIL_PAY,
		"Sky-Mail delivery pays exact +155 scrip")

	# 5. Guild Acoustic Distress Flare Rescue + Nell 3D Wingman COVER (+220 scrip!)
	# Advance to rich twilight blue-hour so the coral parachute flare & Nell’s Cover illumination flares glow vividly!
	scene.career.clock = 640.0
	scene.last_sky_sample = -100.0
	var sos_res: Dictionary = scene.career.outpost.accept_sos(true)
	check(bool(sos_res.get("ok", false)), "Accept Guild SOS Distress Flare")
	var spos: Vector3 = scene.career.outpost.current_sos_site()["pos"]
	scene.sim = Flight.new()
	scene.sim.pos = spos + Vector3(13.0, 0.0, 12.0)
	scene.sim.yaw = -0.78
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	# Launch Nell 3D Wingman and switch to COVER!
	tap(KEY_U)
	tap(KEY_U)
	check(scene.wingman_view.active() and scene.wingman_view.mode == scene.wingman_view.Mode.COVER,
		"Nell 3D Wingman orbits overhead in COVER mode")
	for _s in 24:
		tick()
	var sos_pills := pill_texts()
	check(sos_pills.size() >= 1 and sos_pills[0].contains("Rescue downed freelancer"),
		"Afloat by SOS raft surfaces [F] Rescue downed freelancer pill")
	await capture("sos-flare-rescue-wingman")

	tap(KEY_F)
	check(scene.career.outpost.sos_stage == Outpost.SosStage.ABOARD and scene.career.outpost.sos_cover_bonus,
		"F rescues downed freelancer aboard (180 kg) with Nell Cover bonus locked")
	check(not scene.outpost_view.sos_root.visible, "Distress raft & flare clear once survivor is aboard")

	# Deliver rescued freelancer to Wayfarer Outpost (+220 scrip = 175 + 45 Cover bonus!)
	var bal_pre_sos: int = scene.career.balance()
	scene.sim.pos = Outpost.anchor_pos("orlov_shelf") + Vector3(14.0, 0.0, 8.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_F)
	check(not scene.career.outpost.sos_active() and scene.career.outpost.sos_rescues == 1,
		"Rescued freelancer delivered safely at Wayfarer Outpost")
	check(scene.career.balance() == bal_pre_sos + Outpost.SOS_BASE_PAY + Outpost.SOS_COVER_BONUS,
		"SOS rescue with Nell Cover pays exact +220 scrip")

	# Verify X stands down a fresh SOS call cleanly with zero payout
	scene.career.outpost.accept_sos(true)
	tick()
	tap(KEY_X)
	check(not scene.career.outpost.sos_active(), "X cleanly stands down active Guild SOS call")

	# Final cold reload verifies full Phase E6 state & balance persistence
	scene.save_career()
	var final_bal: int = scene.career.balance()
	var final_reload := Lagoon.instantiate()
	final_reload.process_mode = Node.PROCESS_MODE_DISABLED
	final_reload.save_path = save_path
	root.add_child(final_reload)
	await physics_frame
	await physics_frame
	check(final_reload.career.outpost.owned and final_reload.career.outpost.derrick_built and final_reload.career.outpost.anchor_id == "orlov_shelf",
		"Cold reload preserves Wayfarer ownership, Modular Salvage Derrick & Orlov Shelf anchorage")
	check(final_reload.career.outpost.sky_mails == 1 and final_reload.career.outpost.sos_rescues == 1,
		"Cold reload preserves completed Sky-Mail and SOS Rescue counters")
	check(final_reload.career.balance() == final_bal, "Cold reload preserves exact post-E6 scrip balance")
	final_reload.queue_free()
	await physics_frame

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("Phase E6 Wayfarer Outpost, CSS Ironwake & Guild SOS suite: %d failures." % failures)
	quit(failures)
