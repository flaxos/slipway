extends Node3D
## Mechanical Archipelago · Sprint MA-6 · Connected Archipelago Topography, Settlement Growth,
## Regional Industrial Skylines, Animated Landmarks & Urgent Aerial Dispatches.
## Extends NeighbourHubs, BayPower, BayFreight, BaySkycars, BayFleet, BayCivic, BayAmbience & BaySave
## without creating any competing economy or duplicate state.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const RaftLayout = preload("res://game/world/far_lantern_layout.gd")
const AtollReef = preload("res://game/world/atoll_reef.gd")
const SkyClock = preload("res://game/sky_clock.gd")

const VALID_DISTRICTS := ["first_light", "wrens", "kiln", "far_lantern", "atoll", "orlov", "bellwater"]
const LEVEL_NAMES := [
	"Quiet Outpost",
	"Working Landing",
	"Thriving Industrial Port",
	"Connected Archipelago Hub",
]
const BUDGET_MULTS := [1.00, 1.20, 1.45, 1.75]
const CROWD_COUNTS := [0, 1, 2, 4]

const DISTRICT_DISPLAY := {
	"first_light": "First Light Bay",
	"wrens": "Wren's Headland",
	"kiln": "Kiln Bay Caldera",
	"far_lantern": "Far Lantern Rafts",
	"atoll": "Coral Atoll Reef",
	"orlov": "Port Orlov Citadel",
	"bellwater": "Bellwater Quays",
}

const DISTRICT_TOPO_NOTES := {
	"first_light": "Sheltered Cove & Cliff Terrace · Tidal Waterwheels, Inclines & Skycars",
	"wrens": "Waterfall Headland & High Ridge · +25% Waterfall Waterwheel & Ridge Windmills",
	"kiln": "Steep Volcanic Caldera · Geothermal Flume, Steam & Counterweighted Funiculars",
	"far_lantern": "Floating Barge Collective · Tidal Wheels, Transfer Cranes & Heavy Spans",
	"atoll": "Isolated Outer Reef (1.7 km) · Seaplane & Airship Express Voyages",
	"orlov": "Emerald Basin Citadel (2.1 km) · Heavy Seaplane & Sky Harbour Bulk Trade",
	"bellwater": "Northern Strait Port (2.9 km) · Long-Range Airship & Seaplane Tankers",
}

const WATERFALL_FLUMES := [
	{
		"id": "wrens_waterfall_flume",
		"district_id": "wrens",
		"label": "WREN'S WATERFALL FLUME (+25% WATERWHEEL Tq)",
		"pos": Vector3(101.9, WrensLayout.QUAY_Y, -344.9),
		"yaw": 0.0,
	},
	{
		"id": "kiln_geothermal_flume",
		"district_id": "kiln",
		"label": "KILN GEOTHERMAL FLUME (+25% WATERWHEEL Tq)",
		"pos": Vector3(1145.5, KilnLayout.QUAY_Y, -292.4),
		"yaw": 0.0,
	},
]

const LEGACY_STREAM_SITES := [
	Vector3(96.0, 14.0, -356.0),     ## Wren's Grotto upper cliff cascade (MA-2 compat)
	Vector3(1062.0, 24.0, -296.0),   ## Kiln outer geothermal runoff (MA-2 compat)
]

static func high_head_stream_sites() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for spec in WATERFALL_FLUMES:
		out.append(spec["pos"] as Vector3)
	for lsp in LEGACY_STREAM_SITES:
		out.append(lsp as Vector3)
	return out

const URGENT_DISPATCHES := [
	{
		"id": "urgent_atoll_jetty",
		"hub_id": "atoll",
		"district_id": "atoll",
		"label": "Urgent Atoll Reef Jetty Brace (2 Planks + 1 Fitting aboard)",
		"inputs": {"planks": 2, "fittings": 1},
		"scrip": 46,
		"distance_m": 1780.0,
	},
	{
		"id": "urgent_kiln_valve",
		"hub_id": "kiln",
		"district_id": "kiln",
		"label": "Urgent Kiln Caldera Relief Valve (2 Gears aboard)",
		"inputs": {"gears": 2},
		"scrip": 58,
		"distance_m": 1740.0,
	},
	{
		"id": "urgent_raft_hawser",
		"hub_id": "far_lantern",
		"district_id": "far_lantern",
		"label": "Urgent Far Lantern Squall Mooring (2 Rope + 1 Fitting aboard)",
		"inputs": {"rope": 2, "fittings": 1},
		"scrip": 44,
		"distance_m": 1450.0,
	},
	{
		"id": "urgent_orlov_pinion",
		"hub_id": "orlov",
		"district_id": "orlov",
		"label": "Urgent Orlov Citadel Crane Pinion (2 Shafts aboard)",
		"inputs": {"shafts": 2},
		"scrip": 56,
		"distance_m": 2160.0,
	},
	{
		"id": "urgent_bellwater_cable",
		"hub_id": "bellwater",
		"district_id": "bellwater",
		"label": "Urgent Bellwater Strait Hoist Cable (2 Reinforced Cable aboard)",
		"inputs": {"reinforced_cable": 2},
		"scrip": 64,
		"distance_m": 2980.0,
	},
]

var _npr = null
var _allow_lights := true
var _flume_root: Node3D
var _growth_root: Node3D
var _flume_rotors: Array[Node3D] = []
var _district_visuals: Dictionary = {}  ## district_id -> {sign_node, vane, sign_lbl, jewels: Array, stalls: Array, chimney, turbine, crowd: Array, lights: Array}
var _last_sync_sig := ""
var _anim_clock := 0.0
var last_growth_msg := ""

func setup(npr_pipeline, allow_lights := true) -> void:
	_npr = npr_pipeline
	_allow_lights = allow_lights
	_flume_root = Node3D.new()
	_flume_root.name = "RegionalWaterfallFlumes"
	add_child(_flume_root)
	_growth_root = Node3D.new()
	_growth_root.name = "ArchipelagoDistrictGrowth"
	add_child(_growth_root)
	_build_waterfall_flumes()
	_build_district_scaffolds()

static func empty_district_record() -> Dictionary:
	return {
		"level": 0,
		"served_shifts": 0,
		"freight_tons": 0,
		"commutes": 0,
		"stalls_open": 0,
		"last_served_shift": -1,
	}

static func empty_growth_state() -> Dictionary:
	var dists: Dictionary = {}
	for did in VALID_DISTRICTS:
		dists[did] = empty_district_record()
	return {"districts": dists}

static func ensure_save_state(save) -> Dictionary:
	if save == null:
		return empty_growth_state()
	if not (save.archipelago_growth is Dictionary) or not ((save.archipelago_growth as Dictionary).get("districts") is Dictionary):
		save.archipelago_growth = empty_growth_state()
	var dists: Dictionary = (save.archipelago_growth as Dictionary)["districts"]
	for did in VALID_DISTRICTS:
		if not (dists.get(did) is Dictionary):
			dists[did] = empty_district_record()
		else:
			var rec: Dictionary = dists[did]
			for k in ["level", "served_shifts", "freight_tons", "commutes", "stalls_open"]:
				if not rec.has(k):
					rec[k] = 0
			if not rec.has("last_served_shift"):
				rec["last_served_shift"] = -1
	return save.archipelago_growth as Dictionary

static func district_for_hub(hub_id: String) -> String:
	if hub_id in VALID_DISTRICTS:
		return hub_id
	if hub_id == "jacks":
		return "first_light"
	return ""

static func district_for_pos(pos: Vector3) -> String:
	if pos.distance_to(FirstLightBay.CENTER) <= 280.0:
		return "first_light"
	if pos.distance_to(Vector3(96.0, 14.0, -356.0)) <= 260.0:
		return "wrens"
	if pos.distance_to(Vector3(1149.0, 10.0, -261.0)) <= 360.0:
		return "kiln"
	if pos.distance_to(Vector3(-1161.0, 2.74, -568.0)) <= 280.0:
		return "far_lantern"
	if pos.distance_to(AtollReef.ATOLL_CENTER) <= 260.0:
		return "atoll"
	if pos.distance_to(Vector3(-1180.0, 1.0, -1380.0)) <= 320.0:
		return "orlov"
	if pos.distance_to(Vector3(-341.0, 1.0, -2348.0)) <= 320.0:
		return "bellwater"
	return "first_light"

static func compute_level(rec: Dictionary) -> int:
	var sh := int(rec.get("served_shifts", 0))
	var fr := int(rec.get("freight_tons", 0))
	var cm := int(rec.get("commutes", 0))
	if sh >= 3 and (fr >= 16 or (fr >= 10 and cm >= 6)):
		return 3
	if sh >= 2 and (fr >= 8 or cm >= 5):
		return 2
	if sh >= 1 and (fr >= 3 or cm >= 2):
		return 1
	return 0

static func district_level(save, district_or_hub: String) -> int:
	if save == null:
		return 0
	var did := district_for_hub(district_or_hub)
	if did.is_empty():
		return 0
	var ag := ensure_save_state(save)
	var dists: Dictionary = ag["districts"]
	if not dists.has(did):
		return 0
	return clampi(int((dists[did] as Dictionary).get("level", 0)), 0, 3)

static func budget_multiplier(save, hub_id: String) -> float:
	var lvl := district_level(save, hub_id)
	return float(BUDGET_MULTS[clampi(lvl, 0, BUDGET_MULTS.size() - 1)])

static func record_freight(save, district_or_hub: String, tons := 1) -> Dictionary:
	if save == null or tons <= 0:
		return {"ok": false, "leveled_up": false}
	var did := district_for_hub(district_or_hub)
	if did.is_empty():
		return {"ok": false, "leveled_up": false}
	var ag := ensure_save_state(save)
	var rec: Dictionary = (ag["districts"] as Dictionary)[did]
	var prev_lvl := int(rec.get("level", 0))
	rec["freight_tons"] = mini(999999, int(rec.get("freight_tons", 0)) + tons)
	var cur_shift := maxi(0, int(save.shift_index))
	if int(rec.get("last_served_shift", -1)) != cur_shift:
		rec["last_served_shift"] = cur_shift
		rec["served_shifts"] = mini(99999, int(rec.get("served_shifts", 0)) + 1)
	var new_lvl := compute_level(rec)
	rec["level"] = new_lvl
	rec["stalls_open"] = new_lvl
	return {
		"ok": true,
		"district_id": did,
		"prev_level": prev_lvl,
		"level": new_lvl,
		"leveled_up": new_lvl > prev_lvl,
		"msg": "%s grew to Level %d (%s · %d stall%s open, +%.0f%% trade budget)!" % [
			str(DISTRICT_DISPLAY.get(did, did)),
			new_lvl,
			LEVEL_NAMES[new_lvl],
			new_lvl,
			"" if new_lvl == 1 else "s",
			(BUDGET_MULTS[new_lvl] - 1.0) * 100.0,
		] if new_lvl > prev_lvl else "",
	}

static func record_commute(save, district_or_hub: String, count := 1) -> Dictionary:
	if save == null or count <= 0:
		return {"ok": false, "leveled_up": false}
	var did := district_for_hub(district_or_hub)
	if did.is_empty():
		return {"ok": false, "leveled_up": false}
	var ag := ensure_save_state(save)
	var rec: Dictionary = (ag["districts"] as Dictionary)[did]
	var prev_lvl := int(rec.get("level", 0))
	rec["commutes"] = mini(999999, int(rec.get("commutes", 0)) + count)
	var cur_shift := maxi(0, int(save.shift_index))
	if int(rec.get("last_served_shift", -1)) != cur_shift:
		rec["last_served_shift"] = cur_shift
		rec["served_shifts"] = mini(99999, int(rec.get("served_shifts", 0)) + 1)
	var new_lvl := compute_level(rec)
	rec["level"] = new_lvl
	rec["stalls_open"] = new_lvl
	return {
		"ok": true,
		"district_id": did,
		"prev_level": prev_lvl,
		"level": new_lvl,
		"leveled_up": new_lvl > prev_lvl,
		"msg": "%s grew to Level %d (%s · %d stall%s open)!" % [
			str(DISTRICT_DISPLAY.get(did, did)), new_lvl, LEVEL_NAMES[new_lvl], new_lvl, "" if new_lvl == 1 else "s",
		] if new_lvl > prev_lvl else "",
	}

## Topography engineering advice & bonuses for any world position across the archipelago.
static func region_engineering_profile(pos: Vector3) -> Dictionary:
	var did := district_for_pos(pos)
	var water_bonus := 1.0
	var topo_class := "coastal_harbour"
	for sp in high_head_stream_sites():
		if pos.distance_to(sp) <= 18.0:
			water_bonus = 1.25
			topo_class = "geothermal_runoff" if sp.x > 500.0 else "waterfall_stream"
			break
	if water_bonus <= 1.0:
		if pos.y >= 12.0:
			topo_class = "high_ridge"
		elif did == "far_lantern":
			topo_class = "floating_barge_lagoon"
		elif did in ["atoll", "orlov", "bellwater"]:
			topo_class = "isolated_outer_island"
	var wind_bonus := smoothstep(6.0, 24.0, pos.y + 6.45) * 0.25
	return {
		"district_id": did,
		"region_name": str(DISTRICT_DISPLAY.get(did, did)),
		"topo_class": topo_class,
		"water_bonus": water_bonus,
		"wind_bonus": wind_bonus,
		"note": str(DISTRICT_TOPO_NOTES.get(did, "")),
		"requires_aircraft": did in ["atoll", "orlov", "bellwater"] or pos.distance_to(FirstLightBay.CENTER) > 520.0,
	}

static func _is_urgent_fulfilled(save, op_id: String) -> bool:
	if save == null or op_id.is_empty():
		return false
	if (save.completed_ops is Dictionary) and (save.completed_ops as Dictionary).has(op_id):
		return true
	if save.trade_receipts is Array:
		for rraw in (save.trade_receipts as Array):
			if rraw is Dictionary and str((rraw as Dictionary).get("op_id", "")) == op_id:
				return true
	return false

## Deterministic shift-scoped Urgent Island Dispatch (proving Seaplanes & CSS Sovereign Dawn stay uniquely valuable!).
static func active_urgent_dispatch(save, clock := 0.0) -> Dictionary:
	if save == null:
		return {}
	var sh_i := maxi(0, int(save.shift_index))
	var spec: Dictionary = URGENT_DISPATCHES[sh_i % URGENT_DISPATCHES.size()]
	var op_id := "urgent:%s:s%d" % [str(spec["id"]), sh_i]
	var done := _is_urgent_fulfilled(save, op_id)
	return {
		"active": not done,
		"done": done,
		"op_id": op_id,
		"id": str(spec["id"]),
		"hub_id": str(spec["hub_id"]),
		"district_id": str(spec["district_id"]),
		"label": str(spec["label"]),
		"inputs": (spec["inputs"] as Dictionary).duplicate(),
		"scrip": int(spec["scrip"]),
		"distance_m": float(spec["distance_m"]),
		"requires_aircraft": float(spec["distance_m"]) > 520.0,
		"shift_index": sh_i,
		"clock": clock,
	}

## Fulfill an active Urgent Island Dispatch using physical cargo aboard a landed seaplane or airship!
## Strictly refuses remote home-warehouse teleporting & enforces idempotent op_id + trade_receipts parity.
static func fulfill_urgent_dispatch(hub_id: String, vehicle_key: String, save, clock := 0.0) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save loaded."}
	var disp := active_urgent_dispatch(save, clock)
	if disp.is_empty() or str(disp["hub_id"]) != hub_id:
		return {"ok": false, "reason": "No urgent aerial dispatch active at this hub this shift."}
	var op_id := str(disp["op_id"])
	if bool(disp["done"]) or _is_urgent_fulfilled(save, op_id):
		return {"ok": false, "reason": "This shift's urgent dispatch is already fulfilled."}
	if vehicle_key.is_empty() or not (vehicle_key in ["craft", "skiff"]):
		return {"ok": false, "reason": "Dock a loaded Seaplane alongside to deliver urgent island cargo."}
	if bool(disp["requires_aircraft"]) and vehicle_key == "skiff":
		return {"ok": false, "reason": "Outer island urgent dispatch (%.0f m open sea) requires a Seaplane or Airship!" % float(disp["distance_m"])}
	var aboard: Dictionary = save.vehicle_items(vehicle_key)
	var reqs: Dictionary = disp["inputs"] as Dictionary
	for k in reqs:
		if int(aboard.get(k, 0)) < int(reqs[k]):
			return {"ok": false, "reason": "Need %d %s physically aboard your aircraft for urgent dispatch." % [int(reqs[k]), str(k).replace("_", " ").capitalize()]}
	# Debit exact physical cargo from the landed vessel (matching NeighbourHubs custody invariants; ZERO home teleport!)
	var entry: Dictionary = (save.vehicle_cargo.get(vehicle_key, {}) as Dictionary).duplicate(true)
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	for k in reqs:
		var need := int(reqs[k])
		var rem := int(new_items.get(k, 0)) - need
		if rem <= 0:
			new_items.erase(k)
		else:
			new_items[str(k)] = rem
		if inb_items.has(k):
			var irem := int(inb_items[k]) - need
			if irem <= 0:
				inb_items.erase(k)
			else:
				inb_items[str(k)] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle_key)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			if str(entry.get("origin", "")) != "first_light":
				entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle_key] = entry
	save.sync_regional_mirror()

	var pay := int(disp["scrip"])
	save.scrip = int(save.scrip) + pay
	save.trade_income = int(save.trade_income) + pay
	save.record_receipt(hub_id, "Urgent Island Dispatch", reqs, pay, maxf(0.0, clock), op_id)
	var gr := record_freight(save, str(disp["district_id"]), 3)
	var extra := (" " + str(gr["msg"])) if bool(gr.get("leveled_up", false)) else ""
	var res := {
		"ok": true,
		"scrip": pay,
		"op_id": op_id,
		"growth": gr,
		"msg": "Delivered Urgent Dispatch to %s (+%d scrip, +3 freight tons)!%s" % [str(DISTRICT_DISPLAY.get(str(disp["district_id"]), hub_id)), pay, extra],
	}
	save.record_completed_op(op_id, {"ok": true, "scrip": pay, "hub_id": hub_id})
	return res

static func active_flume_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for spec in WATERFALL_FLUMES:
		out.append(spec["pos"] as Vector3)
	return out

static func hud_summary(save, clock := 0.0) -> Dictionary:
	if save == null:
		return {"grown_districts": 0, "total_levels": 0, "max_level": 0, "urgent": {}}
	var ag := ensure_save_state(save)
	var dists: Dictionary = ag["districts"]
	var grown := 0
	var tot_lvl := 0
	var max_lvl := 0
	var tot_stalls := 0
	for did in VALID_DISTRICTS:
		var rec: Dictionary = dists.get(did, {})
		var lv := int(rec.get("level", 0))
		tot_lvl += lv
		tot_stalls += int(rec.get("stalls_open", 0))
		if lv > 0:
			grown += 1
		if lv > max_lvl:
			max_lvl = lv
	return {
		"grown_districts": grown,
		"total_levels": tot_lvl,
		"max_level": max_lvl,
		"total_stalls": tot_stalls,
		"urgent": active_urgent_dispatch(save, clock),
	}

# ------------------------------------------------------------------
# 3D Regional Landmarks, Growing Stalls, Skyline Chimneys & Crowds
# ------------------------------------------------------------------
static func _district_anchors() -> Dictionary:
	var c := FirstLightBay.CENTER
	return {
		"first_light": {
			"sign": {"pos": c + Vector3(-5.8, FirstLightBay.BEACH_Y, 74.5), "yaw": PI},
			"stalls": [
				{"pos": c + Vector3(-2.0, FirstLightBay.BEACH_Y, 75.5), "yaw": PI},
				{"pos": c + Vector3(2.4, FirstLightBay.BEACH_Y, 75.5), "yaw": PI},
				{"pos": c + Vector3(6.8, FirstLightBay.BEACH_Y, 75.5), "yaw": PI},
			],
			"chimney": {"pos": c + Vector3(2.4, FirstLightBay.BEACH_Y, 80.2), "yaw": PI},
		},
		"wrens": {
			"sign": {"pos": Vector3(109.5, WrensLayout.QUAY_Y, -344.2), "yaw": 0.0},
			"stalls": [
				{"pos": Vector3(113.4, WrensLayout.QUAY_Y, -345.0), "yaw": 0.0},
				{"pos": Vector3(123.6, WrensLayout.LOOM_Y, -350.35), "yaw": PI},
				{"pos": Vector3(101.5, WrensLayout.CROWN_Y, -371.4), "yaw": 0.0},
			],
			"chimney": {"pos": Vector3(117.7, WrensLayout.QUAY_Y, -343.2), "yaw": 0.0},
		},
		"kiln": {
			"sign": {"pos": Vector3(1174.0, KilnLayout.QUAY_Y, -289.5), "yaw": 0.0},
			"stalls": [
				{"pos": Vector3(1216.0, KilnLayout.TOWN_Y, -308.6), "yaw": 0.0},
				{"pos": Vector3(1220.4, KilnLayout.TOWN_Y, -308.6), "yaw": 0.0},
				{"pos": Vector3(1224.8, KilnLayout.TOWN_Y, -308.6), "yaw": 0.0},
			],
			"chimney": {"pos": Vector3(1234.5, KilnLayout.TOWN_Y, -308.2), "yaw": 0.0},
		},
		"far_lantern": {
			"sign": {"pos": Vector3(-1164.5, RaftLayout.DECK_Y, -592.5), "yaw": 0.0},
			"stalls": [
				{"pos": Vector3(-1174.5, RaftLayout.DECK_Y, -593.6), "yaw": 0.0},
				{"pos": Vector3(-1178.8, RaftLayout.DECK_Y, -593.6), "yaw": 0.0},
				{"pos": Vector3(-1186.5, RaftLayout.DECK_Y, -593.6), "yaw": 0.0},
			],
			"chimney": {"pos": Vector3(-1152.0, RaftLayout.DECK_Y, -603.5), "yaw": 0.0},
		},
		"atoll": {
			"sign": {"pos": AtollReef.ATOLL_CENTER + Vector3(46.0, AtollReef.PIER_Y, -34.0), "yaw": 0.0},
			"stalls": [
				{"pos": AtollReef.ATOLL_CENTER + Vector3(41.0, AtollReef.PIER_Y, -48.0), "yaw": 0.0},
				{"pos": AtollReef.ATOLL_CENTER + Vector3(45.5, AtollReef.PIER_Y, -48.0), "yaw": 0.0},
				{"pos": AtollReef.ATOLL_CENTER + Vector3(59.0, AtollReef.PIER_Y, -48.0), "yaw": 0.0},
			],
			"chimney": {"pos": AtollReef.ATOLL_CENTER + Vector3(52.0, AtollReef.PIER_Y, -56.5), "yaw": 0.0},
		},
		"orlov": {
			"sign": {"pos": Vector3(-1209.0, 2.70, -1394.5), "yaw": PI * 0.5},
			"stalls": [
				{"pos": Vector3(-1217.5, 2.70, -1395.5), "yaw": PI * 0.5},
				{"pos": Vector3(-1217.5, 2.70, -1391.0), "yaw": PI * 0.5},
				{"pos": Vector3(-1217.5, 2.70, -1386.8), "yaw": PI * 0.5},
			],
			"chimney": {"pos": Vector3(-1218.5, 2.70, -1409.0), "yaw": 0.0},
		},
		"bellwater": {
			"sign": {"pos": Vector3(-363.0, 1.59, -2357.2), "yaw": 0.0},
			"stalls": [
				{"pos": Vector3(-371.0, 1.59, -2357.2), "yaw": 0.0},
				{"pos": Vector3(-376.0, 1.59, -2357.2), "yaw": 0.0},
				{"pos": Vector3(-381.0, 1.59, -2357.2), "yaw": 0.0},
			],
			"chimney": {"pos": Vector3(-388.5, 1.59, -2357.0), "yaw": 0.0},
		},
	}

func _build_waterfall_flumes() -> void:
	_flume_rotors.clear()
	for spec in WATERFALL_FLUMES:
		var n := KitVisuals.build_hero_prop("ma6_waterwheel_flume")
		if n == null:
			continue
		n.name = str(spec["id"])
		n.position = spec["pos"] as Vector3
		n.rotation.y = float(spec["yaw"])
		_flume_root.add_child(n)
		var lbl := WorldSign.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.text = str(spec["label"])
		lbl.font_size = 24
		lbl.pixel_size = 0.0085
		lbl.modulate = Color("#8ef8f0")
		lbl.outline_modulate = Color("#12171c")
		lbl.outline_size = 7
		lbl.position = Vector3(0.0, 5.55, 0.0)
		n.add_child(lbl)
		var rot := _find_child_by_name(n, "Rotor_FlumeWheel")
		if rot != null:
			_flume_rotors.append(rot)
	if _npr != null:
		_npr.convert_subtree(_flume_root)

func _build_district_scaffolds() -> void:
	_district_visuals.clear()
	var anchors := _district_anchors()
	for did in VALID_DISTRICTS:
		var spec: Dictionary = anchors[did]
		var d_root := Node3D.new()
		d_root.name = "District_" + did
		_growth_root.add_child(d_root)

		# 1. Permanent Regional Engineering Signboard with spinning Rotor_Vane & 3 level indicator jewels
		var s_spec: Dictionary = spec["sign"]
		var sign_n := KitVisuals.build_hero_prop("ma6_district_signboard")
		if sign_n == null:
			sign_n = Node3D.new()
		sign_n.name = "Signboard_" + did
		sign_n.position = s_spec["pos"] as Vector3
		sign_n.rotation.y = float(s_spec["yaw"])
		d_root.add_child(sign_n)

		var sign_lbl := WorldSign.new()
		sign_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_lbl.font_size = 24
		sign_lbl.pixel_size = 0.0085
		sign_lbl.modulate = Color("#ffe5a6")
		sign_lbl.outline_modulate = Color("#171310")
		sign_lbl.outline_size = 7
		sign_lbl.position = Vector3(0.0, 4.15, 0.0)
		sign_n.add_child(sign_lbl)

		var jewels: Array[MeshInstance3D] = []
		for ji in 3:
			var jm := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.11
			sp.height = 0.22
			sp.radial_segments = 8
			sp.rings = 5
			jm.mesh = sp
			jm.position = Vector3(-0.46 + float(ji) * 0.46, 2.48, 0.18)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#3a4248")
			mat.emission_enabled = true
			mat.emission = Color("#3a4248")
			mat.emission_energy_multiplier = 0.2
			jm.material_override = mat
			sign_n.add_child(jm)
			jewels.append(jm)

		var vane := _find_child_by_name(sign_n, "Rotor_Vane")

		# 2. Terraced Market Stalls (3 pre-built slots toggled visible at Lv 1, 2, 3)
		var stalls: Array[Node3D] = []
		var lights: Array[OmniLight3D] = []
		for si in (spec["stalls"] as Array).size():
			var st_s: Dictionary = (spec["stalls"] as Array)[si]
			var st_n := KitVisuals.build_hero_prop("ma6_terraced_stall")
			if st_n == null:
				st_n = Node3D.new()
			st_n.name = "Stall_%s_%d" % [did, si + 1]
			st_n.position = st_s["pos"] as Vector3
			st_n.rotation.y = float(st_s["yaw"])
			st_n.visible = false
			d_root.add_child(st_n)
			stalls.append(st_n)
			if _allow_lights and si < 2:
				var gl := OmniLight3D.new()
				gl.position = Vector3(0.0, 2.25, 0.85)
				gl.light_color = Color("#ffbe62")
				gl.light_energy = 1.25
				gl.omni_range = 10.5
				gl.omni_attenuation = 1.65
				st_n.add_child(gl)
				lights.append(gl)

		# 3. Industrial Skyline Turbine & Chimney Cap (visible at Lv 2..3!)
		var ch_s: Dictionary = spec["chimney"]
		var chim_n := KitVisuals.build_hero_prop("ma6_skyline_chimney")
		if chim_n == null:
			chim_n = Node3D.new()
		chim_n.name = "Chimney_" + did
		chim_n.position = ch_s["pos"] as Vector3
		chim_n.rotation.y = float(ch_s["yaw"])
		chim_n.visible = false
		d_root.add_child(chim_n)
		var turb := _find_child_by_name(chim_n, "Rotor_Turbine")

		# 4. Dockside Townsfolk Crowd figures (0 / 1 / 2 / 4 visible beside market stalls!)
		var crowd: Array[Node3D] = []
		var coat_palette := [Color("#3b6b68"), Color("#9a5138"), Color("#3e5b82"), Color("#8c6b32")]
		var stall_arr: Array = spec["stalls"] as Array
		for ci in 4:
			var anchor_st: Dictionary = stall_arr[ci % stall_arr.size()]
			var base_p: Vector3 = anchor_st["pos"] as Vector3
			var st_yaw := float(anchor_st.get("yaw", 0.0))
			var off_x := -0.95 if (ci % 2 == 0) else 0.95
			var off_z := 1.65 + float(ci / 2) * 0.55
			var local_off := Basis(Vector3.UP, st_yaw) * Vector3(off_x, 0.0, off_z)
			var fig := _make_townsfolk_figure(coat_palette[ci % coat_palette.size()], ci)
			fig.position = base_p + local_off
			fig.rotation.y = st_yaw + PI + (0.22 if ci % 2 == 0 else -0.22)
			fig.visible = false
			d_root.add_child(fig)
			crowd.append(fig)

		if _npr != null:
			_npr.convert_subtree(d_root)
		# Duplicate jewel materials AFTER NPR conversion so each jewel tints cleanly in Forward+!
		for jm in jewels:
			if jm.material_override != null:
				jm.material_override = jm.material_override.duplicate()

		_district_visuals[did] = {
			"root": d_root,
			"sign_node": sign_n,
			"vane": vane,
			"sign_lbl": sign_lbl,
			"jewels": jewels,
			"stalls": stalls,
			"chimney": chim_n,
			"turbine": turb,
			"crowd": crowd,
			"lights": lights,
			"level": 0,
		}

static func _make_townsfolk_figure(coat_col: Color, idx: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Townsfolk_%d" % idx
	var coat_m := StandardMaterial3D.new()
	coat_m.albedo_color = coat_col
	coat_m.roughness = 0.78
	var skin_m := StandardMaterial3D.new()
	skin_m.albedo_color = Color("#e8be96")
	skin_m.roughness = 0.72
	var hat_m := StandardMaterial3D.new()
	hat_m.albedo_color = Palette.BRASS if (idx % 2 == 0) else Color("#3c464f")
	hat_m.roughness = 0.65
	var leg_m := StandardMaterial3D.new()
	leg_m.albedo_color = Color("#2c3138")
	leg_m.roughness = 0.86

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.22
	tm.height = 0.82
	torso.mesh = tm
	torso.material_override = coat_m
	torso.position = Vector3(0.0, 0.96, 0.0)
	n.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.17
	hm.height = 0.34
	head.mesh = hm
	head.material_override = skin_m
	head.position = Vector3(0.0, 1.50, 0.0)
	n.add_child(head)

	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.19
	cm.bottom_radius = 0.24
	cm.height = 0.12
	cap.mesh = cm
	cap.material_override = hat_m
	cap.position = Vector3(0.0, 1.65, 0.0)
	n.add_child(cap)

	for lx in [-0.10, 0.10]:
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.07
		lm.bottom_radius = 0.07
		lm.height = 0.62
		leg.mesh = lm
		leg.material_override = leg_m
		leg.position = Vector3(lx, 0.31, 0.0)
		n.add_child(leg)
	return n

static func _tint_jewel(mi: MeshInstance3D, col: Color, energy: float) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	var m := mi.material_override
	if m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter("albedo_color", col)
		(m as ShaderMaterial).set_shader_parameter("emission_color", col)
		(m as ShaderMaterial).set_shader_parameter("emission_energy", energy)
	elif m is StandardMaterial3D:
		(m as StandardMaterial3D).albedo_color = col
		(m as StandardMaterial3D).emission = col
		(m as StandardMaterial3D).emission_energy_multiplier = energy

func sync_from_save(save) -> void:
	if save == null:
		return
	var ag := ensure_save_state(save)
	var dists: Dictionary = ag["districts"]
	var sig_parts: PackedStringArray = []
	for did in VALID_DISTRICTS:
		var rec: Dictionary = dists.get(did, {})
		sig_parts.append("%s:%d:%d:%d:%d" % [
			did, int(rec.get("level", 0)), int(rec.get("served_shifts", 0)),
			int(rec.get("freight_tons", 0)), int(rec.get("commutes", 0)),
		])
	var sig := "|".join(sig_parts)
	if sig == _last_sync_sig:
		return
	_last_sync_sig = sig

	for did in VALID_DISTRICTS:
		if not _district_visuals.has(did):
			continue
		var vis: Dictionary = _district_visuals[did]
		var rec: Dictionary = dists.get(did, empty_district_record())
		var lvl := clampi(int(rec.get("level", 0)), 0, 3)
		vis["level"] = lvl
		var stalls: Array = vis["stalls"] as Array
		for si in stalls.size():
			var sn: Node3D = stalls[si] as Node3D
			if sn != null and is_instance_valid(sn):
				sn.visible = (si < lvl)
		var chim: Node3D = vis["chimney"] as Node3D
		if chim != null and is_instance_valid(chim):
			chim.visible = (lvl >= 2)
		var crowd: Array = vis["crowd"] as Array
		var want_crowd: int = CROWD_COUNTS[lvl]
		for ci in crowd.size():
			var cn: Node3D = crowd[ci] as Node3D
			if cn != null and is_instance_valid(cn):
				cn.visible = (ci < want_crowd)
		var jewels: Array = vis["jewels"] as Array
		for ji in jewels.size():
			var lit := (ji < lvl)
			_tint_jewel(jewels[ji] as MeshInstance3D, Color("#40d8b2") if lit else Color("#3c434a"), 1.05 if lit else 0.12)
		var lbl: Label3D = vis["sign_lbl"] as Label3D
		if lbl != null and is_instance_valid(lbl):
			lbl.text = "%s · LV %d (%s)\n%dt Freight · %d Commutes · %.0f%% Trade Budget" % [
				str(DISTRICT_DISPLAY.get(did, did)).to_upper(),
				lvl,
				LEVEL_NAMES[lvl],
				int(rec.get("freight_tons", 0)),
				int(rec.get("commutes", 0)),
				BUDGET_MULTS[lvl] * 100.0,
			]
			(lbl as WorldSign).set_sign_color(Color("#7cf2ca") if lvl >= 2 else (Palette.AMBER_GLOW if lvl == 1 else Color("#dce5df")))

func sync_atmosphere(day: float, gold: float, _twi: float) -> void:
	var dusk_boost := lerpf(1.45, 0.55, clampf(day - gold * 0.55, 0.0, 1.0))
	for did in _district_visuals:
		var vis: Dictionary = _district_visuals[did]
		for l_raw in (vis.get("lights", []) as Array):
			var gl: OmniLight3D = l_raw as OmniLight3D
			if gl != null and is_instance_valid(gl):
				gl.light_energy = 1.25 * dusk_boost

func step(dt: float, clock: float, sky_clock, save) -> void:
	_anim_clock += maxf(0.0, dt)
	sync_from_save(save)
	if dt <= 0.0:
		return
	# 1. Spin Waterfall Flume splash wheels continuously!
	for fr in _flume_rotors:
		if fr != null and is_instance_valid(fr):
			fr.rotation.x += dt * 3.1
	# 2. Spin district signboard wind vanes (driven by SkyClock wind!) & Level 2-3 Skyline Chimney Turbines + crowd idle sway!
	var wind_spd := 1.2
	if sky_clock != null and sky_clock.has_method("wind_at"):
		wind_spd = maxf(0.45, (sky_clock.wind_at(FirstLightBay.CENTER + Vector3(0.0, 20.0, 0.0), clock) as Vector3).length() * 1.45)
	for did in _district_visuals:
		var vis: Dictionary = _district_visuals[did]
		var vane: Node3D = vis.get("vane") as Node3D
		if vane != null and is_instance_valid(vane):
			vane.rotation.y += dt * wind_spd * 2.2
		var lvl := int(vis.get("level", 0))
		if lvl >= 2:
			var turb: Node3D = vis.get("turbine") as Node3D
			if turb != null and is_instance_valid(turb):
				turb.rotation.y += dt * (2.6 + float(lvl) * 0.45)
		var crowd: Array = vis.get("crowd", []) as Array
		for ci in crowd.size():
			var fn: Node3D = crowd[ci] as Node3D
			if fn != null and is_instance_valid(fn) and fn.visible:
				fn.rotation.z = sin(_anim_clock * 1.8 + float(ci) * 1.3) * 0.03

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
