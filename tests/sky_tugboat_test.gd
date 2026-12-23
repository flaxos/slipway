extends SceneTree
## Phase L4 · Sky-Tugboat Physics test suite:
##   1. Pre-L4 save migration & strict corruption rejection (tow_glider + balloons_relocated).
##   2. Glider-Barge hitch at Wren's Grotto [G], coupled tow_drag_force, banked turn swing & live TOW TENSION gauge.
##   3. Extreme tension snap -> adrift afloat -> F water re-hook recovery.
##   4. Final approach release [G] onto Kiln Crown Airfield -> autonomous flare -> exact +220/+45 bullseye payout & non-duplication.
##   5. Live Balloon Tugboat: Harpoon [Shift] detaches & hitches a 76 m Hot-Spring Balloon, towed > 120 m with twin brass hawsers
##      & BALLOON TUG gauge, [G] drops anchor over Solstice Hot Spring (over_spring=true, balloons_relocated=1).
##   6. Grand Chart Table displays active glider tow vector + Gliders 1/3 intel.
##   7. Cold reload preserves completed glider, bullseye, relocated balloon coords & exact balance.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Biomes = preload("res://game/biomes.gd")
const TowGlider = preload("res://game/tow_glider.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://sky-tugboat-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("L4 FAIL: " + msg)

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
	c.scrip = 1200
	var pre := c.record()
	pre.erase("tow_glider")
	pre["rigging"].erase("balloons_relocated")
	var rc := Career.new()
	check(rc.restore(pre) and rc.tow_glider.completed.is_empty() and rc.rigging.balloons_relocated == 0,
		"Pre-L4 save migrates cleanly with empty tow_glider and balloons_relocated=0")

	var bad_id := c.record()
	bad_id["tow_glider"] = {"completed": ["bogus_glider"], "bullseyes": [], "total_earned": 220}
	check(not Career.new().restore(bad_id), "Rejects unknown tow_glider contract ID")

	var bad_dup := c.record()
	bad_dup["tow_glider"] = {"completed": ["kiln_airfield_glider", "kiln_airfield_glider"], "bullseyes": [], "total_earned": 440}
	check(not Career.new().restore(bad_dup), "Rejects duplicate tow_glider completed ID")

	var bad_bull := c.record()
	bad_bull["tow_glider"] = {"completed": [], "bullseyes": ["kiln_airfield_glider"], "total_earned": 45}
	check(not Career.new().restore(bad_bull), "Rejects bullseye without completed contract")

	var bad_pay := c.record()
	bad_pay["tow_glider"] = {"completed": ["kiln_airfield_glider"], "bullseyes": ["kiln_airfield_glider"], "total_earned": 999}
	check(not Career.new().restore(bad_pay), "Rejects tow_glider total_earned mismatch")

	var bad_reloc := c.record()
	bad_reloc["rigging"]["balloons_relocated"] = -2
	check(not Career.new().restore(bad_reloc), "Rejects negative balloons_relocated")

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
	scene.career.scrip = 2000

	# 1. Hitch Glider-Barge at Wren's Grotto [G]
	scene.sim = Flight.new()
	scene.sim.pos = Career.GROTTO + Vector3(-14.0, 0.0, 12.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_G)
	check(scene.career.tow_glider.is_towing() and scene.career.tow_glider.active_id == "kiln_airfield_glider",
		"KEY_G hitches Kiln Crown Glider-Barge at Wren's Grotto")

	# 2. Fly banked turn approaching Kiln Crown Airfield -> verify tow drag, swing-out roll, cable tension & TOW TENSION gauge
	scene.sim.pos = Vector3(880.0, 148.0, -530.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.has_flown = true
	scene.sim.speed = 36.0
	scene.sim.throttle = 0.58
	scene.career.tow_glider.pos = scene.sim.pos + Vector3(-56.0, -2.0, -14.0)
	scene.career.tow_glider.vel = Vector3(24.0, 0.0, 4.0)
	for _i in 24:
		tick(0.0, 0.0, 0.35)
	check(scene.career.tow_glider.tow_drag_force(scene.sim.speed) > 1.0 and scene.career.tow_glider.tension > 0.05,
		"Glider-Barge applies real tow drag & live cable tension (%.2f)" % scene.career.tow_glider.tension)
	check(scene.cockpit_hud.steam_bar.caption.text.begins_with("TOW TENSION"),
		"HUD gauge switches to TOW TENSION during glider tow (%s)" % scene.cockpit_hud.steam_bar.caption.text)
	# Frame hero banking tow shot (camera behind & right looking forward past glider toward Albatross & Kiln mesa!)
	scene.cam.position = scene.career.tow_glider.pos + Vector3(-22.0, 9.0, 20.0)
	scene.cam.look_at(scene.sim.pos + Vector3(8.0, 0.0, 0.0))
	await capture("glider-barge-banking-tow")

	# Open Chart Table briefly to capture active Glider LZ vector!
	tap(KEY_M)
	check(scene.chart_view.visible and scene.chart_view.intel_label.text.contains("Gliders 0/3"), "Chart Table shows active Glider Tow readout")
	await capture("chart-sky-tugboat-route")
	tap(KEY_ESCAPE)

	# 3. Test extreme tension snap -> adrift afloat -> F water re-hook!
	for _i in 95:
		scene.career.tow_glider.pos = scene.sim.pos + Vector3(-85.0, 0.0, 0.0)
		var ev: Dictionary = scene.career.tow_glider.tick(DT, scene.sim.pos, Vector3(36, 0, 0), scene.sim.yaw, false, Vector3.ZERO)
		if bool(ev.get("snapped", false)):
			break
	check(scene.career.tow_glider.is_gliding(), "Sustained extreme tension snaps tow cable cleanly")
	scene.career.tow_glider.stage = "adrift"
	scene.career.tow_glider.pos = Vector3(520.0, 0.9, -460.0)
	scene.sim.pos = Vector3(528.0, 0.9, -460.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_F)
	check(scene.career.tow_glider.is_towing(), "Afloat F re-hooks adrift Glider-Barge")

	# 4. Final approach release [G] onto Kiln Crown Hilltop Airfield -> autonomous flare -> BULLSEYE!
	var bal_pre_g: int = scene.career.balance()
	var target: Vector3 = TowGlider.contract_spec("kiln_airfield_glider")["target"]
	scene.sim.pos = target + Vector3(-42.0, 14.0, 0.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.speed = 32.0
	scene.career.tow_glider.pos = target + Vector3(-68.0, 12.0, 0.0)
	scene.career.tow_glider.vel = Vector3(24.0, -1.2, 0.0)
	scene.career.tow_glider.yaw = PI * 0.5
	tap(KEY_G)
	check(scene.career.tow_glider.is_gliding(), "KEY_G releases Glider-Barge into autonomous flare glide")
	# Frame flare approach shot over the glowing green chalk landing zone!
	scene.cam.position = target + Vector3(-86.0, 26.0, 38.0)
	scene.cam.look_at(target + Vector3(-18.0, 6.0, 0.0))
	await capture("glider-barge-bullseye-flare")
	var delivered := false
	for _i in 60 * 10:
		tick()
		if not scene.career.tow_glider.is_active():
			delivered = true
			break
	check(delivered and scene.career.balance() == bal_pre_g + 220 + 45,
		"Glider-Barge flares into chalk zone for exact +265 scrip (+220 base +45 bullseye, got %d)" % (scene.career.balance() - bal_pre_g))
	check("kiln_airfield_glider" in scene.career.tow_glider.bullseyes, "Recorded bullseye bonus")

	# Repeat attempt does NOT double-pay!
	scene.career.tow_glider.accept("kiln_airfield_glider", target + Vector3(-30.0, 10.0, 0.0), PI * 0.5)
	scene.career.tow_glider.pos = target + Vector3(-10.0, 6.0, 0.0)
	scene.career.tow_glider.release()
	for _i in 60 * 5:
		tick()
		if not scene.career.tow_glider.is_active():
			break
	check(scene.career.balance() == bal_pre_g + 265, "Repeat landing never double-pays base or bullseye")

	# 5. Live Balloon Tugboat: Harpoon [Shift] detaches & hitches a 76 m Hot-Spring Lift Balloon -> tow > 120 m -> drop anchor [G] over Solstice!
	var b_start := Biomes.SOLSTICE_SPRING + Vector3(-280.0, 38.0, 0.0)
	var b_res: Dictionary = scene.career.rigging.place_module("balloon", b_start, scene.career.balance())
	var bid := str(b_res["id"])
	var bn: Dictionary = scene.career.rigging.node_by_id(bid)
	bn["inflation"] = 1.0
	var b_wp: Vector3 = scene.career.rigging.node_world_pos(bn)
	scene.sim.pos = b_wp + Vector3(-75.0, 2.0, 0.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.pitch = 0.0
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.speed = 32.0
	scene.career.combat.harpoon_cd = 0.0
	tick()
	tap(KEY_SHIFT)
	check(scene.career.rigging.tug_balloon_id == bid, "Harpoon [Shift] hitches live Hot-Spring Lift Balloon for tugging")
	check(scene.cockpit_hud.steam_bar.caption.text.begins_with("BALLOON TUG"), "HUD gauge switches to BALLOON TUG")
	# Tow east toward Solstice Hot Spring cauldron (> 200 m!)
	for _i in 60 * 9:
		scene.sim.pos = scene.sim.pos.move_toward(Biomes.SOLSTICE_SPRING + Vector3(60.0, 178.0, 0.0), DT * 34.0)
		scene.sim.yaw = PI * 0.5
		tick()
	var towed_wp: Vector3 = scene.career.rigging.node_world_pos(scene.career.rigging.node_by_id(bid))
	check(towed_wp.distance_to(b_wp) > 120.0, "Live balloon towed > 120 m across open sky (moved %.0f m)" % towed_wp.distance_to(b_wp))
	scene.cam.position = towed_wp + Vector3(-68.0, 24.0, 88.0)
	scene.cam.look_at(towed_wp.lerp(scene.sim.pos, 0.5))
	await capture("balloon-tugboat-relocation")
	tap(KEY_G)
	check(scene.career.rigging.tug_balloon_id.is_empty() and scene.career.rigging.balloons_relocated == 1,
		"KEY_G drops balloon anchor & increments balloons_relocated")
	check(bool(scene.career.rigging.node_by_id(bid)["over_spring"]), "Relocated balloon detects Solstice Hot Spring below")

	# 6. Cold reload persistence!
	var saved: Dictionary = scene.career.record()
	var reloaded := Career.new()
	check(reloaded.restore(saved) and reloaded.tow_glider.completed.size() == 1 and reloaded.tow_glider.bullseyes.size() == 1
		and reloaded.rigging.balloons_relocated == 1 and reloaded.balance() == scene.career.balance(),
		"Cold reload preserves glider completion, bullseye, relocated balloon & exact balance")

	scene.free()
	await process_frame
	print("Phase L4 Sky-Tugboat Physics suite: %d failures." % failures)
	quit(1 if failures else 0)
