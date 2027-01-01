extends Node3D
## Mechanical Archipelago · Sprint MA-4 · Freight Infrastructure
## Player-built Inclined Rail Carts / Funiculars, Heavy Reinforced Cableway Upgrades,
## Steep-Grade Counterweight / Torque Physics, Flight-Corridor Clearance, and Real-Load Commissioning.
## Plugs directly into BayLogistics, BayPower, BayBuilder, BayEngineering, and BaySave (zero duplicate state!).

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Palette = preload("res://game/palette.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")

const MIN_INCLINE_SPAN_M := 8.0
const MAX_INCLINE_SPAN_M := 280.0
const MAX_INCLINE_GRADE := 0.85
const STEEP_GRADE_THRESHOLD := 0.24
const COUNTERWEIGHT_REACH_M := 6.8
const TRACK_CORRIDOR_RADIUS_M := 5.5
const DIRECT_DEPOSIT_CHUTE_REACH_M := 14.0
const QUAY_DEPOT_UNLOAD_REACH_M := 14.5
const REMOTE_RACK_UNLOAD_REACH_M := 14.5

const INCLINE_BUILD_COST := {"planks": 2, "scrap": 2}  ## Plus 1 cable_spools
const INCLINE_UPGRADE_COST := {"fittings": 1, "gears": 1, "reinforced_cable": 1}
const HEAVY_LINK_UPGRADE_COST := {"reinforced_cable": 1, "fittings": 1}
const INCLINE_REPAIR_COST := {"scrap": 1}

const BASE_CART_SPEED_MPS := 5.2
const TIER2_SPEED_MULT := 1.45
const WEAR_PER_DELIVERY := 0.045
const HEAVY_LINK_SPEED_MULT := 1.45
const HEAVY_LINK_MAX_SPAN_M := 240.0
const HEAVY_LINK_MAX_REMOTE_SPAN_M := 520.0

var _incline_visuals: Dictionary = {}  ## inc_id -> {root, carts: Array<{node, crate, wheels_f, wheels_r}>, label, lamp, cable_seg}
var _rotor_cache: Dictionary = {}      ## pid -> {iid, drum, sheave, roller, winch}
var _chute_timers: Dictionary = {}     ## inc_id -> float
var _incline_status: Dictionary = {}   ## inc_id -> {status, grade, speed, powered, has_cw, track_segs, op_bonus}
var _npr = null
var _next_seq := 1
var total_incline_deliveries := 0
var deposit_drawn_dirty := false

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline

static func ensure_save_state(save) -> Dictionary:
	if save == null:
		return {"inclines": [], "commissioned_links": []}
	if not (save.freight_routes is Dictionary):
		save.freight_routes = {}
	var fr: Dictionary = save.freight_routes
	if not (fr.get("inclines") is Array):
		fr["inclines"] = []
	if not (fr.get("commissioned_links") is Array):
		fr["commissioned_links"] = []
	return fr

static func cargo_mass(mat: String) -> float:
	match mat:
		"volcanic_ore", "ingot_metal", "scrap", "gears", "shafts", "reinforced_cable":
			return 1.55
		"brass", "fittings", "coal_coke", "fuel_drums":
			return 1.25
		_:
			return 1.0

static func _item_color(mat: String) -> Color:
	match mat:
		"volcanic_ore": return Color("#6b3f35")
		"ingot_metal": return Color("#788694")
		"gears": return Color("#d49e3a")
		"shafts": return Color("#5f7e9c")
		"fittings": return Color("#c8843b")
		"reinforced_cable": return Color("#3b444c")
		"coal_coke": return Color("#2d2c30")
		"planks": return Color("#d29a58")
		"hemp_fibre": return Color("#b9a868")
		"rope": return Color("#c4a872")
		"fuel_drums": return Color("#2e9c92")
		"scrap": return Color("#5c636a")
		"brass": return Color("#dfae3e")
		_: return Color("#b68652")

static func _apply_tint(mi: MeshInstance3D, col: Color, emissive := false) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	var m := mi.material_override
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("albedo_color", col)
		if emissive:
			sm.set_shader_parameter("emission_color", col)
			sm.set_shader_parameter("emission_strength", 1.55)
	elif m is StandardMaterial3D:
		var st := m as StandardMaterial3D
		st.albedo_color = col
		if emissive:
			st.emission_enabled = true
			st.emission = col
			st.emission_energy_multiplier = 1.55

static func count_track_segments(p0: Vector3, p1: Vector3, builder) -> int:
	if builder == null:
		return 0
	var seg := p1 - p0
	var len_sq := seg.length_squared()
	if len_sq < 1.0:
		return 0
	var cnt := 0
	for rec in builder.placed:
		if str(rec.get("state", "complete")) != "complete" or str(rec.get("kit_id", "")) != "rail_track_segment":
			continue
		var rp: Vector3 = rec["pos"]
		var t := clampf((rp - p0).dot(seg) / len_sq, 0.0, 1.0)
		var closest := p0 + seg * t
		if rp.distance_to(closest) <= TRACK_CORRIDOR_RADIUS_M:
			cnt += 1
	return mini(cnt, 6)

static func has_upper_counterweight(start_pid: String, end_pid: String, builder) -> bool:
	if builder == null:
		return false
	var ra: Dictionary = builder.find_piece(start_pid)
	var rb: Dictionary = builder.find_piece(end_pid)
	if ra.is_empty() or rb.is_empty():
		return false
	var pa: Vector3 = ra["pos"]
	var pb: Vector3 = rb["pos"]
	var hi_p := pa if pa.y >= pb.y else pb
	for rec in builder.placed:
		if str(rec.get("state", "complete")) != "complete" or str(rec.get("kit_id", "")) != "stone_counterweight":
			continue
		if (rec["pos"] as Vector3).distance_to(hi_p) <= COUNTERWEIGHT_REACH_M:
			return true
	return false

## Dynamic extra torque demand on a funicular_station caused by steep incline grade (called by BayPower!).
static func extra_torque_load_for_piece(pid: String, save, builder) -> float:
	if save == null or builder == null or not (save.freight_routes is Dictionary):
		return 0.0
	var inclines: Array = (save.freight_routes as Dictionary).get("inclines", []) as Array
	var max_extra := 0.0
	for raw in inclines:
		if not (raw is Dictionary):
			continue
		var inc: Dictionary = raw
		var sp := str(inc.get("start_pid", ""))
		var ep := str(inc.get("end_pid", ""))
		if pid != sp and pid != ep:
			continue
		var gr := float(inc.get("grade", 0.0))
		if gr < 0.18:
			continue
		var pen := 24.0 if gr >= 0.30 else 12.0
		if has_upper_counterweight(sp, ep, builder):
			pen *= 0.55
		if int(inc.get("tier", 1)) >= 2:
			pen *= 0.80
		max_extra = maxf(max_extra, pen)
	return max_extra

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

static func _can_debit_local_res(save, rsite: String, bill: Dictionary, spools := 0) -> bool:
	if save == null:
		return false
	if spools > 0 and int(save.cable_spools) < spools:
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

static func _debit_local_res(save, rsite: String, bill: Dictionary, spools := 0) -> bool:
	if not _can_debit_local_res(save, rsite, bill, spools):
		return false
	if spools > 0:
		save.cable_spools = maxi(0, int(save.cable_spools) - spools)
	if not rsite.is_empty():
		return BayEngineering.debit_rack(save, rsite, bill)
	for k in bill:
		save.resources[k] = maxi(0, int(save.resources[k]) - int(bill[k]))
	return true

static func _can_credit_local_res(save, rsite: String, items: Dictionary) -> bool:
	return BayIndustry.can_credit_items(save, rsite, items)

static func _credit_local_res(save, rsite: String, mat: String, qty := 1) -> bool:
	return BayIndustry._credit_local(save, rsite, mat, qty)

static func can_add_incline(start_pid: String, end_pid: String, save, builder, player_pos := Vector3.ZERO, free_author := false) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save/builder context."}
	BayEngineering.sync_frontier_sites(save)
	if start_pid.is_empty() or end_pid.is_empty() or start_pid == end_pid:
		return {"ok": false, "reason": "Pick a second Funicular Terminal."}
	var ra: Dictionary = builder.find_piece(start_pid)
	var rb: Dictionary = builder.find_piece(end_pid)
	if ra.is_empty() or rb.is_empty():
		return {"ok": false, "reason": "Funicular Terminal missing."}
	if str(ra.get("state", "complete")) != "complete" or str(rb.get("state", "complete")) != "complete":
		return {"ok": false, "reason": "Finish constructing both Funicular Terminals first."}
	if str(ra["kit_id"]) != "funicular_station" or str(rb["kit_id"]) != "funicular_station":
		return {"ok": false, "reason": "Inclined rail requires two Funicular Terminals."}
	var fr := ensure_save_state(save)
	for raw in fr["inclines"]:
		if raw is Dictionary:
			var sp := str((raw as Dictionary).get("start_pid", ""))
			var ep := str((raw as Dictionary).get("end_pid", ""))
			if (sp == start_pid and ep == end_pid) or (sp == end_pid and ep == start_pid):
				return {"ok": false, "reason": "Incline track already connects these two terminals."}
	var pa: Vector3 = ra["pos"]
	var pb: Vector3 = rb["pos"]
	var length := pa.distance_to(pb)
	if length < MIN_INCLINE_SPAN_M:
		return {"ok": false, "reason": "Terminals too close for rail incline (%.1f / %.0f m min)." % [length, MIN_INCLINE_SPAN_M]}
	if length > MAX_INCLINE_SPAN_M:
		return {"ok": false, "reason": "Incline span too long (%.0f / %.0f m max)." % [length, MAX_INCLINE_SPAN_M]}
	var hdist := Vector2(pb.x - pa.x, pb.z - pa.z).length()
	var grade := absf(pb.y - pa.y) / maxf(1.0, hdist)
	if grade > MAX_INCLINE_GRADE:
		return {"ok": false, "reason": "Grade too steep (%.0f%% > %.0f%% max) — use a Cliff Hoist or aerial cableway." % [grade * 100.0, MAX_INCLINE_GRADE * 100.0]}
	var clr := NavBeacons.check_corridor_clearance(pa + Vector3(0.0, 1.5, 0.0), pb + Vector3(0.0, 1.5, 0.0), 1.5)
	if not bool(clr.get("ok", true)):
		return clr
	if not free_author:
		var rsite := _local_site_for_action(pa, pb, player_pos if player_pos != Vector3.ZERO else pa)
		if not _can_debit_local_res(save, rsite, INCLINE_BUILD_COST, 1):
			var loc_s := ("%s Staging Rack" % str(BayEngineering.site_by_id(rsite).get("short", rsite))) if not rsite.is_empty() else "First Light stores"
			return {"ok": false, "reason": "Need 2 Planks, 2 Scrap in %s + 1 Cable Spool to lay funicular incline." % loc_s}
	return {"ok": true, "length": length, "grade": grade, "reason": ""}

func add_incline(start_pid: String, end_pid: String, save, builder, player_pos := Vector3.ZERO, free_author := false) -> Dictionary:
	var chk := can_add_incline(start_pid, end_pid, save, builder, player_pos, free_author)
	if not bool(chk.get("ok", false)):
		return chk
	var ra: Dictionary = builder.find_piece(start_pid)
	var rb: Dictionary = builder.find_piece(end_pid)
	var pa: Vector3 = ra["pos"]
	var pb: Vector3 = rb["pos"]
	var paid_site := ""
	if not free_author:
		var rsite := _local_site_for_action(pa, pb, player_pos if player_pos != Vector3.ZERO else pa)
		if not _debit_local_res(save, rsite, INCLINE_BUILD_COST, 1):
			return {"ok": false, "reason": "Local materials insufficient for incline track."}
		paid_site = rsite
	var fr := ensure_save_state(save)
	var used_ids: Dictionary = {}
	for ex in fr["inclines"]:
		if ex is Dictionary:
			used_ids[str((ex as Dictionary).get("id", ""))] = true
	var iid := "inc_%d" % _next_seq
	while used_ids.has(iid):
		_next_seq += 1
		iid = "inc_%d" % _next_seq
	_next_seq += 1
	var hi_pid := start_pid if pa.y >= pb.y else end_pid
	var inc := {
		"id": iid,
		"start_pid": start_pid,
		"end_pid": end_pid,
		"grade": snappedf(float(chk["grade"]), 0.001),
		"length": snappedf(float(chk["length"]), 0.1),
		"tier": 1,
		"commissioned": false,
		"wear": 0.0,
		"carts": [],
		"power_pid": hi_pid,
		"deliveries": 0,
		"paid_site": paid_site,
		"upgrade_paid_site": "",
		"free_author": free_author,
	}
	(fr["inclines"] as Array).append(inc)
	_rebuild_incline_visual(inc, builder)
	var gr_pct := roundi(float(inc["grade"]) * 100.0)
	var cw_note := " (steep — add Stone Counterweight or Steam/Diesel torque!)" if float(inc["grade"]) >= STEEP_GRADE_THRESHOLD and not has_upper_counterweight(start_pid, end_pid, builder) else ""
	return {
		"ok": true,
		"incline": inc,
		"msg": "Laid Funicular Rail Incline (%.0f m · %d%% grade) — deliver 1 real load to commission!%s" % [float(inc["length"]), gr_pct, cw_note],
	}

static func incline_for_piece(pid: String, save) -> Dictionary:
	if save == null or not (save.freight_routes is Dictionary):
		return {}
	for raw in (save.freight_routes as Dictionary).get("inclines", []):
		if raw is Dictionary:
			var inc: Dictionary = raw
			if str(inc.get("start_pid", "")) == pid or str(inc.get("end_pid", "")) == pid:
				return inc
	return {}

static func find_incline(incline_id: String, save) -> Dictionary:
	if save == null or not (save.freight_routes is Dictionary):
		return {}
	for raw in (save.freight_routes as Dictionary).get("inclines", []):
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == incline_id:
			return raw as Dictionary
	return {}

func upgrade_incline(incline_id: String, save, builder, player_pos := Vector3.ZERO) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save/builder context."}
	BayEngineering.sync_frontier_sites(save)
	var inc := find_incline(incline_id, save)
	if inc.is_empty():
		return {"ok": false, "reason": "Funicular incline not found."}
	if int(inc.get("tier", 1)) >= 2:
		return {"ok": false, "reason": "Funicular incline is already upgraded to Tier 2 (Twin-Cart Heavy Drive)."}
	var ra: Dictionary = builder.find_piece(str(inc["start_pid"]))
	var rb: Dictionary = builder.find_piece(str(inc["end_pid"]))
	if ra.is_empty() or rb.is_empty():
		return {"ok": false, "reason": "Incline terminal missing."}
	var rsite := _local_site_for_action(ra["pos"] as Vector3, rb["pos"] as Vector3, player_pos if player_pos != Vector3.ZERO else (ra["pos"] as Vector3))
	if not _debit_local_res(save, rsite, INCLINE_UPGRADE_COST, 0):
		var loc_s := ("%s Staging Rack" % str(BayEngineering.site_by_id(rsite).get("short", rsite))) if not rsite.is_empty() else "First Light stores"
		return {"ok": false, "reason": "Need 1 Fittings, 1 Gears, 1 Reinforced Cable in %s to upgrade incline to Tier 2." % loc_s}
	inc["tier"] = 2
	inc["wear"] = 0.0
	inc["upgrade_paid_site"] = rsite
	_rebuild_incline_visual(inc, builder)
	return {"ok": true, "msg": "Upgraded Funicular Incline to Tier 2 Twin-Cart Drive (2x carts, +45% speed, -40% wear)!"}

func repair_incline(incline_id: String, save, builder, player_pos := Vector3.ZERO) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save/builder context."}
	BayEngineering.sync_frontier_sites(save)
	var inc := find_incline(incline_id, save)
	if inc.is_empty():
		return {"ok": false, "reason": "Funicular incline not found."}
	if float(inc.get("wear", 0.0)) < 0.05:
		return {"ok": false, "reason": "Incline rails and sheaves are already in good working order."}
	var ra: Dictionary = builder.find_piece(str(inc["start_pid"]))
	var rb: Dictionary = builder.find_piece(str(inc["end_pid"]))
	var pa: Vector3 = ra.get("pos", Vector3.ZERO) if not ra.is_empty() else Vector3.ZERO
	var pb: Vector3 = rb.get("pos", Vector3.ZERO) if not rb.is_empty() else Vector3.ZERO
	var rsite := _local_site_for_action(pa, pb, player_pos if player_pos != Vector3.ZERO else pa)
	if not _debit_local_res(save, rsite, INCLINE_REPAIR_COST, 0):
		return {"ok": false, "reason": "Need 1 Scrap locally to grease sheaves & repair incline rail."}
	inc["wear"] = 0.0
	return {"ok": true, "msg": "Serviced incline rail & hoist sheaves — full speed restored (wear 0%)."}

static func upgrade_link_heavy(link_id: String, save, logistics, player_pos := Vector3.ZERO) -> Dictionary:
	if save == null or logistics == null:
		return {"ok": false, "reason": "No save/logistics context."}
	BayEngineering.sync_frontier_sites(save)
	var target_l: Dictionary = {}
	for l in logistics.links:
		if str(l.get("id", "")) == link_id:
			target_l = l
			break
	if target_l.is_empty():
		return {"ok": false, "reason": "Cableway span not found."}
	if bool(target_l.get("heavy", false)):
		return {"ok": false, "reason": "Cableway span is already Heavy Reinforced."}
	var ep_a: Dictionary = logistics.endpoints.get(str(target_l["from_id"]), {})
	var ep_b: Dictionary = logistics.endpoints.get(str(target_l["to_id"]), {})
	var pa: Vector3 = ep_a.get("pos", Vector3.ZERO)
	var pb: Vector3 = ep_b.get("pos", Vector3.ZERO)
	var rsite := _local_site_for_action(pa, pb, player_pos if player_pos != Vector3.ZERO else pa)
	if not _debit_local_res(save, rsite, HEAVY_LINK_UPGRADE_COST, 0):
		var loc_s := ("%s Staging Rack" % str(BayEngineering.site_by_id(rsite).get("short", rsite))) if not rsite.is_empty() else "First Light stores"
		return {"ok": false, "reason": "Need 1 Reinforced Cable + 1 Fittings in %s to upgrade cableway to Heavy Freight." % loc_s}
	target_l["heavy"] = true
	target_l["heavy_paid_site"] = rsite
	target_l["upgraded_from_spool"] = true
	if not target_l.has("carrying_2"):
		target_l["carrying_2"] = ""
	if not target_l.has("progress_2"):
		target_l["progress_2"] = 0.0
	if not target_l.has("powered_token_2"):
		target_l["powered_token_2"] = false
	logistics.sync_to_save()
	logistics.rebuild_visuals()
	return {"ok": true, "msg": "Upgraded Cableway to Heavy Reinforced Freight (2x trolleys, 1.45x speed)!"}

static func prune_commissioned_link(save, link_id: String) -> void:
	if save == null or link_id.is_empty() or not (save.freight_routes is Dictionary):
		return
	var fr := ensure_save_state(save)
	var cl: Array = fr["commissioned_links"]
	if link_id in cl:
		cl.erase(link_id)

static func incline_has_source_vein(pid: String, save, builder, logistics) -> bool:
	var inc := incline_for_piece(pid, save)
	if inc.is_empty() or builder == null or logistics == null:
		return false
	for ep_pid in [str(inc.get("start_pid", "")), str(inc.get("end_pid", ""))]:
		var rec: Dictionary = builder.find_piece(ep_pid)
		if rec.is_empty():
			continue
		var rpos: Vector3 = rec["pos"]
		for eid in logistics.endpoints:
			var se := str(eid)
			if se.begins_with("remote:") and (logistics.endpoints[se]["pos"] as Vector3).distance_to(rpos) < DIRECT_DEPOSIT_CHUTE_REACH_M:
				return true
	return false

static func mark_link_commissioned(save, link_id: String) -> void:
	if save == null or link_id.is_empty():
		return
	var fr := ensure_save_state(save)
	var cl: Array = fr["commissioned_links"]
	if not (link_id in cl):
		if cl.size() >= 512:
			cl.pop_front()
		cl.append(link_id)

static func pending_incline_items_by_site(save, pid: String, fallback_pos := Vector3.ZERO) -> Dictionary:
	var out: Dictionary = {}
	if save == null or not (save.freight_routes is Dictionary):
		return out
	BayEngineering.sync_frontier_sites(save)
	var fallback_rsite := BayEngineering.site_at_pos(fallback_pos) if fallback_pos != Vector3.ZERO else ""
	for raw in (save.freight_routes as Dictionary).get("inclines", []):
		if not (raw is Dictionary):
			continue
		var inc: Dictionary = raw
		if str(inc.get("start_pid", "")) != pid and str(inc.get("end_pid", "")) != pid:
			continue
		var p_site := str(inc.get("paid_site", fallback_rsite)) if inc.has("paid_site") else fallback_rsite
		var u_site := str(inc.get("upgrade_paid_site", p_site)) if inc.has("upgrade_paid_site") else p_site
		var is_free := bool(inc.get("free_author", false))
		for c in (inc.get("carts", []) as Array):
			if c is Dictionary:
				var m := str((c as Dictionary).get("mat", ""))
				if not m.is_empty():
					if not out.has(fallback_rsite):
						out[fallback_rsite] = {}
					out[fallback_rsite][m] = int((out[fallback_rsite] as Dictionary).get(m, 0)) + 1
		if not is_free:
			if not out.has(p_site):
				out[p_site] = {}
			for bk in INCLINE_BUILD_COST:
				out[p_site][bk] = int((out[p_site] as Dictionary).get(bk, 0)) + int(INCLINE_BUILD_COST[bk])
		if int(inc.get("tier", 1)) >= 2:
			if not out.has(u_site):
				out[u_site] = {}
			for uk in INCLINE_UPGRADE_COST:
				out[u_site][uk] = int((out[u_site] as Dictionary).get(uk, 0)) + int(INCLINE_UPGRADE_COST[uk])
	return out

static func pending_incline_items(save, pid: String) -> Dictionary:
	var by_site := pending_incline_items_by_site(save, pid)
	var out: Dictionary = {}
	for sk in by_site:
		var sd: Dictionary = by_site[sk]
		for mk in sd:
			out[mk] = int(out.get(mk, 0)) + int(sd[mk])
	return out

static func on_piece_removed_save(save, pid: String, pos := Vector3.ZERO, logistics = null, refund := true) -> Array[String]:
	var removed_ids: Array[String] = []
	if save == null or not (save.freight_routes is Dictionary):
		return removed_ids
	BayEngineering.sync_frontier_sites(save)
	var fr := ensure_save_state(save)
	var fallback_rsite := BayEngineering.site_at_pos(pos) if pos != Vector3.ZERO else ""
	var kept: Array = []
	for raw in fr["inclines"]:
		if not (raw is Dictionary):
			continue
		var inc: Dictionary = raw
		if str(inc.get("start_pid", "")) == pid or str(inc.get("end_pid", "")) == pid:
			if refund:
				var p_site := str(inc.get("paid_site", fallback_rsite)) if inc.has("paid_site") else fallback_rsite
				var u_site := str(inc.get("upgrade_paid_site", p_site)) if inc.has("upgrade_paid_site") else p_site
				var is_free := bool(inc.get("free_author", false))
				for c in (inc.get("carts", []) as Array):
					if c is Dictionary:
						var m := str((c as Dictionary).get("mat", ""))
						if not m.is_empty():
							if logistics != null:
								if logistics._credit_item_home_or_rack(m, save, fallback_rsite):
									logistics.delivered_total += 1
									logistics.delivered_counts[m] = int(logistics.delivered_counts.get(m, 0)) + 1
							else:
								_credit_local_res(save, fallback_rsite, m, 1)
				if not is_free:
					for bk in INCLINE_BUILD_COST:
						_credit_local_res(save, p_site, bk, int(INCLINE_BUILD_COST[bk]))
					save.cable_spools = mini(999, int(save.cable_spools) + 1)
				if int(inc.get("tier", 1)) >= 2:
					for uk in INCLINE_UPGRADE_COST:
						_credit_local_res(save, u_site, uk, int(INCLINE_UPGRADE_COST[uk]))
			removed_ids.append(str(inc.get("id", "")))
		else:
			kept.append(inc)
	fr["inclines"] = kept
	return removed_ids

func on_piece_removed(pid: String, save, builder, logistics = null, pos := Vector3.ZERO, refund := true) -> void:
	var rem := on_piece_removed_save(save, pid, pos, logistics, refund)
	for iid in rem:
		_clear_incline_visual(iid)
		_incline_status.erase(iid)
		for tk in _chute_timers.keys():
			if str(tk).begins_with(iid + ":"):
				_chute_timers.erase(tk)
	if builder != null:
		prune_visuals(save)

func clear_all_visuals() -> void:
	for k in _incline_visuals.keys():
		_clear_incline_visual(str(k))
	_incline_visuals.clear()
	_incline_status.clear()
	_chute_timers.clear()

func _clear_incline_visual(iid: String) -> void:
	if _incline_visuals.has(iid):
		var v: Dictionary = _incline_visuals[iid]
		var rt = v.get("root")
		if rt != null and is_instance_valid(rt):
			(rt as Node).queue_free()
		_incline_visuals.erase(iid)

func prune_visuals(save) -> void:
	var live: Dictionary = {}
	if save != null and save.freight_routes is Dictionary:
		for raw in (save.freight_routes as Dictionary).get("inclines", []):
			if raw is Dictionary:
				live[str((raw as Dictionary).get("id", ""))] = true
	for k in _incline_visuals.keys():
		if not live.has(str(k)):
			_clear_incline_visual(str(k))
			_incline_status.erase(str(k))
	for tk in _chute_timers.keys():
		var inc_pref := str(tk).get_slice(":", 0)
		if not live.has(inc_pref):
			_chute_timers.erase(tk)

func nearest_interactable_prompt(world_pos: Vector3, save, builder, reach := 5.6) -> Dictionary:
	if save == null or builder == null:
		return {}
	var best_p := {}
	var best_d := reach
	for p in builder.placed:
		if str(p.get("state", "complete")) != "complete" or str(p.get("kit_id", "")) != "funicular_station":
			continue
		var ppos: Vector3 = p["pos"]
		if absf(ppos.y - world_pos.y) > 3.6:
			continue
		var d := Vector2(ppos.x - world_pos.x, ppos.z - world_pos.z).length()
		if d < best_d:
			best_d = d
			best_p = p
	if best_p.is_empty():
		return {}
	var pid := str(best_p["id"])
	var inc := incline_for_piece(pid, save)
	if inc.is_empty():
		return {}
	var wear := float(inc.get("wear", 0.0))
	if wear >= 0.65:
		return {"pid": pid, "verb": "Repair Funicular Rail (%d%% wear)" % roundi(wear * 100.0), "score": best_d - 0.25}
	var ra: Dictionary = builder.find_piece(str(inc["start_pid"]))
	var rb: Dictionary = builder.find_piece(str(inc["end_pid"]))
	var rsite := _local_site_for_action(ra["pos"] as Vector3, rb["pos"] as Vector3, world_pos) if (not ra.is_empty() and not rb.is_empty()) else ""
	if int(inc.get("tier", 1)) < 2 and _can_debit_local_res(save, rsite, INCLINE_UPGRADE_COST, 0):
		return {"pid": pid, "verb": "Upgrade Funicular to Tier 2 Twin-Cart", "score": best_d - 0.20}
	return {}

func interact_piece(pid: String, save, builder, player_pos := Vector3.ZERO) -> Dictionary:
	if save != null:
		BayEngineering.sync_frontier_sites(save)
	var inc := incline_for_piece(pid, save)
	if inc.is_empty():
		return {"ok": false, "reason": "Link two Funicular Terminals with [R] to lay an inclined rail."}
	if float(inc.get("wear", 0.0)) >= 0.65:
		return repair_incline(str(inc["id"]), save, builder, player_pos)
	if int(inc.get("tier", 1)) < 2:
		return upgrade_incline(str(inc["id"]), save, builder, player_pos)
	var st: Dictionary = _incline_status.get(str(inc["id"]), {})
	return {"ok": true, "msg": "Funicular Tier %d · %s · %d deliveries · Wear %d%%." % [int(inc.get("tier", 1)), str(st.get("status", "READY")), int(inc.get("deliveries", 0)), roundi(float(inc.get("wear", 0.0)) * 100.0)]}

func _nearest_remote_deposit(pos: Vector3, logistics) -> String:
	if logistics == null:
		return ""
	var best_eid := ""
	var best_d := DIRECT_DEPOSIT_CHUTE_REACH_M
	for eid in logistics.endpoints:
		var se := str(eid)
		if not se.begins_with("remote:"):
			continue
		var d: float = (logistics.endpoints[se]["pos"] as Vector3).distance_to(pos)
		if d < best_d:
			best_d = d
			best_eid = se
	return best_eid

func _has_outgoing_link(eid: String, logistics) -> bool:
	if logistics == null:
		return false
	for l in logistics.links:
		if not bool(l.get("active", false)):
			continue
		var up_id := str(l["from_id"]) if bool(l.get("flow_forward", true)) else str(l["to_id"])
		if up_id == eid:
			return true
	return false

func _has_incoming_link(eid: String, logistics) -> bool:
	if logistics == null:
		return false
	for l in logistics.links:
		if not bool(l.get("active", false)):
			continue
		var dn_id := str(l["to_id"]) if bool(l.get("flow_forward", true)) else str(l["from_id"])
		if dn_id == eid:
			return true
	return false

func _has_nearby_gantry_with_sink(eid: String, pos: Vector3, logistics) -> bool:
	if logistics == null:
		return false
	for cid in logistics.crane_states:
		if not logistics.endpoints.has(cid):
			continue
		var cep: Dictionary = logistics.endpoints[cid]
		if str(cep.get("kit_id", "")) != "heavy_gantry_crane":
			continue
		var cp: Vector3 = cep["pos"]
		if absf(cp.y - pos.y) <= 6.5 and Vector2(cp.x - pos.x, cp.z - pos.z).length() <= 22.0:
			for tid in logistics.endpoints:
				if tid == str(cid) or tid == eid:
					continue
				var tr := str(logistics.endpoints[tid].get("role", ""))
				if tr == "site" or tr == "depot":
					var tp: Vector3 = logistics.endpoints[tid]["pos"]
					if absf(tp.y - cp.y) <= 6.5 and Vector2(tp.x - cp.x, tp.z - cp.z).length() <= 22.0:
						return true
	return false

func _has_nearby_home_depot(pos: Vector3, builder) -> bool:
	if builder == null or not BayEngineering.site_at_pos(pos).is_empty():
		return false
	for p in builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var kid := str(p["kit_id"])
		if kid in ["warehouse_depot", "workbench_shed", "market_hall", "fuel_pump_dock", "covered_pier"]:
			if (p["pos"] as Vector3).distance_to(pos) <= QUAY_DEPOT_UNLOAD_REACH_M:
				return true
	return false

func _query_incline_power(inc: Dictionary, power_net) -> Dictionary:
	var sp := str(inc.get("start_pid", ""))
	var ep := str(inc.get("end_pid", ""))
	if power_net == null:
		return {"connected": false, "powered": false, "overloaded": false, "jammed": false, "manual_override": false, "speed_mult": 1.0, "torque": 0.0, "status": "UNCONNECTED", "drive_pid": sp}
	var qa: Dictionary = power_net.query_machine_power(sp)
	var qb: Dictionary = power_net.query_machine_power(ep)
	var pick := qa
	var dpid := sp
	# Prefer connected & powered terminal (or hand-crank override if the other isn't powered)
	if bool(qb.get("powered", false)) and not bool(qa.get("powered", false)):
		pick = qb
		dpid = ep
	elif bool(qb.get("connected", false)) and not bool(qa.get("connected", false)):
		pick = qb
		dpid = ep
	elif bool(qb.get("manual_override", false)) and not bool(qa.get("powered", false)) and not bool(qa.get("manual_override", false)):
		pick = qb
		dpid = ep
	var res := pick.duplicate()
	res["drive_pid"] = dpid
	return res

func _operator_near(pa: Vector3, pb: Vector3, visitors) -> bool:
	if visitors == null or not visitors.has_method("active_rigging_operators"):
		return false
	for op in visitors.active_rigging_operators():
		if op is Vector3:
			if (op as Vector3).distance_to(pa) <= 10.0 or (op as Vector3).distance_to(pb) <= 10.0:
				return true
	return false

func step(dt: float, save, builder, power_net, logistics, visitors = null) -> void:
	if save == null or builder == null:
		return
	BayEngineering.sync_frontier_sites(save)
	var fr := ensure_save_state(save)
	var inclines: Array = fr["inclines"]
	var valid_inclines: Array = []
	for raw in inclines:
		if not (raw is Dictionary):
			continue
		var inc: Dictionary = raw
		var sp := str(inc.get("start_pid", ""))
		var ep := str(inc.get("end_pid", ""))
		var ra: Dictionary = builder.find_piece(sp)
		var rb: Dictionary = builder.find_piece(ep)
		if ra.is_empty() or rb.is_empty() or str(ra.get("kit_id", "")) != "funicular_station" or str(rb.get("kit_id", "")) != "funicular_station":
			_clear_incline_visual(str(inc.get("id", "")))
			continue
		valid_inclines.append(inc)
	if valid_inclines.size() != inclines.size():
		fr["inclines"] = valid_inclines
	ensure_visuals(save, builder)

	for inc_raw in valid_inclines:
		var inc: Dictionary = inc_raw
		var iid := str(inc["id"])
		var sp := str(inc["start_pid"])
		var ep := str(inc["end_pid"])
		var ra: Dictionary = builder.find_piece(sp)
		var rb: Dictionary = builder.find_piece(ep)
		var pa: Vector3 = ra["pos"]
		var pb: Vector3 = rb["pos"]
		var length := maxf(1.0, pa.distance_to(pb))
		var hdist := Vector2(pb.x - pa.x, pb.z - pa.z).length()
		var grade := absf(pb.y - pa.y) / maxf(1.0, hdist)
		inc["length"] = snappedf(length, 0.1)
		inc["grade"] = snappedf(grade, 0.001)

		var tier := clampi(int(inc.get("tier", 1)), 1, 2)
		var cart_cap := 2 if tier >= 2 else 1
		var track_segs := count_track_segments(pa, pb, builder)
		var has_cw := has_upper_counterweight(sp, ep, builder)
		var wear := clampf(float(inc.get("wear", 0.0)), 0.0, 1.0)
		var pw := _query_incline_power(inc, power_net)
		inc["power_pid"] = str(pw.get("drive_pid", sp))
		var op_bonus := _operator_near(pa, pb, visitors)

		# 1. Direct gravity-chute intake from adjacent remote deposit vein (zero duplicate extraction!)
		if logistics != null:
			var eid_a := "piece:" + sp
			var eid_b := "piece:" + ep
			for pair in [[eid_a, pa], [eid_b, pb]]:
				var peid := str(pair[0])
				var ppos := pair[1] as Vector3
				var rem_eid := _nearest_remote_deposit(ppos, logistics)
				if rem_eid.is_empty():
					continue
				if not logistics.node_buffers.has(peid):
					var init_b: Array[String] = []
					logistics.node_buffers[peid] = init_b
				var pbuf: Array = logistics.node_buffers[peid]
				if pbuf.size() < logistics.NODE_BUFFER_CAP and logistics.source_remaining_units(rem_eid, save) > 0:
					var t_key := iid + ":" + peid
					var ct := float(_chute_timers.get(t_key, 2.5)) + dt
					if ct >= 3.2:
						ct = 0.0
						var u_mat: String = logistics.consume_one_source_unit(rem_eid, save)
						if not u_mat.is_empty():
							pbuf.append(u_mat)
							logistics.produced_total += 1
							deposit_drawn_dirty = true
					_chute_timers[t_key] = ct

		# 2. Power, steep-grade counterweight, & wear speed gates (safe-stop preserves ALL carts!)
		var can_move := false
		var speed_mult := 1.0
		var status_txt := "READY"
		var is_ov := bool(pw.get("manual_override", false))
		var is_jam := bool(pw.get("jammed", false))
		var is_conn := bool(pw.get("connected", false))
		var is_pw := bool(pw.get("powered", false))
		var is_ovr := bool(pw.get("overloaded", false))
		var eff_tq := float(pw.get("torque", 0.0))

		if wear >= 1.0:
			status_txt = "NEEDS REPAIR"
			can_move = false
		elif is_jam:
			status_txt = "JAMMED · BRAKE HELD"
			can_move = false
		elif is_ov:
			status_txt = "HAND CRANK (0.40x)"
			can_move = true
			speed_mult = 0.40
		elif not is_conn:
			status_txt = "NO POWER"
			can_move = false
		elif not is_pw and not is_ovr:
			status_txt = str(pw.get("status", "NO POWER"))
			can_move = false
		elif grade >= STEEP_GRADE_THRESHOLD and not has_cw and eff_tq < 45.0:
			status_txt = "STEEP GRADE · ADD COUNTERWEIGHT"
			can_move = false
		else:
			can_move = true
			speed_mult = float(pw.get("speed_mult", 1.0))
			if tier >= 2:
				speed_mult *= TIER2_SPEED_MULT
			if track_segs > 0:
				speed_mult *= (1.0 + float(mini(track_segs, 4)) * 0.08)
			if op_bonus:
				speed_mult *= 1.25
			if "cliff_cargo_lift" in save.unlocked_blueprints:
				speed_mult *= 1.25
			if wear >= 0.70:
				speed_mult *= 0.65
				status_txt = "WORN (65%)"
			else:
				status_txt = "T2 TWIN-CART" if tier >= 2 else ("COUNTERWEIGHT" if has_cw else "HAULING")

		# 3. Load waiting crates from either terminal buffer onto free carts (up to cart_cap, staggered >= 0.42!)
		var carts: Array = inc.get("carts", []) as Array
		if can_move and logistics != null and carts.size() < cart_cap:
			var spacing_ok := true
			for ex_c in carts:
				if ex_c is Dictionary and float((ex_c as Dictionary).get("progress", 1.0)) < 0.42:
					spacing_ok = false
					break
			if spacing_ok:
				var eid_a2 := "piece:" + sp
				var eid_b2 := "piece:" + ep
				var ba: Array = logistics.node_buffers.get(eid_a2, []) as Array
				var bb: Array = logistics.node_buffers.get(eid_b2, []) as Array
				# Prefer downhill direction from higher elevation / remote site when both have items
				var try_dirs: Array = [1, -1] if pa.y >= pb.y else [-1, 1]
				for d_dir in try_dirs:
					var src_eid := eid_a2 if d_dir == 1 else eid_b2
					var dst_eid := eid_b2 if d_dir == 1 else eid_a2
					var src_buf: Array = logistics.node_buffers.get(src_eid, []) as Array
					if src_buf.is_empty():
						continue
					var dst_p := pb if d_dir == 1 else pa
					var src_p := pa if d_dir == 1 else pb
					var src_vein := not _nearest_remote_deposit(src_p, logistics).is_empty()
					var dst_vein := not _nearest_remote_deposit(dst_p, logistics).is_empty()
					var src_has_in := _has_incoming_link(src_eid, logistics)
					var src_has_out := _has_outgoing_link(src_eid, logistics)
					var dst_has_out := _has_outgoing_link(dst_eid, logistics)
					var dst_has_home := _has_nearby_home_depot(dst_p, builder)
					var dst_has_gantry := _has_nearby_gantry_with_sink(dst_eid, dst_p, logistics)
					var dst_rsite := BayEngineering.site_at_pos(dst_p)
					var dst_has_rack := (not dst_rsite.is_empty()) and dst_p.distance_to(BayEngineering.rack_world_pos(dst_rsite)) <= REMOTE_RACK_UNLOAD_REACH_M
					# Never bounce delivered crates uphill back into a gravity-chute vein unless src has an incoming supply cableway!
					if dst_vein and not src_has_in:
						continue
					# Never ping-pong crates back out of a terminal that already sits at a home depot, outgoing cableway, or Gantry Crane sink!
					if (src_has_out or _has_nearby_home_depot(src_p, builder) or _has_nearby_gantry_with_sink(src_eid, src_p, logistics)) and not src_vein and not src_has_in:
						continue
					# Without a downstream sink (or remote construction rack on a non-vein site), only haul from a vein or incoming cableway into an open buffer!
					var dst_real_sink := dst_has_out or dst_has_home or dst_has_gantry or (dst_has_rack and not dst_vein)
					if not dst_real_sink:
						if not src_vein and not src_has_in:
							continue
						if (logistics.node_buffers.get(dst_eid, []) as Array).size() >= logistics.NODE_BUFFER_CAP:
							continue
					var load_mat := str(src_buf.pop_front())
					carts.append({
						"mat": load_mat,
						"progress": 0.0,
						"dir": d_dir,
						"mass": cargo_mass(load_mat),
					})
					break

		# 4. Advance moving carts & unload cleanly at destination terminal (with real backpressure!)
		var any_moving := false
		var keep_carts: Array = []
		for raw_c in carts:
			if not (raw_c is Dictionary):
				continue
			var c: Dictionary = raw_c
			var prog := float(c.get("progress", 0.0))
			var cdir := int(c.get("dir", 1))
			var cmass := maxf(0.8, float(c.get("mass", 1.0)))
			if can_move and prog < 1.0:
				var grade_drag := 1.0 / (1.0 + grade * (0.45 if has_cw else 0.95) * (cmass - 0.5))
				var mps := BASE_CART_SPEED_MPS * speed_mult * grade_drag
				prog = minf(1.0, prog + (mps / length) * dt)
				c["progress"] = prog
				any_moving = true
			if prog >= 1.0:
				var dst_pid := ep if cdir == 1 else sp
				var dst_eid := "piece:" + dst_pid
				var dst_pos := pb if cdir == 1 else pa
				var mat := str(c.get("mat", ""))
				var delivered_ok := _discharge_cart(mat, dst_eid, dst_pos, save, builder, logistics)
				if delivered_ok:
					inc["deliveries"] = int(inc.get("deliveries", 0)) + 1
					total_incline_deliveries += 1
					var dst_fsite := BayEngineering.site_at_pos(dst_pos)
					if BayEngineering.is_frontier_site_id(dst_fsite):
						FrontierContent.record_frontier_freight(save, BayEngineering.chunk_id_from_site(dst_fsite), 1)
					else:
						BayArchipelagoGrowth.record_freight(save, BayArchipelagoGrowth.district_for_pos(dst_pos), 1)
					if not bool(inc.get("commissioned", false)):
						inc["commissioned"] = true
						BayEngineering.mark_commissioned(save, sp)
						BayEngineering.mark_commissioned(save, ep)
					var wear_mul := (0.60 if tier >= 2 else 1.0) * maxf(0.45, 1.0 - float(mini(track_segs, 4)) * 0.14)
					inc["wear"] = clampf(float(inc.get("wear", 0.0)) + WEAR_PER_DELIVERY * wear_mul, 0.0, 1.0)
				else:
					status_txt = "BUFFER FULL · HOLDING"
					keep_carts.append(c)
			else:
				keep_carts.append(c)
		inc["carts"] = keep_carts

		_incline_status[iid] = {
			"status": status_txt,
			"grade": grade,
			"speed": speed_mult if can_move else 0.0,
			"powered": can_move,
			"moving": any_moving,
			"has_cw": has_cw,
			"track_segs": track_segs,
			"op_bonus": op_bonus,
			"tier": tier,
			"commissioned": bool(inc.get("commissioned", false)),
			"deliveries": int(inc.get("deliveries", 0)),
			"wear": float(inc.get("wear", 0.0)),
		}

		# 5. Animate station Rotor_Drum / Rotor_Sheave, nearby rail_track_segment Rotor_Roller & live 3D carts!
		var spin_rate := (3.6 * speed_mult) if any_moving else (1.1 * speed_mult if (can_move and is_pw) else 0.0)
		if spin_rate > 0.01:
			for st_pid in [sp, ep]:
				var nd = builder.find_piece(st_pid).get("node")
				if nd != null and is_instance_valid(nd):
					var fr_refs := _get_freight_rotors(str(st_pid), nd as Node3D)
					var drum_v: Variant = fr_refs.get("drum", null)
					if drum_v != null and is_instance_valid(drum_v):
						(drum_v as Node3D).rotation.x += spin_rate * dt
					var shv_v: Variant = fr_refs.get("sheave", null)
					if shv_v != null and is_instance_valid(shv_v):
						(shv_v as Node3D).rotation.x += spin_rate * 1.45 * dt
			if track_segs > 0:
				var seg_v := pb - pa
				var lsq := maxf(1.0, seg_v.length_squared())
				for rec in builder.placed:
					if str(rec.get("state", "complete")) != "complete" or str(rec.get("kit_id", "")) != "rail_track_segment":
						continue
					var rp: Vector3 = rec["pos"]
					var t_p := clampf((rp - pa).dot(seg_v) / lsq, 0.0, 1.0)
					if rp.distance_to(pa + seg_v * t_p) <= TRACK_CORRIDOR_RADIUS_M:
						var rnd = rec.get("node")
						if rnd != null and is_instance_valid(rnd):
							var rl_refs := _get_freight_rotors(str(rec["id"]), rnd as Node3D)
							var rol_v: Variant = rl_refs.get("roller", null)
							if rol_v != null and is_instance_valid(rol_v):
								(rol_v as Node3D).rotation.x += spin_rate * 2.2 * dt
		_sync_incline_visual(inc, pa, pb, dt, spin_rate, ra, rb)

	# Spin heavy_gantry_crane Rotor_Winch whenever actively slewing!
	if logistics != null:
		for rec in builder.placed:
			if str(rec.get("state", "complete")) != "complete" or str(rec.get("kit_id", "")) != "heavy_gantry_crane":
				continue
			var ceid := "piece:" + str(rec["id"])
			var cs: Dictionary = logistics.crane_states.get(ceid, {}) as Dictionary
			var st_g := str(cs.get("status", ""))
			if not str(cs.get("suspended_load", "")).is_empty() and (st_g.contains("SWING") or st_g.begins_with("HAND CRANK")):
				var gnd = rec.get("node")
				if gnd != null and is_instance_valid(gnd):
					var gw_refs := _get_freight_rotors(str(rec["id"]), gnd as Node3D)
					var gw_v: Variant = gw_refs.get("winch", null)
					if gw_v != null and is_instance_valid(gw_v):
						(gw_v as Node3D).rotation.x += 4.2 * dt

	if _rotor_cache.size() > builder.placed.size() + 8:
		for rpid in _rotor_cache.keys():
			if builder.find_piece(str(rpid)).is_empty():
				_rotor_cache.erase(rpid)

func _get_freight_rotors(pid: String, nd: Node3D) -> Dictionary:
	var iid: int = nd.get_instance_id()
	var cur: Dictionary = _rotor_cache.get(pid, {})
	if int(cur.get("iid", 0)) == iid:
		return cur
	cur = {
		"iid": iid,
		"drum": nd.find_child("Rotor_Drum", true, false),
		"sheave": nd.find_child("Rotor_Sheave", true, false),
		"roller": nd.find_child("Rotor_Roller", true, false),
		"winch": nd.find_child("Rotor_Winch", true, false),
	}
	_rotor_cache[pid] = cur
	return cur

func _discharge_cart(mat: String, dst_eid: String, dst_pos: Vector3, save, builder, logistics) -> bool:
	if mat.is_empty():
		return true
	# 1. If destination station has an outgoing cableway link, push into its logistics node_buffer!
	if logistics != null and _has_outgoing_link(dst_eid, logistics):
		if not logistics.node_buffers.has(dst_eid):
			var init_d: Array[String] = []
			logistics.node_buffers[dst_eid] = init_d
		var dbuf: Array = logistics.node_buffers[dst_eid]
		if dbuf.size() >= logistics.NODE_BUFFER_CAP:
			return false
		dbuf.append(mat)
		return true
	# 2. If destination is at a First Light quay/depot (not remote), deliver straight into First Light stores!
	if _has_nearby_home_depot(dst_pos, builder):
		if logistics != null:
			if not logistics._credit_item_home_or_rack(mat, save, ""):
				return false
			logistics.delivered_total += 1
			logistics.delivered_counts[mat] = int(logistics.delivered_counts.get(mat, 0)) + 1
			logistics.last_delivery_text = "Funicular delivered +1 %s" % mat.replace("_", " ").capitalize()
			logistics.last_delivery_clock = float(save.clock)
			logistics.sync_stockpiles(save)
			return true
		return _credit_local_res(save, "", mat, 1)
	# 3. If destination is on a remote site near its Staging Rack, deposit cleanly into local Staging Rack!
	var rsite := BayEngineering.site_at_pos(dst_pos)
	if not rsite.is_empty():
		var rk_pos := BayEngineering.rack_world_pos(rsite)
		if dst_pos.distance_to(rk_pos) <= REMOTE_RACK_UNLOAD_REACH_M:
			if _credit_local_res(save, rsite, mat, 1):
				if logistics != null:
					logistics.delivered_total += 1
					logistics.delivered_counts[mat] = int(logistics.delivered_counts.get(mat, 0)) + 1
				return true
			return false
	# 4. Otherwise buffer in destination terminal node_buffer (for Heavy Gantry Crane or player pickup!)
	if logistics != null:
		if not logistics.node_buffers.has(dst_eid):
			var init_d2: Array[String] = []
			logistics.node_buffers[dst_eid] = init_d2
		var dbuf2: Array = logistics.node_buffers[dst_eid]
		if dbuf2.size() >= logistics.NODE_BUFFER_CAP:
			return false
		dbuf2.append(mat)
		return true
	return false

func _rebuild_incline_visual(inc: Dictionary, builder) -> void:
	var iid := str(inc.get("id", ""))
	_clear_incline_visual(iid)
	if builder == null or iid.is_empty():
		return
	var ra: Dictionary = builder.find_piece(str(inc["start_pid"]))
	var rb: Dictionary = builder.find_piece(str(inc["end_pid"]))
	if ra.is_empty() or rb.is_empty():
		return
	var pa: Vector3 = ra["pos"] + Vector3(0.0, 0.42, 0.0)
	var pb: Vector3 = rb["pos"] + Vector3(0.0, 0.42, 0.0)
	var span := pb - pa
	var length := span.length()
	if length < 1.0:
		return
	var dir := span / length
	var right := dir.cross(Vector3.UP)
	if right.length() < 0.05:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(dir).normalized()
	var basis_track := Basis(right, up, -dir)

	var root := Node3D.new()
	root.name = "FunicularIncline_" + iid
	add_child(root)

	var tier := clampi(int(inc.get("tier", 1)), 1, 2)
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color("#3a424c") if tier >= 2 else Color("#4b5158")
	rail_mat.metallic = 0.65
	rail_mat.roughness = 0.42
	var sleeper_mat := StandardMaterial3D.new()
	sleeper_mat.albedo_color = Palette.TIMBER.darkened(0.32)
	sleeper_mat.roughness = 0.88
	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color("#282e35") if tier >= 2 else Color("#8f7148")
	cable_mat.metallic = 0.55 if tier >= 2 else 0.1
	cable_mat.roughness = 0.48 if tier >= 2 else 0.85

	# Twin steel running rails spanning full incline length!
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(0.11, 0.14, length)
	var mid := (pa + pb) * 0.5
	for side in [-0.55, 0.55]:
		var rm := MeshInstance3D.new()
		rm.mesh = rmesh
		rm.material_override = rail_mat
		rm.global_transform = Transform3D(basis_track, mid + right * side)
		root.add_child(rm)

	# Cross-sleepers spaced every 2.8 m along the track (batched into 1 MultiMeshInstance3D!)
	var smesh := BoxMesh.new()
	smesh.size = Vector3(1.65, 0.12, 0.24)
	var n_sleepers := clampi(int(length / 2.8), 3, 64)
	var sleeper_mm := MultiMesh.new()
	sleeper_mm.transform_format = MultiMesh.TRANSFORM_3D
	sleeper_mm.mesh = smesh
	sleeper_mm.instance_count = n_sleepers
	for si in n_sleepers:
		var t := (float(si) + 0.5) / float(n_sleepers)
		var sp_p := pa.lerp(pb, t) - up * 0.08
		sleeper_mm.set_instance_transform(si, Transform3D(basis_track, sp_p))
	var sleeper_mmi := MultiMeshInstance3D.new()
	sleeper_mmi.name = "SleepersMM"
	sleeper_mmi.multimesh = sleeper_mm
	sleeper_mmi.material_override = sleeper_mat
	root.add_child(sleeper_mmi)

	# Central taut haul cable
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.055 if tier >= 2 else 0.036
	cmesh.bottom_radius = cmesh.top_radius
	cmesh.height = length
	cmesh.radial_segments = 6
	var cab := MeshInstance3D.new()
	cab.mesh = cmesh
	cab.material_override = cable_mat
	var cab_basis := Basis(right, dir, up)
	cab.global_transform = Transform3D(cab_basis, mid + up * 0.24)
	root.add_child(cab)

	# Pool 2 animated funicular_ore_cart.glb instances (1 visible for T1, 2 for T2!)
	var cart_nodes: Array = []
	var cr_mesh := BoxMesh.new()
	cr_mesh.size = Vector3(0.86, 0.62, 1.12)
	for ci in 2:
		var croot := Node3D.new()
		croot.name = "OreCart_%d" % ci
		var glb: Node3D = KitVisuals.build_hero_prop("funicular_ore_cart")
		if glb != null:
			croot.add_child(glb)
		var cr := MeshInstance3D.new()
		cr.name = "CartCargo"
		cr.mesh = cr_mesh
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color("#b68652")
		cmat.roughness = 0.74
		cr.material_override = cmat
		cr.position = Vector3(0.0, 0.94, 0.0)
		cr.visible = false
		croot.add_child(cr)
		croot.visible = false
		root.add_child(croot)
		cart_nodes.append({
			"node": croot,
			"crate": cr,
			"wheels_f": croot.find_child("Rotor_WheelsF", true, false),
			"wheels_r": croot.find_child("Rotor_WheelsR", true, false),
		})

	# Midpoint status beacon & label over the upper terminal
	var hi_p := pa if pa.y >= pb.y else pb
	var lbl := WorldSign.new()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 18
	lbl.pixel_size = 0.0062
	lbl.modulate = Color("#6df2c2")
	lbl.outline_modulate = Color("#181410")
	lbl.outline_size = 6
	lbl.position = hi_p + Vector3(0.0, 4.65, 0.0)
	root.add_child(lbl)

	if _npr != null:
		_npr.convert_subtree(root)
	# Duplicate per-cart crate ShaderMaterial AFTER _npr.convert_subtree so Forward+ _toon_cache never bleeds across carts!
	for ce in cart_nodes:
		var cmi := ce["crate"] as MeshInstance3D
		if cmi != null and cmi.material_override != null:
			cmi.material_override = cmi.material_override.duplicate()

	_incline_visuals[iid] = {
		"root": root,
		"carts": cart_nodes,
		"label": lbl,
		"tier": tier,
		"basis": basis_track,
		"start_pid": str(inc.get("start_pid", "")),
		"end_pid": str(inc.get("end_pid", "")),
	}

func _sync_incline_visual(inc: Dictionary, pa: Vector3, pb: Vector3, dt: float, spin_rate: float, ra := {}, rb := {}) -> void:
	var iid := str(inc.get("id", ""))
	if not _incline_visuals.has(iid) or int((_incline_visuals[iid] as Dictionary).get("tier", 0)) != int(inc.get("tier", 1)):
		return
	var vis: Dictionary = _incline_visuals[iid]
	var rt = vis.get("root")
	if rt == null or not is_instance_valid(rt):
		return
	vis["start_pid"] = str(inc.get("start_pid", ""))
	vis["end_pid"] = str(inc.get("end_pid", ""))
	if not ra.is_empty() and not rb.is_empty():
		var na: Node3D = ra.get("node") as Node3D
		var nb: Node3D = rb.get("node") as Node3D
		if na != null and is_instance_valid(na) and nb != null and is_instance_valid(nb):
			(rt as Node3D).visible = na.visible and nb.visible
	var p0 := pa + Vector3(0.0, 0.44, 0.0)
	var p1 := pb + Vector3(0.0, 0.44, 0.0)
	var span := p1 - p0
	var length := maxf(1.0, span.length())
	var dir := span / length
	var right := dir.cross(Vector3.UP)
	if right.length() < 0.05:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var up := right.cross(dir).normalized()
	var b_fwd := Basis(right, up, -dir)
	var b_rev := Basis(-right, up, dir)

	var carts_data: Array = inc.get("carts", []) as Array
	var cart_nodes: Array = vis["carts"] as Array
	var tier := clampi(int(inc.get("tier", 1)), 1, 2)
	for ci in cart_nodes.size():
		var ce: Dictionary = cart_nodes[ci]
		var cnode := ce["node"] as Node3D
		var cr := ce["crate"] as MeshInstance3D
		if ci < carts_data.size():
			var cd: Dictionary = carts_data[ci]
			var prog := clampf(float(cd.get("progress", 0.0)), 0.0, 1.0)
			var cdir := int(cd.get("dir", 1))
			var wpos := p0.lerp(p1, prog) if cdir == 1 else p1.lerp(p0, prog)
			cnode.visible = true
			cnode.global_transform = Transform3D(b_fwd if cdir == 1 else b_rev, wpos)
			var mat := str(cd.get("mat", ""))
			cr.visible = not mat.is_empty()
			if cr.visible:
				_apply_tint(cr, _item_color(mat), false)
			if spin_rate > 0.01:
				var wf = ce.get("wheels_f")
				var wr = ce.get("wheels_r")
				if wf is Node3D:
					(wf as Node3D).rotation.x += spin_rate * 2.4 * dt
				if wr is Node3D:
					(wr as Node3D).rotation.x += spin_rate * 2.4 * dt
		elif ci < tier:
			# Park idle cart visibly at lower/upper apron so the player sees the rolling stock on the rails!
			var idle_t := 0.14 if ci == 0 else 0.86
			cnode.visible = true
			cnode.global_transform = Transform3D(b_fwd, p0.lerp(p1, idle_t))
			cr.visible = false
		else:
			cnode.visible = false

	var lbl := vis.get("label") as Label3D
	if lbl != null and is_instance_valid(lbl):
		var st: Dictionary = _incline_status.get(iid, {}) as Dictionary
		var st_s := str(st.get("status", "READY"))
		var comm_s := "COMMISSIONED" if bool(inc.get("commissioned", false)) else "UNCOMMISSIONED"
		var gr_pct := roundi(float(inc.get("grade", 0.0)) * 100.0)
		var wear_p := roundi(float(inc.get("wear", 0.0)) * 100.0)
		var cw_s := " · CW" if bool(st.get("has_cw", false)) else ""
		lbl.text = "FUNICULAR T%d · %s · %s\n%d%% Grade%s · Deliv %d · Wear %d%%" % [
			tier, comm_s, st_s, gr_pct, cw_s, int(inc.get("deliveries", 0)), wear_p
		]
		var col := Color("#6df2c2") if bool(st.get("powered", false)) and not st_s.begins_with("WORN") and not st_s.begins_with("BUFFER") else (Palette.AMBER_GLOW if st_s.begins_with("WORN") or st_s.begins_with("BUFFER") or st_s.begins_with("HAND") else Color("#ff725e"))
		(lbl as WorldSign).set_sign_color(col)

## FM-2: Hides/shows Frontier Funicular tracks, rolling stock & labels cleanly with evicted Frontier chunks!
func sync_visual_visibility(builder) -> Dictionary:
	var vis_by_pid: Dictionary = {}
	if builder != null:
		for p in builder.placed:
			var nd: Node3D = p.get("node") as Node3D
			vis_by_pid[str(p["id"])] = (nd != null and is_instance_valid(nd) and nd.visible)
	var total_i := 0
	var vis_i := 0
	for iid in _incline_visuals:
		var vis: Dictionary = _incline_visuals[iid] as Dictionary
		var rt: Node3D = vis.get("root") as Node3D
		if rt != null and is_instance_valid(rt):
			var sp_v := str(vis.get("start_pid", ""))
			var ep_v := str(vis.get("end_pid", ""))
			var want_v := bool(vis_by_pid.get(sp_v, true)) and bool(vis_by_pid.get(ep_v, true))
			rt.visible = want_v
			total_i += 1
			if want_v:
				vis_i += 1
	return {"total_inclines": total_i, "visible_inclines": vis_i}

func ensure_visuals(save, builder) -> void:
	if save == null or builder == null:
		return
	var fr := ensure_save_state(save)
	for raw in fr["inclines"]:
		if raw is Dictionary:
			var inc: Dictionary = raw
			var iid := str(inc.get("id", ""))
			if not _incline_visuals.has(iid) or int((_incline_visuals[iid] as Dictionary).get("tier", 0)) != int(inc.get("tier", 1)):
				_rebuild_incline_visual(inc, builder)
	prune_visuals(save)

func hud_summary(save) -> Dictionary:
	if save == null or not (save.freight_routes is Dictionary):
		return {"inclines": 0, "commissioned": 0, "tier2": 0, "deliveries": 0, "halted": 0, "halted_reason": ""}
	var inclines: Array = (save.freight_routes as Dictionary).get("inclines", []) as Array
	var comm := 0
	var t2 := 0
	var deliv := 0
	var halted := 0
	var h_reason := ""
	for raw in inclines:
		if not (raw is Dictionary):
			continue
		var inc: Dictionary = raw
		if bool(inc.get("commissioned", false)):
			comm += 1
		if int(inc.get("tier", 1)) >= 2:
			t2 += 1
		deliv += int(inc.get("deliveries", 0))
		var st: Dictionary = _incline_status.get(str(inc.get("id", "")), {}) as Dictionary
		if not st.is_empty() and not bool(st.get("powered", true)):
			halted += 1
			if h_reason.is_empty():
				h_reason = str(st.get("status", "HALTED"))
	return {
		"inclines": inclines.size(),
		"commissioned": comm,
		"tier2": t2,
		"deliveries": deliv,
		"halted": halted,
		"halted_reason": h_reason,
	}
