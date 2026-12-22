extends SceneTree
## Milestone R2 · Hands-On Aerial Rigging, Pulleys, Counterweight Lifts &
## Deployable Hot-Spring Balloon Construction verification suite.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Biomes = preload("res://game/biomes.gd")
const Rigging = preload("res://game/rigging.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://aerial-rigging-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("R2 FAIL: " + label)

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

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	# 1. Pre-R2 save migration & strict v2 corruption rejection
	var mig_career := Career.new()
	var legacy_rec := mig_career.record()
	legacy_rec.erase("rigging")
	check(mig_career.restore(legacy_rec), "Pre-R2 save without 'rigging' migrates cleanly")
	check(mig_career.rigging.nodes.is_empty() and mig_career.rigging.links.is_empty(), "Migrated pre-R2 rigging starts empty")

	var bad_kind := mig_career.record()
	bad_kind["rigging"] = {"nodes": [{"id": "rig_1", "kind": "quantum_teleporter", "pos": [0, 1, 0]}], "links": [], "spent_rigging": 50}
	check(not Career.new().restore(bad_kind), "Rejects unknown rigging module kind")

	var bad_spend := mig_career.record()
	bad_spend["scrip"] = 500
	bad_spend["rigging"] = {"nodes": [{"id": "rig_1", "kind": "pontoon", "pos": [10, 0.9, 10]}], "links": [], "spent_rigging": 999}
	check(not Career.new().restore(bad_spend), "Rejects tampered spent_rigging mismatch")

	var bad_link := mig_career.record()
	bad_link["scrip"] = 500
	bad_link["rigging"] = {"nodes": [{"id": "rig_1", "kind": "pontoon", "pos": [10, 0.9, 10]}], "links": [{"id": "link_1", "a": "rig_1", "b": "missing"}], "spent_rigging": 65}
	check(not Career.new().restore(bad_link), "Rejects dangling rigging cable link")

	# 2. Boot live scene at Sulfur Basin Hot Spring
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame

	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.clock = 214.0
	scene.career.scrip = 1500
	scene.career.lifelines.spools = 4  # cable carried in from Jack's yard
	var sp := Biomes.SULFUR_SPRING  # (2250, 0.9, -1100)
	scene.sim.pos = sp + Vector3(-125.0, 42.0, 95.0)
	scene.sim.yaw = 0.85
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 28.0
	scene.sim.throttle = 0.35
	tick()

	# 3. Open Aerial Rigging View (I), place 5 distinct contraption modules & snap Pontoon->Pulley via L!
	tap(KEY_I)
	check(scene.rigging_mode and scene.rigging_hud.visible, "KEY_I opens Aerial Rigging View & Brass Blueprint HUD")

	# Place Wooden Pontoon Deck (1)
	tap(KEY_1)
	scene.rigging_cursor = sp + Vector3(-65.0, 0.9, 45.0)
	tap(KEY_ENTER)
	check(scene.career.rigging.nodes.size() == 1, "Placed Wooden Pontoon Deck")
	var id_pontoon := str(scene.career.rigging.nodes[0]["id"])

	# Place Pulley Sheave Tower (3)
	tap(KEY_3)
	scene.rigging_cursor = Vector3(2282.0, 60.0, -993.0)  # drops onto the basin rock face
	tap(KEY_ENTER)
	check(scene.career.rigging.nodes.size() == 2, "Placed Pulley Sheave Tower")
	var id_pulley := str(scene.career.rigging.nodes[1]["id"])

	# Snap Pulley Cableway between Pontoon & Pulley right inside Rigging View (L)!
	scene.rigging_cursor = sp + Vector3(-60.0, 2.0, 42.0)
	tap(KEY_L)
	check(scene.career.rigging.links.size() == 1, "KEY_L inside Rigging View spliced Pontoon <-> Pulley cableway")

	# Place Counterweight Cliff-Lift (4) & link it to Pulley
	tap(KEY_4)
	scene.rigging_cursor = Vector3(2320.0, 400.0, -909.0)  # lift tower needs the rim ledge
	tap(KEY_ENTER)
	tap(KEY_L)
	check(scene.career.rigging.nodes.size() == 3 and scene.career.rigging.links.size() == 2, "Counterweight Cliff-Lift placed and linked")

	# Place Hot-Spring Lift Balloon (5) directly over the steaming turquoise Sulfur Basin Hot Spring!
	tap(KEY_5)
	scene.rigging_cursor = sp + Vector3(0.0, 28.0, 0.0)
	tap(KEY_ENTER)
	check(scene.career.rigging.nodes.size() == 4, "Placed Hot-Spring Lift Balloon over Sulfur Basin")
	var id_balloon := str(scene.career.rigging.nodes[3]["id"])
	check(bool(scene.career.rigging.nodes[3]["over_spring"]), "Balloon detected steaming Sulfur Basin Hot Spring below")

	# Verify Brass Rigging Blueprint HUD bounds in native 1280x720
	for _i in 12:
		tick()
	if not capture_dir.is_empty():
		await process_frame
		var rrect: Rect2 = scene.rigging_hud.get_global_rect()
		var top_r: Rect2 = scene.hud_panel.get_global_rect()
		var ctrl_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(rrect.position.x >= 0 and rrect.end.x <= 1280.0 and rrect.end.y <= 720.0, "Rigging Blueprint HUD fits cleanly inside 1280×720")
		check(not rrect.intersects(top_r) and not rrect.intersects(ctrl_r), "Rigging Blueprint HUD clears top mission card and bottom footer")
	await capture("rigging-view-hot-spring")

	# 4. Exit Rigging View (I) and prove PHYSICAL FLY-THE-LINE CABLE TOWING (N) from cockpit!
	tap(KEY_I)
	check(not scene.rigging_mode and not scene.rigging_hud.visible, "KEY_I cleanly closes Rigging View")
	# Fly right beside the Pulley Tower and press N to hook a live cable onto our tail!
	scene.sim.pos = scene.career.rigging.node_world_pos(scene.career.rigging.node_by_id(id_pulley)) + Vector3(-18.0, 12.0, 12.0)
	scene.sim.yaw = -0.75
	scene.sim.speed = 32.0
	tick()
	scene.career.lifelines.spools = 2
	tap(KEY_N)
	check(scene.career.rigging.towing_from_id == id_pulley, "KEY_N hooked live rigging cable from Pulley Tower onto aircraft")
	# Fly mid-span toward the Hot-Spring Balloon while taut glowing cable trails from tower to tail!
	scene.sim.pos = sp + Vector3(24.0, 44.0, 22.0)
	scene.sim.yaw = -0.65
	scene.cam.position = scene.sim.pos + Vector3(-28.0, 16.0, 34.0)
	for _i in 10:
		tick()
	await capture("fly-the-line-cable-tow")

	# Arrive beside Hot-Spring Balloon and press N to splice the Thermal Balloon Tether!
	scene.sim.pos = scene.career.rigging.node_world_pos(scene.career.rigging.node_by_id(id_balloon)) + Vector3(14.0, 8.0, 10.0)
	tick()
	tap(KEY_N)
	check(scene.career.rigging.towing_from_id.is_empty() and scene.career.rigging.links.size() == 3, "KEY_N spliced live Thermal Balloon Tether in flight!")

	# Place & link a Sky-Dock Mooring Boom (6) beside the inflated balloon to attract a moored trader airship!
	for _k in 220:
		tick()
	var b_node: Dictionary = scene.career.rigging.node_by_id(id_balloon)
	check(float(b_node["inflation"]) >= 0.99, "Tethered Hot-Spring Lift Balloon inflated to 100%% (got %.2f)" % float(b_node["inflation"]))
	check(absf(scene.career.rigging.node_world_pos(b_node).y - Rigging.BALLOON_OPERATING_Y) < 0.5, "Inflated balloon hoisted wooden sky-platform to 175 m")
	var d_res: Dictionary = scene.career.rigging.place_module("dock_ring", scene.career.rigging.node_world_pos(b_node) + Vector3(0, 0, -20.0), scene.career.balance())
	check(bool(d_res.get("ok", false)), "Sky-Dock Mooring Boom erected alongside 175 m balloon deck")
	var dl_res: Dictionary = scene.career.rigging.link_nodes(id_balloon, str(d_res["id"]))
	check(bool(dl_res.get("ok", false)), "Sky-Dock Mooring Boom linked to balloon (trader airship moored)")
	check(scene.career.rigging.active_dock_count() == 1 and scene.career.rigging.cycle_payout() >= 400, "Operating rigging network payout scales with pulleys, lifts, balloon & moored dock (%d/cycle)" % scene.career.rigging.cycle_payout())

	# 5. Live ON RUNWAY Landing atop our player-built 175 m Hot-Spring Balloon Sky-Platform!
	var deck_c: Vector3 = scene.career.rigging.node_world_pos(b_node)
	scene.sim.pos = deck_c + Vector3(-28.0, 2.8, 0.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.speed = 24.0
	scene.sim.throttle = 0.0
	scene.sim.vs = -1.6
	scene.sim.wet = false
	scene.sim.on_deck = false
	var deck_contacts := 0
	for _i in 240:
		tick(-1.0, 0.0, 0.0)
		if scene.sim.impact_speed > 0.0:
			deck_contacts += 1
	check(deck_contacts == 0, "Zero collisions landing on player-built 175 m balloon sky-platform")
	check(scene.sim.on_deck and scene.sim.speed < 4.0, "Aircraft landed ON RUNWAY atop player-built balloon sky-platform (on_deck=%s, spd=%.1f)" % [str(scene.sim.on_deck), scene.sim.speed])

	# Advance one full 35 s contraption haul cycle & collect real earnings via F!
	scene.career.rigging.tick(Rigging.CYCLE_SECONDS + 0.5)
	check(scene.career.rigging.pending_scrip >= 400, "Contraption haul cycle banked pending scrip (%d)" % scene.career.rigging.pending_scrip)
	var before_bal: int = scene.career.balance()
	var expected_pay: int = scene.career.rigging.pending_scrip
	tick()
	tap(KEY_F)
	check(scene.career.balance() == before_bal + expected_pay and scene.career.rigging.pending_scrip == 0, "F collected exact +%d rigging haul earnings" % expected_pay)
	scene.cam.position = scene.sim.pos + Vector3(-26.0, 12.0, 28.0)
	for _i in 10:
		tick()
	await capture("balloon-platform-runway-landing")

	# 6. Cold-reload persistence check
	var saved_rec: Dictionary = scene.career.record()
	var reloaded := Career.new()
	check(reloaded.restore(saved_rec), "Full Milestone R2 career record reloads cleanly")
	check(reloaded.rigging.nodes.size() == 5 and reloaded.rigging.links.size() == 4, "All 5 placed contraptions & 4 live cables persist across cold reload")
	check(reloaded.balance() == scene.career.balance(), "Exact scrip balance (spent + collected rig earnings) persists across cold reload")

	scene.free()
	await process_frame
	print("Milestone R2 Aerial Rigging & Pulleys suite: %d failures." % failures)
	quit(1 if failures else 0)
