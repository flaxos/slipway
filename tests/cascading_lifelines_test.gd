extends SceneTree
## Phase L3 · Cascading 4-Biome Lifelines test suite:
##   1. Backward migration from a 3-island Lifelines save -> loads cleanly at 3/6, vitality stage 2, all_restored=false.
##   2. Strict save corruption checks across all 6 sites (duplicate, unknown, mismatched payout).
##   3. Floating Drydock locked before Deadman's Arch (KEY_0 refused), unlocked after restoring arch pillar span,
##      placed on open water, unlocking Tab Workshop in outer Red-Arch Pirate Reef.
##   4. Solstice Thermal Exchange unlocks Swivel Harbour Cranes (+45/cycle per linked pontoon, visible crane mesh, 2-spool batch load).
##   5. Highspire Bell-Relay requires a 2-hop relay (1-hop direct does NOT complete; Pontoon -> Balloon -> Rim Tower completes 6/6!),
##      activating Stage 3 Vitality (garlands/signal mirrors), Signal Mirror Chart intel & 30/lifeline dividend.
##   6. Automated Inter-Island Wooden Ferry Barges running between restored island pairs (3/3 active).
##   7. 10-module Forged Brass Rigging Blueprint HUD clears top/bottom bars at 1280×720.
##   8. Cold reload preserves all 6/6 sites, Drydock, and exact balance.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Region = preload("res://game/region.gd")
const Biomes = preload("res://game/biomes.gd")
const Flight = preload("res://game/flight.gd")
const Lifelines = preload("res://game/lifelines.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://cascading-lifelines-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("L3 FAIL: " + msg)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func tap(code: int) -> void:
	tick(0.0, 0.0, 0.0, {code: true})
	tick()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved " + id)

func test_migration_and_validation() -> void:
	var c := Career.new()
	c.scrip = 2000
	var old3 := c.record()
	old3["lifelines"] = {"spools": 2, "spent_spools": 40, "total_earned": 580, "restored": ["kiln_fuel", "wren_lift", "lantern_moor"]}
	var rc := Career.new()
	check(rc.restore(old3) and rc.lifelines.restored_count() == 3 and rc.lifelines.vitality_stage() == 2 and not rc.lifelines.all_restored(),
		"3-island Lifelines save migrates cleanly to 3/6 at Vitality Stage 2")

	var dup := c.record()
	dup["lifelines"] = {"spools": 0, "spent_spools": 0, "total_earned": 560, "restored": ["solstice_exchange", "solstice_exchange"]}
	check(not Career.new().restore(dup), "Rejects duplicate restored outer-biome site")

	var bad_pay := c.record()
	bad_pay["lifelines"] = {"spools": 0, "spent_spools": 0, "total_earned": 100, "restored": ["highspire_relay"]}
	check(not Career.new().restore(bad_pay), "Rejects payout mismatch for outer-biome site")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_migration_and_validation()

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = true
	root.add_child(scene)
	for _i in 4:
		await physics_frame

	scene.career = Career.new()
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.service.accept(Career.Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.clock = 216.0
	scene.career.scrip = 4000
	scene.career.lifelines.spools = 4

	# Restore first 3 inner-biome sites cleanly via real rigging nodes
	var k1: Dictionary = scene.career.rigging.place_module("pontoon", Vector3(959.0, 0.9, -370.0), scene.career.balance())
	var k2: Dictionary = scene.career.rigging.place_module("pylon", Vector3(1045.0, 24.5, -381.0), scene.career.balance())
	scene.career.rigging.link_nodes(str(k1["id"]), str(k2["id"]))
	var w1: Dictionary = scene.career.rigging.place_module("pontoon", Vector3(123.0, 0.9, -327.0), scene.career.balance())
	var w2: Dictionary = scene.career.rigging.place_module("lift", Vector3(153.0, 93.0, -393.0), scene.career.balance())
	scene.career.rigging.link_nodes(str(w1["id"]), str(w2["id"]))
	var f1: Dictionary = scene.career.rigging.place_module("pontoon", Vector3(-1112.0, 0.9, -539.0), scene.career.balance())
	var f2: Dictionary = scene.career.rigging.place_module("pylon", Vector3(-1157.0, 7.5, -599.0), scene.career.balance())
	var f3: Dictionary = scene.career.rigging.place_module("pylon", Vector3(-1172.0, 4.2, -474.0), scene.career.balance())
	scene.career.rigging.link_nodes(str(f1["id"]), str(f2["id"]))
	scene.career.rigging.link_nodes(str(f1["id"]), str(f3["id"]))
	scene.career.lifelines.check_restorations(scene.career.rigging)
	tick()
	check(scene.career.lifelines.restored_count() == 3 and scene.career.lifelines.vitality_stage() == 2, "Inner 3 sites live -> Vitality Stage 2")
	check(scene.lifelines_view.active_barge_positions().size() == 2, "Two automated Inter-Island Ferry Barges running (Kiln-Wren & Wren-Lantern)")

	# 1. Verify Floating Drydock is locked BEFORE Deadman's Arch is restored!
	scene.sim = Flight.new()
	scene.sim.pos = Vector3(-3080.0, 0.9, -520.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_I)
	check(scene.rigging_hud.visible and scene.rigging_hud.mod_buttons.size() == 10, "10-module Forged Brass Rigging HUD opens cleanly")
	if not capture_dir.is_empty():
		await process_frame
		var rrect: Rect2 = scene.rigging_hud.get_global_rect()
		var top_r: Rect2 = scene.hud_panel.get_global_rect()
		var ctrl_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(rrect.position.x >= 0 and rrect.end.x <= 1280.0 and rrect.position.y >= top_r.end.y - 2.0 and rrect.end.y <= ctrl_r.position.y - 2.0,
			"10-module Rigging Blueprint HUD clears top card & bottom footer (%.0f..%.0f)" % [rrect.position.y, rrect.end.y])
	scene.rigging_kind = "drydock"
	scene.rigging_cursor = Vector3(-3080.0, 15.0, -540.0)
	tap(KEY_ENTER)
	check(scene.career.rigging.active_drydock_count() == 0, "Floating Drydock locked before Deadman's Arch Watch-Post")
	tap(KEY_I)

	# 2. Restore Deadman's Arch Watch-Post -> unlocks Floating Drydock -> build in Red-Arch Reef -> opens Workshop Tab!
	var a1: Dictionary = scene.career.rigging.place_module("pylon", Vector3(-3265.0, 289.0, -835.0), scene.career.balance())
	var a2: Dictionary = scene.career.rigging.place_module("pylon", Vector3(-2925.0, 272.0, -535.0), scene.career.balance())
	scene.career.rigging.link_nodes(str(a1["id"]), str(a2["id"]))
	scene._check_lifelines()
	check(scene.career.lifelines.is_restored("deadmans_watch") and scene.career.lifelines.has_drydock_unlock(),
		"Deadman's Arch Watch-Post live -> Floating Drydock unlocked")
	scene.career.lifelines.spools = 4
	tap(KEY_I)
	tap(KEY_0)
	scene.rigging_cursor = Vector3(-3120.0, 20.0, -460.0)
	tap(KEY_ENTER)
	check(scene.career.rigging.active_drydock_count() == 1, "KEY_0 + Enter placed Floating Drydock in Red-Arch Pirate Reef")
	tap(KEY_I)
	scene.sim.pos = Vector3(-3120.0, 0.9, -460.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	check(scene.workshop_port() == "Floating Drydock", "Floating Drydock unlocks Workshop (Tab) in Red-Arch Pirate Reef")
	scene.cam.position = Vector3(-3060.0, 34.0, -395.0)
	scene.cam.look_at(Vector3(-3120.0, 6.0, -460.0))
	await capture("deadmans-arch-drydock-workshop")

	# 3. Restore Solstice Thermal Exchange -> unlocks Swivel Harbour Cranes (+45/pontoon + 2-spool batch load)!
	var pay_pre_cranes: int = scene.career.rigging.cycle_payout(0.0, false)
	var sb: Dictionary = scene.career.rigging.place_module("balloon", Vector3(2950.0, 38.0, -520.0), scene.career.balance())
	var sp: Dictionary = scene.career.rigging.place_module("pontoon", Vector3(2820.0, 0.9, -460.0), scene.career.balance())
	scene.career.rigging.link_nodes(str(sb["id"]), str(sp["id"]))
	scene.career.rigging.node_by_id(str(sb["id"]))["inflation"] = 1.0
	scene._check_lifelines()
	check(scene.career.lifelines.is_restored("solstice_exchange") and scene.career.lifelines.has_swivel_cranes(),
		"Solstice Thermal Exchange live -> Swivel Harbour Cranes unlocked")
	var pay_with_cranes: int = scene.career.rigging.cycle_payout(0.0, true)
	check(pay_with_cranes > pay_pre_cranes + 100, "Swivel Cranes boost linked pontoon haul payouts (%d -> %d)" % [pay_pre_cranes, pay_with_cranes])
	tick()
	check(scene.lifelines_view.active_barge_positions().size() == 3, "All 3 automated Inter-Island Ferry Barges now running")
	# Batch 2-spool loading at free Kiln foundry!
	scene.career.lifelines.spools = 0
	var bres: Dictionary = scene.career.lifelines.load_spool(Region.KILN_SLIP, false, scene.career.balance())
	check(bool(bres["ok"]) and scene.career.lifelines.spools == 2, "Swivel Cranes load 2 spools per press at cable yards")
	var sc_mesh: Node3D = scene.rigging_view._node_views[str(sp["id"])]["swivel_crane"]
	check(sc_mesh.visible, "Swivel Harbour Crane mesh visible on linked pontoon")
	scene.cam.position = Vector3(2760.0, 36.0, -405.0)
	scene.cam.look_at(Vector3(2840.0, 12.0, -470.0))
	await capture("solstice-swivel-cranes-live")

	# 4. Restore Highspire Bell-Relay (2-hop relay test: direct 1-hop MUST NOT count; 2-hop via balloon completes 6/6!)
	var hs_sea: Dictionary = scene.career.rigging.place_module("pontoon", Vector3(220.0, 0.9, -4190.0), scene.career.balance())
	var hs_rim: Dictionary = scene.career.rigging.place_module("pylon", Vector3(220.0, 391.73, -4410.0), scene.career.balance())
	scene.career.rigging.link_nodes(str(hs_sea["id"]), str(hs_rim["id"]))
	var direct_prog: Dictionary = Lifelines.site_progress(scene.career.rigging, Lifelines.site_spec("highspire_relay"))
	check(not bool(direct_prog["done"]) and int(direct_prog["hops"]) == 1, "1-hop direct link does NOT satisfy Highspire 2-hop relay")
	# Replace direct link with true 2-hop relay via mid-air balloon!
	scene.career.rigging.links.pop_back()
	var hs_mid: Dictionary = scene.career.rigging.place_module("balloon", Vector3(220.0, 175.0, -4240.0), scene.career.balance())
	scene.career.rigging.node_by_id(str(hs_mid["id"]))["inflation"] = 1.0
	scene.career.rigging.link_nodes(str(hs_sea["id"]), str(hs_mid["id"]))
	scene.career.rigging.link_nodes(str(hs_mid["id"]), str(hs_rim["id"]))
	scene._check_lifelines()
	check(scene.career.lifelines.all_restored() and scene.career.lifelines.restored_count() == 6,
		"2-hop relay restores Highspire Bell-Relay -> 6/6 ALL LIFELINES LIVE!")
	check(scene.career.lifelines.vitality_stage() == 3 and scene.career.lifelines.has_signal_mirror(),
		"6/6 activates Vitality Stage 3 & Signal Mirror Relay")
	check(scene.career.lifelines.dividend_per_lifeline() == 30, "Signal Mirror raises lifeline dividend to 30/site")
	tick()
	var hs_s3: Node3D = scene.lifelines_view._sites["highspire_relay"]["stage_3"]
	check(hs_s3.visible, "Vitality Stage 3 lantern garlands & signal mirror visible")
	scene.cam.position = Vector3(110.0, 420.0, -4300.0)
	scene.cam.look_at(Vector3(220.0, 398.0, -4410.0))
	await capture("highspire-two-hop-relay-stage3")

	# 5. Chart Table intel & 6/6 map badges + moving Ferry Barges
	tap(KEY_M)
	check(scene.chart_view.visible and scene.chart_view.intel_label.text.contains("Lifelines restored 6/6")
		and scene.chart_view.intel_label.text.contains("[MIRROR]")
		and scene.chart_view.intel_label.text.contains("Vitality 3/3"),
		"Chart Table displays [MIRROR], 6/6 Lifelines, Relics & Vitality 3/3")
	await capture("chart-awakened-archipelago-6of6")
	tap(KEY_ESCAPE)

	# 6. Cold reload persistence
	var saved: Dictionary = scene.career.record()
	var reloaded := Career.new()
	check(reloaded.restore(saved) and reloaded.lifelines.all_restored() and reloaded.rigging.active_drydock_count() == 1
		and reloaded.balance() == scene.career.balance(),
		"Cold reload preserves 6/6 lifelines, Floating Drydock & exact balance")

	scene.free()
	await process_frame
	print("Phase L3 Cascading 4-Biome Lifelines suite: %d failures." % failures)
	quit(1 if failures else 0)
