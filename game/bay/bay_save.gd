extends RefCounted
## Harbour-builder save format `slipway-bay` v1 (`user://slipway-bay-v1.json`).
## Strictly validated: any wrong type, non-finite number, out-of-range position, unknown tier,
## negative resource or scrip not backed by visitor trade income rejects the whole file, and a
## rejected file is never overwritten (the game boots fresh with saving blocked instead).
## Writes go to a temporary file that is validated and then renamed over the real save.

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Flight = preload("res://game/flight.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")

const FORMAT := "slipway-bay"
const VERSION := 1
const DEFAULT_PATH := "user://slipway-bay-v1.json"
const PROFILE_PATH := "user://slipway-profile-v1.json"
const BACKUP_DIR := "user://backups"
const MAX_BACKUPS := 12
const SLOT_PATHS := {
	1: "user://slipway-bay-v1.json",
	2: "user://slipway-bay-slot2-v1.json",
	3: "user://slipway-bay-slot3-v1.json",
}
const TIERS := ["derelict_cove", "fishing_slip", "seaplane_wharf", "trading_port", "sky_harbour"]
const BASE_RESOURCES := ["driftwood", "scrap", "brass", "planks", "rope", "fittings", "caldera_silk", "volcanic_ore"]
const MA3_RESOURCES := ["hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke"]
const RESOURCES := ["driftwood", "scrap", "brass", "planks", "rope", "fittings", "caldera_silk", "volcanic_ore", "hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke"]
const CARGO_ITEMS := ["driftwood", "scrap", "brass", "planks", "rope", "fittings", "caldera_silk", "volcanic_ore", "hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke", "fuel_drums", "fish_baskets"]
const RECEIPT_ITEMS := ["driftwood", "scrap", "brass", "planks", "rope", "fittings", "caldera_silk", "volcanic_ore", "hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke", "fuel_drums", "fish_baskets", "commuter_fare", "survey_chart", "beacon_service", "charter_shipment"]
const VALID_PILE_IDS := ["bay_dw_beach", "bay_dw_west", "bay_dw_south", "bay_dw_east", "bay_sc_east", "bay_sc_west"]
const CRAFT_IDS := ["albatross", "moth", "gannet", "sovereign"]
const CREW_JOBS := ["rigging", "salvage", "mechanic", "gunner"]
const CARRIER_UPGRADES := ["broadsides", "hangar_crane"]
const COMMUTER_STATUSES := ["offered", "deferred", "commuter_route"]
const DRY_HOOK_STATES := ["unseen", "active", "complete"]
const DRY_HOOK_METHODS := ["", "covered_davit", "cliff_lift"]
const CLOTH_DOOR_STATES := ["unseen", "active", "complete"]
const CLOTH_DOOR_METHODS := ["", "plank_delivery", "frame_repair"]
const BELL_RIM_STATES := ["unseen", "active", "complete"]
const BELL_RIM_METHODS := ["", "towed_casting", "local_casting"]
const PLACE_RAFT_STATES := ["unseen", "active", "complete"]
const PLACE_RAFT_METHODS := ["", "ferry", "tender", "second_pontoon"]
const TWO_WAKES_STATES := ["unseen", "active", "complete"]
const TWO_WAKES_METHODS := ["", "water_lane", "crown_strip"]
const WORKSHOP_BAY_STATES := ["unseen", "active", "complete"]
const WORKSHOP_BAY_METHODS := ["", "first_light_mast", "kiln_crown_mast", "orlov_berth", "frontier_mast"]
const LAST_FERRY_STATES := ["unseen", "active", "declined", "complete"]
const LAST_FERRY_METHODS := ["", "evening_berth", "lee_interchange"]
const CIVIC_PLOT_IDS := ["west_promenade", "south_terrace"]
const CIVIC_PLOT_STATUSES := ["unoffered", "offered", "building", "built", "postponed"]
const LEE_BUILD_STATES := ["none", "building", "built"]
const AMBITION_IDS := ["", "satellite_rebuild", "all_layers_staffed", "compact_owner"]
const CHALLENGE_IDS := ["mist_timber_run", "galley_provision_crossing", "caldera_spare_fittings"]
const SKY_BERTHS := ["first_light", "kiln_crown", "orlov_berth"]
const SKY_DOCK_STATES := ["patrol", "approaching", "docked", "wind_hold"]
const BULK_CONTRACT_STAGES := ["idle", "loading", "in_transit", "handoff"]
const BULK_BUYER_IDS := ["orlov_factor", "kiln_syndicate", "bellwater_factor"]
const OUTPOST_SITE_IDS := ["outpost_west_cliff", "outpost_east_bluff", "outpost_reef_stack", "outpost_thermal_vent"]
const SKY_PAD_CAP := 4
const OUTPOST_SHIFT_CAP := 6
const ROUTE_STAGES := ["assigned", "loading", "outbound", "holding", "diverted", "berthed", "accepted", "returning", "relieved", "paused"]
const ROUTE_KINDS := ["water", "crown_strip"]
const HULL_BERTHS := ["first_light_slip", "first_light_berth2", "wrens_cove", "wrens_crown", "kiln_quay", "kiln_crown", "jacks_yard", "in_flight", "hangar_bay"]
const RAFT_PRIORITIES := ["unassigned", "ferry", "tender"]
const CASTING_STATES := ["floating", "towed", "delivered", "stored_stock"]
const CAPSTAN_CHARGES_PER_DRUM := 12
const SHIFT_SECONDS := 360.0
const WORLD_LIMIT := 48000.0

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
var salvage_spent: Dictionary = {}  # hand-harvested / depleted charges by stable beach pile ID
var source_partial_spent: Dictionary = {}  # partial unit offsets extracted from open charges (Sprint 02)
var tide_rack_stock: Array[String] = ["driftwood", "driftwood", "scrap"]  # shared public tide catch (Sprint 02)
var tide_next_clock := 240.0         # next scheduled public tide catch cycle (Sprint 02)
var crane_states: Dictionary = {}    # persisted crane boom angles & suspended hook loads (Sprint 02)
var person_memory: Dictionary = {}   # persistent per-person remembered events (Sprint 02+)
var deposited_crates: Array[String] = [] # ambient carry_crates permanently deposited (Sprint 02+)
var regional_loads: Dictionary = {}  # legacy inbound specialty consignment mirror per vehicle, by source hub
var vehicle_cargo: Dictionary = {}   # physical manifested parcels aboard "skiff" / "craft" (Sprint 01+)
var hub_states: Dictionary = {}      # persistent hub stock, washer repair, quotes & capacity (Sprint 01+)
var trade_receipts: Array = []       # durable gross trade receipts for reconciliation (Sprint 01+)
var receipts_compacted_gross := 0    # carry-over gross from compacted or legacy pre-receipt income
var completed_ops: Dictionary = {}   # durable bounded idempotent op_id outcomes (Sprint 01+)
var next_lot_id := 1                 # monotonically advancing lot/parcel ID counter (Sprint 01+)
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
var residents: Array = []   # hired dock crew & settled residents (P5+, Sprint 03 unique IDs)
var fish_baskets := 0       # physical fish baskets bought/bartered from visiting reef fish seller (Sprint 03)
var tavern_meals := 0       # cooked shift meals in Lantern Tavern kitchen (1 fish basket -> 4 meals)
var shift_index := 0        # monotonically advancing 6-minute work shift counter (Sprint 03)
var shift_next_clock := 510.0  # clock time of next shift rollover (Sprint 03)
var served_shifts_streak := 0  # consecutive fully served shifts with meals & accessible beds (Sprint 03)
var missed_shifts_streak := 0  # consecutive unserved shifts (2 pauses new moves without eviction)
var fish_seller_stock := 2     # finite fish baskets remaining on current reef fish-seller visit
var fish_seller_next_clock := 155.0  # next deterministic reef fish-seller arrival/restock clock
var pending_commuter: Dictionary = {}  # {id, name, role, job, status} awaiting player consent
var settled_households: Array = []     # named settled households (1:1 subset of residents)
var chapters: Dictionary = {}          # persistent fact-based chapter states (e.g. dry_hook, cloth_over_door, bell_below_rim)
var fuel_drums := 1                    # sealed fuel drums in home reserve (1 drum = 12 powered capstan transfers, Sprint 05)
var capstan_charges := 12              # remaining powered transfer tokens in active capstan drum (0..12, Sprint 05)
var kiln_tow: Dictionary = {           # persistent physical state of Ada's lost feed-pump casting (Sprint 05)
	"casting_state": "floating",
	"pos": [1037.0, 0.9, -257.0],
	"towed_by": "",
}
var reef_circuit: Dictionary = {       # live Atoll Reef & First Light fish-seller circuit (Sprint 06)
	"atoll_baskets": 4,
	"missed_delivery": false,
	"second_ferry": false,
	"fish_delivered_by_skiff": 0,
	"last_reef_clock": 150.0,
	"delay_cycle": -1,
}
var supply_routes: Array = [] # AI pilot supply runs (P8+, upgraded Sprint 07 physical journeys)
var hull_states: Dictionary = {} # Sprint 07 per-hull berth, rotations, wear & hangar maintenance
var carrier_upgrades: Array[String] = [] # Persisted CSS Sovereign Dawn refits (E2+)
var sky_harbour_docked := false
var outpost_stocks: Dictionary = {}      # Sprint 08 finite per-shift Outpost Hopper stocks (site_id -> int 0..6)
var sky_harbour_state: Dictionary = {}   # Sprint 08 berth, finite onboard stores, workshop job, lift/pad & named bulk buyers
var civic_state: Dictionary = {}         # Sprint 09 evening crossing, timetable, festival, civic plots, reversals & post-festival ambitions
var staging_racks: Dictionary = {}       # MA-1 local remote-site flown/grappled material staging racks
var proven_blueprints: Array = []        # MA-1 reusable commissioned assembly blueprints (always full material cost)
var commissioned_pieces: Array[String] = [] # MA-1 piece IDs commissioned via real cargo transfer
var power_state: Dictionary = {}         # MA-2 unified mechanical power network state (boiler/diesel fuel, water, flywheels, gear ratios, overrides, jams)
var industry_stations: Dictionary = {}   # MA-3 industrial manufacturing stations (recipe, input_buf, output_rack, progress, maintenance_wear, halted_reason)
var freight_routes: Dictionary = {"inclines": [], "commissioned_links": []}  # MA-4 player-built funicular inclines & commissioned freight links
var skycar_lines: Array = []             # MA-5 earned aerial passenger skycars & commuter lines
var archipelago_growth: Dictionary = BayArchipelagoGrowth.empty_growth_state()  # MA-6 regional district growth (levels 0..3, stalls, freight, commutes)
var frontier_state: Dictionary = FrontierContent.empty_frontier_state()        # FM-1..FM-3 Frontier mechanical settlements, finite shift convoys, pioneer crew & charters
var lanternmouth_state: Dictionary = LanternmouthController.empty_state()      # LB-2..LB-5 Lanternmouth Bay discovery, early survey jobs, salvage, zones & return-voyage charter
var slung_crates: Array = []                                                   # MP-3 persisted aero-grappled wreck pods aboard active craft (<= 4)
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
			"source_partial_spent": source_partial_spent.duplicate(),
			"tide_rack_stock": tide_rack_stock.duplicate(),
			"tide_next_clock": tide_next_clock,
			"crane_states": crane_states.duplicate(true),
			"person_memory": person_memory.duplicate(true),
			"deposited_crates": deposited_crates.duplicate(),
			"regional_loads": regional_loads.duplicate(),
			"vehicle_cargo": vehicle_cargo.duplicate(true),
			"hub_states": hub_states.duplicate(true),
			"trade_receipts": trade_receipts.duplicate(true),
			"receipts_compacted_gross": receipts_compacted_gross,
			"completed_ops": completed_ops.duplicate(true),
			"next_lot_id": next_lot_id,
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
			"fish_baskets": fish_baskets,
			"tavern_meals": tavern_meals,
			"shift_index": shift_index,
			"shift_next_clock": shift_next_clock,
			"served_shifts_streak": served_shifts_streak,
			"missed_shifts_streak": missed_shifts_streak,
			"fish_seller_stock": fish_seller_stock,
			"fish_seller_next_clock": fish_seller_next_clock,
			"pending_commuter": pending_commuter.duplicate(true),
			"settled_households": settled_households.duplicate(true),
			"chapters": chapters.duplicate(true),
			"fuel_drums": fuel_drums,
			"capstan_charges": capstan_charges,
			"kiln_tow": kiln_tow.duplicate(true),
			"reef_circuit": reef_circuit.duplicate(true),
			"supply_routes": supply_routes.duplicate(true),
			"hull_states": hull_states.duplicate(true),
			"carrier_upgrades": carrier_upgrades.duplicate(),
			"sky_harbour_docked": sky_harbour_docked,
			"outpost_stocks": outpost_stocks.duplicate(),
			"sky_harbour_state": sky_harbour_state.duplicate(true),
			"civic_state": civic_state.duplicate(true),
			"staging_racks": staging_racks.duplicate(true),
			"proven_blueprints": proven_blueprints.duplicate(true),
			"commissioned_pieces": commissioned_pieces.duplicate(),
			"power_state": power_state.duplicate(true),
			"industry_stations": industry_stations.duplicate(true),
			"freight_routes": freight_routes.duplicate(true),
			"skycar_lines": skycar_lines.duplicate(true),
			"archipelago_growth": archipelago_growth.duplicate(true),
			"frontier_state": frontier_state.duplicate(true),
			"lanternmouth_state": lanternmouth_state.duplicate(true),
			"slung_crates": slung_crates.duplicate(true),
		},
		"settings": {"peaceful_harbour": peaceful_harbour},
	}

static func _is_num(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v))

static func _has_complete_frontier_mast_in_pieces(cid: String, pieces_val: Array) -> bool:
	if cid.is_empty():
		return false
	for p_m in pieces_val:
		if p_m is Dictionary and str((p_m as Dictionary).get("kit_id", "")) == "airship_mast" and str((p_m as Dictionary).get("state", "complete")) == "complete":
			var pos_m: Variant = _vec3((p_m as Dictionary).get("pos"))
			if pos_m != null and FrontierContent.piece_matches_frontier_chunk(pos_m as Vector3, cid):
				return true
	return false

static func _is_valid_sky_berth(berth_id: String, fc_val: Array, pieces_val: Array) -> bool:
	if berth_id in SKY_BERTHS:
		return true
	if berth_id.begins_with("frontier:"):
		var fcid := berth_id.trim_prefix("frontier:")
		if not (fcid in fc_val):
			return false
		if not bool(ProcgenFrontier.parse_chunk_id(fcid).get("ok", false)):
			return false
		return _has_complete_frontier_mast_in_pieces(fcid, pieces_val)
	return false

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
			var sk_cargo := 0
			if sd.has("cargo"):
				if not _is_whole(sd["cargo"]) or int(sd["cargo"]) < 0 or int(sd["cargo"]) > 4:
					return false
				sk_cargo = int(sd["cargo"])
			sk_val = {"x": float(sd["x"]), "z": float(sd["z"]), "yaw": wrapf(float(sd["yaw"]), -PI, PI), "cargo": sk_cargo}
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
	if d.has("owned_craft") and not str(d["craft_id"]) in owned_val:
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
	if not res is Dictionary:
		return false
	var res_dict: Dictionary = res
	for rk_chk in res_dict:
		if not rk_chk is String or not (str(rk_chk) in RESOURCES):
			return false
	var res_clean: Dictionary = {}
	for r in RESOURCES:
		if not res_dict.has(r):
			if r in MA3_RESOURCES:
				res_clean[r] = 0
				continue
			return false
		var amount: Variant = res_dict.get(r)
		if not _is_whole(amount) or int(amount) < 0 or int(amount) > 99999:
			return false
		res_clean[r] = int(amount)
	var spent: Variant = b.get("salvage_spent", {})
	if not spent is Dictionary:
		return false
	for id in spent:
		var count: Variant = spent[id]
		if not id is String or id.is_empty() or not _is_whole(count) or int(count) < 0 or int(count) > FirstLightBay.SALVAGE_CHARGES:
			return false
	var partial_val: Dictionary = {}
	if b.has("source_partial_spent"):
		var raw_ps: Variant = b["source_partial_spent"]
		if not raw_ps is Dictionary:
			return false
		for pid_k in (raw_ps as Dictionary):
			var pv: Variant = (raw_ps as Dictionary)[pid_k]
			if not pid_k is String or not str(pid_k) in VALID_PILE_IDS or not _is_whole(pv) or int(pv) < 0 or int(pv) > 8:
				return false
			if int(pv) > 0 and int((spent as Dictionary).get(str(pid_k), 0)) >= FirstLightBay.SALVAGE_CHARGES:
				return false
			partial_val[str(pid_k)] = int(pv)
	var tide_stock_val: Array[String] = ["driftwood", "driftwood", "scrap"]
	if b.has("tide_rack_stock"):
		var raw_ts_arr: Variant = b["tide_rack_stock"]
		if not raw_ts_arr is Array or (raw_ts_arr as Array).size() > FirstLightBay.TIDE_RACK_CAP:
			return false
		tide_stock_val.clear()
		for item_t in (raw_ts_arr as Array):
			if not item_t is String or not str(item_t) in ["driftwood", "scrap"]:
				return false
			tide_stock_val.append(str(item_t))
	var tide_clk_val := float(d["clock"]) + FirstLightBay.TIDE_CYCLE_S
	if b.has("tide_next_clock"):
		if not _is_num(b["tide_next_clock"]) or float(b["tide_next_clock"]) < 0.0:
			return false
		tide_clk_val = float(b["tide_next_clock"])
	var pmem_val: Dictionary = {}
	if b.has("person_memory"):
		var raw_pm: Variant = b["person_memory"]
		if not raw_pm is Dictionary or (raw_pm as Dictionary).size() > 64:
			return false
		for pmk in (raw_pm as Dictionary):
			if not pmk is String or str(pmk).is_empty() or str(pmk).length() > 64:
				return false
			var inner_v: Variant = (raw_pm as Dictionary)[pmk]
			if not inner_v is Dictionary or (inner_v as Dictionary).size() > 16:
				return false
			var clean_pm: Dictionary = {}
			for ik in (inner_v as Dictionary):
				if not ik is String or str(ik).is_empty() or str(ik).length() > 48:
					return false
				var iv: Variant = (inner_v as Dictionary)[ik]
				if typeof(iv) == TYPE_BOOL:
					clean_pm[str(ik)] = bool(iv)
				elif _is_whole(iv):
					clean_pm[str(ik)] = int(iv)
				elif _is_num(iv):
					clean_pm[str(ik)] = float(iv)
				elif iv is String and (iv as String).length() <= 160:
					clean_pm[str(ik)] = str(iv)
				else:
					return false
			pmem_val[str(pmk)] = clean_pm
	var dc_val: Array[String] = []
	if b.has("deposited_crates"):
		var raw_dc: Variant = b["deposited_crates"]
		if not raw_dc is Array or (raw_dc as Array).size() > 32:
			return false
		for dci in (raw_dc as Array):
			if not dci is String or str(dci).is_empty() or str(dci).length() > 64:
				return false
			if not str(dci) in dc_val:
				dc_val.append(str(dci))
	var loads: Variant = b.get("regional_loads", {})
	if not loads is Dictionary:
		return false
	for vehicle in loads:
		if vehicle not in ["skiff", "craft"] or not loads[vehicle] is String:
			return false
		if (str(loads[vehicle]) not in ["atoll", "lanternmouth"] and NeighbourHubs._by_id(loads[vehicle]).is_empty()) or (vehicle == "skiff" and sk_val.is_empty()):
			return false
	var next_lot_val := 1
	if b.has("next_lot_id"):
		if not _is_whole(b["next_lot_id"]) or int(b["next_lot_id"]) < 1 or int(b["next_lot_id"]) > 9999999:
			return false
		next_lot_val = int(b["next_lot_id"])
	var vcargo_val: Dictionary = {}
	if b.has("vehicle_cargo"):
		var raw_vc: Variant = b["vehicle_cargo"]
		if not raw_vc is Dictionary:
			return false
		var seen_lots: Dictionary = {}
		for veh_k in (raw_vc as Dictionary):
			if veh_k not in ["skiff", "craft"]:
				return false
			if veh_k == "skiff" and sk_val.is_empty():
				return false
			var entry: Variant = (raw_vc as Dictionary)[veh_k]
			if not entry is Dictionary:
				return false
			var ed: Dictionary = entry
			var raw_items: Variant = ed.get("items")
			if not raw_items is Dictionary or (raw_items as Dictionary).is_empty():
				return false
			var clean_items: Dictionary = {}
			var total_u := 0
			for rk in (raw_items as Dictionary):
				if not rk is String or not str(rk) in CARGO_ITEMS:
					return false
				var qv: Variant = (raw_items as Dictionary)[rk]
				if not _is_whole(qv) or int(qv) <= 0 or int(qv) > 64:
					return false
				clean_items[str(rk)] = int(qv)
				total_u += int(qv)
			if total_u <= 0 or total_u > NeighbourHubs.VEHICLE_CARGO_CAP:
				return false
			var orig_s: Variant = ed.get("origin", "first_light")
			if not orig_s is String or (str(orig_s) not in ["first_light", "atoll", "lanternmouth"] and NeighbourHubs._by_id(str(orig_s)).is_empty()):
				return false
			var inb_s: Variant = ed.get("inbound_hub", "")
			if not inb_s is String or (not str(inb_s).is_empty() and str(inb_s) not in ["atoll", "lanternmouth"] and NeighbourHubs._by_id(str(inb_s)).is_empty()):
				return false
			var lid_s: Variant = ed.get("lot_id", "")
			if not lid_s is String or str(lid_s).is_empty():
				return false
			if seen_lots.has(str(lid_s)):
				return false
			seen_lots[str(lid_s)] = true
			var mark_s: Variant = ed.get("mark", "")
			if not mark_s is String:
				return false
			var clean_inb_items: Dictionary = {}
			if ed.has("inbound_items"):
				var raw_ii: Variant = ed["inbound_items"]
				if not raw_ii is Dictionary:
					return false
				for ik in (raw_ii as Dictionary):
					if not ik is String or not str(ik) in CARGO_ITEMS:
						return false
					var iq: Variant = (raw_ii as Dictionary)[ik]
					if not _is_whole(iq) or int(iq) <= 0 or int(iq) > int(clean_items.get(str(ik), 0)):
						return false
					clean_inb_items[str(ik)] = int(iq)
			elif not str(inb_s).is_empty():
				clean_inb_items = clean_items.duplicate()
			vcargo_val[str(veh_k)] = {
				"lot_id": str(lid_s),
				"origin": str(orig_s),
				"inbound_hub": str(inb_s),
				"inbound_items": clean_inb_items,
				"mark": str(mark_s),
				"items": clean_items,
			}
		# Symmetric mirror check between regional_loads and vehicle_cargo inbound_hub when both present.
		for veh_l in (loads as Dictionary):
			if not vcargo_val.has(veh_l) or str((vcargo_val[veh_l] as Dictionary).get("inbound_hub", "")) != str((loads as Dictionary)[veh_l]):
				return false
		if b.has("regional_loads"):
			for veh_v in vcargo_val:
				var vih := str((vcargo_val[veh_v] as Dictionary).get("inbound_hub", ""))
				if not vih.is_empty() and str((loads as Dictionary).get(veh_v, "")) != vih:
					return false
	elif not (loads as Dictionary).is_empty():
		# Legacy v1 migration: convert each origin locker into one physical manifest from frozen legacy table.
		for veh_l in (loads as Dictionary):
			var hid := str((loads as Dictionary)[veh_l])
			var leg_items: Dictionary = NeighbourHubs.legacy_specialty_items(hid)
			if leg_items.is_empty():
				return false
			vcargo_val[str(veh_l)] = {
				"lot_id": "legacy_%d" % next_lot_val,
				"origin": hid,
				"inbound_hub": hid,
				"inbound_items": leg_items.duplicate(),
				"mark": "%s -> FL" % NeighbourHubs.hub_short_mark(hid),
				"items": leg_items,
			}
			next_lot_val += 1
	# MA-6 · Validate archipelago_growth BEFORE hub_states so earned district growth cleanly scales max_hub_budget!
	var sh_idx_pre := 0
	if b.has("shift_index"):
		if not _is_whole(b["shift_index"]) or int(b["shift_index"]) < 0 or int(b["shift_index"]) > 99999:
			return false
		sh_idx_pre = int(b["shift_index"])
	# FM-1 · Validate frontier_claims early so rig_links, staging_racks, freight_routes, skycar_lines & frontier_state share exact claim locks!
	var fc_val: Array[String] = []
	if b.has("frontier_claims"):
		if not b["frontier_claims"] is Array:
			return false
		for raw_fc in b["frontier_claims"]:
			if not raw_fc is String or str(raw_fc).is_empty():
				return false
			if not (str(raw_fc) in fc_val):
				fc_val.append(str(raw_fc))
	var agrowth_val: Dictionary = BayArchipelagoGrowth.empty_growth_state()
	if b.has("archipelago_growth"):
		var raw_ag: Variant = b["archipelago_growth"]
		if not raw_ag is Dictionary:
			return false
		var agd: Dictionary = raw_ag
		var raw_dists: Variant = agd.get("districts", null)
		if not raw_dists is Dictionary:
			return false
		var clean_dists: Dictionary = (agrowth_val["districts"] as Dictionary)
		for dk in (raw_dists as Dictionary):
			if not dk is String or not (str(dk) in BayArchipelagoGrowth.VALID_DISTRICTS):
				return false
			var dv: Variant = (raw_dists as Dictionary)[dk]
			if not dv is Dictionary:
				return false
			var drec: Dictionary = dv
			var lv_v: Variant = drec.get("level", 0)
			var sh_v: Variant = drec.get("served_shifts", 0)
			var fr_v: Variant = drec.get("freight_tons", 0)
			var cm_v: Variant = drec.get("commutes", 0)
			var st_v: Variant = drec.get("stalls_open", 0)
			var lss_v: Variant = drec.get("last_served_shift", -1)
			if not _is_whole(lv_v) or int(lv_v) < 0 or int(lv_v) > 3:
				return false
			if not _is_whole(sh_v) or int(sh_v) < 0 or int(sh_v) > 99999:
				return false
			if not _is_whole(fr_v) or int(fr_v) < 0 or int(fr_v) > 999999:
				return false
			if not _is_whole(cm_v) or int(cm_v) < 0 or int(cm_v) > 999999:
				return false
			if not _is_whole(st_v) or int(st_v) < 0 or int(st_v) > 3:
				return false
			if not _is_whole(lss_v) or int(lss_v) < -1 or int(lss_v) > 99999:
				return false
			if int(st_v) != int(lv_v):
				return false
			# Strict cross-counter & shift_index invariants (blocks Shift-0 Lv-3 budget forgery & impossible counters!)
			if int(sh_v) == 0:
				if int(fr_v) != 0 or int(cm_v) != 0 or int(lss_v) != -1:
					return false
			else:
				if int(lss_v) < 0 or int(lss_v) > sh_idx_pre:
					return false
				if int(sh_v) > sh_idx_pre + 1 or int(sh_v) > int(lss_v) + 1:
					return false
				if int(fr_v) + int(cm_v) < int(sh_v):
					return false
			var crecord := {
				"level": int(lv_v),
				"served_shifts": int(sh_v),
				"freight_tons": int(fr_v),
				"commutes": int(cm_v),
				"stalls_open": int(st_v),
				"last_served_shift": int(lss_v),
			}
			if int(lv_v) != BayArchipelagoGrowth.compute_level(crecord):
				return false
			clean_dists[str(dk)] = crecord
		agrowth_val = {"districts": clean_dists}

	var hstates_val: Dictionary = {}
	if b.has("hub_states"):
		var raw_hs: Variant = b["hub_states"]
		if not raw_hs is Dictionary:
			return false
		for hid_k in (raw_hs as Dictionary):
			if not hid_k is String or NeighbourHubs._by_id(str(hid_k)).is_empty():
				return false
			var hrec: Variant = (raw_hs as Dictionary)[hid_k]
			if not hrec is Dictionary:
				return false
			var hd: Dictionary = hrec
			if hd.has("washer_repaired") and typeof(hd["washer_repaired"]) != TYPE_BOOL:
				return false
			for bool_f in ["sample_claimed", "frame_broken", "refurbished", "pump_repaired", "fuel_divert", "second_pontoon"]:
				if hd.has(bool_f) and typeof(hd[bool_f]) != TYPE_BOOL:
					return false
			for int_f in ["timber_lots", "stock_pos", "inbound_committed", "open_orders", "budget", "deliveries", "visits", "silk_lots", "weavers_active", "shifts_since_repair", "reserved_silk", "ore_bins", "fuel_hulk_drums", "awnings_built", "specialty_lots", "reef_baskets", "tender_spares", "priority_set_shift", "stock_lots", "salvage_lots", "tanker_drums", "biofuel_drums_left"]:
				if hd.has(int_f):
					if not _is_whole(hd[int_f]) or int(hd[int_f]) < 0 or int(hd[int_f]) > 99999:
						return false
			if hd.has("tanker_drums") and (not (str(hid_k) in ["orlov", "bellwater"]) or int(hd["tanker_drums"]) > 4):
				return false
			if hd.has("biofuel_drums_left") and (str(hid_k) != "far_lantern" or int(hd["biofuel_drums_left"]) > 4):
				return false
			if hd.has("silk_lots") and int(hd["silk_lots"]) > 4:
				return false
			if hd.has("ore_bins") and int(hd["ore_bins"]) > 4:
				return false
			if str(hid_k) == "kiln" and not bool(hd.get("pump_repaired", false)):
				if hd.has("ore_bins") and int(hd["ore_bins"]) > 2:
					return false
				if bool(hd.get("fuel_divert", false)):
					return false
			if hd.has("fuel_hulk_drums") and int(hd["fuel_hulk_drums"]) > 12:
				return false
			if hd.has("timber_lots") and int(hd["timber_lots"]) > 4:
				return false
			if hd.has("awnings_built") and int(hd["awnings_built"]) > 4:
				return false
			if (hd.has("awnings_built") or hd.has("specialty_lots")) and str(hid_k) != "orlov":
				return false
			if (hd.has("berth_priority") or hd.has("priority_set_shift") or hd.has("second_pontoon") or hd.has("reef_baskets") or hd.has("tender_spares")) and str(hid_k) != "far_lantern":
				return false
			if hd.has("stock_lots") and str(hid_k) != "bellwater":
				return false
			if hd.has("salvage_lots") and str(hid_k) != "blackwater":
				return false
			if (hd.has("pump_repaired") or hd.has("ore_bins") or hd.has("fuel_divert") or hd.has("fuel_hulk_drums")) and str(hid_k) != "kiln":
				return false
			if (hd.has("silk_lots") or hd.has("sample_claimed") or hd.has("weavers_active") or hd.has("frame_broken") or hd.has("shifts_since_repair")) and str(hid_k) != "wrens":
				return false
			if hd.has("specialty_lots") and int(hd["specialty_lots"]) > 3:
				return false
			if hd.has("reef_baskets") and int(hd["reef_baskets"]) > 6:
				return false
			if hd.has("tender_spares") and int(hd["tender_spares"]) > 3:
				return false
			if hd.has("stock_lots") and int(hd["stock_lots"]) > 4:
				return false
			if hd.has("salvage_lots") and int(hd["salvage_lots"]) > 3:
				return false
			if hd.has("berth_priority"):
				if not hd["berth_priority"] is String or not str(hd["berth_priority"]) in RAFT_PRIORITIES:
					return false
			if hd.has("open_orders") and int(hd["open_orders"]) > 3:
				return false
			var base_max_budget := 320 if str(hid_k) == "orlov" else (300 if str(hid_k) in ["kiln", "bellwater"] else (280 if str(hid_k) == "blackwater" else 260))
			var g_did := BayArchipelagoGrowth.district_for_hub(str(hid_k))
			var g_lvl := int(((agrowth_val["districts"] as Dictionary).get(g_did, {}) as Dictionary).get("level", 0)) if not g_did.is_empty() else 0
			var max_hub_budget := roundi(float(base_max_budget) * float(BayArchipelagoGrowth.BUDGET_MULTS[clampi(g_lvl, 0, 3)]))
			if hd.has("budget") and int(hd["budget"]) > max_hub_budget:
				return false
			if hd.has("weavers_active") and int(hd["weavers_active"]) > 2:
				return false
			if hd.has("reserved_silk"):
				if int(hd["reserved_silk"]) > 1:
					return false
				if str(hid_k) != "wrens" and int(hd["reserved_silk"]) > 0:
					return false
			if str(hid_k) == "wrens":
				var ssr_w := int(hd.get("shifts_since_repair", 0))
				var fb_w := bool(hd.get("frame_broken", false))
				if (ssr_w >= 3) != fb_w:
					return false
			if hd.has("last_review_clock") and (not _is_num(hd["last_review_clock"]) or float(hd["last_review_clock"]) < 0.0 or float(hd["last_review_clock"]) > float(d["clock"]) + 0.1):
				return false
			var clean_lq: Dictionary = {}
			if hd.has("locked_quote"):
				var raw_lq: Variant = hd["locked_quote"]
				if not raw_lq is Dictionary:
					return false
				if not (raw_lq as Dictionary).is_empty():
					if not str(hid_k) in ["jacks", "wrens", "kiln", "orlov", "far_lantern", "bellwater", "blackwater"]:
						return false
					var lqd: Dictionary = raw_lq
					if not lqd.get("op_id", "") is String or str(lqd.get("op_id", "")).is_empty():
						return false
					var max_lq_price := 65 if str(hid_k) == "orlov" else (60 if str(hid_k) in ["bellwater", "blackwater"] else (52 if str(hid_k) == "kiln" else (46 if str(hid_k) == "far_lantern" else (45 if str(hid_k) == "jacks" else 36))))
					if not _is_whole(lqd.get("price")) or int(lqd["price"]) < 1 or int(lqd["price"]) > max_lq_price:
						return false
					if not _is_num(lqd.get("expires_at")) or float(lqd["expires_at"]) < 0.0:
						return false
					if not _is_whole(lqd.get("qty", 1)) or int(lqd.get("qty", 1)) < 1 or int(lqd.get("qty", 1)) > 4:
						return false
					if lqd.has("reserved_silk"):
						if not _is_whole(lqd["reserved_silk"]) or int(lqd["reserved_silk"]) < 0 or int(lqd["reserved_silk"]) > 1:
							return false
						if str(hid_k) != "wrens" and int(lqd["reserved_silk"]) > 0:
							return false
					if lqd.has("weather_extended") and typeof(lqd["weather_extended"]) != TYPE_BOOL:
						return false
					clean_lq = {
						"op_id": str(lqd["op_id"]),
						"price": int(lqd["price"]),
						"expires_at": float(lqd["expires_at"]),
						"qty": int(lqd.get("qty", 1)),
					}
					if lqd.has("reserved_silk"):
						clean_lq["reserved_silk"] = int(lqd["reserved_silk"])
					if lqd.has("weather_extended"):
						clean_lq["weather_extended"] = bool(lqd["weather_extended"])
			var expected_inb := int(clean_lq.get("qty", 0)) if not clean_lq.is_empty() else 0
			if int(hd.get("inbound_committed", expected_inb)) != expected_inb:
				return false
			var expected_rsilk := int(clean_lq.get("reserved_silk", 0)) if not clean_lq.is_empty() else 0
			if hd.has("reserved_silk") and int(hd["reserved_silk"]) != expected_rsilk:
				return false
			var sl_val := int(hd.get("silk_lots", 2))
			if expected_rsilk > sl_val:
				return false
			var clean_hs := {
				"washer_repaired": bool(hd.get("washer_repaired", false)),
				"timber_lots": int(hd.get("timber_lots", 1)),
				"stock_pos": int(hd.get("stock_pos", 2)),
				"inbound_committed": expected_inb,
				"open_orders": int(hd.get("open_orders", 2)),
				"budget": int(hd.get("budget", 160)),
				"last_review_clock": float(hd.get("last_review_clock", 0.0)),
				"deliveries": int(hd.get("deliveries", 0)),
				"visits": int(hd.get("visits", 0)),
				"locked_quote": clean_lq,
			}
			if str(hid_k) == "wrens" or hd.has("silk_lots") or hd.has("sample_claimed"):
				if hd.has("crown_walked") and typeof(hd["crown_walked"]) != TYPE_BOOL:
					return false
				clean_hs["sample_claimed"] = bool(hd.get("sample_claimed", false))
				clean_hs["silk_lots"] = sl_val
				clean_hs["weavers_active"] = int(hd.get("weavers_active", 2))
				clean_hs["frame_broken"] = bool(hd.get("frame_broken", false))
				clean_hs["shifts_since_repair"] = int(hd.get("shifts_since_repair", 0))
				clean_hs["reserved_silk"] = expected_rsilk
				clean_hs["refurbished"] = bool(hd.get("refurbished", false))
				clean_hs["crown_walked"] = bool(hd.get("crown_walked", false))
			if str(hid_k) == "kiln" or hd.has("pump_repaired") or hd.has("ore_bins"):
				if hd.has("crown_lift_walked") and typeof(hd["crown_lift_walked"]) != TYPE_BOOL:
					return false
				clean_hs["pump_repaired"] = bool(hd.get("pump_repaired", false))
				clean_hs["ore_bins"] = int(hd.get("ore_bins", 2))
				clean_hs["fuel_divert"] = bool(hd.get("fuel_divert", false))
				clean_hs["fuel_hulk_drums"] = int(hd.get("fuel_hulk_drums", 2))
				clean_hs["crown_lift_walked"] = bool(hd.get("crown_lift_walked", false))
			if str(hid_k) == "orlov" or hd.has("awnings_built") or hd.has("specialty_lots"):
				clean_hs["awnings_built"] = int(hd.get("awnings_built", 0))
				clean_hs["specialty_lots"] = int(hd.get("specialty_lots", 2))
				if hd.has("tanker_drums"):
					clean_hs["tanker_drums"] = int(hd["tanker_drums"])
			if str(hid_k) == "far_lantern" or hd.has("berth_priority") or hd.has("second_pontoon"):
				clean_hs["berth_priority"] = str(hd.get("berth_priority", "unassigned"))
				clean_hs["priority_set_shift"] = int(hd.get("priority_set_shift", 0))
				clean_hs["second_pontoon"] = bool(hd.get("second_pontoon", false))
				clean_hs["reef_baskets"] = int(hd.get("reef_baskets", 2))
				clean_hs["tender_spares"] = int(hd.get("tender_spares", 0))
				if hd.has("biofuel_drums_left"):
					clean_hs["biofuel_drums_left"] = int(hd["biofuel_drums_left"])
			if str(hid_k) == "bellwater" or hd.has("stock_lots"):
				clean_hs["stock_lots"] = int(hd.get("stock_lots", 2))
				if hd.has("tanker_drums"):
					clean_hs["tanker_drums"] = int(hd["tanker_drums"])
			if str(hid_k) == "blackwater" or hd.has("salvage_lots"):
				clean_hs["salvage_lots"] = int(hd.get("salvage_lots", 2))
			hstates_val[str(hid_k)] = clean_hs
	var receipts_val: Array = []
	var rcpt_sum := 0
	if b.has("trade_receipts"):
		var raw_rc: Variant = b["trade_receipts"]
		if not raw_rc is Array or (raw_rc as Array).size() > 512:
			return false
		var seen_rc: Dictionary = {}
		for rr in (raw_rc as Array):
			if not rr is Dictionary:
				return false
			var rrd: Dictionary = rr
			var rop: Variant = rrd.get("op_id", "")
			if not rop is String or str(rop).is_empty() or seen_rc.has(str(rop)):
				return false
			seen_rc[str(rop)] = true
			var rhid: Variant = rrd.get("hub_id", "")
			if not rhid is String or (not str(rhid) in ["first_light", "sky_harbour", "atoll", "lanternmouth"] and NeighbourHubs._by_id(str(rhid)).is_empty()):
				return false
			var rbuy: Variant = rrd.get("buyer", "")
			if not rbuy is String or str(rbuy).is_empty():
				return false
			if not _is_whole(rrd.get("gross")) or int(rrd["gross"]) <= 0 or not _is_num(rrd.get("clock")) or float(rrd["clock"]) < 0.0:
				return false
			var ritems: Variant = rrd.get("items", {})
			if not ritems is Dictionary or (ritems as Dictionary).is_empty():
				return false
			var clean_ri: Dictionary = {}
			for rk in (ritems as Dictionary):
				if not rk is String or not str(rk) in RECEIPT_ITEMS or not _is_whole((ritems as Dictionary)[rk]) or int((ritems as Dictionary)[rk]) <= 0:
					return false
				clean_ri[str(rk)] = int((ritems as Dictionary)[rk])
			rcpt_sum += int(rrd["gross"])
			receipts_val.append({
				"op_id": str(rop),
				"hub_id": str(rhid),
				"buyer": str(rbuy),
				"items": clean_ri,
				"gross": int(rrd["gross"]),
				"clock": float(rrd["clock"]),
			})
	var comp_gross_val := 0
	if b.has("receipts_compacted_gross"):
		if not _is_whole(b["receipts_compacted_gross"]) or int(b["receipts_compacted_gross"]) < 0 or int(b["receipts_compacted_gross"]) > 99999999:
			return false
		comp_gross_val = int(b["receipts_compacted_gross"])
	elif not b.has("trade_receipts") and int(b.get("trade_income", 0)) > 0:
		comp_gross_val = int(b["trade_income"])
	if _is_whole(b.get("trade_income")) and comp_gross_val + rcpt_sum > int(b["trade_income"]):
		return false
	var cops_val: Dictionary = {}
	if b.has("completed_ops"):
		var raw_co: Variant = b["completed_ops"]
		if not raw_co is Dictionary or (raw_co as Dictionary).size() > 512:
			return false
		for ok_k in (raw_co as Dictionary):
			if not ok_k is String or str(ok_k).is_empty():
				return false
			var ov: Variant = (raw_co as Dictionary)[ok_k]
			if not ov is Dictionary or typeof((ov as Dictionary).get("ok")) != TYPE_BOOL:
				return false
			cops_val[str(ok_k)] = (ov as Dictionary).duplicate(true)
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
	var pieces_val: Array = []
	var seen_pids: Dictionary = {}
	var complete_pids: Dictionary = {}
	var complete_kit_by_pid: Dictionary = {}
	var complete_crane_eids: Dictionary = {}
	for raw_p in b["pieces"]:
		if not raw_p is Dictionary:
			return false
		var pd: Dictionary = raw_p
		var pid_v: Variant = pd.get("id")
		var kid_v: Variant = pd.get("kit_id")
		if not pid_v is String or str(pid_v).is_empty() or seen_pids.has(str(pid_v)):
			return false
		if not kid_v is String or str(kid_v).is_empty():
			return false
		var kp_res := KitCatalog.get_piece(str(kid_v))
		if kp_res == null:
			return false
		var ppos: Variant = _vec3(pd.get("pos"))
		if ppos == null or not _is_num(pd.get("yaw", 0.0)):
			return false
		var hp_v: Variant = pd.get("hp", kp_res.max_hp)
		if not _is_whole(hp_v) or int(hp_v) < 0 or int(hp_v) > kp_res.max_hp * 2:
			return false
		var st_s := "complete"
		if pd.has("state"):
			if not pd["state"] is String or not str(pd["state"]) in ["complete", "staged"]:
				return false
			st_s = str(pd["state"])
		var deliv_clean: Dictionary = {}
		if pd.has("delivered"):
			if not pd["delivered"] is Dictionary:
				return false
			for dk in (pd["delivered"] as Dictionary):
				var dq: Variant = (pd["delivered"] as Dictionary)[dk]
				if not dk is String or not kp_res.cost.has(str(dk)) or not _is_whole(dq):
					return false
				var req_c := int(kp_res.cost[str(dk)])
				if int(dq) < 0 or int(dq) > req_c:
					return false
				if int(dq) > 0:
					deliv_clean[str(dk)] = int(dq)
		var aprog := 1.0 if st_s == "complete" else 0.0
		if pd.has("assembly_progress"):
			if not _is_num(pd["assembly_progress"]) or float(pd["assembly_progress"]) < 0.0 or float(pd["assembly_progress"]) > 1.0:
				return false
			aprog = float(pd["assembly_progress"])
			if st_s == "staged" and aprog > 0.0:
				for ck in kp_res.cost:
					if int(deliv_clean.get(str(ck), 0)) < int(kp_res.cost[ck]):
						return false
		seen_pids[str(pid_v)] = true
		if st_s == "complete":
			complete_pids[str(pid_v)] = true
			complete_kit_by_pid[str(pid_v)] = str(kid_v)
		if st_s == "complete" and str(kid_v) in ["crane_davit", "heavy_gantry_crane"]:
			complete_crane_eids["piece:" + str(pid_v)] = true
		var p_out := {
			"id": str(pid_v),
			"kit_id": str(kid_v),
			"pos": [(ppos as Vector3).x, (ppos as Vector3).y, (ppos as Vector3).z],
			"yaw": float(pd.get("yaw", 0.0)),
			"hp": int(hp_v),
		}
		if st_s == "staged":
			p_out["state"] = "staged"
			p_out["delivered"] = deliv_clean
			p_out["assembly_progress"] = aprog
		pieces_val.append(p_out)
	var crane_val: Dictionary = {}
	if b.has("crane_states"):
		var raw_cs: Variant = b["crane_states"]
		if not raw_cs is Dictionary or (raw_cs as Dictionary).size() > 64:
			return false
		for ceid in (raw_cs as Dictionary):
			if not ceid is String or not complete_crane_eids.has(str(ceid)):
				return false
			var crecv: Variant = (raw_cs as Dictionary)[ceid]
			if not crecv is Dictionary:
				return false
			var crd: Dictionary = crecv
			var sload: Variant = crd.get("suspended_load", "")
			if not sload is String or (not str(sload).is_empty() and not str(sload) in CARGO_ITEMS):
				return false
			var c_ang: Variant = crd.get("angle", 0.0)
			var c_prog: Variant = crd.get("swing_progress", 0.0)
			var c_tgt: Variant = crd.get("target_eid", "")
			if not _is_num(c_ang) or absf(float(c_ang)) > 100.0 or not _is_num(c_prog):
				return false
			if float(c_prog) < 0.0 or float(c_prog) > 1.0:
				return false
			if not c_tgt is String:
				return false
			var ct_s := str(c_tgt)
			if not ct_s.is_empty() and not (ct_s.begins_with("piece:") or ct_s.begins_with("site:") or ct_s.begins_with("node:") or ct_s.begins_with("outpost:")):
				return false
			if crd.has("powered_token") and typeof(crd["powered_token"]) != TYPE_BOOL:
				return false
			crane_val[str(ceid)] = {
				"angle": float(c_ang),
				"suspended_load": str(sload),
				"target_eid": ct_s,
				"swing_progress": float(c_prog),
				"powered_token": bool(crd.get("powered_token", false)) if not str(sload).is_empty() else false,
			}
	var rl_val := []
	if b.has("rig_links"):
		if not b["rig_links"] is Array:
			return false
		var seen_lids: Dictionary = {}
		for raw_l in b["rig_links"]:
			if not raw_l is Dictionary:
				return false
			var ld: Dictionary = raw_l
			if not ld.get("id") is String or str(ld["id"]).is_empty() or seen_lids.has(str(ld["id"])):
				return false
			if not ld.get("from_id") is String or not ld.get("to_id") is String:
				return false
			if str(ld["from_id"]).is_empty() or str(ld["to_id"]).is_empty() or str(ld["from_id"]) == str(ld["to_id"]):
				return false
			var cargo: Variant = ld.get("carrying", "")
			var progress: Variant = ld.get("progress", 0.0)
			if not cargo is String or (cargo != "" and not cargo in CARGO_ITEMS) or not _is_num(progress):
				return false
			if float(progress) < 0.0 or float(progress) > 1.0:
				return false
			if ld.has("powered_token") and typeof(ld["powered_token"]) != TYPE_BOOL:
				return false
			var heavy_v := false
			if ld.has("heavy"):
				if typeof(ld["heavy"]) != TYPE_BOOL:
					return false
				heavy_v = bool(ld["heavy"])
			var hps_v := ""
			if ld.has("heavy_paid_site"):
				if not ld["heavy_paid_site"] is String:
					return false
				hps_v = str(ld["heavy_paid_site"])
				if not hps_v.is_empty() and not BayEngineering.is_valid_site_id_for_claims(hps_v, fc_val):
					return false
			var ufs_v := false
			if ld.has("upgraded_from_spool"):
				if typeof(ld["upgraded_from_spool"]) != TYPE_BOOL:
					return false
				ufs_v = bool(ld["upgraded_from_spool"])
			var cargo2_v := ""
			var prog2_v := 0.0
			var ptok2_v := false
			if ld.has("carrying_2"):
				if not ld["carrying_2"] is String or (str(ld["carrying_2"]) != "" and not str(ld["carrying_2"]) in CARGO_ITEMS):
					return false
				cargo2_v = str(ld["carrying_2"])
			if ld.has("progress_2"):
				if not _is_num(ld["progress_2"]) or float(ld["progress_2"]) < 0.0 or float(ld["progress_2"]) > 1.0:
					return false
				prog2_v = float(ld["progress_2"])
			if ld.has("powered_token_2"):
				if typeof(ld["powered_token_2"]) != TYPE_BOOL:
					return false
				ptok2_v = bool(ld["powered_token_2"])
			if not heavy_v and (not cargo2_v.is_empty() or not hps_v.is_empty() or ufs_v or ptok2_v):
				return false
			seen_lids[str(ld["id"])] = true
			var rl_entry := {
				"id": str(ld["id"]),
				"from_id": str(ld["from_id"]),
				"to_id": str(ld["to_id"]),
				"progress": float(progress),
				"carrying": cargo,
				"powered_token": bool(ld.get("powered_token", false)) if not str(cargo).is_empty() else false,
			}
			if heavy_v:
				rl_entry["heavy"] = true
				rl_entry["heavy_paid_site"] = hps_v
				rl_entry["upgraded_from_spool"] = ufs_v
				rl_entry["carrying_2"] = cargo2_v
				rl_entry["progress_2"] = prog2_v if not cargo2_v.is_empty() else 0.0
				rl_entry["powered_token_2"] = ptok2_v if not cargo2_v.is_empty() else false
			rl_val.append(rl_entry)
	var nb_val: Dictionary = {}
	if b.has("node_buffers"):
		if not b["node_buffers"] is Dictionary:
			return false
		var raw_nb: Dictionary = b["node_buffers"]
		for eid_k in raw_nb:
			if not eid_k is String or str(eid_k).is_empty():
				return false
			var arr_v: Variant = raw_nb[eid_k]
			var max_buf := 4 if str(eid_k).begins_with("site:") else 6
			if not arr_v is Array or (arr_v as Array).size() > max_buf:
				return false
			var clean_arr: Array[String] = []
			for it in arr_v:
				if not it is String or not str(it) in CARGO_ITEMS:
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
		var seen_rids: Dictionary = {}
		for raw_res in b["residents"]:
			if not raw_res is Dictionary:
				return false
			var rd: Dictionary = raw_res
			if not rd.get("id") is String or str(rd["id"]).is_empty() or seen_rids.has(str(rd["id"])):
				return false
			if not rd.get("name") is String or str(rd["name"]).is_empty() or not rd.get("role") is String:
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
			var carry_s := ""
			if rd.has("carry_res"):
				if not rd["carry_res"] is String or (not str(rd["carry_res"]).is_empty() and not str(rd["carry_res"]) in RESOURCES):
					return false
				carry_s = str(rd["carry_res"])
			seen_rids[str(rd["id"])] = true
			var r_out := {"id": str(rd["id"]), "name": str(rd["name"]), "role": str(rd["role"]), "job": job_s}
			if not carry_s.is_empty():
				r_out["carry_res"] = carry_s
			if rd.has("settled"):
				if typeof(rd["settled"]) != TYPE_BOOL:
					return false
				if bool(rd["settled"]):
					r_out["settled"] = true
			var is_short_r := false
			if rd.has("short_shift"):
				if typeof(rd["short_shift"]) != TYPE_BOOL:
					return false
				is_short_r = bool(rd["short_shift"])
				r_out["short_shift"] = is_short_r
			if rd.has("shift_cause"):
				if not rd["shift_cause"] is String or str(rd["shift_cause"]).length() > 120:
					return false
				var sc_s := str(rd["shift_cause"])
				if not is_short_r and not sc_s.is_empty() and sc_s != "Self-provisioned (first hand)":
					return false
				if not sc_s.is_empty():
					r_out["shift_cause"] = sc_s
			res_val.append(r_out)
	var fb_val := 0
	if b.has("fish_baskets"):
		if not _is_whole(b["fish_baskets"]) or int(b["fish_baskets"]) < 0 or int(b["fish_baskets"]) > 64:
			return false
		fb_val = int(b["fish_baskets"])
	var tm_val := 0
	if b.has("tavern_meals"):
		if not _is_whole(b["tavern_meals"]) or int(b["tavern_meals"]) < 0 or int(b["tavern_meals"]) > 32:
			return false
		tm_val = int(b["tavern_meals"])
	var sh_idx_val := 0
	if b.has("shift_index"):
		if not _is_whole(b["shift_index"]) or int(b["shift_index"]) < 0 or int(b["shift_index"]) > 99999:
			return false
		sh_idx_val = int(b["shift_index"])
	var clk_f := float(d["clock"])
	var sh_next_val := clk_f + SHIFT_SECONDS
	if b.has("shift_next_clock"):
		if not _is_num(b["shift_next_clock"]) or float(b["shift_next_clock"]) < 0.0:
			return false
		sh_next_val = float(b["shift_next_clock"])
		if sh_next_val < clk_f - SHIFT_SECONDS * 2.0 or sh_next_val > clk_f + SHIFT_SECONDS * 2.0:
			return false
	var srv_str_val := 0
	if b.has("served_shifts_streak"):
		if not _is_whole(b["served_shifts_streak"]) or int(b["served_shifts_streak"]) < 0 or int(b["served_shifts_streak"]) > 9999:
			return false
		srv_str_val = int(b["served_shifts_streak"])
	var mis_str_val := 0
	if b.has("missed_shifts_streak"):
		if not _is_whole(b["missed_shifts_streak"]) or int(b["missed_shifts_streak"]) < 0 or int(b["missed_shifts_streak"]) > 9999:
			return false
		mis_str_val = int(b["missed_shifts_streak"])
	if (srv_str_val > 0 and mis_str_val > 0) or srv_str_val > sh_idx_val or mis_str_val > sh_idx_val:
		return false
	var fss_val := 2
	if b.has("fish_seller_stock"):
		if not _is_whole(b["fish_seller_stock"]) or int(b["fish_seller_stock"]) < 0 or int(b["fish_seller_stock"]) > 4:
			return false
		fss_val = int(b["fish_seller_stock"])
	var fsn_val := clk_f + 5.0
	if b.has("fish_seller_next_clock"):
		if not _is_num(b["fish_seller_next_clock"]) or float(b["fish_seller_next_clock"]) < 0.0:
			return false
		fsn_val = float(b["fish_seller_next_clock"])
		if fsn_val > clk_f + 600.0:
			return false
	var shh_val: Array = []
	var seen_hh: Dictionary = {}
	var res_id_set: Dictionary = {}
	var settled_res_set: Dictionary = {}
	for r_chk in res_val:
		var rcd: Dictionary = r_chk
		var rcid := str(rcd["id"])
		res_id_set[rcid] = true
		if bool(rcd.get("settled", false)):
			settled_res_set[rcid] = true
	if b.has("settled_households"):
		if not b["settled_households"] is Array or (b["settled_households"] as Array).size() > 16:
			return false
		for raw_hh in (b["settled_households"] as Array):
			if not raw_hh is Dictionary:
				return false
			var hhd: Dictionary = raw_hh
			var hhid: Variant = hhd.get("id", "")
			if not hhid is String or str(hhid).is_empty() or seen_hh.has(str(hhid)):
				return false
			if not settled_res_set.has(str(hhid)):
				return false
			if not hhd.get("name", "") is String or str(hhd.get("name", "")).is_empty():
				return false
			if not hhd.get("role", "") is String or not str(hhd.get("job", "")) in CREW_JOBS:
				return false
			if not _is_whole(hhd.get("settled_shift", 0)) or int(hhd.get("settled_shift", 0)) < 0 or int(hhd.get("settled_shift", 0)) > sh_idx_val:
				return false
			if not _is_whole(hhd.get("basket_due_shift", 0)) or int(hhd.get("basket_due_shift", 0)) < int(hhd.get("settled_shift", 0)):
				return false
			var bid_v: Variant = hhd.get("building_id", "")
			if not bid_v is String or str(bid_v).length() > 64:
				return false
			seen_hh[str(hhid)] = true
			shh_val.append({
				"id": str(hhid),
				"name": str(hhd["name"]),
				"role": str(hhd["role"]),
				"job": str(hhd["job"]),
				"settled_shift": int(hhd.get("settled_shift", 0)),
				"basket_due_shift": int(hhd.get("basket_due_shift", 0)),
				"building_id": str(bid_v),
			})
	if seen_hh.size() != settled_res_set.size():
		return false
	var fl_ferry_fss := 1 if (hstates_val.has("far_lantern") and (bool((hstates_val["far_lantern"] as Dictionary).get("second_pontoon", false)) or str((hstates_val["far_lantern"] as Dictionary).get("berth_priority", "unassigned")) in ["ferry", "tender"])) else 0
	var max_fss := mini(4, 2 + mini(2, shh_val.size() + fl_ferry_fss))
	if fss_val > max_fss:
		return false
	var pcom_val: Dictionary = {}
	if b.has("pending_commuter"):
		var raw_pc: Variant = b["pending_commuter"]
		if not raw_pc is Dictionary:
			return false
		var pcd: Dictionary = raw_pc
		if not pcd.is_empty():
			var pcid: Variant = pcd.get("id", "")
			if not pcid is String or str(pcid).is_empty() or res_id_set.has(str(pcid)) or seen_hh.has(str(pcid)):
				return false
			if not pcd.get("name", "") is String or str(pcd.get("name", "")).is_empty():
				return false
			if not pcd.get("role", "") is String or not str(pcd.get("job", "")) in CREW_JOBS:
				return false
			var pcst: Variant = pcd.get("status", "offered")
			if not pcst is String or not str(pcst) in COMMUTER_STATUSES:
				return false
			if str(pcst) == "offered" and mis_str_val >= 2:
				return false
			pcom_val = {
				"id": str(pcid),
				"name": str(pcd["name"]),
				"role": str(pcd["role"]),
				"job": str(pcd["job"]),
				"status": str(pcst),
			}
	var chap_val: Dictionary = {}
	if b.has("chapters"):
		var raw_ch: Variant = b["chapters"]
		if not raw_ch is Dictionary or (raw_ch as Dictionary).size() > 16:
			return false
		for ch_k in (raw_ch as Dictionary):
			if not ch_k is String or str(ch_k).is_empty() or str(ch_k).length() > 48:
				return false
			var ch_v: Variant = (raw_ch as Dictionary)[ch_k]
			if not ch_v is Dictionary:
				return false
			var chd: Dictionary = ch_v
			if str(ch_k) == "dry_hook":
				var dhs: Variant = chd.get("state", "unseen")
				var dhm: Variant = chd.get("method", "")
				var dhc: Variant = chd.get("commissioned_clock", 0.0)
				if not dhs is String or not str(dhs) in DRY_HOOK_STATES:
					return false
				if not dhm is String or not str(dhm) in DRY_HOOK_METHODS:
					return false
				if not _is_num(dhc) or float(dhc) < 0.0:
					return false
				if str(dhs) == "complete":
					if str(dhm).is_empty() or float(dhc) > clk_f + 0.1:
						return false
				else:
					if not str(dhm).is_empty() or float(dhc) > 0.0:
						return false
				chap_val["dry_hook"] = {
					"state": str(dhs),
					"method": str(dhm),
					"commissioned_clock": float(dhc),
				}
			elif str(ch_k) == "cloth_over_door":
				var cds: Variant = chd.get("state", "unseen")
				var cdm: Variant = chd.get("method", "")
				var cdc: Variant = chd.get("commissioned_clock", 0.0)
				if not cds is String or not str(cds) in CLOTH_DOOR_STATES:
					return false
				if not cdm is String or not str(cdm) in CLOTH_DOOR_METHODS:
					return false
				if not _is_num(cdc) or float(cdc) < 0.0:
					return false
				if str(cds) == "complete":
					if str(cdm).is_empty() or float(cdc) > clk_f + 0.1:
						return false
				elif str(cds) == "unseen":
					if not str(cdm).is_empty() or float(cdc) > 0.0:
						return false
				else:
					if float(cdc) > 0.0:
						return false
				chap_val["cloth_over_door"] = {
					"state": str(cds),
					"method": str(cdm),
					"commissioned_clock": float(cdc),
				}
			elif str(ch_k) == "bell_below_rim":
				var brs: Variant = chd.get("state", "unseen")
				var brm: Variant = chd.get("method", "")
				var brc: Variant = chd.get("commissioned_clock", 0.0)
				if not brs is String or not str(brs) in BELL_RIM_STATES:
					return false
				if not brm is String or not str(brm) in BELL_RIM_METHODS:
					return false
				if not _is_num(brc) or float(brc) < 0.0:
					return false
				if str(brs) == "complete":
					if str(brm).is_empty() or float(brc) > clk_f + 0.1:
						return false
					if not hstates_val.has("kiln") or not bool((hstates_val["kiln"] as Dictionary).get("pump_repaired", false)):
						return false
				elif str(brs) == "unseen":
					if not str(brm).is_empty() or float(brc) > 0.0:
						return false
				else:
					if float(brc) > 0.0:
						return false
				chap_val["bell_below_rim"] = {
					"state": str(brs),
					"method": str(brm),
					"commissioned_clock": float(brc),
				}
			elif str(ch_k) == "place_on_raft":
				var prs: Variant = chd.get("state", "unseen")
				var prm: Variant = chd.get("method", "")
				var prc: Variant = chd.get("commissioned_clock", 0.0)
				if not prs is String or not str(prs) in PLACE_RAFT_STATES:
					return false
				if not prm is String or not str(prm) in PLACE_RAFT_METHODS:
					return false
				if not _is_num(prc) or float(prc) < 0.0:
					return false
				if str(prs) == "complete":
					if str(prm).is_empty() or float(prc) > clk_f + 0.1:
						return false
					if not hstates_val.has("far_lantern"):
						return false
					var fl_h: Dictionary = hstates_val["far_lantern"]
					if str(prm) == "second_pontoon" and not bool(fl_h.get("second_pontoon", false)):
						return false
					if str(prm) in ["ferry", "tender"] and str(fl_h.get("berth_priority", "unassigned")) == "unassigned" and not bool(fl_h.get("second_pontoon", false)):
						return false
				elif str(prs) == "unseen":
					if not str(prm).is_empty() or float(prc) > 0.0:
						return false
				else:
					if float(prc) > 0.0:
						return false
				chap_val["place_on_raft"] = {
					"state": str(prs),
					"method": str(prm),
					"commissioned_clock": float(prc),
				}
			elif str(ch_k) == "two_wakes":
				var tws: Variant = chd.get("state", "unseen")
				var twm: Variant = chd.get("method", "")
				var twc: Variant = chd.get("commissioned_clock", 0.0)
				if not tws is String or not str(tws) in TWO_WAKES_STATES:
					return false
				if not twm is String or not str(twm) in TWO_WAKES_METHODS:
					return false
				if not _is_num(twc) or float(twc) < 0.0:
					return false
				if str(tws) == "complete":
					if str(twm).is_empty() or float(twc) > clk_f + 0.1:
						return false
				elif str(tws) == "unseen":
					if not str(twm).is_empty() or float(twc) > 0.0:
						return false
				else:
					if float(twc) > 0.0:
						return false
				chap_val["two_wakes"] = {
					"state": str(tws),
					"method": str(twm),
					"commissioned_clock": float(twc),
				}
			elif str(ch_k) == "workshop_over_bay":
				var wbs: Variant = chd.get("state", "unseen")
				var wbm: Variant = chd.get("method", "")
				var wbc: Variant = chd.get("commissioned_clock", 0.0)
				if not wbs is String or not str(wbs) in WORKSHOP_BAY_STATES:
					return false
				if not wbm is String or not str(wbm) in WORKSHOP_BAY_METHODS:
					return false
				if not _is_num(wbc) or float(wbc) < 0.0:
					return false
				if str(wbs) == "complete":
					if str(wbm).is_empty() or float(wbc) > clk_f + 0.1:
						return false
				elif str(wbs) == "unseen":
					if not str(wbm).is_empty() or float(wbc) > 0.0:
						return false
				else:
					if float(wbc) > 0.0:
						return false
				chap_val["workshop_over_bay"] = {
					"state": str(wbs),
					"method": str(wbm),
					"commissioned_clock": float(wbc),
				}
			elif str(ch_k) == "last_ferry_mist":
				var lfs: Variant = chd.get("state", "unseen")
				var lfm: Variant = chd.get("method", "")
				var lfc: Variant = chd.get("commissioned_clock", 0.0)
				if not lfs is String or not str(lfs) in LAST_FERRY_STATES:
					return false
				if not lfm is String or not str(lfm) in LAST_FERRY_METHODS:
					return false
				if not _is_num(lfc) or float(lfc) < 0.0:
					return false
				if str(lfs) == "complete":
					if str(lfm).is_empty() or float(lfc) > clk_f + 0.1:
						return false
				elif str(lfs) in ["unseen", "declined"]:
					if not str(lfm).is_empty() or float(lfc) > 0.0:
						return false
				else:
					if float(lfc) > 0.0:
						return false
				chap_val["last_ferry_mist"] = {
					"state": str(lfs),
					"method": str(lfm),
					"commissioned_clock": float(lfc),
				}
			else:
				return false
	if hstates_val.has("far_lantern"):
		var fl_chk: Dictionary = hstates_val["far_lantern"]
		if int(fl_chk.get("priority_set_shift", 0)) > sh_idx_val:
			return false
	var fdr_val := 1
	if b.has("fuel_drums"):
		if not _is_whole(b["fuel_drums"]) or int(b["fuel_drums"]) < 0 or int(b["fuel_drums"]) > 999:
			return false
		fdr_val = int(b["fuel_drums"])
	var cap_ch_val := CAPSTAN_CHARGES_PER_DRUM
	if b.has("capstan_charges"):
		if not _is_whole(b["capstan_charges"]) or int(b["capstan_charges"]) < 0 or int(b["capstan_charges"]) > CAPSTAN_CHARGES_PER_DRUM:
			return false
		cap_ch_val = int(b["capstan_charges"])
	var ktow_val: Dictionary = {"casting_state": "floating", "pos": [1037.0, 0.9, -257.0], "towed_by": ""}
	if b.has("kiln_tow"):
		var raw_kt: Variant = b["kiln_tow"]
		if not raw_kt is Dictionary:
			return false
		var ktd: Dictionary = raw_kt
		var kcs: Variant = ktd.get("casting_state", "floating")
		var ktb: Variant = ktd.get("towed_by", "")
		if not kcs is String or not str(kcs) in CASTING_STATES:
			return false
		if not ktb is String or not str(ktb) in ["", "craft", "skiff"]:
			return false
		if (str(kcs) == "towed") != (not str(ktb).is_empty()):
			return false
		if str(ktb) == "skiff" and sk_val.is_empty():
			return false
		var kpos: Variant = _vec3(ktd.get("pos", [1037.0, 0.9, -257.0]))
		if kpos == null:
			return false
		if str(kcs) in ["delivered", "stored_stock"] and (not hstates_val.has("kiln") or not bool((hstates_val["kiln"] as Dictionary).get("pump_repaired", false))):
			return false
		var kv: Vector3 = kpos as Vector3
		ktow_val = {"casting_state": str(kcs), "pos": [kv.x, kv.y, kv.z], "towed_by": str(ktb)}
	var rcirc_val: Dictionary = {"atoll_baskets": 4, "missed_delivery": false, "second_ferry": false, "fish_delivered_by_skiff": 0, "last_reef_clock": clk_f, "delay_cycle": -1}
	if b.has("reef_circuit"):
		var raw_rcirc: Variant = b["reef_circuit"]
		if not raw_rcirc is Dictionary:
			return false
		var rcd: Dictionary = raw_rcirc
		if not _is_whole(rcd.get("atoll_baskets", 4)) or int(rcd.get("atoll_baskets", 4)) < 0 or int(rcd.get("atoll_baskets", 4)) > 6:
			return false
		if rcd.has("missed_delivery") and typeof(rcd["missed_delivery"]) != TYPE_BOOL:
			return false
		if rcd.has("second_ferry") and typeof(rcd["second_ferry"]) != TYPE_BOOL:
			return false
		if not _is_whole(rcd.get("fish_delivered_by_skiff", 0)) or int(rcd.get("fish_delivered_by_skiff", 0)) < 0 or int(rcd.get("fish_delivered_by_skiff", 0)) > 9999:
			return false
		if not _is_whole(rcd.get("delay_cycle", -1)) or int(rcd.get("delay_cycle", -1)) < -1 or int(rcd.get("delay_cycle", -1)) > 99999:
			return false
		var lrc_v: Variant = rcd.get("last_reef_clock", 0.0)
		if not _is_num(lrc_v) or float(lrc_v) < 0.0 or float(lrc_v) > clk_f + 0.1:
			return false
		rcirc_val = {
			"atoll_baskets": int(rcd.get("atoll_baskets", 4)),
			"missed_delivery": bool(rcd.get("missed_delivery", false)),
			"second_ferry": bool(rcd.get("second_ferry", false)),
			"fish_delivered_by_skiff": int(rcd.get("fish_delivered_by_skiff", 0)),
			"last_reef_clock": float(lrc_v),
			"delay_cycle": int(rcd.get("delay_cycle", -1)),
		}
	var hs_hull_val: Dictionary = {}
	var seen_maint_crew: Dictionary = {}
	var maint_craft_set: Dictionary = {}
	if b.has("hull_states"):
		var raw_hs_h: Variant = b["hull_states"]
		if not raw_hs_h is Dictionary:
			return false
		for hk in (raw_hs_h as Dictionary):
			if not hk is String or not str(hk) in CRAFT_IDS or not str(hk) in owned_val:
				return false
			var hdv: Variant = (raw_hs_h as Dictionary)[hk]
			if not hdv is Dictionary:
				return false
			var hdd: Dictionary = hdv
			var berth_s: Variant = hdd.get("berth_id", "first_light_slip" if str(hk) == str(d["craft_id"]) else "first_light_berth2")
			if not berth_s is String or not str(berth_s) in HULL_BERTHS:
				return false
			if not _is_whole(hdd.get("rotations", 0)) or int(hdd.get("rotations", 0)) < 0 or int(hdd.get("rotations", 0)) > 999:
				return false
			if hdd.has("service_due") and typeof(hdd["service_due"]) != TYPE_BOOL:
				return false
			if hdd.has("in_maintenance") and typeof(hdd["in_maintenance"]) != TYPE_BOOL:
				return false
			var ml_v: Variant = hdd.get("maint_left_s", 0.0)
			if not _is_num(ml_v) or float(ml_v) < 0.0 or float(ml_v) > 60.0:
				return false
			var lp_v: Variant = hdd.get("last_pilot_id", "")
			if not lp_v is String or str(lp_v).length() > 64:
				return false
			var mc_v: Variant = hdd.get("maint_crew_id", "")
			if not mc_v is String or str(mc_v).length() > 64:
				return false
			var in_m := bool(hdd.get("in_maintenance", false))
			if not in_m and (float(ml_v) > 0.01 or not str(mc_v).is_empty()):
				return false
			if in_m:
				if str(hk) == str(d["craft_id"]):
					return false
				maint_craft_set[str(hk)] = true
				if not str(mc_v).is_empty():
					if not res_id_set.has(str(mc_v)) or seen_maint_crew.has(str(mc_v)):
						return false
					seen_maint_crew[str(mc_v)] = true
			var rot_i := int(hdd.get("rotations", 0))
			var sd_b := bool(hdd.get("service_due", rot_i >= 3))
			if rot_i >= 3 and not sd_b:
				return false
			hs_hull_val[str(hk)] = {
				"berth_id": str(berth_s),
				"rotations": rot_i,
				"service_due": sd_b,
				"in_maintenance": in_m,
				"maint_left_s": float(ml_v),
				"last_pilot_id": str(lp_v),
				"maint_crew_id": str(mc_v),
			}
	var sr_val: Array = []
	var seen_sr_craft: Dictionary = {}
	if b.has("supply_routes"):
		if not b["supply_routes"] is Array or (b["supply_routes"] as Array).size() > 8:
			return false
		var seen_sr_pilot: Dictionary = {}
		for raw_sr in b["supply_routes"]:
			if not raw_sr is Dictionary:
				return false
			var srd: Dictionary = raw_sr
			var cid_sr: Variant = srd.get("craft_id")
			var hid_sr: Variant = srd.get("hub_id")
			if not cid_sr is String or not str(cid_sr) in CRAFT_IDS or not str(cid_sr) in owned_val:
				return false
			if not hid_sr is String or not str(hid_sr) in ["jacks", "wrens", "kiln", "crown_express"]:
				return false
			if not _is_num(srd.get("progress", 0.0)):
				return false
			var prog_sr := float(srd.get("progress", 0.0))
			if prog_sr < 0.0 or prog_sr > 1.0:
				return false
			# Legacy v1 unpaid route migration (SPRINTS.md:33): convert unbacked pre-S7 routes into paused rebookings with zero free goods!
			var is_legacy_unpaid := (not srd.has("stage")) and (not srd.has("outbound_cargo")) and (not bool(srd.get("fuel_paid", false)))
			var stage_s := "paused" if is_legacy_unpaid else str(srd.get("stage", "outbound" if prog_sr < 0.5 else "returning"))
			if not stage_s in ROUTE_STAGES:
				return false
			var rkind_s := str(srd.get("route_kind", "crown_strip" if str(hid_sr) == "crown_express" else "water"))
			if not rkind_s in ROUTE_KINDS:
				return false
			var orig_s := str(srd.get("origin_id", "wrens_crown" if rkind_s == "crown_strip" else "first_light"))
			if orig_s.length() > 48:
				return false
			var pid_sr: Variant = srd.get("pilot_id", "")
			if not pid_sr is String or str(pid_sr).length() > 64:
				return false
			if not str(pid_sr).is_empty() and not res_id_set.has(str(pid_sr)):
				return false
			var rpid_sr: Variant = srd.get("relief_pilot_id", "")
			if not rpid_sr is String or str(rpid_sr).length() > 64:
				return false
			if not str(rpid_sr).is_empty() and not res_id_set.has(str(rpid_sr)):
				return false
			var is_active_sr := not (stage_s in ["paused", "relieved"])
			if is_active_sr:
				if str(cid_sr) == str(d["craft_id"]):
					return false
				if seen_sr_craft.has(str(cid_sr)):
					return false
				seen_sr_craft[str(cid_sr)] = true
				if maint_craft_set.has(str(cid_sr)):
					return false
				if not str(pid_sr).is_empty():
					if seen_sr_pilot.has(str(pid_sr)) or seen_maint_crew.has(str(pid_sr)):
						return false
					seen_sr_pilot[str(pid_sr)] = true
			var clean_out_c: Dictionary = {}
			if srd.has("outbound_cargo"):
				if not srd["outbound_cargo"] is Dictionary:
					return false
				for ok_k in (srd["outbound_cargo"] as Dictionary):
					var oqv: Variant = (srd["outbound_cargo"] as Dictionary)[ok_k]
					if not ok_k is String or not str(ok_k) in CARGO_ITEMS or not _is_whole(oqv) or int(oqv) < 0 or int(oqv) > 32:
						return false
					if int(oqv) > 0:
						clean_out_c[str(ok_k)] = int(oqv)
			var clean_ret_c: Dictionary = {}
			if srd.has("return_cargo"):
				if not srd["return_cargo"] is Dictionary:
					return false
				for rk_k in (srd["return_cargo"] as Dictionary):
					var rqv: Variant = (srd["return_cargo"] as Dictionary)[rk_k]
					if not rk_k is String or not str(rk_k) in CARGO_ITEMS or not _is_whole(rqv) or int(rqv) < 0 or int(rqv) > 32:
						return false
					if int(rqv) > 0:
						clean_ret_c[str(rk_k)] = int(rqv)
			if not _is_whole(srd.get("reserved_scrip", 0)) or int(srd.get("reserved_scrip", 0)) < 0 or int(srd.get("reserved_scrip", 0)) > 9999:
				return false
			if not _is_whole(srd.get("fuel_cash", 0)) or int(srd.get("fuel_cash", 0)) < 0 or int(srd.get("fuel_cash", 0)) > 99:
				return false
			if not _is_whole(srd.get("pilot_share", 0)) or int(srd.get("pilot_share", 0)) < 0 or int(srd.get("pilot_share", 0)) > 500:
				return false
			if not _is_whole(srd.get("min_home_stock", 0)) or int(srd.get("min_home_stock", 0)) < 0 or int(srd.get("min_home_stock", 0)) > 999:
				return false
			if not _is_whole(srd.get("max_buy_price", 0)) or int(srd.get("max_buy_price", 0)) < 0 or int(srd.get("max_buy_price", 0)) > 999:
				return false
			if not _is_whole(srd.get("min_margin", 0)) or int(srd.get("min_margin", 0)) < -500 or int(srd.get("min_margin", 0)) > 999:
				return false
			if not _is_num(srd.get("stage_t", 0.0)) or float(srd.get("stage_t", 0.0)) < 0.0 or float(srd.get("stage_t", 0.0)) > 1.0:
				return false
			if not _is_num(srd.get("elapsed_s", 0.0)) or float(srd.get("elapsed_s", 0.0)) < 0.0 or float(srd.get("elapsed_s", 0.0)) > 3600.0:
				return false
			if not _is_num(srd.get("express_window_s", 0.0)) or float(srd.get("express_window_s", 0.0)) < 0.0 or float(srd.get("express_window_s", 0.0)) > 600.0:
				return false
			if not _is_num(srd.get("created_clock", 0.0)) or float(srd.get("created_clock", 0.0)) < 0.0 or float(srd.get("created_clock", 0.0)) > clk_f + 0.1:
				return false
			for bkey in ["fuel_paid", "used_drum", "aborted", "standing", "settled_hub", "settled_home", "saw_player_wake"]:
				if srd.has(bkey) and typeof(srd[bkey]) != TYPE_BOOL:
					return false
			var div_h: Variant = srd.get("divert_hub_id", "")
			if not div_h is String or (not str(div_h).is_empty() and not str(div_h) in ["first_light", "crown_express"] and NeighbourHubs._by_id(str(div_h)).is_empty()):
				return false
			var pr_s: Variant = "Legacy unpaid route — review & rebook at Hangar" if is_legacy_unpaid else srd.get("pause_reason", "")
			var lop_s: Variant = srd.get("leg_op_id", "")
			if not pr_s is String or str(pr_s).length() > 160 or not lop_s is String or str(lop_s).length() > 80:
				return false
			sr_val.append({
				"id": str(srd.get("id", "sr_%d" % (sr_val.size() + 1))),
				"craft_id": str(cid_sr),
				"hub_id": str(hid_sr),
				"origin_id": orig_s,
				"route_kind": rkind_s,
				"pilot_id": str(pid_sr),
				"relief_pilot_id": str(rpid_sr),
				"stage": stage_s,
				"progress": 0.0 if is_legacy_unpaid else prog_sr,
				"stage_t": float(srd.get("stage_t", 0.0)),
				"outbound_cargo": clean_out_c,
				"return_cargo": clean_ret_c,
				"reserved_scrip": int(srd.get("reserved_scrip", 0)),
				"fuel_paid": bool(srd.get("fuel_paid", false)),
				"used_drum": bool(srd.get("used_drum", false)),
				"fuel_cash": int(srd.get("fuel_cash", 0)),
				"aborted": bool(srd.get("aborted", false)),
				"pilot_share": int(srd.get("pilot_share", 0)),
				"express_window_s": float(srd.get("express_window_s", 0.0)),
				"elapsed_s": float(srd.get("elapsed_s", 0.0)),
				"divert_hub_id": str(div_h),
				"standing": false if is_legacy_unpaid else bool(srd.get("standing", true)),
				"min_home_stock": int(srd.get("min_home_stock", 0)),
				"max_buy_price": int(srd.get("max_buy_price", 0)),
				"min_margin": int(srd.get("min_margin", 0)),
				"pause_reason": str(pr_s),
				"leg_op_id": str(lop_s),
				"settled_hub": bool(srd.get("settled_hub", false)),
				"settled_home": bool(srd.get("settled_home", false)),
				"saw_player_wake": bool(srd.get("saw_player_wake", false)),
				"created_clock": float(srd.get("created_clock", 0.0)),
			})
	# Strictly forbid saves where 0 owned hulls remain idle/playable (even when supply_routes is absent/empty)!
	var locked_total := seen_sr_craft.size() + maint_craft_set.size()
	if locked_total >= owned_val.size():
		return false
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
	var ostocks_val: Dictionary = {}
	if b.has("outpost_stocks"):
		var raw_os: Variant = b["outpost_stocks"]
		if not raw_os is Dictionary:
			return false
		for osk in (raw_os as Dictionary):
			if not osk is String or not str(osk) in OUTPOST_SITE_IDS:
				return false
			var osv: Variant = (raw_os as Dictionary)[osk]
			if not _is_whole(osv) or int(osv) < 0 or int(osv) > OUTPOST_SHIFT_CAP * 2:
				return false
			ostocks_val[str(osk)] = int(osv)
	var sh_state_val: Dictionary = {}
	if b.has("sky_harbour_state"):
		var raw_shs: Variant = b["sky_harbour_state"]
		if not raw_shs is Dictionary:
			return false
		var shsd: Dictionary = raw_shs
		if not shsd.is_empty():
			var sh_berth: Variant = shsd.get("berth_id", "first_light")
			if not sh_berth is String or not _is_valid_sky_berth(str(sh_berth), fc_val, pieces_val):
				return false
			var sh_dock: Variant = shsd.get("dock_state", "patrol")
			if not sh_dock is String or not str(sh_dock) in SKY_DOCK_STATES:
				return false
			var sh_appt: Variant = shsd.get("approach_t", 0.0)
			if not _is_num(sh_appt) or float(sh_appt) < 0.0 or float(sh_appt) > 1.0:
				return false
			var sh_stores: Dictionary = {}
			if shsd.has("onboard_stores"):
				if not shsd["onboard_stores"] is Dictionary:
					return false
				for sk_r in (shsd["onboard_stores"] as Dictionary):
					if not sk_r is String or not str(sk_r) in RESOURCES:
						return false
					var sk_v: Variant = (shsd["onboard_stores"] as Dictionary)[sk_r]
					if not _is_whole(sk_v) or int(sk_v) < 0 or int(sk_v) > 9999:
						return false
					sh_stores[str(sk_r)] = int(sk_v)
			var sh_job: Dictionary = {"active": false, "recipe_id": "", "progress": 0.0, "outputs": [], "spools": 0, "op_id": ""}
			if shsd.has("workshop_job"):
				if not shsd["workshop_job"] is Dictionary:
					return false
				var wjd: Dictionary = shsd["workshop_job"]
				if wjd.has("active") and typeof(wjd["active"]) != TYPE_BOOL:
					return false
				var wj_rec: Variant = wjd.get("recipe_id", "")
				if not wj_rec is String or (not str(wj_rec).is_empty() and not str(wj_rec) in ["sky_smelt_bulk", "sky_rig_bulk"]):
					return false
				var wj_pr: Variant = wjd.get("progress", 0.0)
				if not _is_num(wj_pr) or float(wj_pr) < 0.0 or float(wj_pr) > 1.0:
					return false
				var wj_outs: Array[String] = []
				if wjd.has("outputs"):
					if not wjd["outputs"] is Array or (wjd["outputs"] as Array).size() > 24:
						return false
					for wo in (wjd["outputs"] as Array):
						if not wo is String or not str(wo) in RESOURCES:
							return false
						wj_outs.append(str(wo))
				if not _is_whole(wjd.get("spools", 0)) or int(wjd.get("spools", 0)) < 0 or int(wjd.get("spools", 0)) > 64:
					return false
				if wjd.has("op_id") and not wjd["op_id"] is String:
					return false
				var wj_act := bool(wjd.get("active", false))
				if wj_act and (str(wj_rec).is_empty() or wj_outs.is_empty()):
					return false
				sh_job = {
					"active": wj_act,
					"recipe_id": str(wj_rec),
					"progress": float(wj_pr),
					"outputs": wj_outs,
					"spools": int(wjd.get("spools", 0)),
					"op_id": str(wjd.get("op_id", "")),
				}
			var sh_q: Array[String] = []
			if shsd.has("lift_out_queue"):
				if not shsd["lift_out_queue"] is Array or (shsd["lift_out_queue"] as Array).size() > 48:
					return false
				for qm in (shsd["lift_out_queue"] as Array):
					if not qm is String or not str(qm) in RESOURCES:
						return false
					sh_q.append(str(qm))
			var sh_lit: Dictionary = {"active": false, "mat": "", "progress": 0.0, "held_reason": "", "spools": 0}
			if shsd.has("lift_in_transit"):
				if not shsd["lift_in_transit"] is Dictionary:
					return false
				var litd: Dictionary = shsd["lift_in_transit"]
				if litd.has("active") and typeof(litd["active"]) != TYPE_BOOL:
					return false
				var lmat: Variant = litd.get("mat", "")
				if not lmat is String or (not str(lmat).is_empty() and not str(lmat) in RESOURCES):
					return false
				var lpr: Variant = litd.get("progress", 0.0)
				if not _is_num(lpr) or float(lpr) < 0.0 or float(lpr) > 1.0:
					return false
				var lhr: Variant = litd.get("held_reason", "")
				if not lhr is String or not str(lhr) in ["", "pad_full", "wind_hold"]:
					return false
				if not _is_whole(litd.get("spools", 0)) or int(litd.get("spools", 0)) < 0 or int(litd.get("spools", 0)) > 64:
					return false
				var lit_act := bool(litd.get("active", false))
				if lit_act and str(lmat).is_empty():
					return false
				sh_lit = {
					"active": lit_act,
					"mat": str(lmat),
					"progress": float(lpr),
					"held_reason": str(lhr),
					"spools": int(litd.get("spools", 0)),
				}
			var sh_pad: Array[String] = []
			if shsd.has("pad_crates"):
				if not shsd["pad_crates"] is Array or (shsd["pad_crates"] as Array).size() > SKY_PAD_CAP:
					return false
				for pm in (shsd["pad_crates"] as Array):
					if not pm is String or not str(pm) in RESOURCES:
						return false
					sh_pad.append(str(pm))
			if shsd.has("pad_blocked") and typeof(shsd["pad_blocked"]) != TYPE_BOOL:
				return false
			var sh_buyers: Dictionary = {}
			if shsd.has("bulk_buyers"):
				if not shsd["bulk_buyers"] is Dictionary:
					return false
				for bbk in (shsd["bulk_buyers"] as Dictionary):
					if not bbk is String or not str(bbk) in BULK_BUYER_IDS:
						return false
					var bbdv: Variant = (shsd["bulk_buyers"] as Dictionary)[bbk]
					if not bbdv is Dictionary:
						return false
					var bbd: Dictionary = bbdv
					if not _is_whole(bbd.get("budget", 0)) or int(bbd.get("budget", 0)) < 0 or int(bbd.get("budget", 0)) > 2000:
						return false
					if not _is_whole(bbd.get("lots_bought", 0)) or int(bbd.get("lots_bought", 0)) < 0 or int(bbd.get("lots_bought", 0)) > 999:
						return false
					sh_buyers[str(bbk)] = {
						"budget": int(bbd.get("budget", 0)),
						"lots_bought": int(bbd.get("lots_bought", 0)),
					}
			var sh_ac: Dictionary = {"active": false, "buyer_id": "", "buyer_name": "", "stage": "idle", "progress": 0.0, "items": {}, "taken_onboard": {}, "gross": 0, "dispatch_fee": 0, "paid_with_drum": false, "op_id": "", "berth_id": "first_light", "wind_held": false, "shift_index": sh_idx_val}
			if shsd.has("active_contract"):
				if not shsd["active_contract"] is Dictionary:
					return false
				var acd: Dictionary = shsd["active_contract"]
				if acd.has("active") and typeof(acd["active"]) != TYPE_BOOL:
					return false
				var ac_bid: Variant = acd.get("buyer_id", "")
				if not ac_bid is String or (not str(ac_bid).is_empty() and not str(ac_bid) in BULK_BUYER_IDS):
					return false
				var ac_bname: Variant = acd.get("buyer_name", "")
				if not ac_bname is String:
					return false
				var ac_st: Variant = acd.get("stage", "idle")
				if not ac_st is String or not str(ac_st) in BULK_CONTRACT_STAGES:
					return false
				var ac_pr: Variant = acd.get("progress", 0.0)
				if not _is_num(ac_pr) or float(ac_pr) < 0.0 or float(ac_pr) > 1.0:
					return false
				var ac_items: Dictionary = {}
				if acd.has("items"):
					if not acd["items"] is Dictionary:
						return false
					for aik in (acd["items"] as Dictionary):
						if not aik is String or not str(aik) in CARGO_ITEMS:
							return false
						var aiv: Variant = (acd["items"] as Dictionary)[aik]
						if not _is_whole(aiv) or int(aiv) <= 0 or int(aiv) > 999:
							return false
						ac_items[str(aik)] = int(aiv)
				var ac_onb: Dictionary = {}
				if acd.has("taken_onboard"):
					if not acd["taken_onboard"] is Dictionary:
						return false
					for oik in (acd["taken_onboard"] as Dictionary):
						if not oik is String or not str(oik) in CARGO_ITEMS:
							return false
						var oiv: Variant = (acd["taken_onboard"] as Dictionary)[oik]
						if not _is_whole(oiv) or int(oiv) < 0 or int(oiv) > 999:
							return false
						if int(oiv) > 0:
							ac_onb[str(oik)] = int(oiv)
				if not _is_whole(acd.get("gross", 0)) or int(acd.get("gross", 0)) < 0 or int(acd.get("gross", 0)) > 9999:
					return false
				if not _is_whole(acd.get("dispatch_fee", 0)) or int(acd.get("dispatch_fee", 0)) < 0 or int(acd.get("dispatch_fee", 0)) > 999:
					return false
				if acd.has("paid_with_drum") and typeof(acd["paid_with_drum"]) != TYPE_BOOL:
					return false
				if acd.has("wind_held") and typeof(acd["wind_held"]) != TYPE_BOOL:
					return false
				var ac_op: Variant = acd.get("op_id", "")
				if not ac_op is String:
					return false
				var ac_br: Variant = acd.get("berth_id", "first_light")
				if not ac_br is String or not _is_valid_sky_berth(str(ac_br), fc_val, pieces_val):
					return false
				if bool(acd.get("active", false)) and (str(ac_bid).is_empty() or ac_items.is_empty() or int(acd.get("gross", 0)) <= 0 or str(ac_st) == "idle"):
					return false
				if not _is_whole(acd.get("shift_index", sh_idx_val)) or int(acd.get("shift_index", sh_idx_val)) < 0 or int(acd.get("shift_index", sh_idx_val)) > sh_idx_val:
					return false
				sh_ac = {
					"active": bool(acd.get("active", false)),
					"buyer_id": str(ac_bid),
					"buyer_name": str(ac_bname),
					"stage": str(ac_st),
					"progress": float(ac_pr),
					"items": ac_items,
					"taken_onboard": ac_onb,
					"gross": int(acd.get("gross", 0)),
					"dispatch_fee": int(acd.get("dispatch_fee", 0)),
					"paid_with_drum": bool(acd.get("paid_with_drum", false)),
					"op_id": str(ac_op),
					"berth_id": str(ac_br),
					"wind_held": bool(acd.get("wind_held", false)),
					"shift_index": int(acd.get("shift_index", sh_idx_val)),
				}
			if not _is_whole(shsd.get("charters_completed", 0)) or int(shsd.get("charters_completed", 0)) < 0 or int(shsd.get("charters_completed", 0)) > 9999:
				return false
			if not _is_whole(shsd.get("last_shift_restocked", 0)) or int(shsd.get("last_shift_restocked", 0)) < 0 or int(shsd.get("last_shift_restocked", 0)) > sh_idx_val:
				return false
			var sel_b: Variant = shsd.get("selected_buyer_id", "orlov_factor")
			if not sel_b is String or not str(sel_b) in BULK_BUYER_IDS:
				return false
			if not _is_whole(shsd.get("pending_spools", 0)) or int(shsd.get("pending_spools", 0)) < 0 or int(shsd.get("pending_spools", 0)) > 64:
				return false
			sh_state_val = {
				"berth_id": str(sh_berth),
				"dock_state": str(sh_dock),
				"approach_t": float(sh_appt),
				"onboard_stores": sh_stores,
				"workshop_job": sh_job,
				"lift_out_queue": sh_q,
				"lift_in_transit": sh_lit,
				"pad_crates": sh_pad,
				"pad_blocked": bool(shsd.get("pad_blocked", false)),
				"pending_spools": int(shsd.get("pending_spools", 0)),
				"bulk_buyers": sh_buyers,
				"active_contract": sh_ac,
				"charters_completed": int(shsd.get("charters_completed", 0)),
				"last_shift_restocked": int(shsd.get("last_shift_restocked", 0)),
				"selected_buyer_id": str(sel_b),
			}
	var civic_val: Dictionary = {}
	if b.has("civic_state"):
		var raw_cs: Variant = b["civic_state"]
		if not raw_cs is Dictionary:
			return false
		var csd: Dictionary = raw_cs
		if not csd.is_empty():
			var ev_pid: Variant = csd.get("evening_pilot_id", "")
			if not ev_pid is String or str(ev_pid).length() > 64:
				return false
			if not str(ev_pid).is_empty() and not res_id_set.has(str(ev_pid)):
				return false
			if not _is_whole(csd.get("evening_rotations", 0)) or int(csd.get("evening_rotations", 0)) < 0 or int(csd.get("evening_rotations", 0)) > 999:
				return false
			var ev_duty: Variant = csd.get("evening_duty_left_s", 0.0)
			if not _is_num(ev_duty) or float(ev_duty) < 0.0 or float(ev_duty) > 60.0:
				return false
			if float(ev_duty) > 0.0 and str(ev_pid).is_empty():
				return false
			var ev_last_sh: Variant = csd.get("evening_last_shift_run", -1)
			if not _is_whole(ev_last_sh) or int(ev_last_sh) < -1 or int(ev_last_sh) > sh_idx_val:
				return false
			var ev_poid: Variant = csd.get("evening_pending_oid", "")
			if not ev_poid is String or str(ev_poid).length() > 64:
				return false
			if not _is_num(csd.get("last_rotation_clock", -999.0)) or float(csd.get("last_rotation_clock", -999.0)) > clk_f + 0.1:
				return false
			if not _is_whole(csd.get("lit_windows", 0)) or int(csd.get("lit_windows", 0)) < 0 or int(csd.get("lit_windows", 0)) > 6:
				return false
			var lee_st: Variant = csd.get("lee_build_state", "none")
			if not lee_st is String or not str(lee_st) in LEE_BUILD_STATES:
				return false
			var lee_pr: Variant = csd.get("lee_build_progress", 0.0)
			if not _is_num(lee_pr) or float(lee_pr) < 0.0 or float(lee_pr) > 1.0:
				return false
			if str(lee_st) == "none" and float(lee_pr) > 0.001:
				return false
			if str(lee_st) == "built" and float(lee_pr) < 0.999:
				return false
			var lee_stk: Variant = csd.get("lee_market_stock", 0)
			if not _is_whole(lee_stk) or int(lee_stk) < 0 or int(lee_stk) > 3:
				return false
			if str(lee_st) != "built" and int(lee_stk) > 0:
				return false
			for bfk in ["timetable_open", "festival_active", "queue_board_up", "frontier_unlocked", "ambition_complete"]:
				if csd.has(bfk) and typeof(csd[bfk]) != TYPE_BOOL:
					return false
			var fest_clk: Variant = csd.get("festival_clock", 0.0)
			if not _is_num(fest_clk) or float(fest_clk) < 0.0 or float(fest_clk) > clk_f + 0.1:
				return false
			var is_fest := bool(csd.get("festival_active", false))
			var is_tt := bool(csd.get("timetable_open", false))
			if is_fest and not is_tt:
				return false
			var ev_rots := int(csd.get("evening_rotations", 0))
			if ev_rots >= 3 and str(lee_st) == "built":
				return false
			var qpid: Variant = csd.get("quieted_piece_id", "")
			var qlbl: Variant = csd.get("quieted_label", "")
			if not qpid is String or str(qpid).length() > 64 or not qlbl is String or str(qlbl).length() > 80:
				return false
			var q_up := bool(csd.get("queue_board_up", false))
			if q_up and mis_str_val < 2:
				return false
			if not str(qpid).is_empty() and (mis_str_val < 2 or not q_up or not complete_pids.has(str(qpid))):
				return false
			if not _is_whole(csd.get("recoveries_count", 0)) or int(csd.get("recoveries_count", 0)) < 0 or int(csd.get("recoveries_count", 0)) > 999:
				return false
			if not _is_whole(csd.get("collective_budget", 120)) or int(csd.get("collective_budget", 120)) < 0 or int(csd.get("collective_budget", 120)) > 180:
				return false
			if not _is_whole(csd.get("last_shift_restocked", 0)) or int(csd.get("last_shift_restocked", 0)) < 0 or int(csd.get("last_shift_restocked", 0)) > sh_idx_val:
				return false
			var cplots_clean: Dictionary = {}
			if csd.has("civic_plots"):
				if not csd["civic_plots"] is Dictionary:
					return false
				for cpk in (csd["civic_plots"] as Dictionary):
					if not cpk is String or not str(cpk) in CIVIC_PLOT_IDS:
						return false
					var cpv: Variant = (csd["civic_plots"] as Dictionary)[cpk]
					if not cpv is Dictionary:
						return false
					var cpd: Dictionary = cpv
					var cpst: Variant = cpd.get("status", "unoffered")
					if not cpst is String or not str(cpst) in CIVIC_PLOT_STATUSES:
						return false
					if cpd.has("use_alternate") and typeof(cpd["use_alternate"]) != TYPE_BOOL:
						return false
					var cppr: Variant = cpd.get("progress", 0.0)
					if not _is_num(cppr) or float(cppr) < 0.0 or float(cppr) > 1.0:
						return false
					if str(cpst) in ["unoffered", "offered", "postponed"] and float(cppr) > 0.001:
						return false
					if str(cpst) == "built" and float(cppr) < 0.999:
						return false
					var cpblk: Variant = cpd.get("blocked_by", "")
					if not cpblk is String or str(cpblk).length() > 80:
						return false
					cplots_clean[str(cpk)] = {
						"status": str(cpst),
						"use_alternate": bool(cpd.get("use_alternate", false)),
						"progress": float(cppr),
						"blocked_by": str(cpblk),
					}
			var pfc: Variant = csd.get("post_festival_choice", "")
			if not pfc is String or not str(pfc) in AMBITION_IDS:
				return false
			if not str(pfc).is_empty() and not is_fest:
				return false
			if not _is_whole(csd.get("ambition_progress", 0)) or int(csd.get("ambition_progress", 0)) < 0 or int(csd.get("ambition_progress", 0)) > 12:
				return false
			var amb_pr := int(csd.get("ambition_progress", 0))
			var amb_done := bool(csd.get("ambition_complete", false))
			var fr_open := bool(csd.get("frontier_unlocked", false))
			if amb_pr > 0 and (not is_fest or str(pfc).is_empty()):
				return false
			if amb_done and (not is_fest or str(pfc).is_empty() or amb_pr < 1):
				return false
			if fr_open and (not is_fest or not amb_done):
				return false
			# Cross-check chapters["last_ferry_mist"] against civic_state (forbid contradictory branch/festival records!)
			var lfc_chk: Dictionary = chap_val.get("last_ferry_mist", {}) as Dictionary
			if not lfc_chk.is_empty():
				var lf_st := str(lfc_chk.get("state", "unseen"))
				var lf_mt := str(lfc_chk.get("method", ""))
				if lf_st == "declined" and (is_fest or str(lee_st) != "none" or ev_rots >= 3):
					return false
				if lf_st == "complete":
					if not is_fest or not is_tt:
						return false
					if lf_mt == "evening_berth" and ev_rots < 3:
						return false
					if lf_mt == "lee_interchange" and str(lee_st) != "built":
						return false
			if not _is_whole(csd.get("challenges_completed", 0)) or int(csd.get("challenges_completed", 0)) < 0 or int(csd.get("challenges_completed", 0)) > 999:
				return false
			var act_ch_clean: Dictionary = {}
			if csd.has("active_challenge"):
				if not csd["active_challenge"] is Dictionary:
					return false
				var achd: Dictionary = csd["active_challenge"]
				if not achd.is_empty():
					if not achd.get("id", "") is String or not str(achd.get("id", "")) in CHALLENGE_IDS:
						return false
					if not achd.get("label", "") is String or str(achd.get("label", "")).length() > 120:
						return false
					if not _is_whole(achd.get("shift_index", 0)) or int(achd.get("shift_index", 0)) < 0 or int(achd.get("shift_index", 0)) > sh_idx_val:
						return false
					if not _is_whole(achd.get("reward", 0)) or int(achd.get("reward", 0)) <= 0 or int(achd.get("reward", 0)) > 35:
						return false
					if achd.has("done") and typeof(achd["done"]) != TYPE_BOOL:
						return false
					var ch_req_clean: Dictionary = {}
					var raw_creq: Variant = achd.get("inputs", {})
					if not raw_creq is Dictionary or (raw_creq as Dictionary).is_empty():
						return false
					for crk in (raw_creq as Dictionary):
						if not crk is String or not str(crk) in CARGO_ITEMS:
							return false
						var crv: Variant = (raw_creq as Dictionary)[crk]
						if not _is_whole(crv) or int(crv) <= 0 or int(crv) > 32:
							return false
						ch_req_clean[str(crk)] = int(crv)
					act_ch_clean = {
						"id": str(achd["id"]),
						"label": str(achd["label"]),
						"shift_index": int(achd.get("shift_index", 0)),
						"inputs": ch_req_clean,
						"reward": int(achd["reward"]),
						"done": bool(achd.get("done", false)),
					}
			civic_val = {
				"evening_pilot_id": str(ev_pid),
				"evening_rotations": ev_rots,
				"evening_duty_left_s": float(ev_duty),
				"evening_last_shift_run": int(ev_last_sh),
				"evening_pending_oid": str(ev_poid),
				"last_rotation_clock": float(csd.get("last_rotation_clock", -999.0)),
				"lit_windows": int(csd.get("lit_windows", 0)),
				"lee_build_state": str(lee_st),
				"lee_build_progress": float(lee_pr),
				"lee_market_stock": int(lee_stk),
				"timetable_open": is_tt,
				"festival_active": is_fest,
				"festival_clock": float(fest_clk),
				"queue_board_up": q_up,
				"quieted_piece_id": str(qpid),
				"quieted_label": str(qlbl),
				"recoveries_count": int(csd.get("recoveries_count", 0)),
				"collective_budget": int(csd.get("collective_budget", 120)),
				"last_shift_restocked": int(csd.get("last_shift_restocked", 0)),
				"civic_plots": cplots_clean,
				"post_festival_choice": str(pfc),
				"ambition_progress": amb_pr,
				"ambition_complete": amb_done,
				"frontier_unlocked": fr_open,
				"challenges_completed": int(csd.get("challenges_completed", 0)),
				"active_challenge": act_ch_clean,
			}
	# MA-1 / FM-1 · Strict validation of remote & claimed Frontier staging_racks, proven_blueprints & commissioned_pieces (additive, lossless on legacy v1 saves)
	var sracks_val: Dictionary = {}
	if b.has("staging_racks"):
		if not b["staging_racks"] is Dictionary:
			return false
		for rsid in (b["staging_racks"] as Dictionary):
			if not rsid is String or not BayEngineering.is_valid_site_id_for_claims(str(rsid), fc_val):
				return false
			var rkd: Variant = (b["staging_racks"] as Dictionary)[rsid]
			if not rkd is Dictionary:
				return false
			var rk_dict: Dictionary = rkd as Dictionary
			var rpos_v: Variant = _vec3(rk_dict.get("pos", [0.0, 0.0, 0.0]))
			if rpos_v == null:
				return false
			var rcap_v: Variant = rk_dict.get("cap", BayEngineering.RACK_CAP)
			if not _is_whole(rcap_v) or int(rcap_v) < 1 or int(rcap_v) > 64:
				return false
			var dspent_v: Variant = rk_dict.get("deposit_spent", 0)
			var site_spec := BayEngineering.site_by_id(str(rsid))
			var max_dc := 24 if BayEngineering.is_frontier_site_id(str(rsid)) else int(site_spec.get("deposit_charges", 12))
			if not _is_whole(dspent_v) or int(dspent_v) < 0 or int(dspent_v) > max_dc:
				return false
			var ritems_v: Variant = rk_dict.get("items", {})
			if not ritems_v is Dictionary:
				return false
			var ritems_clean: Dictionary = {}
			var rtot := 0
			for mk in (ritems_v as Dictionary):
				var mq: Variant = (ritems_v as Dictionary)[mk]
				if not mk is String or not (str(mk) in RESOURCES) or not _is_whole(mq) or int(mq) < 0 or int(mq) > int(rcap_v):
					return false
				if int(mq) > 0:
					ritems_clean[str(mk)] = int(mq)
					rtot += int(mq)
			if rtot > int(rcap_v):
				return false
			sracks_val[str(rsid)] = {
				"pos": [(rpos_v as Vector3).x, (rpos_v as Vector3).y, (rpos_v as Vector3).z],
				"items": ritems_clean,
				"cap": int(rcap_v),
				"deposit_spent": int(dspent_v),
			}
	var pbps_val: Array = []
	if b.has("proven_blueprints"):
		if not b["proven_blueprints"] is Array or (b["proven_blueprints"] as Array).size() > BayEngineering.MAX_BLUEPRINTS:
			return false
		var seen_bp_ids: Dictionary = {}
		for raw_bp in (b["proven_blueprints"] as Array):
			if not raw_bp is Dictionary:
				return false
			var bpd: Dictionary = raw_bp as Dictionary
			var bpid_v: Variant = bpd.get("id")
			var bpnm_v: Variant = bpd.get("name")
			if not bpid_v is String or str(bpid_v).is_empty() or seen_bp_ids.has(str(bpid_v)):
				return false
			if not bpnm_v is String or str(bpnm_v).is_empty():
				return false
			if typeof(bpd.get("commissioned", false)) != TYPE_BOOL or not bool(bpd.get("commissioned", false)):
				return false
			var okid_v: Variant = bpd.get("origin_kit_id", "")
			if not okid_v is String or KitCatalog.get_piece(str(okid_v)) == null:
				return false
			var pcs_v: Variant = bpd.get("pieces")
			if not pcs_v is Array or (pcs_v as Array).is_empty() or (pcs_v as Array).size() > BayEngineering.MAX_BP_PIECES:
				return false
			var pcs_clean: Array = []
			for raw_pc in (pcs_v as Array):
				if not raw_pc is Dictionary:
					return false
				var pcd: Dictionary = raw_pc as Dictionary
				var pkid := str(pcd.get("kit_id", ""))
				if KitCatalog.get_piece(pkid) == null:
					return false
				var rp_raw: Variant = pcd.get("rel_pos")
				if not rp_raw is Array or (rp_raw as Array).size() != 3:
					return false
				var rpa: Array = rp_raw as Array
				if not _is_num(rpa[0]) or not _is_num(rpa[1]) or not _is_num(rpa[2]):
					return false
				var rpv := Vector3(float(rpa[0]), float(rpa[1]), float(rpa[2]))
				if rpv.length() > 64.0 or not _is_num(pcd.get("rel_yaw", 0.0)):
					return false
				pcs_clean.append({
					"kit_id": pkid,
					"rel_pos": [rpv.x, rpv.y, rpv.z],
					"rel_yaw": float(pcd.get("rel_yaw", 0.0)),
				})
			var tc_v: Variant = bpd.get("total_cost")
			if not tc_v is Dictionary:
				return false
			var expect_cost := BayEngineering.compute_blueprint_cost(pcs_clean)
			if (tc_v as Dictionary).size() != expect_cost.size():
				return false
			for ck in expect_cost:
				if not (tc_v as Dictionary).has(ck) or not _is_whole((tc_v as Dictionary)[ck]) or int((tc_v as Dictionary)[ck]) != int(expect_cost[ck]):
					return false
			seen_bp_ids[str(bpid_v)] = true
			pbps_val.append({
				"id": str(bpid_v),
				"name": str(bpnm_v),
				"commissioned": true,
				"origin_kit_id": str(okid_v),
				"pieces": pcs_clean,
				"total_cost": expect_cost,
			})
	var comm_val: Array[String] = []
	if b.has("commissioned_pieces"):
		if not b["commissioned_pieces"] is Array:
			return false
		for raw_cp in (b["commissioned_pieces"] as Array):
			if not raw_cp is String or str(raw_cp).is_empty() or not complete_pids.has(str(raw_cp)):
				return false
			if not (str(raw_cp) in comm_val):
				comm_val.append(str(raw_cp))
	var pstate_val: Dictionary = {}
	if b.has("power_state"):
		if not b["power_state"] is Dictionary:
			return false
		var psd: Dictionary = b["power_state"] as Dictionary
		if not psd.is_empty():
			var bf_clean: Dictionary = {}
			if psd.has("boiler_fuel"):
				if not psd["boiler_fuel"] is Dictionary:
					return false
				for bpid in (psd["boiler_fuel"] as Dictionary):
					var bv: Variant = (psd["boiler_fuel"] as Dictionary)[bpid]
					if not bpid is String or str(complete_kit_by_pid.get(str(bpid), "")) != "steam_boiler_engine" or not _is_whole(bv) or int(bv) < 0 or int(bv) > 64:
						return false
					bf_clean[str(bpid)] = int(bv)
			var bc_clean: Dictionary = {}
			if psd.has("boiler_coke"):
				if not psd["boiler_coke"] is Dictionary:
					return false
				for bpid in (psd["boiler_coke"] as Dictionary):
					var bcv: Variant = (psd["boiler_coke"] as Dictionary)[bpid]
					if not bpid is String or str(complete_kit_by_pid.get(str(bpid), "")) != "steam_boiler_engine" or not _is_whole(bcv) or int(bcv) < 0 or int(bcv) > int(bf_clean.get(str(bpid), 0)):
						return false
					bc_clean[str(bpid)] = int(bcv)
			var bw_clean: Dictionary = {}
			if psd.has("boiler_water"):
				if not psd["boiler_water"] is Dictionary:
					return false
				for bpid in (psd["boiler_water"] as Dictionary):
					var wv: Variant = (psd["boiler_water"] as Dictionary)[bpid]
					if not bpid is String or str(complete_kit_by_pid.get(str(bpid), "")) != "steam_boiler_engine" or not _is_num(wv) or float(wv) < 0.0 or float(wv) > 1.0:
						return false
					bw_clean[str(bpid)] = float(wv)
			var df_clean: Dictionary = {}
			if psd.has("diesel_fuel"):
				if not psd["diesel_fuel"] is Dictionary:
					return false
				for dpid in (psd["diesel_fuel"] as Dictionary):
					var dv: Variant = (psd["diesel_fuel"] as Dictionary)[dpid]
					if not dpid is String or str(complete_kit_by_pid.get(str(dpid), "")) != "diesel_generator_engine" or not _is_whole(dv) or int(dv) < 0 or int(dv) > 32:
						return false
					df_clean[str(dpid)] = int(dv)
			var fw_clean: Dictionary = {}
			if psd.has("flywheel_charge"):
				if not psd["flywheel_charge"] is Dictionary:
					return false
				for fpid in (psd["flywheel_charge"] as Dictionary):
					var fv: Variant = (psd["flywheel_charge"] as Dictionary)[fpid]
					if not fpid is String or str(complete_kit_by_pid.get(str(fpid), "")) != "flywheel_governor" or not _is_num(fv) or float(fv) < 0.0 or float(fv) > 1.0:
						return false
					fw_clean[str(fpid)] = float(fv)
			var ov_clean: Dictionary = {}
			if psd.has("manual_override"):
				if not psd["manual_override"] is Dictionary:
					return false
				for opid in (psd["manual_override"] as Dictionary):
					var ovv: Variant = (psd["manual_override"] as Dictionary)[opid]
					if not opid is String or not BayPower.CONSUMER_LOADS.has(str(complete_kit_by_pid.get(str(opid), ""))) or typeof(ovv) != TYPE_BOOL:
						return false
					if bool(ovv):
						ov_clean[str(opid)] = true
			var gr_clean: Dictionary = {}
			if psd.has("gear_ratios"):
				if not psd["gear_ratios"] is Dictionary:
					return false
				for gpid in (psd["gear_ratios"] as Dictionary):
					var grv: Variant = (psd["gear_ratios"] as Dictionary)[gpid]
					if not gpid is String or str(complete_kit_by_pid.get(str(gpid), "")) != "brass_gear_wheel" or not grv is String or not (str(grv) in BayPower.VALID_GEAR_RATIOS):
						return false
					gr_clean[str(gpid)] = str(grv)
			var jam_clean: Array = []
			if psd.has("jammed_ids"):
				if not psd["jammed_ids"] is Array:
					return false
				for rj in (psd["jammed_ids"] as Array):
					if not rj is String or str(rj).is_empty() or not BayPower.CONSUMER_LOADS.has(str(complete_kit_by_pid.get(str(rj), ""))) or (str(rj) in jam_clean):
						return false
					jam_clean.append(str(rj))
			pstate_val = {
				"boiler_fuel": bf_clean,
				"boiler_coke": bc_clean,
				"boiler_water": bw_clean,
				"diesel_fuel": df_clean,
				"flywheel_charge": fw_clean,
				"manual_override": ov_clean,
				"gear_ratios": gr_clean,
				"jammed_ids": jam_clean,
			}
	var istations_val: Dictionary = {}
	if b.has("industry_stations"):
		var raw_is: Variant = b["industry_stations"]
		if not raw_is is Dictionary:
			return false
		var isd: Dictionary = raw_is
		for spid in isd:
			if not spid is String or str(spid).is_empty():
				return false
			var sk_id := str(complete_kit_by_pid.get(str(spid), ""))
			if not BayIndustry.is_station_kit(sk_id):
				return false
			var srec: Variant = isd[spid]
			if not srec is Dictionary:
				return false
			var srd: Dictionary = srec
			var r_id: Variant = srd.get("recipe_id", "")
			var allowed_recipes: Array = BayIndustry.STATION_RECIPES.get(sk_id, []) as Array
			if not r_id is String or not (str(r_id) in allowed_recipes):
				return false
			var raw_ib: Variant = srd.get("input_buf", {})
			if not raw_ib is Dictionary:
				return false
			var clean_ib: Dictionary = {}
			var ib_tot := 0
			for ibk in (raw_ib as Dictionary):
				if not ibk is String or not (str(ibk) in CARGO_ITEMS):
					return false
				var ibq: Variant = (raw_ib as Dictionary)[ibk]
				if not _is_whole(ibq) or int(ibq) < 0 or int(ibq) > BayIndustry.INPUT_BUF_CAP:
					return false
				if int(ibq) > 0:
					clean_ib[str(ibk)] = int(ibq)
					ib_tot += int(ibq)
			if ib_tot > BayIndustry.INPUT_BUF_CAP:
				return false
			var raw_or: Variant = srd.get("output_rack", [])
			if not raw_or is Array or (raw_or as Array).size() > BayIndustry.OUTPUT_RACK_CAP:
				return false
			var clean_or: Array = []
			for ori in (raw_or as Array):
				if not ori is String or not (str(ori) in CARGO_ITEMS):
					return false
				clean_or.append(str(ori))
			var prog_v: Variant = srd.get("progress", 0.0)
			var wear_v: Variant = srd.get("maintenance_wear", 0.0)
			if not _is_num(prog_v) or float(prog_v) < 0.0 or float(prog_v) > 1.0:
				return false
			if not _is_num(wear_v) or float(wear_v) < 0.0 or float(wear_v) > 1.0:
				return false
			var hlt_v: Variant = srd.get("halted_reason", "")
			if not hlt_v is String or str(hlt_v).length() > 96:
				return false
			istations_val[str(spid)] = {
				"recipe_id": str(r_id),
				"input_buf": clean_ib,
				"output_rack": clean_or,
				"progress": float(prog_v),
				"maintenance_wear": float(wear_v),
				"halted_reason": str(hlt_v),
			}
	var froutes_val: Dictionary = {"inclines": [], "commissioned_links": []}
	if b.has("freight_routes"):
		var raw_fr: Variant = b["freight_routes"]
		if not raw_fr is Dictionary:
			return false
		var frd: Dictionary = raw_fr
		var inc_clean: Array = []
		if frd.has("inclines"):
			if not frd["inclines"] is Array:
				return false
			var seen_iids: Dictionary = {}
			var seen_ipairs: Dictionary = {}
			for raw_inc in (frd["inclines"] as Array):
				if not raw_inc is Dictionary:
					return false
				var ind: Dictionary = raw_inc
				var iid_v: Variant = ind.get("id", "")
				var sp_v: Variant = ind.get("start_pid", "")
				var ep_v: Variant = ind.get("end_pid", "")
				if not iid_v is String or str(iid_v).is_empty() or seen_iids.has(str(iid_v)):
					return false
				if not sp_v is String or not ep_v is String or str(sp_v).is_empty() or str(ep_v).is_empty() or str(sp_v) == str(ep_v):
					return false
				var pair_k := ("%s|%s" % [str(sp_v), str(ep_v)]) if str(sp_v) < str(ep_v) else ("%s|%s" % [str(ep_v), str(sp_v)])
				if seen_ipairs.has(pair_k):
					return false
				if str(complete_kit_by_pid.get(str(sp_v), "")) != "funicular_station" or str(complete_kit_by_pid.get(str(ep_v), "")) != "funicular_station":
					return false
				var gr_v: Variant = ind.get("grade", 0.0)
				var ln_v: Variant = ind.get("length", 0.0)
				var tr_v: Variant = ind.get("tier", 1)
				var cm_v: Variant = ind.get("commissioned", false)
				var wr_v: Variant = ind.get("wear", 0.0)
				var dl_v: Variant = ind.get("deliveries", 0)
				var pw_v: Variant = ind.get("power_pid", str(sp_v))
				if not _is_num(gr_v) or float(gr_v) < 0.0 or float(gr_v) > 1.5:
					return false
				if not _is_num(ln_v) or float(ln_v) < 1.0 or float(ln_v) > 1000.0:
					return false
				if not _is_whole(tr_v) or int(tr_v) < 1 or int(tr_v) > 2:
					return false
				if typeof(cm_v) != TYPE_BOOL:
					return false
				if not _is_num(wr_v) or float(wr_v) < 0.0 or float(wr_v) > 1.0:
					return false
				if not _is_whole(dl_v) or int(dl_v) < 0 or int(dl_v) > 999999:
					return false
				if not pw_v is String or not (str(pw_v) in [str(sp_v), str(ep_v), ""]):
					return false
				var ps_v := ""
				if ind.has("paid_site"):
					if not ind["paid_site"] is String:
						return false
					ps_v = str(ind["paid_site"])
					if not ps_v.is_empty() and not BayEngineering.is_valid_site_id_for_claims(ps_v, fc_val):
						return false
				var ups_v := ""
				if ind.has("upgrade_paid_site"):
					if not ind["upgrade_paid_site"] is String:
						return false
					ups_v = str(ind["upgrade_paid_site"])
					if not ups_v.is_empty() and not BayEngineering.is_valid_site_id_for_claims(ups_v, fc_val):
						return false
				var fa_v := false
				if ind.has("free_author"):
					if typeof(ind["free_author"]) != TYPE_BOOL:
						return false
					fa_v = bool(ind["free_author"])
				var carts_v: Variant = ind.get("carts", [])
				if not carts_v is Array or (carts_v as Array).size() > int(tr_v):
					return false
				var carts_clean: Array = []
				for raw_ct in (carts_v as Array):
					if not raw_ct is Dictionary:
						return false
					var ctd: Dictionary = raw_ct
					var cm_m: Variant = ctd.get("mat", "")
					var cm_p: Variant = ctd.get("progress", 0.0)
					var cm_d: Variant = ctd.get("dir", 1)
					var cm_w: Variant = ctd.get("mass", 1.0)
					if not cm_m is String or not (str(cm_m) in CARGO_ITEMS):
						return false
					if not _is_num(cm_p) or float(cm_p) < 0.0 or float(cm_p) > 1.0:
						return false
					if not _is_whole(cm_d) or not (int(cm_d) in [-1, 1]):
						return false
					if not _is_num(cm_w) or float(cm_w) < 0.1 or float(cm_w) > 10.0:
						return false
					carts_clean.append({
						"mat": str(cm_m),
						"progress": float(cm_p),
						"dir": int(cm_d),
						"mass": float(cm_w),
					})
				seen_iids[str(iid_v)] = true
				seen_ipairs[pair_k] = true
				var inc_entry := {
					"id": str(iid_v),
					"start_pid": str(sp_v),
					"end_pid": str(ep_v),
					"grade": float(gr_v),
					"length": float(ln_v),
					"tier": int(tr_v),
					"commissioned": bool(cm_v),
					"wear": float(wr_v),
					"carts": carts_clean,
					"power_pid": str(pw_v) if not str(pw_v).is_empty() else str(sp_v),
					"deliveries": int(dl_v),
					"paid_site": ps_v,
					"upgrade_paid_site": ups_v,
					"free_author": fa_v,
				}
				inc_clean.append(inc_entry)
		var cl_clean: Array = []
		if frd.has("commissioned_links"):
			if not frd["commissioned_links"] is Array or (frd["commissioned_links"] as Array).size() > 512:
				return false
			for cl_raw in (frd["commissioned_links"] as Array):
				if not cl_raw is String or str(cl_raw).is_empty() or (str(cl_raw) in cl_clean):
					return false
				cl_clean.append(str(cl_raw))
		froutes_val = {"inclines": inc_clean, "commissioned_links": cl_clean}
	var slines_val: Array = []
	if b.has("skycar_lines"):
		if not b["skycar_lines"] is Array or (b["skycar_lines"] as Array).size() > 32:
			return false
		var active_flight_pilots: Dictionary = {}
		for sr_chk in sr_val:
			if sr_chk is Dictionary and not (str((sr_chk as Dictionary).get("stage", "paused")) in ["paused", "relieved"]):
				var sp_id := str((sr_chk as Dictionary).get("pilot_id", ""))
				if not sp_id.is_empty():
					active_flight_pilots[sp_id] = true
		var ev_op_chk := str(civic_val.get("evening_pilot_id", ""))
		if not ev_op_chk.is_empty() and float(civic_val.get("evening_duty_left_s", 0.0)) > 0.0:
			active_flight_pilots[ev_op_chk] = true
		var skycar_fare_rcpt_sum := 0
		for rc_sc in receipts_val:
			if rc_sc is Dictionary and (str((rc_sc as Dictionary).get("hub_id", "")) in ["first_light", "lanternmouth"]):
				var rci: Dictionary = (rc_sc as Dictionary).get("items", {}) as Dictionary
				if rci.has("commuter_fare"):
					skycar_fare_rcpt_sum += int((rc_sc as Dictionary).get("gross", 0))
		var piece_pos_by_pid: Dictionary = {}
		for pv_raw in pieces_val:
			if pv_raw is Dictionary and (pv_raw as Dictionary).get("pos") is Array and ((pv_raw as Dictionary)["pos"] as Array).size() == 3:
				var pva: Array = (pv_raw as Dictionary)["pos"] as Array
				piece_pos_by_pid[str((pv_raw as Dictionary).get("id", ""))] = Vector3(float(pva[0]), float(pva[1]), float(pva[2]))
		var active_maint_crew: Dictionary = {}
		for hk_chk in hs_hull_val:
			var hsd_chk: Dictionary = hs_hull_val[hk_chk] as Dictionary
			if bool(hsd_chk.get("in_maintenance", false)):
				var mc_id := str(hsd_chk.get("maint_crew_id", ""))
				if not mc_id.is_empty():
					active_maint_crew[mc_id] = true
		var seen_sl_ids: Dictionary = {}
		var seen_sl_stations: Dictionary = {}
		var seen_sl_ops: Dictionary = {}
		var seen_sl_pax: Dictionary = {}
		var total_sl_fares := 0
		for raw_sl in (b["skycar_lines"] as Array):
			if not raw_sl is Dictionary:
				return false
			var sld: Dictionary = raw_sl
			var slid_v: Variant = sld.get("id", "")
			var slnm_v: Variant = sld.get("name", "")
			var sta_v: Variant = sld.get("station_a_pid", "")
			var stb_v: Variant = sld.get("station_b_pid", "")
			var pla_v: Variant = sld.get("platform_a_pid", "")
			var plb_v: Variant = sld.get("platform_b_pid", "")
			if not slid_v is String or str(slid_v).is_empty() or seen_sl_ids.has(str(slid_v)):
				return false
			if not slnm_v is String or str(slnm_v).is_empty() or str(slnm_v).length() > 96:
				return false
			if not sta_v is String or not stb_v is String or str(sta_v).is_empty() or str(stb_v).is_empty() or str(sta_v) == str(stb_v):
				return false
			if str(complete_kit_by_pid.get(str(sta_v), "")) != "skycar_drive_station" or str(complete_kit_by_pid.get(str(stb_v), "")) != "skycar_drive_station":
				return false
			if seen_sl_stations.has(str(sta_v)) or seen_sl_stations.has(str(stb_v)):
				return false
			if not pla_v is String or not plb_v is String or str(pla_v).is_empty() or str(plb_v).is_empty() or str(pla_v) == str(plb_v):
				return false
			if str(complete_kit_by_pid.get(str(pla_v), "")) != "skycar_boarding_platform" or str(complete_kit_by_pid.get(str(plb_v), "")) != "skycar_boarding_platform":
				return false
			var tw_raw: Variant = sld.get("tower_pids", [])
			if not tw_raw is Array or (tw_raw as Array).size() > 16:
				return false
			var tw_clean: Array = []
			for rt in (tw_raw as Array):
				if not rt is String or str(complete_kit_by_pid.get(str(rt), "")) != "skycar_anchor_tower" or (str(rt) in tw_clean):
					return false
				tw_clean.append(str(rt))
			var pw_sc: Variant = sld.get("power_pid", str(sta_v))
			if not pw_sc is String or not (str(pw_sc) in [str(sta_v), str(stb_v), ""]):
				return false
			var op_v: Variant = sld.get("operator_id", "")
			if not op_v is String:
				return false
			var op_s := str(op_v)
			if not op_s.is_empty():
				if not res_id_set.has(op_s) or seen_sl_ops.has(op_s) or active_flight_pilots.has(op_s) or active_maint_crew.has(op_s):
					return false
				seen_sl_ops[op_s] = true
			var comm_sc: Variant = sld.get("commissioned", false)
			var tr_act: Variant = sld.get("test_run_active", false)
			var tr_prog: Variant = sld.get("test_run_progress", 0.0)
			var srv_open: Variant = sld.get("service_open", false)
			var hce_v: Variant = sld.get("hand_crank_evac", false)
			var creason_v: Variant = sld.get("closed_reason", "")
			if typeof(comm_sc) != TYPE_BOOL or typeof(tr_act) != TYPE_BOOL or typeof(srv_open) != TYPE_BOOL or typeof(hce_v) != TYPE_BOOL:
				return false
			if not _is_num(tr_prog) or float(tr_prog) < 0.0 or float(tr_prog) > 1.0:
				return false
			if not creason_v is String or str(creason_v).length() > 96:
				return false
			var fares_v: Variant = sld.get("fares_collected", 0)
			var trips_v: Variant = sld.get("trips_completed", 0)
			if not _is_whole(fares_v) or int(fares_v) < 0 or int(fares_v) > 9999999:
				return false
			if not _is_whole(trips_v) or int(trips_v) < 0 or int(trips_v) > 9999999:
				return false
			var ps_sc := ""
			if sld.has("paid_site"):
				if not sld["paid_site"] is String:
					return false
				ps_sc = str(sld["paid_site"])
				if not ps_sc.is_empty() and not BayEngineering.is_valid_site_id_for_claims(ps_sc, fc_val):
					return false
			var min_fares := int(trips_v) * BaySkycars.COMMUTER_FARE_SCRIP
			var lm_stations_ok := false
			if ps_sc == BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID) and piece_pos_by_pid.has(str(sta_v)) and piece_pos_by_pid.has(str(stb_v)):
				lm_stations_ok = LanternmouthTerrain.is_in_bounds(piece_pos_by_pid[str(sta_v)] as Vector3, 40.0) and LanternmouthTerrain.is_in_bounds(piece_pos_by_pid[str(stb_v)] as Vector3, 40.0)
			var max_fares := int(trips_v) * (BaySkycars.COMMUTER_FARE_SCRIP + 1) if lm_stations_ok else min_fares
			if int(fares_v) < min_fares or int(fares_v) > max_fares:
				return false
			if not bool(comm_sc):
				if bool(srv_open) or not op_s.is_empty() or int(fares_v) > 0 or int(trips_v) > 0:
					return false
			else:
				if bool(tr_act):
					return false
			if op_s.is_empty() and bool(srv_open):
				return false
			total_sl_fares += int(fares_v)
			var fa_sc := false
			if sld.has("free_author"):
				if typeof(sld["free_author"]) != TYPE_BOOL:
					return false
				fa_sc = bool(sld["free_author"])
			var cabs_raw: Variant = sld.get("cabins", [])
			if not cabs_raw is Array or (cabs_raw as Array).size() != 2:
				return false
			var cabs_clean: Array = []
			var seen_cids: Dictionary = {}
			for raw_cab in (cabs_raw as Array):
				if not raw_cab is Dictionary:
					return false
				var cbd: Dictionary = raw_cab
				var cid_v: Variant = cbd.get("id", "")
				if not cid_v is String or str(cid_v).is_empty() or seen_cids.has(str(cid_v)):
					return false
				var cpr_v: Variant = cbd.get("progress", 0.0)
				var cdr_v: Variant = cbd.get("dir", 1)
				var cst_v: Variant = cbd.get("state", "docked_a")
				var cdw_v: Variant = cbd.get("dwell", 0.0)
				var cor_v: Variant = cbd.get("origin_end", 0)
				if not _is_num(cpr_v) or float(cpr_v) < 0.0 or float(cpr_v) > 1.0:
					return false
				if not _is_whole(cdr_v) or not (int(cdr_v) in [-1, 1]):
					return false
				if not cst_v is String or not (str(cst_v) in BaySkycars.VALID_CABIN_STATES):
					return false
				if not _is_num(cdw_v) or float(cdw_v) < 0.0 or float(cdw_v) > 30.0:
					return false
				if not _is_whole(cor_v) or not (int(cor_v) in [0, 1]):
					return false
				if str(cst_v) == "docked_a" and float(cpr_v) > 0.01:
					return false
				if str(cst_v) == "docked_b" and float(cpr_v) < 0.99:
					return false
				var pax_raw: Variant = cbd.get("passengers", [])
				if not pax_raw is Array or (pax_raw as Array).size() > BaySkycars.CABIN_CAP:
					return false
				if not bool(comm_sc) and not (pax_raw as Array).is_empty():
					return false
				var pax_clean: Array = []
				for px_r in (pax_raw as Array):
					if not px_r is String or str(px_r).is_empty():
						return false
					var px_s := str(px_r)
					if not res_id_set.has(px_s) or seen_sl_pax.has(px_s) or active_flight_pilots.has(px_s) or active_maint_crew.has(px_s):
						return false
					seen_sl_pax[px_s] = true
					pax_clean.append(px_s)
				seen_cids[str(cid_v)] = true
				cabs_clean.append({
					"id": str(cid_v),
					"progress": float(cpr_v),
					"dir": int(cdr_v),
					"passengers": pax_clean,
					"state": str(cst_v),
					"dwell": float(cdw_v),
					"origin_end": int(cor_v),
				})
			seen_sl_ids[str(slid_v)] = true
			seen_sl_stations[str(sta_v)] = true
			seen_sl_stations[str(stb_v)] = true
			slines_val.append({
				"id": str(slid_v),
				"name": str(slnm_v),
				"station_a_pid": str(sta_v),
				"station_b_pid": str(stb_v),
				"platform_a_pid": str(pla_v),
				"platform_b_pid": str(plb_v),
				"tower_pids": tw_clean,
				"power_pid": str(pw_sc) if not str(pw_sc).is_empty() else str(sta_v),
				"operator_id": op_s,
				"commissioned": bool(comm_sc),
				"test_run_active": bool(tr_act),
				"test_run_progress": float(tr_prog),
				"service_open": bool(srv_open),
				"closed_reason": str(creason_v),
				"hand_crank_evac": bool(hce_v),
				"cabins": cabs_clean,
				"fares_collected": int(fares_v),
				"trips_completed": int(trips_v),
				"paid_site": ps_sc,
				"free_author": fa_sc,
			})
		for op_chk in seen_sl_ops:
			if seen_sl_pax.has(op_chk):
				return false
		if total_sl_fares > comp_gross_val + skycar_fare_rcpt_sum:
			return false
	# FM-1..FM-3 · Strict validation of additive frontier_state (lossless default when omitted on Phase IV / MA-7 v1 saves)
	var fstate_val: Dictionary = FrontierContent.empty_frontier_state()
	if b.has("frontier_state"):
		var raw_fs: Variant = b["frontier_state"]
		if not raw_fs is Dictionary:
			return false
		var fsd: Dictionary = raw_fs as Dictionary
		if not fsd.is_empty():
			var res_ids_all: Dictionary = {}
			for r_ev in res_val:
				res_ids_all[str((r_ev as Dictionary).get("id", ""))] = true
			var sets_clean: Dictionary = {}
			if fsd.has("settlements"):
				if not fsd["settlements"] is Dictionary:
					return false
				for cid_k in (fsd["settlements"] as Dictionary):
					if not cid_k is String or not (str(cid_k) in fc_val):
						return false
					if not bool(ProcgenFrontier.parse_chunk_id(str(cid_k)).get("ok", false)):
						return false
					var sd_v: Variant = (fsd["settlements"] as Dictionary)[cid_k]
					if not sd_v is Dictionary:
						return false
					var sd: Dictionary = sd_v as Dictionary
					var cspec := ProcgenFrontier.describe_chunk_id(str(cid_k))
					if cspec.is_empty():
						return false
					var bid_v: Variant = sd.get("biome_id", "")
					if not bid_v is String or str(bid_v) != str(cspec["biome_id"]):
						return false
					var dp_v: Variant = _vec3(sd.get("dock_pos"))
					var cp_v: Variant = _vec3(sd.get("crown_pos"))
					if dp_v == null or cp_v == null:
						return false
					var exp_dp: Vector3 = cspec["dock_pos"]
					var exp_cp: Vector3 = ProcgenFrontier.crown_surface(cspec).get("pos", Vector3.ZERO)
					if (dp_v as Vector3).distance_to(exp_dp) > 0.25 or (cp_v as Vector3).distance_to(exp_cp) > 0.25:
						return false
					var lvl_v: Variant = sd.get("level", 0)
					var srv_v: Variant = sd.get("served_shifts", 0)
					var ft_v: Variant = sd.get("freight_tons", 0)
					var cm_v: Variant = sd.get("commutes", 0)
					var cs_v: Variant = sd.get("convoy_stock", 0)
					var vc_v: Variant = sd.get("vein_charges", 14)
					var lss_v: Variant = sd.get("last_served_shift", -1)
					if not _is_whole(lvl_v) or int(lvl_v) < 0 or int(lvl_v) > 3:
						return false
					if not _is_whole(srv_v) or int(srv_v) < 0 or int(srv_v) > sh_idx_val + 1:
						return false
					if not _is_whole(lss_v) or int(lss_v) < -1 or int(lss_v) > sh_idx_val:
						return false
					if not _is_whole(ft_v) or int(ft_v) < 0 or int(ft_v) > 99999:
						return false
					if not _is_whole(cm_v) or int(cm_v) < 0 or int(cm_v) > 99999:
						return false
					if int(srv_v) == 0:
						if int(lss_v) != -1 or int(ft_v) != 0 or int(cm_v) != 0:
							return false
					else:
						if int(lss_v) < 0 or int(srv_v) > int(lss_v) + 1 or (int(ft_v) + int(cm_v)) < int(srv_v):
							return false
					var max_cs := mini(FrontierContent.MAX_SHIFT_CONVOY_STOCK, FrontierContent.BASE_SHIFT_CONVOY_STOCK + int(lvl_v) * 2)
					var max_v := mini(24, 14 + int(lvl_v) * 3)
					if not _is_whole(cs_v) or int(cs_v) < 0 or int(cs_v) > max_cs:
						return false
					if not _is_whole(vc_v) or int(vc_v) < 0 or int(vc_v) > max_v:
						return false
					var fsid_chk := BayEngineering.frontier_site_id(str(cid_k))
					if sracks_val.has(fsid_chk):
						var d_sp := int((sracks_val[fsid_chk] as Dictionary).get("deposit_spent", 0))
						if d_sp > max_v or int(vc_v) != maxi(0, max_v - d_sp):
							return false
					elif int(vc_v) != max_v:
						return false
					if typeof(sd.get("raid_blockaded", false)) != TYPE_BOOL or typeof(sd.get("mast_built", false)) != TYPE_BOOL:
						return false
					var has_fm := _has_complete_frontier_mast_in_pieces(str(cid_k), pieces_val)
					if bool(sd.get("mast_built", false)) != has_fm:
						return false
					var clean_s := {
						"biome_id": str(bid_v),
						"dock_pos": [(dp_v as Vector3).x, (dp_v as Vector3).y, (dp_v as Vector3).z],
						"crown_pos": [(cp_v as Vector3).x, (cp_v as Vector3).y, (cp_v as Vector3).z],
						"level": int(lvl_v),
						"served_shifts": int(srv_v),
						"freight_tons": int(ft_v),
						"commutes": int(cm_v),
						"convoy_stock": int(cs_v),
						"vein_charges": int(vc_v),
						"raid_blockaded": bool(sd.get("raid_blockaded", false)),
						"mast_built": bool(sd.get("mast_built", false)),
						"last_served_shift": int(lss_v),
					}
					if int(lvl_v) != FrontierContent.compute_settlement_level(clean_s):
						return false
					sets_clean[str(cid_k)] = clean_s
			var pcrew_clean: Array = []
			if fsd.has("pioneer_crew"):
				if not fsd["pioneer_crew"] is Array:
					return false
				if not (fsd["pioneer_crew"] as Array).is_empty() and fc_val.is_empty():
					return false
				var active_fl_pc: Dictionary = {}
				for sr_pc in sr_val:
					if sr_pc is Dictionary and not (str((sr_pc as Dictionary).get("stage", "paused")) in ["paused", "relieved"]):
						var pid_pc := str((sr_pc as Dictionary).get("pilot_id", ""))
						if not pid_pc.is_empty():
							active_fl_pc[pid_pc] = true
				var ev_pc := str(civic_val.get("evening_pilot_id", ""))
				if not ev_pc.is_empty() and float(civic_val.get("evening_duty_left_s", 0.0)) > 0.0:
					active_fl_pc[ev_pc] = true
				var active_mt_pc: Dictionary = {}
				for hk_pc in hs_hull_val:
					var hd_pc: Dictionary = hs_hull_val[hk_pc] as Dictionary
					if bool(hd_pc.get("in_maintenance", false)):
						var mc_pc := str(hd_pc.get("maint_crew_id", ""))
						if not mc_pc.is_empty():
							active_mt_pc[mc_pc] = true
				var ppos_by_id: Dictionary = {}
				for p_pc in pieces_val:
					if p_pc is Dictionary:
						var p_arr: Array = (p_pc as Dictionary).get("pos", [0.0, 0.0, 0.0]) as Array
						if p_arr.size() >= 3:
							ppos_by_id[str((p_pc as Dictionary).get("id", ""))] = Vector2(float(p_arr[0]), float(p_arr[2])).length()
				var inner_sc_crew: Dictionary = {}
				for sl_pc in slines_val:
					if sl_pc is Dictionary:
						var sl_d: Dictionary = sl_pc as Dictionary
						var ra_r := float(ppos_by_id.get(str(sl_d.get("station_a_pid", "")), 0.0))
						var rb_r := float(ppos_by_id.get(str(sl_d.get("station_b_pid", "")), 0.0))
						if ra_r < 4000.0 and rb_r < 4000.0:
							var sop := str(sl_d.get("operator_id", ""))
							if not sop.is_empty():
								inner_sc_crew[sop] = true
							for cb_pc in (sl_d.get("cabins", []) as Array):
								if cb_pc is Dictionary:
									for px_pc in ((cb_pc as Dictionary).get("passengers", []) as Array):
										inner_sc_crew[str(px_pc)] = true
				var seen_pc: Dictionary = {}
				for raw_pc in (fsd["pioneer_crew"] as Array):
					if not raw_pc is String or str(raw_pc).is_empty() or seen_pc.has(str(raw_pc)) or not res_ids_all.has(str(raw_pc)):
						return false
					if active_fl_pc.has(str(raw_pc)) or active_mt_pc.has(str(raw_pc)) or inner_sc_crew.has(str(raw_pc)):
						return false
					seen_pc[str(raw_pc)] = true
					pcrew_clean.append(str(raw_pc))
			var fch_v: Variant = fsd.get("frontier_charters_completed", 0)
			if not _is_whole(fch_v) or int(fch_v) < 0 or int(fch_v) > 99999:
				return false
			var total_sh_charters := int(sh_state_val.get("charters_completed", 0))
			if int(fch_v) > 0 and (fc_val.is_empty() or int(fch_v) > total_sh_charters):
				return false
			fstate_val = {
				"settlements": sets_clean,
				"pioneer_crew": pcrew_clean,
				"frontier_charters_completed": int(fch_v),
			}
	for rsid_c in sracks_val:
		if BayEngineering.is_frontier_site_id(str(rsid_c)):
			var cid_c := BayEngineering.chunk_id_from_site(str(rsid_c))
			if not (fstate_val["settlements"] as Dictionary).has(cid_c):
				if int((sracks_val[rsid_c] as Dictionary).get("deposit_spent", 0)) > 14:
					return false
	var settings: Variant = d.get("settings")
	if not settings is Dictionary or typeof((settings as Dictionary).get("peaceful_harbour")) != TYPE_BOOL:
		return false
	# LB-2..LB-5 · Strict atomic validation of optional additive lanternmouth_state BEFORE mutating any fields
	var lm_state_val: Dictionary = LanternmouthController.empty_state()
	if b.has("lanternmouth_state"):
		var lm_v := LanternmouthController.validate_state(b["lanternmouth_state"], clk_f, LanternmouthTerrain.CHUNK_ID in fc_val)
		if not bool(lm_v.get("ok", false)):
			return false
		lm_state_val = lm_v["state"] as Dictionary
	var slung_val: Array = []
	if b.has("slung_crates"):
		if not (b["slung_crates"] is Array) or (b["slung_crates"] as Array).size() > 4:
			return false
		for raw_sc in (b["slung_crates"] as Array):
			if not (raw_sc is Dictionary):
				return false
			var scd: Dictionary = raw_sc as Dictionary
			for sck in scd:
				if not (str(sck) in ["id", "yield"]):
					return false
			if not (scd.get("id") is String) or str(scd["id"]).is_empty() or str(scd["id"]).length() > 64:
				return false
			if not (scd.get("yield") is Dictionary) or (scd["yield"] as Dictionary).is_empty():
				return false
			var y_clean: Dictionary = {}
			for yk in (scd["yield"] as Dictionary):
				if not (yk is String) or not (str(yk) in RESOURCES):
					return false
				var yv: Variant = (scd["yield"] as Dictionary)[yk]
				if not _is_whole(yv) or int(yv) <= 0 or int(yv) > 16:
					return false
				y_clean[str(yk)] = int(yv)
			slung_val.append({"id": str(scd["id"]), "yield": y_clean})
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
		resources[r] = int(res_clean[r])
	salvage_spent = (spent as Dictionary).duplicate()
	source_partial_spent = partial_val
	tide_rack_stock = tide_stock_val
	tide_next_clock = tide_clk_val
	crane_states = crane_val
	person_memory = pmem_val
	deposited_crates = dc_val
	regional_loads = (loads as Dictionary).duplicate()
	vehicle_cargo = vcargo_val
	hub_states = hstates_val
	trade_receipts = receipts_val
	receipts_compacted_gross = comp_gross_val
	completed_ops = cops_val
	next_lot_id = next_lot_val
	sync_regional_mirror()
	scrip = int(b["scrip"])
	trade_income = int(b["trade_income"])
	cable_spools = sp_val
	pieces = pieces_val
	rig_links = rl_val
	node_buffers = nb_val
	terrain_stamps = stamps_val
	unlocked_blueprints = bp_val
	claimed_outposts = op_val
	frontier_claims = fc_val
	frontier_wrecks_looted = fw_val
	frontier_havens_cleared = fh_val
	residents = res_val
	fish_baskets = fb_val
	tavern_meals = tm_val
	shift_index = sh_idx_val
	shift_next_clock = sh_next_val
	served_shifts_streak = srv_str_val
	missed_shifts_streak = mis_str_val
	fish_seller_stock = fss_val
	fish_seller_next_clock = fsn_val
	pending_commuter = pcom_val
	settled_households = shh_val
	chapters = chap_val
	fuel_drums = fdr_val
	capstan_charges = cap_ch_val
	kiln_tow = ktow_val
	reef_circuit = rcirc_val
	supply_routes = sr_val
	hull_states = hs_hull_val
	carrier_upgrades = cu_val
	sky_harbour_docked = bool(b.get("sky_harbour_docked", false))
	outpost_stocks = ostocks_val
	sky_harbour_state = sh_state_val
	civic_state = civic_val
	staging_racks = sracks_val
	proven_blueprints = pbps_val
	commissioned_pieces = comm_val
	power_state = pstate_val
	industry_stations = istations_val
	freight_routes = froutes_val
	skycar_lines = slines_val
	archipelago_growth = agrowth_val
	frontier_state = fstate_val
	lanternmouth_state = lm_state_val
	slung_crates = slung_val
	peaceful_harbour = bool((settings as Dictionary)["peaceful_harbour"])
	return true

func has_vehicle_cargo(vehicle: String) -> bool:
	if not vehicle_cargo.has(vehicle):
		return false
	var items: Variant = (vehicle_cargo[vehicle] as Dictionary).get("items", {})
	return items is Dictionary and not (items as Dictionary).is_empty()

func vehicle_items(vehicle: String) -> Dictionary:
	if not vehicle_cargo.has(vehicle):
		return {}
	return ((vehicle_cargo[vehicle] as Dictionary).get("items", {}) as Dictionary).duplicate()

func vehicle_inbound_hub(vehicle: String) -> String:
	if vehicle_cargo.has(vehicle):
		var ih := str((vehicle_cargo[vehicle] as Dictionary).get("inbound_hub", ""))
		if not ih.is_empty():
			return ih
	return str(regional_loads.get(vehicle, ""))

func sync_regional_mirror() -> void:
	regional_loads.clear()
	for veh in ["skiff", "craft"]:
		if vehicle_cargo.has(veh):
			var items: Dictionary = (vehicle_cargo[veh] as Dictionary).get("items", {})
			if items.is_empty():
				vehicle_cargo.erase(veh)
				continue
			var ih := str((vehicle_cargo[veh] as Dictionary).get("inbound_hub", ""))
			if not ih.is_empty():
				regional_loads[veh] = ih

func alloc_lot_id() -> String:
	var lid := "lot_%d" % next_lot_id
	next_lot_id += 1
	return lid

func record_receipt(hub_id: String, buyer: String, items: Dictionary, gross: int, at_clock: float, op_id := "") -> String:
	var rid := op_id if not op_id.is_empty() else "rcpt_%s_%d" % [hub_id, next_lot_id]
	if op_id.is_empty():
		next_lot_id += 1
	trade_receipts.append({
		"op_id": rid,
		"hub_id": hub_id,
		"buyer": buyer,
		"items": items.duplicate(),
		"gross": gross,
		"clock": maxf(0.0, at_clock),
	})
	while trade_receipts.size() > 256:
		var dropped: Dictionary = trade_receipts.pop_front()
		receipts_compacted_gross += int(dropped.get("gross", 0))
	return rid

func total_receipts_gross() -> int:
	var total := receipts_compacted_gross
	for r in trade_receipts:
		total += int((r as Dictionary).get("gross", 0))
	return total

func record_completed_op(op_id: String, res: Dictionary) -> void:
	if op_id.is_empty():
		return
	completed_ops[op_id] = res.duplicate(true)
	while completed_ops.size() > 256:
		var ks := completed_ops.keys()
		completed_ops.erase(ks[0])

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

# ------------------------------------------------------------------------------------------------
# Multi-Slot Harbour Logbook, Profile Index, Snapshot Backups & Corrupt-Save Archiving (Sprint MP-1)
# ------------------------------------------------------------------------------------------------
static func slot_path(slot_idx: int) -> String:
	return str(SLOT_PATHS.get(clampi(slot_idx, 1, 3), DEFAULT_PATH))

static func slot_for_path(path: String) -> int:
	for k in SLOT_PATHS:
		if str(SLOT_PATHS[k]) == path:
			return int(k)
	return 1

static func read_active_slot() -> int:
	if not FileAccess.file_exists(PROFILE_PATH):
		return 1
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
	if not (parsed is Dictionary):
		return 1
	var d := parsed as Dictionary
	return clampi(int(d.get("active_slot", 1)), 1, 3)

static func write_active_slot(slot_idx: int) -> Error:
	var payload := {"version": 1, "active_slot": clampi(slot_idx, 1, 3)}
	var tmp := PROFILE_PATH + ".pending"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(PROFILE_PATH))

static func inspect_path(path: String, slot_idx := 1) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"slot": slot_idx, "path": path, "name": path.get_file(), "status": "missing"}
	var probe := new()
	var st := probe.load_file(path)
	var mtime := int(FileAccess.get_modified_time(path))
	if st != "ok":
		return {
			"slot": slot_idx, "path": path, "name": path.get_file(),
			"status": st, "modified_unix": mtime,
		}
	return {
		"slot": slot_idx,
		"path": path,
		"name": path.get_file(),
		"status": "ok",
		"tier": probe.tier,
		"scrip": probe.scrip,
		"trade_income": probe.trade_income,
		"residents": probe.residents.size(),
		"pieces": probe.pieces.size(),
		"shift": probe.shift_index,
		"clock": probe.clock,
		"lanternmouth_discovered": bool(probe.lanternmouth_state.get("discovered", false)),
		"modified_unix": mtime,
	}

static func inspect_slot(slot_idx: int) -> Dictionary:
	var s := clampi(slot_idx, 1, 3)
	return inspect_path(slot_path(s), s)

static func inspect_all_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in range(1, 4):
		out.append(inspect_slot(s))
	return out

static func _ensure_backup_dir() -> Error:
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BACKUP_DIR))

static func _timestamp_slug() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "%04d%02d%02d-%02d%02d%02d-%04d" % [
		int(dt.get("year", 2026)), int(dt.get("month", 12)), int(dt.get("day", 31)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0)),
		int(Time.get_ticks_msec() % 10000),
	]

static func create_backup_snapshot(src_path: String, tag := "manual") -> Dictionary:
	if not FileAccess.file_exists(src_path):
		return {"ok": false, "reason": "No saved logbook on disk to back up yet — save first."}
	var probe := new()
	if probe.load_file(src_path) != "ok":
		return {"ok": false, "reason": "Cannot snapshot an unreadable logbook — use Archive Corrupt Logbook instead."}
	var derr := _ensure_backup_dir()
	if derr != OK:
		return {"ok": false, "reason": "Could not create backup directory (%d)." % derr}
	var raw := FileAccess.get_file_as_string(src_path)
	var s_num := slot_for_path(src_path)
	var bname := "slot%d-%s-%s.json" % [s_num, tag, _timestamp_slug()]
	var bpath := BACKUP_DIR.path_join(bname)
	var tmp := bpath + ".pending"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "reason": "Failed to open snapshot file (%d)." % FileAccess.get_open_error()}
	f.store_string(raw)
	f.close()
	var rerr := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(bpath))
	if rerr != OK:
		return {"ok": false, "reason": "Failed to finalize snapshot (%d)." % rerr}
	_prune_old_backups()
	return {"ok": true, "path": bpath, "name": bname}

static func _prune_old_backups() -> void:
	var dir := DirAccess.open(BACKUP_DIR)
	if dir == null:
		return
	var entries: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var fp := BACKUP_DIR.path_join(fname)
			entries.append({"path": fp, "name": fname, "mtime": int(FileAccess.get_modified_time(fp))})
		fname = dir.get_next()
	dir.list_dir_end()
	if entries.size() <= MAX_BACKUPS:
		return
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["mtime"]) != int(b["mtime"]):
			return int(a["mtime"]) > int(b["mtime"])
		return str(a["name"]) > str(b["name"])
	)
	for i in range(MAX_BACKUPS, entries.size()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(str(entries[i]["path"])))

static func list_backups() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(BACKUP_DIR)
	if dir == null:
		return out
	var files: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json"):
			files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	for fn in files:
		var fp := BACKUP_DIR.path_join(fn)
		var info := inspect_path(fp, 0)
		if str(info.get("status", "")) == "ok":
			out.append(info)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("modified_unix", 0)) != int(b.get("modified_unix", 0)):
			return int(a.get("modified_unix", 0)) > int(b.get("modified_unix", 0))
		return str(a.get("name", "")) > str(b.get("name", ""))
	)
	return out

static func archive_corrupt_file(bad_path: String) -> Dictionary:
	if not FileAccess.file_exists(bad_path):
		return {"ok": false, "reason": "No unreadable logbook found at %s." % bad_path}
	var derr := _ensure_backup_dir()
	if derr != OK:
		return {"ok": false, "reason": "Could not create backup directory (%d)." % derr}
	var aname := "%s.rejected-%s.bak" % [bad_path.get_file(), _timestamp_slug()]
	var apath := BACKUP_DIR.path_join(aname)
	var rerr := DirAccess.rename_absolute(ProjectSettings.globalize_path(bad_path), ProjectSettings.globalize_path(apath))
	if rerr != OK:
		return {"ok": false, "reason": "Could not archive corrupt logbook (%d)." % rerr}
	return {"ok": true, "archive_path": apath, "archive_name": aname}
