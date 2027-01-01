extends Node3D
## Mechanical Archipelago · Sprint MA-5 · Earned Passenger Skycars & Commuter Network.
## Late-game aerial passenger cableway infrastructure built from Foundations, Skycar Anchor Towers,
## Reinforced Cable Spans, Powered Drive Stations, Boarding Platforms, and verified BayNavGraph footpaths.
## Features test-run commissioning, named operator shifts (strict single-duty exclusivity), 4-seat cabins,
## real simulated multi-modal transit (zero cloning/teleporting), bounded commuter fares (trade_receipts),
## severe-squall safe closure & cabin recall, and power-loss brake hold with hand-crank evacuation recovery.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Palette = preload("res://game/palette.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")

const MIN_SPAN_M := 14.0
const MAX_SPAN_M := 360.0
const TOWER_REQUIRED_OVER_M := 75.0
const MAX_SUBSPAN_M := 145.0
const TOWER_CORRIDOR_RADIUS_M := 12.0
const PLATFORM_REACH_M := 9.5
const TRACK_HALF_GAUGE_M := 1.45
const DOCK_STANDOFF_M := 3.2
const CABIN_HANGER_DROP_M := 2.68
const CABIN_CAP := 4
const BASE_CABIN_SPEED_MPS := 7.8
const SQUALL_RECALL_MULT := 0.65
const HAND_CRANK_EVAC_MULT := 0.42
const CABIN_DWELL_S := 1.6
const COMMUTER_FARE_SCRIP := 2
const SQUALL_CLOSE_THRESHOLD := 0.52
const RAIN_CLOSE_THRESHOLD := 0.65

const LINE_BUILD_COST := {"reinforced_cable": 2, "fittings": 1}
const VALID_CABIN_STATES := ["docked_a", "docked_b", "in_transit", "recalling", "brake_held"]
const CABIN_SEAT_OFFSETS := [
	Vector3(-0.36, 0.24, -0.30),
	Vector3(0.36, 0.24, -0.30),
	Vector3(-0.36, 0.24, 0.30),
	Vector3(0.36, 0.24, 0.30),
]

var _line_visuals: Dictionary = {}  ## line_id -> {root, cables: Array, cabins: Array<{root, pulley, lamp_mat}>, label_a, label_b, lamp_a, lamp_b}
var _rotor_cache: Dictionary = {}   ## pid -> {iid, bullwheel, sheave}
var _npr = null
var _next_seq := 1
var _anim_clock := 0.0
var nav_dirty := false
var pending_disembarks: Array[Dictionary] = []  ## [{rid, line_id, cabin_id, station_pid, platform_pid, pos, completed_crossing}]
var last_event_msg := ""

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline

static func ensure_save_state(save) -> Array:
	if save == null:
		return []
	if not (save.skycar_lines is Array):
		save.skycar_lines = []
	return save.skycar_lines

static func is_severe_squall(clock: float, sky_clock = null) -> bool:
	var sq: float = float(sky_clock.squall_at(clock)) if sky_clock != null else SkyClock.squall_level(clock)
	var rn: float = float(sky_clock.rain_at(clock)) if sky_clock != null else SkyClock.rain_level(clock)
	return sq >= SQUALL_CLOSE_THRESHOLD or rn >= RAIN_CLOSE_THRESHOLD

static func station_bullwheel_pos(rec: Dictionary) -> Vector3:
	if rec.is_empty():
		return Vector3.ZERO
	var p: Vector3 = rec["pos"]
	var yaw := float(rec.get("yaw", 0.0))
	return p + Basis(Vector3.UP, -yaw) * Vector3(0.0, 4.25, -0.55)

static func tower_sheave_pos(rec: Dictionary) -> Vector3:
	if rec.is_empty():
		return Vector3.ZERO
	return (rec["pos"] as Vector3) + Vector3(0.0, 7.45, 0.0)

static func _platform_disembark_pos(plat_rec: Dictionary, st_rec: Dictionary, slot_idx := 0) -> Vector3:
	if not plat_rec.is_empty() and not st_rec.is_empty():
		var pp: Vector3 = (plat_rec["pos"] as Vector3) + Vector3(0.0, 0.36, 0.0)
		var sp: Vector3 = (st_rec["pos"] as Vector3) + Vector3(0.0, 0.36, 0.0)
		var toward := Vector3(sp.x - pp.x, 0.0, sp.z - pp.z)
		if toward.length() > 0.2:
			pp += toward.normalized() * minf(1.6, toward.length() * 0.45)
		var ang_p := float(slot_idx % 4) * (PI * 0.5) + 0.35
		return pp + Vector3(cos(ang_p) * 0.38, 0.0, sin(ang_p) * 0.38)
	var base: Vector3 = (plat_rec["pos"] as Vector3) + Vector3(0.0, 0.36, 0.0) if not plat_rec.is_empty() else (
		(st_rec["pos"] as Vector3) + Vector3(0.0, 0.42, 0.0) if not st_rec.is_empty() else FirstLightBay.FOOT_SPAWN
	)
	var ang := float(slot_idx % 4) * (PI * 0.5) + 0.35
	return base + Vector3(cos(ang) * 0.45, 0.0, sin(ang) * 0.45)

static func find_nearby_platform(station_rec: Dictionary, builder, exclude_pid := "") -> Dictionary:
	if station_rec.is_empty() or builder == null:
		return {}
	var sp: Vector3 = station_rec["pos"]
	var best := {}
	var best_d := PLATFORM_REACH_M
	for rec in builder.placed:
		if str(rec.get("state", "complete")) != "complete" or str(rec.get("kit_id", "")) != "skycar_boarding_platform":
			continue
		var rpid := str(rec["id"])
		if rpid == exclude_pid:
			continue
		var rp: Vector3 = rec["pos"]
		if absf(rp.y - sp.y) > 2.6:
			continue
		var d := Vector2(rp.x - sp.x, rp.z - sp.z).length()
		if d <= best_d:
			best_d = d
			best = rec
	return best

static func collect_corridor_towers(pa: Vector3, pb: Vector3, builder) -> Array[String]:
	var out: Array[String] = []
	if builder == null:
		return out
	var seg_xz := Vector2(pb.x - pa.x, pb.z - pa.z)
	var len_sq := seg_xz.length_squared()
	if len_sq < 4.0:
		return out
	var hits: Array[Dictionary] = []
	for rec in builder.placed:
		if str(rec.get("state", "complete")) != "complete" or str(rec.get("kit_id", "")) != "skycar_anchor_tower":
			continue
		var rp: Vector3 = rec["pos"]
		var rel_xz := Vector2(rp.x - pa.x, rp.z - pa.z)
		var t := rel_xz.dot(seg_xz) / len_sq
		if t <= 0.08 or t >= 0.92:
			continue
		var closest_xz := Vector2(pa.x, pa.z) + seg_xz * t
		var perp := Vector2(rp.x - closest_xz.x, rp.z - closest_xz.y).length()
		if perp <= TOWER_CORRIDOR_RADIUS_M:
			hits.append({"pid": str(rec["id"]), "t": t})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	for h in hits:
		if out.size() < 16:
			out.append(str(h["pid"]))
	return out

static func _line_waypoints(line: Dictionary, builder) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if builder == null:
		return pts
	var ra: Dictionary = builder.find_piece(str(line.get("station_a_pid", "")))
	var rb: Dictionary = builder.find_piece(str(line.get("station_b_pid", "")))
	if ra.is_empty() or rb.is_empty():
		return pts
	pts.append(station_bullwheel_pos(ra))
	for tpid in (line.get("tower_pids", []) as Array):
		var tr: Dictionary = builder.find_piece(str(tpid))
		if not tr.is_empty():
			pts.append(tower_sheave_pos(tr))
	pts.append(station_bullwheel_pos(rb))
	return pts

static func _polyline_length(pts: Array[Vector3]) -> float:
	var total := 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	return maxf(1.0, total)

static func _effective_progress(progress: float, span_m: float) -> float:
	var dock_frac := clampf(DOCK_STANDOFF_M / maxf(12.0, span_m), 0.03, 0.18)
	return lerpf(dock_frac, 1.0 - dock_frac, clampf(progress, 0.0, 1.0))

static func _sample_track_point(pts: Array[Vector3], progress: float, lateral_sign := 0.0, apply_dock_standoff := true) -> Dictionary:
	if pts.size() < 2:
		return {"pos": Vector3.ZERO, "dir": Vector3.FORWARD, "right": Vector3.RIGHT}
	var total := _polyline_length(pts)
	var p := _effective_progress(progress, total) if apply_dock_standoff else clampf(progress, 0.0, 1.0)
	var target_d := p * total
	var acc := 0.0
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg_l := maxf(0.001, a.distance_to(b))
		if acc + seg_l >= target_d or i == pts.size() - 2:
			var lt := clampf((target_d - acc) / seg_l, 0.0, 1.0)
			var sag := clampf(seg_l * 0.032, 0.35, 3.6)
			var pos := a.lerp(b, lt) - Vector3(0.0, sin(lt * PI) * sag, 0.0)
			var fwd := (b - a).normalized()
			var right := fwd.cross(Vector3.UP)
			if right.length_squared() < 0.001:
				right = Vector3.RIGHT
			else:
				right = right.normalized()
			pos += right * (TRACK_HALF_GAUGE_M * lateral_sign)
			return {"pos": pos, "dir": fwd, "right": right}
		acc += seg_l
	return {"pos": pts[pts.size() - 1], "dir": Vector3.FORWARD, "right": Vector3.RIGHT}

static func _local_site_for_action(pa: Vector3, pb: Vector3, player_pos: Vector3) -> String:
	var sa := BayEngineering.site_at_pos(pa)
	var sb := BayEngineering.site_at_pos(pb)
	if sa.is_empty() and sb.is_empty():
		return ""
	if not sa.is_empty() and sb.is_empty():
		return sa if player_pos.distance_to(pa) <= player_pos.distance_to(pb) else ""
	if sa.is_empty() and not sb.is_empty():
		return sb if player_pos.distance_to(pb) <= player_pos.distance_to(pa) else ""
	return sa if player_pos.distance_to(pa) <= player_pos.distance_to(pb) else sb

static func _can_debit_local(save, rsite: String, bill: Dictionary) -> bool:
	if save == null:
		return false
	if not rsite.is_empty():
		var rk := BayEngineering.rack_items(save, rsite)
		for k in bill:
			if int(rk.get(k, 0)) < int(bill[k]):
				return false
		return true
	for k in bill:
		if int(save.resources.get(k, 0)) < int(bill[k]):
			return false
	return true

static func _debit_local(save, rsite: String, bill: Dictionary) -> bool:
	if not _can_debit_local(save, rsite, bill):
		return false
	if not rsite.is_empty():
		return BayEngineering.debit_rack(save, rsite, bill)
	for k in bill:
		save.resources[k] = maxi(0, int(save.resources.get(k, 0)) - int(bill[k]))
	return true

static func _site_label(pos: Vector3) -> String:
	if LanternmouthTerrain.is_in_bounds(pos, 40.0):
		return "Lanternmouth Ridge" if pos.y >= 12.0 else "Lanternmouth Basin"
	var rs := BayEngineering.site_at_pos(pos)
	if not rs.is_empty():
		var sh := str(BayEngineering.site_by_id(rs).get("short", rs))
		if BayEngineering.is_frontier_site_id(rs):
			return "%s Crown" % sh if pos.y >= 12.0 else "%s Wharf" % sh
		return sh
	if pos.y >= FirstLightBay.LOOKOUT_Y - 1.5:
		return "Cliff Terrace"
	return "First Light Quay"

static func _line_by_id(save, line_id: String) -> Dictionary:
	if save == null or not (save.skycar_lines is Array):
		return {}
	for raw in save.skycar_lines:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == line_id:
			return raw as Dictionary
	return {}

static func line_for_station(save, station_pid: String) -> Dictionary:
	if save == null or not (save.skycar_lines is Array) or station_pid.is_empty():
		return {}
	for raw in save.skycar_lines:
		if not (raw is Dictionary):
			continue
		var ln: Dictionary = raw
		if str(ln.get("station_a_pid", "")) == station_pid or str(ln.get("station_b_pid", "")) == station_pid:
			return ln
	return {}

static func _line_passenger_count(line: Dictionary) -> int:
	var tot := 0
	for c_raw in (line.get("cabins", []) as Array):
		if c_raw is Dictionary:
			tot += ((c_raw as Dictionary).get("passengers", []) as Array).size()
	return tot

static func is_resident_on_any_cabin(save, rid: String) -> bool:
	if save == null or rid.is_empty() or not (save.skycar_lines is Array):
		return false
	for l_raw in save.skycar_lines:
		if not (l_raw is Dictionary):
			continue
		for c_raw in ((l_raw as Dictionary).get("cabins", []) as Array):
			if c_raw is Dictionary and rid in ((c_raw as Dictionary).get("passengers", []) as Array):
				return true
	return false

static func query_line_power(line: Dictionary, power_net) -> Dictionary:
	if power_net == null or line.is_empty():
		return {"powered": false, "status": "NO POWER", "speed_mult": 1.0, "power_pid": str(line.get("station_a_pid", ""))}
	var pid_a := str(line.get("station_a_pid", ""))
	var pid_b := str(line.get("station_b_pid", ""))
	var qa: Dictionary = power_net.query_machine_power(pid_a)
	var qb: Dictionary = power_net.query_machine_power(pid_b)
	if bool(qa.get("powered", false)):
		return {"powered": true, "status": "POWERED", "speed_mult": maxf(0.65, float(qa.get("speed_mult", 1.0))), "power_pid": pid_a}
	if bool(qb.get("powered", false)):
		return {"powered": true, "status": "POWERED", "speed_mult": maxf(0.65, float(qb.get("speed_mult", 1.0))), "power_pid": pid_b}
	var st_a := str(qa.get("status", ""))
	var st_b := str(qb.get("status", ""))
	var best_st := st_a if not st_a.is_empty() else (st_b if not st_b.is_empty() else "NO POWER")
	return {"powered": false, "status": best_st, "speed_mult": 0.0, "power_pid": pid_a}

## Checks whether two Skycar Drive Stations can be linked into an aerial Passenger Skycar line.
static func can_add_line(station_a_pid: String, station_b_pid: String, save, builder, nav_graph, player_pos := Vector3.ZERO, free_author := false) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save/builder context."}
	BayEngineering.sync_frontier_sites(save)
	if station_a_pid.is_empty() or station_b_pid.is_empty() or station_a_pid == station_b_pid:
		return {"ok": false, "reason": "Select two distinct Skycar Drive Stations."}
	var ra: Dictionary = builder.find_piece(station_a_pid)
	var rb: Dictionary = builder.find_piece(station_b_pid)
	if ra.is_empty() or rb.is_empty():
		return {"ok": false, "reason": "Skycar Drive Station missing."}
	if str(ra.get("state", "complete")) != "complete" or str(rb.get("state", "complete")) != "complete":
		return {"ok": false, "reason": "Complete both Skycar Drive Stations before stringing the Skycar cable."}
	if str(ra.get("kit_id", "")) != "skycar_drive_station" or str(rb.get("kit_id", "")) != "skycar_drive_station":
		return {"ok": false, "reason": "Both terminals must be Skycar Drive Stations."}
	var lines := ensure_save_state(save)
	if lines.size() >= 32:
		return {"ok": false, "reason": "Maximum Skycar line limit reached (32)."}
	for raw in lines:
		if not (raw is Dictionary):
			continue
		var ln: Dictionary = raw
		var sa := str(ln.get("station_a_pid", ""))
		var sb := str(ln.get("station_b_pid", ""))
		if (sa == station_a_pid and sb == station_b_pid) or (sa == station_b_pid and sb == station_a_pid):
			return {"ok": false, "reason": "Skycar line already strung between these terminals."}
		if sa == station_a_pid or sb == station_a_pid or sa == station_b_pid or sb == station_b_pid:
			return {"ok": false, "reason": "One of these Skycar Drive Stations is already serving another line."}
	var pa: Vector3 = ra["pos"]
	var pb: Vector3 = rb["pos"]
	var span_m := pa.distance_to(pb)
	if span_m < MIN_SPAN_M:
		return {"ok": false, "reason": "Skycar stations too close (%.1f m · minimum %.0f m)." % [span_m, MIN_SPAN_M]}
	if span_m > MAX_SPAN_M:
		return {"ok": false, "reason": "Skycar span too long (%.0f / %.0f m)." % [span_m, MAX_SPAN_M]}

	# 1. Intermediate Skycar Anchor Towers for spans > 75 m
	var towers := collect_corridor_towers(pa, pb, builder)
	if span_m > TOWER_REQUIRED_OVER_M and towers.is_empty():
		return {"ok": false, "reason": "Span %.0f m exceeds %.0f m — build a Skycar Anchor Tower along the route first." % [span_m, TOWER_REQUIRED_OVER_M]}

	# 2. Boarding Platforms required at BOTH terminals
	var plat_a := find_nearby_platform(ra, builder)
	if plat_a.is_empty():
		return {"ok": false, "reason": "Missing Skycar Boarding Platform beside %s Drive Station (within %.0f m)." % [_site_label(pa), PLATFORM_REACH_M]}
	var plat_b := find_nearby_platform(rb, builder, str(plat_a["id"]))
	if plat_b.is_empty():
		return {"ok": false, "reason": "Missing Skycar Boarding Platform beside %s Drive Station (within %.0f m)." % [_site_label(pb), PLATFORM_REACH_M]}

	# 3. Verified BayNavGraph footpath connectivity at BOTH Boarding Platforms!
	if nav_graph == null:
		return {"ok": false, "reason": "Navigation graph unavailable — cannot verify footpath connections."}
	if not nav_graph.is_platform_connected_to_footpath(str(plat_a["id"]), station_a_pid):
		return {"ok": false, "reason": "Boarding Platform at %s is disconnected from footpaths — build a walkway or stairs first." % _site_label(pa)}
	if not nav_graph.is_platform_connected_to_footpath(str(plat_b["id"]), station_b_pid):
		return {"ok": false, "reason": "Boarding Platform at %s is disconnected from footpaths — build a walkway or stairs first." % _site_label(pb)}

	# 4. Flight-corridor clearance across EVERY sub-span (station_a -> towers -> station_b) + max sub-span check
	var wpts: Array[Vector3] = [station_bullwheel_pos(ra)]
	for tpid in towers:
		var tr: Dictionary = builder.find_piece(tpid)
		if not tr.is_empty():
			wpts.append(tower_sheave_pos(tr))
	wpts.append(station_bullwheel_pos(rb))
	for i in range(wpts.size() - 1):
		var wa := wpts[i]
		var wb := wpts[i + 1]
		var sub_d := wa.distance_to(wb)
		if sub_d > MAX_SUBSPAN_M:
			return {"ok": false, "reason": "Sub-span %.0f m exceeds %.0f m — add another intermediate Skycar Anchor Tower." % [sub_d, MAX_SUBSPAN_M]}
		var sag := clampf(sub_d * 0.032, 0.35, 3.6)
		var mid := (wa + wb) * 0.5 - Vector3(0.0, sag, 0.0)
		for drop_y in [0.0, -2.75]:
			var off_y := Vector3(0.0, drop_y, 0.0)
			var clr1 := NavBeacons.check_corridor_clearance(wa + off_y, mid + off_y)
			if not bool(clr1.get("ok", true)):
				return clr1
			var clr2 := NavBeacons.check_corridor_clearance(mid + off_y, wb + off_y)
			if not bool(clr2.get("ok", true)):
				return clr2

	# 5. Material check with origin custody
	BayEngineering.sync_frontier_sites(save)
	var rsite := _local_site_for_action(pa, pb, player_pos)
	if not free_author and not _can_debit_local(save, rsite, LINE_BUILD_COST):
		var loc_nm := ("%s Staging Rack" % str(BayEngineering.site_by_id(rsite).get("short", rsite))) if not rsite.is_empty() else "First Light stores"
		return {"ok": false, "reason": "Need 2 Reinforced Cable + 1 Fittings in %s to string Passenger Skycar cable." % loc_nm}

	return {
		"ok": true,
		"span": span_m,
		"towers": towers,
		"platform_a_pid": str(plat_a["id"]),
		"platform_b_pid": str(plat_b["id"]),
		"paid_site": rsite,
		"reason": "",
	}

func add_line(station_a_pid: String, station_b_pid: String, save, builder, nav_graph, player_pos := Vector3.ZERO, free_author := false) -> Dictionary:
	var chk := can_add_line(station_a_pid, station_b_pid, save, builder, nav_graph, player_pos, free_author)
	if not bool(chk.get("ok", false)):
		return chk
	var rsite := str(chk["paid_site"])
	if not free_author:
		if not _debit_local(save, rsite, LINE_BUILD_COST):
			return {"ok": false, "reason": "Insufficient local Reinforced Cable / Fittings."}
	var ra: Dictionary = builder.find_piece(station_a_pid)
	var rb: Dictionary = builder.find_piece(station_b_pid)
	var lines := ensure_save_state(save)
	var lid := "skycar_%d" % _next_seq
	_next_seq += 1
	while not _line_by_id(save, lid).is_empty():
		lid = "skycar_%d" % _next_seq
		_next_seq += 1
	var nm := "%s ↔ %s Skycar" % [_site_label(ra["pos"] as Vector3), _site_label(rb["pos"] as Vector3)]
	var line := {
		"id": lid,
		"name": nm,
		"station_a_pid": station_a_pid,
		"station_b_pid": station_b_pid,
		"platform_a_pid": str(chk["platform_a_pid"]),
		"platform_b_pid": str(chk["platform_b_pid"]),
		"tower_pids": (chk["towers"] as Array).duplicate(),
		"power_pid": station_a_pid,
		"operator_id": "",
		"commissioned": false,
		"test_run_active": false,
		"test_run_progress": 0.0,
		"service_open": false,
		"closed_reason": "AWAITING TEST RUN [F]",
		"hand_crank_evac": false,
		"cabins": [
			{"id": "cab_1", "progress": 0.0, "dir": 1, "passengers": [], "state": "docked_a", "dwell": 0.0, "origin_end": 0},
			{"id": "cab_2", "progress": 1.0, "dir": -1, "passengers": [], "state": "docked_b", "dwell": 0.0, "origin_end": 1},
		],
		"fares_collected": 0,
		"trips_completed": 0,
		"paid_site": rsite,
		"free_author": free_author,
	}
	lines.append(line)
	ensure_visuals(save, builder)
	nav_dirty = true
	return {
		"ok": true,
		"line": line,
		"msg": "Strung %s (%.0f m · %d tower%s)! Power a drive station & press [F] for commissioning test run." % [
			nm, float(chk["span"]), (chk["towers"] as Array).size(), "" if (chk["towers"] as Array).size() == 1 else "s",
		],
	}

## Start uncrewed commissioning test run (real simulated end-to-end cabin run under power & fair weather).
func start_test_run(line_id: String, save, builder, power_net, nav_graph, clock: float, sky_clock = null) -> Dictionary:
	var line := _line_by_id(save, line_id)
	if line.is_empty():
		return {"ok": false, "reason": "Skycar line not found."}
	if bool(line.get("commissioned", false)):
		return {"ok": false, "reason": "%s is already commissioned." % str(line["name"])}
	if bool(line.get("test_run_active", false)):
		return {"ok": false, "reason": "Test run already underway (%.0f%%)." % (float(line.get("test_run_progress", 0.0)) * 100.0)}
	if is_severe_squall(clock, sky_clock):
		return {"ok": false, "reason": "Cannot run commissioning test during severe squall — wait for fair skies."}
	var pw := query_line_power(line, power_net)
	if not bool(pw["powered"]):
		return {"ok": false, "reason": "Power a Skycar Drive Station (%s · need 42 Tq) before running commissioning test!" % str(pw["status"])}
	if nav_graph != null:
		if not nav_graph.is_platform_connected_to_footpath(str(line.get("platform_a_pid", "")), str(line["station_a_pid"])) or not nav_graph.is_platform_connected_to_footpath(str(line.get("platform_b_pid", "")), str(line["station_b_pid"])):
			return {"ok": false, "reason": "Reconnect both Boarding Platforms to footpaths before commissioning!"}
	line["test_run_active"] = true
	line["test_run_progress"] = 0.0
	line["closed_reason"] = "TEST RUN IN PROGRESS"
	var c1: Dictionary = (line["cabins"] as Array)[0]
	c1["progress"] = 0.0
	c1["dir"] = 1
	c1["state"] = "in_transit"
	c1["passengers"] = []
	c1["origin_end"] = 0
	return {"ok": true, "msg": "Started commissioning test run on %s — empty cabin crossing span under power!" % str(line["name"])}

## Assign a real unique named resident to operate a Skycar line (enforcing strict single-duty exclusivity!).
func assign_operator(line_id: String, resident_id: String, save, builder, nav_graph = null) -> Dictionary:
	var line := _line_by_id(save, line_id)
	if line.is_empty():
		return {"ok": false, "reason": "Skycar line not found."}
	if not bool(line.get("commissioned", false)):
		return {"ok": false, "reason": "Complete the commissioning test run [F] before staffing an operator."}
	var cur_op := str(line.get("operator_id", ""))
	if not cur_op.is_empty() and (resident_id.is_empty() or resident_id == cur_op):
		return {"ok": false, "reason": "%s is already staffed by %s (press [Shift+F] to relieve)." % [str(line["name"]), _resident_name(save, cur_op)]}

	BayEngineering.sync_frontier_sites(save)
	var fsite_op := ""
	var ra_op: Dictionary = builder.find_piece(str(line["station_a_pid"])) if builder != null else {}
	var rb_op: Dictionary = builder.find_piece(str(line["station_b_pid"])) if builder != null else {}
	if not ra_op.is_empty():
		fsite_op = BayEngineering.site_at_pos(ra_op["pos"] as Vector3)
	if fsite_op.is_empty() and not rb_op.is_empty():
		fsite_op = BayEngineering.site_at_pos(rb_op["pos"] as Vector3)
	var is_frontier_line := BayEngineering.is_frontier_site_id(fsite_op)

	var flying := BayVisitors.active_flight_pilot_ids(save)
	var maint := BayVisitors.active_maint_crew_ids(save)
	var sky_ops := BayVisitors.active_skycar_operator_ids(save)
	var sky_pass := BayVisitors.active_skycar_passenger_ids(save)
	var pioneers := BayVisitors.active_pioneer_crew_ids(save)

	var chosen := resident_id
	if not chosen.is_empty():
		if not _has_resident(save, chosen):
			return {"ok": false, "reason": "Unknown resident: %s" % chosen}
		if flying.has(chosen):
			return {"ok": false, "reason": "%s is away flying an AI route — cannot double-assign to Skycar!" % _resident_name(save, chosen)}
		if maint.has(chosen):
			return {"ok": false, "reason": "%s is servicing a hull on the Maintenance Trestle — cannot double-assign!" % _resident_name(save, chosen)}
		if sky_ops.has(chosen):
			return {"ok": false, "reason": "%s is already operating another Skycar line!" % _resident_name(save, chosen)}
		if sky_pass.has(chosen):
			return {"ok": false, "reason": "%s is currently riding inside a Skycar cabin — wait until disembarked!" % _resident_name(save, chosen)}
		if not is_frontier_line and pioneers.has(chosen):
			return {"ok": false, "reason": "%s is stationed on a Frontier Hold — cannot staff an inner-Bay Skycar!" % _resident_name(save, chosen)}
	else:
		for r_raw in save.residents:
			if not (r_raw is Dictionary):
				continue
			var rid := str((r_raw as Dictionary).get("id", ""))
			if rid.is_empty() or flying.has(rid) or maint.has(rid) or sky_ops.has(rid) or sky_pass.has(rid):
				continue
			if not is_frontier_line and pioneers.has(rid):
				continue
			chosen = rid
			break
		if chosen.is_empty():
			return {"ok": false, "reason": "No free resident available to staff %s — hire crew or relieve another post!" % str(line["name"])}

	# Verify operator can physically reach at least one Drive Station by footpath (never via unstaffed skycar!)
	if nav_graph != null and builder != null:
		var op_home := BayVisitors.WHARF_HOME_ANCHOR
		if is_frontier_line:
			var fspec_op := BayEngineering.site_by_id(fsite_op)
			op_home = fspec_op.get("ashore_pos", fspec_op.get("dock_pos", BayVisitors.WHARF_HOME_ANCHOR)) as Vector3
		var reach_a: bool = not ra_op.is_empty() and not nav_graph.find_path(op_home, ra_op["pos"] as Vector3, true, false).is_empty()
		var reach_b: bool = not rb_op.is_empty() and not nav_graph.find_path(op_home, rb_op["pos"] as Vector3, true, false).is_empty()
		if not reach_a and not reach_b:
			var home_lbl := "Frontier Dock" if is_frontier_line else "Old Wharf"
			return {"ok": false, "reason": "No footpath from %s to either Skycar Drive Station — operator cannot reach controls!" % home_lbl}

	line["operator_id"] = chosen
	if is_frontier_line:
		FrontierContent.add_pioneer_crew(save, chosen)
	nav_dirty = true
	return {"ok": true, "operator_id": chosen, "msg": "Assigned %s as dedicated operator of %s!" % [_resident_name(save, chosen), str(line["name"])]}

func relieve_operator(line_id: String, save) -> Dictionary:
	var line := _line_by_id(save, line_id)
	if line.is_empty():
		return {"ok": false, "reason": "Skycar line not found."}
	var cur_op := str(line.get("operator_id", ""))
	if cur_op.is_empty():
		return {"ok": false, "reason": "%s has no operator on shift." % str(line["name"])}
	var nm := _resident_name(save, cur_op)
	line["operator_id"] = ""
	line["service_open"] = false
	var held_pax := 0
	for c_raw in (line.get("cabins", []) as Array):
		var cab: Dictionary = c_raw
		if str(cab.get("state", "")) in ["in_transit", "recalling"]:
			cab["state"] = "brake_held"
		if str(cab.get("state", "")) == "brake_held":
			held_pax += (cab.get("passengers", []) as Array).size()
	line["closed_reason"] = "OPERATOR RELIEVED · BRAKE HELD" if held_pax > 0 else "ASSIGN OPERATOR [F]"
	nav_dirty = true
	var pool_txt := "standing by on Frontier Hold" if BayVisitors.active_pioneer_crew_ids(save).has(cur_op) else "returned to wharf pool"
	return {"ok": true, "msg": "Relieved %s from %s — cabins safely held; crew member %s." % [nm, str(line["name"]), pool_txt]}

func engage_hand_crank_evac(line_id: String, save) -> Dictionary:
	var line := _line_by_id(save, line_id)
	if line.is_empty():
		return {"ok": false, "reason": "Skycar line not found."}
	var has_held := false
	for c_raw in (line.get("cabins", []) as Array):
		var cab: Dictionary = c_raw
		if str(cab.get("state", "")) == "brake_held" or (not (cab.get("passengers", []) as Array).is_empty() and str(cab.get("state", "")) != "in_transit"):
			has_held = true
	if not has_held:
		return {"ok": false, "reason": "No brake-held Skycar cabin requires manual evacuation."}
	line["hand_crank_evac"] = true
	line["closed_reason"] = "HAND-CRANK EVACUATION (0.42x)"
	return {"ok": true, "msg": "Engaged manual Hand-Crank Evacuation on %s (0.42x) — returning cabins safely to terminal!" % str(line["name"])}

## Request boarding a unique real commuter at `from_station_pid` onto an open commissioned Skycar line.
func request_board(line_id: String, from_station_pid: String, rid: String, save, builder, clock := 0.0, sky_clock = null) -> Dictionary:
	var line := _line_by_id(save, line_id)
	if line.is_empty():
		return {"ok": false, "wait": false, "reason": "Skycar line missing."}
	if not bool(line.get("commissioned", false)) or not bool(line.get("service_open", false)):
		return {"ok": false, "wait": false, "reason": str(line.get("closed_reason", "Skycar closed"))}
	if is_severe_squall(clock, sky_clock):
		return {"ok": false, "wait": false, "reason": "Squall closure"}
	if rid.is_empty() or not _has_resident(save, rid):
		return {"ok": false, "wait": false, "reason": "Unknown resident"}
	if rid == str(line.get("operator_id", "")) or BayVisitors.active_skycar_operator_ids(save).has(rid):
		return {"ok": false, "wait": false, "reason": "Active Skycar operator cannot ride as passenger"}
	if is_resident_on_any_cabin(save, rid):
		return {"ok": false, "wait": false, "reason": "Resident already aboard a Skycar cabin"}
	var flying := BayVisitors.active_flight_pilot_ids(save)
	var maint := BayVisitors.active_maint_crew_ids(save)
	if flying.has(rid) or maint.has(rid):
		return {"ok": false, "wait": false, "reason": "Resident on exclusive flight/maintenance duty"}

	var at_a := (from_station_pid == str(line["station_a_pid"]))
	var at_b := (from_station_pid == str(line["station_b_pid"]))
	if not at_a and not at_b:
		return {"ok": false, "wait": false, "reason": "Not a terminal of this Skycar line"}
	var want_state := "docked_a" if at_a else "docked_b"
	var other_state := "docked_b" if at_a else "docked_a"
	var cabins: Array = line["cabins"]

	for c_raw in cabins:
		var cab: Dictionary = c_raw
		if str(cab.get("state", "")) == want_state:
			var pax: Array = cab["passengers"]
			if pax.size() < CABIN_CAP:
				pax.append(rid)
				cab["dir"] = 1 if at_a else -1
				cab["origin_end"] = 0 if at_a else 1
				if float(cab.get("dwell", 0.0)) <= 0.0:
					cab["dwell"] = CABIN_DWELL_S
				return {"ok": true, "cabin_id": str(cab["id"]), "line_name": str(line["name"])}

	# No open seat docked here yet — summon an idle empty cabin from the opposite terminal if one is sitting there!
	var incoming := false
	for c_raw in cabins:
		var cab: Dictionary = c_raw
		var cst := str(cab.get("state", ""))
		if cst == "in_transit" and ((at_a and int(cab.get("dir", 1)) < 0) or (at_b and int(cab.get("dir", 1)) > 0)):
			incoming = true
			break
	if not incoming:
		for c_raw in cabins:
			var cab: Dictionary = c_raw
			if str(cab.get("state", "")) == other_state and (cab["passengers"] as Array).is_empty():
				cab["dir"] = -1 if at_a else 1
				cab["origin_end"] = 1 if at_a else 0
				cab["state"] = "in_transit"
				cab["dwell"] = 0.0
				break
	if builder == null:
		pass
	return {"ok": false, "wait": true, "reason": "Waiting for incoming cabin"}

## Returns exact live 3D seat world position for an onboard resident (zero teleporting / zero drift!).
static func static_passenger_world_pos(rid: String, save, builder) -> Vector3:
	if save == null or builder == null or rid.is_empty():
		return FirstLightBay.FOOT_SPAWN
	for l_raw in ensure_save_state(save):
		if not (l_raw is Dictionary):
			continue
		var ln: Dictionary = l_raw
		var pts := _line_waypoints(ln, builder)
		if pts.size() < 2:
			continue
		var cabins: Array = ln.get("cabins", []) as Array
		for ci in cabins.size():
			var cab: Dictionary = cabins[ci]
			var pax: Array = cab.get("passengers", []) as Array
			var s_idx := pax.find(rid)
			if s_idx >= 0:
				var lat := 1.0 if ci == 0 else -1.0
				var sample := _sample_track_point(pts, float(cab.get("progress", 0.0)), lat, true)
				var cab_root: Vector3 = (sample["pos"] as Vector3) - Vector3(0.0, CABIN_HANGER_DROP_M, 0.0)
				var seat_off: Vector3 = CABIN_SEAT_OFFSETS[s_idx % CABIN_SEAT_OFFSETS.size()]
				var fwd: Vector3 = sample["dir"]
				var yaw := atan2(fwd.x, fwd.z)
				return cab_root + Basis(Vector3.UP, yaw) * seat_off
	return FirstLightBay.FOOT_SPAWN

func passenger_world_pos(rid: String, save, builder) -> Vector3:
	return static_passenger_world_pos(rid, save, builder)

func consume_disembarked_events() -> Array[Dictionary]:
	if pending_disembarks.is_empty():
		return []
	var copy := pending_disembarks.duplicate(true)
	pending_disembarks.clear()
	return copy

## Refuse dismantling any station, tower, or boarding platform while passengers are aboard its Skycar line!
static func can_deconstruct_piece(pid: String, save) -> Dictionary:
	if save == null or pid.is_empty() or not (save.skycar_lines is Array):
		return {"ok": true, "reason": ""}
	for raw in save.skycar_lines:
		if not (raw is Dictionary):
			continue
		var ln: Dictionary = raw
		var touches := (
			str(ln.get("station_a_pid", "")) == pid
			or str(ln.get("station_b_pid", "")) == pid
			or str(ln.get("platform_a_pid", "")) == pid
			or str(ln.get("platform_b_pid", "")) == pid
			or pid in (ln.get("tower_pids", []) as Array)
		)
		if touches:
			var pax_n := _line_passenger_count(ln)
			if pax_n > 0:
				return {
					"ok": false,
					"reason": "Cannot dismantle Skycar structure while %d passenger(s) are aboard %s — wait for docking or Hand-Crank Evacuate [F]!" % [pax_n, str(ln.get("name", "Skycar"))],
				}
	return {"ok": true, "reason": ""}

## Combined material refunds by origin site for BayBuilder.can_deconstruct pre-check!
static func pending_skycar_items_by_site(save, pid: String) -> Dictionary:
	var out: Dictionary = {}
	if save == null or pid.is_empty() or not (save.skycar_lines is Array):
		return out
	for raw in save.skycar_lines:
		if not (raw is Dictionary):
			continue
		var ln: Dictionary = raw
		if bool(ln.get("free_author", false)):
			continue
		var touches := (
			str(ln.get("station_a_pid", "")) == pid
			or str(ln.get("station_b_pid", "")) == pid
			or str(ln.get("platform_a_pid", "")) == pid
			or str(ln.get("platform_b_pid", "")) == pid
			or pid in (ln.get("tower_pids", []) as Array)
		)
		if touches:
			var psite := str(ln.get("paid_site", ""))
			if not out.has(psite):
				out[psite] = {}
			for k in LINE_BUILD_COST:
				out[psite][k] = int((out[psite] as Dictionary).get(k, 0)) + int(LINE_BUILD_COST[k])
	return out

## Static save-layer cleanup so direct BayBuilder.deconstruct_piece calls never leave orphaned skycar_lines!
static func on_piece_removed_save(save, pid: String, refund := true) -> bool:
	if save == null or pid.is_empty() or not (save.skycar_lines is Array):
		return false
	BayEngineering.sync_frontier_sites(save)
	var lines: Array = save.skycar_lines
	var removed_any := false
	for i in range(lines.size() - 1, -1, -1):
		var ln: Dictionary = lines[i]
		var touches := (
			str(ln.get("station_a_pid", "")) == pid
			or str(ln.get("station_b_pid", "")) == pid
			or str(ln.get("platform_a_pid", "")) == pid
			or str(ln.get("platform_b_pid", "")) == pid
			or pid in (ln.get("tower_pids", []) as Array)
		)
		if not touches:
			continue
		if refund and not bool(ln.get("free_author", false)):
			var psite := str(ln.get("paid_site", ""))
			if not psite.is_empty():
				BayEngineering.refund_to_rack(save, psite, LINE_BUILD_COST)
			else:
				for k in LINE_BUILD_COST:
					save.resources[k] = mini(99999, int(save.resources.get(k, 0)) + int(LINE_BUILD_COST[k]))
		lines.remove_at(i)
		removed_any = true
	return removed_any

func on_piece_removed(pid: String, save, builder, refund := true) -> void:
	if save == null or pid.is_empty() or not (save.skycar_lines is Array):
		return
	var lines: Array = save.skycar_lines
	var removed_any := false
	for i in range(lines.size() - 1, -1, -1):
		var ln: Dictionary = lines[i]
		var touches := (
			str(ln.get("station_a_pid", "")) == pid
			or str(ln.get("station_b_pid", "")) == pid
			or str(ln.get("platform_a_pid", "")) == pid
			or str(ln.get("platform_b_pid", "")) == pid
			or pid in (ln.get("tower_pids", []) as Array)
		)
		if not touches:
			continue
		# Safety: never silently delete onboard passengers even if called directly by a script
		if _line_passenger_count(ln) > 0:
			var ra: Dictionary = builder.find_piece(str(ln.get("station_a_pid", ""))) if builder != null else {}
			var pa_rec: Dictionary = builder.find_piece(str(ln.get("platform_a_pid", ""))) if builder != null else {}
			for c_raw in (ln.get("cabins", []) as Array):
				var cab: Dictionary = c_raw
				var pax: Array = cab.get("passengers", []) as Array
				for si in pax.size():
					pending_disembarks.append({
						"rid": str(pax[si]),
						"line_id": str(ln["id"]),
						"cabin_id": str(cab["id"]),
						"station_pid": str(ln["station_a_pid"]),
						"platform_pid": str(ln.get("platform_a_pid", "")),
						"pos": _platform_disembark_pos(pa_rec, ra, si),
						"completed_crossing": false,
					})
				pax.clear()
		if refund and not bool(ln.get("free_author", false)):
			var psite := str(ln.get("paid_site", ""))
			if not psite.is_empty():
				BayEngineering.refund_to_rack(save, psite, LINE_BUILD_COST)
			else:
				for k in LINE_BUILD_COST:
					save.resources[k] = mini(99999, int(save.resources.get(k, 0)) + int(LINE_BUILD_COST[k]))
		var lid := str(ln.get("id", ""))
		_free_line_visual(lid)
		lines.remove_at(i)
		removed_any = true
	if removed_any:
		nav_dirty = true
		ensure_visuals(save, builder)

## Interactive [F] / [Shift+F] prompts when standing near a Skycar Drive Station!
func nearest_interactable_prompt(world_pos: Vector3, save, builder, power_net, reach := 6.2) -> Dictionary:
	if save == null or builder == null:
		return {}
	var best := {}
	var best_sc := 99999.0
	for rec in builder.placed:
		if str(rec.get("state", "complete")) != "complete" or str(rec.get("kit_id", "")) != "skycar_drive_station":
			continue
		var p: Vector3 = rec["pos"]
		if absf(p.y - world_pos.y) > 3.8:
			continue
		var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
		if d >= reach:
			continue
		var pid := str(rec["id"])
		var ln := line_for_station(save, pid)
		if ln.is_empty():
			continue
		var verb := ""
		var action := ""
		var prio := 0.85
		var has_held := false
		for c_raw in (ln.get("cabins", []) as Array):
			var cab: Dictionary = c_raw
			if str(cab.get("state", "")) == "brake_held":
				has_held = true
		if has_held and not bool(ln.get("hand_crank_evac", false)):
			verb = "Evacuate Skycar (0.42x)"
			action = "evac"
			prio = 2.6
		elif not bool(ln.get("commissioned", false)):
			if bool(ln.get("test_run_active", false)):
				verb = "Skycar Test (%.0f%%)" % (float(ln.get("test_run_progress", 0.0)) * 100.0)
				action = "status"
			else:
				var pw := query_line_power(ln, power_net)
				verb = "Test-Run Skycar" if bool(pw["powered"]) else "Test Blocked (%s)" % str(pw["status"])
				action = "test_run"
				prio = 1.4
		elif str(ln.get("operator_id", "")).is_empty():
			verb = "Staff Skycar Op"
			action = "assign_op"
			prio = 1.35
		else:
			verb = "Skycar: %s (%s)" % [
				_resident_name(save, str(ln["operator_id"])),
				"OPEN" if bool(ln.get("service_open", false)) else str(ln.get("closed_reason", "CLOSED")).get_slice("·", 0).strip_edges(),
			]
			action = "status"
			prio = 0.85
		var sc := d - prio
		if sc < best_sc:
			best_sc = sc
			best = {
				"pid": pid,
				"line_id": str(ln["id"]),
				"action": action,
				"verb": verb,
				"has_operator": not str(ln.get("operator_id", "")).is_empty(),
				"operator_name": _resident_name(save, str(ln.get("operator_id", ""))),
				"score": sc,
			}
	return best

func interact_piece(pid: String, save, builder, power_net, nav_graph, clock: float, sky_clock = null, relieve := false) -> Dictionary:
	var ln := line_for_station(save, pid)
	if ln.is_empty():
		return {"ok": false, "reason": "Link two Skycar Drive Stations with [R] first (needs Boarding Platforms + footpaths)."}
	var lid := str(ln["id"])
	if relieve:
		return relieve_operator(lid, save)
	for c_raw in (ln.get("cabins", []) as Array):
		if str((c_raw as Dictionary).get("state", "")) == "brake_held" and not bool(ln.get("hand_crank_evac", false)):
			return engage_hand_crank_evac(lid, save)
	if not bool(ln.get("commissioned", false)):
		return start_test_run(lid, save, builder, power_net, nav_graph, clock, sky_clock)
	if str(ln.get("operator_id", "")).is_empty():
		return assign_operator(lid, "", save, builder, nav_graph)
	var st_txt := "OPEN" if bool(ln.get("service_open", false)) else str(ln.get("closed_reason", "CLOSED"))
	return {
		"ok": true,
		"msg": "%s · %s · Op: %s · %d trips · %ds fares ([Shift+F] relieve operator)." % [
			str(ln["name"]), st_txt, _resident_name(save, str(ln["operator_id"])),
			int(ln.get("trips_completed", 0)), int(ln.get("fares_collected", 0)),
		],
	}

## Main per-tick simulation: commissioning test runs, service windows, squall recall, brake-hold/evac,
## passenger transit & disembark fare receipts, bullwheel/sheave/pulley rotation, and 3D cabin transforms.
func step(dt: float, clock: float, sky_clock, save, builder, power_net, nav_graph = null) -> void:
	if save == null or builder == null:
		return
	BayEngineering.sync_frontier_sites(save)
	_anim_clock += maxf(0.0, dt)
	last_event_msg = ""
	var lines := ensure_save_state(save)
	if lines.is_empty():
		_prune_stale_visuals({})
		return
	ensure_visuals(save, builder)

	var squall_now := is_severe_squall(clock, sky_clock)
	var live_ids: Dictionary = {}

	for l_raw in lines:
		if not (l_raw is Dictionary):
			continue
		var ln: Dictionary = l_raw
		var lid := str(ln["id"])
		live_ids[lid] = true
		var ra: Dictionary = builder.find_piece(str(ln.get("station_a_pid", "")))
		var rb: Dictionary = builder.find_piece(str(ln.get("station_b_pid", "")))
		if ra.is_empty() or rb.is_empty():
			continue
		var plat_a: Dictionary = builder.find_piece(str(ln.get("platform_a_pid", "")))
		var plat_b: Dictionary = builder.find_piece(str(ln.get("platform_b_pid", "")))
		var pts := _line_waypoints(ln, builder)
		var span_m := _polyline_length(pts)

		var pw := query_line_power(ln, power_net)
		var powered := bool(pw["powered"])
		var speed_mult := float(pw["speed_mult"])
		ln["power_pid"] = str(pw["power_pid"])

		# Validate operator still exists & isn't away flying / in maintenance
		var op_id := str(ln.get("operator_id", ""))
		if not op_id.is_empty():
			var fly_m := BayVisitors.active_flight_pilot_ids(save)
			var mnt_m := BayVisitors.active_maint_crew_ids(save)
			if not _has_resident(save, op_id) or fly_m.has(op_id) or mnt_m.has(op_id):
				ln["operator_id"] = ""
				op_id = ""
				nav_dirty = true

		var prev_open := bool(ln.get("service_open", false))
		var moving_now := false
		var haul_sign := 1.0
		var cabins: Array = ln["cabins"]

		# 1. Commissioning Test Run (uncrewed empty cabin crossing A -> B)
		if bool(ln.get("test_run_active", false)) and not bool(ln.get("commissioned", false)):
			ln["service_open"] = false
			if squall_now:
				ln["closed_reason"] = "TEST RUN PAUSED · SQUALL"
			elif not powered:
				ln["closed_reason"] = "TEST RUN PAUSED · %s" % str(pw["status"])
			else:
				var c1: Dictionary = cabins[0]
				var c2: Dictionary = cabins[1]
				var step_p := (dt * BASE_CABIN_SPEED_MPS * maxf(0.85, speed_mult)) / span_m
				var np := clampf(float(c1.get("progress", 0.0)) + step_p, 0.0, 1.0)
				c1["progress"] = np
				c1["dir"] = 1
				c1["state"] = "in_transit"
				# Smoothly counterweight Cabin 2 from B -> A in sync with Cabin 1 so there is zero end-of-test snap!
				c2["progress"] = 1.0 - np
				c2["dir"] = -1
				c2["state"] = "in_transit"
				ln["test_run_progress"] = np
				ln["closed_reason"] = "TEST RUN · %.0f%%" % (np * 100.0)
				moving_now = true
				haul_sign = 1.0
				if np >= 1.0:
					c1["progress"] = 1.0
					c1["state"] = "docked_b"
					c1["dir"] = -1
					c2["progress"] = 0.0
					c2["state"] = "docked_a"
					c2["dir"] = 1
					ln["test_run_active"] = false
					ln["test_run_progress"] = 1.0
					ln["commissioned"] = true
					ln["closed_reason"] = "ASSIGN OPERATOR [F]" if op_id.is_empty() else "OPEN"
					BayEngineering.mark_commissioned(save, str(ln["station_a_pid"]))
					BayEngineering.mark_commissioned(save, str(ln["station_b_pid"]))
					nav_dirty = true
					last_event_msg = "%s commissioned via real test run! Staff an operator [F] to open commuter service." % str(ln["name"])
		else:
			# 2. Normal Service / Squall Closure / Power-Loss Brake Hold & Hand-Crank Evacuation
			var platforms_ok := (not plat_a.is_empty()) and (not plat_b.is_empty())
			if platforms_ok and nav_graph != null:
				platforms_ok = nav_graph.is_platform_connected_to_footpath(str(ln.get("platform_a_pid", "")), str(ln["station_a_pid"])) and nav_graph.is_platform_connected_to_footpath(str(ln.get("platform_b_pid", "")), str(ln["station_b_pid"]))
			var commissioned := bool(ln.get("commissioned", false))
			var evac_on := bool(ln.get("hand_crank_evac", false))

			if not commissioned:
				ln["service_open"] = false
				ln["closed_reason"] = "AWAITING TEST RUN [F]"
			else:
				# Always enforce airborne cabin safety transitions FIRST (even if a footpath was removed mid-flight!),
				# so power loss, operator relief, or squall can NEVER leave an airborne cabin un-evacuable!
				if not powered or op_id.is_empty():
					for c_raw in cabins:
						var cab: Dictionary = c_raw
						if str(cab.get("state", "")) in ["in_transit", "recalling"]:
							cab["state"] = "brake_held"
				elif squall_now:
					for c_raw in cabins:
						var cab: Dictionary = c_raw
						if str(cab.get("state", "")) == "in_transit":
							cab["state"] = "recalling"
							cab["dir"] = 1 if float(cab.get("progress", 0.0)) >= 0.5 else -1

				if not platforms_ok:
					ln["service_open"] = false
					if evac_on:
						ln["closed_reason"] = "HAND-CRANK EVACUATION (0.42x)"
					elif _has_brake_held(cabins):
						var hold_src := str(pw["status"]) if not powered else ("NO OP" if op_id.is_empty() else "HOLD")
						ln["closed_reason"] = "BRAKE HELD · FOOTPATH & %s (Evac [F])" % hold_src
					else:
						ln["closed_reason"] = "FOOTPATH DISCONNECTED"
				elif squall_now:
					ln["service_open"] = false
					var airborne := false
					for c_raw in cabins:
						if str((c_raw as Dictionary).get("state", "")) in ["recalling", "brake_held"]:
							airborne = true
					ln["closed_reason"] = "HAND-CRANK EVACUATION (0.42x)" if evac_on else ("SQUALL CLOSURE · RECALLING CABINS" if airborne else "SQUALL CLOSURE · SAFE DOCKED")
				elif not powered:
					ln["service_open"] = false
					if evac_on:
						ln["closed_reason"] = "HAND-CRANK EVACUATION (0.42x)"
					elif _has_airborne_or_held(cabins):
						ln["closed_reason"] = "BRAKE HELD · %s (Hand-Crank Evac [F])" % str(pw["status"])
					else:
						ln["closed_reason"] = str(pw["status"])
				elif op_id.is_empty():
					ln["service_open"] = false
					ln["closed_reason"] = "HAND-CRANK EVACUATION (0.42x)" if evac_on else ("OPERATOR NEEDED · BRAKE HELD [F]" if _has_airborne_or_held(cabins) else "ASSIGN OPERATOR [F]")
				else:
					# Full power + operator + platforms + fair skies!
					ln["service_open"] = true
					ln["closed_reason"] = ""
					ln["hand_crank_evac"] = false
					for c_raw in cabins:
						var cab: Dictionary = c_raw
						if str(cab.get("state", "")) == "brake_held":
							cab["state"] = "in_transit"

			# Advance each cabin's real-time dwell / transit / recall / evacuation
			var still_held_or_airborne := false
			for ci in cabins.size():
				var cab: Dictionary = cabins[ci]
				var cst := str(cab.get("state", "docked_a"))
				var pax: Array = cab["passengers"]
				if cst in ["docked_a", "docked_b"]:
					if not pax.is_empty():
						if bool(ln.get("service_open", false)):
							var dw := float(cab.get("dwell", 0.0)) - dt
							cab["dwell"] = maxf(0.0, dw)
							if dw <= 0.0 or pax.size() >= CABIN_CAP:
								cab["dir"] = 1 if cst == "docked_a" else -1
								cab["origin_end"] = 0 if cst == "docked_a" else 1
								cab["state"] = "in_transit"
								cab["dwell"] = 0.0
						else:
							# Whenever service closes (power loss, operator relief, footpath disconnect, or squall),
							# immediately release waiting passengers onto the adjacent Boarding Platform — never trap them docked!
							_disembark_cabin(ln, cab, cst == "docked_a", ra, rb, plat_a, plat_b, save, clock, false)
				elif cst == "in_transit" and powered and not op_id.is_empty():
					var spd := BASE_CABIN_SPEED_MPS * maxf(0.75, speed_mult)
					var dir_i := 1 if int(cab.get("dir", 1)) >= 0 else -1
					var np := clampf(float(cab.get("progress", 0.0)) + float(dir_i) * (dt * spd / span_m), 0.0, 1.0)
					cab["progress"] = np
					moving_now = true
					haul_sign = float(dir_i)
					still_held_or_airborne = true
					if np <= 0.0 or np >= 1.0:
						var docked_a := (np <= 0.0)
						cab["progress"] = 0.0 if docked_a else 1.0
						cab["state"] = "docked_a" if docked_a else "docked_b"
						cab["dir"] = 1 if docked_a else -1
						var orig_end := int(cab.get("origin_end", 1 if docked_a else 0))
						var arrived_end := 0 if docked_a else 1
						_disembark_cabin(ln, cab, docked_a, ra, rb, plat_a, plat_b, save, clock, arrived_end != orig_end)
				elif cst == "recalling":
					if not powered:
						cab["state"] = "brake_held"
						still_held_or_airborne = true
					else:
						var spd_r := BASE_CABIN_SPEED_MPS * SQUALL_RECALL_MULT
						var dir_r := 1 if int(cab.get("dir", 1)) >= 0 else -1
						var np_r := clampf(float(cab.get("progress", 0.0)) + float(dir_r) * (dt * spd_r / span_m), 0.0, 1.0)
						cab["progress"] = np_r
						moving_now = true
						haul_sign = float(dir_r)
						still_held_or_airborne = true
						if np_r <= 0.0 or np_r >= 1.0:
							var docked_a_r := (np_r <= 0.0)
							cab["progress"] = 0.0 if docked_a_r else 1.0
							cab["state"] = "docked_a" if docked_a_r else "docked_b"
							cab["dir"] = 1 if docked_a_r else -1
							var orig_end_r := int(cab.get("origin_end", 1 if docked_a_r else 0))
							var arrived_end_r := 0 if docked_a_r else 1
							_disembark_cabin(ln, cab, docked_a_r, ra, rb, plat_a, plat_b, save, clock, arrived_end_r != orig_end_r)
				elif cst == "brake_held":
					if evac_on:
						# Hand-crank evacuation smoothly brings held cabins to the nearest terminal!
						var dir_e := 1 if float(cab.get("progress", 0.0)) >= 0.5 else -1
						cab["dir"] = dir_e
						var spd_e := BASE_CABIN_SPEED_MPS * HAND_CRANK_EVAC_MULT
						var np_e := clampf(float(cab.get("progress", 0.0)) + float(dir_e) * (dt * spd_e / span_m), 0.0, 1.0)
						cab["progress"] = np_e
						moving_now = true
						haul_sign = float(dir_e)
						still_held_or_airborne = true
						if np_e <= 0.0 or np_e >= 1.0:
							var docked_a_e := (np_e <= 0.0)
							cab["progress"] = 0.0 if docked_a_e else 1.0
							cab["state"] = "docked_a" if docked_a_e else "docked_b"
							cab["dir"] = 1 if docked_a_e else -1
							var orig_end_e := int(cab.get("origin_end", 1 if docked_a_e else 0))
							var arrived_end_e := 0 if docked_a_e else 1
							_disembark_cabin(ln, cab, docked_a_e, ra, rb, plat_a, plat_b, save, clock, arrived_end_e != orig_end_e)
					else:
						still_held_or_airborne = true
			if evac_on and not still_held_or_airborne and _line_passenger_count(ln) == 0:
				ln["hand_crank_evac"] = false
				last_event_msg = "Hand-Crank Evacuation complete on %s — all passengers safely docked!" % str(ln["name"])

		if bool(ln.get("service_open", false)) != prev_open:
			nav_dirty = true

		# 3. Animate Station Bullwheels, Tower Sheaves, Cabin Pulleys & 3D Transforms!
		_update_line_visuals(ln, pts, ra, rb, builder, save, dt, moving_now, haul_sign, squall_now)

	_prune_stale_visuals(live_ids)

func _disembark_cabin(ln: Dictionary, cab: Dictionary, docked_a: bool, ra: Dictionary, rb: Dictionary, plat_a: Dictionary, plat_b: Dictionary, save, clock: float, completed_crossing: bool) -> void:
	var pax: Array = cab.get("passengers", []) as Array
	if pax.is_empty():
		return
	var arr_st_pid := str(ln["station_a_pid"]) if docked_a else str(ln["station_b_pid"])
	var arr_pl_pid := str(ln.get("platform_a_pid", "")) if docked_a else str(ln.get("platform_b_pid", ""))
	var st_rec := ra if docked_a else rb
	var pl_rec := plat_a if docked_a else plat_b
	for si in pax.size():
		var rid := str(pax[si])
		var dpos := _platform_disembark_pos(pl_rec, st_rec, si)
		pending_disembarks.append({
			"rid": rid,
			"line_id": str(ln["id"]),
			"cabin_id": str(cab["id"]),
			"station_pid": arr_st_pid,
			"platform_pid": arr_pl_pid,
			"pos": dpos,
			"completed_crossing": completed_crossing,
		})
		if completed_crossing and save != null:
			var in_lm_fare := LanternmouthTerrain.is_in_bounds(dpos, 40.0)
			var fare_amt := COMMUTER_FARE_SCRIP
			if in_lm_fare and LanternmouthController.is_charter_realized(save) and LanternmouthController.active_charter_path(save) == "timber_fishery":
				fare_amt = COMMUTER_FARE_SCRIP + 1
			ln["trips_completed"] = int(ln.get("trips_completed", 0)) + 1
			ln["fares_collected"] = int(ln.get("fares_collected", 0)) + fare_amt
			save.scrip = int(save.scrip) + fare_amt
			save.trade_income = int(save.trade_income) + fare_amt
			var fare_hub := "lanternmouth" if in_lm_fare else "first_light"
			var fare_buyer := "Lanternmouth Skycar Fare" if in_lm_fare else "Skycar Commuter Fare"
			save.record_receipt(fare_hub, fare_buyer, {"commuter_fare": 1}, fare_amt, clock)
			var fsite_cm := BayEngineering.site_at_pos(dpos)
			if BayEngineering.is_frontier_site_id(fsite_cm):
				FrontierContent.record_frontier_commute(save, BayEngineering.chunk_id_from_site(fsite_cm), 1)
				if in_lm_fare:
					LanternmouthController.reconcile_harbour_stage(save)
			else:
				BayArchipelagoGrowth.record_commute(save, BayArchipelagoGrowth.district_for_pos(dpos), 1)
	pax.clear()
	cab["dwell"] = 0.0

static func _has_airborne_or_held(cabins: Array) -> bool:
	for c_raw in cabins:
		if str((c_raw as Dictionary).get("state", "")) in ["in_transit", "recalling", "brake_held"]:
			return true
	return false

static func _has_brake_held(cabins: Array) -> bool:
	for c_raw in cabins:
		if str((c_raw as Dictionary).get("state", "")) == "brake_held":
			return true
	return false

static func _has_resident(save, rid: String) -> bool:
	if save == null or rid.is_empty():
		return false
	for r_raw in save.residents:
		if r_raw is Dictionary and str((r_raw as Dictionary).get("id", "")) == rid:
			return true
	return false

static func _resident_name(save, rid: String) -> String:
	if save == null or rid.is_empty():
		return "Unassigned"
	for r_raw in save.residents:
		if r_raw is Dictionary and str((r_raw as Dictionary).get("id", "")) == rid:
			return str((r_raw as Dictionary).get("name", rid))
	return rid

# ------------------------------------------------------------------
# 3D Cableway, Cabins, Rotors & Diegetic Station Signboards
# ------------------------------------------------------------------
## FM-2: Hides/restores Frontier Skycar cables, cabins & labels in lockstep with evicted Frontier chunks!
func sync_visual_visibility(builder) -> Dictionary:
	var vis_by_pid: Dictionary = {}
	if builder != null:
		for p in builder.placed:
			var nd: Node3D = p.get("node") as Node3D
			vis_by_pid[str(p["id"])] = (nd != null and is_instance_valid(nd) and nd.visible)
	var total_s := 0
	var vis_s := 0
	for lid in _line_visuals:
		var v: Dictionary = _line_visuals[lid] as Dictionary
		var rt: Node3D = v.get("root") as Node3D
		if rt != null and is_instance_valid(rt):
			var want_v := bool(vis_by_pid.get(str(v.get("station_a_pid", "")), true)) and bool(vis_by_pid.get(str(v.get("station_b_pid", "")), true))
			rt.visible = want_v
			total_s += 1
			if want_v:
				vis_s += 1
	return {"total_skycars": total_s, "visible_skycars": vis_s}

func ensure_visuals(save, builder) -> void:
	if save == null or builder == null:
		return
	var live: Dictionary = {}
	for l_raw in ensure_save_state(save):
		if not (l_raw is Dictionary):
			continue
		var ln: Dictionary = l_raw
		var lid := str(ln["id"])
		live[lid] = true
		if not _line_visuals.has(lid) or not is_instance_valid(_line_visuals[lid]["root"]):
			_build_line_visual(ln, builder)
	_prune_stale_visuals(live)

func _build_line_visual(ln: Dictionary, builder) -> void:
	var lid := str(ln["id"])
	var pts := _line_waypoints(ln, builder)
	if pts.size() < 2:
		return
	var root := Node3D.new()
	root.name = "SkycarLine_" + lid
	add_child(root)

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color("#2f353c")
	cable_mat.metallic = 0.62
	cable_mat.roughness = 0.42

	var haul_mat := StandardMaterial3D.new()
	haul_mat.albedo_color = Color("#b58940")
	haul_mat.metallic = 0.55
	haul_mat.roughness = 0.45

	var cable_segs: Array = []
	var track_xforms: Array[Transform3D] = []
	var haul_xforms: Array[Transform3D] = []
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg_l := maxf(0.1, a.distance_to(b))
		var sag := clampf(seg_l * 0.032, 0.35, 3.6)
		var fwd := (b - a).normalized()
		var right := fwd.cross(Vector3.UP)
		right = Vector3.RIGHT if right.length_squared() < 0.001 else right.normalized()
		var steps := 10
		for track_sign_v in [-1.0, 1.0]:
			var track_sign := float(track_sign_v)
			var prev_p: Vector3 = a + right * (TRACK_HALF_GAUGE_M * track_sign)
			for si in range(1, steps + 1):
				var t := float(si) / float(steps)
				var cur_p: Vector3 = a.lerp(b, t) - Vector3(0.0, sin(t * PI) * sag, 0.0) + right * (TRACK_HALF_GAUGE_M * track_sign)
				# Twin cables: thick dark track cable + thinner brass haul rope right underneath, batched into 2 MultiMeshes!
				for rope_i in 2:
					var y_off := 0.0 if rope_i == 0 else -0.16
					var p0 := prev_p + Vector3(0.0, y_off, 0.0)
					var p1 := cur_p + Vector3(0.0, y_off, 0.0)
					var d_vec := p1 - p0
					var d_len := d_vec.length()
					if d_len < 0.05:
						continue
					var dir_n := d_vec / d_len
					var up_ref := Vector3.FORWARD if absf(dir_n.dot(Vector3.UP)) > 0.95 else Vector3.UP
					var x_ax := up_ref.cross(dir_n).normalized()
					var z_ax := dir_n.cross(x_ax).normalized()
					var xf := Transform3D(Basis(x_ax, dir_n * d_len, z_ax), (p0 + p1) * 0.5)
					if rope_i == 0:
						track_xforms.append(xf)
					else:
						haul_xforms.append(xf)
				prev_p = cur_p
	for rope_i in 2:
		var xfs: Array[Transform3D] = track_xforms if rope_i == 0 else haul_xforms
		if xfs.is_empty():
			continue
		var cm := CylinderMesh.new()
		cm.top_radius = 0.048 if rope_i == 0 else 0.024
		cm.bottom_radius = cm.top_radius
		cm.height = 1.0
		cm.radial_segments = 6
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cm
		mm.instance_count = xfs.size()
		for xi in xfs.size():
			mm.set_instance_transform(xi, xfs[xi])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "TrackCableMM" if rope_i == 0 else "HaulCableMM"
		mmi.multimesh = mm
		mmi.material_override = cable_mat if rope_i == 0 else haul_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		cable_segs.append(mmi)

	# Spawn 2 counterbalanced physical Skycar Passenger Cabins (skycar_passenger_cabin.glb)!
	var cab_vis: Array = []
	for ci in 2:
		var cab_pivot := Node3D.new()
		cab_pivot.name = "SkycarCabin_%s_%d" % [lid, ci + 1]
		var glb := KitVisuals.build_piece_node("skycar_passenger_cabin", false, true)
		# Hang cabin body below cab_pivot placed directly on the steel track cable so roll sway pivots naturally on the sheaves!
		glb.position = Vector3(0.0, -CABIN_HANGER_DROP_M, 0.0)
		cab_pivot.add_child(glb)
		var badge := WorldSign.new()
		badge.visibility_range_end = 32.0
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.font_size = 18
		badge.pixel_size = 0.0068
		badge.modulate = Color("#ffe59e")
		badge.outline_modulate = Color("#181410")
		badge.outline_size = 6
		badge.position = Vector3(0.0, 0.56, 0.0)
		cab_pivot.add_child(badge)
		root.add_child(cab_pivot)
		var pulley_f := _find_child_by_name(glb, "Rotor_Pulley_F")
		var pulley_r := _find_child_by_name(glb, "Rotor_Pulley_R")
		var pulley_legacy := _find_child_by_name(glb, "Rotor_Pulley")
		cab_vis.append({"root": cab_pivot, "glb": glb, "pulley_f": pulley_f, "pulley_r": pulley_r, "pulley": pulley_legacy, "badge": badge})

	# Station status signboards & indicator jewels raised cleanly above the gable roof ridge (y=5.20)
	var ra: Dictionary = builder.find_piece(str(ln["station_a_pid"]))
	var rb: Dictionary = builder.find_piece(str(ln["station_b_pid"]))
	var lbl_a := _make_station_label(root, (ra["pos"] as Vector3) + Vector3(0.0, 6.35, 0.0))
	var lbl_b := _make_station_label(root, (rb["pos"] as Vector3) + Vector3(0.0, 6.35, 0.0))
	var jewel_a := _make_status_jewel(root, (ra["pos"] as Vector3) + Vector3(0.0, 5.65, 0.0))
	var jewel_b := _make_status_jewel(root, (rb["pos"] as Vector3) + Vector3(0.0, 5.65, 0.0))

	if _npr != null:
		_npr.convert_subtree(root)
	# Duplicate jewel materials AFTER NPR conversion so each station tints independently in Forward+!
	if jewel_a.material_override != null:
		jewel_a.material_override = jewel_a.material_override.duplicate()
	if jewel_b.material_override != null:
		jewel_b.material_override = jewel_b.material_override.duplicate()

	_line_visuals[lid] = {
		"root": root,
		"cables": cable_segs,
		"cabins": cab_vis,
		"label_a": lbl_a,
		"label_b": lbl_b,
		"jewel_a": jewel_a,
		"jewel_b": jewel_b,
		"station_a_pid": str(ln["station_a_pid"]),
		"station_b_pid": str(ln["station_b_pid"]),
	}

static func _make_station_label(parent: Node3D, pos: Vector3) -> Label3D:
	var lbl := WorldSign.new()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 20
	lbl.pixel_size = 0.0072
	lbl.modulate = Color("#7cf2ca")
	lbl.outline_modulate = Color("#181410")
	lbl.outline_size = 6
	lbl.position = pos
	parent.add_child(lbl)
	return lbl

static func _make_status_jewel(parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#7cf2ca")
	m.emission_enabled = true
	m.emission = Color("#7cf2ca")
	m.emission_energy_multiplier = 1.6
	mi.material_override = m
	parent.add_child(mi)
	return mi

static func _tint_jewel(mi: MeshInstance3D, col: Color) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	var m := mi.material_override
	if m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter("albedo_color", col)
		(m as ShaderMaterial).set_shader_parameter("emission_color", col)
		(m as ShaderMaterial).set_shader_parameter("emission_energy", 1.6)
	elif m is StandardMaterial3D:
		(m as StandardMaterial3D).albedo_color = col
		(m as StandardMaterial3D).emission = col

func _update_line_visuals(ln: Dictionary, pts: Array[Vector3], ra: Dictionary, rb: Dictionary, builder, save, dt: float, moving: bool, haul_sign: float, squall_now: bool) -> void:
	var lid := str(ln["id"])
	if not _line_visuals.has(lid):
		return
	var vis: Dictionary = _line_visuals[lid]
	var rt_ln: Node3D = vis.get("root") as Node3D
	var na_vis: Node3D = ra.get("node") as Node3D
	var nb_vis: Node3D = rb.get("node") as Node3D
	if rt_ln != null and is_instance_valid(rt_ln) and na_vis != null and is_instance_valid(na_vis) and nb_vis != null and is_instance_valid(nb_vis):
		rt_ln.visible = na_vis.visible and nb_vis.visible
	var cab_vis: Array = vis["cabins"]
	var cabins: Array = ln.get("cabins", []) as Array
	for ci in mini(cab_vis.size(), cabins.size()):
		var cab: Dictionary = cabins[ci]
		var cv: Dictionary = cab_vis[ci]
		var croot: Node3D = cv["root"] as Node3D
		if croot == null or not is_instance_valid(croot):
			continue
		var lat := 1.0 if ci == 0 else -1.0
		var sample := _sample_track_point(pts, float(cab.get("progress", 0.0)), lat, true)
		var fwd: Vector3 = sample["dir"]
		var yaw := atan2(fwd.x, fwd.z)
		var cst := str(cab.get("state", "docked_a"))
		var sway_amp := 0.065 if squall_now else (0.028 if cst in ["in_transit", "recalling"] else 0.008)
		var sway := sin(_anim_clock * 2.1 + float(ci) * 1.9) * sway_amp
		croot.position = sample["pos"] as Vector3
		croot.rotation = Vector3(0.0, yaw, sway)
		var spin_rate := 0.0
		if cst in ["in_transit", "recalling"]:
			spin_rate = 4.2 * (1.0 if int(cab.get("dir", 1)) >= 0 else -1.0)
		elif cst == "brake_held" and bool(ln.get("hand_crank_evac", false)):
			spin_rate = 1.8 * (1.0 if int(cab.get("dir", 1)) >= 0 else -1.0)
		if spin_rate != 0.0 and dt > 0.0:
			for pk in ["pulley_f", "pulley_r", "pulley"]:
				var pul: Node3D = cv.get(pk) as Node3D
				if pul != null and is_instance_valid(pul):
					pul.rotation.x += dt * spin_rate
		var badge: Label3D = cv["badge"] as Label3D
		if badge != null and is_instance_valid(badge):
			var pax: Array = cab.get("passengers", []) as Array
			if not pax.is_empty():
				badge.visible = true
				badge.text = "CAB %d · %d/%d PAX" % [ci + 1, pax.size(), CABIN_CAP]
			elif cst == "brake_held":
				badge.visible = true
				badge.text = "CAB %d · BRAKE HELD" % (ci + 1)
			elif bool(ln.get("test_run_active", false)) and ci == 0:
				badge.visible = true
				badge.text = "TEST RUN · %.0f%%" % (float(ln.get("test_run_progress", 0.0)) * 100.0)
			else:
				badge.visible = false

	# Spin station bullwheels & intermediate anchor tower sheaves whenever cable moves!
	if moving and dt > 0.0:
		for st_rec in [ra, rb]:
			var sn_v: Variant = st_rec.get("node", null)
			if sn_v != null and is_instance_valid(sn_v):
				var bw_refs := _get_skycar_rotors(str(st_rec.get("id", "")), sn_v as Node3D)
				var bw_v: Variant = bw_refs.get("bullwheel", null)
				if bw_v != null and is_instance_valid(bw_v):
					(bw_v as Node3D).rotation.y += dt * 2.8 * haul_sign
		for tpid in (ln.get("tower_pids", []) as Array):
			var tr: Dictionary = builder.find_piece(str(tpid))
			var tn_v: Variant = tr.get("node", null)
			if tn_v != null and is_instance_valid(tn_v):
				var sh_refs := _get_skycar_rotors(str(tpid), tn_v as Node3D)
				var sh_v: Variant = sh_refs.get("sheave", null)
				if sh_v != null and is_instance_valid(sh_v):
					(sh_v as Node3D).rotation.x += dt * 3.8 * haul_sign
	if _rotor_cache.size() > builder.placed.size() + 8:
		for rpid in _rotor_cache.keys():
			if builder.find_piece(str(rpid)).is_empty():
				_rotor_cache.erase(rpid)

	# Update diegetic 3D station signboard & jewel color
	var is_open := bool(ln.get("service_open", false))
	var col := Color("#7cf2ca") if is_open else (Color("#8cd4ff") if squall_now else Palette.AMBER_GLOW)
	if str(ln.get("closed_reason", "")).find("BRAKE") >= 0 or str(ln.get("closed_reason", "")).find("NO POWER") >= 0:
		col = Color("#ff725e")
	var op_s := _resident_name(save, str(ln.get("operator_id", ""))) if not str(ln.get("operator_id", "")).is_empty() else "Unstaffed"
	var txt := "%s\n%s · Op: %s · %d trips · %ds" % [
		str(ln["name"]).to_upper(),
		"OPEN · 2 CABINS" if is_open else str(ln.get("closed_reason", "CLOSED")),
		op_s,
		int(ln.get("trips_completed", 0)),
		int(ln.get("fares_collected", 0)),
	]
	for k in ["label_a", "label_b"]:
		var lbl: Label3D = vis.get(k) as Label3D
		if lbl != null and is_instance_valid(lbl):
			lbl.text = txt
			(lbl as WorldSign).set_sign_color(col)
	_tint_jewel(vis.get("jewel_a") as MeshInstance3D, col)
	_tint_jewel(vis.get("jewel_b") as MeshInstance3D, col)

static func _find_child_by_name(node: Node, target: String) -> Node3D:
	if node == null or not is_instance_valid(node):
		return null
	for c in node.get_children():
		if c.name == target and c is Node3D:
			return c as Node3D
		var sub := _find_child_by_name(c, target)
		if sub != null:
			return sub
	return null

func _get_skycar_rotors(pid: String, nd: Node3D) -> Dictionary:
	var iid: int = nd.get_instance_id()
	var cur: Dictionary = _rotor_cache.get(pid, {})
	if int(cur.get("iid", 0)) == iid:
		return cur
	cur = {
		"iid": iid,
		"bullwheel": _find_child_by_name(nd, "Rotor_Bullwheel"),
		"sheave": _find_child_by_name(nd, "Rotor_Sheave"),
	}
	_rotor_cache[pid] = cur
	return cur

func _free_line_visual(lid: String) -> void:
	if _line_visuals.has(lid):
		var r: Node3D = _line_visuals[lid].get("root") as Node3D
		if r != null and is_instance_valid(r):
			r.queue_free()
		_line_visuals.erase(lid)

func _prune_stale_visuals(live_ids: Dictionary) -> void:
	for lid in _line_visuals.keys():
		if not live_ids.has(lid):
			_free_line_visual(lid)

func hud_summary(save) -> Dictionary:
	var lines := ensure_save_state(save)
	var open_n := 0
	var pax_n := 0
	var trips := 0
	var fares := 0
	var closed_reason := ""
	for raw in lines:
		if not (raw is Dictionary):
			continue
		var ln: Dictionary = raw
		if bool(ln.get("service_open", false)):
			open_n += 1
		elif closed_reason.is_empty():
			closed_reason = str(ln.get("closed_reason", "CLOSED"))
		pax_n += _line_passenger_count(ln)
		trips += int(ln.get("trips_completed", 0))
		fares += int(ln.get("fares_collected", 0))
	return {
		"lines": lines.size(),
		"open": open_n,
		"riding": pax_n,
		"trips": trips,
		"fares": fares,
		"closed_reason": closed_reason,
	}
