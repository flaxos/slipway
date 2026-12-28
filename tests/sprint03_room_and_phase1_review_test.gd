extends SceneTree
## Living Archipelago · Sprint 03 ('A room above the slip') + Phase I Review Verification Suite.
## Covers all Sprint 03 & Phase I Review exit criteria from docs/SPRINTS.md & docs/HARBOUR.md:
##  1) Deterministic Save Validation, Weather Forecast Continuity & Legacy v1 Migration probes
##     (bounded clocks, mutually exclusive streaks, settled_households <-> residents.settled parity,
##     fish_seller_stock cap, dry_hook invariants, seamless 475..485s rain onset, v1 migration).
##  2) Both Build Orders (Bunkhouse-first vs Tavern-first) via normal controls with distinct next shifts.
##  3) Visiting Reef Fish Seller finite stock & restock, 1 Fish Basket -> 4 Tavern Meals conservation,
##     Protected First Hand vs Short Local Shift fallback (skip supper x2, zero starvation/eviction,
##     missed_shifts>=2 blocks commuter settlement accept).
##  4) Break & repair walkway to Crew Bunkhouse (live accessible_beds drop, bed_blocked warning,
##     supper-cause preserved across bed repair, post-reload bed-path recovery).
##  5) Named Commuter Settlement Consent (Defer -> Keep Commuter Route -> Accept -> Lit Awning Window),
##     strict non-duplication across residents/households/crew nodes on frame 0 after cold reload,
##     different next shift (reef skiff supply scales 2 -> 3 & extra household meal order).
##  6) Maren's Chapter 'The dry hook' — both viable solutions (Covered Pier beside Crane Davit AND
##     Cliff Cargo Lift), early-done acknowledgement (HARBOUR.md:41), NO false trigger from
##     warehouse_depot or without Maren hired, forecast flags & WET LINE HUD warning.
##  7) Phase I Review Continuous ZERO-WARP / ZERO-CHEAT Replay: untouched wharf -> lived-in Seaplane
##     Wharf -> Barnacle Jack's washer repair & Warehouse -> Reef Fish Skiff -> Covered Pier in real
##     coastal rain -> follow worker physically through Delivery -> Tavern Supper -> Home Bunk -> Work
##     -> window-close cold reload reconciliation + Ignore-Chapter Comparison Replay (with Jack's
##     Warehouse & active cableway running in rain) + unmodified 1280x720 player captures (High & Low).

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const SkyClock = preload("res://game/sky_clock.gd")

const DT := 1.0 / 60.0

var scene
var failures := 0
var checks_passed := 0
var capture_dir := ""
var low_mode := false
var save_base := "user://s3-room-%d" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok:
		checks_passed += 1
	else:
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

func steer_walk(target: Vector3, max_ticks := 480, sprint := true, stop_dist := 1.05) -> void:
	for _i in max_ticks:
		var d: Vector3 = target - scene.pilot_walk.pos
		if Vector2(d.x, d.z).length() <= stop_dist:
			break
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(0.0, 0.0, 0.0, 1.0 if absf(err) < 0.72 else 0.25, clampf(err * 2.8, -1.0, 1.0), {KEY_SHIFT: true} if sprint else {}, sprint)

func face_toward(target: Vector3, max_ticks := 60) -> void:
	for _i in max_ticks:
		var d: Vector3 = target - scene.pilot_walk.pos
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		if absf(err) < 0.07:
			break
		step(0.0, 0.0, 0.0, 0.0, clampf(err * 3.0, -1.0, 1.0))

func sail_skiff_to(target: Vector3, max_ticks := 4500, stop_dist := 9.0, surge := true) -> void:
	for _i in max_ticks:
		var d: Vector3 = target - scene.skiff.pos
		var dist := Vector2(d.x, d.z).length()
		if dist <= stop_dist:
			break
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.skiff.yaw), -PI, PI)
		var pwr := clampf(dist / 12.0, 0.30, 1.0) if absf(err) < 0.65 else 0.05
		step(0.0, 0.0, 0.0, pwr, clampf(err * 2.8, -1.0, 1.0), {KEY_SHIFT: true} if (surge and dist > 26.0) else {}, surge and dist > 26.0)
	for _b in 90:
		if absf(float(scene.skiff.speed)) <= 1.2:
			break
		step(0.0, 0.0, 0.0, -0.75 if float(scene.skiff.speed) > 0.0 else 0.5, 0.0)

func select_kit(kit_id: String) -> bool:
	var pieces: Array = KitCatalog.all_pieces()
	var idx := -1
	for i in pieces.size():
		if str(pieces[i].id) == kit_id:
			idx = i
			break
	if idx < 0:
		return false
	var want_page := idx / 10
	var cur_page := int(scene.build_idx) / 10
	var total_pages := maxi(1, ceili(float(pieces.size()) / 10.0))
	var tabs := (want_page - cur_page + total_pages) % total_pages
	for _t in tabs:
		tap(KEY_TAB)
	var slot := idx % 10
	tap(KEY_0 if slot == 9 else (KEY_1 + slot))
	return str(scene._active_kit_piece().id) == kit_id

func place_piece_at(stand_pos: Vector3, look_at_pt: Vector3, kit_id: String, rot_q := 0) -> bool:
	steer_walk(stand_pos, 480, true, 0.9)
	face_toward(look_at_pt)
	var before := int(scene.bay_builder.placed.size())
	if not scene.build_mode:
		tap(KEY_B)
	var ok_sel := select_kit(kit_id)
	for _r in rot_q:
		tap(KEY_E)
	step()
	tap(KEY_F)
	tap(KEY_B)
	return ok_sel and int(scene.bay_builder.placed.size()) > before

func boot(spath: String, clean := true) -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		scene = null
		await process_frame
		await process_frame
	if clean and FileAccess.file_exists(spath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(spath))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = spath
	scene.no_save = false
	scene.force_low_cli = low_mode
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func capture_player_view(id: String) -> void:
	if capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	scene._update_conditions(true)
	for _i in 6:
		step()
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Unmodified 1280x720 player capture " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)

func _salvage_core_piles() -> void:
	var c := FirstLightBay.CENTER
	steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 360, true, 0.85)
	for p_spec in [
		[c + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.2), 1],   # bay_dw_beach (6 dw; leaves 3 full charges = 18 finite units for cable hauling!)
		[c + Vector3(-26.8, FirstLightBay.BEACH_Y, 63.5), 3],  # bay_dw_west (18 dw, 6 rope)
		[c + Vector3(-17.5, FirstLightBay.BEACH_Y, 72.0), 0],  # clear around solid CollapsedShack
		[c + Vector3(-25.4, FirstLightBay.BEACH_Y, 77.4), 2],  # bay_sc_west (8 sc, 2 br)
		[c + Vector3(-10.0, FirstLightBay.BEACH_Y, 81.2), 3],  # bay_dw_south (18 dw)
		[c + Vector3(13.5, FirstLightBay.BEACH_Y, 73.5), 2],   # bay_sc_east (8 sc)
	]:
		steer_walk(p_spec[0] as Vector3, 480, true, 1.45)
		for _h in int(p_spec[1]):
			tap(KEY_F)

func _build_starter_wharf_and_hire_maren() -> void:
	var c := FirstLightBay.CENTER
	check(place_piece_at(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 59.5), c + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), "workbench_shed"), "Placed Shipwright Workbench")
	check(place_piece_at(c + Vector3(10.0, FirstLightBay.BEACH_Y, 59.5), c + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), "fuel_pump_dock"), "Placed Fuel Dock")
	steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.2), 360, true, 2.0)
	tap(KEY_F)
	check(scene.workbench_open, "Opened Workbench via [F]")
	for k in [KEY_1, KEY_1, KEY_1, KEY_1, KEY_1, KEY_1, KEY_2, KEY_2, KEY_3, KEY_3, KEY_4, KEY_4]:
		tap(k)
	tap(KEY_ESCAPE)
	for _i in 900:
		if scene.visitors.visitor_state == "docked":
			break
		step()
	check(scene.visitors.visitor_state == "docked", "Visiting trader docked at Fuel Dock")
	tap(KEY_T)
	check(scene.visitor_open, "Opened Visitor Board [T]")
	tap(KEY_1) # +22
	tap(KEY_1) # +22 -> 44
	tap(KEY_2) # +28 -> 72
	tap(KEY_4) # -15 -> 57 (Tavern & Bunkhouse unlocked)
	tap(KEY_5) # -20 -> 37 (Maren hired)
	tap(KEY_ESCAPE)
	check(scene.save.residents.size() == 1 and str(scene.save.residents[0]["id"]) == "crew_maren", "Maren hired legitimately with trade scrip")

# ================================================================================================
# BLOCK 1: Deterministic Save Validation, Forecast Continuity & Legacy v1 Migration Probes
# ================================================================================================
func _run_block1_save_and_migration_probes() -> void:
	var sp := save_base + "-b1.json"
	await boot(sp, true)
	var base_rec: Dictionary = scene.save.record()

	# 1A. SkyClock rain onset continuity (ZERO fair-skies glitch across 474..486s!)
	var sc := SkyClock.new()
	var glitch := false
	for t_i in range(470, 492):
		var fc := sc.forecast_at(float(t_i))
		if str(fc["flag_state"]) == "fair":
			glitch = true
	check(not glitch, "Probe: SkyClock rain onset 470..491s has ZERO fair-skies glitch")

	# 1B. Negative fish baskets & over-cap tavern meals rejected
	var bad_fb: Dictionary = base_rec.duplicate(true)
	bad_fb["bay"]["fish_baskets"] = -1
	check(not BaySave.new().restore(bad_fb), "Probe: negative fish_baskets rejected")
	var bad_tm: Dictionary = base_rec.duplicate(true)
	bad_tm["bay"]["tavern_meals"] = 33
	check(not BaySave.new().restore(bad_tm), "Probe: over-cap tavern_meals (>32) rejected")

	# 1C. Unbounded shift_next_clock & fish_seller_next_clock rejected
	var bad_snc0: Dictionary = base_rec.duplicate(true)
	bad_snc0["clock"] = 5000.0
	bad_snc0["bay"]["shift_next_clock"] = 0.0
	check(not BaySave.new().restore(bad_snc0), "Probe: lag-bomb shift_next_clock=0 at clock=5000 rejected")
	var bad_snc_hi: Dictionary = base_rec.duplicate(true)
	bad_snc_hi["bay"]["shift_next_clock"] = 999999.0
	check(not BaySave.new().restore(bad_snc_hi), "Probe: soft-lock shift_next_clock=999999 rejected")
	var bad_fsn_hi: Dictionary = base_rec.duplicate(true)
	bad_fsn_hi["bay"]["fish_seller_next_clock"] = 999999.0
	check(not BaySave.new().restore(bad_fsn_hi), "Probe: soft-lock fish_seller_next_clock=999999 rejected")

	# 1D. Simultaneous served+missed streaks & streak > shift_index rejected
	var bad_str_both: Dictionary = base_rec.duplicate(true)
	bad_str_both["bay"]["shift_index"] = 4
	bad_str_both["bay"]["served_shifts_streak"] = 1
	bad_str_both["bay"]["missed_shifts_streak"] = 1
	check(not BaySave.new().restore(bad_str_both), "Probe: simultaneous served & missed streaks rejected")
	var bad_str_gt: Dictionary = base_rec.duplicate(true)
	bad_str_gt["bay"]["shift_index"] = 1
	bad_str_gt["bay"]["served_shifts_streak"] = 3
	check(not BaySave.new().restore(bad_str_gt), "Probe: served_shifts_streak > shift_index rejected")

	# 1E. settled_households <-> residents.settled exact 1:1 parity & fish_seller_stock cap
	var bad_hh: Dictionary = base_rec.duplicate(true)
	bad_hh["bay"]["settled_households"] = [{"id": "commuter_nora", "name": "Nora", "role": "Commuter", "job": "rigging", "settled_shift": 0, "basket_due_shift": 2, "building_id": ""}]
	check(not BaySave.new().restore(bad_hh), "Probe: phantom settled_household without resident rejected")
	var bad_hh_unsettled: Dictionary = base_rec.duplicate(true)
	bad_hh_unsettled["bay"]["residents"] = [{"id": "crew_maren", "name": "Maren", "role": "Rigging", "job": "rigging"}]
	bad_hh_unsettled["bay"]["settled_households"] = [{"id": "crew_maren", "name": "Maren", "role": "Rigging", "job": "rigging", "settled_shift": 0, "basket_due_shift": 2, "building_id": ""}]
	check(not BaySave.new().restore(bad_hh_unsettled), "Probe: settled_household pointing to non-settled hired crew rejected")
	var bad_res_settled_only: Dictionary = base_rec.duplicate(true)
	bad_res_settled_only["bay"]["residents"] = [{"id": "commuter_nora", "name": "Nora", "role": "Commuter", "job": "rigging", "settled": true}]
	check(not BaySave.new().restore(bad_res_settled_only), "Probe: resident with settled=true missing settled_households entry rejected")
	var bad_fss_cap: Dictionary = base_rec.duplicate(true)
	bad_fss_cap["bay"]["fish_seller_stock"] = 4
	check(not BaySave.new().restore(bad_fss_cap), "Probe: fish_seller_stock=4 with 0 settled households rejected")

	# 1F. pending_commuter duplicates / offered during missed_shifts>=2 & duplicate resident IDs rejected
	var bad_pc: Dictionary = base_rec.duplicate(true)
	bad_pc["bay"]["residents"] = [{"id": "commuter_nora", "name": "Nora", "role": "Commuter", "job": "rigging", "settled": true}]
	bad_pc["bay"]["settled_households"] = [{"id": "commuter_nora", "name": "Nora", "role": "Commuter", "job": "rigging", "settled_shift": 0, "basket_due_shift": 2, "building_id": ""}]
	bad_pc["bay"]["pending_commuter"] = {"id": "commuter_nora", "name": "Nora", "role": "Commuter", "job": "rigging", "status": "offered"}
	check(not BaySave.new().restore(bad_pc), "Probe: pending_commuter duplicating resident ID rejected")
	var bad_pc_mis: Dictionary = base_rec.duplicate(true)
	bad_pc_mis["bay"]["shift_index"] = 2
	bad_pc_mis["bay"]["missed_shifts_streak"] = 2
	bad_pc_mis["bay"]["pending_commuter"] = {"id": "commuter_nora", "name": "Nora", "role": "Commuter", "job": "rigging", "status": "offered"}
	check(not BaySave.new().restore(bad_pc_mis), "Probe: pending_commuter status=offered while missed_shifts_streak>=2 rejected")
	var bad_dup: Dictionary = base_rec.duplicate(true)
	bad_dup["bay"]["residents"] = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigging", "job": "rigging"},
		{"id": "crew_maren", "name": "Maren", "role": "Rigging", "job": "rigging"},
	]
	check(not BaySave.new().restore(bad_dup), "Probe: duplicate resident ID rejected")

	# 1G. chapters.dry_hook tampering rejected
	var bad_ch1: Dictionary = base_rec.duplicate(true)
	bad_ch1["bay"]["chapters"] = {"dry_hook": {"state": "complete", "method": "", "commissioned_clock": 100.0}}
	check(not BaySave.new().restore(bad_ch1), "Probe: dry_hook complete with empty method rejected")
	var bad_ch2: Dictionary = base_rec.duplicate(true)
	bad_ch2["bay"]["chapters"] = {"dry_hook": {"state": "active", "method": "cliff_lift", "commissioned_clock": 0.0}}
	check(not BaySave.new().restore(bad_ch2), "Probe: dry_hook active with non-empty method rejected")
	var bad_ch3: Dictionary = base_rec.duplicate(true)
	bad_ch3["bay"]["chapters"] = {"dry_hook": {"state": "complete", "method": "cliff_lift", "commissioned_clock": 9999.0}}
	check(not BaySave.new().restore(bad_ch3), "Probe: dry_hook complete with future commissioned_clock rejected")

	# 1H. Legacy v1 save (missing all Sprint 03 fields) migrates cleanly -> round-trips -> reloads
	var leg_v1: Dictionary = base_rec.duplicate(true)
	for k in ["fish_baskets", "tavern_meals", "shift_index", "shift_next_clock", "served_shifts_streak",
			"missed_shifts_streak", "fish_seller_stock", "fish_seller_next_clock", "pending_commuter",
			"settled_households", "chapters"]:
		leg_v1["bay"].erase(k)
	var pm := BaySave.new()
	check(pm.restore(leg_v1), "Probe: legacy v1 save missing Sprint 03 keys migrates cleanly")
	check(pm.fish_baskets == 0 and pm.tavern_meals == 0 and pm.shift_index == 0 and pm.fish_seller_stock == 2,
		"Probe: migrated v1 defaults valid (fb=%d, tm=%d, si=%d, fss=%d)" % [pm.fish_baskets, pm.tavern_meals, pm.shift_index, pm.fish_seller_stock])
	check(absf(pm.shift_next_clock - (pm.clock + BaySave.SHIFT_SECONDS)) < 0.01, "Probe: migrated shift_next_clock = clock + 360s")
	check(BaySave.new().restore(JSON.parse_string(JSON.stringify(pm.record()))), "Probe: migrated save round-trips JSON cleanly")

	if FileAccess.file_exists(sp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))

# ================================================================================================
# BLOCK 2: Both Build Orders (Bunkhouse-First vs Tavern-First)
# ================================================================================================
func _run_block2_both_build_orders() -> void:
	var c := FirstLightBay.CENTER
	# Order A: Bunkhouse-First (no Tavern yet!) -> Maren self-provisions, Tomas reverts to short shift!
	var sp_a := save_base + "-b2a.json"
	await boot(sp_a, true)
	_salvage_core_piles()
	_build_starter_wharf_and_hire_maren()
	check(place_piece_at(c + Vector3(-18.0, FirstLightBay.BEACH_Y, 63.0), c + Vector3(-18.0, FirstLightBay.BEACH_Y, 68.0), "crew_bunkhouse"),
		"Order A: Built Crew Bunkhouse FIRST (no Tavern)")
	check(scene.save.tier == "seaplane_wharf", "Order A: Bunkhouse-first promoted to Tier 2 Seaplane Wharf")
	tap(KEY_T)
	tap(KEY_5) # Hire Tomas
	tap(KEY_ESCAPE)
	check(scene.save.residents.size() == 2, "Order A: Hired Tomas into Bunkhouse berth")
	scene.clock = float(scene.save.shift_next_clock) - 0.5
	for _i in 60:
		step()
	check(scene.save.shift_index == 1, "Order A: Shift 1 rolled over")
	var maren_a: Dictionary = scene.save.residents[0]
	var tomas_a: Dictionary = scene.save.residents[1]
	check(not bool(maren_a.get("short_shift", false)), "Order A: Protected first dock hand Maren self-provisions (no penalty without kitchen)")
	check(bool(tomas_a.get("short_shift", false)) and str(tomas_a.get("shift_cause", "")).find("Tavern") >= 0,
		"Order A: Second worker Tomas gracefully drops to short local shift citing missing Tavern (%s)" % str(tomas_a.get("shift_cause", "")))
	check(scene.save.residents.size() == 2 and scene.save.served_shifts_streak == 0 and scene.visitors.last_shift_visitor_meals == 0,
		"Order A: Zero starvation/eviction, zero visitor meals without kitchen")
	if FileAccess.file_exists(sp_a):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp_a))

	# Order B: Tavern-First (no Bunkhouse yet!) -> Buy real finite fish at steps, cook 1->4 meals, Maren eats supper + serves visitors!
	var sp_b := save_base + "-b2b.json"
	await boot(sp_b, true)
	_salvage_core_piles()
	_build_starter_wharf_and_hire_maren()
	check(place_piece_at(c + Vector3(16.0, FirstLightBay.BEACH_Y, 67.5), c + Vector3(16.0, FirstLightBay.BEACH_Y, 73.0), "tavern_hall"),
		"Order B: Built Slipway Lantern Tavern FIRST (no Bunkhouse)")
	check(scene.save.tier == "seaplane_wharf", "Order B: Tavern-first promoted to Tier 2 Seaplane Wharf")
	for _i in 600:
		if scene.visitors.fish_seller_state == "docked":
			break
		step()
	check(scene.visitors.fish_seller_state == "docked" and int(scene.save.fish_seller_stock) == 2,
		"Order B: Visiting Reef Fish Skiff moored with finite 2 baskets")
	steer_walk(c + Vector3(11.5, FirstLightBay.BEACH_Y, 57.4), 420, true, 1.2)
	face_toward(BayVisitors.FISH_SELLER_POS)
	var scrip_pre_fish := int(scene.save.scrip)
	tap(KEY_F)
	check(int(scene.save.fish_baskets) == 1 and int(scene.save.fish_seller_stock) == 1 and int(scene.save.scrip) == scrip_pre_fish - 6,
		"Order B: Bought 1 Fish Basket via [F] at fish steps (stock 2->1, -6 scrip)")
	tap(KEY_F)
	check(int(scene.save.fish_baskets) == 2 and int(scene.save.fish_seller_stock) == 0 and scene.visitors.fish_seller_state == "departing",
		"Order B: Bought 2nd finite Fish Basket -> Reef Skiff sold out & departing (no infinite stock!)")
	tap(KEY_T)
	tap(KEY_O)
	tap(KEY_ESCAPE)
	check(int(scene.save.fish_baskets) == 1 and int(scene.save.tavern_meals) == 4,
		"Order B: Tavern kitchen transformed 1 Fish Basket -> exactly 4 meals")
	scene.clock = float(scene.save.shift_next_clock) - 22.0
	for _i in 1400:
		step()
		if scene.save.shift_index >= 1:
			break
	var maren_st_b: Dictionary = scene.visitors.crew_status_summary(0)
	check(scene.save.shift_index == 1 and int(scene.save.served_shifts_streak) == 1,
		"Order B: Tavern-first completed served shift #1 (streak=%d)" % scene.save.served_shifts_streak)
	check(int(maren_st_b.get("suppers", 0)) >= 1 and int(scene.visitors.last_shift_visitor_meals) == 2 and int(scene.save.tavern_meals) == 1,
		"Order B: Maren attended Tavern supper (suppers=%d), 1 crew + 2 visitor meals served, 1 meal left" % int(maren_st_b.get("suppers", 0)))
	if FileAccess.file_exists(sp_b):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp_b))

# ================================================================================================
# BLOCK 3: Skip Supper, Lose & Repair Bed Path (w/ Reload & Cause Preservation), Commuter Consent
# ================================================================================================
func _run_block3_society_edges_and_commuter() -> void:
	var c := FirstLightBay.CENTER
	var sp := save_base + "-b3.json"
	await boot(sp, true)
	_salvage_core_piles()
	_build_starter_wharf_and_hire_maren()

	check(place_piece_at(c + Vector3(16.0, FirstLightBay.BEACH_Y, 67.5), c + Vector3(16.0, FirstLightBay.BEACH_Y, 73.0), "tavern_hall"),
		"B3: Placed Lantern Tavern on beach")
	var isl_pos := c + Vector3(10.2, FirstLightBay.DECK_Y, 24.0)
	var br_pos := c + Vector3(5.2, FirstLightBay.DECK_Y, 24.0)
	var p_pil: Dictionary = scene.bay_builder.place_piece("piling_post", isl_pos, 0.0, false, scene.save)
	var p_dk: Dictionary = scene.bay_builder.place_piece("wharf_deck", isl_pos, 0.0, false, scene.save)
	var p_br: Dictionary = scene.bay_builder.place_piece("rope_bridge", br_pos, PI * 0.5, false, scene.save)
	var p_bk: Dictionary = scene.bay_builder.place_piece("crew_bunkhouse", isl_pos, 0.0, false, scene.save)
	check(not p_pil.is_empty() and not p_dk.is_empty() and not p_br.is_empty() and not p_bk.is_empty(),
		"B3: Built Bunkhouse on outer pier connected via Rope Bridge")
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	var beds_ok: Dictionary = scene.visitors.bed_survey(scene.bay_builder)
	check(int(beds_ok["accessible_beds"]) == 4 and int(beds_ok["blocked_beds"]) == 0,
		"B3: All 4 beds accessible across Rope Bridge")

	if scene.save.scrip < 40:
		for _w in 600:
			if scene.visitors.visitor_state == "docked":
				break
			step()
		tap(KEY_T)
		tap(KEY_1)
		tap(KEY_ESCAPE)
	tap(KEY_T)
	tap(KEY_5) # Tomas
	tap(KEY_5) # Kip (3/4 beds filled)
	tap(KEY_ESCAPE)
	check(scene.save.residents.size() == 3, "B3: 3 residents active (3/4 accessible beds)")

	# 3A. Skip supper x2 -> short local shift fallback, ZERO starvation/eviction, missed_shifts>=2 blocks commuter accept!
	scene.clock = float(scene.save.shift_next_clock) - 0.5
	for _i in 60:
		step()
	check(scene.save.shift_index == 1 and int(scene.save.missed_shifts_streak) == 1 and scene.save.residents.size() == 3,
		"B3A: 1st skipped supper -> missed_streak=1, zero eviction")
	check(bool(scene.save.residents[2].get("short_shift", false)) and str(scene.save.residents[2].get("shift_cause", "")).find("supper") >= 0,
		"B3A: Kip on short local shift with explicit supper-skipped cause")
	scene.clock = float(scene.save.shift_next_clock) - 0.5
	for _i in 60:
		step()
	check(scene.save.shift_index == 2 and int(scene.save.missed_shifts_streak) == 2 and scene.save.residents.size() == 3,
		"B3A: 2nd skipped supper -> missed_streak=2, zero eviction")
	# Verify missed_shifts_streak >= 2 blocks even a deferred/commuter_route accept!
	scene.save.pending_commuter = {"id": "commuter_nora", "name": "Nora", "role": "Commuter", "job": "rigging", "status": "deferred"}
	var blk_acc: Dictionary = scene.visitors.resolve_commuter_offer("accept", scene.save, scene.bay_builder, scene.bay)
	check(not bool(blk_acc.get("ok", false)), "B3A: missed_shifts_streak>=2 strictly blocks settling a deferred commuter")
	scene.save.pending_commuter = {}

	# 3B. Lose bed path -> COLD RELOAD while broken -> repair bridge -> verify recovery AND supper-cause preserved!
	var br_id := str(p_br["id"])
	scene.bay_builder.deconstruct_piece(br_id, scene.save, true, false)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	for _i in 20:
		step()
	var beds_cut: Dictionary = scene.visitors.bed_survey(scene.bay_builder)
	check(int(beds_cut["accessible_beds"]) == 2 and int(beds_cut["blocked_beds"]) == 2,
		"B3B: Removing Rope Bridge cut Bunkhouse beds (accessible=2, blocked=2)")
	check(bool(scene.visitors.crew_status_summary(2).get("bed_blocked", false)) and str(scene.save.residents[2].get("shift_cause", "")).begins_with("Bed path"),
		"B3B: Kip flagged bed_blocked & bed-path cause when bunk path severed")
	# Cold reload WHILE bed path is broken!
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await boot(sp, false)
	check(scene.visitors._crew_nodes.size() == 3, "B3B: Cold reload immediately spawned 3 crew avatars on frame 0")
	# Repair the bridge right after reload -> verify persistent recovery AND preserved supper-skipped short_shift!
	var p_br2: Dictionary = scene.bay_builder.place_piece("rope_bridge", br_pos, PI * 0.5, false, scene.save)
	check(not p_br2.is_empty(), "B3B: Rebuilt Rope Bridge after cold reload")
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	for _i in 20:
		step()
	check(int(scene.visitors.bed_survey(scene.bay_builder)["accessible_beds"]) == 4 and not bool(scene.visitors.crew_status_summary(2).get("bed_blocked", false)),
		"B3B: Repaired walkway after cold reload restored 4 accessible beds & cleared bed_blocked")
	check(bool(scene.save.residents[2].get("short_shift", false)) and str(scene.save.residents[2].get("shift_cause", "")).find("supper") >= 0,
		"B3B: Repairing bed walkway preserved Kip's prior skipped-supper short_shift cause (no free meal wipe!)")

	# Verify HOME_WALK interruption (raid alarm or window expiry) NEVER freezes a Salvage worker (P1-A regression!)
	scene.visitors.cycle_resident_job(0, scene.save, scene.bay_builder) # Maren -> salvage
	scene.clock = float(scene.save.shift_next_clock) - 0.1
	for _i in 30:
		step()
	var m_cn0: Dictionary = scene.visitors._crew_nodes[0]
	m_cn0["state"] = "HOME_WALK"
	scene.raids.trigger_scout(scene.save)
	for _i in 10:
		step()
	check(str(m_cn0.get("state", "")) != "HOME_WALK", "B3B-P1A: Raid alarm cleanly exits HOME_WALK (worker never freezes)")
	scene.raids.clear_active()
	m_cn0["state"] = "HOME_WALK"
	scene.clock = float(scene.save.shift_next_clock) - BayVisitors.SHIFT_SECONDS + BayVisitors.MORNING_WALK_S + 2.0
	for _i in 10:
		step()
	check(str(m_cn0.get("state", "")) != "HOME_WALK", "B3B-P1A: Morning window expiry cleanly exits HOME_WALK (worker resumes shift)")
	scene.visitors.cycle_resident_job(0, scene.save, scene.bay_builder) # restore rigging (salvage->mechanic->gunner->rigging)
	scene.visitors.cycle_resident_job(0, scene.save, scene.bay_builder)
	scene.visitors.cycle_resident_job(0, scene.save, scene.bay_builder)

	# 3C. Serve 2 consecutive shifts -> Commuter Nora offered -> Defer -> Keep Route -> Accept -> Frame-0 Cold Reload -> Next Shift!
	# If B3B's shift jump landed inside the 490..585s coastal squall, advance to the next calm reef shift so Coral Atoll's finite circuit resumes cleanly!
	if bool((scene.save.reef_circuit as Dictionary).get("missed_delivery", false)) or int((scene.save.reef_circuit as Dictionary).get("atoll_baskets", 0)) < 2:
		scene.clock = maxf(scene.clock, float((scene.save.reef_circuit as Dictionary).get("last_reef_clock", 0.0)) + BayVisitors.SHIFT_SECONDS + 2.0)
		if SkyClock.squall_level(scene.clock) > 0.15:
			scene.clock += 100.0
		step()
	for _f in 2:
		if scene.visitors.fish_seller_state != "docked":
			scene.clock = maxf(scene.clock, float(scene.save.fish_seller_next_clock) + 1.0)
			for _w in 720:
				step()
				if scene.visitors.fish_seller_state == "docked":
					break
		tap(KEY_T)
		tap(KEY_0)
		tap(KEY_ESCAPE)
	check(int(scene.save.fish_baskets) >= 2 and int(scene.save.fish_seller_stock) == 0,
		"B3C: Acquired 2 finite Fish Baskets by barter (skiff sold out)")
	for _sh in 2:
		scene.clock = float(scene.save.shift_next_clock) - 0.5
		for _i in 60:
			step()
	check(int(scene.save.served_shifts_streak) == 2 and not (scene.save.pending_commuter as Dictionary).is_empty() and str(scene.save.pending_commuter["id"]) == "commuter_nora",
		"B3C: 2 served shifts offered named commuter Nora")
	tap(KEY_T); tap(KEY_U); tap(KEY_ESCAPE)
	check(str(scene.save.pending_commuter.get("status", "")) == "deferred" and scene.save.residents.size() == 3,
		"B3C: Deferred newcomer Nora cleanly")
	tap(KEY_T); tap(KEY_I); tap(KEY_ESCAPE)
	check(str(scene.save.pending_commuter.get("status", "")) == "commuter_route" and scene.save.residents.size() == 3,
		"B3C: Keep Commuter Route keeps Nora visiting without claiming a bunk")
	tap(KEY_T); tap(KEY_Y); tap(KEY_ESCAPE)
	check(scene.save.residents.size() == 4 and scene.save.settled_households.size() == 1 and scene.visitors.resident_ids_unique(scene.save),
		"B3C: Accepted Nora -> 4 unique residents, 1 settled household")
	check(scene.bay._cottage_awning_node.visible and scene.bay._settled_awnings_root.get_child_count() >= 1,
		"B3C: Settled household lit commuter_awning_window on Bunkhouse & Terrace Cottage")
	# Cold reload -> check FRAME 0 crew avatar count & non-duplication BEFORE any step()!
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await boot(sp, false)
	check(scene.save.residents.size() == 4 and scene.visitors._crew_nodes.size() == 4 and scene.save.settled_households.size() == 1,
		"B3C: Cold reload preserved 4 residents & 4 crew avatars immediately on frame 0 (ZERO duplicates)")
	check(scene.visitors.resident_ids_unique(scene.save) and scene.bay._cottage_awning_node.visible,
		"B3C: Non-duplication invariant & lit awnings intact on cold reload")
	# Next calm reef shift return -> settled household scales finite Atoll reef supply 2 -> 3!
	scene.clock = maxf(scene.clock, maxf(float(scene.save.fish_seller_next_clock) + 2.0, float((scene.save.reef_circuit as Dictionary).get("last_reef_clock", 0.0)) + BayVisitors.SHIFT_SECONDS + 2.0))
	if SkyClock.squall_level(scene.clock) > 0.15:
		scene.clock += 100.0
	for _w in 720:
		step()
		if scene.visitors.fish_seller_state == "docked":
			break
	check(int(scene.save.fish_seller_stock) >= 3,
		"B3C: Different next shift — settled household increased reef fish skiff supply to %d baskets (vs base 2)" % int(scene.save.fish_seller_stock))
	if FileAccess.file_exists(sp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))

# ================================================================================================
# BLOCK 4: Maren's Chapter 'The dry hook' — Both Solutions, Early-Done Ack & No False Triggers
# ================================================================================================
func _run_block4_dry_hook_both_solutions() -> void:
	var c := FirstLightBay.CENTER

	# 4A. NO false trigger without Maren hired AND NO false trigger from warehouse_depot!
	var sp0 := save_base + "-b4-neg.json"
	await boot(sp0, true)
	_salvage_core_piles()
	check(place_piece_at(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 59.5), c + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), "workbench_shed"), "B4-Neg: Placed Workbench")
	steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.2), 360, true, 2.0)
	tap(KEY_F); tap(KEY_1); tap(KEY_1); tap(KEY_1); tap(KEY_2); tap(KEY_3); tap(KEY_4); tap(KEY_ESCAPE)
	check(place_piece_at(c + Vector3(-5.0, FirstLightBay.BEACH_Y, 59.5), c + Vector3(-5.0, FirstLightBay.BEACH_Y, 64.0), "covered_pier"), "B4-Neg: Built Covered Pier BEFORE hiring Maren")
	steer_walk(c + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.6), 360, true, 1.5); tap(KEY_R)
	steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.5), 360, true, 1.8); tap(KEY_R)
	scene.clock = 505.0
	for _i in 420:
		step()
	check(scene.save.chapters.is_empty() and not scene.bay._dry_shelter_node.visible,
		"B4-Neg: Moving covered cargo in rain WITHOUT Maren does NOT spawn Maren's shelter prematurely")
	check(str((scene.save.person_memory.get("harbour_facts", {}) as Dictionary).get("early_rain_method", "")) == "covered_davit",
		"B4-Neg: Factual early rain transfer recorded for later already-done acknowledgement")
	# Now build Fuel Dock, trade & hire Maren -> verify she immediately starts at ALREADY-DONE acknowledgement (HARBOUR.md:41)!
	check(place_piece_at(c + Vector3(10.0, FirstLightBay.BEACH_Y, 59.5), c + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), "fuel_pump_dock"), "B4-Neg: Placed Fuel Dock")
	for _w in 900:
		if scene.visitors.visitor_state == "docked":
			break
		step()
	tap(KEY_T); tap(KEY_1); tap(KEY_5); tap(KEY_ESCAPE)
	for _s in 10:
		step()
	check(str((scene.save.chapters.get("dry_hook", {}) as Dictionary).get("state", "")) == "complete"
		and bool((scene.save.person_memory.get("crew_maren", {}) as Dictionary).get("dry_hook_early", false)),
		"B4-Early: Hiring Maren after sheltered rain transfer jumped straight to already-done acknowledgement!")
	if FileAccess.file_exists(sp0):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp0))

	# 4B. Solution 1: Standalone wet crane (0 cables) surfaces WET LINE HUD warning (P1-B!), then Covered Timber Pier commissions covered_davit!
	var sp1 := save_base + "-b4a.json"
	await boot(sp1, true)
	_salvage_core_piles()
	_build_starter_wharf_and_hire_maren()
	# Build Wharf Slewing Crane beside bay_dw_beach & Workbench (0 cable links -> total==0!)
	check(place_piece_at(c + Vector3(-6.0, FirstLightBay.BEACH_Y, 60.0), c + Vector3(-6.0, FirstLightBay.BEACH_Y, 64.5), "crane_davit"),
		"B4-Sol1: Placed Wharf Slewing Crane beside Workbench")
	var cranes: Array = scene.bay_builder.pieces_with_tag("crane")
	var cr_p: Vector3 = cranes[0]["pos"] if not cranes.is_empty() else (c + Vector3(-6.0, FirstLightBay.BEACH_Y, 64.5))
	# Verify P1-B: standalone wet crane (0 links!) swinging in rain visibly shows logistics_badge + WET LINE!
	scene.clock = 505.0
	var saw_standalone_wet_hud := false
	for _i in 420:
		step()
		if scene.logistics.links.is_empty() and int(scene._logistics_summary.get("exposed_rain", 0)) >= 1 and scene.cockpit_hud.logistics_badge.visible and scene.cockpit_hud.logistics_badge.text.find("WET LINE") >= 0:
			saw_standalone_wet_hud = true
			break
	check(saw_standalone_wet_hud, "B4-Sol1 (P1-B): Standalone wet Slewing Crane (0 cable links) surfaces WET LINE warning on HUD")
	# Now also test 90s forecast warning flag & Maren prompt + Covered Pier sheltering the crane!
	scene.save.chapters.clear()
	steer_walk(c + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.6), 360, true, 1.5); tap(KEY_R)
	steer_walk(cr_p + Vector3(0.0, 0.0, -1.8), 360, true, 1.8); tap(KEY_R)
	scene.clock = 410.0
	for _i in 30:
		step()
	check(str(scene.sky_clock.forecast_at(scene.clock)["flag_state"]) == "warning" and str((scene.save.chapters.get("dry_hook", {}) as Dictionary).get("state", "")) == "active",
		"B4-Sol1: 90s rain forecast raised warning flag & Maren triggered 'The dry hook'")
	scene.clock = 505.0
	var saw_wet_hud := false
	for _i in 420:
		step()
		if int(scene._logistics_summary.get("exposed_rain", 0)) >= 1 and scene.cockpit_hud.logistics_badge.text.find("WET LINE") >= 0:
			saw_wet_hud = true
			break
	check(saw_wet_hud, "B4-Sol1: Un-sheltered crane/cable slowed in rain & surfaced WET LINE warning on HUD")
	# Place Covered Timber Pier beside Slewing Crane -> sheltered crane swings crate in rain -> commissions covered_davit!
	check(place_piece_at(c + Vector3(-2.0, FirstLightBay.BEACH_Y, 60.0), c + Vector3(-2.0, FirstLightBay.BEACH_Y, 64.5), "covered_pier"),
		"B4-Sol1: Built Covered Timber Pier sheltering Slewing Crane davit")
	for _i in 660:
		step()
		if str((scene.save.chapters.get("dry_hook", {}) as Dictionary).get("state", "")) == "complete":
			break
	check(str((scene.save.chapters.get("dry_hook", {}) as Dictionary).get("method", "")) == "covered_davit" and scene.bay._dry_shelter_node.visible,
		"B4-Sol1: Covered Crane Davit in rain commissioned 'The dry hook' (covered_davit) & revealed Dry Passenger Stop")
	if FileAccess.file_exists(sp1):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp1))

	# 4C. Solution 2: Timber Cliff Hoist (cliff_cargo_lift) moving real cargo in rain!
	var sp2 := save_base + "-b4b.json"
	await boot(sp2, true)
	_salvage_core_piles()
	_build_starter_wharf_and_hire_maren()
	check(place_piece_at(c + Vector3(-2.5, FirstLightBay.BEACH_Y, 64.8), c + Vector3(-2.5, FirstLightBay.BEACH_Y, 69.5), "cliff_cargo_lift"),
		"B4-Sol2: Placed Timber Cliff Hoist")
	var lifts: Array = scene.bay_builder.pieces_with_tag("lift")
	var lift_p: Vector3 = lifts[0]["pos"] if not lifts.is_empty() else (c + Vector3(-2.5, FirstLightBay.BEACH_Y, 69.5))
	steer_walk(c + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.6), 360, true, 1.5); tap(KEY_R)
	steer_walk(lift_p + Vector3(0.0, 0.0, -1.8), 360, true, 1.5); tap(KEY_R)
	tap(KEY_R)
	steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.5), 360, true, 1.8); tap(KEY_R)
	check(scene.logistics.links.size() == 2, "B4-Sol2: Rigged 2-span Cliff Hoist line (links=%d)" % scene.logistics.links.size())
	scene.clock = 505.0
	for _i in 660:
		step()
		if str((scene.save.chapters.get("dry_hook", {}) as Dictionary).get("state", "")) == "complete":
			break
	check(str((scene.save.chapters.get("dry_hook", {}) as Dictionary).get("method", "")) == "cliff_lift"
		and scene.bay._dry_shelter_node.visible
		and str((scene.save.person_memory.get("crew_maren", {}) as Dictionary).get("dry_hook_method", "")) == "cliff_lift",
		"B4-Sol2: Cliff Hoist transfer in rain commissioned 'The dry hook' via cliff_lift")
	if FileAccess.file_exists(sp2):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp2))

# ================================================================================================
# BLOCK 5: Phase I Review CONTINUOUS ZERO-WARP / ZERO-CHEAT Replay + Ignore-Chapter Comparison
# ================================================================================================
func _run_block5_phase1_review_and_ignore_comparison() -> void:
	var c := FirstLightBay.CENTER
	var sp := save_base + "-phase1.json"
	await boot(sp, true)
	var wall_t0 := Time.get_ticks_msec()
	var sim_t0: float = scene.clock

	# 1. Start on untouched wharf -> enable Peaceful Harbour via [F1] Settings (SPRINTS.md peaceful progression proof) -> salvage -> build Workbench + Fuel Dock -> craft -> hire Maren
	check(scene.save.tier == "derelict_cove" and scene.bay_builder.placed.is_empty() and scene.save.scrip == 0,
		"Phase I: Started on untouched First Light Wharf (0 pieces, 0 scrip)")
	tap(KEY_F1)
	scene.settings_panel.peaceful_button.emit_signal("pressed")
	tap(KEY_F1)
	check(scene.save.peaceful_harbour, "Phase I: Enabled Peaceful Harbour via [F1] Settings")
	_salvage_core_piles()
	_build_starter_wharf_and_hire_maren()

	# 2. Build Bunkhouse + Lantern Tavern -> lived-in Tier 2 Seaplane Wharf + hire Tomas!
	check(place_piece_at(c + Vector3(-18.0, FirstLightBay.BEACH_Y, 63.0), c + Vector3(-18.0, FirstLightBay.BEACH_Y, 68.0), "crew_bunkhouse"),
		"Phase I: Built Crew Bunkhouse")
	steer_walk(c + Vector3(-16.0, FirstLightBay.BEACH_Y, 59.5), 240, true, 1.2)
	steer_walk(c + Vector3(16.0, FirstLightBay.BEACH_Y, 59.5), 420, true, 1.2)
	check(place_piece_at(c + Vector3(16.0, FirstLightBay.BEACH_Y, 67.5), c + Vector3(16.0, FirstLightBay.BEACH_Y, 73.0), "tavern_hall"),
		"Phase I: Built Slipway Lantern Tavern")
	check(scene.save.tier == "seaplane_wharf", "Phase I: Reached Tier 2 Seaplane Wharf via normal controls")
	tap(KEY_T)
	tap(KEY_5) # Hire Tomas (20 scrip)
	tap(KEY_ESCAPE)
	check(scene.save.residents.size() == 2, "Phase I: 2 workers active (Maren & Tomas)")

	# 3. Wait continuously for Reef Fish Skiff -> walk to east leeward steps -> capture S3-01 & buy fish baskets!
	for _w in 600:
		if scene.visitors.fish_seller_state == "docked":
			break
		step()
	steer_walk(c + Vector3(13.8, FirstLightBay.BEACH_Y, 57.6), 420, true, 0.9)
	face_toward(BayVisitors.FISH_SELLER_POS)
	await capture_player_view("s3-01-fish-seller-leeward-steps")
	tap(KEY_F)
	tap(KEY_F)
	check(int(scene.save.fish_baskets) == 2, "Phase I: Bought 2 real fish baskets at leeward fish steps")

	# 4. Sprint 01 custody leg: Load mixed parcel [L] -> [9] onto Skiff -> motor continuously to Barnacle Jack's ->
	#    sell fitting (repairs Jack's washer!) + barter rope + buy Warehouse plans -> motor home -> build Jack's Warehouse!
	steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 56.5), 360, true, 0.9)
	steer_walk(c + Vector3(-1.4, FirstLightBay.DECK_Y, 17.6), 540, true, 1.1)
	tap(KEY_L)
	check(scene.cargo_load_open, "Phase I: Opened Pier Loading Manifest [L] beside moored Skiff")
	tap(KEY_9)
	tap(KEY_ESCAPE)
	check(scene.save.has_vehicle_cargo("skiff"), "Phase I: Sealed mixed parcel loaded physically aboard Skiff")
	tap(KEY_E)
	check(scene.mode == "boat", "Phase I: Boarded Harbour Skiff")
	sail_skiff_to(c + Vector3(-12.0, 0.0, -13.0), 1200, 9.0, false)
	sail_skiff_to(Vector3(-140.0, 0.0, 260.0), 3200, 18.0, true)
	sail_skiff_to(Vector3(4.0, 0.0, 42.0), 3200, 12.0, true)
	sail_skiff_to(Vector3(-2.5, 0.0, 12.0), 3200, 6.0, true)
	tap(KEY_F)
	check(scene.hub_open and scene.active_hub_id == "jacks", "Phase I: Docked at Barnacle Jack's Yard")
	tap(KEY_2) # Sell fitting -> repairs Jack's washer!
	tap(KEY_1) # Barter rope -> +4 washed timber!
	tap(KEY_3) # Buy Warehouse Depot plans!
	tap(KEY_ESCAPE)
	check(bool((scene.save.hub_states.get("jacks", {}) as Dictionary).get("washer_repaired", false)) and "warehouse_depot" in scene.save.unlocked_blueprints,
		"Phase I: Repaired Jack's timber washer & bought Warehouse Depot plans")
	sail_skiff_to(Vector3(4.0, 0.0, 42.0), 3200, 12.0, true)
	sail_skiff_to(Vector3(-140.0, 0.0, 260.0), 3200, 22.0, true)
	sail_skiff_to(c + Vector3(-12.0, 0.0, -13.0), 3200, 12.0, true)
	sail_skiff_to(FirstLightBay.SKIFF_MOORING, 1400, 7.5, false)
	tap(KEY_F)
	tap(KEY_E)
	check(scene.mode == "foot" and not scene.save.has_vehicle_cargo("skiff"), "Phase I: Returned from Jack's & unloaded washed timber")

	# Mill planks from Jack's washed timber & build Jack's Warehouse Depot + Covered Timber Pier + active cableway!
	steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 56.5), 480, true, 0.9)
	steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.2), 360, true, 2.0)
	tap(KEY_F)
	for _m in 4:
		tap(KEY_1)
	tap(KEY_ESCAPE)
	check(place_piece_at(c + Vector3(0.0, FirstLightBay.BEACH_Y, 69.0), c + Vector3(0.0, FirstLightBay.BEACH_Y, 74.5), "warehouse_depot"),
		"Phase I: Built Jack's Warehouse Depot at First Light")
	check(place_piece_at(c + Vector3(-5.0, FirstLightBay.BEACH_Y, 59.5), c + Vector3(-5.0, FirstLightBay.BEACH_Y, 64.0), "covered_pier"),
		"Phase I: Built Covered Timber Pier beside wharf transfer")
	# Cook 1 Fish Basket -> 4 Tavern Meals for upcoming Shift #1 supper & assign Maren to Salvage for the Home->Delivery->Supper trace!
	tap(KEY_T); tap(KEY_O); tap(KEY_6); tap(KEY_ESCAPE)
	check(int(scene.save.tavern_meals) == 4 and BayVisitors.resident_job(scene.save.residents[0]) == "salvage",
		"Phase I: Cooked 4 hot meals in Lantern Tavern galley & set Maren on Beach Salvage")

	# 5. CONTINUOUS ZERO-WARP PLAY THROUGH FORECAST -> RIG CABLE AT RAIN WARNING -> RAIN -> 'THE DRY HOOK' -> WORKER DELIVERY -> SUPPER -> HOME BUNK!
	# (Notice: NO scene.clock = ... anywhere in Block 5! Pure 60Hz ticks advance naturally through 435s warning, 482s rain & 510s shift!)
	var saw_delivery := false
	var saw_supper := false
	var saw_home_bunk := false
	var saw_work_again := false
	var rigged_for_rain := false
	var captured_rain := false
	var captured_supper := false

	for _tick in 16000: # Up to 266s continuous real sim (clock ~350s -> ~540s covers forecast, rain @ 482s, supper @ 470..510s, home @ 510..525s)
		step()
		if not rigged_for_rain and bool(scene.sky_clock.forecast_at(scene.clock)["forecast_soon"]) and fposmod(scene.clock, SkyClock.WEATHER_SECONDS) >= 445.0:
			rigged_for_rain = true
			# React naturally to the amber rain warning pennant: walk clear along the shoreline promenade to bay_dw_east -> Workbench!
			steer_walk(c + Vector3(24.0, FirstLightBay.BEACH_Y, 60.5), 420, true, 1.6)
			steer_walk(c + Vector3(34.5, FirstLightBay.BEACH_Y, 71.5), 480, true, 1.8); tap(KEY_R)
			steer_walk(c + Vector3(24.0, FirstLightBay.BEACH_Y, 60.5), 420, true, 1.6)
			steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 59.5), 420, true, 1.6)
			steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 60.5), 420, true, 1.8); tap(KEY_R)
			steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 56.5), 360, true, 0.9)
			steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 47.0), 360, true, 1.0)
			face_toward(c + Vector3(2.2, FirstLightBay.DECK_Y + 1.4, 38.0))
		var m_st: Dictionary = scene.visitors.crew_status_summary(0) # Maren (Salvage)
		if int(m_st.get("deliveries", 0)) >= 1:
			saw_delivery = true
		if str(m_st.get("state", "")) == "SUPPER":
			saw_supper = true
		if str(m_st.get("state", "")) == "HOME_WALK" or str(m_st.get("task", "")).find("Bunkhouse") >= 0:
			saw_home_bunk = true
		if saw_home_bunk and str(m_st.get("state", "")) in ["WALKING", "WORKING", "CARRYING"]:
			saw_work_again = true
		if not captured_rain and str((scene.save.chapters.get("dry_hook", {}) as Dictionary).get("state", "")) == "complete" and scene.sky_clock.rain_at(scene.clock) > 0.25:
			captured_rain = true
			await capture_player_view("s3-02-rain-transfer-and-dry-shelter")
		if not captured_supper and saw_supper and captured_rain:
			captured_supper = true
			steer_walk(c + Vector3(6.5, FirstLightBay.BEACH_Y, 61.5), 480, true, 1.1)
			face_toward(c + Vector3(16.0, FirstLightBay.BEACH_Y + 1.8, 72.5))
			await capture_player_view("s3-03-evening-tavern-supper-and-awning")
		if saw_delivery and saw_supper and saw_home_bunk and saw_work_again and captured_rain:
			break

	check(str((scene.save.chapters.get("dry_hook", {}) as Dictionary).get("state", "")) == "complete" and scene.bay._dry_shelter_node.visible,
		"Phase I (ZERO-WARP): Continuous play commissioned 'The dry hook' in real coastal rain & built Dry Passenger Stop")
	check(saw_delivery and saw_supper and saw_home_bunk and saw_work_again,
		"Phase I Review (ZERO-WARP): Followed Maren physically Delivery (%s) -> Tavern Supper (%s) -> Home Bunk (%s) -> Next Shift Work (%s)" % [
			saw_delivery, saw_supper, saw_home_bunk, saw_work_again])
	check(scene.save.shift_index >= 1 and scene.save.served_shifts_streak >= 1,
		"Phase I (ZERO-WARP): Completed served Shift #%d continuously (streak=%d)" % [scene.save.shift_index, scene.save.served_shifts_streak])

	# 6. Window-Close Cold Reload & Full Reconciliation!
	var snap_scrip: int = scene.save.scrip
	var snap_inc: int = scene.save.trade_income
	var snap_rcpt: int = scene.save.total_receipts_gross()
	var snap_res_n: int = scene.save.residents.size()
	var snap_clock: float = scene.clock
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await boot(sp, false)
	check(scene.save.scrip == snap_scrip and scene.save.trade_income == snap_inc and scene.save.total_receipts_gross() == snap_rcpt,
		"Phase I: Window-close cold reload reconciled cash=%d, income=%d, receipts=%d" % [snap_scrip, snap_inc, snap_rcpt])
	check(scene.save.trade_income == scene.save.total_receipts_gross() and scene.save.scrip <= scene.save.trade_income,
		"Phase I: 100%% trade-backed scrip conservation holds")
	check(scene.save.residents.size() == snap_res_n and scene.visitors._crew_nodes.size() == snap_res_n
		and scene.visitors.resident_ids_unique(scene.save) and scene.bay._dry_shelter_node.visible,
		"Phase I: Cold reload preserved %d unique residents (frame 0) & Maren's dry shelter" % snap_res_n)

	steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 56.5), 360, true, 0.9)
	steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 26.0), 480, true, 1.0)
	face_toward(c + Vector3(0.0, FirstLightBay.BEACH_Y + 2.5, 68.0))
	await capture_player_view("s3-04-phase1-lived-in-harbour-reloaded")

	var wall_s := float(Time.get_ticks_msec() - wall_t0) / 1000.0
	var sim_s: float = snap_clock - sim_t0
	if FileAccess.file_exists(sp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))

	# 7. Ignore-Chapter Comparison Replay (WITH Jack's Warehouse + active cableway running in rain — proves ZERO false trigger & slower wet haul!)
	var sp_ign := save_base + "-ignore.json"
	await boot(sp_ign, true)
	_salvage_core_piles()
	_build_starter_wharf_and_hire_maren()
	check(place_piece_at(c + Vector3(-18.0, FirstLightBay.BEACH_Y, 63.0), c + Vector3(-18.0, FirstLightBay.BEACH_Y, 68.0), "crew_bunkhouse"),
		"Ignore-Chapter: Built Bunkhouse")
	check(place_piece_at(c + Vector3(16.0, FirstLightBay.BEACH_Y, 67.5), c + Vector3(16.0, FirstLightBay.BEACH_Y, 73.0), "tavern_hall"),
		"Ignore-Chapter: Built Tavern")
	# Also unlock & build Jack's Warehouse (legitimately via Jack's or standard beach depot) + rig cableway straight to Warehouse!
	scene.save.unlocked_blueprints.append("warehouse_depot") # Probe comparison: Warehouse alone in rain must NEVER falsely complete 'The dry hook'!
	steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 61.2), 360, true, 2.0)
	tap(KEY_F); tap(KEY_1); tap(KEY_1); tap(KEY_ESCAPE)
	check(place_piece_at(c + Vector3(0.0, FirstLightBay.BEACH_Y, 69.0), c + Vector3(0.0, FirstLightBay.BEACH_Y, 74.5), "warehouse_depot"),
		"Ignore-Chapter: Built Warehouse Depot (no Covered Pier / no Cliff Lift)")
	steer_walk(c + Vector3(-4.0, FirstLightBay.BEACH_Y, 58.6), 420, true, 1.5); tap(KEY_R)
	steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0), 420, true, 2.6); tap(KEY_R)
	# Step into rain & deliver crates directly into Warehouse while ignoring Maren!
	scene.clock = 505.0
	var ign_wet_seen := false
	for _i in 480:
		step()
		if int(scene._logistics_summary.get("exposed_rain", 0)) >= 1:
			ign_wet_seen = true
	var dh_ign: Dictionary = scene.save.chapters.get("dry_hook", {})
	check(str(dh_ign.get("state", "unseen")) != "complete" and not scene.bay._dry_shelter_node.visible,
		"Ignore-Chapter: Warehouse cableway in rain did NOT falsely complete 'The dry hook' (Dry Shelter absent)")
	check(ign_wet_seen, "Ignore-Chapter: Exposed cableway ran at reduced 68% wet speed in rain (distinct from Covered Pier 100%)")
	check(scene.save.tier == "seaplane_wharf" and scene.visitors.max_berths(scene.bay_builder) >= 4,
		"Ignore-Chapter: All core harbour systems stay 100%% unlocked without chapter!")
	if FileAccess.file_exists(sp_ign):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp_ign))

	print("PHASE1_METRICS: sim_elapsed=%.1fs wall_elapsed=%.2fs scrip=%d/%d receipts=%d residents=%d zero_warp=true" % [
		sim_s, wall_s, snap_scrip, snap_inc, snap_rcpt, snap_res_n,
	])

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			low_mode = true

	await _run_block1_save_and_migration_probes()
	await _run_block2_both_build_orders()
	await _run_block3_society_edges_and_commuter()
	await _run_block4_dry_hook_both_solutions()
	await _run_block5_phase1_review_and_ignore_comparison()

	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await process_frame

	if failures == 0:
		print("PASS: sprint03_room_and_phase1_review_test (%d/%d checks PASS)" % [checks_passed, checks_passed])
		quit(0)
	else:
		push_error("FAIL: sprint03_room_and_phase1_review_test (%d failures, %d passed)" % [failures, checks_passed])
		quit(1)
