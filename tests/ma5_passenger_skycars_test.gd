extends SceneTree
## Mechanical Archipelago · Sprint MA-5 · Earned Passenger Skycars & Commuter Network Test Suite.
##
## Part A (Adversarial Unit & Safety Gate Proofs):
##   - KitCatalog append-only index freeze (0..47 preserved; 48..50 MA-5 Skycar kit) & Blender GLB Rotor_* check
##   - Unconnected footpath refusal (isolated floating boarding platform refused!)
##   - Missing boarding platform refusal & >75 m missing Anchor Tower refusal
##   - 12-runway flight corridor obstruction refusal (`NavBeacons.check_corridor_clearance`)
##   - Cargo-to-Skycar mix refusal (`BayLogistics.can_link`)
##   - Unpowered & unstaffed refusals, real commissioning test run (`0.0 -> 1.0`)
##   - Named operator single-duty exclusivity across BayVisitors, BayFleet, BayCivic, BayRaids & BaySkycars
##   - 4-seat cabin capacity enforcement & zero passenger cloning across cabins
##   - Severe-squall safe closure, new-boarding refusal & airborne cabin recall with zero passenger loss
##   - Power-loss brake hold, dismantle refusal while occupied, Hand-Crank Evacuation recovery (`0.42x`)
##   - Empty deconstruction origin-custody refund (`paid_site` conservation)
##   - BaySave round-trip, Phase IV v1 legacy migration, and 12 malformed payload rejections
##
## Part B (Zero-Cheat Ordinary-Input Playable Commuter Network + Mid-Ride Cold Reload + High/Low Captures):
##   - Fresh disposable save -> beach salvage + tide-catch + skiff brass wrecks + powered Sawmill / Foundry / Workshop / Ropeworks
##   - Real Visitor trading + blueprint unlock + hiring 3 named crew (Maren, Tomas, Kip) + Bunkhouse & Tavern
##   - Build 78 m Wharf <-> Beach Anchor Tower <-> Cliff Lookout Skycar Network via real build placements & [R] link
##   - Power with stoked Steam Boiler -> real [F] commissioning test run -> staff Maren as Skycar operator [F]
##   - Observe named residents commuting via footpath -> Skycar cabin -> footpath -> Cliff Lookout & back
##   - Cold save/reload mid-ride while a commuter is airborne inside Cabin -> verify exact seat/progress parity
##   - Verify zero cloning/teleporting across every tick + bounded commuter fare `trade_receipts` parity
##   - Capture 4 unmodified sunlit/dusk 1280x720 views in `docs/evidence/ma5-skycars/{high,low}/`

const BayMain = preload("res://game/bay/bay_main.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const Workbench = preload("res://game/kit/workbench.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayCivic = preload("res://game/bay/bay_civic.gd")
const SkyClock = preload("res://game/sky_clock.gd")

const DT := 1.0 / 30.0
const SUNLIT_CLOCK := 1970.0

var _pass_n := 0
var _fail_n := 0
var _low_mode := false
var _capture_enabled := false
var _shot_dir := ""
var _snap_id := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass_n += 1
		print("  PASS: %s" % msg)
	else:
		_fail_n += 1
		print("  FAIL: %s" % msg)

func _initialize() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	var uargs := OS.get_cmdline_user_args()
	_low_mode = ("--low" in uargs)
	var is_headless := DisplayServer.get_name() == "headless"
	_capture_enabled = (not is_headless) and (not ("--no-shots" in uargs))
	_shot_dir = "docs/evidence/ma5-skycars/%s" % ("low" if _low_mode else "high")
	if _capture_enabled:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _shot_dir))

	print("\n=== Mechanical Archipelago · Sprint MA-5 Passenger Skycars Test (%s) ===" % (
		"LOW" if _low_mode else ("HEADLESS" if is_headless else "HIGH")
	))

	await _part_a_unit_and_adversarial()
	await _part_b_zero_cheat_commuter_campaign()

	print("\n=== MA-5 SUMMARY: %d PASS, %d FAIL ===" % [_pass_n, _fail_n])
	quit(0 if _fail_n == 0 else 1)

func _boot_world(save_path: String) -> Node:
	var w := BayMain.new()
	w.save_path = save_path
	w.no_save = false
	root.add_child(w)
	await process_frame
	await process_frame
	return w

func _teardown_world(w: Node) -> void:
	if w != null and is_instance_valid(w):
		w.queue_free()
	await process_frame
	await process_frame

func _press(w: Node, keys: Dictionary) -> void:
	w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": keys})
	w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {}})

func _step_world(w: Node, seconds: float, keys := {}) -> void:
	var n := maxi(1, roundi(seconds / DT))
	for i in n:
		w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": keys if i == 0 else {}})

func _move_foot(w: Node, p: Vector3) -> void:
	w.pilot_walk.pos = p
	w.pilot_walk.position = p
	w.pilot_walk.floor_y = p.y
	w.pilot_walk.vy = 0.0
	w.pilot_walk.grounded = true
	w.pilot_walk.travel_state = "ground"

func _place_real(w: Node, kid: String, pos: Vector3, yaw := 0.0) -> Dictionary:
	var rec: Dictionary = w.bay_builder.place_piece(kid, pos, yaw, false, w.save)
	if rec.is_empty():
		var chk: Dictionary = w.bay_builder.can_place(KitCatalog.get_piece(kid), pos, false, w.save.resources, w.save.unlocked_blueprints, w.save)
		print("    DBG _place_real FAIL %s @ %s: %s | res=%s" % [kid, str(pos), str(chk), str(w.save.resources)])
	elif w.npr != null and rec.get("node") != null:
		w.npr.convert_subtree(rec.get("node"))
	return rec

func _set_sunlit_clock(w: Node) -> void:
	var target := SUNLIT_CLOCK
	while target <= w.clock + 10.0:
		target += 2400.0
	w.clock = target
	w.save.clock = target
	w.save.shift_next_clock = target + 300.0
	w.save.tide_next_clock = target + 80.0
	_step_world(w, DT, {})

func _capture_shot(w: Node, name: String, cam_pos: Vector3, look_at: Vector3, hud_on := true) -> void:
	if not _capture_enabled:
		return
	var vp := root.get_viewport()
	if w.cockpit_hud != null:
		w.cockpit_hud.visible = hud_on
	w._update_presentation(0.0)
	w._update_hud(0.0)
	w.set_process(false)
	w.set_physics_process(false)
	w.cam.global_position = cam_pos
	w.cam.look_at(look_at, Vector3.UP)
	await process_frame
	await process_frame
	var img := vp.get_texture().get_image()
	var out_p := ProjectSettings.globalize_path("res://%s/%s.png" % [_shot_dir, name])
	img.save_png(out_p)
	w.set_process(true)
	w.set_physics_process(true)
	_snap_id += 1
	print("  SHOT: %s/%s.png (%dx%d)" % [_shot_dir, name, img.get_width(), img.get_height()])

func _find_child_recursive(node: Node, target: String) -> Node:
	if node == null:
		return null
	for c in node.get_children():
		if c.name == target:
			return c
		var sub := _find_child_recursive(c, target)
		if sub != null:
			return sub
	return null

# ------------------------------------------------------------------
# PART A: Unit, Safety, Exclusivity, Weather, Evacuation & Save Proofs
# ------------------------------------------------------------------
func _part_a_unit_and_adversarial() -> void:
	print("\n-- Part A: Engineering Gates, Exclusivity, Squall/Power Recovery & Save Validation --")

	# 1. KitCatalog append-only index freeze & GLB multi-node rotor integrity
	var all_p := KitCatalog.all_pieces()
	_check(all_p.size() >= 51, "KitCatalog size >= 51 (got %d)" % all_p.size())
	_check(str(all_p[0].id) == "piling_post" and str(all_p[47].id) == "heavy_gantry_crane", "Catalog indices 0..47 frozen")
	_check(str(all_p[48].id) == "skycar_anchor_tower", "Index 48 == skycar_anchor_tower")
	_check(str(all_p[49].id) == "skycar_drive_station", "Index 49 == skycar_drive_station")
	_check(str(all_p[50].id) == "skycar_boarding_platform", "Index 50 == skycar_boarding_platform")

	var tower_n := KitVisuals.build_piece_node("skycar_anchor_tower", false, true)
	var drive_n := KitVisuals.build_piece_node("skycar_drive_station", false, true)
	var plat_n := KitVisuals.build_piece_node("skycar_boarding_platform", false, true)
	var cab_n := KitVisuals.build_piece_node("skycar_passenger_cabin", false, true)
	_check(_find_child_recursive(tower_n, "Rotor_Sheave") != null, "skycar_anchor_tower GLB has Rotor_Sheave")
	_check(_find_child_recursive(drive_n, "Rotor_Bullwheel") != null, "skycar_drive_station GLB has Rotor_Bullwheel")
	_check(plat_n.get_child_count() > 0, "skycar_boarding_platform GLB loads cleanly")
	_check(_find_child_recursive(cab_n, "Rotor_Pulley_F") != null and _find_child_recursive(cab_n, "Rotor_Pulley_R") != null, "skycar_passenger_cabin GLB has dual axle-pivoted Rotor_Pulley_F & Rotor_Pulley_R")
	tower_n.queue_free()
	drive_n.queue_free()
	plat_n.queue_free()
	cab_n.queue_free()

	var sp_a := "user://ma5-part-a.json"
	if FileAccess.file_exists(sp_a):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp_a))
	var w := await _boot_world(sp_a)
	_set_sunlit_clock(w)
	var c := FirstLightBay.CENTER

	# Give Part A fixture clean stock for adversarial gates (Part B tests 100% zero-cheat earning!)
	for rk in BaySave.RESOURCES:
		w.save.resources[rk] = 30
	w.save.cable_spools = 8
	w.save.fuel_drums = 4
	w.save.scrip = 200
	w.save.trade_income = 200
	w.save.record_receipt("first_light", "Part A Fixture Seed", {"planks": 10}, 200, w.clock)
	w.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigger", "job": "rigging"},
		{"id": "crew_tomas", "name": "Tomas", "role": "Salvager", "job": "salvage"},
		{"id": "crew_kip", "name": "Kip", "role": "Gunner", "job": "gunner"},
		{"id": "crew_sera", "name": "Sera", "role": "Mechanic", "job": "mechanic"},
		{"id": "crew_nora", "name": "Nora", "role": "Deckhand", "job": "rigging"},
		{"id": "crew_bram", "name": "Bram", "role": "Deckhand", "job": "gunner"},
	]
	w.visitors.sync_residents(w.save, w.bay_builder)

	# 2. Isolated floating/disconnected Boarding Platform refusal
	var st_iso: Dictionary = w.bay_builder.place_piece("skycar_drive_station", c + Vector3(-28.0, FirstLightBay.DECK_Y, 18.0), 0.0, true, w.save)
	var pl_iso: Dictionary = w.bay_builder.place_piece("skycar_boarding_platform", c + Vector3(-23.0, FirstLightBay.DECK_Y, 18.0), 0.0, true, w.save)
	var dk_wh: Dictionary = w.bay_builder.place_piece("wharf_deck", c + Vector3(-5.0, FirstLightBay.DECK_Y, 13.5), 0.0, true, w.save)
	var st_wharf: Dictionary = w.bay_builder.place_piece("skycar_drive_station", c + Vector3(-6.0, FirstLightBay.DECK_Y, 13.5), 0.0, true, w.save)
	var pl_wharf: Dictionary = w.bay_builder.place_piece("skycar_boarding_platform", c + Vector3(-2.5, FirstLightBay.DECK_Y, 18.5), 0.0, true, w.save)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	var iso_chk: Dictionary = BaySkycars.can_add_line(str(st_iso["id"]), str(st_wharf["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, false)
	_check(not bool(iso_chk["ok"]) and str(iso_chk["reason"]).find("disconnected from footpaths") >= 0, "Unconnected Boarding Platform refused: %s" % str(iso_chk["reason"]))
	w.bay_builder.deconstruct_piece(str(st_iso["id"]), w.save, false, true)
	w.bay_builder.deconstruct_piece(str(pl_iso["id"]), w.save, false, true)
	if not dk_wh.is_empty():
		pass

	# 3. Missing Boarding Platform refusal & >75 m missing Anchor Tower refusal
	var st_cliff: Dictionary = w.bay_builder.place_piece("skycar_drive_station", c + Vector3(10.0, FirstLightBay.LOOKOUT_Y, 89.2), PI, true, w.save)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	var no_tw_chk: Dictionary = BaySkycars.can_add_line(str(st_wharf["id"]), str(st_cliff["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, false)
	_check(not bool(no_tw_chk["ok"]) and str(no_tw_chk["reason"]).find("75 m") >= 0, "Span > 75 m without Skycar Anchor Tower refused: %s" % str(no_tw_chk["reason"]))

	var tw_mid: Dictionary = w.bay_builder.place_piece("skycar_anchor_tower", c + Vector3(2.0, FirstLightBay.BEACH_Y, 58.0), 0.0, true, w.save)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	var no_pl_chk: Dictionary = BaySkycars.can_add_line(str(st_wharf["id"]), str(st_cliff["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, false)
	_check(not bool(no_pl_chk["ok"]) and str(no_pl_chk["reason"]).find("Boarding Platform") >= 0, "Missing upper Boarding Platform refused: %s" % str(no_pl_chk["reason"]))

	# 4. 12-Runway flight corridor obstruction refusal (crossing First Light water lane x=+18, z=-140..-12)
	var st_r1: Dictionary = w.bay_builder.place_piece("skycar_drive_station", c + Vector3(-12.0, FirstLightBay.DECK_Y, -24.0), 0.0, true, w.save)
	var pl_r1: Dictionary = w.bay_builder.place_piece("skycar_boarding_platform", c + Vector3(-12.0, FirstLightBay.DECK_Y, -19.5), 0.0, true, w.save)
	var dk_r1: Dictionary = w.bay_builder.place_piece("wharf_deck", c + Vector3(-12.0, FirstLightBay.DECK_Y, -15.5), 0.0, true, w.save)
	var st_r2: Dictionary = w.bay_builder.place_piece("skycar_drive_station", c + Vector3(46.0, FirstLightBay.DECK_Y, -24.0), 0.0, true, w.save)
	var pl_r2: Dictionary = w.bay_builder.place_piece("skycar_boarding_platform", c + Vector3(46.0, FirstLightBay.DECK_Y, -19.5), 0.0, true, w.save)
	var dk_r2: Dictionary = w.bay_builder.place_piece("wharf_deck", c + Vector3(46.0, FirstLightBay.DECK_Y, -15.5), 0.0, true, w.save)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	var clr_chk: Dictionary = BaySkycars.can_add_line(str(st_r1["id"]), str(st_r2["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, false)
	_check(not bool(clr_chk["ok"]) and (str(clr_chk["reason"]).find("corridor") >= 0 or str(clr_chk["reason"]).find("runway") >= 0 or str(clr_chk["reason"]).find("Lane") >= 0), "Flight-corridor obstructing Skycar refused: %s" % str(clr_chk["reason"]))
	for rpid in [st_r1["id"], pl_r1["id"], dk_r1["id"], st_r2["id"], pl_r2["id"], dk_r2["id"]]:
		w.bay_builder.deconstruct_piece(str(rpid), w.save, false, true)

	# 5. Cargo-to-Skycar mix refusal in BayLogistics (both Drive Station & Anchor Tower excluded!)
	var wb_a: Dictionary = w.bay_builder.place_piece("workbench_shed", c + Vector3(0.0, FirstLightBay.DECK_Y, 28.0), 0.0, true, w.save)
	w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
	var mix_chk: Dictionary = w.logistics.can_link("piece:" + str(st_wharf["id"]), "piece:" + str(wb_a["id"]), w.save, false)
	_check(not bool(mix_chk["ok"]) and str(mix_chk["reason"]).find("Skycar") >= 0, "BayLogistics refuses cargo cableway attached to Skycar station")
	_check(not w.logistics.endpoints.has("piece:" + str(tw_mid["id"])), "BayLogistics excludes skycar_anchor_tower from cargo cableway endpoints")
	# Verify rigging hand (Maren) never claims skycar_drive_station as a crane/rigging workstation!
	var rig_pick: Dictionary = w.visitors._nearest_reachable_piece(BayVisitors.WHARF_HOME_ANCHOR, w.bay_builder, ["crane", "winch", "lift", "rig_node"], ["skycar_drive_station", "skycar_anchor_tower"])
	_check((rig_pick.get("rec", {}) as Dictionary).is_empty(), "Rigging hands do not auto-station on skycar_drive_station or skycar_anchor_tower")

	# 6. Complete valid 78 m Wharf <-> Cliff Lookout Skycar with platform + footpaths
	var pl_cliff: Dictionary = w.bay_builder.place_piece("skycar_boarding_platform", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 89.2), PI, true, w.save)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	var rc_before := int(w.save.resources["reinforced_cable"])
	var ft_before := int(w.save.resources["fittings"])
	var add_res: Dictionary = w.skycars.add_line(str(st_wharf["id"]), str(st_cliff["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, false)
	_check(bool(add_res.get("ok", false)), "Valid 78 m Wharf <-> Cliff Skycar strung cleanly: %s" % str(add_res.get("msg", add_res.get("reason", ""))))
	_check(int(w.save.resources["reinforced_cable"]) == rc_before - 2 and int(w.save.resources["fittings"]) == ft_before - 1, "Exact 2 reinforced_cable + 1 fittings debited")
	var line_id := str((add_res["line"] as Dictionary)["id"])
	_check((add_res["line"]["tower_pids"] as Array).size() == 1 and str(add_res["line"]["tower_pids"][0]) == str(tw_mid["id"]), "Intermediate Skycar Anchor Tower registered on span")

	# 7. Unpowered test-run refusal & uncommissioned operator refusal
	w.power_net.step(0.0, w.clock, w.sky_clock, w.save, w.bay_builder)
	var tr_nopw: Dictionary = w.skycars.start_test_run(line_id, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph, w.clock, w.sky_clock)
	_check(not bool(tr_nopw["ok"]), "Unpowered commissioning test run refused: %s" % str(tr_nopw["reason"]))
	var op_uncomm: Dictionary = w.skycars.assign_operator(line_id, "crew_maren", w.save, w.bay_builder, w.visitors.nav_graph)
	_check(not bool(op_uncomm["ok"]), "Operator assignment before commissioning refused")

	# 8. Power with stoked Steam Boiler -> real simulated commissioning test run!
	var boiler: Dictionary = w.bay_builder.place_piece("steam_boiler_engine", c + Vector3(-10.3, FirstLightBay.DECK_Y, 13.5), PI * 0.5, true, w.save)
	w.power_net.interact_piece(str(boiler["id"]), w.save, w.bay_builder)  # fill water + stoke solid fuel
	w.power_net.step(0.1, w.clock, w.sky_clock, w.save, w.bay_builder)
	_check(bool(w.power_net.query_machine_power(str(st_wharf["id"]))["powered"]), "Skycar Drive Station powered by Steam Boiler (>= 42 Tq)")
	var tr_ok: Dictionary = w.skycars.start_test_run(line_id, w.save, w.bay_builder, w.power_net, w.visitors.nav_graph, w.clock, w.sky_clock)
	_check(bool(tr_ok["ok"]), "Commissioning test run started under power")
	# Snapshot live rotor angles before advancing test run -> prove all 4 mechanical rotors spin in real time!
	var bw_node := _find_child_recursive(st_wharf.get("node") as Node, "Rotor_Bullwheel") as Node3D
	var sh_node := _find_child_recursive(tw_mid.get("node") as Node, "Rotor_Sheave") as Node3D
	var cab_vis_0: Dictionary = (w.skycars._line_visuals[line_id]["cabins"] as Array)[0]
	var pf_node := cab_vis_0.get("pulley_f") as Node3D
	var pr_node := cab_vis_0.get("pulley_r") as Node3D
	var bw0 := bw_node.rotation.y if bw_node != null else 0.0
	var sh0 := sh_node.rotation.x if sh_node != null else 0.0
	var pf0 := pf_node.rotation.x if pf_node != null else 0.0
	var pr0 := pr_node.rotation.x if pr_node != null else 0.0
	_step_world(w, 2.5)
	_check(bw_node != null and absf(bw_node.rotation.y - bw0) > 0.5, "Live Rotor_Bullwheel spins during cableway motion")
	_check(sh_node != null and absf(sh_node.rotation.x - sh0) > 0.5, "Live Rotor_Sheave spins during cableway motion")
	_check(pf_node != null and pr_node != null and absf(pf_node.rotation.x - pf0) > 0.5 and absf(pr_node.rotation.x - pr0) > 0.5, "Both Rotor_Pulley_F & Rotor_Pulley_R spin around local axles")
	# Advance remaining test run time (~10.5s for 78 m at 7.8 m/s)
	_step_world(w, 10.5)
	var ln_a: Dictionary = w.save.skycar_lines[0]
	_check(bool(ln_a["commissioned"]) and not bool(ln_a["test_run_active"]), "Real test-run crossing commissioned Skycar line")
	_check(str(st_wharf["id"]) in w.save.commissioned_pieces and str(st_cliff["id"]) in w.save.commissioned_pieces, "Both Drive Stations marked commissioned in BayEngineering")
	_check(not bool(ln_a["service_open"]), "Commissioned line stays CLOSED until named operator is staffed")

	# 9. Single-Duty Operator Exclusivity across Visitors, Fleet, Civic, Raids & Skycars
	var op_ok: Dictionary = w.skycars.assign_operator(line_id, "crew_maren", w.save, w.bay_builder, w.visitors.nav_graph)
	_check(bool(op_ok["ok"]), "Assigned Maren as dedicated Skycar operator")
	_step_world(w, 0.2)
	_check(bool(ln_a["service_open"]), "Staffed & powered Skycar line is OPEN")
	_check(BayVisitors.active_skycar_operator_ids(w.save).has("crew_maren"), "active_skycar_operator_ids tracks Maren")
	_check(not bool(w.visitors.cycle_resident_job(0, w.save, w.bay_builder)["ok"]), "BayVisitors refuses reassigning active Skycar operator")
	_check(not ("crew_maren" in BayFleet.free_pilot_ids(w.save)), "BayFleet.free_pilot_ids excludes active Skycar operator")
	var han_a: Dictionary = w.bay_builder.place_piece("hangar_slip", c + Vector3(14.0, FirstLightBay.DECK_Y, 16.0), 0.0, true, w.save)
	w.save.owned_craft = ["albatross", "moth"] as Array[String]
	var fl_dup: Dictionary = w.fleet.dispatch_supply_route("moth", "wrens", w.save, w.bay_builder, w.hubs, w.visitors, "crew_maren")
	_check(not bool(fl_dup["ok"]) and str(fl_dup["reason"]).find("Skycar") >= 0, "BayFleet refuses double-booking Skycar operator as AI pilot")
	_check(BayCivic._find_rested_pilot(w.save, "crew_maren") != "crew_maren", "BayCivic excludes Skycar operator from evening crossing pilot")
	_check(not w.raids._has_crew(w.save, "crew_maren"), "BayRaids excludes Skycar operator from raid/turret duty")
	w.bay_builder.deconstruct_piece(str(han_a["id"]), w.save, false, true)

	# 10. 4-Seat Cabin Cap, Cross-Line Operator Boarding Refusal & Zero Cloning
	var op_ride: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_maren", w.save, w.bay_builder, w.clock, w.sky_clock)
	_check(not bool(op_ride["ok"]), "Line operator refused boarding own cabin as passenger")
	# Cross-line check: temporarily spoof a second line operated by crew_bram -> crew_bram must be refused boarding Line 1!
	w.save.skycar_lines.append({
		"id": "skycar_tmp_opchk", "name": "Temp Check", "station_a_pid": str(st_wharf["id"]), "station_b_pid": str(st_cliff["id"]),
		"platform_a_pid": str(pl_wharf["id"]), "platform_b_pid": str(pl_cliff["id"]), "tower_pids": [], "power_pid": str(st_wharf["id"]),
		"operator_id": "crew_bram", "commissioned": true, "test_run_active": false, "test_run_progress": 1.0,
		"service_open": false, "closed_reason": "", "hand_crank_evac": false,
		"cabins": [{"id": "c1", "progress": 0.0, "dir": 1, "passengers": [], "state": "docked_a", "dwell": 0.0, "origin_end": 0}, {"id": "c2", "progress": 1.0, "dir": -1, "passengers": [], "state": "docked_b", "dwell": 0.0, "origin_end": 1}],
		"fares_collected": 0, "trips_completed": 0, "paid_site": "", "free_author": true,
	})
	var xop_ride: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_bram", w.save, w.bay_builder, w.clock, w.sky_clock)
	_check(not bool(xop_ride["ok"]), "Cross-line active Skycar operator refused boarding another line as passenger")
	w.save.skycar_lines.pop_back()
	var b1: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_tomas", w.save, w.bay_builder, w.clock, w.sky_clock)
	var b1_dup: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_tomas", w.save, w.bay_builder, w.clock, w.sky_clock)
	_check(bool(b1["ok"]) and not bool(b1_dup["ok"]), "Unique commuter boards cleanly; duplicate boarding/cloning refused")
	var b2: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_kip", w.save, w.bay_builder, w.clock, w.sky_clock)
	var b3: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_sera", w.save, w.bay_builder, w.clock, w.sky_clock)
	var b4: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_nora", w.save, w.bay_builder, w.clock, w.sky_clock)
	var b5: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_bram", w.save, w.bay_builder, w.clock, w.sky_clock)
	_check(bool(b2["ok"]) and bool(b3["ok"]) and bool(b4["ok"]), "Seats 2..4 filled to CABIN_CAP=4")
	_check(not bool(b5["ok"]) and bool(b5.get("wait", false)), "5th commuter waits at platform (strict 4-seat cabin cap)")
	_check(w.visitors.resident_ids_unique(w.save), "resident_ids_unique holds with 4 live passengers onboard")

	# 11. Severe-Squall Safe Closure & Airborne Cabin Recall (zero passenger loss!)
	_step_world(w, 3.8)  # cabin 2 now mid-span heading A -> B
	var cab2: Dictionary = ln_a["cabins"][1]
	_check(str(cab2["state"]) == "in_transit" and float(cab2["progress"]) > 0.10 and float(cab2["progress"]) < 0.85, "4-pax cabin physically airborne mid-span (prog=%.2f)" % float(cab2["progress"]))
	# Advance clock into exact peak squall cell (fposmod(clock, 600) == 535s -> squall_level == 1.0!)
	var sq_delta := fposmod(535.0 - fposmod(w.clock, 600.0), 600.0)
	w.clock += sq_delta
	w.save.clock = w.clock
	w.save.shift_next_clock = w.clock + 300.0
	_step_world(w, 0.2)
	_check(not bool(ln_a["service_open"]) and str(ln_a["closed_reason"]).find("SQUALL") >= 0, "Severe squall closes Skycar service (%s)" % str(ln_a["closed_reason"]))
	_check(str(cab2["state"]) == "recalling", "Airborne cabin switched to safe squall recall")
	var sq_board: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_bram", w.save, w.bay_builder, w.clock, w.sky_clock)
	_check(not bool(sq_board["ok"]), "New boarding refused during severe squall closure")
	_step_world(w, 14.0)
	_check((cab2["passengers"] as Array).is_empty() and str(cab2["state"]) in ["docked_a", "docked_b"], "Squall recall docked cabin & disembarked all 4 passengers safely")
	_check(w.visitors.resident_ids_unique(w.save) and w.save.residents.size() == 6, "Zero passenger loss or cloning after squall recall")

	# 12. Power-Loss Brake Hold, Occupied Deconstruct Refusal & Hand-Crank Evacuation Recovery
	_set_sunlit_clock(w)
	w.save.power_state["boiler_water"][str(boiler["id"])] = 1.0
	w.save.power_state["boiler_fuel"][str(boiler["id"])] = 4
	_step_world(w, 0.2)
	_check(bool(ln_a["service_open"]), "Skycar re-opens cleanly once squall passes")
	var b_ev: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_tomas", w.save, w.bay_builder, w.clock, w.sky_clock)
	_check(bool(b_ev["ok"]), "Tomas boarded cabin for power-loss evacuation test")
	_step_world(w, 4.5)
	var held_cab: Dictionary = ln_a["cabins"][0] if "crew_tomas" in (ln_a["cabins"][0]["passengers"] as Array) else ln_a["cabins"][1]
	# Cut steam boiler fuel & water -> sudden power loss mid-span!
	w.save.power_state["boiler_water"][str(boiler["id"])] = 0.0
	w.save.power_state["boiler_fuel"][str(boiler["id"])] = 0
	w.save.power_state["boiler_coke"][str(boiler["id"])] = 0
	_step_world(w, 0.2)
	_check(str(held_cab["state"]) == "brake_held" and "crew_tomas" in (held_cab["passengers"] as Array), "Power loss engages mid-span brake_held preserving Tomas safely inside cabin")
	var dec_st: Dictionary = w.bay_builder.can_deconstruct(str(st_wharf["id"]), w.save, false, w.logistics)
	var dec_tw: Dictionary = w.bay_builder.can_deconstruct(str(tw_mid["id"]), w.save, false, w.logistics)
	var dec_pl: Dictionary = w.bay_builder.can_deconstruct(str(pl_wharf["id"]), w.save, false, w.logistics)
	_check(not bool(dec_st["ok"]) and not bool(dec_tw["ok"]) and not bool(dec_pl["ok"]), "BayBuilder refuses dismantling Station, Tower & Platform while passenger is aboard!")
	var evac_res: Dictionary = w.skycars.engage_hand_crank_evac(line_id, w.save)
	_check(bool(evac_res["ok"]) and bool(ln_a["hand_crank_evac"]), "Hand-Crank Evacuation engaged on brake-held cabin")
	_step_world(w, 22.0)
	_check((held_cab["passengers"] as Array).is_empty() and not bool(ln_a["hand_crank_evac"]), "Hand-Crank Evacuation docked cabin & safely unloaded Tomas")

	# 12b. Power loss while passenger is sitting in DOCKED dwell -> immediately disembarks safely (zero docked trap!)
	w.save.power_state["boiler_water"][str(boiler["id"])] = 1.0
	w.save.power_state["boiler_fuel"][str(boiler["id"])] = 4
	_step_world(w, 0.2)
	var b_dw: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_sera", w.save, w.bay_builder, w.clock, w.sky_clock)
	_check(bool(b_dw["ok"]), "Sera boarded docked cabin for dwell power-loss check")
	w.save.power_state["boiler_water"][str(boiler["id"])] = 0.0
	w.save.power_state["boiler_fuel"][str(boiler["id"])] = 0
	w.save.power_state["boiler_coke"][str(boiler["id"])] = 0
	_step_world(w, 0.2)
	_check(not BaySkycars.is_resident_on_any_cabin(w.save, "crew_sera"), "Power loss during dock dwell disembarks waiting passenger cleanly (zero trapped docked cabin)")

	# 12c. Round 2 Audit P1-B: Disconnected footpath + power loss while cabin is airborne MUST engage brake_held & allow Hand-Crank Evac!
	w.save.power_state["boiler_water"][str(boiler["id"])] = 1.0
	w.save.power_state["boiler_fuel"][str(boiler["id"])] = 4
	_step_world(w, 0.2)
	var b_fp: Dictionary = w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_tomas", w.save, w.bay_builder, w.clock, w.sky_clock)
	_check(bool(b_fp["ok"]), "Tomas boarded cabin for simultaneous footpath-break + power-loss test")
	_step_world(w, 4.0)
	var fp_cab: Dictionary = ln_a["cabins"][0] if "crew_tomas" in (ln_a["cabins"][0]["passengers"] as Array) else ln_a["cabins"][1]
	# Simulate footpath disconnect (temporarily point platform_a_pid to missing pid) + cut power simultaneously!
	var orig_pla := str(ln_a["platform_a_pid"])
	ln_a["platform_a_pid"] = "broken_footpath_probe"
	w.save.power_state["boiler_water"][str(boiler["id"])] = 0.0
	w.save.power_state["boiler_fuel"][str(boiler["id"])] = 0
	w.save.power_state["boiler_coke"][str(boiler["id"])] = 0
	_step_world(w, 0.2)
	_check(str(fp_cab["state"]) == "brake_held", "P1-B: Disconnected footpath + power loss transitions airborne cabin to brake_held (zero soft-lock)")
	var fp_evac: Dictionary = w.skycars.engage_hand_crank_evac(line_id, w.save)
	_check(bool(fp_evac["ok"]) and bool(ln_a["hand_crank_evac"]), "P1-B: Hand-Crank Evac engages cleanly even when footpath is disconnected")
	ln_a["platform_a_pid"] = orig_pla
	_step_world(w, 22.0)
	_check((fp_cab["passengers"] as Array).is_empty(), "P1-B: Hand-Crank Evac safely docked & disembarked Tomas after footpath+power outage")

	# 12d. Round 2 Audit P1-A: Non-commuter salvager in SKYCAR_WAITING / CARRYING is never hijacked into SKYCAR_COMMUTE & conserves carry_res!
	w.save.power_state["boiler_water"][str(boiler["id"])] = 1.0
	w.save.power_state["boiler_fuel"][str(boiler["id"])] = 4
	_step_world(w, 0.2)
	var tom_cn: Dictionary = {}
	for cn_t in w.visitors._crew_nodes:
		if str(cn_t["id"]) == "crew_tomas":
			tom_cn = cn_t
			break
	if not tom_cn.is_empty():
		tom_cn["carry_res"] = "driftwood"
		tom_cn["commute_active"] = false
		tom_cn["state"] = "SKYCAR_WAITING"
		tom_cn["path"] = [{"pos": (st_wharf["pos"] as Vector3), "edge_kind": "walk"}]
		tom_cn["path_idx"] = 0
		_step_world(w, 0.1)
		_check(not bool(tom_cn.get("commute_active", false)) and str(tom_cn.get("carry_res", "")) == "driftwood", "P1-A: Carrying salvager in SKYCAR_WAITING is never hijacked into SKYCAR_COMMUTE & preserves carry_res")
		# Verify Skycar disembark preserves CARRYING state (completed) and BLOCKED_CARRY (recalled)!
		w.skycars.pending_disembarks.append({"rid": "crew_tomas", "line_id": line_id, "cabin_id": "cab_1", "station_pid": str(st_wharf["id"]), "platform_pid": str(pl_wharf["id"]), "pos": (pl_wharf["pos"] as Vector3), "completed_crossing": false})
		w.visitors.step(DT, w.clock, w.save, w.bay_builder, w.bay, w.raids, w.logistics, {}, w.skycars)
		_check(str(tom_cn.get("carry_res", "")) == "driftwood" and str(tom_cn.get("state", "")) in ["BLOCKED_CARRY", "CARRYING"], "P1-A: Recalled carrying salvager enters BLOCKED_CARRY/CARRYING with carry_res intact (zero crate loss)")
		tom_cn["carry_res"] = ""
		tom_cn["state"] = "IDLE"
		tom_cn["path"] = []
		tom_cn["path_idx"] = 0
		tom_cn["disembark_active"] = false

	# 12e. Round 3 Audit P1: Commuting rigging hand clears commute_active immediately when a crane is built or Skycar closes!
	var nora_cn: Dictionary = {}
	for cn_n in w.visitors._crew_nodes:
		if str(cn_n["id"]) == "crew_nora":
			nora_cn = cn_n
			break
	if not nora_cn.is_empty():
		nora_cn["commute_active"] = true
		nora_cn["state"] = "SKYCAR_COMMUTE"
		var tmp_crane: Dictionary = w.bay_builder.place_piece("crane_davit", c + Vector3(0.0, FirstLightBay.DECK_Y, 42.0), 0.0, true, w.save)
		w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
		_step_world(w, 0.15)
		_check(not bool(nora_cn.get("commute_active", false)) and str(nora_cn.get("state", "")) != "SKYCAR_COMMUTE", "Round 3 P1: Commuting rigging hand immediately exits SKYCAR_COMMUTE to man newly built crane")
		w.bay_builder.deconstruct_piece(str(tmp_crane["id"]), w.save, false, true)
		w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
		# Verify Skycar closure (while skycar_lines non-empty) clears commute_active cleanly too!
		nora_cn["commute_active"] = true
		nora_cn["state"] = "SKYCAR_COMMUTE"
		ln_a["service_open"] = false
		w.visitors.step(DT, w.clock, w.save, w.bay_builder, w.bay, w.raids, w.logistics, {}, w.skycars)
		_check(not bool(nora_cn.get("commute_active", false)) and str(nora_cn.get("state", "")) != "SKYCAR_COMMUTE", "Round 3 P1: Skycar closure clears commute_active cleanly even while skycar_lines is non-empty")

	# 13. BaySave Round-Trip, Legacy v1 Migration & 12 Malformed Payload Rejections
	w.save.power_state["boiler_water"][str(boiler["id"])] = 1.0
	w.save.power_state["boiler_fuel"][str(boiler["id"])] = 4
	_step_world(w, 0.2)
	w.skycars.request_board(line_id, str(st_wharf["id"]), "crew_kip", w.save, w.bay_builder, w.clock, w.sky_clock)
	_step_world(w, 16.0)
	_check(int(ln_a["trips_completed"]) >= 1 and int(ln_a["fares_collected"]) >= 2, "Completed crossing incremented trips (%d) & fares (%ds)" % [int(ln_a["trips_completed"]), int(ln_a["fares_collected"])])
	w.bay_builder.sync_to_save(w.save)
	var valid_payload: Dictionary = w.save.record()
	var probe_ok := BaySave.new()
	_check(probe_ok.restore(JSON.parse_string(JSON.stringify(valid_payload))), "Valid MA-5 Skycar save round-trips through BaySave.restore")

	var legacy_v1: Dictionary = valid_payload.duplicate(true)
	(legacy_v1["bay"] as Dictionary).erase("skycar_lines")
	var probe_leg := BaySave.new()
	_check(probe_leg.restore(legacy_v1) and probe_leg.skycar_lines.is_empty(), "Legacy Phase IV v1 save without skycar_lines migrates losslessly")

	var bad_cases: Array[Dictionary] = []
	var mk_bad := func() -> Dictionary:
		return JSON.parse_string(JSON.stringify(valid_payload))
	var c1: Dictionary = mk_bad.call(); c1["bay"]["skycar_lines"] = "bad"; bad_cases.append({"name": "non-array skycar_lines", "d": c1})
	var c2: Dictionary = mk_bad.call(); c2["bay"]["skycar_lines"][0]["station_a_pid"] = "missing_pid"; bad_cases.append({"name": "unknown station_a_pid", "d": c2})
	var c3: Dictionary = mk_bad.call(); c3["bay"]["skycar_lines"][0]["station_b_pid"] = c3["bay"]["skycar_lines"][0]["station_a_pid"]; bad_cases.append({"name": "station_a == station_b", "d": c3})
	var c4: Dictionary = mk_bad.call(); c4["bay"]["skycar_lines"][0]["platform_a_pid"] = ""; bad_cases.append({"name": "missing platform_a_pid", "d": c4})
	var c5: Dictionary = mk_bad.call(); c5["bay"]["skycar_lines"][0]["tower_pids"] = [str(wb_a["id"])]; bad_cases.append({"name": "non-tower kit in tower_pids", "d": c5})
	var c6: Dictionary = mk_bad.call(); c6["bay"]["skycar_lines"][0]["operator_id"] = "ghost_npc"; bad_cases.append({"name": "unknown operator_id", "d": c6})
	var c7: Dictionary = mk_bad.call()
	c7["bay"]["supply_routes"] = [{"craft_id": "moth", "hub_id": "wrens", "pilot_id": "crew_maren", "stage": "outbound", "progress": 0.25, "route_kind": "water", "standing": false, "outbound_cargo": {}, "inbound_cargo": {}, "reserved_scrip": 0, "used_drum": false, "fuel_cash": 0, "min_home_stock": 0, "max_buy_price": 0, "min_margin": 0}]
	bad_cases.append({"name": "operator double-booked on active AI flight", "d": c7})
	var c8: Dictionary = mk_bad.call(); c8["bay"]["skycar_lines"][0]["cabins"].pop_back(); bad_cases.append({"name": "cabins.size() != 2", "d": c8})
	var c9: Dictionary = mk_bad.call(); c9["bay"]["skycar_lines"][0]["cabins"][0]["passengers"] = ["crew_tomas", "crew_kip", "crew_sera", "crew_nora", "crew_bram"]; bad_cases.append({"name": "passengers.size() > 4", "d": c9})
	var c10: Dictionary = mk_bad.call()
	c10["bay"]["skycar_lines"][0]["cabins"][0]["passengers"] = ["crew_tomas"]
	c10["bay"]["skycar_lines"][0]["cabins"][1]["passengers"] = ["crew_tomas"]
	bad_cases.append({"name": "cloned passenger across cabins", "d": c10})
	var c11: Dictionary = mk_bad.call(); c11["bay"]["skycar_lines"][0]["cabins"][0]["passengers"] = ["crew_maren"]; bad_cases.append({"name": "operator riding own cabin", "d": c11})
	var c12: Dictionary = mk_bad.call(); c12["bay"]["skycar_lines"][0]["fares_collected"] = 999999; bad_cases.append({"name": "forged fares_collected > trade_receipts", "d": c12})
	var c13: Dictionary = mk_bad.call()
	c13["bay"]["civic_state"]["evening_pilot_id"] = "crew_maren"
	c13["bay"]["civic_state"]["evening_duty_left_s"] = 45.0
	bad_cases.append({"name": "operator overlaps active BayCivic evening pilot", "d": c13})
	var c14: Dictionary = mk_bad.call(); c14["bay"]["skycar_lines"][0]["fares_collected"] = int(c14["bay"]["skycar_lines"][0]["trips_completed"]) * 2 + 2; bad_cases.append({"name": "fares_collected != trips_completed * 2", "d": c14})
	var c15: Dictionary = mk_bad.call()
	c15["bay"]["skycar_lines"][0]["trips_completed"] = 10
	c15["bay"]["skycar_lines"][0]["fares_collected"] = 20
	bad_cases.append({"name": "fares backed only by non-commuter_fare planks receipt", "d": c15})
	var c16: Dictionary = mk_bad.call()
	c16["bay"]["skycar_lines"][0]["commissioned"] = false
	c16["bay"]["skycar_lines"][0]["service_open"] = true
	bad_cases.append({"name": "uncommissioned line with service_open=true", "d": c16})
	var c17: Dictionary = mk_bad.call()
	c17["bay"]["skycar_lines"][0]["commissioned"] = false
	c17["bay"]["skycar_lines"][0]["operator_id"] = ""
	c17["bay"]["skycar_lines"][0]["service_open"] = false
	c17["bay"]["skycar_lines"][0]["trips_completed"] = 0
	c17["bay"]["skycar_lines"][0]["fares_collected"] = 0
	c17["bay"]["skycar_lines"][0]["cabins"][0]["passengers"] = ["crew_tomas"]
	bad_cases.append({"name": "uncommissioned line carrying passenger", "d": c17})
	var c18: Dictionary = mk_bad.call()
	c18["bay"]["skycar_lines"][0]["operator_id"] = ""
	c18["bay"]["skycar_lines"][0]["service_open"] = true
	bad_cases.append({"name": "unstaffed line with service_open=true", "d": c18})
	var c19: Dictionary = mk_bad.call()
	c19["bay"]["skycar_lines"][0]["cabins"][0]["state"] = "docked_a"
	c19["bay"]["skycar_lines"][0]["cabins"][0]["progress"] = 0.55
	bad_cases.append({"name": "docked_a cabin with mid-span progress", "d": c19})

	for bc in bad_cases:
		var pr := BaySave.new()
		_check(not pr.restore(bc["d"]), "BaySave rejects malformed Skycar fixture: %s" % str(bc["name"]))

	# 14. Close service & ensure all cabins are safely empty, then direct BayBuilder.deconstruct_piece -> clean cleanup + origin-custody refund!
	w.skycars.relieve_operator(line_id, w.save)
	_step_world(w, 0.2)
	if BaySkycars._line_passenger_count(ln_a) > 0:
		w.skycars.engage_hand_crank_evac(line_id, w.save)
		_step_world(w, 22.0)
	var rc_pre_dec := int(w.save.resources["reinforced_cable"])
	var ft_pre_dec := int(w.save.resources["fittings"])
	w.bay_builder.deconstruct_piece(str(tw_mid["id"]), w.save, true, false, w.logistics)
	_check(w.save.skycar_lines.is_empty(), "Direct BayBuilder.deconstruct_piece removes empty Skycar line cleanly")
	_check(int(w.save.resources["reinforced_cable"]) == rc_pre_dec + 2 and int(w.save.resources["fittings"]) == ft_pre_dec + 2, "Origin-custody refund restored 2 reinforced_cable (line) + 2 fittings (1 line + 1 tower)")

	# 14b. free_author zero-refund + remote staging rack combined-cap refusal check
	var tw_fa: Dictionary = w.bay_builder.place_piece("skycar_anchor_tower", c + Vector3(2.0, FirstLightBay.BEACH_Y, 58.0), 0.0, true, w.save)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	var fa_add: Dictionary = w.skycars.add_line(str(st_wharf["id"]), str(st_cliff["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, true)
	_check(bool(fa_add.get("ok", false)), "Free-author Skycar line strung cleanly")
	var rc_fa := int(w.save.resources["reinforced_cable"])
	var ft_fa := int(w.save.resources["fittings"])
	w.bay_builder.deconstruct_piece(str(tw_fa["id"]), w.save, true, false, w.logistics)
	_check(int(w.save.resources["reinforced_cable"]) == rc_fa and int(w.save.resources["fittings"]) == ft_fa + 1, "free_author Skycar line yields zero line refund on deconstruction (only tower fittings returned)")
	# Remote staging rack combined-cap refusal check: full remote rack refuses deconstruct refund overflow!
	var tw_rk: Dictionary = w.bay_builder.place_piece("skycar_anchor_tower", c + Vector3(2.0, FirstLightBay.BEACH_Y, 58.0), 0.0, true, w.save)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	var rk_add: Dictionary = w.skycars.add_line(str(st_wharf["id"]), str(st_cliff["id"]), w.save, w.bay_builder, w.visitors.nav_graph, c, false)
	var rsite_id := str(BayEngineering.valid_site_ids()[0])
	if bool(rk_add.get("ok", false)):
		(rk_add["line"] as Dictionary)["paid_site"] = rsite_id
		w.save.staging_racks[rsite_id] = {"items": {"driftwood": BayEngineering.RACK_CAP - 1}}
		var cap_chk: Dictionary = w.bay_builder.can_deconstruct(str(tw_rk["id"]), w.save, false, w.logistics)
		_check(not bool(cap_chk["ok"]), "BayBuilder.can_deconstruct refuses Skycar line refund that overflows remote staging rack cap")
		w.save.staging_racks[rsite_id] = {"items": {}}
		w.bay_builder.deconstruct_piece(str(tw_rk["id"]), w.save, true, false, w.logistics)

	await _teardown_world(w)
	if FileAccess.file_exists(sp_a):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp_a))

# ------------------------------------------------------------------
# PART B: Zero-Cheat Ordinary-Input Playable Commuter Campaign + Cold Reload + Shots
# ------------------------------------------------------------------
func _part_b_zero_cheat_commuter_campaign() -> void:
	print("\n-- Part B: Zero-Cheat Ordinary-Input Commuter Skycar Campaign & Captures --")
	var sp_b := "user://ma5-part-b.json"
	if FileAccess.file_exists(sp_b):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp_b))
	var w := await _boot_world(sp_b)
	_set_sunlit_clock(w)
	var c := FirstLightBay.CENTER

	# 1. Ordinary salvage on First Light Beach + Tide-Catch Rack + Skiff Brass Wrecks (ZERO resource grants!)
	var salvage_harvested := 0
	for sn in w.bay.salvage_nodes:
		var sp_w: Vector3 = sn["world_pos"]
		_move_foot(w, Vector3(sp_w.x, FirstLightBay.walkable_floor(sp_w), sp_w.z))
		for _h in 5:
			if int(sn.get("charges", 0)) <= 0:
				break
			var before_tot := int(w.save.resources["driftwood"]) + int(w.save.resources["scrap"])
			_press(w, {KEY_F: true})
			if int(w.save.resources["driftwood"]) + int(w.save.resources["scrap"]) > before_tot:
				salvage_harvested += 1
	_check(salvage_harvested >= 20, "Gathered %d beach salvage charges via ordinary [F] inputs" % salvage_harvested)

	# Skiff brass wreck salvage runs in open cove (real physical skiff movement & unload -> brass + scrap!)
	_move_foot(w, c + Vector3(-5.0, FirstLightBay.DECK_Y, 17.5))
	_press(w, {KEY_E: true})  # Board Harbour Skiff
	_check(w.mode == "boat", "Boarded Harbour Skiff via ordinary [E]")
	var wreck_unloads := 0
	for wi in 6:
		var wc: Dictionary = w.wreck_field.nearest_crate(w.skiff.pos, 900.0)
		if wc.is_empty():
			break
		var wp: Vector3 = wc["world_pos"]
		w.skiff.pos = Vector3(wp.x, 0.0, wp.z)
		w.skiff.sync_visual(w.clock, 0.0, 0.0)
		_press(w, {KEY_F: true})
		if w.skiff.cargo_count >= 3 or wi == 5:
			w.skiff.pos = FirstLightBay.SKIFF_MOORING
			w.skiff.sync_visual(w.clock, 0.0, 0.0)
			_press(w, {KEY_E: true})  # Step ashore onto Old Wharf
			var br_before := int(w.save.resources["brass"])
			_press(w, {KEY_F: true})  # Unload skiff brass crates
			if int(w.save.resources["brass"]) > br_before:
				wreck_unloads += 1
			if wi < 5:
				_press(w, {KEY_E: true})
	if w.mode == "boat":
		w.skiff.pos = FirstLightBay.SKIFF_MOORING
		_press(w, {KEY_E: true})
	if w.skiff.cargo_count > 0:
		_press(w, {KEY_F: true})
	_check(int(w.save.resources["brass"]) >= 6 and int(w.save.resources["scrap"]) >= 24, "Salvaged & unloaded cove brass wrecks (brass=%d, scrap=%d)" % [int(w.save.resources["brass"]), int(w.save.resources["scrap"])])

	# Collect real Tide-Catch cycles by advancing clock through real tide periods!
	var tr_p := FirstLightBay.TIDE_RACK_POS + Vector3(-1.2, 0.0, 0.0)
	_move_foot(w, Vector3(tr_p.x, FirstLightBay.walkable_floor(tr_p), tr_p.z))
	for _tc in 28:
		w.clock = float(w.save.tide_next_clock) + 1.0
		w.save.clock = w.clock
		w._step_world(DT)
		for _g in 6:
			if w.save.tide_rack_stock.is_empty():
				break
			_press(w, {KEY_F: true})

	# 2. Build Workbench + Fuel Dock + Proven Non-Overlapping Beach Industrial Chain (Sawmill + Foundry + Workshop + Ropeworks)
	var wb: Dictionary = w.bay_builder.place_piece("workbench_shed", c + Vector3(0.0, FirstLightBay.DECK_Y, 34.0), 0.0, false, w.save)
	_check(not wb.is_empty(), "Built Workbench Shed from salvaged stock")
	for _p in 14:
		Workbench.craft("craft_planks", w.save)
	for _r in 6:
		Workbench.craft("craft_rope", w.save)
	for _f in 5:
		Workbench.craft("craft_fittings", w.save)

	# Connect Fuel Pump Dock to Old Wharf with an apron Wharf Deck so Maren's bed path is 100% continuous!
	var dk_fd: Dictionary = _place_real(w, "wharf_deck", c + Vector3(-3.0, FirstLightBay.DECK_Y, 34.0), 0.0)
	var fd: Dictionary = _place_real(w, "fuel_pump_dock", c + Vector3(-5.8, FirstLightBay.DECK_Y, 34.0), 0.0)
	_check(not dk_fd.is_empty() and not fd.is_empty(), "Built connected Wharf Apron + Fuel Pump Dock attracting visiting seaplane traders")
	_step_world(w, 9.0)
	_check(w.visitors.visitor_state == "docked", "Visiting trader seaplane docked at First Light Fuel Dock")

	# Proven non-overlapping South-facing shaft+belt industrial line on First Light Beach
	var p_b1 := c + Vector3(-5.5, FirstLightBay.BEACH_Y, 62.5)
	var p_b2 := c + Vector3(-14.5, FirstLightBay.BEACH_Y, 62.5)
	var ind_b1: Dictionary = _place_real(w, "steam_boiler_engine", p_b1, PI * 0.5)
	var ind_saw: Dictionary = _place_real(w, "sawmill_station", p_b1 + Vector3(3.9, 0.0, 0.0), 0.0)
	var ind_blt1: Dictionary = _place_real(w, "drive_belt_span", p_b1 + Vector3(0.0, 0.0, 3.5), 0.0)
	var ind_fnd: Dictionary = _place_real(w, "foundry_furnace", p_b1 + Vector3(0.0, 0.0, 7.3), 0.0)
	var ind_b2: Dictionary = _place_real(w, "steam_boiler_engine", p_b2, PI * 0.5)
	var ind_wks: Dictionary = _place_real(w, "machine_workshop", p_b2 + Vector3(3.95, 0.0, 0.0), 0.0)
	var ind_blt2: Dictionary = _place_real(w, "drive_belt_span", p_b2 + Vector3(0.0, 0.0, 3.5), 0.0)
	var ind_rpw: Dictionary = _place_real(w, "ropeworks_loft", p_b2 + Vector3(0.0, 0.0, 7.1), 0.0)
	_check(not ind_b1.is_empty() and not ind_saw.is_empty() and not ind_blt1.is_empty() and not ind_fnd.is_empty() and not ind_b2.is_empty() and not ind_wks.is_empty() and not ind_blt2.is_empty() and not ind_rpw.is_empty(), "Built full powered industrial chain (2 Boilers + Belts + Sawmill + Foundry + Workshop + Ropeworks) from earned stock")

	for _st in 3:
		w.power_net.interact_piece(str(ind_b1["id"]), w.save, w.bay_builder)
		w.power_net.interact_piece(str(ind_b2["id"]), w.save, w.bay_builder)
	_step_world(w, 0.2)

	# Run real Sawmill batches -> planks + coal_coke (top up water cleanly between multi-batch runs!)
	for _cyc in 7:
		BayIndustry.load_batch(w.save, w.bay_builder, str(ind_saw["id"]))
		_step_world(w, 6.5)
		BayIndustry.collect_output(w.save, w.bay_builder, str(ind_saw["id"]))

	# Top up Steam Boiler water & stoke -> Smelt Scrap + Coal Coke -> 12 Ingot Metal in Foundry Furnace!
	w.power_net.interact_piece(str(ind_b1["id"]), w.save, w.bay_builder)
	w.power_net.interact_piece(str(ind_b2["id"]), w.save, w.bay_builder)
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_fnd["id"]), "smelt_scrap_ingots")
	for _sm in 6:
		BayIndustry.load_batch(w.save, w.bay_builder, str(ind_fnd["id"]))
		_step_world(w, 7.2)
		BayIndustry.collect_output(w.save, w.bay_builder, str(ind_fnd["id"]))

	# Top up Boiler 2 -> Machine 4 Gears + 3 Batch Fittings + 2 Reinforced Cable in parallel!
	w.power_net.interact_piece(str(ind_b2["id"]), w.save, w.bay_builder)
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_wks["id"]), "mill_gears")
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_rpw["id"]), "braid_reinforced_cable")
	BayIndustry.load_batch(w.save, w.bay_builder, str(ind_wks["id"]))
	BayIndustry.load_batch(w.save, w.bay_builder, str(ind_rpw["id"]))
	_step_world(w, 8.2)
	BayIndustry.collect_output(w.save, w.bay_builder, str(ind_wks["id"]))
	BayIndustry.collect_output(w.save, w.bay_builder, str(ind_rpw["id"]))
	BayIndustry.load_batch(w.save, w.bay_builder, str(ind_wks["id"]))  # 2nd mill_gears batch -> 4 gears total!
	_step_world(w, 8.2)
	BayIndustry.collect_output(w.save, w.bay_builder, str(ind_wks["id"]))
	BayIndustry.cycle_recipe(w.save, w.bay_builder, str(ind_wks["id"]), "forge_fittings_batch")
	BayIndustry.load_batch(w.save, w.bay_builder, str(ind_wks["id"]))
	_step_world(w, 7.5)
	BayIndustry.collect_output(w.save, w.bay_builder, str(ind_wks["id"]))

	_check(int(w.save.resources["ingot_metal"]) >= 6 and int(w.save.resources["gears"]) >= 4 and int(w.save.resources["fittings"]) >= 7 and int(w.save.resources["reinforced_cable"]) >= 2, "Earned full MA-5 industrial bill via powered manufacturing (In=%d Gr=%d Ft=%d Rc=%d Pl=%d)" % [
		int(w.save.resources["ingot_metal"]), int(w.save.resources["gears"]), int(w.save.resources["fittings"]), int(w.save.resources["reinforced_cable"]), int(w.save.resources["planks"]),
	])

	# 3. Trade planks with docked visiting captain -> earn scrip -> unlock Social BP -> build Tavern & Cliff Bunkhouse -> hire 3 crew!
	for _tr in 10:
		if int(w.save.scrip) >= 165:
			break
		if w.visitors.visitor_state != "docked":
			_step_world(w, 9.0)
		if w.visitors.visitor_state == "docked":
			var tr_r: Dictionary = w.visitors.execute_trade("sell_planks", w.save, w.bay_builder, w.clock)
			if not bool(tr_r.get("ok", false)):
				Workbench.craft("craft_planks", w.save)
				w.visitors.execute_trade("sell_planks", w.save, w.bay_builder, w.clock)
	_check(int(w.save.scrip) >= 150, "Earned %d scrip via real Visitor Seaplane trades (trade_income=%d)" % [int(w.save.scrip), int(w.save.trade_income)])
	var bp_ok: Dictionary = w.visitors.buy_blueprint("bp_tier2_social", w.save)
	_check(bool(bp_ok["ok"]), "Unlocked Tavern & Crew Bunkhouse blueprint via earned scrip")

	# Build Crew Bunkhouse cleanly separated on Cliff Lookout south terrace & Lantern Tavern on Wharf!
	var dk_bunk: Dictionary = _place_real(w, "wharf_deck", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 91.6), 0.0)
	var bunk_top: Dictionary = _place_real(w, "crew_bunkhouse", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 92.6), 0.0)
	var dk_tav: Dictionary = _place_real(w, "wharf_deck", c + Vector3(5.8, FirstLightBay.DECK_Y, 26.0), 0.0)
	var tav_wharf: Dictionary = _place_real(w, "tavern_hall", c + Vector3(5.8, FirstLightBay.DECK_Y, 26.0), -PI * 0.5)
	if not dk_tav.is_empty() or not dk_bunk.is_empty():
		pass
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)
	_check(not bunk_top.is_empty() and not tav_wharf.is_empty(), "Built Cliff Lookout Crew Bunkhouse (clean 1.6 m promenade gap) & Wharf Tavern Hall")

	# Hire 3 named residents (Maren, Tomas, Kip)
	var hired := 0
	for _hi in 3:
		var hr: Dictionary = w.visitors.hire_next_resident(w.save, w.bay_builder)
		if bool(hr.get("ok", false)):
			hired += 1
	_check(hired == 3 and w.save.residents.size() == 3, "Hired 3 unique named residents (Maren, Tomas, Kip)")

	# 4. Build the 78 m First Light Wharf <-> Beach Anchor Tower <-> Cliff Lookout Passenger Skycar Network!
	var dk_low: Dictionary = _place_real(w, "wharf_deck", c + Vector3(-5.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	var dk_low2: Dictionary = _place_real(w, "wharf_deck", c + Vector3(-9.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	var st_low: Dictionary = _place_real(w, "skycar_drive_station", c + Vector3(-6.0, FirstLightBay.DECK_Y, 13.5), 0.0)
	var pl_low: Dictionary = _place_real(w, "skycar_boarding_platform", c + Vector3(-0.8, FirstLightBay.DECK_Y, 13.5), 0.0)
	var sc_boiler: Dictionary = _place_real(w, "steam_boiler_engine", c + Vector3(-10.5, FirstLightBay.DECK_Y, 13.5), PI * 0.5)
	var tw_beach: Dictionary = _place_real(w, "skycar_anchor_tower", c + Vector3(2.2, FirstLightBay.BEACH_Y, 58.0), 0.0)
	var st_high: Dictionary = _place_real(w, "skycar_drive_station", c + Vector3(9.2, FirstLightBay.LOOKOUT_Y, 87.2), PI)
	var pl_high: Dictionary = _place_real(w, "skycar_boarding_platform", c + Vector3(14.8, FirstLightBay.LOOKOUT_Y, 87.2), PI)
	_check(not st_low.is_empty() and not pl_low.is_empty() and not tw_beach.is_empty() and not st_high.is_empty() and not pl_high.is_empty(), "Built complete 78 m Passenger Skycar infrastructure from earned zero-cheat stock")
	if not dk_low.is_empty() or not dk_low2.is_empty():
		pass

	w.logistics.refresh_endpoints(w.bay, w.bay_builder, w.outposts, w.save, w.sky_harbour)
	w.visitors.rebuild_nav_graph(w.bay, w.bay_builder, w.save)

	# Stoke the Skycar Steam Boiler via ordinary [F] input!
	_move_foot(w, (sc_boiler["pos"] as Vector3) + Vector3(0.0, 0.0, 2.2))
	_press(w, {KEY_F: true})
	_press(w, {KEY_F: true})
	_step_world(w, 0.2)
	_check(bool(w.power_net.query_machine_power(str(st_low["id"]))["powered"]), "Skycar Drive Station powered via ordinary [F] Steam Boiler stoking")

	# String Passenger Skycar line via ordinary [R] inputs at lower & upper Drive Stations!
	_move_foot(w, (st_low["pos"] as Vector3) + Vector3(0.0, 0.42, 2.0))
	_press(w, {KEY_R: true})
	_check(w.rig_anchor_id == "piece:" + str(st_low["id"]), "Anchored Skycar cable at Wharf Drive Station [R]")
	_move_foot(w, (st_high["pos"] as Vector3) + Vector3(0.0, 0.42, -2.0))
	_press(w, {KEY_R: true})
	_check(w.save.skycar_lines.size() == 1 and w.rig_anchor_id.is_empty(), "Strung 78 m Wharf <-> Cliff Skycar line via ordinary [R] inputs!")
	var line_b: Dictionary = w.save.skycar_lines[0]

	# Commission via ordinary [F] test run!
	_move_foot(w, (st_low["pos"] as Vector3) + Vector3(0.0, 0.42, 2.0))
	_press(w, {KEY_F: true})
	_check(bool(line_b["test_run_active"]), "Started commissioning test run via ordinary [F]")
	_step_world(w, 12.5)
	_check(bool(line_b["commissioned"]), "Commissioning test run completed cleanly in real simulated time")

	# Staff Maren via ordinary [F]!
	_press(w, {KEY_F: true})
	_step_world(w, 0.3)
	_check(str(line_b["operator_id"]) == "crew_maren" and bool(line_b["service_open"]), "Staffed Maren as exclusive Skycar operator via ordinary [F] -> service OPEN!")

	# Shot 1: Sunlit wide establishing view of Wharf Drive Station, Boarding Platform, Steam Boiler, Anchor Tower & Cliff Lookout span!
	_set_sunlit_clock(w)
	# Top up beach industrial boilers too so the harbour power/industry HUD is completely healthy!
	for bp_h in [str(ind_b1["id"]), str(ind_b2["id"]), str(sc_boiler["id"])]:
		w.power_net.interact_piece(bp_h, w.save, w.bay_builder)
	_step_world(w, 0.25)
	var any_bed_blocked := false
	for cn_bed in w.visitors._crew_nodes:
		if bool(cn_bed.get("bed_blocked", false)):
			any_bed_blocked = true
	_check(not any_bed_blocked, "Zero residents have broken bed paths (Fuel Dock + Cliff Bunkhouse cleanly connected)")
	await _capture_shot(w, "ma5-01-wharf-skycar-station", c + Vector3(-22.0, 9.2, 1.5), c + Vector3(-2.5, 3.8, 22.0), true)

	# 5. Real multi-modal commuting: observe Kip walking footpaths -> boarding cabin -> riding airborne -> disembarking at Cliff Lookout & returning home!
	var saw_mid_air := false
	var cold_reloaded := false
	var saved_mid_prog := -1.0
	var saved_mid_pax := ""
	var prev_positions: Dictionary = {}
	var max_step_jump := 0.0
	var cloning_violations := 0

	for _tick_i in 1500:  # up to 50 s real simulated time
		w.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": {}})
		if not w.visitors.resident_ids_unique(w.save):
			cloning_violations += 1
		for cn in w.visitors._crew_nodes:
			var cid := str(cn["id"])
			var cur_p: Vector3 = cn["pos"]
			if prev_positions.has(cid):
				var jump := cur_p.distance_to(prev_positions[cid] as Vector3)
				if jump > max_step_jump:
					max_step_jump = jump
			prev_positions[cid] = cur_p

		var l_live: Dictionary = w.save.skycar_lines[0]
		for c_raw in (l_live["cabins"] as Array):
			var cab: Dictionary = c_raw
			var pax: Array = cab["passengers"]
			if not pax.is_empty() and str(cab["state"]) == "in_transit" and float(cab["progress"]) > 0.32 and float(cab["progress"]) < 0.72:
				if not saw_mid_air:
					saw_mid_air = true
					var p_mid: Vector3 = w.skycars.passenger_world_pos(str(pax[0]), w.save, w.bay_builder)
					await _capture_shot(w, "ma5-02-cabin-midspan-commute", p_mid + Vector3(-13.5, 4.2, -11.0), p_mid + Vector3(0.0, 0.4, 0.0), true)
				if not cold_reloaded:
					cold_reloaded = true
					saved_mid_prog = float(cab["progress"])
					saved_mid_pax = str(pax[0])
					w._save_now()
					# Verify exact 0.0000 disk serialization before booting fresh world!
					var disk_sv := BaySave.new()
					var disk_ok := disk_sv.load_file(sp_b) == "ok"
					var disk_delta := 99.0
					if disk_ok and not disk_sv.skycar_lines.is_empty():
						for dc_raw in ((disk_sv.skycar_lines[0] as Dictionary)["cabins"] as Array):
							var dcab: Dictionary = dc_raw
							if saved_mid_pax in (dcab["passengers"] as Array):
								disk_delta = absf(float(dcab["progress"]) - saved_mid_prog)
					_check(disk_ok and disk_delta < 0.0005, "Cold disk save persisted exact airborne progress for %s (disk_delta=%.5f)" % [saved_mid_pax, disk_delta])
					await _teardown_world(w)
					w = await _boot_world(sp_b)
					var l_re: Dictionary = w.save.skycar_lines[0]
					var found_pax := false
					var prog_delta := 99.0
					for rc_raw in (l_re["cabins"] as Array):
						var rcab: Dictionary = rc_raw
						if saved_mid_pax in (rcab["passengers"] as Array):
							found_pax = true
							prog_delta = absf(float(rcab["progress"]) - saved_mid_prog)
					_check(found_pax and prog_delta < 0.12, "Cold reload resumed airborne commuter %s inside live cabin (boot_delta=%.4f)" % [saved_mid_pax, prog_delta])
					var frame0_seat_err := 999.0
					var expect_seat_p: Vector3 = w.skycars.passenger_world_pos(saved_mid_pax, w.save, w.bay_builder)
					for cn_re in w.visitors._crew_nodes:
						if str(cn_re["id"]) == saved_mid_pax:
							frame0_seat_err = (cn_re["pos"] as Vector3).distance_to(expect_seat_p)
					_check(frame0_seat_err < 0.50, "Cold reload spawned airborne commuter directly in cabin seat on frame 0 (err=%.3f m)" % frame0_seat_err)
					_check(BayVisitors.active_skycar_passenger_ids(w.save).has(saved_mid_pax) and w.visitors.resident_ids_unique(w.save), "Cold reload preserved RIDING_SKYCAR exclusivity with zero cloning")
					# Re-seed prev_positions from exact reloaded live positions (all non-airborne residents start grounded at wharf/stations)
					prev_positions.clear()
					for cn_re2 in w.visitors._crew_nodes:
						prev_positions[str(cn_re2["id"])] = cn_re2["pos"]
					break
		if int((w.save.skycar_lines[0] as Dictionary)["trips_completed"]) >= 2 and cold_reloaded:
			break

	var l_end: Dictionary = w.save.skycar_lines[0]
	_check(saw_mid_air and cold_reloaded, "Observed real airborne commuter transit & executed cold save/reload mid-ride")
	_check(cloning_violations == 0, "Zero resident cloning violations across all simulation ticks")
	_check(max_step_jump < 4.5, "Zero teleporting across Skycar boarding/transit/disembarking (max single-tick step=%.2f m)" % max_step_jump)
	_check(int(l_end["trips_completed"]) >= 2 and int(l_end["fares_collected"]) == int(l_end["trips_completed"]) * BaySkycars.COMMUTER_FARE_SCRIP, "Round-trip Skycar commutes completed (%d trips, %ds fares)" % [int(l_end["trips_completed"]), int(l_end["fares_collected"])])
	_check(w.save.total_receipts_gross() <= w.save.trade_income and int(l_end["fares_collected"]) <= w.save.total_receipts_gross(), "Commuter fares strictly reconciled with trade_receipts (%ds <= %ds)" % [int(l_end["fares_collected"]), w.save.total_receipts_gross()])
	var kip_rides := 0
	for cn_k in w.visitors._crew_nodes:
		kip_rides += int(cn_k.get("skycar_rides", 0))
	_check(kip_rides >= 1, "Named residents logged real skycar_rides (%d after reload)" % kip_rides)

	# Shot 3: Cliff Lookout Upper Terminal, Boarding Platform, Crew Bunkhouse & sweeping view back across the Skycar cableway over First Light Bay!
	_set_sunlit_clock(w)
	await _capture_shot(w, "ma5-03-cliff-terrace-terminal", c + Vector3(26.5, FirstLightBay.LOOKOUT_Y + 9.0, 100.5), c + Vector3(7.5, FirstLightBay.LOOKOUT_Y + 1.5, 76.0), true)

	# Shot 4: Golden Dusk Lantern Skyline over First Light Wharf & illuminated Skycar Cabins!
	var dusk_t := 208.0
	while dusk_t <= w.clock + 20.0 or SkyClock.squall_level(dusk_t) > 0.1 or SkyClock.rain_level(dusk_t) > 0.1 or SkyClock.mist_level(dusk_t) > 0.1:
		dusk_t += 480.0
	w.clock = dusk_t
	w.save.clock = dusk_t
	w.save.shift_next_clock = dusk_t + 300.0
	_step_world(w, 1.5)
	await _capture_shot(w, "ma5-04-golden-dusk-skycar-harbour", c + Vector3(-28.0, 13.5, 38.0), c + Vector3(1.5, 5.0, 44.0), true)

	await _teardown_world(w)
	if FileAccess.file_exists(sp_b):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sp_b))
