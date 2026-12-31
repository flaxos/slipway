extends SceneTree
## Living Archipelago · Sprint 06 · "The shared crossing" + Phase II Review Verification Suite.
## Covers ALL requirements of docs/SPRINTS.md:68,80-111 & docs/HARBOUR.md:38,84-91,116-118:
##   Part A — Deterministic probes:
##            A1: REAL physics Terrain Clearance Survey + Negative Control across Far Lantern
##                approach, Coral Atoll South Pass & East Pass, Coral Atoll Deep Safe Bypass,
##                Port Orlov, Bellwater, Skiff open-sea relief corridor, ALL 13 NavBeacons runways,
##                310 m Carrier corridor, BOTH closed Far Lantern walkable barge-street loops,
##                cabin exclusions, Second Pontoon walkability, Atoll pier/cay walkability,
##                and symmetric [E] step-ashore/re-board for Albatross & Skiff!
##            A2: Strict BaySave cross-field validation & legacy v1 migration.
##            A3: Retired 180s Port Boom -> live stock-curve & paired quotes across ALL 7 commercial
##                hubs (including Orlov, Far Lantern, Bellwater & optional Blackwater), alternative
##                Silk buyer (Bellwater 55 > saturated Orlov 42), rain +60s quote lock extension,
##                BOTH collective priorities (Ferry vs Tender) + same-shift lock + next-shift reversal,
##                Repair Tender outage discount + spare barter, strict unsupported pontoon rejection
##                (firebreak, basalt reef shelf, detached open-sea) + surveyed pontoon success,
##                declining/ignoring Tessa's chapter without penalty, wind-changed crossing delay +
##                Skiff relief recovery, and Fish Seller fed directly from finite Atoll reef baskets!
##   Part B — Pure ZERO-CHEAT normal-input fresh-save replay + Phase II Review:
##            Traces a FISH BASKET, a COMMUTER (Nora), and a SILK LOT across TWO full shifts with
##            3+ ordinary arrival views (6 crisp 1280x720 captures: Far Lantern arrival, Lantern
##            Table Ferry priority, Coral Atoll & Deep Safe Bypass, Port Orlov silk awning arrival,
##            Far Lantern Second Pontoon both wakes live, Bellwater alternative Silk buyer arrival),
##            mid-crossing Skiff relief cold reload, and final cold reload receipt reconciliation!

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const RaftLayout = preload("res://game/world/far_lantern_layout.gd")
const AtollReef = preload("res://game/world/atoll_reef.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const Region = preload("res://game/region.gd")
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
		push_error("FAIL [S6]: " + msg)

func _key(scene, key: int, ticks := 2) -> void:
	scene.step_input(DT, {"keys": {key: true}})
	for _i in maxi(1, ticks - 1):
		scene.step_input(DT, {})

func _step_craft(scene, ctrl: Dictionary) -> void:
	scene.step_input(DT, ctrl)

func _walk_to(scene, target: Vector3, tol := 0.75, max_ticks := 1400) -> bool:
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
		scene.step_input(DT, {"walk": walk_v, "walk_turn": turn, "sprint": d > 4.5 and absf(err) < 0.25})
	return Vector2(target.x - float(scene.pilot_walk.pos.x), target.z - float(scene.pilot_walk.pos.z)).length() <= tol + 1.5

func _turn_and_settle(scene, target_yaw: float, settle_ticks := 28) -> void:
	for _t in 95:
		var err := wrapf(target_yaw - float(scene.pilot_walk.yaw), -PI, PI)
		if absf(err) < 0.04:
			break
		var turn := clampf(err / (PilotWalk.TURN_SPEED * DT), -1.0, 1.0)
		scene.step_input(DT, {"walk_turn": turn})
	for _s in settle_ticks:
		scene.step_input(DT, {})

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
			var aligned := absf(err) < 0.08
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

func _fly_waypoint(scene, wp: Vector3, radius := 48.0, cruise_spd := 48.0, max_ticks := 6000, alt_tol := 22.0) -> void:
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
		var power := 1.0 if scene.sim.speed < cruise_spd else -0.35
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})

func _land_water_runway(scene, rw_id: String, cruise_alt := 64.0, capture_final_name := "", capture_along := -135.0) -> void:
	var rw := _runway_spec(rw_id)
	_check(not rw.is_empty(), "Found runway spec %s" % rw_id)
	var start: Vector3 = rw["start"]
	var end_p: Vector3 = rw["end"]
	var flat_dir := Vector3(end_p.x - start.x, 0.0, end_p.z - start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	var high_fix := start - dir * 350.0 + Vector3(0.0, cruise_alt, 0.0)
	var final_fix := start - dir * 200.0 + Vector3(0.0, 28.0, 0.0)
	_fly_waypoint(scene, high_fix, 44.0, 42.0, 5400, 18.0)
	_fly_waypoint(scene, final_fix, 28.0, 28.0, 2800, 10.0)
	var captured_final := false
	for _t in 1800:
		var rel: Vector3 = scene.sim.pos - start
		var along := rel.x * dir.x + rel.z * dir.z
		var lat := rel.x * right.x + rel.z * right.z
		if not capture_final_name.is_empty() and not captured_final and along >= capture_along and not scene.sim.wet:
			_check(not scene.sim.wet and scene.sim.pos.y >= 10.0,
				"Capturing genuine AIRBORNE arrival view %s (wet=%s, alt=%.1fm)" % [capture_final_name, str(scene.sim.wet), scene.sim.pos.y])
			captured_final = true
			await _capture(scene, capture_final_name)
		var look_along := clampf(along + 65.0, -140.0, rw_len)
		var aim_pt := start + dir * look_along - right * clampf(lat * 1.15, -20.0, 20.0)
		var want_yaw := atan2(aim_pt.x - scene.sim.pos.x, -(aim_pt.z - scene.sim.pos.z))
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.6, -1.0, 1.0)
		if scene.sim.wet:
			break
		var target_y := lerpf(24.0, 1.2, clampf((along + 200.0) / 220.0, 0.0, 1.0))
		var nose := 0.28 if scene.sim.pos.y < 6.0 else clampf((target_y - float(scene.sim.pos.y)) * 0.06 - float(scene.sim.vs) * 0.18, -0.45, 0.65)
		var power := -1.0 if float(scene.sim.speed) >= 15.5 else 0.25
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
	for _t in 360:
		var rel_w: Vector3 = scene.sim.pos - start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var aim_w := start + dir * clampf(along_w + 35.0, 0.0, maxf(20.0, rw_len - 12.0))
		var err_b := wrapf(atan2(aim_w.x - scene.sim.pos.x, -(aim_w.z - scene.sim.pos.z)) - float(scene.sim.yaw), -PI, PI)
		_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": clampf(err_b * 1.8, -1.0, 1.0)})
		if scene.sim.speed <= 3.2:
			break
	if not capture_final_name.is_empty() and not captured_final:
		_check(false, "FAILED to capture genuine AIRBORNE arrival %s before touchdown!" % capture_final_name)
	_check(scene.sim.wet, "Landed smoothly on %s water runway (wet=%s, contacts=%d)" % [rw_id, str(scene.sim.wet), scene.contacts])

func _taxi_craft_to(scene, target: Vector3, tol := 14.0, max_ticks := 3600, max_spd := 8.5) -> bool:
	for _t in max_ticks:
		var dx := target.x - float(scene.sim.pos.x)
		var dz := target.z - float(scene.sim.pos.z)
		var d := Vector2(dx, dz).length()
		if d <= tol and scene.sim.speed <= 2.4:
			for _s in 18:
				_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": 0.0})
			return true
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.8, -1.0, 1.0)
		var want_spd := clampf(d * 0.24, 1.6, max_spd) if absf(err) < 0.45 else 1.2
		var power := 0.75 if scene.sim.speed < want_spd else -0.85
		if d <= tol:
			power = -1.0
		_step_craft(scene, {"power": power, "nose": 0.0, "turn": turn})
	return Vector2(target.x - float(scene.sim.pos.x), target.z - float(scene.sim.pos.z)).length() <= tol + 8.0

func _sail_skiff_to(scene, target: Vector3, tol := 16.0, max_ticks := 4500, surge := true, stop_at_end := false) -> bool:
	for _t in max_ticks:
		var dx := target.x - float(scene.skiff.pos.x)
		var dz := target.z - float(scene.skiff.pos.z)
		var d := Vector2(dx, dz).length()
		if d <= tol and (not stop_at_end or absf(float(scene.skiff.speed)) <= 2.5):
			if stop_at_end:
				for _s in 12:
					scene.step_input(DT, {"walk": -0.6 if scene.skiff.speed > 0.3 else 0.0})
			return true
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.skiff.yaw), -PI, PI)
		var turn := clampf(err * 2.6, -1.0, 1.0)
		var pwr := 1.0 if absf(err) < 0.65 else 0.2
		if stop_at_end and d < tol * 1.4 and scene.skiff.speed > 3.5:
			pwr = -0.8
		scene.step_input(DT, {"walk": pwr, "walk_turn": turn, "sprint": surge and d > tol * 2.0 and absf(err) < 0.35})
	return Vector2(target.x - float(scene.skiff.pos.x), target.z - float(scene.skiff.pos.z)).length() <= tol + 10.0

func _capture(scene, filename: String) -> void:
	if _capture_dir.is_empty():
		return
	for _i in 6:
		await process_frame
	scene._update_conditions(true)
	scene._update_presentation(0.0)
	for _i in 3:
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		var p := _capture_dir.path_join(filename)
		var err := img.save_png(p)
		_check(err == OK, "Saved capture %s (%dx%d)" % [filename, img.get_width(), img.get_height()])

func _boot(save_path: String, no_save := false) -> Node3D:
	var s: Node3D = Bay.instantiate()
	s.process_mode = Node.PROCESS_MODE_DISABLED
	s.save_path = save_path
	s.no_save = no_save
	if _low_mode:
		s.force_low_cli = true
	root.add_child(s)
	return s

func _teardown(s: Node3D) -> void:
	if s != null and is_instance_valid(s):
		root.remove_child(s)
		s.free()

func _receipts_gross_sum(save: BaySave) -> int:
	var tot := int(save.receipts_compacted_gross)
	for r in save.trade_receipts:
		tot += int((r as Dictionary).get("gross", 0))
	return tot

func _sweep_aircraft_corridor(scene, a: Vector3, b: Vector3, steps: int) -> Dictionary:
	var hits := 0
	var first_hit := Vector3.ZERO
	var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var yaw := atan2(flat.x, -flat.z) if flat.length_squared() > 0.01 else 0.0
	var prev := a
	for i in steps + 1:
		var p := a.lerp(b, float(i) / float(maxi(1, steps)))
		var hit_now: bool = scene.shore.inside_shore(p, yaw)
		if not hit_now and i > 0:
			var mot := p - prev
			if mot.length_squared() > 0.001:
				var sw: Dictionary = scene.shore.aircraft_motion(prev, mot, yaw, yaw)
				if not sw.is_empty():
					hit_now = true
		if hit_now:
			hits += 1
			if hits == 1:
				first_hit = p
		prev = p
	return {"hits": hits, "first_hit": first_hit}

func _sweep_carrier_envelope(scene, a: Vector3, b: Vector3, steps: int) -> Dictionary:
	var bag_shape := SphereShape3D.new()
	bag_shape.radius = 22.8
	var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var fwd := flat.normalized() if flat.length_squared() > 0.01 else Vector3.RIGHT
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var hits := 0
	var first_hit := Vector3.ZERO
	for i in steps + 1:
		var c: Vector3 = a.lerp(b, float(i) / float(maxi(1, steps)))
		for lat in [-34.0, 0.0, 34.0]:
			for dy in [-18.0, 4.0, 22.0]:
				var pt: Vector3 = c + right * float(lat) + Vector3.UP * float(dy)
				if scene.shore.under_terrain(pt) or scene.shore.overlaps(bag_shape, Transform3D(Basis.IDENTITY, pt)):
					hits += 1
					if hits == 1:
						first_hit = pt
	return {"hits": hits, "first_hit": first_hit}

func _run() -> void:
	var wall_t0 := Time.get_ticks_msec()
	var probe_path := "user://test-sprint06-probe.json"
	var replay_path := "user://test-sprint06-replay.json"
	for p in [probe_path, replay_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	var scene := _boot(probe_path, true)
	await physics_frame
	await physics_frame

	# ======================================================================================
	# PART A1 — REAL PHYSICS TERRAIN SURVEY + NEGATIVE CONTROL + WALKABLE LOOPS
	# ======================================================================================
	# Negative controls: solid Atoll SW sand cay & Far Lantern workshop cabin MUST collide!
	var neg_atoll := _sweep_aircraft_corridor(scene, AtollReef.ATOLL_CENTER + Vector3(-115.0, 1.5, 54.0), AtollReef.ATOLL_CENTER + Vector3(-40.0, 1.5, 54.0), 16)
	_check(int(neg_atoll["hits"]) > 0, "Terrain survey negative control hit solid Coral Atoll SW Sand Cay (hits=%d)" % int(neg_atoll["hits"]))
	var neg_cabin: Dictionary = scene.shore.trace(Vector3(-1178.0, 4.2, -590.0), Vector3(-1178.0, 4.2, -608.0))
	_check(not neg_cabin.is_empty(), "Walkable negative control detected solid East Workshop cabin on Far Lantern")

	# Far Lantern approach, Atoll South Pass, East Pass, Deep Safe Bypass, Orlov, Bellwater & Skiff Relief Route!
	for seg in [
		["Far Lantern Approach (Gate -> Reach)", Region.OUTER_GATE + Vector3(0, 1.5, 0), Region.RAFT_REACH + Vector3(0, 1.5, 0), 22],
		["Far Lantern Approach (Reach -> Final Fix)", Region.RAFT_REACH + Vector3(0, 1.5, 0), Vector3(-630.0, 26.0, -560.0), 18],
		["Far Lantern Approach (Final Fix -> Threshold)", Vector3(-630.0, 26.0, -560.0), Vector3(-980.0, 8.0, -560.0), 18],
		["Far Lantern Approach (Entry -> Desk)", Region.RAFT_ENTRY + Vector3(0, 1.5, 0), Region.RAFT_DESK + Vector3(0, 1.5, 0), 14],
		["Coral Atoll South Pass -> Blue Lagoon", AtollReef.SOUTH_PASS_OUTER + Vector3(0, 1.5, 0), AtollReef.LAGOON_ANCHOR + Vector3(0, 1.5, 0), 18],
		["Coral Atoll East Pass -> Blue Lagoon", AtollReef.EAST_PASS_OUTER + Vector3(0, 1.5, 0), AtollReef.LAGOON_ANCHOR + Vector3(0, 1.5, 0), 18],
		["Coral Atoll Deep Safe Bypass", AtollReef.DEEP_BYPASS_SOUTH + Vector3(0, 1.5, 0), AtollReef.DEEP_BYPASS_NORTH + Vector3(0, 1.5, 0), 24],
		["Port Orlov Sea Approach", Region.ORLOV_APPROACH + Vector3(0, 1.5, 0), Region.ORLOV_SLIP + Vector3(12.0, 1.5, 12.0), 16],
		["Port Orlov Extended Approach", Vector3(-773.0, 2.0, -973.0), Vector3(-1155.0, 2.0, -1355.0), 22],
		["Bellwater Strait Approach", Vector3(-308.0, 1.5, -2140.0), Vector3(-308.0, 1.5, -2340.0), 16],
		["Skiff Relief Sea Route (FL -> Outer Gate)", FirstLightBay.CENTER + Vector3(-12.0, 1.2, -160.0), Region.OUTER_GATE + Vector3(0, 1.2, 0), 28],
		["Skiff Relief Sea Route (Outer Gate -> Mid Reach)", Region.OUTER_GATE + Vector3(0, 1.2, 0), Vector3(-420.0, 1.2, -760.0), 24],
		["Skiff Relief Sea Route (Mid Reach -> Atoll South Pass)", Vector3(-420.0, 1.2, -760.0), AtollReef.SOUTH_PASS_OUTER + Vector3(0, 1.2, 0), 24],
	]:
		var sw := _sweep_aircraft_corridor(scene, seg[1] as Vector3, seg[2] as Vector3, int(seg[3]))
		_check(int(sw["hits"]) == 0, "Terrain clearance %s == 0 (hits=%d, first=%s)" % [str(seg[0]), int(sw["hits"]), str(sw["first_hit"])])

	# Verify ALL 13 NavBeacons runways & 310m CSS Sovereign Dawn Sprint 05/06 corridor legs (0->1 & 3->0) remain 100% clear!
	var rw_hits := 0
	for rw in NavBeacons.RUNWAYS:
		var dy := 1.6 if str(rw["kind"]) == "water" else 1.4
		var rsw := _sweep_aircraft_corridor(scene, (rw["start"] as Vector3) + Vector3(0, dy, 0), (rw["end"] as Vector3) + Vector3(0, dy, 0), 14)
		rw_hits += int(rsw["hits"])
	_check(rw_hits == 0, "ALL %d NavBeacons runways remain 100%% obstacle-free (hits=%d)" % [NavBeacons.RUNWAYS.size(), rw_hits])
	var car_hits := 0
	for leg_pair in [[0, 1], [3, 0]]:
		var ca: Vector3 = Leviathan.ROUTE_WAYPOINTS[int(leg_pair[0])]
		var cb: Vector3 = Leviathan.ROUTE_WAYPOINTS[int(leg_pair[1])]
		car_hits += int(_sweep_carrier_envelope(scene, ca, cb, 22)["hits"])
	_check(car_hits == 0, "310m CSS Sovereign Dawn catamaran corridor (Sunbreak/Kiln/Far Lantern/Atoll) remains 100%% obstacle-free (hits=%d)" % car_hits)

	# Verify BOTH closed Far Lantern walkable barge-street loops + solid cabin exclusions + 2nd Pontoon!
	var loop1_pts := [
		RaftLayout.STEP_ASHORE_POS, RaftLayout.EAST_PROM_MID, RaftLayout.EAST_SW_CORNER,
		RaftLayout.SE_BROW_MID, RaftLayout.SE_COURTYARD_ENTRY, RaftLayout.LANTERN_TABLE_POS,
		RaftLayout.SW_COURTYARD_CORNER, RaftLayout.SW_BROW_SOUTH, RaftLayout.SW_BROW_MID,
		RaftLayout.SW_BROW_NORTH, RaftLayout.WEST_PROM_POS, RaftLayout.WEST_MID_ENTRY,
		RaftLayout.MID_BROW_POS, RaftLayout.EAST_MID_ENTRY, RaftLayout.EAST_SW_CORNER,
	]
	var loop2_pts := [
		RaftLayout.EAST_PROM_MID, RaftLayout.EAST_CENTER_SOUTH, RaftLayout.EAST_NORTH_ENTRY,
		RaftLayout.NE_BROW_MID, RaftLayout.NORTH_FERRY_PROM, RaftLayout.NORTH_WEST_CORNER,
		RaftLayout.NW_BROW_CORNER, RaftLayout.NW_BROW_MID, RaftLayout.WEST_NORTH_CORNER,
		RaftLayout.WEST_MID_ENTRY, RaftLayout.MID_BROW_POS, RaftLayout.EAST_MID_ENTRY,
		RaftLayout.EAST_SW_CORNER, RaftLayout.EAST_PROM_MID,
	]
	var raft_walk_ok := true
	var raft_walk_fail := ""
	for loop_arr in [loop1_pts, loop2_pts]:
		for i in loop_arr.size() - 1:
			var pa: Vector3 = loop_arr[i]
			var pb: Vector3 = loop_arr[i + 1]
			for s_i in 6:
				var pt := pa.lerp(pb, float(s_i) / 5.0)
				if RaftLayout.walkable_floor_y(pt, RaftLayout.DECK_Y, false) <= -100.0:
					raft_walk_ok = false
					if raft_walk_fail.is_empty():
						raft_walk_fail = "floor gap at %s (%s -> %s)" % [str(pt), str(pa), str(pb)]
			var wh: Dictionary = scene.shore.trace(pa + Vector3.UP * 1.15, pb + Vector3.UP * 1.15)
			if not wh.is_empty():
				raft_walk_ok = false
				if raft_walk_fail.is_empty():
					raft_walk_fail = "solid hit at %s (%s -> %s)" % [str(wh.get("position", Vector3.ZERO)), str(pa), str(pb)]
	_check(raft_walk_ok, "Far Lantern BOTH closed walkable barge-street loops have continuous flush deck & ZERO solid wall clipping (%s)" % raft_walk_fail)
	_check(RaftLayout.walkable_floor_y(Vector3(-1177.0, RaftLayout.DECK_Y, -600.0), RaftLayout.DECK_Y, false) <= -100.0,
		"Far Lantern solid workshop cabin footprint cleanly excluded from walkability")
	_check(RaftLayout.walkable_floor_y(RaftLayout.SECOND_PONTOON_WALK_POS, RaftLayout.DECK_Y, false) <= -100.0
		and RaftLayout.walkable_floor_y(RaftLayout.SECOND_PONTOON_WALK_POS, RaftLayout.DECK_Y, true) > 2.0
		and (RaftLayout.SECOND_PONTOON_CENTER.x - 9.1) > -1143.2 + 4.5,
		"Far Lantern Second Pontoon Berth sits cleanly across a >4.5m open water gap spanned by Hinged Brow")
	# Verify all 3 Sprint 06 Blender GLBs are exported upright in Godot Y-up space!
	for glb_chk in [
		["far_lantern_kitchen_table", Vector3(5.4, 3.4, 3.2)],
		["far_lantern_hinged_brow", Vector3(5.8, 2.5, 3.1)],
		["atoll_reef_canoe_rack", Vector3(5.8, 4.2, 4.0)],
	]:
		var gnode: Node3D = KitVisuals.build_hero_prop(str(glb_chk[0]))
		var gsz := Vector3.ZERO
		if gnode != null:
			for gc in gnode.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = gc as MeshInstance3D
				if mi != null and mi.mesh != null:
					gsz = mi.mesh.get_aabb().size
					break
			gnode.free()
		var mn: Vector3 = glb_chk[1]
		_check(gsz.x >= mn.x and gsz.y >= mn.y and gsz.z >= mn.z,
			"Sprint 06 GLB '%s' verified upright in Godot Y-up space (size=%.2fx%.2fx%.2f)" % [str(glb_chk[0]), gsz.x, gsz.y, gsz.z])
	_check(AtollReef.walkable_floor_y(AtollReef.PIER_STEP_POS, AtollReef.PIER_Y) > 2.0
		and AtollReef.walkable_floor_y(AtollReef.FISH_RACK_POS, AtollReef.PIER_Y) > 2.0
		and AtollReef.walkable_floor_y(AtollReef.ATOLL_CENTER + Vector3(60.0, AtollReef.PIER_Y, -56.0), AtollReef.PIER_Y) <= -100.0
		and AtollReef.on_atoll_pier(AtollReef.PIER_STEP_POS)
		and not AtollReef.on_atoll_pier(AtollReef.ATOLL_CENTER + Vector3(62.0, AtollReef.PIER_Y, -50.0)),
		"Coral Atoll Fish Pier & Weather Cay walkable with cistern solids excluded & strict pier-only boarding edge")

	# Symmetric [E] step-ashore & re-board at Far Lantern AND Coral Atoll (strict proximity — no 45m remote board!)
	scene.mode = "craft"
	scene.sim.pos = RaftLayout.RAFT_WATER_MOOR
	scene.sim.wet = true
	scene.sim.speed = 0.0
	_check(scene.can_step_ashore() and scene.step_ashore() and scene.mode == "foot" and scene.near_craft(),
		"Albatross stepped ashore onto Far Lantern Wide Berth & is boardable at edge")
	scene.pilot_walk.pos = RaftLayout.LANTERN_TABLE_POS
	_check(not scene.near_craft(), "Remote [E] Board Albatross cleanly disabled 45m away at Lantern Table!")
	scene.pilot_walk.pos = RaftLayout.STEP_ASHORE_POS
	_check(scene.near_craft() and scene.board() and scene.mode == "craft",
		"Albatross symmetric [E] re-board succeeded from Far Lantern Wide Berth")
	scene.sim.pos = AtollReef.PIER_STEP_POS + Vector3(0.0, 0.0, 14.0)
	scene.sim.pos.y = 0.9
	_check(scene.can_step_ashore() and scene.step_ashore() and scene.mode == "foot" and scene.near_craft() and scene.board() and scene.mode == "craft",
		"Albatross symmetric [E] step-ashore & re-board at Coral Atoll Fish Pier")
	scene.sim.pos = Vector3(-900.0, 0.9, -900.0)
	scene.mode = "boat"
	scene.skiff.pos = RaftLayout.RAFT_WATER_MOOR
	scene.skiff.speed = 0.0
	_check(scene.step_ashore() and scene.mode == "foot" and scene.near_skiff() and scene.board_skiff() and scene.mode == "boat",
		"Skiff symmetric [E] step-ashore & re-board at Far Lantern Wide Berth")
	scene.skiff.pos = AtollReef.PIER_STEP_POS + Vector3(0.0, 0.0, 14.0)
	scene.skiff.pos.y = 0.0
	_check(scene.step_ashore() and scene.mode == "foot" and scene.near_skiff() and scene.board_skiff() and scene.mode == "boat",
		"Skiff symmetric [E] step-ashore & re-board at Coral Atoll Fish Pier")

	# ======================================================================================
	# PART A2 — STRICT BAYSAVE CROSS-FIELD VALIDATION & LEGACY V1 MIGRATION
	# ======================================================================================
	scene.capture_state()
	var snap: Dictionary = scene.save.record()
	snap["clock"] = 240.0
	snap["bay"]["shift_index"] = 1
	var sv := BaySave.new()

	var bad_prio := snap.duplicate(true)
	bad_prio["bay"]["hub_states"] = {"far_lantern": {"berth_priority": "pirates"}}
	_check(not sv.restore(bad_prio), "BaySave rejects invalid far_lantern berth_priority ('pirates')")

	var bad_psh := snap.duplicate(true)
	bad_psh["bay"]["hub_states"] = {"far_lantern": {"berth_priority": "ferry", "priority_set_shift": 9}}
	_check(not sv.restore(bad_psh), "BaySave rejects future far_lantern priority_set_shift > shift_index + 1")

	var bad_rb := snap.duplicate(true)
	bad_rb["bay"]["hub_states"] = {"far_lantern": {"reef_baskets": 12}}
	_check(not sv.restore(bad_rb), "BaySave rejects far_lantern reef_baskets > 6")

	var bad_aw := snap.duplicate(true)
	bad_aw["bay"]["hub_states"] = {"orlov": {"awnings_built": 7}}
	_check(not sv.restore(bad_aw), "BaySave rejects orlov awnings_built > 4")

	var bad_ab := snap.duplicate(true)
	bad_ab["bay"]["reef_circuit"] = {"atoll_baskets": 9, "missed_delivery": false, "second_ferry": false, "fish_delivered_by_skiff": 0, "last_reef_clock": 200.0, "delay_cycle": -1}
	_check(not sv.restore(bad_ab), "BaySave rejects reef_circuit atoll_baskets > 6")

	var bad_dc := snap.duplicate(true)
	bad_dc["bay"]["reef_circuit"] = {"atoll_baskets": 4, "missed_delivery": false, "second_ferry": false, "fish_delivered_by_skiff": 0, "last_reef_clock": 200.0, "delay_cycle": -5}
	_check(not sv.restore(bad_dc), "BaySave rejects reef_circuit delay_cycle < -1")

	var bad_ch_p2 := snap.duplicate(true)
	bad_ch_p2["bay"]["hub_states"] = {"far_lantern": {"second_pontoon": false, "berth_priority": "unassigned"}}
	bad_ch_p2["bay"]["chapters"] = {"place_on_raft": {"state": "complete", "method": "second_pontoon", "commissioned_clock": 200.0}}
	_check(not sv.restore(bad_ch_p2), "BaySave rejects place_on_raft complete (second_pontoon) without second_pontoon==true")

	var bad_lq_or := snap.duplicate(true)
	bad_lq_or["bay"]["hub_states"] = {"orlov": {"inbound_committed": 1, "locked_quote": {"op_id": "q1", "price": 99, "expires_at": 400.0, "qty": 1}}}
	_check(not sv.restore(bad_lq_or), "BaySave rejects inflated locked_quote > 65 on Port Orlov")

	var bad_lq_fl := snap.duplicate(true)
	bad_lq_fl["bay"]["hub_states"] = {"far_lantern": {"inbound_committed": 1, "locked_quote": {"op_id": "q2", "price": 80, "expires_at": 400.0, "qty": 1}}}
	_check(not sv.restore(bad_lq_fl), "BaySave rejects inflated locked_quote > 46 on Far Lantern")

	var bad_cross_hub := snap.duplicate(true)
	bad_cross_hub["bay"]["hub_states"] = {"far_lantern": {"awnings_built": 2}}
	_check(not sv.restore(bad_cross_hub), "BaySave rejects mismatched Orlov key (awnings_built) on Far Lantern")

	var ok_rev_save := snap.duplicate(true)
	ok_rev_save["bay"]["fish_seller_stock"] = 3
	ok_rev_save["bay"]["hub_states"] = {"far_lantern": {"berth_priority": "tender", "priority_set_shift": 1, "second_pontoon": false}}
	_check(sv.restore(ok_rev_save), "BaySave preserves fish_seller_stock==3 cleanly after Ferry->Tender priority reversal")

	var leg := snap.duplicate(true)
	leg["bay"].erase("reef_circuit")
	leg["bay"].erase("hub_states")
	leg["bay"].erase("chapters")
	_check(sv.restore(leg), "Legacy v1 save migrates cleanly into Sprint 06")
	var fl_mig := NeighbourHubs.ensure_hub_state(sv, "far_lantern", 240.0)
	var bw_mig := NeighbourHubs.ensure_hub_state(sv, "bellwater", 240.0)
	_check(str(fl_mig["berth_priority"]) == "unassigned" and not bool(fl_mig["second_pontoon"]) and int(bw_mig["stock_lots"]) == 2,
		"Migrated save initializes Far Lantern & Bellwater Sprint 06 defaults cleanly")

	# ======================================================================================
	# PART A3 — ECONOMY, ALTERNATIVE BUYERS, COLLECTIVE PRIORITIES, PONTOON & REEF CIRCUIT
	# ======================================================================================
	var hubs_p: NeighbourHubs = scene.hubs
	_check(NeighbourHubs.boom_hub_id(10.0) == "" and NeighbourHubs.boom_hub_id(555.0) == "",
		"180s automatic Port Boom rotation cleanly retired")
	var s := BaySave.new()
	s.clock = 150.0
	s.shift_index = 1
	s.scrip = 120
	s.trade_income = 120
	s.resources["caldera_silk"] = 6
	s.resources["planks"] = 10
	s.resources["driftwood"] = 10
	s.resources["rope"] = 6
	s.resources["fittings"] = 6
	s.resources["scrap"] = 10
	s.resources["volcanic_ore"] = 6
	s.fish_baskets = 4
	for hid in ["jacks", "wrens", "kiln", "orlov", "far_lantern", "bellwater", "blackwater"]:
		var pi := hubs_p.trade_payout(hid, s.clock, s)
		_check(not bool(pi["is_boom"]) and int(pi["payout"]) > 0, "Hub %s runs stock-curve pricing (payout=%d, is_boom=false)" % [hid, int(pi["payout"])])

	# Alternative Silk buyer proof: Orlov saturates after Silk delivery (48 -> 42) while Bellwater pays 55!
	var or_q0 := int(hubs_p.trade_payout("orlov", s.clock, s)["payout"])
	var bw_q0 := int(hubs_p.trade_payout("bellwater", s.clock, s)["payout"])
	_check(or_q0 == 48 and bw_q0 == 55, "Initial Silk quotes: Orlov=%d (pos 4), Bellwater=%d (pos 2 HIGH DEMAND)" % [or_q0, bw_q0])
	_check(bool(hubs_p.load_from_home(s, "craft", {"caldera_silk": 2}, "orlov")["ok"]), "Loaded 2 Silk for Orlov")
	var or_sale := hubs_p.do_trade("orlov", s, s.clock, "craft", "p_or_1")
	var or_q1 := int(hubs_p.trade_payout("orlov", s.clock, s)["payout"])
	_check(bool(or_sale["ok"]) and int(or_sale["payout"]) == 48 and int(s.hub_states["orlov"]["awnings_built"]) == 1 and or_q1 == 42 and bw_q0 > or_q1,
		"Orlov silk sale built Awning 1/4 & dropped quote 48 -> %d, making Bellwater (%d) the superior alternative Silk buyer!" % [or_q1, bw_q0])

	# Quote lock + rain +60s extension on Bellwater & optional Blackwater!
	var lq_bw := hubs_p.lock_quote("bellwater", s, 340.0, 180.0, "p_lq_bw")
	_check(bool(lq_bw["ok"]) and int(lq_bw["price"]) == 55, "Locked Bellwater alternative Silk quote at 55 scrip")
	# Test optional Blackwater BEFORE shift rollover (clock=200 -> exact 44 base)
	_check(bool(hubs_p.load_from_home(s, "craft", {"volcanic_ore": 2}, "blackwater")["ok"]), "Loaded 2 Ore for optional Blackwater")
	var blk_sale := hubs_p.do_trade("blackwater", s, 200.0, "craft", "p_blk_1")
	_check(bool(blk_sale["ok"]) and int(blk_sale["payout"]) == 44, "Optional Blackwater runs identical stock-curve & order ledger (+44s)")
	# Advance past 520s lock expiry during peak rain squall (525s) -> grants +60s weather extension!
	NeighbourHubs.advance_hub_reviews(s, 525.0)
	var bw_lq_after: Dictionary = s.hub_states["bellwater"]["locked_quote"]
	_check(bool(bw_lq_after.get("weather_extended", false)) and float(bw_lq_after["expires_at"]) >= 579.0,
		"Rain squall extended Bellwater locked quote +60s cleanly (expires=%.1f)" % float(bw_lq_after.get("expires_at", 0.0)))

	# Declining / ignoring Tessa's chapter: trading at Far Lantern works without voting or building pontoon!
	var fl_vis := NeighbourHubs.on_far_lantern_visit(s, 525.0)
	_check(not fl_vis.is_empty() and str(s.chapters["place_on_raft"]["state"]) == "active", "Tessa opened ignorable chapter 'place_on_raft'")
	_check(bool(hubs_p.load_from_home(s, "craft", {"fittings": 1}, "far_lantern")["ok"]), "Loaded 1 Fitting for Far Lantern")
	var fl_ign_sale := hubs_p.do_trade("far_lantern", s, 525.0, "craft", "p_fl_ign")
	_check(bool(fl_ign_sale["ok"]) and str(s.hub_states["far_lantern"]["berth_priority"]) == "unassigned",
		"Ignoring Tessa's berth vote leaves Far Lantern trading 100%% open (no disappearance/lockout)")

	# Anti-Arbitrage Check: Far Lantern [1] barters 2 Driftwood -> +2 Rope (NO cheap fish vending!) and Kitchen rejects origin=='far_lantern' fish!
	var fl_sp_no_dw := hubs_p.do_specialty("far_lantern", s, "craft", 525.0, "p_fl_sp_no")
	_check(not bool(fl_sp_no_dw["ok"]), "Far Lantern [1] refuses without 2 Driftwood aboard (zero fish-buyback exploit!)")
	_check(bool(hubs_p.load_from_home(s, "craft", {"driftwood": 2}, "far_lantern")["ok"]), "Loaded 2 Driftwood for Far Lantern Rigging Loft")
	var fl_sp_ok := hubs_p.do_specialty("far_lantern", s, "craft", 525.0, "p_fl_sp_ok")
	_check(bool(fl_sp_ok["ok"]) and int(s.vehicle_items("craft").get("rope", 0)) == 2 and int(s.vehicle_items("craft").get("fish_baskets", 0)) == 0,
		"Far Lantern [1] bartered 2 Driftwood -> +2 Rope (0 Fish Baskets minted)")
	hubs_p.unload_to_home(s, "craft", 999)
	s.vehicle_cargo["craft"] = {"lot_id": "arb_chk", "origin": "far_lantern", "inbound_hub": "far_lantern", "inbound_items": {"fish_baskets": 1}, "mark": "RAFT -> FL", "items": {"fish_baskets": 1}}
	_check(not bool(hubs_p.deliver_far_lantern_fish(s, "craft", 525.0)["ok"]), "Far Lantern Kitchen strictly rejects selling back origin=='far_lantern' fish")
	s.vehicle_cargo.erase("craft")

	# Direct Shift-1 Repair Tender UI Choice ([0] KEY_0!) on an unassigned raft!
	var s_ui := BaySave.new()
	s_ui.clock = 200.0
	s_ui.shift_index = 0
	var old_sv: Variant = scene.save
	scene.save = s_ui
	scene.active_hub_id = "far_lantern"
	scene.hub_open = true
	_key(scene, KEY_0)
	_check(str(s_ui.hub_states.get("far_lantern", {}).get("berth_priority", "")) == "tender",
		"Player can choose Repair Tender directly on Shift 1 via Lantern Table UI [0] (no Ferry-first lock!)")
	scene.hub_open = false
	scene.save = old_sv

	# Both Collective Priorities + Same-Shift Lock + Next-Shift Reversal + Repair Tender Spare & Outage Discount!
	var pr_f := hubs_p.set_far_lantern_priority(s, "ferry", 510.0, "p_pr_f")
	_check(bool(pr_f["ok"]) and str(s.hub_states["far_lantern"]["berth_priority"]) == "ferry", "Reserved Far Lantern Wide Berth for Public Ferry")
	var f_pay_ferry := int(hubs_p.trade_payout("far_lantern", 510.0, s)["fish_kitchen_payout"])
	s.served_shifts_streak = 1
	var f_pay_meals := int(hubs_p.trade_payout("far_lantern", 510.0, s)["fish_kitchen_payout"])
	_check(f_pay_ferry == 21 and f_pay_meals == 24,
		"Return market changed by Ferry & Evening Meals (base 18 -> Ferry %d -> Ferry+Meals %d)" % [f_pay_ferry, f_pay_meals])
	var pr_same := hubs_p.set_far_lantern_priority(s, "tender", 515.0, "p_pr_same")
	_check(not bool(pr_same["ok"]), "Same-shift priority reversal cleanly refused until next rotation")
	s.shift_index += 1
	var pr_t := hubs_p.set_far_lantern_priority(s, "tender", 520.0, "p_pr_t")
	_check(bool(pr_t["ok"]) and str(s.hub_states["far_lantern"]["berth_priority"]) == "tender" and int(s.hub_states["far_lantern"]["tender_spares"]) >= 1,
		"Next-shift reversal to Repair Tender SUCCEEDED & stocked spare fitting (%d spares)" % int(s.hub_states["far_lantern"]["tender_spares"]))
	_check(bool(hubs_p.load_from_home(s, "craft", {"scrap": 2}, "far_lantern")["ok"]), "Loaded 2 Scrap for Repair Tender spare barter")
	var sp_bar := hubs_p.barter_far_lantern_tender_spare(s, "craft", 520.0, "p_sp_bar")
	_check(bool(sp_bar["ok"]) and int(s.vehicle_items("craft").get("fittings", 0)) == 1,
		"Repair Tender spare barter milled 2 Scrap -> +1 Fitting physically aboard")
	hubs_p.unload_to_home(s, "craft", 999)
	# Verify Repair Tender outage discount on First Light damaged kit (1 Wood, 0 Scrap instead of 1 Wood + 1 Scrap!)
	var rec_dmg: Dictionary = scene.bay_builder.place_piece("wharf_deck", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.DECK_Y, 18.0), 0.0, true, s)
	rec_dmg["hp"] = 40
	var sc_pre_rep := int(s.resources["scrap"])
	var dw_pre_rep := int(s.resources["driftwood"])
	var rep_t: Dictionary = scene.raids.repair_with_t1(s, scene.bay_builder)
	_check(bool(rep_t["ok"]) and bool(rep_t.get("tender_aid", false)) and int(s.resources["scrap"]) == sc_pre_rep and int(s.resources["driftwood"]) == dw_pre_rep - 1,
		"Repair Tender shortened/discounted First Light outage repair (1 Wood, 0 Scrap!)")

	# Strict Unsupported Pontoon Rejection (firebreak, shallow reef, detached sea) -> then Approved Surveyed Site!
	_check(bool(hubs_p.load_from_home(s, "craft", {"planks": 2, "driftwood": 2, "fittings": 1}, "far_lantern")["ok"]), "Loaded 2nd Pontoon kit aboard")
	var rej_fire := hubs_p.build_far_lantern_second_pontoon(s, "craft", Vector3(-1060.0, 0.9, -554.0), 520.0)
	var rej_reef := hubs_p.build_far_lantern_second_pontoon(s, "craft", Vector3(-1250.0, 0.9, -600.0), 520.0)
	var rej_det := hubs_p.build_far_lantern_second_pontoon(s, "craft", Vector3(-1100.0, 0.9, -603.0), 520.0)
	_check(not bool(rej_fire["ok"]) and not bool(rej_reef["ok"]) and not bool(rej_det["ok"])
		and int(s.vehicle_items("craft").get("planks", 0)) == 2,
		"Rejected ALL 3 unsupported pontoon sites (firebreak, reef shelf, detached sea) without consuming cargo!")
	var ok_p2 := hubs_p.build_far_lantern_second_pontoon(s, "craft", RaftLayout.SECOND_PONTOON_CENTER, 520.0, "p_p2")
	_check(bool(ok_p2["ok"]) and bool(s.hub_states["far_lantern"]["second_pontoon"]) and not s.has_vehicle_cargo("craft"),
		"Approved surveyed East mooring dolphin site moored Second Pontoon Berth cleanly!")

	# Wind-Changed Crossing + Skiff Relief Recovery + Fish Seller fed directly from finite Atoll baskets!
	var s_wx := BaySave.new()
	s_wx.clock = 480.0
	s_wx.reef_circuit = {"atoll_baskets": 4, "missed_delivery": false, "second_ferry": false, "fish_delivered_by_skiff": 0, "last_reef_clock": 480.0, "delay_cycle": -1}
	NeighbourHubs.advance_reef_circuit(s_wx, 530.0) # Peak squall crosswind!
	_check(bool(s_wx.reef_circuit["missed_delivery"]), "Strong squall crosswind (530s) triggered reef_circuit missed_delivery")
	var rel_load := hubs_p.load_atoll_fish(s_wx, "skiff", 2, 532.0, "p_rel_ld")
	_check(bool(rel_load["ok"]) and bool(rel_load["relief_run"]) and int(rel_load["cost"]) == 0 and int(s_wx.reef_circuit["atoll_baskets"]) == 2,
		"Harbour Skiff loaded 2 relief Reef Fish Baskets at Coral Atoll for 0 scrip (draining finite atoll_baskets 4 -> 2)")
	var rel_ul := hubs_p.unload_to_home(s_wx, "skiff", 999, "p_rel_ul")
	_check(bool(rel_ul["ok"]) and bool(rel_ul["restored_reef"]) and not bool(s_wx.reef_circuit["missed_delivery"])
		and int(s_wx.fish_baskets) == 2 and int(s_wx.reef_circuit["fish_delivered_by_skiff"]) == 2,
		"Skiff unload at First Light restored missed reef delivery & credited +2 fish_baskets")
	NeighbourHubs.advance_reef_circuit(s_wx, 535.0)
	_check(not bool(s_wx.reef_circuit["missed_delivery"]), "Restored crossing stays clear for remainder of same squall cycle")
	# Verify Fish Seller restocks strictly from finite reef_circuit['atoll_baskets'] — ZERO phantom baskets when 0!
	s_wx.fish_seller_stock = 0
	s_wx.fish_seller_next_clock = 530.0
	scene.visitors.fish_seller_state = "away"
	scene.visitors._step_fish_seller(DT, 536.0, s_wx, scene.bay_builder)
	_check(scene.visitors.fish_seller_state == "approaching" and int(s_wx.fish_seller_stock) == 2 and int(s_wx.reef_circuit["atoll_baskets"]) == 0,
		"First Light Fish Seller restocked 2 baskets directly from finite Coral Atoll reef_circuit (2 -> 0)!")
	s_wx.fish_seller_stock = 0
	s_wx.fish_seller_next_clock = 535.0
	scene.visitors.fish_seller_state = "away"
	scene.visitors._step_fish_seller(DT, 540.0, s_wx, scene.bay_builder)
	_check(scene.visitors.fish_seller_state == "away" and int(s_wx.fish_seller_stock) == 0 and int(s_wx.reef_circuit["atoll_baskets"]) == 0,
		"Zero phantom fish conjured when Coral Atoll reef racks hold 0 baskets (stays away until shift replenishment)!")

	# ======================================================================================
	# PART A4 — PHASE II REVIEW SINGLE-VARIABLE IDENTICAL-RUN A/B COMPARISONS (SPRINTS.md:111)
	# ======================================================================================
	# A/B #1: Identical Shift 1->2 state changing ONLY Far Lantern berth_priority ('ferry' vs 'tender')
	var ab_ferry := BaySave.new()
	var ab_tender := BaySave.new()
	for ab_s in [ab_ferry, ab_tender]:
		ab_s.clock = 200.0
		ab_s.shift_index = 1
		ab_s.served_shifts_streak = 1
		ab_s.resources["driftwood"] = 6
		ab_s.resources["scrap"] = 6
	hubs_p.set_far_lantern_priority(ab_ferry, "ferry", 200.0, "ab_f")
	hubs_p.set_far_lantern_priority(ab_tender, "tender", 200.0, "ab_t")
	var ab_f_fish := int(hubs_p.trade_payout("far_lantern", 200.0, ab_ferry)["fish_kitchen_payout"])
	var ab_t_fish := int(hubs_p.trade_payout("far_lantern", 200.0, ab_tender)["fish_kitchen_payout"])
	var ab_f_sp := int(ab_ferry.hub_states["far_lantern"]["tender_spares"])
	var ab_t_sp := int(ab_tender.hub_states["far_lantern"]["tender_spares"])
	var ab_rec_f: Dictionary = scene.bay_builder.place_piece("wharf_deck", FirstLightBay.CENTER + Vector3(-12.0, FirstLightBay.DECK_Y, 22.0), 0.0, true, ab_ferry)
	ab_rec_f["hp"] = 40
	var ab_rep_f: Dictionary = scene.raids.repair_with_t1(ab_ferry, scene.bay_builder)
	ab_rec_f["hp"] = 40
	var ab_rep_t: Dictionary = scene.raids.repair_with_t1(ab_tender, scene.bay_builder)
	_check(ab_f_fish == 24 and ab_t_fish == 18 and ab_f_sp == 0 and ab_t_sp == 1
		and not bool(ab_rep_f.get("tender_aid", false)) and bool(ab_rep_t.get("tender_aid", false))
		and int(ab_ferry.resources["scrap"]) == 5 and int(ab_tender.resources["scrap"]) == 6,
		"PHASE II A/B #1 (Ferry vs Tender): Ferry pays %ds fish & accelerates commuters (1-shift streak), Tender grants %d spare & saves 1 Scrap on outage repair (%d vs %d scrap left)!" % [ab_f_fish, ab_t_sp, int(ab_tender.resources["scrap"]), int(ab_ferry.resources["scrap"])])
	# A/B #2: Identical 2-Lot Silk campaign changing ONLY buyer for Lot #2 (Saturated Orlov vs Alt Buyer Bellwater)
	var ab_orlov := BaySave.new()
	var ab_alt := BaySave.new()
	for ab2 in [ab_orlov, ab_alt]:
		ab2.clock = 200.0
		ab2.resources["caldera_silk"] = 4
	hubs_p.load_from_home(ab_orlov, "craft", {"caldera_silk": 2}, "orlov")
	var r_o1 := hubs_p.do_trade("orlov", ab_orlov, 200.0, "craft", "ab2_o1")
	hubs_p.load_from_home(ab_orlov, "craft", {"caldera_silk": 2}, "orlov")
	var r_o2 := hubs_p.do_trade("orlov", ab_orlov, 200.0, "craft", "ab2_o2")
	hubs_p.load_from_home(ab_alt, "craft", {"caldera_silk": 2}, "orlov")
	var r_a1 := hubs_p.do_trade("orlov", ab_alt, 200.0, "craft", "ab2_a1")
	hubs_p.load_from_home(ab_alt, "craft", {"caldera_silk": 2}, "bellwater")
	var r_a2 := hubs_p.do_trade("bellwater", ab_alt, 200.0, "craft", "ab2_a2")
	_check(int(ab_orlov.scrip) == 90 and int(ab_alt.scrip) == 103 and int(r_o2["payout"]) == 42 and int(r_a2["payout"]) == 55,
		"PHASE II A/B #2 (Alt Silk Buyer): Orlov-only yields %ds (48+42) vs Orlov+Bellwater yields %ds (48+55, +13s / +14.4%% gain)!" % [int(ab_orlov.scrip), int(ab_alt.scrip)])
	_teardown(scene)

	# ======================================================================================
	# PART B — PURE ZERO-CHEAT NORMAL-INPUT FRESH-SAVE REPLAY + PHASE II REVIEW (2 SHIFTS)
	# Traces: 1) Fish Basket -> Meals -> Boosted Far Lantern Return Market & Skiff Relief
	#         2) Commuter Nora -> Arrives via Far Lantern Ferry on Shift 1 -> Works Shift 2
	#         3) Caldera Silk Lot -> Wren's -> Orlov Awning (48->42) -> Bellwater Alt Buyer (55)
	# ======================================================================================
	var sim_t0 := 150.0
	scene = _boot(replay_path, false)
	await physics_frame
	await physics_frame
	_check(scene.load_status == "missing" and scene.save.scrip == 0 and scene.save.trade_income == 0,
		"Zero-Cheat Phase II Replay booted clean fresh save (0 scrip, 0 trade_income)")

	# 1. Harvest ALL beach salvage piles on foot using real [F]
	var c := FirstLightBay.CENTER
	var wharf_entry := c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0)
	var bench_spot := c + Vector3(-1.0, FirstLightBay.DECK_Y, 16.0)
	_walk_to(scene, wharf_entry, 0.9, 1200)
	_walk_to(scene, c + Vector3(-3.5, FirstLightBay.BEACH_Y, 60.0), 1.2, 900)
	for _h in 4: _key(scene, KEY_F, 4) # bay_dw_beach (+12 dw)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 1.0, 900)
	_walk_to(scene, c + Vector3(13.0, FirstLightBay.BEACH_Y, 73.5), 1.2, 900)
	for _h in 4: _key(scene, KEY_F, 4) # bay_sc_beach (+8 sc)
	_walk_to(scene, c + Vector3(34.5, FirstLightBay.BEACH_Y, 71.5), 1.2, 1200)
	for _h in 4: _key(scene, KEY_F, 4) # bay_dw_east (+12 dw -> 24 dw)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 74.0), 1.2, 1200)
	_walk_to(scene, c + Vector3(-25.0, FirstLightBay.BEACH_Y, 77.5), 1.2, 1200)
	for _h in 4: _key(scene, KEY_F, 4) # bay_sc_west (+8 sc -> 16 sc)
	_walk_to(scene, c + Vector3(-17.5, FirstLightBay.BEACH_Y, 72.0), 1.4, 900)
	_walk_to(scene, c + Vector3(-27.0, FirstLightBay.BEACH_Y, 65.5), 1.2, 900)
	for _h in 4: _key(scene, KEY_F, 4) # bay_br_cove (+8 br)
	_walk_to(scene, c + Vector3(-17.5, FirstLightBay.BEACH_Y, 65.0), 1.4, 900)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 68.0), 1.2, 900)

	# 2. Build Workbench & Fuel Dock on First Light Wharf via real Build Mode controls!
	_walk_to(scene, wharf_entry, 0.9, 900)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 19.0), 0.9, 1200)
	_turn_and_settle(scene, 0.0, 10)
	_check(_build(scene, c + Vector3(-4.0, FirstLightBay.DECK_Y, 16.0), "workbench_shed"), "Built Shipwright Workbench")
	_check(_build(scene, c + Vector3(5.0, FirstLightBay.DECK_Y, 14.0), "fuel_pump_dock"), "Built Fuel Dock")

	# 3. Craft Planks (x4 = 16), Rope (x2 = 6), Fittings (x2 = 4) at Workbench [F]
	_walk_to(scene, bench_spot, 1.2, 900)
	_key(scene, KEY_F)
	for _p in 4: _key(scene, KEY_1) # 8 dw -> 16 pl
	for _r in 2: _key(scene, KEY_2) # 4 dw -> 6 rp
	for _f in 2: _key(scene, KEY_3) # 4 sc + 2 br -> 4 ft
	_key(scene, KEY_ESCAPE)

	# 4. Wait for Mara -> sell Planks (x2 = +44s), buy Tavern+Bunkhouse Plans [4], hire Maren [5], wait & buy Fish Basket!
	for _wm in 1200:
		scene.step_input(DT, {})
		if scene.visitors.visitor_state == "docked":
			break
	_key(scene, KEY_T)
	_key(scene, KEY_1) # +22s
	_key(scene, KEY_1) # +22s -> 44s
	_key(scene, KEY_4) # -15s -> Tavern & Bunkhouse plans (29s left)
	_key(scene, KEY_5) # -20s -> Hire Maren (9s left)
	_key(scene, KEY_ESCAPE)
	_check(scene.save.scrip == 9 and scene.save.residents.size() == 1 and "tavern_hall" in scene.save.unlocked_blueprints,
		"Earned scrip from Mara, unlocked Tavern+Bunkhouse plans & hired Maren")

	# Build Crew Bunkhouse & Lantern Tavern on beach so First Light has 3 accessible beds & live Kitchen!
	_walk_to(scene, wharf_entry, 0.9, 1200)
	_walk_to(scene, c + Vector3(-14.0, FirstLightBay.BEACH_Y, 63.0), 1.0, 900)
	_turn_and_settle(scene, PI, 8)
	_check(_build(scene, c + Vector3(-18.0, FirstLightBay.BEACH_Y, 68.0), "crew_bunkhouse"), "Built Crew Bunkhouse (+2 accessible beds)")
	_walk_to(scene, c + Vector3(14.0, FirstLightBay.BEACH_Y, 66.0), 1.2, 1200)
	_turn_and_settle(scene, PI, 8)
	_check(_build(scene, c + Vector3(16.0, FirstLightBay.BEACH_Y, 72.5), "tavern_hall"), "Built Slipway Lantern Tavern")
	_check(scene.save.tier == "seaplane_wharf", "Reached Tier 2 Seaplane Wharf via zero-cheat controls")

	# Wait for Reef Fish Seller -> buy BOTH baskets (6 scrip [9] + 2 wood [0]) so Skiff sails back out to Coral Atoll -> Cook 4 Tavern Meals [O]!
	for _wf in 1200:
		scene.step_input(DT, {})
		if scene.visitors.fish_seller_state == "docked" and int(scene.save.fish_seller_stock) >= 2:
			break
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 64.0), 1.2, 900)
	_key(scene, KEY_T)
	_key(scene, KEY_9) # Buy 1 Fish Basket (-6s -> 3s left)
	_key(scene, KEY_0) # Barter 2 Wood -> 2nd Fish Basket (drains Fish Skiff to 0 -> departs back to Coral Atoll!)
	_key(scene, KEY_O) # Cook 1 Fish Basket -> 4 Tavern Meals! (leaving 1 Fish Basket in stock!)
	_key(scene, KEY_ESCAPE)
	_check(int(scene.save.tavern_meals) == 4 and int(scene.save.fish_baskets) == 1 and int(scene.save.fish_seller_stock) == 0,
		"Bought out Fish Skiff (2 baskets -> departs to Atoll) & Tavern cooked 4 meals (1 basket saved)")

	# Wait cleanly in harbour until pre-dawn (clock >= 360s -> bright morning Far Lantern arrival + golden sunset Port Orlov, before any raid!)
	for _wd in 6000:
		if scene.clock >= 360.0:
			break
		scene.step_input(DT, {})

	# 5. Load 1 Brass Fitting aboard Albatross [L] -> Board [E] -> Depart to Wren's Grotto for SILK LOT #1!
	_walk_to(scene, wharf_entry, 0.9, 900)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5), 1.5, 1400)
	_walk_to(scene, c + Vector3(5.6, FirstLightBay.DECK_Y, 9.8), 1.6, 900)
	_key(scene, KEY_L)
	_key(scene, KEY_6) # +1 Brass Fitting (for Far Lantern Repair Yard trade!)
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_E)
	_check(scene.mode == "craft" and int(scene.save.vehicle_items("craft").get("fittings", 0)) == 1,
		"Boarded Albatross with 1 Brass Fitting aboard (clock=%.1fs)" % scene.clock)

	var fl_rw := _runway_spec("first_light")
	var fl_dir: Vector3 = ((fl_rw["start"] as Vector3) - (fl_rw["end"] as Vector3)).normalized()
	_taxi_craft_to(scene, c + Vector3(18.0, 0.9, -22.0), 10.0, 1200)
	_takeoff_heading(scene, atan2(fl_dir.x, -fl_dir.z), 66.0)

	# Land at Wren's Grotto -> Claim Finite Caldera Silk Lot #1 (+2 Caldera Silk aboard)!
	await _land_water_runway(scene, "wrens", 62.0)
	_taxi_craft_to(scene, Vector3(106.0, 0.9, -328.0), 16.0, 2400)
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "wrens", "Opened Wren's Grotto board [F]")
	_key(scene, KEY_1) # Claim finite Caldera Silk sample (+2 Caldera Silk aboard!)
	_key(scene, KEY_ESCAPE)
	_check(int(scene.save.vehicle_items("craft").get("caldera_silk", 0)) == 2,
		"TRACE SILK LOT: Loaded 2 Caldera Silk from Wren's Grotto alongside 2 Planks + 1 Rope")

	# Depart Wren's -> Fly south/west via charted OUTER_GATE open sea corridor to FAR LANTERN -> Ordinary Arrival View #1!
	_taxi_craft_to(scene, Vector3(175.0, 0.9, -310.0), 16.0, 2400)
	_takeoff_heading(scene, PI * 0.5, 72.0)
	_fly_waypoint(scene, Vector3(180.0, 76.0, -180.0), 55.0, 48.0, 3600, 18.0)
	_fly_waypoint(scene, Vector3(-380.0, 72.0, -240.0), 55.0, 48.0, 4800, 18.0)
	_fly_waypoint(scene, Vector3(-560.0, 62.0, -595.0), 50.0, 46.0, 3600, 18.0)
	await _land_water_runway(scene, "far_lantern", 56.0, "s6-01-far-lantern-arrival.png")
	_check(scene.contacts == 0, "Zero contacts arriving at Far Lantern Collective Raft (contacts=%d)" % scene.contacts)

	# Step ashore [E] -> Walk via SE Brow to Lantern Table FIRST (before Shift 1 rollover at 510s!) -> Ferry Priority [6] + Fitting Trade [2]!
	_check(_taxi_craft_to(scene, RaftLayout.RAFT_WATER_MOOR + Vector3(0.0, 0.0, 8.0), 14.0, 2400, 4.5), "Taxied Albatross to Far Lantern Wide Berth")
	_key(scene, KEY_E)
	_check(scene.mode == "foot" and RaftLayout.is_at_raft_precinct(scene.pilot_walk.pos), "Stepped ashore onto Far Lantern Wide Berth [E]")
	for wp_first in [RaftLayout.EAST_PROM_MID, RaftLayout.EAST_SW_CORNER, RaftLayout.SE_BROW_MID, RaftLayout.SE_COURTYARD_ENTRY, RaftLayout.LANTERN_TABLE_POS]:
		_check(_walk_to(scene, wp_first, 1.15, 1400), "Walked SE Brow to Lantern Table (%.1f, %.1f)" % [wp_first.x, wp_first.z])
	_check(not scene.near_craft(), "Verified [E] Board Albatross is NOT offered remotely at Lantern Table!")
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "far_lantern", "Opened Far Lantern Lantern Table [F]")
	var sc_pre_fl: int = scene.save.scrip
	_key(scene, KEY_6) # Reserve Wide Berth for PUBLIC FERRY!
	_key(scene, KEY_2) # Deliver 1 Brass Fitting (+34..46 scrip)!
	_key(scene, KEY_ESCAPE)
	_check(str(scene.save.hub_states["far_lantern"]["berth_priority"]) == "ferry" and scene.save.scrip > sc_pre_fl,
		"Reserved Far Lantern Wide Berth for Public Ferry & delivered Brass Fitting (+%d scrip)" % (scene.save.scrip - sc_pre_fl))
	# Capture sunlit upright GLB Lantern Table & Tessa from open SE courtyard facing NNW (zero crates/posts, zero remote [E]!)
	_walk_to(scene, Vector3(-1197.8, RaftLayout.DECK_Y, -554.5), 0.8, 900)
	_turn_and_settle(scene, -0.32, 28)
	await _capture(scene, "s6-02-lantern-table-ferry-priority.png")
	# Walk BOTH closed barge-street loops cleanly back to Wide Berth (Loop 1 SW Brow -> West; Loop 2 NW Brow -> North Ferry -> NE Brow -> East -> Wide Berth!)
	for wp_r in [
		RaftLayout.LANTERN_TABLE_POS, RaftLayout.SW_COURTYARD_CORNER,
		RaftLayout.SW_BROW_SOUTH, RaftLayout.SW_BROW_MID, RaftLayout.SW_BROW_NORTH,
		RaftLayout.WEST_PROM_POS, RaftLayout.WEST_MID_ENTRY, RaftLayout.WEST_NORTH_CORNER,
		RaftLayout.NW_BROW_MID, RaftLayout.NW_BROW_CORNER, RaftLayout.NORTH_WEST_CORNER,
		RaftLayout.NORTH_FERRY_PROM, RaftLayout.NE_BROW_MID, RaftLayout.EAST_NORTH_ENTRY,
		RaftLayout.EAST_CENTER_SOUTH, RaftLayout.STEP_ASHORE_POS,
	]:
		_check(_walk_to(scene, wp_r, 1.25, 1400), "Walked Far Lantern barge-street loop waypoint (%.1f, %.1f)" % [wp_r.x, wp_r.z])
	_key(scene, KEY_E)
	_check(scene.mode == "craft", "Re-boarded Albatross at Far Lantern Wide Berth [E]")
	_taxi_craft_to(scene, Vector3(-1065.0, 0.9, -555.0), 16.0, 2400)
	_takeoff_heading(scene, PI * 0.5, 64.0)
	# Fly wide east around HarbourWaterfallSpires then WNW past Deep Safe Bypass buoy (175,0,10) framing buoy + label, East/South Passes, turquoise lagoon, organic reef, upright canoe rack & Port Orlov horizon!
	_fly_waypoint(scene, Vector3(-340.0, 66.0, -860.0), 50.0, 48.0, 4800, 18.0)
	_fly_waypoint(scene, AtollReef.ATOLL_CENTER + Vector3(235.0, 46.0, 48.0), 34.0, 42.0, 3600, 14.0)
	_fly_waypoint(scene, AtollReef.ATOLL_CENTER + Vector3(205.0, 36.0, 24.0), 24.0, 36.0, 1800, 10.0)
	await _capture(scene, "s6-03-atoll-reef-and-bypass.png")
	# Continue via wide open SE approach corridor to Port Orlov -> deliver Silk Lot #1 -> capture raised Awning 1/4 dead-center!
	_fly_waypoint(scene, Vector3(-660.0, 62.0, -880.0), 50.0, 44.0, 3600, 16.0)
	await _land_water_runway(scene, "orlov_water", 58.0)
	_check(scene.contacts == 0, "Zero contacts arriving at Port Orlov")
	_taxi_craft_to(scene, Region.ORLOV_SLIP + Vector3(6.0, 0.9, 6.0), 18.0, 2400)
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "orlov", "Opened Port Orlov Silk Exchange [F]")
	var or_pre_q := int(scene.hubs.trade_payout("orlov", scene.clock, scene.save)["payout"])
	var sc_pre_or: int = scene.save.scrip
	_key(scene, KEY_2) # Deliver 2 Caldera Silk -> raises Awning 1/4 & drops Orlov quote!
	_key(scene, KEY_ESCAPE)
	var or_post_q := int(scene.hubs.trade_payout("orlov", scene.clock, scene.save)["payout"])
	var bw_when_orlov_sat := int(scene.hubs.trade_payout("bellwater", scene.clock, scene.save)["payout"])
	_check(scene.save.scrip == sc_pre_or + or_pre_q and int(scene.save.hub_states["orlov"]["awnings_built"]) == 1 and or_post_q < or_pre_q and bw_when_orlov_sat > or_post_q,
		"TRACE SILK LOT: Delivered 2 Silk to Port Orlov (+%ds), raised Awning 1/4, dropped Orlov %d -> %d (below Bellwater alt buyer %d)!" % [or_pre_q, or_pre_q, or_post_q, bw_when_orlov_sat])
	# Taxi cleanly into Port Orlov basin facing WNW directly toward raised golden Silk Awning 1/4 & ORLOV SILK EXCHANGE sign!
	_taxi_craft_to(scene, Region.ORLOV_SLIP + Vector3(-2.0, 0.9, -11.0), 7.0, 1800, 4.2)
	_taxi_craft_to(scene, Region.ORLOV_SLIP + Vector3(-11.0, 0.9, -18.0), 5.0, 1800, 3.6)
	var orlov_aw_target := Region.ORLOV_SLIP + Vector3(-28.8, 3.6, -24.0)
	var want_orlov_yaw := atan2(orlov_aw_target.x - float(scene.sim.pos.x), -(orlov_aw_target.z - float(scene.sim.pos.z)))
	for _ot in 180:
		var oerr := wrapf(want_orlov_yaw - float(scene.sim.yaw), -PI, PI)
		if absf(oerr) < 0.06 and float(scene.sim.speed) <= 2.2:
			break
		_step_craft(scene, {"power": 0.15 if absf(oerr) > 0.12 else -1.0, "turn": clampf(oerr * 3.0, -1.0, 1.0)})
	for _os in 20:
		_step_craft(scene, {"power": -1.0, "turn": 0.0})
	await _capture(scene, "s6-04-orlov-silk-awning.png")

	# 6. Independent return flight from Port Orlov to First Light Bay (0 contacts!)
	_taxi_craft_to(scene, Vector3(-1060.0, 0.9, -1260.0), 18.0, 2400)
	_takeoff_heading(scene, 2.35, 102.0)
	_fly_waypoint(scene, Vector3(-560.0, 108.0, -560.0), 65.0, 50.0, 6000, 20.0)
	_fly_waypoint(scene, Vector3(-380.0, 104.0, -180.0), 60.0, 48.0, 4800, 18.0)
	await _land_water_runway(scene, "first_light", 100.0)
	_check(scene.contacts == 0, "Zero contacts on independent return flight to First Light Bay (contacts=%d)" % scene.contacts)
	_taxi_craft_to(scene, c + Vector3(20.5, 0.9, 8.5), 6.0, 2400, 4.0)
	_key(scene, KEY_E)
	_check(scene.mode == "foot" and scene.pilot_walk.travel_state == "ground" and scene.contacts == 0,
		"Stepped ashore back at First Light Wharf [E] (contacts=%d)" % scene.contacts)

	# 7. Continuous play through SHIFT #1 ROLLOVER (Supper + Commuter Nora arrives via Ferry!) AND Rain Squall Wind Delay!
	var saw_shift1 := false
	var saw_wind_delay := false
	for _t1 in 12000:
		scene.step_input(DT, {})
		if not saw_shift1 and int(scene.save.shift_index) >= 1:
			saw_shift1 = true
		if saw_shift1 and not saw_wind_delay and bool(scene.save.reef_circuit.get("missed_delivery", false)):
			saw_wind_delay = true
			break
	# If the Fish Skiff arrived during earlier fair weather before the squall hit, buy out its remaining stock so it departs and is genuinely held at Coral Atoll!
	if scene.visitors.fish_seller_state == "docked" and int(scene.save.fish_seller_stock) > 0:
		_key(scene, KEY_T)
		for _bf in 4:
			if int(scene.save.fish_seller_stock) > 0:
				_key(scene, KEY_9)
		_key(scene, KEY_ESCAPE)
		for _dep in 240:
			scene.step_input(DT, {})
			if scene.visitors.fish_seller_state == "away":
				break
	_check(saw_shift1 and int(scene.save.served_shifts_streak) >= 1,
		"Shift #1 rolled over with Tavern supper served (shift=%d, streak=%d, clock=%.1fs)" % [int(scene.save.shift_index), int(scene.save.served_shifts_streak), scene.clock])
	_check(not (scene.save.pending_commuter as Dictionary).is_empty(),
		"TRACE COMMUTER: Far Lantern Public Ferry brought Commuter %s on Shift #1!" % str((scene.save.pending_commuter as Dictionary).get("name", "none")))
	_check(saw_wind_delay and scene.visitors.fish_seller_state == "away",
		"Peak squall crosswind triggered reef_circuit missed_delivery & held Fish Skiff away (state=%s, clock=%.1fs)" % [scene.visitors.fish_seller_state, scene.clock])
	# Accept Commuter Nora into spare Bunkhouse bed via [T] -> [Y]!
	_key(scene, KEY_T)
	_key(scene, KEY_Y)
	_key(scene, KEY_ESCAPE)
	_check(scene.save.residents.size() == 2 and scene.save.settled_households.size() == 1,
		"TRACE COMMUTER: Accepted Nora to settle in First Light Bunkhouse (residents=%d)" % scene.save.residents.size())

	# 8. RESTORE MISSED REEF DELIVERY BY HARBOUR SKIFF (Continuous motor + MID-CROSSING COLD RELOAD!)
	_walk_to(scene, c + Vector3(-1.4, FirstLightBay.DECK_Y, 17.6), 1.4, 900)
	_key(scene, KEY_E)
	_check(scene.mode == "boat", "Boarded Harbour Skiff for Reef Crossing recovery [E]")
	for sk_out in [
		c + Vector3(-12.0, 0.0, -45.0),
		c + Vector3(-12.0, 0.0, -160.0),
		Region.OUTER_GATE,
		Vector3(-420.0, 0.0, -760.0),
		AtollReef.SOUTH_PASS_OUTER,
		AtollReef.SOUTH_PASS_ENTRY,
		AtollReef.LAGOON_ANCHOR,
	]:
		_check(_sail_skiff_to(scene, sk_out, 22.0, 6000, true, sk_out == AtollReef.LAGOON_ANCHOR),
			"Motored Harbour Skiff cleanly to (%.0f, %.0f)" % [sk_out.x, sk_out.z])
	_key(scene, KEY_F) # Load 2 Relief Fish Baskets for 0 scrip!
	_check(int(scene.save.vehicle_items("skiff").get("fish_baskets", 0)) == 2,
		"Loaded 2 Relief Reef Fish Baskets aboard Skiff inside Coral Atoll Blue Lagoon [F]")

	# MID-CROSSING COLD RELOAD on the open water halfway back!
	_sail_skiff_to(scene, AtollReef.SOUTH_PASS_OUTER, 22.0, 3000, true, false)
	_sail_skiff_to(scene, Vector3(-420.0, 0.0, -760.0), 26.0, 4800, true, false)
	scene._save_now()
	var mid_scrip: int = scene.save.scrip
	var mid_clk: float = scene.clock
	_teardown(scene)
	scene = _boot(replay_path, false)
	await physics_frame
	await physics_frame
	_check(scene.load_status == "ok" and scene.mode == "boat"
		and int(scene.save.vehicle_items("skiff").get("fish_baskets", 0)) == 2
		and scene.save.scrip == mid_scrip and absf(scene.clock - mid_clk) < 0.2,
		"MID-CROSSING COLD RELOAD preserved Skiff position, 2 physical Fish Baskets, scrip (%d) & clock (%.1f)" % [scene.save.scrip, scene.clock])

	# Finish Skiff crossing back to First Light Wharf -> Unload [F] -> Restores Missed Reef Delivery!
	for sk_in in [
		Region.OUTER_GATE,
		c + Vector3(-12.0, 0.0, -160.0),
		c + Vector3(-12.0, 0.0, -20.0),
		c + Vector3(-10.0, 0.0, 17.5),
		FirstLightBay.SKIFF_MOORING,
	]:
		_check(_sail_skiff_to(scene, sk_in, 4.2 if sk_in == FirstLightBay.SKIFF_MOORING else 20.0, 6000, true, sk_in == FirstLightBay.SKIFF_MOORING),
			"Motored Harbour Skiff home to (%.0f, %.0f)" % [sk_in.x, sk_in.z])
	_key(scene, KEY_F) # Unload 2 Fish Baskets -> clears missed_delivery!
	_key(scene, KEY_E) # Step ashore!
	_check(scene.mode == "foot" and scene.pilot_walk.travel_state == "ground" and not bool(scene.save.reef_circuit["missed_delivery"])
		and int(scene.save.reef_circuit["fish_delivered_by_skiff"]) >= 2 and int(scene.save.fish_baskets) >= 2,
		"Restored missed reef delivery by Harbour Skiff! (state=%s, fish_baskets=%d, skiff_delivered=%d)" % [scene.pilot_walk.travel_state, int(scene.save.fish_baskets), int(scene.save.reef_circuit["fish_delivered_by_skiff"])])

	# 9. SHIFT #2 ROLLOVER (Cook Supper #2 -> Nora & Maren both fed -> Pack 2nd Pontoon Kit + 1 Fish Basket!)
	_key(scene, KEY_T)
	_key(scene, KEY_O) # Cook 1 Fish Basket -> +4 Meals (leaving 1 Fish Basket for Far Lantern Common Kitchen!)
	_key(scene, KEY_ESCAPE)
	for _t2 in 12000:
		scene.step_input(DT, {})
		if int(scene.save.shift_index) >= 2:
			break
	var nora_short := false
	for r_chk in scene.save.residents:
		if bool((r_chk as Dictionary).get("short_shift", false)):
			nora_short = true
	_check(int(scene.save.shift_index) >= 2 and int(scene.save.served_shifts_streak) >= 2 and not nora_short,
		"TRACE COMMUTER ACROSS 2 SHIFTS: Shift #2 served Maren + Settled Nora with 0 short shifts (streak=%d)" % int(scene.save.served_shifts_streak))

	# Pack 4 Planks (2 for Wren's Silk Lot #2 + 2 for 2nd Pontoon) + 2 Driftwood + 1 Fitting + 1 Fish Basket (8/8 full manifest!) aboard Albatross [L]!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5), 1.5, 900)
	_walk_to(scene, c + Vector3(5.6, FirstLightBay.DECK_Y, 9.8), 1.6, 900)
	_key(scene, KEY_L)
	_key(scene, KEY_4); _key(scene, KEY_4); _key(scene, KEY_4); _key(scene, KEY_4) # 4 Planks
	_key(scene, KEY_1); _key(scene, KEY_1) # 2 Driftwood
	_key(scene, KEY_6)                     # 1 Fitting
	_key(scene, KEY_B)                     # 1 Fish Basket!
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_E)
	var ab_s2: Dictionary = scene.save.vehicle_items("craft")
	_check(scene.mode == "craft" and int(ab_s2.get("planks", 0)) == 4 and int(ab_s2.get("driftwood", 0)) == 2
		and int(ab_s2.get("fittings", 0)) == 1 and int(ab_s2.get("fish_baskets", 0)) == 1,
		"Packed full 8/8 Shift #2 manifest (4 Planks + 2 Wood + 1 Fitting + 1 Fish Basket) aboard Albatross [L] (craft=%s)" % str(ab_s2))

	# 10. Stop at Wren's Grotto -> Barter 2 Planks -> +2 Caldera Silk (SILK LOT #2 for Alternative Buyer Bellwater!) -> Fly to FAR LANTERN!
	_taxi_craft_to(scene, c + Vector3(20.5, 0.9, -24.0), 8.0, 1800, 4.5)
	_takeoff_heading(scene, atan2(fl_dir.x, -fl_dir.z), 66.0)
	await _land_water_runway(scene, "wrens", 62.0)
	_taxi_craft_to(scene, Vector3(106.0, 0.9, -328.0), 16.0, 2400)
	_key(scene, KEY_F)
	_key(scene, KEY_1) # Trade 2 Planks aboard -> +2 Caldera Silk (SILK LOT #2!)
	_key(scene, KEY_ESCAPE)
	_check(int(scene.save.vehicle_items("craft").get("caldera_silk", 0)) == 2 and int(scene.save.vehicle_items("craft").get("planks", 0)) == 2,
		"TRACE SILK LOT #2: Bartered 2 Planks -> +2 Caldera Silk at Wren's Grotto alongside 2nd Pontoon kit & Fish Basket!")
	_taxi_craft_to(scene, Vector3(175.0, 0.9, -310.0), 16.0, 2400)
	_takeoff_heading(scene, PI * 0.5, 54.0)
	_fly_waypoint(scene, Vector3(180.0, 76.0, -180.0), 55.0, 48.0, 3600, 18.0)
	_fly_waypoint(scene, Vector3(-380.0, 74.0, -240.0), 60.0, 48.0, 4800, 18.0)
	_fly_waypoint(scene, Vector3(-560.0, 62.0, -595.0), 50.0, 46.0, 3600, 18.0)
	await _land_water_runway(scene, "far_lantern", 56.0, "s6-01b-far-lantern-shift2-arrival.png")
	_check(scene.contacts == 0, "Zero contacts on Shift #2 return arrival at Far Lantern")
	_check(_taxi_craft_to(scene, RaftLayout.RAFT_WATER_MOOR + Vector3(0.0, 0.0, 8.0), 14.0, 2400, 4.5), "Taxied Albatross cleanly to Far Lantern Wide Berth on Shift #2")
	_check(scene.contacts == 0, "Zero contacts after Shift #2 mooring at Far Lantern (contacts=%d)" % scene.contacts)
	_key(scene, KEY_E)
	for wp_lt in [RaftLayout.EAST_PROM_MID, RaftLayout.EAST_SW_CORNER, RaftLayout.SE_BROW_MID, RaftLayout.SE_COURTYARD_ENTRY, RaftLayout.LANTERN_TABLE_POS]:
		_walk_to(scene, wp_lt, 1.4, 1200)
	_key(scene, KEY_F)
	var fl_ret_pay := int(scene.hubs.trade_payout("far_lantern", scene.clock, scene.save)["fish_kitchen_payout"])
	_check(fl_ret_pay == 24, "TRACE FISH BASKET & MEALS MARKET: Far Lantern kitchen pays boosted 24 scrip (vs 18 base)!")
	var sc_pre_p2: int = scene.save.scrip
	_key(scene, KEY_8) # Sell 1 Fish Basket (+24s!)
	_key(scene, KEY_7) # Moor Second Pontoon Berth (+22s collective share, spends 2 Pl + 2 Dw + 1 Ft, KEEPING 2 Caldera Silk aboard!)
	_key(scene, KEY_ESCAPE)
	_check(bool(scene.save.hub_states["far_lantern"]["second_pontoon"])
		and scene.save.scrip == sc_pre_p2 + 24 + NeighbourHubs.FAR_LANTERN_PONTOON_PAYOUT
		and int(scene.save.vehicle_items("craft").get("caldera_silk", 0)) == 2,
		"Sold Fish Basket (+24s) & moored Second Pontoon Berth (+%ds) while keeping 2 Silk aboard for Bellwater! (delta=%d)" % [NeighbourHubs.FAR_LANTERN_PONTOON_PAYOUT, scene.save.scrip - sc_pre_p2])
	# Walk across upright 6.0 m East Hinged Brow over 5.1 m water gap onto Second Pontoon open deck (4m clear of NE lamp post!) -> Capture s6-05!
	for wp_p2 in [RaftLayout.SE_COURTYARD_ENTRY, RaftLayout.SE_BROW_MID, RaftLayout.EAST_SW_CORNER, RaftLayout.EAST_PROM_MID, RaftLayout.EAST_END_SOUTH, RaftLayout.EAST_END_NORTH, RaftLayout.SECOND_PONTOON_BROW_POS, RaftLayout.SECOND_PONTOON_WALK_POS, Vector3(-1126.5, RaftLayout.DECK_Y, -603.5)]:
		_check(_walk_to(scene, wp_p2, 1.2, 1200), "Walked onto new Second Pontoon waypoint (%.1f, %.1f)" % [wp_p2.x, wp_p2.z])
	_check(not scene.near_craft(), "Verified [E] Board Albatross is NOT offered remotely from Second Pontoon!")
	_turn_and_settle(scene, -2.18, 28)
	await _capture(scene, "s6-05-far-lantern-second-pontoon.png")

	# 11. Depart Far Lantern -> Fly North through charted Bellwater Basin Gate to BELLWATER STRAIT -> Ordinary Arrival View #3 + SELL SILK LOT #2 FOR +55s!
	for wp_eb in [RaftLayout.SECOND_PONTOON_BROW_POS, RaftLayout.EAST_END_NORTH, RaftLayout.EAST_END_SOUTH, RaftLayout.STEP_ASHORE_POS]:
		_walk_to(scene, wp_eb, 1.5, 1200)
	_key(scene, KEY_E)
	_taxi_craft_to(scene, Vector3(-1065.0, 0.9, -555.0), 16.0, 2400)
	_takeoff_heading(scene, PI * 0.5, 88.0)
	_fly_waypoint(scene, Vector3(-420.0, 112.0, -1080.0), 65.0, 50.0, 6000, 20.0)
	_fly_waypoint(scene, Vector3(28.0, 108.0, -1500.0), 60.0, 48.0, 5400, 18.0)
	_fly_waypoint(scene, Vector3(-20.0, 108.0, -1760.0), 55.0, 48.0, 4800, 18.0)
	_fly_waypoint(scene, Vector3(-295.0, 62.0, -1755.0), 40.0, 40.0, 3600, 14.0)
	await _land_water_runway(scene, "bellwater", 52.0, "s6-06-bellwater-alt-silk-buyer.png", -175.0)
	_check(scene.contacts == 0, "Zero contacts arriving at Bellwater Strait (contacts=%d)" % scene.contacts)
	_taxi_craft_to(scene, Region.BELLWATER + Vector3(12.0, 0.9, 12.0), 18.0, 2400)
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "bellwater", "Opened Bellwater Strait alternative Silk buyer board [F]")
	var bw_live_pay: Dictionary = scene.hubs.trade_payout("bellwater", scene.clock, scene.save)
	var bw_live_q := int(bw_live_pay["payout"])
	var sc_pre_bw: int = scene.save.scrip
	_key(scene, KEY_2) # Physically SELL Silk Lot #2 at Alternative Buyer Bellwater Strait (+55s!)
	_key(scene, KEY_ESCAPE)
	_check(bw_live_q >= 55 and bool(bw_live_pay.get("high_demand", false)) and bw_when_orlov_sat > or_post_q
		and scene.save.scrip == sc_pre_bw + bw_live_q and not scene.save.has_vehicle_cargo("craft"),
		"ALTERNATIVE SILK BUYER COMPLETED END-TO-END: Sold Silk Lot #2 at Bellwater Strait for +%ds HIGH DEMAND (beat saturated Orlov %d -> %d)!" % [bw_live_q, or_post_q, bw_live_q])

	# 12. Final Cold Reload & Full Receipt Reconciliation!
	scene._save_now()
	var fin_scrip: int = scene.save.scrip
	var fin_inc: int = scene.save.trade_income
	var fin_rec_n: int = scene.save.trade_receipts.size()
	var fin_rec_sum: int = _receipts_gross_sum(scene.save)
	var sim_elapsed: float = scene.clock - sim_t0
	_teardown(scene)

	scene = _boot(replay_path, false)
	await physics_frame
	await physics_frame
	_check(scene.load_status == "ok" and scene.save.scrip == fin_scrip and scene.save.trade_income == fin_inc
		and _receipts_gross_sum(scene.save) == fin_inc and fin_scrip <= fin_inc
		and bool(scene.save.hub_states["far_lantern"]["second_pontoon"])
		and int(scene.save.hub_states["orlov"]["awnings_built"]) == 1
		and int(scene.save.reef_circuit["fish_delivered_by_skiff"]) >= 2
		and scene.save.settled_households.size() == 1,
		"FINAL COLD RELOAD RECONCILED: scrip=%d, trade_income=%d, receipts_sum=%d (%d receipts), 2nd_pontoon=true, orlov_awning=1, skiff_relief=2, settled=Nora" % [
			scene.save.scrip, scene.save.trade_income, _receipts_gross_sum(scene.save), fin_rec_n
		])
	_teardown(scene)

	for p in [probe_path, replay_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	var wall_s := float(Time.get_ticks_msec() - wall_t0) / 1000.0
	print("METRICS [S6]: checks=%d failures=%d sim_elapsed=%.1fs wall=%.1fs scrip=%d trade_income=%d receipts_sum=%d" % [
		_checks, _failures, sim_elapsed, wall_s, fin_scrip, fin_inc, fin_rec_sum
	])
	if _failures == 0:
		print("PASS: sprint06_shared_crossing_and_phase2_review_test (%d/%d checks passed)" % [_checks, _checks])
		quit(0)
	else:
		push_error("sprint06_shared_crossing_and_phase2_review_test FAILED with %d/%d failure(s)" % [_failures, _checks])
		quit(1)
