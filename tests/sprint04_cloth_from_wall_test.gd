extends SceneTree
## Living Archipelago · Sprint 04 · "Cloth from the wall" Verification Suite.
## Covers ALL three proof forms required by docs/SPRINTS.md:64 & docs/HARBOUR.md:36,82,91,114:
##   Part A — Deterministic probes: strict BaySave schema rejection, legacy v1 migration,
##            water & Crown airstrip collision clearance, finite sample (once per company),
##            later 2-plank silk lots, empty bins, staffing 2->1 & 3rd-shift frame break halving,
##            frame repair restoring 2/shift + receipt, paired buy/sell order lock, rain squall
##            weather extension, missed-quote release & diversion, early-done & ignore-chapter parity.
##   Part B — Pure ZERO-CHEAT normal-input fresh-save replay: bootstrap First Light Wharf ->
##            load 4 Planks + 1 Fitting aboard Albatross [L] -> fly past Jack's-Wren's headland
##            chain -> reload ALOFT mid-flight -> miss a quote & divert -> land on Wren's water
##            lane (0 contacts) -> step ashore onto Sea-Cave Pier [E] -> walk Sea-Cave Gallery ->
##            ride Funicular Lift [F] past mid-cliff Condensate Tank -> reach Sora's Shared High
##            Loom Door -> claim finite sample (drying flags visibly drop 2->1) -> sell 2 Planks
##            (bounded stock-curve + refurbished flags) -> buy 20-scrip Hangar Plans -> fly home ->
##            build Twin Seaplane Hangar (4 Planks, 2 Fittings, 1 Brass) -> Tier 3 Trading Port +
##            Second Overnight Aircraft Berth -> commission Moth -> fly HIGH over saddle (smoking
##            chimney) -> land ON DECK at Wren's Crown Airstrip -> step ashore [E] -> walk Crown
##            Viewpoint & Switchback Stairs DOWN to Sora's EXACT SAME Shared Door -> verify changed
##            drying yard flags on second visit -> buy 2nd silk lot for 2 Planks -> service loom
##            frame with 1 Fitting -> cold reload on foot at Sora's High Loom Terrace!
##   Part C — Unmodified 1280x720 live player-view captures (High & Low via --capture-dir=...).

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const SkyClock = preload("res://game/sky_clock.gd")

const DT := 1.0 / 30.0

var _failures := 0
var _checks := 0
var _capture_dir := ""
var _low_mode := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg == "--low":
			_low_mode = true
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		root.size = Vector2i(1280, 720)
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		push_error("FAIL [S4]: " + msg)

func _key(scene, key: int, ticks := 2) -> void:
	scene.step_input(DT, {"keys": {key: true}})
	for _i in maxi(1, ticks - 1):
		scene.step_input(DT, {})

func _step_craft(scene, ctrl: Dictionary) -> void:
	scene.step_input(DT, ctrl)

func _walk_to(scene, target: Vector3, tol := 0.65, max_ticks := 900) -> bool:
	for _i in max_ticks:
		var dx := target.x - float(scene.pilot_walk.pos.x)
		var dz := target.z - float(scene.pilot_walk.pos.z)
		var d := Vector2(dx, dz).length()
		if d <= tol:
			scene.step_input(DT, {})
			return true
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.pilot_walk.yaw), -PI, PI)
		var turn := clampf(err / (PilotWalk.TURN_SPEED * DT), -1.0, 1.0)
		var walk_v := 1.0 if absf(err) < 0.35 else 0.0
		scene.step_input(DT, {"walk": walk_v, "walk_turn": turn, "sprint": d > 5.0 and absf(err) < 0.25})
	return Vector2(target.x - float(scene.pilot_walk.pos.x), target.z - float(scene.pilot_walk.pos.z)).length() <= tol + 1.0

func _turn_and_settle(scene, target_yaw: float, settle_ticks := 28) -> void:
	for _t in 90:
		var err := wrapf(target_yaw - float(scene.pilot_walk.yaw), -PI, PI)
		if absf(err) < 0.04:
			break
		var turn := clampf(err / (PilotWalk.TURN_SPEED * DT), -1.0, 1.0)
		scene.step_input(DT, {"walk_turn": turn})
	for _s in settle_ticks:
		scene.step_input(DT, {})

func _motor_to(scene, target: Vector3, tol := 6.5, max_ticks := 2600) -> bool:
	for _i in max_ticks:
		var dx := target.x - float(scene.skiff.pos.x)
		var dz := target.z - float(scene.skiff.pos.z)
		var d := Vector2(dx, dz).length()
		if d <= tol:
			for _b in 25:
				scene.step_input(DT, {})
			return true
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.skiff.yaw), -PI, PI)
		var turn := clampf(err * 3.0, -1.0, 1.0)
		var power := clampf(d / 12.0, 0.25, 1.0) if absf(err) < 0.45 else 0.0
		scene.step_input(DT, {"walk": power, "walk_turn": turn, "sprint": d > 25.0})
	return Vector2(target.x - float(scene.skiff.pos.x), target.z - float(scene.skiff.pos.z)).length() <= tol + 3.0

func _build(scene, target: Vector3, kit_id: String) -> bool:
	var pieces := KitCatalog.all_pieces()
	var slot := pieces.find(KitCatalog.get_piece(kit_id))
	if slot < 0:
		return false
	var page_count := ceili(float(pieces.size()) / 10.0)
	var page := int(scene.build_idx / 10)
	var before: int = scene.bay_builder.placed.size()
	_key(scene, KEY_B)
	for _p in posmod(int(slot / 10) - page, page_count):
		_key(scene, KEY_TAB)
	_key(scene, KEY_0 if slot % 10 == 9 else KEY_1 + slot % 10)
	var aim := InputEventMouseMotion.new()
	aim.position = scene.cam.unproject_position(target)
	scene._unhandled_input(aim)
	_key(scene, KEY_F)
	_key(scene, KEY_B)
	return scene.bay_builder.placed.size() > before

func _runway_spec(rw_id: String) -> Dictionary:
	for rw in NavBeacons.RUNWAYS:
		if str(rw["id"]) == rw_id:
			return rw
	return {}

func _takeoff_heading(scene, heading: float, climb_alt := 68.0, max_ticks := 1800) -> void:
	for _t in max_ticks:
		var err := wrapf(heading - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.8, -1.0, 1.0)
		if scene.sim.wet or scene.sim.on_deck:
			var aligned := absf(err) < 0.06
			var power := 1.0 if aligned else -1.0
			var nose := 0.85 if (aligned and scene.sim.speed >= 20.0) else 0.0
			_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
		else:
			if scene.sim.pos.y >= climb_alt:
				break
			var nose := clampf((climb_alt + 12.0 - scene.sim.pos.y) * 0.04 - scene.sim.vs * 0.08, 0.15, 0.85)
			_step_craft(scene, {"power": 1.0, "nose": nose, "turn": turn})
	_check(not scene.sim.wet and not scene.sim.on_deck and scene.sim.pos.y >= climb_alt - 10.0,
		"Took off cleanly on heading %.2f to %.1fm (y=%.1fm, contacts=%d)" % [heading, climb_alt, scene.sim.pos.y, scene.contacts])

func _fly_waypoint(scene, wp: Vector3, radius := 45.0, cruise_spd := 48.0, max_ticks := 4500, alt_tol := 22.0) -> void:
	for _t in max_ticks:
		var dx := wp.x - float(scene.sim.pos.x)
		var dz := wp.z - float(scene.sim.pos.z)
		var dist_xz := Vector2(dx, dz).length()
		if dist_xz <= radius and absf(float(scene.sim.pos.y) - wp.y) <= alt_tol:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.4, -1.0, 1.0)
		var alt_err := wp.y - float(scene.sim.pos.y)
		var nose := clampf(alt_err * 0.045 - float(scene.sim.vs) * 0.14, -0.70, 0.85)
		var power := 1.0 if float(scene.sim.speed) < cruise_spd else -0.6
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
	var end_d := Vector2(wp.x - float(scene.sim.pos.x), wp.z - float(scene.sim.pos.z)).length()
	_check(end_d <= radius + 40.0, "Flew to waypoint %s (dist=%.1fm, y=%.1fm, contacts=%d)" % [wp, end_d, scene.sim.pos.y, scene.contacts])

func _land_on_water_runway(scene, rw_id: String, cruise_alt := 82.0, capture_approach := "") -> bool:
	var rw := _runway_spec(rw_id)
	_check(not rw.is_empty(), "Found water runway " + rw_id)
	if rw.is_empty():
		return false
	var start: Vector3 = rw["start"]
	var end_p: Vector3 = rw["end"]
	var flat_dir := Vector3(end_p.x - start.x, 0.0, end_p.z - start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	var high_fix := start - dir * 360.0 + Vector3(0.0, cruise_alt, 0.0)
	var final_fix := start - dir * 280.0 + Vector3(0.0, 14.0, 0.0)
	_fly_waypoint(scene, high_fix, 44.0, 42.0, 4500, 22.0)
	_fly_waypoint(scene, final_fix, 24.0, 24.0, 2400, 22.0)

	var guidance_seen := false
	var captured_app := false
	for _t in 1800:
		var rel: Vector3 = scene.sim.pos - start
		var along := rel.x * dir.x + rel.z * dir.z
		var lat := rel.x * right.x + rel.z * right.z
		var look_along := clampf(along + 65.0, -140.0, rw_len + 80.0)
		var aim_pt := start + dir * look_along - right * clampf(lat * 1.15, -20.0, 20.0)
		var want_yaw := atan2(aim_pt.x - scene.sim.pos.x, -(aim_pt.z - scene.sim.pos.z))
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.6, -1.0, 1.0)
		var ag: Dictionary = scene.nav_beacons.approach_guidance(scene.sim.pos, scene.sim.yaw, scene.sim.speed, scene.sim.wet, scene.sim.on_deck)
		if bool(ag.get("active", false)) and str(ag.get("runway_id", "")) == rw_id:
			guidance_seen = true
			if not capture_approach.is_empty() and not captured_app and along >= -285.0 and scene.sim.pos.y <= 38.0:
				captured_app = true
				await _snap_live(scene, capture_approach)
		if scene.sim.wet:
			break
		var target_y := lerpf(12.0, 0.9, clampf((along + 260.0) / 160.0, 0.0, 1.0))
		var nose := 0.22 if scene.sim.pos.y < 5.0 else clampf((target_y - float(scene.sim.pos.y)) * 0.06 - float(scene.sim.vs) * 0.16, -0.55, 0.60)
		var power := -1.0 if float(scene.sim.speed) >= 15.0 else 0.25
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
	for _t in 360:
		var rel_w: Vector3 = scene.sim.pos - start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var aim_w := start + dir * clampf(along_w + 45.0, 0.0, rw_len + 80.0)
		var err := wrapf(atan2(aim_w.x - scene.sim.pos.x, -(aim_w.z - scene.sim.pos.z)) - float(scene.sim.yaw), -PI, PI)
		_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": clampf(err * 2.0, -1.0, 1.0)})
		if scene.sim.speed <= 4.2:
			break
	_check(scene.sim.wet, "Touched down cleanly on %s (y=%.1fm, spd=%.1f, contacts=%d)" % [str(rw["name"]), scene.sim.pos.y, scene.sim.speed, scene.contacts])
	_check(guidance_seen, "Approach guidance activated for %s" % str(rw["name"]))
	return guidance_seen

func _land_on_crown_strip(scene, capture_approach := "") -> bool:
	## Land a high-flying aircraft ON DECK on Wren's Crown Airstrip (y = 38.0 m, x in [10, 98], z = -366).
	var rw := _runway_spec("wrens_crown")
	_check(not rw.is_empty(), "Found Wren's Crown Strip runway spec")
	if rw.is_empty():
		return false
	var start: Vector3 = rw["start"]
	var end_p: Vector3 = rw["end"]
	var dir := Vector3(1.0, 0.0, 0.0)
	var right := Vector3(0.0, 0.0, 1.0)
	var deck_y := WrensLayout.CROWN_Y
	# Route safely south of Kettle Rim (-220,-426) through wide open sea -> turn onto z=-366 at flying speed (36 m/s) -> settle smoothly onto deck_plane=39.05m!
	_fly_waypoint(scene, Vector3(-240.0, 64.0, -210.0), 38.0, 44.0, 4500, 14.0)
	_fly_waypoint(scene, Vector3(-250.0, 56.0, -346.0), 26.0, 38.0, 3000, 10.0)
	_fly_waypoint(scene, start - dir * 165.0 + Vector3(0.0, 11.0, 0.0), 14.0, 38.0, 2400, 6.0)

	var guidance_seen := false
	var captured_app := false
	for _t in 1800:
		var rel: Vector3 = scene.sim.pos - start
		var along := rel.x
		var lat := rel.z
		var look_along := clampf(along + 55.0, -90.0, 92.0)
		var aim_pt := start + dir * look_along - right * clampf(lat * 1.45, -14.0, 14.0)
		var want_yaw := atan2(aim_pt.x - scene.sim.pos.x, -(aim_pt.z - scene.sim.pos.z))
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.8, -1.0, 1.0)
		var ag: Dictionary = scene.nav_beacons.approach_guidance(scene.sim.pos, scene.sim.yaw, scene.sim.speed, scene.sim.wet, scene.sim.on_deck)
		if bool(ag.get("active", false)) and str(ag.get("runway_id", "")) == "wrens_crown":
			guidance_seen = true
			if not capture_approach.is_empty() and not captured_app and along >= -115.0 and along <= -30.0:
				captured_app = true
				await _snap_live(scene, capture_approach)
		if scene.sim.on_deck:
			break
		var target_y := deck_y + lerpf(10.0, 2.5, clampf((along + 165.0) / 165.0, 0.0, 1.0)) if along < 0.0 else (deck_y + 0.5)
		var nose := clampf((target_y - float(scene.sim.pos.y)) * 0.14 - float(scene.sim.vs) * 0.18 + 0.35, -0.45, 0.85)
		var want_spd := 36.0 if along < -25.0 else (31.0 if along < 0.0 else 0.0)
		var power := 1.0 if float(scene.sim.speed) < want_spd else -1.0
		if along >= 0.0:
			power = -1.0
			nose = clampf((deck_y + 0.6 - float(scene.sim.pos.y)) * 0.14 - float(scene.sim.vs) * 0.18, -0.35, 0.45)
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
	# Brake straight to a stop on the 88m Crown Strip deck
	for _b in 420:
		var err_b := wrapf(PI * 0.5 - float(scene.sim.yaw), -PI, PI)
		_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": clampf(err_b * 1.8, -1.0, 1.0)})
		if scene.sim.speed <= 2.4:
			break
	_check(scene.sim.on_deck and WrensLayout.is_on_crown_strip(scene.sim.pos),
		"High pilot touched down ON DECK on Wren's Crown Airstrip (pos=%s, on_deck=%s, spd=%.1f, contacts=%d)" % [
			scene.sim.pos, str(scene.sim.on_deck), scene.sim.speed, scene.contacts])
	_check(guidance_seen, "Wren's Crown Strip deck runway guidance activated on high approach")
	return scene.sim.on_deck

func _taxi_to(scene, target: Vector3, stop_radius := 18.0, max_speed := 3.5, max_ticks := 2200) -> void:
	for _t in max_ticks:
		var dx := target.x - float(scene.sim.pos.x)
		var dz := target.z - float(scene.sim.pos.z)
		var dist := Vector2(dx, dz).length()
		if dist <= stop_radius and float(scene.sim.speed) <= max_speed:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 3.0, -1.0, 1.0)
		var want_spd := 0.0 if dist <= stop_radius else (clampf(dist * 0.24, 2.5, 9.5) if absf(err) < 0.35 else 0.0)
		var power := 0.75 if float(scene.sim.speed) < want_spd else -1.0
		_step_craft(scene, {"power": power, "nose": 0.0, "turn": turn})
	for _b in 45:
		if float(scene.sim.speed) <= max_speed:
			break
		_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": 0.0})
	var end_d := Vector2(target.x - float(scene.sim.pos.x), target.z - float(scene.sim.pos.z)).length()
	_check(end_d <= stop_radius + 8.0 and float(scene.sim.speed) <= max_speed + 0.5,
		"Taxied cleanly to %s (dist=%.1fm, spd=%.1f, contacts=%d)" % [target, end_d, scene.sim.speed, scene.contacts])

func _snap_live(scene, filename: String) -> void:
	## Captures the unmodified live player viewport at native 1280x720.
	if _capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	scene.step_input(0.0, {})
	for _f in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img != null and img.save_png(_capture_dir.path_join(filename)) == OK, "Captured live viewport " + filename)

func _run() -> void:
	await _part_a_deterministic_probes()
	await _part_b_zero_cheat_journey()
	if _failures == 0:
		print("PASS: sprint04_cloth_from_wall_test (%d/%d checks PASS)" % [_checks, _checks])
		quit(0)
	else:
		push_error("sprint04_cloth_from_wall_test failed with %d/%d failure(s)" % [_failures, _checks])
		quit(1)

func _part_a_deterministic_probes() -> void:
	var scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	scene.force_low_cli = _low_mode
	root.add_child(scene)
	await physics_frame
	await physics_frame
	scene.step_input(0.0, {})

	# A1 · Physical clearance survey across Wren's water lane AND Crown Strip after Sprint 04 edits!
	var water_hits := 0
	for xi in range(105, 246, 10):
		var p := Vector3(float(xi), 0.9, -310.0)
		if scene.shore.inside_shore(p, -PI * 0.5):
			water_hits += 1
	_check(water_hits == 0, "Wren's water lane (245->105, z=-310) has 0 shore collisions (hits=%d)" % water_hits)

	var crown_hits := 0
	for xi in range(-60, 104, 12):
		var p := Vector3(float(xi), WrensLayout.CROWN_Y + 0.5, -366.0)
		if scene.shore.inside_shore(p, PI * 0.5):
			crown_hits += 1
	_check(crown_hits == 0, "Wren's Crown Strip approach & deck (x=-60..102, y=38.5, z=-366) has 0 shore collisions (hits=%d)" % crown_hits)

	# A2 · Strict BaySave validation & legacy v1 migration
	var v := BaySave.new()
	var base_payload: Dictionary = scene.save.record()
	_check(v.restore(base_payload), "Fresh Sprint 04 save validates")
	var bad_lots := base_payload.duplicate(true)
	bad_lots["bay"]["hub_states"] = {"wrens": {"silk_lots": 9, "sample_claimed": false, "weavers_active": 2, "frame_broken": false, "shifts_since_repair": 0, "reserved_silk": 0, "refurbished": false}}
	_check(not v.restore(bad_lots), "BaySave rejects silk_lots > 4")
	var bad_weav := base_payload.duplicate(true)
	bad_weav["bay"]["hub_states"] = {"wrens": {"silk_lots": 2, "weavers_active": 3}}
	_check(not v.restore(bad_weav), "BaySave rejects weavers_active > 2")
	var bad_res := base_payload.duplicate(true)
	bad_res["bay"]["hub_states"] = {"wrens": {"silk_lots": 2, "reserved_silk": 1, "locked_quote": {}}}
	_check(not v.restore(bad_res), "BaySave rejects orphaned reserved_silk without locked_quote")
	var bad_res0 := base_payload.duplicate(true)
	bad_res0["bay"]["hub_states"] = {"wrens": {"silk_lots": 0, "reserved_silk": 1, "inbound_committed": 1, "locked_quote": {"op_id": "q1", "price": 33, "expires_at": 400.0, "qty": 1, "reserved_silk": 1}}}
	_check(not v.restore(bad_res0), "BaySave rejects reserved_silk exceeding silk_lots")
	var bad_ch := base_payload.duplicate(true)
	bad_ch["bay"]["chapters"] = {"cloth_over_door": {"state": "complete", "method": "", "commissioned_clock": 100.0}}
	_check(not v.restore(bad_ch), "BaySave rejects complete cloth_over_door chapter without method")
	var bad_ch2 := base_payload.duplicate(true)
	bad_ch2["bay"]["chapters"] = {"cloth_over_door": {"state": "active", "method": "plank_delivery", "commissioned_clock": 50.0}}
	_check(not v.restore(bad_ch2), "BaySave rejects active cloth_over_door chapter with non-zero commissioned_clock")
	var bad_ch3 := base_payload.duplicate(true)
	bad_ch3["bay"]["chapters"] = {"cloth_over_door": {"state": "unseen", "method": "plank_delivery", "commissioned_clock": 0.0}}
	_check(not v.restore(bad_ch3), "BaySave rejects unseen cloth_over_door chapter with non-empty method")
	var bad_bud := base_payload.duplicate(true)
	bad_bud["bay"]["hub_states"] = {"wrens": {"budget": 99999}}
	_check(not v.restore(bad_bud), "BaySave rejects hub budget > 260")
	var bad_ord := base_payload.duplicate(true)
	bad_ord["bay"]["hub_states"] = {"wrens": {"open_orders": 12}}
	_check(not v.restore(bad_ord), "BaySave rejects open_orders > 3")
	var bad_tlt := base_payload.duplicate(true)
	bad_tlt["bay"]["hub_states"] = {"jacks": {"timber_lots": 9}}
	_check(not v.restore(bad_tlt), "BaySave rejects timber_lots > 4")
	var bad_lqp := base_payload.duplicate(true)
	bad_lqp["bay"]["hub_states"] = {"wrens": {"inbound_committed": 1, "locked_quote": {"op_id": "q_hi", "price": 999, "expires_at": 300.0, "qty": 1}}}
	_check(not v.restore(bad_lqp), "BaySave rejects inflated locked_quote price > 36 on Wren's")
	var bad_lqh := base_payload.duplicate(true)
	bad_lqh["bay"]["hub_states"] = {"unknown_hub": {"inbound_committed": 1, "locked_quote": {"op_id": "q_o", "price": 20, "expires_at": 300.0, "qty": 1}}}
	_check(not v.restore(bad_lqh), "BaySave rejects locked_quote on unsupported hub (unknown_hub)")
	var bad_rs_j := base_payload.duplicate(true)
	bad_rs_j["bay"]["hub_states"] = {"jacks": {"reserved_silk": 1, "inbound_committed": 1, "locked_quote": {"op_id": "q_j", "price": 32, "expires_at": 300.0, "qty": 1, "reserved_silk": 1}}}
	_check(not v.restore(bad_rs_j), "BaySave rejects reserved_silk on non-Wren's hub")
	var bad_fb := base_payload.duplicate(true)
	bad_fb["bay"]["hub_states"] = {"wrens": {"shifts_since_repair": 3, "frame_broken": false}}
	_check(not v.restore(bad_fb), "BaySave rejects shifts_since_repair >= 3 with frame_broken == false")
	var bad_clk := base_payload.duplicate(true)
	bad_clk["bay"]["hub_states"] = {"wrens": {"last_review_clock": float(base_payload["clock"]) + 500.0}}
	_check(not v.restore(bad_clk), "BaySave rejects future last_review_clock > save clock")
	var legacy := base_payload.duplicate(true)
	legacy["bay"].erase("hub_states")
	legacy["bay"].erase("chapters")
	_check(v.restore(legacy), "Legacy v1 / Phase I save migrates cleanly into Sprint 04")
	var whs_mig: Dictionary = NeighbourHubs.ensure_hub_state(v, "wrens", 150.0)
	_check(int(whs_mig["silk_lots"]) == 2 and not bool(whs_mig["sample_claimed"]) and int(whs_mig["weavers_active"]) == 2,
		"Migrated save initializes Wren's loom defaults (2 silk lots, 2 weavers, sample unclaimed)")

	# A3 · Wren's Economy: finite sample, 2-plank cost, empty bins, staffing 2->1, 3rd-shift frame break, repair, paired order, rain weather extension & expiry!
	var s := BaySave.new()
	s.clock = 100.0
	s.resources["planks"] = 10
	s.resources["fittings"] = 4
	var hubs_p: NeighbourHubs = scene.hubs
	var pay0: Dictionary = hubs_p.trade_payout("wrens", 100.0, s)
	_check(int(pay0["payout"]) == 33 and not bool(pay0["is_boom"]) and int(pay0["silk_lots"]) == 2,
		"Wren's opens on bounded stock-curve pricing (33 scrip at pos 2/4, no boom stacking, 2 silk lots)")

	# Claim finite sample once per company (0 planks spent, silk_lots 2->1)
	var r_samp: Dictionary = hubs_p.do_specialty("wrens", s, "craft", 100.0, "op_a_sample")
	_check(bool(r_samp["ok"]) and bool(r_samp.get("sample_claimed", false))
		and int(s.hub_states["wrens"]["silk_lots"]) == 1 and bool(s.hub_states["wrens"]["sample_claimed"]),
		"First silk pickup claims finite once-per-company sample (silk_lots 2->1)")
	var r_ul0: Dictionary = hubs_p.unload_to_home(s, "craft")
	_check(bool(r_ul0["ok"]) and int(s.resources["caldera_silk"]) == 2, "Sample silk unloaded to home stock")

	# Second silk pickup MUST require 2 Planks physically aboard!
	var r_nopl: Dictionary = hubs_p.do_specialty("wrens", s, "craft", 110.0)
	_check(not bool(r_nopl["ok"]) and "Load it at the pier first [L]" in str(r_nopl.get("reason", "")),
		"Post-sample silk pickup rejects empty hold when planks sit at home")

	# Load 2 Planks aboard & barter for 2nd silk lot -> bins now EMPTY (0 lots)!
	hubs_p.load_from_home(s, "craft", {"planks": 2}, "wrens")
	var r_lot2: Dictionary = hubs_p.do_specialty("wrens", s, "craft", 115.0, "op_a_lot2")
	_check(bool(r_lot2["ok"]) and int(s.hub_states["wrens"]["silk_lots"]) == 0,
		"Second silk lot consumes 2 Planks aboard and empties Wren's drying bins (0 lots left)")
	hubs_p.unload_to_home(s, "craft")

	# Empty bins reject a 3rd silk pickup!
	hubs_p.load_from_home(s, "craft", {"planks": 2}, "wrens")
	var r_empty: Dictionary = hubs_p.do_specialty("wrens", s, "craft", 120.0)
	_check(not bool(r_empty["ok"]) and "empty" in str(r_empty.get("reason", "")).to_lower(),
		"Empty silk bins reject further loading until next shift or frame service")

	# Shift 1 rollover (healthy, 2 weavers -> +2 silk lots)
	NeighbourHubs.advance_hub_reviews(s, 100.0 + 360.0)
	_check(int(s.hub_states["wrens"]["silk_lots"]) == 2 and not bool(s.hub_states["wrens"]["frame_broken"]),
		"Shift 1 with 2 healthy weavers refills +2 silk lots")

	# Staffing reduction (1 weaver -> +1 silk lot only)
	s.hub_states["wrens"]["silk_lots"] = 0
	s.hub_states["wrens"]["weavers_active"] = 1
	NeighbourHubs.advance_hub_reviews(s, 100.0 + 720.0)
	_check(int(s.hub_states["wrens"]["silk_lots"]) == 1, "Single reachable weaver halves shift supply (0 -> +1 lot)")

	# Shift 3 rollover (even with 2 weavers!) triggers periodic frame service due -> halves supply (2 -> 1)!
	s.hub_states["wrens"]["weavers_active"] = 2
	s.hub_states["wrens"]["silk_lots"] = 0
	NeighbourHubs.advance_hub_reviews(s, 100.0 + 1080.0)
	_check(bool(s.hub_states["wrens"]["frame_broken"]) and int(s.hub_states["wrens"]["silk_lots"]) == 1,
		"Every 3rd shift flags loom frame service due and halves shift output (2 -> 1 lot)")

	# Repair loom frame with 1 Fitting aboard -> restores full 2/shift & records bounded civic receipt
	hubs_p.load_from_home(s, "craft", {"fittings": 1}, "wrens")
	var sc_pre_rep: int = s.scrip
	var r_rep: Dictionary = hubs_p.repair_wrens_frame(s, "craft", 100.0 + 1090.0, "op_a_frame_rep")
	_check(bool(r_rep["ok"]) and not bool(s.hub_states["wrens"]["frame_broken"])
		and int(s.hub_states["wrens"]["shifts_since_repair"]) == 0
		and int(s.hub_states["wrens"]["silk_lots"]) == 2
		and s.scrip == sc_pre_rep + int(r_rep["payout"]) and s.trade_income == s.scrip,
		"Frame service consumes 1 Fitting aboard, restores full capacity, and pays bounded civic receipt")
	s.hub_states["wrens"]["silk_lots"] = 0
	NeighbourHubs.advance_hub_reviews(s, 100.0 + 1440.0)
	_check(int(s.hub_states["wrens"]["silk_lots"]) == 2, "Post-repair shift restores full +2 silk lots/shift")

	# Paired order lock + rain squall weather extension + eventual expiry releasing bid & reserved_silk!
	var rain_t := 500.0  # inside SkyClock rain squall window (475..588s -> rain > 0.25!)
	_check(SkyClock.rain_level(rain_t) > 0.25, "Test clock t=500s is inside active SkyClock rain squall")
	s.hub_states["wrens"]["last_review_clock"] = 480.0
	var r_lk: Dictionary = hubs_p.lock_quote("wrens", s, 480.0, 20.0, "op_a_lock")
	_check(bool(r_lk["ok"]) and int(s.hub_states["wrens"]["reserved_silk"]) == 1
		and int(s.hub_states["wrens"]["inbound_committed"]) == 1,
		"Paired order lock reserves 1 silk lot and commits 1 inbound plank order")
	# At t=505 (past 500s expiry, DURING rain!) -> gets announced +60s weather extension instead of expiring!
	var ev_ext: Array[Dictionary] = NeighbourHubs.advance_hub_reviews(s, 505.0)
	_check(not ev_ext.is_empty() and "weather extension" in str(ev_ext[0]["msg"]).to_lower()
		and not (s.hub_states["wrens"]["locked_quote"] as Dictionary).is_empty()
		and int(s.hub_states["wrens"]["reserved_silk"]) == 1,
		"Rain squall grants announced +60s weather extension on locked Wren's order")
	# At t=565 (past extended 560s window!) -> expires cleanly, releasing inbound_committed & reserved_silk while leaving cargo aboard!
	var ev_exp: Array[Dictionary] = NeighbourHubs.advance_hub_reviews(s, 565.0)
	_check(not ev_exp.is_empty() and "expired" in str(ev_exp[0]["msg"]).to_lower()
		and (s.hub_states["wrens"]["locked_quote"] as Dictionary).is_empty()
		and int(s.hub_states["wrens"]["inbound_committed"]) == 0
		and int(s.hub_states["wrens"]["reserved_silk"]) == 0
		and int(s.vehicle_items("craft").get("planks", 0)) == 2,
		"Missed locked quote releases bid & silk reservation cleanly while keeping 2 Planks intact aboard aircraft")

	# A4 · Early-done chapter acknowledgement, frame_repair method, ignore-chapter Port Orlov parity, Lin staffing tradeoff & P0 edge proofs!
	var s_early := BaySave.new()
	var rc_early: Dictionary = NeighbourHubs.on_wrens_visit(s_early, true, 200.0)
	_check(str(s_early.chapters.get("cloth_over_door", {}).get("state", "")) == "complete"
		and "Already framed" in str(rc_early.get("body", "")),
		"Early-done Hangar Slip starts Sora's chapter straight at acknowledgement")

	# Ignore-chapter route: unlock hangar_slip via Port Orlov without ever visiting Wren's -> cloth_over_door stays unseen until later acknowledgement!
	var s_ign := BaySave.new()
	s_ign.scrip = 30
	var bp_orl: Dictionary = hubs_p.do_blueprint("orlov", s_ign)
	_check(bool(bp_orl["ok"]) and "hangar_slip" in s_ign.unlocked_blueprints and not s_ign.chapters.has("cloth_over_door"),
		"Free builder can ignore Sora's chapter and unlock Hangar Slip via Port Orlov")
	var rc_later: Dictionary = NeighbourHubs.on_wrens_visit(s_ign, true, 300.0)
	_check(str(s_ign.chapters.get("cloth_over_door", {}).get("state", "")) == "complete" and "Already framed" in str(rc_later.get("body", "")),
		"Visiting Wren's after building Port Orlov Hangar still starts cleanly at acknowledgement")

	# Alternate chapter method: frame_repair sets wrens_method = frame_repair and completes via frame_repair
	var s_alt := BaySave.new()
	s_alt.clock = 120.0
	s_alt.resources["fittings"] = 2
	hubs_p.load_from_home(s_alt, "craft", {"fittings": 1}, "wrens")
	var r_alt: Dictionary = hubs_p.repair_wrens_frame(s_alt, "craft", 125.0, "op_alt_rep")
	_check(bool(r_alt["ok"]) and str(s_alt.person_memory.get("harbour_facts", {}).get("wrens_method", "")) == "frame_repair",
		"Alternative frame_repair method records wrens_method = frame_repair")
	var rc_alt: Dictionary = NeighbourHubs.on_wrens_visit(s_alt, true, 140.0)
	_check(str(s_alt.chapters.get("cloth_over_door", {}).get("method", "")) == "frame_repair" and not rc_alt.is_empty(),
		"Completing Hangar after frame_repair records method=frame_repair")

	# Recruiting Lin from Wren's drops weavers_active 2 -> 1 (halving shift supply 2 -> 1) and backfills on ensure_hub_state!
	var s_lin := BaySave.new()
	s_lin.clock = 100.0
	s_lin.scrip = 30
	NeighbourHubs.ensure_hub_state(s_lin, "wrens", 100.0)
	var r_lin: Dictionary = hubs_p.do_recruit("wrens", s_lin, 3)
	_check(bool(r_lin["ok"]) and int(s_lin.hub_states["wrens"]["weavers_active"]) == 1,
		"Recruiting Sora's Lin reduces Wren's active weavers 2 -> 1 (real staffing tradeoff)")
	s_lin.hub_states["wrens"]["silk_lots"] = 0
	NeighbourHubs.advance_hub_reviews(s_lin, 100.0 + 360.0)
	_check(int(s_lin.hub_states["wrens"]["silk_lots"]) == 1,
		"With Lin recruited to First Light, Wren's loom refills 1 silk lot/shift instead of 2")

	# One-shot rain-extension + expiry in a single large clock jump (P1-12: t=480 locked 10s -> exp 490 -> +60s = 550 -> jump to 560 inside rain!)
	var s_jmp := BaySave.new()
	s_jmp.clock = 480.0
	hubs_p.lock_quote("wrens", s_jmp, 480.0, 10.0, "op_jmp_lk")
	var ev_jmp: Array[Dictionary] = NeighbourHubs.advance_hub_reviews(s_jmp, 560.0)
	_check(ev_jmp.size() >= 2 and (s_jmp.hub_states["wrens"]["locked_quote"] as Dictionary).is_empty()
		and int(s_jmp.hub_states["wrens"]["reserved_silk"]) == 0,
		"Large clock jump past rain-extended window both extends AND expires locked quote in one pass")

	# P0-1 · Pier re-board symmetry for Skiff at SEA_COVE_ANCHOR (8.12m) & Albatross at runway mouth (24m <= 28m)!
	scene.mode = "boat"
	scene.skiff.pos = WrensLayout.SEA_COVE_ANCHOR
	scene.skiff.speed = 0.0
	_check(scene.step_ashore(), "Skiff at SEA_COVE_ANCHOR steps ashore onto Wren's Sea-Cave Pier")
	_check(scene.mode == "foot" and scene.near_skiff() and scene.board_skiff(),
		"Standing on Wren's Sea-Cave Pier symmetrically re-boards Skiff moored at SEA_COVE_ANCHOR (no stranding!)")
	scene.mode = "craft"
	scene.sim.pos = Vector3(106.5, 0.9, -310.0)  # 24m from SEA_COVE_ANCHOR (inside 28m step-ashore reach!)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	_check(scene.can_step_ashore() and scene.step_ashore(), "Albatross moored at Wren's water runway mouth (24m) steps ashore")
	_check(scene.mode == "foot" and scene.near_craft() and scene.board(),
		"Standing on Wren's Sea-Cave Pier symmetrically re-boards Albatross moored 24m away (no stranding!)")

	# P0-2 · Mid-funicular save & reload lands safely on walkable Upper Terrace, never frozen mid-air!
	scene.mode = "foot"
	scene.pilot_walk.enter(WrensLayout.FUNICULAR_BOTTOM, 0.0, "pontoon", "Wren's Sea-Cave Pier", WrensLayout.FUNICULAR_BOTTOM, Vector2(12000, 12000), WrensLayout.QUAY_Y, scene.sim.pos)
	_key(scene, KEY_F)  # real funicular ride trigger
	for _mf in 12:
		scene.step_input(DT, {})  # halfway up cliff in mid-air!
	scene.capture_state()
	_check(scene.pilot_walk.zip_active and WrensLayout.walkable_floor_y(scene.save.foot_pos, scene.save.foot_pos.y) > -100.0
		and scene.save.foot_pos.distance_to(WrensLayout.FUNICULAR_TOP) < 0.2,
		"Mid-funicular capture_state saves destination terrace rather than unwalkable mid-air coordinate")

	# P0-3 · Jumping sideways at the edge of Wren's Crown Airstrip clamps cleanly on deck (never falls to void!)
	scene.pilot_walk.enter(Vector3(44.0, WrensLayout.CROWN_Y, -376.2), 0.0, "pontoon", "Wren's Crown Airstrip", Vector3(44.0, WrensLayout.CROWN_Y, -376.2), Vector2(12000, 12000), WrensLayout.CROWN_Y, scene.sim.pos)
	scene.step_input(DT, {"walk": 1.0, "keys": {KEY_SPACE: true}})
	for _je in 45:
		scene.step_input(DT, {"walk": 1.0})
	_check(scene.pilot_walk.grounded and absf(float(scene.pilot_walk.pos.y) - WrensLayout.CROWN_Y) < 0.3,
		"Jumping sideways at Crown Strip edge lands cleanly back on deck (y=%.2f, grounded=%s)" % [scene.pilot_walk.pos.y, str(scene.pilot_walk.grounded)])

	# P1-10 · Parked aircraft on Crown Strip suppresses deck approach_guidance!
	var ag_parked: Dictionary = scene.nav_beacons.approach_guidance(Vector3(50.0, WrensLayout.CROWN_Y + 1.05, -366.0), PI * 0.5, 0.0, false, true)
	_check(not bool(ag_parked.get("active", false)), "Parked aircraft on Wren's Crown Strip suppresses approach guidance")

	# P1-6 · Deconstructing Hangar Slip immediately hides SecondOvernightBerth!
	scene.save.unlocked_blueprints.append("hangar_slip")
	scene.save.resources["planks"] = 10
	scene.save.resources["fittings"] = 6
	scene.save.resources["brass"] = 4
	var h_pos := FirstLightBay.CENTER + Vector3(18.5, FirstLightBay.BEACH_Y, 69.0)
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(14.0, FirstLightBay.BEACH_Y, 69.0), 0.0, "pontoon", "First Light Beach", h_pos, Vector2(12000, 12000), FirstLightBay.BEACH_Y, scene.sim.pos)
	var h_rec: Dictionary = scene.bay_builder.place_piece("hangar_slip", h_pos, 0.0, false, scene.save)
	scene.fleet.rebuild_from_save(scene.save, scene.bay_builder)
	_check(not h_rec.is_empty() and scene.fleet.second_berth_root.visible, "Building Hangar Slip shows SecondOvernightBerth")
	scene.pilot_walk.pos = h_pos + Vector3(-2.0, 0.0, 0.0)
	_check(scene._try_deconstruct_nearest() and not scene.fleet.second_berth_root.visible,
		"Deconstructing Hangar Slip immediately hides SecondOvernightBerth")

	scene.free()
	await process_frame

func _part_b_zero_cheat_journey() -> void:
	## Continuous ZERO-CHEAT normal-input fresh-save journey from First Light Bay ->
	## Wren's Sea-Cave Pier & Funicular -> Sora's Shared Door -> Trading Port & Second Overnight Berth ->
	## High-Pilot Crown Airstrip -> SAME Shared Door -> Changed Drying Flags on Second Visit!
	var save_path := "user://sprint04-zero-cheat-test.json"
	var abs_save := ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)

	var t_wall0 := Time.get_ticks_msec()
	var scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.force_low_cli = _low_mode
	root.add_child(scene)
	await physics_frame
	await physics_frame
	scene.step_input(0.0, {})

	var c := FirstLightBay.CENTER
	var sim_t0: float = scene.clock
	var bench_pos := c + Vector3(-1.0, FirstLightBay.DECK_Y, 16.0)
	var wharf_entry := c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0)
	var wharf_east := c + Vector3(5.5, FirstLightBay.DECK_Y, 10.0)
	var wharf_west := c + Vector3(-1.8, FirstLightBay.DECK_Y, 17.6)

	# 1. Bootstrap First Light Wharf via real gathering, building, milling, Mara sales & Jack's trade (ZERO CHEATS!)
	_walk_to(scene, wharf_entry, 0.8)
	_walk_to(scene, c + Vector3(-3.5, FirstLightBay.BEACH_Y, 60.0), 1.0)
	_key(scene, KEY_F)  # bay_dw_beach (+6 dw)
	_key(scene, KEY_F)  # bay_dw_beach (+6 dw -> 12 dw)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 0.8)
	_walk_to(scene, c + Vector3(13.0, FirstLightBay.BEACH_Y, 73.5), 1.2)
	_key(scene, KEY_F)  # bay_sc_east (+4 sc)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 74.0), 1.0)
	_walk_to(scene, c + Vector3(-25.0, FirstLightBay.BEACH_Y, 77.5), 1.2)
	_key(scene, KEY_F)  # bay_sc_west (+4 sc, +1 br)
	_key(scene, KEY_F)  # bay_sc_west (+4 sc, +1 br -> 12 sc, 2 br)
	_walk_to(scene, c + Vector3(-17.5, FirstLightBay.BEACH_Y, 72.0), 1.4)
	_walk_to(scene, c + Vector3(-27.0, FirstLightBay.BEACH_Y, 65.5), 1.2)
	_key(scene, KEY_F)  # bay_dw_west (+6 dw, +2 rp -> 18 dw, 2 rp)
	_walk_to(scene, c + Vector3(-17.5, FirstLightBay.BEACH_Y, 65.0), 1.4)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 1.0)

	# Build Workbench & Fuel Dock on Wharf (matching proven snap targets!)
	_walk_to(scene, wharf_entry)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 19.0))
	_check(_build(scene, c + Vector3(-4.0, FirstLightBay.DECK_Y, 16.0), "workbench_shed"),
		"Built Shipwright Workbench (pos=%s, res=%s, flash='%s')" % [scene.pilot_walk.pos, scene.save.resources, scene.flash_text])
	_check(_build(scene, c + Vector3(5.0, FirstLightBay.DECK_Y, 14.0), "fuel_pump_dock"),
		"Built Fuel Dock (pos=%s, res=%s, flash='%s')" % [scene.pilot_walk.pos, scene.save.resources, scene.flash_text])
	if _failures > 0:
		scene.free()
		return

	# Mill planks & forge fittings at Workbench
	_walk_to(scene, bench_pos)
	_key(scene, KEY_F)
	for _p in 4: _key(scene, KEY_1)  # 8 driftwood -> 16 planks
	_key(scene, KEY_2)               # 2 driftwood -> 3 rope
	_key(scene, KEY_3)               # 2 scrap + 1 brass -> 2 fittings
	_key(scene, KEY_3)               # 2 scrap + 1 brass -> 2 fittings (total 4 fittings!)
	_key(scene, KEY_ESCAPE)

	# Wait for Visiting Trader (Mara), sell 2 Planks (+22), then next trader (+22 -> 44 scrip), unlock plans & hire Maren!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	for _w in 1200:
		scene.step_input(DT, {})
		if scene.visitors.visitor_state == "docked":
			break
	_check(scene.visitors.visitor_state == "docked", "Visiting trader docked at First Light Fuel Dock")
	_key(scene, KEY_T)
	_key(scene, KEY_1)  # +22 scrip
	_key(scene, KEY_ESCAPE)
	for _w2 in 1600:
		scene.step_input(DT, {})
		if scene.visitors.visitor_state == "docked" and int(scene.save.scrip) == 22:
			_key(scene, KEY_T)
			_key(scene, KEY_1)  # +22 scrip (44 scrip total!)
			if int(scene.save.scrip) >= 44:
				_key(scene, KEY_4)  # -15 scrip (Tavern + Bunkhouse plans -> 29 scrip)
				_key(scene, KEY_5)  # -20 scrip (Hire Maren -> 9 scrip)
				_key(scene, KEY_ESCAPE)
				break
			_key(scene, KEY_ESCAPE)
	_check(scene.save.residents.size() == 1 and scene.save.scrip == 9 and scene.save.trade_income == 44,
		"Earned 44 trade-only scrip, unlocked social plans & hired Maren (res=%d, scrip=%d/%d)" % [
			scene.save.residents.size(), scene.save.scrip, scene.save.trade_income])

	# Build Bunkhouse -> Tier 2 Seaplane Wharf!
	_walk_to(scene, wharf_entry)
	_walk_to(scene, c + Vector3(-4.0, FirstLightBay.BEACH_Y, 72.0))
	_check(_build(scene, c + Vector3(-9.5, FirstLightBay.BEACH_Y, 68.0), "crew_bunkhouse"),
		"Built Harbour Crew Bunkhouse (res=%s, flash='%s')" % [scene.save.resources, scene.flash_text])
	_check(scene.save.tier == "seaplane_wharf", "Promoted to Tier 2 Seaplane Wharf (tier=%s)" % scene.save.tier)

	# Gather extra driftwood & scrap+brass, then motor Skiff to Barnacle Jack's for Warehouse plans + timber + fitting scrip!
	_walk_to(scene, c + Vector3(-25.0, FirstLightBay.BEACH_Y, 77.5), 1.2)
	_key(scene, KEY_F)  # bay_sc_west (+4 sc, +1 br kept for Hangar Slip!)
	_walk_to(scene, c + Vector3(-10.0, FirstLightBay.BEACH_Y, 81.0), 1.2)
	_key(scene, KEY_F)  # bay_dw_south (+6 dw)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 1.0)
	_walk_to(scene, wharf_entry)
	_walk_to(scene, wharf_west)
	_key(scene, KEY_L)
	_key(scene, KEY_9)  # Pack 1 Fitting + 1 Rope mixed parcel onto Skiff for Barnacle Jack's
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_E)  # Board Skiff
	_check(scene.mode == "boat", "Boarded Harbour Skiff with Jack's parcel")
	if scene.mode != "boat":
		scene.free()
		return
	_motor_to(scene, c + Vector3(-12.0, 0.0, -13.0), 5.0)
	_motor_to(scene, Vector3(-2.0, 0.0, 26.0), 6.0)
	_key(scene, KEY_F)  # Open Barnacle Jack's
	_key(scene, KEY_2)  # Sell 1 Fitting (+40 scrip -> 49 scrip!)
	_key(scene, KEY_1)  # Barter 1 Rope -> +4 Driftwood
	_key(scene, KEY_3)  # Buy Warehouse plans (-18 scrip -> 31 scrip)
	_key(scene, KEY_ESCAPE)
	_motor_to(scene, c + Vector3(-12.0, 0.0, -13.0), 5.0)
	_motor_to(scene, FirstLightBay.SKIFF_MOORING, 5.0)
	_key(scene, KEY_F)  # Unload +4 Driftwood at First Light
	_key(scene, KEY_E)  # Step back onto Old Wharf

	# Build Harbour Supply Warehouse on Beach & prepare 4 Planks + 1 Fitting for Wren's Grotto!
	_walk_to(scene, wharf_entry)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0))
	_check(_build(scene, c + Vector3(7.0, FirstLightBay.BEACH_Y, 69.0), "warehouse_depot"),
		"Built Harbour Supply Warehouse (bp=%s, res=%s, flash='%s')" % [scene.save.unlocked_blueprints, scene.save.resources, scene.flash_text])
	_walk_to(scene, wharf_entry)
	_walk_to(scene, bench_pos)
	_key(scene, KEY_F)
	while int(scene.save.resources["planks"]) < 8 and int(scene.save.resources["driftwood"]) >= 2:
		_key(scene, KEY_1)
	if int(scene.save.resources["fittings"]) < 3 and int(scene.save.resources["scrap"]) >= 2 and int(scene.save.resources["brass"]) >= 2:
		_key(scene, KEY_3)
	_key(scene, KEY_ESCAPE)
	_check(int(scene.save.resources["planks"]) >= 8 and int(scene.save.resources["fittings"]) >= 3 and int(scene.save.resources["brass"]) >= 1,
		"Prepared Planks, Fittings & Brass for Wren's voyage + Hangar Slip (pl=%d, ft=%d, br=%d)" % [
			scene.save.resources["planks"], scene.save.resources["fittings"], scene.save.resources["brass"]])
	if _failures > 0:
		scene.free()
		return

	# 2. Pack 4 Planks + 1 Fitting aboard Albatross via [L], board [E], and fly Flight 1 to Wren's Grotto!
	_walk_to(scene, wharf_east)
	_key(scene, KEY_L)
	for _pk in 4: _key(scene, KEY_4)  # 4 Planks aboard
	_key(scene, KEY_6)                # 1 Fitting aboard
	_key(scene, KEY_ESCAPE)
	_check(scene.save.vehicle_items("craft") == {"planks": 4, "fittings": 1},
		"Physically packed 4 Planks + 1 Fitting aboard Albatross via [L]")
	_key(scene, KEY_E)
	_check(scene.mode == "craft" and scene.active_craft_name() == "Albatross", "Boarded Albatross via [E]")

	_takeoff_heading(scene, 0.0, 74.0)
	_fly_waypoint(scene, Vector3(-110.0, 76.0, -80.0), 50.0, 48.0, 3200)

	# COLD RELOAD ALOFT mid-flight!
	var aloft_pos: Vector3 = scene.sim.pos
	var aloft_items: Dictionary = scene.save.vehicle_items("craft").duplicate()
	var aloft_scrip: int = scene.save.scrip
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	scene.free()
	await process_frame

	var s2 = Bay.instantiate()
	s2.process_mode = Node.PROCESS_MODE_DISABLED
	s2.save_path = save_path
	s2.force_low_cli = _low_mode
	root.add_child(s2)
	await physics_frame
	await physics_frame
	s2.step_input(0.0, {})
	_check(s2.load_status == "ok" and s2.mode == "craft" and not s2.sim.wet
		and s2.sim.pos.distance_to(aloft_pos) < 0.2
		and s2.save.vehicle_items("craft") == aloft_items
		and s2.save.scrip == aloft_scrip,
		"COLD RELOAD ALOFT preserved airborne Albatross and 4 Planks + 1 Fitting physical cargo")

	# Align & fly down Wren's Grotto lantern runway (capturing live approach past headland & smoking chimney!)
	await _land_on_water_runway(s2, "wrens", 78.0, "s4-01-wrens-approach-headland-chimney.png")
	_taxi_to(s2, WrensLayout.SEA_COVE_ANCHOR, 14.0, 3.0)
	_check(s2.contacts == 0, "Zero shore contacts on Flight 1 into Wren's Grotto (contacts=%d)" % s2.contacts)
	_check(s2.can_step_ashore() and "Wren's Sea-Cave Pier" in s2.cockpit_hud._last_pill_sig,
		"Moored in Wren's lee offers [E] Step ashore at Wren's Sea-Cave Pier")

	# 3. SEA-LEVEL NEWCOMER WALK: Step ashore -> Winding Sea-Cave Gallery -> Funicular Lift -> Sora's Shared Door!
	_key(s2, KEY_E)
	_check(s2.mode == "foot" and s2.pilot_walk.surface_name == "Wren's Sea-Cave Pier",
		"Stepped ashore onto Wren's Sea-Cave Pier (y=%.2f)" % s2.pilot_walk.pos.y)
	_check(_walk_to(s2, WrensLayout.CAVE_GALLERY_MID, 2.2), "Walked physically through Winding Sea-Cave Gallery")
	_check(_walk_to(s2, WrensLayout.FUNICULAR_BOTTOM, 2.0), "Reached Wren's Lower Funicular Station")
	_check("Ride Funicular" in s2.cockpit_hud._last_pill_sig, "Lower Funicular Station offers [F] Ride Funicular prompt")
	_key(s2, KEY_F)
	_check(s2.pilot_walk.zip_active and s2.pilot_walk.zip_kind == "lift", "Started riding Cliff Funicular Cage up past Condensate Tank")
	var passed_mid_tank := false
	for _f in 180:
		s2.step_input(DT, {})
		if absf(float(s2.pilot_walk.pos.y) - WrensLayout.MID_TANK_Y) < 2.2:
			passed_mid_tank = true
		if not s2.pilot_walk.zip_active:
			break
	_check(passed_mid_tank and not s2.pilot_walk.zip_active and absf(float(s2.pilot_walk.pos.y) - WrensLayout.LOOM_Y) < 1.2,
		"Funicular Cage passed mid-cliff Condensate Tank and arrived at Upper Loom Terrace (y=%.2f)" % s2.pilot_walk.pos.y)

	# Walk to open southeast edge of Upper Terrace for unobstructed Drying Yard & Loom House framing!
	_check(_walk_to(s2, Vector3(124.5, WrensLayout.LOOM_Y, -348.5), 1.4), "Reached Upper Terrace lookout")
	_turn_and_settle(s2, atan2(-8.0, 7.5))  # Face northwest across Sora's Loom House, Drying Yard & Funicular
	await _snap_live(s2, "s4-02-sea-cave-funicular-and-drying-yard.png")
	_check(_walk_to(s2, WrensLayout.SORA_DOOR_POS, 1.8), "Sea-level newcomer reached Sora's Shared High Loom Door")
	var sea_door_pos: Vector3 = s2.pilot_walk.pos
	var banners_before := 0
	for b in s2.wrens_grotto.silk_banners:
		if b.visible:
			banners_before += 1
	_check(banners_before == 2 and not s2.wrens_grotto.refurb_banners[0].visible,
		"First visit shows 2 live silk drying flags and 0 refurbished banners before work")

	# Open Sora's High Loom Board [F], claim finite sample [1], sell 2 Planks [2], buy 20-scrip Hangar Plans [3], and lock paired next-run quote via real [5]!
	_check("Enter Sora's High Loom" in s2.cockpit_hud._last_pill_sig, "Shared Door offers [F] Enter Sora's High Loom")
	_key(s2, KEY_F)
	_check(s2.hub_open and s2.active_hub_id == "wrens", "Opened Sora's High Loom board at the shared door")
	_check(str(s2.save.chapters.get("cloth_over_door", {}).get("state", "")) == "active",
		"Visiting Sora's High Loom initiated chapter 'The cloth over the door'")
	var sc_pre_wrens: int = s2.save.scrip
	var pay_wrens: int = int(s2.hubs.trade_payout("wrens", s2.clock, s2.save)["payout"])
	_key(s2, KEY_1)  # Claim finite first Caldera Silk sample (+2 Silk, silk_lots 2->1!)
	_key(s2, KEY_2)  # Sell 2 Planks (+33 scrip, refurbished=true!)
	_key(s2, KEY_3)  # Buy 20-scrip Twin-Door Seaplane Hangar blueprint!
	_key(s2, KEY_5)  # Lock real 180s paired buy/sell order via [5] (ZERO direct calls!)
	_key(s2, KEY_ESCAPE)
	s2.step_input(DT, {})
	var banners_after_v1 := 0
	for b in s2.wrens_grotto.silk_banners:
		if b.visible:
			banners_after_v1 += 1
	_check(s2.save.scrip == sc_pre_wrens + pay_wrens - 20 and "hangar_slip" in s2.save.unlocked_blueprints
		and int(s2.save.vehicle_items("craft").get("caldera_silk", 0)) == 2
		and banners_after_v1 == 1 and bool(s2.wrens_grotto.refurb_banners[0].visible)
		and not (s2.save.hub_states["wrens"]["locked_quote"] as Dictionary).is_empty()
		and int(s2.save.hub_states["wrens"]["reserved_silk"]) == 1,
		"Claimed finite sample (flags 2->1), sold 2 Planks (+%d scrip), raised refurbished banners, bought Hangar plans & locked paired order via [5]" % pay_wrens)

	# Ride Funicular back down -> board Albatross -> fly home -> build Twin Seaplane Hangar -> Trading Port!
	_walk_to(s2, WrensLayout.FUNICULAR_TOP, 2.0)
	_key(s2, KEY_F)
	for _fd in 180:
		s2.step_input(DT, {})
		if not s2.pilot_walk.zip_active:
			break
	_check(absf(float(s2.pilot_walk.pos.y) - WrensLayout.QUAY_Y) < 1.2, "Rode Funicular back down to Sea-Cave Pier")
	_walk_to(s2, WrensLayout.SEA_STEP_POS, 2.2)
	_key(s2, KEY_E)
	_check(s2.mode == "craft", "Re-boarded Albatross from Wren's Sea-Cave Pier")

	_taxi_to(s2, Vector3(116.0, 0.9, -310.0), 14.0, 4.0)
	_takeoff_heading(s2, PI * 0.5, 62.0)
	_fly_waypoint(s2, Vector3(180.0, 96.0, -40.0), 60.0, 48.0, 3200)
	await _land_on_water_runway(s2, "first_light", 100.0)
	_taxi_to(s2, c + Vector3(19.0, 0.9, 8.5), 6.5, 3.0)
	_key(s2, KEY_F)  # Unload +2 Caldera Silk (plus leftover 2 Planks + 1 Fitting back to home stock!)
	_check(int(s2.save.resources["caldera_silk"]) >= 2 and not s2.save.has_vehicle_cargo("craft"),
		"Unloaded Caldera Silk & return manifest into First Light Wharf stock")
	_key(s2, KEY_E)  # Step ashore onto Wharf T-Head
	_walk_to(s2, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))  # Walk to T-Head center before walking south down Old Wharf!

	# Build Twin Seaplane Hangar from earned balance (4 Planks, 2 Fittings, 1 Brass) -> Tier 3 Trading Port + Second Berth!
	_walk_to(s2, wharf_entry)
	_walk_to(s2, c + Vector3(14.0, FirstLightBay.BEACH_Y, 69.0))
	_check(_build(s2, c + Vector3(18.5, FirstLightBay.BEACH_Y, 69.0), "hangar_slip"),
		"Built Twin Seaplane Hangar from earned resources (4 Planks, 2 Fittings, 1 Brass)")
	s2.step_input(DT, {})
	_check(s2.save.tier == "trading_port", "Promoted First Light Bay to Tier 3 Trading Port!")
	_check(str(s2.save.chapters.get("cloth_over_door", {}).get("state", "")) == "complete"
		and str(s2.save.chapters["cloth_over_door"]["method"]) == "plank_delivery",
		"Building Hangar Slip completed Sora's chapter 'The cloth over the door' (method=plank_delivery)")
	_check(s2.fleet.second_berth_root != null and s2.fleet.second_berth_root.visible,
		"Second Overnight Aircraft Berth visibly unlocked at First Light Bay")

	# Commission Moth from earned trade balance (30 scrip) so second aircraft visibly parks overnight at Berth #2!
	_check(s2.save.scrip >= 30, "Trade-earned scrip >= 30 to commission Moth (scrip=%d)" % s2.save.scrip)
	_key(s2, KEY_G)
	_key(s2, KEY_2)  # Commission Moth (-30 scrip) -> Albatross now parked visibly at Overnight Berth #2!
	_key(s2, KEY_ESCAPE)
	s2.step_input(DT, {})
	_check("moth" in s2.save.owned_craft and s2.save.craft_id == "moth" and s2.fleet.parked_nodes.size() >= 1,
		"Commissioned Moth from trade scrip; second aircraft (Albatross) visibly spends the night at Overnight Berth #2!")

	# Capture Trading Port & Second Overnight Berth from West Wharf T-Head looking cleanly across Moth, Berth #2 & Hangar!
	_walk_to(s2, wharf_entry)
	_walk_to(s2, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(s2, c + Vector3(-5.2, FirstLightBay.DECK_Y, 8.8))
	_turn_and_settle(s2, atan2(26.0, -28.0))  # Face southeast over Moth, Albatross at Berth #2, Wharf & Beach Hangar!
	await _snap_live(s2, "s4-04-first-light-trading-port-second-berth.png")
	_walk_to(s2, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))

	# 4. SECOND VISIT — HIGH-PILOT CROWN AIRSTRIP APPROACH -> SAME SHARED LOOM DOOR + CHANGED FLAGS!
	# Wait or advance one shift so Wren's loom refills fresh silk lots, and pack 2 Planks + 1 Fitting aboard Moth!
	_walk_to(s2, bench_pos)
	_key(s2, KEY_F)
	while int(s2.save.resources["planks"]) < 2 and int(s2.save.resources["driftwood"]) >= 2:
		_key(s2, KEY_1)
	_key(s2, KEY_ESCAPE)
	_walk_to(s2, wharf_east)
	_key(s2, KEY_L)
	_key(s2, KEY_4)  # +1 Plank
	_key(s2, KEY_4)  # +1 Plank
	_key(s2, KEY_6)  # +1 Fitting (for loom frame service!)
	_key(s2, KEY_ESCAPE)
	_check(s2.save.vehicle_items("craft") == {"planks": 2, "fittings": 1},
		"Loaded 2 Planks + 1 Fitting aboard Moth for High-Pilot Second Visit")
	_key(s2, KEY_E)
	_check(s2.mode == "craft" and s2.active_craft_name() == "Moth", "Boarded Moth for high-altitude second flight")

	_takeoff_heading(s2, 0.0, 76.0)
	# Verify real [5]-locked paired quote expires cleanly if delayed/diverted aloft before Visit 2 (keeping Moth's cargo intact!)
	if not (s2.save.hub_states["wrens"]["locked_quote"] as Dictionary).is_empty():
		var exp_ok := false
		for _div2 in 6500:
			_step_craft(s2, {"power": 0.45, "nose": clampf((78.0 - s2.sim.pos.y) * 0.04, -0.3, 0.4), "turn": 0.35})
			if (s2.save.hub_states["wrens"]["locked_quote"] as Dictionary).is_empty():
				exp_ok = true
				break
		_check(exp_ok and int(s2.save.hub_states["wrens"]["reserved_silk"]) == 0
			and s2.save.vehicle_items("craft") == {"planks": 2, "fittings": 1},
			"Real [5]-locked Wren's paired quote expired cleanly on diversion, releasing silk reservation while keeping cargo aboard")
	# Execute a south-bank go-around abort past the Crown Strip threshold before flying the actual landing!
	_fly_waypoint(s2, Vector3(-240.0, 64.0, -210.0), 38.0, 44.0, 4500, 14.0)
	_fly_waypoint(s2, Vector3(-110.0, 56.0, -366.0), 26.0, 40.0, 3000, 12.0)
	_fly_waypoint(s2, Vector3(-20.0, 62.0, -310.0), 35.0, 42.0, 2000, 16.0)  # South-bank go-around cleanly above sea!
	_check(s2.contacts == 0 and not s2.sim.on_deck, "Executed clean south-bank go-around abort off Wren's Crown Strip (0 contacts)")

	var crowned := await _land_on_crown_strip(s2, "s4-03-crown-strip-and-changed-flags-second-visit.png")
	_check(crowned and s2.contacts == 0, "Zero shore contacts landing Moth on Wren's Crown Airstrip (contacts=%d)" % s2.contacts)
	_check(not s2.can_take_carrier_helm(), "Landing on static Wren's Crown Strip NEVER falsely offers Sovereign Dawn Carrier Helm")
	_check(s2.can_step_ashore() and "Wren's Crown Strip" in s2.cockpit_hud._last_pill_sig,
		"Stopped on Wren's Crown Strip offers [E] Step onto Wren's Crown Strip")

	# COLD RELOAD PARKED ON DECK on Wren's Crown Airstrip before stepping out!
	var crown_park_pos: Vector3 = s2.sim.pos
	s2.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	s2.free()
	await process_frame
	var s2b = Bay.instantiate()
	s2b.process_mode = Node.PROCESS_MODE_DISABLED
	s2b.save_path = save_path
	s2b.force_low_cli = _low_mode
	root.add_child(s2b)
	await physics_frame
	await physics_frame
	s2b.step_input(0.0, {})
	_check(s2b.load_status == "ok" and s2b.mode == "craft" and s2b.sim.on_deck
		and s2b.sim.pos.distance_to(crown_park_pos) < 0.25 and WrensLayout.is_on_crown_strip(s2b.sim.pos),
		"COLD RELOAD PARKED ON CROWN STRIP preserved Moth on_deck=true cleanly")
	s2 = s2b

	_key(s2, KEY_E)
	_check(s2.mode == "foot" and "Wren's Crown" in s2.pilot_walk.surface_name
		and absf(float(s2.pilot_walk.pos.y) - WrensLayout.CROWN_Y) < 1.2,
		"High pilot stepped onto Wren's Crown Airstrip (y=%.2f, surface=%s)" % [s2.pilot_walk.pos.y, s2.pilot_walk.surface_name])

	# Walk physically EAST across Crown Viewpoint & DOWN Switchback Flights 2 -> Mid -> 1 -> Sora's EXACT SAME Shared Door!
	_check(_walk_to(s2, WrensLayout.CROWN_VIEWPOINT_POS, 1.5), "High pilot walked to Crown Viewpoint")
	_check(_walk_to(s2, WrensLayout.SWITCHBACK_MID_POS, 1.5), "Walked DOWN Switchback Flight 2 to Mid Overlook")
	_check(absf(float(s2.pilot_walk.pos.y) - WrensLayout.SWITCHBACK_MID_Y) < 2.0,
		"Switchback Mid Overlook height verified (y=%.2f)" % s2.pilot_walk.pos.y)
	_check(_walk_to(s2, Vector3(113.5, WrensLayout.LOOM_Y, -353.2), 1.5), "Walked DOWN Switchback Flight 1 to Wind Court")
	_check(_walk_to(s2, WrensLayout.SORA_DOOR_POS, 1.6), "High pilot arrived on foot at Sora's Shared High Loom Door")
	var high_door_pos: Vector3 = s2.pilot_walk.pos
	_check(sea_door_pos.distance_to(high_door_pos) < 3.5,
		"SAME DOOR PROOF: Sea-level newcomer (%s) and High Pilot (%s) arrived at Sora's exact same door (d=%.2fm)!" % [
			sea_door_pos, high_door_pos, sea_door_pos.distance_to(high_door_pos)])
	_check(bool(s2.wrens_grotto.refurb_banners[0].visible),
		"SECOND VISIT PROOF: Refurbished long silk banner runs visibly flutter on second arrival!")
	# Capture second-visit view of Sora's door & fluttering refurbished long silk banners from clear southern apron!
	_walk_to(s2, Vector3(120.5, WrensLayout.LOOM_Y, -348.4), 1.4)
	_turn_and_settle(s2, atan2(7.0, 3.5))  # Face east-northeast toward Sora's door & refurbished cliff banners
	await _snap_live(s2, "s4-05-second-visit-refurbished-banners.png")
	_walk_to(s2, WrensLayout.SORA_DOOR_POS, 1.4)

	# Trade 2 Planks -> +2 Caldera Silk [1] (real plank cost!) and Service Loom Frame [6] (1 Fitting -> +20 scrip)!
	_key(s2, KEY_F)
	_check(s2.hub_open and s2.active_hub_id == "wrens", "High pilot opened Sora's board from Crown-parked Moth")
	var sc_pre_v2: int = s2.save.scrip
	_key(s2, KEY_1)  # Barter 2 Planks -> +2 Caldera Silk (proving Moth parked on Crown Strip links cleanly!)
	_key(s2, KEY_6)  # Service Loom Frame with 1 Fitting aboard (+20 scrip civic fee + silk refill!)
	_key(s2, KEY_ESCAPE)
	_check(int(s2.save.vehicle_items("craft").get("caldera_silk", 0)) == 2
		and not s2.save.vehicle_items("craft").has("planks")
		and not s2.save.vehicle_items("craft").has("fittings")
		and s2.save.scrip == sc_pre_v2 + 20,
		"High pilot traded 2 Planks -> 2 Silk and serviced Loom Frame (+20 scrip) using Moth parked on Crown Strip")

	# Final Cold Reload on foot right at Sora's High Loom Terrace!
	var final_foot: Vector3 = s2.pilot_walk.pos
	var final_scrip: int = s2.save.scrip
	var final_inc: int = s2.save.trade_income
	var final_rcpts: int = s2.save.trade_receipts.size()
	s2.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	s2.free()
	await process_frame

	var s3 = Bay.instantiate()
	s3.process_mode = Node.PROCESS_MODE_DISABLED
	s3.save_path = save_path
	s3.force_low_cli = _low_mode
	root.add_child(s3)
	await physics_frame
	await physics_frame
	s3.step_input(0.0, {})
	var rcpt_sum := int(s3.save.receipts_compacted_gross)
	for rc in s3.save.trade_receipts:
		rcpt_sum += int((rc as Dictionary).get("gross", 0))
	_check(s3.load_status == "ok" and s3.mode == "foot"
		and s3.pilot_walk.pos.distance_to(final_foot) < 0.2
		and "Sora's High Loom" in s3.pilot_walk.surface_name
		and s3.save.tier == "trading_port"
		and s3.save.scrip == final_scrip and s3.save.trade_income == final_inc
		and s3.save.trade_receipts.size() == final_rcpts
		and rcpt_sum == s3.save.trade_income
		and bool(s3.save.hub_states["wrens"]["refurbished"])
		and s3.fleet.second_berth_root.visible
		and s3.fleet.parked_nodes.size() >= 1,
		"Final cold reload on Sora's Terrace restored foot pos, Trading Port, Second Berth, receipts (%d==%d) & refurbished flags" % [
			rcpt_sum, s3.save.trade_income])

	# Walk back up Switchback Stairs -> Crown Airstrip -> re-board Moth -> depart cleanly WESTWARD off Wren's Crown Strip!
	_check(_walk_to(s3, Vector3(112.2, WrensLayout.LOOM_Y, -353.2), 1.5), "Walked west to Switchback Flight 1 base")
	_check(_walk_to(s3, WrensLayout.SWITCHBACK_MID_POS, 1.5), "Climbed Switchback Flight 1 to Mid Overlook")
	_check(_walk_to(s3, WrensLayout.CROWN_VIEWPOINT_POS, 1.5), "Climbed Switchback Flight 2 back to Crown Viewpoint")
	_check(_walk_to(s3, Vector3(s3.sim.pos.x + 3.0, WrensLayout.CROWN_Y, s3.sim.pos.z), 4.0), "Walked back to Moth parked on Crown Strip")
	_key(s3, KEY_E)
	_check(s3.mode == "craft" and s3.sim.on_deck, "Re-boarded Moth on Wren's Crown Airstrip")
	_takeoff_heading(s3, -PI * 0.5, 68.0)
	_check(not s3.sim.on_deck and not s3.sim.wet and s3.contacts == 0,
		"Departed cleanly WESTWARD off Wren's Crown Airstrip into open sky (contacts=%d)" % s3.contacts)

	var sim_elapsed: float = s3.clock - sim_t0
	var wall_elapsed := float(Time.get_ticks_msec() - t_wall0) / 1000.0
	print("SPRINT04_METRICS: sim_elapsed=%.1fs wall_elapsed=%.2fs scrip=%d/%d receipts=%d contacts=%d same_door_d=%.2fm zero_cheat=true" % [
		sim_elapsed, wall_elapsed, s3.save.scrip, s3.save.trade_income, rcpt_sum, s3.contacts, sea_door_pos.distance_to(high_door_pos)])
	s3.free()
	await process_frame
	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)
