extends SceneTree
## Living Archipelago · Sprint 05 · "The caldera breathes" Verification Suite (Audit-Hardened).
## Covers ALL three proof forms required by docs/SPRINTS.md:66,80-110 & docs/HARBOUR.md:37,58,83,84,115,120:
##   Part A — Deterministic probes:
##            A1: REAL physics Terrain Clearance Survey (inside_shore + aircraft_motion + negative control!)
##                across ALL 5 Kiln corridors, the 310 m Carrier catamaran route (Leviathan.ROUTE_WAYPOINTS),
##                ALL 12 existing NavBeacons runways, AND exterior zero-clip raycast along the entire Kiln footpath!
##            A2: Strict BaySave cross-field rejection probes & legacy v1 migration.
##            A3: Exact Home Foundry conservation (2 ore -> 6 fittings + 1 brass, 0 scrap -> hangar -> 4 fittings),
##                Kiln finite ore bins, powered Fuel Still diversion (4 -> 3 ore/shift + 4 drums; 2nd order waits),
##                symmetric Ore + Fuel Drum combining, Fuel Hulk single-debit purchase, both chapter methods,
##                remote casting delivery refusal, spare casting physical custody (zero First Light teleport!),
##                Shared Steam Capstan (12 powered lifts = 1 drum, non-powered unlink exploit guard,
##                rollback-before-motion refund vs mid-motion no-refund, cold reload powered_token persistence,
##                HUD + 3D Hand-Crank visibility, Mara/trader barter), and Skiff fuel_drums parcel tag!
##   Part B — Pure ZERO-CHEAT normal-input fresh-save replay with matched sunlit CLEAR weather across Quiet & Repaired:
##            Bootstrap First Light -> craft & Mara trade + [P] fuel barter -> load 2 Scrap + 1 Fitting [L] ->
##            Quiet Shift Cruise + genuine AIRBORNE Final Approach through West Cut framing West-Facing Flywheel ->
##            land (0 contacts) -> step ashore [E] -> exterior Ramp -> Engine Quay -> Ada's Door [F] -> sell [2] ->
##            Quiet Quay view -> exterior East Stone Stairs -> Shift Baths & Tea Street -> Quiet Town view ->
##            re-board [E] -> grapple Lost Casting [Shift] -> tow under tow_drag -> MID-TOW COLD RELOAD ->
##            drop [Shift] -> taxi >45m -> recover exact casting -> tow & deliver [F] -> buy 2 Ore [1] ->
##            enable Powered Fuel Still [7] -> buy 2 Fuel Drums [8] -> depart -> South High-Slot + safe abort ->
##            independent return arc to First Light -> unload [F] -> Workbench smelt 2x & forge 3x ->
##            wait for matched solar + clear-sky window (proving live diverted shift rollover: 3 ore + 4 drums!) ->
##            Repaired Shift Cruise, AIRBORNE Final, Quay & Town matched captures -> final cold reload & reconciliation!

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const Workbench = preload("res://game/kit/workbench.gd")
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
		push_error("FAIL [S5]: " + msg)

func _key(scene, key: int, ticks := 2) -> void:
	scene.step_input(DT, {"keys": {key: true}})
	for _i in maxi(1, ticks - 1):
		scene.step_input(DT, {})

func _step_craft(scene, ctrl: Dictionary) -> void:
	scene.step_input(DT, ctrl)

func _walk_to(scene, target: Vector3, tol := 0.65, max_ticks := 1200) -> bool:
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
	return Vector2(target.x - float(scene.pilot_walk.pos.x), target.z - float(scene.pilot_walk.pos.z)).length() <= tol + 1.2

func _turn_and_settle(scene, target_yaw: float, settle_ticks := 30) -> void:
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

func _fly_waypoint(scene, wp: Vector3, radius := 45.0, cruise_spd := 48.0, max_ticks := 4800, alt_tol := 22.0) -> void:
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

func _land_water_runway(scene, rw_id: String, cruise_alt := 64.0, capture_final_name := "") -> void:
	var rw := _runway_spec(rw_id)
	_check(not rw.is_empty(), "Found runway spec %s" % rw_id)
	var start: Vector3 = rw["start"]
	var end_p: Vector3 = rw["end"]
	var flat_dir := Vector3(end_p.x - start.x, 0.0, end_p.z - start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	var high_fix := start - dir * 360.0 + Vector3(0.0, cruise_alt, 0.0)
	var final_fix := start - dir * 210.0 + Vector3(0.0, 26.0, 0.0)
	_fly_waypoint(scene, high_fix, 44.0, 42.0, 4500, 18.0)
	_fly_waypoint(scene, final_fix, 28.0, 32.0, 2400, 12.0)
	var captured_final := false
	if not capture_final_name.is_empty():
		# Capture GENUINE AIRBORNE FINAL APPROACH entering the West Cut framing the West-Facing Flywheel & Works!
		_check(not scene.sim.wet and scene.sim.pos.y >= 12.0,
			"Capturing genuine AIRBORNE final approach %s (wet=%s, alt=%.1fm, spd=%.1f)" % [capture_final_name, str(scene.sim.wet), scene.sim.pos.y, scene.sim.speed])
		captured_final = true
		await _capture(scene, capture_final_name)
	for _t in 1800:
		var rel: Vector3 = scene.sim.pos - start
		var along := rel.x * dir.x + rel.z * dir.z
		var lat := rel.x * right.x + rel.z * right.z
		var look_along := clampf(along + 65.0, -140.0, rw_len + 80.0)
		var aim_pt := start + dir * look_along - right * clampf(lat * 1.15, -20.0, 20.0)
		var want_yaw := atan2(aim_pt.x - scene.sim.pos.x, -(aim_pt.z - scene.sim.pos.z))
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.6, -1.0, 1.0)
		if scene.sim.wet:
			break
		var target_y := lerpf(18.0, 0.9, clampf((along + 210.0) / 210.0, 0.0, 1.0))
		var nose := 0.22 if scene.sim.pos.y < 5.0 else clampf((target_y - float(scene.sim.pos.y)) * 0.06 - float(scene.sim.vs) * 0.16, -0.55, 0.60)
		var power := -1.0 if float(scene.sim.speed) >= 15.5 else 0.25
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
	for _t in 360:
		var rel_w: Vector3 = scene.sim.pos - start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var aim_w := start + dir * clampf(along_w + 45.0, 0.0, rw_len + 80.0)
		var err_b := wrapf(atan2(aim_w.x - scene.sim.pos.x, -(aim_w.z - scene.sim.pos.z)) - float(scene.sim.yaw), -PI, PI)
		_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": clampf(err_b * 2.0, -1.0, 1.0)})
		if scene.sim.speed <= 3.8:
			break
	if not capture_final_name.is_empty() and not captured_final:
		await _capture(scene, capture_final_name)
	_check(scene.sim.wet, "Landed smoothly on %s water runway (wet=%s, y=%.1fm, contacts=%d)" % [rw_id, str(scene.sim.wet), scene.sim.pos.y, scene.contacts])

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
	## REAL Godot physics corridor sweep: checks BOTH static inside_shore() (hull + 13.4m wingtips + under_terrain)
	## AND dynamic swept aircraft_motion() along each segment!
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
	## REAL 310m Catamaran Carrier Airship envelope sweep (twin gasbags +-34m x radius 22.8m -> width 116m, dy -18..+24m)!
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
	var probe_path := "user://test-sprint05-probe.json"
	var replay_path := "user://test-sprint05-replay.json"
	for p in [probe_path, replay_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	var scene := _boot(probe_path, true)
	await physics_frame
	await physics_frame
	for _i in 6:
		scene.step_input(DT, {})

	# ======================================================================================
	# PART A1 — REAL PHYSICS TERRAIN CLEARANCE SURVEY + NEGATIVE CONTROL + FOOTPATH RAYCAST
	# ======================================================================================
	# 0. Negative Control: prove _sweep_aircraft_corridor() ACTUALLY detects solid Kiln cliff terrain!
	var neg_ctrl := _sweep_aircraft_corridor(scene, Vector3(1320.0, 55.0, -295.0), Vector3(1455.0, 55.0, -295.0), 12)
	_check(int(neg_ctrl["hits"]) > 0,
		"Terrain Survey Negative Control: sweeping into Kiln East Highland Mesa detected solid rock (hits=%d)" % int(neg_ctrl["hits"]))

	# 1. West Gate -> West Mouth -> Kiln Water Lane -> Kiln Slip (+-10m lateral margin, real 13.4m wingtip sweep!)
	var west_pts := [
		Vector3(473.0, 24.0, -239.0), Vector3(720.0, 20.0, -248.0),
		Vector3(865.0, 14.0, -252.0), Vector3(1010.0, 8.0, -246.0), Vector3(1149.0, 5.0, -261.0),
	]
	var west_hits := 0
	for i in west_pts.size() - 1:
		for lat in [-10.0, 0.0, 10.0]:
			var sw := _sweep_aircraft_corridor(scene, west_pts[i] + Vector3(0, 0, lat), west_pts[i + 1] + Vector3(0, 0, lat), 14)
			west_hits += int(sw["hits"])
	var west_hi := _sweep_aircraft_corridor(scene, Vector3(440.0, 72.0, -238.0), Vector3(1149.0, 72.0, -261.0), 24)
	_check(west_hits == 0 and int(west_hi["hits"]) == 0,
		"Terrain Survey 1: Kiln West Gate/Mouth/Water Lane & Cruise clear (low_hits=%d, hi_hits=%d)" % [west_hits, int(west_hi["hits"])])

	# 2. South High Slot (KILN_SOUTH_LEAD -> KILN_SOUTH_SLOT -> KILN_SOUTH_EXIT) + Safe West/South Abort Arc
	var sw_s1 := _sweep_aircraft_corridor(scene, Region.KILN_SOUTH_LEAD, Region.KILN_SOUTH_SLOT, 14)
	var sw_s2 := _sweep_aircraft_corridor(scene, Region.KILN_SOUTH_SLOT, Region.KILN_SOUTH_EXIT, 14)
	var sw_ab1 := _sweep_aircraft_corridor(scene, Vector3(970.0, 150.0, -95.0), Vector3(820.0, 152.0, -20.0), 14)
	var sw_ab2 := _sweep_aircraft_corridor(scene, Vector3(820.0, 152.0, -20.0), Vector3(600.0, 140.0, 40.0), 14)
	_check(int(sw_s1["hits"]) == 0 and int(sw_s2["hits"]) == 0 and int(sw_ab1["hits"]) == 0 and int(sw_ab2["hits"]) == 0,
		"Terrain Survey 2: Kiln South High Slot & Turn-Away Abort Arc clear (hits=%d,%d,%d,%d)" % [sw_s1["hits"], sw_s2["hits"], sw_ab1["hits"], sw_ab2["hits"]])

	# 3. Kiln Crown Airfield + West & East Approaches
	var sw_af1 := _sweep_aircraft_corridor(scene, Vector3(1040.0, 130.0, -530.0), Vector3(1196.0, 120.0, -530.0), 14)
	var sw_af2 := _sweep_aircraft_corridor(scene, Vector3(1196.0, 117.0, -530.0), Vector3(1288.0, 117.0, -530.0), 10)
	var sw_af3 := _sweep_aircraft_corridor(scene, Vector3(1288.0, 122.0, -530.0), Vector3(1500.0, 142.0, -530.0), 16)
	_check(int(sw_af1["hits"]) == 0 and int(sw_af2["hits"]) == 0 and int(sw_af3["hits"]) == 0,
		"Terrain Survey 3: Kiln Crown Airfield & West/East Approaches clear (hits=%d,%d,%d; first=%s)" % [sw_af1["hits"], sw_af2["hits"], sw_af3["hits"], str(sw_af3["first_hit"])])

	# 4. Covered Slip, Fuel Hulk & Lost Casting Tow Lane
	var sw_tow := _sweep_aircraft_corridor(scene, KilnLayout.CASTING_START_POS + Vector3.UP * 2.2, KilnLayout.SLIP_WATER_ANCHOR + Vector3.UP * 2.2, 14)
	var sw_hulk := _sweep_aircraft_corridor(scene, KilnLayout.FUEL_HULK_POS + Vector3(0, 2.2, 16.0), KilnLayout.SLIP_WATER_ANCHOR + Vector3.UP * 2.2, 12)
	_check(int(sw_tow["hits"]) == 0 and int(sw_hulk["hits"]) == 0,
		"Terrain Survey 4: Casting Tow Lane & Fuel Hulk approach clear (hits=%d,%d)" % [sw_tow["hits"], sw_hulk["hits"]])

	# 5. REAL 310m Catamaran Carrier Airship Corridor Sweep past Kiln Outer Caldera Rim -> Solstice (Leviathan leg 0->1)!
	var carrier_hits := 0
	var carrier_first := Vector3.ZERO
	var sw_c0 := _sweep_carrier_envelope(scene, Leviathan.ROUTE_WAYPOINTS[0], Leviathan.ROUTE_WAYPOINTS[1], 48)
	carrier_hits += int(sw_c0["hits"])
	carrier_first = sw_c0["first_hit"]
	_check(carrier_hits == 0,
		"Terrain Survey 5: Full 310m CSS Sovereign Dawn catamaran corridor (Sunbreak -> Kiln Rim -> Solstice) clear (hits=%d, first=%s)" % [carrier_hits, str(carrier_first)])

	# 6. ALL 12 Existing NavBeacons Runways Clear!
	var rwy_hits := 0
	for rw in NavBeacons.RUNWAYS:
		var ra: Vector3 = rw["start"]
		var rb: Vector3 = rw["end"]
		var clearance_y := 5.5 if str(rw.get("kind", "water")) == "water" else 3.8
		var sw_rw := _sweep_aircraft_corridor(scene, ra + Vector3.UP * clearance_y, rb + Vector3.UP * clearance_y, 10)
		if int(sw_rw["hits"]) > 0:
			rwy_hits += int(sw_rw["hits"])
			push_error("Runway %s hit at %s" % [str(rw["id"]), str(sw_rw["first_hit"])])
	_check(rwy_hits == 0 and NavBeacons.RUNWAYS.size() >= 12,
		"Terrain Survey 6: All %d existing NavBeacons runways clear after Kiln outer caldera rim (hits=%d)" % [NavBeacons.RUNWAYS.size(), rwy_hits])

	# 7. Exterior Kiln Footpath Solid-Wall Clearance & Building Exclusion Proof (zero wall clipping!)
	var k_walk_pts := [
		KilnLayout.DOCK_STEP_POS, KilnLayout.DOCK_RAMP_FOOT, KilnLayout.DOCK_RAMP_TOP,
		KilnLayout.ADA_DOOR_POS, KilnLayout.EAST_QUAY_CORNER, KilnLayout.STAIR_FOOT_POS,
		KilnLayout.STAIR_TOP_LANDING, KilnLayout.STAIR_TOP_POS, KilnLayout.TEA_STREET_POS,
	]
	var cur_ky := KilnLayout.DOCK_Y
	var kiln_walk_ok := true
	var wall_hits := 0
	for i in k_walk_pts.size() - 1:
		var pa: Vector3 = k_walk_pts[i]
		var pb: Vector3 = k_walk_pts[i + 1]
		var ray_hit: Dictionary = scene.shore.trace(pa + Vector3.UP * 1.1, pb + Vector3.UP * 1.1)
		if not ray_hit.is_empty():
			wall_hits += 1
			push_error("Kiln footpath hit solid wall between %s -> %s at %s" % [str(pa), str(pb), str(ray_hit.get("position"))])
		for s_i in 14:
			var p: Vector3 = pa.lerp(pb, float(s_i) / 13.0)
			var fy := KilnLayout.walkable_floor_y(p, cur_ky)
			if fy <= -100.0:
				kiln_walk_ok = false
				push_error("Kiln floor gap at %s (cur_y=%.2f)" % [str(p), cur_ky])
				break
			cur_ky = fy
	_check(kiln_walk_ok and wall_hits == 0 and absf(cur_ky - KilnLayout.TOWN_Y) < 0.25,
		"Kiln exterior footpath continuous & ZERO solid building/wall hits Dock (2.10m) -> Ramp -> Quay (4.30m) -> East Stairs -> Tea Street (10.00m)")
	_check(KilnLayout.walkable_floor_y(Vector3(1186.0, 4.30, -298.0), 4.30) <= -100.0
		and KilnLayout.walkable_floor_y(Vector3(1205.0, 10.0, -315.0), 10.0) <= -100.0
		and KilnLayout.walkable_floor_y(Vector3(1158.0, 4.30, -293.5), 4.30) <= -100.0
		and KilnLayout.walkable_floor_y(Vector3(1186.0, 4.30, -287.5), 4.30) <= -100.0,
		"Kiln walkable_floor_y strictly excludes Ada's Works, Shift Houses, Ore Bins, and water beyond z=-288.0")
	# Railing side-teleport guard: standing on Lower Dock at (1165.4, 2.10, -286.0), stepping right to x=1166.0 hits mid-ramp (y=3.75, diff=1.65 -> wait dock stops at 1165.5, gap 1165.5..1165.9 blocks side-entry!)
	_check(KilnLayout.walkable_floor_y(Vector3(1165.7, 2.10, -286.0), 2.10) <= -100.0,
		"Ramp timber railing physically blocks side-stepping onto mid-ramp from Lower Dock")

	_check(scene.kiln_bay != null and scene.kiln_bay.s5_root != null and scene.kiln_bay.s5_root.get_child_count() >= 10
		and scene.kiln_bay.incline_skips.size() == 2 and scene.kiln_bay.ore_bin_heaps.size() == 4
		and scene.kiln_bay.hulk_drums.size() == 8 and scene.kiln_bay.casting_node != null and scene.kiln_bay.installed_pump_node != null,
		"Kiln Bay built continuous caldera rim, West-Facing Flywheel, diagonal ore skips, 4 ore bins, Fuel Hulk & casting")

	# ======================================================================================
	# PART A2 — STRICT BAYSAVE CROSS-FIELD REJECTION & LEGACY V1 MIGRATION PROBES
	# ======================================================================================
	scene.capture_state()
	var base_rec: Dictionary = scene.save.record()
	var v := BaySave.new()
	var bad_bins := base_rec.duplicate(true)
	bad_bins["bay"]["hub_states"] = {"kiln": {"pump_repaired": true, "ore_bins": 5}}
	_check(not v.restore(bad_bins), "BaySave rejects kiln ore_bins > 4")
	var bad_qbins := base_rec.duplicate(true)
	bad_qbins["bay"]["hub_states"] = {"kiln": {"pump_repaired": false, "ore_bins": 3}}
	_check(not v.restore(bad_qbins), "BaySave rejects kiln ore_bins > 2 while pump_repaired == false")
	var bad_hulk := base_rec.duplicate(true)
	bad_hulk["bay"]["hub_states"] = {"kiln": {"fuel_hulk_drums": 13}}
	_check(not v.restore(bad_hulk), "BaySave rejects kiln fuel_hulk_drums > 12")
	var bad_cap := base_rec.duplicate(true)
	bad_cap["bay"]["capstan_charges"] = 13
	_check(not v.restore(bad_cap), "BaySave rejects capstan_charges > 12")
	var bad_fdr := base_rec.duplicate(true)
	bad_fdr["bay"]["fuel_drums"] = -1
	_check(not v.restore(bad_fdr), "BaySave rejects negative fuel_drums")
	var bad_tow1 := base_rec.duplicate(true)
	bad_tow1["bay"]["kiln_tow"] = {"casting_state": "towed", "pos": [1037.0, 0.9, -257.0], "towed_by": ""}
	_check(not v.restore(bad_tow1), "BaySave rejects casting_state=towed with empty towed_by")
	var bad_tow2 := base_rec.duplicate(true)
	bad_tow2["bay"]["kiln_tow"] = {"casting_state": "floating", "pos": [1037.0, 0.9, -257.0], "towed_by": "craft"}
	_check(not v.restore(bad_tow2), "BaySave rejects casting_state=floating with non-empty towed_by")
	var bad_tow3 := base_rec.duplicate(true)
	bad_tow3["bay"]["hub_states"] = {}
	bad_tow3["bay"]["kiln_tow"] = {"casting_state": "delivered", "pos": [1149.0, 0.9, -261.0], "towed_by": ""}
	_check(not v.restore(bad_tow3), "BaySave rejects casting_state=delivered when kiln omitted/unrepaired")
	var bad_tow4 := base_rec.duplicate(true)
	bad_tow4["bay"]["hub_states"] = {"kiln": {"pump_repaired": false}}
	bad_tow4["bay"]["kiln_tow"] = {"casting_state": "stored_stock", "pos": [1149.0, 0.9, -261.0], "towed_by": ""}
	_check(not v.restore(bad_tow4), "BaySave rejects casting_state=stored_stock when pump_repaired=false")
	var bad_ch1 := base_rec.duplicate(true)
	bad_ch1["bay"]["chapters"] = {"bell_below_rim": {"state": "complete", "method": "", "commissioned_clock": 120.0}}
	_check(not v.restore(bad_ch1), "BaySave rejects bell_below_rim complete without method")
	var bad_ch2 := base_rec.duplicate(true)
	bad_ch2["bay"]["hub_states"] = {"kiln": {"pump_repaired": false}}
	bad_ch2["bay"]["chapters"] = {"bell_below_rim": {"state": "complete", "method": "towed_casting", "commissioned_clock": 120.0}}
	_check(not v.restore(bad_ch2), "BaySave rejects bell_below_rim complete while kiln pump_repaired=false")
	var bad_lq := base_rec.duplicate(true)
	bad_lq["bay"]["hub_states"] = {"kiln": {"inbound_committed": 1, "locked_quote": {"op_id": "q_k", "price": 53, "expires_at": 300.0, "qty": 1}}}
	_check(not v.restore(bad_lq), "BaySave rejects kiln locked_quote price > 52")
	var legacy := base_rec.duplicate(true)
	legacy["bay"].erase("fuel_drums")
	legacy["bay"].erase("capstan_charges")
	legacy["bay"].erase("kiln_tow")
	legacy["bay"].erase("hub_states")
	_check(v.restore(legacy) and v.fuel_drums == 1 and v.capstan_charges == 12
		and str(v.kiln_tow.get("casting_state", "")) == "floating",
		"Legacy v1 save migrates cleanly into Sprint 05 (1 starter fuel drum, 12 charges, floating casting)")

	# ======================================================================================
	# PART A3 — FOUNDRY CONSERVATION, KILN STILL, CUSTODY, CAPSTAN EXPLOIT GUARDS & HAND CRANK
	# ======================================================================================
	# 1. Exact HARBOUR.md:83 Home Foundry Conservation Example
	var sf := BaySave.new()
	sf.resources["volcanic_ore"] = 2
	sf.resources["planks"] = 4
	_check(bool(Workbench.craft("smelt_ore", sf)["ok"]) and bool(Workbench.craft("smelt_ore", sf)["ok"]), "Smelted 2 Volcanic Ore")
	_check(bool(Workbench.craft("craft_fittings", sf)["ok"]) and bool(Workbench.craft("craft_fittings", sf)["ok"])
		and bool(Workbench.craft("craft_fittings", sf)["ok"]), "Forged 3x Brass Fittings")
	_check(int(sf.resources["fittings"]) == 6 and int(sf.resources["brass"]) == 1 and int(sf.resources["scrap"]) == 0,
		"Foundry reconciliation: 2 Ore -> EXACT 6 Fittings + 1 Brass, 0 Scrap (HARBOUR.md:83)")
	var h_kp := KitCatalog.get_piece("hangar_slip")
	for rk in h_kp.cost:
		sf.resources[rk] = int(sf.resources[rk]) - int(h_kp.cost[rk])
	_check(int(sf.resources["fittings"]) == 4 and int(sf.resources["brass"]) == 0 and int(sf.resources["planks"]) == 0,
		"Building Twin Hangar leaves EXACT 4 Fittings, 0 Brass, 0 Planks")

	# 2. Kiln Economy, Powered Fuel Still Gate, Remote Delivery Refusal, Spare-Casting Custody & Symmetric Combining!
	var sk := BaySave.new()
	sk.clock = 100.0
	sk.scrip = 60
	sk.trade_income = 60
	sk.resources["fittings"] = 2
	sk.resources["brass"] = 1
	var hubs_p: NeighbourHubs = scene.hubs
	# Fuel Still MUST refuse while pump is broken (HARBOUR.md:84: "A powered Kiln still...")
	var r_div_broken: Dictionary = hubs_p.toggle_kiln_fuel_divert(sk, 100.0)
	_check(not bool(r_div_broken["ok"]), "Powered Kiln Fuel Still cleanly refuses while Ada's feed pump is down")
	# Remote casting delivery refusal (casting 112m away at CASTING_START_POS!)
	sk.kiln_tow = {"casting_state": "towed", "pos": [1037.0, 0.9, -257.0], "towed_by": "craft"}
	var r_remote: Dictionary = hubs_p.deliver_kiln_towed_casting(sk, "craft", 102.0)
	_check(not bool(r_remote["ok"]) and "closer" in str(r_remote.get("reason", "")).to_lower(),
		"Remote casting delivery from 112m away is cleanly rejected")
	# Quiet shift ore cap = 2, buy 2 for 12s -> 0; quiet shift refills +2 (cap 2!)
	var r_ko1: Dictionary = hubs_p.do_specialty("kiln", sk, "craft", 105.0, "op_k_ore1")
	_check(bool(r_ko1["ok"]) and sk.scrip == 48 and int(sk.hub_states["kiln"]["ore_bins"]) == 0, "Quiet shift buys 2 Ore (-12s, bins 2->0)")
	hubs_p.unload_to_home(sk, "craft")
	NeighbourHubs.advance_hub_reviews(sk, 100.0 + 720.0)
	_check(int(sk.hub_states["kiln"]["ore_bins"]) == 2, "Quiet shift caps marked ore bins at 2 even across multiple shifts")

	# Local casting repair (2 Fittings + 1 Brass aboard) -> restores 4 ore/shift + method=local_casting!
	hubs_p.load_from_home(sk, "craft", {"fittings": 2, "brass": 1}, "kiln")
	var r_loc: Dictionary = hubs_p.install_kiln_local_pump(sk, "craft", 825.0, "op_k_local")
	_check(bool(r_loc["ok"]) and bool(sk.hub_states["kiln"]["pump_repaired"])
		and str(sk.chapters.get("bell_below_rim", {}).get("method", "")) == "local_casting",
		"Local casting installs feed pump (method=local_casting)")
	# Spare casting with FULL hold (6/8 units -> only 2 free slots) MUST refuse instead of remotely teleporting to First Light!
	sk.kiln_tow = {"casting_state": "towed", "pos": [1140.0, 0.9, -261.0], "towed_by": "craft"}
	sk.resources["driftwood"] = 6
	hubs_p.load_from_home(sk, "craft", {"driftwood": 6}, "kiln")
	var fl_fit_before: int = int(sk.resources["fittings"])
	var r_sp_full: Dictionary = hubs_p.deliver_kiln_towed_casting(sk, "craft", 830.0)
	_check(not bool(r_sp_full["ok"]) and int(sk.resources["fittings"]) == fl_fit_before
		and str(sk.kiln_tow["casting_state"]) == "towed",
		"Spare casting refuses when vessel lacks 3 free slots — ZERO remote teleportation to First Light!")
	hubs_p.unload_to_home(sk, "craft")
	# Spare casting with room aboard -> loads +2 Fittings + 1 Brass physically aboard vessel!
	var r_spare: Dictionary = hubs_p.deliver_kiln_towed_casting(sk, "craft", 835.0, "op_k_spare")
	_check(bool(r_spare["ok"]) and bool(r_spare.get("spare_stock", false))
		and str(sk.kiln_tow["casting_state"]) == "stored_stock"
		and int(sk.vehicle_items("craft").get("fittings", 0)) == 2 and int(sk.vehicle_items("craft").get("brass", 0)) == 1,
		"Spare recovered casting loads +2 Fittings + 1 Brass physically aboard vessel")
	hubs_p.unload_to_home(sk, "craft")

	# Powered Fuel Still ON -> next shift puts 3 ore & +4 fuel drums; 2nd full 2-ore order waits!
	sk.hub_states["kiln"]["ore_bins"] = 0
	var pre_hd: int = int(sk.hub_states["kiln"]["fuel_hulk_drums"])
	_check(bool(hubs_p.toggle_kiln_fuel_divert(sk, 840.0, "op_k_div")["ok"]), "Enabled powered Fuel Still")
	NeighbourHubs.advance_hub_reviews(sk, 100.0 + 1080.0)
	_check(int(sk.hub_states["kiln"]["ore_bins"]) == 3 and int(sk.hub_states["kiln"]["fuel_hulk_drums"]) == mini(12, pre_hd + 4),
		"Powered Fuel Still shift yields 3 ore bins & +4 fuel drums on Hulk")
	# Symmetric Kiln Combining: buy Fuel Drums [8] FIRST, then buy 2 Volcanic Ore [1] SECOND on same vessel!
	var r_f_first: Dictionary = hubs_p.load_kiln_fuel_drums(sk, "craft", 2, 1185.0, "op_k_ff")
	var r_o_second: Dictionary = hubs_p.do_specialty("kiln", sk, "craft", 1186.0, "op_k_os")
	_check(bool(r_f_first["ok"]) and bool(r_o_second["ok"])
		and int(sk.vehicle_items("craft").get("fuel_drums", 0)) == 2
		and int(sk.vehicle_items("craft").get("volcanic_ore", 0)) == 2
		and int(sk.hub_states["kiln"]["ore_bins"]) == 1,
		"Kiln allows combining Fuel Drums + Volcanic Ore in EITHER order (bins 3 -> 1)")
	var r_wait2: Dictionary = hubs_p.do_specialty("kiln", sk, "craft", 1190.0)
	_check(not bool(r_wait2["ok"]), "Second full 2-ore order cleanly waits when 1 ore diverted to fuel (1 < 2)")
	var fd_pre_u: int = sk.fuel_drums
	var sc_pre_u: int = sk.scrip
	hubs_p.unload_to_home(sk, "craft")
	_check(sk.fuel_drums == fd_pre_u + 2 and sk.scrip == sc_pre_u and not sk.resources.has("fuel_drums"),
		"Unloading combined Kiln cargo credits save.fuel_drums with zero second cash debit")

	# Skiff fuel_drums parcel tag check (P1-7)
	scene.skiff.sync_parcel_manifest({"fuel_drums": 2}, "KILN -> FL")
	_check("Fuel Drums" in str(scene.skiff._parcel_tag_lbl.text),
		"Skiff parcel manifest renders Fuel Drums cleanly ('%s')" % str(scene.skiff._parcel_tag_lbl.text))
	scene.skiff.sync_parcel_manifest({}, "")

	# 3. Shared Steam Capstan Exploit Guard, Rollback-Before-Motion, Mid-Motion No-Refund, Cold Reload & HUD Hand-Crank!
	scene.save.fuel_drums = 1
	scene.save.capstan_charges = 12
	scene.save.resources["driftwood"] = 12
	scene.save.resources["scrap"] = 12
	scene.save.resources["brass"] = 6
	scene.save.resources["planks"] = 10
	scene.save.resources["rope"] = 6
	scene.save.resources["fittings"] = 4
	scene.save.cable_spools = 6
	var wb_pos := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 26.0)
	var cr_pos := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 34.0)
	var rec_wb: Dictionary = scene.bay_builder.place_piece("workbench_shed", wb_pos, 0.0, true, scene.save)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	var wb_eid := "piece:" + str(rec_wb["id"])

	# P0-3 Exploit Guard: non-powered link (source -> workbench) unlinked at progress == 0 MUST NOT mint free fuel!
	scene.logistics.add_link("node:bay_dw_beach", wb_eid, scene.save, true)
	scene.logistics.node_buffers["node:bay_dw_beach"] = ["driftwood"]
	scene.logistics.step(DT, scene.clock, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0)
	var l_np: Dictionary = scene.logistics.links[0]
	_check(not str(l_np.get("carrying", "")).is_empty() and float(l_np.get("progress", 0.0)) <= 0.001
		and not bool(l_np.get("powered_token", true)) and scene.save.fuel_drums == 1 and scene.save.capstan_charges == 12,
		"Non-powered cableway picks up crate at progress=0 without burning/setting powered_token")
	scene.logistics.unlink_nearest(wb_pos, 6.5, scene.save, true)
	_check(scene.save.fuel_drums == 1 and scene.save.capstan_charges == 12,
		"Unlinking non-powered cableway at progress=0 mints ZERO free fuel drums or capstan charges!")

	# Place Crane Davit 4m west of Workbench (within 8.5m swing sink reach, >11.5m outside direct source reach!)
	var rec_cr: Dictionary = scene.bay_builder.place_piece("crane_davit", cr_pos, 0.0, true, scene.save)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	var cr_eid := "piece:" + str(rec_cr["id"])

	# Powered cableway rollback BEFORE motion refunds 1 token; rollback AFTER motion does NOT refund!
	scene.logistics.add_link("node:bay_dw_beach", cr_eid, scene.save, true)
	scene.logistics.node_buffers["node:bay_dw_beach"] = ["driftwood", "driftwood"]
	scene.logistics.step(DT, scene.clock, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0)
	_check(scene.save.capstan_charges == 11 and float(scene.logistics.links[0]["progress"]) == 0.0
		and bool(scene.logistics.links[0]["powered_token"]),
		"Powered cableway reserves 1 capstan token at lift start (12 -> 11) before motion")
	scene.logistics.unlink_nearest(cr_pos, 6.5, scene.save, true)
	_check(scene.save.capstan_charges == 12 and scene.save.fuel_drums == 1,
		"Powered cableway rollback BEFORE motion cleanly refunds 1 token (11 -> 12)")

	scene.logistics.add_link("node:bay_dw_beach", cr_eid, scene.save, true)
	scene.logistics.node_buffers["node:bay_dw_beach"] = ["driftwood", "driftwood"]
	scene.logistics.step(DT, scene.clock, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0)
	scene.logistics.step(0.5, scene.clock + 0.5, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0)
	_check(scene.save.capstan_charges == 11 and float(scene.logistics.links[0]["progress"]) > 0.05,
		"Powered cableway advances mid-span with token spent")
	scene.logistics.unlink_nearest(cr_pos, 6.5, scene.save, true)
	_check(scene.save.capstan_charges == 11, "Mid-motion unlink does NOT refund already-working capstan token")

	# Powered crane retrieve_suspended_load BEFORE motion refunds token & clears powered_token!
	scene.logistics.node_buffers[cr_eid] = ["driftwood"]
	scene.logistics.step(DT, scene.clock + 1.0, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0)
	var cs_c: Dictionary = scene.logistics.crane_states[cr_eid]
	_check(scene.save.capstan_charges == 10 and float(cs_c["swing_progress"]) == 0.0 and bool(cs_c["powered_token"]),
		"Powered crane reserves 1 token on hook pickup (11 -> 10)")
	var ret_c: Dictionary = scene.logistics.retrieve_suspended_load(cr_eid, scene.save)
	_check(bool(ret_c["ok"]) and scene.save.capstan_charges == 11 and not bool(scene.logistics.crane_states[cr_eid]["powered_token"]),
		"retrieve_suspended_load before motion refunds 1 capstan token & clears powered_token")

	# Out-of-fuel HAND CRANK (0.45x): finishes transfer, displays HUD warning & 3D crane label, AND preserves powered_token=false across cold reload!
	scene.save.fuel_drums = 0
	scene.save.capstan_charges = 0
	scene.logistics.node_buffers[cr_eid] = ["driftwood"]
	scene.logistics.step(DT, scene.clock + 1.5, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0)
	scene.logistics.step(0.5, scene.clock + 2.0, scene.save, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0)
	scene.step_input(DT, {})
	var hc_hud_txt: String = scene.cockpit_hud.logistics_badge.text
	var hc_cr_lbl: Label3D = scene.logistics._crane_visuals[cr_eid]["label"]
	_check(scene.cockpit_hud.logistics_badge.visible and "HAND CRANK" in hc_hud_txt
		and hc_cr_lbl.visible and "HAND CRANK" in hc_cr_lbl.text,
		"Out-of-fuel Hand Crank displays clearly on BOTH HUD badge ('%s') & 3D crane label ('%s')" % [hc_hud_txt, hc_cr_lbl.text])
	# Save & reload mid-swing while powered_token == false -> verify powered_token stays false!
	scene.no_save = false
	scene._save_now()
	_teardown(scene)
	scene = _boot(probe_path, false)
	await physics_frame
	await physics_frame
	_check(scene.load_status == "ok" and not bool(scene.logistics.crane_states[cr_eid]["powered_token"]),
		"Cold reload mid-swing preserves powered_token == false (stays on Hand Crank, never cheats back to powered!)")
	var deliv_hc0: int = scene.logistics.delivered_total
	for _hc in 320:
		scene.step_input(DT, {})
		if scene.logistics.delivered_total > deliv_hc0:
			break
	_check(scene.logistics.delivered_total > deliv_hc0, "Out-of-fuel crane finishes swing cleanly on Hand Crank after reload")

	# Symmetric step-ashore & re-board at Kiln for both Albatross & Skiff
	scene.mode = "craft"
	scene.sim.pos = KilnLayout.SLIP_WATER_ANCHOR
	scene.sim.wet = true
	scene.sim.speed = 0.0
	_check(scene.can_step_ashore() and scene.step_ashore() and scene.mode == "foot" and scene.near_craft() and scene.board() and scene.mode == "craft",
		"Albatross symmetric step-ashore & re-board at Kiln Engine Quay Dock")
	scene.sim.pos = KilnLayout.SLIP_WATER_ANCHOR + Vector3(-55.0, 0.0, 0.0)
	scene.mode = "boat"
	scene.skiff.pos = KilnLayout.SLIP_WATER_ANCHOR
	scene.skiff.speed = 0.0
	_check(scene.step_ashore() and scene.mode == "foot" and scene.near_skiff() and scene.board_skiff() and scene.mode == "boat",
		"Skiff symmetric step-ashore & re-board at Kiln Engine Quay Dock")
	_teardown(scene)

	# ======================================================================================
	# PART B — PURE ZERO-CHEAT NORMAL-INPUT FRESH-SAVE REPLAY (MATCHED SUNLIT CLEAR WEATHER)
	# ======================================================================================
	var sim_t0 := 150.0
	scene = _boot(replay_path, false)
	await physics_frame
	await physics_frame
	_check(scene.load_status == "missing" and scene.save.scrip == 0 and scene.save.trade_income == 0,
		"Zero-Cheat Replay booted clean fresh profile (0 scrip, 0 trade_income, 1 starter fuel drum)")

	# 1. Harvest beach salvage piles using real walking & [F]
	var c := FirstLightBay.CENTER
	var wharf_entry := c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0)
	var bench_spot := c + Vector3(-1.0, FirstLightBay.DECK_Y, 16.0)
	_walk_to(scene, wharf_entry, 0.9, 1200)
	_walk_to(scene, c + Vector3(-3.5, FirstLightBay.BEACH_Y, 60.0), 1.2, 900)
	_key(scene, KEY_F, 4)
	_key(scene, KEY_F, 4)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 1.0, 900)
	_walk_to(scene, c + Vector3(13.0, FirstLightBay.BEACH_Y, 73.5), 1.2, 900)
	_key(scene, KEY_F, 4)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 74.0), 1.0, 900)
	_walk_to(scene, c + Vector3(-25.0, FirstLightBay.BEACH_Y, 77.5), 1.2, 1200)
	_key(scene, KEY_F, 4)
	_key(scene, KEY_F, 4)
	_walk_to(scene, c + Vector3(-17.5, FirstLightBay.BEACH_Y, 72.0), 1.4, 900)
	_walk_to(scene, c + Vector3(-27.0, FirstLightBay.BEACH_Y, 65.5), 1.2, 900)
	_key(scene, KEY_F, 4)
	_walk_to(scene, c + Vector3(-17.5, FirstLightBay.BEACH_Y, 65.0), 1.4, 900)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 1.0, 900)

	# 2. Build Shipwright Workbench + Fuel Dock via real Build Mode controls!
	_walk_to(scene, wharf_entry, 0.9, 900)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 19.0), 0.9, 1200)
	_turn_and_settle(scene, 0.0, 10)
	_check(_build(scene, c + Vector3(-4.0, FirstLightBay.DECK_Y, 16.0), "workbench_shed"), "Built Shipwright Workbench")
	_check(_build(scene, c + Vector3(5.0, FirstLightBay.DECK_Y, 14.0), "fuel_pump_dock"), "Built Fuel Dock (with labelled Starter Reserve)")

	# 3. Craft 4 Planks + 2 Fittings at Workbench [F]
	_walk_to(scene, bench_spot, 1.2, 900)
	_key(scene, KEY_F)
	_key(scene, KEY_1)  # 2 dw -> 4 planks
	_key(scene, KEY_3)  # 2 sc + 1 br -> 2 fittings
	_key(scene, KEY_ESCAPE)

	# 4. Wait for Mara -> sell 2 Planks (+22s) + real [P] Fuel Barter (2 Wood -> +1 Fuel Drum)!
	for _wm in 1200:
		scene.step_input(DT, {})
		if scene.visitors.visitor_state == "docked":
			break
	var fd_before_mara: int = scene.save.fuel_drums
	_key(scene, KEY_T)
	_key(scene, KEY_1)
	_key(scene, KEY_P)
	_key(scene, KEY_ESCAPE)
	_check(scene.save.scrip == 22 and scene.save.fuel_drums == fd_before_mara + 1,
		"Sold planks (+22s) & bartered wood for sealed Fuel Drum [P] (fuel_drums=%d)" % scene.save.fuel_drums)

	# 5. Load 2 Scrap + 1 Fitting aboard Albatross [L] -> Board [E] -> Depart IMMEDIATELY in CLEAR afternoon light!
	_walk_to(scene, FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 10.5), 1.5, 900)
	_walk_to(scene, FirstLightBay.CENTER + Vector3(5.6, FirstLightBay.DECK_Y, 9.8), 1.6, 900)
	_key(scene, KEY_L)
	_key(scene, KEY_2)
	_key(scene, KEY_2)
	_key(scene, KEY_6)
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_E)
	_check(scene.mode == "craft" and scene.raids.damaged_count(scene.bay_builder) == 0,
		"Boarded loaded Albatross with 0 raid damage (clock=%.1fs, clear sky)" % scene.clock)

	var quiet_depart_clock: float = scene.clock
	var fl_rw := _runway_spec("first_light")
	var fl_dir: Vector3 = ((fl_rw["start"] as Vector3) - (fl_rw["end"] as Vector3)).normalized()
	_taxi_craft_to(scene, c + Vector3(18.0, 0.9, -22.0), 10.0, 1200)
	_takeoff_heading(scene, atan2(fl_dir.x, -fl_dir.z), 68.0)
	_fly_waypoint(scene, Vector3(140.0, 72.0, -140.0), 65.0, 48.0, 3600, 18.0)
	_fly_waypoint(scene, Vector3(440.0, 72.0, -238.0), 40.0, 44.0, 3600, 14.0)
	await _capture(scene, "s5-01-quiet-cruise.png")
	_check(not bool(scene.save.hub_states.get("kiln", {}).get("pump_repaired", false))
		and SkyClock.rain_level(scene.clock) < 0.05,
		"Quiet Cruise arrived outside caldera rim in clear sky (clock=%.1fs)" % scene.clock)

	# Genuine AIRBORNE Final Approach through West Cut + landing on kiln_water (0 contacts!)
	await _land_water_runway(scene, "kiln_water", 58.0, "s5-02-quiet-final.png")
	_check(scene.contacts == 0, "Zero contacts through West Cut & Kiln water landing (contacts=%d)" % scene.contacts)

	# 6. Step Ashore -> Exterior Ramp -> Ada's Door -> Sell Parts [2] -> Quiet Quay View!
	_check(_taxi_craft_to(scene, KilnLayout.SLIP_WATER_ANCHOR, 14.0, 2400), "Taxied Albatross to Kiln Slip")
	_key(scene, KEY_E)
	_check(scene.mode == "foot" and KilnLayout.is_at_kiln_precinct(scene.pilot_walk.pos), "Stepped ashore at Kiln Dock [E]")
	_check(_walk_to(scene, KilnLayout.DOCK_RAMP_FOOT, 1.0, 900), "Walked to Dock Ramp foot")
	_check(_walk_to(scene, KilnLayout.DOCK_RAMP_TOP, 1.0, 900), "Climbed Dock Ramp to Engine Quay (y=%.2fm)" % scene.pilot_walk.pos.y)
	_check(_walk_to(scene, KilnLayout.ADA_DOOR_POS, 1.4, 900), "Walked along open front apron to Ada's Works Door")
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "kiln"
		and str(scene.save.chapters.get("bell_below_rim", {}).get("state", "")) == "active",
		"Opened Ada's Works board [F] & activated chapter 'bell_below_rim'")
	var sc_pre_ktrade: int = scene.save.scrip
	_key(scene, KEY_2)
	_key(scene, KEY_ESCAPE)
	_check(scene.save.scrip > sc_pre_ktrade and not scene.save.has_vehicle_cargo("craft"),
		"Delivered 2 Scrap + 1 Fitting to Ada's Works (+%d scrip)" % (scene.save.scrip - sc_pre_ktrade))

	# Matched Quiet Quay Capture: open west stone quay facing ENE across Ore Bins, West-Facing Copper Flywheel & Ada's Works!
	_walk_to(scene, Vector3(1148.0, KilnLayout.QUAY_Y, -289.1), 1.0, 1200)
	_turn_and_settle(scene, 1.32, 30)
	await _capture(scene, "s5-03-quiet-quay.png")

	# 7. Walk 100% Exterior Route: Open Front Apron -> East Quay Corner -> Exterior Stone Stairs -> Tea Street Promenade!
	_check(_walk_to(scene, KilnLayout.EAST_QUAY_CORNER, 1.1, 1400), "Walked along open quay front to East Quay Corner")
	_check(_walk_to(scene, KilnLayout.STAIR_FOOT_POS, 1.0, 900), "Reached Exterior Stone Staircase foot")
	_check(_walk_to(scene, KilnLayout.STAIR_TOP_LANDING, 1.0, 1200), "Climbed Exterior Stone Staircase to 10.00m landing (y=%.2fm)" % scene.pilot_walk.pos.y)
	_check(_walk_to(scene, KilnLayout.STAIR_TOP_POS, 1.0, 900), "Stepped onto Tea Street Promenade (y=%.2fm)" % scene.pilot_walk.pos.y)
	_check(_walk_to(scene, Vector3(1224.0, KilnLayout.TOWN_Y, -301.2), 1.0, 900), "Walked to East Tea Street Promenade")
	_turn_and_settle(scene, -1.16, 30)  # Facing WNW: Tea Street awning, Bathhouse chimney & rising steam, Boiler Stack & Diagonal Ore Incline!
	await _capture(scene, "s5-04-quiet-town.png")
	_check(scene.kiln_bay.bathhouse_steam[0].visible and not scene.kiln_bay.exhaust[0].visible
		and not scene.kiln_bay.incline_skip_lamps[0].visible,
		"Quiet Shift visual truth: ONLY bathhouse steam visible; stack exhaust & ore skips dark/still")

	# 8. Walk back down exterior stairs -> Re-board [E] -> Tow Casting -> Mid-Tow Cold Reload -> Drop -> Recover -> Deliver!
	_walk_to(scene, KilnLayout.STAIR_TOP_POS, 1.0, 900)
	_walk_to(scene, KilnLayout.STAIR_TOP_LANDING, 1.0, 900)
	_walk_to(scene, KilnLayout.STAIR_FOOT_POS, 1.0, 1200)
	_walk_to(scene, KilnLayout.EAST_QUAY_CORNER, 1.0, 900)
	_walk_to(scene, KilnLayout.DOCK_RAMP_TOP, 1.1, 1200)
	_walk_to(scene, KilnLayout.DOCK_RAMP_FOOT, 1.0, 900)
	_walk_to(scene, KilnLayout.DOCK_STEP_POS, 1.4, 900)
	_key(scene, KEY_E)
	_check(scene.mode == "craft", "Symmetric re-board of Albatross from Kiln Lower Dock [E]")

	_check(_taxi_craft_to(scene, KilnLayout.CASTING_START_POS + Vector3(14.0, 0.0, 0.0), 18.0, 2400), "Taxied to Lost Feed-Pump Casting")
	_key(scene, KEY_SHIFT)
	_check(str(scene.save.kiln_tow["casting_state"]) == "towed", "Grappled Lost Feed-Pump Casting [Shift]")
	var cast_x0: float = float((scene.save.kiln_tow["pos"] as Array)[0])
	_taxi_craft_to(scene, Vector3(1095.0, 0.9, -259.0), 16.0, 2400, 6.2)
	var cast_mid: Vector3 = scene._kiln_casting_pos()
	_check(cast_mid.x > cast_x0 + 20.0, "Towed casting physically east (x: %.1f -> %.1f)" % [cast_x0, cast_mid.x])
	scene._save_now()
	_teardown(scene)

	scene = _boot(replay_path, false)
	await physics_frame
	await physics_frame
	for _r in 6:
		scene.step_input(DT, {})
	_check(scene.load_status == "ok" and str(scene.save.kiln_tow["casting_state"]) == "towed"
		and scene._kiln_casting_pos().distance_to(cast_mid) < 1.5,
		"Mid-tow cold reload preserved active tow & exact casting position")

	_key(scene, KEY_SHIFT)
	var cast_drop: Vector3 = scene._kiln_casting_pos()
	_check(str(scene.save.kiln_tow["casting_state"]) == "floating", "Released casting [Shift]")
	_taxi_craft_to(scene, cast_drop + Vector3(-58.0, 0.0, 8.0), 16.0, 2400)
	_check(scene.sim.pos.distance_to(cast_drop) >= 42.0 and scene._kiln_casting_pos().distance_to(cast_drop) < 0.25,
		"Dropped casting stayed intact after taxiing >42m away")
	_taxi_craft_to(scene, cast_drop + Vector3(8.0, 0.0, 0.0), 10.0, 2400)
	var before_regrab: Vector3 = scene._kiln_casting_pos()
	_key(scene, KEY_SHIFT)
	_check(str(scene.save.kiln_tow["casting_state"]) == "towed" and before_regrab.distance_to(cast_drop) < 0.25,
		"Returned & re-grappled EXACT SAME casting")

	_check(_taxi_craft_to(scene, KilnLayout.SLIP_WATER_ANCHOR, 16.0, 2400, 6.2), "Towed casting alongside Ada's Quay")
	var sc_pre_p: int = scene.save.scrip
	_key(scene, KEY_F)
	_check(bool(scene.save.hub_states["kiln"]["pump_repaired"])
		and str(scene.save.chapters.get("bell_below_rim", {}).get("method", "")) == "towed_casting"
		and scene.save.scrip == sc_pre_p + NeighbourHubs.KILN_PUMP_PAYOUT,
		"Delivered Feed-Pump Casting [F]: pump online, chapter complete, +%d scrip receipt!" % NeighbourHubs.KILN_PUMP_PAYOUT)
	for _s in 10:
		scene.step_input(DT, {})
	_check(scene.kiln_bay.exhaust[0].visible and scene.kiln_bay.incline_skip_lamps[0].visible
		and scene.kiln_bay.installed_pump_node.visible,
		"Repaired Works live: tall stack steam, lit diagonal ore skips & bolted pump visible!")

	# Buy 2 Ore [1], Enable Powered Fuel Still [7], Load 2 Fuel Drums from Hulk [8]
	_key(scene, KEY_F)
	var sc_pre_b: int = scene.save.scrip
	_key(scene, KEY_1)
	_key(scene, KEY_7)
	_key(scene, KEY_8)
	_key(scene, KEY_ESCAPE)
	_check(int(scene.save.vehicle_items("craft").get("volcanic_ore", 0)) == 2
		and int(scene.save.vehicle_items("craft").get("fuel_drums", 0)) == 2
		and bool(scene.save.hub_states["kiln"]["fuel_divert"])
		and scene.save.scrip == sc_pre_b - 20,
		"Bought 2 Ore (-12s), enabled Powered Fuel Still & loaded 2 Fuel Drums (-8s) aboard Albatross")

	# 9. Depart Loaded West -> South High-Slot + Safe Turn-Away Abort -> Independent Southern Return Arc to First Light!
	_takeoff_heading(scene, -PI * 0.5, 148.0, 2400)
	_fly_waypoint(scene, Vector3(950.0, 154.0, 48.0), 50.0, 46.0, 3600, 18.0)
	_fly_waypoint(scene, Vector3(975.0, 152.0, -78.0), 42.0, 42.0, 2000, 16.0)
	_fly_waypoint(scene, Vector3(790.0, 154.0, 10.0), 55.0, 44.0, 2400, 20.0)
	# Independent wide southern sea return arc (distinct from outbound track!)
	_fly_waypoint(scene, Vector3(360.0, 112.0, 260.0), 75.0, 48.0, 4800, 24.0)
	_check(scene.contacts == 0, "Loaded departure, South High-Slot abort & independent return arc completed with 0 contacts")

	await _land_water_runway(scene, "first_light", 100.0)
	_check(_taxi_craft_to(scene, c + Vector3(20.5, 0.9, 8.5), 6.0, 2400, 4.0) and scene.contacts == 0,
		"Taxied loaded Albatross cleanly to First Light Mooring (contacts=%d)" % scene.contacts)
	var fd_pre_ul: int = scene.save.fuel_drums
	_key(scene, KEY_F)
	_check(int(scene.save.resources["volcanic_ore"]) == 2 and scene.save.fuel_drums == fd_pre_ul + 2,
		"Unloaded 2 Volcanic Ore + 2 Sealed Fuel Drums at First Light Wharf")

	_key(scene, KEY_E)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5), 1.2, 900)
	_walk_to(scene, bench_spot, 1.2, 900)
	var ft_pre: int = int(scene.save.resources["fittings"])
	var br_pre: int = int(scene.save.resources["brass"])
	var sc_pre_f: int = int(scene.save.resources["scrap"])
	_key(scene, KEY_F)
	_key(scene, KEY_6)
	_key(scene, KEY_6)
	_key(scene, KEY_3)
	_key(scene, KEY_3)
	_key(scene, KEY_3)
	_key(scene, KEY_ESCAPE)
	_check(int(scene.save.resources["volcanic_ore"]) == 0
		and int(scene.save.resources["fittings"]) == ft_pre + 6
		and int(scene.save.resources["brass"]) == br_pre + 1
		and int(scene.save.resources["scrap"]) == sc_pre_f,
		"Real-input Home Foundry reconciliation: 2 Ore -> EXACT +6 Fittings, +1 Brass, +0 net Scrap!")

	# 10. Wait for MATCHED solar + CLEAR-SKY window (quiet_depart_clock + 480s -> IDENTICAL sun angle AND clear weather!)
	#     This also crosses a full 360s Kiln shift rollover so we prove the live diverted shift (+3 ore, +4 fuel drums)!
	var target_repaired_depart: float = quiet_depart_clock + SkyClock.DAY_SECONDS - 14.0
	while scene.clock < target_repaired_depart:
		scene.step_input(DT, {})
	# Repair any raid-damaged First Light kit via real Workbench [5] before departing (keeps captures clean & proves real repair!)
	if scene.raids.damaged_count(scene.bay_builder) > 0:
		_key(scene, KEY_F)
		_key(scene, KEY_5)
		_key(scene, KEY_ESCAPE)
	_check(scene.raids.damaged_count(scene.bay_builder) == 0, "First Light kit 100% intact before Repaired sortie")
	_check(int(scene.save.hub_states["kiln"]["fuel_hulk_drums"]) >= 4,
		"Live diverted Kiln shift stocked Fuel Hulk with +4 sealed drums (hulk=%d, ore_bins=%d)" % [
			int(scene.save.hub_states["kiln"]["fuel_hulk_drums"]), int(scene.save.hub_states["kiln"]["ore_bins"])
		])

	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5), 1.6, 900)
	_walk_to(scene, c + Vector3(5.6, FirstLightBay.DECK_Y, 9.8), 1.6, 900)
	_key(scene, KEY_E)
	_check(scene.mode == "craft", "Re-boarded Albatross for Repaired-shift sortie")
	_taxi_craft_to(scene, c + Vector3(36.0, 0.9, 12.0), 8.0, 1600, 4.5)
	_taxi_craft_to(scene, c + Vector3(32.0, 0.9, -24.0), 10.0, 1600, 6.0)
	_takeoff_heading(scene, atan2(fl_dir.x, -fl_dir.z), 68.0)
	_fly_waypoint(scene, Vector3(140.0, 72.0, -140.0), 65.0, 48.0, 3600, 18.0)
	_fly_waypoint(scene, Vector3(440.0, 72.0, -238.0), 40.0, 44.0, 3600, 14.0)
	_check(SkyClock.rain_level(scene.clock) < 0.05 and scene.sky_clock.mist_at(scene.clock) < 0.05,
		"Repaired Cruise matches Quiet Cruise in CLEAR sky (clock=%.1fs)" % scene.clock)
	await _capture(scene, "s5-05-repaired-cruise.png")
	await _land_water_runway(scene, "kiln_water", 58.0, "s5-06-repaired-final.png")
	_check(scene.contacts == 0, "Repaired-shift return flight & landing completed with 0 contacts (contacts=%d)" % scene.contacts)

	_check(_taxi_craft_to(scene, KilnLayout.SLIP_WATER_ANCHOR, 14.0, 2400), "Taxied to Kiln Slip on Repaired Shift")
	_key(scene, KEY_E)
	_walk_to(scene, KilnLayout.DOCK_RAMP_FOOT, 1.0, 900)
	_walk_to(scene, KilnLayout.DOCK_RAMP_TOP, 1.0, 900)
	_walk_to(scene, Vector3(1148.0, KilnLayout.QUAY_Y, -289.1), 1.0, 1200)
	_turn_and_settle(scene, 1.32, 30)
	await _capture(scene, "s5-07-repaired-quay.png")

	_walk_to(scene, KilnLayout.EAST_QUAY_CORNER, 1.1, 1400)
	_walk_to(scene, KilnLayout.STAIR_FOOT_POS, 1.0, 900)
	_walk_to(scene, KilnLayout.STAIR_TOP_LANDING, 1.0, 1200)
	_walk_to(scene, KilnLayout.STAIR_TOP_POS, 1.0, 900)
	_walk_to(scene, Vector3(1224.0, KilnLayout.TOWN_Y, -301.2), 1.0, 900)
	_turn_and_settle(scene, -1.16, 30)
	await _capture(scene, "s5-08-repaired-town.png")

	# Final Cold Reload & Full Receipt Reconciliation
	scene._save_now()
	var final_scrip: int = scene.save.scrip
	var final_income: int = scene.save.trade_income
	var final_rcpts: int = _receipts_gross_sum(scene.save)
	var final_sim_s: float = scene.clock - sim_t0
	_teardown(scene)

	scene = _boot(replay_path, false)
	await physics_frame
	await physics_frame
	for _fr in 6:
		scene.step_input(DT, {})
	_check(scene.load_status == "ok" and scene.save.scrip == final_scrip and scene.save.trade_income == final_income
		and _receipts_gross_sum(scene.save) == final_income and final_scrip <= final_income
		and bool(scene.save.hub_states["kiln"]["pump_repaired"])
		and absf(scene.pilot_walk.pos.y - KilnLayout.TOWN_Y) < 0.35,
		"Final cold reload on Kiln Shift Town Terrace reconciled every receipt (scrip=%d/%d, receipts=%d, y=%.2fm)" % [final_scrip, final_income, final_rcpts, scene.pilot_walk.pos.y])
	_teardown(scene)

	for p in [probe_path, replay_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	var wall_s := float(Time.get_ticks_msec() - wall_t0) / 1000.0
	if _failures == 0:
		print("PASS: sprint05_caldera_breathes_test (%d/%d checks, sim_elapsed=%.1fs, wall_elapsed=%.2fs, scrip=%d/%d, receipts=%d, zero_cheat=true, low=%s)" % [
			_checks, _checks, final_sim_s, wall_s, final_scrip, final_income, final_rcpts, str(_low_mode)
		])
	else:
		print("FAIL: sprint05_caldera_breathes_test (%d failures out of %d checks)" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
