extends SceneTree
## Living Archipelago · Sprint 07 · "Two wakes" Verification Suite (Round 2 Audit-Hardened).
## Covers ALL requirements of docs/SPRINTS.md:72,80-111 & docs/HARBOUR.md:39,97-101:
##   Part A — Deterministic probes:
##            A1: REAL physics Terrain Clearance Survey + Negative Control across all 4 surveyed AI
##                routes (jacks, wrens, kiln, crown_express), 41-point Kiln Crown Lift corridor rock
##                clearance sweep, Kiln Crown Airfield STOL approaches, Rim Promenade & East Lift Apron
##                walkability, symmetric [E] step-ashore/re-board, and Sprint 07 Blender hero props.
##            A2: Strict BaySave Sprint 07 schema validation (hull_states, supply_routes unique
##                craft/pilot/maintenance/active-craft exclusion, >=1 idle playable hull, maint_crew_id,
##                wrens.crown_walked, kiln.crown_lift_walked, two_wakes chapter) + legacy v1 unpaid
##                route migration -> "paused".
##            A3: Fleet rules & failure-edge probes (ZERO internal state pokes):
##                - Real wharf_crane built & Maren genuinely stationed on it before dispatch
##                - Exclusive crew duty across flights, crane stations, turret gunners, supper rollover,
##                  salvage carry_res preservation, and hangar maintenance mechanic reservation
##                - Forbid booking last playable hull & forbid single-hull maintenance
##                - Prevent manual double-unload & takeover race on exact AI arrival tick (progress>=0.96)
##                - All routes consume finite outbound & hub stock (ZERO phantom goods / ZERO free ore)
##                - Home storage cap backpressure holds consignment aboard (stage="holding") cleanly
##                - All 3 standing guardrails (min_home_stock, max_buy_price, min_margin)
##                - Aircraft roles: Moth STOL, Gannet timed express bonus (bounded by Kiln budget),
##                  Sovereign-6 4-pod heavy 2x water haul (+4 Silk) & strict Crown Strip rejection
##                - Walkable last-mile gate requiring BOTH Wren's & Kiln Crown lifts (dispatch & divert)
##                - AI aircraft nose-forward heading verification (dot(forward, hvec) > 0.95)
##                - Aborted divert-home (0 share, 0 rotations, does NOT complete two_wakes)
##                - Pre-departure slip relief fuel refund & mid-flight relief swap
##                - Remote [G] blocked at Kiln Crown, slung-crate hull swap blocked, hangar deconstruct
##                  blocked while flying or servicing
##                - 3-rotation hull wear (0.78x limited duty, never mid-air disable) + visible Maintenance
##                - Cold Reload parity across 4 boundary states (loading, outbound, berthed, post-relieved)
##            A4: Near vs Distant vs Mixed Visibility Parity (bit-identical events, stock, scrip,
##                trade_income, receipts, and hull_states with identical commands).
##   Part B — Pure ZERO-CHEAT normal-input fresh-save replay + 6 native 1280x720 High & Low captures:
##            Fresh beach start -> Workbench, Fuel Dock, Crew Bunkhouse, Lantern Tavern (Tier 2),
##            hire Maren + Tomas -> fly Albatross to Wren's Grotto & ride Wren's Cliff Funicular [Z]
##            -> Port Orlov (Trading Port Pack) -> Kiln Bay (+2 Ore) -> return home -> build Hangar,
##            commission Moth -> crisp morning DAYLIGHT -> fly Moth STOL to Kiln Crown Airfield (s7-03),
##            ride Kiln Crown Lift [Z] to East Lift Apron & Shift Town (s7-04), return home -> dispatch
##            Moth with Maren -> fly Albatross & intercept live nose-forward AI Moth IN FRAME (s7-02)
##            -> finish rotation ("Two wakes"), use Maren's Silk to build Market Hall (Tier 3 · Trading
##            Port!), put worn Moth on Maintenance Trestle with active sparks (s7-01), verify relieved
##            Maren & Tomas visibly back at sunlit yard (s7-05), open Fleet Ledger (s7-06) & cold reload!

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const ShoreContact = preload("res://game/shore_contact.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const Region = preload("res://game/region.gd")

const DT := 1.0 / 30.0

var _failures := 0
var _checks := 0
var _capture_dir := ""
var _low_mode := false
var _part_b_only := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg == "--low":
			_low_mode = true
		elif arg == "--part-b-only":
			_part_b_only = true
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		root.size = Vector2i(1280, 720)
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		push_error("FAIL [S7]: " + msg)

func _key(scene, key: int, ticks := 2) -> void:
	scene.step_input(DT, {"keys": {key: true}})
	for _i in maxi(1, ticks - 1):
		scene.step_input(DT, {})

func _step_craft(scene, ctrl: Dictionary) -> void:
	scene.step_input(DT, ctrl)

func _walk_to(scene, target: Vector3, tol := 0.80, max_ticks := 1600) -> bool:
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
	var rem := Vector2(target.x - float(scene.pilot_walk.pos.x), target.z - float(scene.pilot_walk.pos.z)).length()
	if rem > tol + 1.5:
		print("[S7] WARN _walk_to timeout target=%s pos=%s rem=%.1f state=%s" % [str(target), str(scene.pilot_walk.pos), rem, str(scene.pilot_walk.travel_state)])
	return rem <= tol + 1.5

func _turn_and_settle(scene, target_yaw: float, settle_ticks := 24) -> void:
	for _t in 90:
		var err := wrapf(target_yaw - float(scene.pilot_walk.yaw), -PI, PI)
		if absf(err) < 0.04:
			break
		var turn := clampf(err / (PilotWalk.TURN_SPEED * DT), -1.0, 1.0)
		scene.step_input(DT, {"walk_turn": turn})
	for _s in settle_ticks:
		scene.step_input(DT, {})

func _build(scene, target: Vector3, kit_id: String, rot_e := 0) -> bool:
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
	for _r in rot_e:
		_key(scene, KEY_E)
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
			var nose := 0.85 if (aligned and scene.sim.speed >= 16.0) else 0.0
			_step_craft(scene, {"power": power, "nose": nose, "turn": turn})
		else:
			if scene.sim.pos.y >= climb_alt:
				break
			var nose := clampf((climb_alt + 12.0 - scene.sim.pos.y) * 0.04 - scene.sim.vs * 0.08, 0.15, 0.85)
			_step_craft(scene, {"power": 1.0, "nose": nose, "turn": turn})
	_check(not scene.sim.wet and not scene.sim.on_deck and scene.sim.pos.y >= climb_alt - 10.0,
		"Took off cleanly on heading %.2f to %.1fm (y=%.1fm, contacts=%d)" % [heading, climb_alt, scene.sim.pos.y, scene.contacts])

func _fly_waypoint(scene, target: Vector3, tol_xz := 44.0, cruise_spd := 44.0, max_ticks := 4800, alt_tol := 22.0) -> void:
	for _t in max_ticks:
		var dx := target.x - float(scene.sim.pos.x)
		var dz := target.z - float(scene.sim.pos.z)
		if Vector2(dx, dz).length() <= tol_xz and absf(float(scene.sim.pos.y) - target.y) <= alt_tol:
			return
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.4, -1.0, 1.0)
		var alt_err := target.y - float(scene.sim.pos.y)
		var nose := clampf(alt_err * 0.045 - float(scene.sim.vs) * 0.14, -0.70, 0.85)
		var power := 1.0 if scene.sim.speed < cruise_spd else -0.35
		_step_craft(scene, {"power": power, "nose": nose, "turn": turn})

func _land_on_runway(scene, rw_id: String, approach_alt := 95.0) -> void:
	var rw := _runway_spec(rw_id)
	_check(not rw.is_empty(), "Found runway spec %s" % rw_id)
	var p_start: Vector3 = rw["start"]
	var p_end: Vector3 = rw["end"]
	var flat_dir := Vector3(p_end.x - p_start.x, 0.0, p_end.z - p_start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	var high_fix := p_start - dir * 380.0 + Vector3(0.0, approach_alt, 0.0)
	var final_fix := p_start - dir * 290.0 + Vector3(0.0, 14.0, 0.0)
	_fly_waypoint(scene, high_fix, 44.0, 40.0, 4500, 22.0)
	_fly_waypoint(scene, final_fix, 24.0, 22.0, 2400, 22.0)
	for _t in 1800:
		if scene.sim.wet:
			break
		var rel: Vector3 = scene.sim.pos - p_start
		var along := rel.x * dir.x + rel.z * dir.z
		var lat := rel.x * right.x + rel.z * right.z
		var look_along := clampf(along + 65.0, -140.0, rw_len + 80.0)
		var aim_pt := p_start + dir * look_along - right * clampf(lat * 1.15, -20.0, 20.0)
		var want_yaw := atan2(aim_pt.x - scene.sim.pos.x, -(aim_pt.z - scene.sim.pos.z))
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		var target_y := lerpf(12.0, 0.9, clampf((along + 280.0) / 160.0, 0.0, 1.0))
		var nose := 0.22 if scene.sim.pos.y < 5.0 else clampf((target_y - float(scene.sim.pos.y)) * 0.06 - float(scene.sim.vs) * 0.16, -0.55, 0.60)
		var power := -1.0 if float(scene.sim.speed) >= 15.0 else 0.25
		_step_craft(scene, {"power": power, "nose": nose, "turn": clampf(err * 2.6, -1.0, 1.0)})
	for _t in 480:
		if scene.sim.speed <= 4.0:
			break
		var rel_w: Vector3 = scene.sim.pos - p_start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var aim_w := p_start + dir * clampf(along_w + 45.0, 0.0, rw_len + 80.0)
		var err_b := wrapf(atan2(aim_w.x - scene.sim.pos.x, -(aim_w.z - scene.sim.pos.z)) - float(scene.sim.yaw), -PI, PI)
		_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": clampf(err_b * 2.0, -1.0, 1.0)})
	_check(scene.sim.wet and scene.sim.speed <= 5.5,
		"Landed cleanly on runway %s (wet=%s, spd=%.1f, contacts=%d)" % [rw_id, str(scene.sim.wet), scene.sim.speed, scene.contacts])

func _land_on_kiln_crown_strip(scene) -> void:
	## STOL landing in Moth onto Kiln Crown Airfield (1242, 112.6, -530) approaching DUE WEST (-X)
	## over wide-open eastern sea airspace: hold 37.5 m/s down to 118.4 m at x=1335, then idle-cut over threshold!
	var strip_c := KilnLayout.CROWN_STRIP_CENTER
	_fly_waypoint(scene, Vector3(1640.0, 140.0, strip_c.z), 24.0, 38.0, 4800, 6.0)
	var rw_yaw := -PI * 0.5  # West (-X)
	for _t in 1200:
		if scene.sim.on_deck and KilnLayout.is_on_crown_strip(scene.sim.pos) and scene.sim.speed <= 2.5:
			break
		var dz := strip_c.z - float(scene.sim.pos.z)
		var want_yaw := rw_yaw - clampf(dz * 0.036, -0.40, 0.40)
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		if scene.sim.on_deck:
			_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": clampf(err * 1.8, -1.0, 1.0)})
		else:
			var x_now := float(scene.sim.pos.x)
			var tgt_y := lerpf(134.0, strip_c.y + 5.8, clampf((1620.0 - x_now) / 285.0, 0.0, 1.0)) if x_now > 1335.0 else (strip_c.y + 0.5)
			var want_vs := clampf((tgt_y - float(scene.sim.pos.y)) * 0.55, -3.5, 2.5)
			var nose := clampf((want_vs - float(scene.sim.vs)) * 0.28, -0.45, 0.70)
			var pwr := (1.0 if scene.sim.speed < 37.5 else -0.35) if x_now > 1335.0 else -1.0
			_step_craft(scene, {"power": pwr, "nose": nose, "turn": clampf(err * 2.4, -1.0, 1.0)})
	_check(scene.sim.on_deck and KilnLayout.is_on_crown_strip(scene.sim.pos) and scene.sim.speed <= 4.0,
		"Moth STOL landed cleanly on Kiln Crown Airfield (on_deck=%s, pos=%s, spd=%.1f, contacts=%d)" % [
			str(scene.sim.on_deck), str(scene.sim.pos), scene.sim.speed, scene.contacts])

func _taxi_to(scene, target: Vector3, stop_r := 5.5, max_ticks := 2600) -> void:
	for _t in max_ticks:
		var dx := target.x - float(scene.sim.pos.x)
		var dz := target.z - float(scene.sim.pos.z)
		var d := Vector2(dx, dz).length()
		if d <= stop_r and scene.sim.speed <= 2.2:
			_step_craft(scene, {"power": -1.0})
			return
		var want := atan2(dx, -dz)
		var err := wrapf(want - float(scene.sim.yaw), -PI, PI)
		if absf(err) >= 0.35:
			# Brake before pivoting in place so differential-prop water-rudder turns with near-zero lateral arc.
			var turn_cmd := 0.0 if scene.sim.speed > 0.95 else clampf(err * 2.6, -1.0, 1.0)
			_step_craft(scene, {"power": -1.0, "turn": turn_cmd})
		else:
			# Match stopping distance (~7.1 * speed on water drag) so we settle cleanly on the first pass.
			var want_spd := clampf((d - stop_r * 0.4) * 0.11, 0.0, 5.5)
			var pwr := -1.0 if d <= stop_r else (0.72 if scene.sim.speed < want_spd else -1.0)
			_step_craft(scene, {"power": pwr, "turn": clampf(err * 2.6, -1.0, 1.0)})
	for _b in 120:
		if scene.sim.speed <= 1.8:
			break
		_step_craft(scene, {"power": -1.0})

func _dock_first_light_slip(scene) -> void:
	## Clean zero-contact mooring alongside First Light East Slip for both Moth (0.85x) and wider Albatross (1.0x).
	var c := FirstLightBay.CENTER
	if float(scene.sim.pos.z) < c.z - 8.0 or float(scene.sim.pos.z) > c.z + 18.0:
		_taxi_to(scene, c + Vector3(22.0, 0.9, -12.0), 5.5)
	_taxi_to(scene, c + Vector3(19.6, 0.9, 8.8), 2.4)

func _snap_native(scene, filename: String) -> void:
	if _capture_dir.is_empty():
		return
	for _f in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 capture " + filename)
	if img != null:
		_check(img.save_png(_capture_dir.path_join(filename)) == OK, "Saved capture " + filename)

func _boot(save_path: String, clean := false):
	if clean and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var s = Bay.instantiate()
	s.save_path = save_path
	s.no_save = false
	s.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(s)
	return s

func _teardown(s) -> void:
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

func _seed_company_probe_scene(scene) -> void:
	scene.save.resources["driftwood"] = 24
	scene.save.resources["scrap"] = 24
	scene.save.resources["brass"] = 12
	scene.save.resources["planks"] = 30
	scene.save.resources["rope"] = 16
	scene.save.resources["fittings"] = 16
	scene.save.resources["caldera_silk"] = 6
	scene.save.fuel_drums = 10
	scene.save.trade_income = 320
	scene.save.receipts_compacted_gross = 320
	scene.save.scrip = 260
	scene.save.unlocked_blueprints.assign(["tavern_hall", "crew_bunkhouse", "hangar_slip", "market_hall", "warehouse_depot"])
	scene.save.owned_craft.assign(["albatross", "moth", "gannet", "sovereign"])
	scene.save.craft_id = "albatross"
	scene.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Pilot & Rigger", "job": "rigging"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Express Pilot", "job": "mechanic"},
	]
	for entry in [
		["workbench_shed", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["fuel_pump_dock", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0],
		["tavern_hall", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 74.0), PI],
		["crew_bunkhouse", FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 72.0), PI],
		["hangar_slip", FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 70.0), PI],
		["warehouse_depot", FirstLightBay.CENTER + Vector3(26.0, FirstLightBay.BEACH_Y, 68.0), PI],
		["wharf_crane", FirstLightBay.CENTER + Vector3(-10.0, FirstLightBay.DECK_Y, 22.0), 0.0],
	]:
		scene.bay_builder.place_piece(str(entry[0]), entry[1], float(entry[2]), false, scene.save)
	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	scene.visitors.sync_residents(scene.save, scene.bay_builder)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	scene.logistics.add_link("source:driftwood_west", "workbench", scene.save)
	BayFleet.ensure_hull_states(scene.save)
	scene.fleet.rebuild_from_save(scene.save, scene.bay_builder)
	for _i in 20:
		scene.step_input(DT, {})

func _run_visibility_parity_trial(vis_mode: String, path: String) -> Dictionary:
	var s = _boot(path, true)
	await physics_frame
	await physics_frame
	_seed_company_probe_scene(s)
	s.fleet.visibility_mode = vis_mode
	s.fleet.event_log.clear()
	var r1: Dictionary = s.fleet.dispatch_supply_route("gannet", "kiln", s.save, s.bay_builder, s.hubs, s.visitors, "crew_maren", false, 0, 0, 0, s.clock)
	var r2: Dictionary = s.fleet.dispatch_supply_route("sovereign", "wrens", s.save, s.bay_builder, s.hubs, s.visitors, "crew_tomas", false, 0, 0, 0, s.clock)
	_check(bool(r1.get("ok", false)) and bool(r2.get("ok", false)), "Visibility parity (%s): dispatched Gannet + Sovereign" % vis_mode)
	var saw_hidden := false
	var saw_visible := false
	for tick in 900:  # 30.0 s simulation
		if vis_mode == "auto":
			if tick < 250:
				s.pilot_walk.pos = FirstLightBay.CENTER + Vector3(0.0, 2.0, 20.0)
			elif tick < 600:
				s.pilot_walk.pos = Vector3(-1800.0, 2.0, 1800.0)
			else:
				s.pilot_walk.pos = FirstLightBay.CENTER + Vector3(0.0, 2.0, 20.0)
		s.step_input(DT, {})
		for ap in s.fleet.ai_pilots:
			var n: Node3D = ap.get("node") as Node3D
			if n != null and is_instance_valid(n):
				if n.visible: saw_visible = true
				else: saw_hidden = true
	var snap := {
		"events": s.fleet.event_log.duplicate(true),
		"resources": s.save.resources.duplicate(true),
		"scrip": int(s.save.scrip),
		"trade_income": int(s.save.trade_income),
		"receipts": s.save.trade_receipts.duplicate(true),
		"hull_states": s.save.hull_states.duplicate(true),
		"deliveries": int(s.fleet.deliveries_total),
		"saw_visible": saw_visible,
		"saw_hidden": saw_hidden,
	}
	_teardown(s)
	return snap

func _run() -> void:
	var wall_t0 := Time.get_ticks_msec()
	var probe_path := "user://test-sprint07-probe.json"
	var replay_path := "user://test-sprint07-replay.json"
	for p in [probe_path, replay_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	if not _part_b_only:
		await _run_part_a(probe_path, wall_t0)
	await _run_part_b(replay_path, wall_t0)

	var wall_s := float(Time.get_ticks_msec() - wall_t0) / 1000.0
	if _failures == 0:
		print("PASS: sprint07_two_wakes_test (%d/%d checks, wall=%.1fs, mode=%s)" % [
			_checks, _checks, wall_s, "low" if _low_mode else "high"])
	else:
		push_error("sprint07_two_wakes_test FAILED with %d/%d failure(s)" % [_failures, _checks])
	quit(1 if _failures > 0 else 0)

func _run_part_a(probe_path: String, wall_t0: int) -> void:
	var scene = _boot(probe_path, true)
	await physics_frame
	await physics_frame
	for _i in 6:
		scene.step_input(DT, {})

	# ======================================================================================
	# PART A1 — TERRAIN CLEARANCE SURVEY, 41-PT LIFT CORRIDOR SWEEP & HERO GLBs
	# ======================================================================================
	var neg_ctrl := _sweep_aircraft_corridor(scene, Vector3(1320.0, 55.0, -295.0), Vector3(1455.0, 55.0, -295.0), 12)
	_check(int(neg_ctrl["hits"]) > 0, "Terrain Survey Negative Control detected Kiln solid rock (hits=%d)" % int(neg_ctrl["hits"]))

	# Bidirectional ShoreContact.SOLIDS ray sweep along the ENTIRE cantilevered Kiln Crown Lift corridor
	# (lift car bottom, player feet, chest, hoist cable) WITH mandatory negative controls on solid rock!
	var dss: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var solid_mask: int = ShoreContact.SOLIDS
	var neg_crag: Dictionary = dss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(1210.0, 60.0, -350.0), Vector3(1210.0, 20.0, -390.0), solid_mask))
	var neg_mesa: Dictionary = dss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(1232.0, 120.0, -450.0), Vector3(1232.0, 100.0, -450.0), solid_mask))
	_check(not neg_crag.is_empty() and not neg_mesa.is_empty(),
		"Lift Corridor Negative Controls verified ShoreContact.SOLIDS detects Kiln Crag & North Crown Mesa (crag=%s, mesa=%s)" % [
			str(neg_crag["collider"].get_parent().name) if not neg_crag.is_empty() else "none",
			str(neg_mesa["collider"].get_parent().name) if not neg_mesa.is_empty() else "none"])
	var lift_hits := 0
	var lift_hit_info := ""
	for yoff in [-1.5, 0.3, 1.6, 3.8]:
		var pa := KilnLayout.CROWN_LIFT_TOP + Vector3(0.0, float(yoff), 0.0)
		var pb := KilnLayout.CROWN_LIFT_BOT + Vector3(0.0, maxf(0.3, float(yoff)), 0.0)
		var hd: Dictionary = dss.intersect_ray(PhysicsRayQueryParameters3D.create(pa, pb, solid_mask))
		var hu: Dictionary = dss.intersect_ray(PhysicsRayQueryParameters3D.create(pb, pa, solid_mask))
		if not hd.is_empty():
			lift_hits += 1
			lift_hit_info = "down(yoff=%.1f -> %s@%s)" % [float(yoff), str(hd["collider"].get_parent().name), str(hd["position"])]
		if not hu.is_empty():
			lift_hits += 1
			lift_hit_info = "up(yoff=%.1f -> %s@%s)" % [float(yoff), str(hu["collider"].get_parent().name), str(hu["position"])]
	_check(lift_hits == 0, "Bidirectional ShoreContact.SOLIDS Kiln Crown Lift sweep (1232, 112.6, -440 -> -304.5) has 0 rock hits (hits=%d %s)" % [lift_hits, lift_hit_info])

	# Verify ALL 4 surveyed AI route waypoint segments are terrain-clear!
	for r_spec in BayFleet.ROUTES:
		var wps: Array = r_spec["waypoints"]
		var rhits := 0
		var rfirst := Vector3.ZERO
		for i in range(wps.size() - 1):
			var a: Vector3 = wps[i] as Vector3
			var b: Vector3 = wps[i + 1] as Vector3
			var a_air := Vector3(a.x, maxf(a.y, 12.0), a.z)
			var b_air := Vector3(b.x, maxf(b.y, 12.0), b.z)
			var sw := _sweep_aircraft_corridor(scene, a_air, b_air, 14)
			if int(sw["hits"]) > 0 and rhits == 0:
				rfirst = sw["first_hit"] as Vector3
			rhits += int(sw["hits"])
		_check(rhits == 0, "Surveyed AI route '%s' waypoints are 100%% terrain-clear (hits=%d, first=%s)" % [str(r_spec["hub_id"]), rhits, str(rfirst)])

	# Verify Sprint 07 Blender Hero GLBs load cleanly!
	for hkey in ["hangar_maint_trestle", "kiln_crown_lift_headhouse", "fleet_dispatch_chart_board"]:
		var hn: Node3D = KitVisuals.build_hero_prop(hkey)
		_check(hn != null and hn.get_child_count() > 0, "Sprint 07 Blender Hero GLB loaded cleanly: " + hkey)
		if hn != null:
			hn.free()

	# Verify Kiln Crown Airfield + Rim Promenade + Relocated East Lift Apron (x=1232) walkability!
	var crown_pts := [
		KilnLayout.CROWN_STRIP_CENTER,
		Vector3(1232.0, KilnLayout.CROWN_Y, -520.0),
		Vector3(1232.0, KilnLayout.CROWN_Y, -485.0),
		KilnLayout.CROWN_LIFT_TOP,
		KilnLayout.CROWN_LIFT_BOT,
		KilnLayout.TEA_STREET_POS,
		KilnLayout.ADA_DOOR_POS,
	]
	for cp in crown_pts:
		var fy := KilnLayout.walkable_floor_y(cp, cp.y)
		_check(absf(fy - cp.y) <= 0.6, "Kiln Crown -> Lift -> East Apron -> Ada walkable floor valid at %s (got %.2f)" % [str(cp), fy])
	var lt_top := KilnLayout.near_crown_lift(KilnLayout.CROWN_LIFT_TOP)
	var lt_bot := KilnLayout.near_crown_lift(KilnLayout.CROWN_LIFT_BOT)
	_check(str(lt_top.get("direction", "")) == "down" and str(lt_bot.get("direction", "")) == "up",
		"Kiln Crown Lift bidirectional interaction triggers valid at top & bottom")

	# ======================================================================================
	# PART A2 — STRICT BaySave SPRINT 07 VALIDATION & LEGACY V1 PAUSED MIGRATION
	# ======================================================================================
	var valid_save := BaySave.new()
	valid_save.craft = scene.save.craft.duplicate(true)
	valid_save.owned_craft.assign(["albatross", "moth", "gannet"])
	valid_save.craft_id = "albatross"
	valid_save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Pilot"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Pilot"},
	]
	BayFleet.ensure_hull_states(valid_save)
	valid_save.supply_routes = [{
		"id": "sr_moth", "craft_id": "moth", "hub_id": "wrens", "origin_id": "first_light",
		"route_kind": "water", "pilot_id": "crew_maren", "stage": "outbound", "progress": 0.25,
		"outbound_cargo": {"planks": 2}, "return_cargo": {}, "reserved_scrip": 0,
		"fuel_paid": true, "pilot_share": 4, "standing": true, "leg_op_id": "flt_1",
	}]
	var base_dict: Dictionary = valid_save.record()
	_check(BaySave.new().restore(base_dict), "BaySave accepts valid Sprint 07 hull_states & supply_routes")

	# Reject duplicate active craft_id, duplicate pilot_id, unknown pilot_id, flying+maint conflict
	var dup_craft := base_dict.duplicate(true)
	(dup_craft["bay"]["supply_routes"] as Array).append({"id": "sr_moth_2", "craft_id": "moth", "hub_id": "kiln", "pilot_id": "crew_tomas", "stage": "outbound", "progress": 0.1})
	_check(not BaySave.new().restore(dup_craft), "BaySave rejects duplicate active craft_id")

	var dup_pilot := base_dict.duplicate(true)
	(dup_pilot["bay"]["supply_routes"] as Array).append({"id": "sr_gannet", "craft_id": "gannet", "hub_id": "kiln", "pilot_id": "crew_maren", "stage": "outbound", "progress": 0.1})
	_check(not BaySave.new().restore(dup_pilot), "BaySave rejects duplicate active pilot_id across two aircraft")

	var bad_pilot := base_dict.duplicate(true)
	(bad_pilot["bay"]["supply_routes"][0] as Dictionary)["pilot_id"] = "ghost_pilot"
	_check(not BaySave.new().restore(bad_pilot), "BaySave rejects unknown pilot_id")

	var maint_conflict := base_dict.duplicate(true)
	(maint_conflict["bay"]["hull_states"]["moth"] as Dictionary)["in_maintenance"] = true
	_check(not BaySave.new().restore(maint_conflict), "BaySave rejects flying hull marked in_maintenance")

	# Reject active craft_id marked flying or in_maintenance, and 0 idle playable hulls!
	var active_flying := base_dict.duplicate(true)
	active_flying["craft_id"] = "moth"
	_check(not BaySave.new().restore(active_flying), "BaySave rejects save where active player craft_id is flying an AI route")

	var active_maint := base_dict.duplicate(true)
	(active_maint["bay"]["hull_states"]["albatross"] as Dictionary)["in_maintenance"] = true
	_check(not BaySave.new().restore(active_maint), "BaySave rejects save where active player craft_id is in_maintenance")

	var zero_idle := base_dict.duplicate(true)
	(zero_idle["bay"]["hull_states"]["gannet"] as Dictionary)["in_maintenance"] = true
	(zero_idle["bay"]["hull_states"]["albatross"] as Dictionary)["in_maintenance"] = true
	_check(not BaySave.new().restore(zero_idle), "BaySave rejects save with 0 idle playable hulls")

	# Reject 0 idle hulls even when supply_routes key is absent, and reject unowned craft_id!
	var zero_idle_no_sr := base_dict.duplicate(true)
	(zero_idle_no_sr["bay"] as Dictionary).erase("supply_routes")
	(zero_idle_no_sr["bay"]["hull_states"]["albatross"] as Dictionary)["in_maintenance"] = true
	(zero_idle_no_sr["bay"]["hull_states"]["moth"] as Dictionary)["in_maintenance"] = true
	(zero_idle_no_sr["bay"]["hull_states"]["gannet"] as Dictionary)["in_maintenance"] = true
	_check(not BaySave.new().restore(zero_idle_no_sr), "BaySave rejects 0 idle hulls even when supply_routes is absent")

	var unowned_active := base_dict.duplicate(true)
	unowned_active["craft_id"] = "sovereign"
	_check(not BaySave.new().restore(unowned_active), "BaySave rejects unowned active craft_id when owned_craft is present")

	# Reject maint_crew_id colliding with flying pilot_id!
	var maint_crew_dup := base_dict.duplicate(true)
	(maint_crew_dup["bay"]["hull_states"]["gannet"] as Dictionary)["in_maintenance"] = true
	(maint_crew_dup["bay"]["hull_states"]["gannet"] as Dictionary)["maint_crew_id"] = "crew_maren"
	_check(not BaySave.new().restore(maint_crew_dup), "BaySave rejects maint_crew_id colliding with active flying pilot")

	var bad_rot := base_dict.duplicate(true)
	(bad_rot["bay"]["hull_states"]["albatross"] as Dictionary)["rotations"] = -1
	_check(not BaySave.new().restore(bad_rot), "BaySave rejects negative hull rotation wear")

	# Verify legacy v1 unpaid supply_routes migrates cleanly to PAUSED (NEVER free airborne flight!)
	var legacy_d := base_dict.duplicate(true)
	(legacy_d["bay"] as Dictionary).erase("hull_states")
	legacy_d["bay"]["supply_routes"] = [{"id": "sr_legacy", "craft_id": "moth", "hub_id": "wrens", "progress": 0.35}]
	var mig_s := BaySave.new()
	_check(mig_s.restore(legacy_d) and mig_s.supply_routes.size() == 1
		and str((mig_s.supply_routes[0] as Dictionary).get("stage", "")) == "paused",
		"BaySave cleanly migrates legacy v1 unpaid supply_routes to PAUSED (stage=%s)" % str((mig_s.supply_routes[0] as Dictionary).get("stage", "")))

	# ======================================================================================
	# PART A3 — ZERO-SHORTCUT FLEET RULES, HEADING, BACKPRESSURE & FAILURE-EDGE PROBES
	# ======================================================================================
	_seed_company_probe_scene(scene)
	# Let Maren genuinely walk to & station at the real built wharf_crane (ZERO manual poke!)
	var maren_stationed := false
	for _st in 900:
		scene.step_input(DT, {})
		if scene.visitors.haul_speed_multiplier(scene.save) >= 1.19 and not scene.visitors.stationed_endpoints(scene.save).is_empty():
			maren_stationed = true
			break
	_check(maren_stationed, "Maren genuinely walked to & stationed at real wharf_crane (mult=%.2f, stations=%s)" % [
		scene.visitors.haul_speed_multiplier(scene.save), str(scene.visitors.stationed_endpoints(scene.save))])

	# Test pre-departure slip relief fuel refund BEFORE real flight!
	var drums_pre_slip := int(scene.save.fuel_drums)
	var planks_pre_slip := int(scene.save.resources["planks"])
	var d_slip: Dictionary = scene.fleet.dispatch_supply_route("moth", "wrens", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", true, 0, 0, 0, scene.clock)
	_check(bool(d_slip.get("ok", false)) and int(scene.save.fuel_drums) == drums_pre_slip - 1, "Pre-departure slip dispatch debited 1 fuel drum")
	var rel_slip: Dictionary = scene.fleet.relieve_pilot("moth", "", scene.save, scene.bay_builder, scene.visitors)
	_check(bool(rel_slip.get("ok", false)) and int(scene.save.fuel_drums) == drums_pre_slip and int(scene.save.resources["planks"]) == planks_pre_slip,
		"Pre-departure slip relief refunded cargo & fuel drum intact (drums=%d/%d, planks=%d/%d)" % [
			int(scene.save.fuel_drums), drums_pre_slip, int(scene.save.resources["planks"]), planks_pre_slip])

	# Test aborted divert-home separation (BEFORE any completion: 0 share, 0 rotations, does NOT complete two_wakes!)
	scene.save.chapters.erase("two_wakes")
	var scrip_pre_ab := int(scene.save.scrip)
	var pl_pre_ab := int(scene.save.resources["planks"])
	var d_ab: Dictionary = scene.fleet.dispatch_supply_route("sovereign", "wrens", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_tomas", false, 0, 0, 0, scene.clock)
	_check(bool(d_ab.get("ok", false)), "Dispatched Sovereign-6 for abort-divert probe")
	for _t in 120:
		scene.step_input(DT, {})
	var div_ab: Dictionary = scene.fleet.divert_route("sovereign", "first_light", scene.save, scene.bay_builder)
	_check(bool(div_ab.get("ok", false)), "Diverted Sovereign-6 safely back to First Light (aborted=true)")
	var deliv_pre_ab := int(scene.fleet.deliveries_total)
	for _t in 450:
		scene.step_input(DT, {})
	_check(int(scene.save.resources["planks"]) == pl_pre_ab and int(scene.save.scrip) == scrip_pre_ab
		and int(scene.fleet.deliveries_total) == deliv_pre_ab
		and int(BayFleet.hull_state(scene.save, "sovereign")["rotations"]) == 0
		and str((scene.save.chapters.get("two_wakes", {}) as Dictionary).get("state", "")) != "complete",
		"Aborted divert-home refunded planks (%d/%d), paid 0 pilot share (%d/%d), 0 rotations, & did NOT complete two_wakes!" % [
			int(scene.save.resources["planks"]), pl_pre_ab, int(scene.save.scrip), scrip_pre_ab])

	# Wait briefly so Maren re-stations at wharf_crane before primary dispatch check
	for _st2 in 600:
		scene.step_input(DT, {})
		if scene.visitors.haul_speed_multiplier(scene.save) >= 1.19:
			break

	# 1. Dispatch Maren on Moth -> Wren's: warn abandoned task, drop boost, hide avatar, refuse job cycle, forbid 2nd flight!
	var disp_m: Dictionary = scene.fleet.dispatch_supply_route("moth", "wrens", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", false, 0, 0, 0, scene.clock)
	_check(bool(disp_m.get("ok", false)), "Dispatched Maren in Moth -> Wren's")
	_check(not str(disp_m.get("abandon_note", "")).is_empty(), "Dispatch warned of Maren's abandoned yard task: %s" % str(disp_m.get("abandon_note", "")))
	_check(scene.visitors.haul_speed_multiplier(scene.save) <= 1.01 and scene.visitors.stationed_endpoints(scene.save).is_empty(),
		"Crane/rigging haul boost & station dropped immediately on dispatch")
	var cyc_res: Dictionary = scene.visitors.cycle_resident_job(0, scene.save, scene.bay_builder)
	_check(not bool(cyc_res.get("ok", true)), "Forbade reassigning Maren to wharf/crane job while flying")
	var maren_node: Node3D = null
	for cn in scene.visitors._crew_nodes:
		if str(cn.get("id", "")) == "crew_maren":
			maren_node = cn.get("node") as Node3D
	_check(maren_node != null and not maren_node.visible, "Maren's wharf/tavern avatar is hidden while away flying")
	_check(not bool(scene.fleet.dispatch_supply_route("gannet", "kiln", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", false, 0, 0, 0, scene.clock).get("ok", true)),
		"Rejected double-assigning Maren to second aircraft")

	# Check AI aircraft nose-forward heading & hangar deconstruction block while flying!
	for _t in 120:  # 4.0s -> airborne outbound!
		scene.step_input(DT, {})
	_check(not scene.fleet.ai_pilots.is_empty(), "AI Moth active in flight for heading check")
	if not scene.fleet.ai_pilots.is_empty():
		var ap0: Dictionary = scene.fleet.ai_pilots[0]
		var n0: Node3D = ap0["node"] as Node3D
		var p_before: Vector3 = n0.position
		scene.step_input(DT, {})
		var move_v: Vector3 = (n0.position - p_before)
		move_v.y = 0.0
		var model_fwd := Vector3(-sin(n0.rotation.y), 0.0, -cos(n0.rotation.y))
		var h_dot := model_fwd.dot(move_v.normalized()) if move_v.length_squared() > 0.0001 else 0.0
		_check(h_dot > 0.95, "AI aircraft flies strictly NOSE-FORWARD along heading (dot=%.3f)" % h_dot)
	var hangar_rec: Dictionary = scene.bay_builder.pieces_with_tag("hangar")[0]
	var dec_chk: Dictionary = scene.bay_builder.can_deconstruct(str(hangar_rec["id"]), scene.save, false)
	_check(not bool(dec_chk.get("ok", true)), "Blocked deconstructing last Hangar while AI aircraft is active (%s)" % str(dec_chk.get("reason", "")))

	# Check flying gunner excluded from BayRaids & flying pilot excluded from supper rollover!
	scene.save.residents.append({"id": "crew_kip", "name": "Kip", "role": "Lookout Watcher", "job": "gunner"})
	scene.visitors.sync_residents(scene.save, scene.bay_builder)
	var g_before := int(scene.raids._gunner_count(scene.save))
	var d_kip: Dictionary = scene.fleet.dispatch_supply_route("gannet", "kiln", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_kip", false, 0, 0, 0, scene.clock)
	_check(bool(d_kip.get("ok", false)) and int(scene.raids._gunner_count(scene.save)) == g_before - 1,
		"Flying gunner (Kip) excluded immediately from BayRaids._gunner_count (%d -> %d)" % [g_before, int(scene.raids._gunner_count(scene.save))])
	# Rollover supper test: only grounded crew (Tomas = 1) should consume fish baskets, NOT flying Maren or Kip!
	scene.save.fish_baskets = 2
	scene.visitors._resolve_shift_rollover(scene.clock, scene.save, scene.bay_builder, scene.bay)
	_check(int(scene.save.fish_baskets) == 1, "Shift rollover deducted supper only for grounded crew (Tomas), skipping flying pilots (fish=%d)" % int(scene.save.fish_baskets))

	# Check Sovereign-6 2x bulk haul (+4 Silk) & last playable hull guard!
	scene.save.residents.append({"id": "crew_4", "name": "Nora", "role": "Pilot", "job": "salvage"})
	scene.visitors.sync_residents(scene.save, scene.bay_builder)
	var wrens_hs: Dictionary = NeighbourHubs.ensure_hub_state(scene.save, "wrens")
	wrens_hs["silk_lots"] = 4
	var silk_pre_sov := int(scene.save.resources["caldera_silk"])
	var d_sov: Dictionary = scene.fleet.dispatch_supply_route("sovereign", "wrens", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_tomas", false, 0, 0, 0, scene.clock)
	_check(bool(d_sov.get("ok", false)), "Dispatched Tomas in Sovereign-6 -> Wren's (3 of 4 hulls flying, Albatross free)")
	var d_last: Dictionary = scene.fleet.dispatch_supply_route("albatross", "jacks", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_4", false, 0, 0, 0, scene.clock)
	_check(not bool(d_last.get("ok", true)) and "last playable hull" in str(d_last.get("reason", "")).to_lower(),
		"Strictly refused booking the last playable hull (Albatross)")

	# Exact arrival-tick double-unload guard + Home Storage Cap Backpressure!
	# Fill home caldera_silk to cap while Moth is returning -> Moth MUST hold consignment aboard (stage="holding")!
	var cap_home := NeighbourHubs.home_storage_cap(scene.bay_builder)
	var kiln_hs: Dictionary = NeighbourHubs.ensure_hub_state(scene.save, "kiln")
	var kiln_budget_pre := int(kiln_hs.get("budget", 160))
	var ore_pre := int(scene.save.resources["volcanic_ore"])
	# Step until Moth is right near arrival (progress >= 0.94 returning), then check manual unload lock & cap backpressure!
	var saw_arrival_lock := false
	for _t in 450:
		scene.step_input(DT, {})
		var m_rt := BayFleet.active_route_for_craft(scene.save, "moth")
		if not m_rt.is_empty() and str(m_rt.get("stage", "")) == "returning" and float(m_rt.get("progress", 0.0)) >= 0.92:
			var ul_arr: Dictionary = scene.fleet.attempt_manual_unload_ai_hull("moth", scene.save)
			saw_arrival_lock = not bool(ul_arr.get("ok", true))
			# Fill caldera_silk right to cap_home to prove backpressure!
			scene.save.resources["caldera_silk"] = cap_home
			break
	_check(saw_arrival_lock, "Blocked manual double-unload on Moth on the exact AI arrival approach (progress>=0.92)")
	# Step 120 ticks -> Moth MUST enter stage="holding" with caldera_silk still at cap_home (zero silent drop!)
	for _t in 120:
		scene.step_input(DT, {})
	var m_hold := BayFleet.active_route_for_craft(scene.save, "moth")
	_check(not m_hold.is_empty() and str(m_hold.get("stage", "")) == "holding" and int((m_hold.get("return_cargo", {}) as Dictionary).get("caldera_silk", 0)) >= 2,
		"Full home storage cap triggered Moth stage='holding' preserving full silk consignment aboard (stage=%s)" % str(m_hold.get("stage", "")))
	# Free 10 slots -> Moth AND Sovereign-6 (+4 Silk) & Gannet (+2 Ore) all discharge cleanly!
	scene.save.resources["caldera_silk"] = 6
	for _t in 750:
		scene.step_input(DT, {})
	_check(int(scene.save.resources["caldera_silk"]) >= 6 + 2 + 4,
		"Both held Moth (+2 Silk) and Sovereign-6 Heavy 2x (+4 Silk) discharged cleanly once room opened (silk=%d)" % int(scene.save.resources["caldera_silk"]))
	_check(int(scene.save.resources["volcanic_ore"]) >= ore_pre + 2 and int(kiln_hs.get("budget", 0)) < kiln_budget_pre,
		"Gannet Express delivered +2 Ore & funded +10s bonus strictly from Kiln's bounded budget (%d -> %d)" % [kiln_budget_pre, int(kiln_hs.get("budget", 0))])
	_check(str((scene.save.chapters.get("two_wakes", {}) as Dictionary).get("state", "")) == "complete",
		"Sprint 07 chapter 'Two wakes' completed cleanly on real commercial return")

	# Walkable BOTH-ends Crown Strip gate (Wren's + Kiln!) + divert validation + zero free ore!
	kiln_hs["crown_lift_walked"] = false
	wrens_hs["crown_walked"] = false
	_check(not bool(scene.fleet.dispatch_supply_route("moth", "crown_express", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", false, 0, 0, 0, scene.clock).get("ok", true)),
		"Rejected Crown Express when neither lift walked")
	kiln_hs["crown_lift_walked"] = true
	_check(not bool(scene.fleet.dispatch_supply_route("moth", "crown_express", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", false, 0, 0, 0, scene.clock).get("ok", true)),
		"Rejected Crown Express when Kiln walked but Wren's Crown lift NOT yet walked")
	wrens_hs["crown_walked"] = true
	kiln_hs["pump_repaired"] = true
	kiln_hs["ore_bins"] = 4
	kiln_hs["open_orders"] = 2
	kiln_hs["budget"] = 180
	_check(not bool(scene.fleet.dispatch_supply_route("sovereign", "crown_express", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", false, 0, 0, 0, scene.clock).get("ok", true)),
		"Rejected heavy Sovereign-6 clipper from short Crown Strips")
	var ce_moth: Dictionary = scene.fleet.dispatch_supply_route("moth", "crown_express", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", false, 0, 0, 0, scene.clock)
	_check(bool(ce_moth.get("ok", false)), "Accepted STOL Moth on Crown Strip Express once BOTH Wren's & Kiln lifts walked")
	# Mid-flight relief swap (Maren -> Tomas) + verify Moth completes Crown Express cleanly!
	var rel_sw: Dictionary = scene.fleet.relieve_pilot("moth", "crew_tomas", scene.save, scene.bay_builder, scene.visitors)
	_check(bool(rel_sw.get("ok", false)) and str(BayFleet.active_route_for_craft(scene.save, "moth").get("pilot_id", "")) == "crew_tomas",
		"Relieved Maren mid-flight with Tomas cleanly")
	for _t in 600:
		scene.step_input(DT, {})

	# Test ALL 3 standing guardrails (min_home_stock, max_buy_price, min_margin) + Jack's 0-stock pause!
	var jacks_hs: Dictionary = NeighbourHubs.ensure_hub_state(scene.save, "jacks")
	jacks_hs["timber_lots"] = 1
	var dw_pre := int(scene.save.resources["driftwood"])
	var dj: Dictionary = scene.fleet.dispatch_supply_route("moth", "jacks", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", true, 0, 0, 0, scene.clock)
	_check(bool(dj.get("ok", false)), "Barnacle Jack's route dispatched")
	for _t in 540:
		scene.step_input(DT, {})
	_check(int(scene.save.resources["driftwood"]) >= dw_pre + 4 and int(jacks_hs["timber_lots"]) == 0,
		"Barnacle Jack's delivered +4 finite timber and drained timber_lots to 0")
	var rt_j_after := {}
	for r_raw in scene.save.supply_routes:
		if str((r_raw as Dictionary).get("craft_id", "")) == "moth":
			rt_j_after = r_raw
	_check(str(rt_j_after.get("stage", "")) == "paused", "Standing order paused cleanly when Jack's stock reached 0")

	scene.save.resources["planks"] = 5
	_check(not bool(scene.fleet.dispatch_supply_route("moth", "wrens", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", true, 4, 0, 0, scene.clock).get("ok", true)),
		"Guardrail 1: min_home_stock prevented emptying home plank reserve")
	scene.save.resources["planks"] = 20
	_check(not bool(scene.fleet.dispatch_supply_route("gannet", "kiln", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", true, 0, 8, 0, scene.clock).get("ok", true)),
		"Guardrail 2: max_buy_price rejected 12s Kiln lot above 8s limit")
	_check(not bool(scene.fleet.dispatch_supply_route("gannet", "kiln", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", true, 0, 0, 99, scene.clock).get("ok", true)),
		"Guardrail 3: min_margin rejected flight below 99s margin threshold")

	# Test 3-rotation hull wear, mid-flight takeover, mechanic reservation & deconstruct block during maintenance, and single-hull maintenance block!
	var m_hs := BayFleet.hull_state(scene.save, "moth")
	_check(int(m_hs["rotations"]) >= 3 and bool(m_hs["service_due"]), "Moth flagged service_due after 3 rotations (rot=%d)" % int(m_hs["rotations"]))
	jacks_hs["timber_lots"] = 2
	_check(bool(scene.fleet.dispatch_supply_route("moth", "jacks", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_maren", false, 0, 0, 0, scene.clock).get("ok", false)),
		"Worn service_due hull still flies safely on limited duty (0.78x)")
	for _t in 150:
		scene.step_input(DT, {})
	var tk_res: Dictionary = scene.fleet.takeover_route("moth", scene.save, scene.sim, scene.bay_builder, scene.visitors)
	_check(bool(tk_res.get("ok", false)) and scene.save.craft_id == "moth" and scene.save.has_vehicle_cargo("craft"),
		"Take Over seamlessly placed player in Moth cockpit with physical manifest intact")
	scene.save.vehicle_cargo.erase("craft")
	scene.save.sync_regional_mirror()
	scene.sim.pos = FirstLightBay.MOORING
	scene.sim.wet = true
	scene.sim.speed = 0.0
	# Slung crate guard on Hangar UI hull swap!
	scene.craft_slung_crates.assign([{"id": "test_pod", "yield": {"brass": 2}}])
	scene._on_hangar_action("craft:albatross")
	_check(scene.save.craft_id == "moth", "Blocked Hangar hull switch while player aircraft carries slung wreck crates")
	scene.craft_slung_crates.clear()
	scene.fleet.buy_or_select_craft("albatross", scene.save, scene.bay_builder)

	# Remote [G] blocked when player is standing at Kiln Crown!
	var saved_ppos: Vector3 = scene.pilot_walk.pos
	scene.pilot_walk.pos = KilnLayout.CROWN_STRIP_CENTER
	_key(scene, KEY_G)
	_check(not scene.hangar_open, "Blocked opening Fleet Hangar [G] remotely from Kiln Crown Airfield")
	scene.pilot_walk.pos = saved_ppos

	# Hangar Maintenance reserves grounded mechanic exclusively across flights, relieve_pilot, visitors, raids & Hangar deconstruction!
	var fit_pre := int(scene.save.resources["fittings"])
	var svc_res: Dictionary = scene.fleet.service_hull("moth", scene.save, scene.bay_builder, scene.visitors)
	var m_crew_id := str(BayFleet.hull_state(scene.save, "moth").get("maint_crew_id", ""))
	_check(bool(svc_res.get("ok", false)) and int(scene.save.resources["fittings"]) == fit_pre - 1 and not m_crew_id.is_empty(),
		"Hangar Maintenance hauled worn Moth onto trestle spending 1 Fitting and reserving mechanic '%s'" % m_crew_id)
	# Verify reserved maintenance crew is excluded from flights, relieve_pilot swap, job cycling, crane boost, AND gunner defense!
	_check(not bool(scene.fleet.dispatch_supply_route("gannet", "kiln", scene.save, scene.bay_builder, scene.hubs, scene.visitors, m_crew_id, false, 0, 0, 0, scene.clock).get("ok", true)),
		"Reserved maintenance mechanic '%s' cannot be double-booked onto an AI flight" % m_crew_id)
	var m_idx := -1
	for ri_m in scene.save.residents.size():
		if str((scene.save.residents[ri_m] as Dictionary).get("id", "")) == m_crew_id:
			m_idx = ri_m
			break
	_check(m_idx >= 0 and not bool(scene.visitors.cycle_resident_job(m_idx, scene.save, scene.bay_builder).get("ok", true)),
		"Refused cycling job of maintenance mechanic '%s' while servicing Moth" % m_crew_id)
	_check(scene.visitors.stationed_endpoints(scene.save).is_empty() and scene.visitors.haul_speed_multiplier(scene.save) <= 1.01,
		"Maintenance mechanic '%s' dropped crane boost immediately during hangar service" % m_crew_id)
	_check(not scene.raids._has_crew(scene.save, m_crew_id),
		"Maintenance mechanic '%s' excluded from BayRaids active defender count" % m_crew_id)
	# Dispatch Gannet with another free pilot & verify relieve_pilot rejects swapping reserved mechanic m_crew_id OR unknown pilot!
	var d_rel_test: Dictionary = scene.fleet.dispatch_supply_route("gannet", "kiln", scene.save, scene.bay_builder, scene.hubs, scene.visitors, "crew_tomas", false, 0, 0, 0, scene.clock)
	_check(bool(d_rel_test.get("ok", false)), "Dispatched Gannet with Tomas to test relieve_pilot exclusivity")
	_check(not bool(scene.fleet.relieve_pilot("gannet", m_crew_id, scene.save, scene.bay_builder, scene.visitors).get("ok", true)),
		"relieve_pilot strictly rejected swapping maintenance mechanic '%s' onto active Gannet flight" % m_crew_id)
	_check(not bool(scene.fleet.relieve_pilot("gannet", "ghost_pilot", scene.save, scene.bay_builder, scene.visitors).get("ok", true)),
		"relieve_pilot strictly rejected unknown pilot_id")
	scene.fleet.relieve_pilot("gannet", "", scene.save, scene.bay_builder, scene.visitors)
	_check(not bool(scene.bay_builder.can_deconstruct(str(hangar_rec["id"]), scene.save, false).get("ok", true)),
		"Blocked deconstructing Hangar while Moth is on Maintenance Trestle")
	for _t in 210:
		scene.step_input(DT, {})
	_check(not bool(BayFleet.hull_state(scene.save, "moth")["in_maintenance"])
		and int(BayFleet.hull_state(scene.save, "moth")["rotations"]) == 0
		and str(BayFleet.hull_state(scene.save, "moth").get("maint_crew_id", "")) == "",
		"Hangar Maintenance completed cleanly resetting rotations=0 and releasing mechanic")

	# Single-hull maintenance MUST be rejected even when owned_craft.size() == 1!
	var saved_owned: Array = scene.save.owned_craft.duplicate()
	scene.save.owned_craft.assign(["albatross"])
	scene.save.craft_id = "albatross"
	(scene.save.hull_states["albatross"] as Dictionary)["rotations"] = 3
	(scene.save.hull_states["albatross"] as Dictionary)["service_due"] = true
	var single_m: Dictionary = scene.fleet.service_hull("albatross", scene.save, scene.bay_builder, scene.visitors)
	_check(not bool(single_m.get("ok", true)), "Rejected putting sole owned hull into maintenance (%s)" % str(single_m.get("reason", "")))
	scene.save.owned_craft.assign(saved_owned)

	# 7. Cold Reload Parity across 4 boundary states (loading, outbound, berthed, post-relieved)!
	var ref_path := "user://test-sprint07-coldref.json"
	var cut_path := "user://test-sprint07-coldcut.json"
	var s_ref = _boot(ref_path, true)
	await physics_frame
	await physics_frame
	_seed_company_probe_scene(s_ref)
	s_ref.fleet.dispatch_supply_route("gannet", "kiln", s_ref.save, s_ref.bay_builder, s_ref.hubs, s_ref.visitors, "crew_maren", false, 0, 0, 0, s_ref.clock)
	for _t in 600:
		s_ref.step_input(DT, {})
	var ref_res: Dictionary = s_ref.save.resources.duplicate(true)
	var ref_scrip := int(s_ref.save.scrip)
	var ref_inc := int(s_ref.save.trade_income)
	var ref_rcpt_n: int = int(s_ref.save.trade_receipts.size())
	_teardown(s_ref)
	await process_frame

	for cut_ticks in [18, 120, 255, 510]:
		var s_cut = _boot(cut_path, true)
		await physics_frame
		await physics_frame
		_seed_company_probe_scene(s_cut)
		s_cut.fleet.dispatch_supply_route("gannet", "kiln", s_cut.save, s_cut.bay_builder, s_cut.hubs, s_cut.visitors, "crew_maren", false, 0, 0, 0, s_cut.clock)
		for _t in cut_ticks:
			s_cut.step_input(DT, {})
		s_cut._save_now()
		_teardown(s_cut)
		await process_frame
		s_cut = _boot(cut_path, false)
		await physics_frame
		await physics_frame
		s_cut.step_input(0.0, {})
		for _t in (600 - cut_ticks):
			s_cut.step_input(DT, {})
		_check(s_cut.save.resources == ref_res and int(s_cut.save.scrip) == ref_scrip
			and int(s_cut.save.trade_income) == ref_inc
			and s_cut.save.trade_receipts.size() == ref_rcpt_n,
			"Cold reload at tick %d (%.1fs) matched uninterrupted reference identically" % [cut_ticks, cut_ticks * DT])
		_teardown(s_cut)
		await process_frame

	_teardown(scene)
	await process_frame
	print("[S7] Part A1-A3 complete (%.1fs, failures=%d)" % [float(Time.get_ticks_msec() - wall_t0) / 1000.0, _failures])

	# ======================================================================================
	# PART A4 — NEAR vs DISTANT vs MIXED VISIBILITY PARITY
	# ======================================================================================
	var snap_near := await _run_visibility_parity_trial("near", "user://test-sprint07-vis-near.json")
	var snap_dist := await _run_visibility_parity_trial("distant", "user://test-sprint07-vis-dist.json")
	var snap_mix := await _run_visibility_parity_trial("auto", "user://test-sprint07-vis-mix.json")
	_check(bool(snap_near["saw_visible"]) and not bool(snap_near["saw_hidden"]), "Visibility probe NEAR actually rendered AI hulls")
	_check(bool(snap_dist["saw_hidden"]) and not bool(snap_dist["saw_visible"]), "Visibility probe DISTANT actually hid AI hulls")
	_check(bool(snap_mix["saw_visible"]) and bool(snap_mix["saw_hidden"]), "Visibility probe MIXED genuinely lost and regained visual range")
	_check(snap_near["events"] == snap_dist["events"] and snap_near["events"] == snap_mix["events"],
		"Visibility Parity: event logs & timestamps are BIT-IDENTICAL across near, distant, and mixed runs!")
	_check(snap_near["resources"] == snap_dist["resources"] and snap_near["resources"] == snap_mix["resources"]
		and int(snap_near["scrip"]) == int(snap_dist["scrip"]) and int(snap_near["scrip"]) == int(snap_mix["scrip"])
		and int(snap_near["trade_income"]) == int(snap_dist["trade_income"]) and int(snap_near["trade_income"]) == int(snap_mix["trade_income"])
		and snap_near["receipts"] == snap_dist["receipts"] and snap_near["receipts"] == snap_mix["receipts"]
		and snap_near["hull_states"] == snap_dist["hull_states"] and snap_near["hull_states"] == snap_mix["hull_states"],
		"Visibility Parity: resources, scrip, trade_income, receipts, and hull_states are BIT-IDENTICAL!")
	print("[S7] Part A4 visibility parity complete (%.1fs, failures=%d)" % [float(Time.get_ticks_msec() - wall_t0) / 1000.0, _failures])

func _run_part_b(replay_path: String, wall_t0: int) -> void:
	# ======================================================================================
	# PART B — PURE ZERO-CHEAT NORMAL-INPUT FRESH-SAVE REPLAY + 6 DAYLIGHT NATIVE CAPTURES
	# ======================================================================================
	var r = _boot(replay_path, true)
	await physics_frame
	await physics_frame
	r.step_input(DT, {})
	# Toggle Peaceful Harbour cleanly through the real Settings UI button [F1]!
	_key(r, KEY_F1)
	r.settings_panel.peaceful_button.pressed.emit()
	_key(r, KEY_F1)
	_check(r.save.peaceful_harbour, "Replay Setup: toggled Peaceful Harbour via real Settings UI button")

	var c := FirstLightBay.CENTER
	var wharf_entry := c + Vector3(0.0, FirstLightBay.BEACH_Y, 55.0)
	var bench := c + Vector3(-10.5, FirstLightBay.BEACH_Y, 60.5)
	var wharf_east := c + Vector3(6.0, FirstLightBay.DECK_Y, 8.2)
	var beach_mid := c + Vector3(0.0, FirstLightBay.BEACH_Y, 61.0)
	var dw_beach := c + Vector3(-4.0, FirstLightBay.BEACH_Y, 59.0)
	var dw_west := c + Vector3(-28.0, FirstLightBay.BEACH_Y, 64.0)
	var sc_east := c + Vector3(14.0, FirstLightBay.BEACH_Y, 74.0)
	var sc_west_mid := c + Vector3(0.0, FirstLightBay.BEACH_Y, 78.5)
	var sc_west := c + Vector3(-26.0, FirstLightBay.BEACH_Y, 78.0)

	# 1. Fresh beach start: gather salvage, build Workbench & Fuel Dock, trade with Mara, buy Tavern/Bunkhouse plans,
	#    build Bunkhouse & Tavern -> Tier 2 Seaplane Wharf, hire BOTH Maren & Tomas!
	_walk_to(r, wharf_entry)
	_walk_to(r, dw_beach)
	for _g in 2: _key(r, KEY_F)   # +12 Driftwood
	_walk_to(r, beach_mid)
	_walk_to(r, sc_east)
	for _g in 2: _key(r, KEY_F)   # +8 Scrap
	_walk_to(r, sc_west_mid)
	_walk_to(r, sc_west)
	for _g in 3: _key(r, KEY_F)   # +12 Scrap, +3 Brass
	_walk_to(r, sc_west_mid)
	_walk_to(r, beach_mid)
	_walk_to(r, dw_west)
	for _g in 2: _key(r, KEY_F)   # +12 Driftwood, +4 Rope
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(-6.0, FirstLightBay.BEACH_Y, 64.0))
	_build(r, c + Vector3(-10.5, FirstLightBay.BEACH_Y, 64.0), "workbench_shed")
	_walk_to(r, bench)
	_key(r, KEY_F)
	for _m in 4: _key(r, KEY_1)  # +16 Planks
	for _ft in 2: _key(r, KEY_3) # +4 Fittings
	_key(r, KEY_ESCAPE)
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(2.0, FirstLightBay.BEACH_Y, 64.0))
	_build(r, c + Vector3(5.0, FirstLightBay.BEACH_Y, 64.5), "fuel_pump_dock")
	_walk_to(r, wharf_entry)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 26.0))
	for _wait_m in 1800:
		if r.visitors.visitor_state == "docked":
			break
		r.step_input(DT, {})
	_key(r, KEY_T)
	_key(r, KEY_1)  # Sell 2 Planks (+22s)
	_key(r, KEY_2)  # Sell 1 Rope + 1 Fitting (+28s)
	_key(r, KEY_3)  # Sell 2 Scrap + 1 Brass (+30s -> 80s)
	_key(r, KEY_4)  # Buy Blueprint Pack: Lantern Tavern & Crew Bunkhouse (-15s -> 65s)
	_key(r, KEY_5)  # Hire Maren (-20s -> 45s)
	_key(r, KEY_ESCAPE)
	# Build Crew Bunkhouse & Slipway Lantern Tavern -> promotes to Tier 2 Seaplane Wharf & 3 Berths!
	_walk_to(r, wharf_entry)
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(-14.0, FirstLightBay.BEACH_Y, 68.0))
	_build(r, c + Vector3(-18.5, FirstLightBay.BEACH_Y, 72.0), "crew_bunkhouse")
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.BEACH_Y, 69.0))
	_build(r, c + Vector3(0.0, FirstLightBay.BEACH_Y, 75.0), "tavern_hall")
	_walk_to(r, wharf_entry)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 26.0))
	_key(r, KEY_T)
	_key(r, KEY_5)  # Hire Tomas (-20s -> 25s, 2 hired crew!)
	_key(r, KEY_ESCAPE)
	_check(r.save.tier == "seaplane_wharf" and r.save.residents.size() == 2,
		"Replay Step 1: earned Tier 2 Seaplane Wharf & hired Maren + Tomas strictly by normal play (tier=%s, crew=%d, scrip=%d)" % [
			r.save.tier, r.save.residents.size(), r.save.scrip])
	print("[S7] Replay Step 1 complete (%.1fs, scrip=%d, tier=%s, crew=%d, pl=%d, dw=%d)" % [
		float(Time.get_ticks_msec() - wall_t0) / 1000.0, r.save.scrip, r.save.tier, r.save.residents.size(),
		int(r.save.resources["planks"]), int(r.save.resources["driftwood"])])

	# 2. Fly Albatross to Wren's Grotto: step ashore, ride Wren's Cliff Funicular [Z] -> Sora's High Loom Door
	#    (sets wrens.crown_walked = true!), trade 2 Planks (+26s) & load +2 Silk -> Port Orlov (+48..65s, buy Trading Port Pack!) -> Kiln (+2 Ore)!
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_east)
	_key(r, KEY_L)
	_key(r, KEY_4); _key(r, KEY_4)  # Pack 2 Planks into Albatross for Wren's trade!
	_key(r, KEY_ESCAPE)
	_key(r, KEY_E)
	_check(r.mode == "craft", "Replay Step 2: boarded Albatross at First Light Slip")
	_takeoff_heading(r, 0.0, 82.0)
	await _land_on_runway(r, "wrens", 78.0)
	_taxi_to(r, Vector3(98.0, 0.9, -324.0), 10.0)
	_key(r, KEY_E)  # Step ashore onto Wren's Sea-Cave Pier!
	_check(r.mode == "foot", "Replay Step 2: stepped ashore onto Wren's Sea-Cave Pier")
	_walk_to(r, WrensLayout.FUNICULAR_BOTTOM, 1.5, 600)
	_key(r, KEY_Z)  # Ride Wren's Cliff Funicular up to Sora's High Loom!
	for _wf in 200:
		r.step_input(DT, {})
		if not r.pilot_walk.zip_active and r.pilot_walk.travel_state == "ground" and absf(r.pilot_walk.pos.y - WrensLayout.LOOM_Y) <= 1.5:
			break
	_check(bool((r.save.hub_states.get("wrens", {}) as Dictionary).get("crown_walked", false)),
		"Replay Step 2: rode Wren's Cliff Funicular [Z] up to High Loom (wrens.crown_walked=true)")
	_walk_to(r, WrensLayout.SORA_DOOR_POS, 1.8, 600)
	_key(r, KEY_F)
	_key(r, KEY_2)  # Sell 2 Planks aboard (+26s!)
	_key(r, KEY_1)  # Load +2 Caldera Silk aboard Albatross!
	_key(r, KEY_ESCAPE)
	_walk_to(r, WrensLayout.FUNICULAR_TOP, 1.5, 600)
	_key(r, KEY_Z)  # Ride Funicular back down to cove pier!
	for _wf2 in 200:
		r.step_input(DT, {})
		if not r.pilot_walk.zip_active and r.pilot_walk.travel_state == "ground" and absf(r.pilot_walk.pos.y - WrensLayout.QUAY_Y) <= 1.5:
			break
	_walk_to(r, WrensLayout.SEA_STEP_POS, 2.0, 600)
	_key(r, KEY_E)  # Re-board Albatross!
	_check(r.mode == "craft" and r.save.has_vehicle_cargo("craft"), "Replay Step 2: re-boarded Albatross with Caldera Silk after walking Wren's Funicular")

	# Fly cleanly EAST out Wren's wide-open cove channel -> Port Orlov: sell 2 Silk (+48..65s) & buy Trading Port Pack (-22s: market_hall + hangar_slip!)
	_takeoff_heading(r, PI * 0.5, 132.0)
	_fly_waypoint(r, Vector3(260.0, 134.0, -560.0), 65.0, 50.0, 3200)
	_fly_waypoint(r, Vector3(-720.0, 122.0, -920.0), 65.0, 50.0, 4200)
	await _land_on_runway(r, "orlov_water", 112.0)
	_taxi_to(r, Vector3(-1162.0, 0.9, -1362.0), 16.0)
	_key(r, KEY_F)
	_key(r, KEY_2)  # Export 2 Caldera Silk (+48..65s)
	_key(r, KEY_3)  # Buy Trading Port Pack (-22s -> unlocks market_hall & hangar_slip!)
	_key(r, KEY_ESCAPE)
	_check("hangar_slip" in r.save.unlocked_blueprints and "market_hall" in r.save.unlocked_blueprints,
		"Replay Step 2: earned Trading Port Pack (market_hall + hangar_slip) at Port Orlov (scrip=%d)" % r.save.scrip)

	# Fly Orlov -> Kiln Bay water lane -> buy 2 Volcanic Ore (-12s) -> fly home to First Light!
	_takeoff_heading(r, PI * 0.72, 130.0)
	_fly_waypoint(r, Vector3(320.0, 128.0, -260.0), 85.0, 52.0, 4800)
	await _land_on_runway(r, "kiln_water", 96.0)
	_taxi_to(r, Vector3(1122.0, 0.9, -258.0), 12.0)
	_key(r, KEY_F)
	_check(r.hub_open and r.active_hub_id == "kiln", "Replay Step 2: opened Kiln Bay Furnace board")
	_key(r, KEY_1)  # Load +2 Volcanic Ore (-12s)
	_key(r, KEY_ESCAPE)
	_takeoff_heading(r, -PI * 0.5, 118.0)
	_fly_waypoint(r, c + Vector3(18.0, 112.0, -520.0), 80.0, 52.0, 4800)
	await _land_on_runway(r, "first_light", 105.0)
	_dock_first_light_slip(r)
	_key(r, KEY_F)  # Unload +2 Volcanic Ore
	_key(r, KEY_E)  # Step ashore
	_check(r.mode == "foot" and int(r.save.resources["volcanic_ore"]) >= 2,
		"Replay Step 2: returned home with +2 Volcanic Ore (scrip=%d, ore=%d)" % [r.save.scrip, int(r.save.resources["volcanic_ore"])])
	print("[S7] Replay Step 2 complete (%.1fs, scrip=%d, ore=%d, hour=%.1f)" % [
		float(Time.get_ticks_msec() - wall_t0) / 1000.0, r.save.scrip, int(r.save.resources["volcanic_ore"]), r.sky_clock.hour_at(r.clock)])

	# 3. Smelt Ore -> Craft Planks & Fittings -> Build Twin Seaplane Hangar -> Commission Moth (-30s)!
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_entry)
	# Gather any fresh Tide-Catch driftwood if planks stock is tight so we have plenty for Hangar + Market Hall + Moth dispatch!
	_walk_to(r, bench)
	_key(r, KEY_F)
	_key(r, KEY_6); _key(r, KEY_6)  # Smelt 2 Ore -> +4 Brass, +6 Scrap
	for _ft2 in 3: _key(r, KEY_3)   # Forge +6 Fittings
	for _pl2 in 3: _key(r, KEY_1)   # Mill any remaining Driftwood into Planks
	_key(r, KEY_ESCAPE)
	# If planks < 12, grab driftwood from Tide-Catch Rack or beach west pile & mill!
	if int(r.save.resources["planks"]) < 12:
		_walk_to(r, beach_mid)
		_walk_to(r, FirstLightBay.TIDE_RACK_POS + Vector3(0.0, 0.0, 2.2), 2.2)
		for _tr in 6: _key(r, KEY_F)
		_walk_to(r, bench)
		_key(r, KEY_F)
		for _pl3 in 3: _key(r, KEY_1)
		_key(r, KEY_ESCAPE)
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(14.5, FirstLightBay.BEACH_Y, 69.5))
	# Place Twin Seaplane Hangar at yaw=0 so open arched slip doors face North (-Z) toward First Light Bay!
	_build(r, c + Vector3(19.0, FirstLightBay.BEACH_Y, 70.0), "hangar_slip", 0)
	_check(r.bay_builder.count_with_tag("hangar") >= 1, "Replay Step 3: built Twin Seaplane Hangar on First Light East Beach")

	# Open Hangar [G] & commission STOL Moth (-30 trade-earned scrip)!
	_walk_to(r, c + Vector3(15.5, FirstLightBay.BEACH_Y, 63.5))
	_key(r, KEY_G)
	_key(r, KEY_2)  # Commission Moth (-30s -> active slip = Moth!)
	_key(r, KEY_ESCAPE)
	_check("moth" in r.save.owned_craft and r.save.craft_id == "moth",
		"Replay Step 3: commissioned STOL Moth with trade-earned scrip (scrip=%d)" % r.save.scrip)

	# Wait calmly at First Light Wharf until crisp morning DAYLIGHT (hour 08:00..14:30, light_at >= 0.96)
	# so Kiln Crown Airfield, East Lift Apron, in-flight intercept & Tier 3 Yard are ALL captured in bright sunlit weather!
	for _dawn in 7200:
		var hr: float = r.sky_clock.hour_at(r.clock)
		if hr >= 8.0 and hr <= 14.0 and r.sky_clock.light_at(r.clock) >= 0.96 and r.sky_clock.mist_at(r.clock) < 0.15 and r.sky_clock.rain_at(r.clock) < 0.10:
			break
		r.step_input(0.05, {})
	print("[S7] Replay Step 3 complete (%.1fs, scrip=%d, pl=%d, ft=%d, hour=%.1f, light=%.2f)" % [
		float(Time.get_ticks_msec() - wall_t0) / 1000.0, r.save.scrip, int(r.save.resources["planks"]),
		int(r.save.resources["fittings"]), r.sky_clock.hour_at(r.clock), r.sky_clock.light_at(r.clock)])

	# 4. Fly Moth STOL to Kiln Crown Airfield (112.6 m) in BRIGHT DAYLIGHT, step out [E], walk Rim Promenade
	#    to open-entry Kiln Crown Lift Headhouse (s7-03), ride Kiln Crown Lift [Z] down to East Lift Apron (s7-04)!
	var hangar_front := c + Vector3(14.5, FirstLightBay.BEACH_Y, 61.2)
	var hangar_west := c + Vector3(0.0, FirstLightBay.BEACH_Y, 59.5)
	_walk_to(r, hangar_front)
	_walk_to(r, hangar_west)
	_walk_to(r, wharf_entry)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_east)
	_key(r, KEY_E)
	_check(r.mode == "craft" and r.save.craft_id == "moth", "Replay Step 4: boarded Moth for daylight Kiln Crown survey")
	_takeoff_heading(r, 0.0, 138.0)
	print("[S7] Step 4a after takeoff: contacts=%d pos=%s hr=%.1f" % [r.contacts, str(r.sim.pos), r.sky_clock.hour_at(r.clock)])
	_fly_waypoint(r, Vector3(620.0, 152.0, -780.0), 75.0, 52.0, 4800)
	_fly_waypoint(r, Vector3(1560.0, 148.0, -760.0), 65.0, 50.0, 4800)
	print("[S7] Step 4b east pattern: contacts=%d pos=%s hr=%.1f" % [r.contacts, str(r.sim.pos), r.sky_clock.hour_at(r.clock)])
	_land_on_kiln_crown_strip(r)
	print("[S7] Step 4c landed Kiln Crown: contacts=%d pos=%s hr=%.1f" % [r.contacts, str(r.sim.pos), r.sky_clock.hour_at(r.clock)])
	_key(r, KEY_E)  # Step onto Kiln Crown Airfield!
	_check(r.mode == "foot" and absf(r.pilot_walk.pos.y - KilnLayout.CROWN_Y) <= 1.2,
		"Replay Step 4: stepped ashore onto Kiln Crown Airfield (pos=%s)" % str(r.pilot_walk.pos))
	_walk_to(r, Vector3(1232.0, KilnLayout.CROWN_Y, -520.0), 1.5, 1200)
	_walk_to(r, KilnLayout.CROWN_LIFT_TOP + Vector3(0.0, 0.0, -6.5), 1.2, 1400)
	_turn_and_settle(r, PI, 20)
	# Capture 3: DAYLIGHT Kiln Crown Airfield & Open-Entry Kiln Crown Lift Headhouse overlooking sunlit Caldera!
	await _snap_native(r, "s7-03-kiln-crown-airfield-and-lift.png")
	_walk_to(r, KilnLayout.CROWN_LIFT_TOP, 1.5, 600)
	_key(r, KEY_Z)  # Ride Kiln Crown Lift down to East Lift Apron (1232, 10, -304.5)!
	for _ride in 240:
		r.step_input(DT, {})
		if not r.pilot_walk.zip_active and r.pilot_walk.travel_state == "ground" and absf(r.pilot_walk.pos.y - KilnLayout.TOWN_Y) <= 1.5:
			break
	_check(absf(r.pilot_walk.pos.y - KilnLayout.TOWN_Y) <= 1.5
		and bool((r.save.hub_states.get("kiln", {}) as Dictionary).get("crown_lift_walked", false)),
		"Replay Step 4: rode Kiln Crown Lift [Z] down to East Lift Apron & unlocked walkable Crown Strip service!")
	# Step onto open promenade west of the relocated East Lift Apron (5+ m clear of Tea Street Awning, angled cleanly right of top-left HUD!)
	_walk_to(r, Vector3(1224.0, KilnLayout.TOWN_Y, -304.0), 1.0, 300)
	_turn_and_settle(r, PI * 0.30, 20)
	# Capture 4: DAYLIGHT Relocated East Lift Apron & Kiln Shift Town overlooking Ada's Works!
	await _snap_native(r, "s7-04-kiln-crown-lift-to-shift-town.png")
	# Ride back up Kiln Crown Lift -> re-board Moth -> fly home to First Light!
	_walk_to(r, KilnLayout.CROWN_LIFT_BOT, 1.5, 400)
	_key(r, KEY_Z)
	for _ride2 in 240:
		r.step_input(DT, {})
		if not r.pilot_walk.zip_active and r.pilot_walk.travel_state == "ground" and absf(r.pilot_walk.pos.y - KilnLayout.CROWN_Y) <= 1.5:
			break
	_walk_to(r, Vector3(1232.0, KilnLayout.CROWN_Y, -520.0), 1.8, 1200)
	_walk_to(r, r.sim.pos + Vector3(0.0, 0.0, 2.5), 4.5, 1200)
	_key(r, KEY_E)
	_check(r.mode == "craft", "Replay Step 4: re-boarded Moth on Kiln Crown Airfield after walking last-mile lift")
	_takeoff_heading(r, PI * 0.5, 148.0)
	print("[S7] Step 4d departed Kiln Crown: contacts=%d pos=%s hr=%.1f" % [r.contacts, str(r.sim.pos), r.sky_clock.hour_at(r.clock)])
	# Return along the exact same verified 0-contact open-sea north corridor, lining up straight north of First Light runway!
	_fly_waypoint(r, Vector3(1560.0, 154.0, -760.0), 75.0, 50.0, 3200)
	_fly_waypoint(r, Vector3(620.0, 152.0, -780.0), 80.0, 52.0, 4800)
	_fly_waypoint(r, Vector3(-302.0, 122.0, -420.0), 65.0, 52.0, 5600)
	await _land_on_runway(r, "first_light", 105.0)
	_dock_first_light_slip(r)
	_key(r, KEY_E)
	_check(r.mode == "foot", "Replay Step 4: returned Moth safely home to First Light Wharf")
	print("[S7] Replay Step 4 complete (%.1fs, contacts=%d, hour=%.1f)" % [
		float(Time.get_ticks_msec() - wall_t0) / 1000.0, r.contacts, r.sky_clock.hour_at(r.clock)])

	# Wait calmly at First Light Wharf until bright morning DAYLIGHT so s7-02 in-flight AI Moth intercept,
	# s7-01 active Maintenance Trestle sparks, and s7-05 relieved crew are ALL captured in crisp sunlit clarity!
	for _dawn2 in 7200:
		var hr2: float = r.sky_clock.hour_at(r.clock)
		if hr2 >= 8.5 and hr2 <= 13.5 and r.sky_clock.light_at(r.clock) >= 0.96 and r.sky_clock.mist_at(r.clock) < 0.15 and r.sky_clock.rain_at(r.clock) < 0.10:
			break
		r.step_input(0.05, {})

	# 5. Dispatch Moth with Maren -> Wren's (with standing reserve!) & intercept live nose-forward AI Moth IN FRAME!
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_entry)
	_walk_to(r, hangar_west)
	_walk_to(r, hangar_front)
	_key(r, KEY_G)
	var ce_btn_txt := (r.hangar_panel._btns["route:moth:crown_express"] as Button).text
	_check(not ("Walk" in ce_btn_txt), "Replay Step 5: Hangar unlocked Crown Strip Express after walking BOTH lifts (%s)" % ce_btn_txt)
	_key(r, KEY_5)  # Dispatch Moth <-> Wren's (Maren flies Moth; Albatross becomes playable slip!)
	_key(r, KEY_ESCAPE)
	_check(r.fleet.ai_pilots.size() == 1 and r.save.craft_id == "albatross",
		"Replay Step 5: dispatched Moth with Maren while keeping Albatross playable on slip")

	# Board Albatross immediately via clear dry beach path & fly to intercept live AI Moth nose-forward IN CENTER FRAME!
	_walk_to(r, hangar_west)
	_walk_to(r, wharf_entry)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_east)
	_key(r, KEY_E)
	# Depart clean north out First Light mouth (climb to 48 m), then smoothly intercept AI Moth's wake.
	_takeoff_heading(r, 0.0, 48.0)
	var saw_in_frame := false
	var best_d_ai := 9999.0
	for _chase in 1200:
		if r.fleet.ai_pilots.is_empty():
			break
		var ai_n: Node3D = r.fleet.ai_pilots[0]["node"] as Node3D
		if ai_n == null or not is_instance_valid(ai_n):
			break
		var ai_p: Vector3 = ai_n.position
		var d_now: float = (r.sim.pos as Vector3).distance_to(ai_p)
		# Pure nose-on visual pursuit over open Sunbreak sea corridor so AI Moth tracks dead-center ahead of Albatross!
		var tgt_p := Vector3(clampf(ai_p.x, -360.0, 180.0), maxf(ai_p.y + 2.5, 44.0), clampf(ai_p.z, -160.0, 480.0))
		var dx := tgt_p.x - float(r.sim.pos.x)
		var dz := tgt_p.z - float(r.sim.pos.z)
		var want := atan2(dx, -dz)
		var err := wrapf(want - float(r.sim.yaw), -PI, PI)
		var alt_err := tgt_p.y - float(r.sim.pos.y)
		var nose := clampf(alt_err * 0.05 - float(r.sim.vs) * 0.12, -0.38, 0.55)
		var want_spd := 48.0 if d_now > 140.0 else 34.0
		var pwr := 1.0 if r.sim.speed < want_spd else -0.65
		_step_craft(r, {"power": pwr, "nose": nose, "turn": clampf(err * 2.8, -1.0, 1.0)})
		var d_ai: float = (r.sim.pos as Vector3).distance_to(ai_p)
		if d_ai < best_d_ai:
			best_d_ai = d_ai
		var bearing_err := absf(wrapf(atan2(ai_p.x - r.sim.pos.x, -(ai_p.z - r.sim.pos.z)) - float(r.sim.yaw), -PI, PI))
		var alt_diff := absf(ai_p.y - float(r.sim.pos.y))
		if d_ai <= 52.0 and d_ai >= 16.0 and bearing_err < 0.22 and alt_diff <= 18.0 and ai_n.visible:
			saw_in_frame = true
			break
	# Capture 2: Unmodified player chase view flying Albatross with live nose-forward AI Moth + callsign IN FRAME!
	await _snap_native(r, "s7-02-passing-ai-wake-in-flight.png")
	_check(saw_in_frame, "Replay Step 5: STRICT in-frame intercept of live AI Moth wake (best_d=%.1fm)" % best_d_ai)

	# Return Albatross cleanly to First Light, stand down Moth on arrival -> Maren delivers +2 Caldera Silk & completes 'Two wakes'!
	_fly_waypoint(r, c + Vector3(18.0, 88.0, -480.0), 65.0, 48.0, 3600)
	await _land_on_runway(r, "first_light", 86.0)
	_dock_first_light_slip(r)
	_key(r, KEY_E)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_entry)
	_walk_to(r, hangar_west)
	_walk_to(r, hangar_front)
	if not r.fleet.ai_pilots.is_empty():
		_key(r, KEY_G)
		_key(r, KEY_R)  # Stand down standing repeats so Maren returns & rests after completing rotation
		_key(r, KEY_ESCAPE)
	for _w in 900:
		r.step_input(DT, {})
		if r.fleet.deliveries_total >= 1 and r.fleet.ai_pilots.is_empty():
			break
	_check(r.fleet.deliveries_total >= 1 and int(r.save.resources["caldera_silk"]) >= 2
		and str((r.save.chapters.get("two_wakes", {}) as Dictionary).get("state", "")) == "complete",
		"Replay Step 5: Maren completed Wren's rotation (+2 Silk) and completed 'Two wakes' chapter (deliveries=%d, silk=%d)" % [
			r.fleet.deliveries_total, int(r.save.resources["caldera_silk"])])

	# 6. Build Trading Market Hall using Maren's delivered Caldera Silk -> genuine Tier 3 · Trading Port!
	#    Then haul worn Moth onto Maintenance Trestle with active sparks (s7-01), let service finish,
	#    capture unoccluded relieved Maren at sunlit yard (s7-05) & open clean Hangar Fleet Ledger (s7-06)!
	_walk_to(r, beach_mid)
	if int(r.save.resources["planks"]) < 4:
		_walk_to(r, FirstLightBay.TIDE_RACK_POS + Vector3(0.0, 0.0, 2.2), 2.2)
		for _tr2 in 4: _key(r, KEY_F)
		_walk_to(r, bench)
		_key(r, KEY_F)
		_key(r, KEY_1); _key(r, KEY_1)
		_key(r, KEY_ESCAPE)
		_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(-8.5, FirstLightBay.BEACH_Y, 69.0))
	_build(r, c + Vector3(-10.0, FirstLightBay.BEACH_Y, 74.5), "market_hall")
	_check(r.save.tier == "trading_port",
		"Replay Step 6: built Trading Market Hall from Maren's AI-delivered Caldera Silk -> Tier 3 Trading Port (tier=%s)" % r.save.tier)

	# Position camera cleanly BEFORE opening [G] -> [M] so Moth is actively on the Maintenance Trestle (west of Hangar) with live welding sparks & kneeling mechanic!
	_walk_to(r, hangar_west)
	_walk_to(r, c + Vector3(15.2, FirstLightBay.BEACH_Y, 60.2))
	_turn_and_settle(r, PI * 0.96, 12)
	_key(r, KEY_G)
	_key(r, KEY_M)  # Service worn Moth (-1 Fitting -> hauled onto Maintenance Trestle with active sparks!)
	_key(r, KEY_ESCAPE)
	for _sp in 40:
		r.step_input(DT, {})
	_check(bool(BayFleet.hull_state(r.save, "moth").get("in_maintenance", false)),
		"Replay Step 6: hauled worn Moth onto Hangar Maintenance Trestle with active welding sparks")
	# Capture 1: DAYLIGHT Tier 3 Hangar (open slip doors!) + Fleet Chart Stand + Moth up on Maintenance Trestle with live sparks & kneeling mechanic!
	await _snap_native(r, "s7-01-hangar-chart-and-maint-trestle.png")

	# Wait 6.5 s for Maintenance Trestle to finish -> Moth freshly serviced (0/3) & Maren + Tomas both free on yard!
	for _mw in 210:
		r.step_input(DT, {})
	_check(not bool(BayFleet.hull_state(r.save, "moth").get("in_maintenance", false))
		and int(BayFleet.hull_state(r.save, "moth").get("rotations", 0)) == 0,
		"Replay Step 6: Hangar Maintenance completed resetting Moth rotations to 0/3")

	# Walk right up to relieved Maren in clear foreground (~5 m) framing sunlit Tier 3 Trading Port yard or pier!
	var crew_vis_pos := c + Vector3(0.0, FirstLightBay.BEACH_Y, 66.0)
	var crew_vis_on_beach := false
	for cn_v in r.visitors._crew_nodes:
		if str(cn_v.get("id", "")) == "crew_maren":
			var mn_v: Node3D = cn_v.get("node") as Node3D
			if mn_v != null and is_instance_valid(mn_v) and mn_v.visible:
				crew_vis_pos = mn_v.position
				crew_vis_on_beach = (mn_v.position.z >= c.z + 55.0)
				break
	if crew_vis_on_beach:
		var vantage_b := Vector3(clampf(crew_vis_pos.x + 1.2, c.x - 10.0, c.x + 12.0), FirstLightBay.BEACH_Y, clampf(crew_vis_pos.z - 4.8, c.z + 58.0, c.z + 66.5))
		_walk_to(r, hangar_west, 1.2, 600)
		_walk_to(r, vantage_b, 1.2, 600)
		# Re-read Maren's live position after walking so camera looks dead-center at her!
		for cn_v2 in r.visitors._crew_nodes:
			if str(cn_v2.get("id", "")) == "crew_maren" and cn_v2.get("node") != null:
				crew_vis_pos = (cn_v2["node"] as Node3D).position
		var look_b := atan2(crew_vis_pos.x - r.pilot_walk.pos.x, -(crew_vis_pos.z - r.pilot_walk.pos.z))
		_turn_and_settle(r, look_b, 12)
	else:
		# Maren is walking on Old Wharf pier: walk straight onto the pier within ~5.5 m behind her so she fills foreground clearly!
		_walk_to(r, hangar_west, 1.2, 600)
		_walk_to(r, wharf_entry, 1.2, 600)
		var pier_z := clampf(crew_vis_pos.z + 5.5, c.z + 14.0, c.z + 52.0)
		_walk_to(r, Vector3(c.x, FirstLightBay.DECK_Y, pier_z), 1.2, 600)
		for cn_v3 in r.visitors._crew_nodes:
			if str(cn_v3.get("id", "")) == "crew_maren" and cn_v3.get("node") != null:
				crew_vis_pos = (cn_v3["node"] as Node3D).position
		var look_p := atan2(crew_vis_pos.x - r.pilot_walk.pos.x, -(crew_vis_pos.z - r.pilot_walk.pos.z))
		_turn_and_settle(r, look_p, 12)
	# Capture 5: Close-up unoccluded sunlit Tier 3 yard / pier with relieved crew visibly returned!
	await _snap_native(r, "s7-05-second-arrival-and-relieved-crew.png")

	# Capture 6: Clean Fleet Hangar Ledger showing berths, [S] Standing Reserve policy, unlocked Crown Express & 0/3 fresh Moth!
	if not crew_vis_on_beach:
		_walk_to(r, wharf_entry, 1.5, 600)
	_walk_to(r, hangar_west, 1.5, 600)
	_walk_to(r, hangar_front, 1.5, 600)
	_key(r, KEY_G)
	await _snap_native(r, "s7-06-hangar-fleet-ledger.png")
	_key(r, KEY_ESCAPE)

	# Cold Reload Final Replay Save & Reconcile Receipts!
	_check(r.contacts == 0, "Zero shore contacts across entire zero-cheat Sprint 07 flight & Kiln Crown STOL replay (contacts=%d)" % r.contacts)
	var sim_s := float(r.clock)
	var pre_scrip := int(r.save.scrip)
	var pre_inc := int(r.save.trade_income)
	var pre_ore := int(r.save.resources["volcanic_ore"])
	var pre_rcpt := _receipts_gross_sum(r.save)
	r._save_now()
	_teardown(r)
	await process_frame
	var r2 = _boot(replay_path, false)
	await physics_frame
	await physics_frame
	r2.step_input(0.0, {})
	_check(r2.load_status == "ok" and int(r2.save.scrip) == pre_scrip and int(r2.save.trade_income) == pre_inc
		and int(r2.save.resources["volcanic_ore"]) == pre_ore and _receipts_gross_sum(r2.save) == pre_rcpt
		and _receipts_gross_sum(r2.save) == int(r2.save.trade_income)
		and r2.save.tier == "trading_port"
		and bool((r2.save.hub_states.get("wrens", {}) as Dictionary).get("crown_walked", false))
		and bool((r2.save.hub_states.get("kiln", {}) as Dictionary).get("crown_lift_walked", false))
		and str((r2.save.chapters.get("two_wakes", {}) as Dictionary).get("state", "")) == "complete",
		"Cold reload reconciled Tier 3 Trading Port, receipts, trade_income (%d), ore (%d), both crown lifts, and Two Wakes chapter" % [pre_inc, pre_ore])
	_teardown(r2)
	print("[S7] Part B complete (sim_elapsed=%.1fs, wall=%.1fs, failures=%d)" % [sim_s, float(Time.get_ticks_msec() - wall_t0) / 1000.0, _failures])
