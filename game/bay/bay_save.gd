extends RefCounted
## Harbour-builder save format `slipway-bay` v1 (`user://slipway-bay-v1.json`).
## Strictly validated: any wrong type, non-finite number, out-of-range position, unknown tier,
## negative resource or scrip not backed by visitor trade income rejects the whole file, and a
## rejected file is never overwritten (the game boots fresh with saving blocked instead).
## Writes go to a temporary file that is validated and then renamed over the real save.

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Flight = preload("res://game/flight.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")

const FORMAT := "slipway-bay"
const VERSION := 1
const DEFAULT_PATH := "user://slipway-bay-v1.json"
const TIERS := ["derelict_cove", "fishing_slip", "seaplane_wharf", "trading_port", "sky_harbour"]
const RESOURCES := ["driftwood", "scrap", "brass", "planks", "rope", "fittings", "caldera_silk", "volcanic_ore"]
const CRAFT_IDS := ["albatross", "moth", "gannet", "sovereign"]
const CREW_JOBS := ["rigging", "salvage", "mechanic", "gunner"]
const CARRIER_UPGRADES := ["broadsides", "hangar_crane"]
const WORLD_LIMIT := 12000.0

var clock := 150.0
var mode := "foot"          # "foot", "boat", or "craft"
var foot_pos := Vector3.ZERO
var foot_yaw := 0.0
var tool_slot := 0          # 0 = Hammer, 1 = Hook, 2 = Lantern
var cable_spools := 0       # Crafted haul spools (P3/P4)
var skiff := {}             # BaySkiff snapshot {"x", "z", "yaw", "cargo"}
var craft_id := "albatross"
var owned_craft: Array[String] = ["albatross"]
var craft := {}             # Flight.snapshot() of the seaplane, wherever it is
var tier := "derelict_cove"
var resources := {}
var salvage_spent: Dictionary = {}  # hand-harvested charges by stable beach pile ID
var regional_loads: Dictionary = {}  # one specialty consignment per vehicle, by source hub
var scrip := 0
var trade_income := 0       # lifetime scrip earned from visitor trades (scrip can never exceed it)
var pieces: Array = []      # placed kit pieces (P2+)
var rig_links: Array = []   # rigging haul cableways (P4+)
var node_buffers: Dictionary = {}  # persisted discrete logistics node crate buffers (D2+)
var terrain_stamps: Array = []     # persisted authored TerrainStamp landforms (D4+)
var unlocked_blueprints: Array[String] = []
var claimed_outposts: Array[String] = []
var frontier_claims: Array[String] = []
var frontier_wrecks_looted: Array[String] = []
var frontier_havens_cleared: Array[String] = []
var residents: Array = []   # hired dock crew (P5+)
var supply_routes: Array = [] # AI pilot supply runs (P8+)
var carrier_upgrades: Array[String] = [] # Persisted CSS Sovereign Dawn refits (E2+)
var sky_harbour_docked := false
var peaceful_harbour := false

func _init() -> void:
	for r in RESOURCES:
		resources[r] = 0

func record() -> Dictionary:
	return {
		"format": FORMAT,
		"version": VERSION,
		"clock": clock,
		"mode": mode,
		"foot": {"pos": [foot_pos.x, foot_pos.y, foot_pos.z], "yaw": foot_yaw, "tool_slot": tool_slot},
		"skiff": skiff.duplicate(true),
		"craft_id": craft_id,
		"owned_craft": owned_craft.duplicate(),
		"craft": craft.duplicate(true),
		"bay": {
			"tier": tier,
			"resources": resources.duplicate(),
			"salvage_spent": salvage_spent.duplicate(),
			"regional_loads": regional_loads.duplicate(),
			"scrip": scrip,
			"trade_income": trade_income,
			"cable_spools": cable_spools,
			"pieces": pieces.duplicate(true),
			"rig_links": rig_links.duplicate(true),
			"node_buffers": node_buffers.duplicate(true),
			"terrain_stamps": terrain_stamps.duplicate(true),
			"unlocked_blueprints": unlocked_blueprints.duplicate(),
			"claimed_outposts": claimed_outposts.duplicate(),
			"frontier_claims": frontier_claims.duplicate(),
			"frontier_wrecks_looted": frontier_wrecks_looted.duplicate(),
			"frontier_havens_cleared": frontier_havens_cleared.duplicate(),
			"residents": residents.duplicate(true),
			"supply_routes": supply_routes.duplicate(true),
			"carrier_upgrades": carrier_upgrades.duplicate(),
			"sky_harbour_docked": sky_harbour_docked,
		},
		"settings": {"peaceful_harbour": peaceful_harbour},
	}

static func _is_num(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v))

static func _is_whole(v: Variant) -> bool:
	return _is_num(v) and float(v) == floorf(float(v))

static func _vec3(v: Variant) -> Variant:
	if not v is Array or (v as Array).size() != 3:
		return null
	for c in v:
		if not _is_num(c):
			return null
	var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
	if absf(p.x) > WORLD_LIMIT or absf(p.z) > WORLD_LIMIT or p.y < -5.0 or p.y > 900.0:
		return null
	return p

## Validates `data` completely before touching any field. Returns true and applies it on success.
func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var d: Dictionary = data
	if d.get("format") != FORMAT or not _is_whole(d.get("version")) or int(d["version"]) != VERSION:
		return false
	if not _is_num(d.get("clock")) or float(d["clock"]) < 0.0:
		return false
	if not d.get("mode") in ["foot", "boat", "craft"]:
		return false
	var foot: Variant = d.get("foot")
	if not foot is Dictionary or not _is_num((foot as Dictionary).get("yaw")):
		return false
	var fp: Variant = _vec3((foot as Dictionary).get("pos"))
	if fp == null:
		return false
	var ts_val := 0
	if (foot as Dictionary).has("tool_slot"):
		var raw_ts: Variant = (foot as Dictionary).get("tool_slot")
		if not _is_whole(raw_ts) or int(raw_ts) < 0 or int(raw_ts) > 2:
			return false
		ts_val = int(raw_ts)
	var sk_val := {}
	if d.has("skiff"):
		var raw_sk: Variant = d.get("skiff")
		if not raw_sk is Dictionary:
			return false
		var sd: Dictionary = raw_sk
		if not sd.is_empty():
			if not _is_num(sd.get("x")) or not _is_num(sd.get("z")) or not _is_num(sd.get("yaw")):
				return false
			if absf(float(sd["x"])) > WORLD_LIMIT or absf(float(sd["z"])) > WORLD_LIMIT:
				return false
			sk_val = {"x": float(sd["x"]), "z": float(sd["z"]), "yaw": wrapf(float(sd["yaw"]), -PI, PI)}
	var owned_val: Array[String] = ["albatross"]
	if d.has("owned_craft"):
		if not d["owned_craft"] is Array:
			return false
		owned_val.clear()
		for oc in d["owned_craft"]:
			if not oc in CRAFT_IDS:
				return false
			if not str(oc) in owned_val:
				owned_val.append(str(oc))
		if owned_val.is_empty():
			owned_val.append("albatross")
	if not d.get("craft_id") in CRAFT_IDS:
		return false
	var craft_v: Variant = d.get("craft")
	if not craft_v is Dictionary:
		return false
	var probe := Flight.new()
	if not probe.restore(craft_v) or _vec3((craft_v as Dictionary).get("pos")) == null:
		return false
	var bay: Variant = d.get("bay")
	if not bay is Dictionary:
		return false
	var b: Dictionary = bay
	if not b.get("tier") in TIERS:
		return false
	var res: Variant = b.get("resources")
	if not res is Dictionary or (res as Dictionary).size() != RESOURCES.size():
		return false
	for r in RESOURCES:
		var amount: Variant = (res as Dictionary).get(r)
		if not _is_whole(amount) or int(amount) < 0 or int(amount) > 99999:
			return false
	var spent: Variant = b.get("salvage_spent", {})
	if not spent is Dictionary:
		return false
	for id in spent:
		var count: Variant = spent[id]
		if not id is String or id.is_empty() or not _is_whole(count) or int(count) < 0 or int(count) > FirstLightBay.SALVAGE_CHARGES:
			return false
	var loads: Variant = b.get("regional_loads", {})
	if not loads is Dictionary:
		return false
	for vehicle in loads:
		if vehicle not in ["skiff", "craft"] or not loads[vehicle] is String:
			return false
		if NeighbourHubs._by_id(loads[vehicle]).is_empty() or (vehicle == "skiff" and sk_val.is_empty()):
			return false
	if not _is_whole(b.get("scrip")) or not _is_whole(b.get("trade_income")):
		return false
	if int(b["scrip"]) < 0 or int(b["trade_income"]) < 0 or int(b["scrip"]) > int(b["trade_income"]):
		return false
	var sp_val := 0
	if b.has("cable_spools"):
		if not _is_whole(b["cable_spools"]) or int(b["cable_spools"]) < 0 or int(b["cable_spools"]) > 999:
			return false
		sp_val = int(b["cable_spools"])
	if not b.get("pieces") is Array:
		return false
	for raw_p in b["pieces"]:
		if not raw_p is Dictionary:
			return false
		var pd: Dictionary = raw_p
		if not pd.get("id") is String or not pd.get("kit_id") is String:
			return false
		var ppos: Variant = _vec3(pd.get("pos"))
		if ppos == null or not _is_num(pd.get("yaw", 0.0)):
			return false
	var rl_val := []
	if b.has("rig_links"):
		if not b["rig_links"] is Array:
			return false
		for raw_l in b["rig_links"]:
			if not raw_l is Dictionary:
				return false
			var ld: Dictionary = raw_l
			if not ld.get("id") is String or not ld.get("from_id") is String or not ld.get("to_id") is String:
				return false
			if str(ld["from_id"]).is_empty() or str(ld["to_id"]).is_empty() or str(ld["from_id"]) == str(ld["to_id"]):
				return false
			var cargo: Variant = ld.get("carrying", "")
			var progress: Variant = ld.get("progress", 0.0)
			if not cargo is String or (cargo != "" and not cargo in RESOURCES) or not _is_num(progress):
				return false
			rl_val.append({
				"id": str(ld["id"]),
				"from_id": str(ld["from_id"]),
				"to_id": str(ld["to_id"]),
				"progress": clampf(float(progress), 0.0, 1.0),
				"carrying": cargo,
			})
	var nb_val: Dictionary = {}
	if b.has("node_buffers"):
		if not b["node_buffers"] is Dictionary:
			return false
		var raw_nb: Dictionary = b["node_buffers"]
		for eid_k in raw_nb:
			if not eid_k is String or str(eid_k).is_empty():
				return false
			var arr_v: Variant = raw_nb[eid_k]
			if not arr_v is Array or (arr_v as Array).size() > 16:
				return false
			var clean_arr: Array[String] = []
			for it in arr_v:
				if not it is String or not str(it) in RESOURCES:
					return false
				clean_arr.append(str(it))
			nb_val[str(eid_k)] = clean_arr
	var stamps_val: Array = []
	if b.has("terrain_stamps"):
		if not b["terrain_stamps"] is Array:
			return false
		var valid_kinds := ["plateau", "sea_stack", "carved_mesa", "sea_arch", "cliff_shelf"]
		for raw_ts in b["terrain_stamps"]:
			if not raw_ts is Dictionary:
				return false
			var td: Dictionary = raw_ts
			if not td.has("id") or not td["id"] is String or str(td["id"]).is_empty():
				return false
			if not td.has("kind") or not td["kind"] is String or not str(td["kind"]) in valid_kinds:
				return false
			if not td.has("pos"):
				return false
			var tp: Variant = _vec3(td["pos"])
			if tp == null:
				return false
			var tp_v: Vector3 = tp as Vector3
			var tyaw := float(td.get("yaw", 0.0))
			var sw := float(td.get("scale_w", 1.0))
			var sh := float(td.get("scale_h", 1.0))
			if is_nan(tyaw) or is_inf(tyaw) or is_nan(sw) or is_inf(sw) or is_nan(sh) or is_inf(sh):
				return false
			if sw < 0.35 or sw > 3.5 or sh < 0.35 or sh > 3.5:
				return false
			stamps_val.append({
				"id": str(td["id"]),
				"kind": str(td["kind"]),
				"pos": [tp_v.x, tp_v.y, tp_v.z],
				"yaw": tyaw,
				"scale_w": sw,
				"scale_h": sh,
			})
	var bp_val: Array[String] = []
	if b.has("unlocked_blueprints"):
		if not b["unlocked_blueprints"] is Array:
			return false
		for raw_bp in b["unlocked_blueprints"]:
			if not raw_bp is String or str(raw_bp).is_empty():
				return false
			bp_val.append(str(raw_bp))
	var op_val: Array[String] = []
	if b.has("claimed_outposts"):
		if not b["claimed_outposts"] is Array:
			return false
		for raw_op in b["claimed_outposts"]:
			if not raw_op is String or str(raw_op).is_empty():
				return false
			op_val.append(str(raw_op))
	var fc_val: Array[String] = []
	if b.has("frontier_claims"):
		if not b["frontier_claims"] is Array:
			return false
		for raw_fc in b["frontier_claims"]:
			if not raw_fc is String or str(raw_fc).is_empty():
				return false
			fc_val.append(str(raw_fc))
	var fw_val: Array[String] = []
	if b.has("frontier_wrecks_looted"):
		if not b["frontier_wrecks_looted"] is Array:
			return false
		for raw_fw in b["frontier_wrecks_looted"]:
			if not raw_fw is String or str(raw_fw).is_empty():
				return false
			fw_val.append(str(raw_fw))
	var fh_val: Array[String] = []
	if b.has("frontier_havens_cleared"):
		if not b["frontier_havens_cleared"] is Array:
			return false
		for raw_fh in b["frontier_havens_cleared"]:
			if not raw_fh is String or str(raw_fh).is_empty():
				return false
			fh_val.append(str(raw_fh))
	var res_val: Array = []
	if b.has("residents"):
		if not b["residents"] is Array:
			return false
		for raw_res in b["residents"]:
			if not raw_res is Dictionary:
				return false
			var rd: Dictionary = raw_res
			if not rd.get("id") is String or not rd.get("name") is String or not rd.get("role") is String:
				return false
			var job_s := ""
			if rd.has("job"):
				if not rd["job"] is String or not str(rd["job"]) in CREW_JOBS:
					return false
				job_s = str(rd["job"])
			else:
				var rid := str(rd["id"])
				if rid in ["crew_tomas", "crew_bran"]:
					job_s = "mechanic"
				elif rid in ["crew_kip", "crew_ivo", "crew_nadia"]:
					job_s = "gunner"
				elif rid == "crew_lin":
					job_s = "salvage"
				else:
					job_s = "rigging"
			res_val.append({"id": str(rd["id"]), "name": str(rd["name"]), "role": str(rd["role"]), "job": job_s})
	var sr_val: Array = []
	if b.has("supply_routes"):
		if not b["supply_routes"] is Array:
			return false
		for raw_sr in b["supply_routes"]:
			if not raw_sr is Dictionary:
				return false
			var srd: Dictionary = raw_sr
			if not srd.get("craft_id") in CRAFT_IDS or not srd.get("hub_id") is String:
				return false
			sr_val.append({
				"id": str(srd.get("id", "sr_1")),
				"craft_id": str(srd["craft_id"]),
				"hub_id": str(srd["hub_id"]),
				"progress": clampf(float(srd.get("progress", 0.0)), 0.0, 1.0),
			})
	var cu_val: Array[String] = []
	if b.has("carrier_upgrades"):
		if not b["carrier_upgrades"] is Array:
			return false
		for raw_cu in b["carrier_upgrades"]:
			if not raw_cu is String or not str(raw_cu) in CARRIER_UPGRADES:
				return false
			if not str(raw_cu) in cu_val:
				cu_val.append(str(raw_cu))
	if b.has("sky_harbour_docked") and typeof(b["sky_harbour_docked"]) != TYPE_BOOL:
		return false
	var settings: Variant = d.get("settings")
	if not settings is Dictionary or typeof((settings as Dictionary).get("peaceful_harbour")) != TYPE_BOOL:
		return false
	# Every check passed: apply.
	clock = float(d["clock"])
	mode = str(d["mode"])
	foot_pos = fp
	foot_yaw = wrapf(float((foot as Dictionary)["yaw"]), -PI, PI)
	tool_slot = ts_val
	skiff = sk_val
	craft_id = str(d["craft_id"])
	owned_craft = owned_val
	if not craft_id in owned_craft:
		owned_craft.append(craft_id)
	craft = (craft_v as Dictionary).duplicate(true)
	tier = str(b["tier"])
	for r in RESOURCES:
		resources[r] = int((res as Dictionary)[r])
	salvage_spent = (spent as Dictionary).duplicate()
	regional_loads = (loads as Dictionary).duplicate()
	scrip = int(b["scrip"])
	trade_income = int(b["trade_income"])
	cable_spools = sp_val
	pieces = (b["pieces"] as Array).duplicate(true)
	rig_links = rl_val
	node_buffers = nb_val
	terrain_stamps = stamps_val
	unlocked_blueprints = bp_val
	claimed_outposts = op_val
	frontier_claims = fc_val
	frontier_wrecks_looted = fw_val
	frontier_havens_cleared = fh_val
	residents = res_val
	supply_routes = sr_val
	carrier_upgrades = cu_val
	sky_harbour_docked = bool(b.get("sky_harbour_docked", false))
	peaceful_harbour = bool((settings as Dictionary)["peaceful_harbour"])
	return true

## Loads `path`. Returns "missing", "ok" or "rejected" (a rejected file must not be overwritten).
func load_file(path := DEFAULT_PATH) -> String:
	if not FileAccess.file_exists(path):
		return "missing"
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	return "ok" if restore(parsed) else "rejected"

func save_file(path := DEFAULT_PATH) -> Error:
	var payload := record()
	var check = (get_script() as GDScript).new()
	if not check.restore(JSON.parse_string(JSON.stringify(payload))):
		return ERR_INVALID_DATA
	var tmp := path + ".pending"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
