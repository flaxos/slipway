extends RefCounted
## Lanternmouth Bay · Discovery, Exploration, Early Survey Jobs & Coastal Salvage Controller (LB-2..LB-5).
## Single source of truth for `bay.lanternmouth_state` schema, validation, persistent fog-of-discovery,
## early pre-claim survey/beacon/beach jobs, finite coastal salvage caches, and streamed visual markers.

const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const Palette = preload("res://game/palette.gd")

const ZONE_IDS := ["inner_bay", "north_cliffs", "west_quarry", "south_beaches"]
const BEACH_IDS := ["galewatch_strand", "saltcreek_strand", "cedarstrand_cove"]
const SALVAGE_IDS := ["narrows_buoy", "galewatch_wreck", "saltcreek_crate", "cedarstrand_timber"]
const EARLY_JOB_IDS := ["survey_headlands", "relight_watchfire", "chart_three_beaches"]
const CHARTER_PATHS := ["undecided", "quarry_foundry", "timber_fishery"]

const SURVEY_HEADLANDS_PAY := 18
const RELIGHT_WATCHFIRE_PAY := 28
const CHART_BEACHES_PAY := 34
const BEACON_COST_SCRAP := 1
const BEACON_COST_FUEL := 1

const SALVAGE_NODES := [
	{
		"id": "narrows_buoy",
		"label": "Narrows Channel Buoy Cache",
		"local": Vector3(274.0, 0.25, -47.0),
		"water": true,
		"yield": {"driftwood": 2, "fuel_drums": 1},
		"hint": "+2 Driftwood, +1 Fuel Drum",
	},
	{
		"id": "galewatch_wreck",
		"label": "Galewatch Washed-Up Boiler Crate",
		"local": Vector3(-105.0, 0.0, -392.4),
		"water": false,
		"yield": {"scrap": 2, "brass": 2},
		"hint": "+2 Scrap, +2 Brass",
	},
	{
		"id": "saltcreek_crate",
		"label": "Saltcreek Sea-Cave Survey Crates",
		"local": Vector3(-394.2, 0.0, -191.0),
		"water": false,
		"yield": {"driftwood": 2, "scrap": 2},
		"hint": "+2 Driftwood, +2 Scrap",
	},
	{
		"id": "cedarstrand_timber",
		"label": "Cedarstrand Drift-Timber & Rope Bundle",
		"local": Vector3(-93.0, 0.0, 387.0),
		"water": false,
		"yield": {"driftwood": 3, "rope": 1},
		"hint": "+3 Driftwood, +1 Rope",
	},
]

const BEACH_SURVEY_POINTS := [
	{"id": "galewatch_strand", "name": "Galewatch Strand", "local": LanternmouthTerrain.NORTH_BEACH_LOCAL},
	{"id": "saltcreek_strand", "name": "Saltcreek Strand", "local": LanternmouthTerrain.WEST_BEACH_LOCAL},
	{"id": "cedarstrand_cove", "name": "Cedarstrand Cove", "local": LanternmouthTerrain.SOUTH_BEACH_LOCAL},
]

var _visual_lm_id := 0
var _salvage_visuals: Dictionary = {}   ## salvage_id -> Node3D
var _pennant_mats: Dictionary = {}      ## beach_id -> StandardMaterial3D
var _buoy_light_mat: StandardMaterial3D = null
var _away_from_lm := false

# ------------------------------------------------------------------------------------------------
# Canonical Additive Save Schema & Strict Validator (used by BaySave)
# ------------------------------------------------------------------------------------------------
static func empty_state() -> Dictionary:
	var zones := {}
	for zid in ZONE_IDS:
		zones[zid] = {"commissioned": false, "exports": 0, "stage": 0}
	return {
		"discovered": false,
		"charted_clock": 0.0,
		"beacon_lit": false,
		"surveyed_anchors": [],
		"beaches_charted": [],
		"salvage_claimed": [],
		"early_jobs_done": [],
		"zones": zones,
		"harbour_charter_path": "undecided",
		"visits_completed": 0,
		"quarry_stock_exported": 0,
	}

static func ensure_state(save) -> Dictionary:
	if save == null:
		return empty_state()
	if not (save.lanternmouth_state is Dictionary) or (save.lanternmouth_state as Dictionary).is_empty():
		save.lanternmouth_state = empty_state()
	var st: Dictionary = save.lanternmouth_state
	if not st.has("discovered"):
		st["discovered"] = false
	if not st.has("charted_clock"):
		st["charted_clock"] = 0.0
	if not st.has("beacon_lit"):
		st["beacon_lit"] = false
	for arr_k in ["surveyed_anchors", "beaches_charted", "salvage_claimed", "early_jobs_done"]:
		if not (st.get(arr_k) is Array):
			st[arr_k] = []
	if not (st.get("zones") is Dictionary):
		st["zones"] = {}
	var zdict: Dictionary = st["zones"] as Dictionary
	for zid in ZONE_IDS:
		if not (zdict.get(zid) is Dictionary):
			zdict[zid] = {"commissioned": false, "exports": 0, "stage": 0}
	if not st.has("harbour_charter_path"):
		st["harbour_charter_path"] = "undecided"
	if not st.has("visits_completed"):
		st["visits_completed"] = 0
	if not st.has("quarry_stock_exported"):
		st["quarry_stock_exported"] = 0
	return st

static func _is_whole(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or (typeof(v) == TYPE_FLOAT and is_finite(float(v)) and floorf(float(v)) == float(v))

static func _is_num(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v))

static func _validate_unique_str_list(raw: Variant, allowed: Array) -> Dictionary:
	if not (raw is Array):
		return {"ok": false}
	var out: Array[String] = []
	for item in (raw as Array):
		if not (item is String):
			return {"ok": false}
		var s := str(item)
		if not (s in allowed) or (s in out):
			return {"ok": false}
		out.append(s)
	return {"ok": true, "list": out}

## Strictly validates an optional `bay.lanternmouth_state` dictionary from disk.
## Returns {"ok": true, "state": clean_dict} or {"ok": false}.
static func validate_state(raw: Variant, max_clock := -1.0) -> Dictionary:
	if not (raw is Dictionary):
		return {"ok": false}
	var d: Dictionary = raw
	var allowed_keys := [
		"discovered", "charted_clock", "beacon_lit", "surveyed_anchors", "beaches_charted",
		"salvage_claimed", "early_jobs_done", "zones", "harbour_charter_path",
		"visits_completed", "quarry_stock_exported",
	]
	for k in d:
		if not (k is String) or not (str(k) in allowed_keys):
			return {"ok": false}
	if typeof(d.get("discovered", null)) != TYPE_BOOL:
		return {"ok": false}
	var disc: bool = bool(d["discovered"])
	if not _is_num(d.get("charted_clock", 0.0)):
		return {"ok": false}
	var cclock := float(d.get("charted_clock", 0.0))
	if cclock < 0.0 or (not disc and cclock > 0.0001) or (max_clock >= 0.0 and cclock > max_clock + 0.1):
		return {"ok": false}
	if typeof(d.get("beacon_lit", false)) != TYPE_BOOL:
		return {"ok": false}
	var blit: bool = bool(d.get("beacon_lit", false))
	if blit and not disc:
		return {"ok": false}

	var sa := _validate_unique_str_list(d.get("surveyed_anchors", []), ZONE_IDS)
	var bc := _validate_unique_str_list(d.get("beaches_charted", []), BEACH_IDS)
	var sc := _validate_unique_str_list(d.get("salvage_claimed", []), SALVAGE_IDS)
	var ej := _validate_unique_str_list(d.get("early_jobs_done", []), EARLY_JOB_IDS)
	if not (bool(sa["ok"]) and bool(bc["ok"]) and bool(sc["ok"]) and bool(ej["ok"])):
		return {"ok": false}
	var sa_l: Array[String] = sa["list"]
	var bc_l: Array[String] = bc["list"]
	var sc_l: Array[String] = sc["list"]
	var ej_l: Array[String] = ej["list"]
	if not disc and (not sa_l.is_empty() or not bc_l.is_empty() or not sc_l.is_empty() or not ej_l.is_empty()):
		return {"ok": false}
	if blit and not ("relight_watchfire" in ej_l):
		return {"ok": false}
	if ("relight_watchfire" in ej_l) and not blit:
		return {"ok": false}
	if ("chart_three_beaches" in ej_l) and bc_l.size() < BEACH_IDS.size():
		return {"ok": false}

	var raw_z: Variant = d.get("zones", {})
	if not (raw_z is Dictionary):
		return {"ok": false}
	var clean_z := {}
	for zk in (raw_z as Dictionary):
		if not (zk is String) or not (str(zk) in ZONE_IDS):
			return {"ok": false}
		var zv: Variant = (raw_z as Dictionary)[zk]
		if not (zv is Dictionary):
			return {"ok": false}
		var zvd: Dictionary = zv
		for zfk in zvd:
			if not (zfk is String) or not (str(zfk) in ["commissioned", "exports", "stage"]):
				return {"ok": false}
		if typeof(zvd.get("commissioned", false)) != TYPE_BOOL:
			return {"ok": false}
		if not _is_whole(zvd.get("exports", 0)) or int(zvd.get("exports", 0)) < 0 or int(zvd.get("exports", 0)) > 99999:
			return {"ok": false}
		if not _is_whole(zvd.get("stage", 0)) or int(zvd.get("stage", 0)) < 0 or int(zvd.get("stage", 0)) > 3:
			return {"ok": false}
		var comm_z := bool(zvd.get("commissioned", false))
		var exp_z := int(zvd.get("exports", 0))
		var stg_z := int(zvd.get("stage", 0))
		if not disc and (comm_z or exp_z > 0 or stg_z > 0):
			return {"ok": false}
		clean_z[str(zk)] = {"commissioned": comm_z, "exports": exp_z, "stage": stg_z}
	for zid in ZONE_IDS:
		if not clean_z.has(zid):
			clean_z[zid] = {"commissioned": false, "exports": 0, "stage": 0}

	var hcp: Variant = d.get("harbour_charter_path", "undecided")
	if not (hcp is String) or not (str(hcp) in CHARTER_PATHS):
		return {"ok": false}
	if not disc and str(hcp) != "undecided":
		return {"ok": false}
	if not _is_whole(d.get("visits_completed", 0)) or int(d.get("visits_completed", 0)) < 0 or int(d.get("visits_completed", 0)) > 99999:
		return {"ok": false}
	var visits := int(d.get("visits_completed", 0))
	if not disc and visits > 0:
		return {"ok": false}
	if not _is_whole(d.get("quarry_stock_exported", 0)) or int(d.get("quarry_stock_exported", 0)) < 0 or int(d.get("quarry_stock_exported", 0)) > 99999:
		return {"ok": false}
	var qexp := int(d.get("quarry_stock_exported", 0))
	if not disc and qexp > 0:
		return {"ok": false}

	return {
		"ok": true,
		"state": {
			"discovered": disc,
			"charted_clock": cclock,
			"beacon_lit": blit,
			"surveyed_anchors": sa_l,
			"beaches_charted": bc_l,
			"salvage_claimed": sc_l,
			"early_jobs_done": ej_l,
			"zones": clean_z,
			"harbour_charter_path": str(hcp),
			"visits_completed": visits,
			"quarry_stock_exported": qexp,
		},
	}

# ------------------------------------------------------------------------------------------------
# Queries, HUD Header & Salvage World Coords
# ------------------------------------------------------------------------------------------------
static func salvage_world_pos(spec: Dictionary) -> Vector3:
	var lp: Vector3 = spec["local"]
	var wp := LanternmouthTerrain.local_to_world(lp)
	if bool(spec.get("water", false)):
		return Vector3(wp.x, lp.y, wp.z)
	return Vector3(wp.x, LanternmouthTerrain.raw_floor_at(wp), wp.z)

static func watchfire_world_pos() -> Vector3:
	var wp := LanternmouthTerrain.local_to_world(LanternmouthTerrain.WATCHFIRE_HEAD_LOCAL)
	return Vector3(wp.x, LanternmouthTerrain.raw_floor_at(wp), wp.z)

static func is_discovered(save) -> bool:
	if save == null or not (save.lanternmouth_state is Dictionary):
		return false
	return bool((save.lanternmouth_state as Dictionary).get("discovered", false))

static func hud_region_header(world_pos: Vector3, save) -> Dictionary:
	var dist := Vector2(world_pos.x - LanternmouthTerrain.WORLD_CENTER.x, world_pos.z - LanternmouthTerrain.WORLD_CENTER.z).length()
	if dist > 780.0:
		return {"active": false}
	var st := ensure_state(save)
	if not bool(st["discovered"]):
		return {
			"active": true,
			"title": "UNCHARTED WESTERN HEADLANDS",
			"subtitle": "APPROACH TO CHART · OPEN EASTERN CHANNEL",
			"safe": true,
		}
	var z_lbl := LanternmouthTerrain.surface_name(world_pos).trim_prefix("Lanternmouth · ").to_upper()
	if z_lbl.is_empty():
		z_lbl = "LANTERN BASIN"
	var b_tag := "LIT" if bool(st["beacon_lit"]) else "DARK"
	var b_cnt := (st["beaches_charted"] as Array).size()
	var claimed: bool = save != null and (LanternmouthTerrain.CHUNK_ID in save.frontier_claims)
	var status_tag := "HARBOUR" if claimed else ("BEACHES %d/3" % b_cnt)
	return {
		"active": true,
		"title": "LANTERNMOUTH BAY",
		"subtitle": "%s · %s · %s" % [z_lbl, b_tag, status_tag],
		"safe": true,
	}

static func map_summary_line(save) -> String:
	var st := ensure_state(save)
	if not bool(st["discovered"]):
		return "Western Frontier: Uncharted Headlands (fly west of First Light to chart)"
	var b_tag := "LIT" if bool(st["beacon_lit"]) else "DARK"
	var b_cnt := (st["beaches_charted"] as Array).size()
	var j_cnt := (st["early_jobs_done"] as Array).size()
	var claimed: bool = save != null and (LanternmouthTerrain.CHUNK_ID in save.frontier_claims)
	var c_tag := "CLAIMED" if claimed else "WILD"
	return "Lanternmouth Bay (%s): Beacon %s · Beaches %d/3 · Survey %d/3" % [c_tag, b_tag, b_cnt, j_cnt]

# ------------------------------------------------------------------------------------------------
# Per-Frame Discovery, Beach Charting, Return-Visit Counter & Streamed Visual Sync
# ------------------------------------------------------------------------------------------------
func step(dt: float, clock: float, focus_pos: Vector3, mode: String, save, lm_node: Node3D) -> Dictionary:
	var out := {"events": [] as Array[String], "radio": {}, "save_dirty": false}
	if save == null:
		return out
	var st := ensure_state(save)
	var d_center := Vector2(focus_pos.x - LanternmouthTerrain.WORLD_CENTER.x, focus_pos.z - LanternmouthTerrain.WORLD_CENTER.z).length()

	# Track departure > 1,800 m for return-voyage counter (used in LB-4/LB-5!)
	if bool(st["discovered"]):
		if d_center > 1800.0:
			_away_from_lm = true
		elif _away_from_lm and d_center <= LanternmouthTerrain.SURVEY_RADIUS_M:
			_away_from_lm = false
			st["visits_completed"] = mini(99999, int(st.get("visits_completed", 0)) + 1)
			out["save_dirty"] = true

	# 1) Fog-of-discovery trigger: entering <= 485 m and y < 240 m charts Lanternmouth Bay persistently!
	if not bool(st["discovered"]) and d_center <= LanternmouthTerrain.SURVEY_RADIUS_M and focus_pos.y < 240.0:
		st["discovered"] = true
		st["charted_clock"] = maxf(0.0, clock)
		var jobs: Array = st["early_jobs_done"]
		if not ("survey_headlands" in jobs):
			jobs.append("survey_headlands")
			_award_survey_payout(save, "lb_job_survey_headlands", "Hydrographic Survey Office", {"survey_chart": 1}, SURVEY_HEADLANDS_PAY, clock)
		(out["events"] as Array[String]).append("Discovered Lanternmouth Bay! (+%d scrip survey fee · pinned to [M] Chart)" % SURVEY_HEADLANDS_PAY)
		out["radio"] = {
			"speaker": "mara",
			"loc": "LANTERNMOUTH BAY",
			"line": "You found Lanternmouth Bay! Relight the Watchfire Head beacon [F] and chart Galewatch, Saltcreek & Cedarstrand beaches.",
		}
		out["save_dirty"] = true

	# 2) Early job: Chart the Three Beaches when stepping onto / exploring within 34 m of each beach
	if bool(st["discovered"]) and d_center <= 520.0:
		var charted: Array = st["beaches_charted"]
		for bp in BEACH_SURVEY_POINTS:
			var bid := str(bp["id"])
			if bid in charted:
				continue
			var bwp := LanternmouthTerrain.local_to_world(bp["local"] as Vector3)
			var reach := 34.0 if mode == "foot" else 38.0
			if Vector2(focus_pos.x - bwp.x, focus_pos.z - bwp.z).length() <= reach and focus_pos.y < 16.0:
				charted.append(bid)
				out["save_dirty"] = true
				(out["events"] as Array[String]).append("Charted %s (%d/3 Lanternmouth beaches)." % [str(bp["name"]), charted.size()])
				if charted.size() >= BEACH_IDS.size():
					var jobs2: Array = st["early_jobs_done"]
					if not ("chart_three_beaches" in jobs2):
						jobs2.append("chart_three_beaches")
						_award_survey_payout(save, "lb_job_chart_three_beaches", "Hydrographic Survey Office", {"survey_chart": 3}, CHART_BEACHES_PAY, clock)
						(out["events"] as Array[String]).append("All 3 Lanternmouth beaches charted! (+%d scrip hydrographic chart fee)" % CHART_BEACHES_PAY)
						out["radio"] = {
							"speaker": "jack",
							"loc": "LANTERNMOUTH BAY",
							"line": "All three Lanternmouth beaches are on the Admiralty chart now — Galewatch, Saltcreek and Cedarstrand. Fine flying!",
						}

	# 3) Keep streamed LanternmouthTerrain visuals synced (Watchfire beacon, entrance buoy, beach salvage & pennants)
	if lm_node != null and is_instance_valid(lm_node):
		sync_visuals(save, lm_node, clock, dt)

	return out

static func _award_survey_payout(save, op_id: String, buyer: String, items: Dictionary, gross: int, clock: float) -> void:
	if save == null or gross <= 0:
		return
	if save.completed_ops.has(op_id):
		return
	save.trade_income += gross
	save.scrip += gross
	save.record_receipt("lanternmouth", buyer, items, gross, clock, op_id)
	save.record_completed_op(op_id, {"ok": true, "gross": gross, "hub": "lanternmouth"})

# ------------------------------------------------------------------------------------------------
# Interactive Prompts & [F] Actions (Relight Watchfire Beacon + 4 Finite Salvage Caches)
# ------------------------------------------------------------------------------------------------
func nearest_interactable(pos: Vector3, mode: String, save) -> Dictionary:
	if save == null:
		return {}
	if not LanternmouthTerrain.is_in_bounds(pos, 110.0):
		return {}
	var st := ensure_state(save)
	if not bool(st["discovered"]):
		return {}

	var best := {}
	var best_d := 9999.0

	# 1) Watchfire Head Beacon relight job (accessible on foot <= 10.5 m or low/slow craft <= 30 m)
	if not bool(st["beacon_lit"]):
		var wfp := watchfire_world_pos()
		var wf_reach := 10.5 if mode == "foot" else 30.0
		var dwf := pos.distance_to(wfp)
		if dwf <= wf_reach and dwf < best_d:
			var has_mat := int(save.resources.get("scrap", 0)) >= BEACON_COST_SCRAP and int(save.fuel_drums) >= BEACON_COST_FUEL
			var verb := "Relight Watchfire Head Beacon (1 Scrap, 1 Fuel Drum · +%ds)" % RELIGHT_WATCHFIRE_PAY if has_mat else "Watchfire Beacon (Need 1 Scrap & 1 Fuel Drum · check Narrows Buoy / Galewatch)"
			best_d = dwf
			best = {"kind": "watchfire_beacon", "id": "relight_watchfire", "pos": wfp, "distance": dwf, "verb": verb, "can_do": has_mat}

	# 2) Finite Coastal Salvage Caches (narrows_buoy on water/low craft; 3 beach caches on foot/near beach)
	var claimed: Array = st["salvage_claimed"]
	for sp in SALVAGE_NODES:
		var sid := str(sp["id"])
		if sid in claimed:
			continue
		var is_w := bool(sp.get("water", false))
		var spw := salvage_world_pos(sp)
		var reach := (48.0 if mode != "foot" else 12.0) if is_w else (7.5 if mode == "foot" else 32.0)
		var d := pos.distance_to(spw)
		if d <= reach and d < best_d:
			best_d = d
			best = {
				"kind": "salvage",
				"id": sid,
				"spec": sp,
				"pos": spw,
				"distance": d,
				"verb": "Salvage %s (%s)" % [str(sp["label"]), str(sp["hint"])],
				"can_do": true,
			}
	return best

func interact_f(pos: Vector3, mode: String, save, clock: float, lm_node: Node3D = null) -> Dictionary:
	var target := nearest_interactable(pos, mode, save)
	if target.is_empty():
		return {}
	var st := ensure_state(save)
	var kind := str(target["kind"])

	if kind == "watchfire_beacon":
		if bool(st["beacon_lit"]):
			return {"ok": false, "reason": "Watchfire Head Beacon is already burning bright."}
		if int(save.resources.get("scrap", 0)) < BEACON_COST_SCRAP or int(save.fuel_drums) < BEACON_COST_FUEL:
			return {"ok": false, "reason": "Need 1 Scrap and 1 Fuel Drum to relight Watchfire Head Beacon (salvage Narrows Buoy & Galewatch Wreck!)."}
		save.resources["scrap"] = int(save.resources.get("scrap", 0)) - BEACON_COST_SCRAP
		save.fuel_drums = maxi(0, int(save.fuel_drums) - BEACON_COST_FUEL)
		st["beacon_lit"] = true
		var jobs: Array = st["early_jobs_done"]
		if not ("relight_watchfire" in jobs):
			jobs.append("relight_watchfire")
			_award_survey_payout(save, "lb_job_relight_watchfire", "Archipelago Lighthouse Board", {"beacon_service": 1}, RELIGHT_WATCHFIRE_PAY, clock)
		if lm_node != null and is_instance_valid(lm_node) and lm_node.has_method("set_beacon_lit"):
			lm_node.call("set_beacon_lit", true)
		return {
			"ok": true,
			"kind": "watchfire_beacon",
			"msg": "Relit Watchfire Head Beacon! Sweeping lantern active across The Lantern Narrows (+%d scrip)." % RELIGHT_WATCHFIRE_PAY,
			"radio": {
				"speaker": "mara",
				"loc": "WATCHFIRE HEAD",
				"line": "I can see Watchfire's sweep clear from First Light! Every pilot west of the Storm Wall has a guiding beam now.",
			},
		}

	if kind == "salvage":
		var sp: Dictionary = target["spec"]
		var sid := str(sp["id"])
		var claimed: Array = st["salvage_claimed"]
		if sid in claimed:
			return {"ok": false, "reason": "Coastal salvage cache already recovered."}
		claimed.append(sid)
		var yld: Dictionary = sp["yield"]
		for rk in yld:
			var qty := int(yld[rk])
			if str(rk) == "fuel_drums":
				save.fuel_drums = mini(999, int(save.fuel_drums) + qty)
			else:
				save.resources[str(rk)] = mini(99999, int(save.resources.get(str(rk), 0)) + qty)
		if lm_node != null and is_instance_valid(lm_node):
			sync_visuals(save, lm_node, clock, 0.0)
		return {
			"ok": true,
			"kind": "salvage",
			"id": sid,
			"msg": "Recovered %s (%s)." % [str(sp["label"]), str(sp["hint"])],
		}

	return {}

# ------------------------------------------------------------------------------------------------
# Streamed Visual Markers on LanternmouthTerrain (Entrance Buoy, Salvage Caches & Beach Pennants)
# ------------------------------------------------------------------------------------------------
func sync_visuals(save, lm_node: Node3D, clock: float, _dt := 0.0) -> void:
	if lm_node == null or not is_instance_valid(lm_node):
		return
	var st := ensure_state(save)
	if lm_node.has_method("set_beacon_lit"):
		lm_node.call("set_beacon_lit", bool(st["beacon_lit"]))

	var inst_id := lm_node.get_instance_id()
	if _visual_lm_id != inst_id or lm_node.find_child("LanternmouthNavMarkers", false, false) == null:
		_visual_lm_id = inst_id
		_salvage_visuals.clear()
		_pennant_mats.clear()
		_buoy_light_mat = null
		_mount_nav_and_salvage_markers(lm_node)

	var claimed: Array = st["salvage_claimed"]
	for sid in _salvage_visuals:
		var nd: Node3D = _salvage_visuals[sid] as Node3D
		if nd != null and is_instance_valid(nd):
			nd.visible = not (str(sid) in claimed)

	var charted: Array = st["beaches_charted"]
	for bid in _pennant_mats:
		var pm := _pennant_mats[bid] as StandardMaterial3D
		if pm != null:
			var is_c := str(bid) in charted
			pm.albedo_color = Palette.AMBER_GLOW if is_c else Color("#4ec9b0")
			pm.emission = Palette.AMBER_GLOW if is_c else Color("#4ec9b0")
			pm.emission_energy_multiplier = 1.6 if is_c else 0.7

	if _buoy_light_mat != null:
		var pulse := 0.65 + 0.35 * sin(clock * 3.8)
		_buoy_light_mat.emission_energy_multiplier = 1.4 + pulse * 1.4

func _mount_nav_and_salvage_markers(lm_node: Node3D) -> void:
	var root := Node3D.new()
	root.name = "LanternmouthNavMarkers"
	lm_node.add_child(root)

	# 1) Eastern Entrance Channel Buoy at The Lantern Narrows (always visible navigation aid!)
	var buoy_root := Node3D.new()
	buoy_root.name = "NarrowsChannelBuoy"
	buoy_root.position = Vector3(274.0, 0.0, -47.0)
	root.add_child(buoy_root)

	var red_m := StandardMaterial3D.new()
	red_m.albedo_color = Color("#b83c2c")
	red_m.roughness = 0.72
	var brass_m := StandardMaterial3D.new()
	brass_m.albedo_color = Palette.BRASS
	brass_m.roughness = 0.38
	brass_m.metallic = 0.65
	_buoy_light_mat = StandardMaterial3D.new()
	_buoy_light_mat.albedo_color = Color("#62f2d2")
	_buoy_light_mat.emission_enabled = true
	_buoy_light_mat.emission = Color("#62f2d2")
	_buoy_light_mat.emission_energy_multiplier = 2.2
	_buoy_light_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var hull := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 1.65; hc.bottom_radius = 1.35; hc.height = 1.5; hc.radial_segments = 10
	hull.mesh = hc
	hull.material_override = red_m
	hull.position = Vector3(0.0, 0.35, 0.0)
	buoy_root.add_child(hull)

	var tower := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.25; tc.bottom_radius = 0.75; tc.height = 4.2; tc.radial_segments = 8
	tower.mesh = tc
	tower.material_override = brass_m
	tower.position = Vector3(0.0, 3.1, 0.0)
	buoy_root.add_child(tower)

	var lantern := MeshInstance3D.new()
	var lc := SphereMesh.new()
	lc.radius = 0.55; lc.height = 1.1; lc.radial_segments = 10; lc.rings = 6
	lantern.mesh = lc
	lantern.material_override = _buoy_light_mat
	lantern.position = Vector3(0.0, 5.45, 0.0)
	buoy_root.add_child(lantern)

	# Floating salvage drum & timber crate raft lashed beside Narrows Buoy (hidden once claimed)
	var wood_m := StandardMaterial3D.new()
	wood_m.albedo_color = Color("#8f643a")
	wood_m.roughness = 0.84
	var drum_m := StandardMaterial3D.new()
	drum_m.albedo_color = Color("#345c6c")
	drum_m.roughness = 0.52
	drum_m.metallic = 0.38

	var nb_crates := Node3D.new()
	nb_crates.name = "Salvage_narrows_buoy"
	nb_crates.position = Vector3(2.8, 0.25, 1.4)
	buoy_root.add_child(nb_crates)
	var nb_box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.75, 1.1)
	nb_box.mesh = bm
	nb_box.material_override = wood_m
	nb_crates.add_child(nb_box)
	var nb_drum := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.42; dm.bottom_radius = 0.42; dm.height = 1.05; dm.radial_segments = 10
	nb_drum.mesh = dm
	nb_drum.material_override = drum_m
	nb_drum.position = Vector3(1.05, 0.12, -0.35)
	nb_crates.add_child(nb_drum)
	_salvage_visuals["narrows_buoy"] = nb_crates

	# 2) Three grounded beach salvage bundles (hidden individually once claimed)
	for sp in SALVAGE_NODES:
		if bool(sp.get("water", false)):
			continue
		var sid := str(sp["id"])
		var lp: Vector3 = sp["local"]
		var gy := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(lp))
		var holder := Node3D.new()
		holder.name = "Salvage_" + sid
		holder.position = Vector3(lp.x, gy, lp.z)
		root.add_child(holder)
		for ci in 2:
			var cr := MeshInstance3D.new()
			var cmesh := BoxMesh.new()
			cmesh.size = Vector3(0.95, 0.72, 0.85)
			cr.mesh = cmesh
			cr.material_override = wood_m if ci == 0 else brass_m
			cr.position = Vector3(-0.48 + float(ci) * 0.98, 0.30, float(ci) * 0.25)
			cr.rotation.y = 0.35 * float(ci)
			holder.add_child(cr)
		_salvage_visuals[sid] = holder

	# 3) Three coastal beach survey pennants atop Galewatch, Saltcreek & Cedarstrand
	var pole_m := StandardMaterial3D.new()
	pole_m.albedo_color = Color("#3a424a")
	pole_m.roughness = 0.62
	for bp in BEACH_SURVEY_POINTS:
		var bid := str(bp["id"])
		var blp: Vector3 = bp["local"]
		var bgy := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(blp))
		var p_node := Node3D.new()
		p_node.name = "BeachPennant_" + bid
		p_node.position = Vector3(blp.x, bgy - 0.15, blp.z)
		root.add_child(p_node)
		var mast := MeshInstance3D.new()
		var mc := CylinderMesh.new()
		mc.top_radius = 0.06; mc.bottom_radius = 0.09; mc.height = 4.6; mc.radial_segments = 8
		mast.mesh = mc
		mast.material_override = pole_m
		mast.position = Vector3(0.0, 2.3, 0.0)
		p_node.add_child(mast)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color("#4ec9b0")
		pmat.emission_enabled = true
		pmat.emission = Color("#4ec9b0")
		pmat.emission_energy_multiplier = 0.7
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pennant_mats[bid] = pmat
		var flag := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(1.55, 0.58, 0.06)
		flag.mesh = fm
		flag.material_override = pmat
		flag.position = Vector3(0.82, 4.15, 0.0)
		p_node.add_child(flag)
