extends SceneTree
## Living Archipelago · Sprint 09 ("The last ferry before the mist") + Phase IV Review Suite.
## Proves:
##   Part A: Deterministic unit probes & strict BaySave validation (Branch A evening berth,
##           Branch B lee-side interchange, squall A/B contrast, consent-checked civic plots +
##           blocked primary -> safe alternate + postpone, 2-missed-shift queue board & quieted
##           machine preserving lit houses & tier + safe recovery, cold reload & 8 malformed saves).
##   Part B: Three independently earned 7-shift operating-week campaigns under equivalent initial
##           conditions & identical recorded SkyClock weather/traffic (ZERO grants, ZERO warps,
##           ZERO injected unlocks, ZERO clock jumps, ZERO direct save mutations — 100% real inputs!):
##             1) Owner-Operated Yard (Peaceful Harbour, turns away from every optional danger, Branch B)
##             2) Commuter Network (Real Skiff->Jack's & Flight->Wren's, Branch A, airborne Festival arrival,
##                interrupted busiest transfer, blocked civic plot -> safe alternate, organic 2 skipped
##                shifts + safe recovery, recurring service challenge, Post-Festival Satellite Rebuild +
##                Frontier gate + cold reload)
##             3) Heavy Freight Enterprise (Real Flight->Jack's/Wren's/Orlov, turns away from EVERY
##                chapter prompt — non-railroaded proof)
##   Part C: Quantitative 3-campaign street/account divergence comparison + Phase IV single-variable A/B.
##
## Run headless:
##   XDG_DATA_HOME="$(mktemp -d)" ./play.sh --headless --script tests/sprint09_last_ferry_week_test.gd
## Run native with 1280x720 captures:
##   XDG_DATA_HOME="$(mktemp -d)" ./play.sh --audio-driver Dummy --resolution 1280x720 \
##     --script tests/sprint09_last_ferry_week_test.gd -- --capture-dir=docs/evidence/sprint09-last-ferry/high

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayCivic = preload("res://game/bay/bay_civic.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const SkyClock = preload("res://game/sky_clock.gd")

const DT := 0.05
const IDLE_DT := 0.5
const TARGET_WEEK_SHIFTS := 7

var _capture_dir := ""
var _low_mode := false
var _probe_only := false
var _checks := 0
var _failures := 0
var _wall_t0 := 0

func _initialize() -> void:
	_wall_t0 = Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			_capture_dir = args[i + 1]
		elif args[i].begins_with("--capture-dir="):
			_capture_dir = args[i].trim_prefix("--capture-dir=")
		elif args[i] == "--low":
			_low_mode = true
		elif args[i] == "--probe-only":
			_probe_only = true
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_capture_dir))
		root.size = Vector2i(1280, 720)
	call_deferred("_run")

func _check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL [S9]: " + msg)

func _key(scene, kc: int, _frames := 2) -> void:
	scene.step_input(DT, {"keys": {kc: true}})
	scene.step_input(DT, {})

func _step_n(scene, frames: int, inp := {}, step_dt := DT) -> void:
	for _i in frames:
		scene.step_input(step_dt, inp)

func _walk_to(scene, point: Vector3, tol := 2.4, max_frames := 1400) -> bool:
	for _step in 6:
		var p: Vector3 = scene.pilot_walk.pos
		var d2 := Vector2(point.x - p.x, point.z - p.z)
		if d2.length() <= tol:
			return true
		var yaw := atan2(point.x - p.x, p.z - point.z)
		var remaining := wrapf(yaw - float(scene.pilot_walk.yaw), -PI, PI)
		var turn_guard := 0
		while absf(remaining) > 0.01 and turn_guard < 80:
			turn_guard += 1
			var turn := clampf(remaining / (PilotWalk.TURN_SPEED * DT), -1.0, 1.0)
			scene.step_input(DT, {"walk_turn": turn})
			remaining = wrapf(yaw - float(scene.pilot_walk.yaw), -PI, PI)
		var ticks := mini(max_frames, ceili(d2.length() / (PilotWalk.WALK_SPEED * DT)) + 2)
		for _t in ticks:
			scene.step_input(DT, {"walk": 1.0})
			if Vector2(point.x - scene.pilot_walk.pos.x, point.z - scene.pilot_walk.pos.z).length() <= minf(tol, 0.85):
				return true
	return Vector2(point.x - scene.pilot_walk.pos.x, point.z - scene.pilot_walk.pos.z).length() <= tol + 0.8

func _motor_to(scene, target: Vector3, radius := 4.5, max_frames := 2600) -> bool:
	for _i in max_frames:
		var offset: Vector3 = target - scene.skiff.pos
		var distance := Vector2(offset.x, offset.z).length()
		if distance < radius:
			break
		var heading_error := wrapf(atan2(offset.x, -offset.z) - float(scene.skiff.yaw), -PI, PI)
		var power := clampf(distance / 12.0, 0.25, 1.0) if absf(heading_error) < 0.45 else 0.0
		scene.step_input(DT, {"walk": power, "walk_turn": clampf(heading_error * 3.0, -1.0, 1.0), "sprint": distance > 30.0})
	for _b in 25:
		scene.step_input(DT, {})
	return Vector2(target.x - scene.skiff.pos.x, target.z - scene.skiff.pos.z).length() < radius + 3.0

func _runway_spec(rw_id: String) -> Dictionary:
	for rw in NavBeacons.RUNWAYS:
		if str(rw["id"]) == rw_id:
			return rw
	return {}

func _takeoff_heading(scene, heading: float, climb_alt := 68.0, max_ticks := 1600) -> void:
	var c0: int = scene.contacts
	for _t in max_ticks:
		var err := wrapf(heading - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.8, -1.0, 1.0)
		if scene.sim.wet:
			var aligned := absf(err) < 0.04
			var power := 1.0 if aligned else -1.0
			var nose := 0.85 if (aligned and scene.sim.speed >= 21.0) else 0.0
			scene.step_input(DT, {"power": power, "nose": nose, "turn": turn})
		else:
			if scene.sim.pos.y >= climb_alt:
				break
			var nose := clampf((climb_alt + 12.0 - scene.sim.pos.y) * 0.04 - scene.sim.vs * 0.08, 0.15, 0.85)
			scene.step_input(DT, {"power": 1.0, "nose": nose, "turn": turn})
		if scene.contacts > c0 and c0 == 0:
			c0 = scene.contacts
			printerr("  [contact diag] takeoff h=%.2f hit at pos=%s yaw=%.2f spd=%.1f" % [heading, str(scene.sim.pos), float(scene.sim.yaw), float(scene.sim.speed)])

func _fly_waypoint(scene, wp: Vector3, radius := 45.0, cruise_spd := 48.0, max_ticks := 4000, alt_tol := 22.0) -> void:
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
		scene.step_input(DT, {"power": power, "nose": nose, "turn": turn})

func _land_on_runway(scene, rw_id: String, cruise_alt := 95.0, capture_approach := "") -> void:
	var rw := _runway_spec(rw_id)
	if rw.is_empty():
		return
	var start: Vector3 = rw["start"]
	var end_p: Vector3 = rw["end"]
	if rw_id == "first_light":
		# Stay +10 m east (x = +28.0) in the wide open First Light water lane, well clear of Wharf T-head (x = +6.8) under any crosswind!
		start += Vector3(10.0, 0.0, 0.0)
		end_p += Vector3(10.0, 0.0, 0.0)
	var flat_dir := Vector3(end_p.x - start.x, 0.0, end_p.z - start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	var high_fix := start - dir * 380.0 + Vector3(0.0, cruise_alt, 0.0)
	var final_fix := start - dir * 290.0 + Vector3(0.0, 14.0, 0.0)
	_fly_waypoint(scene, high_fix, 44.0, 40.0, 4500, 22.0)
	_fly_waypoint(scene, final_fix, 24.0, 22.0, 2400, 22.0)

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
		if not capture_approach.is_empty() and not captured_app and along >= -35.0 and scene.sim.pos.y <= 18.0:
			captured_app = true
			if not _capture_dir.is_empty():
				var abs_dir := ProjectSettings.globalize_path(_capture_dir)
				DirAccess.make_dir_recursive_absolute(abs_dir)
				for _f in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				_check(img != null and img.save_png(abs_dir.path_join(capture_approach)) == OK, "Captured " + capture_approach)
		if scene.sim.wet:
			if not capture_approach.is_empty() and not captured_app and not _capture_dir.is_empty():
				captured_app = true
				var abs_dir2 := ProjectSettings.globalize_path(_capture_dir)
				DirAccess.make_dir_recursive_absolute(abs_dir2)
				for _f2 in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				var img2 := root.get_texture().get_image()
				_check(img2 != null and img2.save_png(abs_dir2.path_join(capture_approach)) == OK, "Captured " + capture_approach)
			break
		var target_y := lerpf(12.0, 0.9, clampf((along + 280.0) / 160.0, 0.0, 1.0))
		var nose := 0.22 if scene.sim.pos.y < 5.0 else clampf((target_y - float(scene.sim.pos.y)) * 0.06 - float(scene.sim.vs) * 0.16, -0.55, 0.60)
		var power := -1.0 if float(scene.sim.speed) >= 15.0 else 0.25
		scene.step_input(DT, {"power": power, "nose": nose, "turn": turn})
	for _t in 360:
		var rel_w: Vector3 = scene.sim.pos - start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var lat_w := rel_w.x * right.x + rel_w.z * right.z
		var aim_w := start + dir * clampf(along_w + 45.0, 0.0, rw_len + 20.0) - right * clampf(lat_w * 1.15, -18.0, 18.0)
		var err := wrapf(atan2(aim_w.x - scene.sim.pos.x, -(aim_w.z - scene.sim.pos.z)) - float(scene.sim.yaw), -PI, PI)
		scene.step_input(DT, {"power": -1.0, "nose": 0.0, "turn": clampf(err * 2.0, -1.0, 1.0)})
		if scene.sim.speed <= 3.5:
			break

func _taxi_to(scene, target: Vector3, stop_radius := 24.0, max_speed := 4.8, max_ticks := 2400) -> void:
	var c0: int = scene.contacts
	for _t in max_ticks:
		var dx := target.x - float(scene.sim.pos.x)
		var dz := target.z - float(scene.sim.pos.z)
		var dist := Vector2(dx, dz).length()
		if dist <= stop_radius and float(scene.sim.speed) <= max_speed:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 3.0, -1.0, 1.0)
		var want_spd := 0.0 if dist <= stop_radius else (clampf(dist * 0.28, 3.0, 11.0) if absf(err) < 0.35 else 0.0)
		var power := 0.8 if float(scene.sim.speed) < want_spd else -1.0
		scene.step_input(DT, {"power": power, "nose": 0.0, "turn": turn})
		if scene.contacts > c0 and c0 == 0:
			c0 = scene.contacts
			printerr("  [contact diag] taxi to %s hit at pos=%s yaw=%.2f spd=%.1f" % [str(target), str(scene.sim.pos), float(scene.sim.yaw), float(scene.sim.speed)])
	for _b in 40:
		if float(scene.sim.speed) <= max_speed:
			break
		scene.step_input(DT, {"power": -1.0, "nose": 0.0, "turn": 0.0})

func _face_point(scene, target_pos: Vector3) -> void:
	## Turns aviator strictly via ordinary walk_turn input & settles unmodified 3rd-person player camera!
	var p: Vector3 = scene.pilot_walk.pos
	var yaw := atan2(target_pos.x - p.x, -(target_pos.z - p.z))
	var rem := wrapf(yaw - float(scene.pilot_walk.yaw), -PI, PI)
	var guard := 0
	while absf(rem) > 0.015 and guard < 100:
		guard += 1
		var turn := clampf(rem / (PilotWalk.TURN_SPEED * DT), -1.0, 1.0)
		scene.step_input(DT, {"walk_turn": turn})
		rem = wrapf(yaw - float(scene.pilot_walk.yaw), -PI, PI)
	_step_n(scene, 36)

func _snap_player_view(scene, filename: String) -> void:
	## Captures the 100% UNMODIFIED live player camera — zero drone overrides or transform hacks!
	if _capture_dir.is_empty():
		return
	var abs_dir := ProjectSettings.globalize_path(_capture_dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	for _f in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img != null and img.save_png(abs_dir.path_join(filename)) == OK, "Captured unmodified player view " + filename)

func _build(scene, world_pos: Vector3, kit_id: String, _yaw := 0.0) -> bool:
	var pieces := KitCatalog.all_pieces()
	var slot := pieces.find(KitCatalog.get_piece(kit_id))
	if slot < 0:
		return false
	var prev_count: int = scene.bay_builder.placed.size()
	var page_count := ceili(float(pieces.size()) / 10.0)
	var page := int(scene.build_idx / 10)
	if not scene.build_mode:
		_key(scene, KEY_B)
	for _i in posmod(int(slot / 10) - page, page_count):
		_key(scene, KEY_TAB)
	_key(scene, KEY_0 if slot % 10 == 9 else KEY_1 + slot % 10)
	var aim := InputEventMouseMotion.new()
	aim.position = scene.cam.unproject_position(world_pos)
	scene._unhandled_input(aim)
	_key(scene, KEY_F)
	var ok: bool = scene.bay_builder.placed.size() > prev_count
	if not ok:
		printerr("  [build diag] %s at %s failed (flash='%s', pos=%s, res=%s)" % [kit_id, str(world_pos), str(scene.flash_text), str(scene.pilot_walk.pos), str(scene.save.resources)])
	if scene.build_mode:
		_key(scene, KEY_B)
	return ok

func _wait_real_daylight(scene, min_hr := 8.0, max_hr := 16.5) -> void:
	if _capture_dir.is_empty():
		return
	for i in 2400:
		var hr: float = scene.sky_clock.hour_at(scene.clock)
		if hr >= min_hr and hr <= max_hr:
			break
		if i % 24 == 0:
			_handle_raid_if_active(scene)
		scene.step_input(IDLE_DT, {})

func _wait_ai_fleet_done(scene, craft_id := "moth", max_ticks := 1400) -> void:
	for _t in max_ticks:
		scene.step_input(DT, {})
		if not scene.fleet.is_craft_ai_locked(scene.save, craft_id):
			break

func _wait_visitor_docked(scene, max_ticks := 1200) -> void:
	for i in max_ticks:
		if scene.visitors.visitor_state == "docked":
			break
		if i % 48 == 0:
			_handle_raid_if_active(scene)
		scene.step_input(DT, {})

func _run_moth_jacks_timber_haul(scene) -> void:
	var sv = scene.save
	if int(sv.resources.get("rope", 0)) < 1:
		_restock_beach_and_craft(scene, 0, 0, 3)
	_key(scene, KEY_G)
	_key(scene, KEY_9)  # Dispatch Moth -> Barnacle Jack's (1 Rope -> +4 Driftwood)
	if not scene.fleet.is_craft_ai_locked(sv, "moth"):
		printerr("  [moth diag] dispatch failed: flash='%s' rope=%d scrip=%d fuel=%d j_lots=%s" % [
			str(scene.flash_text), int(sv.resources.get("rope", 0)), int(sv.scrip), int(sv.fuel_drums),
			str((sv.hub_states.get("jacks", {}) as Dictionary).get("timber_lots", "?"))])
	_key(scene, KEY_ESCAPE)
	_wait_ai_fleet_done(scene, "moth", 1400)

func _handle_raid_if_active(scene) -> void:
	if scene.raids != null and str(scene.raids.state) in ["warning", "raid"]:
		# Pay tribute cleanly if a Corsair warning sounds while tending wharf on foot (ordinary [U] key!)
		_key(scene, KEY_U)

func _advance_to_shift_real(scene, want_shift: int, keep_fed: bool) -> void:
	## Advances exclusively via real scene.step_input(IDLE_DT, {}) with ZERO direct clock jumps or save mutations!
	var guard := 0
	while int(scene.save.shift_index) < want_shift and guard < 18000:
		guard += 1
		if guard % 24 == 0:
			_handle_raid_if_active(scene)
		if keep_fed and guard % 16 == 0:
			var need_m: int = maxi(2, scene.save.residents.size() + 1)
			if int(scene.save.tavern_meals) < need_m:
				if int(scene.save.fish_baskets) >= 1 and scene.visitors.has_reachable_tavern(scene.bay_builder):
					_key(scene, KEY_T)
					_key(scene, KEY_O)
					_key(scene, KEY_ESCAPE)
				elif scene.visitors.fish_seller_state == "docked" and int(scene.save.fish_seller_stock) > 0:
					_key(scene, KEY_T)
					if int(scene.save.scrip) >= 14:
						_key(scene, KEY_9)
					elif int(scene.save.resources.get("driftwood", 0)) >= 2:
						_key(scene, KEY_0)
					_key(scene, KEY_O)
					_key(scene, KEY_ESCAPE)
		scene.step_input(IDLE_DT, {})

func _new_isolated_bay(save_name: String) -> Node:
	var p := "user://" + save_name
	var abs_p := ProjectSettings.globalize_path(p)
	if FileAccess.file_exists(abs_p):
		DirAccess.remove_absolute(abs_p)
	var scene = Bay.instantiate()
	scene.save_path = p
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.step_input(0.0, {})
	return scene

func _dispose_bay(scene: Node) -> void:
	if scene != null and is_instance_valid(scene):
		if scene.get_parent() != null:
			scene.get_parent().remove_child(scene)
		scene.free()

# ------------------------------------------------------------------------------------------------
# PART A — DETERMINISTIC UNIT & STRICT SAVE VALIDATION PROBES
# ------------------------------------------------------------------------------------------------
func _run_part_a_probes() -> void:
	var scene = _new_isolated_bay("test-s9-probe.json")
	var c := FirstLightBay.CENTER
	var sv = scene.save

	# Minimal deterministic probe fixture (unit probes only; Part B is 100% zero-cheat ordinary play!)
	sv.resources["driftwood"] = 18
	sv.resources["scrap"] = 12
	sv.resources["planks"] = 14
	sv.resources["rope"] = 10
	sv.resources["fittings"] = 10
	sv.resources["brass"] = 4
	sv.scrip = 80
	sv.trade_income = 80
	sv.record_receipt("first_light", "Unit Probe Buyer", {"planks": 4}, 80, sv.clock, "probe_seed_80")
	sv.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "warehouse_depot", "hangar_slip"])
	# Build probe structures via BayBuilder directly in Part A unit probe (Part B uses 100% real build mode + mouse aim!)
	var _p1: Dictionary = scene.bay_builder.place_piece("workbench_shed", c + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, sv)
	var _p2: Dictionary = scene.bay_builder.place_piece("fuel_pump_dock", c + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), 0.0, false, sv)
	var _p3: Dictionary = scene.bay_builder.place_piece("crane_davit", c + Vector3(-6.0, FirstLightBay.BEACH_Y, 64.5), 0.0, false, sv)
	var _p4: Dictionary = scene.bay_builder.place_piece("crew_bunkhouse", c + Vector3(2.2, FirstLightBay.DECK_Y, 36.0), 0.0, false, sv)
	var _p5: Dictionary = scene.bay_builder.place_piece("tavern_hall", c + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, sv)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	scene.visitors.hire_next_resident(sv, scene.bay_builder)  # Maren
	scene.visitors.hire_next_resident(sv, scene.bay_builder)  # Tomas
	scene.visitors.evaluate_tier(sv, scene.bay_builder, scene.bay)
	scene.step_input(DT, {})
	_check(sv.tier == "seaplane_wharf" and not _p1.is_empty() and not _p2.is_empty() and not _p3.is_empty() and not _p4.is_empty() and not _p5.is_empty(),
		"Part A: Probe harbour built & promoted to Seaplane Wharf")

	# A1. Branch A rested-pilot enforcement & Squall Wind-Hold vs Branch B A/B contrast
	sv.residents[0]["short_shift"] = true
	sv.residents[1]["short_shift"] = true
	var r_tired: Dictionary = scene.civic.commit_or_run_evening_berth(sv, scene.bay_builder, scene.visitors, scene.clock)
	_check(not bool(r_tired["ok"]), "Part A1: Branch A refuses when no rested pilot is available")
	sv.residents[0]["short_shift"] = false
	sv.residents[1]["short_shift"] = false

	var cmp_sq: Dictionary = BayCivic.compare_evening_branches(530.0)
	_check(bool(cmp_sq["squall_active"]) and not bool(cmp_sq["branch_a_open"]) and bool(cmp_sq["branch_b_open"]),
		"Part A1: Squall A/B contrast holds Branch A exposed plane while keeping Branch B sheltered interchange open")
	var r_sq: Dictionary = scene.civic.commit_or_run_evening_berth(sv, scene.bay_builder, scene.visitors, 530.0)
	_check(not bool(r_sq["ok"]) and bool(r_sq.get("wind_held", false)), "Part A1: Branch A honours open-sea squall wind-hold")

	# 3 shift-bounded timed Branch A rotations + pilot lock + same-shift refusal + idempotent op_id guard
	var bud0: int = int(BayCivic.ensure_state(sv)["collective_budget"])
	scene.clock = 160.0
	sv.clock = 160.0
	var r_a1: Dictionary = scene.civic.commit_or_run_evening_berth(sv, scene.bay_builder, scene.visitors, 160.0, "op_ev_1")
	var r_a1_dup: Dictionary = scene.civic.commit_or_run_evening_berth(sv, scene.bay_builder, scene.visitors, 160.0, "op_ev_1")
	var cs_a: Dictionary = BayCivic.ensure_state(sv)
	var ev_pid1: String = str(cs_a["evening_pilot_id"])
	var busy_during: Dictionary = BayVisitors.active_flight_pilot_ids(sv)
	var free_during: Array[String] = BayFleet.free_pilot_ids(sv)
	_check(bool(r_a1["ok"]) and bool(r_a1.get("in_transit", false)) and bool(r_a1_dup["ok"])
		and float(cs_a["evening_duty_left_s"]) > 0.0 and busy_during.has(ev_pid1) and not (ev_pid1 in free_during),
		"Part A1: Branch A rotation 1 launched timed crossing & genuinely locked pilot %s out of Fleet/Rigging" % ev_pid1)
	var r_a_mid_ref: Dictionary = scene.civic.commit_or_run_evening_berth(sv, scene.bay_builder, scene.visitors, 165.0)
	var r_dec_mid: Dictionary = scene.civic.decline_evening_crossing(sv)
	var r_lee_mid: Dictionary = scene.civic.commission_or_trade_lee_interchange(sv, scene.bay_builder, 165.0)
	sv.clock = scene.clock
	_check(not bool(r_a_mid_ref["ok"]) and not bool(r_dec_mid["ok"]) and not bool(r_lee_mid["ok"])
		and BaySave.new().restore(sv.record()),
		"Part A1: Branch A refused overlapping dispatch, mid-transit Decline [3], & mid-transit Lee [2] preserving save validity")
	_step_n(scene, 300)  # 15 s -> settles 14 s crossing
	_check(int(cs_a["evening_rotations"]) == 1 and float(cs_a["evening_duty_left_s"]) == 0.0
		and int(cs_a["collective_budget"]) == bud0 - 10
		and not BayVisitors.active_flight_pilot_ids(sv).has(ev_pid1) and (ev_pid1 in BayFleet.free_pilot_ids(sv)),
		"Part A1: Branch A rotation 1 arrived, credited fare, lit window & released pilot %s" % ev_pid1)
	var r_same_sh: Dictionary = scene.civic.commit_or_run_evening_berth(sv, scene.bay_builder, scene.visitors, scene.clock)
	_check(not bool(r_same_sh["ok"]), "Part A1: Branch A refused same-shift spam (1 honoured evening crossing per shift)")
	# Shift 1 -> Rotation 2
	sv.shift_index = 1
	var r_a2: Dictionary = scene.civic.commit_or_run_evening_berth(sv, scene.bay_builder, scene.visitors, scene.clock, "op_ev_2")
	_step_n(scene, 300)
	# Shift 2 -> Rotation 3 -> opens Timetable & Harbour Festival!
	sv.shift_index = 2
	var r_a3: Dictionary = scene.civic.commit_or_run_evening_berth(sv, scene.bay_builder, scene.visitors, scene.clock, "op_ev_3")
	_step_n(scene, 300)
	_check(bool(r_a2["ok"]) and bool(r_a3["ok"]) and int(cs_a["evening_rotations"]) == 3
		and int(cs_a["lit_windows"]) == 3 and bool(cs_a["timetable_open"]) and bool(cs_a["festival_active"])
		and int(cs_a["collective_budget"]) == BayCivic.COLLECTIVE_MAX_BUDGET - 10
		and str((sv.chapters.get("last_ferry_mist", {}) as Dictionary).get("state", "")) == "complete"
		and str((sv.chapters.get("last_ferry_mist", {}) as Dictionary).get("method", "")) == "evening_berth",
		"Part A1: 3 shift-paced Branch A rotations opened timetable, lit 3 windows, bounded purse & launched Festival")
	_check(sv.trade_income == sv.total_receipts_gross() and sv.scrip <= sv.trade_income,
		"Part A1: Trade receipts reconcile exactly after Branch A commuter fares")

	# A2. Consent-checked Civic Growth Plot: Unoffered Refusal -> Primary Blocked -> Safe Alternate -> Mid-Build Tracking -> Overlap Refusal
	var nav_g = scene.visitors.nav_graph
	_check(BayCivic.built_pavilions_count(sv) == 0, "Part A2: Zero civic pavilions auto-built before explicit consent")
	var rp_unof: Dictionary = scene.civic.respond_civic_plot("south_terrace", "accept_primary", sv, scene.bay_builder, nav_g, scene.clock)
	_check(not bool(rp_unof["ok"]) and "not been proposed" in str(rp_unof.get("reason", "")).to_lower(),
		"Part A2: Unoffered civic plot refused cleanly (%s)" % str(rp_unof.get("reason", "")))
	var blk_rec: Dictionary = scene.bay_builder.place_piece("pylon_post", BayCivic.plot_world_pos("west_promenade", false), 0.0, false, sv)
	var blk_ok: bool = not blk_rec.is_empty()
	_check(blk_ok, "Part A2: Placed player structure squarely on west_promenade primary plot")
	var rp_blk: Dictionary = scene.civic.respond_civic_plot("west_promenade", "accept_primary", sv, scene.bay_builder, nav_g, scene.clock)
	_check(not bool(rp_blk["ok"]) and bool(rp_blk.get("blocked", false)) and "Pylon" in str(rp_blk.get("blocked_by", "")),
		"Part A2: Primary civic plot refused cleanly when occupied by player Pylon (%s)" % str(rp_blk.get("reason", "")))
	var rp_alt: Dictionary = scene.civic.respond_civic_plot("west_promenade", "accept_alternate", sv, scene.bay_builder, nav_g, scene.clock)
	_check(bool(rp_alt["ok"]) and bool(rp_alt.get("use_alternate", false))
		and scene.civic.next_actionable_plot_id(sv) == "west_promenade",
		"Part A2: Safe Alternate civic plot accepted & next_actionable_plot_id kept tracking active building plot")
	var ov_mid: Dictionary = scene.bay_builder.can_place(KitCatalog.get_piece("pylon_post"), BayCivic.plot_world_pos("west_promenade", true), false, sv.resources, sv.unlocked_blueprints, sv)
	_check(not bool(ov_mid["ok"]) and "Civic" in str(ov_mid.get("reason", "")),
		"Part A2: BayBuilder refused placing kit piece on top of building Civic Pavilion (%s)" % str(ov_mid.get("reason", "")))
	_step_n(scene, 240)
	_check(BayCivic.built_pavilions_count(sv) == 1
		and str((cs_a["civic_plots"]["west_promenade"] as Dictionary).get("status", "")) == "built",
		"Part A2: Safe Alternate civic pavilion finished after visible build interval")
	var rp_post: Dictionary = scene.civic.respond_civic_plot("south_terrace", "postpone", sv, scene.bay_builder, nav_g, scene.clock)
	_check(bool(rp_post["ok"]) and str((cs_a["civic_plots"]["south_terrace"] as Dictionary).get("status", "")) == "postponed",
		"Part A2: Second offered civic plot postponed cleanly with zero charge")

	# A3. 2-Missed-Shift Queue Board + Quieted Crane + Quieted Cableway Red Lantern & HUD Warning + Safe Recovery
	sv.settled_households.append({"id": str(sv.residents[0]["id"]), "name": str(sv.residents[0]["name"]), "role": str(sv.residents[0].get("role", "Rigging")), "job": str(sv.residents[0].get("job", "rigging")), "settled_shift": 0, "basket_due_shift": 2, "building_id": ""})
	sv.residents[0]["settled"] = true
	sv.shift_index = 4
	sv.served_shifts_streak = 0
	sv.missed_shifts_streak = 2
	var qmsg := BayCivic.sync_shift_rollover(sv, scene.bay_builder, scene.clock)
	var qids := BayCivic.quieted_endpoint_ids(sv)
	_check(not qmsg.is_empty() and bool(cs_a["queue_board_up"]) and not str(cs_a["quieted_piece_id"]).is_empty() and qids.size() == 1,
		"Part A3: 2 missed shifts raised Harbour Queue Board & quieted 1 operational machine (%s)" % str(cs_a["quieted_label"]))
	var q_crane_eid: String = str(qids.keys()[0])
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, sv, scene.sky_harbour)
	# Connect a real cableway touching the quieted crane (6 m from bay_dw_beach -> crane -> workbench!) so we verify red lamp + QUIETED HUD warning!
	sv.cable_spools = 2
	var _qlnk: Dictionary = scene.logistics.add_link("node:bay_dw_beach", q_crane_eid, sv)
	var _qlnk2: Dictionary = scene.logistics.add_link(q_crane_eid, "piece:" + str(_p1["id"]), sv)
	_check(bool(_qlnk.get("ok", false)) and bool(_qlnk2.get("ok", false)), "Part A3: Rigged real cableway across quieted crane")
	if scene.logistics.crane_states.has(q_crane_eid):
		scene.logistics.node_buffers[q_crane_eid] = ["driftwood"]
		var deliv_pre: int = scene.logistics.delivered_total
		var qsum: Dictionary = scene.logistics.step(1.0, scene.clock, sv, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0, qids)
		var q_lamp_red := false
		for lid_k in scene.logistics._link_nodes:
			var vn_d: Dictionary = scene.logistics._link_nodes[lid_k]
			var larr: Array = vn_d.get("lanterns", [])
			if not larr.is_empty() and (larr[0] as MeshInstance3D).material_override == scene.logistics._idle_lamp_mat:
				q_lamp_red = true
		scene._logistics_summary = qsum
		scene._update_hud(0.0)
		var hud_q_shown: bool = scene.cockpit_hud != null and scene.cockpit_hud.logistics_badge != null and scene.cockpit_hud.logistics_badge.visible and "QUIETED" in scene.cockpit_hud.logistics_badge.text
		_check(str((scene.logistics.crane_states[q_crane_eid] as Dictionary).get("status", "")).begins_with("QUIETED")
			and scene.logistics.delivered_total == deliv_pre and q_lamp_red and "QUIETED" in str(qsum.get("warning", "")) and hud_q_shown,
			"Part A3: Quieted crane halted deliveries, switched cableway lamp red & displayed QUIETED HUD badge (%s)" % (scene.cockpit_hud.logistics_badge.text if hud_q_shown else str(qsum.get("warning", ""))))
	_check(sv.tier == "seaplane_wharf" and sv.settled_households.size() == 1,
		"Part A3: Earned harbour title & settled household preserved intact during missed-shift reversal")
	sv.shift_index = 5
	sv.missed_shifts_streak = 0
	sv.served_shifts_streak = 1
	var rmsg := BayCivic.sync_shift_rollover(sv, scene.bay_builder, scene.clock)
	_check("reopened" in rmsg and not bool(cs_a["queue_board_up"]) and str(cs_a["quieted_piece_id"]).is_empty()
		and int(cs_a["recoveries_count"]) == 1,
		"Part A3: Serving next shift lowered Queue Board & automatically reopened quieted machine")
	if scene.logistics.crane_states.has(q_crane_eid):
		# Verify reopened crane clears QUIETED status & amber HUD badge even when nearby buffers are empty!
		scene.logistics.node_buffers.clear()
		var qsum_rec: Dictionary = scene.logistics.step(1.0, scene.clock, sv, "", Vector3.ZERO, 1.0, {}, scene.bay_builder, 0.0, BayCivic.quieted_endpoint_ids(sv))
		scene._logistics_summary = qsum_rec
		scene._update_hud(0.0)
		var rec_st := str((scene.logistics.crane_states[q_crane_eid] as Dictionary).get("status", ""))
		var rec_hud: String = str(scene.cockpit_hud.logistics_badge.text) if (scene.cockpit_hud != null and scene.cockpit_hud.logistics_badge != null) else ""
		_check(not rec_st.begins_with("QUIETED") and not ("QUIETED" in str(qsum_rec.get("warning", ""))) and not ("QUIETED" in rec_hud),
			"Part A3: Reopened idle crane clears stale QUIETED status & HUD warning (status=%s hud=%s)" % [rec_st, rec_hud])

	# A3b. Frontier Gate + Wharf Delivery Proximity + Non-Destructive [8] Cycling!
	# Stream a deterministic Frontier Island outpost chunk to verify real locked vs unlocked outpost claim!
	var fr_isl_pos: Vector3 = Vector3.ZERO
	for fcx in range(-12, 13):
		if fr_isl_pos != Vector3.ZERO:
			break
		for fcz in range(-12, 13):
			if not ProcgenFrontier.is_frontier_chunk(fcx, fcz):
				continue
			var fsp := ProcgenFrontier.describe_chunk(fcx, fcz)
			if str(fsp.get("poi", "")) == "outpost":
				fr_isl_pos = (fsp["dock_pos"] as Vector3) * Vector3(1, 0, 1)
				break
	_check(fr_isl_pos != Vector3.ZERO, "Part A3b: Located deterministic Frontier Island chunk for unlock gate check")
	if fr_isl_pos != Vector3.ZERO and scene.frontier != null and scene.frontier_content != null:
		scene.frontier.update_streaming(fr_isl_pos, true)
		var fr_ref: Dictionary = scene.frontier_content.interact_f(fr_isl_pos, 140.0, sv, false)
		_check(not bool(fr_ref.get("ok", false)) and "Post-Festival" in str(fr_ref.get("reason", "")),
			"Part A3b: Frontier Island claim refused while frontier_unlocked == false (%s)" % str(fr_ref.get("reason", "")))
	sv.resources["planks"] = maxi(int(sv.resources["planks"]), 8)
	sv.resources["scrap"] = maxi(int(sv.resources["scrap"]), 4)
	var sat_far: Dictionary = scene.civic.advance_ambition(sv, scene.bay_builder, scene.clock, c + Vector3(0.0, FirstLightBay.BEACH_Y, 78.0))
	_check(not bool(sat_far["ok"]) and "Wharf" in str(sat_far.get("reason", "")),
		"Part A3b: Satellite Works batch refused remote teleport from back beach (%s)" % str(sat_far.get("reason", "")))
	var sat_wharf_p := c + Vector3(0.0, FirstLightBay.DECK_Y, 18.0)
	scene.civic.advance_ambition(sv, scene.bay_builder, scene.clock, sat_wharf_p)
	var cyc_mid: Dictionary = scene.civic.choose_or_cycle_ambition(sv)
	_check(not bool(cyc_mid["ok"]) and int(cs_a["ambition_progress"]) == 1,
		"Part A3b: Refused cycling [8] mid-ambition after committed materials delivered (1/3)")
	for _sb in 2:
		scene.civic.advance_ambition(sv, scene.bay_builder, scene.clock, sat_wharf_p)
	var cyc_after: Dictionary = scene.civic.choose_or_cycle_ambition(sv)
	_check(bool(cs_a["ambition_complete"]) and bool(cs_a["frontier_unlocked"]) and not bool(cyc_after["ok"]),
		"Part A3b: Completed Satellite Rebuild unlocked Frontier & refused destructive [8] cycle wipe")
	if fr_isl_pos != Vector3.ZERO and scene.frontier_content != null:
		sv.resources["planks"] = maxi(int(sv.resources["planks"]), 4)
		sv.resources["fittings"] = maxi(int(sv.resources["fittings"]), 3)
		sv.resources["brass"] = maxi(int(sv.resources["brass"]), 3)
		var fr_ok: Dictionary = scene.frontier_content.interact_f(fr_isl_pos, 140.0, sv, false)
		_check(bool(fr_ok.get("ok", false)), "Part A3b: Frontier Island claim succeeded cleanly once frontier_unlocked == true")

	# A4. Branch B (Lee-Side Interchange) + Split Walkable Bounds + 3/3 Same-Shift Trades + 4th-Lot Refusal + Builder Overlap!
	var scene_b = _new_isolated_bay("test-s9-probe-b.json")
	var sv_b = scene_b.save
	sv_b.resources["planks"] = 12
	sv_b.resources["fittings"] = 4
	sv_b.resources["rope"] = 8
	var r_b1: Dictionary = scene_b.civic.commission_or_trade_lee_interchange(sv_b, scene_b.bay_builder, scene_b.clock)
	var r_b_dec_mid: Dictionary = scene_b.civic.decline_evening_crossing(sv_b)
	_check(bool(r_b1["ok"]) and not bool(r_b_dec_mid["ok"]) and sv_b.resources["planks"] == 8 and sv_b.resources["fittings"] == 2 and sv_b.resources["rope"] == 6
		and str(BayCivic.ensure_state(sv_b)["lee_build_state"]) == "building" and BaySave.new().restore(sv_b.record()),
		"Part A4: Branch B deducted exact 4 Planks, 2 Fittings, 2 Rope, refused mid-build Decline [3] & stayed save-valid")
	scene_b.step_input(DT, {})
	var err_sb: Error = sv_b.save_file(scene_b.save_path)
	_check(err_sb == OK, "Part A4: Mid-build Lee Interchange save serialized cleanly")
	_dispose_bay(scene_b)
	var scene_b2 = Bay.instantiate()
	scene_b2.save_path = "user://test-s9-probe-b.json"
	scene_b2.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene_b2)
	scene_b2.step_input(0.0, {})
	_check(scene_b2.load_status == "ok" and str(BayCivic.ensure_state(scene_b2.save)["lee_build_state"]) == "building"
		and not scene_b2.last_return_brief.is_empty(),
		"Part A4: Mid-build Lee Interchange survived cold reload & displayed Return Brief (%s)" % scene_b2.last_return_brief)
	_step_n(scene_b2, 260)
	var cs_b2: Dictionary = BayCivic.ensure_state(scene_b2.save)
	var lee_floor := FirstLightBay.walkable_floor(BayCivic.LEE_INTERCHANGE_POS)
	var gang_ok := FirstLightBay.surface_name(c + Vector3(5.5, FirstLightBay.DECK_Y, 29.5)) == "Lee Interchange Gangway"
	var air_beside := FirstLightBay.walkable_floor(c + Vector3(5.5, FirstLightBay.DECK_Y, 27.0)) < -100.0
	_check(str(cs_b2["lee_build_state"]) == "built" and bool(cs_b2["festival_active"]) and bool(cs_b2["timetable_open"])
		and absf(lee_floor - FirstLightBay.DECK_Y) < 0.05 and gang_ok and air_beside,
		"Part A4: Branch B finished, split walkable Gangway/Pier exactly & rejected open sea air beside gangway")
	var lee_ov: Dictionary = scene_b2.bay_builder.can_place(KitCatalog.get_piece("pylon_post"), BayCivic.LEE_INTERCHANGE_POS, false, {"driftwood": 4, "scrap": 4, "planks": 4, "rope": 4}, [], scene_b2.save)
	_check(not bool(lee_ov["ok"]) and "Lee" in str(lee_ov.get("reason", "")),
		"Part A4: BayBuilder refused overlapping built Lee-Side Interchange Pier")
	# Execute ALL 3/3 Sheltered Lee Crossing Market trades in the SAME shift with default op_id (proving zero op_id collision!)
	var r_bm1: Dictionary = scene_b2.civic.commission_or_trade_lee_interchange(scene_b2.save, scene_b2.bay_builder, 530.0)
	var r_bm2: Dictionary = scene_b2.civic.commission_or_trade_lee_interchange(scene_b2.save, scene_b2.bay_builder, 531.0)
	var r_bm3: Dictionary = scene_b2.civic.commission_or_trade_lee_interchange(scene_b2.save, scene_b2.bay_builder, 532.0)
	var r_bm4: Dictionary = scene_b2.civic.commission_or_trade_lee_interchange(scene_b2.save, scene_b2.bay_builder, 533.0)
	_check(bool(r_bm1["ok"]) and bool(r_bm2["ok"]) and bool(r_bm3["ok"]) and not bool(r_bm4["ok"])
		and int(cs_b2["lee_market_stock"]) == 0 and scene_b2.save.scrip == 54 and scene_b2.save.trade_income == 54
		and scene_b2.save.total_receipts_gross() == 54 and scene_b2.save.resources["planks"] == 5 and scene_b2.save.resources["rope"] == 3,
		"Part A4: All 3/3 same-shift Lee Market lots traded during squall (54s == receipts) & 4th lot refused cleanly")
	print("PHASE4_AB_COMPARE: squall_clock=530s BranchA_evening_plane=%s (wind_held=%s) vs BranchB_lee_interchange=%s (3_lots_scrip=+54)" % [
		str(r_sq["ok"]), str(r_sq.get("wind_held", false)), str(r_bm1["ok"]),
	])
	_dispose_bay(scene_b2)

	# A4b. Complete 4-Stage Paired-Reference Cold-Reload Parity Probe (SPRINTS.md:95):
	#   Stage 1: Mid-Branch-A crossing (pre-receipt) | Stage 2: Post-receipt Branch A (+step forward)
	#   Stage 3: Mid-Branch-B Lee build              | Stage 4: Post-trade Lee Market (+2nd trade)
	var par_ref = _new_isolated_bay("test-s9-par-ref.json")
	var par_rel = _new_isolated_bay("test-s9-par-rel.json")
	for ps in [par_ref, par_rel]:
		ps.save.resources["planks"] = 10
		ps.save.resources["fittings"] = 4
		ps.save.resources["rope"] = 6
		ps.save.scrip = 40
		ps.save.trade_income = 40
		ps.save.record_receipt("first_light", "Parity Seed", {"planks": 2}, 40, 100.0, "par_seed")
		ps.save.unlocked_blueprints.assign(["crew_bunkhouse", "tavern_hall"])
		ps.bay_builder.place_piece("fuel_pump_dock", c + Vector3(0.0, FirstLightBay.DECK_Y, 5.5), 0.0, false, ps.save)
		ps.bay_builder.place_piece("crew_bunkhouse", c + Vector3(2.2, FirstLightBay.DECK_Y, 36.0), 0.0, false, ps.save)
		ps.visitors.rebuild_nav_graph(ps.bay, ps.bay_builder)
		ps.visitors.hire_next_resident(ps.save, ps.bay_builder)
		ps.clock = 150.0
		ps.save.clock = 150.0
		ps.civic.commit_or_run_evening_berth(ps.save, ps.bay_builder, ps.visitors, 150.0, "par_ev_1")
		_step_n(ps, 80)  # Stage 1: Mid-crossing (4.0 s elapsed, 10.0 s left, pre-receipt!)
	par_rel.save.clock = par_rel.clock
	_check(par_rel.save.save_file(par_rel.save_path) == OK, "Part A4b (Stage 1): Saved mid-crossing pre-receipt parity snapshot")
	_dispose_bay(par_rel)
	var par_rel2 = Bay.instantiate()
	par_rel2.save_path = "user://test-s9-par-rel.json"
	par_rel2.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(par_rel2)
	par_rel2.step_input(0.0, {})
	_step_n(par_ref, 240)
	_step_n(par_rel2, 240)
	var ref_cs: Dictionary = BayCivic.ensure_state(par_ref.save)
	var rel_cs: Dictionary = BayCivic.ensure_state(par_rel2.save)
	var ref_rids: Array[String] = []
	var rel_rids: Array[String] = []
	for rc in par_ref.save.trade_receipts:
		ref_rids.append(str((rc as Dictionary).get("id", "")))
	for rc in par_rel2.save.trade_receipts:
		rel_rids.append(str((rc as Dictionary).get("id", "")))
	_check(par_rel2.load_status == "ok" and par_rel2.save.scrip == par_ref.save.scrip
		and par_rel2.save.trade_income == par_ref.save.trade_income
		and par_rel2.save.total_receipts_gross() == par_ref.save.total_receipts_gross()
		and rel_rids == ref_rids and par_rel2.save.tier == par_ref.save.tier
		and absf(float(par_rel2.save.shift_next_clock) - float(par_ref.save.shift_next_clock)) < 0.05
		and str(rel_cs["evening_pilot_id"]) == str(ref_cs["evening_pilot_id"])
		and int(rel_cs["evening_rotations"]) == int(ref_cs["evening_rotations"])
		and int(rel_cs["lit_windows"]) == int(ref_cs["lit_windows"]),
		"Part A4b (Stage 1): Mid-crossing pre-receipt cold reload matched uninterrupted reference exactly (scrip=%d, rids=%s)" % [par_rel2.save.scrip, str(rel_rids)])
	# Stage 2: Post-receipt cold reload + step forward verifying zero duplicate credit & exact shift/receipt parity!
	par_rel2.save.clock = par_rel2.clock
	_check(par_rel2.save.save_file(par_rel2.save_path) == OK, "Part A4b (Stage 2): Saved post-receipt parity snapshot")
	_dispose_bay(par_rel2)
	var par_rel3 = Bay.instantiate()
	par_rel3.save_path = "user://test-s9-par-rel.json"
	par_rel3.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(par_rel3)
	par_rel3.step_input(0.0, {})
	_step_n(par_ref, 120)
	_step_n(par_rel3, 120)
	_check(par_rel3.load_status == "ok" and par_rel3.save.scrip == par_ref.save.scrip
		and par_rel3.save.trade_income == par_ref.save.trade_income
		and par_rel3.save.total_receipts_gross() == par_ref.save.total_receipts_gross()
		and par_rel3.save.trade_receipts.size() == par_ref.save.trade_receipts.size()
		and par_rel3.save.tier == par_ref.save.tier
		and absf(float(par_rel3.save.shift_next_clock) - float(par_ref.save.shift_next_clock)) < 0.05,
		"Part A4b (Stage 2): Post-receipt cold reload + forward step matched uninterrupted reference with zero duplicate credit")
	_dispose_bay(par_ref)
	_dispose_bay(par_rel3)
	# Stages 3 & 4: Paired-reference Branch B mid-build -> post-trade Lee Market -> 2nd trade cold reload parity!
	var pb_ref = _new_isolated_bay("test-s9-parb-ref.json")
	var pb_rel = _new_isolated_bay("test-s9-parb-rel.json")
	for psb in [pb_ref, pb_rel]:
		psb.save.resources["planks"] = 10
		psb.save.resources["fittings"] = 4
		psb.save.resources["rope"] = 6
		psb.civic.commission_or_trade_lee_interchange(psb.save, psb.bay_builder, psb.clock)
		_step_n(psb, 80)  # Stage 3: Mid-build Lee Interchange (4.0 s / 12.0 s)
	pb_rel.save.clock = pb_rel.clock
	_check(pb_rel.save.save_file(pb_rel.save_path) == OK, "Part A4b (Stage 3): Saved mid-Lee-build parity snapshot")
	_dispose_bay(pb_rel)
	var pb_rel2 = Bay.instantiate()
	pb_rel2.save_path = "user://test-s9-parb-rel.json"
	pb_rel2.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(pb_rel2)
	pb_rel2.step_input(0.0, {})
	_step_n(pb_ref, 200)
	_step_n(pb_rel2, 200)
	var cs_bref: Dictionary = BayCivic.ensure_state(pb_ref.save)
	var cs_brel: Dictionary = BayCivic.ensure_state(pb_rel2.save)
	_check(pb_rel2.load_status == "ok" and str(cs_brel["lee_build_state"]) == "built" and str(cs_brel["lee_build_state"]) == str(cs_bref["lee_build_state"])
		and bool(cs_brel["festival_active"]) == bool(cs_bref["festival_active"])
		and int(cs_brel["lee_market_stock"]) == int(cs_bref["lee_market_stock"]),
		"Part A4b (Stage 3): Mid-Lee-build cold reload finished identically to uninterrupted reference")
	# Stage 4: Execute Lot 1/3 on both, cold-reload pb_rel2, then execute Lot 2/3 on both & assert exact parity!
	pb_ref.civic.commission_or_trade_lee_interchange(pb_ref.save, pb_ref.bay_builder, pb_ref.clock)
	pb_rel2.civic.commission_or_trade_lee_interchange(pb_rel2.save, pb_rel2.bay_builder, pb_rel2.clock)
	pb_rel2.save.clock = pb_rel2.clock
	_check(pb_rel2.save.save_file(pb_rel2.save_path) == OK, "Part A4b (Stage 4): Saved post-trade Lee Market parity snapshot")
	_dispose_bay(pb_rel2)
	var pb_rel3 = Bay.instantiate()
	pb_rel3.save_path = "user://test-s9-parb-rel.json"
	pb_rel3.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(pb_rel3)
	pb_rel3.step_input(0.0, {})
	pb_ref.civic.commission_or_trade_lee_interchange(pb_ref.save, pb_ref.bay_builder, pb_ref.clock)
	pb_rel3.civic.commission_or_trade_lee_interchange(pb_rel3.save, pb_rel3.bay_builder, pb_rel3.clock)
	var cs_bref2: Dictionary = BayCivic.ensure_state(pb_ref.save)
	var cs_brel2: Dictionary = BayCivic.ensure_state(pb_rel3.save)
	var b_ref_ids: Array[String] = []
	var b_rel_ids: Array[String] = []
	for rc in pb_ref.save.trade_receipts:
		b_ref_ids.append(str((rc as Dictionary).get("id", "")))
	for rc in pb_rel3.save.trade_receipts:
		b_rel_ids.append(str((rc as Dictionary).get("id", "")))
	_check(pb_rel3.load_status == "ok" and pb_rel3.save.scrip == pb_ref.save.scrip and pb_rel3.save.scrip == 36
		and pb_rel3.save.trade_income == pb_ref.save.trade_income
		and pb_rel3.save.total_receipts_gross() == pb_ref.save.total_receipts_gross()
		and b_rel_ids == b_ref_ids and int(cs_brel2["lee_market_stock"]) == int(cs_bref2["lee_market_stock"])
		and int(cs_brel2["lee_market_stock"]) == 1,
		"Part A4b (Stage 4): Post-trade Lee Market cold reload + Lot 2/3 matched uninterrupted reference identically (%ds, stock=%d)" % [pb_rel3.save.scrip, int(cs_brel2["lee_market_stock"])])
	_dispose_bay(pb_ref)
	_dispose_bay(pb_rel3)

	# A5. Strict BaySave mutation rejection (baseline valid + 15 crafted invalid saves covering ALL 7 P0-7 invariants!)
	sv.clock = scene.clock
	var base_rec: Dictionary = sv.record()
	var base_ok_sv := BaySave.new()
	_check(base_ok_sv.restore(base_rec), "Part A5: Baseline valid Sprint 09 save passed BaySave.restore() before mutation probes")
	var bad_cases: Array[Dictionary] = []
	var b1 := base_rec.duplicate(true)
	b1["bay"]["chapters"]["last_ferry_mist"] = {"state": "complete", "method": "magic_warp", "commissioned_clock": 160.0}
	bad_cases.append({"name": "invalid chapter method", "data": b1})
	var b2 := base_rec.duplicate(true)
	b2["bay"]["civic_state"]["festival_active"] = true
	b2["bay"]["civic_state"]["timetable_open"] = false
	bad_cases.append({"name": "festival without timetable", "data": b2})
	var b3 := base_rec.duplicate(true)
	b3["bay"]["missed_shifts_streak"] = 0
	b3["bay"]["civic_state"]["queue_board_up"] = true
	bad_cases.append({"name": "queue board with 0 missed shifts", "data": b3})
	var b4 := base_rec.duplicate(true)
	b4["bay"]["missed_shifts_streak"] = 2
	b4["bay"]["served_shifts_streak"] = 0
	b4["bay"]["civic_state"]["queue_board_up"] = true
	b4["bay"]["civic_state"]["quieted_piece_id"] = "ghost_piece_999"
	bad_cases.append({"name": "quieted non-existent piece", "data": b4})
	var b5 := base_rec.duplicate(true)
	b5["bay"]["civic_state"]["collective_budget"] = 250
	bad_cases.append({"name": "over-cap collective budget (>180)", "data": b5})
	var b6 := base_rec.duplicate(true)
	b6["bay"]["civic_state"]["festival_active"] = false
	b6["bay"]["civic_state"]["post_festival_choice"] = "satellite_rebuild"
	bad_cases.append({"name": "post-festival ambition before festival", "data": b6})
	var b7 := base_rec.duplicate(true)
	b7["bay"]["civic_state"]["lee_build_state"] = "none"
	b7["bay"]["civic_state"]["lee_build_progress"] = 0.5
	bad_cases.append({"name": "lee build progress when none", "data": b7})
	var b8 := base_rec.duplicate(true)
	b8["bay"]["civic_state"]["civic_plots"]["fake_plot"] = {"status": "built", "use_alternate": false, "progress": 1.0, "blocked_by": ""}
	bad_cases.append({"name": "unknown civic plot ID", "data": b8})
	var b9 := base_rec.duplicate(true)
	b9["bay"]["civic_state"]["festival_active"] = false
	b9["bay"]["civic_state"]["post_festival_choice"] = ""
	b9["bay"]["civic_state"]["ambition_progress"] = 0
	b9["bay"]["civic_state"]["ambition_complete"] = false
	b9["bay"]["civic_state"]["frontier_unlocked"] = true
	bad_cases.append({"name": "frontier_unlocked before festival", "data": b9})
	var b10 := base_rec.duplicate(true)
	b10["bay"]["civic_state"]["evening_rotations"] = 0
	b10["bay"]["chapters"]["last_ferry_mist"] = {"state": "complete", "method": "evening_berth", "commissioned_clock": 160.0}
	bad_cases.append({"name": "contradictory chapter vs 0 rotations", "data": b10})
	var b11 := base_rec.duplicate(true)
	b11["bay"]["civic_state"]["lee_build_state"] = "none"
	b11["bay"]["civic_state"]["lee_market_stock"] = 2
	bad_cases.append({"name": "lee_market_stock while unbuilt", "data": b11})
	var b12 := base_rec.duplicate(true)
	b12["bay"]["civic_state"]["lee_build_state"] = "built"
	b12["bay"]["civic_state"]["lee_build_progress"] = 0.4
	bad_cases.append({"name": "lee built with <1.0 progress", "data": b12})
	var b13 := base_rec.duplicate(true)
	b13["bay"]["civic_state"]["active_challenge"] = {"id": "fake_ch", "label": "Cheat", "shift_index": 0, "inputs": {"planks": 1}, "reward": 90, "done": false}
	bad_cases.append({"name": "unknown challenge ID & inflated reward", "data": b13})
	var b14 := base_rec.duplicate(true)
	b14["bay"]["missed_shifts_streak"] = 2
	b14["bay"]["served_shifts_streak"] = 0
	b14["bay"]["civic_state"]["queue_board_up"] = false
	b14["bay"]["civic_state"]["quieted_piece_id"] = str(_p3["id"])
	bad_cases.append({"name": "quieted piece without queue_board_up", "data": b14})
	var b15 := base_rec.duplicate(true)
	b15["bay"]["civic_state"]["evening_pilot_id"] = ""
	b15["bay"]["civic_state"]["evening_duty_left_s"] = 10.0
	bad_cases.append({"name": "evening duty timer with empty pilot", "data": b15})
	for bc in bad_cases:
		var chk_sv := BaySave.new()
		_check(not chk_sv.restore(bc["data"]), "Part A5: BaySave rejected malformed civic save (%s)" % str(bc["name"]))

	_dispose_bay(scene)
	print("[S9] Part A deterministic & validation probes complete (checks=%d, failures=%d)" % [_checks, _failures])

# ------------------------------------------------------------------------------------------------
# SHARED ZERO-CHEAT OPENING & REAL TRAVEL HELPERS (ALL 3 CAMPAIGNS START IDENTICALLY!)
# ------------------------------------------------------------------------------------------------
func _earn_working_wharf(scene) -> void:
	var c := FirstLightBay.CENTER
	var wharf_entry := c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2)
	var bench_pos := c + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0)

	# 1. Gather real Driftwood, Scrap & Brass from beach salvage piles (0 grants!)
	_walk_to(scene, wharf_entry)
	_walk_to(scene, c + Vector3(-2.5, FirstLightBay.BEACH_Y, 59.0))
	_key(scene, KEY_F)
	_key(scene, KEY_F)
	_walk_to(scene, c + Vector3(-16.0, FirstLightBay.BEACH_Y, 64.0))
	_walk_to(scene, c + Vector3(-26.5, FirstLightBay.BEACH_Y, 64.0))
	_key(scene, KEY_F)
	_key(scene, KEY_F)
	_walk_to(scene, c + Vector3(-12.0, FirstLightBay.BEACH_Y, 76.0))
	_walk_to(scene, c + Vector3(-24.0, FirstLightBay.BEACH_Y, 78.0))
	_key(scene, KEY_F)
	_key(scene, KEY_F)
	_walk_to(scene, c + Vector3(12.0, FirstLightBay.BEACH_Y, 74.0))
	_key(scene, KEY_F)

	# 2. Build Workbench & Fuel Dock on Old Wharf T-head apron (walking cleanly into aim range!) -> mill planks, twist rope, forge fittings, wind spools -> trade with Mara!
	var bench_w := c + Vector3(-4.0, FirstLightBay.DECK_Y, 16.0)
	_walk_to(scene, wharf_entry)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 19.0))
	_check(_build(scene, bench_w, "workbench_shed"), "Built Shipwright Workbench on Wharf")
	_check(_build(scene, c + Vector3(4.0, FirstLightBay.DECK_Y, 11.5), "fuel_pump_dock"), "Built Fuel Pump Dock on Wharf")
	_walk_to(scene, c + Vector3(-1.2, FirstLightBay.DECK_Y, 16.0))
	_key(scene, KEY_F)
	for _m in 4:
		_key(scene, KEY_1)  # +16 Planks
	_key(scene, KEY_2)      # +3 Rope
	_key(scene, KEY_3)      # +2 Fittings
	_key(scene, KEY_3)      # +2 Fittings
	_key(scene, KEY_4)      # +2 Cable Spools
	_key(scene, KEY_ESCAPE)

	for _w in 320:
		scene.step_input(DT, {})
		if scene.visitors.visitor_state == "docked":
			break
	_key(scene, KEY_T)
	_key(scene, KEY_1)  # +22s
	_key(scene, KEY_1)  # +22s
	_key(scene, KEY_4)  # Tavern & Bunkhouse plans (-15s)
	_key(scene, KEY_5)  # Hire Maren (-20s)
	_key(scene, KEY_ESCAPE)

	# 3. Build Crane Davit, Crew Bunkhouse & Lantern Tavern cleanly south of the z=58 coastal promenade -> Seaplane Wharf!
	_walk_to(scene, wharf_entry)
	_walk_to(scene, c + Vector3(-6.0, FirstLightBay.BEACH_Y, 60.0))
	_check(_build(scene, c + Vector3(-6.0, FirstLightBay.BEACH_Y, 64.5), "crane_davit"), "Built Crane Davit on Beach Apron")
	_walk_to(scene, c + Vector3(7.5, FirstLightBay.BEACH_Y, 60.0))
	_check(_build(scene, c + Vector3(7.5, FirstLightBay.BEACH_Y, 64.5), "crew_bunkhouse"), "Built Crew Bunkhouse on East Beach")
	_walk_to(scene, c + Vector3(-12.5, FirstLightBay.BEACH_Y, 60.0))
	_check(_build(scene, c + Vector3(-12.5, FirstLightBay.BEACH_Y, 64.5), "tavern_hall"), "Built Slipway Lantern Tavern on West Beach")
	# Rig real beach driftwood bollard -> crane/workbench cableway!
	_walk_to(scene, c + Vector3(-3.0, FirstLightBay.BEACH_Y, 59.0))
	_key(scene, KEY_R)
	_walk_to(scene, wharf_entry)
	_walk_to(scene, c + Vector3(-1.2, FirstLightBay.DECK_Y, 16.0))
	_key(scene, KEY_R)
	scene.step_input(DT, {})

	for _w2 in 240:
		scene.step_input(DT, {})
		if scene.visitors.visitor_state == "docked":
			break
	_key(scene, KEY_T)
	_key(scene, KEY_1)  # +22s
	_key(scene, KEY_9)  # Buy Fish Basket (-6s)
	_key(scene, KEY_O)  # Cook 4 meals
	_key(scene, KEY_ESCAPE)

func _restock_beach_and_craft(scene, want_planks: int, want_fittings: int, want_rope: int, keep_brass := 0) -> void:
	## Walks exclusively along verified dry-sand perimeter corridors inside the First Light Beach ellipse!
	var c := FirstLightBay.CENTER
	var wharf_entry := c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2)
	var west_gate := c + Vector3(-18.5, FirstLightBay.BEACH_Y, 60.5)
	var west_corner := c + Vector3(-22.0, FirstLightBay.BEACH_Y, 63.0)
	var west_shack_bypass := c + Vector3(-33.0, FirstLightBay.BEACH_Y, 72.0)
	var east_gate := c + Vector3(18.5, FirstLightBay.BEACH_Y, 60.5)
	var east_corner := c + Vector3(30.5, FirstLightBay.BEACH_Y, 66.0)
	var bench_stand := c + Vector3(-1.5, FirstLightBay.DECK_Y, 16.0)
	var sv = scene.save
	var need_wood: bool = int(sv.resources["driftwood"]) < maxi(2, (maxi(0, want_planks - int(sv.resources["planks"])) / 2) + maxi(0, want_rope - int(sv.resources["rope"])))
	var need_metal: bool = (want_fittings > int(sv.resources["fittings"]) and (int(sv.resources["scrap"]) < 4 or int(sv.resources["brass"]) <= keep_brass)) or int(sv.resources["brass"]) < keep_brass or int(sv.resources["scrap"]) < 4
	if need_wood or need_metal:
		if scene.pilot_walk.pos.z < c.z + 55.0:
			_walk_to(scene, wharf_entry)
		elif absf(scene.pilot_walk.pos.z - (c.z + 58.2)) > 4.0:
			_walk_to(scene, west_corner if scene.pilot_walk.pos.x < c.x else east_corner)
			_walk_to(scene, west_gate if scene.pilot_walk.pos.x < c.x else east_gate)
			_walk_to(scene, wharf_entry)
		# Sweep Public Tide-Catch Rack first (right on the open east promenade!)
		if not sv.tide_rack_stock.is_empty():
			_walk_to(scene, east_gate)
			_walk_to(scene, FirstLightBay.TIDE_RACK_POS)
			var rack_guard := 0
			while not sv.tide_rack_stock.is_empty() and rack_guard < 8:
				rack_guard += 1
				_key(scene, KEY_F)
			_walk_to(scene, east_gate)
			_walk_to(scene, wharf_entry)
		# Check East Boiler Scrap pile (bay_sc_east at (14, 74), clear west of Hangar!) if scrap is short
		if int(sv.resources["scrap"]) < 4:
			_walk_to(scene, c + Vector3(12.5, FirstLightBay.BEACH_Y, 60.5))
			_walk_to(scene, c + Vector3(12.5, FirstLightBay.BEACH_Y, 74.0))
			_key(scene, KEY_F)
			_key(scene, KEY_F)
			_walk_to(scene, c + Vector3(12.5, FirstLightBay.BEACH_Y, 60.5))
			_walk_to(scene, wharf_entry)
		# Check East Cove driftwood pile via clear dry-sand east lane if still short
		if int(sv.resources["driftwood"]) < 10:
			_walk_to(scene, east_gate)
			_walk_to(scene, east_corner)
			_walk_to(scene, c + Vector3(36.0, FirstLightBay.BEACH_Y, 72.0))
			_key(scene, KEY_F)
			_key(scene, KEY_F)
			_walk_to(scene, east_corner)
			_walk_to(scene, east_gate)
			_walk_to(scene, wharf_entry)
		# Check West perimeter piles (bay_dw_beach, bay_dw_west, bay_sc_west, bay_dw_south) via clear dry-sand west lane
		if int(sv.resources["driftwood"]) < 10 or (need_metal and int(sv.resources["brass"]) < maxi(1, keep_brass + 1)):
			_walk_to(scene, c + Vector3(-4.0, FirstLightBay.BEACH_Y, 59.0))
			_key(scene, KEY_F)
			_key(scene, KEY_F)
			_walk_to(scene, west_gate)
			_walk_to(scene, west_corner)
			_walk_to(scene, c + Vector3(-28.0, FirstLightBay.BEACH_Y, 64.0))
			_key(scene, KEY_F)
			_key(scene, KEY_F)
			_walk_to(scene, west_shack_bypass)
			_walk_to(scene, c + Vector3(-26.0, FirstLightBay.BEACH_Y, 78.0))
			_key(scene, KEY_F)
			_key(scene, KEY_F)
			_walk_to(scene, c + Vector3(-10.0, FirstLightBay.BEACH_Y, 82.0))
			_key(scene, KEY_F)
			_key(scene, KEY_F)
			_walk_to(scene, c + Vector3(-26.0, FirstLightBay.BEACH_Y, 78.0))
			_walk_to(scene, west_shack_bypass)
			_walk_to(scene, west_corner)
			_walk_to(scene, west_gate)
			_walk_to(scene, wharf_entry)
	# Walk straight down the unobstructed Old Wharf deck to Shipwright Workbench!
	if scene.pilot_walk.pos.z > c.z + 55.0:
		if absf(scene.pilot_walk.pos.x - c.x) > 4.0 and scene.pilot_walk.pos.z > c.z + 61.5:
			_walk_to(scene, west_corner if scene.pilot_walk.pos.x < c.x else east_corner)
			_walk_to(scene, west_gate if scene.pilot_walk.pos.x < c.x else east_gate)
		_walk_to(scene, wharf_entry)
	_walk_to(scene, bench_stand)
	_key(scene, KEY_F)
	if not scene.workbench_open:
		printerr("  [bench diag] Workbench did not open at pos=%s (flash='%s')" % [str(scene.pilot_walk.pos), str(scene.flash_text)])
	var guard := 0
	while sv.resources["planks"] < want_planks and sv.resources["driftwood"] >= 2 and guard < 16:
		_key(scene, KEY_1)
		guard += 1
	guard = 0
	while sv.resources["rope"] < want_rope and sv.resources["driftwood"] >= 2 and guard < 8:
		_key(scene, KEY_2)
		guard += 1
	guard = 0
	while sv.resources["fittings"] < want_fittings and sv.resources["scrap"] >= 2 and sv.resources["brass"] > keep_brass and guard < 8:
		_key(scene, KEY_3)
		guard += 1
	_key(scene, KEY_ESCAPE)

func _skiff_run_to_jacks_for_warehouse(scene) -> void:
	## Genuine Skiff voyage to Barnacle Jack's: loads 1 Fitting + 1 Rope -> barters timber, sells fitting, buys Warehouse plans (18s) -> returns & unloads!
	var c := FirstLightBay.CENTER
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(-1.4, FirstLightBay.DECK_Y, 17.8))
	_key(scene, KEY_L)
	_key(scene, KEY_9)  # Preset: 1 Fitting + 1 Rope for Jack's!
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_E)  # Board Skiff!
	_check(scene.mode == "boat", "Boarded Harbour Skiff for real Barnacle Jack's warehouse plans voyage")
	_motor_to(scene, c + Vector3(-12.0, 0.0, -13.0), 4.0)
	_motor_to(scene, Vector3(-2.0, 0.0, 26.0), 4.5)
	_key(scene, KEY_F)  # Open Barnacle Jack's board
	_key(scene, KEY_1)  # Barter 1 Rope -> +4 Driftwood
	_key(scene, KEY_2)  # Sell 1 Fitting -> +40s & repair washer
	_key(scene, KEY_3)  # Buy Warehouse Depot blueprint (-18s)
	_key(scene, KEY_ESCAPE)
	_check("warehouse_depot" in scene.save.unlocked_blueprints, "Earned Warehouse Depot blueprint at Barnacle Jack's via Skiff")
	_motor_to(scene, c + Vector3(-13.0, 0.0, -12.0), 4.5)
	_motor_to(scene, FirstLightBay.SKIFF_MOORING, 3.8)
	_key(scene, KEY_F)  # Unload +4 Driftwood
	_key(scene, KEY_E)  # Step back ashore onto Old Wharf

func _moor_at_first_light(scene) -> void:
	## Proven 0-contact berth approach using generous stop radii (10 / 5 / 4 m) so Albatross never overshoots or U-turns into Wharf T-head!
	var c := FirstLightBay.CENTER
	if scene.sim.pos.z < c.z - 14.0:
		_taxi_to(scene, c + Vector3(24.0, 0.9, -12.0), 10.0, 4.0)
	elif scene.sim.pos.x < c.x + 18.0:
		_taxi_to(scene, c + Vector3(26.0, 0.9, clampf(scene.sim.pos.z - c.z, 6.0, 22.0)), 5.0, 3.2)
	_taxi_to(scene, c + Vector3(22.0, 0.9, 8.5), 5.0, 3.2)
	_taxi_to(scene, c + Vector3(19.5, 0.9, 8.5), 4.0, 2.4)

func _depart_first_light(scene, climb_alt := 72.0) -> void:
	## Pivot cleanly eastward away from Wharf T-head into the open eastern water lane (x >= +23.5) before climbing north!
	var c := FirstLightBay.CENTER
	if absf(wrapf(0.0 - float(scene.sim.yaw), -PI, PI)) > 0.35 or scene.sim.pos.x < c.x + 18.0:
		_taxi_to(scene, c + Vector3(28.0, 0.9, 8.5), 5.0, 3.2)
	_takeoff_heading(scene, 0.0, climb_alt)

func _fly_regional_blueprint_circuit(scene, include_orlov: bool, capture_festival_return := "") -> void:
	## Genuine Albatross flight to Wren's Grotto (buy Hangar plans 20s + load 2 Silk) and optionally
	## Port Orlov (buy Market Hall plans 22s via verified zero-contact corridor), landing cleanly down First Light runway!
	var c := FirstLightBay.CENTER
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(scene, c + Vector3(5.6, FirstLightBay.DECK_Y, 9.5))
	_key(scene, KEY_E)  # Board Albatross!
	_check(scene.mode == "craft", "Boarded Albatross for regional blueprint flight")
	# Physically load 2 Planks for Wren's trade
	_key(scene, KEY_L)
	_key(scene, KEY_4)
	_key(scene, KEY_4)
	_key(scene, KEY_ESCAPE)
	_takeoff_heading(scene, 0.0, 72.0)
	await _land_on_runway(scene, "wrens", 76.0)
	_taxi_to(scene, Vector3(112.0, 0.9, -310.0), 34.0, 5.2)
	_key(scene, KEY_F)
	_key(scene, KEY_1)  # Load +2 Caldera Silk
	_key(scene, KEY_2)  # Sell 2 Planks
	_key(scene, KEY_3)  # Buy Twin-Door Seaplane Hangar plans (20s)
	_key(scene, KEY_ESCAPE)
	_check("hangar_slip" in scene.save.unlocked_blueprints, "Earned Seaplane Hangar blueprint at Wren's Grotto via Albatross")

	# Return to First Light Bay via verified zero-contact corridor & unload +2 Caldera Silk!
	_taxi_to(scene, Vector3(118.0, 0.9, -314.0), 12.0, 4.0)
	_takeoff_heading(scene, PI * 0.5, 36.0)
	_fly_waypoint(scene, Vector3(180.0, 95.0, -40.0), 60.0, 48.0, 2400)
	await _land_on_runway(scene, "first_light", 105.0, capture_festival_return)
	_moor_at_first_light(scene)
	if not scene.save.regional_loads.is_empty():
		_key(scene, KEY_F)  # Unload +2 Caldera Silk into First Light stockpile!

	if include_orlov:
		# Verified zero-contact First Light -> Port Orlov -> First Light circuit keeping Caldera Silk at home for Market Hall!
		_depart_first_light(scene, 118.0)
		await _land_on_runway(scene, "orlov_water", 118.0)
		_taxi_to(scene, Vector3(-1162.0, 0.9, -1362.0), 34.0, 5.2)
		_key(scene, KEY_F)
		_key(scene, KEY_3)  # Buy Trading Market Hall plans (22s)
		_key(scene, KEY_ESCAPE)
		_check("market_hall" in scene.save.unlocked_blueprints, "Earned Trading Market Hall blueprint at Port Orlov via Albatross")
		_takeoff_heading(scene, PI * 0.75, 132.0)
		_fly_waypoint(scene, c + Vector3(18.0, 112.0, -520.0), 80.0, 54.0, 4800)
		await _land_on_runway(scene, "first_light", 105.0)
		_moor_at_first_light(scene)

	_key(scene, KEY_E)  # Step back ashore onto Wharf T-Head!
	_check(scene.mode == "foot" and scene.contacts == 0,
		"Returned cleanly from regional blueprint flight with 0 contacts (mode=%s, contacts=%d)" % [scene.mode, scene.contacts])
	if scene.mode == "foot":
		_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 11.0))

func _fly_festival_arrival_pass(scene, snap_file := "s9-02-airborne-festival-arrival.png") -> void:
	## Ordinary Albatross takeoff + circuit + true AIRBORNE final straight through First Light's
	## emerald lantern runway gate (~165 m from Festival Wharf at ALT 12 m!) continuing directly to a 0-contact water landing!
	var c := FirstLightBay.CENTER
	_handle_raid_if_active(scene)
	if scene.pilot_walk.pos.z > c.z + 55.0:
		_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(scene, c + Vector3(5.6, FirstLightBay.DECK_Y, 9.5))
	_key(scene, KEY_E)
	_check(scene.mode == "craft", "Camp 2: Boarded Albatross for ordinary airborne approach pass (%s)" % snap_file)
	_depart_first_light(scene, 62.0)
	_fly_waypoint(scene, c + Vector3(190.0, 62.0, -340.0), 50.0, 46.0, 2400)
	_fly_waypoint(scene, c + Vector3(20.0, 38.0, -420.0), 34.0, 42.0, 2400, 10.0)
	# Fly a crisp AIRBORNE low-approach pass straight toward the emerald gate (ALT ~12-16 m, 130 km/h), snap AIRBORNE,
	# then climb cleanly north-east over open sea and land via the proven 0-contact _land_on_runway("first_light")!
	var rw_x := c.x + 20.0
	var snapped_air := false
	for _pt in 1200:
		var z_rel := float(scene.sim.pos.z) - c.z
		var lat := float(scene.sim.pos.x) - rw_x
		var aim_x := rw_x - clampf(lat * 1.15, -18.0, 18.0)
		var aim_z := float(scene.sim.pos.z) + 70.0
		var want_yaw := atan2(aim_x - float(scene.sim.pos.x), -(aim_z - float(scene.sim.pos.z)))
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.4, -1.0, 1.0)
		var nose := clampf((22.0 - float(scene.sim.pos.y)) * 0.08 - float(scene.sim.vs) * 0.14, -0.45, 0.85)
		var power := 1.0 if float(scene.sim.speed) < 38.0 else -0.4
		scene.step_input(DT, {"power": power, "nose": nose, "turn": turn})
		if not snapped_air and z_rel >= -185.0 and not scene.sim.wet:
			snapped_air = true
			_check(not scene.sim.wet and float(scene.sim.pos.y) >= 8.0,
				"Camp 2: %s captured genuinely AIRBORNE over runway threshold (ALT=%.1fm, dist=%.0fm)" % [snap_file, float(scene.sim.pos.y), -z_rel])
			await _snap_player_view(scene, snap_file)
			break
	if not snapped_air and not _capture_dir.is_empty():
		await _snap_player_view(scene, snap_file)
	# Clean high climb west-northwest over 100% open ocean (clear of FirstLightArch at x=+92!) & loop onto proven 0-contact First Light water landing!
	_fly_waypoint(scene, c + Vector3(-240.0, 88.0, -340.0), 60.0, 48.0, 2400)
	_fly_waypoint(scene, c + Vector3(28.0, 95.0, -560.0), 50.0, 46.0, 2400)
	await _land_on_runway(scene, "first_light", 95.0)
	_moor_at_first_light(scene)
	_key(scene, KEY_E)
	_check(scene.mode == "foot" and scene.contacts == 0,
		"Camp 2: Airborne arrival pass & landing completed with 0 contacts (mode=%s, contacts=%d)" % [scene.mode, scene.contacts])
	if scene.mode == "foot":
		_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 11.0))

# ------------------------------------------------------------------------------------------------
# CAMPAIGN 1 — OWNER-OPERATED YARD (PEACEFUL, TURNS AWAY FROM EVERY OPTIONAL DANGER, BRANCH B)
# ------------------------------------------------------------------------------------------------
func _run_campaign_1_owner_operated() -> Dictionary:
	var scene = _new_isolated_bay("test-s9-camp1-owner.json")
	var c := FirstLightBay.CENTER
	_earn_working_wharf(scene)
	var sv = scene.save

	# Explicitly turn away from EVERY optional danger via Timetable [J] -> [0] Peaceful Harbour!
	_key(scene, KEY_J)
	_check(scene.timetable_open, "Camp 1: [J] opens Company Timetable & Civic Ledger")
	_key(scene, KEY_0)
	_check(sv.peaceful_harbour, "Camp 1: Turned away from every optional danger (Peaceful Harbour ON)")
	_key(scene, KEY_ESCAPE)

	# Craft materials & commission Branch B (Lee-Side Barge & Lift Interchange) keeping 1 single hull free!
	_restock_beach_and_craft(scene, 8, 3, 5)
	_key(scene, KEY_J)
	_key(scene, KEY_2)  # Branch B: 4 Planks + 2 Fittings + 2 Rope
	_key(scene, KEY_ESCAPE)
	_check(str(BayCivic.ensure_state(sv)["lee_build_state"]) == "building",
		"Camp 1: Owner-operated yard commissioned Branch B Lee-Side Interchange")
	_step_n(scene, 260)  # Complete 12 s visible build interval
	var cs1: Dictionary = BayCivic.ensure_state(sv)
	_check(str(cs1["lee_build_state"]) == "built" and bool(cs1["festival_active"]) and bool(cs1["timetable_open"]),
		"Camp 1: Lee-Side Interchange & Sheltered Crossing Market commissioned + Festival lit")

	# Physically walk onto the newly built Lee-Side Interchange Pier via Old Wharf (z=29.5 gangway)!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 29.5))
	var walked_lee: bool = _walk_to(scene, BayCivic.LEE_INTERCHANGE_POS, 3.0)
	_check(walked_lee and FirstLightBay.surface_name(scene.pilot_walk.pos) == "Lee Interchange Pier",
		"Camp 1: Walked across Lee Gangway onto Lee-Side Interchange Pier (%s)" % FirstLightBay.surface_name(scene.pilot_walk.pos))

	# Walk onto Old Wharf (x=1.4, z=22.0) facing SE for an unobstructed unmodified on-foot view of the open north-facing Lee Interchange & barge!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 29.5))
	_walk_to(scene, c + Vector3(1.4, FirstLightBay.DECK_Y, 22.0))
	_wait_real_daylight(scene)
	_face_point(scene, BayCivic.LEE_INTERCHANGE_POS)
	await _snap_player_view(scene, "s9-01-owner-lee-interchange-market.png")
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 29.5))
	_walk_to(scene, BayCivic.LEE_INTERCHANGE_POS, 3.0)

	# Wait organically for passing open-sea squall and trade on Sheltered Lee Market right inside it!
	for _sq in 2600:
		if SkyClock.squall_level(scene.clock) > 0.35:
			break
		scene.step_input(IDLE_DT, {})
	_key(scene, KEY_F)  # Diegetic [F] right on Lee Interchange Pier opens Timetable!
	_check(scene.timetable_open, "Camp 1: Diegetic [F] on Lee Interchange Pier opened Timetable & Market")
	var inc_pre_lee: int = sv.trade_income
	_key(scene, KEY_2)  # Sheltered Lee Crossing Market trade during squall!
	_key(scene, KEY_ESCAPE)
	_check(sv.trade_income == inc_pre_lee + BayCivic.LEE_MARKET_PAY,
		"Camp 1: Sheltered Lee Crossing Market traded cleanly during exposed squall (+%ds)" % BayCivic.LEE_MARKET_PAY)

	# Run through the full 7-shift operating week trading locally & keeping compact 1-hull yard profitable!
	_advance_to_shift_real(scene, 4, true)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 29.5))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_restock_beach_and_craft(scene, 8, 1, 4)
	for _wm in 240:
		scene.step_input(DT, {})
		if scene.visitors.visitor_state == "docked":
			break
	_key(scene, KEY_T)
	_key(scene, KEY_1)
	_key(scene, KEY_1)
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_J)
	_key(scene, KEY_2)  # +18s Lee Market
	_key(scene, KEY_7)  # Recurring Service Challenge
	_key(scene, KEY_ESCAPE)
	_advance_to_shift_real(scene, TARGET_WEEK_SHIFTS, true)

	# Select & complete Post-Festival Ambition: compact_owner!
	_key(scene, KEY_J)
	_key(scene, KEY_8)  # satellite_rebuild
	_key(scene, KEY_8)  # all_layers_staffed
	_key(scene, KEY_8)  # compact_owner
	_key(scene, KEY_9)  # Certify compact_owner milestone!
	_key(scene, KEY_ESCAPE)
	_check(str(cs1["post_festival_choice"]) == "compact_owner" and bool(cs1["ambition_complete"]) and bool(cs1["frontier_unlocked"]),
		"Camp 1: Completed Post-Festival 'Compact Owner-Operated Yard' ambition & opened Frontier gate")
	_check(sv.owned_craft.size() == 1 and sv.peaceful_harbour and sv.trade_income == sv.total_receipts_gross() and sv.scrip <= sv.trade_income and scene.contacts == 0,
		"Camp 1: Single-hull peaceful owner-operated week reconciled (scrip=%d/%d, contacts=%d)" % [sv.scrip, sv.trade_income, scene.contacts])

	var res := {
		"name": "Owner-Operated Yard",
		"shifts": int(sv.shift_index),
		"scrip": int(sv.scrip),
		"trade_income": int(sv.trade_income),
		"receipts": int(sv.total_receipts_gross()),
		"tier": str(sv.tier),
		"hulls": sv.owned_craft.size(),
		"residents": sv.residents.size(),
		"settled": sv.settled_households.size(),
		"lit_windows": int(cs1["lit_windows"]),
		"pavilions": BayCivic.built_pavilions_count(sv),
		"festival": bool(cs1["festival_active"]),
		"branch": str((sv.chapters.get("last_ferry_mist", {}) as Dictionary).get("method", "")),
		"peaceful": bool(sv.peaceful_harbour),
		"ambition": str(cs1["post_festival_choice"]),
		"frontier_unlocked": bool(cs1["frontier_unlocked"]),
		"contacts": int(scene.contacts),
	}
	_dispose_bay(scene)
	await process_frame
	print("[S9] Campaign 1 (Owner-Operated) complete: %s" % str(res))
	return res

# ------------------------------------------------------------------------------------------------
# CAMPAIGN 2 — COMMUTER NETWORK (ZERO-CHEAT REGIONAL TRAVEL + BRANCH A + ALL 3 DISRUPTIONS + RECOVERY)
# ------------------------------------------------------------------------------------------------
func _run_campaign_2_commuter_network() -> Dictionary:
	var scene = _new_isolated_bay("test-s9-camp2-commuter.json")
	var c := FirstLightBay.CENTER
	var sv = scene.save
	_earn_working_wharf(scene)

	# Hire 2nd specialist (Tomas) + genuine Skiff run to Jack's (Warehouse plans) + genuine Flight to Wren's (Hangar plans)!
	_restock_beach_and_craft(scene, 12, 3, 4, 1)
	for _wm in 240:
		scene.step_input(DT, {})
		if scene.visitors.visitor_state == "docked":
			break
	_key(scene, KEY_T)
	_key(scene, KEY_1)  # +22s
	_key(scene, KEY_1)  # +22s
	_key(scene, KEY_5)  # Hire Tomas (-20s)
	_key(scene, KEY_ESCAPE)
	_skiff_run_to_jacks_for_warehouse(scene)
	_restock_beach_and_craft(scene, 12, 2, 3, 1)
	await _fly_regional_blueprint_circuit(scene, false)

	# Build Twin Hangar + Warehouse cleanly south of the coastal promenade -> Tier 3 Trading Port & commission Moth (30s)!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(22.5, FirstLightBay.BEACH_Y, 61.5))
	_walk_to(scene, c + Vector3(22.5, FirstLightBay.BEACH_Y, 66.0))
	_check(_build(scene, c + Vector3(22.5, FirstLightBay.BEACH_Y, 72.5), "hangar_slip"), "Camp 2: Built Hangar Slip")
	_walk_to(scene, c + Vector3(22.5, FirstLightBay.BEACH_Y, 61.5))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.5))
	_check(_build(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 78.5), "warehouse_depot"), "Camp 2: Built Warehouse Depot")
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	scene.step_input(DT, {})
	_check(sv.tier == "trading_port", "Camp 2: Commuter Network earned Tier 3 Trading Port via Jack's & Wren's")

	if sv.scrip < 34:
		for _wm3 in 320:
			scene.step_input(DT, {})
			if scene.visitors.visitor_state == "docked":
				break
		_key(scene, KEY_T)
		_key(scene, KEY_1)
		_key(scene, KEY_ESCAPE)
	_key(scene, KEY_G)
	_key(scene, KEY_2)  # Commission Moth (30s)
	_key(scene, KEY_1)  # Keep Albatross on active slip
	_key(scene, KEY_ESCAPE)
	_check("moth" in sv.owned_craft and sv.owned_craft.size() == 2, "Camp 2: Commissioned Moth (2 owned hulls)")

	# Serve shifts until Nora settles with a lit Bunkhouse awning!
	for _ns in 3:
		if not (sv.pending_commuter as Dictionary).is_empty():
			break
		_advance_to_shift_real(scene, int(sv.shift_index) + 1, true)
	if not (sv.pending_commuter as Dictionary).is_empty():
		_key(scene, KEY_T)
		_key(scene, KEY_Y)  # Accept Nora to settle!
		_key(scene, KEY_ESCAPE)
	_check(sv.settled_households.size() >= 1, "Camp 2: Commuter Nora settled with lit awning window (streak=%d, beds=%d, res=%d)" % [
		int(sv.served_shifts_streak), int(scene.visitors.bed_survey(scene.bay_builder)["accessible_beds"]), sv.residents.size()])

	# Complete Branch A across 3 shift-bounded, timed 14 s crossings (earning fuel cash organically via Mara trade if purse is tight!)
	var cs2: Dictionary = BayCivic.ensure_state(sv)
	for rot_i in 3:
		if rot_i > 0:
			_advance_to_shift_real(scene, int(sv.shift_index) + 1, true)
		if int(sv.fuel_drums) < 1 and int(sv.scrip) < 10:
			_restock_beach_and_craft(scene, 6, 0, 0)
			_wait_visitor_docked(scene, 1200)
			_key(scene, KEY_T)
			_key(scene, KEY_1)  # Sell Planks to Mara for real fuel cash!
			_key(scene, KEY_ESCAPE)
		for _cw in 1600:
			if not (SkyClock.squall_level(scene.clock) > 0.35):
				break
			if _cw % 24 == 0:
				_handle_raid_if_active(scene)
			scene.step_input(IDLE_DT, {})
		_key(scene, KEY_J)
		_key(scene, KEY_1)
		var b1_st: String = scene.timetable_panel._status_lbl.text
		_key(scene, KEY_ESCAPE)
		if float(cs2.get("evening_duty_left_s", 0.0)) <= 0.0:
			printerr("  [branchA diag] rot=%d failed: status='%s' scrip=%d fuel=%d sh=%d last_sh=%d squall=%.2f" % [
				rot_i, b1_st, int(sv.scrip), int(sv.fuel_drums), int(sv.shift_index), int(cs2.get("evening_last_shift_run", -1)), SkyClock.squall_level(scene.clock)])
		if rot_i == 0:
			var busy_p: String = str(cs2.get("evening_pilot_id", ""))
			_check(float(cs2.get("evening_duty_left_s", 0.0)) > 0.0 and not (busy_p in BayFleet.free_pilot_ids(sv)),
				"Camp 2: Branch A rotation 1 genuinely locked pilot %s during 14 s crossing" % busy_p)
		_step_n(scene, 300)  # Complete 14 s crossing transit & settle fare + lit window!
	_check(int(cs2["evening_rotations"]) == 3 and int(cs2["lit_windows"]) >= 3
		and bool(cs2["timetable_open"]) and bool(cs2["festival_active"]),
		"Camp 2: Branch A completed 3 shift-paced evening rotations -> lit daily windows, Timetable & Festival!")

	# Fly an ordinary approach in Albatross proving the Festival arrival is readable from ordinary chase flight!
	_wait_real_daylight(scene)
	await _fly_festival_arrival_pass(scene, "s9-02-airborne-festival-arrival.png")
	_check(not scene.last_return_brief.is_empty(),
		"Camp 2: Stepping ashore after Festival flight displayed Return Brief (%s)" % scene.last_return_brief)

	# DISRUPTION 1: Interrupt the busiest active transfer (dispatch Moth -> Jack's, then divert home mid-flight preserving 100% cargo!)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_restock_beach_and_craft(scene, 8, 4, 4)
	var rope_pre_dis: int = sv.resources["rope"]
	_key(scene, KEY_G)
	_key(scene, KEY_S)
	_key(scene, KEY_S)  # One-shot policy
	_key(scene, KEY_9)  # Dispatch Moth -> Jack's (1 Rope -> +4 Timber)
	_key(scene, KEY_ESCAPE)
	_step_n(scene, 70)  # Let Moth launch outbound
	_key(scene, KEY_G)
	_key(scene, KEY_D)  # Interrupt busiest transfer: Divert Moth safely home!
	_key(scene, KEY_ESCAPE)
	for _ret in 360:
		scene.step_input(DT, {})
		if scene.fleet.ai_pilots.is_empty():
			break
	_check(sv.resources["rope"] >= rope_pre_dis,
		"Camp 2 (Disruption 1): Interrupted active Moth transfer via Divert Home with 100%% outbound rope custody preserved")

	# DISRUPTION 2: Block Civic Plot #1 primary site -> verify explicit refusal -> consent to Safe Alternate -> visible build!
	_restock_beach_and_craft(scene, 6, 3, 2)
	var block_pos := BayCivic.plot_world_pos("west_promenade", false)
	_walk_to(scene, block_pos + Vector3(0.0, 0.0, -4.0))
	var placed_blk: bool = _build(scene, block_pos, "pylon_post")
	_check(placed_blk, "Camp 2 (Disruption 2): Built player Pylon right on west_promenade primary civic plot")
	_key(scene, KEY_J)
	_key(scene, KEY_4)  # Try primary -> MUST refuse cleanly!
	_check("occupied" in scene.timetable_panel._status_lbl.text.to_lower() or "blocked" in scene.timetable_panel._status_lbl.text.to_lower(),
		"Camp 2 (Disruption 2): Primary civic plot explicitly refused with blocker message (%s)" % scene.timetable_panel._status_lbl.text)
	_key(scene, KEY_5)  # Consent to Safe Alternate plot!
	_key(scene, KEY_ESCAPE)
	_step_n(scene, 240)
	_check(BayCivic.built_pavilions_count(sv) == 1
		and bool((cs2["civic_plots"]["west_promenade"] as Dictionary).get("use_alternate", false)),
		"Camp 2 (Disruption 2): Civic pavilion built cleanly on Safe Alternate site after explicit consent")
	_wait_real_daylight(scene)
	# Walk onto clear east beach promenade (clear of First Light sign!) facing SSW so BOTH blocking Pylon & Safe Alternate Pavilion sit unclipped!
	_walk_to(scene, c + Vector3(1.8, FirstLightBay.BEACH_Y, 64.5))
	_face_point(scene, c + Vector3(1.2, FirstLightBay.BEACH_Y + 1.5, 72.5))
	await _snap_player_view(scene, "s9-03-civic-plot-blocked-and-alternate.png")

	# DISRUPTION 3: Organically skip 2 shifts by NOT restocking fish/meals (ZERO save mutations!) -> Queue Board & Quieted Machine!
	var miss_guard := 0
	while int(sv.missed_shifts_streak) < 2 and miss_guard < 16000:
		miss_guard += 1
		if miss_guard % 24 == 0:
			_handle_raid_if_active(scene)
		scene.step_input(IDLE_DT, {})
	_check(int(sv.missed_shifts_streak) >= 2 and bool(cs2["queue_board_up"]) and not str(cs2["quieted_piece_id"]).is_empty(),
		"Camp 2 (Disruption 3): Organically skipping 2 shifts raised Harbour Queue Board & quieted %s" % str(cs2["quieted_label"]))
	_check(sv.tier == "trading_port" and sv.settled_households.size() >= 1,
		"Camp 2 (Disruption 3): Lit settled household & Trading Port title preserved intact through 2 missed shifts")
	_wait_real_daylight(scene)
	# Walk onto Old Wharf facing south-southwest so BOTH chalk-inscribed Queue Board (1.65, 50.5) & quieted Crane (-6.0, 64.5) sit clearly in player view!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(-0.6, FirstLightBay.DECK_Y, 47.2))
	_face_point(scene, c + Vector3(-1.8, FirstLightBay.DECK_Y + 1.5, 58.0))
	await _snap_player_view(scene, "s9-04-queue-board-and-quieted-machine.png")

	# Safe Recovery: restore fish/meals via [T] and serve next shift -> Queue Board lowers & quieted machine automatically reopens!
	_advance_to_shift_real(scene, int(sv.shift_index) + 1, true)
	_check(int(sv.missed_shifts_streak) == 0 and not bool(cs2["queue_board_up"])
		and str(cs2["quieted_piece_id"]).is_empty() and int(cs2["recoveries_count"]) >= 1,
		"Camp 2 (Recovery): Restoring delivery lowered Queue Board & reopened quieted machine at next shift")

	# Recurring Service Challenge FIRST (earns +22..30s for fuel!), THEN dispatch Moth on Barnacle Jack's timber haul(s)
	# to supply all 3/3 real material batches of the Post-Festival Satellite Foundry Works rebuild from Wharf Loading Edge -> Frontier Open!
	_restock_beach_and_craft(scene, 6, 2, 2)
	if int(sv.fish_baskets) < 1:
		for _fwc in 240:
			if scene.visitors.fish_seller_state == "docked" and int(sv.fish_seller_stock) > 0:
				break
			scene.step_input(IDLE_DT, {})
		if scene.visitors.fish_seller_state == "docked" and int(sv.fish_seller_stock) > 0:
			_key(scene, KEY_T)
			_key(scene, KEY_0 if int(sv.scrip) < 12 and int(sv.resources.get("driftwood", 0)) >= 2 else KEY_9)
			_key(scene, KEY_ESCAPE)
	_key(scene, KEY_J)
	_key(scene, KEY_7)  # Fulfil recurring Service Challenge first!
	_key(scene, KEY_ESCAPE)
	# Now haul fresh Barnacle Jack's timber with Moth (1 Rope -> +4 Driftwood -> +8 Planks) & deliver Satellite Works batches from First Light Wharf!
	if int(sv.resources["planks"]) < 6:
		_run_moth_jacks_timber_haul(scene)
		_restock_beach_and_craft(scene, 8, 0, 0)
	if int(sv.resources["planks"]) < 6:
		_run_moth_jacks_timber_haul(scene)
		_restock_beach_and_craft(scene, 8, 0, 0)
	# Stand cleanly on First Light Wharf Loading Edge (z=18.0 <= 59.5) to dispatch all 3 physical Satellite Works batches!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 18.0))
	_key(scene, KEY_J)
	_key(scene, KEY_8)  # Select 'satellite_rebuild'
	_key(scene, KEY_9)  # Batch 1/3 (2 Planks + 1 Scrap)
	_key(scene, KEY_9)  # Batch 2/3
	_key(scene, KEY_9)  # Batch 3/3 -> COMPLETE & FRONTIER OPEN!
	_key(scene, KEY_ESCAPE)
	_check(int(cs2["challenges_completed"]) >= 1 and str(cs2["post_festival_choice"]) == "satellite_rebuild"
		and bool(cs2["ambition_complete"]) and bool(cs2["frontier_unlocked"]),
		"Camp 2: Fulfilled recurring challenge, rebuilt Satellite Foundry Works & unlocked Frontier Expansion! (ch=%d, amb=%s, prog=%d, pl=%d, sc=%d, ft=%d)" % [
			int(cs2["challenges_completed"]), str(cs2["post_festival_choice"]), int(cs2["ambition_progress"]),
			int(sv.resources["planks"]), int(sv.resources["scrap"]), int(sv.resources["fittings"]),
		])

	# Capture TRUE DUSK Timetable & Civic Ledger open over glowing Festival First Light Bay ([J] CLOSED while waiting for dusk!)
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 34.0))
	_face_point(scene, c + Vector3(0.0, FirstLightBay.DECK_Y + 3.0, 10.0))
	_wait_real_daylight(scene, 18.2, 19.1)
	if not _capture_dir.is_empty():
		var dusk_hr: float = scene.sky_clock.hour_at(scene.clock)
		_check(dusk_hr >= 18.0 and dusk_hr <= 19.3, "Camp 2: Reached genuine evening dusk before opening Timetable (hour=%.2f)" % dusk_hr)
	_key(scene, KEY_J)
	scene.timetable_panel.sync_from(sv, scene.civic, scene.bay_builder, scene.visitors, scene.clock, scene.sky_clock)
	await _snap_player_view(scene, "s9-05-timetable-ledger-and-festival-dusk.png")
	_key(scene, KEY_ESCAPE)

	# Post-Recovery Real Sea-Mist Visual-Range Approach (SPRINTS.md:97, HARBOUR.md:128 — zero clock jumps!)
	if not _capture_dir.is_empty():
		var mist_guard := 0
		while SkyClock.mist_level(scene.clock) < 0.22 and mist_guard < 3600:
			mist_guard += 1
			if mist_guard % 24 == 0:
				_handle_raid_if_active(scene)
			scene.step_input(IDLE_DT, {})
		var mist_val := SkyClock.mist_level(scene.clock)
		_check(mist_val >= 0.20, "Camp 2: Entered genuine SkyClock sea mist before visual-range approach flight (mist=%.2f)" % mist_val)
		await _fly_festival_arrival_pass(scene, "s9-07-sea-mist-approach-visual-range.png")

	# Complete remaining shifts of 7-shift operating week & Cold Save/Reload Parity!
	_advance_to_shift_real(scene, TARGET_WEEK_SHIFTS, true)
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var pre_scrip: int = sv.scrip
	var pre_inc: int = sv.trade_income
	var pre_lit: int = int(cs2["lit_windows"])
	var pre_pav: int = BayCivic.built_pavilions_count(sv)
	var pre_recov: int = int(cs2["recoveries_count"])
	var pre_sh: int = int(sv.shift_index)
	_dispose_bay(scene)
	await process_frame

	var reloaded = Bay.instantiate()
	reloaded.save_path = "user://test-s9-camp2-commuter.json"
	reloaded.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(reloaded)
	reloaded.step_input(0.0, {})
	var cs2_r: Dictionary = BayCivic.ensure_state(reloaded.save)
	_check(reloaded.load_status == "ok" and reloaded.save.scrip == pre_scrip
		and reloaded.save.trade_income == pre_inc and reloaded.save.trade_income == reloaded.save.total_receipts_gross()
		and int(cs2_r["lit_windows"]) == pre_lit and BayCivic.built_pavilions_count(reloaded.save) == pre_pav
		and bool(cs2_r["festival_active"]) and bool(cs2_r["frontier_unlocked"])
		and int(cs2_r["recoveries_count"]) == pre_recov and int(reloaded.save.shift_index) == pre_sh
		and not reloaded.last_return_brief.is_empty(),
		"Camp 2: Cold reload restored full operating-week Commuter Network, Festival, Civic Pavilion, Satellite Works, Return Brief & receipts")

	var res := {
		"name": "Commuter Network",
		"shifts": int(reloaded.save.shift_index),
		"scrip": int(reloaded.save.scrip),
		"trade_income": int(reloaded.save.trade_income),
		"receipts": int(reloaded.save.total_receipts_gross()),
		"tier": str(reloaded.save.tier),
		"hulls": reloaded.save.owned_craft.size(),
		"residents": reloaded.save.residents.size(),
		"settled": reloaded.save.settled_households.size(),
		"lit_windows": int(cs2_r["lit_windows"]),
		"pavilions": BayCivic.built_pavilions_count(reloaded.save),
		"festival": bool(cs2_r["festival_active"]),
		"branch": str((reloaded.save.chapters.get("last_ferry_mist", {}) as Dictionary).get("method", "")),
		"peaceful": bool(reloaded.save.peaceful_harbour),
		"ambition": str(cs2_r["post_festival_choice"]),
		"frontier_unlocked": bool(cs2_r["frontier_unlocked"]),
		"recoveries": int(cs2_r["recoveries_count"]),
		"contacts": 0,
	}
	_dispose_bay(reloaded)
	await process_frame
	print("[S9] Campaign 2 (Commuter Network) complete: %s" % str(res))
	return res

# ------------------------------------------------------------------------------------------------
# CAMPAIGN 3 — HEAVY FREIGHT ENTERPRISE (ZERO-CHEAT REGIONAL TRAVEL + DECLINES EVERY CHAPTER PROMPT!)
# ------------------------------------------------------------------------------------------------
func _run_campaign_3_heavy_freight() -> Dictionary:
	var scene = _new_isolated_bay("test-s9-camp3-freight.json")
	var c := FirstLightBay.CENTER
	var sv = scene.save
	_earn_working_wharf(scene)

	# Explicitly turn away from EVERY chapter prompt: decline 'last_ferry_mist', ignore 'dry_hook', postpone civic plots!
	_key(scene, KEY_J)
	_key(scene, KEY_3)  # Decline Evening Crossing Prompt!
	_key(scene, KEY_6)  # Postpone Civic Plot!
	_key(scene, KEY_ESCAPE)
	_check(str((sv.chapters.get("last_ferry_mist", {}) as Dictionary).get("state", "")) == "declined",
		"Camp 3: Explicitly turned away from Evening Crossing chapter prompt")

	# Genuine Skiff run to Barnacle Jack's (Warehouse plans 18s) + genuine Flight to Wren's (Hangar 20s) & Port Orlov (Market Hall 22s)!
	_restock_beach_and_craft(scene, 12, 4, 4, 1)
	_skiff_run_to_jacks_for_warehouse(scene)
	_restock_beach_and_craft(scene, 12, 4, 4, 1)
	await _fly_regional_blueprint_circuit(scene, true)

	# Build Hangar + Market Hall + Warehouse cleanly south of z=58 promenade -> Trading Port (+30% trade margin) & scale to 3-hull Fleet!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(22.5, FirstLightBay.BEACH_Y, 61.5))
	_walk_to(scene, c + Vector3(22.5, FirstLightBay.BEACH_Y, 66.0))
	_check(_build(scene, c + Vector3(22.5, FirstLightBay.BEACH_Y, 72.5), "hangar_slip"), "Camp 3: Built Hangar Slip")
	_walk_to(scene, c + Vector3(22.5, FirstLightBay.BEACH_Y, 61.5))
	_walk_to(scene, c + Vector3(-18.5, FirstLightBay.BEACH_Y, 60.5))
	_walk_to(scene, c + Vector3(-22.0, FirstLightBay.BEACH_Y, 69.5))
	_check(_build(scene, c + Vector3(-15.5, FirstLightBay.BEACH_Y, 72.5), "market_hall"), "Camp 3: Built Market Hall")
	_walk_to(scene, c + Vector3(-22.0, FirstLightBay.BEACH_Y, 63.0))
	_walk_to(scene, c + Vector3(-18.5, FirstLightBay.BEACH_Y, 60.5))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.5))
	_check(_build(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 78.5), "warehouse_depot"), "Camp 3: Built Warehouse Depot")
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	scene.step_input(DT, {})

	# Commission Moth (30s) first, then run 1 real Moth -> Barnacle Jack's timber haul (repaired carriage: +4 Driftwood -> +8 Planks)
	# to feed Market Hall (+30% trade margin) and earn Gannet Mk.II (42s) -> 3-hull Heavy Freight Fleet!
	for _fround0 in 2:
		_restock_beach_and_craft(scene, 10, 4, 4)
		_wait_visitor_docked(scene, 1200)
		_key(scene, KEY_T)
		_key(scene, KEY_1)
		_key(scene, KEY_1)
		_key(scene, KEY_2)
		_key(scene, KEY_ESCAPE)
	_key(scene, KEY_G)
	_key(scene, KEY_2)  # Commission Moth (30s)
	_key(scene, KEY_1)  # Keep Albatross active
	_key(scene, KEY_S)
	_key(scene, KEY_S)  # One-shot dispatch policy
	_key(scene, KEY_ESCAPE)
	_run_moth_jacks_timber_haul(scene)
	_restock_beach_and_craft(scene, 16, 2, 2)
	_wait_visitor_docked(scene, 1200)
	_key(scene, KEY_T)
	for _ms in 4:
		_key(scene, KEY_1)  # Market Hall +30% Plank sales!
	_key(scene, KEY_ESCAPE)
	if int(sv.scrip) < 42:
		# Advance cleanly to next shift so Jack's carriage restocks 2 fresh timber lots, then haul + Market Hall sale!
		_advance_to_shift_real(scene, int(sv.shift_index) + 1, true)
		_run_moth_jacks_timber_haul(scene)
		_restock_beach_and_craft(scene, 12, 2, 2)
		_wait_visitor_docked(scene, 1200)
		_key(scene, KEY_T)
		for _ms2 in 3:
			_key(scene, KEY_1)
		_key(scene, KEY_ESCAPE)
	_key(scene, KEY_G)
	_key(scene, KEY_3)  # Commission Gannet Mk.II (42s) -> 3 owned hulls!
	_key(scene, KEY_ESCAPE)
	_check(sv.owned_craft.size() == 3 and sv.tier == "trading_port",
		"Camp 3: Heavy Freight Enterprise earned 3 owned hulls & Trading Port without touching any chapter (hulls=%d, scrip=%d, inc=%d)" % [
			sv.owned_craft.size(), int(sv.scrip), int(sv.trade_income)])

	# Complete identical 7-shift operating week!
	_advance_to_shift_real(scene, TARGET_WEEK_SHIFTS, true)
	var cs3: Dictionary = BayCivic.ensure_state(sv)
	_check(not bool(cs3["festival_active"]) and BayCivic.built_pavilions_count(sv) == 0
		and int(cs3["lit_windows"]) == 0 and str((sv.chapters.get("last_ferry_mist", {}) as Dictionary).get("state", "")) == "declined"
		and sv.trade_income == sv.total_receipts_gross() and sv.scrip <= sv.trade_income and scene.contacts == 0,
		"Camp 3: Chapter-declining Heavy Freight week stayed un-railroaded, solvent & cleanly reconciled")

	_wait_real_daylight(scene)
	# Walk onto Old Wharf facing south to capture unmodified on-foot view of the un-railroaded 3-hull Heavy Freight Trading Port!
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y, 58.2))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0))
	_face_point(scene, c + Vector3(0.0, FirstLightBay.BEACH_Y + 2.0, 72.0))
	await _snap_player_view(scene, "s9-06-heavy-freight-declined-chapters.png")

	var res := {
		"name": "Heavy Freight Enterprise",
		"shifts": int(sv.shift_index),
		"scrip": int(sv.scrip),
		"trade_income": int(sv.trade_income),
		"receipts": int(sv.total_receipts_gross()),
		"tier": str(sv.tier),
		"hulls": sv.owned_craft.size(),
		"residents": sv.residents.size(),
		"settled": sv.settled_households.size(),
		"lit_windows": int(cs3["lit_windows"]),
		"pavilions": BayCivic.built_pavilions_count(sv),
		"festival": bool(cs3["festival_active"]),
		"branch": "declined",
		"peaceful": bool(sv.peaceful_harbour),
		"ambition": str(cs3["post_festival_choice"]),
		"frontier_unlocked": bool(cs3["frontier_unlocked"]),
		"contacts": int(scene.contacts),
	}
	_dispose_bay(scene)
	await process_frame
	print("[S9] Campaign 3 (Heavy Freight) complete: %s" % str(res))
	return res

func _run() -> void:
	_run_part_a_probes()
	if _probe_only:
		quit(0 if _failures == 0 else 1)
		return
	var c1: Dictionary = await _run_campaign_1_owner_operated()
	var c2: Dictionary = await _run_campaign_2_commuter_network()
	var c3: Dictionary = await _run_campaign_3_heavy_freight()

	# PART C — QUANTITATIVE 3-CAMPAIGN COMPARATIVE PROOF (STREETS, ACCOUNTS & CHOICE LEGIBILITY)
	_check(int(c1["shifts"]) >= TARGET_WEEK_SHIFTS and int(c2["shifts"]) >= TARGET_WEEK_SHIFTS and int(c3["shifts"]) >= TARGET_WEEK_SHIFTS,
		"Part C: All 3 campaigns completed the full %d-shift operating week under shared SkyClock weather" % TARGET_WEEK_SHIFTS)
	_check(str(c1["branch"]) == "lee_interchange" and str(c2["branch"]) == "evening_berth" and str(c3["branch"]) == "declined",
		"Part C: All 3 campaigns took distinct evening-crossing choices (%s vs %s vs %s)" % [c1["branch"], c2["branch"], c3["branch"]])
	_check(int(c1["hulls"]) == 1 and int(c2["hulls"]) == 2 and int(c3["hulls"]) == 3,
		"Part C: Meaningful fleet divergence across operating week (Owner=1, Commuter=2, Freight=3)")
	_check(int(c2["pavilions"]) > int(c3["pavilions"]) and int(c2["lit_windows"]) > int(c3["lit_windows"])
		and bool(c1["festival"]) and bool(c2["festival"]) and not bool(c3["festival"]),
		"Part C: Meaningful visible street & harbour divergence (Festival, Civic Pavilions & Lit Windows)")
	_check(int(c3["trade_income"]) > int(c1["trade_income"]) and int(c1["trade_income"]) >= 120,
		"Part C: Meaningful account divergence while keeping small owner-operated yard profitable (Owner=%ds, Commuter=%ds, Freight=%ds)" % [
			int(c1["trade_income"]), int(c2["trade_income"]), int(c3["trade_income"])])

	var wall_s := float(Time.get_ticks_msec() - _wall_t0) / 1000.0
	print("PHASE4_WEEK_COMPARE: Owner(branch=%s, hulls=%d, inc=%d, fest=%s, peaceful=%s, amb=%s) | Commuter(branch=%s, hulls=%d, inc=%d, pav=%d, win=%d, recov=%d, amb=%s) | Freight(branch=%s, hulls=%d, inc=%d, pav=%d, fest=%s)" % [
		c1["branch"], c1["hulls"], c1["trade_income"], str(c1["festival"]), str(c1["peaceful"]), c1["ambition"],
		c2["branch"], c2["hulls"], c2["trade_income"], c2["pavilions"], c2["lit_windows"], c2["recoveries"], c2["ambition"],
		c3["branch"], c3["hulls"], c3["trade_income"], c3["pavilions"], str(c3["festival"]),
	])
	if _failures == 0:
		print("PASS: sprint09_last_ferry_week_test (%d/%d checks, wall=%.1fs, mode=%s)" % [_checks, _checks, wall_s, "low" if _low_mode else "high"])
		quit(0)
	else:
		printerr("FAIL: sprint09_last_ferry_week_test (%d failures out of %d checks, wall=%.1fs, mode=%s)" % [_failures, _checks, wall_s, "low" if _low_mode else "high"])
		quit(1)
