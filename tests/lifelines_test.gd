extends SceneTree
## Lifelines L1–L2 · Terrain-grounded rigging, carried cable spools, cable clearance, boost removal,
## and three island communities (Kiln fuel line, Wren cliff lift, Far Lantern moorings) that are
## physically reconnected, pay out once, unlock gifts, and survive a cold reload.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Region = preload("res://game/region.gd")
const Flight = preload("res://game/flight.gd")
const Lifelines = preload("res://game/lifelines.gd")
const RigGround = preload("res://game/rig_ground.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("LIFELINES FAIL: " + label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func tap(code: int) -> void:
	tick(0, 0, 0, {code: true})
	tick()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func park(pos: Vector3, wet := true) -> void:
	scene.sim.pos = pos
	scene.sim.wet = wet
	scene.sim.on_deck = false
	scene.sim.speed = 0.0
	scene.sim.throttle = 0.0
	scene.sim.vs = 0.0
	tick()

func open_rigging() -> void:
	if not scene.rigging_mode:
		tap(KEY_I)

func close_rigging() -> void:
	if scene.rigging_mode:
		tap(KEY_I)

func place(kind_key: int, cursor: Vector3) -> Dictionary:
	tap(kind_key)
	scene.rigging_cursor = cursor
	var before: int = scene.career.rigging.nodes.size()
	tap(KEY_ENTER)
	if scene.career.rigging.nodes.size() > before:
		return scene.career.rigging.nodes[scene.career.rigging.nodes.size() - 1]
	return {}

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	# 1. Save migration & strict corruption rejection
	var mig := Career.new()
	var leg := mig.record()
	leg.erase("lifelines")
	check(mig.restore(leg), "Pre-Lifelines save migrates cleanly")
	check(mig.lifelines.spools == 0 and mig.lifelines.restored.is_empty(), "Migrated lifelines start empty")
	var bad := mig.record()
	bad["lifelines"] = {"spools": 99, "spent_spools": 0, "total_earned": 0, "restored": []}
	check(not Career.new().restore(bad), "Rejects impossible spool count")
	bad = mig.record()
	bad["lifelines"] = {"spools": 0, "spent_spools": 0, "total_earned": 180, "restored": ["atlantis"]}
	check(not Career.new().restore(bad), "Rejects unknown restored island")
	bad = mig.record()
	bad["lifelines"] = {"spools": 0, "spent_spools": 0, "total_earned": 999, "restored": ["kiln_fuel"]}
	check(not Career.new().restore(bad), "Rejects payout that doesn't match restored islands")

	# 2. Boost meter removed: Space no longer changes speed, steam no longer drains
	var f_plain := Flight.new()
	var f_space := Flight.new()
	for f in [f_plain, f_space]:
		f.wet = false
		f.has_flown = true
		f.pos = Vector3(0, 120, 0)
		f.speed = 30.0
		f.throttle = 0.8
	for _i in 120:
		f_plain.tick(DT, 0.0, 0.0, 0.0, false)
		f_space.tick(DT, 0.0, 0.0, 0.0, true)
	check(absf(f_plain.speed - f_space.speed) < 0.001 and is_equal_approx(f_space.steam, 1.0), "Boost key is gone: Space adds no thrust and drains nothing")

	# Pure grounding rules need the live physics world, so boot the scene
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	for _i in 4:
		await physics_frame
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.clock = 214.0
	scene.career.scrip = 900

	var steep: Dictionary = RigGround.resolve(scene.shore, "lift", Vector3(2282.0, 60.0, -993.0))
	check(not bool(steep["ok"]) and str(steep["reason"]).contains("Too steep"), "Lift tower refuses a 58° rock face")
	var bolt: Dictionary = RigGround.resolve(scene.shore, "pylon", Vector3(2282.0, 60.0, -993.0))
	check(bool(bolt["ok"]) and (bolt["pos"] as Vector3).y < 20.0, "Winch pylon bolts into the same face, dropped from 60 m to the rock")
	var wet_pylon: Dictionary = RigGround.resolve(scene.shore, "pylon", Vector3(2185.0, 50.0, -1055.0))
	check(not bool(wet_pylon["ok"]) and str(wet_pylon["reason"]).contains("Open water"), "Pylon refuses open water")
	check(scene.cockpit_hud.steam_bar.caption.text.begins_with("CABLE"), "Instrument cluster shows a CABLE spool gauge instead of steam")

	# Objective is front and centre once the chapter is complete
	park(Region.KILN_MOUTH)
	check(scene.active_instruction().begins_with("Lifeline 1/6 · Kiln Bay Fuel Line"), "Cue line states the first lifeline objective (%s)" % scene.active_instruction())

	# 3. Kiln Bay — grounded placement, rejected placement, cable rules, spools
	park(Vector3(930.0, 0.9, -330.0))
	open_rigging()
	var bad_pontoon := place(KEY_1, Vector3(816.0, 140.0, -448.0))
	check(bad_pontoon.is_empty() and not bool(scene.rig_ground.get("ok", true)), "Pontoon on the caldera rim is refused")
	var vent := place(KEY_1, Vector3(959.0, 30.0, -370.0))
	check(not vent.is_empty() and absf((vent["pos"] as Vector3).y - 0.9) < 0.01, "Pontoon floats on the hot vent")
	var rim := place(KEY_2, Vector3(816.0, 140.0, -448.0))
	check(not rim.is_empty() and absf((rim["pos"] as Vector3).y - 96.0) < 1.0, "Rim pylon dropped from 140 m cursor onto the 96 m rock (%.1f)" % float((rim.get("pos", Vector3.ZERO) as Vector3).y))
	scene.rigging_cursor = Vector3(959.0, 30.0, -370.0)
	tap(KEY_L)
	check(scene.career.rigging.links.is_empty(), "No cable without spools aboard")
	tap(KEY_B)
	check(scene.career.lifelines.spools == 0, "Kiln Bay is not a cable yard until it's reconnected")
	close_rigging()

	# Fetch cable from Barnacle Jack's yard (weighted cargo)
	park(Career.HOME + Vector3(0.0, 0.0, 6.0))
	var bal_yard: int = scene.career.balance()
	var mass_before: float = scene.career.cargo_mass()
	open_rigging()
	tap(KEY_B)
	tap(KEY_B)
	check(scene.career.lifelines.spools == 2 and scene.career.balance() == bal_yard - 2 * Lifelines.SPOOL_COST, "Loaded 2 spools at Jack's Rigging Yard (-40 scrip)")
	check(absf(scene.career.cargo_mass() - mass_before - 2.0 * Lifelines.SPOOL_KG) < 0.1, "Spools add real weight to the aircraft")
	close_rigging()

	# Back at Kiln: the rim cable fouls the caldera wall; the boiler-rock cable is clear
	park(Vector3(930.0, 0.9, -330.0))
	open_rigging()
	scene.rigging_cursor = Vector3(959.0, 30.0, -370.0)
	tap(KEY_L)
	check(scene.career.rigging.links.is_empty() and scene.career.lifelines.spools == 2, "Cable that would foul the caldera rock is refused and costs nothing")
	tap(KEY_2)
	scene.rigging_cursor = Vector3(1045.0, 90.0, -381.0)
	for _i in 3:
		tick()
	check(bool(scene.rig_ground.get("ok", false)) and (scene.rig_ground["pos"] as Vector3).y < 30.0, "Ghost shows the anchor seating on the boiler rock below the cursor")
	await capture("kiln-stranded-rigging-view")
	var boiler := place(KEY_2, Vector3(1045.0, 90.0, -381.0))
	check(not boiler.is_empty(), "Pylon seated on Ada's boiler-house rock")
	scene.rigging_cursor = Vector3(959.0, 30.0, -370.0)
	var bal_live: int = scene.career.balance()
	tap(KEY_L)
	check(scene.career.rigging.links.size() == 1 and scene.career.lifelines.spools == 1, "Feed line spliced, consuming one spool")
	check(scene.career.lifelines.is_restored("kiln_fuel"), "Kiln Bay reconnected")
	check(scene.career.balance() == bal_live + 180, "Kiln lifeline paid +180 once")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "ada", "Ada announces the line going live")
	tap(KEY_L)
	check(scene.career.lifelines.restored_count() == 1 and scene.career.balance() == bal_live + 180, "Re-linking never pays twice")
	close_rigging()
	for _i in 30:
		tick()
	var kiln_after: Node3D = scene.lifelines_view._sites["kiln_fuel"]["after"]
	check(kiln_after.visible and not (scene.lifelines_view._sites["kiln_fuel"]["flare"] as Node3D).visible, "Kiln wakes: distress flare out, lamps & villagers on")
	scene.cam.position = Vector3(1000.0, 40.0, -330.0)
	scene.cam.look_at(Vector3(1030.0, 26.0, -385.0))
	await capture("kiln-lifeline-live")

	# Network dividend flows into the rigging purse
	var pend0: int = scene.career.rigging.pending_scrip
	scene.career.rigging._cycle_accum = scene.career.rigging.CYCLE_SECONDS - 0.001
	tick()
	check(scene.career.rigging.pending_scrip == pend0 + scene.career.rigging.cycle_payout() + Lifelines.DIVIDEND_PER_LIFELINE, "Live lifeline adds a +25 dividend per haul cycle")

	# Kiln is now a free cable foundry
	park(Region.KILN_SLIP)
	var bal_kiln: int = scene.career.balance()
	open_rigging()
	tap(KEY_B)
	tap(KEY_B)
	tap(KEY_B)
	check(scene.career.lifelines.spools == 4 and scene.career.balance() == bal_kiln, "Ada's foundry hands out spools for free (4/4)")
	tap(KEY_B)
	check(scene.career.lifelines.spools == 4, "Aircraft hold caps at 4 spools")
	close_rigging()

	# 4. Wren's Cliff Lift
	park(Vector3(110.0, 0.9, -300.0))
	open_rigging()
	var cove := place(KEY_1, Vector3(123.0, 40.0, -327.0))
	check(not cove.is_empty(), "Cove pontoon placed below Wren's cliff")
	var lift := place(KEY_4, Vector3(153.0, 150.0, -393.0))
	check(not lift.is_empty() and (lift["pos"] as Vector3).y > 80.0, "Counterweight Lift seated on the cliff-top ledge")
	scene.rigging_cursor = Vector3(123.0, 40.0, -327.0)
	tap(KEY_L)
	check(scene.career.lifelines.is_restored("wren_lift") and scene.career.lifelines.spool_metres() == Lifelines.SPOOL_METRES_WREN_CREW, "Wren reconnected; her riggers stretch every spool to 200 m")
	close_rigging()
	for _i in 20:
		tick()
	scene.cam.position = Vector3(60.0, 40.0, -270.0)
	scene.cam.look_at(Vector3(140.0, 60.0, -370.0))
	await capture("wren-cliff-lift-live")

	# 5. Far Lantern moorings (two separate rock anchors)
	park(Vector3(-1080.0, 0.9, -500.0))
	open_rigging()
	var buoy := place(KEY_1, Vector3(-1112.0, 40.0, -539.0))
	check(not buoy.is_empty(), "Mooring pontoon floated beside the raft")
	var r1 := place(KEY_2, Vector3(-1157.0, 60.0, -599.0))
	scene.rigging_cursor = Vector3(-1112.0, 40.0, -539.0)
	tap(KEY_L)
	check(not r1.is_empty() and not scene.career.lifelines.is_restored("lantern_moor"), "One mooring line isn't enough")
	check(scene.career.lifelines.objective_text(scene.career.rigging).contains("1/2"), "Objective tracks moor lines 1/2")
	var r2 := place(KEY_2, Vector3(-1172.0, 60.0, -474.0))
	scene.rigging_cursor = Vector3(-1112.0, 40.0, -539.0)
	tap(KEY_L)
	check(not r2.is_empty() and scene.career.lifelines.is_restored("lantern_moor"), "Two moor lines to separate rock: Far Lantern reconnected")
	check(scene.career.lifelines.restored_count() == 3 and scene.active_instruction().begins_with("Lifeline 4/6"), "First three lifelines restored; outer-biome lifelines next")
	close_rigging()

	# 6. Harpoon anchor bolt only bites real rock
	scene.career.combat.harpoon_cd = 0.0
	scene.sim.pos = Vector3(0.0, 420.0, 300.0)
	scene.sim.yaw = 0.0
	scene.sim.pitch = 0.2
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 40.0
	var bolts0: int = scene.career.combat.anchors_bolted
	tap(KEY_SHIFT)
	check(scene.career.combat.anchors_bolted == bolts0, "Harpoon fired into open sky plants nothing")
	scene.career.combat.harpoon_cd = 0.0
	scene.sim.pos = Vector3(1000.0, 60.0, -460.0)
	scene.sim.yaw = 0.0
	scene.sim.pitch = 0.0
	tap(KEY_SHIFT)
	var last_node: Dictionary = scene.career.rigging.nodes[scene.career.rigging.nodes.size() - 1]
	check(scene.career.combat.anchors_bolted == bolts0 + 1 and absf((last_node["pos"] as Vector3).z + 554.0) < 3.0, "Harpoon bolt lands on the cliff face it hit")

	# 7. Chart shows the reconnected network
	park(Region.KILN_MOUTH)
	tap(KEY_M)
	check(scene.chart_view.visible and scene.chart_view.intel_label.text.contains("Lifelines restored 3/6"), "Chart intel reports 3/6 lifelines")
	await capture("chart-lifelines-restored")
	tap(KEY_ESCAPE)

	# 8. Cold reload
	var saved: Dictionary = scene.career.record()
	var reloaded := Career.new()
	check(reloaded.restore(saved), "Lifelines career reloads cleanly")
	check(reloaded.lifelines.restored_count() == 3 and reloaded.lifelines.spools == scene.career.lifelines.spools, "Restored islands and carried spools persist")
	check(reloaded.balance() == scene.career.balance(), "Exact balance persists")

	scene.free()
	await process_frame
	print("Lifelines suite: %d failures." % failures)
	quit(1 if failures else 0)
