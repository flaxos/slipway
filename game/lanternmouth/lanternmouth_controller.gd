extends RefCounted
## Lanternmouth Bay · Discovery, Exploration, Early Survey Jobs & Coastal Salvage Controller (LB-2..LB-5).
## Single source of truth for `bay.lanternmouth_state` schema, validation, persistent fog-of-discovery,
## early pre-claim survey/beacon/beach jobs, finite coastal salvage caches, and streamed visual markers.

const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const Palette = preload("res://game/palette.gd")
const FISH_BASKET_CAP := 64

const ZONE_IDS := ["inner_bay", "north_cliffs", "west_quarry", "south_beaches"]
const BEACH_IDS := ["galewatch_strand", "saltcreek_strand", "cedarstrand_cove"]
const SALVAGE_IDS := ["narrows_buoy", "galewatch_wreck", "saltcreek_crate", "cedarstrand_timber"]
const EARLY_JOB_IDS := ["survey_headlands", "relight_watchfire", "chart_three_beaches"]
const CHARTER_PATHS := ["undecided", "quarry_foundry", "timber_fishery"]
const PROP_QUARRY_DERRICK := "res://game/assets/props/lb_sandstone_quarry_derrick.glb"
const PROP_SHIPYARD_SLIP := "res://game/assets/props/lb_harbour_shipyard_slip.glb"

const ZONE_ANCHORS := [
	{
		"id": "inner_bay",
		"name": "Lantern Basin Harbour Anchor",
		"short": "INNER BAY",
		"local": Vector3(81.0, 1.15, -124.2),
		"desc": "Sheltered timber dock, repair shelter, shipyard slip & open-sea Airship Mast",
	},
	{
		"id": "north_cliffs",
		"name": "Galewatch Ridge Wind Anchor",
		"short": "NORTH CLIFFS",
		"local": Vector3(-14.4, 33.81, -345.6),
		"desc": "+25% Gale Ridge wind power plateau, elevated mooring & ridge footpaths",
	},
	{
		"id": "west_quarry",
		"name": "Ochre Escarpment Quarry Anchor",
		"short": "WEST QUARRY",
		"local": Vector3(-55.8, 25.17, -84.6),
		"desc": "Sandstone & volcanic ore quarry derrick, steep cliff funicular & heavy cableway",
	},
	{
		"id": "south_beaches",
		"name": "Cedarstrand Timber & Fishery Anchor",
		"short": "SOUTH BEACHES",
		"local": Vector3(-142.2, 12.59, 302.4),
		"desc": "Coastal gum timber stand & South Basin fishery landing",
	},
]

const SOUTH_DEPOSITS := {
	"lanternmouth_timber": {
		"id": "lanternmouth_timber",
		"key": "timber",
		"label": "Cedarstrand Coastal Gum Timber Stand",
		"local": Vector3(-142.2, 12.59, 302.4),
		"yield": {"driftwood": 2, "planks": 1},
		"charges": 12,
	},
	"lanternmouth_fish": {
		"id": "lanternmouth_fish",
		"key": "fish",
		"label": "South Basin Cove Fishery & Rope Landing",
		"local": Vector3(70.2, 1.01, 198.0),
		"yield": {"hemp_fibre": 2, "driftwood": 1},
		"charges": 10,
	},
}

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
var _anchor_nodes: Dictionary = {}      ## zone_id -> Node3D
var _anchor_mats: Dictionary = {}       ## zone_id -> StandardMaterial3D
var _quarry_derrick: Node3D = null
var _quarry_rotor: Node3D = null
var _shipyard_slip: Node3D = null
var _shipyard_rotor: Node3D = null
var _south_dep_root: Node3D = null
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
		"zone_deposits_spent": {"timber": 0, "fish": 0},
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
	if not (st.get("zone_deposits_spent") is Dictionary):
		st["zone_deposits_spent"] = {"timber": 0, "fish": 0}
	var zds: Dictionary = st["zone_deposits_spent"] as Dictionary
	for dk in ["timber", "fish"]:
		if not zds.has(dk):
			zds[dk] = 0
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
static func validate_state(raw: Variant, max_clock := -1.0, is_claimed := true) -> Dictionary:
	if not (raw is Dictionary):
		return {"ok": false}
	var d: Dictionary = raw
	var allowed_keys := [
		"discovered", "charted_clock", "beacon_lit", "surveyed_anchors", "beaches_charted",
		"salvage_claimed", "early_jobs_done", "zones", "harbour_charter_path",
		"visits_completed", "quarry_stock_exported", "zone_deposits_spent",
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
	if not is_claimed and not sa_l.is_empty():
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
		if (not disc or not is_claimed) and (comm_z or exp_z > 0 or stg_z > 0):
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
	var clean_zds := {"timber": 0, "fish": 0}
	if d.has("zone_deposits_spent"):
		var raw_zds: Variant = d["zone_deposits_spent"]
		if not (raw_zds is Dictionary):
			return {"ok": false}
		for zdk in (raw_zds as Dictionary):
			if not (zdk is String) or not (str(zdk) in ["timber", "fish"]):
				return {"ok": false}
			var zv2: Variant = (raw_zds as Dictionary)[zdk]
			if not _is_whole(zv2) or int(zv2) < 0 or int(zv2) > 16:
				return {"ok": false}
			if (not disc or not is_claimed) and int(zv2) > 0:
				return {"ok": false}
			clean_zds[str(zdk)] = int(zv2)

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
			"zone_deposits_spent": clean_zds,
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

static func zone_anchor_world_pos(zone_id: String) -> Vector3:
	for za in ZONE_ANCHORS:
		if str(za["id"]) == zone_id:
			var wp := LanternmouthTerrain.local_to_world(za["local"] as Vector3)
			return Vector3(wp.x, LanternmouthTerrain.raw_floor_at(wp), wp.z)
	return LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_SHORE_LOCAL)

static func south_deposit_world_pos(dep_id: String) -> Vector3:
	if not SOUTH_DEPOSITS.has(dep_id):
		return Vector3.ZERO
	var lp: Vector3 = (SOUTH_DEPOSITS[dep_id] as Dictionary)["local"] as Vector3
	var wp := LanternmouthTerrain.local_to_world(lp)
	return Vector3(wp.x, LanternmouthTerrain.raw_floor_at(wp), wp.z)

static func zone_deposit_charges_left(save, dep_id: String) -> int:
	if save == null or not SOUTH_DEPOSITS.has(dep_id):
		return 0
	if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return 0
	var spec: Dictionary = SOUTH_DEPOSITS[dep_id] as Dictionary
	var st := ensure_state(save)
	var zds: Dictionary = st["zone_deposits_spent"] as Dictionary
	var spent := int(zds.get(str(spec["key"]), 0))
	return maxi(0, int(spec["charges"]) - spent)

static func consume_zone_deposit_unit(save, dep_id: String) -> String:
	if save == null or not SOUTH_DEPOSITS.has(dep_id):
		return ""
	if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return ""
	var left := zone_deposit_charges_left(save, dep_id)
	if left <= 0:
		return ""
	var spec: Dictionary = SOUTH_DEPOSITS[dep_id] as Dictionary
	var st := ensure_state(save)
	var zds: Dictionary = st["zone_deposits_spent"] as Dictionary
	var dk := str(spec["key"])
	var spent := int(zds.get(dk, 0))
	var y: Dictionary = spec["yield"] as Dictionary
	var units: Array[String] = []
	for k in y:
		for _i in range(int(y[k])):
			units.append(str(k))
	if units.is_empty():
		return ""
	var mat := units[spent % units.size()]
	zds[dk] = mini(16, spent + 1)
	return mat

static func restock_shift_deposits(save) -> void:
	if save == null or not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return
	var st := ensure_state(save)
	var zds: Dictionary = st["zone_deposits_spent"] as Dictionary
	zds["timber"] = 0
	zds["fish"] = 0

## Reconciles real commissioned structures & machinery inside Lanternmouth's 4 zones into bay.lanternmouth_state.zones.
static func reconcile_zone_commissioning(save, bay_builder, power_net = null, freight = null) -> bool:
	if save == null or bay_builder == null:
		return false
	if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return false
	var st := ensure_state(save)
	var zdict: Dictionary = st["zones"] as Dictionary
	var dirty := false
	var zone_hits := {"inner_bay": 0, "north_cliffs": 0, "west_quarry": 0, "south_beaches": 0}
	var zone_has_power := {"inner_bay": false, "north_cliffs": false, "west_quarry": false, "south_beaches": false}
	for rec in bay_builder.placed:
		if str(rec.get("state", "complete")) != "complete":
			continue
		var ppos: Vector3 = rec["pos"] as Vector3
		if not LanternmouthTerrain.is_in_bounds(ppos, 40.0):
			continue
		var zraw := LanternmouthTerrain.zone_id_at(ppos)
		var zid := "inner_bay"
		if zraw in ["north_cliffs", "watchfire_head", "galewatch_strand"]:
			zid = "north_cliffs"
		elif zraw in ["west_quarry", "saltcreek_strand"]:
			zid = "west_quarry"
		elif zraw in ["south_beaches", "redstone_point"]:
			zid = "south_beaches"
		zone_hits[zid] = int(zone_hits[zid]) + 1
		var kid := str(rec.get("kit_id", ""))
		if kid in [
			"sail_windmill", "waterwheel_mill", "steam_boiler_engine", "diesel_generator_engine",
			"workbench_shed", "wharf_deck", "covered_pier", "hangar_slip", "airship_mast",
			"funicular_station", "heavy_gantry_crane", "crane_davit", "sawmill_station",
			"foundry_furnace", "ropeworks_loft", "machine_workshop", "biofuel_still",
			"warehouse_depot", "market_hall", "skycar_drive_station",
		]:
			zone_has_power[zid] = true
		if power_net != null and power_net.node_status is Dictionary:
			var ps: Dictionary = (power_net.node_status as Dictionary).get(str(rec["id"]), {}) as Dictionary
			if float(ps.get("output_torque", 0.0)) > 0.5 or bool(ps.get("powered", false)):
				zone_has_power[zid] = true
	if freight != null and save.freight_routes is Dictionary:
		for inc in (save.freight_routes.get("inclines", []) as Array):
			if inc is Dictionary and bool((inc as Dictionary).get("commissioned", false)):
				var a_p: Dictionary = bay_builder.find_piece(str((inc as Dictionary).get("start_pid", "")))
				var b_p: Dictionary = bay_builder.find_piece(str((inc as Dictionary).get("end_pid", "")))
				for ep_p in [a_p, b_p]:
					if not ep_p.is_empty() and LanternmouthTerrain.is_in_bounds(ep_p["pos"] as Vector3, 40.0):
						zone_hits["west_quarry"] = int(zone_hits["west_quarry"]) + 1
						zone_has_power["west_quarry"] = true
	for zid in ZONE_IDS:
		var zrec: Dictionary = zdict[zid] as Dictionary
		var should_comm := int(zone_hits[zid]) >= 1 and bool(zone_has_power[zid])
		if should_comm and not bool(zrec.get("commissioned", false)):
			zrec["commissioned"] = true
			zrec["stage"] = maxi(1, int(zrec.get("stage", 0)))
			dirty = true
	return dirty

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
func step(dt: float, clock: float, focus_pos: Vector3, mode: String, save, lm_node: Node3D, npr = null) -> Dictionary:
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
		sync_visuals(save, lm_node, clock, dt, npr)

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

	# 3) LB-3 · 4-Zone Anchor Surveying (requires claiming Lanternmouth Bay via Frontier progression first!)
	var is_claimed: bool = LanternmouthTerrain.CHUNK_ID in save.frontier_claims
	if is_claimed:
		var surv: Array = st["surveyed_anchors"]
		for za in ZONE_ANCHORS:
			var zid := str(za["id"])
			if zid in surv:
				continue
			var zw := zone_anchor_world_pos(zid)
			var zreach := 11.5 if mode == "foot" else 36.0
			var dz := pos.distance_to(zw)
			if dz <= zreach and dz < best_d:
				best_d = dz
				best = {
					"kind": "survey_anchor",
					"id": zid,
					"spec": za,
					"pos": zw,
					"distance": dz,
					"verb": "Survey %s (%s)" % [str(za["name"]), str(za["short"])],
					"can_do": true,
				}

		# 4) LB-3 · South Basin Cove Fishery direct harvest (+1 Fish Basket from finite shift stock when South Beaches surveyed!)
		if "south_beaches" in surv and zone_deposit_charges_left(save, "lanternmouth_fish") > 0:
			var fw := south_deposit_world_pos("lanternmouth_fish")
			var freach := 9.0 if mode == "foot" else 28.0
			var df := pos.distance_to(fw)
			if df <= freach and df < best_d:
				best_d = df
				best = {
					"kind": "fishery_harvest",
					"id": "lanternmouth_fish",
					"pos": fw,
					"distance": df,
					"verb": "Harvest Fishery (+1 Fish · %d left)" % zone_deposit_charges_left(save, "lanternmouth_fish"),
					"can_do": int(save.fish_baskets) < FISH_BASKET_CAP,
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

	if kind == "survey_anchor":
		if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
			return {"ok": false, "reason": "Claim Lanternmouth Bay via Frontier progression before surveying harbour zone anchors."}
		var za: Dictionary = target["spec"]
		var zid := str(za["id"])
		var surv: Array = st["surveyed_anchors"]
		if zid in surv:
			return {"ok": false, "reason": "%s already surveyed." % str(za["name"])}
		surv.append(zid)
		if lm_node != null and is_instance_valid(lm_node):
			sync_visuals(save, lm_node, clock, 0.0)
		return {
			"ok": true,
			"kind": "survey_anchor",
			"id": zid,
			"msg": "Surveyed %s (%d/4 anchors) — %s." % [str(za["name"]), surv.size(), str(za["desc"])],
			"radio": {
				"speaker": "ada" if zid == "west_quarry" else "mara",
				"loc": "LANTERNMOUTH · " + str(za["short"]),
				"line": "Anchor staked at %s (%d/4)! Haul materials to the Lantern Basin Staging Rack [F] to commission this sector." % [str(za["name"]), surv.size()],
			},
		}

	if kind == "fishery_harvest":
		if int(save.fish_baskets) >= FISH_BASKET_CAP:
			return {"ok": false, "reason": "Fish Basket storage full (%d/%d) — cook meals or trade before harvesting more." % [int(save.fish_baskets), FISH_BASKET_CAP]}
		var fmat := consume_zone_deposit_unit(save, "lanternmouth_fish")
		if fmat.is_empty():
			return {"ok": false, "reason": "South Basin Cove Fishery racks are empty until next shift."}
		save.fish_baskets = mini(FISH_BASKET_CAP, int(save.fish_baskets) + 1)
		return {
			"ok": true,
			"kind": "fishery_harvest",
			"msg": "Harvested +1 Fish Basket from South Basin Cove Fishery (%d left this shift)." % zone_deposit_charges_left(save, "lanternmouth_fish"),
		}

	return {}

# ------------------------------------------------------------------------------------------------
# Streamed Visual Markers on LanternmouthTerrain (Entrance Buoy, Salvage Caches & Beach Pennants)
# ------------------------------------------------------------------------------------------------
func sync_visuals(save, lm_node: Node3D, clock: float, dt := 0.0, npr = null) -> void:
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
		_anchor_nodes.clear()
		_anchor_mats.clear()
		_quarry_derrick = null
		_quarry_rotor = null
		_shipyard_slip = null
		_shipyard_rotor = null
		_south_dep_root = null
		_buoy_light_mat = null
		var mounted_root := _mount_nav_and_salvage_markers(lm_node)
		if npr != null and mounted_root != null:
			npr.convert_subtree(mounted_root)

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

	var is_lm_claimed: bool = save != null and (LanternmouthTerrain.CHUNK_ID in save.frontier_claims)
	var surv: Array = st["surveyed_anchors"]
	var zdict: Dictionary = st["zones"] as Dictionary
	for zid in _anchor_nodes:
		var an := _anchor_nodes[zid] as Node3D
		if an != null and is_instance_valid(an):
			an.visible = is_lm_claimed
		var am := _anchor_mats.get(zid) as StandardMaterial3D
		if am != null:
			var is_s := str(zid) in surv
			var is_cm := bool((zdict.get(zid, {}) as Dictionary).get("commissioned", false))
			var acol := Color("#ffd166") if is_cm else (Color("#5ef2c8") if is_s else Color("#e07c4a"))
			am.albedo_color = acol
			am.emission = acol
			am.emission_energy_multiplier = 2.0 if is_cm else (1.4 if is_s else 0.9)

	var wq_comm := bool((zdict.get("west_quarry", {}) as Dictionary).get("commissioned", false))
	var ib_comm := bool((zdict.get("inner_bay", {}) as Dictionary).get("commissioned", false))
	if _quarry_derrick != null and is_instance_valid(_quarry_derrick):
		_quarry_derrick.visible = is_lm_claimed and (("west_quarry" in surv) or wq_comm)
		if _quarry_rotor != null and is_instance_valid(_quarry_rotor) and wq_comm and dt > 0.0:
			_quarry_rotor.rotation.x = wrapf(_quarry_rotor.rotation.x + dt * 2.4, -PI, PI)
	if _shipyard_slip != null and is_instance_valid(_shipyard_slip):
		_shipyard_slip.visible = is_lm_claimed and ib_comm
		if _shipyard_rotor != null and is_instance_valid(_shipyard_rotor) and ib_comm and dt > 0.0:
			_shipyard_rotor.rotation.x = wrapf(_shipyard_rotor.rotation.x + dt * 2.0, -PI, PI)
	if _south_dep_root != null and is_instance_valid(_south_dep_root):
		_south_dep_root.visible = is_lm_claimed

	if _buoy_light_mat != null:
		var pulse := 0.65 + 0.35 * sin(clock * 3.8)
		_buoy_light_mat.emission_energy_multiplier = 1.4 + pulse * 1.4

func _mount_nav_and_salvage_markers(lm_node: Node3D) -> Node3D:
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

	# 4) LB-3 · 4-Zone Harbour Survey Beacons + Grounded Quarry Derrick & Shipyard Slip GLBs!
	for za in ZONE_ANCHORS:
		var zid := str(za["id"])
		var zlp: Vector3 = za["local"] as Vector3
		var zgy := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(zlp))
		var anode := Node3D.new()
		anode.name = "ZoneAnchor_" + zid
		anode.position = Vector3(zlp.x, zgy - 0.12, zlp.z)
		anode.visible = false
		root.add_child(anode)
		var post := MeshInstance3D.new()
		var pmc := CylinderMesh.new()
		pmc.top_radius = 0.08; pmc.bottom_radius = 0.12; pmc.height = 3.8; pmc.radial_segments = 8
		post.mesh = pmc
		post.material_override = pole_m
		post.position = Vector3(0.0, 1.9, 0.0)
		anode.add_child(post)
		var amat := StandardMaterial3D.new()
		amat.albedo_color = Color("#e07c4a")
		amat.emission_enabled = true
		amat.emission = Color("#e07c4a")
		amat.emission_energy_multiplier = 1.0
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_anchor_mats[zid] = amat
		var orb := MeshInstance3D.new()
		var osm := SphereMesh.new()
		osm.radius = 0.38; osm.height = 0.76; osm.radial_segments = 10; osm.rings = 6
		orb.mesh = osm
		orb.material_override = amat
		orb.position = Vector3(0.0, 4.0, 0.0)
		anode.add_child(orb)
		var albl := Label3D.new()
		albl.text = "%s ANCHOR" % str(za["short"])
		albl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		albl.font_size = 20
		albl.pixel_size = 0.0072
		albl.modulate = Color("#ffe394")
		albl.outline_modulate = Color("#181512")
		albl.outline_size = 6
		albl.position = Vector3(0.0, 4.85, 0.0)
		anode.add_child(albl)
		_anchor_nodes[zid] = anode

	# Grounded Sandstone Quarry Derrick GLB on Ochre Escarpment (-63.0, 25.69, -86.4)
	var qd_w := LanternmouthTerrain.local_to_world(Vector3(-63.0, 0.0, -86.4))
	var qd_gy := LanternmouthTerrain.raw_floor_at(qd_w)
	_quarry_derrick = LanternmouthTerrain._instantiate_prop_glb(PROP_QUARRY_DERRICK)
	if _quarry_derrick != null:
		_quarry_derrick.name = "LanternmouthQuarryDerrickGLB"
		_quarry_derrick.position = Vector3(-63.0, qd_gy - 0.14, -86.4)
		_quarry_derrick.rotation.y = 1.28
		_quarry_derrick.visible = false
		LanternmouthTerrain._tag_prop_lod(_quarry_derrick, 1800.0)
		root.add_child(_quarry_derrick)
		_quarry_rotor = _quarry_derrick.find_child("Rotor_BoomSheave", true, false) as Node3D

	# Grounded Harbour Shipyard Slip GLB wading into Lantern Basin shallow shore (96.0, -0.24, -118.8)
	var sy_w := LanternmouthTerrain.local_to_world(Vector3(96.0, 0.0, -118.8))
	var sy_gy := LanternmouthTerrain.raw_floor_at(sy_w)
	_shipyard_slip = LanternmouthTerrain._instantiate_prop_glb(PROP_SHIPYARD_SLIP)
	if _shipyard_slip != null:
		_shipyard_slip.name = "LanternmouthShipyardSlipGLB"
		_shipyard_slip.position = Vector3(96.0, maxf(0.10, sy_gy), -118.8)
		_shipyard_slip.rotation.y = -0.35
		_shipyard_slip.visible = false
		LanternmouthTerrain._tag_prop_lod(_shipyard_slip, 1800.0)
		root.add_child(_shipyard_slip)
		_shipyard_rotor = _shipyard_slip.find_child("Rotor_SlipWinch", true, false) as Node3D

	# South Beaches Timber & Fishery Landing handcrafted clusters (visible once claimed)
	_south_dep_root = Node3D.new()
	_south_dep_root.name = "LanternmouthSouthDeposits"
	_south_dep_root.visible = false
	root.add_child(_south_dep_root)
	var basket_m := StandardMaterial3D.new()
	basket_m.albedo_color = Color("#b88e52")
	basket_m.roughness = 0.88
	var rope_m := StandardMaterial3D.new()
	rope_m.albedo_color = Color("#a88b5a")
	rope_m.roughness = 0.90
	for dep_id in SOUTH_DEPOSITS:
		var dspec: Dictionary = SOUTH_DEPOSITS[dep_id] as Dictionary
		var dlp: Vector3 = dspec["local"] as Vector3
		var dgy := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(dlp))
		var dnode := Node3D.new()
		dnode.name = "Deposit_" + str(dep_id)
		dnode.position = Vector3(dlp.x, dgy, dlp.z)
		_south_dep_root.add_child(dnode)
		if str(dep_id) == "lanternmouth_timber":
			# Stacked coastal gum logs on weathered timber chocks + sawbuck frame
			for li in 4:
				var log_mi := MeshInstance3D.new()
				var lm_c := CylinderMesh.new()
				lm_c.top_radius = 0.24; lm_c.bottom_radius = 0.26; lm_c.height = 2.6; lm_c.radial_segments = 8
				log_mi.mesh = lm_c
				log_mi.material_override = wood_m
				log_mi.rotation.z = PI * 0.5
				var row := li / 2
				var col := li % 2
				log_mi.position = Vector3(0.0, 0.26 + float(row) * 0.44, -0.32 + float(col) * 0.64 + float(row) * 0.16)
				dnode.add_child(log_mi)
		else:
			# Weathered timber fishery landing rack, pilings, 3 wicker fish baskets & coiled mooring rope!
			var deck := MeshInstance3D.new()
			var dkm := BoxMesh.new()
			dkm.size = Vector3(2.8, 0.24, 2.0)
			deck.mesh = dkm
			deck.material_override = wood_m
			deck.position = Vector3(0.0, 0.42, 0.0)
			dnode.add_child(deck)
			for px in [-1.2, 1.2]:
				for pz in [-0.8, 0.8]:
					var pil := MeshInstance3D.new()
					var pm := CylinderMesh.new()
					pm.top_radius = 0.11; pm.bottom_radius = 0.13; pm.height = 1.45; pm.radial_segments = 8
					pil.mesh = pm
					pil.material_override = wood_m
					pil.position = Vector3(px, 0.45, pz)
					dnode.add_child(pil)
			for bi in 3:
				var bsk := MeshInstance3D.new()
				var bm_c := CylinderMesh.new()
				bm_c.top_radius = 0.34; bm_c.bottom_radius = 0.26; bm_c.height = 0.58; bm_c.radial_segments = 8
				bsk.mesh = bm_c
				bsk.material_override = basket_m if bi < 2 else drum_m
				bsk.position = Vector3(-0.75 + float(bi) * 0.72, 0.82, -0.25 + float(bi % 2) * 0.48)
				dnode.add_child(bsk)
			var coil := MeshInstance3D.new()
			var cm_t := CylinderMesh.new()
			cm_t.top_radius = 0.36; cm_t.bottom_radius = 0.36; cm_t.height = 0.22; cm_t.radial_segments = 10
			coil.mesh = cm_t
			coil.material_override = rope_m
			coil.position = Vector3(0.85, 0.64, 0.55)
			dnode.add_child(coil)
		var dlbl := Label3D.new()
		dlbl.text = str(dspec["label"])
		dlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dlbl.font_size = 18
		dlbl.pixel_size = 0.0068
		dlbl.modulate = Color("#98f0d0")
		dlbl.outline_modulate = Color("#181512")
		dlbl.outline_size = 6
		dlbl.position = Vector3(0.0, 2.35, 0.0)
		dnode.add_child(dlbl)
	return root
