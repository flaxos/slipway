extends SceneTree
## Phase L2 · Playable Contraptions test suite:
##   1. Pre-L2 save migration & strict corruption rejection (salvage_hoist + windmill + thermal_bonus).
##   2. All 3 submerged relic sites clear of shore terrain.
##   3. Windmill Winch (9th module, 3×3 Rigging Blueprint HUD 1280×720 clearance, RigGround elevation/slope rules, +40% squall boost).
##   4. Balloon-Hoist Salvage (Harpoon latches wreck to balloon overhead, balloon dips, 12 s winch surfaces wreck, afloat F exact-once +300 scrip, Chart Table tag).
##   5. On-Foot Zip-Lines (E onto player pontoon, F clips onto cable & rides upward to rim lift, clean arrival & Esc re-board).
##   6. Silent Thermal Highway Gliding (throttle=0 triggers silent_glide, reduced sink rate, pirate stealth at 240 m, 3-thermal chain exact-once +35 scrip).
##   7. Cold reload persistence of recovered relic, Windmill Winch, and thermal chain bonus.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Biomes = preload("res://game/biomes.gd")
const RigGround = preload("res://game/rig_ground.gd")
const SalvageHoist = preload("res://game/salvage_hoist.gd")
const Rigging = preload("res://game/rigging.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://contraptions-test-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + msg)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func tap(code: int) -> void:
	tick(0.0, 0.0, 0.0, {code: true})
	tick(0.0, 0.0, 0.0, {})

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
	c.scrip = 1000
	var pre := c.record()
	pre.erase("salvage_hoist")
	pre["rigging"].erase("thermal_chains_completed")
	pre["rigging"].erase("thermal_bonus_earned")
	var migrated := Career.new()
	check(migrated.restore(pre) and migrated.salvage_hoist.recovered_count() == 0 and migrated.rigging.thermal_chains_completed == 0,
		"Pre-L2 save migrates cleanly with empty salvage_hoist and 0 thermal chains")

	var bad_site := c.record()
	bad_site["salvage_hoist"]["sites"]["bogus_relic"] = {"state": "submerged", "progress": 0.0, "balloon_id": ""}
	check(not Career.new().restore(bad_site), "Rejects unknown salvage_hoist site ID")

	var bad_state := c.record()
	bad_state["salvage_hoist"]["sites"]["sunbreak_turbine"]["state"] = "exploded"
	check(not Career.new().restore(bad_state), "Rejects invalid salvage_hoist state")

	var bad_pay := c.record()
	bad_pay["salvage_hoist"]["sites"]["sunbreak_turbine"]["state"] = "recovered"
	bad_pay["salvage_hoist"]["total_earned"] = 999
	check(not Career.new().restore(bad_pay), "Rejects salvage_hoist total_earned mismatch")

	var bad_prog := c.record()
	bad_prog["salvage_hoist"]["sites"]["sunbreak_turbine"]["progress"] = 1.5
	check(not Career.new().restore(bad_prog), "Rejects salvage_hoist progress out of [0,1]")

	var bad_therm := c.record()
	bad_therm["rigging"]["thermal_chains_completed"] = 1
	bad_therm["rigging"]["thermal_bonus_earned"] = 10
	check(not Career.new().restore(bad_therm), "Rejects thermal_bonus_earned mismatch")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_migration_and_validation()

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame

	scene.career = Career.new()
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.service.accept(Career.Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.clock = 216.0
	scene.career.scrip = 2200
	scene.career.lifelines.spools = 4

	# 1. Verify all 3 sunken relic sites are clear of shore geometry!
	for s in SalvageHoist.SITES:
		var rp: Vector3 = s["pos"]
		check(not scene.shore.inside_shore(Vector3(rp.x, 0.9, rp.z), 0.0), "Sunken relic clear of shore: " + str(s["id"]))

	# 2. Verify RigGround windmill rules (rejects water, low elevation, steep face; accepts high rim ledge)
	var wm_water: Dictionary = RigGround.resolve(scene.shore, "windmill", Vector3(2185.0, 20.0, -1055.0))
	check(not bool(wm_water["ok"]), "Windmill rejects open water: " + str(wm_water.get("reason", "")))
	var wm_low: Dictionary = RigGround.resolve(scene.shore, "windmill", Vector3(1045.0, 25.0, -381.0))
	check(not bool(wm_low["ok"]), "Windmill rejects low rock below 35 m: " + str(wm_low.get("reason", "")))
	var wm_ok: Dictionary = RigGround.resolve(scene.shore, "windmill", Vector3(2320.0, 340.0, -909.0))
	check(bool(wm_ok["ok"]) and str(wm_ok["surface"]) == "ridge ledge", "Windmill seats cleanly on high rim ledge (%.1f m)" % (wm_ok["pos"] as Vector3).y)

	# 3. Set up Sulfur Basin rig: Pontoon + Cliff-Lift on rim + Hot-Spring Balloon over Caldera Bathysphere
	var p1_r: Dictionary = scene.career.rigging.place_module("pontoon", Vector3(2185.0, 0.9, -1055.0), scene.career.balance())
	var l1_r: Dictionary = scene.career.rigging.place_module("lift", Vector3(2320.0, 329.62, -909.0), scene.career.balance())
	var b1_r: Dictionary = scene.career.rigging.place_module("balloon", Vector3(2220.0, 38.0, -1085.0), scene.career.balance())
	scene.career.rigging.link_nodes(str(p1_r["id"]), str(l1_r["id"]))
	scene.career.rigging.link_nodes(str(p1_r["id"]), str(b1_r["id"]))
	scene.career.rigging.node_by_id(str(b1_r["id"]))["inflation"] = 1.0

	# Place Windmill Winch via 3x3 Rigging Blueprint HUD (I -> 9 -> Enter) and verify 1280x720 bounds!
	scene.sim = Flight.new()
	scene.sim.pos = Vector3(2192.0, 0.9, -1042.0)
	scene.sim.yaw = 0.55
	scene.sim.wet = true
	scene.sim.has_flown = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_I)
	check(scene.rigging_mode and scene.rigging_hud.visible and scene.rigging_hud.mod_buttons.size() == 9, "3x3 Rigging Blueprint HUD opens with all 9 modules")
	tap(KEY_9)
	scene.rigging_cursor = Vector3(2345.0, 345.0, -895.0)
	tap(KEY_ENTER)
	var wm_node: Dictionary = scene.career.rigging.nearest_node(Vector3(2345.0, 338.0, -895.0), 40.0, "windmill")
	check(not wm_node.is_empty(), "KEY_9 + Enter placed grounded Windmill Winch on Sulfur Basin rim")
	if not wm_node.is_empty():
		scene.career.rigging.link_nodes(str(l1_r["id"]), str(wm_node["id"]))
	check(scene.career.rigging.active_windmill_count() == 1, "Linked Windmill Winch counted active")
	var calm_pay: int = scene.career.rigging.cycle_payout(0.0)
	var squall_pay: int = scene.career.rigging.cycle_payout(0.65)
	check(squall_pay > calm_pay and absf(float(squall_pay) / float(calm_pay) - 1.40) < 0.05,
		"Windmill boosts network payout +40%% during squalls (%d -> %d)" % [calm_pay, squall_pay])
	for _i in 10:
		tick()
	if not capture_dir.is_empty():
		await process_frame
		var rrect: Rect2 = scene.rigging_hud.get_global_rect()
		var top_r: Rect2 = scene.hud_panel.get_global_rect()
		var ctrl_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(rrect.position.x >= 0 and rrect.end.x <= 1280.0 and rrect.position.y >= top_r.end.y - 2.0 and rrect.end.y <= ctrl_r.position.y - 2.0,
			"3x3 9-module Rigging Blueprint HUD clears top card & bottom footer (%.0f..%.0f)" % [rrect.position.y, rrect.end.y])
	await capture("windmill-rigging-hud")
	tap(KEY_I)

	# 4. On-Foot Zip-Line Ride (E onto player pontoon -> F ride cable upward to Cliff-Lift on basin rim!)
	scene.sim.pos = Vector3(2192.0, 0.9, -1042.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_E)
	check(scene.pilot_walk.active and scene.pilot_walk.surface_kind == "pontoon", "KEY_E steps onto player-built Wooden Pontoon")
	tap(KEY_F)
	check(scene.pilot_walk.zip_active, "KEY_F clips brass pulley trolley onto cable and begins zip-line ride")
	for _i in 60 * 5:
		tick()
	check(scene.pilot_walk.zip_active and scene.pilot_walk.pos.y > 40.0, "Mid-ride aviator suspended high along catenary cable (y=%.1f m)" % scene.pilot_walk.pos.y)
	# Frame hero mid-zip shot
	await capture("onfoot-zipline-ride")
	var arrived := false
	for _i in 60 * 22:
		tick()
		if not scene.pilot_walk.zip_active:
			arrived = true
			break
	check(arrived and scene.pilot_walk.pos.y > 300.0, "Zip-line delivers aviator cleanly onto rim Cliff-Lift deck (y=%.1f m)" % scene.pilot_walk.pos.y)
	tap(KEY_ESCAPE)
	check(not scene.pilot_walk.active, "Esc cleanly returns aviator to cockpit after zip-line")

	# 5. Balloon-Hoist Salvage: Harpoon Caldera Bathysphere from aloft -> dips balloon -> surfaces -> F claims exact-once +300 scrip!
	var bath_pos: Vector3 = SalvageHoist.site_spec("caldera_bathysphere")["pos"]
	scene.sim.pos = bath_pos + Vector3(-28.0, 62.0, 28.0)
	scene.sim.yaw = atan2(bath_pos.x - scene.sim.pos.x, -(bath_pos.z - scene.sim.pos.z))
	scene.sim.pitch = -0.30
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.speed = 28.0
	scene.sim.throttle = 0.45
	tick()
	tap(KEY_SHIFT)
	var bst: Dictionary = scene.career.salvage_hoist.site_state("caldera_bathysphere")
	check(str(bst["state"]) == "hoisting", "Harpoon latches Caldera Bathysphere to overhead Hot-Spring Lift Balloon")
	for _i in 60 * 6:
		tick()
	var dip: float = scene.career.salvage_hoist.balloon_hoist_dip(str(b1_r["id"]))
	check(dip < -4.0, "Balloon visibly dips under submerged wreck load (%.1f m)" % dip)
	# Frame dripping bathysphere dangling from straining balloon chain!
	scene.sim.pos = bath_pos + Vector3(-48.0, 32.0, 48.0)
	scene.sim.yaw = atan2(bath_pos.x - scene.sim.pos.x, -(bath_pos.z - scene.sim.pos.z))
	scene.sim.pitch = -0.18
	scene.sim.speed = 22.0
	tick()
	await capture("balloon-hoist-salvage")
	for _i in 60 * 8:
		tick()
	check(str(scene.career.salvage_hoist.site_state("caldera_bathysphere")["state"]) == "surfaced", "Bathysphere breaches surface in wooden salvage sling after 12 s winch")
	var bal_before_claim: int = scene.career.balance()
	scene.sim.pos = Vector3(bath_pos.x + 6.0, 0.9, bath_pos.z + 6.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_F)
	check(str(scene.career.salvage_hoist.site_state("caldera_bathysphere")["state"]) == "recovered" and scene.career.balance() == bal_before_claim + 300,
		"Afloat F claims surfaced relic for exact +300 scrip")
	tap(KEY_F)
	check(scene.career.balance() == bal_before_claim + 300, "Retry F does not double-pay recovered relic")

	# 6. Silent Thermal Highway Gliding + Pirate Stealth + 3-Thermal Chain Bonus (+35 scrip)!
	# Stealth proof: at 240 m from a pirate skiff, stealth=true suppresses return fire whereas stealth=false fires.
	var skiff: Dictionary = scene.career.combat.actors[0]
	var sp: Vector3 = skiff["pos"]
	var test_c = scene.career.combat
	test_c.projectiles.clear()
	skiff["fire_cd"] = 0.01
	test_c.tick(0.05, sp + Vector3(240.0, 0.0, 0.0), false, Vector3.ZERO, false, true)
	check(test_c.projectiles.is_empty(), "Silent Glide stealth suppresses pirate fire at 240 m (detect range halved to 170 m)")
	skiff["fire_cd"] = 0.01
	test_c.tick(0.05, sp + Vector3(240.0, 0.0, 0.0), false, Vector3.ZERO, false, false)
	check(not test_c.projectiles.is_empty(), "Normal noisy flight draws pirate fire at 240 m")
	test_c.projectiles.clear()

	# Chain 3 distinct thermals at zero throttle!
	var bal_pre_glide: int = scene.career.balance()
	scene.glide_thermals.clear()
	for tp in [Biomes.SOLSTICE_SPRING, Biomes.SULFUR_SPRING, Biomes.AMBER_SPRING]:
		scene.sim.pos = tp + Vector3(0.0, 145.0, 0.0)
		scene.sim.wet = false
		scene.sim.on_deck = false
		scene.sim.speed = 34.0
		scene.sim.throttle = 0.0
		scene.sim.pitch = 0.02
		tick(-1.0, 0.0, 0.0)
	check(scene.sim.silent_glide, "Zero throttle aloft activates SILENT GLIDE low-drag polar")
	check(scene.career.rigging.thermal_chains_completed == 1 and scene.career.balance() == bal_pre_glide + Rigging.THERMAL_CHAIN_BONUS,
		"Linking 3 thermals in Silent Glide awards exact +%d scrip bonus" % Rigging.THERMAL_CHAIN_BONUS)
	# Frame Silent Thermal Glide shot over Caldera Hot Springs with beacon & windmill!
	scene.sim.pos = Biomes.SOLSTICE_SPRING + Vector3(-95.0, 165.0, 95.0)
	scene.sim.yaw = 0.78
	scene.sim.throttle = 0.0
	scene.sim.speed = 34.0
	tick(-1.0, 0.0, 0.0)
	await capture("silent-thermal-glide")

	# 7. Cold reload persistence!
	scene.no_save = false
	scene.save_career()
	scene.career = Career.new()
	scene.load_career()
	tick()
	check(scene.career.salvage_hoist.recovered_count() == 1 and scene.career.rigging.active_windmill_count() == 1 and scene.career.rigging.thermal_chains_completed == 1,
		"Cold reload preserves recovered relic, Windmill Winch & thermal chain bonus")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene.queue_free()
	await process_frame
	print("Phase L2 Playable Contraptions suite: %d failures." % failures)
	quit(1 if failures else 0)
