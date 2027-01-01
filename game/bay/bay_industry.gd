extends Node3D
## Mechanical Archipelago · Sprint MA-3 · Powered Industrial Manufacturing Stations.
## Connects Sawmill, Foundry Furnace, Ropeworks Loft, Machine Workshop & Biofuel Still
## to BayPower (live torque/speed/overload/jam) and BayLogistics (cableway input/output)
## with physical input hoppers, visible 6-slot finite output racks, maintenance wear/repair,
## strict zero-loss conservation, and live spinning Rotor_* machinery.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const Palette = preload("res://game/palette.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")

const RACK_PROPS := {
	"crate": preload("res://game/assets/props/mp5_rack_crate.glb"),
	"planks": preload("res://game/assets/props/mp5_rack_planks.glb"),
	"ingots": preload("res://game/assets/props/mp5_rack_ingots.glb"),
	"brass": preload("res://game/assets/props/mp5_rack_brass.glb"),
}

const OUTPUT_RACK_CAP := 6
const INPUT_BUF_CAP := 16
const FISH_BASKET_CAP := 64
const FUEL_DRUM_CAP := 999
const WEAR_SLOW_THRESHOLD := 0.75
const WEAR_SLOW_MULT := 0.65

const STATION_IDS := [
	"sawmill_station",
	"foundry_furnace",
	"ropeworks_loft",
	"machine_workshop",
	"biofuel_still",
]

const STATION_RECIPES := {
	"sawmill_station": ["saw_planks_coke", "saw_hemp_strip"],
	"foundry_furnace": ["smelt_ore_ingots", "smelt_scrap_ingots"],
	"ropeworks_loft": ["twist_hemp_rope", "braid_reinforced_cable"],
	"machine_workshop": ["mill_gears", "turn_shafts", "forge_fittings_batch"],
	"biofuel_still": ["press_fish_biofuel"],
}

const REPAIR_COSTS := {
	"sawmill_station": {"scrap": 1},
	"foundry_furnace": {"fittings": 1},
	"ropeworks_loft": {"scrap": 1},
	"machine_workshop": {"fittings": 1},
	"biofuel_still": {"scrap": 1},
}

const RECIPES := {
	"saw_planks_coke": {
		"station": "sawmill_station",
		"label": "Saw Planks + Coal Coke",
		"inputs": {"driftwood": 2},
		"outputs": {"planks": 4, "coal_coke": 1},
		"cycle_s": 4.5,
		"wear": 0.035,
	},
	"saw_hemp_strip": {
		"station": "sawmill_station",
		"label": "Strip Hemp Fibre + Plank",
		"inputs": {"driftwood": 2},
		"outputs": {"hemp_fibre": 4, "planks": 1},
		"cycle_s": 4.2,
		"wear": 0.03,
	},
	"smelt_ore_ingots": {
		"station": "foundry_furnace",
		"label": "Smelt Ore + Coke -> Ingots & Brass",
		"inputs": {"volcanic_ore": 1, "coal_coke": 1},
		"outputs": {"ingot_metal": 2, "brass": 1},
		"cycle_s": 8.0,
		"wear": 0.08,
	},
	"smelt_scrap_ingots": {
		"station": "foundry_furnace",
		"label": "Smelt Scrap + Coke -> Ingots",
		"inputs": {"scrap": 2, "coal_coke": 1},
		"outputs": {"ingot_metal": 2},
		"cycle_s": 6.5,
		"wear": 0.07,
	},
	"twist_hemp_rope": {
		"station": "ropeworks_loft",
		"label": "Twist Hemp -> Rope",
		"inputs": {"hemp_fibre": 2},
		"outputs": {"rope": 5},
		"cycle_s": 4.5,
		"wear": 0.03,
	},
	"braid_reinforced_cable": {
		"station": "ropeworks_loft",
		"label": "Braid Steel-Core Cable",
		"inputs": {"rope": 2, "ingot_metal": 1},
		"outputs": {"reinforced_cable": 2},
		"cycle_s": 7.5,
		"wear": 0.06,
	},
	"mill_gears": {
		"station": "machine_workshop",
		"label": "Machine Precision Gears",
		"inputs": {"ingot_metal": 1, "brass": 1},
		"outputs": {"gears": 2},
		"cycle_s": 7.0,
		"wear": 0.08,
	},
	"turn_shafts": {
		"station": "machine_workshop",
		"label": "Turn Steel Drive Shafts",
		"inputs": {"ingot_metal": 2},
		"outputs": {"shafts": 2},
		"cycle_s": 6.5,
		"wear": 0.07,
	},
	"forge_fittings_batch": {
		"station": "machine_workshop",
		"label": "Batch Forge Brass Fittings",
		"inputs": {"ingot_metal": 1, "brass": 1},
		"outputs": {"fittings": 4},
		"cycle_s": 5.5,
		"wear": 0.05,
	},
	"press_fish_biofuel": {
		"station": "biofuel_still",
		"label": "Press Fish-Oil Biofuel Drums",
		"inputs": {"fish_baskets": 2},
		"outputs": {"fuel_drums": 2},
		"cycle_s": 8.0,
		"wear": 0.06,
	},
}

const ROTOR_BY_STATION := {
	"sawmill_station": {"name": "Rotor_Saw", "axis": "z", "speed": 6.5},
	"foundry_furnace": {"name": "Rotor_Blower", "axis": "z", "speed": 5.2},
	"ropeworks_loft": {"name": "Rotor_Spindle", "axis": "x", "speed": 4.2},
	"machine_workshop": {"name": "Rotor_Lathe", "axis": "x", "speed": 5.8},
	"biofuel_still": {"name": "Rotor_Press", "axis": "y", "speed": 2.4},
}

var _station_visuals: Dictionary = {}  ## pid -> {root, crates, lamp_mat, label}
var _power_restored_hint: Dictionary = {}  ## pid -> bool (live network can resume full power if Hand-Crank Fallback disengaged)
var running_pids: Dictionary = {}  ## pid -> bool (exact ground-truth running state this step for spatial audio!)
var staffed_by: Dictionary = {}  ## LB-4: Lanternmouth station pid -> exclusive Pioneer resident_id tending it
var _npr = null
var total_batches_completed := 0
var total_items_produced := 0

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline

static func is_station_kit(kit_id: String) -> bool:
	return kit_id in STATION_IDS

static func default_recipe_for(kit_id: String) -> String:
	var list: Array = STATION_RECIPES.get(kit_id, []) as Array
	return str(list[0]) if not list.is_empty() else ""

static func recipe_output_count(recipe_id: String) -> int:
	var r: Dictionary = RECIPES.get(recipe_id, {}) as Dictionary
	var outs: Dictionary = r.get("outputs", {}) as Dictionary
	var tot := 0
	for k in outs:
		tot += int(outs[k])
	return tot

static func ensure_station(save, pid: String, kit_id: String) -> Dictionary:
	if save == null or not is_station_kit(kit_id):
		return {}
	if not (save.industry_stations is Dictionary):
		save.industry_stations = {}
	if not save.industry_stations.has(pid):
		save.industry_stations[pid] = {
			"recipe_id": default_recipe_for(kit_id),
			"input_buf": {},
			"output_rack": [],
			"progress": 0.0,
			"halted_reason": "NO POWER",
			"maintenance_wear": 0.0,
		}
	var st: Dictionary = save.industry_stations[pid]
	if not RECIPES.has(str(st.get("recipe_id", ""))):
		st["recipe_id"] = default_recipe_for(kit_id)
	if not (st.get("input_buf") is Dictionary):
		st["input_buf"] = {}
	if not (st.get("output_rack") is Array):
		st["output_rack"] = []
	return st

## Computes total items inside input_buf + output_rack that would need staging-rack space on remote deconstruction.
static func pending_station_items(save, pid: String) -> Dictionary:
	var out: Dictionary = {}
	if save == null or not (save.industry_stations is Dictionary) or not save.industry_stations.has(pid):
		return out
	var st: Dictionary = save.industry_stations[pid]
	var ib: Dictionary = st.get("input_buf", {}) as Dictionary
	for k in ib:
		if int(ib[k]) > 0:
			out[str(k)] = int(out.get(str(k), 0)) + int(ib[k])
	var rack: Array = st.get("output_rack", []) as Array
	for item in rack:
		var ik := str(item)
		out[ik] = int(out.get(ik, 0)) + 1
	return out

## Zero-loss cleanup when a processing station is deconstructed (refunds input_buf + output_rack locally, respecting caps & remote custody!).
static func on_piece_removed(save, pid: String, pos := Vector3.ZERO) -> void:
	if save == null or not (save.industry_stations is Dictionary) or not save.industry_stations.has(pid):
		return
	BayEngineering.sync_frontier_sites(save)
	var rsite := BayEngineering.site_at_pos(pos) if pos != Vector3.ZERO else ""
	var items := pending_station_items(save, pid)
	for k in items:
		var q := int(items[k])
		if q <= 0:
			continue
		_credit_local(save, rsite, str(k), q)
	save.industry_stations.erase(pid)

static func prune_stale_ids(save, builder) -> void:
	if save == null or builder == null or not (save.industry_stations is Dictionary):
		return
	var valid: Dictionary = {}
	for p in builder.placed:
		if str(p.get("state", "complete")) == "complete" and is_station_kit(str(p["kit_id"])):
			valid[str(p["id"])] = true
	for k in (save.industry_stations as Dictionary).keys():
		if not valid.has(str(k)):
			save.industry_stations.erase(k)

static func _vessel_at_remote_site(save, vk: String, rsite: String) -> bool:
	if save == null or rsite.is_empty():
		return true
	BayEngineering.sync_frontier_sites(save)
	if not (BayEngineering.live_vehicles_active or BayEngineering.is_frontier_site_id(rsite)):
		return true
	if not BayEngineering.has_vehicle_coords(save, vk):
		return true
	return BayEngineering.is_vehicle_at_site(save, vk, rsite)

static func _remote_vessel_count(save, mat: String, rsite := "") -> int:
	var tot := 0
	for vk in ["craft", "skiff"]:
		if not rsite.is_empty() and not _vessel_at_remote_site(save, vk, rsite):
			continue
		tot += int(save.vehicle_items(vk).get(mat, 0))
	return tot

static func _remote_vessel_free_slots(save, rsite := "") -> int:
	var free_s := 0
	for vk in ["craft", "skiff"]:
		if vk == "skiff" and save.skiff.is_empty():
			continue
		if not rsite.is_empty() and not _vessel_at_remote_site(save, vk, rsite):
			continue
		var cur_inb: String = save.vehicle_inbound_hub(vk)
		if not cur_inb.is_empty():
			continue
		var used := 0
		var items: Dictionary = save.vehicle_items(vk)
		for k in items:
			used += int(items[k])
		free_s += maxi(0, 8 - used)
	return free_s

static func can_credit_local(save, rsite: String, mat: String, qty: int) -> bool:
	if qty <= 0:
		return true
	if not rsite.is_empty():
		if mat in ["fish_baskets", "fuel_drums"]:
			return _remote_vessel_free_slots(save, rsite) >= qty
		return BayEngineering.can_refund_to_rack(save, rsite, {mat: qty})
	if mat == "fish_baskets":
		return int(save.fish_baskets) + qty <= FISH_BASKET_CAP
	if mat == "fuel_drums":
		return int(save.fuel_drums) + qty <= FUEL_DRUM_CAP
	return int(save.resources.get(mat, 0)) + qty <= 99999

## Atomic multi-item credit check preventing shared-pool overflow (e.g. remote Biofuel Still refunding BOTH fish_baskets & fuel_drums into the same docked vessel!).
static func can_credit_items(save, rsite: String, items: Dictionary) -> bool:
	if save == null or items.is_empty():
		return true
	if not rsite.is_empty():
		var vessel_need := 0
		var rack_need: Dictionary = {}
		for k in items:
			var q := int(items[k])
			if q <= 0:
				continue
			var ks := str(k)
			if ks in ["fish_baskets", "fuel_drums"]:
				vessel_need += q
			else:
				rack_need[ks] = int(rack_need.get(ks, 0)) + q
		if vessel_need > 0 and _remote_vessel_free_slots(save, rsite) < vessel_need:
			return false
		if not rack_need.is_empty() and not BayEngineering.can_refund_to_rack(save, rsite, rack_need):
			return false
		return true
	for k in items:
		var q := int(items[k])
		if q > 0 and not can_credit_local(save, "", str(k), q):
			return false
	return true

static func _can_debit_local(save, rsite: String, mat: String, qty: int) -> bool:
	if not rsite.is_empty():
		if mat in ["fish_baskets", "fuel_drums"]:
			return _remote_vessel_count(save, mat, rsite) >= qty
		return int(BayEngineering.rack_items(save, rsite).get(mat, 0)) >= qty
	if mat == "fish_baskets":
		return int(save.fish_baskets) >= qty
	if mat == "fuel_drums":
		return int(save.fuel_drums) >= qty
	return int(save.resources.get(mat, 0)) >= qty

static func _debit_local(save, rsite: String, mat: String, qty: int) -> bool:
	if not _can_debit_local(save, rsite, mat, qty):
		return false
	if not rsite.is_empty():
		if mat in ["fish_baskets", "fuel_drums"]:
			var rem_need := qty
			for vk in ["craft", "skiff"]:
				if rem_need <= 0:
					break
				if not _vessel_at_remote_site(save, vk, rsite):
					continue
				var v_items: Dictionary = save.vehicle_items(vk)
				var have_v := int(v_items.get(mat, 0))
				if have_v <= 0:
					continue
				var take_v := mini(rem_need, have_v)
				var ent: Dictionary = (save.vehicle_cargo[vk] as Dictionary).duplicate(true)
				var items_d: Dictionary = (ent["items"] as Dictionary).duplicate()
				var left_v := have_v - take_v
				if left_v <= 0:
					items_d.erase(mat)
				else:
					items_d[mat] = left_v
				if items_d.is_empty():
					save.vehicle_cargo.erase(vk)
				else:
					ent["items"] = items_d
					if ent.get("inbound_items") is Dictionary:
						var ii: Dictionary = (ent["inbound_items"] as Dictionary).duplicate()
						if ii.has(mat):
							var ki := mini(int(ii[mat]), left_v)
							if ki <= 0:
								ii.erase(mat)
							else:
								ii[mat] = ki
						ent["inbound_items"] = ii
						if ii.is_empty():
							ent["inbound_hub"] = ""
					save.vehicle_cargo[vk] = ent
				save.sync_regional_mirror()
				rem_need -= take_v
			return rem_need == 0
		return BayEngineering.debit_rack(save, rsite, {mat: qty})
	if mat == "fish_baskets":
		save.fish_baskets = int(save.fish_baskets) - qty
		return true
	if mat == "fuel_drums":
		save.fuel_drums = int(save.fuel_drums) - qty
		return true
	save.resources[mat] = int(save.resources.get(mat, 0)) - qty
	return true

static func _credit_local(save, rsite: String, mat: String, qty: int) -> bool:
	if qty <= 0:
		return true
	if not rsite.is_empty():
		if mat in ["fish_baskets", "fuel_drums"]:
			if _remote_vessel_free_slots(save, rsite) < qty:
				return false
			var rem_add := qty
			for vk in ["craft", "skiff"]:
				if rem_add <= 0:
					break
				if vk == "skiff" and save.skiff.is_empty():
					continue
				if not _vessel_at_remote_site(save, vk, rsite):
					continue
				if not save.vehicle_inbound_hub(vk).is_empty():
					continue
				var items_d: Dictionary = save.vehicle_items(vk).duplicate()
				var used := 0
				for k_u in items_d:
					used += int(items_d[k_u])
				var room := maxi(0, 8 - used)
				if room <= 0:
					continue
				var put := mini(rem_add, room)
				items_d[mat] = int(items_d.get(mat, 0)) + put
				var prev_e: Dictionary = save.vehicle_cargo.get(vk, {})
				var lid := str(prev_e.get("lot_id", ""))
				if lid.is_empty():
					lid = save.alloc_lot_id()
				save.vehicle_cargo[vk] = {
					"lot_id": lid,
					"origin": str(prev_e.get("origin", "first_light")),
					"inbound_hub": "",
					"inbound_items": {},
					"mark": str(prev_e.get("mark", "REMOTE SITE")),
					"items": items_d,
				}
				save.sync_regional_mirror()
				rem_add -= put
			return rem_add == 0
		var res := BayEngineering.deposit_crate_to_rack(save, rsite, mat, qty)
		return bool(res.get("ok", false))
	if mat == "fish_baskets":
		if int(save.fish_baskets) + qty > FISH_BASKET_CAP:
			return false
		save.fish_baskets = int(save.fish_baskets) + qty
		return true
	if mat == "fuel_drums":
		if int(save.fuel_drums) + qty > FUEL_DRUM_CAP:
			return false
		save.fuel_drums = int(save.fuel_drums) + qty
		return true
	if int(save.resources.get(mat, 0)) + qty > 99999:
		return false
	save.resources[mat] = int(save.resources.get(mat, 0)) + qty
	return true

## Loads 1 full batch of the active recipe's inputs from local stock (First Light stores or remote Staging Rack) into station input_buf!
static func load_batch(save, builder, pid: String) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save/builder context."}
	BayEngineering.sync_frontier_sites(save)
	var rec: Dictionary = builder.find_piece(pid)
	if rec.is_empty() or str(rec.get("state", "complete")) != "complete":
		return {"ok": false, "reason": "Station not complete."}
	var kid := str(rec["kit_id"])
	if not is_station_kit(kid):
		return {"ok": false, "reason": "Not an industrial station."}
	var st := ensure_station(save, pid, kid)
	var rspec: Dictionary = RECIPES[str(st["recipe_id"])]
	var ins: Dictionary = rspec["inputs"]
	var ib: Dictionary = st["input_buf"]
	var cur_ib_tot := 0
	for k in ib:
		cur_ib_tot += int(ib[k])
	var need_add := 0
	for k in ins:
		need_add += int(ins[k])
	if cur_ib_tot + need_add > INPUT_BUF_CAP:
		return {"ok": false, "reason": "Station input hopper is full (%d/%d)." % [cur_ib_tot, INPUT_BUF_CAP]}
	var rsite := BayEngineering.site_at_pos(rec["pos"] as Vector3)
	for k in ins:
		if not _can_debit_local(save, rsite, str(k), int(ins[k])):
			var src_s := ("aboard docked vessel" if str(k) in ["fish_baskets", "fuel_drums"] else "in local Staging Rack") if not rsite.is_empty() else "in First Light stores"
			return {"ok": false, "reason": "Need %d %s %s to feed %s." % [int(ins[k]), str(k).replace("_", " ").capitalize(), src_s, str(rspec["label"])]}
	for k in ins:
		_debit_local(save, rsite, str(k), int(ins[k]))
		ib[str(k)] = int(ib.get(str(k), 0)) + int(ins[k])
	return {"ok": true, "msg": "Loaded batch into %s hopper (%s)." % [str(KitCatalog.get_piece(kid).display_name), str(rspec["label"])]}

## Collects finished items off the visible 6-slot Output Rack into local storage (100% conserved; stops cleanly if remote rack full!).
static func collect_output(save, builder, pid: String) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save/builder context."}
	BayEngineering.sync_frontier_sites(save)
	var rec: Dictionary = builder.find_piece(pid)
	if rec.is_empty():
		return {"ok": false, "reason": "Station not found."}
	var kid := str(rec["kit_id"])
	var st := ensure_station(save, pid, kid)
	var rack: Array = st["output_rack"]
	if rack.is_empty():
		return {"ok": false, "reason": "Output rack is empty."}
	var rsite := BayEngineering.site_at_pos(rec["pos"] as Vector3)
	var taken: Dictionary = {}
	var taken_tot := 0
	var keep: Array = []
	for raw in rack:
		var mk := str(raw)
		if _credit_local(save, rsite, mk, 1):
			taken[mk] = int(taken.get(mk, 0)) + 1
			taken_tot += 1
		else:
			keep.append(mk)
	st["output_rack"] = keep
	if taken_tot <= 0:
		var first_mk := str(keep[0]) if not keep.is_empty() else ""
		var full_msg := "First Light storage cap reached (%s) — clear space before unloading." % first_mk.replace("_", " ").capitalize()
		if not rsite.is_empty():
			full_msg = "Docked vessel cargo is full — clear vessel slots before unloading." if first_mk in ["fish_baskets", "fuel_drums"] else "Local Staging Rack is full — clear space before unloading station output."
		return {"ok": false, "reason": full_msg}
	var parts: Array[String] = []
	for k in taken:
		parts.append("+%d %s" % [int(taken[k]), str(k).replace("_", " ").capitalize()])
	return {"ok": true, "collected": taken, "count": taken_tot, "msg": "Collected %s from %s output rack." % [", ".join(parts), str(KitCatalog.get_piece(kid).display_name)]}

## Repairs station maintenance wear back to 0.0 using real local scrap/fittings!
static func repair_station(save, builder, pid: String) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save/builder context."}
	BayEngineering.sync_frontier_sites(save)
	var rec: Dictionary = builder.find_piece(pid)
	if rec.is_empty():
		return {"ok": false, "reason": "Station not found."}
	var kid := str(rec["kit_id"])
	var st := ensure_station(save, pid, kid)
	if float(st.get("maintenance_wear", 0.0)) < 0.05:
		return {"ok": false, "reason": "Station machinery is already in good working order."}
	var cost: Dictionary = REPAIR_COSTS.get(kid, {"scrap": 1}) as Dictionary
	var rsite := BayEngineering.site_at_pos(rec["pos"] as Vector3)
	for k in cost:
		if not _can_debit_local(save, rsite, str(k), int(cost[k])):
			return {"ok": false, "reason": "Need %d %s locally to service & repair %s." % [int(cost[k]), str(k).capitalize(), str(KitCatalog.get_piece(kid).display_name)]}
	for k in cost:
		_debit_local(save, rsite, str(k), int(cost[k]))
	st["maintenance_wear"] = 0.0
	if str(st.get("halted_reason", "")) == "NEEDS REPAIR":
		st["halted_reason"] = ""
	return {"ok": true, "msg": "Serviced & lubricated %s — full throughput restored (wear 0%%)." % str(KitCatalog.get_piece(kid).display_name)}

## Switches station recipe cleanly, refunding any non-matching buffered inputs locally (zero loss!).
static func cycle_recipe(save, builder, pid: String, target_recipe := "") -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save/builder context."}
	BayEngineering.sync_frontier_sites(save)
	var rec: Dictionary = builder.find_piece(pid)
	if rec.is_empty():
		return {"ok": false, "reason": "Station not found."}
	var kid := str(rec["kit_id"])
	var list: Array = STATION_RECIPES.get(kid, []) as Array
	if list.size() <= 1 and target_recipe.is_empty():
		return {"ok": false, "reason": "%s runs one dedicated recipe." % str(KitCatalog.get_piece(kid).display_name)}
	var st := ensure_station(save, pid, kid)
	var cur := str(st["recipe_id"])
	var nxt := target_recipe
	if nxt.is_empty():
		var idx := (list.find(cur) + 1) % list.size()
		nxt = str(list[idx])
	elif not (nxt in list):
		return {"ok": false, "reason": "Recipe %s not supported by %s." % [nxt, kid]}
	if nxt == cur:
		return {"ok": true, "recipe_id": cur, "msg": "Recipe unchanged."}
	var rsite := BayEngineering.site_at_pos(rec["pos"] as Vector3)
	var ib: Dictionary = st["input_buf"]
	if not ib.is_empty() and not can_credit_items(save, rsite, ib):
		return {"ok": false, "reason": "Local storage/vessel lacks space to refund hopper inputs and switch recipe."}
	for k in ib.keys():
		var q := int(ib[k])
		if q > 0:
			_credit_local(save, rsite, str(k), q)
		ib.erase(k)
	st["recipe_id"] = nxt
	st["progress"] = 0.0
	return {"ok": true, "recipe_id": nxt, "msg": "Switched %s to: %s." % [str(KitCatalog.get_piece(kid).display_name), str((RECIPES[nxt] as Dictionary)["label"])]}

## Smart contextual [F] interaction for an on-foot player standing beside a processing station!
static func interact_piece(save, builder, pid: String) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No save context."}
	BayEngineering.sync_frontier_sites(save)
	var rec: Dictionary = builder.find_piece(pid)
	if rec.is_empty() or not is_station_kit(str(rec["kit_id"])):
		return {"ok": false, "reason": "No industrial station."}
	var kid := str(rec["kit_id"])
	var st := ensure_station(save, pid, kid)
	# 1. Repair if broken or heavily worn; if completely broken (>= 1.0), allow rack collection only and NEVER fall through to loading a broken station!
	var wear_now := float(st.get("maintenance_wear", 0.0))
	if wear_now >= WEAR_SLOW_THRESHOLD:
		var rep := repair_station(save, builder, pid)
		if bool(rep.get("ok", false)):
			return rep
		if wear_now >= 1.0:
			if not (st["output_rack"] as Array).is_empty():
				return collect_output(save, builder, pid)
			return rep
	# 2. Collect output rack if anything finished sitting on rack!
	if not (st["output_rack"] as Array).is_empty():
		var col := collect_output(save, builder, pid)
		if bool(col.get("ok", false)):
			return col
	# 3. Otherwise load 1 recipe batch from local storage into hopper!
	return load_batch(save, builder, pid)

func nearest_interactable_prompt(world_pos: Vector3, save, builder, reach := 5.6) -> Dictionary:
	if save == null or builder == null:
		return {}
	var best_p := {}
	var best_d := reach
	for p in builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		if not is_station_kit(str(p["kit_id"])):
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
	var kid := str(best_p["kit_id"])
	var st := ensure_station(save, pid, kid)
	var short_names := {
		"sawmill_station": "Sawmill",
		"foundry_furnace": "Foundry",
		"ropeworks_loft": "Ropeworks",
		"machine_workshop": "Workshop",
		"biofuel_still": "Biofuel Still",
	}
	var sname := str(short_names.get(kid, str(KitCatalog.get_piece(kid).display_name)))
	var rack: Array = st["output_rack"]
	var wear := float(st.get("maintenance_wear", 0.0))
	if wear >= WEAR_SLOW_THRESHOLD:
		return {"pid": pid, "verb": "Repair %s (%d%%)" % [sname, roundi(wear * 100.0)], "score": best_d}
	if not rack.is_empty():
		return {"pid": pid, "verb": "Collect %d · %s" % [rack.size(), sname], "score": best_d}
	# If station is under Hand-Crank Fallback (`manual_override`) OR halted ONLY by power shortage/jam, yield [F] to BayPower
	# whenever inputs are already loaded, local power is restored, or player lacks inputs to load (prevents permanent 0.45x lockout!).
	var rspec: Dictionary = RECIPES[str(st["recipe_id"])]
	var ins: Dictionary = rspec["inputs"]
	var ib: Dictionary = st["input_buf"]
	var ready_in := true
	for ik in ins:
		if int(ib.get(ik, 0)) < int(ins[ik]):
			ready_in = false
			break
	var is_manual_ov := bool((save.power_state.get("manual_override", {}) as Dictionary).get(pid, false)) if save.power_state is Dictionary else false
	if is_manual_ov:
		var rsite_p := BayEngineering.site_at_pos(best_p["pos"] as Vector3)
		var can_load_one := true
		for ik2 in ins:
			if not _can_debit_local(save, rsite_p, str(ik2), int(ins[ik2])):
				can_load_one = false
				break
		if ready_in or bool(_power_restored_hint.get(pid, false)) or not can_load_one:
			return {}
	var hr := str(st.get("halted_reason", ""))
	if hr in ["JAMMED", "NO POWER", "NO FUEL", "NO WATER", "CALM WIND", "FURLED (GUST)", "OVERLOAD", "NO STAFF"]:
		if ready_in:
			return {}
	return {"pid": pid, "verb": "Load %s" % sname, "score": best_d}

## LB-4: Computes exclusive free Pioneer Crew available to staff Lanternmouth industrial stations
## (never clones residents already flying a route, in Hangar maintenance, operating a Skycar, or riding a Skycar!).
static func available_lanternmouth_pioneers(save) -> Array[String]:
	var out: Array[String] = []
	if save == null or not (save.frontier_state is Dictionary):
		return out
	var pcrew: Array = (save.frontier_state as Dictionary).get("pioneer_crew", []) as Array
	if pcrew.is_empty():
		return out
	var valid_rids: Dictionary = {}
	for r_raw in save.residents:
		if r_raw is Dictionary:
			valid_rids[str((r_raw as Dictionary).get("id", ""))] = true
	var busy: Dictionary = {}
	if save.get("supply_routes") is Array:
		for rt_raw in save.supply_routes:
			if rt_raw is Dictionary and not (str((rt_raw as Dictionary).get("stage", "outbound")) in ["relieved", "paused"]):
				var pid_r := str((rt_raw as Dictionary).get("pilot_id", ""))
				if not pid_r.is_empty():
					busy[pid_r] = true
	if save.get("civic_state") is Dictionary and float((save.civic_state as Dictionary).get("evening_duty_left_s", 0.0)) > 0.0:
		var ev_pid := str((save.civic_state as Dictionary).get("evening_pilot_id", ""))
		if not ev_pid.is_empty():
			busy[ev_pid] = true
	if save.get("hull_states") is Dictionary:
		for cid_m in save.hull_states:
			var md: Variant = save.hull_states[cid_m]
			if md is Dictionary and bool((md as Dictionary).get("in_maintenance", false)):
				var mcid := str((md as Dictionary).get("maint_crew_id", ""))
				if not mcid.is_empty():
					busy[mcid] = true
	if save.skycar_lines is Array:
		for l_raw in save.skycar_lines:
			if l_raw is Dictionary:
				var ld: Dictionary = l_raw as Dictionary
				var op := str(ld.get("operator_id", ""))
				if not op.is_empty():
					busy[op] = true
				for c_raw in (ld.get("cabins", []) as Array):
					if c_raw is Dictionary:
						for pax_id in ((c_raw as Dictionary).get("passengers", []) as Array):
							busy[str(pax_id)] = true
	for raw_id in pcrew:
		var rid := str(raw_id)
		if valid_rids.has(rid) and not busy.has(rid) and not (rid in out):
			out.append(rid)
	return out

## Per-tick manufacturing solver + BayLogistics buffer intake + 6-slot 3D output rack & spinning Rotor_* sync!
func step(dt: float, save, builder, power_net, logistics = null) -> void:
	running_pids.clear()
	staffed_by.clear()
	if save == null or builder == null:
		return
	BayEngineering.sync_frontier_sites(save)
	prune_stale_ids(save, builder)
	var free_lm_pioneers: Array[String] = available_lanternmouth_pioneers(save)
	var lm_pioneer_idx := 0
	var active_stations: Dictionary = {}
	for p in builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var kid := str(p["kit_id"])
		if not is_station_kit(kid):
			continue
		var pid := str(p["id"])
		active_stations[pid] = p
		var st := ensure_station(save, pid, kid)
		var rspec: Dictionary = RECIPES[str(st["recipe_id"])]
		var ins: Dictionary = rspec["inputs"]
		var outs: Dictionary = rspec["outputs"]
		var ib: Dictionary = st["input_buf"]
		var rack: Array = st["output_rack"]

		# 1. Auto-pull matching recipe inputs delivered into this station's BayLogistics node buffer!
		if logistics != null:
			var seid := "piece:" + pid
			if logistics.node_buffers.has(seid):
				var nbuf: Array = logistics.node_buffers[seid]
				var cur_ib_n := 0
				for k_i in ib:
					cur_ib_n += int(ib[k_i])
				var i_idx := 0
				while i_idx < nbuf.size() and cur_ib_n < INPUT_BUF_CAP:
					var cand := str(nbuf[i_idx])
					if ins.has(cand):
						nbuf.remove_at(i_idx)
						ib[cand] = int(ib.get(cand, 0)) + 1
						cur_ib_n += 1
					else:
						i_idx += 1

		# 2. Check operating gates in strict diagnostic priority: Wear -> Output Rack Full -> Power -> Missing Input!
		var wear := float(st.get("maintenance_wear", 0.0))
		var out_cnt := recipe_output_count(str(st["recipe_id"]))
		var has_inputs := true
		var missing_k := ""
		for k in ins:
			if int(ib.get(k, 0)) < int(ins[k]):
				has_inputs = false
				missing_k = str(k)
				break

		var pw_q: Dictionary = power_net.query_machine_power(pid) if power_net != null else {"connected": false}
		_power_restored_hint[pid] = bool(pw_q.get("can_resume_power", false))
		var pw_ok := bool(pw_q.get("connected", false)) and (bool(pw_q.get("powered", false)) or bool(pw_q.get("overloaded", false)) or bool(pw_q.get("manual_override", false))) and not bool(pw_q.get("jammed", false))
		var in_lm := LanternmouthTerrain.is_in_bounds(p["pos"] as Vector3, 40.0)
		var lm_staff_ok := true
		if in_lm:
			if lm_pioneer_idx < free_lm_pioneers.size():
				staffed_by[pid] = free_lm_pioneers[lm_pioneer_idx]
				lm_pioneer_idx += 1
				lm_staff_ok = true
			elif bool(pw_q.get("manual_override", false)):
				lm_staff_ok = true
			else:
				lm_staff_ok = false
		var running := false
		var eff_spd := 0.0

		if wear >= 1.0:
			st["halted_reason"] = "NEEDS REPAIR"
		elif rack.size() + out_cnt > OUTPUT_RACK_CAP:
			st["halted_reason"] = "OUTPUT RACK FULL"
		elif not lm_staff_ok:
			st["halted_reason"] = "NO STAFF"
		elif not pw_ok:
			if bool(pw_q.get("jammed", false)):
				st["halted_reason"] = "JAMMED"
			elif bool(pw_q.get("connected", false)):
				var pst := str(pw_q.get("status", "NO POWER"))
				st["halted_reason"] = pst if not pst.is_empty() else "NO POWER"
			else:
				st["halted_reason"] = "NO POWER"
		elif not has_inputs:
			st["halted_reason"] = "MISSING %s" % missing_k.replace("_", " ").to_upper()
		else:
			running = true
			var pw_spd := float(pw_q.get("speed_mult", 1.0))
			var wear_m := WEAR_SLOW_MULT if wear >= WEAR_SLOW_THRESHOLD else 1.0
			eff_spd = maxf(0.30, pw_spd * wear_m)
			st["halted_reason"] = "WORN (65%)" if wear >= WEAR_SLOW_THRESHOLD else ""
			var cycle_s := maxf(1.0, float(rspec["cycle_s"]))
			var prog := float(st.get("progress", 0.0)) + (dt * eff_spd) / cycle_s
			if prog >= 1.0:
				# Atomically consume exact recipe inputs and place exact outputs onto physical 6-slot rack!
				for k in ins:
					var nv := int(ib[k]) - int(ins[k])
					if nv <= 0:
						ib.erase(k)
					else:
						ib[k] = nv
				for ok in outs:
					for _n in range(int(outs[ok])):
						rack.append(str(ok))
						total_items_produced += 1
				total_batches_completed += 1
				st["progress"] = 0.0
				st["maintenance_wear"] = clampf(wear + float(rspec["wear"]), 0.0, 1.0)
			else:
				st["progress"] = prog

		running_pids[pid] = running
		# 3. Animate physical Rotor_* sub-mesh ONLY while actively running & sync 6-slot 3D Output Rack visuals!
		var root_n: Node3D = p.get("node") as Node3D
		if root_n != null and is_instance_valid(root_n):
			_sync_station_visual(pid, p, st, running, pw_q)
			if running and dt > 0.0:
				var rcfg: Dictionary = ROTOR_BY_STATION.get(kid, {})
				var sv_r: Dictionary = _station_visuals.get(pid, {})
				var r_iid: int = root_n.get_instance_id()
				var rnode: Node3D = null
				if int(sv_r.get("rotor_iid", 0)) != r_iid:
					rnode = BayPower._find_child_by_name(root_n, str(rcfg.get("name", "")))
					if _station_visuals.has(pid):
						_station_visuals[pid]["rotor_iid"] = r_iid
						_station_visuals[pid]["rotor_node"] = rnode
				else:
					var raw_rn: Variant = sv_r.get("rotor_node", null)
					if raw_rn != null and is_instance_valid(raw_rn):
						rnode = raw_rn as Node3D
				if rnode != null:
					var da := float(rcfg.get("speed", 4.0)) * eff_spd * dt
					match str(rcfg.get("axis", "z")):
						"x": rnode.rotate_x(da)
						"y": rnode.rotate_y(da)
						_: rnode.rotate_z(da)

	# Cleanup stale station visuals
	for pid in _station_visuals.keys():
		if not active_stations.has(pid):
			var v: Dictionary = _station_visuals[pid]
			var r: Node3D = v.get("root") as Node3D
			if r != null and is_instance_valid(r):
				r.queue_free()
			_station_visuals.erase(pid)

static func _rack_prop(mat_id: String) -> String:
	match mat_id:
		"driftwood", "planks": return "planks"
		"ingot_metal", "shafts": return "ingots"
		"brass", "gears", "fittings": return "brass"
		_: return "crate"

func _apply_tint(mi: MeshInstance3D, col: Color, emissive := false) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	var mat := mi.material_override
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		sm.set_shader_parameter("albedo_color", col)
		if emissive:
			sm.set_shader_parameter("emission_color", col)
	elif mat is StandardMaterial3D:
		var std := mat as StandardMaterial3D
		std.albedo_color = col
		if emissive:
			std.emission = col

func _sync_station_visual(pid: String, rec: Dictionary, st: Dictionary, running: bool, power: Dictionary) -> void:
	var vis: Dictionary = _station_visuals.get(pid, {})
	if vis.is_empty() or vis.get("root") == null or not is_instance_valid(vis["root"]):
		vis = _build_station_visual(pid, rec)
	var rec_node: Node3D = rec.get("node") as Node3D
	var vis_root: Node3D = vis.get("root") as Node3D
	if vis_root != null and is_instance_valid(vis_root):
		vis_root.position = rec["pos"] as Vector3
		vis_root.rotation.y = -float(rec.get("yaw", 0.0))
		if rec_node != null and is_instance_valid(rec_node):
			vis_root.visible = rec_node.visible
	var rack: Array = st["output_rack"]
	var slots: Array = vis["crates"]
	for i in slots.size():
		var slot := slots[i] as Node3D
		slot.visible = i < rack.size()
		if not slot.visible:
			continue
		var prop_id := _rack_prop(str(rack[i]))
		if i >= 3:
			var below := _rack_prop(str(rack[i - 3]))
			var height := 0.321 if below == "crate" else (0.144 if below == "planks" else 0.196)
			slot.position.y = float(vis["rack_top_y"]) + height
		if slot.has_meta(&"cargo_prop") and slot.get_meta(&"cargo_prop") == prop_id:
			continue
		for child in slot.get_children():
			slot.remove_child(child)
			child.queue_free()
		var parcel := (RACK_PROPS[prop_id] as PackedScene).instantiate() as Node3D
		slot.add_child(parcel)
		slot.set_meta(&"cargo_prop", prop_id)
		if _npr != null:
			_npr.convert_subtree(slot)
	var halted := str(st.get("halted_reason", ""))
	var col := Color("#6df2c2") if (running and halted.is_empty()) else (Palette.AMBER_GLOW if (halted == "OUTPUT RACK FULL" or halted.begins_with("WORN")) else (Color("#8cd4ff") if halted.begins_with("MISSING") else Color("#ff725e")))
	_apply_tint(vis.get("lamp") as MeshInstance3D, col, true)
	var lbl := vis["label"] as WorldSign
	var kit := KitCatalog.get_piece(str(rec["kit_id"]))
	var status := "Running" if (running and halted.is_empty()) else (
		halted.capitalize() if not halted.is_empty() else "Idle")
	var pct := roundi(float(st.get("progress", 0.0)) * 100.0)
	var wear := roundi(float(st.get("maintenance_wear", 0.0)) * 100.0)
	var recipe: Dictionary = RECIPES[str(st["recipe_id"])]
	var drive := str(power.get("status", "")).capitalize()
	var detail := "%s · %d%% · Out %d/%d · Wear %d%%" % [recipe["label"], pct, rack.size(), OUTPUT_RACK_CAP, wear]
	if not drive.is_empty():
		detail += "\n%s · %d Tq · %.2fx" % [drive, roundi(float(power.get("torque", 0.0))), float(power.get("speed_mult", 0.0))]
	lbl.set_content("%s · %s" % [kit.display_name, status], detail + " [F]")
	lbl.set_sign_color(col)


func _build_station_visual(pid: String, rec: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "IndustryVis_" + pid
	root.position = rec["pos"] as Vector3
	root.rotation.y = -float(rec.get("yaw", 0.0))
	add_child(root)

	var crates: Array[Node3D] = []
	# Three stacks sit on the rack plinth. The upper parcels rest on actual cargo.
	var rack_top_y := 0.50 if str(rec["kit_id"]) == "foundry_furnace" else 0.32
	for i in OUTPUT_RACK_CAP:
		var slot := Node3D.new()
		slot.name = "RackSlot%d" % i
		var col_i := i % 3
		slot.position = Vector3(0.50 + float(col_i) * 0.44, rack_top_y, 0.82)
		slot.visible = false
		root.add_child(slot)
		crates.append(slot)

	# Status beacon lantern mounted on grounded brass stanchion clear of all 6 crate slots (x=1.82 vs rightmost crate edge 1.58!)
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.045
	pm.bottom_radius = 0.06
	pm.height = 1.15
	pm.radial_segments = 8
	post.mesh = pm
	post.position = Vector3(1.82, 0.58, 0.82)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Palette.BRASS
	pmat.metallic = 0.55
	pmat.roughness = 0.42
	post.material_override = pmat
	root.add_child(post)

	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.11
	lm.height = 0.22
	lm.radial_segments = 10
	lm.rings = 6
	lamp.mesh = lm
	lamp.position = Vector3(1.82, 1.24, 0.82)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color("#6df2c2")
	lmat.emission_enabled = true
	lmat.emission = Color("#6df2c2")
	lmat.emission_energy_multiplier = 1.6
	lamp.material_override = lmat
	root.add_child(lamp)

	var lbl := WorldSign.new()
	lbl.name = "MachineStatusBadge"
	lbl.visibility_range_end = 26.0
	lbl.fade_distance = 8.0
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 18
	lbl.pixel_size = 0.0056
	lbl.modulate = Color("#6df2c2")
	lbl.outline_modulate = Color("#181410")
	lbl.outline_size = 6
	lbl.position = Vector3(0.0, 4.15, 0.0)
	root.add_child(lbl)

	if _npr != null:
		_npr.convert_subtree(root)
	# Status lamp tint varies per station after NPR conversion.
	if lamp.material_override != null:
		lamp.material_override = lamp.material_override.duplicate()
	var entry := {"root": root, "crates": crates, "rack_top_y": rack_top_y, "lamp": lamp, "label": lbl}
	_station_visuals[pid] = entry
	return entry

## FM-2: Keeps 3D station output racks & status beacons in visibility lockstep with evicted Frontier chunks!
func sync_visual_visibility(builder) -> Dictionary:
	var vis_by_pid: Dictionary = {}
	if builder != null:
		for p in builder.placed:
			var nd: Node3D = p.get("node") as Node3D
			vis_by_pid[str(p["id"])] = (nd != null and is_instance_valid(nd) and nd.visible)
	var total_v := 0
	var vis_v := 0
	for pid in _station_visuals:
		var v: Dictionary = _station_visuals[pid] as Dictionary
		var vr: Node3D = v.get("root") as Node3D
		if vr != null and is_instance_valid(vr):
			var want_v := bool(vis_by_pid.get(str(pid), true))
			vr.visible = want_v
			total_v += 1
			if want_v:
				vis_v += 1
	return {"total_station_visuals": total_v, "visible_station_visuals": vis_v}

func hud_summary(save) -> Dictionary:
	if save == null or not (save.industry_stations is Dictionary) or (save.industry_stations as Dictionary).is_empty():
		return {"count": 0, "running": 0, "halted": 0, "warning": ""}
	var total := 0
	var running := 0
	var halted := 0
	var warn := ""
	for pid in save.industry_stations:
		total += 1
		var st: Dictionary = save.industry_stations[pid]
		var hr := str(st.get("halted_reason", ""))
		if hr.is_empty() or hr.begins_with("WORN"):
			running += 1
		else:
			halted += 1
			if warn.is_empty():
				warn = "INDUSTRY HALTED · %s" % hr
	return {"count": total, "running": running, "halted": halted, "warning": warn}
