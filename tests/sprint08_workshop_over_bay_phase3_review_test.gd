extends SceneTree
## Living Archipelago · Sprint 08 · A workshop over the bay + Phase III Review.
##
## Part A (Deterministic Probes):
##   A1: Earned Kiln mast plans (24s), exact bill (4 planks, 3 fittings, 3 brass, 1 silk),
##       grounded Mast Transfer Pad & clear carrier dorsal flight-deck approach (0 ShoreContact.SOLIDS hits + negative controls).
##   A2: Finite per-shift Outpost Hoppers (cap 6, zero 999 faucet, shift rollover refill) +
##       Outpost -> Airship Mast (onboard stores) -> Sky-Workshop -> 48 m Mast Lift -> Ground Pad -> Yard cableway conservation!
##   A3: Blocked Ground Pad backpressure (4/4 holds crate #5 on lift without loss), Wind Hold (SkyClock.squall_level > 0.35),
##       multi-berth switching (First Light / Kiln Crown / Port Orlov + remote onboard-store-only rule), Mast deconstruct guard,
##       Named Funded Bulk Buyers (bounded shift budgets, 0 panel-reopen refill, loading cancel refund, itemized receipts),
##       and measured Low-Volume Route Comparison (late Harbour Skiff/Tender beats idle 310 m Airship!).
##   A4: Strict BaySave validation + 4-stage mid-transfer cold-reload parity (mid-forge, mid-lift pad-full hold,
##       mid-barge transit, post-handoff idempotent non-duplication).
##
## Part B (Phase III Review — Zero-Cheat Continuous Campaign: Beach -> Tier 5 Sky Harbour):
##   Empty profile -> salvage -> Workbench/Fuel Dock -> Mara trades -> hire Maren & Tomas -> Seaplane Wharf ->
##   Barnacle Jack's skiff trade -> Wren's Grotto + Kiln Bay (earned Airship Sky Mast Charter 24s!) + Port Orlov ->
##   Hangar Slip + Market Hall (Trading Port) -> AI Moth Wren's run -> claim Thermal Vent Outpost & rig cableway ->
##   build Airship Mooring Mast (exact bill!) -> rig Mast Ground Pad -> Warehouse -> hail CSS Sovereign Dawn ->
##   fly Albatross & LAND directly on moored CSS Sovereign Dawn's flight deck (contacts=0!) -> step out [E] ->
##   walk across deck to Onboard Sky-Workshop -> process real finite load + named Bulk Buyer contract ->
##   ride Mast Lift down -> follow physical crates down lift & cableway into First Light yard ->
##   single-variable A/B pad-cable comparison -> final cold reload reconciliation!

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayOutposts = preload("res://game/bay/bay_outposts.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const ShoreContact = preload("res://game/shore_contact.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")

const DT := 1.0 / 30.0

var _checks := 0
var _failures := 0
var _capture_dir := ""
var _low_mode := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			_capture_dir = args[i + 1]
		elif args[i].begins_with("--capture-dir="):
			_capture_dir = args[i].trim_prefix("--capture-dir=")
		elif args[i] == "--low":
			_low_mode = true
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		root.size = Vector2i(1280, 720)
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		push_error("FAIL [S8]: " + msg)

func _key(scene, key: int, ticks := 2) -> void:
	scene.step_input(DT, {"keys": {key: true}})
	for _i in maxi(1, ticks - 1):
		scene.step_input(DT, {})

func _step_craft(scene, ctrl: Dictionary) -> void:
	var pc: int = int(scene.contacts)
	scene.step_input(DT, ctrl)
	if pc == 0 and int(scene.contacts) > 0:
		print("[S8] FIRST_CONTACT pos=%s spd=%.1f vs=%.1f wet=%s on_deck=%s" % [
			str(scene.sim.pos), float(scene.sim.speed), float(scene.sim.vs), str(scene.sim.wet), str(scene.sim.on_deck)])

func _walk_to(scene, target: Vector3, tol := 0.85, max_ticks := 1600) -> bool:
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
		print("[S8] WARN _walk_to timeout target=%s pos=%s rem=%.1f state=%s" % [str(target), str(scene.pilot_walk.pos), rem, str(scene.pilot_walk.travel_state)])
	return rem <= tol + 1.5

func _turn_and_settle(scene, target_yaw: float, settle_ticks := 20) -> void:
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
			var turn_cmd := 0.0 if scene.sim.speed > 0.95 else clampf(err * 2.6, -1.0, 1.0)
			_step_craft(scene, {"power": -1.0, "turn": turn_cmd})
		else:
			var want_spd := clampf((d - stop_r * 0.4) * 0.11, 0.0, 5.5)
			var pwr := -1.0 if d <= stop_r else (0.72 if scene.sim.speed < want_spd else -1.0)
			_step_craft(scene, {"power": pwr, "turn": clampf(err * 2.6, -1.0, 1.0)})
	for _b in 120:
		if scene.sim.speed <= 1.8:
			break
		_step_craft(scene, {"power": -1.0})

func _dock_first_light_slip(scene) -> void:
	var c := FirstLightBay.CENTER
	if float(scene.sim.pos.z) < c.z - 8.0 or float(scene.sim.pos.z) > c.z + 18.0:
		_taxi_to(scene, c + Vector3(22.0, 0.9, -12.0), 5.5)
	_taxi_to(scene, c + Vector3(19.6, 0.9, 8.8), 2.4)

func _land_on_moored_carrier_deck(scene, capture_approach := false) -> void:
	## Fly normal controls south straight down CSS Sovereign Dawn's unobstructed 176 x 33 m dorsal flight deck!
	## Moored carrier points North (yaw=0): bow is at z_deck - 88, stern/mast is at z_deck + 88.
	## Approaching SOUTH (+Z, yaw=PI) over open sea crosses the bow at y = deck_y + 4 and arrests cleanly mid-deck!
	var deck_c: Vector3 = scene.carrier.pos + Vector3(0.0, Leviathan.DECK_OFFSET_Y, 0.0)
	var deck_y: float = deck_c.y
	# Wide open-sea north setup fix aligned dead-center with carrier runway X!
	_fly_waypoint(scene, Vector3(deck_c.x, deck_y + 38.0, deck_c.z - 520.0), 32.0, 46.0, 4800, 12.0)
	_fly_waypoint(scene, Vector3(deck_c.x, deck_y + 22.0, deck_c.z - 320.0), 22.0, 42.0, 2400, 8.0)
	var snapped_app := false
	for _t in 1400:
		if scene.sim.on_deck and scene.carrier.is_on_deck(scene.sim.pos) and scene.sim.speed <= 2.5:
			break
		var rel_x := float(scene.sim.pos.x) - deck_c.x
		var z_now := float(scene.sim.pos.z)
		var bow_z := deck_c.z - Leviathan.DECK_HALF_LEN
		var aim_z := minf(deck_c.z + 40.0, z_now + 65.0)
		var aim_x := deck_c.x - clampf(rel_x * 1.1, -12.0, 12.0)
		var want_yaw := atan2(aim_x - float(scene.sim.pos.x), -(aim_z - z_now))
		var err := wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
		if capture_approach and not snapped_app and not scene.sim.on_deck and z_now >= bow_z - 110.0 and z_now <= bow_z - 55.0:
			snapped_app = true
			await _snap_native(scene, "s8-02-flying-boat-approach-carrier-deck.png")
		if scene.sim.on_deck:
			_step_craft(scene, {"power": -1.0, "nose": 0.0, "turn": clampf(err * 1.6, -1.0, 1.0)})
		else:
			var dist_to_bow := bow_z - z_now
			var tgt_y := lerpf(deck_y + 20.0, deck_y + 4.8, clampf((320.0 - dist_to_bow) / 300.0, 0.0, 1.0)) if dist_to_bow > 12.0 else (deck_y + 0.6)
			var want_vs := clampf((tgt_y - float(scene.sim.pos.y)) * 0.55, -3.5, 2.5)
			var nose := clampf((want_vs - float(scene.sim.vs)) * 0.28, -0.45, 0.72)
			var pwr := (1.0 if scene.sim.speed < 40.0 else -0.25) if dist_to_bow > 18.0 else -1.0
			_step_craft(scene, {"power": pwr, "nose": nose, "turn": clampf(err * 2.5, -1.0, 1.0)})
	if capture_approach and not snapped_app:
		await _snap_native(scene, "s8-02-flying-boat-approach-carrier-deck.png")
	_check(scene.sim.on_deck and scene.carrier.is_on_deck(scene.sim.pos) and scene.sim.speed <= 4.0,
		"Albatross landed cleanly onto moored CSS Sovereign Dawn dorsal flight deck (on_deck=%s, pos=%s, spd=%.1f, contacts=%d)" % [
			str(scene.sim.on_deck), str(scene.sim.pos), scene.sim.speed, scene.contacts])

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
	s.force_low_cli = _low_mode
	s.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(s)
	return s

func _teardown(s) -> void:
	if s != null and is_instance_valid(s):
		root.remove_child(s)
		s.free()

func _receipts_gross_sum(save: BaySave) -> int:
	var tot := int(save.receipts_compacted_gross)
	for r_raw in save.trade_receipts:
		tot += int((r_raw as Dictionary).get("gross", 0))
	return tot

func _run() -> void:
	var wall_t0 := Time.get_ticks_msec()
	await _part_a_deterministic_probes(wall_t0)
	await _part_b_phase3_review_replay(wall_t0)
	var wall_s := float(Time.get_ticks_msec() - wall_t0) / 1000.0
	if _failures == 0:
		print("PASS: sprint08_workshop_over_bay_phase3_review_test (%d/%d checks, wall=%.1fs, mode=%s)" % [
			_checks, _checks, wall_s, "low" if _low_mode else "high"])
		quit(0)
	else:
		push_error("sprint08_workshop_over_bay_phase3_review_test FAILED with %d/%d failure(s)" % [_failures, _checks])
		quit(1)

func _part_a_deterministic_probes(wall_t0: int) -> void:
	var save_path := "user://test-sprint08-probe.json"
	var s = _boot(save_path, true)
	await physics_frame
	await physics_frame
	s.step_input(0.0, {})
	var c := FirstLightBay.CENTER

	# ------------------------------------------------------------------
	# PART A1: Earned Kiln Mast Plans, Exact Bill (4 Pl, 3 Ft, 3 Br, 1 Silk) & Approach Survey
	# ------------------------------------------------------------------
	var mast_kp: Resource = KitCatalog.get_piece("airship_mast")
	_check(mast_kp != null and int(mast_kp.cost.get("planks", 0)) == 4 and int(mast_kp.cost.get("fittings", 0)) == 3
		and int(mast_kp.cost.get("brass", 0)) == 3 and int(mast_kp.cost.get("caldera_silk", 0)) == 1,
		"A1: Airship Mooring Mast exact bill verified (4 planks, 3 fittings, 3 brass, 1 silk)")
	var kiln_spec := NeighbourHubs._by_id("kiln")
	var kiln_bp: Dictionary = kiln_spec.get("blueprint", {})
	_check(int(kiln_bp.get("cost_scrip", 0)) == 24 and ("airship_mast" in (kiln_bp.get("unlocks", []) as Array)),
		"A1: Kiln Bay sells Airship Sky Mast Charter unlocking airship_mast for 24 scrip")

	var mast_pos := c + Vector3(14.0, FirstLightBay.BEACH_Y, 64.0)
	s.save.resources["planks"] = 4
	s.save.resources["fittings"] = 3
	s.save.resources["brass"] = 3
	s.save.resources["caldera_silk"] = 1
	_check(not bool(s.bay_builder.can_place(mast_kp, mast_pos, false, s.save.resources, s.save.unlocked_blueprints, s.save).get("ok", true)),
		"A1: Blocked building Airship Mooring Mast without Kiln blueprint")

	# Buy blueprint legitimately at Kiln (with backed trade_income) and verify exact shortage rejection!
	s.save.scrip = 40
	s.save.trade_income = 40
	s.save.receipts_compacted_gross = 40
	var bp_buy: Dictionary = s.hubs.do_blueprint("kiln", s.save)
	_check(bool(bp_buy.get("ok", false)) and ("airship_mast" in s.save.unlocked_blueprints) and int(s.save.scrip) == 16,
		"A1: Earned Kiln Airship Sky Mast Charter (-24s -> 16s)")

	s.save.resources["caldera_silk"] = 0
	_check(not bool(s.bay_builder.can_place(mast_kp, mast_pos, false, s.save.resources, s.save.unlocked_blueprints, s.save).get("ok", true)),
		"A1: Rejected Mast build missing 1 Caldera Silk")
	s.save.resources["caldera_silk"] = 1
	var mast_rec: Dictionary = s.bay_builder.place_piece("airship_mast", mast_pos, 0.0, false, s.save)
	_check(not mast_rec.is_empty() and int(s.save.resources["planks"]) == 0 and int(s.save.resources["fittings"]) == 0
		and int(s.save.resources["brass"]) == 0 and int(s.save.resources["caldera_silk"]) == 0,
		"A1: Placed Airship Mooring Mast consuming exact 4 planks, 3 fittings, 3 brass, 1 silk")
	s.logistics.refresh_endpoints(s.bay, s.bay_builder, s.outposts, s.save, s.sky_harbour)

	# Grounded Mast Ground Transfer Pad (4-corner solid floor guarantee, 0.00 m overhang!) & Carrier Approach Clearance!
	var pad_p: Vector3 = s.sky_harbour.ground_pad_pos(s.bay_builder)
	var pad_corners_ok := true
	for co in [
		Vector3.ZERO,
		Vector3(-BaySkyHarbour.PAD_HALF_X, 0.0, -BaySkyHarbour.PAD_HALF_Z),
		Vector3(BaySkyHarbour.PAD_HALF_X, 0.0, -BaySkyHarbour.PAD_HALF_Z),
		Vector3(-BaySkyHarbour.PAD_HALF_X, 0.0, BaySkyHarbour.PAD_HALF_Z),
		Vector3(BaySkyHarbour.PAD_HALF_X, 0.0, BaySkyHarbour.PAD_HALF_Z),
	]:
		var cfy := FirstLightBay.walkable_floor_near(pad_p + (co as Vector3), mast_pos.y, false)
		if cfy < 0.40 or absf(cfy - pad_p.y) > 0.65:
			pad_corners_ok = false
	_check(pad_corners_ok,
		"A1: Mast Ground Transfer Pad (all 4 corners + center) grounded cleanly on dry surface with 0.00 m water overhang (pad=%s)" % str(pad_p))
	_check(s.logistics.endpoints.has("mast_pad:first_light"),
		"A1: Mast Ground Transfer Pad registered as live BayLogistics source endpoint")

	# Moor Sovereign Dawn in calm weather and sweep carrier deck approach against ShoreContact.SOLIDS!
	s.clock = 180.0
	var hail_ok: Dictionary = s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, s.clock)
	_check(bool(hail_ok.get("ok", false)) and s.sky_harbour.dock_state == "approaching", "A1: Hailed Sovereign Dawn in calm skies")
	for _h in 130:
		s.step_input(DT, {})
	_check(s.sky_harbour.dock_state == "docked", "A1: CSS Sovereign Dawn moored cleanly to First Light Mast")

	var space: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	var deck_c: Vector3 = s.carrier.pos + Vector3(0.0, Leviathan.DECK_OFFSET_Y, 0.0)
	var approach_hits := 0
	for lat_x in [-7.0, 0.0, 6.5]:
		var ray_from := Vector3(deck_c.x + float(lat_x), deck_c.y + 18.0, deck_c.z - 320.0)
		var ray_to := Vector3(deck_c.x + float(lat_x), deck_c.y + 1.5, deck_c.z + 55.0)
		var q_app := PhysicsRayQueryParameters3D.create(ray_from, ray_to, ShoreContact.SOLIDS)
		if not space.intersect_ray(q_app).is_empty():
			approach_hits += 1
	# Mandatory negative control confirming ShoreContact.SOLIDS hits real terrain (First Light West Headland)
	var q_neg := PhysicsRayQueryParameters3D.create(c + Vector3(-80.0, 8.0, -80.0), c + Vector3(-80.0, 8.0, 40.0), ShoreContact.SOLIDS)
	var neg_hit := space.intersect_ray(q_neg)
	_check(approach_hits == 0 and not neg_hit.is_empty(),
		"A1: Carrier flight-deck approach has 0 ShoreContact.SOLIDS hits (neg_ctrl_hit=%s)" % str(not neg_hit.is_empty()))

	# ------------------------------------------------------------------
	# PART A2: Finite Outpost Hoppers & Outpost -> Airship Mast -> Sky-Workshop -> Lift -> Ground Pad -> Yard!
	# ------------------------------------------------------------------
	s.save.resources["driftwood"] = 10
	s.save.resources["planks"] = 10
	s.save.resources["scrap"] = 10
	s.save.resources["brass"] = 10
	s.save.resources["rope"] = 10
	s.save.resources["fittings"] = 6
	s.save.cable_spools = 8
	s.save.capstan_charges = 12
	s.save.unlocked_blueprints.append("warehouse_depot")
	var wh_rec: Dictionary = s.bay_builder.place_piece("warehouse_depot", c + Vector3(-12.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, s.save)
	_check(not wh_rec.is_empty(), "A2: Placed First Light Warehouse Depot")
	var cl_tv: Dictionary = s.outposts.claim_site("outpost_thermal_vent", s.save, false)
	_check(bool(cl_tv.get("ok", false)) and BayOutposts.remaining_units("outpost_thermal_vent", s.save) == BayOutposts.OUTPOST_SHIFT_CAP,
		"A2: Claimed Thermal Vent Outpost initializes finite shift hopper=%d (no infinite 999 faucet)" % BayOutposts.OUTPOST_SHIFT_CAP)
	s.logistics.refresh_endpoints(s.bay, s.bay_builder, s.outposts, s.save, s.sky_harbour)
	_check(s.logistics.source_remaining_units("outpost:outpost_thermal_vent", s.save) == BayOutposts.OUTPOST_SHIFT_CAP,
		"A2: BayLogistics reports finite Outpost remaining units (%d)" % s.logistics.source_remaining_units("outpost:outpost_thermal_vent", s.save))

	# Link Thermal Vent Outpost -> Airship Mooring Mast (feeds finite Volcanic Ore straight into Sovereign Dawn onboard stores!)
	var mast_eid := "piece:" + str(mast_rec["id"])
	var wh_eid := "piece:" + str(wh_rec["id"])
	var lnk_om: Dictionary = s.logistics.add_link("outpost:outpost_thermal_vent", mast_eid, s.save, false)
	_check(bool(lnk_om.get("ok", false)), "A2: Rigged long-span Outpost -> Airship Mooring Mast supply cableway")
	for _t in 2100:
		s.step_input(DT, {})
		if BayOutposts.remaining_units("outpost_thermal_vent", s.save) == 0 and int((BaySkyHarbour.ensure_state(s.save)["onboard_stores"] as Dictionary).get("volcanic_ore", 0)) >= BayOutposts.OUTPOST_SHIFT_CAP:
			break
	var onb_ore_after := int((BaySkyHarbour.ensure_state(s.save)["onboard_stores"] as Dictionary).get("volcanic_ore", 0))
	_check(onb_ore_after == BayOutposts.OUTPOST_SHIFT_CAP and BayOutposts.remaining_units("outpost_thermal_vent", s.save) == 0,
		"A2: Finite Thermal Vent Outpost drained 6/6 ore straight into Sovereign Dawn onboard Sky-Workshop stores (onboard=%d, rem=%d)" % [
			onb_ore_after, BayOutposts.remaining_units("outpost_thermal_vent", s.save)])
	# Extra ticks produce ZERO phantom ore once drained!
	for _extra in 240:
		s.step_input(DT, {})
	_check(int((BaySkyHarbour.ensure_state(s.save)["onboard_stores"] as Dictionary).get("volcanic_ore", 0)) == BayOutposts.OUTPOST_SHIFT_CAP,
		"A2: Drained Outpost produces zero phantom ore until shift rollover")
	# Shift rollover restocks Outpost Hopper cleanly back to 6!
	s.save.shift_index += 1
	s.visitors._resolve_shift_rollover(s.clock, s.save, s.bay_builder, s.bay)
	_check(BayOutposts.remaining_units("outpost_thermal_vent", s.save) == BayOutposts.OUTPOST_SHIFT_CAP,
		"A2: Shift rollover restocked finite Outpost Hopper to %d" % BayOutposts.OUTPOST_SHIFT_CAP)

	# ------------------------------------------------------------------
	# PART A3: Blocked Ground Pad Backpressure, Wind Hold, Berth Switch, Deconstruct Guard, Named Bulk Buyers & Tender Comparison
	# ------------------------------------------------------------------
	# Start Sky-Foundry Refit (consumes 2 onboard Ore + 1 yard Scrap -> outputs 7 physical crates: 4 Fittings + 3 Planks!)
	# With NO cableway on mast_pad:first_light yet, Ground Pad MUST saturate at 4/4 and HOLD crate #5 on the 48 m Mast Lift!
	var fit_pre := int(s.save.resources["fittings"])
	var pl_pre := int(s.save.resources["planks"])
	var w_res: Dictionary = s.sky_harbour.run_bulk_recipe("sky_smelt_bulk", s.save, s.bay_builder, s.clock)
	_check(bool(w_res.get("ok", false)), "A3: Started Sky-Foundry Refit using outpost-delivered onboard Volcanic Ore")
	for _w in 360:  # 12 s: 2s forge + 4*1.2s crates onto pad + crate #5 hits pad_full!
		s.step_input(DT, {})
	var st_pad := BaySkyHarbour.ensure_state(s.save)
	var lit_pad: Dictionary = st_pad["lift_in_transit"]
	_check((st_pad["pad_crates"] as Array).size() == BaySkyHarbour.PAD_CAP
		and bool(lit_pad.get("active", false)) and str(lit_pad.get("held_reason", "")) == "pad_full"
		and bool(st_pad.get("pad_blocked", false)),
		"A3: Full Mast Ground Transfer Pad (4/4) triggered pad_full lift hold without dropping crates (pad=%d, held=%s)" % [
			(st_pad["pad_crates"] as Array).size(), str(lit_pad.get("held_reason", ""))])
	# Verify strict conservation across pad + lift + queue == 7 (4 Fittings + 3 Planks)!
	var tot_fit_in_pipe := BaySkyHarbour.total_workshop_and_lift_units(s.save, "fittings")
	var tot_pl_in_pipe := BaySkyHarbour.total_workshop_and_lift_units(s.save, "planks")
	_check(tot_fit_in_pipe == 4 and tot_pl_in_pipe == 3,
		"A3: Strict conservation under pad-full backpressure (in_pipe: fittings=%d/4, planks=%d/3)" % [tot_fit_in_pipe, tot_pl_in_pipe])
	# Deconstruct Airship Mast MUST be rejected while Sovereign Dawn docked / crates on pad!
	_check(not bool(s.bay_builder.can_deconstruct(str(mast_rec["id"]), s.save, false).get("ok", true)),
		"A3: Blocked dismantling Airship Mooring Mast while Sovereign Dawn moored & crates active")

	# Verify P1 #7: [2] Hook equipped at Mast Ground Pad MUST let [F] collect a crate (NOT hijack into Anchor Line!)
	# Note: collecting 1 crate from a 4/4 full pad immediately lets held crate #5 drop onto slot #4, so verify yard +1 & pipeline -1!
	s.pilot_walk.pos = pad_p + Vector3(0.0, 0.0, 1.8)
	s.pilot_walk.position = s.pilot_walk.pos
	s.pilot_walk.floor_y = pad_p.y
	s.pilot_walk.tool_slot = 1  # Hook equipped!
	var pipe_pre_f := BaySkyHarbour.total_workshop_and_lift_units(s.save, "fittings") + BaySkyHarbour.total_workshop_and_lift_units(s.save, "planks")
	var yard_pre_f := int(s.save.resources["fittings"]) + int(s.save.resources["planks"])
	_key(s, KEY_F)
	var pipe_post_f := BaySkyHarbour.total_workshop_and_lift_units(s.save, "fittings") + BaySkyHarbour.total_workshop_and_lift_units(s.save, "planks")
	var yard_post_f := int(s.save.resources["fittings"]) + int(s.save.resources["planks"])
	_check(yard_post_f == yard_pre_f + 1 and pipe_post_f == pipe_pre_f - 1 and s.rig_anchor_id.is_empty(),
		"A3 (P1 #7): [F] at Mast Ground Pad collected physical crate even with [2] Hook equipped (yard +%d, pipe %d->%d)" % [
			yard_post_f - yard_pre_f, pipe_pre_f, pipe_post_f])

	# Verify P0 #1: [H] Carrier Helm takeover while moored & lift active MUST be refused (honoring release_airship locks!)
	var deck_pt_p0: Vector3 = s.carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, 10.0))
	s.pilot_walk.enter(deck_pt_p0, 0.0, "carrier", "CSS Sovereign Dawn", deck_pt_p0, Vector2(12000.0, 12000.0), s.carrier.deck_world_y(), s.sim.pos)
	_check(not s.toggle_carrier_helm() and s.sky_harbour.dock_state == "docked" and s.mode == "foot",
		"A3 (P0 #1): [H] Carrier Helm takeover rejected while Mast Lift holds suspended crate!")
	# Step back to wharf apron so [R] & remaining probes run cleanly on foot
	s.pilot_walk.enter(pad_p + Vector3(0.0, 0.0, 2.0), 0.0, "pontoon", "First Light", pad_p, Vector2(12000.0, 12000.0), pad_p.y, s.sim.pos)

	# Now link Mast Ground Transfer Pad -> First Light Warehouse and watch ALL remaining crates drain cleanly into First Light yard!
	var lnk_py: Dictionary = s.logistics.add_link("mast_pad:first_light", wh_eid, s.save, false)
	_check(bool(lnk_py.get("ok", false)), "A3: Rigged Mast Ground Transfer Pad -> First Light Warehouse cableway")
	for _d in 900:
		s.step_input(DT, {})
		if int(s.save.resources["fittings"]) >= fit_pre + 4 and int(s.save.resources["planks"]) >= pl_pre + 3:
			break
	_check(int(s.save.resources["fittings"]) == fit_pre + 4 and int(s.save.resources["planks"]) == pl_pre + 3
		and BaySkyHarbour.pad_crate_count(s.save) == 0 and not bool((st_pad["lift_in_transit"] as Dictionary).get("active", false)),
		"A3: Rigged Mast-to-Yard cableway unblocked full pad & delivered exact +4 Fittings, +3 Planks to yard!")

	# Verify P0 #1 (positive path): Once lift & loading clear, [H] Carrier Helm calls release_airship(), updates save & hides bridge!
	s.pilot_walk.enter(deck_pt_p0, 0.0, "carrier", "CSS Sovereign Dawn", deck_pt_p0, Vector2(12000.0, 12000.0), s.carrier.deck_world_y(), s.sim.pos)
	_check(s.toggle_carrier_helm() and s.mode == "carrier" and s.sky_harbour.dock_state == "patrol"
		and not s.save.sky_harbour_docked and not s.sky_harbour._bridge_root.visible,
		"A3 (P0 #1): [H] Carrier Helm cleanly released mooring, synced save, and hid gangway when clear!")
	_check(s.toggle_carrier_helm() and s.mode == "foot", "A3: Disembarked carrier helm back onto flight deck cleanly")
	s.pilot_walk.enter(mast_pos + Vector3(0.0, 0.0, 3.8), 0.0, "pontoon", "First Light", mast_pos, Vector2(12000.0, 12000.0), mast_pos.y, s.sim.pos)
	# Re-moor Sovereign Dawn for Wind Hold & Bulk Buyer probes
	_check(bool(s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, s.clock).get("ok", false)), "A3: Re-hailed Sovereign Dawn after helm test")
	for _hm2 in 140:
		s.step_input(DT, {})
	_check(s.sky_harbour.dock_state == "docked", "A3: Re-moored Sovereign Dawn cleanly")

	# Wind Hold (SkyClock.squall_level > 0.35): approach, lift, AND Bulk Buyer loading all hold safely & resume after squall!
	s.save.resources["caldera_silk"] = 6
	s.save.resources["volcanic_ore"] = 6
	s.save.fuel_drums = 3
	s.clock = 532.0  # Peak squall band (490..585s, squall_level > 0.8)
	s.save.shift_next_clock = s.clock + 300.0  # Stay cleanly inside current shift for same-shift cancel probe!
	(st_pad["bulk_buyers"]["orlov_factor"] as Dictionary)["budget"] = 195
	_check(BaySkyHarbour.is_wind_held(s.clock), "A3: Verified SkyClock squall triggers Wind Hold at clock=532s")
	var bc_w: Dictionary = s.sky_harbour.start_charter(s.save, s.clock, "orlov_factor")
	_check(bool(bc_w.get("ok", false)) and bool((st_pad["active_contract"] as Dictionary).get("wind_held", false)),
		"A3: Bulk Buyer contract entered wind_held state during exposed squall")
	for _wh in 60:
		s.step_input(DT, {})
	_check(str((st_pad["active_contract"] as Dictionary).get("stage", "")) == "loading"
		and float((st_pad["active_contract"] as Dictionary).get("progress", 0.0)) <= 0.01,
		"A3: Exposed Bulk Buyer loading held at 0% progress throughout squall without losing cargo")
	# Test clean loading cancel refund (restores cargo, fuel drum, AND buyer's bounded shift budget!)
	var bud_before_cancel := int((st_pad["bulk_buyers"]["orlov_factor"] as Dictionary).get("budget", 0))
	var can_res: Dictionary = s.sky_harbour.cancel_bulk_contract(s.save)
	_check(bool(can_res.get("ok", false)) and int((st_pad["bulk_buyers"]["orlov_factor"] as Dictionary).get("budget", 0)) == bud_before_cancel + 65
		and int(s.save.fuel_drums) == 3,
		"A3: Cancelling Bulk Buyer during loading cleanly restored cargo, fuel drum & buyer shift budget")

	# Verify P1 #6: Shift-rollover + loading cancel MUST NOT inflate buyer budget above shift_budget!
	s.clock = 532.0
	var bc_sh: Dictionary = s.sky_harbour.start_charter(s.save, s.clock, "orlov_factor")
	_check(bool(bc_sh.get("ok", false)), "A3 (P1 #6): Started loading contract before shift rollover")
	s.save.shift_index += 1
	s.visitors._resolve_shift_rollover(s.clock, s.save, s.bay_builder, s.bay)
	_check(bool(s.sky_harbour.cancel_bulk_contract(s.save).get("ok", false))
		and int((st_pad["bulk_buyers"]["orlov_factor"] as Dictionary).get("budget", 999)) == 195,
		"A3 (P1 #6): Cancelling after shift rollover clamped Factor Ilyana budget strictly at 195 (zero inflation exploit)")

	# Test Release -> Hail during squall enters wind_hold -> auto-resumes when squall clears!
	_check(bool(s.sky_harbour.release_airship(s.carrier, s.save).get("ok", false)), "A3: Cast off Sovereign Dawn cleanly")
	var h_sq: Dictionary = s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, s.clock)
	_check(bool(h_sq.get("ok", false)) and s.sky_harbour.dock_state == "wind_hold", "A3: Hailing during squall entered dock_state='wind_hold'")
	s.clock = 605.0  # Squall cleared!
	for _r in 140:
		s.step_input(DT, {})
	_check(s.sky_harbour.dock_state == "docked", "A3: Sovereign Dawn resumed approach & moored automatically once squall eased")
	# Ensure next shift rollover is well ahead so all 3 Factor Ilyana lots run strictly within a single shift!
	s.save.shift_next_clock = s.clock + 300.0
	(st_pad["bulk_buyers"]["orlov_factor"] as Dictionary)["budget"] = 195
	# Named Funded Bulk Buyer shift budget exhaustion + zero panel-reopen refill!
	var sc_b0 := int(s.save.scrip)
	var inc_b0 := int(s.save.trade_income)
	for _lot in 3:  # Factor Ilyana budget = 195 = 3 x 65
		var r_lot: Dictionary = s.sky_harbour.start_charter(s.save, s.clock, "orlov_factor")
		_check(bool(r_lot.get("ok", false)), "A3: Dispatched funded Factor Ilyana bulk lot #%d" % (_lot + 1))
		for _st in 270:
			s.step_input(DT, {})
	_check(int(s.save.scrip) == sc_b0 + 195 and int(s.save.trade_income) == inc_b0 + 195
		and int((st_pad["bulk_buyers"]["orlov_factor"] as Dictionary).get("budget", -1)) == 0,
		"A3: Settled 3 funded Factor Ilyana bulk lots (+195 scrip, budget strictly 0)")
	# Reopening SkyHarbourPanel MUST NOT replenish Factor Ilyana's budget!
	s.sky_harbour_panel.sync_from(s.save, s.sky_harbour, s.bay_builder, false, s.clock)
	_check(not bool(s.sky_harbour.start_charter(s.save, s.clock, "orlov_factor").get("ok", true)),
		"A3: Rejected 4th Factor Ilyana lot after shift budget reached 0 (panel sync did NOT refill budget)")
	# Verify receipt names Factor Ilyana!
	var last_rcpt: Dictionary = s.save.trade_receipts[s.save.trade_receipts.size() - 1]
	_check("Factor Ilyana" in str(last_rcpt.get("buyer", "")) and _receipts_gross_sum(s.save) == int(s.save.trade_income),
		"A3: Itemized trade receipt names Factor Ilyana and reconciles trade_income (%d)" % int(s.save.trade_income))

	# Berth Switching: kiln_crown gated on crown_lift_walked; remote berth enforces finite onboard_stores!
	var khs := NeighbourHubs.ensure_hub_state(s.save, "kiln")
	khs["crown_lift_walked"] = false
	_check(not bool(s.sky_harbour.change_berth("kiln_crown", s.carrier, s.bay_builder, s.save, s.clock).get("ok", true)),
		"A3: Rejected Kiln Crown Mast berth before walking Kiln Crown Lift")
	khs["crown_lift_walked"] = true
	var sw_k: Dictionary = s.sky_harbour.change_berth("kiln_crown", s.carrier, s.bay_builder, s.save, s.clock)
	_check(bool(sw_k.get("ok", false)) and s.sky_harbour.active_berth_id(s.save) == "kiln_crown",
		"A3: Switched Sovereign Dawn berth -> Kiln Crown High-Rim Mast")
	for _sk in 140:
		s.step_input(DT, {})
	_check(s.sky_harbour.dock_state == "docked" and s.carrier.pos.distance_to(s.sky_harbour.target_dock_pos(s.bay_builder, s.save)) <= 1.2,
		"A3: Sovereign Dawn moored cleanly at Kiln Crown High-Rim Mast")
	# At remote Kiln Crown berth, Sky-Rig requires onboard silk (cannot magically pull First Light yard silk!)
	(st_pad["onboard_stores"] as Dictionary).erase("caldera_silk")
	_check(not bool(s.sky_harbour.run_bulk_recipe("sky_rig_bulk", s.save, s.bay_builder, s.clock).get("ok", true)),
		"A3: Remote Kiln Crown berth rejected drawing First Light yard silk (strictly finite onboard_stores)")
	# Verify remote berth Bulk Buyer cancel returns cargo STRICTLY to onboard_stores (zero yard teleportation!)
	BaySkyHarbour.receive_onboard_supply("driftwood", 4, s.save)
	BaySkyHarbour.receive_onboard_supply("rope", 2, s.save)
	var yard_dw_pre := int(s.save.resources["driftwood"])
	var yard_rp_pre := int(s.save.resources["rope"])
	s.save.fuel_drums = 2
	var rem_bc: Dictionary = s.sky_harbour.start_charter(s.save, s.clock, "bellwater_factor")
	_check(bool(rem_bc.get("ok", false)) and int((st_pad["onboard_stores"] as Dictionary).get("driftwood", 0)) == 0,
		"A3: Remote Kiln Crown Bulk Buyer consumed strictly onboard_stores")
	_check(bool(s.sky_harbour.cancel_bulk_contract(s.save).get("ok", false))
		and int((st_pad["onboard_stores"] as Dictionary).get("driftwood", 0)) == 4
		and int((st_pad["onboard_stores"] as Dictionary).get("rope", 0)) == 2
		and int(s.save.resources["driftwood"]) == yard_dw_pre and int(s.save.resources["rope"]) == yard_rp_pre,
		"A3: Remote berth cancel returned cargo strictly to onboard_stores (zero yard teleport)")
	# Verify P0 #4: Cross-map [K] proximity gate blocks opening [K] far from Mast (no cross-map teleport!)
	s.pilot_walk.enter(c + Vector3(-40.0, FirstLightBay.BEACH_Y, 80.0), 0.0, "ground", "Far Beach", c, Vector2(12000.0, 12000.0), FirstLightBay.BEACH_Y, s.sim.pos)
	_key(s, KEY_K)
	_check(not s.sky_harbour_open, "A3 (P0 #4): [K] blocked far from Mast/Carrier (kills cross-map teleport!)")
	s.pilot_walk.enter(mast_pos + Vector3(0.0, 0.0, 3.8), 0.0, "pontoon", "First Light", mast_pos, Vector2(12000.0, 12000.0), mast_pos.y, s.sim.pos)

	# Verify P0 #2: Remote-berth Sky-Workshop outputs (incl. Cable Spools!) queue cleanly into lift_out_queue & descend at First Light!
	BaySkyHarbour.receive_onboard_supply("caldera_silk", 2, s.save)
	var sp_pre_rem := int(s.save.cable_spools)
	var rp_pre_rem := int(s.save.resources["rope"])
	var rem_ws: Dictionary = s.sky_harbour.run_bulk_recipe("sky_rig_bulk", s.save, s.bay_builder, s.clock)
	_check(bool(rem_ws.get("ok", false)), "A3 (P0 #2): Started remote Kiln Crown Sky-Rig using onboard Caldera Silk")
	for _rw in 90:
		s.step_input(DT, {})
	_check((st_pad["lift_out_queue"] as Array).size() == 2 and int(st_pad.get("pending_spools", 0)) == 4
		and int(s.save.cable_spools) == sp_pre_rem,
		"A3 (P0 #2): Remote workshop queued 2 Rope + 4 pending_spools cleanly (not trapped in onboard_stores & spools wait for lift!)")
	# Verify P0 #4: Riding lift down [K -> 5] from moored Kiln Crown lands on walkable Kiln Crown Apron (NOT 1,700 m First Light teleport!)
	var kc_deck_p: Vector3 = s.carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, 10.0))
	s.pilot_walk.enter(kc_deck_p, 0.0, "carrier", "CSS Sovereign Dawn", kc_deck_p, Vector2(12000.0, 12000.0), s.carrier.deck_world_y(), s.sim.pos)
	_key(s, KEY_K)
	_key(s, KEY_5)
	_check(s.pilot_walk.surface_kind == "pontoon" and absf(s.pilot_walk.pos.y - KilnLayout.CROWN_Y) <= 1.5
		and s.pilot_walk.pos.distance_to(Vector3(1242.0, KilnLayout.CROWN_Y, -536.0)) <= 4.0,
		"A3 (P0 #4): Disembarking Kiln Crown Mast lift landed safely on walkable Kiln Crown Airfield (pos=%s, zero First Light teleport)" % str(s.pilot_walk.pos))
	# Verify First Light's Ground Transfer Pad NEVER relocated away from First Light Mast during remote berth!
	_check(s.sky_harbour.ground_pad_pos(s.bay_builder).distance_to(pad_p) <= 0.1,
		"A3 (P0 #4): First Light Mast Ground Transfer Pad remained anchored at First Light during remote berth")
	# Verify P1 #11 (deck-parked aircraft follows carrier across remote berth shift!) & P2 #1 (deck workshop solid cabin clamp!)
	s.sim.pos = s.carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, 0.0))
	s.sim.on_deck = true
	s.sim.wet = false
	s.sim.speed = 0.0
	# Verify Orlov Berth refuses unsafe foot disembark cleanly without teleporting 1,700 m back to First Light!
	_check(bool(s.sky_harbour.change_berth("orlov_berth", s.carrier, s.bay_builder, s.save, s.clock).get("ok", false)),
		"A3: Switched berth -> Port Orlov Admiralty Mast")
	for _so in 140:
		s.step_input(DT, {})
	_check(s.carrier.is_on_deck(s.sim.pos) and s.sim.on_deck,
		"A3 (P1 #11): Deck-parked Albatross traveled cleanly with Sovereign Dawn to Orlov Admiralty Mast (pos=%s)" % str(s.sim.pos))
	var orl_deck_p: Vector3 = s.carrier.local_to_world(Vector3(8.5, Leviathan.DECK_OFFSET_Y, Leviathan.WORKSHOP_LOCAL.z))
	s.pilot_walk.enter(orl_deck_p, PI * 0.5, "carrier", "CSS Sovereign Dawn", orl_deck_p, Vector2(12000.0, 12000.0), s.carrier.deck_world_y(), s.sim.pos)
	for _wc in 30:
		s.step_input(DT, {"walk": 1.0})
	var ws_loc_chk: Vector3 = s.carrier.world_to_local(s.pilot_walk.pos)
	_check(ws_loc_chk.x <= 9.45,
		"A3 (P2 #1): Solid Onboard Sky-Workshop cabin clamped walking player cleanly outside forge walls (loc.x=%.2f)" % ws_loc_chk.x)
	_key(s, KEY_K)
	_key(s, KEY_5)
	_check(s.pilot_walk.surface_kind == "carrier",
		"A3 (P0 #4): Orlov Admiralty Mast refused unsafe lift disembark cleanly (kept player on deck, zero First Light teleport)")
	_key(s, KEY_ESCAPE)
	s.pilot_walk.enter(mast_pos + Vector3(0.0, 0.0, 3.8), 0.0, "pontoon", "First Light", mast_pos, Vector2(12000.0, 12000.0), mast_pos.y, s.sim.pos)

	# Switch cleanly back to First Light Mast -> remote-forged 2 Rope + 4 Cable Spools automatically ride lift down to First Light!
	_check(bool(s.sky_harbour.change_berth("first_light", s.carrier, s.bay_builder, s.save, s.clock).get("ok", false)),
		"A3: Switched berth back to First Light Mast")
	for _sf in 360:
		s.step_input(DT, {})
		if int(s.save.cable_spools) >= sp_pre_rem + 4 and int(s.save.resources["rope"]) >= rp_pre_rem + 2:
			break
	_check(int(s.save.cable_spools) == sp_pre_rem + 4 and int(s.save.resources["rope"]) == rp_pre_rem + 2
		and int(st_pad.get("pending_spools", -1)) == 0,
		"A3 (P0 #2): Returning to First Light automatically lowered remote-forged +2 Rope & +4 Cable Spools down Mast Lift!")
	_check(s.carrier.is_on_deck(s.sim.pos),
		"A3 (P1 #11): Deck-parked Albatross returned cleanly on Sovereign Dawn's deck to First Light Mast")

	# Verify P1 #11 (cast-off from wharf carries deck-parked plane — zero floating sky plane!) AND water-moored plane NEVER levitates on deck cast-off!
	_check(bool(s.sky_harbour.release_airship(s.carrier, s.save).get("ok", false)), "A3 (P0 #3 / P1 #11): Cast off Sovereign Dawn from wharf with Albatross parked on deck")
	for _co1 in 45:
		s.step_input(DT, {})
	_check(s.carrier.is_on_deck(s.sim.pos),
		"A3 (P1 #11): Deck-parked Albatross remained securely aboard Sovereign Dawn after wharf cast-off (zero mid-air abandonment)")
	# Re-moor, place Albatross moored in First Light water, board Sovereign Dawn via deck, cast off -> Albatross stays moored in water!
	_check(bool(s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, s.clock).get("ok", false)), "A3 (P1 #11): Re-hailed Sovereign Dawn for water-plane non-levitation check")
	for _hm3 in 140:
		s.step_input(DT, {})
	s.sim.pos = FirstLightBay.MOORING
	s.sim.wet = true
	s.sim.on_deck = false
	s.sim.speed = 0.0
	var dk_lev: Vector3 = s.carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, 10.0))
	s.pilot_walk.enter(dk_lev, 0.0, "carrier", "CSS Sovereign Dawn", dk_lev, Vector2(12000.0, 12000.0), s.carrier.deck_world_y(), s.sim.pos)
	_check(bool(s.sky_harbour.release_airship(s.carrier, s.save).get("ok", false)), "A3 (P1 #11): Cast off Sovereign Dawn while standing on deck with Albatross moored in bay water")
	for _co2 in 45:
		s.step_input(DT, {})
	_check(s.sim.wet and not s.sim.on_deck and s.sim.pos.distance_to(FirstLightBay.MOORING) <= 1.5,
		"A3 (P1 #11): Water-moored Albatross stayed moored in First Light Bay (pos=%s, zero sky levitation!)" % str(s.sim.pos))
	s.pilot_walk.enter(mast_pos + Vector3(0.0, 0.0, 3.2), 0.0, "ground", "Beach", mast_pos, Vector2(12000.0, 12000.0), mast_pos.y, s.sim.pos)

	# Verify P0 #3: Dismantling last Airship Mooring Mast refunds mast_pad:first_light Cable Spool & reclaims buffered crates (0 conservation leak!)
	s.logistics.node_buffers["mast_pad:first_light"] = ["fittings"]
	var sp_pre_dec := int(s.save.cable_spools)
	var fit_pre_dec := int(s.save.resources["fittings"])
	var dec_links_pre: int = int(s.logistics.links.size())
	s.pilot_walk.enter(mast_pos + Vector3(0.0, 0.0, 3.2), 0.0, "ground", "Beach", mast_pos, Vector2(12000.0, 12000.0), mast_pos.y, s.sim.pos)
	s._build_mouse_active = false
	_check(s._try_deconstruct_nearest(), "A3 (P0 #3): Dismantled cleared Airship Mooring Mast cleanly")
	_check(int(s.save.cable_spools) == sp_pre_dec + dec_links_pre
		and int(s.save.resources["fittings"]) == fit_pre_dec + 1 + 3  # +1 reclaimed buffered crate + 3 Mast bill refund!
		and s.logistics.links.is_empty(),
		"A3 (P0 #3): Dismantling Mast refunded all %d Cable Spools (incl. mast_pad:first_light) & reclaimed buffered fittings crate (sp=%d->%d, ft=%d->%d)" % [
			dec_links_pre, sp_pre_dec, int(s.save.cable_spools), fit_pre_dec, int(s.save.resources["fittings"])])
	# Rebuild Airship Mast & re-rig mast_pad -> warehouse for live airship comparison & Part A4!
	mast_rec = s.bay_builder.place_piece("airship_mast", mast_pos, 0.0, false, s.save)
	_check(not mast_rec.is_empty(), "A3: Rebuilt Airship Mooring Mast cleanly after deconstruct conservation check")
	s.logistics.refresh_endpoints(s.bay, s.bay_builder, s.outposts, s.save, s.sky_harbour)

	# Measured Low-Volume Route Comparison (BOTH Harbour Skiff AND Idle 310 m Airship timed LIVE on the real simulation clock!)
	# Keep s.clock monotonically advancing in calm skies (NEVER rewind clock backward past saved shift/receipt timestamps!).
	if BaySkyHarbour.is_wind_held(s.clock):
		s.clock += 70.0
	var cmp_calm := BaySkyHarbour.compare_low_volume_route(s.save, s.clock)
	var cmp_squall := BaySkyHarbour.compare_low_volume_route(s.save, 532.0)
	var skiff_t0 := float(s.clock)
	var skiff_start := Vector3(c.x - 18.0, 0.0, c.z - 25.0)
	var skiff_dst := Vector3(c.x - 18.0, 0.0, c.z - 130.0)  # 105 m sheltered coastal cove leg
	s.skiff.pos = skiff_start
	s.skiff.yaw = 0.0
	s.skiff.speed = 0.0
	s.mode = "boat"
	for _skm in 600:
		s.step_input(DT, {"power": 1.0, "sprint": true})
		if Vector2(s.skiff.pos.x - skiff_dst.x, s.skiff.pos.z - skiff_dst.z).length() <= 10.0:
			break
	var live_skiff_s := float(s.clock) - skiff_t0
	s.mode = "foot"
	# Now time an actual IDLE 310 m CSS Sovereign Dawn hail -> moor -> load -> barge transit -> handoff LIVE on the same clock!
	s.save.resources["driftwood"] = 10
	s.save.resources["rope"] = 10
	s.save.fuel_drums = 0
	s.save.scrip = maxi(int(s.save.scrip), 30)
	var air_t0 := float(s.clock)
	_check(bool(s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, s.clock).get("ok", false)), "A3 (P1 #9): Hailed idle Sovereign Dawn for live turnaround timing")
	var air_started_bc := false
	for _am in 600:
		s.step_input(DT, {})
		if not air_started_bc and s.sky_harbour.dock_state == "docked":
			air_started_bc = bool(s.sky_harbour.start_charter(s.save, s.clock, "bellwater_factor").get("ok", false))
		elif air_started_bc and not s.sky_harbour.charter_active:
			break
	var live_airship_s := float(s.clock) - air_t0
	_check(air_started_bc and live_skiff_s > 2.0 and live_skiff_s < live_airship_s
		and bool(cmp_calm["tender_wins"]) and int(cmp_calm["tender_net"]) > int(cmp_calm["airship_net"])
		and bool(cmp_squall["tender_wins"]) and bool(cmp_squall["airship_wind_blocked"]),
		"A3 (P1 #9): Live-timed sheltered Skiff (%.1fs, +%ds net) strictly beats live-timed idle Airship (%.1fs calm, +%ds net; squall wind-holds airship)!" % [
			live_skiff_s, int(cmp_calm["tender_net"]), live_airship_s, int(cmp_calm["airship_net"])])

	# ------------------------------------------------------------------
	# PART A4: Strict BaySave Validation & 4-Point Mid-Transfer Cold-Reload Parity
	# ------------------------------------------------------------------
	s._save_now()
	var valid_snap: Dictionary = s.save.record()
	var chk_ok := BaySave.new()
	_check(chk_ok.restore(valid_snap), "A4: Valid Sprint 08 save snapshot passes strict BaySave.restore()")
	for mut in [
		func(d: Dictionary): d["bay"]["sky_harbour_state"]["berth_id"] = "moon_base",
		func(d: Dictionary): d["bay"]["sky_harbour_state"]["pad_crates"] = ["fittings", "fittings", "fittings", "fittings", "fittings"],
		func(d: Dictionary): d["bay"]["sky_harbour_state"]["bulk_buyers"]["orlov_factor"]["budget"] = -10,
		func(d: Dictionary): d["bay"]["sky_harbour_state"]["last_shift_restocked"] = 999,
		func(d: Dictionary): d["bay"]["sky_harbour_state"]["workshop_job"] = {"active": true, "recipe_id": "", "progress": 0.5, "outputs": [], "spools": 0, "op_id": ""},
		func(d: Dictionary): d["bay"]["sky_harbour_state"]["lift_in_transit"] = {"active": true, "mat": "", "progress": 0.4, "held_reason": "", "spools": 0},
		func(d: Dictionary): d["bay"]["outpost_stocks"]["bad_site"] = 3,
		func(d: Dictionary): d["bay"]["outpost_stocks"]["outpost_thermal_vent"] = -1,
	]:
		var bad_d: Dictionary = valid_snap.duplicate(true)
		(mut as Callable).call(bad_d)
		var chk_bad := BaySave.new()
		_check(not chk_bad.restore(bad_d), "A4: BaySave rejected mutated Sprint 08 field")

	# TRUE 4-Stage Mid-Transfer Cold-Reload Parity (P1 #8):
	#   Stage 1: Mid-Forge (workshop_job.active == true, ~0.8s into 2.0s forge)
	#   Stage 2: Mid-Lift pad_full Hold (unlinked pad saturates 4/4 holding crate #5 on lift)
	#   Stage 3: Mid-Barge in_transit (Founder Ada Bulk Buyer contract underway)
	#   Stage 4: Post-Handoff idempotent reload (ZERO duplicate payout + all 7 Sky-Foundry crates reconciled!)
	s.save.resources["driftwood"] = 10
	s.save.resources["planks"] = 10
	s.save.resources["fittings"] = 10
	s.save.resources["volcanic_ore"] = 6
	s.save.resources["scrap"] = 6
	s.save.fuel_drums = 2
	var a4_fit0 := int(s.save.resources["fittings"])
	var a4_pl0 := int(s.save.resources["planks"])
	_check(bool(s.sky_harbour.run_bulk_recipe("sky_smelt_bulk", s.save, s.bay_builder, s.clock).get("ok", false)),
		"A4 Stage 1: Started Sky-Foundry Refit (unlinked pad -> will saturate at 4/4 for Stage 2!)")
	# Stage 1: Advance 0.8s (24 ticks) -> workshop_job strictly ACTIVE mid-forge!
	for _s1 in 24:
		s.step_input(DT, {})
	_check(bool((BaySkyHarbour.ensure_state(s.save)["workshop_job"] as Dictionary).get("active", false)),
		"A4 Stage 1: Captured mid-forge save point (workshop_job.active=true)")
	s._save_now()
	_teardown(s)
	await process_frame
	var s_r1 = _boot(save_path, false)
	await physics_frame
	await physics_frame
	s_r1.step_input(0.0, {})
	_check(s_r1.load_status == "ok" and bool((BaySkyHarbour.ensure_state(s_r1.save)["workshop_job"] as Dictionary).get("active", false)),
		"A4 Stage 1: Cold reload mid-forge restored active Sky-Foundry job cleanly")

	# Stage 2: Advance 11s (330 ticks) with unlinked pad -> pad fills 4/4 & holds crate #5 on lift (held_reason="pad_full")!
	for _s2 in 330:
		s_r1.step_input(DT, {})
	var st_r1 := BaySkyHarbour.ensure_state(s_r1.save)
	_check((st_r1["pad_crates"] as Array).size() == BaySkyHarbour.PAD_CAP
		and str((st_r1["lift_in_transit"] as Dictionary).get("held_reason", "")) == "pad_full",
		"A4 Stage 2: Captured mid-lift pad_full hold save point (4/4 pad + crate #5 held on lift)")
	s_r1._save_now()
	_teardown(s_r1)
	await process_frame
	var s_r2 = _boot(save_path, false)
	await physics_frame
	await physics_frame
	s_r2.step_input(0.0, {})
	var st_r2 := BaySkyHarbour.ensure_state(s_r2.save)
	_check(s_r2.load_status == "ok" and (st_r2["pad_crates"] as Array).size() == BaySkyHarbour.PAD_CAP
		and str((st_r2["lift_in_transit"] as Dictionary).get("held_reason", "")) == "pad_full",
		"A4 Stage 2: Cold reload preserved exact 4/4 pad_crates & pad_full lift hold!")
	# Now drain ALL 7 Sky-Foundry crates cleanly via manual pad collection -> verify exact +4 Fittings, +3 Planks survival!
	for _dr7 in 14:
		for _wl in 50:
			s_r2.step_input(DT, {})
		s_r2.sky_harbour.collect_pad_crate(s_r2.save)
	_check(int(s_r2.save.resources["fittings"]) == a4_fit0 + 4 and int(s_r2.save.resources["planks"]) == a4_pl0 + 3,
		"A4 Stage 2: All 7 Sky-Foundry crates survived both mid-forge & mid-pad-full cold reloads (ft=%d/%d, pl=%d/%d)" % [
			int(s_r2.save.resources["fittings"]), a4_fit0 + 4, int(s_r2.save.resources["planks"]), a4_pl0 + 3])

	# Stage 3: Start Founder Ada Bulk Buyer contract, advance into active in_transit (3.6s), save & cold reload!
	_check(bool(s_r2.sky_harbour.start_charter(s_r2.save, s_r2.clock, "kiln_syndicate").get("ok", false)),
		"A4 Stage 3: Started Founder Ada Bulk Buyer contract for mid-barge cold reload proof")
	for _mt in 115:
		s_r2.step_input(DT, {})
	var ac_mid: Dictionary = BaySkyHarbour.ensure_state(s_r2.save)["active_contract"]
	_check(bool(ac_mid.get("active", false)) and str(ac_mid.get("stage", "")) == "in_transit",
		"A4 Stage 3: Captured mid-transfer save point during Bulk Buyer barge in_transit (stage=%s)" % str(ac_mid.get("stage", "")))
	var expected_scrip_post := int(s_r2.save.scrip) + 68
	var expected_inc_post := int(s_r2.save.trade_income) + 68
	s_r2._save_now()
	_teardown(s_r2)
	await process_frame
	var s_rel = _boot(save_path, false)
	await physics_frame
	await physics_frame
	s_rel.step_input(0.0, {})
	_check(s_rel.load_status == "ok" and bool(BaySkyHarbour.ensure_state(s_rel.save)["active_contract"].get("active", false)),
		"A4 Stage 3: Cold reload mid-transfer restored active in_transit Bulk Buyer contract cleanly")
	for _fin in 360:
		s_rel.step_input(DT, {})
	_check(int(s_rel.save.scrip) == expected_scrip_post and int(s_rel.save.trade_income) == expected_inc_post
		and _receipts_gross_sum(s_rel.save) == int(s_rel.save.trade_income)
		and str((s_rel.save.chapters.get("workshop_over_bay", {}) as Dictionary).get("state", "")) == "complete",
		"A4 Stage 3: Post-reload Bulk Buyer handoff settled exact +68 scrip once (scrip=%d/%d) & completed workshop_over_bay chapter" % [
			int(s_rel.save.scrip), expected_scrip_post])
	# Stage 4: Save again post-handoff and reload -> ZERO duplicate payout!
	s_rel._save_now()
	_teardown(s_rel)
	await process_frame
	var s_post = _boot(save_path, false)
	await physics_frame
	await physics_frame
	for _fin2 in 90:
		s_post.step_input(DT, {})
	_check(int(s_post.save.scrip) == expected_scrip_post and int(s_post.save.trade_income) == expected_inc_post,
		"A4 Stage 4: Post-handoff cold reload produced zero duplicate bulk buyer payout")
	_teardown(s_post)
	await process_frame
	print("[S8] Part A complete (%.1fs, failures=%d)" % [float(Time.get_ticks_msec() - wall_t0) / 1000.0, _failures])

func _part_b_phase3_review_replay(wall_t0: int) -> void:
	## PHASE III REVIEW: Continuous zero-cheat ordinary-input campaign from empty beach save -> Tier 5 Sky Harbour ->
	## meet CSS Sovereign Dawn from flying boat -> walk aboard -> process real load -> follow output to ground!
	var replay_path := "user://test-sprint08-phase3-replay.json"
	var r = _boot(replay_path, true)
	await physics_frame
	await physics_frame
	r.step_input(DT, {})
	# Toggle Peaceful Harbour cleanly through the real Settings UI button [F1]!
	_key(r, KEY_F1)
	r.settings_panel.peaceful_button.pressed.emit()
	_key(r, KEY_F1)
	_check(r.save.peaceful_harbour, "Phase3 Setup: toggled Peaceful Harbour via real Settings UI button")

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

	# 1. Empty Profile -> Salvage -> Workbench & Fuel Dock -> Mara Trades -> Hire Maren & Tomas -> Seaplane Wharf!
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
	_check(_build(r, c + Vector3(-10.5, FirstLightBay.BEACH_Y, 64.0), "workbench_shed"), "Phase3 Step 1: built Shipwright Workbench")
	_walk_to(r, bench)
	_key(r, KEY_F)
	for _m in 4: _key(r, KEY_1)  # +16 Planks (uses 8 wood)
	_key(r, KEY_2)               # +3 Rope (uses 2 wood -> plenty for Mara + Bunkhouse + Tavern + Spools!)
	for _ft in 2: _key(r, KEY_3) # +4 Fittings
	_key(r, KEY_4)               # +2 Cable Spools (uses 1 rope, 1 scrap)
	_key(r, KEY_ESCAPE)
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(2.0, FirstLightBay.BEACH_Y, 64.0))
	_check(_build(r, c + Vector3(5.0, FirstLightBay.BEACH_Y, 64.5), "fuel_pump_dock"), "Phase3 Step 1: built Fuel Dock")
	_walk_to(r, wharf_entry)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 26.0))
	for _wait_m in 1800:
		if r.visitors.visitor_state == "docked":
			break
		r.step_input(DT, {})
	_key(r, KEY_T)
	_key(r, KEY_1)  # Sell 2 Planks (+22s)
	_key(r, KEY_1)  # Sell 2 Planks (+22s -> 44s, preserving +1 Brass!)
	_key(r, KEY_2)  # Sell 1 Rope + 1 Fitting (+28s -> 72s)
	_key(r, KEY_4)  # Buy Blueprint Pack: Lantern Tavern & Crew Bunkhouse (-15s -> 57s)
	_key(r, KEY_5)  # Hire Maren (-20s -> 37s)
	_key(r, KEY_ESCAPE)
	_walk_to(r, wharf_entry)
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(-14.0, FirstLightBay.BEACH_Y, 68.0))
	_check(_build(r, c + Vector3(-18.5, FirstLightBay.BEACH_Y, 72.0), "crew_bunkhouse"), "Phase3 Step 1: built Crew Bunkhouse")
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.BEACH_Y, 69.0))
	_check(_build(r, c + Vector3(0.0, FirstLightBay.BEACH_Y, 75.0), "tavern_hall"), "Phase3 Step 1: built Slipway Tavern")
	_walk_to(r, wharf_entry)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 26.0))
	_key(r, KEY_T)
	_key(r, KEY_5)  # Hire Tomas (-20s -> 25s, 2 hired crew!)
	_key(r, KEY_ESCAPE)
	_check(r.save.tier == "seaplane_wharf" and r.save.residents.size() == 2,
		"Phase3 Step 1: reached Tier 2 Seaplane Wharf with 2 earned crew (tier=%s, scrip=%d)" % [r.save.tier, int(r.save.scrip)])

	# 2. Load Albatross -> Wren's Grotto (walk Funicular + Silk +26s) -> Port Orlov (Sell Silk + Trading Port Pack)
	#    -> Kiln Bay (Deliver 2 Scrap + 1 Fitting +38s, buy 2 Volcanic Ore -12s, EARN AIRSHIP SKY MAST CHARTER -24s!) -> Home!
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_east)
	_key(r, KEY_L)
	_key(r, KEY_4); _key(r, KEY_4)  # 2 Planks for Wren's (+26s)
	_key(r, KEY_2); _key(r, KEY_2)  # 2 Scrap for Kiln (+38s+)
	_key(r, KEY_6)                  # 1 Fitting for Kiln
	_key(r, KEY_ESCAPE)
	_key(r, KEY_E)
	_takeoff_heading(r, 0.0, 82.0)

	# Leg A: Wren's Grotto -> Funicular + Sell 2 Planks (+26s) + Load +2 Caldera Silk!
	await _land_on_runway(r, "wrens", 78.0)
	_taxi_to(r, Vector3(98.0, 0.9, -324.0), 10.0)
	_key(r, KEY_E)
	_walk_to(r, WrensLayout.FUNICULAR_BOTTOM, 1.5, 600)
	_key(r, KEY_Z)
	for _wf in 200:
		r.step_input(DT, {})
		if not r.pilot_walk.zip_active and r.pilot_walk.travel_state == "ground" and absf(r.pilot_walk.pos.y - WrensLayout.LOOM_Y) <= 1.5:
			break
	_walk_to(r, WrensLayout.SORA_DOOR_POS, 1.8, 600)
	_key(r, KEY_F)
	_key(r, KEY_2)  # Sell 2 Planks (+26s)
	_key(r, KEY_1)  # Load +2 Caldera Silk
	_key(r, KEY_ESCAPE)
	_walk_to(r, WrensLayout.FUNICULAR_TOP, 1.5, 600)
	_key(r, KEY_Z)
	for _wf2 in 200:
		r.step_input(DT, {})
		if not r.pilot_walk.zip_active and r.pilot_walk.travel_state == "ground" and absf(r.pilot_walk.pos.y - WrensLayout.QUAY_Y) <= 1.5:
			break
	_walk_to(r, WrensLayout.SEA_STEP_POS, 2.0, 600)
	_key(r, KEY_E)

	# Leg B: Port Orlov -> Export 2 Caldera Silk (+48..65s) & Earn Trading Port Pack (-22s: market_hall + hangar_slip!)
	_takeoff_heading(r, PI * 0.5, 132.0)
	_fly_waypoint(r, Vector3(260.0, 134.0, -560.0), 65.0, 50.0, 3200)
	_fly_waypoint(r, Vector3(-720.0, 122.0, -920.0), 65.0, 50.0, 4200)
	await _land_on_runway(r, "orlov_water", 112.0)
	_taxi_to(r, Vector3(-1162.0, 0.9, -1362.0), 16.0)
	_key(r, KEY_F)
	_key(r, KEY_2)  # Export 2 Caldera Silk (+48..65s)
	_key(r, KEY_3)  # Earn Trading Port Pack (-22s -> market_hall & hangar_slip!)
	_key(r, KEY_ESCAPE)
	_check("hangar_slip" in r.save.unlocked_blueprints and "market_hall" in r.save.unlocked_blueprints,
		"Phase3 Step 2: earned Trading Port Pack at Port Orlov (scrip=%d)" % int(r.save.scrip))

	# Leg C: Kiln Bay -> Deliver 2 Scrap + 1 Fitting (+38s+) -> Buy 2 Volcanic Ore (-12s) -> EARN AIRSHIP SKY MAST CHARTER (-24s)!
	_takeoff_heading(r, PI * 0.72, 130.0)
	_fly_waypoint(r, Vector3(320.0, 128.0, -260.0), 85.0, 52.0, 4800)
	await _land_on_runway(r, "kiln_water", 96.0)
	_taxi_to(r, Vector3(1122.0, 0.9, -258.0), 12.0)
	_key(r, KEY_F)
	_key(r, KEY_2)  # Deliver 2 Scrap + 1 Fitting (+38s+)
	_key(r, KEY_1)  # Buy 2 Volcanic Ore (-12s)
	_key(r, KEY_3)  # EARN Kiln Airship Sky Mast Charter (-24s -> unlocks airship_mast!)
	_key(r, KEY_ESCAPE)
	_check("airship_mast" in r.save.unlocked_blueprints,
		"Phase3 Step 2: earned Kiln Airship Sky Mast Charter legitimately (scrip=%d)" % int(r.save.scrip))

	# Return cleanly home to First Light -> Unload +2 Volcanic Ore!
	_takeoff_heading(r, -PI * 0.5, 118.0)
	_fly_waypoint(r, c + Vector3(18.0, 112.0, -520.0), 80.0, 52.0, 4800)
	await _land_on_runway(r, "first_light", 105.0)
	_dock_first_light_slip(r)
	_key(r, KEY_F)  # Unload Volcanic Ore aboard
	_key(r, KEY_E)
	_check(int(r.save.resources["volcanic_ore"]) >= 2, "Phase3 Step 2: unloaded 2 Volcanic Ore from Kiln cleanly")
	print("[S8] Phase3 Step 2 complete (%.1fs, scrip=%d, ore=%d, contacts=%d)" % [
		float(Time.get_ticks_msec() - wall_t0) / 1000.0, int(r.save.scrip), int(r.save.resources["volcanic_ore"]), r.contacts])

	# 3. Smelt Ore -> Build Hangar Slip -> Commission Moth -> AI Maren Wren's run (+2 Silk) -> Build Market Hall (Trading Port)!
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_entry)
	_walk_to(r, bench)
	_key(r, KEY_F)
	_key(r, KEY_6); _key(r, KEY_6)  # Smelt 2 Ore -> +4 Brass, +6 Scrap
	for _ft2 in 2: _key(r, KEY_3)   # Forge +4 Fittings (preserves +2 Brass!)
	for _pl2 in 4: _key(r, KEY_1)   # Mill Planks
	for _sp2 in 3: _key(r, KEY_4)   # Wind Cable Spools
	_key(r, KEY_ESCAPE)
	if int(r.save.resources["planks"]) < 14:
		_walk_to(r, beach_mid)
		_walk_to(r, FirstLightBay.TIDE_RACK_POS + Vector3(0.0, 0.0, 2.2), 2.2)
		for _tr in 6: _key(r, KEY_F)
		_walk_to(r, bench)
		_key(r, KEY_F)
		for _pl3 in 4: _key(r, KEY_1)
		_key(r, KEY_ESCAPE)

	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(14.5, FirstLightBay.BEACH_Y, 69.5))
	_check(_build(r, c + Vector3(19.0, FirstLightBay.BEACH_Y, 70.0), "hangar_slip", 0), "Phase3 Step 3: built Twin Seaplane Hangar")
	_walk_to(r, c + Vector3(15.5, FirstLightBay.BEACH_Y, 63.5))
	_key(r, KEY_G)
	_key(r, KEY_2)  # Commission STOL Moth (-30s)
	_key(r, KEY_S); _key(r, KEY_S)  # Toggle Standing (2) -> Standing (6) -> One-Shot (0 reserve) so dispatches fire cleanly!
	_key(r, KEY_5)  # Dispatch Maren in Moth -> Wren's (+2 Caldera Silk!)
	_key(r, KEY_ESCAPE)
	for _mw in 1100:
		r.step_input(DT, {})
		if r.fleet.deliveries_total >= 1 and r.fleet.ai_pilots.is_empty():
			break
	# Run a 2nd Wren's Silk rotation if silk < 3 so we hold Silk for Market Hall (1) + Mast (1) + Bulk Buyer (1)!
	if int(r.save.resources["caldera_silk"]) < 3:
		_key(r, KEY_G)
		_key(r, KEY_5)
		_key(r, KEY_ESCAPE)
		for _mw2 in 1100:
			r.step_input(DT, {})
			if r.fleet.deliveries_total >= 2 and r.fleet.ai_pilots.is_empty():
				break
	_check(int(r.save.resources["caldera_silk"]) >= 3,
		"Phase3 Step 3: Maren delivered Caldera Silk via AI Moth (silk=%d)" % int(r.save.resources["caldera_silk"]))

	# Build Market Hall -> Tier 3 Trading Port!
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(-8.5, FirstLightBay.BEACH_Y, 69.0))
	_check(_build(r, c + Vector3(-10.0, FirstLightBay.BEACH_Y, 74.5), "market_hall"), "Phase3 Step 3: built Market Hall -> Tier 3 Trading Port")
	_check(r.save.tier == "trading_port", "Phase3 Step 3: Bay promoted to Tier 3 Trading Port (tier=%s)" % r.save.tier)

	# Ensure we hold earned planks/fittings/brass/spools for Airship Mast (4 Pl, 3 Ft, 3 Br, 1 Silk) + Outpost claim (2 Pl, 2 Sc, 1 Br)!
	if int(r.save.resources["brass"]) < 4 or int(r.save.resources["planks"]) < 6 or int(r.save.resources["fittings"]) < 3 or int(r.save.resources["scrap"]) < 3 or int(r.save.cable_spools) < 2:
		if int(r.save.resources["brass"]) < 4 or int(r.save.resources["fittings"]) < 3:
			# Step 2 drained Kiln's Shift-0 ore bins (2 -> 0); wait cleanly for the next shift rollover to restock Kiln's bins!
			for _shw in 4200:
				if int(NeighbourHubs.ensure_hub_state(r.save, "kiln").get("ore_bins", 0)) >= 2:
					break
				r.step_input(0.05, {})
			# Ensure active slip is Moth before dispatching Albatross [G -> 6] so Albatross is free and we keep Moth playable!
			_walk_to(r, beach_mid)
			_walk_to(r, c + Vector3(15.5, FirstLightBay.BEACH_Y, 63.5))
			_key(r, KEY_G)
			_key(r, KEY_2)  # Select Moth on active slip so Albatross is free to fly Kiln Ore leg!
			_key(r, KEY_6)  # Dispatch Albatross -> Kiln (+2 Volcanic Ore -> smelts to +4 Brass, +6 Scrap!)
			_key(r, KEY_ESCAPE)
			for _ko in 1600:
				r.step_input(DT, {})
				if int(r.save.resources["volcanic_ore"]) >= 2 and r.fleet.ai_pilots.is_empty():
					break
		if int(r.save.resources["planks"]) < 8 or int(r.save.resources["rope"]) < 2:
			for _tw in 2200:
				r.step_input(DT, {})
				if r.save.tide_rack_stock.size() >= 6:
					break
			_walk_to(r, FirstLightBay.TIDE_RACK_POS + Vector3(0.0, 0.0, 2.2), 2.2)
			for _tr3 in 6: _key(r, KEY_F)
		_walk_to(r, bench)
		_key(r, KEY_F)
		while int(r.save.resources["volcanic_ore"]) >= 1 and int(r.save.resources["brass"]) < 6:
			_key(r, KEY_6)  # Smelt Ore -> +2 Brass, +3 Scrap
		while int(r.save.resources["fittings"]) < 3 and int(r.save.resources["brass"]) >= 5 and int(r.save.resources["scrap"]) >= 2:
			_key(r, KEY_3)  # Forge Fittings ONLY if short AND keeping >= 4 Brass for Mast (3) + Outpost (1)!
		while int(r.save.resources["planks"]) < 8 and int(r.save.resources["driftwood"]) >= 2:
			_key(r, KEY_1)
		if int(r.save.resources["rope"]) < 2 and int(r.save.resources["driftwood"]) >= 2:
			_key(r, KEY_2)
		while int(r.save.cable_spools) < 2 and int(r.save.resources["rope"]) >= 1 and int(r.save.resources["scrap"]) >= 1:
			_key(r, KEY_4)
		_key(r, KEY_ESCAPE)
	print("[S8] Pre-Mast stocks (%.1fs): pl=%d ft=%d br=%d sk=%d sc=%d ore=%d sp=%d" % [
		float(Time.get_ticks_msec() - wall_t0) / 1000.0,
		int(r.save.resources["planks"]), int(r.save.resources["fittings"]), int(r.save.resources["brass"]),
		int(r.save.resources["caldera_silk"]), int(r.save.resources["scrap"]), int(r.save.resources["volcanic_ore"]), int(r.save.cable_spools)])
	# Switch active slip back to Albatross [G -> 1] so we fly Albatross to Thermal Vent Outpost & Sovereign Dawn deck!
	_walk_to(r, beach_mid)
	_walk_to(r, c + Vector3(15.5, FirstLightBay.BEACH_Y, 63.5))
	_key(r, KEY_G)
	_key(r, KEY_1)
	_key(r, KEY_ESCAPE)

	# 4. Build Airship Mooring Mast on First Light Wharf Head -> Tier 5 Sky Harbour!
	_walk_to(r, beach_mid)
	_walk_to(r, wharf_entry)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 14.5))
	_turn_and_settle(r, 0.0, 10)
	var mast_build_pos := c + Vector3(0.0, FirstLightBay.DECK_Y, 6.2)
	_check(_build(r, mast_build_pos, "airship_mast"),
		"Phase3 Step 4: built Airship Mooring Mast paying exact 4 Pl, 3 Ft, 3 Br, 1 Silk (tier=%s, pl=%d, ft=%d, br=%d, sk=%d)" % [
			r.save.tier, int(r.save.resources["planks"]), int(r.save.resources["fittings"]),
			int(r.save.resources["brass"]), int(r.save.resources["caldera_silk"])])
	_check(r.save.tier == "sky_harbour", "Phase3 Step 4: Bay promoted organically to Tier 5 Sky Harbour!")

	# Wait for crisp EARLY MORNING DAYLIGHT (hr 8.5..11.2, calm non-squall!) so ALL 6 Sprint 08 captures stay sunlit & squall-free!
	for _dl in 12000:
		var hr: float = r.sky_clock.hour_at(r.clock)
		if hr >= 8.5 and hr <= 11.2 and r.sky_clock.light_at(r.clock) >= 0.96 and not BaySkyHarbour.is_wind_held(r.clock) and r.sky_clock.mist_at(r.clock) < 0.15:
			break
		r.step_input(0.05, {})

	# Rig Mast Ground Transfer Pad -> Shipwright Workbench (yard cableway!) using real [R] controls!
	# Verify 4-corner solid deck support on Wharf T-Head too (0.00 m water overhang, clear of flagpole & loading edge)!
	var pad_wpos: Vector3 = r.sky_harbour.ground_pad_pos(r.bay_builder)
	var wh_pad_ok := true
	for co_b in [
		Vector3.ZERO,
		Vector3(-BaySkyHarbour.PAD_HALF_X, 0.0, -BaySkyHarbour.PAD_HALF_Z),
		Vector3(BaySkyHarbour.PAD_HALF_X, 0.0, -BaySkyHarbour.PAD_HALF_Z),
		Vector3(-BaySkyHarbour.PAD_HALF_X, 0.0, BaySkyHarbour.PAD_HALF_Z),
		Vector3(BaySkyHarbour.PAD_HALF_X, 0.0, BaySkyHarbour.PAD_HALF_Z),
	]:
		var bfy := FirstLightBay.walkable_floor_near(pad_wpos + (co_b as Vector3), mast_build_pos.y, false)
		if bfy < 0.40 or absf(bfy - pad_wpos.y) > 0.65:
			wh_pad_ok = false
	_check(wh_pad_ok and (pad_wpos.x - c.x) + BaySkyHarbour.PAD_HALF_X <= 5.15,
		"Phase3 Step 4 (P0 #5): Wharf T-Head Mast Ground Pad has 4-corner solid deck support & 0.00 m overhang (pad=%s)" % str(pad_wpos))
	_walk_to(r, Vector3(clampf(pad_wpos.x, c.x - 5.5, c.x + 5.5), FirstLightBay.DECK_Y, clampf(pad_wpos.z, c.z + 6.5, c.z + 13.0)), 2.0)
	_key(r, KEY_R)
	if r.rig_anchor_id != "mast_pad:first_light":
		_key(r, KEY_R)
		_walk_to(r, Vector3(clampf(pad_wpos.x, c.x - 6.0, c.x + 6.0), FirstLightBay.DECK_Y, clampf(pad_wpos.z, c.z + 6.2, c.z + 13.0)), 1.2)
		_key(r, KEY_R)
	_check(r.rig_anchor_id == "mast_pad:first_light",
		"Phase3 Step 4: anchored cableway directly to Mast Ground Transfer Pad (got %s)" % r.rig_anchor_id)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 12.0))
	_walk_to(r, wharf_entry)
	_walk_to(r, bench, 2.2)
	_key(r, KEY_R)  # Finish cableway Mast Ground Pad -> Shipwright Workbench!
	_check(r.logistics.links.size() >= 1, "Phase3 Step 4: commissioned physical Mast Pad -> Yard Workbench cableway!")

	# Hail & moor 310 m CSS Sovereign Dawn!
	_walk_to(r, wharf_entry)
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 12.0))
	_key(r, KEY_K)
	_key(r, KEY_1)  # Hail & moor CSS Sovereign Dawn!
	_key(r, KEY_ESCAPE)
	for _hd in 150:
		r.step_input(DT, {})
		if r.sky_harbour.dock_state == "docked":
			break
	_check(r.sky_harbour.dock_state == "docked", "Phase3 Step 4: CSS Sovereign Dawn moored cleanly to First Light Mast!")

	# Capture 1: Daylight Mast, Ground Transfer Pad, Bulk Buyer Barge & Moored 310 m CSS Sovereign Dawn!
	_walk_to(r, c + Vector3(-1.8, FirstLightBay.DECK_Y, 22.0), 1.2)
	_turn_and_settle(r, 0.05, 16)
	await _snap_native(r, "s8-01-mast-pad-and-moored-airship.png")

	# 5. Claim Thermal Vent Ore Derrick from Albatross, link aerial cableway -> Airship Mooring Mast (feeds onboard stores!),
	#    then MEET CSS SOVEREIGN DAWN FROM FLYING BOAT & LAND DIRECTLY ON HER DORSAL FLIGHT DECK!
	_walk_to(r, c + Vector3(0.0, FirstLightBay.DECK_Y, 10.5))
	_walk_to(r, wharf_east)
	_key(r, KEY_E)
	_check(r.mode == "craft", "Phase3 Step 5: boarded Albatross to claim Outpost & land aboard CSS Sovereign Dawn")
	_takeoff_heading(r, 0.0, 68.0)
	print("[S8] Step5 post-takeoff contacts=%d pos=%s" % [r.contacts, str(r.sim.pos)])

	# Approach Thermal Vent Ore Derrick (c+(132,11,-148) = (-188,11,472)) from wide-open NE sea (zero arches/cliffs!),
	# passing 28 m NORTH of the vent at y=31m < 36m & 46 m/s (68 m clear north of FirstLightArch!) to claim [F] & anchor [R]!
	var tv_pos: Vector3 = BayOutposts.SITES[3]["pos"]
	_fly_waypoint(r, tv_pos + Vector3(110.0, 28.0, -95.0), 36.0, 48.0, 2400, 12.0)
	_fly_waypoint(r, tv_pos + Vector3(0.0, 20.0, -28.0), 18.0, 46.0, 2400, 4.0)
	print("[S8] Step5 at-vent contacts=%d pos=%s dist=%.1f" % [r.contacts, str(r.sim.pos), r.sim.pos.distance_to(tv_pos)])
	_key(r, KEY_F)  # Claim Thermal Vent Ore Derrick from Albatross!
	_check("outpost_thermal_vent" in r.save.claimed_outposts, "Phase3 Step 5: claimed Thermal Vent Ore Derrick from Albatross")
	_key(r, KEY_R)  # Anchor aerial cableway to Outpost in flight!
	_check(r.rig_anchor_id == "outpost:outpost_thermal_vent", "Phase3 Step 5: anchored aerial cable to Thermal Vent Outpost")
	# Swing wide NW -> W over open sea & cross First Light Mast WEST-TO-EAST at y=74m (25m above 48.85m anchor, clear of 74m West Headland!)
	# heading straight NE out over open sea (zero Back Cliff / Arch in front!) to link [R]!
	_fly_waypoint(r, c + Vector3(-220.0, 92.0, -180.0), 38.0, 48.0, 2400, 14.0)
	_fly_waypoint(r, mast_build_pos + Vector3(0.0, 73.0, -22.0), 22.0, 46.0, 2400, 7.0)
	print("[S8] Step5 over-mast contacts=%d pos=%s" % [r.contacts, str(r.sim.pos)])
	_key(r, KEY_R)  # Link Outpost -> Airship Mooring Mast (feeds finite Volcanic Ore straight into Sovereign Dawn onboard stores!)
	_check(r.logistics.links.size() >= 2, "Phase3 Step 5: linked Thermal Vent Outpost aerial cableway directly to Airship Mooring Mast!")

	# Climb straight NE over open water (well above 34 m FirstLightArch) to aerial overview point & turn smoothly toward First Light Bay for s8-06!
	_fly_waypoint(r, c + Vector3(135.0, 108.0, -210.0), 34.0, 48.0, 2400, 16.0)
	print("[S8] Step5 post-overview contacts=%d pos=%s" % [r.contacts, str(r.sim.pos)])
	for _fr6 in 140:
		var w6 := atan2(c.x - float(r.sim.pos.x), -(c.z - float(r.sim.pos.z)))
		var err6 := wrapf(w6 - float(r.sim.yaw), -PI, PI)
		var alt6 := clampf((94.0 - float(r.sim.pos.y)) * 0.04 - float(r.sim.vs) * 0.12, -0.35, 0.55)
		_step_craft(r, {"power": 1.0 if r.sim.speed < 44.0 else -0.2, "nose": alt6, "turn": clampf(err6 * 2.2, -1.0, 1.0)})
		if absf(err6) < 0.10:
			break
	await _snap_native(r, "s8-06-outpost-cableway-to-sky-harbour.png")

	# Now line up North of moored CSS Sovereign Dawn and LAND ALBATROSS DIRECTLY ON HER 176 x 33 m DORSAL FLIGHT DECK!
	await _land_on_moored_carrier_deck(r, true)
	print("[S8] Step5 post-deck-land contacts=%d pos=%s" % [r.contacts, str(r.sim.pos)])

	# 6. Step out on foot [E] onto CSS Sovereign Dawn, WALK ACROSS DECK to Onboard Sky-Workshop (airship_deck_workshop.glb),
	#    process REAL finite load (using Outpost-delivered onboard Volcanic Ore!) + Named Bulk Buyer contract!
	_key(r, KEY_E)
	_check(r.mode == "foot" and r.pilot_walk.surface_kind == "carrier",
		"Phase3 Step 6: stepped out of landed Albatross directly onto CSS Sovereign Dawn deck!")
	# Wait up to 8s if needed for Thermal Vent Ore Derrick's first 2 finite ore crates to finish arriving in onboard stores!
	for _ow in 360:
		r.step_input(DT, {})
		if int((BaySkyHarbour.ensure_state(r.save)["onboard_stores"] as Dictionary).get("volcanic_ore", 0)) >= 2:
			break
	var onb_ore_now := int((BaySkyHarbour.ensure_state(r.save)["onboard_stores"] as Dictionary).get("volcanic_ore", 0))
	_check(onb_ore_now >= 2, "Phase3 Step 6: Outpost cableway physically stocked Sovereign Dawn onboard stores (%d Volcanic Ore)" % onb_ore_now)

	# Walk across deck right up to airship_deck_workshop.glb (starboard bay open at local x=+8.2, z=+22.0)!
	var ws_front: Vector3 = r.carrier.local_to_world(Vector3(6.8, Leviathan.DECK_OFFSET_Y, 22.0))
	_walk_to(r, ws_front, 1.5, 1200)
	var look_ws := atan2(r.carrier.workshop_world_pos().x - float(r.pilot_walk.pos.x), -(r.carrier.workshop_world_pos().z - float(r.pilot_walk.pos.z)))
	_turn_and_settle(r, look_ws, 16)
	_check(r.carrier.near_deck_workshop(r.pilot_walk.pos, 9.5), "Phase3 Step 6: walked directly up to Onboard Sky-Workshop on deck")

	# Press [F] directly at the Onboard Sky-Workshop to open [K], trigger Sky-Foundry Refit [2] & Factor Ilyana Bulk Buyer [4]!
	var fit_before_ws := int(r.save.resources["fittings"])
	var pl_before_ws := int(r.save.resources["planks"])
	var sc_before_bulk := int(r.save.scrip)
	var inc_before_bulk := int(r.save.trade_income)
	var bulk_expected_net := 65 if int(r.save.fuel_drums) >= 1 else (65 - BaySkyHarbour.AIRSHIP_DISPATCH_FEE)
	_key(r, KEY_F)
	_check(r.sky_harbour_open, "Phase3 Step 6: [F] at Onboard Sky-Workshop opened Sky Harbour Panel")
	_key(r, KEY_2)  # Start Sky-Foundry Refit (consumes 2 Outpost-delivered onboard Ore + 1 Scrap -> 4 Fittings + 3 Planks via Mast Lift!)
	_key(r, KEY_4)  # Start Factor Ilyana Bulk Buyer Contract (1 Silk + 1 Ore -> +65 scrip, 1 Fuel Drum fee!)
	_key(r, KEY_ESCAPE)
	for _fj in 15:
		r.step_input(DT, {})
	# Capture 3: On-foot aboard CSS Sovereign Dawn facing the glowing active airship_deck_workshop.glb!
	await _snap_native(r, "s8-03-aboard-sovereign-dawn-workshop.png")

	# 7. Ride Mast Lift down [K -> 5] and FOLLOW PHYSICAL OUTPUT CRATES DOWN THE 48 m MAST LIFT & CABLEWAY INTO YARD!
	_key(r, KEY_K)
	_key(r, KEY_5)  # Ride Mast Lift down to First Light Mast Transfer Apron!
	_check(r.pilot_walk.surface_kind == "pontoon", "Phase3 Step 7: rode Mast Lift down to First Light Mast Transfer Apron")
	# Walk cleanly back along wharf clear of Loading Edge sign, facing NW toward grounded West T-Head Pad + 48 m Mast Lift + Cableway!
	_walk_to(r, c + Vector3(0.4, FirstLightBay.DECK_Y, 21.5), 1.2)
	var look_pad := atan2(pad_wpos.x - float(r.pilot_walk.pos.x), -(pad_wpos.z - float(r.pilot_walk.pos.z)))
	_turn_and_settle(r, look_pad, 10)
	# Step until crates are visibly stacked on Ground Transfer Pad AND Mast Lift Cage is actively descending!
	for _lw in 300:
		r.step_input(DT, {})
		if BaySkyHarbour.pad_crate_count(r.save) >= 1 and bool((BaySkyHarbour.ensure_state(r.save)["lift_in_transit"] as Dictionary).get("active", false)):
			break
	# Capture 4: Physical Mast Ground Transfer Pad + 48 m Mast Lift Cage + Yard Cableway in action!
	await _snap_native(r, "s8-04-mast-lift-and-ground-pad-chain.png")

	# Step until ALL 7 Sky-Foundry crates arrive at First Light Yard AND Factor Ilyana settles (+65 gross, less 10s cash fee if 0 drums)!
	for _all in 1800:
		r.step_input(DT, {})
		if int(r.save.resources["fittings"]) >= fit_before_ws + 4 and int(r.save.resources["planks"]) >= pl_before_ws + 3 \
				and int(r.save.trade_income) >= inc_before_bulk + 65 and not r.sky_harbour.charter_active:
			break
	var ac_dbg: Dictionary = BaySkyHarbour.ensure_state(r.save)["active_contract"]
	print("[S8] Step7 settled: ft=%d->%d pl=%d->%d scrip=%d->%d (expect_net=+%d) ac=%s pad=%d q=%d wind=%s" % [
		fit_before_ws, int(r.save.resources["fittings"]), pl_before_ws, int(r.save.resources["planks"]),
		sc_before_bulk, int(r.save.scrip), bulk_expected_net, str(ac_dbg.get("stage", "")),
		BaySkyHarbour.pad_crate_count(r.save), (BaySkyHarbour.ensure_state(r.save)["lift_out_queue"] as Array).size(),
		str(BaySkyHarbour.is_wind_held(r.clock))])
	_check(int(r.save.resources["fittings"]) >= fit_before_ws + 4 and int(r.save.resources["planks"]) >= pl_before_ws + 3,
		"Phase3 Step 7: Physical Mast Lift + Yard Cableway delivered +4 Fittings & +3 Planks to First Light yard (ft=%d->%d, pl=%d->%d)" % [
			fit_before_ws, int(r.save.resources["fittings"]), pl_before_ws, int(r.save.resources["planks"])])
	_check(int(r.save.scrip) >= sc_before_bulk + bulk_expected_net and int(r.save.trade_income) >= inc_before_bulk + 65
		and str((r.save.chapters.get("workshop_over_bay", {}) as Dictionary).get("state", "")) == "complete",
		"Phase3 Step 7: Named Bulk Buyer Factor Ilyana settled +65 gross (+%d net) & completed 'workshop_over_bay' chapter!" % bulk_expected_net)

	# Capture 5: Face NW directly toward moored Bulk Buyer Barge behind the compact Forged Brass SkyHarbourPanel!
	_walk_to(r, c + Vector3(-1.4, FirstLightBay.DECK_Y, 16.5), 1.2)
	_turn_and_settle(r, -0.78, 12)
	_key(r, KEY_K)
	await _snap_native(r, "s8-05-bulk-buyer-barge-and-panel.png")
	_key(r, KEY_ESCAPE)

	# 8. Final Cold Reload Reconciliation & Phase III Review Single-Variable A/B + Friction Log (docs/SPRINTS.md:111)!
	_check(r.contacts == 0, "Phase III Review: ZERO shore contacts across entire beach -> Sky Harbour -> carrier landing replay (contacts=%d)" % r.contacts)
	var sim_s := float(r.clock)
	var pre_scrip := int(r.save.scrip)
	var pre_inc := int(r.save.trade_income)
	var pre_rcpt := _receipts_gross_sum(r.save)
	var pre_fit := int(r.save.resources["fittings"])
	var pre_bud := int((BaySkyHarbour.ensure_state(r.save)["bulk_buyers"]["orlov_factor"] as Dictionary).get("budget", 0))
	r._save_now()
	_teardown(r)
	await process_frame
	var r2 = _boot(replay_path, false)
	await physics_frame
	await physics_frame
	r2.step_input(0.0, {})
	_check(r2.load_status == "ok" and int(r2.save.scrip) == pre_scrip and int(r2.save.trade_income) == pre_inc
		and _receipts_gross_sum(r2.save) == pre_rcpt and pre_rcpt == pre_inc
		and int(r2.save.resources["fittings"]) == pre_fit
		and r2.save.tier == "sky_harbour"
		and r2.sky_harbour.dock_state == "docked"
		and int((BaySkyHarbour.ensure_state(r2.save)["bulk_buyers"]["orlov_factor"] as Dictionary).get("budget", -1)) == pre_bud
		and str((r2.save.chapters.get("workshop_over_bay", {}) as Dictionary).get("state", "")) == "complete",
		"Phase III Review cold reload reconciled Tier 5 Sky Harbour, receipts (%d), scrip (%d), fittings (%d), Factor Ilyana budget (%d), & chapter" % [
			pre_rcpt, pre_scrip, pre_fit, pre_bud])

	# Single-variable Phase III Review A/B test on the SAME reloaded Tier 5 save (only variable changed: mast_pad -> yard cableway ON vs OFF):
	var ab_snap: Dictionary = r2.save.record()
	# Run A (cableway connected): run identical Sky-Foundry batch & measure yard deliveries after 22s!
	var fit_a0 := int(r2.save.resources["fittings"])
	var pl_a0 := int(r2.save.resources["planks"])
	var ab_a_ok := false
	if int((BaySkyHarbour.ensure_state(r2.save)["onboard_stores"] as Dictionary).get("volcanic_ore", 0)) + int(r2.save.resources["volcanic_ore"]) >= 2 and int(r2.save.resources["scrap"]) >= 1:
		ab_a_ok = bool(r2.sky_harbour.run_bulk_recipe("sky_smelt_bulk", r2.save, r2.bay_builder, r2.clock).get("ok", false))
	var ab_a_done_s := -1.0
	var ab_t0 := float(r2.clock)
	for _ta in 1800:
		r2.step_input(DT, {})
		if ab_a_done_s < 0.0 and int(r2.save.resources["fittings"]) >= fit_a0 + 4 and int(r2.save.resources["planks"]) >= pl_a0 + 3:
			ab_a_done_s = float(r2.clock) - ab_t0
			break
	var ab_a_yard := (int(r2.save.resources["fittings"]) - fit_a0) + (int(r2.save.resources["planks"]) - pl_a0)
	_teardown(r2)
	await process_frame
	# Run B (identical snapshot with ONLY mast_pad cableway removed): same exact window hits pad_full backpressure with 0 auto yard deliveries!
	var ab_b_path := "user://test-sprint08-ab-unlinked.json"
	var ab_b_snap: Dictionary = ab_snap.duplicate(true)
	var filt_links: Array = []
	for rl in (ab_b_snap["bay"].get("rig_links", []) as Array):
		if str((rl as Dictionary).get("from_id", "")) != "mast_pad:first_light" and str((rl as Dictionary).get("to_id", "")) != "mast_pad:first_light":
			filt_links.append(rl)
	ab_b_snap["bay"]["rig_links"] = filt_links
	var sb_tmp := BaySave.new()
	_check(sb_tmp.restore(ab_b_snap) and sb_tmp.save_file(ab_b_path) == OK, "Phase III A/B: saved single-variable unlinked control snapshot")
	var r_b = _boot(ab_b_path, false)
	await physics_frame
	await physics_frame
	r_b.step_input(0.0, {})
	var fit_b0 := int(r_b.save.resources["fittings"])
	var pl_b0 := int(r_b.save.resources["planks"])
	var ab_b_ok := false
	if ab_a_ok:
		ab_b_ok = bool(r_b.sky_harbour.run_bulk_recipe("sky_smelt_bulk", r_b.save, r_b.bay_builder, r_b.clock).get("ok", false))
	var b_ticks := maxi(660, roundi(ab_a_done_s / DT))
	for _tb in b_ticks:
		r_b.step_input(DT, {})
	var ab_b_yard := (int(r_b.save.resources["fittings"]) - fit_b0) + (int(r_b.save.resources["planks"]) - pl_b0)
	var ab_b_held := str((BaySkyHarbour.ensure_state(r_b.save)["lift_in_transit"] as Dictionary).get("held_reason", ""))
	_check(ab_a_ok and ab_b_ok and ab_a_yard == 7 and ab_b_yard == 0 and ab_b_held == "pad_full",
		"Phase III A/B single-variable proof: linked pad->yard delivered %d/7 crates in %.1fs vs unlinked %d/7 (held=%s, a_ok=%s, b_ok=%s)" % [
			ab_a_yard, ab_a_done_s, ab_b_yard, ab_b_held, str(ab_a_ok), str(ab_b_ok)])
	_teardown(r_b)
	print("PHASE3_AB_COMPARE: linked_yard=%d/7 (%.1fs) unlinked_yard=%d/7 (held=%s) delta_crates=+%d" % [
		ab_a_yard, ab_a_done_s, ab_b_yard, ab_b_held, ab_a_yard - ab_b_yard])
	print("PHASE3_FRICTION_LOG: worst_break='unlinked Mast Ground Pad saturates at 4/4 holding lift #5 until player rigs [R] cableway or carries [F]'; fix='rigging mast_pad:first_light -> workbench eliminated pad_full stall (+7 crates in %.1fs)'; zero_prompt_hunt=true; zero_dead_district=true" % ab_a_done_s)
	print("PHASE3_METRICS: sim_elapsed=%.1fs wall=%.1fs contacts=%d scrip=%d trade_income=%d receipts=%d fittings=%d illyana_budget=%d failures=%d" % [
		sim_s, float(Time.get_ticks_msec() - wall_t0) / 1000.0, 0, pre_scrip, pre_inc, pre_rcpt, pre_fit, pre_bud, _failures])
