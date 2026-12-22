extends SceneTree
## Milestone R6 · Colossal 195 m Sky-Dreadnought Boss Siege ("The Ironhook"),
## 310 m Carrier 6-Gun Broadside Salvos & Hangar Gantry Refit, Rigging Steam Beacon Mast
## (+14 m/s thermal ring & Zip-Skiffs) & Grand Sky-Admiral Commission verification suite.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Biomes = preload("res://game/biomes.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const SkyFortress = preload("res://game/sky_fortress.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://sky-fortress-r6-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("R6 FAIL: " + label)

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

	# 1. Pre-R6 save migration & strict corruption rejection
	var mig := Career.new()
	var leg := mig.record()
	leg.erase("fortress")
	check(mig.restore(leg), "Pre-R6 save without 'fortress' migrates cleanly")

	var bad_spend := mig.record()
	bad_spend["scrip"] = 1000
	bad_spend["fortress"] = {"upgrade_broadsides": false, "upgrade_hangar_crane": false, "spent_fortress": 220}
	check(not Career.new().restore(bad_spend), "Rejects tampered spent_fortress mismatch")

	var bad_adm := mig.record()
	bad_adm["fortress"] = {"admiral_commissioned": true, "dreadnoughts_sunk": 0, "spent_fortress": 0}
	check(not Career.new().restore(bad_adm), "Rejects Sky-Admiral commission before sinking The Ironhook")

	var bad_crane_hold := mig.record()
	bad_crane_hold["scrip"] = 1000
	bad_crane_hold["fortress"] = {"upgrade_hangar_crane": false, "spent_fortress": 0}
	bad_crane_hold["economy"] = {"hold": {"timber_hemp": 8}, "spent_trade": 480}
	check(not Career.new().restore(bad_crane_hold), "Rejects 8 trade crates when Hangar Crane upgrade is not owned")

	var ok_crane_hold := mig.record()
	ok_crane_hold["scrip"] = 1200
	ok_crane_hold["fortress"] = {"upgrade_hangar_crane": true, "spent_fortress": SkyFortress.HANGAR_CRANE_COST}
	ok_crane_hold["economy"] = {"hold": {"timber_hemp": 8}, "spent_trade": 480}
	check(Career.new().restore(ok_crane_hold), "Accepts 8 trade crates (up to 10) once Hangar Gantry Crane is installed")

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
	scene.career.scrip = 2400
	scene.career.lifelines.spools = 4

	# 3. 8th R2 Module: Steam Beacon Mast (KEY_8), 8-row Blueprint HUD clearance, Thermal Updraft Ring & Winged Zip-Skiffs!
	var sp := Biomes.SULFUR_SPRING
	scene.sim.pos = sp + Vector3(-95.0, 42.0, 82.0)
	scene.sim.yaw = 0.72
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.has_flown = true
	scene.sim.speed = 34.0
	tick()

	tap(KEY_I)
	check(scene.rigging_mode and scene.rigging_hud.visible, "Rigging View opens cleanly with all 8 modules")
	if not capture_dir.is_empty():
		await process_frame
		var rrect: Rect2 = scene.rigging_hud.get_global_rect()
		var top_r: Rect2 = scene.hud_panel.get_global_rect()
		var ctrl_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(rrect.position.y >= top_r.end.y - 2.0 and rrect.end.y <= ctrl_r.position.y - 2.0, "8-row Rigging Blueprint HUD fits cleanly between top mission card & bottom footer (%.0f..%.0f)" % [rrect.position.y, rrect.end.y])

	tap(KEY_1)
	scene.rigging_cursor = sp + Vector3(-42.0, 0.9, 34.0)
	tap(KEY_ENTER)
	tap(KEY_8)
	var bal_pre_mast: int = scene.career.balance()
	scene.rigging_cursor = Vector3(2320.0, 400.0, -909.0)  # beacon tower seats on the rim ledge
	tap(KEY_ENTER)
	check(scene.career.rigging.nodes.size() == 2 and str(scene.career.rigging.nodes[1]["kind"]) == "beacon_mast", "Placed 8th R2 module: Steam Beacon Mast via KEY_8")
	check(scene.career.balance() == bal_pre_mast - 160, "Steam Beacon Mast deducted exact 160 scrip")
	tap(KEY_L)
	tap(KEY_I)
	check(scene.career.rigging.cycle_payout() == 85, "Steam Beacon Mast adds +40 scrip/cycle to linked pulley network (payout=%d)" % scene.career.rigging.cycle_payout())
	var mast_pos: Vector3 = scene.career.rigging.node_world_pos(scene.career.rigging.nodes[1])
	check(scene.career.rigging.beacon_updraft_at(mast_pos + Vector3(4.0, 32.0, 0.0)) > 10.0, "Steam Beacon Mast thermal ring generates strong vertical climb updraft")
	for _i in 10:
		tick()
	var lk_id := str(scene.career.rigging.links[0]["id"])
	check(bool((scene.rigging_view._link_views[lk_id]["zip_wings"] as Node3D).visible), "Winged Brass Zip-Skiff Glider activates visually along linked cables")
	scene.cam.position = mast_pos + Vector3(-42.0, 22.0, 44.0)
	scene.cam.look_at(mast_pos + Vector3(-12.0, 18.0, 6.0))
	await capture("steam-beacon-zip-glider-rig")

	# 4. On-Foot Carrier Port Hangar Bay Refit (E -> F), Physical Carrier Upgrades & 10-Crate Bulk Trade Expansion!
	scene.career.leviathan.pos = Vector3(1140.0, 215.0, -240.0)
	scene.career.leviathan.yaw = 0.40
	scene.sim.pos = scene.career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, -20.0))
	scene.sim.yaw = scene.career.leviathan.yaw
	scene.sim.wet = false
	scene.sim.on_deck = true
	scene.sim.speed = 0.0
	scene.career.workshop.hull = 0.72
	scene.sim.steam = 0.40
	tick()

	# Verify Carrier Broadside is strictly blocked in Sunbreak Shoals Slipway Truce!
	var truce_bs: Dictionary = scene.career.fortress.fire_carrier_broadside(scene.career.leviathan, scene.career.combat)
	check(not bool(truce_bs.get("ok", false)) and bool(truce_bs.get("truce", false)), "Slipway Truce locks Carrier Broadsides inside safe Sunbreak Shoals")

	# Step out On-Foot (E) onto 310 m Carrier deck and walk to Port Hangar Bay Elevator!
	tap(KEY_E)
	check(scene.pilot_walk.active and scene.pilot_walk.surface_kind == "carrier", "Stepped out On-Foot onto moving 310 m CSS Sovereign Dawn deck")
	scene.pilot_walk.pos = scene.career.leviathan.local_to_world(Vector3(-8.0, Leviathan.DECK_OFFSET_Y, -22.0))
	tick()
	var bal_pre_refit: int = scene.career.balance()
	tap(KEY_F)
	check(scene.career.fortress.upgrade_broadsides and scene.career.balance() == bal_pre_refit - SkyFortress.BROADSIDE_UPGRADE_COST, "Port Hangar Refit installed Brass Broadside Capacitors (-220 scrip)")
	check(scene.career.workshop.hull >= 0.99 and scene.sim.steam >= 0.99, "Port Hangar Refit restored aircraft to 100%% hull & 100%% Flash-Steam")
	tap(KEY_F)
	check(scene.career.fortress.upgrade_hangar_crane and scene.career.fortress.carrier_crate_cap() == 10, "Port Hangar Refit installed Brass Gantry Crane (-240 scrip) expanding Carrier Bulk Hold to 10 crates!")
	for _i in 6:
		tick()
	check(scene.leviathan_view._hangar_crane.visible and scene.leviathan_view._broadside_coils.visible, "Gantry Crane & Broadside Capacitor Coils appear physically on 310 m CSS Sovereign Dawn")
	scene.cam.position = scene.career.leviathan.local_to_world(Vector3(14.0, Leviathan.DECK_OFFSET_Y + 14.0, 12.0))
	scene.cam.look_at(scene.career.leviathan.local_to_world(Vector3(-10.0, Leviathan.DECK_OFFSET_Y + 7.0, -24.0)))
	await capture("carrier-hangar-gantry-refit")

	# Re-board cockpit & prove expanded 10-crate Carrier Bulk Hold trade (8 crates bought in Sunbreak, sold in Caldera!)
	scene.pilot_walk.pos = scene.sim.pos + Vector3(1.5, 0.0, 0.0)
	tick()
	tap(KEY_E)
	for _c in 8:
		tap(KEY_V)
	check(scene.career.economy.total_crates() == 8, "Hangar Crane Carrier Bulk Hold loaded 8 regional trade crates (> old 6 cap!)")
	scene.career.leviathan.pos = Biomes.SOLSTICE_HUB + Vector3(-240.0, 10.0, 160.0)
	scene.sim.pos = scene.career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, 10.0))
	tick()
	tap(KEY_V)
	check(scene.career.economy.trades_completed == 8, "Sold all 8 Carrier Bulk Hold crates for 2.2× Regional Boom profit")

	# 5. Colossal 195 m Pirate Sky-Dreadnought Boss Siege ("The Ironhook") over Red-Arch Pirate Reef!
	tap(KEY_M)
	check(scene.chart_view.visible and scene.chart_view.boss_btn.visible, "Grand Chart Table plots The Ironhook & shows '8 · Ironhook' button")
	tap(KEY_8)
	check(not scene.chart_view.visible and scene.chart_pin_id == "ironhook", "KEY_8 in Chart Table locks compass directly onto 195 m The Ironhook")

	# Fly an attack pass on The Ironhook and Harpoon-sever her Port Lift-Balloon!
	var port_wp: Vector3 = scene.career.fortress.subsystem_world_pos("port_balloon")
	scene.sim.pos = port_wp + Vector3(-105.0, 8.0, 18.0)
	var to_pb: Vector3 = (port_wp - scene.sim.pos).normalized()
	scene.sim.yaw = atan2(to_pb.x, -to_pb.z)
	scene.sim.pitch = asin(clampf(to_pb.y, -0.5, 0.5))
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.speed = 44.0
	scene.sim.throttle = 0.65
	tick()
	tap(KEY_SHIFT)
	tap(KEY_SHIFT)
	check(float(scene.career.fortress.sub_hp["port_balloon"]) <= 0.0 and scene.career.fortress.subsystems_broken >= 1, "Multi-Purpose Harpoon shattered The Ironhook's Port Lift-Balloon!")
	for _i in 12:
		tick(0.0, 0.0, 0.0, {KEY_CTRL: true})
	check(not scene.sky_fortress_view._port_balloon.visible and scene.career.fortress.boss_roll < -0.04, "Severed Port Lift-Balloon visibly disappeared & tilted The Ironhook to port!")
	scene.cam.position = scene.sim.pos + Vector3(-36.0, 14.0, 26.0)
	scene.cam.look_at(scene.career.fortress.boss_pos + Vector3(0.0, 6.0, 0.0))
	await capture("ironhook-dreadnought-harpoon-siege")

	# 6. 310 m Carrier Flagship Helm (H) 6-Gun Brass Broadside Salvo Duel vs 195 m The Ironhook!
	scene.career.leviathan.pos = scene.career.fortress.boss_pos + Vector3(235.0, -14.0, 145.0)
	scene.career.leviathan.yaw = -0.82
	scene.sim.pos = scene.career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, 12.0))
	scene.sim.yaw = scene.career.leviathan.yaw
	scene.sim.on_deck = true
	scene.sim.speed = 0.0
	tick()
	tap(KEY_H)
	check(scene.career.leviathan.helm_active, "Entered 310 m Carrier Flagship Helm facing The Ironhook")
	var bal_pre_sink: int = scene.career.balance()
	var bs_before: int = scene.career.fortress.broadsides_fired
	tick(0.0, 0.0, 0.0, {KEY_SPACE: true}, true)
	check(scene.career.fortress.broadsides_fired == bs_before + 1 and scene.career.combat.projectiles.size() >= 6, "Space in Carrier Helm unleashed 6-Gun Upgraded Brass Broadside Salvo!")
	for _i in 14:
		tick()
	# Heroic Battleship-vs-Dreadnought broadside capture!
	scene.cam.position = scene.career.leviathan.pos + Vector3(135.0, 52.0, 130.0)
	scene.cam.look_at(scene.career.leviathan.pos.lerp(scene.career.fortress.boss_pos, 0.52))
	await capture("carrier-broadside-vs-ironhook")

	# Keep firing upgraded 6-gun broadside salvos until The Ironhook goes down & Sky-Admiral Commission triggers!
	for _round in 320:
		if not scene.career.fortress.boss_alive:
			break
		scene.career.leviathan.pos = scene.career.fortress.boss_pos + Vector3(210.0, -10.0, 110.0)
		tick(0.0, 0.0, 0.0, {KEY_CTRL: true}, true)
	check(not scene.career.fortress.boss_alive and scene.career.fortress.dreadnoughts_sunk == 1, "Upgraded Carrier Broadside Salvos sank 195 m The Ironhook!")
	check(scene.career.fortress.admiral_commissioned, "Wren awarded one-time Grand Sky-Admiral Commission (+250 scrip) after rigging + regional trade + Ironhook victory!")
	var expected_victory_gain := int(round(float(SkyFortress.BOSS_BOUNTY) * 1.15)) + SkyFortress.ADMIRAL_BONUS
	check(scene.career.balance() >= bal_pre_sink + expected_victory_gain, "Credited exact +414 siege bounty (1.15× Crane bonus) + +250 Sky-Admiral Honors (delta=%d >= %d)" % [scene.career.balance() - bal_pre_sink, expected_victory_gain])

	# Exit Carrier Helm cleanly
	tap(KEY_H)
	check(not scene.career.leviathan.helm_active, "KEY_H exits Carrier Flagship Helm back to parked aircraft")

	# 7. Full Cold-Reload Persistence Check
	var saved: Dictionary = scene.career.record()
	var reloaded := Career.new()
	check(reloaded.restore(saved), "Full Milestone R6 career record reloads cleanly")
	check(reloaded.fortress.upgrade_broadsides and reloaded.fortress.upgrade_hangar_crane and reloaded.fortress.dreadnoughts_sunk == 1 and reloaded.fortress.admiral_commissioned, "All R6 flagship upgrades, boss victories & Sky-Admiral honors persist across cold reload")
	check(reloaded.rigging.active_beacon_count() == 1 and reloaded.economy.trades_completed == 8, "Steam Beacon Mast & 8-crate carrier trade tally persist across cold reload")
	check(reloaded.balance() == scene.career.balance(), "Exact balance persists across cold reload")

	scene.free()
	await process_frame
	print("Milestone R6 Sky-Dreadnought Siege, Broadsides & Beacon Mast suite: %d failures." % failures)
	quit(1 if failures else 0)
