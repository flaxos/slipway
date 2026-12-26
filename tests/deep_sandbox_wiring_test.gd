extends SceneTree
## Sprint D5 Verification Suite:
##  1) 310 m CSS Sovereign Dawn Carrier Helm (H): steer/throttle/climb, Slipway Truce broadside lock
##     in Sunbreak Shoals, 6-Gun Brass Broadside Salvo outside Truce, & launch seaplane from deck (E).
##  2) Multi-Purpose Harpoon (Shift): sever The Ironhook lift balloon (visible roll/altitude drop),
##     tether roaming Corsair Skiff, & long-range Brass Wreck Pod grapple.
##  3) The Ironhook Belly Vault Siege -> physical salvage ONLY (+6 Brass, +4 Volcanic Ore, +4 Caldera Silk)
##     with strictly 0 direct scrip (scrip == 0 == trade_income).
##  4) Live M Bay & Claims Map Ironhook tracking + Peaceful Harbour suppression!

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const Biomes = preload("res://game/biomes.gd")

var _failures: Array[String] = []
var _capture_dir := ""
var _low_mode := false

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("FAIL: " + msg)

func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			_capture_dir = args[i + 1]
		elif args[i].begins_with("--capture-dir="):
			_capture_dir = args[i].trim_prefix("--capture-dir=")
		elif args[i] == "--low":
			_low_mode = true

func _snap(filename: String) -> void:
	if _capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	for _i in 6:
		await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	var prefix := "low_" if _low_mode else ""
	var out := _capture_dir.path_join(prefix + filename)
	var err := img.save_png(out)
	_check(err == OK, "Capture %s saved cleanly" % out)

func _frame_cam(scene: Node, pos: Vector3, look: Vector3) -> void:
	var cam: Camera3D = scene.cam
	if cam != null:
		cam.global_position = pos
		cam.look_at(look, Vector3.UP)

func _aim_craft_at(scene: Node, target: Vector3, dist_m := 135.0) -> void:
	scene.mode = "craft"
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.speed = 42.0
	var offset := Vector3(dist_m * 0.72, 18.0, dist_m * 0.68)
	var sp: Vector3 = target + offset
	scene.sim.pos = sp
	var to_t: Vector3 = (target - sp).normalized()
	scene.sim.yaw = atan2(to_t.x, -to_t.z)
	scene.sim.pitch = asin(clampf(to_t.y, -0.7, 0.7))

func _initialize() -> void:
	_parse_args()
	_run.call_deferred()

func _run() -> void:
	var scene := Bay.instantiate()
	scene.no_save = true
	scene.force_low_cli = _low_mode
	get_root().add_child(scene)
	await process_frame
	await process_frame
	scene.process_mode = Node.PROCESS_MODE_DISABLED

	scene.clock = 218.0
	scene.save.peaceful_harbour = false
	scene.save.scrip = 0
	scene.save.trade_income = 0

	# ------------------------------------------------------------------
	# 1. CSS SOVEREIGN DAWN CARRIER HELM (H) & SLIPWAY TRUCE BROADSIDE LOCK
	# ------------------------------------------------------------------
	# Position carrier in neutral Sunbreak Shoals with player + Albatross on dorsal deck
	scene.carrier.pos = Vector3(120.0, 260.0, 120.0)
	scene.carrier.target_alt = 260.0
	scene.carrier.yaw = 0.4
	scene.carrier.speed = 12.0
	var deck_p: Vector3 = scene.carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, 12.0))
	scene.sim.pos = scene.carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, -14.0))
	scene.sim.yaw = scene.carrier.yaw
	scene.sim.on_deck = true
	scene.sim.wet = false
	scene.pilot_walk.enter(deck_p, scene.carrier.yaw, "carrier", "CSS Sovereign Dawn", scene.carrier.pos, Vector2(Leviathan.DECK_HALF_WID, Leviathan.DECK_HALF_LEN), scene.carrier.deck_world_y(), scene.sim.pos)
	scene.mode = "foot"

	# Press H -> take Carrier Helm!
	scene.step_input(0.05, {"keys": {KEY_H: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.mode == "carrier" and scene.carrier.helm_active, "KEY_H engaged 310 m CSS Sovereign Dawn Carrier Helm")

	# Steer, accelerate, and climb carrier!
	var cpos0: Vector3 = scene.carrier.pos
	var cyaw0: float = scene.carrier.yaw
	for _i in 25:
		scene.step_input(0.1, {"power": 1.0, "turn": 0.9, "nose": 0.8, "keys": {}})
	_check(scene.carrier.pos.distance_to(cpos0) > 25.0 and absf(scene.carrier.yaw - cyaw0) > 0.35 and scene.carrier.pos.y > cpos0.y + 8.0,
		"Carrier Helm steered, accelerated & climbed smoothly (dist=%.1f m, dy=%.1f m)" % [
			scene.carrier.pos.distance_to(cpos0), scene.carrier.pos.y - cpos0.y])

	# Verify Slipway Truce blocks broadsides inside safe Sunbreak Shoals!
	scene.carrier.pos = FirstLightBay.CENTER + Vector3(0.0, 260.0, 0.0)
	scene.step_input(0.05, {"keys": {KEY_SPACE: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.fortress.broadsides_fired == 0 and scene.combat.projectiles.is_empty(),
		"SLIPWAY TRUCE locked 6-Gun Carrier Broadsides inside Sunbreak Shoals")

	# Sail CSS Sovereign Dawn into Red-Arch Pirate Reef alongside 195 m The Ironhook -> Fire 6-Gun Broadside!
	scene.fortress.reset_boss()
	scene.carrier.pos = scene.fortress.boss_pos + Vector3(240.0, 12.0, 120.0)
	scene.carrier.target_alt = scene.carrier.pos.y
	scene.carrier.yaw = -0.55
	scene.step_input(0.05, {"keys": {KEY_SPACE: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.fortress.broadsides_fired == 1 and scene.combat.projectiles.size() >= 6,
		"6-Gun Brass Broadside Salvo fired at The Ironhook in Red-Arch Reef (shells=%d)" % scene.combat.projectiles.size())

	# Step 0.35 s so tracers streak across sky between Sovereign Dawn & The Ironhook -> capture!
	for _i in 7:
		scene.step_input(0.05, {"keys": {}})
	scene._update_conditions(true)
	_frame_cam(scene, scene.carrier.pos + Vector3(175.0, 72.0, 185.0), scene.fortress.boss_pos.lerp(scene.carrier.pos, 0.45))
	await _snap("d5-01-carrier-helm-broadside-ironhook.png")

	# Press E from Carrier Helm -> launch cleanly into Albatross cockpit on moving runway!
	scene.step_input(0.05, {"keys": {KEY_E: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.mode == "craft" and not scene.carrier.helm_active and scene.sim.on_deck,
		"KEY_E launched from Carrier Helm into parked Albatross cockpit on flight deck")

	# ------------------------------------------------------------------
	# 2. MULTI-PURPOSE HARPOON (SHIFT): IRONHOOK BALLOON SEVER + SKIFF TETHER + WRECK GRAPPLE
	# ------------------------------------------------------------------
	# Strike The Ironhook's Port Lift-Balloon twice from port flank with Harpoon (Shift) -> shatters balloon & tilts hull!
	scene.combat.projectiles.clear()
	scene.fortress.reset_boss()
	for _shot in 2:
		scene.combat.harpoon_cd = 0.0
		var pb_pos: Vector3 = scene.fortress.subsystem_world_pos("port_balloon")
		var sp_port: Vector3 = scene.fortress.local_to_world(Vector3(-125.0, 22.0, 0.0))
		scene.mode = "craft"
		scene.sim.wet = false
		scene.sim.on_deck = false
		scene.sim.speed = 42.0
		scene.sim.pos = sp_port
		var d_p: Vector3 = (pb_pos - sp_port).normalized()
		scene.sim.yaw = atan2(d_p.x, -d_p.z)
		scene.sim.pitch = asin(clampf(d_p.y, -0.7, 0.7))
		scene.step_input(0.05, {"keys": {KEY_SHIFT: true}})
		scene.step_input(0.05, {"keys": {}})
	_check(float(scene.fortress.sub_hp["port_balloon"]) <= 0.0 and scene.fortress.subsystems_broken >= 1,
		"Harpoon [Shift] shattered The Ironhook's Port Lift-Balloon (hp=%.0f)" % float(scene.fortress.sub_hp["port_balloon"]))
	# Tick 2.5 s so The Ironhook visibly tilts & drops altitude from severed balloon!
	for _i in 25:
		scene.step_input(0.1, {"power": 0.4, "keys": {}})
	_check(absf(scene.fortress.boss_roll) > 0.14,
		"Severed lift balloon visibly tilted The Ironhook (roll=%.2f rad)" % scene.fortress.boss_roll)

	_aim_craft_at(scene, scene.fortress.boss_pos, 145.0)
	scene._sync_world_views(0.05)
	scene._update_conditions(true)
	_frame_cam(scene, scene.fortress.boss_pos + Vector3(-148.0, 56.0, 128.0), scene.fortress.boss_pos + Vector3(0.0, 6.0, 0.0))
	await _snap("d5-02-harpoon-ironhook-balloon-sever.png")

	# Tether roaming Corsair Skiff with Shift Harpoon!
	var sk1: Dictionary = scene.combat.actor_by_id("corsair_skiff_1")
	_check(not sk1.is_empty(), "Roaming Corsair Skiff #1 active in Red-Arch Reef")
	scene.combat.harpoon_cd = 0.0
	_aim_craft_at(scene, sk1["pos"] as Vector3, 95.0)
	scene.step_input(0.05, {"keys": {KEY_SHIFT: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.combat.harpoon_target_id == "corsair_skiff_1",
		"Harpoon [Shift] latched brass tether onto Corsair Skiff #1 (target=%s)" % scene.combat.harpoon_target_id)

	# Long-range Brass Wreck Pod grapple via Shift Harpoon (55 m range > standard 46 m F reach!)
	scene.combat.harpoon_cd = 0.0
	var wc_pos: Vector3 = scene.wreck_field.relic_crates[0]["world_pos"]
	scene.sim.pos = wc_pos + Vector3(0.0, 18.0, 50.0)
	scene.sim.yaw = 0.0
	scene.sim.pitch = -0.25
	scene.step_input(0.05, {"keys": {KEY_SHIFT: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.craft_slung_crates.size() == 1,
		"Harpoon [Shift] reeled Brass Wreck Pod from 53 m onto Albatross wing sling (%d/2)" % scene.craft_slung_crates.size())

	# ------------------------------------------------------------------
	# 3. IRONHOOK BELLY VAULT CRACK -> PHYSICAL SALVAGE ONLY (STRICTLY 0 SCRIP!)
	# ------------------------------------------------------------------
	var br0 := int(scene.save.resources["brass"])
	var ore0 := int(scene.save.resources["volcanic_ore"])
	var silk0 := int(scene.save.resources["caldera_silk"])
	# Approach from beneath the dreadnought belly directly targeting the exposed Treasure Vault Core!
	scene.fortress.sub_hp["stbd_balloon"] = 0.0
	scene.fortress.sub_hp["dorsal_flak"] = 0.0
	for _v in 3:
		if not scene.fortress.boss_alive:
			break
		scene.combat.harpoon_cd = 0.0
		var vp: Vector3 = scene.fortress.vault_world_pos()
		var sp_v: Vector3 = scene.fortress.local_to_world(Vector3(0.0, -78.0, 18.0))
		scene.mode = "craft"
		scene.sim.pos = sp_v
		var dv: Vector3 = (vp - sp_v).normalized()
		scene.sim.yaw = atan2(dv.x, -dv.z)
		scene.sim.pitch = asin(clampf(dv.y, -0.8, 0.8))
		scene.step_input(0.05, {"keys": {KEY_SHIFT: true}})
		scene.step_input(0.05, {"keys": {}})
	_check(not scene.fortress.boss_alive and scene.fortress.dreadnoughts_sunk >= 1,
		"Cracked The Ironhook Belly Treasure Vault (sunk=%d)" % scene.fortress.dreadnoughts_sunk)
	_check(int(scene.save.resources["brass"]) >= br0 + 6
		and int(scene.save.resources["volcanic_ore"]) >= ore0 + 4
		and int(scene.save.resources["caldera_silk"]) >= silk0 + 4,
		"The Ironhook dropped high-tier physical salvage (+%d Brass, +%d Ore, +%d Silk)" % [
			int(scene.save.resources["brass"]) - br0,
			int(scene.save.resources["volcanic_ore"]) - ore0,
			int(scene.save.resources["caldera_silk"]) - silk0])
	_check(scene.save.scrip == 0 and scene.save.trade_income == 0,
		"STRICT TRADE-ONLY SCRIP INVARIANT: 0 scrip awarded from Carrier/Harpoon/Ironhook (scrip=%d)" % scene.save.scrip)

	# ------------------------------------------------------------------
	# 4. LIVE M MAP IRONHOOK TRACKING & PEACEFUL HARBOUR SUPPRESSION
	# ------------------------------------------------------------------
	scene.fortress.reset_boss()
	scene.step_input(0.05, {"keys": {KEY_M: true}})
	scene.step_input(0.05, {"keys": {}})
	_check(scene.map_open and scene.map_panel._canvas.data.has("ironhook_pos"),
		"M Bay & Claims Map plots live 195 m The Ironhook marker in Red-Arch Pirate Reef")
	await _snap("d5-03-map-ironhook-tracker.png")

	# Peaceful Harbour ON -> hides The Ironhook, combat actors, and map marker cleanly!
	scene.save.peaceful_harbour = true
	scene._sync_world_views(0.05)
	scene._sync_map_panel()
	_check(not scene.fortress_view.visible and not scene.combat_view.visible and not scene.map_panel._canvas.data.has("ironhook_pos"),
		"Peaceful Harbour cleanly suppressed The Ironhook, combat patrols & map threat marker")

	var final_roll: float = scene.fortress.boss_roll
	scene.queue_free()
	await process_frame
	if _failures.is_empty():
		print("PASS: deep_sandbox_wiring_test (carrier_helm=ok, truce_lock=ok, broadside_6=ok, harpoon_balloon_tilt=%.2f, skiff_tether=ok, wreck_grapple=ok, ironhook_salvage=ok, scrip=0, peaceful=ok)" % final_roll)
		quit(0)
	else:
		printerr("FAILED deep_sandbox_wiring_test (%d failures)" % _failures.size())
		quit(1)
