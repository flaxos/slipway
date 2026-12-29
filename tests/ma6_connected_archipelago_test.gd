extends SceneTree
## Mechanical Archipelago · Sprint MA-6 · Connected Archipelago Topography, Settlement Growth,
## Regional Industrial Skylines, Animated Landmarks, Aircraft Dispatches & 7-Bed Spatial Audio Test.
##
## Usage:
##   Forward+ High:  godot --path . --script tests/ma6_connected_archipelago_test.gd -- --shots-dir=docs/evidence/ma6-archipelago/high
##   Compat Low:     godot --path . --rendering-method gl_compatibility --script tests/ma6_connected_archipelago_test.gd -- --low --shots-dir=docs/evidence/ma6-archipelago/low
##   Headless fast:  godot --headless --path . --script tests/ma6_connected_archipelago_test.gd -- --no-shots

const BayMain = preload("res://game/bay/bay_main.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const RaftLayout = preload("res://game/world/far_lantern_layout.gd")
const AtollReef = preload("res://game/world/atoll_reef.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const LagoonAudio = preload("res://game/lagoon_audio.gd")

var fails: Array[String] = []
var passes := 0
var _shots_dir := ""
var _no_shots := false
var _low_mode := false

func check(ok: bool, msg: String) -> void:
	if ok:
		passes += 1
	else:
		fails.append(msg)
		print("FAIL: ", msg)

func _wait_frames(n := 4) -> void:
	for _i in n:
		await process_frame

func _snap(name: String) -> void:
	if _no_shots or _shots_dir.is_empty():
		return
	await _wait_frames(6)
	var img := root.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		check(false, "Screenshot empty: " + name)
		return
	var path := _shots_dir.path_join(name)
	var err := img.save_png(path)
	check(err == OK, "Saved capture %s (err=%d)" % [name, err])
	print("SHOT: ", path, " (", img.get_width(), "x", img.get_height(), ")")

func _spawn_world() -> Node3D:
	var w: Node3D = BayMain.new()
	w.no_save = true
	root.add_child(w)
	await _wait_frames(3)
	return w

func _despawn(w: Node) -> void:
	if w != null and is_instance_valid(w):
		w.queue_free()
	await _wait_frames(3)

func _add_piece(w, kit_id: String, pos: Vector3, yaw := 0.0) -> Dictionary:
	var rec: Dictionary = w.bay_builder.place_piece(kit_id, pos, yaw, true, w.save)
	if not rec.is_empty():
		w.bay_builder.sync_to_save(w.save)
	return rec

func _find_rotor_in_piece(w, pid: String, rname: String) -> Node3D:
	for rec in w.bay_builder.placed:
		if str(rec.get("id", "")) == pid:
			var n: Node3D = rec.get("node") as Node3D
			if n != null:
				return BayArchipelagoGrowth._find_child_by_name(n, rname)
	return null

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots-dir="):
			_shots_dir = a.substr("--shots-dir=".length())
		elif a == "--no-shots":
			_no_shots = true
		elif a == "--low":
			_low_mode = true
	if not _no_shots and not _shots_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_shots_dir)
	call_deferred("_run_all")

func _run_all() -> void:
	print("=== MA-6 CONNECTED ARCHIPELAGO SUITE (low=%s, shots=%s) ===" % [str(_low_mode), "off" if _no_shots else _shots_dir])
	await _run_part_a()
	if not _no_shots and not _shots_dir.is_empty():
		await _run_part_b_captures()
	print("MA-6 SUMMARY: %d passed, %d failed" % [passes, fails.size()])
	for f in fails:
		print("  - ", f)
	quit(0 if fails.is_empty() else 1)

# ==============================================================================
# PART A — TOPOGRAPHY, GROWTH, SKYLINES, AIRCRAFT VALUE, ANIMATION, AUDIO, SAVE
# ==============================================================================
func _run_part_a() -> void:
	# 1. KitCatalog frozen & MA-6 Blender GLBs load with intact Rotor_* nodes
	var all_kit := KitCatalog.all_pieces()
	check(all_kit.size() == 51, "KitCatalog remains cleanly frozen at 51 pieces (0..50), got %d" % all_kit.size())
	var glb_flume := KitVisuals.build_hero_prop("ma6_waterwheel_flume")
	var glb_stall := KitVisuals.build_hero_prop("ma6_terraced_stall")
	var glb_sign := KitVisuals.build_hero_prop("ma6_district_signboard")
	var glb_chim := KitVisuals.build_hero_prop("ma6_skyline_chimney")
	check(glb_flume != null, "ma6_waterwheel_flume.glb loads via KitVisuals.build_hero_prop")
	check(glb_stall != null, "ma6_terraced_stall.glb loads via KitVisuals.build_hero_prop")
	check(glb_sign != null, "ma6_district_signboard.glb loads via KitVisuals.build_hero_prop")
	check(glb_chim != null, "ma6_skyline_chimney.glb loads via KitVisuals.build_hero_prop")
	check(BayArchipelagoGrowth._find_child_by_name(glb_flume, "Rotor_FlumeWheel") != null, "ma6_waterwheel_flume contains Rotor_FlumeWheel")
	check(BayArchipelagoGrowth._find_child_by_name(glb_sign, "Rotor_Vane") != null, "ma6_district_signboard contains Rotor_Vane")
	check(BayArchipelagoGrowth._find_child_by_name(glb_chim, "Rotor_Turbine") != null, "ma6_skyline_chimney contains Rotor_Turbine")
	for g in [glb_flume, glb_stall, glb_sign, glb_chim]:
		if g != null:
			g.free()

	var w: Node3D = await _spawn_world()
	check(w.archipelago_growth != null, "BayMain instantiates BayArchipelagoGrowth")

	# 2. Multi-region topography engineering proofs + geometric grounding audit across ALL 7 districts!
	var flume_pts: Array[Vector3] = BayArchipelagoGrowth.active_flume_positions()
	var wren_wf: Vector3 = flume_pts[0]
	var kiln_gf: Vector3 = flume_pts[1]
	var fl_tide := FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y, 56.0)
	var fl_dry := FirstLightBay.CENTER + Vector3(0.0, 14.5, 92.0)
	var raft_lag := Vector3(-1168.0, RaftLayout.DECK_Y, -590.0)
	var atoll_p := AtollReef.ATOLL_CENTER + Vector3(48.0, AtollReef.PIER_Y, -35.0)

	# Programmatic grounding & non-clipping guard across ALL 7 districts & 2 waterfall flumes!
	var d_anchors: Dictionary = BayArchipelagoGrowth._district_anchors()
	# Port Orlov props strictly on western timber service quay X[-1220.8..-1207.2], Z[-1410.8..-1385.2], Y=2.70
	var orl_a: Dictionary = d_anchors["orlov"]
	var orl_pts: Array[Vector3] = [(orl_a["sign"] as Dictionary)["pos"], (orl_a["chimney"] as Dictionary)["pos"]]
	for ost in (orl_a["stalls"] as Array):
		orl_pts.append((ost as Dictionary)["pos"])
	for op in orl_pts:
		check(op.x >= -1220.5 and op.x <= -1207.5 and op.z >= -1410.5 and op.z <= -1385.5 and is_equal_approx(op.y, 2.70), "Orlov growth prop grounded on Western Timber Quay: %s" % str(op))
	# Bellwater props strictly on South Packet Pier X[-394..-358], Z[-2359..-2345], Y=1.59
	var bw_a: Dictionary = d_anchors["bellwater"]
	var bw_pts: Array[Vector3] = [(bw_a["sign"] as Dictionary)["pos"], (bw_a["chimney"] as Dictionary)["pos"]]
	for bst in (bw_a["stalls"] as Array):
		bw_pts.append((bst as Dictionary)["pos"])
	for bp in bw_pts:
		check(bp.x >= -393.0 and bp.x <= -359.0 and bp.z >= -2358.5 and bp.z <= -2346.0 and is_equal_approx(bp.y, 1.59), "Bellwater growth prop grounded on South Packet Pier: %s" % str(bp))
	# Kiln Geothermal Flume strictly north of Stone Quay edge Z=-288.0 & west of Ore Bins X=1152.0; Chimney clear of Shift Houses!
	check(kiln_gf.z <= -290.5 and kiln_gf.x <= 1148.0, "Kiln Geothermal Flume grounded cleanly on West Engine Quay clear of edge & ore bins")
	var kiln_ch: Vector3 = (d_anchors["kiln"]["chimney"] as Dictionary)["pos"]
	check(kiln_ch.x >= 1230.0 and kiln_ch.z >= -309.5, "Kiln Skyline Chimney clear east of Shift Houses on Town Promenade")
	# Wren's Flume, 3-tier Stalls & Chimney clear of Workshop, LiftCage, top_stn CondensateTank, RefurbishedSilkRun & Crown Cottages!
	check(wren_wf.z >= -345.1 and wren_wf.z <= -344.5 and wren_wf.x >= 101.6 and wren_wf.x <= 102.4, "Wren's Waterfall Flume clear south of Workshop roof/eave & 4-corner supported on Sea-Cave Pier")
	var wr_stalls: Array = d_anchors["wrens"]["stalls"] as Array
	var wr_st1: Vector3 = (wr_stalls[0] as Dictionary)["pos"]
	var wr_st2: Vector3 = (wr_stalls[1] as Dictionary)["pos"]
	var wr_st3: Vector3 = (wr_stalls[2] as Dictionary)["pos"]
	var wr_ch: Vector3 = (d_anchors["wrens"]["chimney"] as Dictionary)["pos"]
	check(wr_st1.x >= 111.8 and wr_st1.x <= 114.2 and wr_st1.z >= -346.0 and is_equal_approx(wr_st1.y, WrensLayout.QUAY_Y), "Wren's Stall 1 clear on Sea-Cave Pier between Signboard & LiftCage")
	check(wr_st2.x >= 123.2 and wr_st2.x <= 124.2 and wr_st2.z >= -350.6 and wr_st2.z <= -350.15 and is_equal_approx(wr_st2.y, WrensLayout.LOOM_Y), "Wren's Stall 2 clear on Upper Loom Terrace of Sea rail, Backstay, top_stn tank & RefurbishedSilkRun")
	check(wr_st3.x >= 100.0 and wr_st3.x <= 103.0 and wr_st3.z >= -372.8 and wr_st3.z <= -369.5 and is_equal_approx(wr_st3.y, WrensLayout.CROWN_Y), "Wren's Stall 3 clear on Crown Viewpoint deck south of Cottages & east of Runway")
	check(wr_ch.x >= 116.8 and wr_ch.x <= 118.2 and wr_ch.z >= -344.0 and wr_ch.z <= -342.8 and is_equal_approx(wr_ch.y, WrensLayout.QUAY_Y), "Wren's Skyline Chimney clear on Sea-Cave Pier east apron south of LiftCage")
	# Coral Atoll Chimney strictly on flat NE Sand Cay in open courtyard between Cottage 1 (X<=48.1) & Cottage 0 (X>=55.8)!
	var at_ch_loc: Vector3 = ((d_anchors["atoll"]["chimney"] as Dictionary)["pos"] as Vector3) - AtollReef.ATOLL_CENTER
	check(at_ch_loc.x >= 50.0 and at_ch_loc.x <= 54.0 and at_ch_loc.z >= -58.0 and at_ch_loc.z <= -54.5 and is_equal_approx(AtollReef.cay_height_at(at_ch_loc.x, at_ch_loc.z), AtollReef.PIER_Y), "Coral Atoll Chimney centered in open NE Cay courtyard clear of both Cistern Cottages")
	var fl_ch: Vector3 = (d_anchors["far_lantern"]["chimney"] as Dictionary)["pos"]
	check(fl_ch.x >= -1155.0 and fl_ch.x <= -1145.0, "Far Lantern Skyline Chimney grounded on East Barge deck clear of cabins & Loop 2 breezeway")

	var wp_wren := BayPower.water_site_profile(wren_wf)
	var wp_kiln := BayPower.water_site_profile(kiln_gf)
	var wp_fl := BayPower.water_site_profile(fl_tide)
	var wp_dry := BayPower.water_site_profile(fl_dry)
	var wp_raft := BayPower.water_site_profile(raft_lag)
	check(bool(wp_wren["ok"]) and is_equal_approx(float(wp_wren["torque_mult"]), 1.25), "Wren's Waterfall grants +25% waterwheel torque bonus")
	check(bool(wp_kiln["ok"]) and is_equal_approx(float(wp_kiln["torque_mult"]), 1.25), "Kiln Geothermal Runoff grants +25% waterwheel torque bonus")
	check(bool(wp_fl["ok"]) and is_equal_approx(float(wp_fl["torque_mult"]), 1.0), "First Light tidal shoreline grants 1.0x waterwheel access")
	check(not bool(wp_dry["ok"]), "Dry high cliff refuses waterwheel water access")
	check(bool(wp_raft["ok"]) and is_equal_approx(float(wp_raft["torque_mult"]), 1.0), "Far Lantern floating barge lagoon grants 1.0x tidal waterwheel access")

	var rp_atoll := BayArchipelagoGrowth.region_engineering_profile(atoll_p)
	check(str(rp_atoll["topo_class"]) == "isolated_outer_island" and bool(rp_atoll["requires_aircraft"]), "Atoll profile flags isolated outer island requiring aircraft")
	var rp_raft := BayArchipelagoGrowth.region_engineering_profile(raft_lag)
	check(str(rp_raft["topo_class"]) == "floating_barge_lagoon", "Far Lantern profile flags floating_barge_lagoon")

	# Live BayPower solve: Wren waterfall wheel (90 Tq) > First Light tidal wheel (72 Tq) > dry cliff wheel (0 Tq NO WATER)
	var ww_wren := _add_piece(w, "waterwheel_mill", wren_wf)
	var ww_kiln := _add_piece(w, "waterwheel_mill", kiln_gf)
	var ww_fl := _add_piece(w, "waterwheel_mill", fl_tide)
	var ww_dry := _add_piece(w, "waterwheel_mill", fl_dry)
	check(not ww_wren.is_empty() and not ww_kiln.is_empty() and not ww_fl.is_empty() and not ww_dry.is_empty(), "Placed regional waterwheels for topography comparison")

	# Windmill ridge vs sheltered cove comparison at identical clock
	var wm_cove := _add_piece(w, "sail_windmill", FirstLightBay.CENTER + Vector3(12.0, FirstLightBay.BEACH_Y, 54.0))
	var wm_ridge := _add_piece(w, "sail_windmill", FirstLightBay.CENTER + Vector3(12.0, 21.0, 88.0))
	var wind_clock := 190.0
	var ev_cove := BayPower.evaluate_windmill(wm_cove["pos"] as Vector3, w.sky_clock, wind_clock)
	var ev_ridge := BayPower.evaluate_windmill(wm_ridge["pos"] as Vector3, w.sky_clock, wind_clock)
	check(float(ev_ridge["ridge_bonus"]) > float(ev_cove["ridge_bonus"]) + 0.12, "Exposed high ridge windmill has >+12%% elevation bonus over sheltered cove (%.2f vs %.2f)" % [float(ev_ridge["ridge_bonus"]), float(ev_cove["ridge_bonus"])])
	check(float(ev_ridge["factor"]) > float(ev_cove["factor"]) + 0.04, "High ridge windmill outputs higher factor/torque than sheltered cove (%.2f vs %.2f)" % [float(ev_ridge["factor"]), float(ev_cove["factor"])])
	check(str(ev_ridge["topo_tag"]).begins_with("EXPOSED RIDGE") and str(ev_cove["topo_tag"]) == "SHELTERED COVE", "Windmill topography tags distinguish EXPOSED RIDGE vs SHELTERED COVE (got %s / %s)" % [str(ev_ridge["topo_tag"]), str(ev_cove["topo_tag"])])

	w.power_net.step(0.1, wind_clock, w.sky_clock, w.save, w.bay_builder)
	var st_ww_wren: Dictionary = w.power_net.node_status.get(str(ww_wren["id"]), {})
	var st_ww_kiln: Dictionary = w.power_net.node_status.get(str(ww_kiln["id"]), {})
	var st_ww_fl: Dictionary = w.power_net.node_status.get(str(ww_fl["id"]), {})
	var st_ww_dry: Dictionary = w.power_net.node_status.get(str(ww_dry["id"]), {})
	check(absf(float(st_ww_wren.get("available_torque", 0.0)) - 90.0) <= 0.5, "Wren Waterfall waterwheel produces 90.0 Tq (+25%%), got %.1f" % float(st_ww_wren.get("available_torque", 0.0)))
	check(absf(float(st_ww_kiln.get("available_torque", 0.0)) - 90.0) <= 0.5, "Kiln Geothermal waterwheel produces 90.0 Tq (+25%%), got %.1f" % float(st_ww_kiln.get("available_torque", 0.0)))
	check(absf(float(st_ww_fl.get("available_torque", 0.0)) - 72.0) <= 0.5, "First Light tidal waterwheel produces 72.0 Tq (1.0x), got %.1f" % float(st_ww_fl.get("available_torque", 0.0)))
	check(float(st_ww_dry.get("available_torque", 0.0)) <= 0.1 and str(st_ww_dry.get("status", "")) == "NO WATER", "Dry cliff waterwheel produces 0 Tq with NO WATER status (got %s)" % str(st_ww_dry.get("status", "")))

	# 3. Baseline 7-Bed Spatial Audio Verification (idle muted vs active running!)
	var w_audio: Node = await _spawn_world()
	w_audio.bay_ambience.sync_mechanical_audio(w_audio.audio_cues, w_audio.bay_builder, w_audio.power_net, w_audio.industry, w_audio.logistics, w_audio.freight, w_audio.skycars, w_audio.archipelago_growth, w_audio.sky_clock, 180.0, FirstLightBay.CENTER, w_audio.save)
	var tel_idle: Dictionary = w_audio.audio_cues.mechanical_audio_telemetry()
	for mid in LagoonAudio.MECH_AUDIO_IDS:
		var entry: Dictionary = tel_idle.get(mid, {})
		var p3_idle: AudioStreamPlayer3D = w_audio.audio_cues.spatial_3d.get(mid) as AudioStreamPlayer3D
		check(p3_idle != null, "Spatial 3D audio player registered for %s" % mid)
		check(float(entry.get("rms", 0.0)) > 0.015, "Synthesized PCM waveform for %s has real non-zero RMS (%.4f)" % [mid, float(entry.get("rms", 0.0))])
		check(not bool(entry.get("active", true)) and float(entry.get("db", 0.0)) <= -55.0 and (p3_idle == null or not p3_idle.playing), "Spatial bed %s is cleanly muted & stopped when idle (%.1f dB)" % [mid, float(entry.get("db", 0.0))])

	# Verify halted powered factory (MISSING INPUT) does NOT trigger mech_gears, and idle cableway does NOT trigger mech_cable!
	var a_ww_h := _add_piece(w_audio, "waterwheel_mill", FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y, 56.0))
	var a_saw_h := _add_piece(w_audio, "sawmill_station", FirstLightBay.CENTER + Vector3(-12.2, FirstLightBay.BEACH_Y, 56.0))
	w_audio.power_net.step(0.1, 190.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder)
	w_audio.industry.step(0.1, w_audio.save, w_audio.bay_builder, w_audio.power_net, w_audio.logistics)
	w_audio.bay_ambience.sync_mechanical_audio(w_audio.audio_cues, w_audio.bay_builder, w_audio.power_net, w_audio.industry, w_audio.logistics, w_audio.freight, w_audio.skycars, w_audio.archipelago_growth, w_audio.sky_clock, 190.0, FirstLightBay.CENTER + Vector3(-12.0, 2.0, 56.0), w_audio.save)
	var tel_halted: Dictionary = w_audio.audio_cues.mechanical_audio_telemetry()
	check(not bool((tel_halted["mech_gears"] as Dictionary).get("active", true)), "Halted Sawmill (MISSING INPUT) does NOT emit false mech_gears audio")
	# Also verify a stopped/unpowered LOADED cableway (carrying != "", connected unfueled Diesel -> NO FUEL/NO POWER) does NOT emit false mech_cable audio!
	var a_unpw_eng := _add_piece(w_audio, "diesel_generator_engine", FirstLightBay.CENTER + Vector3(-19.15, FirstLightBay.BEACH_Y, 71.0), PI * 0.5)
	var a_up_cab := _add_piece(w_audio, "rope_drum_winch", FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y, 71.0), 0.0)
	var a_src_cab := _add_piece(w_audio, "sawmill_station", FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y, 77.0), 0.0)
	var a_dn_cab := _add_piece(w_audio, "warehouse_depot", FirstLightBay.CENTER + Vector3(-8.0, FirstLightBay.BEACH_Y, 71.0), 0.0)
	w_audio.save.cable_spools = 4
	w_audio.logistics.refresh_endpoints(w_audio.bay, w_audio.bay_builder, w_audio.outposts, w_audio.save, w_audio.sky_harbour)
	var stop_r1: Dictionary = w_audio.logistics.add_link("piece:" + str(a_src_cab["id"]), "piece:" + str(a_up_cab["id"]), w_audio.save, true)
	var stop_r2: Dictionary = w_audio.logistics.add_link("piece:" + str(a_up_cab["id"]), "piece:" + str(a_dn_cab["id"]), w_audio.save, true)
	var stop_link: Dictionary = (stop_r2.get("link", {}) as Dictionary)
	var stop_lid := str(stop_link.get("id", ""))
	if not stop_lid.is_empty():
		stop_link["carrying"] = "planks"
		stop_link["progress"] = 0.45
	w_audio.power_net.step(0.1, 190.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder)
	var stop_pq: Dictionary = w_audio.power_net.query_machine_power(str(a_up_cab["id"]))
	w_audio.logistics.step(0.1, 190.0, w_audio.save, "", Vector3.ZERO, 1.0, {}, w_audio.bay_builder, 0.0, {}, w_audio.power_net)
	w_audio.bay_ambience.sync_mechanical_audio(w_audio.audio_cues, w_audio.bay_builder, w_audio.power_net, w_audio.industry, w_audio.logistics, w_audio.freight, w_audio.skycars, w_audio.archipelago_growth, w_audio.sky_clock, 190.0, FirstLightBay.CENTER + Vector3(-12.0, 2.0, 71.0), w_audio.save)
	var tel_stopped_cab: Dictionary = w_audio.audio_cues.mechanical_audio_telemetry()
	check(bool(stop_pq.get("connected", false)) and not bool(stop_pq.get("powered", true)) and bool(stop_link.get("active", false)) and str(stop_link.get("carrying", "")) == "planks" and not w_audio.logistics.hauling_link_ids.has(stop_lid) and not bool((tel_stopped_cab["mech_cable"] as Dictionary).get("active", true)), "Stopped/unpowered loaded cableway preserves crate without emitting false mech_cable audio (status=%s)" % str(stop_link.get("status", "")))
	w_audio.logistics.remove_links_for_piece(str(a_up_cab["id"]), w_audio.save, true)
	for tmp_p in [a_dn_cab, a_src_cab, a_up_cab, a_unpw_eng]:
		w_audio.bay_builder.deconstruct_piece(str(tmp_p["id"]), w_audio.save, false, true, w_audio.logistics)
	w_audio.bay_builder.deconstruct_piece(str(a_saw_h["id"]), w_audio.save, false, true, w_audio.logistics)
	w_audio.bay_builder.deconstruct_piece(str(a_ww_h["id"]), w_audio.save, false, true, w_audio.logistics)
	w_audio.power_net.step(0.1, 190.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder)
	w_audio.industry.step(0.1, w_audio.save, w_audio.bay_builder, w_audio.power_net, w_audio.logistics)
	w_audio.bay_ambience.sync_mechanical_audio(w_audio.audio_cues, w_audio.bay_builder, w_audio.power_net, w_audio.industry, w_audio.logistics, w_audio.freight, w_audio.skycars, w_audio.archipelago_growth, w_audio.sky_clock, 190.0, FirstLightBay.CENTER, w_audio.save)
	var tel_decon: Dictionary = w_audio.audio_cues.mechanical_audio_telemetry()
	check(not bool((tel_decon["mech_waterwheel"] as Dictionary).get("active", true)) and not (w_audio.audio_cues.spatial_3d["mech_waterwheel"] as AudioStreamPlayer3D).playing, "Deconstructing Waterwheel cleanly re-mutes & stops mech_waterwheel")

	# Regional Waterfall Flume activates mech_waterwheel when visiting Wren's Waterfall even with zero placed wheels!
	w_audio.bay_ambience.sync_mechanical_audio(w_audio.audio_cues, w_audio.bay_builder, w_audio.power_net, w_audio.industry, w_audio.logistics, w_audio.freight, w_audio.skycars, w_audio.archipelago_growth, w_audio.sky_clock, 180.0, wren_wf, w_audio.save)
	var tel_wf: Dictionary = w_audio.audio_cues.mechanical_audio_telemetry()
	check(bool((tel_wf["mech_waterwheel"] as Dictionary).get("active", false)) and float((tel_wf["mech_waterwheel"] as Dictionary).get("db", -60.0)) > -20.0, "Wren's Waterfall Flume activates spatial mech_waterwheel audio")

	# Now build & run all 7 machinery types in w_audio and verify all 7 spatial beds go live at exact machine coordinates!
	var a_ww := _add_piece(w_audio, "waterwheel_mill", FirstLightBay.CENTER + Vector3(-16.0, FirstLightBay.BEACH_Y, 56.0))
	var a_wm := _add_piece(w_audio, "sail_windmill", FirstLightBay.CENTER + Vector3(-8.0, FirstLightBay.BEACH_Y, 56.0))
	var a_st := _add_piece(w_audio, "steam_boiler_engine", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 56.0))
	var a_ds := _add_piece(w_audio, "diesel_generator_engine", FirstLightBay.CENTER + Vector3(8.0, FirstLightBay.BEACH_Y, 56.0))
	# Place Brass Gear Wheel directly on Diesel Generator's shaft_s (+1.6 Z + 1.1 Z = 2.7 m socket kiss!)
	var a_gw := _add_piece(w_audio, "brass_gear_wheel", FirstLightBay.CENTER + Vector3(8.0, FirstLightBay.BEACH_Y, 58.7))
	w_audio.save.resources["driftwood"] = 30
	w_audio.save.resources["planks"] = 30
	w_audio.save.resources["fittings"] = 16
	w_audio.save.resources["rope"] = 24
	w_audio.save.resources["reinforced_cable"] = 20
	w_audio.save.resources["gears"] = 16
	w_audio.save.resources["shafts"] = 16
	w_audio.save.fuel_drums = 12
	w_audio.save.cable_spools = 10
	w_audio.power_net.step(0.1, 190.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder)
	var f_st: Dictionary = w_audio.power_net.interact_piece(str(a_st["id"]), w_audio.save, w_audio.bay_builder)
	var f_ds: Dictionary = w_audio.power_net.interact_piece(str(a_ds["id"]), w_audio.save, w_audio.bay_builder)
	check(bool(f_st.get("ok", false)) and bool(f_ds.get("ok", false)), "Loaded fuel into Steam Boiler and Diesel Generator")
	# Active freight incline: place Waterwheel on -X side of lower Funicular Terminal at z=56.0 (tidal shoreline water!) + Warehouse sink at upper terminal
	var inc_a := _add_piece(w_audio, "funicular_station", FirstLightBay.CENTER + Vector3(-24.0, FirstLightBay.BEACH_Y, 56.0))
	var inc_b := _add_piece(w_audio, "funicular_station", FirstLightBay.CENTER + Vector3(-24.0, FirstLightBay.BEACH_Y + 6.0, 80.0))
	var _inc_sink := _add_piece(w_audio, "warehouse_depot", FirstLightBay.CENTER + Vector3(-19.5, FirstLightBay.BEACH_Y + 6.0, 80.0))
	var inc_drv := _add_piece(w_audio, "waterwheel_mill", FirstLightBay.CENTER + Vector3(-27.75, FirstLightBay.BEACH_Y, 56.0))
	var cr_inc: Dictionary = w_audio.freight.add_incline(str(inc_a["id"]), str(inc_b["id"]), w_audio.save, w_audio.bay_builder, FirstLightBay.CENTER, true)
	check(bool(cr_inc.get("ok", false)), "Created active freight incline for audio check (%s)" % str(cr_inc.get("reason", "ok")))
	# Refresh logistics endpoints & load a physical plank crate onto inc_a's buffer so the funicular cart launches live!
	w_audio.logistics.refresh_endpoints(w_audio.bay, w_audio.bay_builder, w_audio.outposts, w_audio.save, w_audio.sky_harbour)
	w_audio.logistics.node_buffers["piece:" + str(inc_a["id"])] = ["planks"]
	# Also verify steep grade counterweight torque relief in MA-6 topography checks!
	var steep_tq_no_cw: float = BayFreight.extra_torque_load_for_piece(str(inc_a["id"]), w_audio.save, w_audio.bay_builder)
	var _cw_top := _add_piece(w_audio, "stone_counterweight", (inc_b["pos"] as Vector3) + Vector3(3.0, 0.0, 0.0))
	var steep_tq_with_cw: float = BayFreight.extra_torque_load_for_piece(str(inc_a["id"]), w_audio.save, w_audio.bay_builder)
	check(steep_tq_no_cw > 0.0 and steep_tq_with_cw < steep_tq_no_cw * 0.70, "Steep incline grade torque load drops cleanly with upper Stone Counterweight (%.1f -> %.1f)" % [steep_tq_no_cw, steep_tq_with_cw])
	# Skycar line in active test_run state (two stations + boarding platforms + rotated Diesel Generator shaft-kissing -X + rebuilt nav_graph!)
	var sc_a := _add_piece(w_audio, "skycar_drive_station", FirstLightBay.CENTER + Vector3(16.0, FirstLightBay.BEACH_Y, 58.0))
	var sc_b := _add_piece(w_audio, "skycar_drive_station", FirstLightBay.CENTER + Vector3(16.0, FirstLightBay.BEACH_Y, 80.0))
	var _sc_pa := _add_piece(w_audio, "skycar_boarding_platform", FirstLightBay.CENTER + Vector3(16.0, FirstLightBay.BEACH_Y, 53.3))
	var _sc_pb := _add_piece(w_audio, "skycar_boarding_platform", FirstLightBay.CENTER + Vector3(16.0, FirstLightBay.BEACH_Y, 84.7))
	var sc_eng := _add_piece(w_audio, "diesel_generator_engine", FirstLightBay.CENTER + Vector3(11.8, FirstLightBay.BEACH_Y, 58.0), PI * 0.5)
	w_audio.power_net.interact_piece(str(sc_eng["id"]), w_audio.save, w_audio.bay_builder)
	w_audio.save.residents.append({"id": "crew_audio_op", "name": "Operator Mae", "role": "Skycar Operator"})
	w_audio.visitors.rebuild_nav_graph(w_audio.bay, w_audio.bay_builder, w_audio.save)
	var sc_cr: Dictionary = w_audio.skycars.add_line(str(sc_a["id"]), str(sc_b["id"]), w_audio.save, w_audio.bay_builder, w_audio.visitors.nav_graph, FirstLightBay.CENTER, true)
	check(bool(sc_cr.get("ok", false)), "Created Skycar line for spatial audio check (%s)" % str(sc_cr.get("reason", "ok")))
	var sc_lid := str((sc_cr.get("line", {}) as Dictionary).get("id", ""))
	w_audio.power_net.step(0.2, 190.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder)
	var sc_tr_res: Dictionary = w_audio.skycars.start_test_run(sc_lid, w_audio.save, w_audio.bay_builder, w_audio.power_net, w_audio.visitors.nav_graph, 190.0, w_audio.sky_clock)
	check(bool(sc_tr_res.get("ok", false)), "Started Skycar commissioning test run for spatial audio (%s)" % str(sc_tr_res.get("reason", "ok")))

	# Step power, freight, skycars, and sync mechanical audio!
	w_audio.power_net.step(0.2, 190.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder)
	w_audio.freight.step(0.25, w_audio.save, w_audio.bay_builder, w_audio.power_net, w_audio.logistics, w_audio.visitors)
	w_audio.skycars.step(0.25, 190.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder, w_audio.power_net, w_audio.visitors.nav_graph)
	w_audio.bay_ambience.sync_mechanical_audio(w_audio.audio_cues, w_audio.bay_builder, w_audio.power_net, w_audio.industry, w_audio.logistics, w_audio.freight, w_audio.skycars, w_audio.archipelago_growth, w_audio.sky_clock, 190.0, FirstLightBay.CENTER + Vector3(0.0, 2.0, 56.0), w_audio.save)
	var tel_live: Dictionary = w_audio.audio_cues.mechanical_audio_telemetry()
	for mid in LagoonAudio.MECH_AUDIO_IDS:
		var e: Dictionary = tel_live.get(mid, {})
		check(bool(e.get("active", false)) and float(e.get("db", -60.0)) > -18.0, "Live spatial audio bed %s is active & audible (%.1f dB)" % [mid, float(e.get("db", -60.0))])
	check((tel_live["mech_steam"]["pos"] as Vector3).distance_to((a_st["pos"] as Vector3) + Vector3(0.0, 2.2, 0.0)) < 1.5, "mech_steam spatial audio positioned accurately on running Steam Boiler")
	check((tel_live["mech_diesel"]["pos"] as Vector3).distance_to((a_ds["pos"] as Vector3) + Vector3(0.0, 1.8, 0.0)) < 6.0, "mech_diesel spatial audio positioned accurately on running Diesel Generator")

	# Also prove commissioned service_open==true Skycar line stays audible when docked (exact schema key!) and does NOT anchor to camera focus_pos!
	for _sstep in 120:
		w_audio.skycars.step(0.25, 192.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder, w_audio.power_net, w_audio.visitors.nav_graph)
	var sc_op_res: Dictionary = w_audio.skycars.assign_operator(sc_lid, "crew_audio_op", w_audio.save, w_audio.bay_builder, w_audio.visitors.nav_graph)
	w_audio.skycars.step(0.1, 193.0, w_audio.sky_clock, w_audio.save, w_audio.bay_builder, w_audio.power_net, w_audio.visitors.nav_graph)
	check(bool(sc_op_res.get("ok", false)), "Commissioned & staffed Skycar line for service_open audio proof")
	var far_cam := FirstLightBay.CENTER + Vector3(60.0, 20.0, 0.0)
	w_audio.bay_ambience.sync_mechanical_audio(w_audio.audio_cues, w_audio.bay_builder, w_audio.power_net, w_audio.industry, w_audio.logistics, w_audio.freight, w_audio.skycars, w_audio.archipelago_growth, w_audio.sky_clock, 193.0, far_cam, w_audio.save)
	var tel_open: Dictionary = w_audio.audio_cues.mechanical_audio_telemetry()
	check(bool((tel_open["mech_skycar_bell"] as Dictionary).get("active", false)) and ((tel_open["mech_skycar_bell"] as Dictionary)["pos"] as Vector3).distance_to(far_cam) > 20.0, "Commissioned service_open Skycar line plays spatial audio anchored at cabin/station (not camera)")

	# Rotor animation proof on placed powered machinery (Waterwheel Rotor_Wheel & Diesel Rotor_Flywheel)!
	var r_ww := _find_rotor_in_piece(w_audio, str(a_ww["id"]), "Rotor_Wheel")
	var r_ds := _find_rotor_in_piece(w_audio, str(a_ds["id"]), "Rotor_Flywheel")
	var ww_rot0 := r_ww.rotation.x if r_ww != null else 0.0
	var ds_rot0 := r_ds.rotation.z if r_ds != null else 0.0
	w_audio.power_net.step(0.4, 190.4, w_audio.sky_clock, w_audio.save, w_audio.bay_builder)
	var ww_rot1 := r_ww.rotation.x if r_ww != null else 0.0
	var ds_rot1 := r_ds.rotation.z if r_ds != null else 0.0
	check(r_ww != null and absf(ww_rot1 - ww_rot0) > 0.15, "Running Waterwheel Mill spins live Rotor_Wheel (delta=%.3f)" % absf(ww_rot1 - ww_rot0))
	check(r_ds != null and absf(ds_rot1 - ds_rot0) > 0.15, "Running Diesel Generator spins live Rotor_Flywheel (delta=%.3f)" % absf(ds_rot1 - ds_rot0))
	await _despawn(w_audio)

	# 4. Sustained Multi-Shift District Growth Across 5 Districts + Shift-Gating + 3D World Mutations + Scaled Budgets
	w.save.shift_index = 0
	# Shift-gating check: 20 tons all in shift 0 cannot skip past Lv 1!
	BayArchipelagoGrowth.record_freight(w.save, "first_light", 20)
	check(BayArchipelagoGrowth.district_level(w.save, "first_light") == 1, "Shift-gating holds First Light at Lv 1 after 20t in a single shift (got %d)" % BayArchipelagoGrowth.district_level(w.save, "first_light"))
	# Shift 1 & Shift 2 deliveries lift First Light -> Lv 2 -> Lv 3
	w.save.shift_index = 1
	BayArchipelagoGrowth.record_commute(w.save, "first_light", 3)
	check(BayArchipelagoGrowth.district_level(w.save, "first_light") == 2, "First Light reaches Lv 2 on shift 2")
	w.save.shift_index = 2
	BayArchipelagoGrowth.record_commute(w.save, "first_light", 4)
	check(BayArchipelagoGrowth.district_level(w.save, "first_light") == 3, "First Light reaches Lv 3 on shift 3 with sustained freight + commutes")

	# Grow Wren's, Kiln, Far Lantern, and Atoll across 3 shifts via real Hub trades & growth hooks!
	w.save.resources["planks"] = 40
	w.save.resources["fittings"] = 20
	w.save.resources["scrap"] = 40
	w.save.resources["gears"] = 20
	w.save.resources["shafts"] = 20
	w.save.resources["rope"] = 20
	w.save.resources["reinforced_cable"] = 12
	w.save.fish_baskets = 12
	w.save.scrip = 400
	w.save.trade_income = 400
	w.save.receipts_compacted_gross = 400
	for sh_step in 4:
		w.save.shift_index = sh_step
		var clk_s := 200.0 + float(sh_step) * (NeighbourHubs.SHIFT_SECONDS * 2.0)
		NeighbourHubs.advance_hub_reviews(w.save, clk_s)
		# Wren's: sell 2 planks + 2 gears -> +4t/shift
		w.hubs.load_from_home(w.save, "craft", {"planks": 2, "gears": 2}, "wrens")
		w.hubs.do_trade("wrens", w.save, clk_s, "craft")
		w.hubs.sell_industrial_goods(w.save, "wrens", "gears", 2, "craft", clk_s)
		if w.save.has_vehicle_cargo("craft"):
			w.hubs.unload_to_home(w.save, "craft")
		# Kiln: sell 2 scrap + 1 fitting + 3 coal_coke (cheap industrial freight!) -> +6t/shift
		w.save.resources["coal_coke"] = int(w.save.resources.get("coal_coke", 0)) + 4
		w.hubs.load_from_home(w.save, "craft", {"scrap": 2, "fittings": 1, "coal_coke": 4}, "kiln")
		w.hubs.do_trade("kiln", w.save, clk_s, "craft")
		w.hubs.sell_industrial_goods(w.save, "kiln", "coal_coke", 4, "craft", clk_s)
		if w.save.has_vehicle_cargo("craft"):
			w.hubs.unload_to_home(w.save, "craft")
		# Far Lantern: sell 1 fitting + 2 gears + 1 fish -> +4t/shift
		w.hubs.load_from_home(w.save, "craft", {"fittings": 1, "gears": 2, "fish_baskets": 1}, "far_lantern")
		w.hubs.do_trade("far_lantern", w.save, clk_s, "craft")
		w.hubs.sell_industrial_goods(w.save, "far_lantern", "gears", 2, "craft", clk_s)
		w.hubs.deliver_far_lantern_fish(w.save, "craft", clk_s)
		if w.save.has_vehicle_cargo("craft"):
			w.hubs.unload_to_home(w.save, "craft")

	check(BayArchipelagoGrowth.district_level(w.save, "wrens") >= 2, "Wren's grew to Lv %d across trade shifts" % BayArchipelagoGrowth.district_level(w.save, "wrens"))
	check(BayArchipelagoGrowth.district_level(w.save, "kiln") == 3, "Kiln Bay reached Lv 3 across industrial trade shifts (got %d)" % BayArchipelagoGrowth.district_level(w.save, "kiln"))
	check(BayArchipelagoGrowth.district_level(w.save, "far_lantern") >= 2, "Far Lantern grew to Lv %d across trade shifts" % BayArchipelagoGrowth.district_level(w.save, "far_lantern"))

	# Verify Kiln Lv 3 budget scales genuinely beyond the Lv 0 300-scrip ceiling!
	var kiln_post_clk := 200.0 + 12.0 * NeighbourHubs.SHIFT_SECONDS
	NeighbourHubs.advance_hub_reviews(w.save, kiln_post_clk)
	var kiln_bud := int((w.save.hub_states["kiln"] as Dictionary).get("budget", 0))
	check(kiln_bud > 300 and kiln_bud <= roundi(300.0 * 1.75), "Lv 3 Kiln Bay shift budget expanded to %d scrip (>300 Lv 0 cap, <=525 Lv 3 cap)" % kiln_bud)

	# Verify 3D visible world mutations & animations on BayArchipelagoGrowth!
	w.archipelago_growth.sync_from_save(w.save)
	var vis_fl: Dictionary = w.archipelago_growth._district_visuals["first_light"]
	var vis_stalls_on := 0
	for sn in (vis_fl["stalls"] as Array):
		if (sn as Node3D).visible:
			vis_stalls_on += 1
	var vis_crowd_on := 0
	for cn in (vis_fl["crowd"] as Array):
		if (cn as Node3D).visible:
			vis_crowd_on += 1
	check(vis_stalls_on == 3, "Lv 3 First Light displays all 3 terraced market stalls (got %d)" % vis_stalls_on)
	check((vis_fl["chimney"] as Node3D).visible, "Lv 3 First Light raises skyline chimney & wind turbine")
	check(vis_crowd_on == 4, "Lv 3 First Light spawns 4 visible dockside townsfolk (got %d)" % vis_crowd_on)
	check((vis_fl["sign_lbl"] as Label3D).text.contains("LV 3") and (vis_fl["sign_lbl"] as Label3D).text.contains("175%"), "District signboard Label3D reflects LV 3 & 175% Trade Budget")

	# Rotor animation checks on Waterfall Flume, Signboard Vane, and Skyline Chimney Turbine
	var fl_rot0: float = (w.archipelago_growth._flume_rotors[0] as Node3D).rotation.x
	var vane_rot0: float = (vis_fl["vane"] as Node3D).rotation.y
	var turb_rot0: float = (vis_fl["turbine"] as Node3D).rotation.y
	w.archipelago_growth.step(0.5, kiln_post_clk, w.sky_clock, w.save)
	check(absf((w.archipelago_growth._flume_rotors[0] as Node3D).rotation.x - fl_rot0) > 0.5, "Waterfall Flume Rotor_FlumeWheel spins live")
	check(absf((vis_fl["vane"] as Node3D).rotation.y - vane_rot0) > 0.2, "District Signboard Rotor_Vane spins live with SkyClock wind")
	check(absf((vis_fl["turbine"] as Node3D).rotation.y - turb_rot0) > 0.5, "Skyline Chimney Rotor_Turbine spins live at Lv 2+")

	# 5. Aircraft & Airship Unique Value Proof (Urgent Island Dispatch at Isolated Coral Atoll — Shift 5 = 5%5 == 0, no shift rewind!)
	w.save.shift_index = 5
	var ud0 := BayArchipelagoGrowth.active_urgent_dispatch(w.save, kiln_post_clk)
	check(str(ud0.get("hub_id", "")) == "atoll" and bool(ud0.get("requires_aircraft", false)), "Shift 5 Urgent Dispatch targets isolated Coral Atoll requiring aircraft")
	# Skiff refused for open-sea outer island urgent dispatch!
	var sk_ref := BayArchipelagoGrowth.fulfill_urgent_dispatch("atoll", "skiff", w.save, kiln_post_clk)
	check(not bool(sk_ref.get("ok", true)) and str(sk_ref.get("reason", "")).contains("Seaplane"), "Skiff cleanly refused for 1780m open-sea Atoll Urgent Dispatch")
	# Empty Seaplane refused (even though home warehouse has plenty of planks & fittings!)
	var emp_ref := BayArchipelagoGrowth.fulfill_urgent_dispatch("atoll", "craft", w.save, kiln_post_clk)
	check(not bool(emp_ref.get("ok", true)), "Empty Seaplane refused for Urgent Dispatch (ZERO home-warehouse teleport!)")
	# Physically load 2 Planks + 1 Fitting into Seaplane and deliver!
	w.hubs.load_from_home(w.save, "craft", {"planks": 2, "fittings": 1}, "atoll")
	var pre_sc := int(w.save.scrip)
	var ud_ok := BayArchipelagoGrowth.fulfill_urgent_dispatch("atoll", "craft", w.save, kiln_post_clk)
	check(bool(ud_ok.get("ok", false)), "Loaded Seaplane fulfilled Coral Atoll Urgent Aerial Dispatch (%s)" % str(ud_ok.get("reason", "ok")))
	check(int(w.save.scrip) == pre_sc + 46, "Urgent Dispatch paid exact +46 scrip")
	check(not w.save.has_vehicle_cargo("craft"), "Urgent Dispatch consumed exact physical cargo from Seaplane locker")
	check(BayArchipelagoGrowth.district_level(w.save, "atoll") == 1, "Atoll grew to Lv 1 from urgent aerial delivery (+3t freight)")
	# Idempotency (even if completed_ops FIFO-evicts op_id, trade_receipts STILL prevents replay & duplicate op_id save failure!)
	var ud_op := str(ud_ok.get("op_id", ""))
	w.save.completed_ops.erase(ud_op)
	w.hubs.load_from_home(w.save, "craft", {"planks": 2, "fittings": 1}, "atoll")
	var ud_dup := BayArchipelagoGrowth.fulfill_urgent_dispatch("atoll", "craft", w.save, kiln_post_clk)
	check(not bool(ud_dup.get("ok", true)), "Urgent Dispatch enforces eviction-proof once-per-shift idempotency via trade_receipts")
	w.hubs.unload_to_home(w.save, "craft")

	# 6. Cold Save/Reload Parity + Legacy v1 Migration + 12 Malformed Save Rejections
	w.save.clock = kiln_post_clk
	w.save.shift_next_clock = kiln_post_clk + 300.0
	w.save.tide_next_clock = kiln_post_clk + 80.0
	w.save.fish_seller_next_clock = kiln_post_clk + 60.0
	var rec_dict: Dictionary = w.save.record()
	var s_reload := BaySave.new()
	var rel_ok := s_reload.restore(rec_dict)
	check(rel_ok, "BaySave.restore() accepts full MA-6 save with Lv 3 scaled budgets, Atoll receipt & urgent op")
	check(BayArchipelagoGrowth.district_level(s_reload, "first_light") == 3, "Cold reload preserves First Light Lv 3")
	check(BayArchipelagoGrowth.district_level(s_reload, "kiln") == 3, "Cold reload preserves Kiln Lv 3")
	check(BayArchipelagoGrowth.district_level(s_reload, "atoll") == 1, "Cold reload preserves Atoll Lv 1")
	check(int((s_reload.hub_states.get("kiln", {}) as Dictionary).get("budget", 0)) == kiln_bud, "Cold reload preserves Lv 3 expanded Kiln budget (%d)" % kiln_bud)

	# Legacy v1 save (missing archipelago_growth) migrates cleanly to Lv 0 across all 7 districts
	var leg_dict: Dictionary = rec_dict.duplicate(true)
	leg_dict["bay"].erase("archipelago_growth")
	for hid in (leg_dict["bay"]["hub_states"] as Dictionary):
		(leg_dict["bay"]["hub_states"][hid] as Dictionary)["budget"] = 180
	var s_leg := BaySave.new()
	check(s_leg.restore(leg_dict), "Legacy v1 save without archipelago_growth migrates cleanly")
	check(BayArchipelagoGrowth.district_level(s_leg, "first_light") == 0 and BayArchipelagoGrowth.district_level(s_leg, "kiln") == 0, "Migrated legacy v1 districts initialize cleanly at Lv 0")

	# 12 Malformed Save Rejections (including Shift-0 Lv 3 budget bypass & impossible cross-counters!)
	var bad_cases: Array[Array] = [
		["non-dict archipelago_growth", func(d: Dictionary) -> void: d["bay"]["archipelago_growth"] = "bad"],
		["non-dict districts", func(d: Dictionary) -> void: d["bay"]["archipelago_growth"] = {"districts": []}],
		["unknown district id", func(d: Dictionary) -> void: d["bay"]["archipelago_growth"]["districts"]["atlantis"] = BayArchipelagoGrowth.empty_district_record()],
		["forged level=3 with 0 shifts/freight", func(d: Dictionary) -> void:
			d["bay"]["archipelago_growth"]["districts"]["orlov"] = {"level": 3, "served_shifts": 0, "freight_tons": 0, "commutes": 0, "stalls_open": 3, "last_served_shift": -1}],
		["stalls_open mismatch", func(d: Dictionary) -> void:
			d["bay"]["archipelago_growth"]["districts"]["first_light"]["stalls_open"] = 1],
		["negative freight_tons", func(d: Dictionary) -> void:
			d["bay"]["archipelago_growth"]["districts"]["wrens"]["freight_tons"] = -5],
		["level out of range (>3)", func(d: Dictionary) -> void:
			d["bay"]["archipelago_growth"]["districts"]["first_light"]["level"] = 4
			d["bay"]["archipelago_growth"]["districts"]["first_light"]["stalls_open"] = 4],
		["invalid last_served_shift (<-1)", func(d: Dictionary) -> void:
			d["bay"]["archipelago_growth"]["districts"]["first_light"]["last_served_shift"] = -5],
		["over-budget Lv 0 hub (320 > 260)", func(d: Dictionary) -> void:
			d["bay"].erase("archipelago_growth")
			d["bay"]["hub_states"]["jacks"]["budget"] = 320],
		["fractional commutes (2.5)", func(d: Dictionary) -> void:
			d["bay"]["archipelago_growth"]["districts"]["first_light"]["commutes"] = 2.5],
		["Shift-0 forged served_shifts=3 Lv-3 budget bypass", func(d: Dictionary) -> void:
			d["bay"]["shift_index"] = 0],
		["impossible cross-counter (served_shifts=0 with freight_tons=5)", func(d: Dictionary) -> void:
			d["bay"]["archipelago_growth"]["districts"]["orlov"] = {"level": 0, "served_shifts": 0, "freight_tons": 5, "commutes": 0, "stalls_open": 0, "last_served_shift": -1}],
		["impossible served_shifts > last_served_shift + 1", func(d: Dictionary) -> void:
			d["bay"]["archipelago_growth"]["districts"]["orlov"] = {"level": 2, "served_shifts": 2, "freight_tons": 8, "commutes": 0, "stalls_open": 2, "last_served_shift": 0}],
	]
	for bc in bad_cases:
		var clone: Dictionary = rec_dict.duplicate(true)
		(bc[1] as Callable).call(clone)
		var bs := BaySave.new()
		check(not bs.restore(clone), "BaySave strictly rejects malformed payload: %s" % str(bc[0]))

	await _despawn(w)

# ==============================================================================
# PART B — NATIVE 1280×720 REGIONAL SHOWCASE CAPTURES (HIGH & LOW)
# ==============================================================================
func _aim_region_cam(w: Node3D, cam_pos: Vector3, look_pos: Vector3, foot_pos: Vector3, clk: float) -> void:
	w.clock = clk
	w.pilot_walk.pos = foot_pos
	w.pilot_walk.position = foot_pos
	w.cam.global_position = cam_pos
	w.cam.look_at(look_pos, Vector3.UP)
	w.sea_sky.snap_sea(Vector2(cam_pos.x, cam_pos.z))
	if w.sea_mat != null:
		w.sea_mat.set_shader_parameter("focus_xz", Vector2(cam_pos.x, cam_pos.z))
	w._update_conditions(true)
	w._sync_world_views(0.016)
	w._update_hud(0.016)

func _run_part_b_captures() -> void:
	var w: Node3D = await _spawn_world()
	# Bright clear sunlit skies (1970.0 = zero rain squall, warm coastal Studio Ghibli palette!)
	w.clock = 1970.0
	w._update_conditions(true)
	if w.cockpit_hud != null and w.cockpit_hud.radio_card != null:
		w.cockpit_hud.radio_card.dismiss()

	# Grow First Light, Wren's, Kiln Bay, Far Lantern, Orlov & Bellwater to Lv 3 through real API calls!
	for sh in 3:
		w.save.shift_index = sh
		for did in ["first_light", "wrens", "kiln", "far_lantern", "orlov", "bellwater"]:
			BayArchipelagoGrowth.record_freight(w.save, did, 6)
			BayArchipelagoGrowth.record_commute(w.save, did, 3)

	# Populate First Light east shoreline & Wren's Waterfall pier with grounded working machinery!
	w.save.resources["driftwood"] = 60
	w.save.resources["planks"] = 60
	w.save.resources["scrap"] = 60
	w.save.resources["fittings"] = 40
	w.save.resources["gears"] = 24
	w.save.resources["shafts"] = 24
	w.save.resources["reinforced_cable"] = 20
	w.save.fuel_drums = 12
	var _ww_fl := _add_piece(w, "waterwheel_mill", FirstLightBay.CENTER + Vector3(8.5, FirstLightBay.BEACH_Y, 56.0), 0.0)
	var _sm_fl := _add_piece(w, "sawmill_station", FirstLightBay.CENTER + Vector3(12.3, FirstLightBay.BEACH_Y, 56.0), 0.0)
	# Place a grounded high-head waterwheel right beside Wren's Waterfall Flume on the Sea-Cave Pier apron!
	_add_piece(w, "waterwheel_mill", Vector3(105.7, WrensLayout.QUAY_Y, -344.9), 0.0)

	w.archipelago_growth.sync_from_save(w.save)
	w.power_net.step(0.5, w.clock, w.sky_clock, w.save, w.bay_builder)
	w.industry.step(0.5, w.save, w.bay_builder, w.power_net, w.logistics)
	w.archipelago_growth.step(0.5, w.clock, w.sky_clock, w.save)
	w._growth_summary = BayArchipelagoGrowth.hud_summary(w.save, w.clock)
	w._update_hud(0.016)
	check(w.cockpit_hud.logistics_badge.visible and w.cockpit_hud.logistics_badge.text.contains("ARCHIPELAGO"), "Cockpit HUD displays concise ARCHIPELAGO growth badge")

	# Detach camera cleanly for unobstructed architectural showcase frames
	w.set_physics_process(false)
	w.set_process(false)

	# Shot 1: First Light Lv 3 Connected Harbour (north-facing waterfront stalls, signboard, townsfolk, chimney & waterwheel)
	var fl_c := FirstLightBay.CENTER
	_aim_region_cam(w, fl_c + Vector3(-2.5, 7.6, 56.5), fl_c + Vector3(1.8, 3.2, 75.5), fl_c + Vector3(0.0, FirstLightBay.BEACH_Y, 66.0), 1970.0)
	await _snap("ma6-01-first-light-connected-harbour.png")

	# Shot 2: Wren's Sunlit Sea-Cave Pier Waterfall Flume (+25% high-head waterwheel) + Signboard + Waterfront Stall 1 + Skyline Chimney!
	_aim_region_cam(w, Vector3(110.2, 6.2, -330.8), Vector3(110.2, 3.3, -345.0), Vector3(107.6, WrensLayout.QUAY_Y, -342.8), 1970.0)
	await _snap("ma6-02-wrens-waterfall-flume.png")

	# Shot 3: Kiln Bay Volcanic Caldera Geothermal Flume on West Engine Quay, Ore Bins, Ada's Quay Signboard & Tea Street Stalls + Skyline Chimney!
	_aim_region_cam(w, Vector3(1148.0, 22.0, -252.0), Vector3(1182.0, 8.2, -298.0), KilnLayout.DOCK_STEP_POS, 1970.0)
	await _snap("ma6-03-kiln-caldera-industrial.png")

	# Shot 4: Far Lantern Collective Floating Barge Market Street (3 stalls, crowds, signboard & East Barge skyline chimney!)
	_aim_region_cam(w, Vector3(-1152.0, 12.6, -574.0), Vector3(-1173.0, 4.6, -596.0), RaftLayout.STEP_ASHORE_POS, 1970.0)
	await _snap("ma6-04-far-lantern-barge-market.png")

	await _despawn(w)
