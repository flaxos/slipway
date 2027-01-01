extends RefCounted
## Lanternmouth Bay · Discovery, Exploration, Early Survey Jobs & Coastal Salvage Controller (LB-2..LB-5).
## Single source of truth for `bay.lanternmouth_state` schema, validation, persistent fog-of-discovery,
## early pre-claim survey/beacon/beach jobs, finite coastal salvage caches, and streamed visual markers.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const Palette = preload("res://game/palette.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const FISH_BASKET_CAP := 64
const FUEL_DRUM_CAP := 999

const ZONE_IDS := ["inner_bay", "north_cliffs", "west_quarry", "south_beaches"]
const BEACH_IDS := ["galewatch_strand", "saltcreek_strand", "cedarstrand_cove"]
const SALVAGE_IDS := ["narrows_buoy", "galewatch_wreck", "saltcreek_crate", "cedarstrand_timber"]
const EARLY_JOB_IDS := ["survey_headlands", "relight_watchfire", "chart_three_beaches", "charter_first_shipment"]
const CHARTER_PATHS := ["undecided", "quarry_foundry", "timber_fishery"]
const PROP_QUARRY_DERRICK := "res://game/assets/props/lb_sandstone_quarry_derrick.glb"
const PROP_SHIPYARD_SLIP := "res://game/assets/props/lb_harbour_shipyard_slip.glb"
const GLB_CHART_BOARD := "res://game/assets/kit/fleet_dispatch_chart_board.glb"
const GLB_SUPPLY_SKIFF := "res://game/assets/kit/fishing_skiff.glb"
const GLB_FISH_BOAT := "res://game/assets/kit/fish_seller_skiff.glb"
const GLB_TRADER_MOTH := "res://game/assets/aircraft/moth.glb"
const GLB_TERRACED_STALL := "res://game/assets/props/ma6_terraced_stall.glb"
const GLB_TAVERN_HALL := "res://game/assets/kit/tavern_hall.glb"
const GLB_LANTERN_ARCH := "res://game/assets/kit/festival_lantern_arch.glb"
const GLB_FREIGHT_BARGE := "res://game/assets/kit/bulk_buyer_barge.glb"
const GLB_FOUNDRY := "res://game/assets/kit/foundry_furnace.glb"
const GLB_ORE_HOPPER := "res://game/assets/props/fm_frontier_ore_hopper.glb"
const GLB_CHIMNEY := "res://game/assets/props/ma6_skyline_chimney.glb"
const GLB_WAREHOUSE := "res://game/assets/kit/warehouse_depot.glb"
const GLB_CANOE_RACK := "res://game/assets/kit/atoll_reef_canoe_rack.glb"
const GLB_DRYING_FRAME := "res://game/assets/kit/wrens_silk_drying_frame.glb"
const GLB_SAWMILL := "res://game/assets/kit/sawmill_station.glb"

const HARBOUR_DESK_LOCAL := Vector3(84.2, 0.98, -122.4)
const HARBOUR_TAVERN_LOCAL := Vector3(98.0, 3.88, -144.0)
const CHARTER_QUAY_LOCAL := Vector3(78.6, 2.92, -139.6)
const CHARTER_QUARRY_ANNEX_LOCAL := Vector3(44.0, 1.89, -123.5)
const CHARTER_TIMBER_ANNEX_LOCAL := Vector3(117.0, 2.23, -84.0)
const CHARTER_FIRST_SHIPMENT_PAY := 42

const TRADE_ORDER_IDS := [
	"export_quarry_ore",
	"export_ingot_metal",
	"export_timber_planks",
	"export_fish_catch",
	"export_harbour_hardware",
	"import_coal_coke",
	"import_caldera_silk",
	"import_fuel_drums",
]

const TRADE_ORDERS := {
	"export_quarry_ore": {
		"kind": "export", "item": "volcanic_ore", "qty": 2, "base_scrip": 38, "limit": 3,
		"zone": "west_quarry", "quarry_export": true, "charter_boost": "quarry_foundry",
		"buyer": "Kiln Bay Quarry Syndicate", "label": "Export 2 Ore",
	},
	"export_ingot_metal": {
		"kind": "export", "item": "ingot_metal", "qty": 2, "base_scrip": 52, "limit": 3,
		"zone": "west_quarry", "quarry_export": true, "charter_boost": "quarry_foundry",
		"buyer": "Port Orlov Admiralty", "label": "Export 2 Ingots",
	},
	"export_timber_planks": {
		"kind": "export", "item": "planks", "qty": 2, "base_scrip": 32, "limit": 3,
		"zone": "south_beaches", "quarry_export": false, "charter_boost": "timber_fishery",
		"buyer": "Barnacle Jack's Timber Slip", "label": "Export 2 Planks",
	},
	"export_fish_catch": {
		"kind": "export", "item": "fish_baskets", "qty": 2, "base_scrip": 34, "limit": 3,
		"zone": "south_beaches", "quarry_export": false, "charter_boost": "timber_fishery",
		"buyer": "Far Lantern Common Kitchen", "label": "Export 2 Fish",
	},
	"export_harbour_hardware": {
		"kind": "export", "item": "fittings", "qty": 2, "base_scrip": 46, "limit": 3,
		"zone": "inner_bay", "quarry_export": false, "charter_boost": "quarry_foundry",
		"buyer": "Bellwater Basin Shipwrights", "label": "Export 2 Fittings",
	},
	"import_coal_coke": {
		"kind": "import", "item": "coal_coke", "qty": 2, "base_scrip": 14, "limit": 4,
		"zone": "inner_bay", "quarry_export": false, "charter_boost": "quarry_foundry",
		"buyer": "Kiln Collier Tender", "label": "Import 2 Coal Coke",
	},
	"import_caldera_silk": {
		"kind": "import", "item": "caldera_silk", "qty": 2, "base_scrip": 18, "limit": 3,
		"zone": "inner_bay", "quarry_export": false, "charter_boost": "timber_fishery",
		"buyer": "Wren's Loom Packet", "label": "Import 2 Silk",
	},
	"import_fuel_drums": {
		"kind": "import", "item": "fuel_drums", "qty": 2, "base_scrip": 12, "limit": 4,
		"zone": "inner_bay", "quarry_export": false, "charter_boost": "",
		"buyer": "Orlov Coastal Tanker", "label": "Import 2 Fuel Drums",
	},
}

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
var _harbour_desk_root: Node3D = null
var _harbour_desk_label: Label3D = null
var _stage1_root: Node3D = null
var _stage2_root: Node3D = null
var _stage3_root: Node3D = null
var _charter_quarry_root: Node3D = null
var _charter_timber_root: Node3D = null
var _moored_craft: Array[Dictionary] = []  ## [{node, base_pos, base_yaw, phase}]
var _away_from_lm := false

func reset_session_state() -> void:
	_visual_lm_id = 0
	_away_from_lm = false
	_salvage_visuals.clear()
	_pennant_mats.clear()
	_anchor_nodes.clear()
	_anchor_mats.clear()
	_moored_craft.clear()
	_quarry_derrick = null
	_quarry_rotor = null
	_shipyard_slip = null
	_shipyard_rotor = null
	_south_dep_root = null
	_buoy_light_mat = null
	_harbour_desk_root = null
	_harbour_desk_label = null
	_stage1_root = null
	_stage2_root = null
	_stage3_root = null
	_charter_quarry_root = null
	_charter_timber_root = null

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
		"charter_chosen_visit": 0,
		"visits_completed": 0,
		"quarry_stock_exported": 0,
		"zone_deposits_spent": {"timber": 0, "fish": 0},
		"shift_trade_counts": {},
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
	if not st.has("charter_chosen_visit"):
		st["charter_chosen_visit"] = 0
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
	if not (st.get("shift_trade_counts") is Dictionary):
		st["shift_trade_counts"] = {}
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
		"charter_chosen_visit", "visits_completed", "quarry_stock_exported",
		"zone_deposits_spent", "shift_trade_counts",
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
	if (not disc or not is_claimed) and str(hcp) != "undecided":
		return {"ok": false}
	if ("charter_first_shipment" in ej_l) and (not is_claimed or str(hcp) == "undecided"):
		return {"ok": false}
	if not _is_whole(d.get("visits_completed", 0)) or int(d.get("visits_completed", 0)) < 0 or int(d.get("visits_completed", 0)) > 99999:
		return {"ok": false}
	var visits := int(d.get("visits_completed", 0))
	if not disc and visits > 0:
		return {"ok": false}
	var ccv := 0
	if d.has("charter_chosen_visit"):
		if not _is_whole(d["charter_chosen_visit"]) or int(d["charter_chosen_visit"]) < 0 or int(d["charter_chosen_visit"]) > 99999:
			return {"ok": false}
		ccv = int(d["charter_chosen_visit"])
		if str(hcp) == "undecided" and ccv > 0:
			return {"ok": false}
		if str(hcp) != "undecided" and ccv > visits:
			return {"ok": false}
	if not _is_whole(d.get("quarry_stock_exported", 0)) or int(d.get("quarry_stock_exported", 0)) < 0 or int(d.get("quarry_stock_exported", 0)) > 99999:
		return {"ok": false}
	var qexp := int(d.get("quarry_stock_exported", 0))
	if (not disc or not is_claimed) and qexp > 0:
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
	var clean_stc := {}
	if d.has("shift_trade_counts"):
		var raw_stc: Variant = d["shift_trade_counts"]
		if not (raw_stc is Dictionary):
			return {"ok": false}
		for tk in (raw_stc as Dictionary):
			if not (tk is String) or not (str(tk) in TRADE_ORDER_IDS):
				return {"ok": false}
			var tv: Variant = (raw_stc as Dictionary)[tk]
			if not _is_whole(tv) or int(tv) < 0 or int(tv) > 12:
				return {"ok": false}
			if (not disc or not is_claimed) and int(tv) > 0:
				return {"ok": false}
			if int(tv) > 0:
				clean_stc[str(tk)] = int(tv)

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
			"charter_chosen_visit": ccv,
			"visits_completed": visits,
			"quarry_stock_exported": qexp,
			"zone_deposits_spent": clean_zds,
			"shift_trade_counts": clean_stc,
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
	var bonus := 2 if (is_charter_realized(save) and active_charter_path(save) == "timber_fishery") else 0
	return maxi(0, mini(16, int(spec["charges"]) + bonus) - spent)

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
	st["shift_trade_counts"] = {}

# ------------------------------------------------------------------------------------------------
# LB-4 · Harbour Settlement Stages, Return-Voyage Charter Path & Linked Archipelago Trade Desk
# ------------------------------------------------------------------------------------------------
static func harbour_desk_world_pos() -> Vector3:
	var wp := LanternmouthTerrain.local_to_world(HARBOUR_DESK_LOCAL)
	return Vector3(wp.x, LanternmouthTerrain.raw_floor_at(wp), wp.z)

static func active_charter_path(save) -> String:
	if save == null or not (save.lanternmouth_state is Dictionary):
		return "undecided"
	return str((save.lanternmouth_state as Dictionary).get("harbour_charter_path", "undecided"))

static func is_charter_realized(save) -> bool:
	if save == null or not (save.lanternmouth_state is Dictionary):
		return false
	if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return false
	var st: Dictionary = save.lanternmouth_state as Dictionary
	var cp := str(st.get("harbour_charter_path", "undecided"))
	if cp == "undecided":
		return false
	return int(st.get("visits_completed", 0)) > int(st.get("charter_chosen_visit", 0))

static func is_raid_blockaded(save) -> bool:
	if save == null or not (save.frontier_state is Dictionary):
		return false
	var sets: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
	if not sets.has(LanternmouthTerrain.CHUNK_ID):
		return false
	return bool((sets[LanternmouthTerrain.CHUNK_ID] as Dictionary).get("raid_blockaded", false))

static func _lm_settlement_level(save) -> int:
	if save == null or not (save.frontier_state is Dictionary):
		return 0
	var sets: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
	if not sets.has(LanternmouthTerrain.CHUNK_ID):
		return 0
	return clampi(int((sets[LanternmouthTerrain.CHUNK_ID] as Dictionary).get("level", 0)), 0, 3)

static func _lm_frontier_trade_mult(save) -> float:
	var mults := [1.00, 1.25, 1.50, 1.75]
	return float(mults[clampi(_lm_settlement_level(save), 0, 3)])

static func _record_lm_frontier_freight(save, tons := 1) -> void:
	if save == null or tons <= 0 or not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return
	if not (save.frontier_state is Dictionary):
		return
	var sets: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
	if not sets.has(LanternmouthTerrain.CHUNK_ID) or not (sets[LanternmouthTerrain.CHUNK_ID] is Dictionary):
		return
	var rec: Dictionary = sets[LanternmouthTerrain.CHUNK_ID] as Dictionary
	var cur_sh := maxi(0, int(save.shift_index))
	var last_sh := int(rec.get("last_served_shift", -1))
	if last_sh < cur_sh:
		rec["last_served_shift"] = cur_sh
		rec["served_shifts"] = mini(cur_sh + 1, int(rec.get("served_shifts", 0)) + 1)
	rec["freight_tons"] = mini(99999, int(rec.get("freight_tons", 0)) + tons)
	var served := int(rec.get("served_shifts", 0))
	var ft := int(rec.get("freight_tons", 0))
	var cm := int(rec.get("commutes", 0))
	var lvl := 0
	if served >= 3 and ft >= 16 and cm >= 6:
		lvl = 3
	elif served >= 2 and ft >= 8:
		lvl = 2
	elif served >= 1 and ft >= 3:
		lvl = 1
	rec["level"] = lvl
	BayEngineering.sync_frontier_sites(save)
	rec["vein_charges"] = BayEngineering.deposit_charges_left(save, BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID))

static func harbour_stage(save) -> int:
	if save == null or not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return 0
	var st := ensure_state(save)
	var zdict: Dictionary = st["zones"] as Dictionary
	var comm_n := 0
	var total_exp := 0
	for zid in ZONE_IDS:
		var zr: Dictionary = zdict.get(zid, {}) as Dictionary
		if bool(zr.get("commissioned", false)):
			comm_n += 1
		total_exp += int(zr.get("exports", 0))
	var f_rec: Dictionary = {}
	if save.frontier_state is Dictionary:
		var sets: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
		if sets.has(LanternmouthTerrain.CHUNK_ID):
			f_rec = sets[LanternmouthTerrain.CHUNK_ID] as Dictionary
	var ft := int(f_rec.get("freight_tons", 0))
	var cm := int(f_rec.get("commutes", 0))
	var sh := int(f_rec.get("served_shifts", 0))
	var visits := int(st.get("visits_completed", 0))
	if comm_n >= 3 and (ft >= 14 or total_exp >= 10) and sh >= 2 and (cm >= 3 or is_charter_realized(save) or visits >= 1):
		return 3
	if comm_n >= 2 and (ft >= 6 or total_exp >= 4) and sh >= 1:
		return 2
	if comm_n >= 1 and (ft >= 1 or total_exp >= 1 or sh >= 1):
		return 1
	return 0

static func next_stage_requirement_text(save) -> String:
	if save == null or not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return "Claim Lanternmouth Bay (3 Planks, 2 Fittings, 2 Brass) to unlock Stage 1–3 harbour growth."
	var st := ensure_state(save)
	var zdict: Dictionary = st["zones"] as Dictionary
	var comm_n := 0
	var total_exp := 0
	for zid in ZONE_IDS:
		var zr: Dictionary = zdict.get(zid, {}) as Dictionary
		if bool(zr.get("commissioned", false)):
			comm_n += 1
		total_exp += int(zr.get("exports", 0))
	var f_rec: Dictionary = {}
	if save.frontier_state is Dictionary:
		var sets: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
		if sets.has(LanternmouthTerrain.CHUNK_ID):
			f_rec = sets[LanternmouthTerrain.CHUNK_ID] as Dictionary
	var ft := int(f_rec.get("freight_tons", 0))
	var cm := int(f_rec.get("commutes", 0))
	var sh := int(f_rec.get("served_shifts", 0))
	var stg := harbour_stage(save)
	if stg == 0:
		return "Next -> Stage 1 Landing: Commission %d/1 zone & haul 1t freight or 1 export (%d/1) or serve 1 shift (%d/1)" % [comm_n, maxi(ft, total_exp), sh]
	if stg == 1:
		return "Next -> Stage 2 Working Quay: Zones %d/2 · Freight %d/6t (or Exports %d/4) · Served Shifts %d/1" % [comm_n, ft, total_exp, sh]
	if stg == 2:
		return "Next -> Stage 3 Thriving Harbour: Zones %d/3 · Freight %d/14t (or Exports %d/10) · Shifts %d/2 · Charter/Commutes (%d/3)" % [comm_n, ft, total_exp, sh, cm]
	return "Stage 3/3 Thriving Industrial Harbour achieved ✓"

static func reconcile_harbour_stage(save) -> bool:
	if save == null or not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return false
	var st := ensure_state(save)
	var zdict: Dictionary = st["zones"] as Dictionary
	var hstg := harbour_stage(save)
	var dirty := false
	for zid in ZONE_IDS:
		var zr: Dictionary = zdict[zid] as Dictionary
		var target_s := hstg if bool(zr.get("commissioned", false)) else mini(1, hstg)
		if bool(zr.get("commissioned", false)):
			target_s = maxi(1, hstg)
		elif hstg == 0:
			target_s = 0
		if int(zr.get("stage", 0)) != target_s:
			zr["stage"] = target_s
			dirty = true
	return dirty

static func choose_harbour_charter(save, path_id: String, clock := 150.0) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save context."}
	if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return {"ok": false, "reason": "Claim Lanternmouth Bay before signing a Harbour Charter."}
	if not (path_id in ["quarry_foundry", "timber_fishery"]):
		return {"ok": false, "reason": "Unknown Harbour Charter path."}
	var st := ensure_state(save)
	st["harbour_charter_path"] = path_id
	st["charter_chosen_visit"] = int(st.get("visits_completed", 0))
	var title := "Ochre Ironworks & Quarry Charter" if path_id == "quarry_foundry" else "Cedarstrand Maritime & Fishery Guild Charter"
	var perk := "+30% Ore/Ingot exports, +1 quarry lot/shift, -25% Coal Coke imports & Western Smelter Annex" if path_id == "quarry_foundry" else "+30% Plank/Fish exports, +2 Cedarstrand/Fishery charges, -25% Silk imports, +3 scrip Skycar fare & Eastern Boatwright Quay"
	return {
		"ok": true,
		"path_id": path_id,
		"msg": "Signed %s! Depart across the Archipelago (> 1.8 km) and return to see Lantern Basin transformed (%s)." % [title, perk],
		"radio": {
			"speaker": "ada" if path_id == "quarry_foundry" else "jack",
			"loc": "LANTERN BASIN · CHARTER DESK",
			"line": "%s signed! Fly your cargo out across the Archipelago — when you sail back through The Lantern Narrows, you won't recognize the quay." % title,
		},
	}

static func trade_order_limit(save, order_id: String) -> int:
	if not TRADE_ORDERS.has(order_id):
		return 0
	var sp: Dictionary = TRADE_ORDERS[order_id] as Dictionary
	var lim := int(sp.get("limit", 3))
	if is_charter_realized(save):
		var cp := active_charter_path(save)
		if cp == "quarry_foundry" and bool(sp.get("quarry_export", false)):
			lim += 1
		elif cp == "timber_fishery" and order_id in ["export_timber_planks", "export_fish_catch"]:
			lim += 1
	return mini(12, lim)

static func trade_order_remaining(save, order_id: String) -> int:
	if save == null or not TRADE_ORDERS.has(order_id):
		return 0
	var st := ensure_state(save)
	var stc: Dictionary = st.get("shift_trade_counts", {}) as Dictionary
	return maxi(0, trade_order_limit(save, order_id) - int(stc.get(order_id, 0)))

static func trade_order_price(save, order_id: String) -> int:
	if not TRADE_ORDERS.has(order_id):
		return 0
	var sp: Dictionary = TRADE_ORDERS[order_id] as Dictionary
	var base := float(int(sp["base_scrip"]))
	var kind := str(sp["kind"])
	var realized := is_charter_realized(save)
	var cp := active_charter_path(save)
	if kind == "export":
		base *= _lm_frontier_trade_mult(save)
		if realized and not str(sp.get("charter_boost", "")).is_empty() and str(sp["charter_boost"]) == cp:
			base *= (1.20 if order_id == "export_harbour_hardware" else 1.30)
		return maxi(1, roundi(base))
	# Import pricing (charter discount on matching strategic shortage!)
	if realized and not str(sp.get("charter_boost", "")).is_empty() and str(sp["charter_boost"]) == cp:
		base *= 0.75
	return maxi(1, roundi(base))

static func _available_local_stock(save, item_id: String) -> int:
	if save == null:
		return 0
	if item_id == "fish_baskets":
		return int(save.fish_baskets)
	if item_id == "fuel_drums":
		return int(save.fuel_drums)
	BayEngineering.sync_frontier_sites(save)
	var fsid := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	var have := int(BayEngineering.rack_items(save, fsid).get(item_id, 0))
	for vk in ["craft", "skiff"]:
		if BayEngineering.is_vehicle_at_site(save, vk, fsid):
			have += int(save.vehicle_items(vk).get(item_id, 0))
	return have

static func _debit_local_export(save, item_id: String, qty: int) -> bool:
	if _available_local_stock(save, item_id) < qty:
		return false
	if item_id == "fish_baskets":
		save.fish_baskets = maxi(0, int(save.fish_baskets) - qty)
		return true
	if item_id == "fuel_drums":
		save.fuel_drums = maxi(0, int(save.fuel_drums) - qty)
		return true
	BayEngineering.sync_frontier_sites(save)
	var fsid := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	var rem := qty
	var rk_have := int(BayEngineering.rack_items(save, fsid).get(item_id, 0))
	var take_rk := mini(rem, rk_have)
	if take_rk > 0:
		if not BayEngineering.debit_rack(save, fsid, {item_id: take_rk}):
			return false
		rem -= take_rk
	for vk in ["craft", "skiff"]:
		if rem <= 0:
			break
		if not BayEngineering.is_vehicle_at_site(save, vk, fsid):
			continue
		var v_items: Dictionary = save.vehicle_items(vk)
		var vh := int(v_items.get(item_id, 0))
		if vh <= 0:
			continue
		var take_v := mini(rem, vh)
		var ent: Dictionary = (save.vehicle_cargo[vk] as Dictionary).duplicate(true)
		var items_d: Dictionary = (ent["items"] as Dictionary).duplicate()
		var left_v := vh - take_v
		if left_v <= 0:
			items_d.erase(item_id)
		else:
			items_d[item_id] = left_v
		if items_d.is_empty():
			save.vehicle_cargo.erase(vk)
		else:
			ent["items"] = items_d
			if ent.get("inbound_items") is Dictionary:
				var ii: Dictionary = (ent["inbound_items"] as Dictionary).duplicate()
				if ii.has(item_id):
					var ki := mini(int(ii[item_id]), left_v)
					if ki <= 0:
						ii.erase(item_id)
					else:
						ii[item_id] = ki
				ent["inbound_items"] = ii
				if ii.is_empty():
					ent["inbound_hub"] = ""
			save.vehicle_cargo[vk] = ent
		save.sync_regional_mirror()
		rem -= take_v
	return rem == 0

static func _maybe_settle_charter_job(save, clock: float) -> String:
	var st := ensure_state(save)
	if not is_charter_realized(save):
		return ""
	var jobs: Array = st["early_jobs_done"]
	if "charter_first_shipment" in jobs:
		return ""
	jobs.append("charter_first_shipment")
	_award_survey_payout(save, "lb_job_charter_first_shipment", "Lanternmouth Harbour Charter Commission", {"charter_shipment": 1}, CHARTER_FIRST_SHIPMENT_PAY, clock)
	return " · Charter Commission bonus +%d scrip!" % CHARTER_FIRST_SHIPMENT_PAY

static func execute_trade_order(save, order_id: String, clock := 150.0) -> Dictionary:
	if save == null or not TRADE_ORDERS.has(order_id):
		return {"ok": false, "reason": "Unknown Lanternmouth trade order."}
	if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return {"ok": false, "reason": "Claim Lanternmouth Bay before trading at the Harbour Desk."}
	if is_raid_blockaded(save):
		return {"ok": false, "reason": "Lanternmouth Harbour blockaded by Corsairs — mend with Tier-1 kit or clear raiders first!"}
	var rem_lim := trade_order_remaining(save, order_id)
	if rem_lim <= 0:
		return {"ok": false, "reason": "Shift quota filled for %s — wait for next shift rollover." % str((TRADE_ORDERS[order_id] as Dictionary)["label"])}
	var sp: Dictionary = TRADE_ORDERS[order_id] as Dictionary
	var kind := str(sp["kind"])
	var item := str(sp["item"])
	var qty := int(sp["qty"])
	var price := trade_order_price(save, order_id)
	var st := ensure_state(save)
	var stc: Dictionary = st["shift_trade_counts"] as Dictionary
	BayEngineering.sync_frontier_sites(save)
	var fsid := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)

	if kind == "export":
		if not _debit_local_export(save, item, qty):
			return {"ok": false, "reason": "Need %d %s in Lanternmouth Staging Rack / docked craft (have %d)." % [qty, item.capitalize().replace("_", " "), _available_local_stock(save, item)]}
		var op_id := "lm_export:%s:%d" % [order_id, int(save.next_lot_id)]
		save.next_lot_id = int(save.next_lot_id) + 1
		save.trade_income += price
		save.scrip += price
		save.record_receipt("lanternmouth", str(sp["buyer"]), {item: qty}, price, clock, op_id)
		save.record_completed_op(op_id, {"ok": true, "gross": price, "hub": "lanternmouth"})
		stc[order_id] = mini(12, int(stc.get(order_id, 0)) + 1)
		var zid := str(sp["zone"])
		var zdict: Dictionary = st["zones"] as Dictionary
		if zdict.has(zid):
			(zdict[zid] as Dictionary)["exports"] = mini(99999, int((zdict[zid] as Dictionary).get("exports", 0)) + qty)
		if bool(sp.get("quarry_export", false)):
			st["quarry_stock_exported"] = mini(99999, int(st.get("quarry_stock_exported", 0)) + qty)
		_record_lm_frontier_freight(save, qty)
		reconcile_harbour_stage(save)
		var bonus_txt := _maybe_settle_charter_job(save, clock)
		return {
			"ok": true,
			"kind": "export",
			"order_id": order_id,
			"gross": price,
			"msg": "%s settled with %s (+%d scrip · %d left this shift)%s" % [str(sp["label"]), str(sp["buyer"]), price, trade_order_remaining(save, order_id), bonus_txt],
		}

	# Import order: spends real scrip to deliver shortages physically into Lanternmouth's local Staging Rack (or fuel_drums)!
	if int(save.scrip) < price:
		return {"ok": false, "reason": "Need %d scrip to %s (have %d)." % [price, str(sp["label"]), int(save.scrip)]}
	if item == "fuel_drums":
		if int(save.fuel_drums) + qty > FUEL_DRUM_CAP:
			return {"ok": false, "reason": "Fuel Drum storage full (%d/%d)." % [int(save.fuel_drums), FUEL_DRUM_CAP]}
		save.scrip -= price
		save.fuel_drums = mini(FUEL_DRUM_CAP, int(save.fuel_drums) + qty)
	else:
		if not BayEngineering.can_refund_to_rack(save, fsid, {item: qty}):
			return {"ok": false, "reason": "Lanternmouth Staging Rack full (%d/%d) — clear rack space before importing." % [BayEngineering.rack_total_count(save, fsid), BayEngineering.RACK_CAP]}
		save.scrip -= price
		BayEngineering.deposit_crate_to_rack(save, fsid, item, qty)
	stc[order_id] = mini(12, int(stc.get(order_id, 0)) + 1)
	return {
		"ok": true,
		"kind": "import",
		"order_id": order_id,
		"cost": price,
		"msg": "%s delivered by %s (-%d scrip · %d left this shift)." % [str(sp["label"]), str(sp["buyer"]), price, trade_order_remaining(save, order_id)],
	}

## Called by BaySkyHarbour when a CSS Sovereign Dawn Bulk Charter settles from frontier:chunk_-6_1!
static func record_bulk_charter_export(save, items: Dictionary, clock := 150.0) -> void:
	if save == null or not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return
	var st := ensure_state(save)
	var zdict: Dictionary = st["zones"] as Dictionary
	var q_add := 0
	var s_add := 0
	var i_add := 0
	for k in items:
		var q := maxi(0, int(items[k]))
		var ks := str(k)
		if ks in ["volcanic_ore", "ingot_metal", "scrap"]:
			q_add += q
		elif ks in ["driftwood", "planks", "rope", "fish_baskets"]:
			s_add += q
		else:
			i_add += q
	if q_add > 0:
		st["quarry_stock_exported"] = mini(99999, int(st.get("quarry_stock_exported", 0)) + q_add)
		(zdict["west_quarry"] as Dictionary)["exports"] = mini(99999, int((zdict["west_quarry"] as Dictionary).get("exports", 0)) + q_add)
	if s_add > 0:
		(zdict["south_beaches"] as Dictionary)["exports"] = mini(99999, int((zdict["south_beaches"] as Dictionary).get("exports", 0)) + s_add)
	if i_add > 0:
		(zdict["inner_bay"] as Dictionary)["exports"] = mini(99999, int((zdict["inner_bay"] as Dictionary).get("exports", 0)) + i_add)
	reconcile_harbour_stage(save)
	_maybe_settle_charter_job(save, clock)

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
	if reconcile_harbour_stage(save):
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
	var hstg := harbour_stage(save) if claimed else 0
	var status_tag := ("BEACHES %d/3" % b_cnt)
	if claimed:
		if is_raid_blockaded(save):
			status_tag = "STAGE %d · BLOCKADED" % hstg
		elif is_charter_realized(save):
			var c_lbl := "IRONWORKS" if active_charter_path(save) == "quarry_foundry" else "MARITIME GUILD"
			status_tag = "STAGE %d · %s" % [hstg, c_lbl]
		else:
			status_tag = "HARBOUR · STAGE %d" % hstg if hstg > 0 else "HARBOUR"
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
	var j_arr: Array = st["early_jobs_done"] as Array
	var j_cnt := 0
	for ej in ["survey_headlands", "relight_watchfire", "chart_three_beaches"]:
		if ej in j_arr:
			j_cnt += 1
	var claimed: bool = save != null and (LanternmouthTerrain.CHUNK_ID in save.frontier_claims)
	var c_tag := "CLAIMED · STG %d" % harbour_stage(save) if claimed else "WILD"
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

	# Track departure > 1,800 m for return-voyage counter & Charter Transformation (LB-4/LB-5!)
	if bool(st["discovered"]):
		if d_center > 1800.0:
			_away_from_lm = true
		elif _away_from_lm and d_center <= LanternmouthTerrain.SURVEY_RADIUS_M:
			_away_from_lm = false
			var was_realized := is_charter_realized(save)
			st["visits_completed"] = mini(99999, int(st.get("visits_completed", 0)) + 1)
			reconcile_harbour_stage(save)
			out["save_dirty"] = true
			if not was_realized and is_charter_realized(save):
				var cp_r := active_charter_path(save)
				var is_qf := (cp_r == "quarry_foundry")
				var cname := "Ochre Ironworks & Smelter Annex" if is_qf else "Cedarstrand Boatwright & Maritime Guild"
				(out["events"] as Array[String]).append("Return Voyage: %s has transformed Lantern Basin!" % cname)
				var r_line := ("Welcome back to Lanternmouth! While you were out across the Archipelago, the %s built out the quay — check the new smelter & trade rates!" % cname) if is_qf else ("Welcome back to Lanternmouth! While you were out across the Archipelago, the %s raised the boatwright shed, drying racks and fishing fleet!" % cname)
				out["radio"] = {
					"speaker": "ada" if is_qf else "jack",
					"loc": "LANTERNMOUTH BAY · RETURN VOYAGE",
					"line": r_line,
				}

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
			var wf_bill := {"scrap": BEACON_COST_SCRAP, "fuel_drums": BEACON_COST_FUEL}
			var has_mat := BayEngineering.can_afford_expedition(save, wfp, wf_bill, 165.0)
			var verb := "Relight Watchfire Head Beacon (1 Scrap, 1 Fuel Drum · +%d scrip)" % RELIGHT_WATCHFIRE_PAY if has_mat else "Watchfire Beacon (Need 1 Scrap & 1 Fuel Drum · check Narrows Buoy / Galewatch)"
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

		# 5) LB-4 · Lantern Basin Harbour Trade & Charter Desk (opens interactive desk panel once Inner Bay anchor is surveyed!)
		if "inner_bay" in surv:
			var dw := harbour_desk_world_pos()
			var dreach := 6.5 if mode == "foot" else 26.0
			var dd := pos.distance_to(dw)
			if dd <= dreach and dd < best_d:
				var desk_verb := "Lantern Basin Desk (Blockaded)" if is_raid_blockaded(save) else "Harbour Trade & Charter Desk"
				best_d = dd
				best = {
					"kind": "harbour_desk",
					"id": "open_harbour_desk",
					"pos": dw,
					"distance": dd,
					"verb": desk_verb,
					"can_do": true,
				}
	return best

static func _best_ready_export_order(save) -> String:
	var best_id := ""
	var best_pay := -1
	for oid in TRADE_ORDER_IDS:
		var sp: Dictionary = TRADE_ORDERS[oid] as Dictionary
		if str(sp["kind"]) != "export":
			continue
		if trade_order_remaining(save, oid) <= 0:
			continue
		if _available_local_stock(save, str(sp["item"])) >= int(sp["qty"]):
			var pay := trade_order_price(save, oid)
			if pay > best_pay:
				best_pay = pay
				best_id = oid
	return best_id

func interact_f(pos: Vector3, mode: String, save, clock: float, lm_node: Node3D = null) -> Dictionary:
	var target := nearest_interactable(pos, mode, save)
	if target.is_empty():
		return {}
	var st := ensure_state(save)
	var kind := str(target["kind"])

	if kind == "watchfire_beacon":
		if bool(st["beacon_lit"]):
			return {"ok": false, "reason": "Watchfire Head Beacon is already burning bright."}
		var wf_bill := {"scrap": BEACON_COST_SCRAP, "fuel_drums": BEACON_COST_FUEL}
		if not BayEngineering.can_afford_expedition(save, watchfire_world_pos(), wf_bill, 165.0):
			return {"ok": false, "reason": "Need 1 Scrap and 1 Fuel Drum (aboard nearby craft/skiff or stores) to relight Watchfire Head Beacon."}
		BayEngineering.debit_expedition_cost(save, watchfire_world_pos(), wf_bill, 165.0)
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

	if kind == "harbour_desk":
		return {
			"ok": true,
			"kind": "open_harbour_desk",
			"msg": "Opened Lantern Basin Harbour Trade & Charter Desk.",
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
		_harbour_desk_root = null
		_harbour_desk_label = null
		_stage1_root = null
		_stage2_root = null
		_stage3_root = null
		_charter_quarry_root = null
		_charter_timber_root = null
		_moored_craft.clear()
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
		var is_s := str(zid) in surv
		var is_cm := bool((zdict.get(zid, {}) as Dictionary).get("commissioned", false))
		var an := _anchor_nodes[zid] as Node3D
		if an != null and is_instance_valid(an):
			an.visible = is_lm_claimed and not is_cm
		var am := _anchor_mats.get(zid) as StandardMaterial3D
		if am != null:
			var acol := Color("#ffd166") if is_cm else (Color("#5ef2c8") if is_s else Color("#e07c4a"))
			am.albedo_color = acol
			am.emission = acol
			am.emission_energy_multiplier = 2.0 if is_cm else (1.4 if is_s else 0.9)

	var wq_comm := bool((zdict.get("west_quarry", {}) as Dictionary).get("commissioned", false))
	var ib_comm := bool((zdict.get("inner_bay", {}) as Dictionary).get("commissioned", false))
	var blockaded := is_raid_blockaded(save)
	if _quarry_derrick != null and is_instance_valid(_quarry_derrick):
		_quarry_derrick.visible = is_lm_claimed and (("west_quarry" in surv) or wq_comm)
		if _quarry_rotor != null and is_instance_valid(_quarry_rotor) and wq_comm and not blockaded and dt > 0.0:
			_quarry_rotor.rotation.x = wrapf(_quarry_rotor.rotation.x + dt * 2.4, -PI, PI)
	if _shipyard_slip != null and is_instance_valid(_shipyard_slip):
		_shipyard_slip.visible = is_lm_claimed and ib_comm
		if _shipyard_rotor != null and is_instance_valid(_shipyard_rotor) and ib_comm and not blockaded and dt > 0.0:
			_shipyard_rotor.rotation.x = wrapf(_shipyard_rotor.rotation.x + dt * 2.0, -PI, PI)
	if _south_dep_root != null and is_instance_valid(_south_dep_root):
		_south_dep_root.visible = is_lm_claimed

	# LB-4: Visible Settlement Stages (0..3) & Return-Voyage Harbour Charter Transformation!
	var hstg := harbour_stage(save) if is_lm_claimed else 0
	var cpath := active_charter_path(save)
	var crealized := is_charter_realized(save)
	if _harbour_desk_root != null and is_instance_valid(_harbour_desk_root):
		_harbour_desk_root.visible = is_lm_claimed
		if _harbour_desk_label != null and is_instance_valid(_harbour_desk_label):
			var c_str := "CHARTER: UNDECIDED"
			if cpath == "quarry_foundry":
				c_str = "OCHRE IRONWORKS" if crealized else "OCHRE IRONWORKS (RETURN TO BUILD)"
			elif cpath == "timber_fishery":
				c_str = "CEDARSTRAND GUILD" if crealized else "CEDARSTRAND GUILD (RETURN TO BUILD)"
			if blockaded:
				_harbour_desk_label.text = "LANTERN BASIN DESK · BLOCKADED\nMEND HARBOUR WITH TIER-1 KIT"
				(_harbour_desk_label as WorldSign).set_sign_color(Color("#ff8866"))
			elif not ("inner_bay" in surv):
				_harbour_desk_label.text = "LANTERN BASIN HARBOUR DESK\nSURVEY INNER BAY ANCHOR [F] TO OPEN"
				(_harbour_desk_label as WorldSign).set_sign_color(Color("#ffd180"))
			else:
				_harbour_desk_label.text = "LANTERN BASIN HARBOUR · STAGE %d\n%s · [F] TRADE" % [hstg, c_str]
				(_harbour_desk_label as WorldSign).set_sign_color(Color("#ffe394"))
	if _stage1_root != null and is_instance_valid(_stage1_root):
		_stage1_root.visible = is_lm_claimed and hstg >= 1
	if _stage2_root != null and is_instance_valid(_stage2_root):
		_stage2_root.visible = is_lm_claimed and hstg >= 2
	if _stage3_root != null and is_instance_valid(_stage3_root):
		_stage3_root.visible = is_lm_claimed and hstg >= 3
	if _charter_quarry_root != null and is_instance_valid(_charter_quarry_root):
		_charter_quarry_root.visible = is_lm_claimed and crealized and cpath == "quarry_foundry"
	if _charter_timber_root != null and is_instance_valid(_charter_timber_root):
		_charter_timber_root.visible = is_lm_claimed and crealized and cpath == "timber_fishery"

	# Animate moored visiting craft gently riding sheltered Lantern Basin swell!
	for mc in _moored_craft:
		var mnd := mc.get("node") as Node3D
		if mnd == null or not is_instance_valid(mnd) or not mnd.is_visible_in_tree():
			continue
		var bp: Vector3 = mc["base_pos"] as Vector3
		var ph: float = float(mc["phase"])
		var wpos := LanternmouthTerrain.local_to_world(bp)
		var wy := OceanSwell.height_at(Vector2(wpos.x, wpos.z), clock)
		mnd.position = Vector3(bp.x, bp.y + wy * 0.55, bp.z)
		mnd.rotation.z = sin(clock * 1.15 + ph) * 0.032
		mnd.rotation.x = cos(clock * 0.92 + ph * 1.3) * 0.022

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
		var albl := WorldSign.new()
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
		var dlbl := WorldSign.new()
		dlbl.text = str(dspec["label"])
		dlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dlbl.font_size = 18
		dlbl.pixel_size = 0.0068
		dlbl.modulate = Color("#98f0d0")
		dlbl.outline_modulate = Color("#181512")
		dlbl.outline_size = 6
		dlbl.position = Vector3(0.0, 2.35, 0.0)
		dnode.add_child(dlbl)

	# 5) LB-4 · Harbour Trade & Charter Desk + Stage 1..3 Living Settlement + Return-Voyage Charter Architecture!
	_mount_living_harbour_layers(root, wood_m, brass_m)
	return root

func _place_grounded_glb(parent: Node3D, glb_path: String, node_name: String, local_xz: Vector3, yaw := 0.0, sc := Vector3.ONE, y_off := -0.04, hx := 1.6, hz := 1.4) -> Node3D:
	var inst := LanternmouthTerrain._instantiate_prop_glb(glb_path)
	if inst == null:
		return null
	# Seat at min(center, 4 rotated footprint corners) so ZERO corners hover above sloped sandstone terrain!
	var min_y := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(local_xz))
	var cy := cos(yaw)
	var sy := sin(yaw)
	for dx in [-hx, hx]:
		for dz in [-hz, hz]:
			var cx := local_xz.x + float(dx) * cy + float(dz) * sy
			var cz := local_xz.z - float(dx) * sy + float(dz) * cy
			var ch := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(Vector3(cx, 0.0, cz)))
			min_y = minf(min_y, ch)
	inst.name = node_name
	inst.position = Vector3(local_xz.x, min_y + y_off, local_xz.z)
	inst.rotation.y = yaw
	inst.scale = sc
	LanternmouthTerrain._tag_prop_lod(inst, 1800.0)
	parent.add_child(inst)
	return inst

func _place_moored_glb(parent: Node3D, glb_path: String, node_name: String, local_pos: Vector3, yaw := 0.0, sc := Vector3.ONE, phase := 0.0) -> Node3D:
	var inst := LanternmouthTerrain._instantiate_prop_glb(glb_path)
	if inst == null:
		return null
	inst.name = node_name
	inst.position = local_pos
	inst.rotation.y = yaw
	inst.scale = sc
	LanternmouthTerrain._tag_prop_lod(inst, 1800.0)
	parent.add_child(inst)
	_moored_craft.append({"node": inst, "base_pos": local_pos, "base_yaw": yaw, "phase": phase})
	return inst

func _mount_living_harbour_layers(root: Node3D, wood_m: StandardMaterial3D, brass_m: StandardMaterial3D) -> void:
	var amber_em := StandardMaterial3D.new()
	amber_em.albedo_color = Palette.AMBER_GLOW
	amber_em.emission_enabled = true
	amber_em.emission = Palette.AMBER_GLOW
	amber_em.emission_energy_multiplier = 2.4
	amber_em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var forge_em := StandardMaterial3D.new()
	forge_em.albedo_color = Color("#ff7b36")
	forge_em.emission_enabled = true
	forge_em.emission = Color("#ff6a24")
	forge_em.emission_energy_multiplier = 2.8
	forge_em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var guild_em := StandardMaterial3D.new()
	guild_em.albedo_color = Color("#46d9b4")
	guild_em.emission_enabled = true
	guild_em.emission = Color("#46d9b4")
	guild_em.emission_energy_multiplier = 1.6
	guild_em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Harbour Trade & Charter Desk at verified flat shore bench (84.2, 0.98, -122.4; 0 overlaps, spread 0.39 m)
	_harbour_desk_root = Node3D.new()
	_harbour_desk_root.name = "LanternmouthHarbourDesk"
	_harbour_desk_root.visible = false
	root.add_child(_harbour_desk_root)
	var desk_gy := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(HARBOUR_DESK_LOCAL))
	var desk_min_y := desk_gy
	for ddx in [-1.35, 1.35]:
		for ddz in [-0.65, 0.65]:
			desk_min_y = minf(desk_min_y, LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(HARBOUR_DESK_LOCAL + Vector3(float(ddx), 0.0, float(ddz)))))
	_harbour_desk_root.position = Vector3(HARBOUR_DESK_LOCAL.x, desk_min_y, HARBOUR_DESK_LOCAL.z)
	var desk_glb := LanternmouthTerrain._instantiate_prop_glb(GLB_CHART_BOARD)
	if desk_glb != null:
		desk_glb.name = "HarbourCharterBoardGLB"
		desk_glb.position = Vector3(0.0, -0.04, 0.0)
		desk_glb.rotation.y = 0.15
		LanternmouthTerrain._tag_prop_lod(desk_glb, 1600.0)
		_harbour_desk_root.add_child(desk_glb)
	_harbour_desk_label = WorldSign.new()
	_harbour_desk_label.visibility_range_end = 80.0
	_harbour_desk_label.name = "HarbourDeskSign"
	_harbour_desk_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_harbour_desk_label.font_size = 20
	_harbour_desk_label.pixel_size = 0.0068
	_harbour_desk_label.modulate = Color("#ffe394")
	_harbour_desk_label.outline_modulate = Color("#181512")
	_harbour_desk_label.outline_size = 6
	_harbour_desk_label.visibility_range_end = 42.0
	_harbour_desk_label.position = Vector3(0.0, 3.25, 0.0)
	_harbour_desk_label.text = "LANTERN BASIN HARBOUR · STAGE 0\nCHARTER: UNDECIDED · [F] TRADE"
	_harbour_desk_root.add_child(_harbour_desk_label)

	# Stage 1: Commissioned Landing — Dock Lantern Posts & Moored Coastal Supply Skiff!
	_stage1_root = Node3D.new()
	_stage1_root.name = "LanternmouthStage1"
	_stage1_root.visible = false
	root.add_child(_stage1_root)
	var post_cyl := CylinderMesh.new()
	post_cyl.top_radius = 0.07; post_cyl.bottom_radius = 0.10; post_cyl.height = 3.2; post_cyl.radial_segments = 8
	var globe_m := SphereMesh.new()
	globe_m.radius = 0.24; globe_m.height = 0.48; globe_m.radial_segments = 8; globe_m.rings = 5
	for lp_xy in [Vector3(77.0, 0.0, -122.8), Vector3(86.2, 0.0, -122.4), Vector3(91.0, 0.0, -124.2)]:
		var gy_l := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(lp_xy as Vector3))
		var lpost := Node3D.new()
		lpost.position = Vector3((lp_xy as Vector3).x, gy_l - 0.10, (lp_xy as Vector3).z)
		_stage1_root.add_child(lpost)
		var pmi := MeshInstance3D.new()
		pmi.mesh = post_cyl
		pmi.material_override = wood_m
		pmi.position = Vector3(0.0, 1.6, 0.0)
		lpost.add_child(pmi)
		var gmi := MeshInstance3D.new()
		gmi.mesh = globe_m
		gmi.material_override = amber_em
		gmi.position = Vector3(0.0, 3.25, 0.0)
		lpost.add_child(gmi)
	var s1_light := OmniLight3D.new()
	s1_light.light_color = Palette.AMBER_GLOW
	s1_light.light_energy = 2.6
	s1_light.omni_range = 24.0
	s1_light.position = Vector3(86.0, desk_gy + 3.6, -122.0)
	_stage1_root.add_child(s1_light)
	_place_moored_glb(_stage1_root, GLB_SUPPLY_SKIFF, "Stage1_SupplySkiff", Vector3(64.0, 0.12, -112.0), 0.72, Vector3.ONE, 0.4)

	# Stage 2: Working Industrial Harbour — Grounded Market Stall & Arriving Regional Trader Seaplane (Moth)!
	_stage2_root = Node3D.new()
	_stage2_root.name = "LanternmouthStage2"
	_stage2_root.visible = false
	root.add_child(_stage2_root)
	_place_grounded_glb(_stage2_root, GLB_TERRACED_STALL, "Stage2_MarketStall", Vector3(79.5, 0.0, -122.2), 0.10, Vector3(0.82, 0.82, 0.82), -0.04, 1.38, 1.03)
	_place_moored_glb(_stage2_root, GLB_TRADER_MOTH, "Stage2_TraderMothSeaplane", Vector3(56.0, 0.22, -94.0), -0.82, Vector3(1.0, 1.0, 1.0), 1.9)

	# Stage 3: Thriving Industrial Harbour — Two-Story Lantern Basin Tavern, Cove Promenade Arch, Garlands & Freight Tender!
	_stage3_root = Node3D.new()
	_stage3_root.name = "LanternmouthStage3"
	_stage3_root.visible = false
	root.add_child(_stage3_root)
	_place_grounded_glb(_stage3_root, GLB_TAVERN_HALL, "Stage3_LanternBasinTavern", HARBOUR_TAVERN_LOCAL, 0.15, Vector3(0.78, 0.78, 0.78), -0.04, 2.28, 2.44)
	_place_grounded_glb(_stage3_root, GLB_LANTERN_ARCH, "Stage3_PromenadeLanternArch", Vector3(40.0, 0.0, -144.0), 0.15, Vector3(0.72, 0.72, 0.72), -0.04, 1.80, 0.62)
	_place_moored_glb(_stage3_root, GLB_FREIGHT_BARGE, "Stage3_FreightTenderBarge", Vector3(116.0, 0.16, -112.0), -1.10, Vector3(0.92, 0.92, 0.92), 3.1)
	var tav_gy := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(HARBOUR_TAVERN_LOCAL))
	var tav_light := OmniLight3D.new()
	tav_light.light_color = Color("#ffcb70")
	tav_light.light_energy = 3.8
	tav_light.omni_range = 32.0
	tav_light.position = Vector3(HARBOUR_TAVERN_LOCAL.x, tav_gy + 4.8, HARBOUR_TAVERN_LOCAL.z + 2.5)
	_stage3_root.add_child(tav_light)
	# Overhead amber string lantern garland spanning from Lantern Basin Quay up to Tavern Terrace!
	var g_start := Vector3(84.2, desk_gy + 4.4, -122.4)
	var g_end := Vector3(HARBOUR_TAVERN_LOCAL.x, tav_gy + 4.6, HARBOUR_TAVERN_LOCAL.z)
	for gi in 7:
		var gt := float(gi) / 6.0
		var gp := g_start.lerp(g_end, gt) - Vector3(0.0, sin(gt * PI) * 0.85, 0.0)
		var gbulb := MeshInstance3D.new()
		gbulb.mesh = globe_m
		gbulb.material_override = amber_em
		gbulb.position = gp
		_stage3_root.add_child(gbulb)

	# Return-Voyage Charter A: Ochre Ironworks & Quarry Smelter Annex (visible ONLY on return visit; 0 OBB overlaps, 0 hover!)
	_charter_quarry_root = Node3D.new()
	_charter_quarry_root.name = "LanternmouthCharterQuarryFoundry"
	_charter_quarry_root.visible = false
	root.add_child(_charter_quarry_root)
	_place_grounded_glb(_charter_quarry_root, GLB_FOUNDRY, "CharterQuarry_QuaySmelter", CHARTER_QUAY_LOCAL, 0.20, Vector3(0.85, 0.85, 0.85), -0.04, 1.78, 1.53)
	_place_grounded_glb(_charter_quarry_root, GLB_CHIMNEY, "CharterQuarry_WestSmelterStack", CHARTER_QUARRY_ANNEX_LOCAL, 1.25, Vector3(1.0, 1.0, 1.0), -0.04, 1.26, 1.26)
	_place_grounded_glb(_charter_quarry_root, GLB_ORE_HOPPER, "CharterQuarry_WestOreHopper", Vector3(44.0, 0.0, -130.5), 1.25, Vector3(0.95, 0.95, 0.95), -0.04, 1.35, 1.55)
	_place_grounded_glb(_charter_quarry_root, GLB_WAREHOUSE, "CharterQuarry_WestOreWarehouse", Vector3(33.0, 0.0, -143.0), 0.15, Vector3(0.88, 0.88, 0.88), -0.04, 2.40, 2.40)
	var cq_gy := LanternmouthTerrain.raw_floor_at(LanternmouthTerrain.local_to_world(CHARTER_QUAY_LOCAL))
	var brazier := MeshInstance3D.new()
	var br_m := SphereMesh.new()
	br_m.radius = 0.52; br_m.height = 0.72; br_m.radial_segments = 10; br_m.rings = 6
	brazier.mesh = br_m
	brazier.material_override = forge_em
	brazier.position = Vector3(CHARTER_QUAY_LOCAL.x, cq_gy + 2.4, CHARTER_QUAY_LOCAL.z + 1.8)
	_charter_quarry_root.add_child(brazier)
	var q_light := OmniLight3D.new()
	q_light.light_color = Color("#ff7e3a")
	q_light.light_energy = 3.5
	q_light.omni_range = 28.0
	q_light.position = brazier.position + Vector3(0.0, 0.8, 0.0)
	_charter_quarry_root.add_child(q_light)
	var q_sign := WorldSign.new()
	q_sign.text = "OCHRE IRONWORKS · QUARRY CHARTER"
	q_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	q_sign.font_size = 20
	q_sign.pixel_size = 0.0070
	q_sign.modulate = Color("#ffb670")
	q_sign.outline_modulate = Color("#181512")
	q_sign.outline_size = 6
	q_sign.visibility_range_end = 42.0
	q_sign.position = Vector3(CHARTER_QUAY_LOCAL.x, cq_gy + 5.2, CHARTER_QUAY_LOCAL.z)
	_charter_quarry_root.add_child(q_sign)

	# Return-Voyage Charter B: Cedarstrand Maritime & Fishery Guild (visible ONLY on return visit; 0 OBB overlaps, 0 hover!)
	_charter_timber_root = Node3D.new()
	_charter_timber_root.name = "LanternmouthCharterTimberFishery"
	_charter_timber_root.visible = false
	root.add_child(_charter_timber_root)
	_place_grounded_glb(_charter_timber_root, GLB_SAWMILL, "CharterTimber_QuaySawmillYard", CHARTER_QUAY_LOCAL, 0.20, Vector3(0.85, 0.85, 0.85), -0.04, 1.98, 1.63)
	_place_grounded_glb(_charter_timber_root, GLB_SAWMILL, "CharterTimber_EastBoatwrightShed", CHARTER_TIMBER_ANNEX_LOCAL, -0.55, Vector3(0.85, 0.85, 0.85), -0.04, 1.98, 1.63)
	_place_grounded_glb(_charter_timber_root, GLB_CANOE_RACK, "CharterTimber_EastCanoeRack", Vector3(104.0, 0.0, -92.0), -0.25, Vector3(0.72, 0.72, 0.72), -0.04, 2.25, 1.55)
	_place_grounded_glb(_charter_timber_root, GLB_DRYING_FRAME, "CharterTimber_EastDryingFrame", Vector3(112.0, 0.0, -88.2), -0.55, Vector3(0.68, 0.68, 0.68), -0.04, 2.90, 0.85)
	_place_moored_glb(_charter_timber_root, GLB_FISH_BOAT, "CharterTimber_FishingDoryA", Vector3(92.0, 0.14, -108.0), -0.45, Vector3.ONE, 2.4)
	_place_moored_glb(_charter_timber_root, GLB_SUPPLY_SKIFF, "CharterTimber_FishingDoryB", Vector3(104.0, 0.14, -105.0), -0.75, Vector3.ONE, 4.1)
	var t_beacon := MeshInstance3D.new()
	t_beacon.mesh = globe_m
	t_beacon.material_override = guild_em
	t_beacon.position = Vector3(CHARTER_QUAY_LOCAL.x, cq_gy + 3.4, CHARTER_QUAY_LOCAL.z + 1.4)
	_charter_timber_root.add_child(t_beacon)
	var t_light := OmniLight3D.new()
	t_light.light_color = Color("#58f0c8")
	t_light.light_energy = 3.2
	t_light.omni_range = 26.0
	t_light.position = t_beacon.position + Vector3(0.0, 0.6, 0.0)
	_charter_timber_root.add_child(t_light)
	var t_sign := WorldSign.new()
	t_sign.text = "CEDARSTRAND GUILD · MARITIME CHARTER"
	t_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	t_sign.font_size = 20
	t_sign.pixel_size = 0.0070
	t_sign.modulate = Color("#88f4d4")
	t_sign.outline_modulate = Color("#181512")
	t_sign.visibility_range_end = 42.0
	t_sign.outline_size = 6
	t_sign.position = Vector3(CHARTER_QUAY_LOCAL.x, cq_gy + 5.2, CHARTER_QUAY_LOCAL.z)
	_charter_timber_root.add_child(t_sign)
