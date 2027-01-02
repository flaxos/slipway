extends Node3D
## Sprint P7 + Living Archipelago Sprint 01 · Authored Archipelago Neighbour Hubs
## (Barnacle Jack's, Wren's Grotto, Kiln Bay, Port Orlov & Blackwater Cove).
## Physical parcel custody: outbound sales and barters consume cargo physically loaded aboard
## the docked skiff or seaplane, never remotely from First Light's home warehouse.
## Barnacle Jack's Yard tracks persistent washer repair, finite washed timber lots, bounded
## stock-curve fitting quotes, locked bids, idempotent receipts, and a live moving timber carriage.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Region = preload("res://game/region.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const RaftLayout = preload("res://game/world/far_lantern_layout.gd")
const AtollReef = preload("res://game/world/atoll_reef.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const LivingWorld = preload("res://game/living_world.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")

const HUB_DOCK_RADIUS := 68.0
const BOOM_PERIOD_S := 180.0
const BOOM_BONUS_MULT := 1.35
const SHIFT_SECONDS := 360.0
const VEHICLE_CARGO_CAP := 8
const OPEN_WHARF_STORAGE_CAP := 120
const WAREHOUSE_BONUS_CAP := 180
const JACKS_TARGET_STOCK := 4
const JACKS_BASE_FITTING_PRICE := 32
const JACKS_SHIFT_BUDGET := 160
const WRENS_TARGET_STOCK := 4
const WRENS_BASE_PLANK_PRICE := 26
const WRENS_SHIFT_BUDGET := 160
const WRENS_REPAIR_PAYOUT := 20
const KILN_TARGET_STOCK := 4
const KILN_BASE_PARTS_PRICE := 38
const KILN_SHIFT_BUDGET := 180
const KILN_ORE_LOT_PRICE := 12
const KILN_FUEL_DRUM_PRICE := 4
const KILN_PUMP_PAYOUT := 24
const ORLOV_TARGET_STOCK := 4
const ORLOV_SHIFT_BUDGET := 220
const FAR_LANTERN_TARGET_STOCK := 4
const FAR_LANTERN_SHIFT_BUDGET := 180
const FAR_LANTERN_FISH_BASE := 18
const FAR_LANTERN_FISH_LOT_COST := 8
const FAR_LANTERN_PONTOON_PAYOUT := 22
const BELLWATER_TARGET_STOCK := 4
const BELLWATER_SHIFT_BUDGET := 200
const BLACKWATER_TARGET_STOCK := 4
const BLACKWATER_SHIFT_BUDGET := 200
const ATOLL_FISH_PRICE := 4
const TANKER_FUEL_DRUM_PRICE := 6
const TANKER_DRUMS_PER_SHIFT := 4
const FAR_LANTERN_BIOFUEL_CAP := 4
const QUOTE_LOCK_WINDOW_S := 180.0
const WEATHER_EXTEND_S := 60.0
const VALID_RESOURCES := ["driftwood", "scrap", "brass", "planks", "rope", "fittings", "caldera_silk", "volcanic_ore", "hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke"]
const CARGO_KEYS := ["driftwood", "scrap", "brass", "planks", "rope", "fittings", "caldera_silk", "volcanic_ore", "hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke", "fuel_drums", "fish_baskets"]
const INDUSTRIAL_BASE_PRICES := {
	"coal_coke": 10,
	"hemp_fibre": 8,
	"ingot_metal": 16,
	"gears": 26,
	"shafts": 24,
	"reinforced_cable": 28,
}
const HUB_INDUSTRIAL_DEMAND := {
	"kiln": ["coal_coke", "gears", "shafts"],
	"orlov": ["gears", "shafts", "reinforced_cable", "ingot_metal"],
	"far_lantern": ["hemp_fibre", "reinforced_cable", "gears"],
	"jacks": ["shafts", "reinforced_cable", "ingot_metal"],
	"wrens": ["hemp_fibre", "gears"],
	"bellwater": ["reinforced_cable", "coal_coke", "ingot_metal"],
}

const HUBS := [
	{
		"id": "jacks",
		"short": "JACK'S",
		"name": "Barnacle Jack's Yard",
		"subtitle": "Sunbreak Timber & Hardware Slip",
		"pos": Vector3(0.0, 0.9, 10.0),
		"specialty": {"label": "Barter Timber Lot (+4 Driftwood · 1 Rope aboard)", "give": {"driftwood": 4}, "cost": {"rope": 1}},
		"trade": {"label": "Deliver 1 Brass Fitting aboard (+32 base scrip)", "inputs": {"fittings": 1}, "scrip": 32},
		"blueprint": {"id": "bp_warehouse_depot", "label": "Blueprint: Timber Warehouse Depot", "cost_scrip": 18, "unlocks": ["warehouse_depot"]},
		"recruit": {"id": "crew_ivo", "name": "Bosun Ivo", "role": "Flak & Yard Boss (+25% Turret fire)", "cost_scrip": 22},
	},
	{
		"id": "wrens",
		"short": "WREN",
		"name": "Wren's Grotto",
		"subtitle": "Solstice Silk & Windcraft Cove",
		"pos": Vector3(82.0, 0.9, -310.0),
		"specialty": {"label": "Load Caldera Silk (+2 Silk · Free Sample / Trade)", "give": {"caldera_silk": 2}, "cost": {}},
		"trade": {"label": "Sell 2 Milled Planks aboard (+26 scrip)", "inputs": {"planks": 2}, "scrip": 26},
		"blueprint": {"id": "bp_hangar_slip", "label": "Blueprint: Twin Seaplane Hangar", "cost_scrip": 20, "unlocks": ["hangar_slip"]},
		"recruit": {"id": "crew_lin", "name": "Sora's Lin", "role": "Grotto Salvager (+25% Scrap yield)", "cost_scrip": 22},
	},
	{
		"id": "kiln",
		"short": "KILN",
		"name": "Kiln Bay Furnace Slip",
		"subtitle": "Volcanic Caldera Ore & Boiler Works",
		"pos": Vector3(1149.0, 0.9, -261.0),
		"specialty": {"label": "Buy 2 Volcanic Ore (12 scrip from marked bins)", "give": {"volcanic_ore": 2}, "cost": {}},
		"trade": {"label": "Deliver 2 Scrap + 1 Fitting aboard (+38 base scrip)", "inputs": {"scrap": 2, "fittings": 1}, "scrip": 38},
		"blueprint": {"id": "bp_foundry_smelter", "label": "Blueprint: Airship Sky Mast Charter", "cost_scrip": 24, "unlocks": ["airship_mast"]},
		"recruit": {"id": "crew_bran", "name": "Stoker Bran", "role": "Boiler Engineer (+15% Haul & Steam)", "cost_scrip": 24},
	},
	{
		"id": "orlov",
		"short": "ORLOV",
		"name": "Port Orlov Citadel",
		"subtitle": "Emerald Basin Commerce & Admiralty Wharf",
		"pos": Vector3(-1180.0, 0.9, -1380.0),
		"specialty": {"label": "Import High-Loom Caldera Silk (+2 Silk · 1 Brass aboard)", "give": {"caldera_silk": 2}, "cost": {"brass": 1}},
		"trade": {"label": "Export 2 Caldera Silk aboard -> Orlov Market (+48 scrip)", "inputs": {"caldera_silk": 2}, "scrip": 48},
		"blueprint": {"id": "bp_trading_port_pack", "label": "Blueprint: Trading Port Pack (Market Hall + Twin Hangar)", "cost_scrip": 22, "unlocks": ["market_hall", "hangar_slip"]},
		"recruit": {"id": "crew_nadia", "name": "Nadia", "role": "Orlov Gunnery Officer", "cost_scrip": 25},
	},
	{
		"id": "blackwater",
		"short": "BLKWTR",
		"name": "Blackwater Smuggler Cave",
		"subtitle": "Subterranean Cavern & Relic Contraband Pier",
		"pos": Vector3(-780.0, 0.9, 2390.0),
		"specialty": {"label": "Salvage Cave Relics (+2 Brass +1 Volcanic Ore · Finite Lots)", "give": {"brass": 2, "volcanic_ore": 1}, "cost": {}},
		"trade": {"label": "Fence 2 Volcanic Ore aboard -> Blackwater (+44 base scrip)", "inputs": {"volcanic_ore": 2}, "scrip": 44},
		"blueprint": {"id": "bp_smuggler_mast", "label": "Blueprint: Outpost Signal Mast", "cost_scrip": 20, "unlocks": ["outpost_beacon"]},
		"recruit": {"id": "crew_bruno", "name": "Bruno", "role": "Cavern Rig Master", "cost_scrip": 24},
	},
	{
		"id": "far_lantern",
		"short": "RAFT",
		"name": "Far Lantern Collective Raft",
		"subtitle": "Lashed Barge Streets, Common Kitchen & Shared Berth",
		"pos": Vector3(-1161.0, 0.9, -568.0),
		"specialty": {"label": "Barter Raft Rigging Loft (+2 Rope · 2 Driftwood aboard)", "give": {"rope": 2}, "cost": {"driftwood": 2}},
		"trade": {"label": "Deliver 1 Fitting aboard -> Raft Repair Yard (+34 base scrip)", "inputs": {"fittings": 1}, "scrip": 34},
		"blueprint": {"id": "bp_covered_pier", "label": "Charter: Extended Covered Pier Shelter (+35% Rain Radius)", "cost_scrip": 18, "unlocks": ["covered_pier"]},
		"recruit": {"id": "crew_oren", "name": "Rigger Oren", "role": "Raft Pontoon & Ferry Hand", "cost_scrip": 22},
	},
	{
		"id": "bellwater",
		"short": "BELL",
		"name": "Bellwater Quays",
		"subtitle": "Northern Strait Exchange & Provisioning Port",
		"pos": Vector3(-341.0, 0.9, -2348.0),
		"specialty": {"label": "Barter Strait Provisions (+2 Fish Baskets +2 Driftwood · 1 Rope)", "give": {"fish_baskets": 2, "driftwood": 2}, "cost": {"rope": 1}},
		"trade": {"label": "Export 2 Caldera Silk aboard -> Bellwater Exchange (+44 base scrip)", "inputs": {"caldera_silk": 2}, "scrip": 44},
		"blueprint": {"id": "bp_cliff_lift", "label": "Charter: Counterweighted Hoist Overdrive (+25% Lift & Incline Speed)", "cost_scrip": 20, "unlocks": ["cliff_cargo_lift"]},
		"recruit": {"id": "crew_petra", "name": "Pilot Petra", "role": "Strait Ferry & Provisioner", "cost_scrip": 24},
	},
]

var compass_idx := 0  ## 0 = First Light Bay, 1..5 = HUBS[0..4]
var _markers: Node3D
var _beacon_labels: Dictionary = {}
var _beacon_lamps: Dictionary = {}
var _npr = null

# Barnacle Jack's Yard live visual machinery (Sprint 01)
var jacks_yard_root: Node3D
var jacks_washer_drum: Node3D
var jacks_repair_collar: MeshInstance3D
var jacks_washer_lamp: MeshInstance3D
var jacks_washer_omni: OmniLight3D
var jacks_washer_sign: Label3D
var jacks_carriage: Node3D
var jacks_lot_stacks: Array[Node3D] = []
var jacks_steam_puffs: Array[MeshInstance3D] = []
var _jacks_carriage_phase := 0.0
var _jacks_drum_spin := 0.0
var last_expiry_msg := ""
var last_expired_hub := ""

static func boom_hub_id(_clock: float) -> String:
	## Sprint 06 · 180s automatic rotating Port Boom is retired: every commercial hub now runs
	## honest stock-curve demand signals, finite budgets, paired quotes, and alternative buyers!
	return ""

static func boom_time_left(_clock: float) -> float:
	return 0.0

static func boom_hub(_clock: float) -> Dictionary:
	return {}

static func legacy_specialty_items(hub_id: String) -> Dictionary:
	match hub_id:
		"jacks": return {"driftwood": 4}
		"wrens": return {"caldera_silk": 2}
		"kiln": return {"volcanic_ore": 2}
		"orlov": return {"caldera_silk": 2}
		"blackwater": return {"brass": 2, "volcanic_ore": 1}
		"far_lantern": return {"fish_baskets": 2}
		"bellwater": return {"fish_baskets": 2, "driftwood": 2}
		"atoll": return {"fish_baskets": 2}
	return {}

static func hub_short_mark(hub_id: String) -> String:
	if hub_id == "first_light":
		return "FL"
	if hub_id == "atoll":
		return "ATOLL"
	var h := _by_id(hub_id)
	return str(h.get("short", hub_id.to_upper())) if not h.is_empty() else hub_id.to_upper()

static func home_storage_cap(bay_builder) -> int:
	if bay_builder == null:
		return 99999
	return OPEN_WHARF_STORAGE_CAP + bay_builder.count_with_tag("warehouse") * WAREHOUSE_BONUS_CAP

static func stock_curve_price(base: int, target: int, position: int) -> int:
	if target <= 0:
		return base
	var mult := clampf(1.0 + 0.5 * float(target - position) / float(target), 0.70, 1.35)
	return roundi(float(base) * mult)

static func _resource_label(rid: String, qty: int) -> String:
	if qty == 1:
		match rid:
			"fittings": return "Fitting"
			"planks": return "Plank"
			"fuel_drums": return "Fuel Drum"
			"fish_baskets": return "Fish Basket"
	if rid == "fuel_drums":
		return "Fuel Drums"
	if rid == "fish_baskets":
		return "Fish Baskets"
	return rid.replace("_", " ").capitalize()

static func format_items(items: Dictionary) -> String:
	var parts: Array[String] = []
	for k in CARGO_KEYS:
		var q := int(items.get(k, 0))
		if q > 0:
			parts.append("%d %s" % [q, _resource_label(str(k), q)])
	return " + ".join(parts)

static func vehicle_label(vehicle: String, craft_name := "Seaplane") -> String:
	return "Harbour Skiff" if vehicle == "skiff" else craft_name

static func vehicle_cargo_count(save, vehicle: String) -> int:
	if save == null or not save.vehicle_cargo.has(vehicle):
		return 0
	var items: Dictionary = (save.vehicle_cargo[vehicle] as Dictionary).get("items", {})
	var total := 0
	for k in items:
		total += int(items[k])
	return total

static func vehicle_manifest_label(save, vehicle: String) -> String:
	if save == null or not save.vehicle_cargo.has(vehicle):
		return ""
	var items: Dictionary = (save.vehicle_cargo[vehicle] as Dictionary).get("items", {})
	return format_items(items)

static func vehicle_mark(save, vehicle: String) -> String:
	if save == null or not save.vehicle_cargo.has(vehicle):
		return ""
	return str((save.vehicle_cargo[vehicle] as Dictionary).get("mark", ""))

static func _hub_target_stock(hub_id: String) -> int:
	match hub_id:
		"jacks": return JACKS_TARGET_STOCK
		"wrens": return WRENS_TARGET_STOCK
		"kiln": return KILN_TARGET_STOCK
		"orlov": return ORLOV_TARGET_STOCK
		"far_lantern": return FAR_LANTERN_TARGET_STOCK
		"bellwater": return BELLWATER_TARGET_STOCK
		"blackwater": return BLACKWATER_TARGET_STOCK
	return 4

static func _hub_init_budget(hub_id: String) -> int:
	match hub_id:
		"orlov": return ORLOV_SHIFT_BUDGET
		"kiln": return KILN_SHIFT_BUDGET
		"far_lantern": return FAR_LANTERN_SHIFT_BUDGET
		"bellwater": return BELLWATER_SHIFT_BUDGET
		"blackwater": return BLACKWATER_SHIFT_BUDGET
		"wrens": return WRENS_SHIFT_BUDGET
	return JACKS_SHIFT_BUDGET

static func _hub_init_stock_pos(hub_id: String) -> int:
	# Orlov & Blackwater open at target=4 (exact baseline 48/44 scrip) and tighten on consumption shifts;
	# Bellwater & Far Lantern open at 2 (active regional demand / alternative buyer signals!).
	if hub_id in ["orlov", "blackwater"]:
		return 4
	return 2

static func ensure_hub_state(save, hub_id: String, clock := -1.0) -> Dictionary:
	if save == null or _by_id(hub_id).is_empty():
		return {}
	if not save.hub_states.has(hub_id):
		var start_clock := maxf(0.0, clock) if clock >= 0.0 else maxf(0.0, float(save.clock))
		var base_hs := {
			"washer_repaired": false,
			"timber_lots": 1 if hub_id == "jacks" else 2,
			"stock_pos": _hub_init_stock_pos(hub_id),
			"inbound_committed": 0,
			"open_orders": 2,
			"budget": _hub_init_budget(hub_id),
			"last_review_clock": start_clock,
			"deliveries": 0,
			"visits": 0,
			"locked_quote": {},
		}
		if hub_id == "wrens":
			var lin_hired := false
			for res_r in save.residents:
				if str(res_r.get("id", "")) == "crew_lin":
					lin_hired = true
					break
			base_hs["sample_claimed"] = false
			base_hs["silk_lots"] = 2
			base_hs["weavers_active"] = 1 if lin_hired else 2
			base_hs["frame_broken"] = false
			base_hs["shifts_since_repair"] = 0
			base_hs["reserved_silk"] = 0
			base_hs["refurbished"] = false
		elif hub_id == "kiln":
			base_hs["pump_repaired"] = false
			base_hs["ore_bins"] = 2
			base_hs["fuel_divert"] = false
			base_hs["fuel_hulk_drums"] = 2
		elif hub_id == "orlov":
			base_hs["awnings_built"] = 0
			base_hs["specialty_lots"] = 2
			base_hs["tanker_drums"] = TANKER_DRUMS_PER_SHIFT
		elif hub_id == "far_lantern":
			base_hs["berth_priority"] = "unassigned"
			base_hs["priority_set_shift"] = 0
			base_hs["second_pontoon"] = false
			base_hs["reef_baskets"] = 2
			base_hs["tender_spares"] = 0
			base_hs["biofuel_drums_left"] = FAR_LANTERN_BIOFUEL_CAP
		elif hub_id == "bellwater":
			base_hs["stock_lots"] = 2
			base_hs["tanker_drums"] = TANKER_DRUMS_PER_SHIFT
		elif hub_id == "blackwater":
			base_hs["salvage_lots"] = 2
		save.hub_states[hub_id] = base_hs
	elif hub_id == "wrens":
		var whs: Dictionary = save.hub_states["wrens"]
		var lin_hired2 := false
		for res_r in save.residents:
			if str(res_r.get("id", "")) == "crew_lin":
				lin_hired2 = true
				break
		if not whs.has("sample_claimed"): whs["sample_claimed"] = false
		if not whs.has("silk_lots"): whs["silk_lots"] = 2
		if not whs.has("weavers_active"): whs["weavers_active"] = 1 if lin_hired2 else 2
		elif lin_hired2 and int(whs["weavers_active"]) > 1: whs["weavers_active"] = 1
		if not whs.has("frame_broken"): whs["frame_broken"] = false
		if not whs.has("shifts_since_repair"): whs["shifts_since_repair"] = 0
		if not whs.has("reserved_silk"): whs["reserved_silk"] = 0
		if not whs.has("refurbished"): whs["refurbished"] = false
	elif hub_id == "kiln":
		var khs: Dictionary = save.hub_states["kiln"]
		if not khs.has("pump_repaired"): khs["pump_repaired"] = false
		if not khs.has("ore_bins"): khs["ore_bins"] = 2
		if not khs.has("fuel_divert"): khs["fuel_divert"] = false
		if not khs.has("fuel_hulk_drums"): khs["fuel_hulk_drums"] = 2
	elif hub_id == "orlov":
		var ohs: Dictionary = save.hub_states["orlov"]
		if not ohs.has("awnings_built"): ohs["awnings_built"] = 0
		if not ohs.has("specialty_lots"): ohs["specialty_lots"] = 2
		if not ohs.has("tanker_drums"): ohs["tanker_drums"] = TANKER_DRUMS_PER_SHIFT
	elif hub_id == "far_lantern":
		var fhs: Dictionary = save.hub_states["far_lantern"]
		if not fhs.has("berth_priority"): fhs["berth_priority"] = "unassigned"
		if not fhs.has("priority_set_shift"): fhs["priority_set_shift"] = 0
		if not fhs.has("second_pontoon"): fhs["second_pontoon"] = false
		if not fhs.has("reef_baskets"): fhs["reef_baskets"] = 2
		if not fhs.has("tender_spares"): fhs["tender_spares"] = 0
		if not fhs.has("biofuel_drums_left"): fhs["biofuel_drums_left"] = FAR_LANTERN_BIOFUEL_CAP
	elif hub_id == "bellwater":
		var bhs: Dictionary = save.hub_states["bellwater"]
		if not bhs.has("stock_lots"): bhs["stock_lots"] = 2
		if not bhs.has("tanker_drums"): bhs["tanker_drums"] = TANKER_DRUMS_PER_SHIFT
	elif hub_id == "blackwater":
		var bwhs: Dictionary = save.hub_states["blackwater"]
		if not bwhs.has("salvage_lots"): bwhs["salvage_lots"] = 2
	if clock >= 0.0:
		advance_hub_reviews(save, clock)
	return save.hub_states[hub_id]

static func advance_hub_reviews(save, clock: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if save == null or clock < 0.0:
		return events
	for hid in save.hub_states:
		var hs: Dictionary = save.hub_states[hid]
		# Expire overdue locked quote (strict > so on-time arrival on expiry tick wins!).
		var lq: Variant = hs.get("locked_quote", {})
		if lq is Dictionary and not (lq as Dictionary).is_empty():
			var lqd := lq as Dictionary
			if clock > float(lqd.get("expires_at", 0.0)):
				var h := _by_id(str(hid))
				if not bool(lqd.get("weather_extended", false)) and SkyClock.rain_level(clock) > 0.25:
					lqd["expires_at"] = float(lqd["expires_at"]) + WEATHER_EXTEND_S
					lqd["weather_extended"] = true
					events.append({
						"hub_id": str(hid),
						"msg": "Rain squall at %s — locked order granted +%ds weather extension!" % [str(h.get("name", hid)), roundi(WEATHER_EXTEND_S)],
					})
				if clock > float(lqd.get("expires_at", 0.0)):
					var exp_price := int(lqd.get("price", 0))
					hs["inbound_committed"] = maxi(0, int(hs.get("inbound_committed", 0)) - int(lqd.get("qty", 1)))
					if hs.has("reserved_silk"):
						hs["reserved_silk"] = 0
					hs["locked_quote"] = {}
					var extra := " & silk reservation" if str(hid) == "wrens" else ""
					events.append({
						"hub_id": str(hid),
						"msg": "Locked %d-scrip quote at %s expired — bid%s released; re-quote, divert, or return." % [exp_price, str(h.get("name", hid)), extra],
					})
		var last_c := float(hs.get("last_review_clock", 0.0))
		if clock - last_c >= SHIFT_SECONDS:
			var shifts := int(floor((clock - last_c) / SHIFT_SECONDS))
			hs["last_review_clock"] = last_c + float(shifts) * SHIFT_SECONDS
			if str(hid) == "jacks":
				var rep := bool(hs.get("washer_repaired", false))
				var per_shift := 2 if rep else 1
				var cap := 4 if rep else 2
				hs["timber_lots"] = mini(cap, int(hs.get("timber_lots", 0)) + per_shift * shifts)
				hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 2)) - shifts)
				hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + shifts)
				var g_m_j := BayArchipelagoGrowth.budget_multiplier(save, "jacks")
				hs["budget"] = mini(roundi(260.0 * g_m_j), int(hs.get("budget", 0)) + roundi(80.0 * g_m_j) * shifts)
			elif str(hid) == "wrens":
				for _si in shifts:
					hs["shifts_since_repair"] = int(hs.get("shifts_since_repair", 0)) + 1
					if int(hs["shifts_since_repair"]) >= 3:
						hs["frame_broken"] = true
					var weavers := int(hs.get("weavers_active", 2))
					var broken := bool(hs.get("frame_broken", false))
					var per_shift := 2 if (weavers >= 2 and not broken) else (1 if weavers >= 1 else 0)
					hs["silk_lots"] = mini(4, int(hs.get("silk_lots", 0)) + per_shift)
					hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 2)) - 1)
					hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + 1)
					var g_m_w := BayArchipelagoGrowth.budget_multiplier(save, "wrens")
					hs["budget"] = mini(roundi(260.0 * g_m_w), int(hs.get("budget", 0)) + roundi(80.0 * g_m_w))
			elif str(hid) == "kiln":
				for _ki in shifts:
					var rep_k := bool(hs.get("pump_repaired", false))
					var base_ore := 4 if rep_k else 2
					var div_k := bool(hs.get("fuel_divert", false))
					var net_ore := base_ore
					if div_k and rep_k and base_ore >= 1:
						net_ore = base_ore - 1
						hs["fuel_hulk_drums"] = mini(12, int(hs.get("fuel_hulk_drums", 0)) + 4)
					var ore_cap := 4 if rep_k else 2
					hs["ore_bins"] = mini(ore_cap, int(hs.get("ore_bins", 0)) + net_ore)
					hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 2)) - 1)
					hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + 1)
					var g_m_k := BayArchipelagoGrowth.budget_multiplier(save, "kiln")
					hs["budget"] = mini(roundi(300.0 * g_m_k), int(hs.get("budget", 0)) + roundi(90.0 * g_m_k))
			elif str(hid) == "orlov":
				for _oi in shifts:
					# Market workers consume silk on scheduled awning upkeep (never double-counted!)
					hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 4)) - 1)
					hs["specialty_lots"] = mini(3, int(hs.get("specialty_lots", 0)) + 1)
					hs["tanker_drums"] = mini(TANKER_DRUMS_PER_SHIFT, int(hs.get("tanker_drums", 0)) + TANKER_DRUMS_PER_SHIFT)
					hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + 1)
					var g_m_o := BayArchipelagoGrowth.budget_multiplier(save, "orlov")
					hs["budget"] = mini(roundi(320.0 * g_m_o), int(hs.get("budget", 0)) + roundi(100.0 * g_m_o))
			elif str(hid) == "far_lantern":
				var rc_fl: Dictionary = save.reef_circuit
				var rc_delayed := bool(rc_fl.get("missed_delivery", false))
				for _fi in shifts:
					var prio := str(hs.get("berth_priority", "unassigned"))
					var p2 := bool(hs.get("second_pontoon", false))
					var tender_on := p2 or prio == "tender"
					var ferry_on := p2 or prio == "ferry"
					if tender_on:
						hs["tender_spares"] = mini(3, int(hs.get("tender_spares", 0)) + 1)
					# Common kitchen larder draws strictly from finite Coral Atoll reef baskets when passes are clear!
					var kitchen_cur := maxi(0, int(hs.get("reef_baskets", 0)) - 1)
					if not rc_delayed and int(rc_fl.get("atoll_baskets", 0)) >= 1 and kitchen_cur < 6:
						var take_b := mini(mini(2 if ferry_on else 1, int(rc_fl.get("atoll_baskets", 0))), 6 - kitchen_cur)
						rc_fl["atoll_baskets"] = maxi(0, int(rc_fl.get("atoll_baskets", 0)) - take_b)
						kitchen_cur = mini(6, kitchen_cur + take_b)
					hs["reef_baskets"] = kitchen_cur
					hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 2)) - (2 if ferry_on else 1))
					hs["biofuel_drums_left"] = FAR_LANTERN_BIOFUEL_CAP
					hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + 1)
					var g_m_f := BayArchipelagoGrowth.budget_multiplier(save, "far_lantern")
					hs["budget"] = mini(roundi(260.0 * g_m_f), int(hs.get("budget", 0)) + roundi(85.0 * g_m_f))
				save.reef_circuit = rc_fl
			elif str(hid) == "bellwater":
				for _bi in shifts:
					hs["stock_lots"] = mini(4, int(hs.get("stock_lots", 0)) + 2)
					hs["tanker_drums"] = mini(TANKER_DRUMS_PER_SHIFT, int(hs.get("tanker_drums", 0)) + TANKER_DRUMS_PER_SHIFT)
					hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 2)) - 1)
					hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + 1)
					var g_m_b := BayArchipelagoGrowth.budget_multiplier(save, "bellwater")
					hs["budget"] = mini(roundi(300.0 * g_m_b), int(hs.get("budget", 0)) + roundi(95.0 * g_m_b))
			elif str(hid) == "blackwater":
				for _bwi in shifts:
					hs["salvage_lots"] = mini(3, int(hs.get("salvage_lots", 0)) + 1)
					hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 4)) - 1)
					hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + 1)
					hs["budget"] = mini(280, int(hs.get("budget", 0)) + 90)
	advance_reef_circuit(save, clock)
	return events

static func advance_reef_circuit(save, clock: float) -> void:
	## Sprint 06 · Live Low Atoll Reef circuit feeding Far Lantern & First Light's visiting reef fish seller.
	if save == null or clock < 0.0:
		return
	var rc: Dictionary = save.reef_circuit
	if not rc.has("atoll_baskets"): rc["atoll_baskets"] = 4
	if not rc.has("missed_delivery"): rc["missed_delivery"] = false
	if not rc.has("second_ferry"): rc["second_ferry"] = false
	if not rc.has("fish_delivered_by_skiff"): rc["fish_delivered_by_skiff"] = 0
	if not rc.has("last_reef_clock"): rc["last_reef_clock"] = clock
	if not rc.has("delay_cycle"): rc["delay_cycle"] = -1
	var fl_hs: Dictionary = save.hub_states.get("far_lantern", {})
	var or_hs: Dictionary = save.hub_states.get("orlov", {})
	var ferry_on := bool(fl_hs.get("second_pontoon", false)) or str(fl_hs.get("berth_priority", "unassigned")) == "ferry"
	# Stronger evening market (First Light meals served + Far Lantern ferry OR Orlov silk awnings!) launches a 2nd reef ferry!
	var strong_market := (int(save.served_shifts_streak) >= 1 or int(save.tavern_meals) > 0) and (ferry_on or int(or_hs.get("awnings_built", 0)) >= 1)
	rc["second_ferry"] = strong_market
	var last_r := float(rc.get("last_reef_clock", 0.0))
	var sq_lvl := SkyClock.squall_level(clock)
	var sq_cyc := int(floor(clock / SkyClock.WEATHER_SECONDS))
	if clock - last_r >= SHIFT_SECONDS:
		var r_shifts := int(floor((clock - last_r) / SHIFT_SECONDS))
		rc["last_reef_clock"] = last_r + float(r_shifts) * SHIFT_SECONDS
		var catch_per := 3 if (ferry_on or strong_market) else 2
		rc["atoll_baskets"] = mini(6, int(rc.get("atoll_baskets", 0)) + catch_per * r_shifts)
		# Once a calm shift rolls over after the squall, reef boats naturally resume unless a relief run is already en route!
		var relief_en_route: bool = save.vehicle_inbound_hub("skiff") == "atoll" or save.vehicle_inbound_hub("craft") == "atoll"
		if bool(rc.get("missed_delivery", false)) and sq_lvl <= 0.15 and not relief_en_route:
			rc["missed_delivery"] = false
	# Strong exposed storm crosswind delays open-water reef tender crossings once per squall cycle (restorable via Skiff!)
	if sq_lvl > 0.65 and SkyClock.rain_level(clock) > 0.25 and int(rc.get("delay_cycle", -1)) != sq_cyc:
		rc["delay_cycle"] = sq_cyc
		rc["missed_delivery"] = true
	save.reef_circuit = rc

func step(save, clock: float) -> void:
	last_expiry_msg = ""
	last_expired_hub = ""
	if save == null:
		return
	for hid in ["jacks", "wrens", "kiln", "orlov", "far_lantern", "bellwater", "blackwater"]:
		ensure_hub_state(save, hid, -1.0)
	var events := advance_hub_reviews(save, clock)
	if not events.is_empty():
		last_expiry_msg = str(events[0]["msg"])
		last_expired_hub = str(events[0]["hub_id"])

static func next_review_seconds(save, hub_id: String, clock: float) -> float:
	if save == null or not save.hub_states.has(hub_id):
		return SHIFT_SECONDS
	var last_c := float((save.hub_states[hub_id] as Dictionary).get("last_review_clock", 0.0))
	return maxf(0.0, SHIFT_SECONDS - (maxf(0.0, clock) - last_c))

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_markers = Node3D.new()
	_markers.name = "NeighbourHubBeacons"
	add_child(_markers)
	var post_m := _std(Color("#523a28"), 0.85)
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Palette.AMBER_GLOW
	lamp_m.emission_enabled = true
	lamp_m.emission = Palette.AMBER_GLOW
	lamp_m.emission_energy_multiplier = 1.9
	for h in HUBS:
		var marker := Node3D.new()
		marker.position = (h["pos"] as Vector3) + Vector3(0, 0, -4.0)
		_markers.add_child(marker)
		var buoy := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.55
		cm.height = 3.2
		cm.radial_segments = 8
		buoy.mesh = cm
		buoy.material_override = post_m
		buoy.position = Vector3(0, 1.4, 0)
		marker.add_child(buoy)
		var lantern := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.65, 0.72, 0.65)
		lantern.mesh = bm
		lantern.material_override = lamp_m.duplicate()
		lantern.position = Vector3(0, 3.3, 0)
		marker.add_child(lantern)
		_beacon_lamps[str(h["id"])] = lantern
		var lbl := WorldSign.new()
		lbl.text = str(h["name"])
		lbl.font_size = 38
		lbl.pixel_size = 0.0085
		lbl.modulate = Palette.BRASS_BRIGHT
		lbl.position = Vector3(0, 8.2, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.add_child(lbl)
		_beacon_labels[str(h["id"])] = lbl
	_build_jacks_living_yard()
	if _npr != null:
		_npr.convert_subtree(_markers)
		if jacks_yard_root != null:
			_npr.convert_subtree(jacks_yard_root)

func _box(parent: Node3D, sz: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, rt: float, rb: float, h: float, p: Vector3, m: Material, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_jacks_living_yard() -> void:
	## Dresses Barnacle Jack's timber pier with a painted loading edge, repair pad,
	## timber sluice washer (broken -> repaired with brass collar), live timber lot stacks,
	## and overhead timber trestle with an animated moving timber carriage spanning the yard.
	jacks_yard_root = Node3D.new()
	jacks_yard_root.name = "JacksTimberWorks"
	add_child(jacks_yard_root)

	var timber: Material = LivingWorld.make_timber_material(Color("#6b4f39"), 0.78)
	var timber_dk: Material = LivingWorld.make_timber_material(Color("#473222"), 0.86)
	var vermilion := _std(Color("#c44a32"), 0.68)
	var cream := _std(Color("#e8dec5"), 0.82)
	var iron := _std(Color("#2b3138"), 0.54, 0.45)
	var brass := _std(Palette.BRASS_BRIGHT, 0.30, 0.75)
	var copper := _std(Color("#b65e32"), 0.42, 0.55)
	var rope := _std(Color("#947c54"), 0.90)

	# 1. Painted Loading Edge & Repair Pad along Jack's east deck (clear of lamp at (-6.0, 11.0))
	_box(jacks_yard_root, Vector3(0.42, 0.06, 7.6), Vector3(-5.80, 0.98, 6.0), vermilion)
	_box(jacks_yard_root, Vector3(0.16, 0.07, 7.2), Vector3(-6.16, 0.98, 6.0), cream)
	_box(jacks_yard_root, Vector3(2.5, 0.14, 2.6), Vector3(-8.0, 1.02, 10.6), timber_dk)
	_box(jacks_yard_root, Vector3(2.6, 0.05, 0.16), Vector3(-8.0, 1.10, 9.35), vermilion)
	_box(jacks_yard_root, Vector3(2.6, 0.05, 0.16), Vector3(-8.0, 1.10, 11.85), vermilion)

	# 2. Live Timber Lot Stacks (up to 4 strapped log bundles synced to hs["timber_lots"], north of repair pad)
	jacks_lot_stacks.clear()
	for i in 4:
		var lot := Node3D.new()
		lot.name = "JacksTimberLot_%d" % i
		var lx := -7.2 - float(i / 2) * 1.45
		var lz := 4.8 + float(i % 2) * 2.10
		lot.position = Vector3(lx, 1.00, lz)
		jacks_yard_root.add_child(lot)
		for row in 2:
			for col in 2:
				_cyl(lot, 0.15, 0.16, 1.65, Vector3(-0.18 + float(col) * 0.36, 0.16 + float(row) * 0.28, 0.0), timber if (row + col) % 2 == 0 else timber_dk, 8, Vector3(PI * 0.5, 0.0, 0.0))
		_box(lot, Vector3(0.82, 0.56, 0.08), Vector3(0.0, 0.30, -0.45), vermilion)
		_box(lot, Vector3(0.82, 0.56, 0.08), Vector3(0.0, 0.30, 0.45), vermilion)
		_box(lot, Vector3(0.10, 0.26, 0.48), Vector3(0.42, 0.32, 0.0), cream)
		jacks_lot_stacks.append(lot)

	# 3. Barnacle Jack's Timber Washer assembly (solidly on deck x in [-11.8, -8.8], clear of pier edge & trestle!)
	var washer_base := Node3D.new()
	washer_base.name = "JacksTimberWasher"
	washer_base.position = Vector3(-10.2, 0.95, 0.2)
	jacks_yard_root.add_child(washer_base)
	var washer_glb := KitVisuals.build_hero_prop("timber_washer")
	if washer_glb != null:
		washer_base.add_child(washer_glb)
	else:
		_box(washer_base, Vector3(2.4, 1.8, 3.0), Vector3(0.0, 0.9, 0.0), timber_dk)
	# Animated copper wash drum mounted in the bearing blocks (tilted when broken, spinning when repaired!)
	jacks_washer_drum = Node3D.new()
	jacks_washer_drum.name = "WasherCopperDrum"
	jacks_washer_drum.position = Vector3(0.0, 2.26, 0.20)
	washer_base.add_child(jacks_washer_drum)
	_cyl(jacks_washer_drum, 0.58, 0.58, 1.68, Vector3.ZERO, copper, 12, Vector3(0.0, 0.0, PI * 0.5))
	for paddle in 4:
		var pa := float(paddle) * PI * 0.5
		_box(jacks_washer_drum, Vector3(1.74, 0.14, 0.22), Vector3(0.0, sin(pa) * 0.58, cos(pa) * 0.58), iron, Vector3(-pa, 0.0, 0.0))
	_cyl(jacks_washer_drum, 0.12, 0.12, 2.35, Vector3.ZERO, iron, 8, Vector3(0.0, 0.0, PI * 0.5))
	# Gleaming Brass Fitting Repair Collar (appears on the bearing block once player delivers 1 Fitting!)
	jacks_repair_collar = _cyl(washer_base, 0.26, 0.26, 0.44, Vector3(1.02, 2.26, 0.20), brass, 12, Vector3(0.0, 0.0, PI * 0.5))
	jacks_repair_collar.visible = false
	# Status lantern & sign above washer
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Color("#ff5b36")
	lamp_m.emission_enabled = true
	lamp_m.emission = Color("#ff5b36")
	lamp_m.emission_energy_multiplier = 2.0
	jacks_washer_lamp = _box(washer_base, Vector3(0.36, 0.44, 0.36), Vector3(1.18, 3.10, 1.20), lamp_m)
	jacks_washer_omni = OmniLight3D.new()
	jacks_washer_omni.light_color = Color("#ff5b36")
	jacks_washer_omni.light_energy = 1.4
	jacks_washer_omni.omni_range = 8.0
	jacks_washer_omni.position = Vector3(1.18, 3.15, 1.20)
	washer_base.add_child(jacks_washer_omni)
	jacks_washer_sign = WorldSign.new()
	jacks_washer_sign.text = "WASHER BROKEN · 1/SHIFT"
	jacks_washer_sign.font_size = 36
	jacks_washer_sign.pixel_size = 0.0082
	jacks_washer_sign.modulate = Color("#ffb380")
	jacks_washer_sign.position = Vector3(-0.6, 3.75, -1.2)
	jacks_washer_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	washer_base.add_child(jacks_washer_sign)

	# Soft drifting steam wisps from washer boiler chimney (active once repaired!)
	jacks_steam_puffs.clear()
	var sp := QuadMesh.new()
	sp.size = Vector2(0.72, 0.72)
	for pi in 4:
		var puff_m := StandardMaterial3D.new()
		puff_m.albedo_color = Color(0.96, 0.94, 0.90, 0.42)
		puff_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var pm := MeshInstance3D.new()
		pm.mesh = sp
		pm.material_override = puff_m
		pm.position = Vector3(-1.12, 3.45 + float(pi) * 0.65, -0.92)
		pm.visible = false
		washer_base.add_child(pm)
		jacks_steam_puffs.append(pm)

	# 4. Overhead Timber Trestle & Moving Timber Carriage spanning Jack's yard (z = 2.6 -> 10.6 at x = -8.0, clear of washer & lamp!)
	for tz in [2.6, 6.6, 10.6]:
		for side in [-0.95, 0.95]:
			_box(jacks_yard_root, Vector3(0.22, 3.9, 0.22), Vector3(-8.0 + side, 2.75, tz), timber_dk, Vector3(0.0, 0.0, -side * 0.08))
		_box(jacks_yard_root, Vector3(2.1, 0.26, 0.26), Vector3(-8.0, 4.68, tz), timber)
	# Twin steel guide rails + haul rope along trestle
	for rx in [-0.48, 0.48]:
		_box(jacks_yard_root, Vector3(0.14, 0.18, 8.6), Vector3(-8.0 + rx, 4.55, 6.6), iron)
	_cyl(jacks_yard_root, 0.04, 0.04, 8.4, Vector3(-8.0, 4.82, 6.6), rope, 6, Vector3(PI * 0.5, 0.0, 0.0))

	jacks_carriage = Node3D.new()
	jacks_carriage.name = "JacksMovingTimberCarriage"
	jacks_carriage.position = Vector3(-8.0, 4.52, 2.8)
	jacks_yard_root.add_child(jacks_carriage)
	var car_glb := KitVisuals.build_hero_prop("timber_carriage")
	if car_glb != null:
		jacks_carriage.add_child(car_glb)
	else:
		_box(jacks_carriage, Vector3(1.1, 0.35, 1.8), Vector3(0.0, -0.2, 0.0), iron)
		_box(jacks_carriage, Vector3(0.9, 0.55, 2.2), Vector3(0.0, -1.45, 0.0), timber)

func sync_hub_visuals(save, clock: float, dt: float) -> void:
	## Pure read-only visual consumer of committed save.hub_states (never mutates simulation state).
	if jacks_yard_root == null:
		return
	var repaired := false
	var lots := 1
	if save != null and save.hub_states.has("jacks"):
		var hs: Dictionary = save.hub_states["jacks"]
		repaired = bool(hs.get("washer_repaired", false))
		lots = int(hs.get("timber_lots", 1))
	for i in jacks_lot_stacks.size():
		jacks_lot_stacks[i].visible = (i < lots)
	if jacks_repair_collar != null:
		jacks_repair_collar.visible = repaired
	if jacks_washer_lamp != null and jacks_washer_lamp.material_override is StandardMaterial3D:
		var lm := jacks_washer_lamp.material_override as StandardMaterial3D
		var col := Palette.AMBER_GLOW if repaired else Color("#ff5232")
		lm.albedo_color = col
		lm.emission = col
		lm.emission_energy_multiplier = 2.1 if repaired else (1.0 + 0.9 * absf(sin(clock * 4.5)))
	if jacks_washer_omni != null:
		jacks_washer_omni.light_color = Palette.AMBER_GLOW if repaired else Color("#ff5232")
		jacks_washer_omni.light_energy = 1.6 if repaired else 0.9
	if jacks_washer_sign != null:
		if repaired:
			jacks_washer_sign.text = "WASHER LIVE · %d LOT%s" % [lots, "" if lots == 1 else "S"]
			(jacks_washer_sign as WorldSign).set_sign_color(Color("#b8f5c8"))
		else:
			jacks_washer_sign.text = "WASHER DOWN · NEED 1 FITTING"
			(jacks_washer_sign as WorldSign).set_sign_color(Color("#ffb380"))
	if repaired:
		_jacks_drum_spin += dt * 2.8
		_jacks_carriage_phase += dt * 0.55
		if jacks_washer_drum != null:
			jacks_washer_drum.rotation = Vector3(_jacks_drum_spin, 0.0, 0.0)
		if jacks_carriage != null:
			var t := 0.5 - 0.5 * cos(_jacks_carriage_phase)
			jacks_carriage.position = Vector3(-8.0, 4.52, lerpf(2.8, 10.2, t))
			jacks_carriage.rotation = Vector3(sin(_jacks_carriage_phase) * 0.05, 0.0, 0.0)
		for pi in jacks_steam_puffs.size():
			var pm := jacks_steam_puffs[pi]
			pm.visible = true
			var cyc := fmod(clock * 0.55 + float(pi) * 0.25, 1.0)
			pm.position = Vector3(-1.12 + cyc * 1.15 + sin(clock + float(pi)) * 0.14, 3.45 + cyc * 2.4, -0.92 + cyc * 0.75)
			pm.scale = Vector3.ONE * (0.55 + cyc * 1.45)
			if pm.material_override is StandardMaterial3D:
				(pm.material_override as StandardMaterial3D).albedo_color.a = (1.0 - cyc) * 0.42
	else:
		if jacks_washer_drum != null:
			jacks_washer_drum.rotation = Vector3(0.22, 0.0, 0.16)
		if jacks_carriage != null:
			jacks_carriage.position = Vector3(-8.0, 4.52, 2.8)
			jacks_carriage.rotation = Vector3(0.0, 0.0, 0.08)
		for pm in jacks_steam_puffs:
			pm.visible = false

func sync_boom_beacons(clock: float, save = null) -> void:
	## Sprint 06 · Retired 180s rotating boom: beacons show real live stock-curve HIGH DEMAND signals!
	var pulse := 0.5 + 0.5 * sin(clock * 3.6)
	for h in HUBS:
		var hid := str(h["id"])
		var high_d := false
		var q_val := int((h["trade"] as Dictionary)["scrip"])
		if save != null and save.hub_states.has(hid):
			var hs: Dictionary = save.hub_states[hid]
			var pos := int(hs.get("stock_pos", 2)) + int(hs.get("inbound_committed", 0))
			var tgt := _hub_target_stock(hid)
			q_val = stock_curve_price(q_val, tgt, pos)
			high_d = (pos < tgt and int(hs.get("open_orders", 0)) > 0)
		var lbl: Label3D = _beacon_labels.get(hid)
		if lbl != null and is_instance_valid(lbl):
			lbl.text = "%s\nHIGH DEMAND · %d scrip" % [str(h["name"]), q_val] if high_d else str(h["name"])
			(lbl as WorldSign).set_sign_color(Color("#ffd97d") if high_d else Palette.BRASS_BRIGHT)
		var lamp: MeshInstance3D = _beacon_lamps.get(hid)
		if lamp != null and is_instance_valid(lamp):
			lamp.scale = Vector3.ONE * (1.20 + 0.12 * pulse if high_d else 1.0)

func _std(col: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func cycle_compass_target() -> Dictionary:
	compass_idx = (compass_idx + 1) % (HUBS.size() + 1)
	return active_compass_target()

func active_compass_target() -> Dictionary:
	if compass_idx <= 0:
		return {"name": "First Light Bay", "pos": FirstLightBay.CENTER + Vector3(0, 0, 30)}
	var h: Dictionary = HUBS[compass_idx - 1]
	return {"name": str(h["name"]), "pos": h["pos"]}

func nearest_hub(world_pos: Vector3, reach := HUB_DOCK_RADIUS) -> Dictionary:
	if WrensLayout.is_wrens_berth(world_pos) or WrensLayout.is_wrens_trade_zone(world_pos):
		return _by_id("wrens")
	if KilnLayout.is_on_crown_strip(world_pos, 10.0) or (KilnLayout.is_at_kiln_precinct(world_pos) and world_pos.y <= 28.0):
		return _by_id("kiln")
	if RaftLayout.is_at_raft_precinct(world_pos) and world_pos.y <= 22.0:
		return _by_id("far_lantern")
	var best := {}
	var best_d := reach
	for h in HUBS:
		if str(h.get("id", "")) == "wrens" and WrensLayout.is_at_wrens_precinct(world_pos):
			continue
		var p: Vector3 = h["pos"]
		var d := Vector2(world_pos.x - p.x, world_pos.z - p.z).length()
		if d < best_d and world_pos.y <= 34.0:
			best_d = d
			best = h
	return best

## Physically pack goods from First Light's home stock into a moored vehicle's cargo parcel.
func load_from_home(save, vehicle: String, items: Dictionary, dest_hint := "", op_id := "") -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Moored vessel required at First Light Loading Edge."}
	var existing_inb: String = save.vehicle_inbound_hub(vehicle)
	if not existing_inb.is_empty():
		var eh := _by_id(existing_inb)
		return {"ok": false, "reason": "Unload inbound cargo from %s [0 / F] before packing a new outbound parcel." % str(eh.get("name", existing_inb))}
	if items.is_empty():
		return {"ok": false, "reason": "Select goods to load."}
	var add_units := 0
	for k in items:
		if not str(k) in CARGO_KEYS:
			return {"ok": false, "reason": "Unknown cargo: %s" % str(k)}
		var q := int(items[k])
		if q <= 0:
			return {"ok": false, "reason": "Quantity must be positive."}
		var have_home := int(save.fish_baskets) if str(k) == "fish_baskets" else (int(save.fuel_drums) if str(k) == "fuel_drums" else int(save.resources.get(k, 0)))
		if have_home < q:
			return {"ok": false, "reason": "Need %d %s in First Light stock (have %d)." % [q, _resource_label(str(k), q), have_home]}
		add_units += q
	var cur_units := vehicle_cargo_count(save, vehicle)
	if cur_units + add_units > VEHICLE_CARGO_CAP:
		return {"ok": false, "reason": "%s locker full (%d/%d units)." % [vehicle_label(vehicle), cur_units, VEHICLE_CARGO_CAP]}
	# Atomic transfer: home stockpile -> vehicle physical parcel
	var entry: Dictionary = save.vehicle_cargo.get(vehicle, {})
	var cur_items: Dictionary = {}
	var lot_id := ""
	var inbound_hub := ""
	var origin := "first_light"
	if not entry.is_empty():
		cur_items = (entry.get("items", {}) as Dictionary).duplicate()
		lot_id = str(entry.get("lot_id", ""))
		inbound_hub = str(entry.get("inbound_hub", ""))
		origin = str(entry.get("origin", "first_light"))
	if lot_id.is_empty():
		lot_id = save.alloc_lot_id()
	for k in items:
		var q := int(items[k])
		if str(k) == "fish_baskets":
			save.fish_baskets = maxi(0, int(save.fish_baskets) - q)
		elif str(k) == "fuel_drums":
			save.fuel_drums = maxi(0, int(save.fuel_drums) - q)
		else:
			save.resources[k] = int(save.resources[k]) - q
		cur_items[str(k)] = int(cur_items.get(str(k), 0)) + q
	var mark := "FL -> %s" % hub_short_mark(dest_hint) if not dest_hint.is_empty() else ("FL EXPORT" if inbound_hub.is_empty() else "%s + FL" % hub_short_mark(inbound_hub))
	save.vehicle_cargo[vehicle] = {
		"lot_id": lot_id,
		"origin": origin,
		"inbound_hub": inbound_hub,
		"inbound_items": {},
		"mark": mark,
		"items": cur_items,
	}
	save.sync_regional_mirror()
	var res := {
		"ok": true,
		"lot_id": lot_id,
		"msg": "Loaded %s aboard %s (%s). Removed from home building stock." % [format_items(items), vehicle_label(vehicle), mark],
	}
	save.record_completed_op(op_id, res)
	return res

## Physically return 1 unit of a specific resource from a vehicle back to First Light home stock.
func unpack_one_to_home(save, vehicle: String, res_id: String, max_cap := 99999, op_id := "") -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if not save.has_vehicle_cargo(vehicle):
		return {"ok": false, "reason": "No cargo aboard."}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var goods: Dictionary = (entry["items"] as Dictionary).duplicate()
	if int(goods.get(res_id, 0)) <= 0:
		return {"ok": false, "reason": "No %s aboard." % _resource_label(res_id, 1)}
	var cap := mini(99999, maxi(1, max_cap))
	if res_id == "fuel_drums":
		if int(save.fuel_drums) + 1 > 999:
			return {"ok": false, "reason": "Fuel reserve full (999 drums)."}
		save.fuel_drums = int(save.fuel_drums) + 1
	elif res_id == "fish_baskets":
		if int(save.fish_baskets) + 1 > 64:
			return {"ok": false, "reason": "Fish larder full (64 baskets)."}
		save.fish_baskets = int(save.fish_baskets) + 1
	else:
		if int(save.resources.get(res_id, 0)) + 1 > cap:
			return {"ok": false, "reason": "Stockpile full (%d/%d %s)." % [int(save.resources.get(res_id, 0)), cap, _resource_label(res_id, 2)]}
		save.resources[res_id] = int(save.resources.get(res_id, 0)) + 1
	var rem := int(goods[res_id]) - 1
	if rem <= 0:
		goods.erase(res_id)
	else:
		goods[res_id] = rem
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	if inb_items.has(res_id):
		var irem := int(inb_items[res_id]) - 1
		if irem <= 0:
			inb_items.erase(res_id)
		else:
			inb_items[res_id] = irem
	if goods.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = goods
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	var res := {"ok": true, "msg": "Unpacked 1 %s back to First Light Wharf." % _resource_label(res_id, 1)}
	save.record_completed_op(op_id, res)
	return res

## Physically unload all cargo aboard a vehicle back into First Light's home stockpile.
## Atomic capacity check: if ANY commodity overflows max_cap, the entire consignment remains aboard.
func unload_to_home(save, vehicle: String, max_cap := 99999, op_id := "") -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if not save.has_vehicle_cargo(vehicle):
		# Fallback if a caller directly populated legacy regional_loads without vehicle_cargo
		var leg_hub := str(save.regional_loads.get(vehicle, ""))
		if leg_hub.is_empty():
			return {"ok": false, "reason": "No regional cargo aboard."}
		var leg_items := legacy_specialty_items(leg_hub)
		if leg_items.is_empty():
			return {"ok": false, "reason": "No regional cargo aboard."}
		save.vehicle_cargo[vehicle] = {
			"lot_id": save.alloc_lot_id(),
			"origin": leg_hub,
			"inbound_hub": leg_hub,
			"mark": "%s -> FL" % hub_short_mark(leg_hub),
			"items": leg_items,
		}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var goods: Dictionary = entry["items"]
	var cap := mini(99999, maxi(1, max_cap))
	for k in goods:
		var add := int(goods[k])
		if str(k) == "fuel_drums":
			if int(save.fuel_drums) + add > 999:
				return {"ok": false, "reason": "Fuel tank full (%d/999 drums)." % int(save.fuel_drums)}
			continue
		if str(k) == "fish_baskets":
			if int(save.fish_baskets) + add > 64:
				return {"ok": false, "reason": "Fish larder full (%d/64 baskets)." % int(save.fish_baskets)}
			continue
		var cur := int(save.resources.get(k, 0))
		if cur + add > cap:
			var rname := str(k).replace("_", " ").capitalize()
			return {
				"ok": false,
				"reason": "Stockpile full (%d/%d %s). Mill goods or build a Warehouse to make room for %s." % [cur, cap, rname, format_items(goods)],
			}
	var fish_unloaded := 0
	for k in goods:
		if str(k) == "fuel_drums":
			save.fuel_drums = mini(999, int(save.fuel_drums) + int(goods[k]))
		elif str(k) == "fish_baskets":
			fish_unloaded += int(goods[k])
			save.fish_baskets = mini(64, int(save.fish_baskets) + int(goods[k]))
		else:
			save.resources[k] = int(save.resources.get(k, 0)) + int(goods[k])
	var inbound_hub := str(entry.get("inbound_hub", ""))
	var restored_reef := false
	if fish_unloaded > 0 and vehicle == "skiff" and inbound_hub in ["atoll", "far_lantern"]:
		var rc: Dictionary = save.reef_circuit
		rc["fish_delivered_by_skiff"] = int(rc.get("fish_delivered_by_skiff", 0)) + fish_unloaded
		if bool(rc.get("missed_delivery", false)):
			rc["missed_delivery"] = false
			restored_reef = true
		save.reef_circuit = rc
	var label := format_items(goods)
	save.vehicle_cargo.erase(vehicle)
	save.sync_regional_mirror()
	var msg := ""
	if not inbound_hub.is_empty():
		var h_name := "Coral Atoll Reef" if inbound_hub == "atoll" else str(_by_id(inbound_hub).get("name", inbound_hub))
		var rx_txt := " Missed reef crossing restored by Harbour Skiff!" if restored_reef else ""
		msg = "First Light stockpile received %s from %s.%s" % [label, h_name, rx_txt]
	else:
		msg = "Returned %s to First Light Wharf stockpile." % label
	var res := {"ok": true, "msg": msg, "unloaded": goods.duplicate(), "restored_reef": restored_reef}
	save.record_completed_op(op_id, res)
	return res

func unload_specialty(save, vehicle: String, max_cap := 99999, op_id := "") -> Dictionary:
	return unload_to_home(save, vehicle, max_cap, op_id)

func lock_quote(hub_id: String, save, clock: float, window_s := QUOTE_LOCK_WINDOW_S, op_id := "") -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	if hub_id not in ["jacks", "wrens", "kiln", "orlov", "far_lantern", "bellwater", "blackwater"]:
		return {"ok": false, "reason": "Quote locking is unavailable at this port."}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	var hs := ensure_hub_state(save, hub_id, clock)
	var cur_lq: Dictionary = hs.get("locked_quote", {})
	if not cur_lq.is_empty():
		return {"ok": false, "reason": "Quote already locked at %d scrip (%ds left)." % [int(cur_lq["price"]), ceili(maxf(0.0, float(cur_lq["expires_at"]) - clock))]}
	var open_ord := int(hs.get("open_orders", 0))
	if open_ord <= 0:
		return {"ok": false, "reason": "No open purchase order at %s right now." % str(h["name"])}
	var base_earn := int((h["trade"] as Dictionary)["scrip"])
	var eff_pos := int(hs.get("stock_pos", _hub_init_stock_pos(hub_id))) + int(hs.get("inbound_committed", 0))
	var tgt := _hub_target_stock(hub_id)
	var price := stock_curve_price(base_earn, tgt, eff_pos)
	if int(hs.get("budget", 0)) < price:
		return {"ok": false, "reason": "%s purchasing budget is spent until next shift." % str(h["name"])}
	var lid := op_id if not op_id.is_empty() else "quote_%s_%d" % [hub_id, save.next_lot_id]
	save.next_lot_id += 1
	hs["inbound_committed"] = int(hs.get("inbound_committed", 0)) + 1
	var lq_rec := {
		"op_id": lid,
		"price": price,
		"expires_at": clock + window_s,
		"qty": 1,
		"weather_extended": false,
	}
	var res_silk := 0
	if hub_id == "wrens":
		res_silk = 1 if int(hs.get("silk_lots", 0)) > 0 else 0
		hs["reserved_silk"] = res_silk
		lq_rec["reserved_silk"] = res_silk
	hs["locked_quote"] = lq_rec
	var extra_msg := (" & reserved 1 silk lot" if res_silk > 0 else " (0 silk lots to reserve)") if hub_id == "wrens" else ""
	var res := {
		"ok": true,
		"price": price,
		"reserved_silk": res_silk,
		"expires_at": clock + window_s,
		"msg": "Locked %s quote at %d scrip%s for %ds." % [str(h["name"]), price, extra_msg, roundi(window_s)],
	}
	save.record_completed_op(op_id, res)
	return res

func do_specialty(hub_id: String, save, vehicle: String, clock := -1.0, op_id := "") -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or a landed seaplane alongside to load cargo."}
	var cur_inb_h: String = save.vehicle_inbound_hub(vehicle)
	if not cur_inb_h.is_empty() and not (hub_id == "kiln" and cur_inb_h == "kiln"):
		return {"ok": false, "reason": "Cargo locker full. Unload at First Light Wharf before taking another load."}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, hub_id, eff_clock)
	if hub_id == "jacks" and int(hs.get("timber_lots", 0)) <= 0:
		return {"ok": false, "reason": "Jack's timber rack is empty (0 lots left). Repair the washer or return next shift."}
	if hub_id == "wrens" and int(hs.get("silk_lots", 0)) <= 0:
		return {"ok": false, "reason": "Wren's drying racks are empty (0 silk lots left). Wait for next shift or service the loom frame [6]."}
	if hub_id == "kiln":
		if int(hs.get("ore_bins", 0)) < 2:
			return {"ok": false, "reason": "Kiln ore bins hold %d/4 ore (need 2 for a full order). Restore Ada's feed pump or wait next shift." % int(hs.get("ore_bins", 0))}
		if int(save.scrip) < KILN_ORE_LOT_PRICE:
			return {"ok": false, "reason": "Need %d scrip to buy 2 Volcanic Ore from Kiln bins (have %d)." % [KILN_ORE_LOT_PRICE, int(save.scrip)]}
	if hub_id == "orlov" and int(hs.get("specialty_lots", 0)) <= 0:
		return {"ok": false, "reason": "Orlov vault holds 0 spare silk lots until next shift."}
	if hub_id == "bellwater" and int(hs.get("stock_lots", 0)) <= 0:
		return {"ok": false, "reason": "Bellwater provisioning slip is out of stock lots until next shift."}
	if hub_id == "blackwater" and int(hs.get("salvage_lots", 0)) <= 0:
		return {"ok": false, "reason": "Blackwater winch house has 0 recovered relic lots until next shift."}
	var sp: Dictionary = h["specialty"]
	var cost: Dictionary = (sp["cost"] as Dictionary).duplicate()
	var give: Dictionary = sp["give"]
	var used_free_sample := false
	if hub_id == "wrens":
		if not bool(hs.get("sample_claimed", false)):
			cost = {}
			used_free_sample = true
		else:
			cost = {"planks": 2}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	for k in cost:
		var need := int(cost[k])
		var have_aboard := int(aboard.get(k, 0))
		if have_aboard < need:
			var rname := str(k).replace("_", " ").capitalize()
			var at_home := int(save.resources.get(k, 0))
			if at_home >= need:
				return {"ok": false, "reason": "No %s aboard %s — you have %d at First Light Wharf. Load it at the pier first [L]." % [rname, vehicle_label(vehicle), at_home]}
			return {"ok": false, "reason": "Need %d %s aboard %s." % [need, rname, vehicle_label(vehicle)]}
	var net_delta := 0
	for k in give:
		net_delta += int(give[k])
	for k in cost:
		net_delta -= int(cost[k])
	if vehicle_cargo_count(save, vehicle) + net_delta > VEHICLE_CARGO_CAP:
		return {"ok": false, "reason": "Cargo locker full. Make room before loading %s." % format_items(give)}
	# Atomically consume barter inputs from vehicle locker and load specialty goods aboard.
	var new_items: Dictionary = aboard.duplicate()
	for k in cost:
		var rem := int(new_items.get(k, 0)) - int(cost[k])
		if rem <= 0:
			new_items.erase(k)
		else:
			new_items[str(k)] = rem
	for k in give:
		new_items[str(k)] = int(new_items.get(str(k), 0)) + int(give[k])
	var prev_v_ent: Dictionary = save.vehicle_cargo.get(vehicle, {})
	var lot_id := str(prev_v_ent.get("lot_id", ""))
	if lot_id.is_empty():
		lot_id = save.alloc_lot_id()
	var merged_inb: Dictionary = (prev_v_ent.get("inbound_items", {}) as Dictionary).duplicate() if cur_inb_h == hub_id else {}
	for k in give:
		merged_inb[str(k)] = int(merged_inb.get(str(k), 0)) + int(give[k])
	save.vehicle_cargo[vehicle] = {
		"lot_id": lot_id,
		"origin": hub_id,
		"inbound_hub": hub_id,
		"inbound_items": merged_inb,
		"mark": "%s -> FL" % hub_short_mark(hub_id),
		"items": new_items,
	}
	save.sync_regional_mirror()
	if hub_id == "jacks":
		hs["timber_lots"] = maxi(0, int(hs.get("timber_lots", 1)) - 1)
		hs["visits"] = int(hs.get("visits", 0)) + 1
	elif hub_id == "wrens":
		hs["silk_lots"] = maxi(0, int(hs.get("silk_lots", 1)) - 1)
		hs["sample_claimed"] = true
		hs["visits"] = int(hs.get("visits", 0)) + 1
		if int(hs.get("reserved_silk", 0)) > 0:
			hs["reserved_silk"] = 0
			var lq_w: Dictionary = hs.get("locked_quote", {})
			if not lq_w.is_empty():
				lq_w["reserved_silk"] = 0
		if not used_free_sample:
			hs["refurbished"] = true
			hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
			on_wrens_work(save, "plank_delivery", eff_clock)
	elif hub_id == "kiln":
		save.scrip -= KILN_ORE_LOT_PRICE
		hs["ore_bins"] = maxi(0, int(hs.get("ore_bins", 2)) - 2)
		hs["visits"] = int(hs.get("visits", 0)) + 1
	elif hub_id == "orlov":
		hs["specialty_lots"] = maxi(0, int(hs.get("specialty_lots", 1)) - 1)
		hs["visits"] = int(hs.get("visits", 0)) + 1
	elif hub_id == "far_lantern":
		hs["visits"] = int(hs.get("visits", 0)) + 1
	elif hub_id == "bellwater":
		hs["stock_lots"] = maxi(0, int(hs.get("stock_lots", 1)) - 1)
		hs["visits"] = int(hs.get("visits", 0)) + 1
	elif hub_id == "blackwater":
		hs["salvage_lots"] = maxi(0, int(hs.get("salvage_lots", 1)) - 1)
		hs["visits"] = int(hs.get("visits", 0)) + 1
	var sp_tons := 0
	for _gk in give:
		sp_tons += int(give[_gk])
	BayArchipelagoGrowth.record_freight(save, hub_id, maxi(1, sp_tons))
	var sample_note := " (Finite first sample claimed — future lots cost 2 Planks aboard.)" if used_free_sample else (" (-%d scrip; %d/4 ore left in bins.)" % [KILN_ORE_LOT_PRICE, int(hs.get("ore_bins", 0))] if hub_id == "kiln" else "")
	var res := {
		"ok": true,
		"lot_id": lot_id,
		"sample_claimed": used_free_sample,
		"msg": "Loaded %s aboard %s.%s Return to First Light Wharf to unload." % [format_items(give), vehicle_label(vehicle), sample_note],
	}
	save.record_completed_op(op_id, res)
	return res

func repair_wrens_frame(save, vehicle: String, clock := -1.0, op_id := "") -> Dictionary:
	## Sprint 04 · Service Sora's High Loom frame using 1 Brass Fitting physically aboard.
	## Restores full 2 silk lots/shift capacity, hangs refurbished cliff flags, and pays bounded civic fee.
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed aircraft alongside with 1 Fitting aboard."}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "wrens", eff_clock)
	var broken := bool(hs.get("frame_broken", false))
	var needs_service := broken or int(hs.get("shifts_since_repair", 0)) > 0 or not bool(hs.get("refurbished", false))
	if not needs_service:
		return {"ok": false, "reason": "Sora's loom frame is freshly tuned and already weaving 2 silk lots/shift."}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	if int(aboard.get("fittings", 0)) < 1:
		var at_home := int(save.resources.get("fittings", 0))
		if at_home >= 1:
			return {"ok": false, "reason": "No Fitting aboard %s — you have %d at First Light Wharf. Load it at the pier first [L]." % [vehicle_label(vehicle), at_home]}
		return {"ok": false, "reason": "Need 1 Brass Fitting aboard %s to service the loom frame." % vehicle_label(vehicle)}
	# Atomically deduct 1 Fitting from vessel locker
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	var rem := int(new_items["fittings"]) - 1
	if rem <= 0:
		new_items.erase("fittings")
	else:
		new_items["fittings"] = rem
	if inb_items.has("fittings"):
		var irem := int(inb_items["fittings"]) - 1
		if irem <= 0:
			inb_items.erase("fittings")
		else:
			inb_items["fittings"] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	hs["frame_broken"] = false
	hs["shifts_since_repair"] = 0
	hs["refurbished"] = true
	hs["silk_lots"] = mini(4, int(hs.get("silk_lots", 0)) + 1)
	hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var pay := mini(WRENS_REPAIR_PAYOUT, int(hs.get("budget", 0)))
	var receipt_id := ""
	if pay > 0:
		hs["budget"] = maxi(0, int(hs.get("budget", 0)) - pay)
		save.scrip += pay
		save.trade_income += pay
		receipt_id = str(save.record_receipt("wrens", "Wren's Grotto", {"fittings": 1}, pay, eff_clock, op_id))
	BayArchipelagoGrowth.record_freight(save, "wrens", 2)
	on_wrens_work(save, "frame_repair", eff_clock)
	var pay_txt := " (+%d scrip parts fee)" % pay if pay > 0 else " (parts credited)"
	var res := {
		"ok": true,
		"payout": pay,
		"receipt_id": receipt_id,
		"silk_lots": int(hs["silk_lots"]),
		"msg": "Serviced Sora's High Loom frame! Full 2 silk lots/shift restored & refurbished silk flags raised%s." % pay_txt,
	}
	save.record_completed_op(op_id, res)
	return res

static func on_wrens_visit(save, has_hangar: bool, clock: float) -> Dictionary:
	## Sora's chapter 'The cloth over the door': observe facts; start at acknowledgement if Hangar already built!
	if save == null:
		return {}
	var ch: Dictionary = save.chapters.get("cloth_over_door", {})
	var st := str(ch.get("state", "unseen"))
	if st == "complete":
		return {}
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	if has_hangar:
		var meth := str(hf.get("wrens_method", "plank_delivery"))
		save.chapters["cloth_over_door"] = {
			"state": "complete",
			"method": meth,
			"commissioned_clock": maxf(0.0, clock),
		}
		var hs := ensure_hub_state(save, "wrens", clock)
		hs["refurbished"] = true
		return {
			"speaker": "sora",
			"title": "THE CLOTH OVER THE DOOR · ACKNOWLEDGED",
			"body": "Sora: Already framed your Twin Seaplane Hangar at First Light! We've hung the long Caldera Silk runs over the bluff in honour of your slip — bring planks or a frame fitting whenever you need cloth.",
		}
	if st == "unseen":
		save.chapters["cloth_over_door"] = {
			"state": "active",
			"method": str(hf.get("wrens_method", "")),
			"commissioned_clock": 0.0,
		}
		return {
			"speaker": "sora",
			"title": "THE CLOTH OVER THE DOOR · WREN'S HIGH LOOM",
			"body": "Sora: Welcome to the High Loom! Take your first Caldera Silk sample [1], sell 2 milled planks [2] or bolt a brass fitting into our tension wheel [6], and pick up the 20-scrip Seaplane Hangar plans [3].",
		}
	return {}

static func on_wrens_work(save, method: String, _clock: float) -> void:
	if save == null or method not in ["plank_delivery", "frame_repair"]:
		return
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	hf["wrens_method"] = method
	save.person_memory["harbour_facts"] = hf
	var ch: Dictionary = save.chapters.get("cloth_over_door", {})
	if str(ch.get("state", "unseen")) != "complete":
		save.chapters["cloth_over_door"] = {
			"state": "active",
			"method": method,
			"commissioned_clock": 0.0,
		}

static func on_hangar_built(save, clock: float) -> Dictionary:
	if save == null:
		return {}
	var ch: Dictionary = save.chapters.get("cloth_over_door", {})
	if str(ch.get("state", "unseen")) == "complete":
		return {}
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	var meth := str(hf.get("wrens_method", ""))
	if meth.is_empty():
		return {}
	save.chapters["cloth_over_door"] = {
		"state": "complete",
		"method": meth,
		"commissioned_clock": maxf(0.0, clock),
	}
	var hs := ensure_hub_state(save, "wrens", clock)
	hs["refurbished"] = true
	var detail := "those milled planks kept the drying yard booming" if meth == "plank_delivery" else "that brass tension fitting saved our third-shift loom frame"
	return {
		"speaker": "sora",
		"title": "THE CLOTH OVER THE DOOR · COMPLETE",
		"body": "Sora: Word reached the cliff — First Light's Twin Seaplane Hangar is standing and %s! Look for our new long silk runs next time you bank past Wren's Headland." % detail,
	}

static func on_kiln_visit(save, clock: float) -> Dictionary:
	## Sprint 05 · Ada's chapter 'The bell below the rim': observe facts; start at acknowledgement if pump already running!
	if save == null:
		return {}
	var hs := ensure_hub_state(save, "kiln", clock)
	var ch: Dictionary = save.chapters.get("bell_below_rim", {})
	var st := str(ch.get("state", "unseen"))
	if st == "complete":
		return {}
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	if bool(hs.get("pump_repaired", false)):
		var meth := str(hf.get("kiln_method", "towed_casting"))
		save.chapters["bell_below_rim"] = {
			"state": "complete",
			"method": meth,
			"commissioned_clock": maxf(0.0, clock),
		}
		var how := "recovering the lost feed-pump casting from the roadstead" if meth == "towed_casting" else "casting a replacement pump from your own brass and fittings"
		return {
			"speaker": "ada",
			"title": "THE BELL BELOW THE RIM · ACKNOWLEDGED",
			"body": "Ada: Hear that flywheel ringing off the caldera wall? Thank you for %s — all 4 ore bins are running and the tender is working the low channel." % how,
		}
	if st == "unseen":
		save.chapters["bell_below_rim"] = {
			"state": "active",
			"method": "",
			"commissioned_clock": 0.0,
		}
		return {
			"speaker": "ada",
			"title": "THE BELL BELOW THE RIM · ADA'S WORKS",
			"body": "Ada: Welcome to Kiln Bay! Our main feed pump cracked — normal 2-ore orders still run quiet, or bring us back to 4 ore/shift by towing our lost roadstead casting [Shift/F] OR delivering 2 Fittings + 1 Brass [6].",
		}
	return {}

func install_kiln_local_pump(save, vehicle: String, clock := -1.0, op_id := "") -> Dictionary:
	## Sprint 05 · Cast a replacement feed pump for Ada from 2 Fittings + 1 Brass physically aboard.
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed aircraft alongside with 2 Fittings + 1 Brass aboard."}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "kiln", eff_clock)
	if bool(hs.get("pump_repaired", false)):
		return {"ok": false, "reason": "Ada's feed pump is already running (4 ore/shift, flywheel & skips live)."}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	var need_fit := 2
	var need_br := 1
	if int(aboard.get("fittings", 0)) < need_fit or int(aboard.get("brass", 0)) < need_br:
		return {"ok": false, "reason": "Need 2 Fittings + 1 Brass aboard %s (or tow the lost casting from the roadstead)." % vehicle_label(vehicle)}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	for req_k in {"fittings": need_fit, "brass": need_br}:
		var rem := int(new_items[req_k]) - int({"fittings": need_fit, "brass": need_br}[req_k])
		if rem <= 0:
			new_items.erase(req_k)
		else:
			new_items[req_k] = rem
		if inb_items.has(req_k):
			var irem := int(inb_items[req_k]) - int({"fittings": need_fit, "brass": need_br}[req_k])
			if irem <= 0:
				inb_items.erase(req_k)
			else:
				inb_items[req_k] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	hs["pump_repaired"] = true
	hs["ore_bins"] = mini(4, int(hs.get("ore_bins", 0)) + 2)
	hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var pay := mini(KILN_PUMP_PAYOUT, int(hs.get("budget", 0)))
	var receipt_id := ""
	if pay > 0:
		hs["budget"] = maxi(0, int(hs.get("budget", 0)) - pay)
		save.scrip += pay
		save.trade_income += pay
		receipt_id = str(save.record_receipt("kiln", "Kiln Bay Furnace Slip", {"fittings": 2, "brass": 1}, pay, eff_clock, op_id))
	BayArchipelagoGrowth.record_freight(save, "kiln", 3)
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	hf["kiln_method"] = "local_casting"
	save.person_memory["harbour_facts"] = hf
	save.chapters["bell_below_rim"] = {"state": "complete", "method": "local_casting", "commissioned_clock": maxf(0.0, eff_clock)}
	var pay_txt := " (+%d scrip foundry fee)" % pay if pay > 0 else ""
	var res := {
		"ok": true,
		"pump_started": true,
		"method": "local_casting",
		"payout": pay,
		"receipt_id": receipt_id,
		"chapter_radio": {
			"speaker": "ada",
			"title": "THE BELL BELOW THE RIM · PUMP ONLINE",
			"body": "Ada: Cast and bolted from your own brass and fittings! Hear the shift whistle? The flywheel, lit ore skips, and 4-ore bins are running — and if you ever drag in that lost casting from the bay, it's still good foundry stock.",
		},
		"msg": "Cast replacement feed pump for Ada! Flywheel, shift whistle & 4 ore/shift online%s." % pay_txt,
	}
	save.record_completed_op(op_id, res)
	return res

func deliver_kiln_towed_casting(save, vehicle := "craft", clock := -1.0, op_id := "") -> Dictionary:
	## Sprint 05 · Deliver Ada's recovered roadstead feed-pump casting via grapple & tow.
	## Enforces physical towing proximity to Ada's Quay (zero remote delivery!) and physical parcel custody
	## for dismantled spare castings (+2 Fittings + 1 Brass loaded aboard — zero remote First Light teleport!).
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	var kt: Dictionary = save.kiln_tow
	if str(kt.get("casting_state", "floating")) != "towed":
		return {"ok": false, "reason": "Grapple and tow the lost feed-pump casting from Kiln's roadstead first [Shift/F]."}
	var towed_by := str(kt.get("towed_by", ""))
	if vehicle not in ["skiff", "craft"] or towed_by != vehicle:
		return {"ok": false, "reason": "Bring the vessel towing the feed-pump casting alongside Ada's Quay to deliver it."}
	var cpos_arr: Variant = kt.get("pos", [KilnLayout.CASTING_START_POS.x, 0.9, KilnLayout.CASTING_START_POS.z])
	var cpos := Vector3(float(cpos_arr[0]), 0.9, float(cpos_arr[2])) if (cpos_arr is Array and (cpos_arr as Array).size() == 3) else KilnLayout.CASTING_START_POS
	var max_cast_d := KilnLayout.CASTING_DELIVERY_RANGE + KilnLayout.TOW_ROPE_LEN
	var cast_d := Vector2(cpos.x - KilnLayout.SLIP_WATER_ANCHOR.x, cpos.z - KilnLayout.SLIP_WATER_ANCHOR.z).length()
	if cast_d > max_cast_d:
		return {"ok": false, "reason": "Tow the casting closer to Ada's Quay before delivering (%.0fm away — within %.0fm required)." % [cast_d, KilnLayout.CASTING_DELIVERY_RANGE]}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "kiln", eff_clock)
	if bool(hs.get("pump_repaired", false)):
		var inb_h: String = save.vehicle_inbound_hub(vehicle)
		if not inb_h.is_empty() and inb_h != "kiln":
			return {"ok": false, "reason": "Unload inbound cargo from %s at First Light Wharf before loading dismantled casting parts." % inb_h}
		if vehicle_cargo_count(save, vehicle) + 3 > VEHICLE_CARGO_CAP:
			return {"ok": false, "reason": "Free 3 cargo slots aboard %s to dismantle & haul the spare casting (+2 Fittings, +1 Brass)." % vehicle_label(vehicle)}
		kt["casting_state"] = "stored_stock"
		kt["towed_by"] = ""
		kt["pos"] = [KilnLayout.SLIP_WATER_ANCHOR.x, 0.9, KilnLayout.SLIP_WATER_ANCHOR.z]
		save.kiln_tow = kt
		var aboard: Dictionary = save.vehicle_items(vehicle).duplicate()
		aboard["fittings"] = int(aboard.get("fittings", 0)) + 2
		aboard["brass"] = int(aboard.get("brass", 0)) + 1
		var prev_e: Dictionary = save.vehicle_cargo.get(vehicle, {})
		var inb_it: Dictionary = (prev_e.get("inbound_items", {}) as Dictionary).duplicate() if inb_h == "kiln" else {}
		inb_it["fittings"] = int(inb_it.get("fittings", 0)) + 2
		inb_it["brass"] = int(inb_it.get("brass", 0)) + 1
		var lot_id := str(prev_e.get("lot_id", ""))
		if lot_id.is_empty():
			lot_id = save.alloc_lot_id()
		save.vehicle_cargo[vehicle] = {
			"lot_id": lot_id,
			"origin": "kiln",
			"inbound_hub": "kiln",
			"inbound_items": inb_it,
			"mark": "KILN -> FL",
			"items": aboard,
		}
		save.sync_regional_mirror()
		var res_sp := {
			"ok": true,
			"spare_stock": true,
			"loaded_aboard": true,
			"fittings": 2,
			"brass": 1,
			"msg": "Ada dismantled the spare recovered casting into useful stock (+2 Fittings, +1 Brass loaded aboard %s)!" % vehicle_label(vehicle),
		}
		save.record_completed_op(op_id, res_sp)
		return res_sp
	kt["casting_state"] = "delivered"
	kt["towed_by"] = ""
	kt["pos"] = [KilnLayout.SLIP_WATER_ANCHOR.x, 0.9, KilnLayout.SLIP_WATER_ANCHOR.z]
	save.kiln_tow = kt
	hs["pump_repaired"] = true
	hs["ore_bins"] = mini(4, int(hs.get("ore_bins", 0)) + 2)
	hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var pay := mini(KILN_PUMP_PAYOUT, int(hs.get("budget", 0)))
	var receipt_id := ""
	if pay > 0:
		hs["budget"] = maxi(0, int(hs.get("budget", 0)) - pay)
		save.scrip += pay
		save.trade_income += pay
		receipt_id = str(save.record_receipt("kiln", "Kiln Bay Furnace Slip", {"brass": 1}, pay, eff_clock, op_id))
	BayArchipelagoGrowth.record_freight(save, "kiln", 3)
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	hf["kiln_method"] = "towed_casting"
	save.person_memory["harbour_facts"] = hf
	save.chapters["bell_below_rim"] = {"state": "complete", "method": "towed_casting", "commissioned_clock": maxf(0.0, eff_clock)}
	var pay_txt := " (+%d scrip salvage fee)" % pay if pay > 0 else ""
	var res := {
		"ok": true,
		"pump_started": true,
		"method": "towed_casting",
		"payout": pay,
		"receipt_id": receipt_id,
		"chapter_radio": {
			"speaker": "ada",
			"title": "THE BELL BELOW THE RIM · PUMP ONLINE",
			"body": "Ada: You dragged the original casting straight off the shoal! Listen to that bell and shift whistle — the copper flywheel is turning, lit ore skips are climbing the face, and 4 ore bins/shift are open.",
		},
		"msg": "Delivered Ada's recovered Feed-Pump Casting! Flywheel, shift whistle & 4 ore/shift online%s." % pay_txt,
	}
	save.record_completed_op(op_id, res)
	return res

func toggle_kiln_fuel_divert(save, clock := -1.0, op_id := "") -> Dictionary:
	## Sprint 05 + MA-3 · Toggle Kiln's Bitumen-Shale Retort hoist allocation (requires Ada's feed pump running!).
	## Reallocates 1 incline hoist shift from the Ore Bench to Kiln's Volcanic Bitumen-Shale Retort
	## (-1 ore bin/shift hoist bandwidth -> +4 sealed diesel drums distilled from caldera bitumen shale;
	## NEVER magically transmutes metallic ore into diesel!).
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "kiln", eff_clock)
	var rep_k := bool(hs.get("pump_repaired", false))
	if not rep_k and not bool(hs.get("fuel_divert", false)):
		return {"ok": false, "reason": "Restore Ada's feed pump first [6 / Tow Casting] before firing the Kiln Bitumen-Shale Retort."}
	var next_div := not bool(hs.get("fuel_divert", false))
	hs["fuel_divert"] = next_div
	var ore_out := (3 if next_div else 4) if rep_k else 2
	var msg := "Kiln Bitumen-Shale Retort ON — reallocating 1 hoist shift to shale retorts (+4 sealed fuel drums/shift; %d ore bins/shift left for export)." % ore_out if next_div else "Kiln Bitumen-Shale Retort OFF — full %d ore bins/shift routed to marked ore bins." % ore_out
	var res := {"ok": true, "fuel_divert": next_div, "ore_per_shift": ore_out, "msg": msg}
	save.record_completed_op(op_id, res)
	return res

func load_kiln_fuel_drums(save, vehicle: String, qty := 2, clock := -1.0, op_id := "") -> Dictionary:
	## Sprint 05 · Purchase & physically load sealed fuel drums from Kiln Fuel Hulk (4 scrip/drum, debited ONCE!).
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed aircraft alongside to load fuel drums."}
	if not save.vehicle_inbound_hub(vehicle).is_empty() and save.vehicle_inbound_hub(vehicle) != "kiln":
		return {"ok": false, "reason": "Unload inbound cargo from %s at First Light Wharf before loading fuel drums." % save.vehicle_inbound_hub(vehicle)}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "kiln", eff_clock)
	var avail := int(hs.get("fuel_hulk_drums", 0))
	if avail <= 0:
		return {"ok": false, "reason": "Kiln Fuel Hulk is empty (0 drums). Route 1 hoist shift to the Bitumen-Shale Retort [7] and wait next shift."}
	var free_slots := VEHICLE_CARGO_CAP - vehicle_cargo_count(save, vehicle)
	if free_slots <= 0:
		return {"ok": false, "reason": "%s locker full (%d/%d units)." % [vehicle_label(vehicle), vehicle_cargo_count(save, vehicle), VEHICLE_CARGO_CAP]}
	var max_afford := int(save.scrip) / KILN_FUEL_DRUM_PRICE
	if max_afford <= 0:
		return {"ok": false, "reason": "Need at least %d scrip per sealed fuel drum (have %d)." % [KILN_FUEL_DRUM_PRICE, int(save.scrip)]}
	var take := mini(maxi(1, qty), mini(avail, mini(free_slots, max_afford)))
	var total_cost := take * KILN_FUEL_DRUM_PRICE
	save.scrip -= total_cost
	hs["fuel_hulk_drums"] = avail - take
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var aboard: Dictionary = save.vehicle_items(vehicle).duplicate()
	aboard["fuel_drums"] = int(aboard.get("fuel_drums", 0)) + take
	var prev_entry: Dictionary = save.vehicle_cargo.get(vehicle, {})
	var inb_items: Dictionary = (prev_entry.get("inbound_items", {}) as Dictionary).duplicate()
	inb_items["fuel_drums"] = int(inb_items.get("fuel_drums", 0)) + take
	var lot_id := str(prev_entry.get("lot_id", ""))
	if lot_id.is_empty():
		lot_id = save.alloc_lot_id()
	save.vehicle_cargo[vehicle] = {
		"lot_id": lot_id,
		"origin": "kiln",
		"inbound_hub": "kiln",
		"inbound_items": inb_items,
		"mark": "KILN -> FL",
		"items": aboard,
	}
	save.sync_regional_mirror()
	BayArchipelagoGrowth.record_freight(save, "kiln", take)
	var res := {
		"ok": true,
		"drums": take,
		"cost": total_cost,
		"msg": "Loaded %d Sealed Fuel Drum%s from Kiln Hulk (-%d scrip; %d left on hulk). Unload at First Light Wharf." % [take, "" if take == 1 else "s", total_cost, int(hs["fuel_hulk_drums"])],
	}
	save.record_completed_op(op_id, res)
	return res

# ==============================================================================
# SPRINT 06 · FAR LANTERN COLLECTIVE RAFT ("A place on the raft") & ATOLL REEF
# ==============================================================================
static func on_far_lantern_visit(save, clock: float) -> Dictionary:
	## Tessa's chapter 'A place on the raft': observe facts; never punish declining!
	if save == null:
		return {}
	var hs := ensure_hub_state(save, "far_lantern", clock)
	var ch: Dictionary = save.chapters.get("place_on_raft", {})
	var st := str(ch.get("state", "unseen"))
	if st == "complete":
		return {}
	var prio := str(hs.get("berth_priority", "unassigned"))
	var p2 := bool(hs.get("second_pontoon", false))
	if p2 or prio != "unassigned":
		var meth := "second_pontoon" if p2 else prio
		save.chapters["place_on_raft"] = {
			"state": "complete",
			"method": meth,
			"commissioned_clock": maxf(0.0, clock),
		}
		var detail := "moored a Second Pontoon so both the Public Ferry and Repair Tender run side-by-side" if p2 else ("gave the Wide Berth to the Public Ferry for commuters" if prio == "ferry" else "gave the Wide Berth to the Repair Tender for spare parts & fast repairs")
		return {
			"speaker": "tessa",
			"title": "A PLACE ON THE RAFT · ACKNOWLEDGED",
			"body": "Tessa: Word came across the brows — you already %s! The Lantern Table stays open whenever you want to reverse priority next shift or trade reef baskets." % detail,
		}
	if st == "unseen":
		save.chapters["place_on_raft"] = {
			"state": "active",
			"method": "",
			"commissioned_clock": 0.0,
		}
		return {
			"speaker": "tessa",
			"title": "A PLACE ON THE RAFT · LANTERN TABLE",
			"body": "Tessa: Pull up a bench! Both the Public Ferry (skilled commuters & meals demand) and the Repair Tender (faster outages & spare fittings) want our one Wide Berth. Reserve a priority [6] (reversible next shift), bring 2 Planks + 2 Wood + 1 Fitting for a Second Pontoon [7], or just trade — nobody disappears if you decline.",
		}
	return {}

func set_far_lantern_priority(save, priority: String, clock := -1.0, op_id := "") -> Dictionary:
	## Reserve Far Lantern's Wide Berth for 'ferry' or 'tender'. Reversible after 1 full shift rotation!
	if save == null:
		return {"ok": false, "reason": "No save"}
	if priority not in ["ferry", "tender"]:
		return {"ok": false, "reason": "Choose 'ferry' (Public Ferry) or 'tender' (Repair Tender)."}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "far_lantern", eff_clock)
	if bool(hs.get("second_pontoon", false)):
		return {"ok": false, "reason": "Second Pontoon Berth is already built — BOTH Ferry and Repair Tender berth simultaneously!"}
	var cur_p := str(hs.get("berth_priority", "unassigned"))
	var set_sh := int(hs.get("priority_set_shift", 0))
	if cur_p == priority:
		return {"ok": false, "reason": "Wide Berth is already reserved for %s." % ("Public Ferry" if priority == "ferry" else "Repair Tender")}
	if cur_p != "unassigned" and int(save.shift_index) < set_sh + 1:
		return {"ok": false, "reason": "Wide Berth priority is locked for this rotation — wait 1 shift to reverse, or supply a Second Pontoon [7]."}
	hs["berth_priority"] = priority
	hs["priority_set_shift"] = int(save.shift_index)
	hs["visits"] = int(hs.get("visits", 0)) + 1
	if priority == "tender":
		hs["tender_spares"] = mini(3, int(hs.get("tender_spares", 0)) + 1)
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	hf["raft_method"] = priority
	save.person_memory["harbour_facts"] = hf
	save.chapters["place_on_raft"] = {
		"state": "complete",
		"method": priority,
		"commissioned_clock": maxf(0.0, eff_clock),
	}
	advance_reef_circuit(save, eff_clock)
	var radio_body := "Tessa: The Public Ferry is swinging into the Wide Berth! Commuters are boarding for First Light and our common kitchen will pay more for reef fish baskets — you can still reverse next rotation or build the Second Pontoon." if priority == "ferry" else "Tessa: The Repair Tender has the Wide Berth! Outage recovery is faster and spare fittings are ready to barter for scrap on the raft — you can still reverse next rotation or build the Second Pontoon."
	var res := {
		"ok": true,
		"priority": priority,
		"chapter_radio": {
			"speaker": "tessa",
			"title": "A PLACE ON THE RAFT · %s PRIORITY" % priority.to_upper(),
			"body": radio_body,
		},
		"msg": "Far Lantern Wide Berth reserved for %s (reversible after 1 shift, or add Second Pontoon [7])." % ("Public Ferry" if priority == "ferry" else "Repair Tender"),
	}
	save.record_completed_op(op_id, res)
	return res

func build_far_lantern_second_pontoon(save, vehicle: String, site_pos: Vector3 = RaftLayout.SECOND_PONTOON_CENTER, clock := -1.0, op_id := "") -> Dictionary:
	## Supply & moor Far Lantern's Second Pontoon Berth (2 Planks + 2 Driftwood + 1 Fitting physically aboard).
	## Strictly validates foundation & firebreak clearance — rejects unsupported pontoons!
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "far_lantern", eff_clock)
	var site_chk := RaftLayout.validate_pontoon_site(site_pos, bool(hs.get("second_pontoon", false)))
	if not bool(site_chk["ok"]):
		return site_chk
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed seaplane alongside with 2 Planks + 2 Driftwood + 1 Fitting aboard."}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	var req := {"planks": 2, "driftwood": 2, "fittings": 1}
	for rk in req:
		if int(aboard.get(rk, 0)) < int(req[rk]):
			return {"ok": false, "reason": "Need 2 Planks + 2 Driftwood + 1 Fitting physically aboard %s to moor the Second Pontoon." % vehicle_label(vehicle)}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	for rk in req:
		var rem := int(new_items[rk]) - int(req[rk])
		if rem <= 0:
			new_items.erase(rk)
		else:
			new_items[rk] = rem
		if inb_items.has(rk):
			var irem := int(inb_items[rk]) - int(req[rk])
			if irem <= 0:
				inb_items.erase(rk)
			else:
				inb_items[rk] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	hs["second_pontoon"] = true
	hs["tender_spares"] = mini(3, int(hs.get("tender_spares", 0)) + 1)
	hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var pay := mini(FAR_LANTERN_PONTOON_PAYOUT, int(hs.get("budget", 0)))
	var receipt_id := ""
	if pay > 0:
		hs["budget"] = maxi(0, int(hs.get("budget", 0)) - pay)
		save.scrip += pay
		save.trade_income += pay
		receipt_id = str(save.record_receipt("far_lantern", "Far Lantern Collective Raft", req, pay, eff_clock, op_id))
	BayArchipelagoGrowth.record_freight(save, "far_lantern", 3)
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	hf["raft_method"] = "second_pontoon"
	save.person_memory["harbour_facts"] = hf
	save.chapters["place_on_raft"] = {
		"state": "complete",
		"method": "second_pontoon",
		"commissioned_clock": maxf(0.0, eff_clock),
	}
	advance_reef_circuit(save, eff_clock)
	var pay_txt := " (+%d scrip collective timber share)" % pay if pay > 0 else ""
	var res := {
		"ok": true,
		"second_pontoon": true,
		"payout": pay,
		"receipt_id": receipt_id,
		"chapter_radio": {
			"speaker": "tessa",
			"title": "A PLACE ON THE RAFT · SECOND PONTOON MOORED",
			"body": "Tessa: Hinged brow pinned and chains taut! The Public Ferry holds the Wide Berth while the Repair Tender works the new East Pontoon — two wakes leaving the raft together, zero queue.",
		},
		"msg": "Moored Far Lantern's Second Pontoon Berth! Both Public Ferry & Repair Tender now run together%s." % pay_txt,
	}
	save.record_completed_op(op_id, res)
	return res

func deliver_far_lantern_fish(save, vehicle: String, clock := -1.0, op_id := "") -> Dictionary:
	## Sell 1 Fish Basket physically aboard to Far Lantern's Common Kitchen (higher payout when Ferry & evening meals run!).
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your vessel alongside with 1 Fish Basket aboard."}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	if int(aboard.get("fish_baskets", 0)) < 1:
		return {"ok": false, "reason": "Need 1 Fish Basket aboard %s for Far Lantern's Common Kitchen." % vehicle_label(vehicle)}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	if str(entry.get("origin", "")) == "far_lantern":
		return {"ok": false, "reason": "Far Lantern Common Kitchen only buys fresh fish brought in from First Light, Coral Atoll, or Bellwater."}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "far_lantern", eff_clock)
	var ferry_on := bool(hs.get("second_pontoon", false)) or str(hs.get("berth_priority", "unassigned")) == "ferry"
	var meals_boost := 6 if (ferry_on and (int(save.served_shifts_streak) >= 1 or int(save.tavern_meals) > 0)) else (3 if ferry_on else 0)
	var pay := FAR_LANTERN_FISH_BASE + meals_boost
	if int(hs.get("budget", 0)) < pay:
		return {"ok": false, "reason": "Far Lantern kitchen budget (%d scrip) cannot cover %d scrip until next shift." % [int(hs.get("budget", 0)), pay]}
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	var rem := int(new_items["fish_baskets"]) - 1
	if rem <= 0:
		new_items.erase("fish_baskets")
	else:
		new_items["fish_baskets"] = rem
	if inb_items.has("fish_baskets"):
		var irem := int(inb_items["fish_baskets"]) - 1
		if irem <= 0:
			inb_items.erase("fish_baskets")
		else:
			inb_items["fish_baskets"] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	hs["budget"] = maxi(0, int(hs.get("budget", 0)) - pay)
	hs["reef_baskets"] = mini(6, int(hs.get("reef_baskets", 0)) + 1)
	hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
	hs["visits"] = int(hs.get("visits", 0)) + 1
	save.scrip += pay
	save.trade_income += pay
	var receipt_id := str(save.record_receipt("far_lantern", "Far Lantern Collective Raft", {"fish_baskets": 1}, pay, eff_clock, op_id))
	BayArchipelagoGrowth.record_freight(save, "far_lantern", 1)
	var res := {
		"ok": true,
		"payout": pay,
		"meals_boost": meals_boost,
		"receipt_id": receipt_id,
		"msg": "Delivered 1 Fish Basket to Far Lantern Common Kitchen: +%d scrip%s." % [pay, " (Ferry + Meals Market +%d)" % meals_boost if meals_boost > 0 else ""],
	}
	save.record_completed_op(op_id, res)
	return res

func barter_far_lantern_tender_spare(save, vehicle: String, clock := -1.0, op_id := "") -> Dictionary:
	## Repair Tender perk: barter 2 Scrap physically aboard -> +1 Brass Fitting from finite tender_spares!
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your vessel alongside with 2 Scrap aboard."}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "far_lantern", eff_clock)
	if int(hs.get("tender_spares", 0)) <= 0:
		return {"ok": false, "reason": "Repair Tender holds 0 spare fittings — reserve Tender berth [6] or build Second Pontoon [7]."}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	if int(aboard.get("scrap", 0)) < 2:
		return {"ok": false, "reason": "Need 2 Scrap physically aboard %s to barter for a Repair Tender fitting." % vehicle_label(vehicle)}
	var cur_inb: String = save.vehicle_inbound_hub(vehicle)
	if not cur_inb.is_empty() and cur_inb != "far_lantern":
		return {"ok": false, "reason": "Unload inbound cargo from %s at First Light Wharf first." % cur_inb}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var rem := int(new_items["scrap"]) - 2
	if rem <= 0:
		new_items.erase("scrap")
	else:
		new_items["scrap"] = rem
	new_items["fittings"] = int(new_items.get("fittings", 0)) + 1
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate() if cur_inb == "far_lantern" else {}
	inb_items["fittings"] = int(inb_items.get("fittings", 0)) + 1
	save.vehicle_cargo[vehicle] = {
		"lot_id": str(entry.get("lot_id", save.alloc_lot_id())),
		"origin": "far_lantern",
		"inbound_hub": "far_lantern",
		"inbound_items": inb_items,
		"mark": "RAFT -> FL",
		"items": new_items,
	}
	save.sync_regional_mirror()
	hs["tender_spares"] = maxi(0, int(hs.get("tender_spares", 1)) - 1)
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var res := {"ok": true, "msg": "Repair Tender milled 2 Scrap -> +1 Brass Fitting aboard %s (%d spares left)." % [vehicle_label(vehicle), int(hs["tender_spares"])]}
	save.record_completed_op(op_id, res)
	return res

func load_atoll_fish(save, vehicle: String, qty := 2, clock := -1.0, op_id := "") -> Dictionary:
	## Sprint 06 · Physically load fresh Reef Fish Baskets at the Coral Atoll Fish Pier (Lagoon).
	## During a wind-delayed missed delivery, Harbour Skiff picks up the stranded reef baskets for 0 scrip
	## to restore First Light's fish service; otherwise costs 4 scrip/basket from finite atoll_baskets!
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your Harbour Skiff or landed seaplane into the Coral Atoll Lagoon."}
	var cur_inb: String = save.vehicle_inbound_hub(vehicle)
	if not cur_inb.is_empty() and cur_inb != "atoll":
		return {"ok": false, "reason": "Unload inbound cargo from %s at First Light Wharf first." % cur_inb}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	advance_reef_circuit(save, eff_clock)
	var rc: Dictionary = save.reef_circuit
	var avail := int(rc.get("atoll_baskets", 0))
	if avail <= 0:
		return {"ok": false, "reason": "Atoll fish racks are empty (0 baskets). Return next shift."}
	var free_slots := VEHICLE_CARGO_CAP - vehicle_cargo_count(save, vehicle)
	if free_slots <= 0:
		return {"ok": false, "reason": "%s locker full (%d/%d units)." % [vehicle_label(vehicle), vehicle_cargo_count(save, vehicle), VEHICLE_CARGO_CAP]}
	var relief_run := bool(rc.get("missed_delivery", false)) and vehicle == "skiff"
	var take := mini(maxi(1, qty), mini(avail, free_slots))
	var cost := 0 if relief_run else take * ATOLL_FISH_PRICE
	if cost > 0 and int(save.scrip) < cost:
		var afford := int(save.scrip) / ATOLL_FISH_PRICE
		if afford <= 0:
			return {"ok": false, "reason": "Need %d scrip per fresh Atoll Fish Basket (have %d)." % [ATOLL_FISH_PRICE, int(save.scrip)]}
		take = mini(take, afford)
		cost = take * ATOLL_FISH_PRICE
	save.scrip -= cost
	rc["atoll_baskets"] = avail - take
	save.reef_circuit = rc
	var aboard: Dictionary = save.vehicle_items(vehicle).duplicate()
	aboard["fish_baskets"] = int(aboard.get("fish_baskets", 0)) + take
	var prev_e: Dictionary = save.vehicle_cargo.get(vehicle, {})
	var inb_it: Dictionary = (prev_e.get("inbound_items", {}) as Dictionary).duplicate() if cur_inb == "atoll" else {}
	inb_it["fish_baskets"] = int(inb_it.get("fish_baskets", 0)) + take
	var lot_id := str(prev_e.get("lot_id", ""))
	if lot_id.is_empty():
		lot_id = save.alloc_lot_id()
	save.vehicle_cargo[vehicle] = {
		"lot_id": lot_id,
		"origin": "atoll",
		"inbound_hub": "atoll",
		"inbound_items": inb_it,
		"mark": "ATOLL -> FL",
		"items": aboard,
	}
	save.sync_regional_mirror()
	BayArchipelagoGrowth.record_freight(save, "atoll", take)
	var mode_note := " (Relief Skiff recovery — 0 scrip! Unload at First Light to restore reef service.)" if relief_run else " (-%d scrip; %d baskets left on racks.)" % [cost, int(rc["atoll_baskets"])]
	var res := {
		"ok": true,
		"baskets": take,
		"relief_run": relief_run,
		"cost": cost,
		"msg": "Loaded %d Fresh Reef Fish Basket%s at Coral Atoll%s" % [take, "" if take == 1 else "s", mode_note],
	}
	save.record_completed_op(op_id, res)
	return res

# ==============================================================================
# MA-3 · COHERENT NON-MAGICAL FUEL SOURCES & INDUSTRIAL COMPONENT TRADE
# ==============================================================================
func press_raft_biofuel(save, vehicle: String, batches := 1, clock := -1.0, op_id := "") -> Dictionary:
	## Fuel Source 2 (Far Lantern Fish-Oil Biofuel Press): press 2 Fish Baskets physically aboard -> +2 Fuel Drums (4/shift cap).
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed aircraft alongside Far Lantern Press."}
	var cur_inb: String = save.vehicle_inbound_hub(vehicle)
	if not cur_inb.is_empty() and cur_inb != "far_lantern" and cur_inb != "atoll":
		return {"ok": false, "reason": "Unload inbound cargo from %s at First Light Wharf first." % cur_inb}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "far_lantern", eff_clock)
	var cap_left := int(hs.get("biofuel_drums_left", FAR_LANTERN_BIOFUEL_CAP))
	if cap_left < 2:
		return {"ok": false, "reason": "Far Lantern Biofuel Press reached its shift capacity (%d/%d drums left). Return next shift." % [cap_left, FAR_LANTERN_BIOFUEL_CAP]}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	var fish_have := int(aboard.get("fish_baskets", 0))
	if fish_have < 2:
		return {"ok": false, "reason": "Need 2 Fish Baskets physically aboard %s to press +2 Biofuel Drums." % vehicle_label(vehicle)}
	var max_b := mini(maxi(1, batches), mini(fish_have / 2, cap_left / 2))
	var fish_used := max_b * 2
	var drums_out := max_b * 2
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var rem_f := fish_have - fish_used
	if rem_f <= 0:
		new_items.erase("fish_baskets")
	else:
		new_items["fish_baskets"] = rem_f
	new_items["fuel_drums"] = int(new_items.get("fuel_drums", 0)) + drums_out
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate() if cur_inb in ["far_lantern", "atoll"] else {}
	if inb_items.has("fish_baskets"):
		var irem := int(inb_items["fish_baskets"]) - fish_used
		if irem <= 0:
			inb_items.erase("fish_baskets")
		else:
			inb_items["fish_baskets"] = irem
	inb_items["fuel_drums"] = int(inb_items.get("fuel_drums", 0)) + drums_out
	save.vehicle_cargo[vehicle] = {
		"lot_id": str(entry.get("lot_id", save.alloc_lot_id())),
		"origin": "far_lantern",
		"inbound_hub": "far_lantern",
		"inbound_items": inb_items,
		"mark": "RAFT -> FL",
		"items": new_items,
	}
	save.sync_regional_mirror()
	hs["biofuel_drums_left"] = maxi(0, cap_left - drums_out)
	hs["visits"] = int(hs.get("visits", 0)) + 1
	BayArchipelagoGrowth.record_freight(save, "far_lantern", drums_out)
	var res := {
		"ok": true,
		"fish_used": fish_used,
		"drums": drums_out,
		"cap_left": int(hs["biofuel_drums_left"]),
		"msg": "Pressed %d Fish Baskets -> +%d Sealed Biofuel Drums aboard %s (%d press drums left this shift)." % [fish_used, drums_out, vehicle_label(vehicle), int(hs["biofuel_drums_left"])],
	}
	save.record_completed_op(op_id, res)
	return res

func load_tanker_fuel_drums(save, hub_id: String, vehicle: String, qty := 2, clock := -1.0, op_id := "") -> Dictionary:
	## Fuel Source 3 (Port Orlov & Bellwater Coastal Tanker Tenders): finite 4 drums/shift @ 6 scrip/drum physically aboard!
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not (hub_id in ["orlov", "bellwater"]):
		return {"ok": false, "reason": "Coastal Fuel Tanker Tenders dock only at Port Orlov and Bellwater Quays."}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed aircraft alongside the Coastal Tanker Tender."}
	var cur_inb: String = save.vehicle_inbound_hub(vehicle)
	if not cur_inb.is_empty() and cur_inb != hub_id:
		return {"ok": false, "reason": "Unload inbound cargo from %s at First Light Wharf first." % cur_inb}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, hub_id, eff_clock)
	var avail := int(hs.get("tanker_drums", 0))
	if avail <= 0:
		return {"ok": false, "reason": "Coastal Tanker Tender at %s is dry (0/%d drums left). Return next shift." % [str(_by_id(hub_id).get("name", hub_id)), TANKER_DRUMS_PER_SHIFT]}
	var free_slots := VEHICLE_CARGO_CAP - vehicle_cargo_count(save, vehicle)
	if free_slots <= 0:
		return {"ok": false, "reason": "%s locker full (%d/%d units)." % [vehicle_label(vehicle), vehicle_cargo_count(save, vehicle), VEHICLE_CARGO_CAP]}
	var max_afford := int(save.scrip) / TANKER_FUEL_DRUM_PRICE
	if max_afford <= 0:
		return {"ok": false, "reason": "Need %d scrip per tanker fuel drum (have %d)." % [TANKER_FUEL_DRUM_PRICE, int(save.scrip)]}
	var take := mini(maxi(1, qty), mini(avail, mini(free_slots, max_afford)))
	var total_cost := take * TANKER_FUEL_DRUM_PRICE
	save.scrip -= total_cost
	hs["tanker_drums"] = avail - take
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var aboard: Dictionary = save.vehicle_items(vehicle).duplicate()
	aboard["fuel_drums"] = int(aboard.get("fuel_drums", 0)) + take
	var prev_e: Dictionary = save.vehicle_cargo.get(vehicle, {})
	var inb_it: Dictionary = (prev_e.get("inbound_items", {}) as Dictionary).duplicate() if cur_inb == hub_id else {}
	inb_it["fuel_drums"] = int(inb_it.get("fuel_drums", 0)) + take
	var lot_id := str(prev_e.get("lot_id", ""))
	if lot_id.is_empty():
		lot_id = save.alloc_lot_id()
	save.vehicle_cargo[vehicle] = {
		"lot_id": lot_id,
		"origin": hub_id,
		"inbound_hub": hub_id,
		"inbound_items": inb_it,
		"mark": "%s -> FL" % hub_short_mark(hub_id),
		"items": aboard,
	}
	save.sync_regional_mirror()
	BayArchipelagoGrowth.record_freight(save, hub_id, take)
	var res := {
		"ok": true,
		"drums": take,
		"cost": total_cost,
		"remaining": int(hs["tanker_drums"]),
		"msg": "Bought %d Tanker Fuel Drum%s at %s (-%d scrip; %d left on tender)." % [take, "" if take == 1 else "s", str(_by_id(hub_id).get("name", hub_id)), total_cost, int(hs["tanker_drums"])],
	}
	save.record_completed_op(op_id, res)
	return res

func industrial_quote(save, hub_id: String, mat_id: String, clock := -1.0) -> Dictionary:
	var h := _by_id(hub_id)
	var dem: Array = HUB_INDUSTRIAL_DEMAND.get(hub_id, []) as Array
	if h.is_empty() or not (mat_id in dem) or not INDUSTRIAL_BASE_PRICES.has(mat_id):
		return {"ok": false, "unit_price": 0, "reason": "%s does not buy %s." % [str(h.get("name", hub_id)), mat_id]}
	var base_p := int(INDUSTRIAL_BASE_PRICES[mat_id])
	if save == null:
		return {"ok": true, "unit_price": base_p, "base": base_p}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, hub_id, eff_clock)
	var tgt := _hub_target_stock(hub_id)
	var pos := int(hs.get("stock_pos", _hub_init_stock_pos(hub_id))) + int(hs.get("inbound_committed", 0))
	return {
		"ok": true,
		"base": base_p,
		"unit_price": stock_curve_price(base_p, tgt, pos),
		"budget": int(hs.get("budget", 0)),
		"open_orders": int(hs.get("open_orders", 0)),
	}

func sell_industrial_goods(save, hub_id: String, mat_id: String, qty: int, vehicle: String, clock := -1.0, op_id := "") -> Dictionary:
	## Sell MA-3 manufactured components physically aboard `vehicle` using bounded stock-curve pricing & itemized receipts!
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub/save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed seaplane alongside with manufactured goods aboard."}
	if qty <= 0:
		return {"ok": false, "reason": "Quantity must be positive."}
	var qinfo := industrial_quote(save, hub_id, mat_id, clock)
	if not bool(qinfo.get("ok", false)):
		return qinfo
	var aboard: Dictionary = save.vehicle_items(vehicle)
	var have_aboard := int(aboard.get(mat_id, 0))
	if have_aboard < qty:
		return {"ok": false, "reason": "Need %d %s physically aboard %s (have %d)." % [qty, _resource_label(mat_id, qty), vehicle_label(vehicle), have_aboard]}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, hub_id, eff_clock)
	if int(hs.get("open_orders", 0)) <= 0:
		return {"ok": false, "reason": "No open purchase orders at %s — return next shift." % str(h["name"])}
	var unit_p := int(qinfo["unit_price"])
	var total_pay := unit_p * qty
	if int(hs.get("budget", 0)) < total_pay:
		return {"ok": false, "reason": "%s budget (%d scrip) cannot cover %d scrip." % [str(h["name"]), int(hs.get("budget", 0)), total_pay]}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	var rem := have_aboard - qty
	if rem <= 0:
		new_items.erase(mat_id)
	else:
		new_items[mat_id] = rem
	if inb_items.has(mat_id):
		var irem := int(inb_items[mat_id]) - qty
		if irem <= 0:
			inb_items.erase(mat_id)
		else:
			inb_items[mat_id] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			if str(entry.get("origin", "")) != "first_light":
				entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	save.scrip += total_pay
	save.trade_income += total_pay
	hs["stock_pos"] = int(hs.get("stock_pos", _hub_init_stock_pos(hub_id))) + qty
	hs["open_orders"] = maxi(0, int(hs.get("open_orders", 1)) - 1)
	hs["budget"] = maxi(0, int(hs.get("budget", 0)) - total_pay)
	hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var receipt_id: String = str(save.record_receipt(hub_id, str(h["name"]), {mat_id: qty}, total_pay, eff_clock, op_id))
	BayArchipelagoGrowth.record_freight(save, hub_id, qty)
	var res := {
		"ok": true,
		"payout": total_pay,
		"unit_price": unit_p,
		"receipt_id": receipt_id,
		"msg": "Sold %d %s at %s (+%d scrip @ %d/ea)." % [qty, _resource_label(mat_id, qty), str(h["name"]), total_pay, unit_p],
	}
	save.record_completed_op(op_id, res)
	return res

static func cargo_label(hub_id: String) -> String:
	var h := _by_id(hub_id)
	if h.is_empty():
		return ""
	return format_items(h["specialty"]["give"])

func trade_payout(hub_id: String, clock := -1.0, save = null, use_fixed_base := false) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty():
		return {"base": 0, "payout": 0, "is_boom": false}
	var tr: Dictionary = h["trade"]
	var base_earn: int = int(tr["scrip"])
	if save == null:
		return {"base": base_earn, "payout": base_earn, "is_boom": false, "high_demand": false}
	var hs := ensure_hub_state(save, hub_id, clock)
	var tgt := _hub_target_stock(hub_id)
	var pos := int(hs.get("stock_pos", _hub_init_stock_pos(hub_id)))
	var inb := int(hs.get("inbound_committed", 0))
	var lq: Dictionary = hs.get("locked_quote", {})
	var locked := (not lq.is_empty()) and (not use_fixed_base)
	var earn := base_earn if use_fixed_base else (int(lq["price"]) if locked else stock_curve_price(base_earn, tgt, pos + inb))
	var open_ord := int(hs.get("open_orders", 0))
	var info := {
		"base": base_earn,
		"payout": earn,
		"is_boom": false,
		"high_demand": (pos + inb < tgt and open_ord > 0),
		"stock_pos": pos,
		"inbound_committed": inb,
		"target": tgt,
		"open_orders": open_ord,
		"budget": int(hs.get("budget", 0)),
		"district_level": BayArchipelagoGrowth.district_level(save, hub_id),
		"budget_mult": BayArchipelagoGrowth.budget_multiplier(save, hub_id),
		"locked": locked,
		"expires_in": maxf(0.0, float(lq.get("expires_at", 0.0)) - maxf(0.0, clock)) if locked else 0.0,
	}
	if hub_id == "jacks":
		var rep := bool(hs.get("washer_repaired", false))
		info["washer_repaired"] = rep
		info["timber_lots"] = int(hs.get("timber_lots", 0))
		info["timber_cap"] = 4 if rep else 2
	elif hub_id == "wrens":
		info["reserved_silk"] = int(hs.get("reserved_silk", 0))
		info["sample_claimed"] = bool(hs.get("sample_claimed", false))
		info["silk_lots"] = int(hs.get("silk_lots", 2))
		info["silk_cap"] = 4
		info["weavers_active"] = int(hs.get("weavers_active", 2))
		info["frame_broken"] = bool(hs.get("frame_broken", false))
		info["shifts_since_repair"] = int(hs.get("shifts_since_repair", 0))
		info["refurbished"] = bool(hs.get("refurbished", false))
	elif hub_id == "kiln":
		info["pump_repaired"] = bool(hs.get("pump_repaired", false))
		info["ore_bins"] = int(hs.get("ore_bins", 2))
		info["fuel_divert"] = bool(hs.get("fuel_divert", false))
		info["fuel_hulk_drums"] = int(hs.get("fuel_hulk_drums", 2))
	elif hub_id == "orlov":
		info["awnings_built"] = int(hs.get("awnings_built", 0))
		info["specialty_lots"] = int(hs.get("specialty_lots", 2))
		info["tanker_drums"] = int(hs.get("tanker_drums", TANKER_DRUMS_PER_SHIFT))
	elif hub_id == "far_lantern":
		info["berth_priority"] = str(hs.get("berth_priority", "unassigned"))
		info["priority_set_shift"] = int(hs.get("priority_set_shift", 0))
		info["second_pontoon"] = bool(hs.get("second_pontoon", false))
		info["reef_baskets"] = int(hs.get("reef_baskets", 2))
		info["tender_spares"] = int(hs.get("tender_spares", 0))
		info["biofuel_drums_left"] = int(hs.get("biofuel_drums_left", FAR_LANTERN_BIOFUEL_CAP))
		var ferry_on := bool(hs.get("second_pontoon", false)) or str(hs.get("berth_priority", "unassigned")) == "ferry"
		var meals_boost := 6 if (ferry_on and (int(save.served_shifts_streak) >= 1 or int(save.tavern_meals) > 0)) else (3 if ferry_on else 0)
		info["fish_kitchen_payout"] = FAR_LANTERN_FISH_BASE + meals_boost
	elif hub_id == "bellwater":
		info["stock_lots"] = int(hs.get("stock_lots", 2))
		info["tanker_drums"] = int(hs.get("tanker_drums", TANKER_DRUMS_PER_SHIFT))
	elif hub_id == "blackwater":
		info["salvage_lots"] = int(hs.get("salvage_lots", 2))
	return info

func do_trade(hub_id: String, save, clock := -1.0, vehicle := "", op_id := "", use_fixed_base := false) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed seaplane alongside with cargo aboard to sell."}
	var tr: Dictionary = h["trade"]
	var ins: Dictionary = tr["inputs"]
	var aboard: Dictionary = save.vehicle_items(vehicle)
	for k in ins:
		var need := int(ins[k])
		var have_aboard := int(aboard.get(k, 0))
		if have_aboard < need:
			var rname := str(k).replace("_", " ").capitalize()
			var at_home := int(save.resources.get(k, 0))
			if at_home >= need:
				return {"ok": false, "reason": "No %s aboard %s — you have %d at First Light Wharf. Load it at the pier first [L]." % [rname, vehicle_label(vehicle), at_home]}
			return {"ok": false, "reason": "Need %d %s aboard %s." % [need, rname, vehicle_label(vehicle)]}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var pay_info: Dictionary = trade_payout(hub_id, eff_clock, save, use_fixed_base)
	var earn: int = int(pay_info["payout"])
	var is_boom: bool = bool(pay_info["is_boom"])
	var hs: Dictionary = ensure_hub_state(save, hub_id, eff_clock)
	if int(hs.get("open_orders", 0)) <= 0:
		return {"ok": false, "reason": "No open purchase order at %s — return next shift." % str(h["name"])}
	if int(hs.get("budget", 0)) < earn:
		return {"ok": false, "reason": "%s purchasing budget (%d scrip) cannot cover %d scrip until next shift." % [str(h["name"]), int(hs.get("budget", 0)), earn]}
	# Atomically deduct physical cargo from the vessel locker & keep inbound_items/inbound_hub accurate.
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	for k in ins:
		var rem := int(new_items.get(k, 0)) - int(ins[k])
		if rem <= 0:
			new_items.erase(k)
		else:
			new_items[str(k)] = rem
		if inb_items.has(k):
			var irem := int(inb_items[k]) - int(ins[k])
			if irem <= 0:
				inb_items.erase(k)
			else:
				inb_items[str(k)] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			if str(entry.get("origin", "")) != "first_light":
				entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	save.scrip += earn
	save.trade_income += earn
	var repaired_now := false
	if not use_fixed_base:
		var lq: Dictionary = hs.get("locked_quote", {})
		if not lq.is_empty():
			hs["inbound_committed"] = maxi(0, int(hs.get("inbound_committed", 0)) - int(lq.get("qty", 1)))
			if hub_id == "wrens":
				hs["reserved_silk"] = 0
			hs["locked_quote"] = {}
	hs["stock_pos"] = int(hs.get("stock_pos", _hub_init_stock_pos(hub_id))) + 1
	hs["open_orders"] = maxi(0, int(hs.get("open_orders", 1)) - 1)
	hs["budget"] = maxi(0, int(hs.get("budget", 0)) - earn)
	hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
	hs["visits"] = int(hs.get("visits", 0)) + 1
	if hub_id == "jacks":
		if not bool(hs.get("washer_repaired", false)):
			hs["washer_repaired"] = true
			hs["timber_lots"] = mini(4, int(hs.get("timber_lots", 0)) + 1)
			repaired_now = true
	elif hub_id == "wrens":
		hs["refurbished"] = true
		on_wrens_work(save, "plank_delivery", eff_clock)
	elif hub_id == "orlov":
		hs["awnings_built"] = mini(4, int(hs.get("awnings_built", 0)) + 1)
		advance_reef_circuit(save, eff_clock)
	var receipt_id: String = str(save.record_receipt(hub_id, str(h["name"]), ins, earn, eff_clock, op_id))
	var tot_ins := 0
	for _ik in ins:
		tot_ins += int(ins[_ik])
	BayArchipelagoGrowth.record_freight(save, hub_id, maxi(1, tot_ins))
	var suffix := " · Orlov market awning raised (%d/4)!" % int(hs["awnings_built"]) if hub_id == "orlov" else ""
	if repaired_now:
		suffix += " · Jack's timber washer repaired! Moving carriage online (2 timber lots/shift)."
	var res := {
		"ok": true,
		"payout": earn,
		"is_boom": is_boom,
		"repaired_washer": repaired_now,
		"receipt_id": receipt_id,
		"msg": "Delivered to %s: +%d scrip%s" % [str(h["name"]), earn, suffix],
	}
	save.record_completed_op(op_id, res)
	return res

func do_blueprint(hub_id: String, save) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	var bp: Dictionary = h["blueprint"]
	var unlocks: Array = bp["unlocks"]
	var all_owned := true
	for uid in unlocks:
		if not str(uid) in save.unlocked_blueprints:
			all_owned = false
	if all_owned:
		return {"ok": false, "reason": "Blueprint already unlocked"}
	var cost := int(bp["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip (deliver goods [2] first)" % cost}
	save.scrip -= cost
	for uid in unlocks:
		if not str(uid) in save.unlocked_blueprints:
			save.unlocked_blueprints.append(str(uid))
	return {"ok": true, "msg": "Unlocked %s!" % str(bp["label"])}

func do_recruit(hub_id: String, save, max_berths: int) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	var rec: Dictionary = h["recruit"]
	for r in save.residents:
		if str(r.get("id", "")) == str(rec["id"]):
			return {"ok": false, "reason": "%s already serves at First Light Bay!" % str(rec["name"])}
	if save.residents.size() >= max_berths:
		return {"ok": false, "reason": "Full berths (%d/%d) — build Bunkhouse!" % [save.residents.size(), max_berths]}
	var cost := int(rec["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip to hire %s" % [cost, str(rec["name"])]}
	save.scrip -= cost
	save.residents.append({"id": str(rec["id"]), "name": str(rec["name"]), "role": str(rec["role"])})
	if str(rec["id"]) == "crew_lin":
		var whs_r := ensure_hub_state(save, "wrens", -1.0)
		whs_r["weavers_active"] = 1
		return {"ok": true, "msg": "Recruited %s from %s! Sora's High Loom now runs on 1 weaver (1 silk lot/shift)." % [str(rec["name"]), str(h["name"])]}
	return {"ok": true, "msg": "Recruited %s from %s!" % [str(rec["name"]), str(h["name"])]}

static func _by_id(hub_id: String) -> Dictionary:
	for h in HUBS:
		if str(h["id"]) == hub_id:
			return h
	return {}
