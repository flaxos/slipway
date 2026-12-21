extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Charter = Career.Charter
const Region = Career.Region
const Service = Career.Service
const Survey = Career.Survey
const Passage = Career.Passage
const Salvage = Career.Lanterns
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://ux-clarity-%d.json" % OS.get_process_id()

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

func first_pill() -> Button:
	var row: HBoxContainer = scene.cockpit_hud.pills_row
	return row.get_child(0) as Button if row.get_child_count() > 0 else null

func pill_texts() -> Array[String]:
	var out: Array[String] = []
	for child in scene.cockpit_hud.pills_row.get_children():
		if child is Button:
			out.append(child.text)
	return out

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame

	# 1. Minute-1 clarity at Barnacle Jack's: unmistakable [F] pill, beacon ring, clean layout
	tick()
	var pills := pill_texts()
	check(pills.size() >= 1 and pills[0].contains("[F]") and pills[0].contains("Load 480 kg"), "Opening frame shows unmistakable [F] Load supplies pill")
	check(scene.target_ring.visible, "Docking target ring visible at Barnacle Jack’s")
	check(scene.cockpit_hud.compass_panel.visible and scene.cockpit_hud.instruments_panel.visible, "Compass and cockpit instruments visible")
	check(scene.control_hint.text.contains("F Interact") and scene.control_hint.text.contains("J Board"), "Footer surfaces F Interact and J Board")
	if not capture_dir.is_empty():
		await process_frame
		var top_left: Rect2 = scene.hud_panel.get_global_rect()
		var compass: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var instr: Rect2 = scene.cockpit_hud.instruments_panel.get_global_rect()
		var ctrl: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(not top_left.intersects(compass), "Top-left mission card clears top-center compass")
		check(not ctrl.intersects(instr), "Controls footer clears bottom-right instruments")
		check(instr.end.x <= 1280 and instr.end.y <= 720, "Instruments fit inside 1280×720")
	await capture("jack-opening-hud")

	# Clicking the primary HUD pill executes the F load action
	var load_btn := first_pill()
	check(load_btn != null, "Primary action pill is a clickable button")
	if load_btn != null:
		load_btn.pressed.emit()
	tick()
	check(scene.career.leg == Career.Leg.CROWN_RUN and scene.career.cargo_mass() == 480.0, "Clicking the [F] pill loads supplies for Crown Relay")
	check(scene.cockpit_hud.cargo_badge.visible and scene.cockpit_hud.cargo_badge.text.contains("480 kg"), "Cargo badge appears in top header")

	# 2. Live approach coaching (Crown Relay altitude coach, then ready window)
	scene.sim.wet = false
	scene.sim.speed = 38.0
	scene.sim.pos = Career.CROWN + Vector3(0, -30.0, 95.0)
	scene.sim.yaw = 0.0
	tick()
	check(scene.cockpit_hud.coach_panel.visible and scene.cockpit_hud.coach_label.text.contains("8–58 m"), "Low approach to Crown Relay shows altitude coaching")
	scene.sim.pos = Career.CROWN + Vector3(0, 0.0, 50.0)
	tick()
	pills = pill_texts()
	check(pills.size() >= 1 and pills[0].contains("[F]") and pills[0].contains("Lower the supply crate"), "Valid Crown Relay window shows [F] Lower the supply crate pill")
	await capture("crown-ready-hud")
	tap(KEY_F)
	check(scene.career.leg == Career.Leg.GROTTO_RUN and scene.career.scrip == 90, "Crown handoff settles and advances to Wren’s")

	# Water speed coaching approaching Wren's Grotto
	scene.sim.wet = true
	scene.sim.speed = 18.0
	scene.sim.pos = Career.GROTTO + Vector3(-28, 0, 26)
	scene.sim.yaw = 0.7
	tick()
	check(scene.cockpit_hud.coach_panel.visible and scene.cockpit_hud.coach_label.text.contains("43 km/h"), "Fast water approach shows speed coaching")
	scene.sim.speed = 4.0
	tick()
	pills = pill_texts()
	check(pills.size() >= 1 and pills[0].contains("Fit the new lift regulator"), "Slow arrival at Wren’s surfaces regulator fit pill")
	tap(KEY_F)
	check(scene.career.leg == Career.Leg.LANTERNS_OFFER and scene.career.lift_working, "Regulator installed via F")

	# 3. Clickable + arrow-navigable board at Wren's
	scene.sim.speed = 0.0
	scene.sim.throttle = 0.0
	tick()
	tap(KEY_J)
	check(scene.board_view.visible and not scene.cockpit_hud.action_tray.visible, "Opening board hides bottom action tray cleanly")
	if not capture_dir.is_empty():
		await process_frame
		check(scene.board_view.get_global_rect().end.y <= 720, "Lanterns board fits within 1280×720")
	await capture("wrens-lanterns-board")
	scene.board_view.rows[1].pressed.emit()
	tick()
	check(scene.career.leg == Career.Leg.BLINK_RUN and not scene.board_view.visible, "Clicking Lanterns row accepts mission and closes board")

	# Night Watch clickable board & quick actions
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lanterns.custody = Salvage.Custody.DELIVERED
	scene.career.clock = 242.0
	scene.sim.pos = Career.GROTTO + Vector3(-18, 0, 10)
	scene.sim.speed = 0.0
	tick()
	tap(KEY_J)
	check(scene.board_view.visible and scene.board_view.quick_bar.visible and scene.board_view.quick_bar.get_child_count() >= 2, "Night Watch offers clickable route quick-action buttons")
	if not capture_dir.is_empty():
		await process_frame
		check(scene.board_view.get_global_rect().end.y <= 720, "Shared Wren’s board fits within 1280×720")
	await capture("wrens-clickable-board")
	# Click Lampwick mail row directly
	scene.board_view.rows[2].pressed.emit()
	tick()
	check(scene.career.charter.accepted == Charter.MAIL, "Clicking Lampwick mail row loads the charter")
	tap(KEY_ESCAPE)

	# 4. Post-handoff cooldown protects against accidental Bellwater pickup on double-tap F, then unified F runs Bellwater packet
	scene.sim.pos = Charter.HARBOR + Vector3(16, 0, 10)
	scene.sim.wet = true
	scene.sim.speed = 3.0
	tick()
	tap(KEY_F)
	check(scene.career.charter.accepted == Charter.NONE and scene.career.charter.total_paid == 65, "Lampwick mail delivered via F")
	tap(KEY_F)
	check(scene.career.packet == Career.Packet.AVAILABLE, "Immediate double-tap F does not accidentally accept unrelated Bellwater packet")
	for i in 30:
		tick()
	pills = pill_texts()
	check(pills.size() >= 1 and pills[0].contains("[F]") and pills[0].contains("Bellwater packet"), "After brief cooldown, [F] pill offers Bellwater packet")
	tap(KEY_F)
	check(scene.career.packet == Career.Packet.OUTBOUND, "Unified F accepts Bellwater packet at Lampwick")
	scene.sim.pos = Region.BELLWATER
	scene.sim.speed = 2.0
	for i in 25:
		tick()
	tap(KEY_F)
	check(scene.career.packet == Career.Packet.REPLY, "Unified F hands over packet at Bellwater")
	scene.sim.pos = Charter.HARBOR + Vector3(16, 0, 10)
	for i in 25:
		tick()
	tap(KEY_F)
	check(scene.career.packet == Career.Packet.COMPLETE and scene.career.scrip == 90 + Career.PACKET_PAY, "Unified F settles Bellwater reply at Lampwick")

	# 5. Unified F for public slip service (Needlehaven)
	scene.sim.pos = Region.NEEDLEHAVEN
	scene.sim.speed = 1.0
	scene.sim.steam = 0.25
	for i in 25:
		tick()
	pills = pill_texts()
	check(pills.size() >= 1 and pills[0].contains("[F]") and pills[0].contains("Needlehaven"), "Public slip surfaces [F] Moor & top up steam pill")
	tap(KEY_F)
	check(scene.sim.steam >= 0.999 and scene.career.recovery_mooring == Region.NEEDLEHAVEN_ID, "Unified F tops up steam and sets public slip recovery")

	# 6. Unified F for Far Lantern survey (was Z-only)
	scene.career.service.accept(Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.passage.owned = true
	scene.career.passage.delivered_to_wren = true
	scene.career.passage.berth = Passage.WREN
	scene.career.passage.pos = Passage.WREN_POS
	scene.career.escort.stores_open = true
	scene.career.survey.assign(Survey.Job.FINALE, Survey.Crew.IONA, scene.career.clock - 40.0)
	scene.sim.pos = Region.RAFT_DESK
	scene.sim.speed = 1.0
	scene.sim.wet = true
	for i in 25:
		tick()
	pills = pill_texts()
	check(pills.size() >= 1 and pills[0].contains("[F]") and pills[0].contains("survey folio"), "Far Lantern desk surfaces unified [F] survey pill")
	tap(KEY_F)
	check(scene.career.survey.stage == Survey.Stage.RETURN, "Unified F exchanges Far Lantern folio")
	scene.sim.pos = Service.STAFF_SLIP
	for i in 25:
		tick()
	tap(KEY_F)
	check(scene.career.survey.finished(), "Unified F logs Far Lantern return at Iona’s slip")

	# 7. Unified F for Cormorant mooring + airship cockpit HUD
	scene.career.passage.boat_id = Service.ALBATROSS
	scene.career.passage.berth = ""
	scene.career.passage.pos = Passage.WREN_POS + Vector3(0, 0, 2)
	scene.career.passage.yaw = Passage.WREN_YAW
	scene.career.passage.speed = 0.8
	scene.career.passage.heave = 0.0
	scene.mast_target = Passage.WREN
	tick()
	pills = pill_texts()
	check(pills.size() >= 1 and pills[0].contains("Moor at Wren"), "Cormorant near mast shows [F / U] Moor pill")
	await capture("cormorant-cockpit")
	tap(KEY_F)
	check(scene.career.passage.moored() and scene.career.passage.berth == Passage.WREN, "Unified F moors Cormorant cleanly")

	# Release back to boat for postcard + Kiln quay capture
	tap(KEY_B)
	check(not scene.career.passage.occupied(), "Lowered back to flying boat")
	scene.career.kiln.start()
	scene.career.kiln.deliver(scene.career.clock - Career.Kiln.REBUILD_SECONDS - 5.0)
	scene.sim.pos = Region.KILN_SLIP + Vector3(0, 0, 8)
	scene.sim.yaw = 0.0
	scene.sim.speed = 0.0
	scene.career.clock = 248.0
	for i in 40:
		tick()
	await capture("kiln-quay-hud")

	# 8. Postcard cleanly hides all cockpit clusters, target ring and world signs
	tap(KEY_C)
	tick()
	check(not scene.hud_panel.visible and not scene.cockpit_hud.compass_panel.visible
		and not scene.cockpit_hud.instruments_panel.visible and not scene.cockpit_hud.controls_panel.visible
		and not scene.cockpit_hud.action_tray.visible and not scene.target_ring.visible,
		"Postcard mode cleanly hides all HUD clusters and target ring")
	var any_sign_visible := false
	for entry in scene.world_signs:
		if is_instance_valid(entry["node"]) and entry["node"].modulate.a > 0.01:
			any_sign_visible = true
	check(not any_sign_visible, "Postcard mode fades out all floating world signs")
	tap(KEY_C)
	tick()
	check(scene.hud_panel.visible and scene.cockpit_hud.compass_panel.visible and scene.cockpit_hud.instruments_panel.visible,
		"Exiting Postcard restores full cockpit HUD")

	for player in scene.audio_cues.cues.values():
		player.stop()
	DirAccess.remove_absolute(save_path)
	scene.free()
	await process_frame
	print("UX clarity suite: %d failures." % failures)
	quit(0 if failures == 0 else 1)
