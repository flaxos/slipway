extends SceneTree
## Milestone R1 · Grand 4-Biome World, Hot-Spring Balloon Sky-Hub & Burnished Brass UI verification suite.

const Lagoon = preload("res://game/lagoon.tscn")
const Biomes = preload("res://game/biomes.gd")
const Career = preload("res://game/career.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://grand-biomes-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("R1 FAIL: " + label)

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

	# 1. Pure Spatial 4-Biome Engine math & smooth transitions
	var b_sun := Biomes.sample(Career.HOME)
	check(b_sun["id"] == Biomes.SUNBREAK and bool(b_sun["safe"]), "Barnacle Jack's sits inside safe Sunbreak Shoals")
	var b_cal := Biomes.sample(Biomes.SOLSTICE_HUB)
	check(b_cal["id"] == Biomes.CALDERA, "Solstice Balloon Hub sits in Caldera Hot Springs")
	var b_pir := Biomes.sample(Biomes.DEADMANS_ARCH)
	check(b_pir["id"] == Biomes.PIRATE_REEF and not bool(b_pir["safe"]), "Deadman's Arch sits in contested Red-Arch Pirate Reef")
	var b_cit := Biomes.sample(Biomes.HIGHSPIRE_CITADEL)
	check(b_cit["id"] == Biomes.CITADEL and bool(b_cit["above_cloud_deck"]), "Highspire Citadel sits in Cloud-Deck Citadel above the cloud sea")
	var b_mid := Biomes.weights(Vector3(1560.0, 40.0, -300.0))
	check(float(b_mid[Biomes.SUNBREAK]) > 0.15 and float(b_mid[Biomes.CALDERA]) > 0.15, "Biome weights blend smoothly across Sunbreak -> Caldera border")

	# 2. Boot scene cleanly on isolated save
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame

	# 3. Frame 1 · Sunbreak Shoals (vivid blue sky, yellow sand, wooden pontoons & Burnished Brass HUD)
	scene.career.clock = 212.0  # bright sunlit morning
	scene.sim.pos = Vector3(8.0, 0.9, 14.0)
	scene.sim.yaw = -0.62       # frame Jack's dock, swaying wooden pontoon village & yellow sand spit!
	scene.cam.position = Vector3(24.0, 11.5, 32.0)
	for _i in 35:
		tick()
	check(scene.cockpit_hud.region_badge.text.contains("SUNBREAK SHOALS"), "Brass HUD displays Sunbreak Shoals region badge")
	if not capture_dir.is_empty():
		await process_frame
		var top_left: Rect2 = scene.hud_panel.get_global_rect()
		var compass: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var instr: Rect2 = scene.cockpit_hud.instruments_panel.get_global_rect()
		var ctrl: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(not top_left.intersects(compass), "Brass HUD mission bezel clears top-center compass")
		check(not ctrl.intersects(instr), "Brass HUD footer clears bottom-right instruments")
		check(instr.end.x <= 1280.0 and instr.end.y <= 720.0, "Brass instruments fit inside 1280×720")
	await capture("sunbreak-shoals-brass-hud")

	# 4. Caldera Hot Springs · Thermal Updraft + Colossal Solstice Balloon Sky-Hub + Live Runway Landing!
	var updraft: float = scene.grand_regions.thermal_updraft_at(Biomes.SOLSTICE_SPRING + Vector3(0.0, 80.0, 0.0))
	check(updraft >= 5.0, "Solstice geothermal cauldron produces strong thermal updraft (%.1f m/s)" % updraft)
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.clock = 215.0
	scene.career.scrip = 1200
	scene.sim.pos = Vector3(2700.0, 315.0, -520.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.has_flown = true
	scene.sim.speed = 36.0
	scene.sim.throttle = 0.45
	scene.sim.vs = 0.0
	scene.cam.position = Vector3(2658.0, 328.0, -496.0)
	for _i in 25:
		tick()
	check(scene.cockpit_hud.region_badge.text.contains("CALDERA HOT SPRINGS"), "HUD updates to Caldera Hot Springs over Solstice")
	await capture("solstice-balloon-sky-hub")

	# Perform live amphibious runway touchdown onto Solstice Balloon Sky-Hub's 290 m wooden flight deck!
	scene.sim.pos = Vector3(2894.0, 293.0, -520.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.speed = 29.0
	scene.sim.throttle = 0.0
	scene.sim.vs = -1.8
	scene.sim.wet = false
	scene.sim.on_deck = false
	var contacts := 0
	for _i in 260:
		tick(-1.0, 0.0, 0.0)
		if scene.sim.impact_speed > 0.0:
			contacts += 1
	check(contacts == 0, "Solstice Balloon Sky-Hub landing had 0 collision strikes (got %d)" % contacts)
	check(scene.sim.on_deck and scene.sim.speed < 4.0, "Aircraft touched down and braked cleanly on Solstice 290 m flight deck (on_deck=%s, spd=%.1f)" % [str(scene.sim.on_deck), scene.sim.speed])
	check(scene.cockpit_hud.phase_badge.text == "ON RUNWAY", "HUD phase badge reads ON RUNWAY atop Solstice sky-deck")
	scene.career.workshop.hull = 0.72
	scene.sim.steam = 0.25
	tap(KEY_F)
	check(scene.sim.steam >= 0.99 and scene.career.workshop.hull >= 0.95, "F atop Solstice sky-deck tops up steam & patches hull")
	check(scene.workshop_port().contains("Solstice"), "Workshop [Tab] opens directly on Solstice Balloon Sky-Hub")
	scene.cam.position = scene.sim.pos + Vector3(-28.0, 12.0, 22.0)
	for _i in 12:
		tick()
	await capture("solstice-runway-landing")

	# 5. Red-Arch Pirate Reef · Terracotta Sandstone Sea-Arch Fly-Through
	scene.sim.pos = Vector3(-2880.0, 74.0, -680.0)
	scene.sim.yaw = -PI * 0.5
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.speed = 42.0
	scene.sim.throttle = 0.65
	scene.sim.vs = 0.0
	scene.cam.position = Vector3(-2835.0, 88.0, -650.0)
	var arch_contacts := 0
	for _i in 50:
		tick()
		if scene.sim.impact_speed > 0.0:
			arch_contacts += 1
	check(arch_contacts == 0, "Red-Arch Pirate Reef fly-through clear of collisions")
	check(scene.cockpit_hud.region_badge.text.contains("RED-ARCH PIRATE REEF"), "HUD switches to contested Red-Arch Pirate Reef")
	await capture("red-arch-pirate-reef")

	# 6. Cloud-Deck Citadel · Highspire 420 m Deck + Grand 4-Biome Chart Table Pinning
	scene.sim.pos = Vector3(205.0, 421.1, -4550.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.wet = false
	scene.sim.on_deck = true
	scene.sim.speed = 0.0
	scene.sim.throttle = 0.0
	scene.cam.position = Vector3(148.0, 444.0, -4510.0)
	for _i in 20:
		tick()
	check(scene.cockpit_hud.region_badge.text.contains("CLOUD-DECK CITADEL"), "HUD switches to Cloud-Deck Citadel above cloud sea")
	tap(KEY_M)
	check(scene.chart_view.visible, "Grand 4-Biome Chart Table opens cleanly")
	scene.chart_view.pin_requested.emit("grand:solstice_hub")
	tick()
	check(scene.chart_pin_id == "grand:solstice_hub", "Chart Table pins grand outer landmark Solstice Balloon Hub")
	if not capture_dir.is_empty():
		await process_frame
		var cr: Rect2 = scene.chart_view.get_global_rect()
		check(cr.position.x >= 0 and cr.position.y >= 0 and cr.end.x <= 1280.0 and cr.end.y <= 720.0, "Grand Chart Table fits within 1280×720")
	await capture("cloud-deck-citadel-chart")
	tap(KEY_ESCAPE)

	scene.free()
	await process_frame
	print("Milestone R1 Grand Biomes & Brass UI suite: %d failures." % failures)
	quit(1 if failures else 0)
