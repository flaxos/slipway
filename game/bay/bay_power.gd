extends Node3D
## Mechanical Archipelago · Sprint MA-2 · Unified Mechanical Power Network.
## Connects hand cranks, waterwheels, weather-driven windmills, water+fuel steam boilers,
## finite-fuel diesel generators, inertial flywheels, shafts, belts, gearboxes, and powered
## machinery (cranes, winches, cliff lifts, rope drums, transfer stations, future factories/skycars).
## Simulates torque, speed class, rotation direction, transmission loss, shared-source overload/jam,
## diegetic 3D pressure/torque gauges, live rotor spinning, and safe hand-crank fallback preserving cargo.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const Palette = preload("res://game/palette.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const Biomes = preload("res://game/biomes.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")

const VALID_GEAR_RATIOS := ["direct", "torque", "speed"]
const GEAR_RATIO_SPECS := {
	"direct": {"label": "1:1 DIRECT", "torque_mult": 1.0, "speed_mult": 1.0},
	"torque": {"label": "2:1 TORQUE", "torque_mult": 1.65, "speed_mult": 0.68},
	"speed": {"label": "1:2 SPEED", "torque_mult": 0.65, "speed_mult": 1.42},
}

const SHAFT_LOSS := 0.05     ## -5% torque per drive_axle hop
const BEARING_LOSS := 0.02   ## -2% torque per pillow_bearing hop
const BELT_LOSS := 0.08      ## -8% torque per drive_belt_span hop
const GEAR_LOSS := 0.03      ## -3% mesh loss per brass_gear_wheel
const DIRECT_LOSS := 0.04    ## -4% proximity coupling loss beside legacy cranes/winches

const OVERLOAD_JAM_SECONDS := 3.5
const STEAM_BURN_SECONDS_PER_UNIT := 35.0
const DIESEL_BURN_SECONDS_PER_CHARGE := 30.0
const DIESEL_CHARGES_PER_DRUM := 4
const FLYWHEEL_DISCHARGE_TORQUE := 60.0
const FLYWHEEL_CHARGE_RATE := 0.065
const FLYWHEEL_DISCHARGE_RATE := 0.020
const BOILER_WATER_DRAW_RATE := 0.18
const BOILER_WATER_CONSUME_RATE := 0.014
const HAND_CRANK_FALLBACK_SPEED := 0.45

const SOURCE_SPECS := {
	"hand_crank_stand": {"torque": 25.0, "speed_class": "light", "speed": 0.78, "kind": "hand_crank"},
	"waterwheel_mill": {"torque": 72.0, "speed_class": "medium", "speed": 1.05, "kind": "waterwheel"},
	"sail_windmill": {"torque": 92.0, "speed_class": "medium", "speed": 1.15, "kind": "windmill"},
	"steam_boiler_engine": {"torque": 135.0, "speed_class": "heavy", "speed": 1.28, "kind": "steam"},
	"diesel_generator_engine": {"torque": 185.0, "speed_class": "heavy", "speed": 1.40, "kind": "diesel"},
}

const CONSUMER_LOADS := {
	"crane_davit": {"load": 30.0, "speed_class": "medium"},
	"brass_slip_winch": {"load": 35.0, "speed_class": "medium"},
	"cliff_cargo_lift": {"load": 40.0, "speed_class": "heavy"},
	"rope_drum_winch": {"load": 45.0, "speed_class": "heavy"},
	"modular_transfer_station": {"load": 25.0, "speed_class": "light"},
	"sawmill_station": {"load": 35.0, "speed_class": "medium"},
	"foundry_furnace": {"load": 50.0, "speed_class": "heavy"},
	"ropeworks_loft": {"load": 30.0, "speed_class": "light"},
	"machine_workshop": {"load": 55.0, "speed_class": "heavy"},
	"biofuel_still": {"load": 30.0, "speed_class": "medium"},
	"funicular_station": {"load": 28.0, "speed_class": "medium"},
	"heavy_gantry_crane": {"load": 30.0, "speed_class": "medium"},
	"skycar_drive_station": {"load": 42.0, "speed_class": "medium"},
}

const TRANSMISSION_IDS := ["drive_axle", "pillow_bearing", "brass_gear_wheel", "drive_belt_span"]
const BUFFER_IDS := ["flywheel_governor"]

## Known high-elevation waterfall / stream sites that supply fresh running water above sea level
## High-head waterfall & geothermal runoff sites derived from BayArchipelagoGrowth single source of truth!
static func _stream_water_sites() -> Array[Vector3]:
	return BayArchipelagoGrowth.high_head_stream_sites()

## Live solved state per placed piece ID:
## pid -> {role, net_id, status, available_torque, load, demand, efficiency, speed_mult, speed_class, rot_dir, rpm, connected, jammed, manual_override, reason, power_kind}
var node_status: Dictionary = {}
var networks: Array[Dictionary] = []
var _overload_timers: Dictionary = {}  ## net_signature -> float seconds overloaded
var _burn_accum: Dictionary = {}       ## pid -> float seconds elapsed toward next fuel unit
var _gauge_visuals: Dictionary = {}    ## pid -> {root, needle, jewel_mat, label}
var _rotor_cache: Dictionary = {}      ## pid -> {iid, crank, wheel, sails, fw, gov}
var _cached_graph_builder_iid := 0
var _cached_graph_topo_rev := -1
var _cached_graph_piece_cnt := -1
var _cached_adj: Dictionary = {}
var _cached_comps: Array = []
var _npr = null

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline

static func empty_power_state() -> Dictionary:
	return {
		"boiler_fuel": {},
		"boiler_coke": {},
		"boiler_water": {},
		"diesel_fuel": {},
		"flywheel_charge": {},
		"manual_override": {},
		"gear_ratios": {},
		"jammed_ids": [],
	}

static func ensure_save_state(save) -> Dictionary:
	if save == null:
		return empty_power_state()
	if not (save.power_state is Dictionary) or (save.power_state as Dictionary).is_empty():
		save.power_state = empty_power_state()
	var ps: Dictionary = save.power_state
	for dk in ["boiler_fuel", "boiler_coke", "boiler_water", "diesel_fuel", "flywheel_charge", "manual_override", "gear_ratios"]:
		if not (ps.get(dk) is Dictionary):
			ps[dk] = {}
	if not (ps.get("jammed_ids") is Array):
		ps["jammed_ids"] = []
	return ps

static func is_power_piece(kit_id: String) -> bool:
	return SOURCE_SPECS.has(kit_id) or CONSUMER_LOADS.has(kit_id) or (kit_id in TRANSMISSION_IDS) or (kit_id in BUFFER_IDS)

## Classifies topography water availability & torque multiplier at `pos`:
## - High-head Waterfall / Geothermal Streams (+25% torque = 90 Tq)
## - Coastal / Lagoon / Floating Barge Shoreline (1.0x torque = 72 Tq)
## - Dry Cliff / Dry Interior Sand (0.0x — refused!)
static func water_site_profile(pos: Vector3) -> Dictionary:
	for gpv in BayEngineering.frontier_geothermal_sites():
		if pos.distance_to(gpv) <= 18.0:
			return {
				"ok": true,
				"kind": "frontier_geothermal",
				"torque_mult": 1.25,
				"label": "FRONTIER GEOTHERMAL VENT (+25% Tq)",
			}
	for spv in _stream_water_sites():
		if pos.distance_to(spv) <= 18.0:
			var is_kiln: bool = spv.x > 500.0
			return {
				"ok": true,
				"kind": "geothermal_runoff" if is_kiln else "waterfall_stream",
				"torque_mult": 1.25,
				"label": "GEOTHERMAL STREAM (+25% Tq)" if is_kiln else "WATERFALL STREAM (+25% Tq)",
			}
	if LanternmouthTerrain.is_in_bounds(pos, 0.0):
		var lm_h := LanternmouthTerrain.raw_floor_at(pos)
		var lm_dw := LanternmouthTerrain.dist_to_waterline(pos, 10.0)
		if pos.y <= 3.15 and (lm_h <= 0.35 or lm_dw <= 6.0):
			return {"ok": true, "kind": "tidal_bay", "torque_mult": 1.0, "label": "LANTERNMOUTH TIDAL COVE (1.0x)"}
		return {"ok": false, "kind": "dry_sand" if pos.y <= 3.5 else "dry_cliff", "torque_mult": 0.0, "label": "DRY SANDSTONE — NO WATER"}
	if pos.y <= 3.15:
		var loc := pos - FirstLightBay.CENTER
		if loc.length() <= 220.0:
			var bh := FirstLightBay.beach_height_at(loc.x, loc.z)
			if bh <= 0.35 or loc.z <= 57.5:
				return {"ok": true, "kind": "tidal_bay", "torque_mult": 1.0, "label": "TIDAL SHORELINE (1.0x)"}
			return {"ok": false, "kind": "dry_sand", "torque_mult": 0.0, "label": "DRY BEACH — NO WATER"}
		return {"ok": true, "kind": "tidal_bay", "torque_mult": 1.0, "label": "TIDAL SHORELINE (1.0x)"}
	return {"ok": false, "kind": "dry_cliff", "torque_mult": 0.0, "label": "DRY CLIFF — NO WATER"}

## Returns true when `pos` has physical access to running water (bay shoreline/wharf water, lagoon, raft, or stream/waterfall).
static func has_water_access(pos: Vector3) -> bool:
	return bool(water_site_profile(pos)["ok"])

## Evaluates live windmill normalized output [0.0..1.15] & status from SkyClock wind at the 6.45 m sail hub, elevation, mist & squalls.
static func evaluate_windmill(pos: Vector3, sky_clock, clock: float) -> Dictionary:
	var hub_pos := pos + Vector3(0.0, 6.45, 0.0)
	var ck_w := ProcgenFrontier.chunk_coord(pos)
	var is_lm_ridge := LanternmouthTerrain.is_in_bounds(pos, 0.0) and pos.y >= 18.0 and (LanternmouthTerrain.zone_id_at(pos) in ["north_cliffs", "watchfire_head", "west_quarry"])
	var is_citadel_frontier := (ProcgenFrontier.is_frontier_chunk(ck_w.x, ck_w.y) and Biomes.dominant_id(pos) == Biomes.CITADEL and pos.y >= 18.0) or is_lm_ridge
	var ridge_bonus := 0.25 if is_citadel_frontier else smoothstep(6.0, 24.0, hub_pos.y) * 0.25
	var topo_tag := "GALEWATCH RIDGE (+25%)" if is_lm_ridge else ("FRONTIER GALE RIDGE (+25%)" if is_citadel_frontier else (("EXPOSED RIDGE (+%d%%)" % roundi(ridge_bonus * 100.0)) if ridge_bonus >= 0.12 else "SHELTERED COVE"))
	if sky_clock == null:
		return {"factor": 0.72 + ridge_bonus * 0.5 if is_citadel_frontier else 0.65 + ridge_bonus * 0.5, "status": "POWERED", "reason": "", "ridge_bonus": ridge_bonus, "topo_tag": topo_tag}
	var sq: float = float(sky_clock.squall_at(clock))
	if sq > 0.60:
		return {"factor": 0.0, "status": "FURLED (GUST)", "reason": "High squall gusts — sails safely furled", "ridge_bonus": ridge_bonus, "topo_tag": topo_tag}
	var wv: Vector3 = sky_clock.wind_at(Vector3(pos.x, maxf(18.0, hub_pos.y), pos.z), clock) + sky_clock.squall_wind_at(hub_pos, clock)
	var wind_mag := wv.length()
	var mist: float = float(sky_clock.mist_at(clock))
	var base_breeze := maxf(0.0, 0.28 - mist * 0.50) + ridge_bonus * (1.0 - mist * 0.85) + (0.08 * (1.0 - mist * 0.70) if is_citadel_frontier else 0.0)
	var eff := clampf(wind_mag * 0.65 + base_breeze, 0.0, 1.15)
	if eff < 0.14:
		return {"factor": 0.0, "status": "CALM WIND", "reason": "Dead calm mist — add Flywheel or Hand Crank", "ridge_bonus": ridge_bonus, "topo_tag": topo_tag}
	return {"factor": eff, "status": "POWERED", "reason": "", "ridge_bonus": ridge_bonus, "topo_tag": topo_tag}

## Computes exact unburned boiler fuel refund map (separates whole Coal Coke vs Driftwood so 1 coke NEVER transmutes into 2 driftwood!).
static func boiler_refund_map(save, pid: String) -> Dictionary:
	var out: Dictionary = {}
	if save == null or not (save.power_state is Dictionary):
		return out
	var ps := ensure_save_state(save)
	var bf: Dictionary = ps["boiler_fuel"]
	var bc: Dictionary = ps["boiler_coke"]
	var total_ch := int(bf.get(pid, 0))
	if total_ch <= 0:
		return out
	var coke_ch := clampi(int(bc.get(pid, 0)), 0, total_ch)
	var refund_coke := coke_ch / 2
	var refund_wood := maxi(0, total_ch - coke_ch)
	if refund_coke > 0:
		out["coal_coke"] = refund_coke
	if refund_wood > 0:
		out["driftwood"] = refund_wood
	return out

## Called when a piece is deconstructed so no dangling piece IDs remain in save.power_state (and unburned fuel is refunded locally!).
static func on_piece_removed(save, pid: String, kit_id := "", pos := Vector3.ZERO) -> void:
	if save == null or not (save.power_state is Dictionary) or (save.power_state as Dictionary).is_empty():
		return
	BayEngineering.sync_frontier_sites(save)
	var ps := ensure_save_state(save)
	var bf: Dictionary = ps["boiler_fuel"]
	var bc: Dictionary = ps["boiler_coke"]
	if bf.has(pid) or bc.has(pid):
		var ref_map := boiler_refund_map(save, pid)
		if not ref_map.is_empty():
			var rsite := BayEngineering.site_at_pos(pos) if pos != Vector3.ZERO else ""
			if not rsite.is_empty():
				BayEngineering.refund_to_rack(save, rsite, ref_map)
			else:
				for rk in ref_map:
					save.resources[rk] = mini(99999, int(save.resources.get(rk, 0)) + int(ref_map[rk]))
		bf.erase(pid)
		bc.erase(pid)
	var df: Dictionary = ps["diesel_fuel"]
	if df.has(pid):
		var left_drums := int(df[pid]) / DIESEL_CHARGES_PER_DRUM
		if left_drums > 0:
			save.fuel_drums = mini(999, int(save.fuel_drums) + left_drums)
		df.erase(pid)
	(ps["boiler_water"] as Dictionary).erase(pid)
	(ps["flywheel_charge"] as Dictionary).erase(pid)
	(ps["manual_override"] as Dictionary).erase(pid)
	(ps["gear_ratios"] as Dictionary).erase(pid)
	var jids: Array = ps["jammed_ids"]
	jids.erase(pid)
	if kit_id == "":
		pass

## Prunes any stale power_state IDs no longer in builder.placed (safety invariant).
static func prune_stale_ids(save, builder) -> void:
	if save == null or builder == null:
		return
	var ps := ensure_save_state(save)
	var valid: Dictionary = {}
	for p in builder.placed:
		if str(p.get("state", "complete")) == "complete":
			valid[str(p["id"])] = str(p["kit_id"])
	for dk in ["boiler_fuel", "boiler_coke", "boiler_water", "diesel_fuel", "flywheel_charge", "manual_override", "gear_ratios"]:
		var d: Dictionary = ps[dk]
		var drop: Array[String] = []
		for k in d:
			if not valid.has(str(k)):
				drop.append(str(k))
		for k in drop:
			d.erase(k)
	var jids: Array = ps["jammed_ids"]
	for i in range(jids.size() - 1, -1, -1):
		if not valid.has(str(jids[i])):
			jids.remove_at(i)

## Interactive [F] on-foot servicing for power sources, gearboxes, and jammed/starved consumers!
func interact_nearest(world_pos: Vector3, save, builder, reach := 5.8) -> Dictionary:
	if save == null or builder == null:
		return {}
	var best_p := {}
	var best_d := reach
	for p in builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var kid := str(p["kit_id"])
		if not is_power_piece(kid):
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
	return interact_piece(str(best_p["id"]), save, builder)

func interact_piece(pid: String, save, builder) -> Dictionary:
	if save == null or builder == null:
		return {"ok": false, "reason": "No power context."}
	var rec: Dictionary = builder.find_piece(pid)
	if rec.is_empty() or str(rec.get("state", "complete")) != "complete":
		return {"ok": false, "reason": "Machine not completed yet."}
	var kid := str(rec["kit_id"])
	var ps := ensure_save_state(save)
	var ppos: Vector3 = rec["pos"]
	BayEngineering.sync_frontier_sites(save)
	var rsite := BayEngineering.site_at_pos(ppos)

	# 1. Steam Boiler: top up water bucket if low & dry, or stoke solid fuel (Coal Coke preferred -> 2x burn, else Driftwood)
	if kid == "steam_boiler_engine":
		var bw: Dictionary = ps["boiler_water"]
		var bf: Dictionary = ps["boiler_fuel"]
		var bc: Dictionary = ps["boiler_coke"]
		var cur_w := float(bw.get(pid, 0.0))
		if cur_w < 0.85:
			bw[pid] = 1.0
			if int(bf.get(pid, 0)) <= 0:
				var fueled := _load_solid_fuel(save, rsite, bf, bc, pid, 2)
				if int(fueled["charges"]) > 0:
					return {"ok": true, "msg": "Filled Steam Boiler water (100%%) & stoked +%d %s (%d fuel)." % [int(fueled["items"]), str(fueled["label"]), int(bf[pid])]}
			return {"ok": true, "msg": "Filled Steam Boiler water tank to 100%% (fuel: %d)." % int(bf.get(pid, 0))}
		var added := _load_solid_fuel(save, rsite, bf, bc, pid, 2)
		if int(added["charges"]) > 0:
			return {"ok": true, "msg": "Stoked Steam Boiler with +%d %s (+%d charges · total %d, water %d%%)." % [int(added["items"]), str(added["label"]), int(added["charges"]), int(bf[pid]), roundi(cur_w * 100.0)]}
		return {"ok": false, "reason": "Need Coal Coke or Driftwood in %s to stoke Steam Boiler." % ("local Staging Rack" if not rsite.is_empty() else "First Light stores")}

	# 2. Diesel Generator: pour 1 sealed fuel_drum (+4 diesel charges) into day tank without clipping charges or teleporting drums remotely!
	if kid == "diesel_generator_engine":
		var df: Dictionary = ps["diesel_fuel"]
		var cur_df := int(df.get(pid, 0))
		if cur_df > 32 - DIESEL_CHARGES_PER_DRUM:
			return {"ok": false, "reason": "Diesel Generator tank is nearly full (%d/32) — wait until <= %d/32 to pour a full 4-charge drum." % [cur_df, 32 - DIESEL_CHARGES_PER_DRUM]}
		if not rsite.is_empty():
			# On remote engineering sites, draw strictly from physical fuel_drums carried aboard docked skiff/craft AT THIS SITE (NEVER teleport from a vessel 5 km away!)
			BayEngineering.sync_frontier_sites(save)
			var enforce_prox := BayEngineering.live_vehicles_active or BayEngineering.is_frontier_site_id(rsite)
			var used_veh := ""
			for v_k in ["craft", "skiff"]:
				if enforce_prox and BayEngineering.has_vehicle_coords(save, v_k) and not BayEngineering.is_vehicle_at_site(save, v_k, rsite):
					continue
				var v_items: Dictionary = save.vehicle_items(v_k)
				if int(v_items.get("fuel_drums", 0)) > 0:
					var ent: Dictionary = (save.vehicle_cargo[v_k] as Dictionary).duplicate(true)
					var items_d: Dictionary = (ent["items"] as Dictionary).duplicate()
					var rem_fd := int(items_d["fuel_drums"]) - 1
					if rem_fd <= 0:
						items_d.erase("fuel_drums")
					else:
						items_d["fuel_drums"] = rem_fd
					if items_d.is_empty():
						save.vehicle_cargo.erase(v_k)
					else:
						ent["items"] = items_d
						if ent.get("inbound_items") is Dictionary:
							var ii: Dictionary = (ent["inbound_items"] as Dictionary).duplicate()
							if ii.has("fuel_drums"):
								var ki := mini(int(ii["fuel_drums"]), rem_fd)
								if ki <= 0:
									ii.erase("fuel_drums")
								else:
									ii["fuel_drums"] = ki
							ent["inbound_items"] = ii
							if ii.is_empty():
								ent["inbound_hub"] = ""
						save.vehicle_cargo[v_k] = ent
					save.sync_regional_mirror()
					used_veh = v_k
					break
			if used_veh.is_empty():
				return {"ok": false, "reason": "Remote Diesel Generator needs a sealed Fuel Drum aboard a nearby Skiff or Aircraft."}
			df[pid] = cur_df + DIESEL_CHARGES_PER_DRUM
			return {"ok": true, "msg": "Poured 1 Fuel Drum from %s into remote Diesel Generator (%d/32 charges)." % [used_veh.capitalize(), int(df[pid])]}
		if int(save.fuel_drums) <= 0:
			return {"ok": false, "reason": "No sealed Fuel Drums in reserve — haul drums from Kiln or trade first."}
		save.fuel_drums = int(save.fuel_drums) - 1
		df[pid] = cur_df + DIESEL_CHARGES_PER_DRUM
		return {"ok": true, "msg": "Poured 1 Fuel Drum into Diesel Generator (%d/32 charges, %d drums left)." % [int(df[pid]), int(save.fuel_drums)]}

	# 3. Brass Gear Box: cycle mechanical ratio (1:1 DIRECT -> 2:1 TORQUE -> 1:2 SPEED)
	if kid == "brass_gear_wheel":
		var gr: Dictionary = ps["gear_ratios"]
		var cur_r := str(gr.get(pid, "direct"))
		var nxt_i := (VALID_GEAR_RATIOS.find(cur_r) + 1) % VALID_GEAR_RATIOS.size()
		var nxt_r: String = VALID_GEAR_RATIOS[nxt_i]
		gr[pid] = nxt_r
		var spec: Dictionary = GEAR_RATIO_SPECS[nxt_r]
		return {"ok": true, "msg": "Shifted Brass Gear Box to %s (torque %.2fx · speed %.2fx)." % [str(spec["label"]), float(spec["torque_mult"]), float(spec["speed_mult"])]}

	# 4. Hand Crank Stand: clear any jams in its network & toggle manual cranking boost
	if kid == "hand_crank_stand":
		var st: Dictionary = node_status.get(pid, {})
		var nid := int(st.get("net_id", -1))
		var cleared := clear_network_jam(save, nid)
		if cleared > 0:
			return {"ok": true, "msg": "Cleared jam on %d machine(s) via Hand Crank Stand!" % cleared}
		return {"ok": true, "msg": "Hand Crank Stand turning steadily (25 Tq · always available backup)."}

	# 5. Any Consumer: clear JAMMED state or toggle safe Hand-Crank Fallback override!
	if CONSUMER_LOADS.has(kid):
		var jids: Array = ps["jammed_ids"]
		var mov: Dictionary = ps["manual_override"]
		var st_c: Dictionary = node_status.get(pid, {})
		var nid_c := int(st_c.get("net_id", -1))
		if pid in jids:
			clear_network_jam(save, nid_c)
			mov[pid] = true
			return {"ok": true, "msg": "Cleared jam & engaged safe Hand-Crank Fallback (45%% speed, cargo preserved) — reduce load or add torque to resume full power."}
		var cur_ov := bool(mov.get(pid, false))
		if cur_ov:
			mov.erase(pid)
			return {"ok": true, "msg": "Disengaged Hand-Crank Fallback — machine returned to mechanical power network."}
		mov[pid] = true
		return {"ok": true, "msg": "Engaged safe Hand-Crank Fallback (45%% speed, cargo preserved)."}

	return {"ok": false, "reason": "Inspecting %s (%s)." % [str(KitCatalog.get_piece(kid).display_name), str(node_status.get(pid, {}).get("status", "IDLE"))]}

func _load_solid_fuel(save, rsite: String, bf: Dictionary, bc: Dictionary, pid: String, max_units: int) -> Dictionary:
	var cur := int(bf.get(pid, 0))
	var room := maxi(0, 64 - cur)
	if room <= 0:
		return {"charges": 0, "items": 0, "label": ""}
	# Prefer high-energy Coal Coke (1 coal_coke = 2 boiler fuel charges, 70s burn!) when available, else Driftwood (1 charge = 35s)
	var coke_want := mini(max_units, room / 2)
	if coke_want > 0:
		if not rsite.is_empty():
			var avail_c := int(BayEngineering.rack_items(save, rsite).get("coal_coke", 0))
			var take_c := mini(coke_want, avail_c)
			if take_c > 0 and BayEngineering.debit_rack(save, rsite, {"coal_coke": take_c}):
				bf[pid] = cur + take_c * 2
				bc[pid] = int(bc.get(pid, 0)) + take_c * 2
				return {"charges": take_c * 2, "items": take_c, "label": "Coal Coke"}
		else:
			var avail_ch := int(save.resources.get("coal_coke", 0))
			var take_ch := mini(coke_want, avail_ch)
			if take_ch > 0:
				save.resources["coal_coke"] = avail_ch - take_ch
				bf[pid] = cur + take_ch * 2
				bc[pid] = int(bc.get(pid, 0)) + take_ch * 2
				return {"charges": take_ch * 2, "items": take_ch, "label": "Coal Coke"}
	var want := mini(max_units, room)
	if want <= 0:
		return {"charges": 0, "items": 0, "label": ""}
	var added := 0
	if not rsite.is_empty():
		var avail := int(BayEngineering.rack_items(save, rsite).get("driftwood", 0))
		added = mini(want, avail)
		if added > 0 and BayEngineering.debit_rack(save, rsite, {"driftwood": added}):
			bf[pid] = cur + added
			return {"charges": added, "items": added, "label": "Driftwood"}
		return {"charges": 0, "items": 0, "label": ""}
	var avail_h := int(save.resources.get("driftwood", 0))
	added = mini(want, avail_h)
	if added > 0:
		save.resources["driftwood"] = avail_h - added
		bf[pid] = cur + added
		return {"charges": added, "items": added, "label": "Driftwood"}
	return {"charges": 0, "items": 0, "label": ""}

func clear_network_jam(save, net_id: int) -> int:
	if save == null or net_id < 0:
		return 0
	var ps := ensure_save_state(save)
	var jids: Array = ps["jammed_ids"]
	var count := 0
	for pid in node_status:
		var st: Dictionary = node_status[pid]
		if int(st.get("net_id", -1)) == net_id and pid in jids:
			jids.erase(pid)
			count += 1
	# Reset overload timer cleanly so clearing via Hand Crank Stand provides a fresh 3.5s grace window (never instant same-frame re-jam!)
	for net in networks:
		if int((net as Dictionary).get("net_id", -1)) == net_id:
			var sig := str((net as Dictionary).get("net_sig", ""))
			if not sig.is_empty():
				_overload_timers.erase(sig)
	return count

func nearest_interactable_prompt(world_pos: Vector3, save, builder, reach := 5.8) -> Dictionary:
	if save == null or builder == null:
		return {}
	var ps := ensure_save_state(save)
	var best_prompt := {}
	var best_score := 99999.0
	for p in builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var kid := str(p["kit_id"])
		var ppos: Vector3 = p["pos"]
		if absf(ppos.y - world_pos.y) > 3.6:
			continue
		var d := Vector2(ppos.x - world_pos.x, ppos.z - world_pos.z).length()
		if d >= reach:
			continue
		var pid := str(p["id"])
		var st: Dictionary = node_status.get(pid, {})
		var verb := ""
		var prio_bonus := 0.0
		if kid == "steam_boiler_engine":
			var bw: float = float((ps["boiler_water"] as Dictionary).get(pid, 0.0))
			var bf: int = int((ps["boiler_fuel"] as Dictionary).get(pid, 0))
			verb = ("Fill Steam Boiler Water (%d%%) & Stoke" % roundi(bw * 100.0)) if bw < 0.85 else ("Stoke Steam Boiler (Coal Coke/Wood · fuel %d)" % bf)
		elif kid == "diesel_generator_engine":
			var df: int = int((ps["diesel_fuel"] as Dictionary).get(pid, 0))
			verb = "Refuel Diesel Generator (+1 Drum · %d/32)" % df
		elif kid == "brass_gear_wheel":
			var gr := str((ps["gear_ratios"] as Dictionary).get(pid, "direct"))
			verb = "Shift Gear Box Ratio (%s)" % str(GEAR_RATIO_SPECS.get(gr, GEAR_RATIO_SPECS["direct"])["label"])
		elif kid == "hand_crank_stand":
			verb = "Clear Network Jam via Hand Crank" if bool(st.get("jammed", false)) else "Turn Hand Crank Stand (25 Tq)"
		elif CONSUMER_LOADS.has(kid):
			var st_s := str(st.get("status", ""))
			if st_s == "JAMMED":
				verb = "Clear Jam & Hand-Crank Fallback"
				prio_bonus = 2.0
			elif bool(st.get("connected", false)) and st_s in ["NO FUEL", "NO WATER", "CALM WIND", "FURLED (GUST)", "OVERLOAD", "HAND CRANK"]:
				verb = "Disengage Hand-Crank Fallback" if st_s == "HAND CRANK" else ("Toggle Hand-Crank Fallback (%s)" % st_s)
				if kid in ["sawmill_station", "foundry_furnace", "ropeworks_loft", "machine_workshop", "biofuel_still", "funicular_station", "skycar_drive_station"]:
					prio_bonus = -0.35
		if not verb.is_empty():
			var sc := d - prio_bonus
			if sc < best_score:
				best_score = sc
				best_prompt = {"pid": pid, "verb": verb, "score": sc}
	return best_prompt

## Queries live mechanical power delivery strictly for a powered CONSUMER machine (`crane_davit`, `brass_slip_winch`, `cliff_cargo_lift`, `rope_drum_winch`, `modular_transfer_station`).
## Never treats sources/transmission/flywheels as zero-load cableway consumers!
func query_machine_power(piece_id: String) -> Dictionary:
	if piece_id.is_empty() or not node_status.has(piece_id):
		return {"connected": false, "powered": false, "overloaded": false, "jammed": false, "manual_override": false, "speed_mult": 1.0, "status": "", "torque": 0.0}
	var st: Dictionary = node_status[piece_id]
	if str(st.get("role", "")) != "consumer":
		return {"connected": false, "powered": false, "overloaded": false, "jammed": false, "manual_override": false, "speed_mult": 1.0, "status": "", "torque": 0.0}
	var st_s := str(st.get("status", ""))
	return {
		"connected": bool(st.get("connected", false)),
		"powered": st_s == "POWERED",
		"overloaded": st_s == "OVERLOAD",
		"jammed": st_s == "JAMMED",
		"manual_override": bool(st.get("manual_override", false)),
		"can_resume_power": bool(st.get("can_resume_power", false)),
		"speed_mult": float(st.get("speed_mult", 1.0)),
		"status": st_s,
		"torque": float(st.get("available_torque", 0.0)),
	}

## Main per-tick power network solver, fuel/water/flywheel simulation, diegetic 3D gauge sync, and rotor animation!
func step(dt: float, clock: float, sky_clock, save, builder) -> void:
	if save == null or builder == null:
		return
	BayEngineering.sync_frontier_sites(save)
	var ps := ensure_save_state(save)
	prune_stale_ids(save, builder)

	# 1. Collect all complete power-relevant pieces
	var pieces: Dictionary = {}  ## pid -> rec
	for p in builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var kid := str(p["kit_id"])
		if is_power_piece(kid):
			pieces[str(p["id"])] = p

	if pieces.is_empty():
		node_status.clear()
		networks.clear()
		_cleanup_stale_gauges({})
		return

	# 2. Build (or reuse cached) undirected mechanical adjacency graph & connected components
	var b_iid: int = builder.get_instance_id()
	var b_rev: int = int(builder.topology_revision) if builder.get("topology_revision") != null else -1
	var p_cnt: int = pieces.size()
	var adj: Dictionary
	var comps_list: Array
	if b_rev >= 0 and b_iid == _cached_graph_builder_iid and b_rev == _cached_graph_topo_rev and p_cnt == _cached_graph_piece_cnt:
		var all_match := true
		for c_chk in _cached_comps:
			for cpid in (c_chk as Array):
				if not pieces.has(str(cpid)):
					all_match = false
					break
			if not all_match:
				break
		if all_match:
			adj = _cached_adj
			comps_list = _cached_comps
		else:
			_cached_graph_topo_rev = -1
	if _cached_graph_topo_rev != b_rev or _cached_graph_builder_iid != b_iid or _cached_graph_piece_cnt != p_cnt:
		adj = {}
		for pid in pieces:
			adj[pid] = []
		var pids: Array = pieces.keys()
		for i in pids.size():
			var id_a := str(pids[i])
			var rec_a: Dictionary = pieces[id_a]
			var kid_a := str(rec_a["kit_id"])
			var pa: Vector3 = rec_a["pos"]
			for j in range(i + 1, pids.size()):
				var id_b := str(pids[j])
				var rec_b: Dictionary = pieces[id_b]
				var kid_b := str(rec_b["kit_id"])
				var pb: Vector3 = rec_b["pos"]
				var dist := pa.distance_to(pb)
				if dist > 6.5:
					continue
				var edge_type := ""
				var ct: String = builder.connection_type_between(rec_a, rec_b, 0.72)
				if ct in ["shaft", "belt"]:
					edge_type = ct
				else:
					var dxz := Vector2(pa.x - pb.x, pa.z - pb.z).length()
					var dy := absf(pa.y - pb.y)
					if dxz <= 3.75 and dy <= 2.35:
						var a_is_c := CONSUMER_LOADS.has(kid_a)
						var b_is_c := CONSUMER_LOADS.has(kid_b)
						var a_is_p := SOURCE_SPECS.has(kid_a) or (kid_a in BUFFER_IDS) or (kid_a in TRANSMISSION_IDS)
						var b_is_p := SOURCE_SPECS.has(kid_b) or (kid_b in BUFFER_IDS) or (kid_b in TRANSMISSION_IDS)
						if (a_is_c and b_is_p) or (b_is_c and a_is_p) or (SOURCE_SPECS.has(kid_a) and (kid_b in BUFFER_IDS)) or (SOURCE_SPECS.has(kid_b) and (kid_a in BUFFER_IDS)):
							edge_type = "direct"
				if not edge_type.is_empty():
					(adj[id_a] as Array).append({"to": id_b, "type": edge_type})
					(adj[id_b] as Array).append({"to": id_a, "type": edge_type})
		var visited: Dictionary = {}
		comps_list = []
		for start_pid in pids:
			var spid := str(start_pid)
			if visited.has(spid):
				continue
			var comp_build: Array[String] = []
			var q: Array[String] = [spid]
			visited[spid] = true
			while not q.is_empty():
				var cur := str(q.pop_front())
				comp_build.append(cur)
				for e in (adj[cur] as Array):
					var nxt := str((e as Dictionary)["to"])
					if not visited.has(nxt):
						visited[nxt] = true
						q.append(nxt)
			comp_build.sort()
			comps_list.append(comp_build)
		_cached_adj = adj
		_cached_comps = comps_list
		_cached_graph_builder_iid = b_iid
		_cached_graph_topo_rev = b_rev
		_cached_graph_piece_cnt = p_cnt

	# 3. Evaluate partitioned networks
	var new_status: Dictionary = {}
	var new_nets: Array[Dictionary] = []
	var active_net_sigs: Dictionary = {}
	var rain_lvl: float = float(sky_clock.rain_at(clock)) if sky_clock != null else 0.0
	var bw_map: Dictionary = ps["boiler_water"]
	var bf_map: Dictionary = ps["boiler_fuel"]
	var df_map: Dictionary = ps["diesel_fuel"]
	var fw_map: Dictionary = ps["flywheel_charge"]
	var ov_map: Dictionary = ps["manual_override"]
	var gr_map: Dictionary = ps["gear_ratios"]
	var jids: Array = ps["jammed_ids"]

	for comp_v in comps_list:
		var comp: Array[String] = comp_v
		var net_id := new_nets.size()
		var net_sig := ",".join(comp)
		active_net_sigs[net_sig] = true

		# Identify sources, flywheels, consumers in this network
		var src_ids: Array[String] = []
		var fw_ids: Array[String] = []
		var cons_ids: Array[String] = []
		for cid in comp:
			var ckid := str((pieces[cid] as Dictionary)["kit_id"])
			if SOURCE_SPECS.has(ckid):
				src_ids.append(cid)
			elif ckid in BUFFER_IDS:
				fw_ids.append(cid)
			elif CONSUMER_LOADS.has(ckid):
				cons_ids.append(cid)

		var has_source_or_fw := (not src_ids.is_empty()) or (not fw_ids.is_empty())

		# 3a. Evaluate every power source in this network
		var src_evals: Dictionary = {}
		var raw_supply := 0.0
		var best_speed := 0.78
		var best_class := "light"
		var active_src_ids: Array[String] = []
		var primary_failure := ""
		var any_active_consumer := false
		var any_saved_jam_pre := false
		for cid in cons_ids:
			if cid in jids:
				any_saved_jam_pre = true
			if not bool(ov_map.get(cid, false)) and not (cid in jids):
				any_active_consumer = true
		var any_charging_fw := false
		if not any_saved_jam_pre:
			for fid in fw_ids:
				if float(fw_map.get(fid, 0.0)) < 0.995:
					any_charging_fw = true
					break
		var should_burn_fuel := (not any_saved_jam_pre) and (any_active_consumer or any_charging_fw)

		for sid in src_ids:
			var srec: Dictionary = pieces[sid]
			var skid := str(srec["kit_id"])
			var spos: Vector3 = srec["pos"]
			var spec: Dictionary = SOURCE_SPECS[skid]
			var out_tq := 0.0
			var st_lbl := "POWERED"
			var st_rsn := ""
			var spd := float(spec["speed"])
			var scls := str(spec["speed_class"])
			match str(spec["kind"]):
				"hand_crank":
					out_tq = float(spec["torque"])
					st_lbl = "POWERED"
				"waterwheel":
					var wp := water_site_profile(spos)
					if bool(wp["ok"]):
						out_tq = float(spec["torque"]) * float(wp["torque_mult"])
						st_lbl = "POWERED"
						st_rsn = str(wp["label"])
					else:
						out_tq = 0.0
						st_lbl = "NO WATER"
						st_rsn = "No running water — build on shoreline or beside Wren's Waterfall / Kiln Geothermal Flume"
				"windmill":
					var wm := evaluate_windmill(spos, sky_clock, clock)
					var wf := float(wm["factor"])
					st_lbl = str(wm["status"])
					st_rsn = str(wm["reason"])
					out_tq = float(spec["torque"]) * wf
					spd = float(spec["speed"]) * clampf(0.75 + wf * 0.45, 0.70, 1.30)
				"steam":
					var cur_w := float(bw_map.get(sid, 0.0))
					var cur_f := int(bf_map.get(sid, 0))
					# Auto-draw water if placed beside water or during coastal rain
					if has_water_access(spos) or rain_lvl > 0.25:
						cur_w = minf(1.0, cur_w + BOILER_WATER_DRAW_RATE * dt)
					if cur_w <= 0.02:
						out_tq = 0.0
						st_lbl = "NO WATER"
						st_rsn = "Press [F] to fill water or build near shoreline"
					elif cur_f <= 0:
						out_tq = 0.0
						st_lbl = "NO FUEL"
						st_rsn = "Press [F] to stoke Coal Coke or Driftwood"
					else:
						out_tq = float(spec["torque"])
						st_lbl = "POWERED"
						if dt > 0.0 and should_burn_fuel:
							if not has_water_access(spos) and rain_lvl <= 0.25:
								cur_w = maxf(0.0, cur_w - BOILER_WATER_CONSUME_RATE * dt)
							var acc := float(_burn_accum.get(sid, 0.0)) + dt
							if acc >= STEAM_BURN_SECONDS_PER_UNIT:
								var units_used := int(floor(acc / STEAM_BURN_SECONDS_PER_UNIT))
								acc -= float(units_used) * STEAM_BURN_SECONDS_PER_UNIT
								cur_f = maxi(0, cur_f - units_used)
								bf_map[sid] = cur_f
								var bc_map: Dictionary = ps["boiler_coke"]
								if bc_map.has(sid):
									var rem_bc := clampi(int(bc_map[sid]) - units_used, 0, cur_f)
									if rem_bc <= 0:
										bc_map.erase(sid)
									else:
										bc_map[sid] = rem_bc
							_burn_accum[sid] = acc
					bw_map[sid] = clampf(cur_w, 0.0, 1.0)
				"diesel":
					var cur_d := int(df_map.get(sid, 0))
					if cur_d <= 0:
						out_tq = 0.0
						st_lbl = "NO FUEL"
						st_rsn = "Press [F] to load a sealed Fuel Drum"
					else:
						out_tq = float(spec["torque"])
						st_lbl = "POWERED"
						if dt > 0.0 and should_burn_fuel:
							var acc_d := float(_burn_accum.get(sid, 0.0)) + dt
							if acc_d >= DIESEL_BURN_SECONDS_PER_CHARGE:
								var used_d := int(floor(acc_d / DIESEL_BURN_SECONDS_PER_CHARGE))
								acc_d -= float(used_d) * DIESEL_BURN_SECONDS_PER_CHARGE
								cur_d = maxi(0, cur_d - used_d)
								df_map[sid] = cur_d
							_burn_accum[sid] = acc_d
			src_evals[sid] = {"torque": out_tq, "status": st_lbl, "reason": st_rsn, "speed": spd, "speed_class": scls, "kind": str(spec["kind"])}
			if out_tq > 0.1:
				raw_supply += out_tq
				active_src_ids.append(sid)
				if spd > best_speed:
					best_speed = spd
				if scls == "heavy" or (scls == "medium" and best_class == "light"):
					best_class = scls
			elif primary_failure.is_empty() and st_lbl != "POWERED":
				primary_failure = st_lbl

		# 3b. BFS from active sources (or flywheels / all sources for topology) to compute transmission efficiency, gear ratio & rotation direction!
		var seed_list: Array[String] = active_src_ids.duplicate()
		if seed_list.is_empty():
			for fid in fw_ids:
				if float(fw_map.get(fid, 0.0)) > 0.01:
					seed_list.append(fid)
		if seed_list.is_empty():
			seed_list = src_ids.duplicate()
		if seed_list.is_empty() and not comp.is_empty():
			seed_list.append(comp[0])

		var path_eff: Dictionary = {}
		var path_tq_mult: Dictionary = {}
		var path_spd_mult: Dictionary = {}
		var path_dir: Dictionary = {}
		var bfs_q: Array[String] = []
		for seed_id in seed_list:
			path_eff[seed_id] = 1.0
			path_tq_mult[seed_id] = 1.0
			path_spd_mult[seed_id] = 1.0
			path_dir[seed_id] = 1
			bfs_q.append(seed_id)

		while not bfs_q.is_empty():
			var u := str(bfs_q.pop_front())
			var u_eff := float(path_eff[u])
			var u_tm := float(path_tq_mult[u])
			var u_sm := float(path_spd_mult[u])
			var u_dir := int(path_dir[u])
			for e in (adj[u] as Array):
				var v := str((e as Dictionary)["to"])
				if path_eff.has(v):
					continue
				var et := str((e as Dictionary)["type"])
				var vkid := str((pieces[v] as Dictionary)["kit_id"])
				# Charge each transmission piece's loss ONCE on entry to that piece (zero double-counting across sockets!)
				var step_loss := 0.0
				if vkid == "drive_belt_span":
					step_loss = BELT_LOSS
				elif vkid == "drive_axle":
					step_loss = SHAFT_LOSS
				elif vkid == "pillow_bearing":
					step_loss = BEARING_LOSS
				elif vkid == "brass_gear_wheel":
					step_loss = GEAR_LOSS
				elif et == "direct":
					step_loss = DIRECT_LOSS
				var v_eff := u_eff * (1.0 - step_loss)
				var v_tm := u_tm
				var v_sm := u_sm
				var v_dir := u_dir
				if vkid == "brass_gear_wheel":
					v_dir = -u_dir
					var gr_key := str(gr_map.get(v, "direct"))
					var gr_spec: Dictionary = GEAR_RATIO_SPECS.get(gr_key, GEAR_RATIO_SPECS["direct"])
					v_tm *= float(gr_spec["torque_mult"])
					v_sm *= float(gr_spec["speed_mult"])
				path_eff[v] = maxf(0.20, v_eff)
				path_tq_mult[v] = clampf(v_tm, 0.35, 3.0)
				path_spd_mult[v] = clampf(v_sm, 0.45, 2.2)
				path_dir[v] = v_dir
				bfs_q.append(v)

		# 3c. Compute total effective demand of connected non-overridden consumers
		var total_base_load := 0.0
		var total_eff_demand := 0.0
		for cid in cons_ids:
			var ckid := str((pieces[cid] as Dictionary)["kit_id"])
			var bl := float((CONSUMER_LOADS[ckid] as Dictionary)["load"]) + BayFreight.extra_torque_load_for_piece(cid, save, builder)
			if bool(ov_map.get(cid, false)):
				continue
			total_base_load += bl
			var ceff := float(path_eff.get(cid, 1.0))
			var ctm := float(path_tq_mult.get(cid, 1.0))
			total_eff_demand += bl / maxf(0.20, ceff * ctm)

		# 3d. Flywheel Governor charge / smooth buffer discharge (stationary while jammed; multi-flywheel gap shared cleanly!)
		var fw_supply := 0.0
		var fw_buffering := false
		var rem_gap := maxf(0.0, total_eff_demand - raw_supply)
		for fid in fw_ids:
			var cur_ch := float(fw_map.get(fid, 0.0))
			if not any_saved_jam_pre:
				if raw_supply > total_eff_demand + 1.0 and raw_supply > 0.1:
					cur_ch = minf(1.0, cur_ch + FLYWHEEL_CHARGE_RATE * dt)
				elif rem_gap > 0.5 and cur_ch > 0.005:
					var give := minf(FLYWHEEL_DISCHARGE_TORQUE, maxf(8.0, rem_gap))
					fw_supply += give
					rem_gap = maxf(0.0, rem_gap - give)
					fw_buffering = true
					cur_ch = maxf(0.0, cur_ch - FLYWHEEL_DISCHARGE_RATE * dt)
			fw_map[fid] = clampf(cur_ch, 0.0, 1.0)

		var total_supply := raw_supply + fw_supply

		# 3e. Overload & Jam timer evaluation
		var net_state := "IDLE"
		var net_jammed := false
		var any_saved_jam := false
		for cid in cons_ids:
			if cid in jids:
				any_saved_jam = true
				break

		if not has_source_or_fw:
			net_state = "UNCONNECTED"
			_overload_timers.erase(net_sig)
		elif total_supply <= 0.1:
			net_state = primary_failure if not primary_failure.is_empty() else "NO POWER"
			_overload_timers.erase(net_sig)
		elif total_eff_demand > total_supply + 0.5:
			var ot := float(_overload_timers.get(net_sig, 0.0)) + dt
			_overload_timers[net_sig] = ot
			if ot >= OVERLOAD_JAM_SECONDS or any_saved_jam:
				net_state = "JAMMED"
				net_jammed = true
				for cid in cons_ids:
					if not bool(ov_map.get(cid, false)) and not (cid in jids):
						jids.append(cid)
			else:
				net_state = "OVERLOAD"
		else:
			_overload_timers[net_sig] = maxf(0.0, float(_overload_timers.get(net_sig, 0.0)) - dt * 2.0)
			if any_saved_jam:
				net_state = "JAMMED"
				net_jammed = true
			else:
				net_state = "POWERED"

		# 3f. Populate per-piece live status & RPM
		for pid in comp:
			var rec: Dictionary = pieces[pid]
			var kid := str(rec["kit_id"])
			var eff := float(path_eff.get(pid, 1.0))
			var tm := float(path_tq_mult.get(pid, 1.0))
			var sm := float(path_spd_mult.get(pid, 1.0))
			var rdir := int(path_dir.get(pid, 1))
			var is_ov := bool(ov_map.get(pid, false))
			var is_jam := (pid in jids)

			if SOURCE_SPECS.has(kid):
				var se: Dictionary = src_evals[pid]
				var st_s := str(se["status"])
				if st_s == "POWERED" and net_state in ["OVERLOAD", "JAMMED"]:
					st_s = net_state
				var rpm_s := 0.0
				if float(se["torque"]) > 0.1 and not net_jammed:
					rpm_s = (1.6 if net_state == "OVERLOAD" else 3.2) * float(se["speed"])
				new_status[pid] = {
					"role": "source", "kit_id": kid, "net_id": net_id,
					"status": st_s, "reason": str(se["reason"]),
					"available_torque": float(se["torque"]), "network_supply": total_supply,
					"load": total_eff_demand, "efficiency": 1.0,
					"speed_mult": float(se["speed"]), "speed_class": str(se["speed_class"]),
					"rot_dir": 1, "rpm": rpm_s, "connected": has_source_or_fw,
					"jammed": net_jammed, "manual_override": false, "power_kind": str(se["kind"]),
				}
			elif kid in BUFFER_IDS:
				var fch := float(fw_map.get(pid, 0.0))
				var f_st := "BUFFERING" if fw_buffering and fch > 0.005 else ("CHARGED" if fch >= 0.98 else ("POWERED" if raw_supply > 0.1 else ("READY" if fch > 0.05 else "DEPLETED")))
				if net_jammed:
					f_st = "JAMMED"
				var f_rpm := (1.8 + fch * 2.8) if (not net_jammed and (raw_supply > 0.1 or (fw_buffering and fch > 0.005))) else 0.0
				new_status[pid] = {
					"role": "flywheel", "kit_id": kid, "net_id": net_id,
					"status": f_st, "charge": fch,
					"available_torque": FLYWHEEL_DISCHARGE_TORQUE if fch > 0.005 else 0.0,
					"network_supply": total_supply, "load": total_eff_demand,
					"efficiency": eff, "speed_mult": best_speed, "speed_class": best_class,
					"rot_dir": rdir, "rpm": f_rpm, "connected": has_source_or_fw,
					"jammed": net_jammed, "manual_override": false,
				}
			elif kid in TRANSMISSION_IDS:
				var t_st := net_state if has_source_or_fw else "IDLE"
				var t_rpm := 0.0
				if net_state == "POWERED":
					t_rpm = 3.0 * best_speed * sm
				elif net_state == "OVERLOAD":
					t_rpm = 1.2 * best_speed * sm
				new_status[pid] = {
					"role": "transmission", "kit_id": kid, "net_id": net_id,
					"status": t_st, "available_torque": total_supply * eff * tm,
					"network_supply": total_supply, "load": total_eff_demand,
					"efficiency": eff, "torque_mult": tm, "speed_mult": best_speed * sm,
					"speed_class": best_class, "rot_dir": rdir, "rpm": t_rpm,
					"connected": has_source_or_fw, "jammed": net_jammed, "manual_override": false,
					"gear_ratio": str(gr_map.get(pid, "direct")) if kid == "brass_gear_wheel" else "",
				}
			elif CONSUMER_LOADS.has(kid):
				var cload := float((CONSUMER_LOADS[kid] as Dictionary)["load"]) + BayFreight.extra_torque_load_for_piece(pid, save, builder)
				var c_st := "UNCONNECTED"
				var c_spd := 1.0
				if not has_source_or_fw:
					c_st = "HAND CRANK" if is_ov else "UNCONNECTED"
					c_spd = HAND_CRANK_FALLBACK_SPEED if is_ov else 1.0
				elif is_ov:
					c_st = "HAND CRANK"
					c_spd = HAND_CRANK_FALLBACK_SPEED
				elif is_jam:
					c_st = "JAMMED"
					c_spd = 0.0
				elif net_state == "POWERED":
					c_st = "POWERED"
					c_spd = clampf(best_speed * sm, 0.60, 1.75)
				elif net_state == "OVERLOAD":
					c_st = "OVERLOAD"
					c_spd = 0.42
				else:
					c_st = net_state
					c_spd = 0.0
				var can_resume_pw := has_source_or_fw and not net_jammed and not is_jam and (total_supply >= total_eff_demand + cload / maxf(0.25, eff * tm) + 0.01)
				new_status[pid] = {
					"role": "consumer", "kit_id": kid, "net_id": net_id,
					"status": c_st, "available_torque": total_supply * eff * tm,
					"network_supply": total_supply, "load": cload,
					"efficiency": eff, "speed_mult": c_spd,
					"speed_class": best_class if c_st == "POWERED" else "light",
					"rot_dir": rdir, "rpm": c_spd * 2.6 if c_st in ["POWERED", "OVERLOAD", "HAND CRANK"] else 0.0,
					"connected": has_source_or_fw, "jammed": is_jam, "manual_override": is_ov,
					"can_resume_power": can_resume_pw,
				}

		new_nets.append({
			"net_id": net_id,
			"net_sig": net_sig,
			"pieces": comp,
			"sources": src_ids,
			"flywheels": fw_ids,
			"consumers": cons_ids,
			"supply": total_supply,
			"raw_supply": raw_supply,
			"demand": total_eff_demand,
			"base_load": total_base_load,
			"state": net_state,
			"speed_class": best_class,
			"buffering": fw_buffering,
		})

	# Clean up overload timers for dissolved networks
	for k in _overload_timers.keys():
		if not active_net_sigs.has(str(k)):
			_overload_timers.erase(k)

	node_status = new_status
	networks = new_nets

	# 4. Animate physical rotors & sync diegetic 3D pressure/torque gauges
	_animate_rotors_and_gauges(dt, pieces, save)

func _animate_rotors_and_gauges(dt: float, pieces: Dictionary, save) -> void:
	var ps := ensure_save_state(save)
	for pid in pieces:
		var rec: Dictionary = pieces[pid]
		var kid := str(rec["kit_id"])
		var root_n: Node3D = rec.get("node") as Node3D
		if root_n == null or not is_instance_valid(root_n):
			continue
		var st: Dictionary = node_status.get(pid, {})
		var rpm := float(st.get("rpm", 0.0))
		var rdir := float(st.get("rot_dir", 1))
		var st_s := str(st.get("status", "IDLE"))

		var r_iid: int = root_n.get_instance_id()
		var r_refs: Dictionary = _rotor_cache.get(pid, {})
		if int(r_refs.get("iid", 0)) != r_iid:
			r_refs = {
				"iid": r_iid,
				"crank": _find_child_by_name(root_n, "Rotor_Crank"),
				"wheel": _find_child_by_name(root_n, "Rotor_Wheel"),
				"sails": _find_child_by_name(root_n, "Rotor_Sails"),
				"fw": _find_child_by_name(root_n, "Rotor_Flywheel"),
				"gov": _find_child_by_name(root_n, "Rotor_Governor"),
			}
			_rotor_cache[pid] = r_refs
		# Spin true axle-pivoted Rotor_* meshes exported by build_ma2.py!
		if dt > 0.0 and absf(rpm) > 0.01:
			var d_ang := rpm * rdir * dt
			var rc_v: Variant = r_refs.get("crank", null)
			if rc_v != null and is_instance_valid(rc_v):
				(rc_v as Node3D).rotate_z(d_ang)
			var rw_v: Variant = r_refs.get("wheel", null)
			if rw_v != null and is_instance_valid(rw_v):
				(rw_v as Node3D).rotate_x(-d_ang)
			var rs_v: Variant = r_refs.get("sails", null)
			if rs_v != null and is_instance_valid(rs_v):
				(rs_v as Node3D).rotate_z(d_ang)
				(rs_v as Node3D).scale = Vector3.ONE
			var rf_v: Variant = r_refs.get("fw", null)
			if rf_v != null and is_instance_valid(rf_v):
				if kid == "steam_boiler_engine":
					(rf_v as Node3D).rotate_x(-d_ang)
				else:
					(rf_v as Node3D).rotate_z(d_ang)
			var rg_v: Variant = r_refs.get("gov", null)
			if rg_v != null and is_instance_valid(rg_v):
				(rg_v as Node3D).rotate_y(d_ang * 1.8)
		elif kid == "sail_windmill":
			var rs2_v: Variant = r_refs.get("sails", null)
			if rs2_v != null and is_instance_valid(rs2_v):
				# Visibly tuck/furl sails slightly during severe squall storm-furl!
				(rs2_v as Node3D).scale = Vector3(0.72, 0.72, 1.0) if st_s == "FURLED (GUST)" else Vector3.ONE

		# Diegetic 3D Pressure/Torque Gauge on every power source, flywheel, gearbox & connected consumer!
		var show_gauge := SOURCE_SPECS.has(kid) or (kid in BUFFER_IDS) or kid == "brass_gear_wheel" or (CONSUMER_LOADS.has(kid) and bool(st.get("connected", false)))
		if show_gauge:
			var g := _ensure_gauge(pid, rec)
			if not g.is_empty():
				var g_root: Node3D = g.get("root") as Node3D
				if g_root != null and is_instance_valid(g_root):
					g_root.visible = root_n.visible
				var ratio := 0.0
				if SOURCE_SPECS.has(kid):
					var max_tq := maxf(1.0, float((SOURCE_SPECS[kid] as Dictionary)["torque"]))
					ratio = clampf(float(st.get("available_torque", 0.0)) / max_tq, 0.0, 1.15)
				elif kid in BUFFER_IDS:
					ratio = clampf(float(st.get("charge", 0.0)), 0.0, 1.0)
				else:
					var ld := maxf(1.0, float(st.get("load", 1.0)))
					ratio = clampf(float(st.get("available_torque", 0.0)) / (ld * 1.25), 0.0, 1.15)
				var needle_ang := lerpf(1.9, -1.9, clampf(ratio, 0.0, 1.0))
				var needle: Node3D = g["needle"] as Node3D
				if needle != null and is_instance_valid(needle):
					needle.rotation.z = needle_ang
				var needle_b: Node3D = g.get("needle_back") as Node3D
				if needle_b != null and is_instance_valid(needle_b):
					needle_b.rotation.z = -needle_ang
				var col := _status_color(st_s)
				var jnode: MeshInstance3D = g.get("jewel") as MeshInstance3D
				if jnode != null and is_instance_valid(jnode):
					if jnode.material_override is ShaderMaterial:
						var jsm := jnode.material_override as ShaderMaterial
						jsm.set_shader_parameter("albedo_color", col)
						jsm.set_shader_parameter("emission_color", col)
					elif jnode.material_override is StandardMaterial3D:
						var jstd := jnode.material_override as StandardMaterial3D
						jstd.albedo_color = col
						jstd.emission = col
				else:
					var jmat: StandardMaterial3D = g["jewel_mat"] as StandardMaterial3D
					if jmat != null:
						jmat.albedo_color = col
						jmat.emission = col
				var lbl: WorldSign = g["label"] as WorldSign
				if lbl != null and is_instance_valid(lbl):
					lbl.set_sign_color(col)
					var lines := _format_gauge_text(pid, kid, st, ps).split("\n", false, 1)
					lbl.set_content(lines[0], lines[1])
		elif _gauge_visuals.has(pid):
			var old_g: Dictionary = _gauge_visuals[pid]
			var old_r: Node3D = old_g.get("root") as Node3D
			if old_r != null and is_instance_valid(old_r):
				old_r.queue_free()
			_gauge_visuals.erase(pid)

	_cleanup_stale_gauges(pieces)

## FM-1: Keeps diegetic 3D power gauges strictly in visibility lockstep with evicted/streamed Frontier pieces!
func sync_gauge_visibility(builder) -> Dictionary:
	var vis_by_pid: Dictionary = {}
	if builder != null:
		for p in builder.placed:
			var nd: Node3D = p.get("node") as Node3D
			vis_by_pid[str(p["id"])] = (nd != null and is_instance_valid(nd) and nd.visible)
	var total_g := 0
	var vis_g := 0
	for pid in _gauge_visuals:
		var g: Dictionary = _gauge_visuals[pid]
		var gr: Node3D = g.get("root") as Node3D
		if gr != null and is_instance_valid(gr):
			var want_v := bool(vis_by_pid.get(str(pid), true))
			gr.visible = want_v
			total_g += 1
			if want_v:
				vis_g += 1
	return {"total_gauges": total_g, "visible_gauges": vis_g}

static func _find_child_by_name(node: Node, target: String) -> Node3D:
	if node == null:
		return null
	for c in node.get_children():
		if c.name == target and c is Node3D:
			return c as Node3D
		var sub := _find_child_by_name(c, target)
		if sub != null:
			return sub
	return null

static func _status_color(st_s: String) -> Color:
	match st_s:
		"POWERED", "CHARGED", "READY":
			return Color("#6df2c2")
		"BUFFERING", "OVERLOAD", "HAND CRANK":
			return Palette.AMBER_GLOW
		"CALM WIND", "FURLED (GUST)":
			return Color("#8cd4ff")
		"JAMMED", "NO FUEL", "NO WATER", "NO POWER", "DEPLETED":
			return Color("#ff725e")
		_:
			return Color("#d6cfc2")

static func _format_gauge_text(pid: String, kid: String, st: Dictionary, ps: Dictionary) -> String:
	var st_s := str(st.get("status", "IDLE"))
	var tq := roundi(float(st.get("available_torque", 0.0)))
	var ld := roundi(float(st.get("load", 0.0)))
	var spd := float(st.get("speed_mult", 1.0))
	if kid == "steam_boiler_engine":
		var bw := roundi(float((ps["boiler_water"] as Dictionary).get(pid, 0.0)) * 100.0)
		var bf := int((ps["boiler_fuel"] as Dictionary).get(pid, 0))
		return "STEAM BOILER · %s\n%d Tq · H2O %d%% · Fuel %d [F]" % [st_s, tq, bw, bf]
	if kid == "diesel_generator_engine":
		var df := int((ps["diesel_fuel"] as Dictionary).get(pid, 0))
		return "DIESEL GEN · %s\n%d Tq · Tank %d/32 [F]" % [st_s, tq, df]
	if kid == "waterwheel_mill":
		return "WATERWHEEL · %s\n%d Tq · Load %d Tq" % [st_s, tq, ld]
	if kid == "sail_windmill":
		return "WINDMILL · %s\n%d Tq · Load %d Tq" % [st_s, tq, ld]
	if kid == "hand_crank_stand":
		return "HAND CRANK · %s\n%d Tq · Always Ready" % [st_s, tq]
	if kid == "flywheel_governor":
		var ch := roundi(float(st.get("charge", 0.0)) * 100.0)
		return "FLYWHEEL · %s\nCharge %d%% · Buffer 60 Tq" % [st_s, ch]
	if kid == "brass_gear_wheel":
		var gr := str(st.get("gear_ratio", "direct"))
		var dir_s := "CW" if int(st.get("rot_dir", 1)) >= 0 else "CCW"
		return "GEAR BOX · %s (%s)\n%s · %.0f%% eff [F]" % [str(GEAR_RATIO_SPECS.get(gr, GEAR_RATIO_SPECS["direct"])["label"]), dir_s, st_s, float(st.get("efficiency", 1.0)) * 100.0]
	var dir_c := "CW" if int(st.get("rot_dir", 1)) >= 0 else "CCW"
	if st_s == "JAMMED":
		return "⚠ JAMMED · OVERLOAD\nCargo Safe · Clear / Crank [F]"
	if st_s == "HAND CRANK":
		return "HAND CRANK FALLBACK\n0.45x · Cargo Safe [F]"
	return "%s · %.2fx (%s)\n%d/%d Tq" % [st_s, spd, dir_c, tq, ld]

func _ensure_gauge(pid: String, rec: Dictionary) -> Dictionary:
	if _gauge_visuals.has(pid):
		var ex: Dictionary = _gauge_visuals[pid]
		if ex.get("root") != null and is_instance_valid(ex["root"]):
			return ex
	var kid := str(rec["kit_id"])
	var ppos: Vector3 = rec["pos"]
	var g_off := Vector3(0.0, 2.45, 0.0)
	match kid:
		"sail_windmill":
			g_off = Vector3(0.0, 3.25, 0.0)
		"steam_boiler_engine":
			g_off = Vector3(0.0, 3.35, 0.0)
		"waterwheel_mill":
			g_off = Vector3(0.0, 4.25, 0.0)
		"diesel_generator_engine":
			g_off = Vector3(0.0, 3.10, 0.0)
		"flywheel_governor":
			g_off = Vector3(0.0, 2.95, 0.0)
		"crane_davit":
			g_off = Vector3(0.0, 2.15, 1.05)
		"sawmill_station", "foundry_furnace", "ropeworks_loft", "machine_workshop", "biofuel_still":
			g_off = Vector3(-1.46, 1.38, 1.32)
		"funicular_station":
			g_off = Vector3(-1.62, 1.48, 1.48)
		"skycar_drive_station":
			g_off = Vector3(-2.68, 1.48, 2.20)
		"heavy_gantry_crane":
			g_off = Vector3(-2.15, 2.05, 1.42)
		"cliff_cargo_lift", "modular_transfer_station":
			g_off = Vector3(0.0, 4.05, 0.0)
		"brass_gear_wheel":
			g_off = Vector3(0.0, 2.20, 0.0)

	var root := Node3D.new()
	root.name = "PowerGauge_" + pid
	var g_basis := Basis(Vector3.UP, -float(rec.get("yaw", 0.0)))
	root.position = ppos + g_basis * g_off
	add_child(root)

	# Grounded brass mounting stanchion down to deck plinth on MA-3/MA-4/MA-5 stations (zero floating gauges!)
	if kid in ["sawmill_station", "foundry_furnace", "ropeworks_loft", "machine_workshop", "biofuel_still", "funicular_station", "skycar_drive_station"]:
		var st_post := MeshInstance3D.new()
		var spm := CylinderMesh.new()
		spm.top_radius = 0.045
		spm.bottom_radius = 0.06
		spm.height = 1.16
		spm.radial_segments = 8
		st_post.mesh = spm
		st_post.position = Vector3(0.0, -0.58, 0.0)
		var spmat := StandardMaterial3D.new()
		spmat.albedo_color = Palette.BRASS
		spmat.metallic = 0.58
		spmat.roughness = 0.42
		st_post.material_override = spmat
		root.add_child(st_post)

	# 3D Brass dial bezel + double-sided cream gauge face + front & back synchronized vermilion needles + crisp spherical jewel!
	var bezel := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.28
	bm.bottom_radius = 0.28
	bm.height = 0.08
	bm.radial_segments = 14
	bezel.mesh = bm
	bezel.rotation.x = PI * 0.5
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Palette.BRASS_BRIGHT
	bmat.metallic = 0.72
	bmat.roughness = 0.34
	bezel.material_override = bmat
	root.add_child(bezel)

	var face := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.22
	fm.bottom_radius = 0.22
	fm.height = 0.095
	fm.radial_segments = 14
	face.mesh = fm
	face.rotation.x = PI * 0.5
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#f4ebd6")
	fmat.roughness = 0.78
	face.material_override = fmat
	root.add_child(face)

	var nbm := BoxMesh.new()
	nbm.size = Vector3(0.036, 0.18, 0.022)
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color("#d93829")
	nmat.roughness = 0.40

	var needle_pivot := Node3D.new()
	needle_pivot.position = Vector3(0.0, 0.0, 0.060)
	root.add_child(needle_pivot)
	var needle_m := MeshInstance3D.new()
	needle_m.mesh = nbm
	needle_m.position = Vector3(0.0, 0.072, 0.0)
	needle_m.material_override = nmat
	needle_pivot.add_child(needle_m)

	var needle_back := Node3D.new()
	needle_back.position = Vector3(0.0, 0.0, -0.060)
	root.add_child(needle_back)
	var needle_mb := MeshInstance3D.new()
	needle_mb.mesh = nbm
	needle_mb.position = Vector3(0.0, 0.072, 0.0)
	needle_mb.material_override = nmat
	needle_back.add_child(needle_mb)

	var jewel := MeshInstance3D.new()
	var jm := SphereMesh.new()
	jm.radius = 0.075
	jm.height = 0.15
	jm.radial_segments = 10
	jm.rings = 6
	jewel.mesh = jm
	jewel.position = Vector3(0.0, 0.38, 0.0)
	var jmat := StandardMaterial3D.new()
	jmat.albedo_color = Color("#6df2c2")
	jmat.emission_enabled = true
	jmat.emission = Color("#6df2c2")
	jmat.emission_energy_multiplier = 1.45
	jewel.material_override = jmat
	root.add_child(jewel)

	# Industry owns the text badge for its stations. Keep the mechanical dial here.
	var lbl: WorldSign
	if not KitCatalog.get_piece(kid).function_tags.has("industry_station"):
		lbl = WorldSign.new()
		lbl.visibility_range_end = 26.0
		lbl.fade_distance = 8.0
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 20
		lbl.pixel_size = 0.0062
		lbl.modulate = Color("#6df2c2")
		lbl.outline_modulate = Color("#181410")
		lbl.outline_size = 6
		lbl.position = Vector3(0.0, 1.05, 0.0)
		root.add_child(lbl)

	if _npr != null:
		_npr.convert_subtree(root)
	if jewel.material_override != null:
		jewel.material_override = jewel.material_override.duplicate()
	var entry := {"root": root, "needle": needle_pivot, "needle_back": needle_back, "jewel": jewel, "jewel_mat": jmat, "label": lbl}
	_gauge_visuals[pid] = entry
	return entry

func _cleanup_stale_gauges(pieces: Dictionary) -> void:
	for pid in _gauge_visuals.keys():
		if not pieces.has(pid):
			var g: Dictionary = _gauge_visuals[pid]
			var r: Node3D = g.get("root") as Node3D
			if r != null and is_instance_valid(r):
				r.queue_free()
			_gauge_visuals.erase(pid)
	for rpid in _rotor_cache.keys():
		if not pieces.has(rpid):
			_rotor_cache.erase(rpid)

## Concise HUD telemetry summary for cockpit_hud.gd (returns empty summary when player has built no power pieces yet).
func hud_summary() -> Dictionary:
	var src_count := 0
	var powered_nets := 0
	var jammed_count := 0
	var warn_text := ""
	var total_supply := 0.0
	var total_demand := 0.0
	for net in networks:
		if (net["sources"] as Array).is_empty() and (net["flywheels"] as Array).is_empty():
			continue
		src_count += (net["sources"] as Array).size()
		total_supply += float(net["supply"])
		total_demand += float(net["demand"])
		var st := str(net["state"])
		if st == "POWERED":
			powered_nets += 1
		elif st == "JAMMED":
			jammed_count += 1
			if warn_text.is_empty():
				warn_text = "POWER JAMMED · OVERLOAD (Clear/Hand-Crank [F])"
		elif st in ["OVERLOAD", "NO FUEL", "NO WATER", "CALM WIND", "FURLED (GUST)"]:
			if warn_text.is_empty():
				warn_text = "POWER · %s (%.0f/%.0f Tq)" % [st, float(net["supply"]), float(net["demand"])]
	return {
		"active": src_count > 0 or not networks.is_empty(),
		"sources": src_count,
		"networks": networks.size(),
		"powered_nets": powered_nets,
		"jammed": jammed_count,
		"supply": roundi(total_supply),
		"demand": roundi(total_demand),
		"warning": warn_text,
	}
