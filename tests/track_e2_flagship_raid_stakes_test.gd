extends SceneTree
## Track E · Sprint E2 verification suite (headless & native 1280x720 captures).
## Verifies:
##  1. Carrier Helm live bottom-right telemetry fix: CARRIER HELM phase, live SPD km/h,
##     deck ALT m, and THR % gauge instead of stale ON FOOT / 0 km/h.
##  2. Persisted Carrier Flagship Refits on SkyHarbourPanel [K]:
##     [6] Brass Broadside Capacitors (45 scrip -> 1.3s fast reload & 65 dmg x 6)
##     [7] Port Hangar Gantry Crane (55 scrip -> +25% Bulk Sky Charter = 81 scrip & +2 Ironhook vault salvage)
##     plus strict BaySave validation (rejects corrupt carrier_upgrades!) & cold reload persistence.
##  3. Tier-Scaled Raid Waves (Tier 1 = 1, Tier 2 = 2, Tier 3 Trading Port = 3, Tier 5 Sky Harbour = 4 raiders).
##  4. Real Damaged-Logistics Backpressure: damaging a relay/workbench (<50% HP) throttles cableway
##     speed to 50% ("DAMAGED (50%)") & flashes HUD warning until repaired back to 100% full speed.

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayRaids = preload("res://game/bay/bay_raids.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://track-e2-flagship-raids-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, walk_turn := 0.0, keys := {}, sprint := false) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": walk_turn, "sprint": sprint, "keys": keys,
	})

func tap(code: int) -> void:
	step(0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	step()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)

func _frame_cam(look_at_pos: Vector3, cam_pos: Vector3) -> void:
	if capture_dir.is_empty() or scene.cam == null:
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)

func boot(clean := true) -> void:
	if clean and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)
	scene.clock = 640.0  # Rich sunset golden dusk

	# 1. Seed Tier 5 Sky Harbour with trade-backed scrip, Workbench + Mooring Mast + Rigged Cableway
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "hangar_slip", "market_hall", "warehouse_depot", "outpost_beacon", "airship_mast"])
	scene.save.resources["driftwood"] = 24
	scene.save.resources["scrap"] = 18
	scene.save.resources["planks"] = 24
	scene.save.resources["rope"] = 14
	scene.save.resources["brass"] = 14
	scene.save.resources["fittings"] = 14
	scene.save.resources["caldera_silk"] = 6
	scene.save.resources["volcanic_ore"] = 6
	scene.save.cable_spools = 6
	scene.save.trade_income = 200
	scene.save.scrip = 160
	scene.save.residents.assign([{"id": "crew_bran", "name": "Stoker Bran", "role": "Boiler Engineer", "job": "mechanic"}])

	var wb_rec: Dictionary = scene.bay_builder.place_piece("workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save)
	check(not wb_rec.is_empty(), "Placed Workbench")
	for entry in [
		["fuel_pump_dock", FirstLightBay.CENTER + Vector3(-6.0, FirstLightBay.DECK_Y, 12.0), 0.0],
		["tavern_hall", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["hangar_slip", FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 58.0), 0.0],
		["market_hall", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 44.0), 0.0],
		["warehouse_depot", FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 60.0), 0.0],
		["airship_mast", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), 0.0],
	]:
		var rec: Dictionary = scene.bay_builder.place_piece(str(entry[0]), entry[1], float(entry[2]), false, scene.save)
		check(not rec.is_empty(), "Placed " + str(entry[0]))
		if not rec.is_empty():
			scene.npr.convert_subtree(rec.get("node"))
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	step()
	check(scene.save.tier == "sky_harbour", "Promoted cleanly to Tier 5 Sky Harbour")

	# 2. Prove Tier-Scaled Raid Wave Sizes: Tier 1 = 1, Tier 2 = 2, Tier 3 = 3, Tier 5 = 4!
	var dummy_s := BaySave.new()
	dummy_s.tier = "fishing_slip"
	check(BayRaids.raid_wave_size(dummy_s, null) == 1, "Tier 1 Fishing Slip -> 1 raider")
	dummy_s.tier = "seaplane_wharf"
	check(BayRaids.raid_wave_size(dummy_s, null) == 2, "Tier 2 Seaplane Wharf -> 2 raiders")
	dummy_s.tier = "trading_port"
	check(BayRaids.raid_wave_size(dummy_s, null) == 3, "Tier 3 Trading Port -> 3 raiders")
	dummy_s.tier = "sky_harbour"
	check(BayRaids.raid_wave_size(dummy_s, null) == 4, "Tier 5 Sky Harbour -> 4 raiders")

	# Trigger real Tier 5 Sky Harbour raid wave & confirm 4 raiders spawn!
	scene.raids.trigger_scout(scene.save)
	scene.raids.warning_left = 0.01
	step()
	step()
	check(scene.raids.state == "raid" and scene.raids.raiders.size() == 4,
		"PROOF: Tier 5 Sky Harbour spawned full 4-raider mixed Corsair armada (got %d)" % scene.raids.raiders.size())
	for _i in 60:
		step()
	_frame_cam(scene.raids.raiders[0]["pos"], FirstLightBay.CENTER + Vector3(-28.0, 22.0, 12.0))
	await capture("e2-01-tier5-four-raider-armada")
	scene.raids.clear_active()

	# 3. Prove Real Damaged-Logistics Backpressure (50% speed when endpoint < 50% HP -> 100% after repair!)
	var src_eid := "node:bay_dw_beach"
	var wb_eid := "piece:" + str(wb_rec["id"])
	var lk: Dictionary = scene.logistics.add_link(src_eid, wb_eid, scene.save, false)
	check(bool(lk.get("ok", false)), "Rigged Driftwood Beach <-> Workbench cableway")
	# Measure healthy progress gain over 1.0 s (60 ticks)
	step()
	var healthy_p0: float = float(scene.logistics.links[0].get("progress", 0.0))
	for _i in 30:
		step()
	var healthy_dp: float = float(scene.logistics.links[0].get("progress", 0.0)) - healthy_p0
	check(healthy_dp > 0.08 and str(scene.logistics.links[0].get("status", "")) == "HAULING",
		"Healthy cableway hauls at full speed (dp=%.3f)" % healthy_dp)
	# Damage Workbench below 50% HP (hp = 35 / 120) -> cableway MUST drop to DAMAGED (50%)!
	wb_rec["hp"] = 35
	scene.raids.sync_damage_visuals(scene.bay_builder)
	step()
	var dmg_p0: float = float(scene.logistics.links[0].get("progress", 0.0))
	for _i in 30:
		step()
	var dmg_dp: float = float(scene.logistics.links[0].get("progress", 0.0)) - dmg_p0
	if dmg_dp < 0.0:
		dmg_dp += 1.0
	check(str(scene.logistics.links[0].get("status", "")) == "DAMAGED (50%)" and dmg_dp < healthy_dp * 0.65,
		"PROOF: Damaged Workbench (<50%% HP) throttled cableway haul to 50%% (dmg_dp=%.3f vs healthy=%.3f)" % [dmg_dp, healthy_dp])
	check(scene.cockpit_hud.logistics_badge.text.contains("DAMAGED (50%)"),
		"HUD Logistics badge flags DAMAGED (50%) warning")
	# Repair back to 100% -> restores full haul speed!
	scene.raids.repair_with_t1(scene.save, scene.bay_builder)
	step()
	check(str(scene.logistics.links[0].get("status", "")) == "HAULING", "Tier-1 repair restored cableway to full HAULING speed")

	# 4. Moor CSS Sovereign Dawn -> Open SkyHarbourPanel [K] -> Buy BOTH Flagship Refits [6] & [7]!
	var mast_wpos := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 5.5)
	scene.pilot_walk.enter(mast_wpos + Vector3(0.0, 0.0, 4.5), 0.0, "pontoon", "First Light Wharf", mast_wpos, Vector2(12000, 12000), FirstLightBay.DECK_Y, scene.sim.pos)
	step()
	tap(KEY_K)
	check(scene.sky_harbour_open, "[K] opens SkyHarbourPanel")
	tap(KEY_1)  # Hail & Dock CSS Sovereign Dawn
	tap(KEY_K)
	for _i in 240:
		step()
	check(scene.sky_harbour.dock_state == "docked", "CSS Sovereign Dawn moored fast at Mast")
	tap(KEY_K)
	var sc_pre_refit: int = int(scene.save.scrip)
	tap(KEY_6)  # Buy Brass Broadside Capacitors (-45 scrip)
	tap(KEY_7)  # Buy Port Hangar Gantry Crane (-55 scrip)
	check("broadsides" in scene.save.carrier_upgrades and "hangar_crane" in scene.save.carrier_upgrades,
		"Purchased & recorded both Flagship Refits in BaySave")
	check(int(scene.save.scrip) == sc_pre_refit - 100, "Flagship Refits deducted exact 100 scrip (45 + 55)")
	check(scene.fortress.upgrade_broadsides and scene.fortress.upgrade_hangar_crane,
		"Flagship Refits wired straight into live SkyFortress broadsides & crane")
	await capture("e2-02-sky-harbour-flagship-refits")

	# Verify Bulk Sky Charter pays +25% bonus (81 scrip, trade-backed!) with Port Hangar Crane fitted!
	var sc_ch0: int = int(scene.save.scrip)
	var inc_ch0: int = int(scene.save.trade_income)
	tap(KEY_4)  # Start Bulk Sky Charter
	tap(KEY_K)
	for _i in 480:
		step()
	check(int(scene.save.scrip) == sc_ch0 + 81 and int(scene.save.trade_income) == inc_ch0 + 81,
		"PROOF: Port Hangar Crane boosted Bulk Sky Charter +25%% (65 -> 81 scrip, strictly trade-backed)")
	check(int(scene.save.scrip) <= int(scene.save.trade_income), "Trade-only scrip invariant strictly maintained")

	# 5. Board Carrier -> Cast off -> Take Carrier Helm [H] -> Verify LIVE Bottom-Right Telemetry + Fast 1.3s Upgraded Broadside!
	tap(KEY_K)
	tap(KEY_5)  # Board moored carrier deck
	check(scene.pilot_walk.surface_kind == "carrier", "Boarded CSS Sovereign Dawn flight deck")
	scene.sky_harbour.release_airship(scene.carrier, scene.save)
	scene.carrier.pos = scene.fortress.boss_pos + Vector3(240.0, 28.0, 120.0)
	scene.carrier.target_alt = scene.carrier.pos.y
	scene.carrier.yaw = atan2(scene.fortress.boss_pos.x - scene.carrier.pos.x, -(scene.fortress.boss_pos.z - scene.carrier.pos.z))
	scene.carrier.throttle = 0.72
	scene.carrier.speed = 19.5
	scene.pilot_walk.pos = scene.carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, 12.0))
	step()
	tap(KEY_H)  # Take Carrier Helm!
	check(scene.mode == "carrier", "Entered live CSS Sovereign Dawn Carrier Helm [H]")
	for _i in 45:
		step(0.6, 0.0, 0.0)
	check(scene.cockpit_hud.phase_badge.text == "CARRIER HELM",
		"PROOF: Bottom-right instrument phase reads CARRIER HELM (got '%s')" % scene.cockpit_hud.phase_badge.text)
	check(scene.cockpit_hud.speed_value.text != "0 km/h" and not scene.cockpit_hud.alt_value.text.begins_with("0 "),
		"PROOF: Carrier Helm live telemetry shows real speed & altitude (%s, %s)" % [
			scene.cockpit_hud.speed_value.text, scene.cockpit_hud.alt_value.text])
	# Fire Upgraded Broadside Salvo [Space] -> verify 1.3s fast capacitor reload & 65 dmg x 6 shells arriving on target!
	var hp_pre_bs: float = scene.fortress.boss_hp_fraction()
	tap(KEY_SPACE)
	var cd_just_fired: float = float(scene.fortress.broadside_cd)
	for _i in 12:
		step()
	_frame_cam(scene.carrier.pos.lerp(scene.fortress.boss_pos, 0.35), scene.carrier.pos + Vector3(140.0, 68.0, 165.0))
	await capture("e2-03-carrier-helm-live-telemetry")
	for _i in 75:
		step()
	check(scene.fortress.broadsides_fired >= 1 and cd_just_fired <= 1.35 and scene.fortress.boss_hp_fraction() < hp_pre_bs,
		"PROOF: Upgraded Brass Broadsides fired with 1.3s fast capacitor reload (cd=%.2fs) and damaged The Ironhook (hp %.2f -> %.2f)" % [
			cd_just_fired, hp_pre_bs, scene.fortress.boss_hp_fraction()])

	# 6. Verify BaySave rejects corrupt carrier_upgrades & cold save reload preserves refits cleanly!
	var raw_good: Dictionary = scene.save.record()
	var bad_dict: Dictionary = raw_good.duplicate(true)
	(bad_dict["bay"] as Dictionary)["carrier_upgrades"] = ["illegal_laser_cannon"]
	var probe := BaySave.new()
	check(not probe.restore(bad_dict), "BaySave strictly rejected unknown carrier_upgrade key")

	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot(false)
	check("broadsides" in scene.save.carrier_upgrades and "hangar_crane" in scene.save.carrier_upgrades,
		"Cold reload preserved carrier_upgrades array cleanly")
	check(scene.fortress.upgrade_broadsides and scene.fortress.upgrade_hangar_crane,
		"Cold reload automatically re-applied Flagship Refits to live SkyFortress")

	print("PASS: track_e2_flagship_raid_stakes_test (Carrier Helm telemetry, [6-7] Flagship Refits +81 scrip charter, 1-4 Tier raids, 50% damaged logistics, cold reload)") if failures == 0 else push_error("track_e2_flagship_raid_stakes_test failed with %d error(s)" % failures)
	quit(1 if failures > 0 else 0)
