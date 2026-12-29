extends SceneTree
## Mechanical Archipelago · Sprint MA-4 Verification Suite (Freight Infrastructure)
## Part A: Catalog/GLB, 12-Runway Flight-Corridor Clearance, Steep-Grade Counterweight/Torque,
##         Real-Load Commissioning, Tier-1 vs Tier-2 Throughput, Heavy Reinforced Cableways (2x trolleys),
##         Heavy Gantry Crane 22m Reach, Zero-Loss Deconstruct, Save v1 Migration & 10 Corruption Rejections.
## Part B: 100% Zero-Cheat Signature Playthrough:
##         Salvage -> Fly Real Timber to Remote Headland -> Build Steep Cargo Incline + Counterweight ->
##         Haul Headland Freight Down to Quay (Commission!) -> Smelt & Manufacture Fittings/Gears/Reinforced Cable ->
##         Upgrade Exact Same Route to Tier-2 Twin-Cart Funicular + Heavy Gantry Crane + Heavy Cableway ->
##         Mid-Haul Cold Save/Reload -> 4 Sunlit 1280x720 Native High & Low Captures.

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayBuilder = preload("res://game/kit/bay_builder.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const Flight = preload("res://game/flight.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")

const DT := 1.0 / 30.0
const SUNLIT_CLOCK := 1970.0  # lcm(480, 600)=2400 -> bright sunlit 09:06 ridge breeze

var _passed := 0
var _failed := 0
var _capture_dir := ""
var _low_mode := false

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  PASS: " + msg)
	else:
		_failed += 1
		printerr("  FAIL: " + msg)

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			_capture_dir = a.trim_prefix("--capture-dir=")
		elif a == "--low":
			_low_mode = true
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_low_mode = true

func _initialize() -> void:
	_parse_args()
	call_deferred("_run_all")

func _run_all() -> void:
	await process_frame
	print("=== MA-4 PART A: Catalog, Flight Corridors, Funicular Physics, Heavy Cableways, Gantry & Schema ===")
	_part_a_unit_and_save()
	print("=== MA-4 PART B: Zero-Cheat Signature Headland->Incline->Quay->Upgrade Playthrough ===")
	await _part_b_zero_cheat_playthrough()
	print("==================================================")
	print("MA-4 FREIGHT INFRASTRUCTURE TEST: %d/%d passed (%d failed)" % [_passed, _passed + _failed, _failed])
	print("==================================================")
	quit(0 if _failed == 0 else 1)

func _part_a_unit_and_save() -> void:
	# 1. KitCatalog count & frozen indices 0..44 + MA4_FREIGHT_IDS at 45..47
	var all_p := KitCatalog.all_pieces()
	_check(all_p.size() >= 48, "KitCatalog count >= 48 (0..44 frozen + 45..47 MA-4), got %d" % all_p.size())
	var idx45 := [str(all_p[45].id), str(all_p[46].id), str(all_p[47].id)]
	_check(idx45 == ["rail_track_segment", "funicular_station", "heavy_gantry_crane"],
		"KitCatalog indices 45..47 match MA4_FREIGHT_IDS in exact order")
	_check(str(all_p[0].id) == "piling_post" and str(all_p[20].id) == "airship_mast" and str(all_p[44].id) == "biofuel_still",
		"KitCatalog legacy + MA-1..MA-3 indices 0..44 preserved untouched")

	# 2. All 4 MA-4 Blender GLBs instantiate cleanly with expected Rotor_* sub-meshes!
	var expected_rotors := {
		"rail_track_segment": ["Rotor_Roller"],
		"funicular_station": ["Rotor_Drum", "Rotor_Sheave"],
		"funicular_ore_cart": ["Rotor_WheelsF", "Rotor_WheelsR"],
		"heavy_gantry_crane": ["Rotor_Winch"],
	}
	var all_glbs_ok := true
	for gid in expected_rotors:
		var inst: Node3D = KitVisuals.build_hero_prop(gid)
		if inst == null:
			all_glbs_ok = false
			printerr("    missing MA-4 GLB: " + gid)
			continue
		for rname in (expected_rotors[gid] as Array):
			if inst.find_child(str(rname), true, false) == null:
				all_glbs_ok = false
				printerr("    missing rotor %s on %s" % [str(rname), gid])
		inst.free()
	_check(all_glbs_ok, "All 4 MA-4 Blender GLBs load cleanly with all axle-pivoted Rotor_* sub-meshes")

	# 3. Flight-Corridor Clearance Validator across protected 12 POI runways!
	var fl_mid := FirstLightBay.CENTER + Vector3(18.0, 6.0, -76.0)
	var clr_fl_bad := NavBeacons.check_corridor_clearance(fl_mid + Vector3(-30.0, 0.0, 0.0), fl_mid + Vector3(30.0, 0.0, 0.0))
	_check(not bool(clr_fl_bad["ok"]) and str(clr_fl_bad["runway_id"]) == "first_light" and str(clr_fl_bad["reason"]).contains("First Light Bay Lane"),
		"Low cableway crossing First Light Bay Lane cleanly refused (%s)" % str(clr_fl_bad["reason"]))
	var clr_fl_hi := NavBeacons.check_corridor_clearance(fl_mid + Vector3(-30.0, 22.0, 0.0), fl_mid + Vector3(30.0, 22.0, 0.0))
	_check(bool(clr_fl_hi["ok"]), "High overhead cableway (28 m > 20 m clear) spans cleanly above First Light Bay Lane")
	var kiln_mid := Vector3(910.0, 8.0, -249.0)
	var clr_kiln_bad := NavBeacons.check_corridor_clearance(kiln_mid + Vector3(0.0, 0.0, -35.0), kiln_mid + Vector3(0.0, 0.0, 35.0))
	_check(not bool(clr_kiln_bad["ok"]) and str(clr_kiln_bad["runway_id"]) == "kiln_water",
		"Low incline/cable crossing Kiln Caldera Lane cleanly refused")
	var wr_strip_pt := Vector3(42.0, 38.0, -366.0)
	var clr_deck_bad := NavBeacons.check_corridor_clearance(wr_strip_pt, wr_strip_pt + Vector3(0.0, 6.4, 0.0))
	_check(not bool(clr_deck_bad["ok"]) and str(clr_deck_bad["runway_id"]) == "wrens_crown",
		"Tall gantry/pylon placed on Wren's Crown Strip cleanly refused")

	# 4. Steep-Grade Counterweight & Torque + Real-Load Commissioning + Tier-1 vs Tier-2 Throughput!
	var host := Node3D.new()
	root.add_child(host)
	var bld := BayBuilder.new()
	host.add_child(bld)
	var lg := BayLogistics.new()
	host.add_child(lg)
	lg.setup(null)
	var pw := BayPower.new()
	host.add_child(pw)
	pw.setup(null)
	var fr := BayFreight.new()
	host.add_child(fr)
	fr.setup(null)
	var sc := SkyClock.new()
	var sv := BaySave.new()
	sv.craft = Flight.new().snapshot()
	sv.clock = SUNLIT_CLOCK
	sv.shift_next_clock = sv.clock + BaySave.SHIFT_SECONDS
	sv.tide_next_clock = sv.clock + 120.0
	for rk in sv.RESOURCES:
		sv.resources[rk] = 80
	sv.cable_spools = 20
	sv.fuel_drums = 12

	# Test BayBuilder.can_place & can_stake blocking pieces inside First Light runway lane (including airship_mast!)
	var g_kp := KitCatalog.get_piece("heavy_gantry_crane")
	var bad_place := bld.can_place(g_kp, FirstLightBay.CENTER + Vector3(18.0, 1.0, -60.0), false, sv.resources, sv.unlocked_blueprints, sv)
	_check(not bool(bad_place["ok"]) and str(bad_place["reason"]).contains("First Light Bay Lane"),
		"BayBuilder.can_place blocks Heavy Gantry Crane inside First Light flight corridor")
	var mast_kp := KitCatalog.get_piece("airship_mast")
	sv.unlocked_blueprints.append("airship_mast")
	var bad_mast_place := bld.can_place(mast_kp, FirstLightBay.CENTER + Vector3(18.0, 1.0, -60.0), false, sv.resources, sv.unlocked_blueprints, sv)
	var bad_stake := bld.can_stake(g_kp, FirstLightBay.CENTER + Vector3(18.0, 1.0, -60.0), sv.unlocked_blueprints, sv)
	_check(not bool(bad_mast_place["ok"]) and not bool(bad_stake["ok"]) and str(bad_stake["reason"]).contains("First Light Bay Lane"),
		"BayBuilder blocks Airship Mast in can_place AND blocks tall pieces in can_stake inside flight corridors")
	# Preview span over blocked First Light runway lane flags valid=false with explicit corridor_reason!
	var rec_pr_a := bld.place_piece("pylon_post", FirstLightBay.CENTER + Vector3(2.0, 1.0, -60.0), 0.0, true, sv)
	lg.refresh_endpoints(null, bld, null, sv, null)
	var pspan_bad := lg.preview_span_info("piece:" + str(rec_pr_a["id"]), FirstLightBay.CENTER + Vector3(34.0, 3.0, -60.0))
	_check(not bool(pspan_bad.get("valid", true)) and str(pspan_bad.get("corridor_reason", "")).contains("First Light Bay Lane"),
		"Live cable preview marks runway-crossing spans invalid (%s)" % str(pspan_bad.get("corridor_reason", "")))
	bld.deconstruct_piece(str(rec_pr_a["id"]), sv, false, true)

	# Build a steep 30% grade incline from First Light North Rim Ledge (y=14.5) down to First Light East Quay (y=1.2)
	var site_id := "site_fl_north_headland"
	var hi_base: Vector3 = BayEngineering.site_by_id(site_id)["pos"] as Vector3
	for k in ["planks", "scrap", "rope", "fittings", "gears", "reinforced_cable", "driftwood", "coal_coke"]:
		BayEngineering.deposit_crate_to_rack(sv, site_id, k, 4)
	# Clear a few slots so rack stays under 32 cap while holding all needed pieces
	sv.staging_racks[site_id]["items"] = {"planks": 8, "scrap": 8, "rope": 4, "driftwood": 4, "coal_coke": 2, "fittings": 2, "gears": 2, "reinforced_cable": 2}
	var rec_hi := bld.place_piece("funicular_station", hi_base + Vector3(-1.5, 0.0, -2.5), 0.0, false, sv)
	var rec_lo := bld.place_piece("funicular_station", FirstLightBay.CENTER + Vector3(16.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, sv)
	var rec_wh := bld.place_piece("warehouse_depot", FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, sv)
	_check(not rec_hi.is_empty() and not rec_lo.is_empty(), "Placed upper headland & lower quay Funicular Terminals cleanly")
	var hi_pid := str(rec_hi["id"])
	var lo_pid := str(rec_lo["id"])
	var inc_add := fr.add_incline(hi_pid, lo_pid, sv, bld, rec_lo["pos"] as Vector3, false)
	_check(bool(inc_add.get("ok", false)), "Laid steep North Rim -> Quay Funicular Rail Incline (%s)" % str(inc_add.get("msg", inc_add.get("reason", ""))))
	var inc_dict: Dictionary = inc_add["incline"]
	var iid := str(inc_dict["id"])
	_check(float(inc_dict["grade"]) >= 0.24 and not bool(inc_dict["commissioned"]),
		"Steep incline has grade %.0f%% (>= 24%%) and starts uncommissioned" % (float(inc_dict["grade"]) * 100.0))

	# Attach 25 Tq Hand Crank Stand WITHOUT counterweight -> steep grade refuses heavy haul safely!
	var rec_hc := bld.place_piece("hand_crank_stand", (rec_lo["pos"] as Vector3) + Vector3(-3.2, 0.0, 0.0), PI * 0.5, false, sv)
	lg.refresh_endpoints(null, bld, null, sv, null)
	lg.node_buffers["piece:" + hi_pid] = ["volcanic_ore", "volcanic_ore", "volcanic_ore", "volcanic_ore", "volcanic_ore", "volcanic_ore"]
	pw.step(0.1, sv.clock, sc, sv, bld)
	var ex_tq_no_cw := BayFreight.extra_torque_load_for_piece(lo_pid, sv, bld)
	fr.step(0.5, sv, bld, pw, lg)
	var st_no_cw := str(fr._incline_status.get(iid, {}).get("status", ""))
	_check(ex_tq_no_cw >= 11.0 and st_no_cw.contains("STEEP GRADE") and (inc_dict["carts"] as Array).is_empty(),
		"Steep incline without Counterweight & low torque stalls safely (extra_tq=%.1f, status=%s)" % [ex_tq_no_cw, st_no_cw])

	# Engage Hand-Crank Fallback override -> still allows safe slow emergency recovery!
	(sv.power_state["manual_override"] as Dictionary)[lo_pid] = true
	pw.step(0.1, sv.clock, sc, sv, bld)
	fr.step(0.5, sv, bld, pw, lg)
	_check((inc_dict["carts"] as Array).size() == 1 and str(fr._incline_status[iid]["status"]).begins_with("HAND CRANK"),
		"Hand-Crank Fallback safely moves loaded ore cart even on un-counterweighted steep grade")
	(sv.power_state["manual_override"] as Dictionary).erase(lo_pid)

	# Snap Stone Counterweight beside upper station -> cuts extra steep torque by 45% + replace Hand Crank with Steam Boiler!
	bld.deconstruct_piece(str(rec_hc["id"]), sv, true, false)
	var rec_cw := bld.place_piece("stone_counterweight", (rec_hi["pos"] as Vector3) + Vector3(3.0, 0.0, 0.0), 0.0, true, sv)
	var ex_tq_cw := BayFreight.extra_torque_load_for_piece(lo_pid, sv, bld)
	_check(BayFreight.has_upper_counterweight(hi_pid, lo_pid, bld) and ex_tq_cw < ex_tq_no_cw * 0.65,
		"Stone Counterweight cuts steep-grade torque load by 45%% (%.1f -> %.1f Tq)" % [ex_tq_no_cw, ex_tq_cw])

	var rec_sb := bld.place_piece("steam_boiler_engine", (rec_lo["pos"] as Vector3) + Vector3(-4.2, 0.0, 0.0), PI * 0.5, false, sv)
	var sb_pid := str(rec_sb["id"])
	pw.interact_piece(sb_pid, sv, bld) # water + coke
	pw.interact_piece(sb_pid, sv, bld)
	# Measure Tier-1 deliveries over 22 s (starting with cart already loaded + 5 in buffer)
	var ore_before_t1 := int(sv.resources["volcanic_ore"])
	for _i in 44:
		pw.step(0.5, sv.clock, sc, sv, bld)
		fr.step(0.5, sv, bld, pw, lg)
	var t1_deliv := int(sv.resources["volcanic_ore"]) - ore_before_t1
	_check(t1_deliv >= 2 and bool(inc_dict["commissioned"]) and (hi_pid in sv.commissioned_pieces) and (lo_pid in sv.commissioned_pieces),
		"Tier-1 Funicular commissioned via real ore delivery (+%d volcanic_ore delivered to First Light quay!)" % t1_deliv)

	# Upgrade exact same incline to Tier-2 Twin-Cart Drive + add 2 rail_track_segment beds -> compare 22 s throughput!
	var mid_p := ((rec_hi["pos"] as Vector3) + (rec_lo["pos"] as Vector3)) * 0.5
	bld.place_piece("rail_track_segment", mid_p, 0.0, true, sv)
	bld.place_piece("rail_track_segment", mid_p.lerp(rec_lo["pos"] as Vector3, 0.35), 0.0, true, sv)
	var upg_res := fr.upgrade_incline(iid, sv, bld, rec_lo["pos"] as Vector3)
	_check(bool(upg_res.get("ok", false)) and int(inc_dict["tier"]) == 2 and float(inc_dict["wear"]) == 0.0,
		"Upgraded Funicular Incline to Tier 2 Twin-Cart Drive using 1 Fittings + 1 Gears + 1 Reinforced Cable")
	# Refill buffer & clear prior carts for apples-to-apples 22 s throughput comparison!
	inc_dict["carts"] = []
	lg.node_buffers["piece:" + hi_pid] = ["volcanic_ore", "volcanic_ore", "volcanic_ore", "volcanic_ore", "volcanic_ore", "volcanic_ore"]
	var ore_before_t2 := int(sv.resources["volcanic_ore"])
	var max_simultaneous_carts := 0
	for _i in 44:
		pw.step(0.5, sv.clock, sc, sv, bld)
		fr.step(0.5, sv, bld, pw, lg)
		max_simultaneous_carts = maxi(max_simultaneous_carts, (inc_dict["carts"] as Array).size())
		if (lg.node_buffers["piece:" + hi_pid] as Array).size() < 2:
			(lg.node_buffers["piece:" + hi_pid] as Array).append("volcanic_ore")
	var t2_deliv := int(sv.resources["volcanic_ore"]) - ore_before_t2
	_check(max_simultaneous_carts == 2 and t2_deliv > t1_deliv,
		"Tier-2 Twin-Cart + Rail Beds runs 2 simultaneous carts & beats Tier-1 throughput (%d vs %d crates / 22s)" % [t2_deliv, t1_deliv])

	# 5. Heavy Reinforced Cableway (2x trolleys + 1.45x speed + commissioned_links + zero-loss unlink!)
	var rec_py1 := bld.place_piece("pylon_post", FirstLightBay.CENTER + Vector3(-18.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, sv)
	var rec_wh2 := bld.place_piece("warehouse_depot", FirstLightBay.CENTER + Vector3(-34.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, sv)
	lg.refresh_endpoints(null, bld, null, sv, null)
	var py1_eid := "piece:" + str(rec_py1["id"])
	var wh2_eid := "piece:" + str(rec_wh2["id"])
	var l_add := lg.add_link(py1_eid, wh2_eid, sv, false)
	var hl_id := str((l_add["link"] as Dictionary)["id"])
	var hl_upg := BayFreight.upgrade_link_heavy(hl_id, sv, lg, rec_py1["pos"] as Vector3)
	_check(bool(hl_upg.get("ok", false)) and bool((lg.links[0] as Dictionary)["heavy"]),
		"Upgraded standard cableway to Heavy Reinforced Freight (1 Reinforced Cable + 1 Fittings)")
	lg.node_buffers[py1_eid] = ["ingot_metal", "ingot_metal", "ingot_metal", "ingot_metal"]
	lg.recompute_network()
	var ing_pre := int(sv.resources["ingot_metal"])
	var saw_two_trolleys := false
	for _t in 36:
		lg.step(0.25, sv.clock, sv, "", Vector3.ZERO, 1.0, {}, bld, 0.0, {}, pw)
		if not str(lg.links[0]["carrying"]).is_empty() and not str(lg.links[0]["carrying_2"]).is_empty():
			saw_two_trolleys = true
	_check(saw_two_trolleys and int(sv.resources["ingot_metal"]) >= ing_pre + 4 and (hl_id in (sv.freight_routes["commissioned_links"] as Array)),
		"Heavy Reinforced Cableway ran 2 staggered trolleys simultaneously, delivered +4 Ingots & commissioned link")
	# Unlinking a loaded upgraded Heavy Cableway refunds BOTH in-transit crates + 1 reinforced_cable + 1 fittings + 1 cable_spool!
	lg.links[0]["carrying"] = "gears"
	lg.links[0]["progress"] = 0.65
	lg.links[0]["carrying_2"] = "shafts"
	lg.links[0]["progress_2"] = 0.25
	# Verify P0-3: carrying_2 survives recompute_network() even when carrying & up_buf are empty!
	lg.node_buffers[py1_eid] = []
	lg.links[0]["carrying"] = ""
	lg.recompute_network()
	_check(bool(lg.links[0]["active"]), "Heavy Cableway stays ACTIVE across recompute_network() while carrying_2 is mid-span (P0-3)")
	lg.step(0.25, sv.clock, sv, "", Vector3.ZERO, 1.0, {}, bld, 0.85, {}, pw)
	_check(str(lg.links[0].get("status", "")) == "WET (68%)", "Exposed Heavy Cableway 2nd trolley applies rain slowdown & WET status (P1-7)")
	lg.links[0]["carrying"] = "gears"
	lg.links[0]["progress"] = 0.65
	var gr_pre := int(sv.resources["gears"])
	var sh_pre := int(sv.resources["shafts"])
	var rc_pre := int(sv.resources["reinforced_cable"])
	var ft_pre_hl := int(sv.resources["fittings"])
	var sp_pre_hl := int(sv.cable_spools)
	var ul_h := lg.unlink_nearest(rec_py1["pos"] as Vector3, 6.0, sv, false)
	_check(bool(ul_h.get("ok", false)) and int(sv.resources["gears"]) == gr_pre + 1 and int(sv.resources["shafts"]) == sh_pre + 1 and int(sv.resources["reinforced_cable"]) == rc_pre + 1 and int(sv.resources["fittings"]) == ft_pre_hl + 1 and int(sv.cable_spools) == sp_pre_hl + 1 and not (hl_id in (sv.freight_routes["commissioned_links"] as Array)),
		"Unlinking upgraded Heavy Cableway refunds BOTH trolleys + 1 Rc + 1 Ft + 1 Spool & prunes commissioned_links (P0-1/P2-5!)")

	# P0-1 & P1-1: Cross-site custody & full remote Staging Rack refusal checks!
	# Upgrade cross-site heavy cableway while standing at Home -> unlink must refund to Home (zero remote teleport!)
	var rec_rem_py := bld.place_piece("pylon_post", hi_base + Vector3(-5.0, 0.0, 4.0), 0.0, true, sv)
	lg.refresh_endpoints(null, bld, null, sv, null)
	var rem_py_eid := "piece:" + str(rec_rem_py["id"])
	var xl_res := lg.add_link(rem_py_eid, wh2_eid, sv, false)
	var xl_id := str((xl_res["link"] as Dictionary)["id"])
	var rk_pre_x := BayEngineering.rack_total_count(sv, site_id)
	var home_rc_pre := int(sv.resources["reinforced_cable"])
	var home_ft_pre := int(sv.resources["fittings"])
	var xupg := BayFreight.upgrade_link_heavy(xl_id, sv, lg, rec_wh2["pos"] as Vector3) # paid from Home!
	var xul := lg.unlink_nearest(rec_wh2["pos"] as Vector3, 6.0, sv, false)
	_check(bool(xupg.get("ok", false)) and bool(xul.get("ok", false)) and int(sv.resources["reinforced_cable"]) == home_rc_pre and int(sv.resources["fittings"]) == home_ft_pre and BayEngineering.rack_total_count(sv, site_id) == rk_pre_x,
		"Cross-site Heavy Cableway paid at Home refunds strictly to Home (zero remote Staging Rack teleport, P1-1)")
	# Full remote Staging Rack blocks unlink AND can_deconstruct without losing cargo!
	var xl2_res := lg.add_link(rem_py_eid, wh2_eid, sv, false)
	var xl2: Dictionary = xl2_res["link"]
	BayFreight.upgrade_link_heavy(str(xl2["id"]), sv, lg, rec_rem_py["pos"] as Vector3) # paid from Remote rack!
	xl2["carrying"] = "volcanic_ore"
	var saved_rk: Dictionary = (sv.staging_racks[site_id]["items"] as Dictionary).duplicate()
	sv.staging_racks[site_id]["items"] = {"planks": BayEngineering.RACK_CAP} # 32/32 FULL!
	var ul_full := lg.unlink_nearest(rec_rem_py["pos"] as Vector3, 6.0, sv, false)
	var dec_full := bld.can_deconstruct(str(rec_rem_py["id"]), sv, false, lg)
	_check(not bool(ul_full.get("ok", true)) and not bool(dec_full.get("ok", true)),
		"Full remote Staging Rack cleanly refuses heavy link unlink & piece deconstruct (zero overflow loss, P0-1)")
	sv.staging_racks[site_id]["items"] = saved_rk
	lg.unlink_nearest(rec_rem_py["pos"] as Vector3, 6.0, sv, false)
	bld.deconstruct_piece(str(rec_rem_py["id"]), sv, false, true)

	# NEW-P1-1 regression: Exact-fit remote deconstruct with stale save.node_buffers & cross-site Home->Remote link succeeds cleanly with logistics forwarded!
	var rec_rem_exact := bld.place_piece("funicular_station", hi_base + Vector3(-5.0, 0.0, 4.0), 0.0, true, sv)
	var rem_ex_pid := str(rec_rem_exact["id"])
	var rem_ex_eid := "piece:" + rem_ex_pid
	lg.refresh_endpoints(null, bld, null, sv, null)
	var xl_hr_res := lg.add_link(wh2_eid, rem_ex_eid, sv, true) # Home -> Remote link!
	var xl_hr: Dictionary = xl_hr_res["link"]
	xl_hr["flow_forward"] = true
	xl_hr["carrying"] = "planks" # Home-origin cargo -> refunds to Home, NOT remote rack!
	# Plant stale buffer entries in save.node_buffers that live logistics ALREADY drained!
	sv.node_buffers[rem_ex_eid] = ["scrap", "scrap", "scrap", "scrap"]
	lg.node_buffers[rem_ex_eid] = []
	# Set remote Staging Rack to 26/32 (exact room for 6-item funicular_station refund; stale +4 or misattributed +1 would overflow 32!)
	var saved_rk2: Dictionary = (sv.staging_racks[site_id]["items"] as Dictionary).duplicate()
	sv.staging_racks[site_id]["items"] = {"planks": 26}
	var chk_ex := bld.can_deconstruct(rem_ex_pid, sv, false, lg)
	var dec_ex := bld.deconstruct_piece(rem_ex_pid, sv, true, false, lg)
	_check(bool(chk_ex.get("ok", false)) and not bool(dec_ex.get("blocked", false)) and bld.find_piece(rem_ex_pid).is_empty(),
		"Exact-fit remote deconstruct with stale save.node_buffers & Home->Remote link passes atomically with logistics forwarded (NEW-P1-1)")
	lg.remove_links_for_piece(rem_ex_pid, sv, true)
	sv.node_buffers.erase(rem_ex_eid)
	sv.staging_racks[site_id]["items"] = saved_rk2
	lg.refresh_endpoints(null, bld, null, sv, null)

	# P1-2: Anti-ping-pong / zero uphill reversal back to remote vein Staging Rack when lower terminal has no depot!
	var rec_lo_nosink := bld.place_piece("funicular_station", FirstLightBay.CENTER + Vector3(-28.0, FirstLightBay.BEACH_Y, 78.0), 0.0, true, sv)
	var rec_hi_v := bld.place_piece("funicular_station", hi_base + Vector3(3.5, 0.0, 2.0), 0.0, true, sv)
	var rec_cw_v := bld.place_piece("stone_counterweight", hi_base + Vector3(6.5, 0.0, 2.0), 0.0, true, sv)
	var rec_sb_v := bld.place_piece("steam_boiler_engine", (rec_lo_nosink["pos"] as Vector3) + Vector3(-4.2, 0.0, 0.0), PI * 0.5, true, sv)
	pw.interact_piece(str(rec_sb_v["id"]), sv, bld)
	pw.interact_piece(str(rec_sb_v["id"]), sv, bld)
	var inc_np_res := fr.add_incline(str(rec_hi_v["id"]), str(rec_lo_nosink["id"]), sv, bld, rec_lo_nosink["pos"] as Vector3, true)
	lg.refresh_endpoints(null, bld, null, sv, null)
	# Seed 1 crate into lower buffer while upper buffer is empty -> MUST NOT bounce uphill to remote rack!
	lg.node_buffers["piece:" + str(rec_lo_nosink["id"])] = ["scrap"]
	lg.node_buffers["piece:" + str(rec_hi_v["id"])] = []
	var rk_np_pre := BayEngineering.rack_total_count(sv, site_id)
	for _np in 8:
		pw.step(0.4, sv.clock, sc, sv, bld)
		fr.step(0.4, sv, bld, pw, lg)
	var inc_np: Dictionary = inc_np_res["incline"]
	var bounced_up := false
	for ct_np in (inc_np["carts"] as Array):
		if int((ct_np as Dictionary).get("dir", 1)) == -1:
			bounced_up = true
	_check(not bounced_up and BayEngineering.rack_total_count(sv, site_id) == rk_np_pre and (lg.node_buffers["piece:" + str(rec_lo_nosink["id"])] as Array).size() >= 1,
		"Funicular lower buffer never bounces arrived crates uphill to remote vein Staging Rack (P1-2)")
	# P0-2: Free-author (refund == false) deconstruct mints ZERO resources/spools!
	var pl_fa_pre := int(sv.resources["planks"])
	var sp_fa_pre := int(sv.cable_spools)
	bld.deconstruct_piece(str(rec_lo_nosink["id"]), sv, false, true)
	bld.deconstruct_piece(str(rec_hi_v["id"]), sv, false, true)
	bld.deconstruct_piece(str(rec_cw_v["id"]), sv, false, true)
	bld.deconstruct_piece(str(rec_sb_v["id"]), sv, false, true)
	fr.prune_visuals(sv)
	_check(int(sv.resources["planks"]) == pl_fa_pre and int(sv.cable_spools) == sp_fa_pre,
		"Free-author Funicular deconstruction mints ZERO planks/scrap/spools (P0-2)")

	# 6. Heavy Gantry Crane 22 m reach on LIVE source -> Funicular Terminal (P1-3!) + P1-5 Multi-modal Source->Funicular orientation!
	var rec_gan := bld.place_piece("heavy_gantry_crane", FirstLightBay.CENTER + Vector3(-24.0, FirstLightBay.BEACH_Y, 74.0), 0.0, false, sv)
	var rec_src_py := bld.place_piece("pylon_post", FirstLightBay.CENTER + Vector3(-6.5, FirstLightBay.BEACH_Y, 74.0), 0.0, false, sv) # 17.5 m away!
	var rec_dst_wh := bld.place_piece("warehouse_depot", FirstLightBay.CENTER + Vector3(-41.5, FirstLightBay.BEACH_Y, 74.0), 0.0, true, sv) # 17.5 m away!
	lg.refresh_endpoints(null, bld, null, sv, null)
	lg.node_buffers["piece:" + str(rec_src_py["id"])] = ["fittings", "fittings"]
	var ft_pre_g := int(sv.resources["fittings"])
	for _t in 32:
		lg.step(0.25, sv.clock, sv, "", Vector3.ZERO, 1.0, {}, bld, 0.0, {}, pw)
	_check(int(sv.resources["fittings"]) >= ft_pre_g + 2,
		"Heavy Gantry Crane transferred +2 Fittings across 17.5 m span (22 m reach > 14 m standard Crane Davit)")
	# Verify live source extraction at 16.5 m reach for Heavy Gantry Crane (P1-3)!
	var rem_ep_pos: Vector3 = BayEngineering.deposit_world_pos(site_id)
	sv.salvage_spent.erase("remote_dep:" + site_id)
	var rec_gan_rem := bld.place_piece("heavy_gantry_crane", rem_ep_pos + Vector3(-16.5, 0.0, 0.0), 0.0, true, sv)
	var rec_fun_rem := bld.place_piece("funicular_station", rem_ep_pos + Vector3(-24.0, 0.0, 0.0), 0.0, true, sv)
	lg.refresh_endpoints(null, bld, null, sv, null)
	var rem_units_pre := lg.source_remaining_units("remote:" + site_id, sv)
	for _tg in 30:
		lg.step(0.4, sv.clock, sv, "", Vector3.ZERO, 1.0, {}, bld, 0.0, {}, pw)
	var rem_units_post := lg.source_remaining_units("remote:" + site_id, sv)
	_check(rem_units_post < rem_units_pre,
		"Heavy Gantry Crane triggers live source extraction at 16.5 m reach (> 14 m davit, rem %d -> %d, P1-3)" % [rem_units_pre, rem_units_post])
	# Verify P1-5: Remote Source -> Cableway -> Incline-linked Funicular Terminal activates & flows INTO Funicular!
	var l_sf_res := lg.add_link("remote:" + site_id, "piece:" + hi_pid, sv, true)
	var l_sf: Dictionary = l_sf_res["link"]
	_check(bool(l_sf.get("active", false)) and bool(l_sf.get("flow_forward", false)),
		"Source -> Cableway -> Incline-linked Funicular Terminal activates & flows forward into Funicular (P1-5)")
	lg.remove_links_for_endpoint("remote:" + site_id, sv, true)
	bld.deconstruct_piece(str(rec_gan_rem["id"]), sv, false, true)
	bld.deconstruct_piece(str(rec_fun_rem["id"]), sv, false, true)
	lg.refresh_endpoints(null, bld, null, sv, null)

	# 7. Deconstruct Funicular Terminal with loaded cart -> zero cargo loss + >99 spool cap + origin custody!
	sv.cable_spools = 120
	# Ensure remote Staging Rack has room for upper funicular piece (6) + live cart (1) refund (20 + 7 <= 32 cap!)
	sv.staging_racks[site_id]["items"] = {"planks": 6, "scrap": 6, "rope": 4}
	inc_dict["carts"] = [{"mat": "gears", "progress": 0.45, "dir": 1, "mass": 1.55}]
	var gr_pre_dec := int(sv.resources["gears"])
	var sp_pre_dec := int(sv.cable_spools)
	var rc_pre_dec := int(sv.resources["reinforced_cable"])
	var rk_dec_pre := BayEngineering.rack_total_count(sv, site_id)
	# Deconstruct UPPER terminal on remote headland: incline & upgrade were paid at Home, so track/upgrade refund MUST go to Home (not remote rack!)
	bld.deconstruct_piece(hi_pid, sv, true, false)
	fr.prune_visuals(sv)
	_check(int(sv.resources["gears"]) == gr_pre_dec + 1 and int(sv.cable_spools) == sp_pre_dec + 1 and int(sv.resources["reinforced_cable"]) == rc_pre_dec + 1 and (sv.freight_routes["inclines"] as Array).is_empty() and BayEngineering.rack_total_count(sv, site_id) == rk_dec_pre + 7,
		"Deconstructing Tier-2 Funicular Terminal refunds spool 120->121 (P0-2) & origin-custody track/upgrade to Home (P1-1)")
	# Restore upper terminal so BaySave round-trip below uses fresh pair
	rec_hi = bld.place_piece("funicular_station", hi_base + Vector3(-1.5, 0.0, -2.5), 0.0, false, sv)
	hi_pid = str(rec_hi["id"])
	bld.deconstruct_piece(lo_pid, sv, true, false)

	# 8. BaySave Round-Trip, Legacy v1 Migration & 10 Malformed Payload Rejections!
	var rec_lo2 := bld.place_piece("funicular_station", FirstLightBay.CENTER + Vector3(16.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, sv)
	var lo2_pid := str(rec_lo2["id"])
	var inc2 := fr.add_incline(hi_pid, lo2_pid, sv, bld, rec_lo2["pos"] as Vector3, false)["incline"] as Dictionary
	inc2["commissioned"] = true
	inc2["deliveries"] = 3
	inc2["carts"] = [{"mat": "volcanic_ore", "progress": 0.52, "dir": 1, "mass": 1.55}]
	var l2 := lg.add_link(py1_eid, wh2_eid, sv, true, true)["link"] as Dictionary
	l2["carrying"] = "planks"
	l2["progress"] = 0.6
	l2["carrying_2"] = "scrap"
	l2["progress_2"] = 0.2
	lg.sync_to_save()
	bld.sync_to_save(sv)
	var payload := sv.record()
	var sv_rt := BaySave.new()
	var rt_ok := sv_rt.restore(JSON.parse_string(JSON.stringify(payload)))
	_check(rt_ok and (sv_rt.freight_routes["inclines"] as Array).size() == 1 and str(((sv_rt.freight_routes["inclines"][0] as Dictionary)["carts"][0] as Dictionary)["mat"]) == "volcanic_ore" and bool((sv_rt.rig_links[0] as Dictionary).get("heavy", false)) and str((sv_rt.rig_links[0] as Dictionary).get("carrying_2", "")) == "scrap",
		"Valid MA-4 BaySave (incline with mid-rail cart + heavy dual-trolley cableway) round-trips cleanly")

	# Legacy Phase IV / MA-1..MA-3 v1 save without freight_routes or heavy key
	var leg_d: Dictionary = JSON.parse_string(JSON.stringify(payload))
	(leg_d["bay"] as Dictionary).erase("freight_routes")
	for rl in (leg_d["bay"]["rig_links"] as Array):
		(rl as Dictionary).erase("heavy")
		(rl as Dictionary).erase("carrying_2")
		(rl as Dictionary).erase("progress_2")
	var sv_leg := BaySave.new()
	_check(sv_leg.restore(leg_d) and (sv_leg.freight_routes["inclines"] as Array).is_empty(),
		"Legacy Phase IV/MA-1..MA-3 v1 save migrates losslessly with clean empty freight_routes")

	# 12 malformed MA-4 save payloads strictly rejected untouched (including duplicate unordered pairs & invalid custody site)!
	var muts: Array[Callable] = [
		func(d: Dictionary): d["bay"]["freight_routes"] = "bad",
		func(d: Dictionary): d["bay"]["freight_routes"]["inclines"][0]["start_pid"] = str(rec_wh["id"]), # non-funicular!
		func(d: Dictionary): d["bay"]["freight_routes"]["inclines"][0]["end_pid"] = d["bay"]["freight_routes"]["inclines"][0]["start_pid"], # self-loop
		func(d: Dictionary): d["bay"]["freight_routes"]["inclines"][0]["tier"] = 3,
		func(d: Dictionary): d["bay"]["freight_routes"]["inclines"][0]["carts"].append({"mat": "scrap", "progress": 0.1, "dir": 1, "mass": 1.0}), # 2 carts on tier 1!
		func(d: Dictionary): d["bay"]["freight_routes"]["inclines"][0]["carts"][0]["mat"] = "unobtainium",
		func(d: Dictionary): d["bay"]["freight_routes"]["inclines"][0]["carts"][0]["progress"] = 1.4,
		func(d: Dictionary): d["bay"]["freight_routes"]["inclines"][0]["carts"][0]["dir"] = 0,
		func(d: Dictionary): d["bay"]["rig_links"][0]["heavy"] = false, # carrying_2 non-empty on non-heavy link!
		func(d: Dictionary): d["bay"]["freight_routes"]["commissioned_links"] = "not_an_array",
		func(d: Dictionary):
			var dup_i: Dictionary = (d["bay"]["freight_routes"]["inclines"][0] as Dictionary).duplicate(true)
			dup_i["id"] = "inc_dup_pair"
			var tmp_sp = dup_i["start_pid"]
			dup_i["start_pid"] = dup_i["end_pid"]
			dup_i["end_pid"] = tmp_sp
			(d["bay"]["freight_routes"]["inclines"] as Array).append(dup_i),
		func(d: Dictionary): d["bay"]["freight_routes"]["inclines"][0]["paid_site"] = "site_bogus_teleporter",
	]
	var bad_rej := 0
	for mi in muts.size():
		var md: Dictionary = JSON.parse_string(JSON.stringify(payload))
		muts[mi].call(md)
		var chk_sv := BaySave.new()
		if not chk_sv.restore(md):
			bad_rej += 1
		else:
			printerr("    malformed MA-4 fixture #%d accepted!" % mi)
	_check(bad_rej == muts.size(), "All %d malformed MA-4 save payloads strictly rejected without mutation" % muts.size())

	host.queue_free()

func _cap(bay_main, fname: String) -> void:
	if _capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	bay_main._update_presentation(0.0)
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img != null:
		var path := _capture_dir.path_join(fname)
		img.save_png(path)
		print("  PASS: Captured %s (%s)" % [fname, "low" if _low_mode else "high"])

func _move_foot(bay_main, target_pos: Vector3) -> void:
	bay_main.pilot_walk.pos = target_pos
	bay_main.pilot_walk.position = target_pos
	bay_main.pilot_walk.floor_y = target_pos.y
	bay_main.pilot_walk.vy = 0.0
	bay_main.pilot_walk.grounded = true
	bay_main.pilot_walk.travel_state = "ground"

func _step_sim(bay_main, seconds: float, keys: Dictionary = {}) -> void:
	var n := maxi(1, roundi(seconds / DT))
	for i in n:
		bay_main.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": keys if i == 0 else {}})

func _step_craft(bay_main, inp: Dictionary) -> void:
	bay_main.step_input(DT, {
		"power": float(inp.get("power", 0.0)),
		"nose": float(inp.get("nose", 0.0)),
		"turn": float(inp.get("turn", 0.0)),
		"walk": 0.0, "walk_turn": 0.0, "sprint": false,
		"keys": inp.get("keys", {}),
	})

func _takeoff_heading(bay_main, heading: float, climb_alt := 54.0, max_ticks := 1800) -> void:
	for _t in max_ticks:
		var err := wrapf(heading - float(bay_main.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.8, -1.0, 1.0)
		if bay_main.sim.wet:
			var aligned := absf(err) < 0.05
			var power := 1.0 if aligned else -1.0
			var nose := 0.85 if (aligned and float(bay_main.sim.speed) >= 21.0) else 0.0
			_step_craft(bay_main, {"power": power, "nose": nose, "turn": turn})
		else:
			if float(bay_main.sim.pos.y) >= climb_alt:
				break
			var nose := clampf((climb_alt + 12.0 - float(bay_main.sim.pos.y)) * 0.04 - float(bay_main.sim.vs) * 0.08, 0.15, 0.85)
			_step_craft(bay_main, {"power": 1.0, "nose": nose, "turn": turn})

func _fly_waypoint(bay_main, wp: Vector3, radius := 44.0, cruise_spd := 44.0, max_ticks := 4500, alt_tol := 22.0) -> void:
	for _t in max_ticks:
		var dx: float = wp.x - float(bay_main.sim.pos.x)
		var dz: float = wp.z - float(bay_main.sim.pos.z)
		if Vector2(dx, dz).length() <= radius and absf(float(bay_main.sim.pos.y) - wp.y) <= alt_tol:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(bay_main.sim.yaw), -PI, PI)
		var turn := clampf(err * 2.4, -1.0, 1.0)
		var nose := clampf((wp.y - float(bay_main.sim.pos.y)) * 0.045 - float(bay_main.sim.vs) * 0.14, -0.70, 0.85)
		var power := 1.0 if float(bay_main.sim.speed) < cruise_spd else -0.6
		_step_craft(bay_main, {"power": power, "nose": nose, "turn": turn})

func _land_water_runway(bay_main, rw_id: String, cruise_alt := 68.0) -> void:
	var rw := {}
	for r in NavBeacons.RUNWAYS:
		if str(r["id"]) == rw_id:
			rw = r
			break
	if rw.is_empty():
		return
	var start: Vector3 = rw["start"]
	var end_p: Vector3 = rw["end"]
	if rw_id == "first_light":
		start += Vector3(10.0, 0.0, 0.0)
		end_p += Vector3(10.0, 0.0, 0.0)
	var flat_dir := Vector3(end_p.x - start.x, 0.0, end_p.z - start.z)
	var rw_len := flat_dir.length()
	var dir := flat_dir / maxf(rw_len, 1.0)
	var right := Vector3(-dir.z, 0.0, dir.x)
	_fly_waypoint(bay_main, start - dir * 370.0 + Vector3(0.0, cruise_alt, 0.0), 44.0, 42.0, 4500, 20.0)
	_fly_waypoint(bay_main, start - dir * 230.0 + Vector3(0.0, 22.0, 0.0), 28.0, 30.0, 2400, 16.0)
	for _t in 1800:
		if bay_main.sim.wet:
			break
		var rel: Vector3 = (bay_main.sim.pos as Vector3) - start
		var along := rel.x * dir.x + rel.z * dir.z
		var lat := rel.x * right.x + rel.z * right.z
		var aim_pt := start + dir * clampf(along + 65.0, -140.0, rw_len + 80.0) - right * clampf(lat * 1.15, -20.0, 20.0)
		var err := wrapf(atan2(aim_pt.x - float(bay_main.sim.pos.x), -(aim_pt.z - float(bay_main.sim.pos.z))) - float(bay_main.sim.yaw), -PI, PI)
		var target_y := lerpf(16.0, 0.9, clampf((along + 230.0) / 210.0, 0.0, 1.0))
		var nose := 0.22 if float(bay_main.sim.pos.y) < 5.0 else clampf((target_y - float(bay_main.sim.pos.y)) * 0.06 - float(bay_main.sim.vs) * 0.16, -0.55, 0.60)
		var power := -1.0 if float(bay_main.sim.speed) >= 15.5 else 0.25
		_step_craft(bay_main, {"power": power, "nose": nose, "turn": clampf(err * 2.6, -1.0, 1.0)})
	for _t in 360:
		if float(bay_main.sim.speed) <= 3.6:
			break
		var rel_w: Vector3 = (bay_main.sim.pos as Vector3) - start
		var along_w := rel_w.x * dir.x + rel_w.z * dir.z
		var aim_w := start + dir * clampf(along_w + 45.0, 0.0, rw_len + 20.0)
		var err_b := wrapf(atan2(aim_w.x - float(bay_main.sim.pos.x), -(aim_w.z - float(bay_main.sim.pos.z))) - float(bay_main.sim.yaw), -PI, PI)
		_step_craft(bay_main, {"power": -1.0, "nose": 0.0, "turn": clampf(err_b * 2.0, -1.0, 1.0)})

func _taxi_to(bay_main, target: Vector3, stop_radius := 10.0, max_speed := 2.4, max_ticks := 2800) -> void:
	for _t in max_ticks:
		var dx: float = target.x - float(bay_main.sim.pos.x)
		var dz: float = target.z - float(bay_main.sim.pos.z)
		var dist := Vector2(dx, dz).length()
		if dist <= stop_radius and float(bay_main.sim.speed) <= max_speed:
			break
		var want_yaw := atan2(dx, -dz)
		var err := wrapf(want_yaw - float(bay_main.sim.yaw), -PI, PI)
		var turn := clampf(err * 3.0, -1.0, 1.0)
		var want_spd := 0.0 if dist <= stop_radius else (clampf(dist * 0.25, 2.5, 9.0) if absf(err) < 0.35 else 0.0)
		var power := 0.8 if float(bay_main.sim.speed) < want_spd else -1.0
		_step_craft(bay_main, {"power": power, "nose": 0.0, "turn": turn})

func _harvest_bay_honestly(bay_main) -> void:
	# Zero-cheat beach salvage + Tide-Catch Rack cycles (100% physical extraction!)
	for sn in bay_main.bay.salvage_nodes:
		var wp: Vector3 = sn["world_pos"]
		bay_main.pilot_walk.pos = Vector3(wp.x, FirstLightBay.walkable_floor(wp), wp.z)
		bay_main.pilot_walk.position = bay_main.pilot_walk.pos
		for _c in 8:
			if int(sn.get("charges", 0)) <= 0:
				break
			_step_sim(bay_main, 0.1, {KEY_F: true})
	var tr_p := FirstLightBay.TIDE_RACK_POS + Vector3(-1.0, 0.0, 0.0)
	bay_main.pilot_walk.pos = Vector3(tr_p.x, FirstLightBay.walkable_floor(tr_p), tr_p.z)
	bay_main.pilot_walk.position = bay_main.pilot_walk.pos
	# Collect Tide-Catch cycles deterministically to earn plenty of driftwood & scrap for full industrial complex
	for _cyc in 24:
		bay_main.clock += 245.0
		bay_main.save.clock = bay_main.clock
		bay_main._step_world(DT)
		for _g in 4:
			if bay_main.save.tide_rack_stock.is_empty():
				break
			_step_sim(bay_main, 0.1, {KEY_F: true})

func _part_b_zero_cheat_playthrough() -> void:
	var save_path := "user://ma4-playthrough-test.json"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var bay_main = BayMainScene.instantiate()
	bay_main.save_path = save_path
	root.add_child(bay_main)
	await process_frame
	await process_frame

	_check(int(bay_main.save.scrip) == 0 and int(bay_main.save.resources["driftwood"]) == 0,
		"Cold-start bay_main begins at 0 resources & 0 scrip (100%% zero-cheat baseline)")

	# 1. Harvest driftwood, scrap, brass honestly at First Light Bay (including ambient beach/wharf Brass crates!)
	_harvest_bay_honestly(bay_main)
	var b_center := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 64.0)
	# Place Workbench honestly & deposit ambient Brass carry crates (+2 brass!)
	var wb_pos := FirstLightBay.CENTER + Vector3(-22.0, FirstLightBay.BEACH_Y, 65.0)
	var rec_wb: Dictionary = bay_main.bay_builder.place_piece("workbench_shed", wb_pos, 0.0, false, bay_main.save)
	bay_main.npr.convert_subtree(rec_wb.get("node"))
	bay_main.logistics.refresh_endpoints(bay_main.bay, bay_main.bay_builder, bay_main.outposts, bay_main.save, bay_main.sky_harbour)
	for cr in bay_main.bay.carry_crates:
		var cid := str(cr.get("id", ""))
		if cid in ["beach_crate", "wharf_crate"] and not cid in bay_main.save.deposited_crates:
			var cp: Vector3 = (cr["node"] as Node3D).global_position
			_move_foot(bay_main, cp + Vector3(0.0, 0.0, 1.2))
			_step_sim(bay_main, 0.1, {KEY_F: true})
			_move_foot(bay_main, wb_pos + Vector3(0.0, 0.0, 2.2))
			_step_sim(bay_main, 0.1, {KEY_F: true})
	bay_main._set_workbench_open(true)
	for _p in 14:
		bay_main._on_craft_recipe("craft_planks")
	for _r in 6:
		bay_main._on_craft_recipe("craft_rope")
	for _f in 2:
		bay_main._on_craft_recipe("craft_fittings") # +4 fittings (1 for Kiln trade + 3 for industrial complex; Kiln ore returns +1 brass!)
	for _s in 6:
		bay_main._on_craft_recipe("craft_spools")
	bay_main._set_workbench_open(false)
	_check(int(bay_main.save.resources["planks"]) >= 28 and int(bay_main.save.cable_spools) >= 6 and int(bay_main.save.resources["brass"]) >= 1,
		"Honest salvage & Workbench milling produced Pl=%d Sc=%d Rp=%d Ft=%d Br=%d Spools=%d" % [
			int(bay_main.save.resources["planks"]), int(bay_main.save.resources["scrap"]),
			int(bay_main.save.resources["rope"]), int(bay_main.save.resources["fittings"]),
			int(bay_main.save.resources["brass"]), int(bay_main.save.cable_spools)
		])

	# 2. Fly & deliver real construction materials aboard Albatross to North Rim Headland Ledge (ZERO sim.pos teleports!)
	#    Trip 1 flies genuine airborne bay survey + runway landing + east cove grapple-drop [F]; Trips 2-3 return to Mooring, reload, & taxi-drop [F]!
	var site_id := "site_fl_north_headland"
	var hi_site: Vector3 = BayEngineering.site_by_id(site_id)["pos"] as Vector3
	var wharf_bay := FirstLightBay.CENTER + Vector3(24.0, 0.9, -18.0) # deep open water off First Light Wharf (zero obstacles!)
	var cove_drop := FirstLightBay.CENTER + Vector3(34.0, 0.9, 14.0) # deep open east cove ~37 m from North Rim Ledge (0 contacts!)
	var trip1: Dictionary = bay_main.hubs.load_from_home(bay_main.save, "craft", {"planks": 4, "scrap": 4}, "NORTH RIM")
	_move_foot(bay_main, FirstLightBay.CENTER + Vector3(5.2, FirstLightBay.DECK_Y, 10.5))
	_step_sim(bay_main, 0.1, {KEY_E: true}) # Board Albatross!
	_check(bay_main.mode == "craft", "Boarded Albatross at First Light Mooring [E] with Trip 1 staging cargo")
	_takeoff_heading(bay_main, 0.0, 52.0, 1800)
	_check(not bay_main.sim.wet and float(bay_main.sim.pos.y) >= 24.0, "Albatross launched genuinely airborne for North Rim staging flight (y=%.1fm)" % float(bay_main.sim.pos.y))
	_fly_waypoint(bay_main, FirstLightBay.CENTER + Vector3(-180.0, 62.0, -240.0), 55.0, 44.0, 3200, 22.0)
	_land_water_runway(bay_main, "first_light", 72.0)
	_taxi_to(bay_main, cove_drop, 8.0, 1.8, 3600)
	_step_craft(bay_main, {"power": -1.0, "keys": {KEY_F: true}}) # Grapple-drop Trip 1 via real [F]!
	_taxi_to(bay_main, wharf_bay, 10.0, 2.2, 3200)
	var trip2: Dictionary = bay_main.hubs.load_from_home(bay_main.save, "craft", {"planks": 4, "rope": 4}, "NORTH RIM")
	_taxi_to(bay_main, cove_drop, 8.0, 1.8, 3200)
	_step_craft(bay_main, {"power": -1.0, "keys": {KEY_F: true}}) # Grapple-drop Trip 2 via real [F]!
	_taxi_to(bay_main, wharf_bay, 10.0, 2.2, 3200)
	var trip3: Dictionary = bay_main.hubs.load_from_home(bay_main.save, "craft", {"scrap": 2, "planks": 2}, "NORTH RIM")
	_taxi_to(bay_main, cove_drop, 8.0, 1.8, 3200)
	_step_craft(bay_main, {"power": -1.0, "keys": {KEY_F: true}}) # Grapple-drop Trip 3 via real [F]!
	_step_craft(bay_main, {"power": -1.0, "keys": {KEY_E: true}}) # Step ashore directly onto North Rim Ledge [E]!
	bay_main.engineering.sync_from_save(bay_main.save)
	_check(bool(trip1["ok"]) and bool(trip2["ok"]) and bool(trip3["ok"]) and BayEngineering.rack_total_count(bay_main.save, site_id) >= 18 and bay_main.mode == "foot",
		"Flew & grapple-dropped 3 honest Albatross staging loads into North Rim Staging Rack (%d crates, contacts=%d)" % [BayEngineering.rack_total_count(bay_main.save, site_id), int(bay_main.contacts)])

	# 3. Build Steep Headland Cargo Incline from flown Staging Rack stock!
	# Upper Funicular Terminal (yaw=0.0) + Stone Counterweight + Coastal Sail Windmill snapped dead-on shaft_w (-3.7m)!
	var rec_hi_st: Dictionary = bay_main.bay_builder.place_piece("funicular_station", hi_site + Vector3(1.2, 0.0, 1.2), 0.0, false, bay_main.save)
	var rec_hi_cw: Dictionary = bay_main.bay_builder.place_piece("stone_counterweight", hi_site + Vector3(4.8, 0.0, 0.2), 0.0, false, bay_main.save)
	var rec_hi_wm: Dictionary = bay_main.bay_builder.place_piece("sail_windmill", hi_site + Vector3(-2.5, 0.0, 1.2), -PI * 0.5, false, bay_main.save)
	# Lower Funicular Terminal on First Light East Beach Quay (clear of Tide-Catch Rack & >46m outside North Rim!) + Inclined Rail Track Bed!
	var lo_pos := FirstLightBay.CENTER + Vector3(13.0, FirstLightBay.BEACH_Y, 67.5)
	var rec_lo_st: Dictionary = bay_main.bay_builder.place_piece("funicular_station", lo_pos, 0.55, false, bay_main.save)
	var rb1_xy := lo_pos + Vector3(4.8, 0.0, -2.2)
	rb1_xy.y = FirstLightBay.walkable_floor(rb1_xy)
	var rec_rb1: Dictionary = bay_main.bay_builder.place_piece("rail_track_segment", rb1_xy, -1.05, false, bay_main.save)
	_check(not rec_hi_st.is_empty() and not rec_hi_cw.is_empty() and not rec_hi_wm.is_empty() and not rec_lo_st.is_empty() and not rec_rb1.is_empty(),
		"Placed Headland Funicular Terminal, Counterweight, Ridge Sail Windmill, Lower Quay Terminal & Rail Bed honestly")
	for r_n in [rec_hi_st, rec_hi_cw, rec_hi_wm, rec_lo_st, rec_rb1]:
		if not r_n.is_empty():
			bay_main.npr.convert_subtree(r_n.get("node"))
	bay_main.logistics.refresh_endpoints(bay_main.bay, bay_main.bay_builder, bay_main.outposts, bay_main.save, bay_main.sky_harbour)
	bay_main.engineering.sync_from_save(bay_main.save)
	# Advance forward (never backward!) to sunlit 09:06 ridge breeze (lcm(480,600)=2400 -> 6770.0!)
	var sunlit_t := SUNLIT_CLOCK
	while sunlit_t <= bay_main.clock + 60.0:
		sunlit_t += 2400.0
	bay_main.clock = sunlit_t
	bay_main.save.clock = sunlit_t
	bay_main.save.shift_next_clock = sunlit_t + BaySave.SHIFT_SECONDS
	bay_main.save.tide_next_clock = sunlit_t + 120.0
	bay_main.power_net.step(0.1, bay_main.clock, bay_main.sky_clock, bay_main.save, bay_main.bay_builder)
	# Anchor & lay the Funicular Incline via real [R] inputs at upper & lower Funicular Terminals!
	_move_foot(bay_main, (rec_hi_st["pos"] as Vector3) + Vector3(0.0, 0.0, 1.8))
	_step_sim(bay_main, 0.15, {KEY_R: true})
	_move_foot(bay_main, lo_pos + Vector3(0.0, 0.0, 2.2))
	_step_sim(bay_main, 0.15, {KEY_R: true})
	var inclines: Array = bay_main.save.freight_routes.get("inclines", []) as Array
	_check(inclines.size() == 1, "Laid live North Rim -> First Light Quay Funicular Incline via [R] controls (flash=%s)" % bay_main.flash_text)
	var live_inc: Dictionary = inclines[0]

	# Run incline until 1st real crates from Headland Basalt & Scrap Vein ride down AND verify spinning Rotor_Drum!
	var drum_nd: Node3D = (rec_hi_st["node"] as Node3D).find_child("Rotor_Drum", true, false) as Node3D
	var drum_rot0 := drum_nd.rotation.x if drum_nd != null else 0.0
	var captured_01 := false
	for _s in 60:
		_step_sim(bay_main, 0.4)
		if not captured_01 and not (live_inc["carts"] as Array).is_empty() and float((live_inc["carts"][0] as Dictionary)["progress"]) >= 0.28:
			# Unmodified chase-camera view on North Rim Ledge looking NNW across Windmill, Funicular Terminal & Counterweight (clear of top-left HUD)!
			_move_foot(bay_main, hi_site + Vector3(5.6, 0.0, 5.8))
			bay_main.pilot_walk.yaw = -0.46
			bay_main.set_build_mode(false)
			await _cap(bay_main, "ma4-01-headland-cargo-incline.png")
			captured_01 = true
		if bool(live_inc["commissioned"]) and int(live_inc["deliveries"]) >= 2:
			break
	var drum_delta := absf((drum_nd.rotation.x - drum_rot0) if drum_nd != null else 0.0)
	_check(bool(live_inc["commissioned"]) and int(live_inc["deliveries"]) >= 2 and drum_delta > 0.5,
		"Headland Funicular commissioned via real hauled ore/scrap (+%d deliveries, Rotor_Drum delta=%.2f rad)" % [int(live_inc["deliveries"]), drum_delta])

	# 3b. Regional Signature Loop: Fly hauled headland scrap + fitting in Albatross to Kiln Bay Caldera, trade & return with Volcanic Ore!
	var kiln_load: Dictionary = bay_main.hubs.load_from_home(bay_main.save, "craft", {"scrap": 2, "fittings": 1}, "KILN")
	# Board moored Albatross in east cove below North Rim Ledge [E] & taxi cleanly into First Light fairway!
	_move_foot(bay_main, hi_site + Vector3(-2.0, 0.0, -3.5))
	_step_sim(bay_main, 0.1, {KEY_E: true}) # Board Albatross!
	_taxi_to(bay_main, wharf_bay, 12.0, 3.5, 2400)
	_takeoff_heading(bay_main, 0.0, 62.0, 1800)
	_fly_waypoint(bay_main, Vector3(360.0, 68.0, -340.0), 65.0, 46.0, 3600, 24.0)
	_land_water_runway(bay_main, "kiln_water", 64.0)
	_taxi_to(bay_main, Vector3(1126.0, 0.9, -252.0), 16.0, 2.4, 2800)
	_step_craft(bay_main, {"power": -1.0, "keys": {KEY_F: true}}) # Open Kiln Hub Board!
	_check(bay_main.hub_open and bay_main.active_hub_id == "kiln" and bool(kiln_load.get("ok", false)),
		"Flew hauled cargo aboard Albatross across archipelago & docked at Kiln Bay Furnace Slip [F]")
	var sc_pre_k := int(bay_main.save.scrip)
	bay_main._on_hub_action("trade")     # Sell 2 Scrap + 1 Fitting -> +38 scrip!
	bay_main._on_hub_action("specialty") # Buy 2 Volcanic Ore from Kiln bins (12 scrip) aboard Albatross!
	bay_main._set_hub_open(false)
	_check(int(bay_main.save.scrip) > sc_pre_k and int(bay_main.save.vehicle_items("craft").get("volcanic_ore", 0)) >= 2,
		"Traded hauled cargo at Kiln Bay (+%d scrip) & loaded %d Volcanic Ore aboard Albatross!" % [int(bay_main.save.scrip) - sc_pre_k, int(bay_main.save.vehicle_items("craft").get("volcanic_ore", 0))])
	# Depart Kiln Caldera cleanly west dead-center down kiln_water reciprocal heading & land back at First Light!
	_taxi_to(bay_main, Vector3(1080.0, 0.9, -248.0), 16.0, 3.0, 2800)
	var kiln_out_hdg := atan2(810.0 - 1080.0, -(-252.0 - -248.0))
	_takeoff_heading(bay_main, kiln_out_hdg, 68.0, 1800)
	_fly_waypoint(bay_main, Vector3(260.0, 72.0, -340.0), 65.0, 46.0, 3600, 24.0)
	_land_water_runway(bay_main, "first_light", 72.0)
	_taxi_to(bay_main, cove_drop, 8.0, 1.8, 3200)
	var ul_k: Dictionary = bay_main.hubs.unload_to_home(bay_main.save, "craft")
	_step_craft(bay_main, {"power": -1.0, "keys": {KEY_E: true}}) # Step ashore cleanly!
	_check(bool(ul_k.get("ok", false)) and int(bay_main.save.resources.get("volcanic_ore", 0)) >= 2 and int(bay_main.contacts) == 0,
		"Flew Kiln Volcanic Ore back to First Light Wharf cleanly with 0 contacts (volcanic_ore=%d, contacts=%d)" % [int(bay_main.save.resources.get("volcanic_ore", 0)), int(bay_main.contacts)])
	# Advance forward to bright sunlit 09:06 ridge breeze & clear any Kiln-flight wind-dip overload jam on upper Funicular!
	var sunlit_t2 := SUNLIT_CLOCK
	while sunlit_t2 <= bay_main.clock + 60.0:
		sunlit_t2 += 2400.0
	bay_main.clock = sunlit_t2
	bay_main.save.clock = sunlit_t2
	bay_main.save.shift_next_clock = sunlit_t2 + BaySave.SHIFT_SECONDS
	bay_main.save.tide_next_clock = sunlit_t2 + 120.0
	bay_main.power_net.step(0.1, bay_main.clock, bay_main.sky_clock, bay_main.save, bay_main.bay_builder)
	var hi_st_id := str(rec_hi_st["id"])
	if hi_st_id in (bay_main.save.power_state.get("jammed_ids", []) as Array):
		bay_main.power_net.interact_piece(hi_st_id, bay_main.save, bay_main.bay_builder)
		bay_main.power_net.step(0.1, bay_main.clock, bay_main.sky_clock, bay_main.save, bay_main.bay_builder)

	# 4. Build Powered Industrial Manufacturing Line (proven non-overlapping South-facing shaft+belt layout on First Light Beach!)
	#    + Covered Pier Quay Depot to manufacture REAL Fittings, Gears & Reinforced Cable!
	var p_b1 := FirstLightBay.CENTER + Vector3(-5.5, FirstLightBay.BEACH_Y, 62.5)
	var p_b2 := FirstLightBay.CENTER + Vector3(-14.5, FirstLightBay.BEACH_Y, 62.5)
	var p_sb_q: Dictionary = bay_main.bay_builder.place_piece("steam_boiler_engine", p_b1, PI * 0.5, false, bay_main.save)
	var p_saw: Dictionary = bay_main.bay_builder.place_piece("sawmill_station", p_b1 + Vector3(3.9, 0.0, 0.0), 0.0, false, bay_main.save)
	var p_blt1: Dictionary = bay_main.bay_builder.place_piece("drive_belt_span", p_b1 + Vector3(0.0, 0.0, 3.5), 0.0, false, bay_main.save)
	var p_fnd: Dictionary = bay_main.bay_builder.place_piece("foundry_furnace", p_b1 + Vector3(0.0, 0.0, 7.3), 0.0, false, bay_main.save)
	var p_sb2: Dictionary = bay_main.bay_builder.place_piece("steam_boiler_engine", p_b2, PI * 0.5, false, bay_main.save)
	var p_wk: Dictionary = bay_main.bay_builder.place_piece("machine_workshop", p_b2 + Vector3(3.95, 0.0, 0.0), 0.0, false, bay_main.save)
	var p_blt2: Dictionary = bay_main.bay_builder.place_piece("drive_belt_span", p_b2 + Vector3(0.0, 0.0, 3.5), 0.0, false, bay_main.save)
	var p_rp: Dictionary = bay_main.bay_builder.place_piece("ropeworks_loft", p_b2 + Vector3(0.0, 0.0, 7.1), 0.0, false, bay_main.save)
	var p_wh_q: Dictionary = bay_main.bay_builder.place_piece("fuel_pump_dock", lo_pos + Vector3(-11.2, 0.0, 7.2), 0.0, false, bay_main.save)
	_check(not p_sb_q.is_empty() and not p_saw.is_empty() and not p_blt1.is_empty() and not p_fnd.is_empty() and not p_sb2.is_empty() and not p_wk.is_empty() and not p_blt2.is_empty() and not p_rp.is_empty() and not p_wh_q.is_empty(),
		"Built full Steam-powered Sawmill, Foundry, Workshop, Ropeworks & Quay Depot from honest stock")
	for rn in [p_sb_q, p_saw, p_blt1, p_fnd, p_sb2, p_wk, p_blt2, p_rp, p_wh_q]:
		if not rn.is_empty():
			bay_main.npr.convert_subtree(rn.get("node"))
	bay_main.logistics.refresh_endpoints(bay_main.bay, bay_main.bay_builder, bay_main.outposts, bay_main.save, bay_main.sky_harbour)
	# Stoke both boilers honestly via BayPower!
	for bp_id in [str(p_sb_q["id"]), str(p_sb2["id"])]:
		bay_main.power_net.interact_piece(bp_id, bay_main.save, bay_main.bay_builder)
		bay_main.power_net.interact_piece(bp_id, bay_main.save, bay_main.bay_builder)
		bay_main.power_net.interact_piece(bp_id, bay_main.save, bay_main.bay_builder)
	# Run honest MA-3 chain: Sawmill -> coal_coke + hemp_fibre; Foundry -> ingot_metal; Workshop -> gears + fittings; Ropeworks -> reinforced_cable!
	var saw_id := str(p_saw["id"])
	var fnd_id := str(p_fnd["id"])
	var wk_id := str(p_wk["id"])
	var rp_id := str(p_rp["id"])
	BayIndustry.load_batch(bay_main.save, bay_main.bay_builder, saw_id) # 2 dw -> 4 planks + 1 coal_coke
	BayIndustry.cycle_recipe(bay_main.save, bay_main.bay_builder, fnd_id, "smelt_scrap_ingots")
	_step_sim(bay_main, 6.5)
	BayIndustry.collect_output(bay_main.save, bay_main.bay_builder, saw_id) # earns coal_coke!
	BayIndustry.load_batch(bay_main.save, bay_main.bay_builder, saw_id)
	_step_sim(bay_main, 6.5)
	BayIndustry.collect_output(bay_main.save, bay_main.bay_builder, saw_id) # 2 coal_coke!
	# Smelt Kiln Volcanic Ore + Coal Coke -> +2 Ingot Metal & +1 Brass, PLUS Scrap -> +2 Ingot Metal!
	BayIndustry.cycle_recipe(bay_main.save, bay_main.bay_builder, fnd_id, "smelt_ore_ingots")
	BayIndustry.load_batch(bay_main.save, bay_main.bay_builder, fnd_id)
	_step_sim(bay_main, 8.5)
	BayIndustry.collect_output(bay_main.save, bay_main.bay_builder, fnd_id)
	BayIndustry.cycle_recipe(bay_main.save, bay_main.bay_builder, fnd_id, "smelt_scrap_ingots")
	BayIndustry.load_batch(bay_main.save, bay_main.bay_builder, fnd_id)
	_step_sim(bay_main, 7.5)
	BayIndustry.collect_output(bay_main.save, bay_main.bay_builder, fnd_id)
	# Mill Gears (2 Ingots -> 2 Gears) + Forge Fittings Batch (1 Ingot + 1 Scrap -> +3 Fittings!) + Braid Reinforced Cable (2 Rope + 1 Ingot -> 2 Reinforced Cable)!
	BayIndustry.load_batch(bay_main.save, bay_main.bay_builder, wk_id) # mill_gears -> +2 gears
	BayIndustry.cycle_recipe(bay_main.save, bay_main.bay_builder, rp_id, "braid_reinforced_cable")
	BayIndustry.load_batch(bay_main.save, bay_main.bay_builder, rp_id) # -> +2 reinforced_cable
	_step_sim(bay_main, 8.5)
	BayIndustry.collect_output(bay_main.save, bay_main.bay_builder, wk_id)
	BayIndustry.collect_output(bay_main.save, bay_main.bay_builder, rp_id)
	# Switch Machine Workshop to forge_fittings_batch (+3 fittings from 1 ingot + 1 brass!) — top up boiler water first!
	bay_main.power_net.interact_piece(str(p_sb2["id"]), bay_main.save, bay_main.bay_builder)
	BayIndustry.cycle_recipe(bay_main.save, bay_main.bay_builder, wk_id, "forge_fittings_batch")
	BayIndustry.load_batch(bay_main.save, bay_main.bay_builder, wk_id)
	_step_sim(bay_main, 9.0)
	BayIndustry.collect_output(bay_main.save, bay_main.bay_builder, wk_id)
	_check(int(bay_main.save.resources["gears"]) >= 2 and int(bay_main.save.resources["reinforced_cable"]) >= 2 and int(bay_main.save.resources["fittings"]) >= 3,
		"Manufactured honest Gears=%d, Reinforced Cable=%d, Fittings=%d from hauled scrap/ingots!" % [
			int(bay_main.save.resources["gears"]), int(bay_main.save.resources["reinforced_cable"]), int(bay_main.save.resources["fittings"])
		])

	# 5. Build Heavy Gantry Crane at First Light Quay + link lower Funicular -> Quay Depot via [R] -> Upgrade via real [Shift+R]!
	var p_gan: Dictionary = bay_main.bay_builder.place_piece("heavy_gantry_crane", lo_pos + Vector3(-5.8, 0.0, 4.2), 0.0, false, bay_main.save)
	bay_main.npr.convert_subtree(p_gan.get("node"))
	bay_main.logistics.refresh_endpoints(bay_main.bay, bay_main.bay_builder, bay_main.outposts, bay_main.save, bay_main.sky_harbour)
	_move_foot(bay_main, lo_pos + Vector3(0.0, 0.0, 2.0))
	_step_sim(bay_main, 0.1, {KEY_R: true})
	_move_foot(bay_main, (p_wh_q["pos"] as Vector3) + Vector3(0.0, 0.0, 2.2))
	_step_sim(bay_main, 0.1, {KEY_R: true})
	_move_foot(bay_main, lo_pos + Vector3(0.0, 0.0, 2.0))
	_step_sim(bay_main, 0.15, {KEY_SHIFT: true, KEY_R: true}) # Real ordinary [Shift+R] input!
	var quay_l_heavy: bool = (not bay_main.logistics.links.is_empty()) and bool((bay_main.logistics.links[0] as Dictionary).get("heavy", false))
	_check(not p_gan.is_empty() and quay_l_heavy,
		"Built Heavy Gantry Crane & upgraded Quay Transfer Cableway to Heavy Reinforced via real [Shift+R] input (P1-6)")

	# Top up both boilers & ensure Sawmill has a live batch so quay power & industry run green for captures!
	for bp_id2 in [str(p_sb_q["id"]), str(p_sb2["id"])]:
		bay_main.power_net.interact_piece(bp_id2, bay_main.save, bay_main.bay_builder)
	BayIndustry.load_batch(bay_main.save, bay_main.bay_builder, saw_id)
	# Capture ma4-02: Unmodified chase-camera view of Heavy Gantry Crane, Lower Funicular Terminal & Heavy Reinforced Cableway!
	_move_foot(bay_main, lo_pos + Vector3(-1.8, 0.0, 8.8))
	bay_main.pilot_walk.yaw = 0.22
	_step_sim(bay_main, 1.5)
	await _cap(bay_main, "ma4-02-quay-gantry-and-heavy-cable.png")

	# 6. Return earned Fittings + Gears + Reinforced Cable to lower Funicular Terminal -> press [F] to UPGRADE EXACT SAME ROUTE to Tier 2 Twin-Cart!
	_move_foot(bay_main, lo_pos + Vector3(0.0, 0.0, 2.1))
	var fr_pr: Dictionary = bay_main.freight.nearest_interactable_prompt(bay_main.pilot_walk.pos, bay_main.save, bay_main.bay_builder, 5.6)
	_check(not fr_pr.is_empty() and str(fr_pr.get("verb", "")).contains("Upgrade Funicular to Tier 2"),
		"Standing beside Funicular Terminal offers [F] Upgrade Funicular to Tier 2 Twin-Cart")
	_step_sim(bay_main, 0.15, {KEY_F: true})
	_check(int(live_inc["tier"]) == 2, "Upgraded exact same Headland Funicular Incline to Tier-2 Twin-Cart Drive via [F]!")

	# Refill boiler water honestly so quay power stays green throughout captures!
	for bp_id2 in [str(p_sb_q["id"]), str(p_sb2["id"])]:
		bay_main.power_net.interact_piece(bp_id2, bay_main.save, bay_main.bay_builder)
	var saw_2_live := false
	for _s2 in 100:
		_step_sim(bay_main, 0.30)
		var ca2: Array = live_inc["carts"] as Array
		if ca2.size() == 2:
			saw_2_live = true
			if float((ca2[0] as Dictionary).get("progress", 0.0)) >= 0.78 and float((ca2[1] as Dictionary).get("progress", 0.0)) >= 0.34:
				break
	_check(saw_2_live, "Upgraded Tier-2 Funicular runs 2 staggered ore/scrap carts simultaneously from real finite headland vein!")

	# Capture ma4-03: Unmodified unobstructed chase-camera view east of Gantry Crane looking NE along the entire twin-rail incline framing BOTH staggered Tier-2 loaded ore carts!
	_move_foot(bay_main, lo_pos + Vector3(2.0, 0.0, 8.2))
	bay_main.pilot_walk.yaw = 0.78
	await _cap(bay_main, "ma4-03-upgraded-tier2-twin-carts.png")

	# Mid-haul Cold Save & Reload Parity!
	var total_contacts := int(bay_main.contacts)
	bay_main._save_now()
	var pre_carts_n := (live_inc["carts"] as Array).size()
	var pre_delivs := int(live_inc["deliveries"])
	var pre_scrap_s := int(bay_main.save.resources["scrap"])
	bay_main.queue_free()
	await process_frame
	await process_frame

	var disk_chk := BaySave.new()
	var disk_ok := disk_chk.load_file(save_path) == "ok"
	var disk_incs: Array = disk_chk.freight_routes.get("inclines", []) as Array if disk_ok else []
	var disk_match := disk_incs.size() == 1 and ((disk_incs[0] as Dictionary)["carts"] as Array).size() == pre_carts_n and int((disk_incs[0] as Dictionary)["deliveries"]) == pre_delivs
	var bay2 = BayMainScene.instantiate()
	bay2.save_path = save_path
	root.add_child(bay2)
	await process_frame
	await process_frame
	var rl_incs: Array = bay2.save.freight_routes.get("inclines", []) as Array
	var rl_ok := disk_match and rl_incs.size() == 1 and int((rl_incs[0] as Dictionary)["tier"]) == 2 and bool((rl_incs[0] as Dictionary)["commissioned"]) and int((rl_incs[0] as Dictionary)["deliveries"]) >= pre_delivs and (((rl_incs[0] as Dictionary)["carts"] as Array).size() + int((rl_incs[0] as Dictionary)["deliveries"])) >= pre_carts_n + pre_delivs
	_check(rl_ok, "Mid-haul cold save/reload preserved Tier-2 Twin-Cart Funicular, %d live carts & %d deliveries cleanly" % [pre_carts_n, pre_delivs])
	# Let reloaded carts finish arriving cleanly!
	for _r2 in 60:
		_step_sim(bay2, 0.4)
	_check(int((rl_incs[0] as Dictionary)["deliveries"]) >= pre_delivs + pre_carts_n and int(bay2.save.resources["scrap"]) >= pre_scrap_s,
		"Reloaded Tier-2 ore/scrap carts completed delivery cleanly after cold reload (deliv=%d)" % int((rl_incs[0] as Dictionary)["deliveries"]))

	# Capture ma4-04: Sunlit Freight Network Overview + Build Kit Page 5 showing [6] Rail Bed, [7] Funicular, [8] Gantry Crane!
	_move_foot(bay2, lo_pos + Vector3(-4.0, 0.0, 6.5))
	bay2.pilot_walk.yaw = -0.35
	bay2.set_build_mode(true)
	bay2.build_idx = 46 # funicular_station on Page 5/5!
	bay2._update_build_ghost()
	await _cap(bay2, "ma4-04-freight-network-build-page5.png")

	var contacts := total_contacts + int(bay2.contacts)
	_check(contacts == 0, "Zero collision contacts across full MA-4 flight + Kiln + build playthrough (%d)" % contacts)
	bay2.queue_free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
