extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const RadioCard = preload("res://game/radio_card.gd")
const Region = Career.Region
const Service = Career.Service
const Shift = Career.NightShift
const Kiln = Career.Kiln
const Tether = Career.Lanterns
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://living-kiln-%d.json" % OS.get_process_id()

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

func test_radio_and_legacy_saves() -> void:
	for id in ["jack", "wren", "iona", "ada", "mara", "nell", "plover"]:
		var p := RadioCard.parse_speaker("%s: Test harbour transmission." % id.capitalize())
		check(p.get("id", "") == id and p.get("line", "") == "Test harbour transmission.",
			"RadioCard parses speaker prefix for " + id)
	check(RadioCard.parse_speaker("Hard strike. Cargo kept.").is_empty(),
		"RadioCard ignores non-character system toasts")

	# Pre-P4 v2 Night Shift saves (missing ridge_kit and ferry_called_at)
	var base := Career.new()
	base.leg = Career.Leg.COMPLETE
	base.lift_working = true
	base.lanterns.custody = Tether.Custody.DELIVERED
	base.service.accept(Service.Route.LEE)
	base.service.bring_home()
	base.passage.owned = true
	base.passage.caught_underway = true
	base.passage.delivered_to_wren = true
	base.passage.berth = Career.Passage.WREN
	base.passage.pos = Career.Passage.WREN_POS
	base.passage.yaw = Career.Passage.WREN_YAW
	base.escort.accept(Career.Escort.Route.LEE)
	base.escort.traveled = base.escort.route_length()
	base.escort.truce_seen = true
	base.escort.stage = Career.Escort.Stage.SAFE_RETURN
	base.escort.debrief()
	base.survey.home_watch = Career.Survey.Crew.IONA
	base.clock = 210.0
	base.kiln.start()
	base.kiln.deliver(170.0)
	var legacy_offer: Dictionary = base.record()
	legacy_offer["kiln_night_shift"].erase("ridge_kit")
	legacy_offer["kiln_night_shift"].erase("ferry_called_at")
	var c_offer := Career.new()
	check(c_offer.restore(legacy_offer) and not c_offer.night_shift.ridge_kit and not c_offer.night_shift.ferry_called(),
		"Pre-P4 OFFER save restores cleanly with ferry still holding outside")

	base.night_shift.stage = Shift.Stage.COMPLETE
	base.night_shift.tow.custody = Tether.Custody.DELIVERED
	var legacy_done: Dictionary = base.record()
	legacy_done["kiln_night_shift"].erase("ridge_kit")
	legacy_done["kiln_night_shift"].erase("ferry_called_at")
	var c_done := Career.new()
	check(c_done.restore(legacy_done) and c_done.night_shift.ferry_home(c_done.clock),
		"Pre-P4 COMPLETE save upgrades cleanly so Mara's ferry is already home at the walkway")

func setup_evening_scene(for_capture := false) -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await process_frame
		await process_frame
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame
	if not for_capture:
		return

func seed_kiln_evening() -> void:
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Tether.Custody.DELIVERED
	scene.career.service = Service.new()
	scene.career.service.accept(Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.passage.owned = true
	scene.career.passage.caught_underway = true
	scene.career.passage.delivered_to_wren = true
	scene.career.passage.berth = Career.Passage.WREN
	scene.career.passage.pos = Career.Passage.WREN_POS
	scene.career.passage.yaw = Career.Passage.WREN_YAW
	scene.career.escort.accept(Career.Escort.Route.LEE)
	scene.career.escort.traveled = scene.career.escort.route_length()
	scene.career.escort.truce_seen = true
	scene.career.escort.stage = Career.Escort.Stage.SAFE_RETURN
	scene.career.escort.debrief()
	scene.career.survey.home_watch = Career.Survey.Crew.IONA
	scene.career.scrip = 340
	scene.career.clock = 216.0  # golden late afternoon / dusk, South Shoulder open (216 % 90 = 36 < 60, hour ~17.4)
	scene.career.kiln.start()
	scene.career.kiln.deliver(160.0)
	scene.career.night_shift = Shift.new()
	scene.sim = Flight.new()
	scene.sim.pos = Service.STAFF_SLIP
	scene.sim.yaw = -2.05
	scene._kiln_ferry_announced = false
	scene._kiln_visit_zone = false
	scene._kiln_cold_hailed = false
	tick()

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_radio_and_legacy_saves()

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	# 1. Verify Barnacle Jack's opening quayside card & non-overlap layout at 1280x720
	await setup_evening_scene()
	for _i in 6:
		tick()
	var card = scene.cockpit_hud.radio_card
	check(card.visible and card.current_speaker == "jack",
		"Fresh start at Barnacle Jack's displays Jack's styled Quayside Radio Card")
	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		var card_rect: Rect2 = card.get_global_rect()
		var comp_rect: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var inst_rect: Rect2 = scene.cockpit_hud.instruments_panel.get_global_rect()
		check(card_rect.position.x > comp_rect.end.x + 20.0,
			"Radio Card clears top-center compass (%.0f > %.0f)" % [card_rect.position.x, comp_rect.end.x])
		check(card_rect.end.y < inst_rect.position.y - 40.0,
			"Radio Card clears bottom-right instruments (%.0f < %.0f)" % [card_rect.end.y, inst_rect.position.y])
		check(card_rect.end.x <= 1280.0, "Radio Card stays inside 1280px viewport (%.0f)" % card_rect.end.x)
	# Dismiss button & postcard hiding
	card.dismiss_btn.pressed.emit()
	tick()
	check(not card.visible, "Clicking dismiss closes Radio Card")

	# 2. Seed Kiln Bay evening at Wren's: Cinder Bell holding outside, walkway dark, two craft choices
	seed_kiln_evening()
	check(Kiln.south_open(scene.career.clock), "Evening preview clock opens daylight South Shoulder window")
	var bay = scene.kiln_bay
	check(bay.ferry_vessel.visible and bay.ferry_vessel.position.distance_to(bay.FERRY_HOLD) < 1.5,
		"Mara's ferry Cinder Bell visibly holds outside the caldera while slip is cold")
	check(not bay.ferry_walkway_lights.visible, "Ferry walkway lights remain dark while recovery slip is cold")
	check(not bay.ferry_crew[0].visible, "Ferry crew/passengers stay aboard before the slip comes alive")

	# Open Kiln Bay board at Wren's -> verify both Albatross & Moth approaches presented
	press_once(KEY_J)
	press_once(KEY_8)
	check(scene.board_mode == "kiln", "J -> 8 opens Kiln Bay Night Shift briefing")
	var saw_albatross_opt := false
	var saw_moth_opt := false
	for btn in scene.board_view.rows:
		if btn.visible:
			if btn.text.contains("Albatross") and btn.text.contains("west pilot lights"):
				saw_albatross_opt = true
			if btn.text.contains("Moth") and btn.text.contains("South Shoulder"):
				saw_moth_opt = true
	check(saw_albatross_opt and saw_moth_opt, "Kiln Bay board puts Mara's ferry crisis up with both Albatross & Moth paths")
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		var hud_rect: Rect2 = scene.hud_panel.get_global_rect()
		var kb_rect: Rect2 = scene.board_view.get_global_rect()
		check(kb_rect.position.y >= hud_rect.end.y + 4.0,
			"Kiln board sits cleanly below top-left HUD card (%.0f >= %.0f)" % [kb_rect.position.y, hud_rect.end.y])
	await capture("kiln-evening-board")

	# Pressing 2 while in Albatross warns cleanly without starting Moth's job
	press_once(KEY_2)
	check(scene.career.night_shift.stage == Shift.Stage.OFFER and scene.flash_text.contains("Swap boats"),
		"Choosing Moth's ridge run in Albatross prompts craft swap without corrupting state")
	press_once(KEY_ESCAPE)

	# 3. Approach A: Swap to Moth -> accept Express Hoist Relay over South Shoulder!
	press_once(KEY_K)
	press_once(KEY_2)
	check(scene.career.service.active == Service.MOTH, "Swapped to Moth at Iona's slip")
	press_once(KEY_J)
	press_once(KEY_8)
	press_once(KEY_2)
	check(scene.career.night_shift.stage == Shift.Stage.PARTS and scene.career.night_shift.ridge_kit
		and is_equal_approx(scene.career.cargo_mass(), 85.0) and scene.chart_south,
		"Moth loads 85 kg express hoist relay and charts South Shoulder")
	check(card.visible and card.current_speaker == "mara",
		"Accepting Moth ridge run fires Mara's Radio Card")

	# Verify cold reload mid-ridge-run preserves Moth + ridge_kit + cargo
	scene.no_save = false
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
	check(scene.career.service.active == Service.MOTH and scene.career.night_shift.stage == Shift.Stage.PARTS
		and scene.career.night_shift.ridge_kit and is_equal_approx(scene.career.cargo_mass(), 85.0),
		"Mid-ridge-run cold reload preserves Moth, ridge_kit, and 85 kg cargo")

	# Fly near caldera mouth -> trigger Mara's cold-slip hail from Cinder Bell & capture holding outside
	scene.sim.pos = Vector3(845.0, 26.0, -242.0)
	scene.sim.yaw = 1.68
	scene.sim.wet = false
	scene.sim.speed = 34.0
	scene.sim.throttle = 0.55
	scene.career.clock = 242.0  # rich golden-apricot evening dusk light!
	for _i in 12:
		tick(0.0, 0.0, 0.0)
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "mara"
		and scene.cockpit_hud.radio_card.current_line.contains("Cinder Bell"),
		"Approaching cold Kiln Bay triggers Mara's radio hail from Cinder Bell outside the mouth")
	await capture("ferry-holding-outside", Vector3(712.0, 12.0, -172.0), scene.kiln_bay.FERRY_HOLD + Vector3(12, 2.5, -14))

	# Taxi Moth to Ada's quay & deliver express hoist relay -> wakes slip + calls Cinder Bell!
	var scrip_before: int = scene.career.scrip
	scene.sim = Flight.new()
	scene.sim.pos = Region.KILN_SLIP + Vector3(0.0, 0.0, 4.0)
	scene.sim.yaw = -0.35
	tick()
	var found_relay_pill := false
	for child in scene.cockpit_hud.pills_row.get_children():
		if child is Button and child.text.contains("Deliver hoist relay to Ada"):
			found_relay_pill = true
	check(found_relay_pill, "At Ada's quay, Moth sees [F] Deliver hoist relay to Ada pill")
	press_once(KEY_F)
	check(scene.career.scrip == scrip_before + 125 and scene.career.night_shift.commissioned()
		and scene.career.night_shift.ferry_called(),
		"Moth hoist relay pays +125, commissions harbour, and calls Cinder Bell inside")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "ada",
		"Hoist activation pops Ada's quayside Radio Card")
	# Idempotent second F press cannot pay twice
	press_once(KEY_F)
	check(scene.career.scrip == scrip_before + 125, "Relay handoff pays exactly once")
	check(scene.kiln_bay.ferry_walkway_lights.visible, "Lit Ferry Walkway lanterns switch ON when slip wakes")

	# Advance 12s (mid-homecoming): verify Cinder Bell steaming through caldera mouth
	for _i in 60 * 12:
		tick()
	var mid_x: float = scene.kiln_bay.ferry_vessel.position.x
	check(mid_x > 870.0 and mid_x < 1105.0,
		"Cinder Bell actively steams inside the caldera mouth (x = %.1f)" % mid_x)
	await capture("ferry-steaming-in", Vector3(1062.0, 14.0, -214.0), scene.kiln_bay.ferry_vessel.position + Vector3(8, 2.5, -6))

	# Advance remaining 14s (homecoming complete): moored, gangplank lowered, 4 crew on lit walkway, Mara's homecoming card!
	for _i in 60 * 14:
		tick()
	bay = scene.kiln_bay
	check(scene.career.night_shift.ferry_home(scene.career.clock), "Cinder Bell completes homecoming on shared clock")
	check(bay.ferry_vessel.position.distance_to(bay.FERRY_BERTH) < 1.2,
		"Cinder Bell moors accurately alongside the Lit Ferry Walkway")
	check(absf(bay.ferry_gangplank.rotation.z) < 0.12,
		"Cinder Bell lowers her timber gangplank onto the walkway (rot %.2f)" % bay.ferry_gangplank.rotation.z)
	var crew_visible := 0
	for m in bay.ferry_crew:
		if m.visible:
			crew_visible += 1
	check(crew_visible == 4, "All 4 ferry crew & passengers step onto the lit walkway (%d/4)" % crew_visible)
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "mara"
		and scene.cockpit_hud.radio_card.current_line.contains("working again"),
		"Homecoming fires Mara's celebration Radio Card")
	await capture("kiln-walkway-homecoming", Vector3(1148.0, 8.8, -252.0), bay.FERRY_WALKWAY + Vector3(-2.0, 2.0, 4.0))

	# 4. Cold reload + return visit: ferry & crew persist on walkway, Mara greets you on return!
	scene.sim.pos = Service.STAFF_SLIP  # return to Wren's first
	scene.save_career()
	var saved_scrip: int = scene.career.scrip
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
	check(scene.career.night_shift.ferry_home(scene.career.clock) and scene.career.scrip == saved_scrip,
		"Cold reload preserves Mara's homecoming state with no duplicate payout")
	check(scene.kiln_bay.ferry_walkway_lights.visible and scene.kiln_bay.ferry_crew[0].visible
		and scene.kiln_bay.ferry_vessel.position.distance_to(scene.kiln_bay.FERRY_BERTH) < 1.2,
		"On reload, Cinder Bell, lit walkway and ferry crew stay waiting at Kiln Bay")

	# Fly back into Kiln Bay on a subsequent visit -> verify Mara's return greeting & fresh work offered
	scene.sim.pos = Region.KILN_SLIP + Vector3(-160.0, 12.0, 10.0)
	scene.sim.wet = false
	tick()
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "mara"
		and scene.cockpit_hud.radio_card.current_line.contains("Welcome back"),
		"Returning to living Kiln Bay triggers Mara's warm return-visit Radio Card")

	# 5. Approach B: Albatross west-pilot-light path ALSO wakes the slip & calls Cinder Bell on condenser delivery!
	scene.no_save = true
	seed_kiln_evening()
	check(scene.career.service.active == Service.ALBATROSS, "Albatross starts evening fixture at Wren's")
	press_once(KEY_J)
	press_once(KEY_8)
	press_once(KEY_1)
	check(scene.career.night_shift.stage == Shift.Stage.PARTS and not scene.career.night_shift.ridge_kit
		and is_equal_approx(scene.career.cargo_mass(), 480.0),
		"Albatross takes 480 kg boiler parts through the west pilot lights")
	scene.sim.pos = Region.KILN_SLIP
	tick()
	press_once(KEY_F)
	check(scene.career.night_shift.stage == Shift.Stage.RECOVERY_OFFER and not scene.career.night_shift.ferry_called(),
		"Albatross boiler parts wake the recovery offer before condenser handoff")
	press_once(KEY_J)
	press_once(KEY_8)
	press_once(KEY_3)
	check(scene.career.night_shift.stage == Shift.Stage.RECOVERY, "Mara sets lee condenser cradle for Albatross")
	scene.career.night_shift.tow.pod = Region.KILN_SLIP + Vector3(-6.0, 0.0, 0.0)
	scene.career.night_shift.tow.hook(scene.sim.pos)
	tick()
	press_once(KEY_F)
	check(scene.career.night_shift.stage == Shift.Stage.FOLIO and scene.career.night_shift.ferry_called(),
		"Albatross condenser handoff wakes the hoist and calls Cinder Bell straight into Kiln Bay")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("P4 living Kiln & radio suite: %d failures." % failures)
	quit(1 if failures > 0 else 0)
