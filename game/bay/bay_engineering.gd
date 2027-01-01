extends Node3D
## Mechanical Archipelago · Sprint MA-1 · Remote Engineering Sites, Flown Staging Racks,
## Assembly Commissioning Through Real Use, and Reusable Proven Blueprints.
## Extends BayBuilder, BayLogistics, and BaySave cleanly without duplicating construction or cargo state.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const TerrainStamp = preload("res://game/terrain/terrain_stamp.gd")
const Contact = preload("res://game/shore_contact.gd")
const Palette = preload("res://game/palette.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const Biomes = preload("res://game/biomes.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")

const RACK_CAP := 32
const REMOTE_BUILD_RADIUS_M := 46.0
const FRONTIER_SITE_RADIUS_M := 145.0
const DROP_INTERACT_REACH_M := 48.0   ## On-foot / boat / airborne grapple-drop staging reach
const FOOT_RACK_REACH_M := 8.5
const MAX_BLUEPRINTS := 12
const MAX_BP_PIECES := 12
const VEHICLE_CARGO_CAP := 8

## FM-1: Dynamically registered claimed Frontier Island engineering sites ("frontier:chunk_<cx>_<cz>" -> spec)
static var _dynamic_sites: Dictionary = {}
static var _synced_save_iid: int = 0
static var _synced_claims_sig: String = ""
static var live_vehicles_active: bool = false

static func set_live_vehicles_active(active: bool) -> void:
	live_vehicles_active = active

static func clear_dynamic_sites() -> void:
	_dynamic_sites.clear()
	_synced_save_iid = 0
	_synced_claims_sig = ""
	live_vehicles_active = false

const REMOTE_SITES := [
	{
		"id": "site_fl_north_headland",
		"name": "First Light North Rim Ledge",
		"short": "NORTH RIM",
		"pos": FirstLightBay.CENTER + Vector3(58.0, 14.5, 42.0),
		"pad_half": Vector2(12.0, 10.0),
		"rack_offset": Vector3(-3.8, 0.0, -2.0),
		"deposit_offset": Vector3(4.6, 0.0, 2.2),
		"deposit_label": "Headland Basalt & Scrap Vein",
		"deposit_yield": {"scrap": 2, "driftwood": 1},
		"deposit_charges": 12,
		"biome_color": Color("#7c8762"),
	},
	{
		"id": "site_wrens_west_shelf",
		"name": "Wren's High Quarry Shelf",
		"short": "WREN SHELF",
		"pos": Vector3(34.0, 24.0, -338.0),
		"pad_half": Vector2(11.0, 9.5),
		"rack_offset": Vector3(-4.8, 0.0, 3.2),
		"deposit_offset": Vector3(5.0, 0.0, -3.0),
		"deposit_label": "Quarry Timber & Iron Seam",
		"deposit_yield": {"driftwood": 2, "scrap": 1},
		"deposit_charges": 12,
		"biome_color": Color("#6d845f"),
	},
	{
		"id": "site_kiln_rim_bench",
		"name": "Kiln Outer Ore Bench",
		"short": "KILN BENCH",
		"pos": Vector3(1062.0, 24.0, -296.0),
		"pad_half": Vector2(11.5, 9.5),
		"rack_offset": Vector3(-5.0, 0.0, 3.4),
		"deposit_offset": Vector3(5.4, 0.0, -2.8),
		"deposit_label": "Caldera Rim Ore Ledge",
		"deposit_yield": {"volcanic_ore": 1, "scrap": 1},
		"deposit_charges": 12,
		"biome_color": Color("#7d6552"),
	},
	{
		"id": "site_far_lantern_islet",
		"name": "Far Lantern Reef Crag",
		"short": "REEF CRAG",
		"pos": Vector3(-1148.0, 5.5, -468.0),
		"pad_half": Vector2(10.0, 9.0),
		"rack_offset": Vector3(-4.2, 0.0, 2.8),
		"deposit_offset": Vector3(4.6, 0.0, -2.6),
		"deposit_label": "Reef Drift Timber & Salvage",
		"deposit_yield": {"driftwood": 2, "brass": 1},
		"deposit_charges": 10,
		"biome_color": Color("#8b8a6b"),
	},
]

var _site_visuals: Dictionary = {}  ## site_id -> {root, rack_pos, crates, label, beacon_mat}
var _npr = null

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_build_remote_sites()

static func frontier_site_id(chunk_id: String) -> String:
	return "frontier:" + chunk_id

static func is_frontier_site_id(site_id: String) -> bool:
	return site_id.begins_with("frontier:")

static func chunk_id_from_site(site_id: String) -> String:
	return site_id.trim_prefix("frontier:") if site_id.begins_with("frontier:") else ""

static func build_frontier_site_spec(chunk_id: String) -> Dictionary:
	var p := ProcgenFrontier.parse_chunk_id(chunk_id)
	if not bool(p.get("ok", false)):
		return {}
	var spec := ProcgenFrontier.describe_chunk_id(chunk_id)
	if spec.is_empty():
		return {}
	var cx := int(p["cx"])
	var cz := int(p["cz"])
	# LB-3 · Handcrafted Lanternmouth Bay Harbour (chunk_-6_1): 4-zone 460 m footprint + multi-beach unloading!
	if bool(spec.get("handcrafted", false)) and chunk_id == LanternmouthTerrain.CHUNK_ID:
		var lm_dock := LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_SHORE_LOCAL)
		var lm_rack := LanternmouthTerrain.local_to_world(Vector3(88.2, 0.0, -124.2))
		lm_rack.y = LanternmouthTerrain.raw_floor_at(lm_rack)
		var lm_quarry := LanternmouthTerrain.local_to_world(LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL)
		lm_quarry.y = LanternmouthTerrain.raw_floor_at(lm_quarry)
		var lm_unload: Array[Vector3] = [
			lm_dock,
			LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_WATER_LOCAL),
			LanternmouthTerrain.local_to_world(LanternmouthTerrain.NORTH_BEACH_LOCAL),
			LanternmouthTerrain.local_to_world(LanternmouthTerrain.WEST_BEACH_LOCAL),
			LanternmouthTerrain.local_to_world(LanternmouthTerrain.SOUTH_BEACH_LOCAL),
			LanternmouthTerrain.local_to_world(Vector3(70.2, 1.01, 198.0)),
		]
		return {
			"id": frontier_site_id(chunk_id),
			"chunk_id": chunk_id,
			"is_frontier": true,
			"handcrafted": true,
			"biome_id": Biomes.SUNBREAK,
			"name": "Lanternmouth Bay Harbour",
			"short": "LANTERNMOUTH",
			"pos": lm_dock,
			"dock_pos": lm_dock,
			"ashore_pos": lm_dock,
			"crown_pos": lm_quarry,
			"crown_half": Vector2(24.0, 22.0),
			"crown_yaw": 0.0,
			"crown_shape": "ellipse",
			"site_radius": LanternmouthTerrain.MATCH_RADIUS_M,
			"pad_half": Vector2(18.0, 16.0),
			"rack_offset": lm_rack - lm_dock,
			"deposit_offset": lm_quarry - lm_dock,
			"geothermal_pos": Vector3.ZERO,
			"unload_points": lm_unload,
			"deposit_label": "Ochre Escarpment Sandstone & Ore Quarry",
			"deposit_yield": {"volcanic_ore": 2, "scrap": 1},
			"deposit_charges": 14,
			"biome_color": Color("#b87d48"),
		}
	var bid := str(spec["biome_id"])
	var dock_p: Vector3 = spec["dock_pos"]
	var crown := ProcgenFrontier.crown_surface(spec)
	var crown_p: Vector3 = crown.get("pos", (spec["island_pos"] as Vector3) + Vector3(0.0, float(spec.get("island_height", 32.0)), 0.0))
	var crown_half: Vector2 = crown.get("half", Vector2(22.0, 20.0))
	var crown_yaw := float(crown.get("yaw", 0.0))
	var crown_shape := str(crown.get("shape", "ellipse"))
	var out_dir := Vector3(dock_p.x - crown_p.x, 0.0, dock_p.z - crown_p.z).normalized()
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3.FORWARD
	var side := Vector3(-out_dir.z, 0.0, out_dir.x)
	var rack_off := -side * 7.5 + out_dir * 2.5
	rack_off.y = 0.0
	var ashore_pos := Vector3(dock_p.x, dock_p.y, dock_p.z) + out_dir * 4.4 - side * 2.8
	var dep_world := crown_p + side * 4.5
	var dep_off := dep_world - dock_p
	var b_title := "Sunbreak"
	var dep_lbl := "Sunbreak Crown Cedar & Hemp Grove"
	var dep_yield := {"driftwood": 2, "hemp_fibre": 1}
	match bid:
		Biomes.CALDERA:
			b_title = "Caldera"
			dep_lbl = "Caldera Frontier Volcanic Ore Vein"
			dep_yield = {"volcanic_ore": 2, "scrap": 1}
		Biomes.CITADEL:
			b_title = "Citadel"
			dep_lbl = "Citadel High-Crown Iron & Timber Seam"
			dep_yield = {"scrap": 2, "driftwood": 1}
		Biomes.PIRATE_REEF:
			b_title = "Reef"
			dep_lbl = "Reef Crown Brass & Hemp Seam"
			dep_yield = {"brass": 1, "hemp_fibre": 2}
	return {
		"id": frontier_site_id(chunk_id),
		"chunk_id": chunk_id,
		"is_frontier": true,
		"biome_id": bid,
		"name": "%s Frontier Hold (%d,%d)" % [b_title, cx, cz],
		"short": "FR %d,%d" % [cx, cz],
		"pos": dock_p,
		"dock_pos": dock_p,
		"ashore_pos": ashore_pos,
		"crown_pos": crown_p,
		"crown_half": crown_half,
		"crown_yaw": crown_yaw,
		"crown_shape": crown_shape,
		"pad_half": Vector2(13.5, 13.5),
		"rack_offset": rack_off,
		"deposit_offset": dep_off,
		"geothermal_pos": ProcgenFrontier.frontier_geothermal_pos(spec),
		"deposit_label": dep_lbl,
		"deposit_yield": dep_yield,
		"deposit_charges": 14,
		"biome_color": spec.get("crown_color", Color("#7c8762")),
	}

static func _frontier_claims_sig(claims: Array) -> String:
	if claims.is_empty():
		return ""
	var parts := PackedStringArray()
	parts.resize(claims.size())
	for i in claims.size():
		parts[i] = str(claims[i])
	return "|".join(parts)

static func sync_frontier_sites(save) -> void:
	if save == null or not (save.frontier_claims is Array):
		_dynamic_sites.clear()
		_synced_save_iid = 0
		_synced_claims_sig = ""
		return
	var claims: Array = save.frontier_claims as Array
	var iid: int = save.get_instance_id()
	var sig := _frontier_claims_sig(claims)
	if iid == _synced_save_iid and sig == _synced_claims_sig and _dynamic_sites.size() == claims.size():
		return
	_dynamic_sites.clear()
	for raw_cid in claims:
		var cid := str(raw_cid)
		var fspec := build_frontier_site_spec(cid)
		if not fspec.is_empty():
			_dynamic_sites[str(fspec["id"])] = fspec
	_synced_save_iid = iid
	_synced_claims_sig = sig

static func all_sites() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in REMOTE_SITES:
		out.append(s)
	for sid in _dynamic_sites:
		out.append(_dynamic_sites[sid] as Dictionary)
	return out

static func frontier_geothermal_sites() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for sid in _dynamic_sites:
		var s: Dictionary = _dynamic_sites[sid]
		var gp: Vector3 = s.get("geothermal_pos", Vector3.ZERO)
		if gp != Vector3.ZERO:
			out.append(gp)
	return out

static func is_valid_site_id_for_claims(site_id: String, claims: Array) -> bool:
	for s in REMOTE_SITES:
		if str(s["id"]) == site_id:
			return true
	if is_frontier_site_id(site_id):
		var cid := chunk_id_from_site(site_id)
		if cid in claims and bool(ProcgenFrontier.parse_chunk_id(cid).get("ok", false)):
			return true
	return false

static func site_by_id(site_id: String) -> Dictionary:
	for s in REMOTE_SITES:
		if str(s["id"]) == site_id:
			return s
	if _dynamic_sites.has(site_id):
		return _dynamic_sites[site_id] as Dictionary
	if is_frontier_site_id(site_id):
		return build_frontier_site_spec(chunk_id_from_site(site_id))
	return {}

static func valid_site_ids() -> Array[String]:
	var out: Array[String] = []
	for s in REMOTE_SITES:
		out.append(str(s["id"]))
	for sid in _dynamic_sites:
		out.append(str(sid))
	return out

static func site_at_pos(pos: Vector3) -> String:
	for s in REMOTE_SITES:
		var sp: Vector3 = s["pos"]
		if Vector2(pos.x - sp.x, pos.z - sp.z).length() <= REMOTE_BUILD_RADIUS_M and absf(pos.y - sp.y) <= 10.5:
			return str(s["id"])
	for sid in _dynamic_sites:
		var fs: Dictionary = _dynamic_sites[sid]
		if bool(fs.get("handcrafted", false)) and str(fs.get("chunk_id", "")) == LanternmouthTerrain.CHUNK_ID:
			if LanternmouthTerrain.is_in_bounds(pos, 25.0) and pos.y >= -1.5 and pos.y <= 95.0:
				return str(sid)
			continue
		var dp: Vector3 = fs["dock_pos"]
		var cp: Vector3 = fs["crown_pos"]
		var srad := float(fs.get("site_radius", FRONTIER_SITE_RADIUS_M))
		var d_dock := Vector2(pos.x - dp.x, pos.z - dp.z).length()
		var d_crown := Vector2(pos.x - cp.x, pos.z - cp.z).length()
		if minf(d_dock, d_crown) <= srad and pos.y >= -1.5 and pos.y <= cp.y + 42.0:
			return str(sid)
	return ""

static func nearest_site(pos: Vector3, max_dist := DROP_INTERACT_REACH_M) -> Dictionary:
	var best := {}
	var best_d := max_dist
	for s in REMOTE_SITES:
		var sp: Vector3 = s["pos"]
		var d := Vector2(pos.x - sp.x, pos.z - sp.z).length()
		if d < best_d:
			best_d = d
			best = s
	for sid in _dynamic_sites:
		var fs: Dictionary = _dynamic_sites[sid]
		var dp: Vector3 = fs["dock_pos"]
		var cp: Vector3 = fs["crown_pos"]
		var d := minf(Vector2(pos.x - dp.x, pos.z - dp.z).length(), Vector2(pos.x - cp.x, pos.z - cp.z).length())
		var upoints: Array = fs.get("unload_points", []) as Array
		for up in upoints:
			var uv: Vector3 = up as Vector3
			d = minf(d, Vector2(pos.x - uv.x, pos.z - uv.z).length())
		if d < best_d:
			best_d = d
			best = fs
	return best

static func walkable_floor_near(pos: Vector3, ref_y: float) -> float:
	var best := -1000.0
	for s in REMOTE_SITES:
		var sp: Vector3 = s["pos"]
		var half: Vector2 = s["pad_half"]
		if absf(pos.x - sp.x) <= half.x + 1.2 and absf(pos.z - sp.z) <= half.y + 1.2:
			if absf(ref_y - sp.y) <= 3.5:
				best = maxf(best, sp.y)
	for sid in _dynamic_sites:
		var fs: Dictionary = _dynamic_sites[sid]
		if bool(fs.get("handcrafted", false)) and str(fs.get("chunk_id", "")) == LanternmouthTerrain.CHUNK_ID:
			if LanternmouthTerrain.is_in_bounds(pos, 0.0):
				var lmf := LanternmouthTerrain.walkable_floor_y(pos, ref_y)
				if lmf > -100.0:
					best = maxf(best, lmf)
			continue
		var dp: Vector3 = fs["dock_pos"]
		var ph: Vector2 = fs["pad_half"]
		var ddx := (pos.x - dp.x) / maxf(1.0, ph.x)
		var ddz := (pos.z - dp.z) / maxf(1.0, ph.y)
		if ddx * ddx + ddz * ddz <= 1.0 and absf(ref_y - dp.y) <= 4.5:
			best = maxf(best, dp.y)
		var gp: Vector3 = fs.get("geothermal_pos", Vector3.ZERO)
		if gp != Vector3.ZERO and Vector2(pos.x - gp.x, pos.z - gp.z).length() <= 10.5 and absf(ref_y - gp.y) <= 4.5:
			best = maxf(best, gp.y)
		var cp: Vector3 = fs["crown_pos"]
		var ch: Vector2 = fs["crown_half"]
		var inv_b := Basis(Vector3.UP, float(fs.get("crown_yaw", 0.0)))
		var loc_c := inv_b * Vector3(pos.x - cp.x, 0.0, pos.z - cp.z)
		if absf(ref_y - cp.y) <= 4.8:
			if str(fs.get("crown_shape", "ellipse")) == "ellipse":
				var ex := loc_c.x / maxf(1.0, ch.x)
				var ez := loc_c.z / maxf(1.0, ch.y)
				if ex * ex + ez * ez <= 1.0:
					best = maxf(best, cp.y)
			elif absf(loc_c.x) <= ch.x and absf(loc_c.z) <= ch.y:
				best = maxf(best, cp.y)
	return best

static func step_ashore_spot(vessel_pos: Vector3, reach := 46.0) -> Dictionary:
	var best := {}
	var best_d := reach
	for s in REMOTE_SITES:
		var sp: Vector3 = s["pos"]
		var d := Vector2(vessel_pos.x - sp.x, vessel_pos.z - sp.z).length()
		if d < best_d:
			best_d = d
			best = {"pos": Vector3(sp.x, sp.y, sp.z), "name": str(s["name"]), "site_id": str(s["id"]), "distance": d}
	for sid in _dynamic_sites:
		var fs: Dictionary = _dynamic_sites[sid]
		var dp: Vector3 = fs["dock_pos"]
		var ap: Vector3 = fs.get("ashore_pos", dp)
		var d := Vector2(vessel_pos.x - dp.x, vessel_pos.z - dp.z).length()
		if d < best_d:
			best_d = d
			best = {"pos": Vector3(ap.x, ap.y, ap.z), "name": str(fs["name"]), "site_id": str(sid), "distance": d}
	return best

static func rack_world_pos(site_id: String) -> Vector3:
	var s := site_by_id(site_id)
	if s.is_empty():
		return Vector3.ZERO
	return (s["pos"] as Vector3) + (s["rack_offset"] as Vector3)

static func deposit_world_pos(site_id: String) -> Vector3:
	var s := site_by_id(site_id)
	if s.is_empty():
		return Vector3.ZERO
	return (s["pos"] as Vector3) + (s["deposit_offset"] as Vector3)

static func ensure_rack(save, site_id: String) -> Dictionary:
	var s := site_by_id(site_id)
	if save == null or s.is_empty():
		return {}
	if not (save.staging_racks is Dictionary):
		save.staging_racks = {}
	if not save.staging_racks.has(site_id):
		var rp := rack_world_pos(site_id)
		save.staging_racks[site_id] = {
			"pos": [rp.x, rp.y, rp.z],
			"items": {},
			"cap": RACK_CAP,
			"deposit_spent": 0,
		}
	var rk: Dictionary = save.staging_racks[site_id]
	if not (rk.get("items") is Dictionary):
		rk["items"] = {}
	if not rk.has("cap"):
		rk["cap"] = RACK_CAP
	if not rk.has("deposit_spent"):
		rk["deposit_spent"] = 0
	return rk

static func rack_items(save, site_id: String) -> Dictionary:
	if save == null or not (save.staging_racks is Dictionary) or not save.staging_racks.has(site_id):
		return {}
	var rk: Dictionary = save.staging_racks[site_id]
	return (rk.get("items", {}) as Dictionary)

static func rack_total_count(save, site_id: String) -> int:
	var items := rack_items(save, site_id)
	var tot := 0
	for k in items:
		tot += int(items[k])
	return tot

static func deposit_charges_left(save, site_id: String) -> int:
	var s := site_by_id(site_id)
	if s.is_empty():
		return 0
	var max_c := int(s.get("deposit_charges", 10))
	if is_frontier_site_id(site_id) and save != null and save.frontier_state is Dictionary:
		var fset: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
		var cid := chunk_id_from_site(site_id)
		if fset.has(cid) and fset[cid] is Dictionary:
			var lvl := clampi(int((fset[cid] as Dictionary).get("level", 0)), 0, 3)
			max_c = mini(24, 14 + lvl * 3)
	if save == null or not (save.staging_racks is Dictionary) or not save.staging_racks.has(site_id):
		return max_c
	var spent := int((save.staging_racks[site_id] as Dictionary).get("deposit_spent", 0))
	return maxi(0, max_c - spent)

static func consume_one_deposit_unit(save, site_id: String) -> String:
	var s := site_by_id(site_id)
	if save == null or s.is_empty():
		return ""
	var rk := ensure_rack(save, site_id)
	var left := deposit_charges_left(save, site_id)
	if left <= 0:
		return ""
	var spent := int(rk.get("deposit_spent", 0))
	var y: Dictionary = s.get("deposit_yield", {}) as Dictionary
	var units: Array[String] = []
	for k in y:
		for _i in range(int(y[k])):
			units.append(str(k))
	if units.is_empty():
		return ""
	var mat := units[spent % units.size()]
	rk["deposit_spent"] = spent + 1
	if is_frontier_site_id(site_id) and save.frontier_state is Dictionary:
		var fset: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
		var cid := chunk_id_from_site(site_id)
		if fset.has(cid) and fset[cid] is Dictionary:
			(fset[cid] as Dictionary)["vein_charges"] = deposit_charges_left(save, site_id)
	return mat

static func consume_deposit_charge(save, site_id: String) -> Dictionary:
	var mat := consume_one_deposit_unit(save, site_id)
	if mat.is_empty():
		return {}
	return {mat: 1}

## Physically unloads (or grapple-drops) construction materials from a vehicle's real cargo hold into a remote site's Staging Rack!
static func unload_vehicle_to_rack(save, site_id: String, vehicle: String) -> Dictionary:
	var s := site_by_id(site_id)
	if save == null or s.is_empty():
		return {"ok": false, "reason": "Unknown remote engineering site."}
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Arrive in Harbour Skiff or aircraft carrying materials."}
	var aboard: Dictionary = save.vehicle_items(vehicle).duplicate()
	if aboard.is_empty():
		return {"ok": false, "reason": "No construction materials loaded aboard %s. Pack cargo at First Light Wharf [L] first." % ("Skiff" if vehicle == "skiff" else "Aircraft")}
	var rk := ensure_rack(save, site_id)
	var r_items: Dictionary = rk["items"]
	var cap := int(rk.get("cap", RACK_CAP))
	var cur := rack_total_count(save, site_id)
	var free := maxi(0, cap - cur)
	if free <= 0:
		return {"ok": false, "reason": "%s Staging Rack is full (%d/%d)." % [str(s["name"]), cur, cap]}
	var moved: Dictionary = {}
	var moved_total := 0
	var rem_aboard: Dictionary = {}
	var valid_mats: Array = save.RESOURCES
	for k in aboard:
		var q := int(aboard[k])
		if q <= 0:
			continue
		if not (str(k) in valid_mats):
			rem_aboard[k] = q
			continue
		var take := mini(q, free)
		if take > 0:
			r_items[str(k)] = int(r_items.get(str(k), 0)) + take
			moved[str(k)] = take
			moved_total += take
			free -= take
		if q - take > 0:
			rem_aboard[k] = q - take
	if moved_total <= 0:
		return {"ok": false, "reason": "No buildable materials aboard (only timber/scrap/planks/rope/brass/fittings/silk/ore can stage)."}
	# Update vehicle cargo atomically (preserve any non-staged items such as fish/fuel, clamping inbound_items to rem_aboard!)
	if rem_aboard.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		var entry: Dictionary = (save.vehicle_cargo.get(vehicle, {}) as Dictionary).duplicate(true)
		entry["items"] = rem_aboard
		if entry.get("inbound_items") is Dictionary:
			var inb: Dictionary = entry["inbound_items"] as Dictionary
			var inb_clean: Dictionary = {}
			for ik in inb:
				var keep := mini(int(inb[ik]), int(rem_aboard.get(ik, 0)))
				if keep > 0:
					inb_clean[str(ik)] = keep
			if inb_clean.is_empty():
				entry["inbound_items"] = {}
				entry["inbound_hub"] = ""
			else:
				entry["inbound_items"] = inb_clean
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	var parts: Array[String] = []
	for mk in moved:
		parts.append("+%d %s" % [int(moved[mk]), str(mk).capitalize()])
	return {
		"ok": true,
		"moved": moved,
		"moved_total": moved_total,
		"site_id": site_id,
		"msg": "Staged %s into %s Rack (%d/%d)." % [", ".join(parts), str(s["short"]), rack_total_count(save, site_id), cap],
	}

## MP-4: Unloads 1 unit of `res_id` from a docked vessel ("craft" or "skiff") into a remote/Frontier Staging Rack (100% conserved!).
static func unload_one_from_vehicle_to_rack(save, site_id: String, vehicle: String, res_id: String) -> Dictionary:
	var s := site_by_id(site_id)
	if save == null or s.is_empty():
		return {"ok": false, "reason": "Unknown remote site."}
	if is_frontier_site_id(site_id) and not is_valid_site_id_for_claims(site_id, save.frontier_claims):
		return {"ok": false, "reason": "Claim this Frontier outpost before staging onto its rack."}
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Select seaplane or Harbour Skiff hold."}
	if not is_vehicle_at_site(save, vehicle, site_id):
		return {"ok": false, "reason": "%s is not docked at %s." % [vehicle.capitalize(), str(s["short"])]}
	if not (res_id in save.RESOURCES):
		return {"ok": false, "reason": "Only buildable materials stage onto %s Rack." % str(s["short"])}
	var rk := ensure_rack(save, site_id)
	var cap := int(rk.get("cap", RACK_CAP))
	var cur := rack_total_count(save, site_id)
	if cur + 1 > cap:
		return {"ok": false, "reason": "%s Staging Rack is full (%d/%d)." % [str(s["short"]), cur, cap]}
	var have_v := int(save.vehicle_items(vehicle).get(res_id, 0))
	if have_v <= 0:
		return {"ok": false, "reason": "No %s aboard %s." % [res_id.replace("_", " ").capitalize(), vehicle.capitalize()]}
	var took := _take_from_vehicle_hold(save, vehicle, res_id, 1)
	if took <= 0:
		return {"ok": false, "reason": "Could not unload %s." % res_id}
	var r_items: Dictionary = rk["items"]
	r_items[res_id] = int(r_items.get(res_id, 0)) + took
	return {
		"ok": true,
		"msg": "Unloaded +1 %s from %s -> %s Staging Rack (%d/%d)." % [
			res_id.replace("_", " ").capitalize(), vehicle.capitalize(), str(s["short"]), rack_total_count(save, site_id), cap,
		],
	}

## Deposits a single carried crate on foot into a remote site's Staging Rack (100% conserved!).
static func deposit_crate_to_rack(save, site_id: String, res_id: String, amount := 1) -> Dictionary:
	var s := site_by_id(site_id)
	if save == null or s.is_empty():
		return {"ok": false, "reason": "Unknown remote site."}
	if not (res_id in save.RESOURCES) or amount <= 0:
		return {"ok": false, "reason": "Invalid material."}
	var rk := ensure_rack(save, site_id)
	var cap := int(rk.get("cap", RACK_CAP))
	var cur := rack_total_count(save, site_id)
	if cur + amount > cap:
		return {"ok": false, "reason": "%s Staging Rack full (%d/%d)." % [str(s["short"]), cur, cap]}
	var r_items: Dictionary = rk["items"]
	r_items[res_id] = int(r_items.get(res_id, 0)) + amount
	return {
		"ok": true,
		"msg": "Stacked +%d %s onto %s Staging Rack (%d/%d)." % [amount, res_id.capitalize(), str(s["short"]), cur + amount, cap],
	}

## Helper: returns actual world position of "craft" or "skiff" from save state (Vector3.ZERO if unavailable).
static func _vehicle_world_pos(save, vehicle: String) -> Vector3:
	if save == null:
		return Vector3.ZERO
	if vehicle == "craft" and save.craft is Dictionary:
		var cp: Variant = (save.craft as Dictionary).get("pos", null)
		if cp is Vector3:
			return cp as Vector3
		if cp is Array and (cp as Array).size() == 3:
			return Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
	elif vehicle == "skiff" and save.skiff is Dictionary and not (save.skiff as Dictionary).is_empty():
		var sd: Dictionary = save.skiff as Dictionary
		return Vector3(float(sd.get("x", 0.0)), 0.5, float(sd.get("z", 0.0)))
	return Vector3.ZERO

static func has_vehicle_coords(save, vehicle: String) -> bool:
	if save == null:
		return false
	if vehicle == "craft":
		return (save.craft is Dictionary) and (save.craft as Dictionary).has("pos")
	if vehicle == "skiff":
		return (save.skiff is Dictionary) and (save.skiff as Dictionary).has("x")
	return false

static func is_vehicle_near_pos(save, vehicle: String, world_pos: Vector3, max_dist := 165.0) -> bool:
	var vp := _vehicle_world_pos(save, vehicle)
	if vp == Vector3.ZERO and not has_vehicle_coords(save, vehicle):
		return false
	if LanternmouthTerrain.is_in_bounds(world_pos, 110.0):
		return LanternmouthTerrain.is_in_bounds(vp, maxf(165.0, max_dist))
	return Vector2(vp.x - world_pos.x, vp.z - world_pos.z).length() <= max_dist

## MP-3 Unified Expedition Custody: checks combined available stock across Nearby Craft Hold -> Nearby Skiff Hold -> Local Staging Rack -> Home Warehouse.
static func can_afford_expedition(save, world_pos: Vector3, bill: Dictionary, reach_m := 165.0) -> bool:
	if save == null:
		return false
	sync_frontier_sites(save)
	var rsite := site_at_pos(world_pos)
	var r_items := rack_items(save, rsite) if not rsite.is_empty() else {}
	var near_craft := is_vehicle_near_pos(save, "craft", world_pos, reach_m)
	var near_skiff := is_vehicle_near_pos(save, "skiff", world_pos, reach_m)
	var c_items: Dictionary = save.vehicle_items("craft") if near_craft else {}
	var s_items: Dictionary = save.vehicle_items("skiff") if near_skiff else {}
	for k in bill:
		var need := int(bill[k])
		if need <= 0:
			continue
		var ks := str(k)
		var have := int(c_items.get(ks, 0)) + int(s_items.get(ks, 0))
		if ks == "fuel_drums":
			have += int(save.fuel_drums)
		elif ks == "fish_baskets":
			have += int(save.fish_baskets)
		else:
			if not rsite.is_empty():
				have += int(r_items.get(ks, 0))
			have += int(save.resources.get(ks, 0))
		if have < need:
			return false
	return true

static func _take_from_vehicle_hold(save, vehicle: String, key: String, max_take: int) -> int:
	if save == null or max_take <= 0 or not save.vehicle_cargo.has(vehicle):
		return 0
	var ent: Dictionary = (save.vehicle_cargo[vehicle] as Dictionary).duplicate(true)
	var items_d: Dictionary = (ent.get("items", {}) as Dictionary).duplicate()
	var have := int(items_d.get(key, 0))
	if have <= 0:
		return 0
	var take := mini(have, max_take)
	var left := have - take
	if left <= 0:
		items_d.erase(key)
	else:
		items_d[key] = left
	if items_d.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		ent["items"] = items_d
		if ent.get("inbound_items") is Dictionary:
			var ii: Dictionary = (ent["inbound_items"] as Dictionary).duplicate()
			if ii.has(key):
				var ki := mini(int(ii[key]), left)
				if ki <= 0:
					ii.erase(key)
				else:
					ii[key] = ki
			ent["inbound_items"] = ii
			if ii.is_empty():
				ent["inbound_hub"] = ""
		save.vehicle_cargo[vehicle] = ent
	save.sync_regional_mirror()
	return take

## Atomically debits `bill` across Nearby Craft Hold -> Nearby Skiff Hold -> Local Staging Rack -> Home Warehouse.
static func debit_expedition_cost(save, world_pos: Vector3, bill: Dictionary, reach_m := 165.0) -> Dictionary:
	if not can_afford_expedition(save, world_pos, bill, reach_m):
		return {"ok": false}
	var rsite := site_at_pos(world_pos)
	var near_craft := is_vehicle_near_pos(save, "craft", world_pos, reach_m)
	var near_skiff := is_vehicle_near_pos(save, "skiff", world_pos, reach_m)
	var sources: Array[String] = []
	for k in bill:
		var rem := int(bill[k])
		if rem <= 0:
			continue
		var ks := str(k)
		if near_craft and rem > 0:
			var tc := _take_from_vehicle_hold(save, "craft", ks, rem)
			if tc > 0:
				rem -= tc
				if not ("Aircraft Hold" in sources):
					sources.append("Aircraft Hold")
		if near_skiff and rem > 0:
			var ts := _take_from_vehicle_hold(save, "skiff", ks, rem)
			if ts > 0:
				rem -= ts
				if not ("Skiff Hold" in sources):
					sources.append("Skiff Hold")
		if rem > 0 and not rsite.is_empty() and not (ks in ["fuel_drums", "fish_baskets"]):
			var r_have := int(rack_items(save, rsite).get(ks, 0))
			var tr := mini(rem, r_have)
			if tr > 0 and debit_rack(save, rsite, {ks: tr}):
				rem -= tr
				if not ("Local Rack" in sources):
					sources.append("Local Rack")
		if rem > 0:
			if ks == "fuel_drums":
				save.fuel_drums = maxi(0, int(save.fuel_drums) - rem)
			elif ks == "fish_baskets":
				save.fish_baskets = maxi(0, int(save.fish_baskets) - rem)
			else:
				save.resources[ks] = maxi(0, int(save.resources.get(ks, 0)) - rem)
			if not ("Home Warehouse" in sources):
				sources.append("Home Warehouse")
	return {"ok": true, "sources": sources}

static func is_vehicle_at_site(save, vehicle: String, site_id: String) -> bool:
	var vp := _vehicle_world_pos(save, vehicle)
	if vp == Vector3.ZERO:
		return false
	if site_id == frontier_site_id(LanternmouthTerrain.CHUNK_ID):
		return LanternmouthTerrain.is_in_bounds(vp, 140.0)
	var s := site_by_id(site_id)
	if s.is_empty():
		return false
	var sp: Vector3 = s.get("dock_pos", s.get("pos", Vector3.ZERO)) as Vector3
	return Vector2(vp.x - sp.x, vp.z - sp.z).length() <= 210.0

## LB-4: Loads finite goods FROM a remote/Frontier Staging Rack ONTO a docked vessel ("craft" or "skiff") for Archipelago export!
static func load_rack_to_vehicle(save, site_id: String, vehicle: String, res_id: String, amount := 1) -> Dictionary:
	var s := site_by_id(site_id)
	if save == null or s.is_empty():
		return {"ok": false, "reason": "Unknown remote site."}
	if is_frontier_site_id(site_id) and not is_valid_site_id_for_claims(site_id, save.frontier_claims):
		return {"ok": false, "reason": "Claim this Frontier outpost before loading from its Staging Rack."}
	if not (vehicle in ["craft", "skiff"]):
		return {"ok": false, "reason": "Select seaplane or Harbour Skiff to load cargo."}
	if vehicle == "skiff" and save.skiff.is_empty():
		return {"ok": false, "reason": "Harbour Skiff unavailable."}
	if not is_vehicle_at_site(save, vehicle, site_id):
		return {"ok": false, "reason": "%s is not docked at %s — sail or fly it here before loading!" % [vehicle.capitalize(), str(s["short"])]}
	if not (res_id in save.RESOURCES) or amount <= 0:
		return {"ok": false, "reason": "Invalid material."}
	var rk := ensure_rack(save, site_id)
	var r_items: Dictionary = rk["items"]
	var have := int(r_items.get(res_id, 0))
	if have < amount:
		return {"ok": false, "reason": "%s Staging Rack only holds %d %s." % [str(s["short"]), have, res_id.capitalize().replace("_", " ")]}
	var cur_items: Dictionary = save.vehicle_items(vehicle).duplicate()
	var used := 0
	for k in cur_items:
		used += int(cur_items[k])
	if used + amount > VEHICLE_CARGO_CAP:
		return {"ok": false, "reason": "%s cargo hold full (%d/%d)." % [vehicle.capitalize(), used, VEHICLE_CARGO_CAP]}
	var cur_inb: String = save.vehicle_inbound_hub(vehicle)
	var orig := "lanternmouth" if site_id == frontier_site_id(LanternmouthTerrain.CHUNK_ID) else "first_light"
	if not cur_inb.is_empty() and cur_inb != orig:
		return {"ok": false, "reason": "Unload existing %s regional cargo aboard %s before loading from %s." % [cur_inb.capitalize(), vehicle, str(s["short"])]}
	if not debit_rack(save, site_id, {res_id: amount}):
		return {"ok": false, "reason": "Could not debit %s Staging Rack." % str(s["short"])}
	cur_items[res_id] = int(cur_items.get(res_id, 0)) + amount
	var ent: Dictionary = (save.vehicle_cargo.get(vehicle, {}) as Dictionary).duplicate(true)
	if ent.is_empty():
		ent = {
			"lot_id": save.alloc_lot_id(),
			"origin": orig,
			"items": cur_items,
			"inbound_hub": "",
			"inbound_items": {},
			"mark": "%s -> Export" % str(s["short"]),
		}
	else:
		ent["items"] = cur_items
		if str(ent.get("origin", "")).is_empty():
			ent["origin"] = orig
		if str(ent.get("lot_id", "")).is_empty():
			ent["lot_id"] = save.alloc_lot_id()
		if str(ent.get("mark", "")).is_empty():
			ent["mark"] = "%s -> Export" % str(s["short"])
	save.vehicle_cargo[vehicle] = ent
	save.sync_regional_mirror()
	return {
		"ok": true,
		"loaded": {res_id: amount},
		"msg": "Loaded %d %s from %s Staging Rack aboard %s (%d/%d)." % [amount, res_id.capitalize().replace("_", " "), str(s["short"]), vehicle.capitalize(), used + amount, VEHICLE_CARGO_CAP],
	}

## Debits piece cost strictly from a remote site's local Staging Rack (NEVER home warehouse!).
static func debit_rack(save, site_id: String, cost: Dictionary) -> bool:
	var rk := ensure_rack(save, site_id)
	if rk.is_empty():
		return false
	var r_items: Dictionary = rk["items"]
	for k in cost:
		if int(r_items.get(k, 0)) < int(cost[k]):
			return false
	for k in cost:
		var nv := int(r_items[k]) - int(cost[k])
		if nv <= 0:
			r_items.erase(k)
		else:
			r_items[k] = nv
	return true

## Checks whether the remote site's local Staging Rack has enough room for the full refund (zero silent material loss!).
static func can_refund_to_rack(save, site_id: String, refund_map: Dictionary) -> bool:
	var rk := ensure_rack(save, site_id)
	if rk.is_empty():
		return false
	var cap := int(rk.get("cap", RACK_CAP))
	var cur := rack_total_count(save, site_id)
	var need := 0
	for k in refund_map:
		need += maxi(0, int(refund_map[k]))
	return cur + need <= cap

## Refunds deconstructed remote materials back into the remote site's local Staging Rack (respecting cap; excess stays in rack up to cap).
static func refund_to_rack(save, site_id: String, refund_map: Dictionary) -> void:
	var rk := ensure_rack(save, site_id)
	if rk.is_empty():
		return
	var r_items: Dictionary = rk["items"]
	var cap := int(rk.get("cap", RACK_CAP))
	var cur := rack_total_count(save, site_id)
	for k in refund_map:
		var add := mini(int(refund_map[k]), maxi(0, cap - cur))
		if add > 0:
			r_items[str(k)] = int(r_items.get(str(k), 0)) + add
			cur += add

## Marks connected mechanical/structural pieces as COMMISSIONED after a REAL cargo transfer completes!
static func on_real_logistics_delivery(save, link: Dictionary, bay_builder) -> Array[String]:
	if save == null or bay_builder == null:
		return []
	var newly_comm: Array[String] = []
	var seed_pids: Array[String] = []
	for ek in ["from_id", "to_id", "a", "b"]:
		var eid := str(link.get(ek, ""))
		if eid.begins_with("piece:"):
			var pid_s := eid.trim_prefix("piece:")
			if not (pid_s in seed_pids):
				seed_pids.append(pid_s)
	if seed_pids.is_empty():
		return []
	# BFS collect physically adjacent/connected placed pieces within the same assembly cluster (<= 5.2 m)
	var visited: Dictionary = {}
	var q: Array[String] = []
	for spid in seed_pids:
		if not bay_builder.find_piece(spid).is_empty():
			visited[spid] = true
			q.append(spid)
	while not q.is_empty():
		var cid := str(q.pop_front())
		var crec: Dictionary = bay_builder.find_piece(cid)
		if crec.is_empty():
			continue
		var cpos: Vector3 = crec["pos"]
		for other in bay_builder.placed:
			var oid := str(other["id"])
			if visited.has(oid) or str(other.get("state", "complete")) != "complete":
				continue
			if (other["pos"] as Vector3).distance_to(cpos) <= 5.25:
				visited[oid] = true
				q.append(oid)
	for pid in visited:
		if not (pid in save.commissioned_pieces):
			save.commissioned_pieces.append(pid)
			newly_comm.append(pid)
	return newly_comm

static func is_piece_commissioned(save, pid: String) -> bool:
	if save == null or pid.is_empty():
		return false
	return pid in save.commissioned_pieces

static func mark_commissioned(save, pid: String) -> void:
	if save == null or pid.is_empty():
		return
	if not (pid in save.commissioned_pieces):
		save.commissioned_pieces.append(pid)

## Captures a connected cluster of commissioned mechanical/structural pieces into a Reusable Proven Blueprint!
static func capture_proven_blueprint(save, bay_builder, anchor_pid: String, bp_name := "") -> Dictionary:
	if save == null or bay_builder == null:
		return {"ok": false, "reason": "No builder context."}
	var anchor: Dictionary = bay_builder.find_piece(anchor_pid)
	if anchor.is_empty() or str(anchor.get("state", "complete")) != "complete":
		return {"ok": false, "reason": "Stand beside a completed commissioned assembly to capture a Proven Blueprint."}
	# BFS cluster up to MAX_BP_PIECES within 5.25 m neighbor spacing
	var cluster: Array[Dictionary] = [anchor]
	var seen: Dictionary = {anchor_pid: true}
	var head := 0
	var has_commissioned := is_piece_commissioned(save, anchor_pid)
	while head < cluster.size() and cluster.size() < MAX_BP_PIECES:
		var cur: Dictionary = cluster[head]
		head += 1
		var cpos: Vector3 = cur["pos"]
		for other in bay_builder.placed:
			if cluster.size() >= MAX_BP_PIECES:
				break
			var oid := str(other["id"])
			if seen.has(oid) or str(other.get("state", "complete")) != "complete":
				continue
			if (other["pos"] as Vector3).distance_to(cpos) <= 5.25:
				seen[oid] = true
				cluster.append(other)
				if is_piece_commissioned(save, oid):
					has_commissioned = true
	if not has_commissioned:
		return {"ok": false, "reason": "Commission this assembly first by hauling a real load across it before saving a Proven Blueprint."}
	if save.proven_blueprints.size() >= MAX_BLUEPRINTS:
		return {"ok": false, "reason": "Blueprint book full (%d/%d)." % [save.proven_blueprints.size(), MAX_BLUEPRINTS]}
	var orig_pos: Vector3 = anchor["pos"]
	var orig_yaw: float = float(anchor.get("yaw", 0.0))
	var inv_basis := Basis(Vector3.UP, orig_yaw)
	var bp_pieces: Array = []
	var total_cost: Dictionary = {}
	for rec in cluster:
		var kid := str(rec["kit_id"])
		var kp := KitCatalog.get_piece(kid)
		if kp == null:
			continue
		var rel: Vector3 = inv_basis * ((rec["pos"] as Vector3) - orig_pos)
		var ryaw: float = wrapf(float(rec.get("yaw", 0.0)) - orig_yaw, -PI, PI)
		bp_pieces.append({
			"kit_id": kid,
			"rel_pos": [snappedf(rel.x, 0.01), snappedf(rel.y, 0.01), snappedf(rel.z, 0.01)],
			"rel_yaw": snappedf(ryaw, 0.001),
		})
		for ck in kp.cost:
			total_cost[str(ck)] = int(total_cost.get(str(ck), 0)) + int(kp.cost[ck])
	if bp_pieces.is_empty():
		return {"ok": false, "reason": "Empty assembly."}
	var bp_id := "bp_ma_%02d" % (save.proven_blueprints.size() + 1)
	var akp := KitCatalog.get_piece(str(anchor["kit_id"]))
	var title := bp_name if not bp_name.is_empty() else ("%s Assembly (%d pcs)" % [str(akp.display_name) if akp != null else "Mechanical", bp_pieces.size()])
	var entry := {
		"id": bp_id,
		"name": title,
		"commissioned": true,
		"origin_kit_id": str(anchor["kit_id"]),
		"pieces": bp_pieces,
		"total_cost": total_cost,
	}
	save.proven_blueprints.append(entry)
	return {
		"ok": true,
		"blueprint": entry,
		"msg": "Saved Proven Blueprint '%s' (%d pieces, full bill: %s)." % [title, bp_pieces.size(), format_cost(total_cost)],
	}

static func compute_blueprint_cost(bp_pieces: Array) -> Dictionary:
	var tot: Dictionary = {}
	for raw in bp_pieces:
		if not (raw is Dictionary):
			continue
		var kp := KitCatalog.get_piece(str((raw as Dictionary).get("kit_id", "")))
		if kp == null:
			return {}
		for ck in kp.cost:
			tot[str(ck)] = int(tot.get(str(ck), 0)) + int(kp.cost[ck])
	return tot

static func format_cost(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in cost:
		parts.append("%d %s" % [int(cost[k]), str(k).capitalize()])
	return ", ".join(parts) if not parts.is_empty() else "Free"

## Stamps a Proven Blueprint atomically at (origin_pos, origin_yaw), ALWAYS charging 100% of the real material bill
## from home storage (First Light) or local Remote Staging Rack (remote site) — or staking all sites when staged=true!
static func stamp_blueprint(save, bay_builder, bp_id: String, origin_pos: Vector3, origin_yaw: float, staged := false) -> Dictionary:
	if save == null or bay_builder == null:
		return {"ok": false, "reason": "No builder context."}
	var bp := {}
	for b in save.proven_blueprints:
		if str((b as Dictionary).get("id", "")) == bp_id:
			bp = b as Dictionary
			break
	if bp.is_empty():
		return {"ok": false, "reason": "Blueprint not found."}
	if not bool(bp.get("commissioned", false)):
		return {"ok": false, "reason": "Blueprint is not commissioned yet."}
	var bp_pieces: Array = bp.get("pieces", []) as Array
	if bp_pieces.is_empty():
		return {"ok": false, "reason": "Blueprint has no pieces."}
	# Recompute authoritative bill directly from KitCatalog (never trust unverified discount!)
	sync_frontier_sites(save)
	var bill := compute_blueprint_cost(bp_pieces)
	var rsite := site_at_pos(origin_pos)
	var pool: Dictionary = rack_items(save, rsite) if not rsite.is_empty() else save.resources
	if not staged:
		for k in bill:
			if int(pool.get(k, 0)) < int(bill[k]):
				var src_lbl := ("%s Staging Rack" % str(site_by_id(rsite).get("short", rsite))) if not rsite.is_empty() else "First Light stores"
				return {"ok": false, "reason": "Blueprint requires %s in %s." % [format_cost(bill), src_lbl]}
	var basis := Basis(Vector3.UP, -origin_yaw)
	# 3-tier sort: 0 = foundations/pilings/brackets, 1 = decks/walkways/trusses, 2 = mounts/machinery!
	var ordered: Array[Dictionary] = []
	for raw in bp_pieces:
		var d: Dictionary = raw as Dictionary
		var kid := str(d["kit_id"])
		var kp := KitCatalog.get_piece(kid)
		if kp == null:
			return {"ok": false, "reason": "Unknown piece in blueprint: %s" % kid}
		var rp_arr: Array = d["rel_pos"]
		var wpos := origin_pos + basis * Vector3(float(rp_arr[0]), float(rp_arr[1]), float(rp_arr[2]))
		var wyaw := wrapf(origin_yaw + float(d["rel_yaw"]), -PI, PI)
		var prio := 0 if (kp.has_tag("foundation") or kp.has_tag("piling") or kp.has_tag("cliff_bracket")) else (1 if (kp.has_tag("dock") or kp.has_tag("walkway") or kp.has_tag("bridge") or kp.has_tag("stairs") or kp.has_tag("truss_beam")) else 2)
		ordered.append({"kid": kid, "kp": kp, "pos": wpos, "yaw": wyaw, "prio": prio})
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["prio"]) < int(b["prio"]))
	# Dry-run validate every piece's build zone, remote boundary parity, blueprint unlock, collision & civic overlap before mutating anything!
	for item in ordered:
		var kp: Resource = item["kp"]
		var wpos: Vector3 = item["pos"]
		if site_at_pos(wpos) != rsite:
			return {"ok": false, "reason": "Blueprint crosses remote site boundary — keep all pieces inside one site."}
		if bool(kp.get("requires_blueprint")) and not (str(kp.id) in save.unlocked_blueprints):
			return {"ok": false, "reason": "Blueprint piece %s requires unlocked plan." % str(kp.display_name)}
		if not bay_builder.is_in_buildable_zone(wpos, save):
			return {"ok": false, "reason": "Blueprint extends outside buildable zone."}
		if bay_builder._overlaps_placed(kp, wpos):
			return {"ok": false, "reason": "Blueprint overlaps existing piece at %s." % str(kp.display_name)}
		var civic_hit: String = bay_builder._overlaps_civic_structure(kp, wpos, save)
		if not civic_hit.is_empty():
			return {"ok": false, "reason": "Blueprint overlaps %s." % civic_hit}
	# Validate first anchor piece has genuine ground/cliff/deck support (rest mount onto foundation or ground)
	var first_item: Dictionary = ordered[0]
	var sup0: Dictionary = bay_builder.evaluate_structural_support(first_item["kp"] as Resource, first_item["pos"] as Vector3, float(first_item["yaw"]), save)
	if not bool(sup0.get("ok", false)):
		return {"ok": false, "reason": "Blueprint anchor unsupported: %s" % str(sup0.get("reason", "needs ground/pier support"))}
	# Spawn atomically: if any subsequent piece fails structural support, roll back all spawned pieces cleanly!
	var created: Array[Dictionary] = []
	for item in ordered:
		var rec: Dictionary
		if staged:
			rec = bay_builder.stake_site(str(item["kid"]), item["pos"] as Vector3, float(item["yaw"]), save, true)
		else:
			rec = bay_builder.place_piece(str(item["kid"]), item["pos"] as Vector3, float(item["yaw"]), false, save)
		if rec.is_empty():
			# Atomic rollback!
			for ci in range(created.size() - 1, -1, -1):
				bay_builder.deconstruct_piece(str(created[ci]["id"]), save, not staged, true)
			return {"ok": false, "reason": "Blueprint piece %s failed structural placement — rolled back cleanly." % str((item["kp"] as Resource).display_name)}
		created.append(rec)
	return {
		"ok": true,
		"created": created,
		"staged": staged,
		"cost": {} if staged else bill,
		"msg": "%s Proven Blueprint '%s' (%d pieces%s)." % ["Staked" if staged else "Built", str(bp["name"]), created.size(), "" if staged else (" · paid " + format_cost(bill))],
	}

func _build_remote_sites() -> void:
	for c in get_children():
		c.queue_free()
	_site_visuals.clear()
	var crate_mesh := BoxMesh.new()
	crate_mesh.size = Vector3(0.58, 0.44, 0.58)
	var crate_wood := StandardMaterial3D.new()
	crate_wood.albedo_color = Color("#be8c52")
	crate_wood.roughness = 0.84
	var crate_iron := StandardMaterial3D.new()
	crate_iron.albedo_color = Color("#5d6a75")
	crate_iron.roughness = 0.58
	crate_iron.metallic = 0.35
	var deposit_rock := StandardMaterial3D.new()
	deposit_rock.albedo_color = Color("#4d5359")
	deposit_rock.roughness = 0.88
	var deposit_brass := StandardMaterial3D.new()
	deposit_brass.albedo_color = Palette.BRASS_BRIGHT
	deposit_brass.roughness = 0.36
	deposit_brass.metallic = 0.65

	for s in REMOTE_SITES:
		var sid := str(s["id"])
		var sp: Vector3 = s["pos"]
		var half: Vector2 = s["pad_half"]
		var root := Node3D.new()
		root.name = "RemoteEngSite_" + sid
		add_child(root)

		# Solid basalt rock terrace plateau extending cleanly into sea/cliff below (zero floating slab, cleared basalt pad without bush clipping!)
		TerrainStamp.build_plateau(root, Vector3.ZERO, str(s["name"]), Vector3(sp.x, 0.0, sp.z), half, sp.y, null, s["biome_color"] as Color, false, false)
		# Walkable solid deck collider matching the plateau top
		var pad_sh := BoxShape3D.new()
		pad_sh.size = Vector3(half.x * 2.0, 1.2, half.y * 2.0)
		Contact.solid(root, pad_sh, Vector3(sp.x, sp.y - 0.60, sp.z))

		# Grounded Remote Staging Rack GLB
		var rpos := rack_world_pos(sid)
		var rack_holder := Node3D.new()
		rack_holder.name = "StagingRackHolder"
		rack_holder.position = rpos
		root.add_child(rack_holder)
		var rack_glb := KitVisuals.build_hero_prop("remote_staging_rack")
		if rack_glb != null:
			rack_holder.add_child(rack_glb)
		var rack_sh := BoxShape3D.new()
		rack_sh.size = Vector3(3.0, 1.3, 2.2)
		Contact.solid(rack_holder, rack_sh, Vector3(0.0, 0.65, 0.0))

		# 12 physical stacked crate meshes inside the Staging Rack reflecting real staged count
		var crates: Array[MeshInstance3D] = []
		for ci in 12:
			var mi := MeshInstance3D.new()
			mi.mesh = crate_mesh
			mi.material_override = crate_wood if (ci % 2 == 0) else crate_iron
			var layer := ci / 6
			var slot := ci % 6
			var cx := -0.95 + float(slot % 3) * 0.92
			var cz := -0.42 + float(slot / 3) * 0.84
			mi.position = Vector3(cx, 0.46 + float(layer) * 0.46, cz)
			mi.visible = false
			rack_holder.add_child(mi)
			crates.append(mi)

		var lbl := WorldSign.new()
		lbl.name = "RackLabel"
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 22
		lbl.pixel_size = 0.0075
		lbl.modulate = Color("#ffd98a")
		lbl.outline_modulate = Color("#1b1612")
		lbl.outline_size = 7
		lbl.position = Vector3(0.0, 4.35, 0.0)
		lbl.text = "%s STAGING RACK\n0/%d staged · Fly materials [F]" % [str(s["short"]), RACK_CAP]
		rack_holder.add_child(lbl)
		var work_lamp := OmniLight3D.new()
		work_lamp.light_color = Palette.AMBER_GLOW
		work_lamp.light_energy = 2.4
		work_lamp.omni_range = 16.0
		work_lamp.position = Vector3(-1.45, 3.25, -1.05)
		rack_holder.add_child(work_lamp)

		# Finite Remote Headland Salvage/Ore Deposit boulder + bollard (feeds cableways back home!)
		var dpos := deposit_world_pos(sid)
		var dep_holder := Node3D.new()
		dep_holder.name = "RemoteDeposit"
		dep_holder.position = dpos
		root.add_child(dep_holder)
		for bi in 3:
			var bm := MeshInstance3D.new()
			var bshape := BoxMesh.new()
			bshape.size = Vector3(1.5 - float(bi) * 0.24, 1.05 - float(bi) * 0.14, 1.35 - float(bi) * 0.18)
			bm.mesh = bshape
			bm.material_override = deposit_rock
			bm.position = Vector3(-0.4 + float(bi) * 0.55, bshape.size.y * 0.5, -0.25 + float(bi % 2) * 0.5)
			bm.rotation.y = float(bi) * 0.65
			dep_holder.add_child(bm)
		var vein := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.65, 0.42, 0.65)
		vein.mesh = vm
		vein.material_override = deposit_brass
		vein.position = Vector3(0.0, 1.05, 0.0)
		dep_holder.add_child(vein)
		var dep_lbl := WorldSign.new()
		dep_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dep_lbl.font_size = 20
		dep_lbl.pixel_size = 0.0068
		dep_lbl.modulate = Color("#98f0d0")
		dep_lbl.outline_modulate = Color("#181512")
		dep_lbl.outline_size = 6
		dep_lbl.position = Vector3(0.0, 2.35, 0.0)
		dep_lbl.text = "%s\nRig cable [R] or harvest [F]" % str(s["deposit_label"])
		dep_holder.add_child(dep_lbl)

		if _npr != null:
			_npr.convert_subtree(root)
		_site_visuals[sid] = {
			"root": root,
			"rack_pos": rpos,
			"crates": crates,
			"label": lbl,
			"deposit_label": dep_lbl,
		}

func sync_from_save(save) -> void:
	if save == null:
		return
	for s in REMOTE_SITES:
		var sid := str(s["id"])
		if not _site_visuals.has(sid):
			continue
		var vis: Dictionary = _site_visuals[sid]
		var items := rack_items(save, sid)
		var tot := rack_total_count(save, sid)
		var crates: Array = vis["crates"]
		var show_n := mini(crates.size(), ceili(float(tot) * 0.5)) if tot > 0 else 0
		for ci in crates.size():
			(crates[ci] as MeshInstance3D).visible = (ci < show_n)
		var lbl := vis["label"] as Label3D
		if lbl != null:
			if tot > 0:
				var parts: Array[String] = []
				for k in items:
					if int(items[k]) > 0:
						parts.append("%d %s" % [int(items[k]), str(k).substr(0, 2).to_upper()])
				lbl.text = "%s STAGING RACK (%d/%d)\n%s" % [str(s["short"]), tot, RACK_CAP, " · ".join(parts)]
				(lbl as WorldSign).set_sign_color(Color("#7ff5c8"))
			else:
				lbl.text = "%s STAGING RACK (0/%d)\nFly & unload materials [F]" % [str(s["short"]), RACK_CAP]
				(lbl as WorldSign).set_sign_color(Color("#ffd98a"))
		var dep_lbl := vis["deposit_label"] as Label3D
		if dep_lbl != null:
			var left := deposit_charges_left(save, sid)
			dep_lbl.text = "%s (%d left)\nRig cable [R] or harvest [F]" % [str(s["deposit_label"]), left] if left > 0 else "%s (Depleted)" % str(s["deposit_label"])
