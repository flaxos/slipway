extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Region = preload("res://game/region.gd")
const Service = preload("res://game/grotto_service.gd")
const Workshop = preload("res://game/workshop.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const Clipper = preload("res://game/clipper_fleet.gd")
const Regatta = preload("res://game/regatta.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://regatta-postcards-%d.json" % OS.get_process_id()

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

func seed_e5_hub(c: Career) -> void:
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
	c.scrip = 720
	c.clock = 218.0

func test_save_migration_and_validation() -> void:
	var c := Career.new()
	seed_e5_hub(c)
	var pre_e5: Dictionary = c.record()
	pre_e5.erase("regatta")
	var restored := Career.new()
	check(restored.restore(pre_e5) and not restored.regatta.gannet_owned and restored.regatta.postcards.is_empty(),
		"Pre-E5 v2 save restores cleanly without regatta block")

	var bad_unowned := c.record()
	bad_unowned["regatta"]["gannet_active"] = true
	check(not Career.new().restore(bad_unowned), "Rejects piloting Gannet Mk.II when not owned")

	var bad_dual := c.record()
	bad_dual["clipper_fleet"]["sovereign_active"] = true
	bad_dual["regatta"]["gannet_owned"] = true
	bad_dual["regatta"]["gannet_active"] = true
	check(not Career.new().restore(bad_dual), "Rejects simultaneous Sovereign-6 and Gannet Mk.II active helm")

	var bad_course := c.record()
	bad_course["regatta"]["medals"] = {"phantom_cup": "gold"}
	check(not Career.new().restore(bad_course), "Rejects unknown regatta course id in medals")

	var bad_medal := c.record()
	bad_medal["regatta"]["medals"] = {"lagoon_sprint": "platinum"}
	check(not Career.new().restore(bad_medal), "Rejects invalid medal tier")

	var bad_landmark := c.record()
	bad_landmark["regatta"]["postcards"] = ["atlantis"]
	check(not Career.new().restore(bad_landmark), "Rejects unknown landmark id in postcards")

	var bad_spend := c.record()
	bad_spend["regatta"]["spent_regatta"] = 9999
	check(not Career.new().restore(bad_spend), "Rejects save where regatta spend exceeds gross income")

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

	seed_e5_hub(scene.career)
	scene.no_save = false
	scene.sim = Flight.new()
	scene.sim.pos = Career.HOME + Vector3(-4.0, 0.0, 2.0)
	scene.sim.yaw = -0.35
	scene.sync_workshop_visuals()
	tick()

	# 1. Open The Bent Prop Tavern (T) -> Verdigris Cup & Postcards (6)
	tap(KEY_T)
	check(scene.board_mode == "tavern", "T opens The Bent Prop Tavern at Barnacle Jack’s")
	tap(KEY_6)
	check(scene.board_mode == "regatta", "6 opens The Verdigris Cup & Postcard Logbook board")
	if not capture_dir.is_empty():
		await process_frame
		var br: Rect2 = scene.board_view.get_global_rect()
		var cr: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(br.end.x <= 1280 and br.end.y <= cr.position.y + 4.0,
			"Regatta board fits cleanly above controls footer at 1280×720")
	await capture("regatta-board")

	# 2. Commission Gannet Mk.II Skimmer (-290 scrip) & verify Racing Slip visual + livery sync
	var bal_before: int = scene.career.balance()
	tap(KEY_3)
	check(scene.career.regatta.gannet_owned, "3 commissions Gannet Mk.II Skimmer")
	check(scene.career.balance() == bal_before - Regatta.GANNET_COST,
		"Commissioning Gannet Mk.II deducts exact 290 scrip")
	tap(KEY_ESCAPE)
	tick()
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.speaker_label.text.contains("SERA"),
		"Captain Sera radio card announces Gannet Mk.II delivery")
	check(scene.regatta_view.slip_root.visible and scene.regatta_view.gannet_parked.visible,
		"Moored Gannet Mk.II visibly floats at Jack’s Racing Slip once owned")
	check(scene.propellers.size() == 3 and scene.gannet_propellers.size() == 1,
		"Propeller arrays isolated: 3 small-boat hubs + 1 Gannet Mk.II 4-blade hub")

	# 3. Taxi to Jack's Racing Slip & board via unified F (zero duplication!)
	scene.sim.pos = Region.GANNET_SLIP + Vector3(8.0, 0.0, 3.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	var slip_pills := pill_texts()
	check(slip_pills.size() >= 1 and slip_pills[0].contains("Board Gannet Mk.II"),
		"Unified [F] pill offers to board Gannet Mk.II at Jack’s Racing Slip")
	tap(KEY_F)
	check(scene.career.regatta.gannet_active, "F at Jack’s Racing Slip boards Gannet Mk.II")
	check(scene.gannet_model.visible and not scene.albatross_model.visible and not scene.moth_model.visible and not scene.sovereign_model.visible,
		"Gannet Mk.II Blender model visible while other airframes hidden")
	check(not scene.regatta_view.gannet_parked.visible,
		"Racing Slip Gannet hides when player pilots her (zero craft duplication)")

	# Verify mutual exclusion between Sovereign-6 and Gannet Mk.II
	scene.toggle_sovereign_helm()
	tick()
	check(scene.career.clipper.sovereign_active and not scene.career.regatta.gannet_active,
		"Boarding Sovereign-6 automatically releases Gannet Mk.II helm")
	scene.toggle_gannet_helm()
	tick()
	check(scene.career.regatta.gannet_active and not scene.career.clipper.sovereign_active,
		"Boarding Gannet Mk.II automatically releases Sovereign-6 helm")

	# Verify Gannet flight physics tuning & prop spin
	var prop_z0: float = scene.gannet_propellers[0].rotation.z
	tick(1.0, 0.0, 0.0, {}, false)
	check(is_equal_approx(scene.sim.hull_mass, 2450.0) and is_equal_approx(scene.sim.wing_area, 34.0),
		"Gannet Mk.II applies lightweight float-racer hull mass & wing area")
	check(scene.sim.turn_scale >= 1.23 and scene.sim.max_speed >= 82.0,
		"Gannet Mk.II applies sharp racing roll authority and high top speed")
	check(scene.gannet_propellers[0].rotation.z > prop_z0, "Gannet Mk.II 4-blade nose prop spins smoothly")
	check(scene.cockpit_hud.craft_badge.text.contains("GANNET"), "HUD header shows active craft GANNET MK.II")

	# 4. Launch Verdigris Cup — Lagoon Sprint (T -> 6 -> 1)
	scene.sim = Flight.new()
	scene.sim.pos = Career.HOME + Vector3(-4.0, 0.0, 2.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_T)
	tap(KEY_6)
	tap(KEY_1)
	check(scene.career.regatta.racing() and scene.career.regatta.active_course == "lagoon_sprint",
		"Lagoon Sprint launches cleanly from Regatta board")
	check(scene.regatta_view.race_root.visible and scene.regatta_view.pace_racer.visible,
		"Checkered racing pylons, golden aerial hoop & Captain Sera pace-plane visible during race")
	check(not scene.target_ring.visible, "Default docking ring hides while 3D pylon hoop guides race")

	# Frame heroic mid-flight shot slicing toward Gate 1 & Sera's pace-plane!
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.pos = Vector3(-4.0, 24.5, -142.0)
	scene.sim.yaw = 0.04
	scene.sim.pitch = 0.03
	scene.sim.roll = -0.14
	scene.sim.speed = 66.0
	scene.sim.throttle = 0.92
	for _i in 28:
		tick(0.92, 0.0, 0.0, {}, false)
		scene.sim.pos = Vector3(-4.0, 24.5, -142.0)
		scene.sim.yaw = 0.04
		scene.sim.pitch = 0.03
		scene.sim.roll = -0.14
	scene.career.regatta.elapsed = 11.2
	scene.regatta_view.sync(scene.career.regatta, scene.career.clock, DT)
	tick(0.92, 0.0, 0.0, {}, false)
	await capture("gannet-regatta-gate")

	# Fly through all 5 gates in Gold time (< 68s)
	var bal_pre_race: int = scene.career.balance()
	var gates: Array = scene.career.regatta.current_gates()
	check(gates.size() == 5, "Lagoon Sprint has 5 authored gates")
	scene.career.regatta.elapsed = 42.0
	for i in gates.size():
		var gpos: Vector3 = gates[i]
		scene.sim.pos = gpos
		scene.sim.wet = false
		scene.sim.speed = 68.0
		tick(0.85, 0.0, 0.0, {}, false)
		if i < gates.size() - 1:
			check(scene.career.regatta.gate_index == i + 1, "Passing gate %d advances gate_index" % (i + 1))
	check(not scene.career.regatta.racing(), "Final gate finishes Verdigris Cup race cleanly")
	check(scene.career.regatta.races_finished == 1, "Completed race counter increments")
	check(scene.career.regatta.medals.get("lagoon_sprint", "") == "gold", "Sub-68s finish awards Gold medal")
	check(scene.career.balance() == bal_pre_race + 120, "First Gold finish pays exact +120 scrip")
	check(not scene.regatta_view.race_root.visible and not scene.regatta_view.pace_racer.visible,
		"Pylons & pace-plane clear once race finishes")

	# Verify X withdraws Caldera Ridge Cup cleanly with zero payout
	var cr_res: Dictionary = scene.career.regatta.start_race("caldera_ridge")
	check(bool(cr_res.get("ok", false)) and scene.career.regatta.racing(), "Caldera Ridge Cup starts")
	tick()
	tap(KEY_X)
	check(not scene.career.regatta.racing(), "X withdraws active Verdigris Cup race cleanly")

	# 5. Cold reload preserves Gannet Mk.II & Gold medal, and repeat Gold pays exact +25 scrip!
	scene.save_career()
	var reloaded := Lagoon.instantiate()
	reloaded.process_mode = Node.PROCESS_MODE_DISABLED
	reloaded.save_path = save_path
	root.add_child(reloaded)
	await physics_frame
	await physics_frame
	check(reloaded.career.regatta.gannet_owned and reloaded.career.regatta.gannet_active,
		"Cold reload preserves Gannet Mk.II ownership and active helm")
	check(reloaded.career.regatta.medals.get("lagoon_sprint", "") == "gold",
		"Cold reload preserves Lagoon Sprint Gold medal & record")
	check(reloaded.career.balance() == bal_pre_race + 120,
		"Cold reload preserves exact post-race scrip balance")
	reloaded.queue_free()
	await physics_frame

	var bal_pre_repeat: int = scene.career.balance()
	scene.career.regatta.start_race("lagoon_sprint")
	scene.career.regatta.elapsed = 38.0
	for g in Regatta.course_spec("lagoon_sprint")["gates"]:
		scene.sim.pos = g
		tick(0.8, 0.0, 0.0, {}, false)
	check(scene.career.balance() == bal_pre_repeat + Regatta.REPEAT_RACE_PAY,
		"Repeat Gold finish pays exact +25 repeat purse (never double-pays Gold medal)")

	# 6. 6-Landmark Archipelago Postcard Expedition Logbook
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.pos = Career.CROWN + Vector3(-26.0, 10.0, 38.0)
	scene.sim.yaw = 0.52
	scene.sim.speed = 54.0
	tick()
	var lm_pills := pill_texts()
	var has_p_pill := false
	for pt in lm_pills:
		if pt.contains("[P]") and pt.contains("Postcard"):
			has_p_pill = true
	check(has_p_pill, "Secondary [P] Snap Postcard pill appears near unstamped landmark")
	var bal_pre_pc: int = scene.career.balance()
	tap(KEY_P)
	check("crown" in scene.career.regatta.postcards, "P stamps Crown Relay Spire postcard")
	check(scene.career.balance() == bal_pre_pc + Regatta.POSTCARD_PAY, "Landmark postcard awards exact +45 scrip")
	# Duplicate snap rejected cleanly
	tap(KEY_P)
	check(scene.career.balance() == bal_pre_pc + Regatta.POSTCARD_PAY, "Duplicate postcard snap blocked with zero extra pay")

	# Scenic Postcard Camera [C] capture over Barnacle Jack's & The Bent Prop + snap while in C mode!
	scene.sim.pos = Vector3(16.0, 14.0, 26.0)
	scene.sim.yaw = -0.58
	scene.sim.pitch = 0.04
	scene.sim.roll = 0.16
	scene.sim.speed = 52.0
	scene.sim.wet = false
	tap(KEY_C)
	check(scene.postcard and not scene.hud_panel.visible, "C toggles clean HUD-free Postcard Camera")
	for _j in 28:
		tick(0.72, 0.0, 0.0, {}, false)
		scene.sim.pos = Vector3(16.0, 14.0, 26.0)
		scene.sim.yaw = -0.58
		scene.sim.pitch = 0.04
		scene.sim.roll = 0.16
	await capture("gannet-postcard-snap")
	tap(KEY_P)
	check("jacks" in scene.career.regatta.postcards, "P snaps Barnacle Jack’s postcard cleanly inside C Postcard mode")
	tap(KEY_C)
	check(not scene.postcard and scene.hud_panel.visible, "C exits Postcard Camera cleanly")

	# Stamp remaining 4 landmarks -> 6th landmark awards +45 + 150 Master Pilot bonus!
	for lm_id in ["wrens", "far_lantern", "kiln_bay", "port_orlov"]:
		var spec: Dictionary = Regatta.landmark_spec(lm_id)
		var b_before: int = scene.career.balance()
		scene.sim.pos = (spec["pos"] as Vector3) + Vector3(0.0, 14.0, 24.0)
		tick()
		tap(KEY_P)
		var expected_gain: int = Regatta.POSTCARD_PAY + (Regatta.MASTERY_BONUS if lm_id == "port_orlov" else 0)
		check(scene.career.balance() == b_before + expected_gain,
			"Landmark %s awards exact +%d scrip" % [lm_id, expected_gain])
	check(scene.career.regatta.postcards.size() == 6 and scene.career.regatta.mastery_claimed,
		"All 6 landmarks stamped and Master Pilot commendation claimed")

	# Cold reload verifies complete 6/6 Postcard Logbook persistence
	scene.save_career()
	var final_bal: int = scene.career.balance()
	var reloaded2 := Lagoon.instantiate()
	reloaded2.process_mode = Node.PROCESS_MODE_DISABLED
	reloaded2.save_path = save_path
	root.add_child(reloaded2)
	await physics_frame
	await physics_frame
	check(reloaded2.career.regatta.postcards.size() == 6 and reloaded2.career.regatta.mastery_claimed,
		"Cold reload preserves 6/6 Archipelago Postcard Logbook & Master Pilot commendation")
	check(reloaded2.career.balance() == final_bal, "Cold reload preserves exact post-mastery scrip balance")
	reloaded2.queue_free()
	await physics_frame

	# 7. Chart Table with all 5 ships owned & 6/6 Postcards stamped
	scene.sim = Flight.new()
	scene.sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_M)
	check(scene.board_mode == "chart" and scene.chart_view.visible, "M opens Chart Table")
	check(scene.chart_view.fleet_label.text.contains("Gannet Mk.II") and scene.chart_view.fleet_label.text.contains("Sovereign-6"),
		"Chart Table Fleet Ledger lists full 5-ship squadron including Gannet Mk.II & Sovereign-6")
	check(scene.chart_view.intel_label.text.contains("Postcards 6/6"),
		"Chart Table intel header tracks 6/6 Archipelago Postcards")
	if not capture_dir.is_empty():
		await process_frame
		var c_rect: Rect2 = scene.chart_view.get_global_rect()
		var comp_r: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var ctrl_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(c_rect.position.y >= comp_r.end.y - 2.0, "5-ship Chart Table clears top compass")
		check(c_rect.end.y <= ctrl_r.position.y + 4.0 and c_rect.end.x <= 1280,
			"5-ship Chart Table fits inside 1280×720 bounds above footer")
	await capture("chart-five-ship-fleet")
	tap(KEY_ESCAPE)

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("Phase E5 Verdigris Cup, Gannet Mk.II & Postcards suite: %d failures." % failures)
	quit(failures)
