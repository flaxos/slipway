extends SceneTree
## Milestone R4 · Sky-Piracy, Manual Nose Autocannons, AI/Manual Dorsal & Deck Gunners,
## Multi-Purpose Harpoon Launcher & Safe Slipway Truce verification suite.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Biomes = preload("res://game/biomes.gd")
const Combat = preload("res://game/combat_harpoon.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://pirates-harpoon-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("R4 FAIL: " + label)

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

	# 1. Pre-R4 migration & strict corruption rejection
	var mig := Career.new()
	var leg := mig.record()
	leg.erase("combat")
	check(mig.restore(leg), "Pre-R4 save without 'combat' migrates cleanly")

	var bad_spend := mig.record()
	bad_spend["combat"] = {"gunner_hired": false, "spent_combat": 120}
	check(not Career.new().restore(bad_spend), "Rejects tampered spent_combat when gunner un-hired")

	var bad_mode := mig.record()
	bad_mode["combat"] = {"gunner_hired": true, "spent_combat": 120, "gunner_mode": 9}
	check(not Career.new().restore(bad_mode), "Rejects invalid gunner_mode enum")

	# 2. Boot live scene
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
	scene.career.clock = 216.0
	scene.career.scrip = 1200

	# 3. Safe Haven Slipway Truce Enforcement inside Sunbreak Shoals!
	scene.sim.pos = Vector3(0.0, 0.9, 10.0)
	scene.sim.yaw = 0.0
	scene.sim.wet = true
	tick()
	var safe_fire: Dictionary = scene.career.combat.fire_nose_guns(scene.sim.pos, Vector3.FORWARD)
	check(not bool(safe_fire.get("ok", false)) and bool(safe_fire.get("truce", false)), "Slipway Truce blocks nose cannons inside safe Sunbreak Shoals")
	check(scene.career.combat.projectiles.is_empty(), "Zero player projectiles spawned inside neutral Sunbreak Shoals")

	# Hire Gunner Bram (-120 scrip) & cycle turret modes via KEY_COMMA!
	var bal0: int = scene.career.balance()
	tap(KEY_COMMA)
	check(scene.career.combat.gunner_hired and scene.career.balance() == bal0 - Combat.GUNNER_COST, "Hired Gunner Bram at Barnacle Jack's Workshop (-120 scrip)")
	tap(KEY_COMMA)
	check(scene.career.combat.gunner_mode == Combat.GunnerMode.MANUAL, "KEY_COMMA cycles gunner mode to MANUAL")
	tap(KEY_COMMA)
	tap(KEY_COMMA)
	check(scene.career.combat.gunner_mode == Combat.GunnerMode.AI_AUTO, "KEY_COMMA cycles gunner mode cleanly back to AI AUTO")

	# 4. Contested Red-Arch Pirate Reef: Harpoon Tether + Manual Nose Guns + AI Dorsal Gunner!
	var skiff: Dictionary = scene.career.combat.actor_by_id("corsair_skiff_1")
	var skiff_pos: Vector3 = skiff["pos"]
	scene.sim.pos = skiff_pos + Vector3(82.0, 4.0, 0.0)
	scene.sim.yaw = -PI * 0.5  # aiming directly west at corsair_skiff_1!
	scene.sim.pitch = 0.0
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.has_flown = true
	scene.sim.speed = 42.0
	scene.sim.throttle = 0.65
	tick()
	check(scene.cockpit_hud.reticle.visible, "Burnished Brass Targeting Lead Reticle activates in contested Red-Arch Pirate Reef")

	# Fire Multi-Purpose Harpoon (KEY_SHIFT) to tether & drag the Red-Pennant Skiff!
	tap(KEY_SHIFT)
	check(scene.career.combat.harpoon_target_id == "corsair_skiff_1", "Harpoon latched steel tether onto Red-Pennant Skiff #1")
	# Fire a burst of Manual Nose Autocannons (KEY_CTRL) while tethered!
	for _i in 6:
		tick(0.0, 0.0, 0.0, {KEY_CTRL: true})
	check(scene.career.combat.projectiles.size() > 0, "Nose autocannons & AI dorsal gunner spawned live golden/cyan tracer shells")
	scene.cam.position = scene.sim.pos + Vector3(18.0, 8.0, 14.0)
	tick(0.0, 0.0, 0.0, {KEY_CTRL: true})
	await capture("pirate-harpoon-dogfight")

	# Continue firing until skiff goes down and bounty (+85 scrip) is credited!
	var bal_pre_kill: int = scene.career.balance()
	for _i in 110:
		var sk: Dictionary = scene.career.combat.actor_by_id("corsair_skiff_1")
		if not bool(sk["alive"]):
			break
		var to_sk: Vector3 = (sk["pos"] as Vector3) - scene.sim.pos
		scene.sim.yaw = atan2(to_sk.x, -to_sk.z)
		scene.sim.pos = (sk["pos"] as Vector3) - to_sk.normalized() * 68.0
		tick(0.0, 0.0, 0.0, {KEY_CTRL: true})
	check(scene.career.combat.pirates_defeated >= 1 and scene.career.balance() >= bal_pre_kill + Combat.SKIFF_BOUNTY, "Downed Red-Pennant Skiff awarded +85 scrip bounty (defeated=%d)" % scene.career.combat.pirates_defeated)

	# 5. Multi-Purpose Harpoon Cargo Snatch & Rigging Cable Sever on 78 m Pirate Gunboat (The Red Brigand)!
	var gb: Dictionary = scene.career.combat.actor_by_id("pirate_gunboat")
	var gb_pos: Vector3 = gb["pos"]
	scene.career.combat.harpoon_cd = 0.0
	scene.sim.pos = gb_pos + Vector3(115.0, 6.0, 0.0)
	scene.sim.yaw = -PI * 0.5
	scene.sim.pitch = 0.0
	tick()
	var bal_pre_snatch: int = scene.career.balance()
	tap(KEY_SHIFT)
	check(scene.career.combat.prizes_snatched == 1 and scene.career.combat.cables_severed == 1, "Harpoon snatched mid-air cargo pod AND severed rigging cable on The Red Brigand!")
	check(scene.career.balance() == bal_pre_snatch + Combat.CARGO_PRIZE, "Mid-air cargo snatch credited exact +140 scrip sky-pirate prize")
	check(not bool(gb["cargo_intact"]) and bool(gb["rigging_cut"]), "The Red Brigand cargo pod visually removed & rigging crippled")
	scene.cam.position = scene.sim.pos + Vector3(26.0, 12.0, 26.0)
	for _i in 6:
		tick()
	await capture("gunboat-harpoon-cargo-snatch")

	# 6. Multi-Purpose Harpoon Cliff Anchor Bolt (R2 Rigging Synergy)!
	scene.career.combat.harpoon_cd = 0.0
	var nodes_before: int = scene.career.rigging.nodes.size()
	var spent_before: int = scene.career.rigging.spent_rigging
	scene.sim.pos = Vector3(1000.0, 60.0, -460.0)
	scene.sim.yaw = 0.0  # aiming north into the Kiln caldera's south wall, clear of hostiles
	scene.sim.pitch = 0.0
	tick()
	tap(KEY_SHIFT)
	check(scene.career.combat.anchors_bolted == 1 and scene.career.rigging.nodes.size() == nodes_before + 1, "Harpoon bolted a free Brass Cliff Anchor into real rock for R2 rigging")
	check(scene.career.rigging.spent_rigging == spent_before, "Harpoon anchor bolt cost 0 scrip")

	# 7. Grand 4-Biome Brass Chart Table showing Carrier, Pirates & Charter Convoy live!
	tap(KEY_M)
	check(scene.chart_view.visible, "Grand Chart Table opens displaying roaming pirates, Charter convoy & 310 m carrier")
	await capture("grand-chart-with-pirates-carrier")
	tap(KEY_ESCAPE)

	# 8. Cold-reload persistence check
	var saved: Dictionary = scene.career.record()
	var reloaded := Career.new()
	check(reloaded.restore(saved), "Milestone R4 career record reloads cleanly")
	check(reloaded.combat.gunner_hired and reloaded.combat.pirates_defeated >= 1 and reloaded.combat.prizes_snatched == 1 and reloaded.combat.cables_severed == 1 and reloaded.combat.anchors_bolted == 1, "All R4 combat, gunner, harpoon prize & anchor stats persist across cold reload")
	check(reloaded.balance() == scene.career.balance(), "Exact balance persists across cold reload")

	scene.free()
	await process_frame
	print("Milestone R4 Guns, Gunners, Harpoon & Pirates suite: %d failures." % failures)
	quit(1 if failures else 0)
