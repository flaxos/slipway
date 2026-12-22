extends SceneTree
## Milestone R5 · Living Archipelago, Weathered Craft Shaders, Brass Flak Defense Turrets,
## 4-Biome Carrier Bulk Trade, Dynamic Rigging Raids & On-Foot Deck Gunnery verification suite.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Biomes = preload("res://game/biomes.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const WorldEconomy = preload("res://game/world_economy.gd")
const Rigging = preload("res://game/rigging.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://living-world-r5-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("R5 FAIL: " + label)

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

	# 1. Pre-R5 save migration & strict economy corruption rejection
	var mig := Career.new()
	var leg := mig.record()
	leg.erase("economy")
	check(mig.restore(leg), "Pre-R5 save without 'economy' migrates cleanly")
	check(mig.economy.total_crates() == 0 and mig.economy.raids_repelled == 0, "Migrated economy starts clean")

	var bad_good := mig.record()
	bad_good["economy"] = {"hold": {"unobtanium": 1}, "spent_trade": 60, "total_earned": 0, "trades_completed": 0, "raids_repelled": 0}
	check(not Career.new().restore(bad_good), "Rejects unknown regional commodity ID")

	var bad_cap := mig.record()
	bad_cap["scrip"] = 1000
	bad_cap["economy"] = {"hold": {"timber_hemp": 4, "red_spice": 4}, "spent_trade": 600, "total_earned": 0, "trades_completed": 0, "raids_repelled": 0}
	check(not Career.new().restore(bad_cap), "Rejects regional crate count exceeding 310 m Carrier bulk cap (6)")

	var bad_neg := mig.record()
	bad_neg["economy"] = {"hold": {}, "spent_trade": -50, "total_earned": 0, "trades_completed": 0, "raids_repelled": 0}
	check(not Career.new().restore(bad_neg), "Rejects negative spent_trade")

	# 2. Boot live scene and verify Living Archipelago ambient life & crew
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
	scene.career.clock = 205.0
	scene.career.scrip = 1800
	scene.career.lifelines.spools = 4

	check(scene.living_world._gulls.size() >= 15, "LivingWorld populated circling coastal seagulls (%d)" % scene.living_world._gulls.size())
	check(scene.living_world._smoke_puffs.size() >= 16, "LivingWorld populated hearth chimney smoke puffs (%d)" % scene.living_world._smoke_puffs.size())
	check(scene.living_world._skiffs.size() >= 4, "LivingWorld populated bobbing coastal fishing skiffs (%d)" % scene.living_world._skiffs.size())
	check(scene.living_world._traders.size() == 4, "LivingWorld populated 4 cruising Merchant Airships across the 4 Grand Regions")
	check(scene.living_world._crew_nodes.size() == 3, "LivingWorld populated interactive On-Foot NPC Crew (Jack, Ada, Bram)")

	# Capture 1: Sunbreak Shoals living wooden pontoon village with weathered timber, chimney smoke, skiffs, gulls & Jack!
	scene.sim.pos = Vector3(-6.0, 0.9, 10.0)
	scene.sim.yaw = -1.25
	scene.sim.wet = true
	scene.sim.on_deck = false
	scene.sim.speed = 0.0
	scene.sim.throttle = 0.0
	for _i in 12:
		tick()
	if not capture_dir.is_empty():
		await process_frame
		var pills_r: Rect2 = scene.cockpit_hud.pills_row.get_global_rect()
		var inst_r: Rect2 = scene.cockpit_hud.instruments_panel.get_global_rect()
		check(pills_r.end.x <= inst_r.position.x - 4.0, "Docked action chips stay completely clear of right-hand Flight Instruments (%.0f <= %.0f)" % [pills_r.end.x, inst_r.position.x])
	scene.cam.position = Vector3(-4.0, 11.5, 32.0)
	scene.cam.look_at(Vector3(-34.0, 4.5, 10.0))
	await capture("sunbreak-living-timber-village")

	# 3. 4-Biome Regional Trade & 310 m Carrier Bulk Hold (KEY_V)!
	var bal0: int = scene.career.balance()
	tap(KEY_V)
	tap(KEY_V)
	check(scene.career.economy.total_crates() == 2 and scene.career.balance() == bal0 - 120, "KEY_V loaded 2 crates of Sun-Cured Timber & Hemp (-120 scrip)")
	check(absf(scene.career.cargo_mass() - scene.career.lifelines.spool_mass() - 180.0) < 0.1, "Regional trade crates add real weight to cockpit cargo mass (%.1f kg)" % scene.career.cargo_mass())
	tap(KEY_V)
	check(scene.career.economy.total_crates() == WorldEconomy.PLANE_CRATE_CAP, "Aircraft hold caps cleanly at 2 crates before boarding 310 m Carrier")

	# Land aboard 310 m CSS Sovereign Dawn inside Sunbreak Shoals -> bulk hold scales up to 6 crates!
	scene.career.leviathan.pos = Vector3(1180.0, 215.0, -240.0)
	scene.career.leviathan.yaw = 0.35
	scene.sim.pos = scene.career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, 16.0))
	scene.sim.yaw = scene.career.leviathan.yaw
	scene.sim.wet = false
	scene.sim.on_deck = true
	scene.sim.has_flown = true
	scene.sim.speed = 0.0
	tick()
	for _k in 5:
		tap(KEY_V)
	check(scene.career.economy.total_crates() == WorldEconomy.CARRIER_CRATE_CAP, "310 m Carrier bulk hold expands capacity to 6/6 crates (got %d)" % scene.career.economy.total_crates())

	# Capture 2: Upgraded 310 m CSS Sovereign Dawn (weathered timber flight deck, stitched-silk envelopes, riveted brass bridge, funnels, pennant + nearby merchant airship!)
	# Position Trader #0 nearby in the sky for dramatic living-sky scale
	var trader0: Node3D = scene.living_world._traders[0]["node"]
	trader0.position = scene.career.leviathan.pos + Vector3(135.0, 48.0, -110.0)
	scene.cam.position = scene.career.leviathan.local_to_world(Vector3(145.0, 58.0, 140.0))
	scene.cam.look_at(scene.career.leviathan.pos + Vector3(0.0, 18.0, -20.0))
	await capture("sovereign-dawn-upgraded-craft")

	# Cruise Carrier into Caldera Hot Springs (Solstice Hub) and sell all 6 Timber crates for 2.2x BOOM (+810 scrip)!
	scene.career.leviathan.pos = Biomes.SOLSTICE_HUB + Vector3(-260.0, 12.0, 180.0)
	scene.sim.pos = scene.career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, 16.0))
	scene.sim.on_deck = true
	tick()
	var bal_pre_sell: int = scene.career.balance()
	tap(KEY_V)
	check(scene.career.economy.total_crates() == 0 and scene.career.economy.trades_completed == 6, "Sold all 6 bulk carrier crates in Caldera Hot Springs")
	check(scene.career.balance() == bal_pre_sell + 6 * 135, "Credited exact +810 scrip 2.2× Regional Boom payout (delta=%d)" % (scene.career.balance() - bal_pre_sell))

	# 4. 7th R2 Buildable Module: Brass Flak Defense Turret (KEY_7) & Dynamic Rigging Pirate Raid!
	var sp := Biomes.SULFUR_SPRING
	scene.sim.pos = sp + Vector3(-110.0, 58.0, 95.0)
	scene.sim.yaw = 0.72
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.speed = 34.0
	tick()

	tap(KEY_I)
	check(scene.rigging_mode, "Opened Rigging View for Brass Flak Defense Turret construction")
	tap(KEY_1)
	scene.rigging_cursor = sp + Vector3(-48.0, 0.9, 36.0)
	tap(KEY_ENTER)
	tap(KEY_7)
	var bal_pre_turret: int = scene.career.balance()
	scene.rigging_cursor = sp + Vector3(36.0, 1.2, 22.0)
	tap(KEY_ENTER)
	check(scene.career.rigging.nodes.size() == 2 and str(scene.career.rigging.nodes[1]["kind"]) == "turret", "Placed 7th R2 module: Brass Flak Defense Turret via KEY_7")
	check(scene.career.balance() == bal_pre_turret - 145, "Brass Flak Defense Turret deducted exact 145 scrip")
	tap(KEY_L)
	tap(KEY_5)
	scene.rigging_cursor = sp + Vector3(0.0, 30.0, 0.0)
	tap(KEY_ENTER)
	tap(KEY_L)
	tap(KEY_I)
	for _i in 30:
		scene.career.rigging.tick(0.35)
	check(scene.career.rigging.cycle_payout() == 170, "Rigging network payout includes Brass Flak Defense Turret security bonus (%d)" % scene.career.rigging.cycle_payout())

	# Trigger Rigging Pirate Raid directly from Grand Chart Table (M -> 7)!
	tap(KEY_M)
	check(scene.chart_view.visible and scene.chart_view.raid_btn.visible, "Grand Chart Table shows live '7 · Rig Raid' button once rigging exists")
	tap(KEY_7)
	check(not scene.chart_view.visible and scene.career.economy.raid_active, "KEY_7 in Chart Table triggered Red Alert Pirate Raid on player rigging!")

	# Watch Brass Flak Defense Turret autonomously track & fire flak shells at incoming Raid Corsairs!
	var turret_shots := 0
	for _i in 120:
		tick()
		for p in scene.career.combat.projectiles:
			if str(p.get("kind", "")) == "gunner_shell":
				turret_shots += 1
				break
	check(turret_shots > 0, "Player-built Brass Flak Defense Turret autonomously opened fire on Raid Corsairs! (frames_with_flak=%d)" % turret_shots)

	# Capture 3: Dramatic low-angle shot of Brass Flak Defense Turret on its wooden gun-raft firing flak skyward at Raid Corsairs beneath our quilted Hot-Spring Lift Balloon!
	var t_pos: Vector3 = scene.career.rigging.node_world_pos(scene.career.rigging.nodes[1])
	var r1: Dictionary = scene.career.combat.actor_by_id("raid_skiff_1")
	if not r1.is_empty():
		r1["pos"] = t_pos + Vector3(-22.0, 52.0, -68.0)
		r1["alive"] = true
		r1["hp"] = 55.0
	var r2: Dictionary = scene.career.combat.actor_by_id("raid_skiff_2")
	if not r2.is_empty():
		r2["pos"] = t_pos + Vector3(32.0, 62.0, -90.0)
		r2["alive"] = true
		r2["hp"] = 60.0
	scene.career.rigging.nodes[1]["fire_cd"] = 0.0
	for _f in 3:
		tick()
	scene.cam.position = t_pos + Vector3(30.0, 14.0, 38.0)
	scene.cam.look_at(t_pos + Vector3(-8.0, 16.0, -24.0))
	await capture("flak-turret-rig-raid-defense")

	# Finish repelling both raid skiffs and verify exact +210 scrip Raid Defense Bounty!
	var bal_pre_raid: int = scene.career.balance()
	for a in scene.career.combat.actors:
		if bool(a.get("raid", false)):
			a["hp"] = 0.0
			a["alive"] = false
	tick()
	check(not scene.career.economy.raid_active and scene.career.economy.raids_repelled == 1, "Repelling both raid skiffs completes Rigging Raid cleanly")
	check(scene.career.balance() == bal_pre_raid + WorldEconomy.RAID_BOUNTY, "Repelling pirate raid credited exact +210 scrip Guild Defense Bounty")

	# 5. On-Foot Crew Dialogue (Bram) & Manual On-Foot Heavy Carrier Deck Turret Gunnery!
	scene.career.leviathan.pos = Biomes.DEADMANS_ARCH + Vector3(360.0, 210.0, 280.0)
	scene.career.leviathan.yaw = -0.85
	scene.sim.pos = scene.career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, -10.0))
	scene.sim.yaw = scene.career.leviathan.yaw
	scene.sim.on_deck = true
	scene.sim.wet = false
	scene.sim.speed = 0.0
	tick()
	# Step out on foot onto moving 310 m carrier deck (E)
	tap(KEY_E)
	check(scene.pilot_walk.active and scene.pilot_walk.surface_kind == "carrier", "Stepped out On-Foot aboard moving 310 m CSS Sovereign Dawn")
	# Walk beside Gunner Bram on deck and press F to talk!
	scene.pilot_walk.pos = scene.career.leviathan.local_to_world(Vector3(13.0, Leviathan.DECK_OFFSET_Y, -10.0))
	tick()
	tap(KEY_F)
	check(scene.cockpit_hud.radio_card.visible, "Pressing F beside Gunner Bram on deck triggered live crew Radio Card dialogue")

	# Walk to starboard forward twin-brass deck gun sponson and press F to man the Heavy Deck Turret!
	scene.pilot_walk.pos = scene.career.leviathan.local_to_world(Vector3(14.0, Leviathan.DECK_OFFSET_Y, -62.0))
	tick()
	tap(KEY_F)
	check(scene.carrier_turret_mode, "Pressing F beside CSS Sovereign Dawn gun sponson entered Manual Carrier Deck Turret Mode!")
	# Aim slightly left & up and fire twin 35-dmg heavy brass flak bursts!
	var sk2: Dictionary = scene.career.combat.actor_by_id("corsair_skiff_2")
	var gun_wpos: Vector3 = scene.pilot_walk.pos + Vector3.UP * 2.4
	if not sk2.is_empty():
		var aim_dir := Vector3(sin(scene.carrier_turret_yaw), 0.12, -cos(scene.carrier_turret_yaw)).normalized()
		sk2["pos"] = gun_wpos + aim_dir * 95.0
		sk2["alive"] = true
		sk2["hp"] = 80.0
	var proj_before: int = scene.career.combat.projectiles.size()
	for _i in 6:
		tick(0.0, 0.2, 0.3, {KEY_CTRL: true})
	check(scene.career.combat.projectiles.size() > proj_before, "Manual Carrier Deck Turret fired live 35-dmg twin brass flak shells!")
	await capture("onfoot-carrier-deck-turret")

	# Step off deck turret (F) and re-board cockpit (E)
	tap(KEY_F)
	check(not scene.carrier_turret_mode and scene.pilot_walk.active, "KEY_F exits Carrier Deck Turret cleanly back onto moving flight deck")
	scene.pilot_walk.pos = scene.sim.pos + Vector3(2.0, 0.0, 0.0)
	tick()
	tap(KEY_E)
	check(not scene.pilot_walk.active, "KEY_E cleanly re-boards parked aircraft from carrier deck")

	# 6. Full cold-reload persistence check
	var saved: Dictionary = scene.career.record()
	var reloaded := Career.new()
	check(reloaded.restore(saved), "Milestone R5 career record reloads cleanly with turret + economy + raid stats")
	check(reloaded.economy.trades_completed == 6 and reloaded.economy.raids_repelled == 1, "Regional trades & repelled raids persist across cold reload")
	check(reloaded.rigging.nodes.size() == 3 and str(reloaded.rigging.nodes[1]["kind"]) == "turret", "Brass Flak Defense Turret persists across cold reload")
	check(reloaded.balance() == scene.career.balance(), "Exact scrip balance persists across cold reload")

	scene.free()
	await process_frame
	print("Milestone R5 Living Archipelago, Craft, Turrets & Trade suite: %d failures." % failures)
	quit(1 if failures else 0)
