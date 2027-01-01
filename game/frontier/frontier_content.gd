extends Node3D
## Sprint W3 · Procedural Frontier Gameplay Content.
## Attaches interactive POIs to streamed ProcgenFrontier chunks beyond the Storm Wall:
##   - "wreck": Rare Abyssal Shipwrecks (+4 Brass, +2 Caldera Silk, +2 Volcanic Ore)
##   - "haven": Defended Corsair Pirate Havens (airborne intercept / guns [Ctrl] -> +Brass/Scrap/Fittings)
##   - "outpost": Claimable Frontier Islands (3 Planks, 2 Fittings, 2 Brass -> ongoing regional supply drops)

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const Biomes = preload("res://game/biomes.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const Contact = preload("res://game/shore_contact.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const OUTPOST_CLAIM_COST := {"planks": 3, "fittings": 2, "brass": 2}
const FRONTIER_CONVOY_INTERVAL := 12.0
const BASE_SHIFT_CONVOY_STOCK := 6
const MAX_SHIFT_CONVOY_STOCK := 24
const FRONTIER_LEVEL_NAMES := ["Frontier Camp", "Working Landing", "Industrial Hold", "Frontier Sky-Port"]
const FRONTIER_TRADE_MULTS := [1.00, 1.25, 1.50, 1.75]
const FRONTIER_PIECE_MATCH_RADIUS := 135.0
const FRONTIER_HAVEN_SCAN_CHUNKS := 2

static func level_name(level: int) -> String:
	return str(FRONTIER_LEVEL_NAMES[clampi(level, 0, FRONTIER_LEVEL_NAMES.size() - 1)])

static func frontier_trade_multiplier(level: int) -> float:
	return float(FRONTIER_TRADE_MULTS[clampi(level, 0, FRONTIER_TRADE_MULTS.size() - 1)])

static func piece_matches_frontier_chunk(pos: Vector3, chunk_id: String) -> bool:
	if chunk_id.is_empty():
		return false
	if chunk_id == LanternmouthTerrain.CHUNK_ID:
		return LanternmouthTerrain.is_in_bounds(pos, 40.0)
	var spec := ProcgenFrontier.describe_chunk_id(chunk_id)
	if spec.is_empty():
		return false
	var mrad := float(spec.get("match_radius", FRONTIER_PIECE_MATCH_RADIUS))
	var dp: Vector3 = spec["dock_pos"]
	if Vector2(pos.x - dp.x, pos.z - dp.z).length() <= mrad:
		return true
	var cp: Vector3 = ProcgenFrontier.crown_surface(spec).get("pos", spec["island_pos"] as Vector3)
	return Vector2(pos.x - cp.x, pos.z - cp.z).length() <= mrad

static func has_complete_frontier_mast(chunk_id: String, bay_builder) -> bool:
	if bay_builder == null or chunk_id.is_empty():
		return false
	for p in bay_builder.pieces_with_tag("airship_mast"):
		if str(p.get("state", "complete")) == "complete" and piece_matches_frontier_chunk(p["pos"] as Vector3, chunk_id):
			return true
	return false

static func count_frontier_pieces(chunk_id: String, bay_builder) -> int:
	if bay_builder == null or chunk_id.is_empty():
		return 0
	var n := 0
	for p in bay_builder.placed:
		if str(p.get("state", "complete")) == "complete" and piece_matches_frontier_chunk(p["pos"] as Vector3, chunk_id):
			n += 1
	return n

static func reconcile_frontier_masts(save, bay_builder) -> void:
	if save == null or bay_builder == null or not (save.frontier_claims is Array):
		return
	for raw_cid in save.frontier_claims:
		var cid := str(raw_cid)
		if not bool(ProcgenFrontier.parse_chunk_id(cid).get("ok", false)):
			continue
		var rec := ensure_settlement(save, cid)
		if not rec.is_empty():
			rec["mast_built"] = has_complete_frontier_mast(cid, bay_builder)

## FM-3: Deterministic scan for uncleared Corsair Pirate Havens within Chebyshev <= 2 chunks of a claimed Frontier Hold.
static func nearby_uncleared_havens(chunk_id: String, save) -> Array[String]:
	var out: Array[String] = []
	var parsed := ProcgenFrontier.parse_chunk_id(chunk_id)
	if not bool(parsed.get("ok", false)):
		return out
	var cx := int(parsed["cx"])
	var cz := int(parsed["cz"])
	var cleared: Array = save.frontier_havens_cleared if (save != null and save.frontier_havens_cleared is Array) else []
	for dz in range(-FRONTIER_HAVEN_SCAN_CHUNKS, FRONTIER_HAVEN_SCAN_CHUNKS + 1):
		for dx in range(-FRONTIER_HAVEN_SCAN_CHUNKS, FRONTIER_HAVEN_SCAN_CHUNKS + 1):
			if dx == 0 and dz == 0:
				continue
			var nx := cx + dx
			var nz := cz + dz
			if not ProcgenFrontier.is_frontier_chunk(nx, nz):
				continue
			var nspec := ProcgenFrontier.describe_chunk(nx, nz)
			if str(nspec.get("poi", "")) == "haven":
				var hid := str(nspec["id"])
				if not (hid in cleared):
					out.append(hid)
	return out

static func hud_summary(save) -> Dictionary:
	var count := 0
	var max_lvl := 0
	var masts := 0
	var blockaded := 0
	var charters := 0
	if save != null and save.frontier_state is Dictionary:
		var fs: Dictionary = save.frontier_state as Dictionary
		charters = int(fs.get("frontier_charters_completed", 0))
		var sets: Dictionary = fs.get("settlements", {}) as Dictionary
		for cid in sets:
			if not (str(cid) in save.frontier_claims):
				continue
			var rec: Dictionary = sets[cid] as Dictionary
			count += 1
			max_lvl = maxi(max_lvl, int(rec.get("level", 0)))
			if bool(rec.get("mast_built", false)):
				masts += 1
			if bool(rec.get("raid_blockaded", false)):
				blockaded += 1
	return {
		"count": count,
		"max_level": max_lvl,
		"masts": masts,
		"blockaded": blockaded,
		"charters": charters,
	}

static func empty_frontier_state() -> Dictionary:
	return {
		"settlements": {},
		"pioneer_crew": [],
		"frontier_charters_completed": 0,
	}

static func compute_settlement_level(rec: Dictionary) -> int:
	var served := int(rec.get("served_shifts", 0))
	var ft := int(rec.get("freight_tons", 0))
	var cm := int(rec.get("commutes", 0))
	if served >= 3 and ft >= 16 and cm >= 6:
		return 3
	if served >= 2 and ft >= 8:
		return 2
	if served >= 1 and ft >= 3:
		return 1
	return 0

static func ensure_save_state(save) -> Dictionary:
	if save == null:
		return empty_frontier_state()
	if not (save.frontier_state is Dictionary) or (save.frontier_state as Dictionary).is_empty():
		save.frontier_state = empty_frontier_state()
	var fs: Dictionary = save.frontier_state
	if not (fs.get("settlements") is Dictionary):
		fs["settlements"] = {}
	if not (fs.get("pioneer_crew") is Array):
		fs["pioneer_crew"] = []
	if not fs.has("frontier_charters_completed"):
		fs["frontier_charters_completed"] = 0
	return fs

static func ensure_settlement(save, chunk_id: String) -> Dictionary:
	if save == null or chunk_id.is_empty():
		return {}
	var fs := ensure_save_state(save)
	var sets: Dictionary = fs["settlements"]
	if not sets.has(chunk_id) or not (sets[chunk_id] is Dictionary):
		var spec := ProcgenFrontier.describe_chunk_id(chunk_id)
		if spec.is_empty():
			return {}
		var dp: Vector3 = spec["dock_pos"]
		var cr := ProcgenFrontier.crown_surface(spec)
		var cp: Vector3 = cr.get("pos", (spec["island_pos"] as Vector3) + Vector3(0.0, float(spec.get("island_height", 32.0)), 0.0))
		var sid := BayEngineering.frontier_site_id(chunk_id)
		var spent0 := 0
		if save.staging_racks is Dictionary and save.staging_racks.has(sid):
			spent0 = clampi(int((save.staging_racks[sid] as Dictionary).get("deposit_spent", 0)), 0, 14)
		sets[chunk_id] = {
			"biome_id": str(spec["biome_id"]),
			"dock_pos": [dp.x, dp.y, dp.z],
			"crown_pos": [cp.x, cp.y, cp.z],
			"level": 0,
			"served_shifts": 0,
			"freight_tons": 0,
			"commutes": 0,
			"convoy_stock": BASE_SHIFT_CONVOY_STOCK,
			"vein_charges": maxi(0, 14 - spent0),
			"raid_blockaded": false,
			"mast_built": false,
			"last_served_shift": -1,
		}
	return sets[chunk_id] as Dictionary

static func restock_shift_frontier(save) -> void:
	if save == null or not (save.frontier_claims is Array) or save.frontier_claims.is_empty():
		return
	BayEngineering.sync_frontier_sites(save)
	for raw_cid in save.frontier_claims:
		var cid := str(raw_cid)
		var rec := ensure_settlement(save, cid)
		if rec.is_empty():
			continue
		if bool(rec.get("raid_blockaded", false)):
			continue
		var lvl := clampi(compute_settlement_level(rec), 0, 3)
		rec["level"] = lvl
		rec["convoy_stock"] = mini(MAX_SHIFT_CONVOY_STOCK, BASE_SHIFT_CONVOY_STOCK + lvl * 2)
		var max_v := mini(24, 14 + lvl * 3)
		rec["vein_charges"] = max_v
		var sid := BayEngineering.frontier_site_id(cid)
		if save.staging_racks is Dictionary and save.staging_racks.has(sid):
			(save.staging_racks[sid] as Dictionary)["deposit_spent"] = 0
		if cid == LanternmouthTerrain.CHUNK_ID:
			LanternmouthController.restock_shift_deposits(save)

## FM-2 / FM-3: Records real Frontier freight deliveries (funicular / cableway / airship) keeping shift, level & vein charges locked!
static func record_frontier_freight(save, chunk_id: String, tons := 1) -> void:
	if save == null or chunk_id.is_empty() or tons <= 0:
		return
	var rec := ensure_settlement(save, chunk_id)
	if rec.is_empty():
		return
	var cur_sh := maxi(0, int(save.shift_index))
	var last_sh := int(rec.get("last_served_shift", -1))
	if last_sh < cur_sh:
		rec["last_served_shift"] = cur_sh
		rec["served_shifts"] = mini(cur_sh + 1, int(rec.get("served_shifts", 0)) + 1)
	rec["freight_tons"] = mini(99999, int(rec.get("freight_tons", 0)) + tons)
	rec["level"] = clampi(compute_settlement_level(rec), 0, 3)
	rec["vein_charges"] = BayEngineering.deposit_charges_left(save, BayEngineering.frontier_site_id(chunk_id))

## FM-2 / FM-3: Records real completed Frontier Skycar commuter crossings keeping shift, level & vein charges locked!
static func record_frontier_commute(save, chunk_id: String, trips := 1) -> void:
	if save == null or chunk_id.is_empty() or trips <= 0:
		return
	var rec := ensure_settlement(save, chunk_id)
	if rec.is_empty():
		return
	var cur_sh := maxi(0, int(save.shift_index))
	var last_sh := int(rec.get("last_served_shift", -1))
	if last_sh < cur_sh:
		rec["last_served_shift"] = cur_sh
		rec["served_shifts"] = mini(cur_sh + 1, int(rec.get("served_shifts", 0)) + 1)
	rec["commutes"] = mini(99999, int(rec.get("commutes", 0)) + trips)
	rec["level"] = clampi(compute_settlement_level(rec), 0, 3)
	rec["vein_charges"] = BayEngineering.deposit_charges_left(save, BayEngineering.frontier_site_id(chunk_id))

## FM-2: Registers an existing resident in save.frontier_state.pioneer_crew (unique, never clones).
static func add_pioneer_crew(save, resident_id: String) -> bool:
	if save == null or resident_id.is_empty():
		return false
	var found := false
	for r_raw in save.residents:
		if r_raw is Dictionary and str((r_raw as Dictionary).get("id", "")) == resident_id:
			found = true
			break
	if not found:
		return false
	var fs := ensure_save_state(save)
	var pc: Array = fs["pioneer_crew"]
	if not (resident_id in pc):
		pc.append(resident_id)
	return true

static func _find_rotor_recursive(node: Node, rotor_name: String) -> Node3D:
	if node == null:
		return null
	if node is Node3D and node.name == rotor_name:
		return node as Node3D
	for c in node.get_children():
		var found := _find_rotor_recursive(c, rotor_name)
		if found != null:
			return found
	return null

var _pois: Dictionary = {}  ## chunk_id -> {id, kind, pos, node, ...}
var _save = null
var _convoy_timer := 0.0
var convoy_deliveries := 0
var last_event_msg := ""
var _steam_mat: ShaderMaterial

func _std(col: Color, rough := 0.78, metal := 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _emissive(col: Color, energy := 1.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _ensure_steam_mat() -> ShaderMaterial:
	if _steam_mat == null:
		_steam_mat = ShaderMaterial.new()
		_steam_mat.shader = STEAM_PUFF_SHADER
		_steam_mat.render_priority = 1
	return _steam_mat

func _tint_corsair_gannet(node: Node, iron_m: Material, crim_m: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null:
					if sm.resource_name == "SailclothCream":
						mi.set_surface_override_material(si, iron_m)
					elif sm.resource_name == "HandPaintedVermilion":
						mi.set_surface_override_material(si, crim_m)
	for c in node.get_children():
		_tint_corsair_gannet(c, iron_m, crim_m)

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _steam_mat != null:
		_steam_mat.set_shader_parameter("daylight", day)
		_steam_mat.set_shader_parameter("golden", gold)
		_steam_mat.set_shader_parameter("twilight", twi)

## Callback invoked synchronously inside ProcgenFrontier._load_chunk(key).
func build_chunk_poi(chunk_root: Node3D, spec: Dictionary) -> Dictionary:
	var cid := str(spec.get("id", ""))
	var kind := str(spec.get("poi", "none"))
	if kind == "none" or cid.is_empty():
		return {}
	var dock_p: Vector3 = spec["dock_pos"]
	var isle_p: Vector3 = spec["island_pos"]
	var out_dir := Vector3(dock_p.x - isle_p.x, 0.0, dock_p.z - isle_p.z).normalized()
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3.FORWARD

	var poi_node := Node3D.new()
	poi_node.name = "FrontierPOI_" + kind
	chunk_root.add_child(poi_node)
	var meta := {"id": cid, "kind": kind, "node": poi_node}

	if kind == "wreck":
		var wpos: Vector3 = dock_p * Vector3(1, 0, 1) + out_dir * 42.0 + Vector3(0.0, 0.2, 0.0)
		poi_node.position = wpos
		var timber_m := _std(Color("#543d2b"), 0.90)
		var brass_m := _std(Palette.BRASS_BRIGHT, 0.32, 0.7)
		var looted: bool = _save != null and _save.frontier_wrecks_looted.has(cid)
		var buoy_m := _std(Color("#445058"), 0.8) if looted else _emissive(Color("#54f0c8"), 2.1)

		# Tilted sunken hull ribs jutting out of open surf + sculpted coral-brass radial engine relic & abyssal vent steam!
		for ri in 5:
			var rib := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.85, 7.2, 1.1)
			rib.mesh = bm
			rib.material_override = timber_m
			rib.position = Vector3(-6.0 + float(ri) * 3.0, 1.4, sin(float(ri)) * 1.2)
			rib.rotation = Vector3(0.28, 0.2 * ri, -0.35)
			poi_node.add_child(rib)
		var turbine := Node3D.new()
		turbine.name = "AbyssalRelicMount"
		turbine.position = Vector3(0.0, 0.35, 0.0)
		turbine.visible = not looted
		poi_node.add_child(turbine)
		var relic_glb := KitVisuals.build_hero_prop("wreck_relic_engine")
		if relic_glb != null:
			relic_glb.name = "AbyssalRelicEngineGLB"
			relic_glb.scale = Vector3.ONE * 1.55
			relic_glb.rotation = Vector3(0.20, 0.45, -0.15)
			turbine.add_child(relic_glb)
		else:
			var fb_t := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 1.4; tm.bottom_radius = 1.8; tm.height = 3.2; tm.radial_segments = 10
			fb_t.mesh = tm
			fb_t.material_override = brass_m
			fb_t.position = Vector3(0, 1.6, 0)
			fb_t.rotation = Vector3(0.3, 0.2, 0.4)
			turbine.add_child(fb_t)
		var vsteam := GPUParticles3D.new()
		vsteam.name = "AbyssalWreckSteam"
		vsteam.position = Vector3(-1.8, 1.8, 1.2)
		vsteam.amount = 24
		vsteam.lifetime = 5.0
		vsteam.preprocess = 3.0
		vsteam.emitting = true
		vsteam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vsteam.visibility_aabb = AABB(Vector3(-12.0, -2.0, -12.0), Vector3(24.0, 26.0, 24.0))
		var vproc := ParticleProcessMaterial.new()
		vproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		vproc.emission_sphere_radius = 1.2
		vproc.direction = Vector3(0.2, 1.0, -0.1).normalized()
		vproc.spread = 22.0
		vproc.initial_velocity_min = 1.8
		vproc.initial_velocity_max = 3.2
		vproc.gravity = Vector3(0.25, 0.3, -0.15)
		var vgrad := Gradient.new()
		vgrad.set_color(0, Color(0.76, 0.96, 0.94, 0.0))
		vgrad.add_point(0.20, Color(0.80, 0.96, 0.94, 0.70))
		vgrad.set_color(1, Color(0.95, 0.96, 0.96, 0.0))
		var vgt := GradientTexture1D.new()
		vgt.gradient = vgrad
		vproc.color_ramp = vgt
		vsteam.process_material = vproc
		var vq := QuadMesh.new()
		vq.size = Vector2(3.6, 3.6)
		vq.material = _ensure_steam_mat()
		vsteam.draw_pass_1 = vq
		poi_node.add_child(vsteam)
		var buoy := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(1.1, 2.2, 1.1)
		buoy.mesh = lm
		buoy.material_override = buoy_m
		buoy.position = Vector3(3.4, 4.2, -1.8)
		poi_node.add_child(buoy)

		meta["pos"] = wpos
		meta["looted"] = looted
		meta["turbine"] = turbine
		meta["buoy"] = buoy

	elif kind == "haven":
		var hpos: Vector3 = dock_p * Vector3(1, 0, 1) + out_dir * 26.0 + Vector3(0.0, 1.0, 0.0)
		poi_node.position = hpos
		var cleared: bool = _save != null and _save.frontier_havens_cleared.has(cid)
		var iron_m := _std(Color("#2b282e"), 0.55, 0.5)
		var crim_m := _std(Color("#b8352a"), 0.65, 0.12)
		var red_m := _std(Color("#543030"), 0.85) if cleared else _emissive(Color("#ff4733"), 2.2)

		var fort_root := Node3D.new()
		fort_root.name = "FrontierHavenFortGLB"
		poi_node.add_child(fort_root)
		var base_b := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(9.4, 2.4, 9.4)
		base_b.mesh = bbm
		base_b.material_override = iron_m
		base_b.position = Vector3(0, 0.8, 0)
		fort_root.add_child(base_b)
		for px in [-4.0, 4.0]:
			for pz in [-4.0, 4.0]:
				var pil := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.55; pm.bottom_radius = 0.72; pm.height = 7.0; pm.radial_segments = 8
				pil.mesh = pm
				pil.material_override = iron_m
				pil.position = Vector3(px, -2.8, pz)
				fort_root.add_child(pil)
		var h_turret := KitVisuals.build_piece_node("flak_turret_dock", false)
		h_turret.position = Vector3(-2.1, 2.1, -1.8)
		fort_root.add_child(h_turret)
		var h_shack := KitVisuals.build_piece_node("watch_lantern_shack", false)
		h_shack.position = Vector3(2.0, 2.1, 1.4)
		fort_root.add_child(h_shack)
		var h_gunboat := KitVisuals.build_hero_prop("corsair_gunboat")
		if h_gunboat != null:
			h_gunboat.name = "HavenDockedGunboatGLB"
			h_gunboat.position = Vector3(-9.5, -0.8, 4.0)
			h_gunboat.rotation.y = 0.72
			fort_root.add_child(h_gunboat)
		var beacon := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.84, 1.08, 0.84)
		beacon.mesh = lbm
		beacon.material_override = red_m
		beacon.position = Vector3(2.0, 6.85, 1.4)
		poi_node.add_child(beacon)

		var raider := Node3D.new()
		raider.visible = not cleared
		poi_node.add_child(raider)
		var r_props: Array[Node3D] = []
		var gannet := BayFleet.load_craft_model("gannet", r_props)
		if gannet != null and gannet.get_child_count() > 0:
			gannet.name = "FrontierCorsairGannetGLB"
			gannet.scale = Vector3.ONE * 1.15
			_tint_corsair_gannet(gannet, iron_m, crim_m)
			raider.add_child(gannet)
		else:
			var wing := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(12.5, 0.35, 2.4)
			wing.mesh = wm
			wing.material_override = crim_m
			raider.add_child(wing)
			var fuse := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(1.8, 1.4, 7.6)
			fuse.mesh = fm
			fuse.material_override = iron_m
			raider.add_child(fuse)

		meta["pos"] = hpos
		meta["cleared"] = cleared
		meta["hp"] = 0.0 if cleared else 80.0
		meta["beacon"] = beacon
		meta["raider"] = raider
		meta["raider_props"] = r_props
		meta["warned"] = false

	elif kind == "outpost":
		var opos: Vector3 = dock_p * Vector3(1, 0, 1) + Vector3(0.0, 1.15, 0.0)
		poi_node.position = opos
		var claimed: bool = _save != null and _save.frontier_claims.has(cid)
		var iron_m := _std(Color("#343c44"), 0.55, 0.5)
		var aqua_m := _emissive(Color("#5ce8d4"), 1.6)

		var is_handcrafted := bool(spec.get("handcrafted", false))
		var stake := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.25; sm.bottom_radius = 0.35; sm.height = 5.5
		stake.mesh = sm
		stake.material_override = iron_m
		stake.position = Vector3(0, 2.75, 0)
		stake.visible = (not claimed) and (not is_handcrafted)
		poi_node.add_child(stake)
		var smark := MeshInstance3D.new()
		var smb := BoxMesh.new()
		smb.size = Vector3(0.85, 0.95, 0.85)
		smark.mesh = smb
		smark.material_override = aqua_m
		smark.position = Vector3(0, 5.8, 0)
		smark.visible = (not claimed) and (not is_handcrafted)
		poi_node.add_child(smark)
		meta["handcrafted"] = is_handcrafted

		var derrick := Node3D.new()
		derrick.name = "FrontierOutpostBeaconGLB"
		derrick.visible = claimed
		poi_node.add_child(derrick)
		var bcn := KitVisuals.build_piece_node("outpost_beacon", false)
		bcn.scale = Vector3.ONE * 1.35
		derrick.add_child(bcn)
		if not is_handcrafted:
			var pier := KitVisuals.build_piece_node("covered_pier", false)
			pier.position = Vector3(4.2, 0.0, 0.0)
			derrick.add_child(pier)

		# FM-1: Grounded Frontier Staging Rack + 12 physical crates + Survey Pylon (Rotor_Anemometer) + Crown Vein!
		var fspec := BayEngineering.build_frontier_site_spec(cid)
		var fsid := BayEngineering.frontier_site_id(cid)
		var rack_holder := Node3D.new()
		rack_holder.name = "FrontierStagingRackHolder"
		var r_world: Vector3 = (fspec["pos"] as Vector3) + (fspec["rack_offset"] as Vector3) if not fspec.is_empty() else (opos + Vector3(-7.0, 0.0, 2.5))
		rack_holder.position = r_world - opos
		rack_holder.visible = claimed
		poi_node.add_child(rack_holder)
		var rack_glb := KitVisuals.build_hero_prop("remote_staging_rack")
		if rack_glb != null:
			rack_holder.add_child(rack_glb)
		var rack_sh := BoxShape3D.new()
		rack_sh.size = Vector3(3.0, 1.3, 2.2)
		var rack_body: StaticBody3D = Contact.solid(rack_holder, rack_sh, Vector3(0.0, 0.65, 0.0))
		var rack_col_shape: CollisionShape3D = null
		if rack_body != null:
			for rc in rack_body.get_children():
				if rc is CollisionShape3D:
					rack_col_shape = rc as CollisionShape3D
					rack_col_shape.disabled = not claimed
					break
		var crate_mesh := BoxMesh.new()
		crate_mesh.size = Vector3(0.58, 0.44, 0.58)
		var crate_wood := _std(Color("#be8c52"), 0.84, 0.0)
		var crate_iron := _std(Color("#5d6a75"), 0.58, 0.35)
		var crates: Array[MeshInstance3D] = []
		for ci in 12:
			var mi := MeshInstance3D.new()
			mi.mesh = crate_mesh
			mi.material_override = crate_wood if (ci % 2 == 0) else crate_iron
			var layer := ci / 6
			var slot := ci % 6
			mi.position = Vector3(-0.95 + float(slot % 3) * 0.92, 0.46 + float(layer) * 0.46, -0.42 + float(slot / 3) * 0.84)
			mi.visible = false
			rack_holder.add_child(mi)
			crates.append(mi)
		var rack_lbl := WorldSign.new()
		rack_lbl.name = "FrontierRackLabel"
		rack_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		rack_lbl.font_size = 22
		rack_lbl.pixel_size = 0.0075
		rack_lbl.modulate = Color("#ffd98a")
		rack_lbl.outline_modulate = Color("#1b1612")
		rack_lbl.outline_size = 7
		rack_lbl.position = Vector3(0.0, 4.35, 0.0)
		rack_lbl.text = "%s STAGING RACK (0/%d)\nFly & unload materials [F]" % [str(fspec.get("short", cid)), BayEngineering.RACK_CAP]
		rack_holder.add_child(rack_lbl)
		var rack_lamp := OmniLight3D.new()
		rack_lamp.light_color = Palette.AMBER_GLOW
		rack_lamp.light_energy = 2.4
		rack_lamp.omni_range = 16.0
		rack_lamp.position = Vector3(-1.45, 3.25, -1.05)
		rack_holder.add_child(rack_lamp)

		# FM-1 Survey Pylon GLB beside Frontier dock in island-local basis (clear of Rack label sightline!)
		var side_loc := Vector3(-out_dir.z, 0.0, out_dir.x)
		var survey_holder := Node3D.new()
		survey_holder.name = "FrontierSurveyPylonHolder"
		var sv_off := -side_loc * 11.4 - out_dir * 2.2
		if is_handcrafted and cid == LanternmouthTerrain.CHUNK_ID:
			var sv_w := LanternmouthTerrain.local_to_world(Vector3(78.0, 0.0, -126.0))
			sv_w.y = LanternmouthTerrain.raw_floor_at(sv_w)
			sv_off = sv_w - opos
		survey_holder.position = sv_off
		survey_holder.visible = claimed
		poi_node.add_child(survey_holder)
		var survey_glb := KitVisuals.build_hero_prop("fm_frontier_survey_pylon")
		var anem_rotor: Node3D = null
		if survey_glb != null:
			survey_holder.add_child(survey_glb)
			anem_rotor = _find_rotor_recursive(survey_glb, "Rotor_Anemometer")

		# FM-1 Finite Crown Vein boulder + brass ore seam on the high Frontier Crown!
		var dep_holder := Node3D.new()
		dep_holder.name = "FrontierCrownDeposit"
		var d_world: Vector3 = (fspec["pos"] as Vector3) + (fspec["deposit_offset"] as Vector3) if not fspec.is_empty() else (opos + Vector3(0.0, 28.0, -32.0))
		dep_holder.position = d_world - opos
		dep_holder.visible = claimed
		poi_node.add_child(dep_holder)
		var dep_rock_m := _std(Color("#4d5359"), 0.88, 0.04)
		var dep_brass_m := _std(Palette.BRASS_BRIGHT, 0.36, 0.65)
		for bi in 3:
			var bm := MeshInstance3D.new()
			var bshape := BoxMesh.new()
			bshape.size = Vector3(1.5 - float(bi) * 0.24, 1.05 - float(bi) * 0.14, 1.35 - float(bi) * 0.18)
			bm.mesh = bshape
			bm.material_override = dep_rock_m
			bm.position = Vector3(-0.4 + float(bi) * 0.55, bshape.size.y * 0.5, -0.25 + float(bi % 2) * 0.5)
			bm.rotation.y = float(bi) * 0.65
			dep_holder.add_child(bm)
		var vein_mi := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.70, 0.45, 0.70)
		vein_mi.mesh = vm
		vein_mi.material_override = dep_brass_m
		vein_mi.position = Vector3(0.0, 1.08, 0.0)
		dep_holder.add_child(vein_mi)
		var dep_lbl := WorldSign.new()
		dep_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dep_lbl.font_size = 20
		dep_lbl.pixel_size = 0.0068
		dep_lbl.modulate = Color("#98f0d0")
		dep_lbl.outline_modulate = Color("#181512")
		dep_lbl.outline_size = 6
		dep_lbl.position = Vector3(0.0, 2.35, 0.0)
		dep_lbl.text = "%s\nRig cable [R] or harvest [F]" % str(fspec.get("deposit_label", "Frontier Vein"))
		dep_holder.add_child(dep_lbl)

		# FM-2: Frontier Crown Ore Chute Hopper GLB (Rotor_HeadSheave) beside Crown Vein + Dock Skycar Shelter GLB!
		var hopper_rotor: Node3D = null
		var hopper_glb := KitVisuals.build_hero_prop("fm_frontier_ore_hopper")
		if hopper_glb != null:
			hopper_glb.name = "FrontierOreHopperGLB"
			hopper_glb.position = side_loc * -2.6 + out_dir * 1.4
			hopper_glb.rotation.y = atan2(out_dir.x, out_dir.z)
			dep_holder.add_child(hopper_glb)
			hopper_rotor = _find_rotor_recursive(hopper_glb, "Rotor_HeadSheave")
		var shelter_holder := Node3D.new()
		shelter_holder.name = "FrontierSkyShelterHolder"
		var sh_off := side_loc * 6.8 + out_dir * 4.2
		if is_handcrafted and cid == LanternmouthTerrain.CHUNK_ID:
			var sh_w := LanternmouthTerrain.local_to_world(Vector3(78.0, 0.0, -130.0))
			sh_w.y = LanternmouthTerrain.raw_floor_at(sh_w)
			sh_off = sh_w - opos
		shelter_holder.position = sh_off
		shelter_holder.rotation.y = atan2(-out_dir.x, -out_dir.z)
		shelter_holder.visible = claimed
		poi_node.add_child(shelter_holder)
		var shelter_glb := KitVisuals.build_hero_prop("fm_frontier_sky_shelter")
		if shelter_glb != null:
			shelter_holder.add_child(shelter_glb)

		# FM-3: Level-Gated Frontier Settlement Growth Props (Lv 1 Trade Kiosk -> Lv 2 Skyline Chimney + Stall -> Lv 3 Flak Bastion + Festoons!)
		var lv1_root := Node3D.new()
		lv1_root.name = "FrontierGrowthLv1"
		lv1_root.visible = false
		poi_node.add_child(lv1_root)
		var kiosk_glb := KitVisuals.build_hero_prop("fm_frontier_trade_kiosk")
		var lv1_pos := side_loc * 2.8 - out_dir * 3.8
		if is_handcrafted and cid == LanternmouthTerrain.CHUNK_ID:
			var k_w := LanternmouthTerrain.local_to_world(Vector3(82.0, 0.0, -126.0))
			k_w.y = LanternmouthTerrain.raw_floor_at(k_w)
			lv1_pos = k_w - opos
		if kiosk_glb != null:
			kiosk_glb.name = "FrontierTradeKioskGLB"
			kiosk_glb.position = lv1_pos
			kiosk_glb.rotation.y = atan2(out_dir.x, out_dir.z)
			lv1_root.add_child(kiosk_glb)
		var lv1_lamp := OmniLight3D.new()
		lv1_lamp.light_color = Palette.AMBER_GLOW
		lv1_lamp.light_energy = 2.6
		lv1_lamp.omni_range = 18.0
		lv1_lamp.position = lv1_pos + Vector3(0.0, 3.2, 0.0)
		lv1_root.add_child(lv1_lamp)

		var lv2_root := Node3D.new()
		lv2_root.name = "FrontierGrowthLv2"
		lv2_root.visible = false
		poi_node.add_child(lv2_root)
		var chimney_rotor: Node3D = null
		var ch_pos := -side_loc * 6.8 - out_dir * 5.8
		var st_pos := -side_loc * 2.4 - out_dir * 5.4
		if is_handcrafted and cid == LanternmouthTerrain.CHUNK_ID:
			var ch_w := LanternmouthTerrain.local_to_world(Vector3(94.0, 0.0, -138.0))
			ch_w.y = LanternmouthTerrain.raw_floor_at(ch_w)
			ch_pos = ch_w - opos
			var st_w := LanternmouthTerrain.local_to_world(Vector3(90.0, 0.0, -126.0))
			st_w.y = LanternmouthTerrain.raw_floor_at(st_w)
			st_pos = st_w - opos
		var chimney_glb := KitVisuals.build_hero_prop("ma6_skyline_chimney")
		if chimney_glb != null:
			chimney_glb.name = "FrontierSkylineChimneyGLB"
			chimney_glb.position = ch_pos
			chimney_glb.rotation.y = atan2(out_dir.x, out_dir.z)
			lv2_root.add_child(chimney_glb)
			chimney_rotor = _find_rotor_recursive(chimney_glb, "Rotor_Turbine")
		var stall_glb := KitVisuals.build_hero_prop("ma6_terraced_stall")
		if stall_glb != null:
			stall_glb.name = "FrontierMarketStallGLB"
			stall_glb.position = st_pos
			stall_glb.rotation.y = atan2(out_dir.x, out_dir.z)
			lv2_root.add_child(stall_glb)

		var lv3_root := Node3D.new()
		lv3_root.name = "FrontierGrowthLv3"
		lv3_root.visible = false
		poi_node.add_child(lv3_root)
		var searchlight_rotor: Node3D = null
		var bas_pos := side_loc * 9.8 - out_dir * 1.4
		if is_handcrafted and cid == LanternmouthTerrain.CHUNK_ID:
			var b_w := LanternmouthTerrain.local_to_world(Vector3(94.0, 0.0, -134.0))
			b_w.y = LanternmouthTerrain.raw_floor_at(b_w)
			bas_pos = b_w - opos
		var bastion_glb := KitVisuals.build_hero_prop("fm_frontier_flak_bastion")
		if bastion_glb != null:
			bastion_glb.name = "FrontierFlakBastionGLB"
			bastion_glb.position = bas_pos
			bastion_glb.rotation.y = atan2(out_dir.x, out_dir.z)
			lv3_root.add_child(bastion_glb)
			searchlight_rotor = _find_rotor_recursive(bastion_glb, "Rotor_Searchlight")
		var fest_glow_m := _emissive(Palette.AMBER_GLOW, 2.5)
		var fest_bm := BoxMesh.new()
		fest_bm.size = Vector3(0.32, 0.36, 0.32)
		for fi in 5:
			var ft := float(fi) / 4.0
			var flp := (lv1_pos.lerp(bas_pos, ft) + Vector3(0.0, 4.9 - sin(ft * PI) * 0.65, 0.0)) if (is_handcrafted and cid == LanternmouthTerrain.CHUNK_ID) else ((-side_loc * 6.0).lerp(side_loc * 8.0, ft) - out_dir * 2.8 + Vector3(0.0, 4.9 - sin(ft * PI) * 0.75, 0.0))
			var fl_mi := MeshInstance3D.new()
			fl_mi.mesh = fest_bm
			fl_mi.material_override = fest_glow_m
			fl_mi.position = flp
			lv3_root.add_child(fl_mi)
		var lv3_lamp := OmniLight3D.new()
		lv3_lamp.light_color = Color("#ffcf68")
		lv3_lamp.light_energy = 3.2
		lv3_lamp.omni_range = 24.0
		lv3_lamp.position = bas_pos + Vector3(0.0, 4.1, 0.0)
		lv3_root.add_child(lv3_lamp)

		var hold_lbl := WorldSign.new()
		hold_lbl.visibility_range_end = 90.0
		hold_lbl.fade_distance = 18.0
		hold_lbl.name = "FrontierHoldSign"
		hold_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hold_lbl.font_size = 22
		hold_lbl.pixel_size = 0.0085
		hold_lbl.modulate = Color("#ffd98a")
		hold_lbl.outline_modulate = Color("#161412")
		hold_lbl.outline_size = 8
		hold_lbl.position = Vector3(0.0, 7.65, 0.0)
		hold_lbl.visible = claimed
		poi_node.add_child(hold_lbl)

		# FM-1 Caldera Biome Geothermal Vent Flume GLB (+25% = 90 Tq Waterwheel boost!)
		var geo_rotor: Node3D = null
		var geo_pos: Vector3 = fspec.get("geothermal_pos", Vector3.ZERO) if not fspec.is_empty() else Vector3.ZERO
		if geo_pos != Vector3.ZERO:
			var geo_holder := Node3D.new()
			geo_holder.name = "FrontierGeothermalVentHolder"
			geo_holder.position = geo_pos - opos
			poi_node.add_child(geo_holder)
			var geo_glb := KitVisuals.build_hero_prop("fm_geothermal_vent_flume")
			if geo_glb != null:
				geo_holder.add_child(geo_glb)
				geo_rotor = _find_rotor_recursive(geo_glb, "Rotor_VentWheel")
			var geo_lbl := WorldSign.new()
			geo_lbl.visibility_range_end = 38.0
			geo_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			geo_lbl.font_size = 20
			geo_lbl.pixel_size = 0.0068
			geo_lbl.modulate = Color("#6cf5e2")
			geo_lbl.outline_modulate = Color("#181512")
			geo_lbl.outline_size = 6
			geo_lbl.position = Vector3(-1.35, 5.55, -2.1)
			geo_lbl.text = "CALDERA GEOTHERMAL VENT\nWaterwheel +25% (90 Tq)"
			geo_holder.add_child(geo_lbl)

		meta["pos"] = opos
		meta["claimed"] = claimed
		meta["stake"] = stake
		meta["smark"] = smark
		meta["derrick"] = derrick
		meta["site_id"] = fsid
		meta["short"] = str(fspec.get("short", cid))
		meta["deposit_label"] = str(fspec.get("deposit_label", "Frontier Vein"))
		meta["rack_holder"] = rack_holder
		meta["rack_col_shape"] = rack_col_shape
		meta["rack_crates"] = crates
		meta["rack_label"] = rack_lbl
		meta["survey_holder"] = survey_holder
		meta["anem_rotor"] = anem_rotor
		meta["dep_holder"] = dep_holder
		meta["dep_label"] = dep_lbl
		meta["hopper_rotor"] = hopper_rotor
		meta["shelter_holder"] = shelter_holder
		meta["geo_rotor"] = geo_rotor
		meta["lv1_root"] = lv1_root
		meta["lv2_root"] = lv2_root
		meta["lv3_root"] = lv3_root
		meta["chimney_rotor"] = chimney_rotor
		meta["searchlight_rotor"] = searchlight_rotor
		meta["hold_label"] = hold_lbl
		# Hydrate live crate stacks & labels immediately on chunk stream/re-entry!
		_refresh_outpost_visuals(meta, _save)

	_pois[cid] = meta
	return meta

func sync_from_save(save, bay_builder = null) -> void:
	_save = save
	BayEngineering.sync_frontier_sites(save)
	if save != null:
		for raw_cid in save.frontier_claims:
			var fcid := str(raw_cid)
			if bool(ProcgenFrontier.parse_chunk_id(fcid).get("ok", false)):
				ensure_settlement(save, fcid)
		if bay_builder != null:
			reconcile_frontier_masts(save, bay_builder)
	for cid in _pois.keys():
		var m: Dictionary = _pois[cid]
		var nd: Variant = m.get("node")
		if not is_instance_valid(nd):
			_pois.erase(cid)
			continue
		var kind := str(m.get("kind", ""))
		if kind == "wreck":
			var looted: bool = save != null and save.frontier_wrecks_looted.has(cid)
			m["looted"] = looted
			if m.get("turbine") != null and is_instance_valid(m["turbine"]):
				(m["turbine"] as Node3D).visible = not looted
			if m.get("buoy") != null and is_instance_valid(m["buoy"]):
				(m["buoy"] as MeshInstance3D).material_override = _std(Color("#445058"), 0.8) if looted else _emissive(Color("#54f0c8"), 2.1)
		elif kind == "haven":
			var cleared: bool = save != null and save.frontier_havens_cleared.has(cid)
			m["cleared"] = cleared
			m["hp"] = 0.0 if cleared else 80.0
			if m.get("raider") != null and is_instance_valid(m["raider"]):
				(m["raider"] as Node3D).visible = not cleared
			if m.get("beacon") != null and is_instance_valid(m["beacon"]):
				(m["beacon"] as MeshInstance3D).material_override = _std(Color("#543030"), 0.85) if cleared else _emissive(Color("#ff4733"), 2.2)
		elif kind == "outpost":
			_refresh_outpost_visuals(m, save)

func _refresh_outpost_visuals(m: Dictionary, save) -> void:
	var cid := str(m.get("id", ""))
	var claimed: bool = save != null and save.frontier_claims.has(cid)
	var is_handcrafted: bool = bool(m.get("handcrafted", false))
	m["claimed"] = claimed
	if m.get("stake") != null and is_instance_valid(m["stake"]):
		(m["stake"] as Node3D).visible = (not claimed) and (not is_handcrafted)
	if m.get("smark") != null and is_instance_valid(m["smark"]):
		(m["smark"] as Node3D).visible = (not claimed) and (not is_handcrafted)
	if m.get("derrick") != null and is_instance_valid(m["derrick"]):
		(m["derrick"] as Node3D).visible = claimed
	if m.get("rack_holder") != null and is_instance_valid(m["rack_holder"]):
		(m["rack_holder"] as Node3D).visible = claimed
	var rcs: Variant = m.get("rack_col_shape")
	if rcs != null and is_instance_valid(rcs):
		(rcs as CollisionShape3D).disabled = not claimed
	if m.get("survey_holder") != null and is_instance_valid(m["survey_holder"]):
		(m["survey_holder"] as Node3D).visible = claimed
	if m.get("dep_holder") != null and is_instance_valid(m["dep_holder"]):
		(m["dep_holder"] as Node3D).visible = claimed
	if m.get("shelter_holder") != null and is_instance_valid(m["shelter_holder"]):
		(m["shelter_holder"] as Node3D).visible = claimed
	var lvl_now := 0
	var blockaded := false
	var mast_ok := false
	var convoy_stk := 0
	if claimed and save != null:
		var rec_s := ensure_settlement(save, cid)
		lvl_now = clampi(int(rec_s.get("level", compute_settlement_level(rec_s))), 0, 3)
		blockaded = bool(rec_s.get("raid_blockaded", false))
		mast_ok = bool(rec_s.get("mast_built", false))
		convoy_stk = int(rec_s.get("convoy_stock", 0))
	if m.get("lv1_root") != null and is_instance_valid(m["lv1_root"]):
		(m["lv1_root"] as Node3D).visible = claimed and lvl_now >= 1
	if m.get("lv2_root") != null and is_instance_valid(m["lv2_root"]):
		(m["lv2_root"] as Node3D).visible = claimed and lvl_now >= 2
	if m.get("lv3_root") != null and is_instance_valid(m["lv3_root"]):
		(m["lv3_root"] as Node3D).visible = claimed and lvl_now >= 3
	var hlbl: Variant = m.get("hold_label")
	if hlbl != null and is_instance_valid(hlbl):
		var hl3 := hlbl as Label3D
		hl3.visible = claimed
		if claimed and save != null:
			var trade_pct := roundi(frontier_trade_multiplier(lvl_now) * 100.0)
			var status_bit := " · ⚠ RAID BLOCKADED — REPAIR [F]" if blockaded else (" · ★ SKY-MAST BERTH" if mast_ok else "")
			hl3.text = "%s · Lv %d %s (%d%% Trade)\nConvoy %d%s" % [
				str(m.get("short", cid)), lvl_now, level_name(lvl_now), trade_pct, convoy_stk, status_bit,
			]
			hl3.modulate = Color("#ff7862") if blockaded else (Color("#ffe27a") if lvl_now >= 3 else Color("#9cf5d8"))
	if claimed and save != null:
		var fsid := str(m.get("site_id", BayEngineering.frontier_site_id(cid)))
		var items := BayEngineering.rack_items(save, fsid)
		var tot := BayEngineering.rack_total_count(save, fsid)
		var crates: Array = m.get("rack_crates", [])
		var show_n := mini(crates.size(), ceili(float(tot) * 0.5)) if tot > 0 else 0
		for ci in crates.size():
			if is_instance_valid(crates[ci]):
				(crates[ci] as MeshInstance3D).visible = (ci < show_n)
		var rlbl: Variant = m.get("rack_label")
		if rlbl != null and is_instance_valid(rlbl):
			var l3 := rlbl as Label3D
			if tot > 0:
				var parts: Array[String] = []
				for k in items:
					if int(items[k]) > 0:
						parts.append("%d %s" % [int(items[k]), str(k).substr(0, 2).to_upper()])
				l3.text = "%s STAGING RACK (%d/%d)\n%s" % [str(m.get("short", cid)), tot, BayEngineering.RACK_CAP, " · ".join(parts)]
				l3.modulate = Color("#7ff5c8")
			else:
				l3.text = "%s STAGING RACK (0/%d)\nFly & unload materials [F]" % [str(m.get("short", cid)), BayEngineering.RACK_CAP]
				l3.modulate = Color("#ffd98a")
		var dlbl: Variant = m.get("dep_label")
		if dlbl != null and is_instance_valid(dlbl):
			var left := BayEngineering.deposit_charges_left(save, fsid)
			(dlbl as Label3D).text = "%s (%d left)\nRig cable [R] or harvest [F]" % [str(m.get("deposit_label", "Frontier Vein")), left] if left > 0 else "%s (Depleted)" % str(m.get("deposit_label", "Frontier Vein"))

func nearest_interactable(pos: Vector3, reach := 56.0) -> Dictionary:
	var best := {}
	var best_d := reach
	for cid in _pois.keys():
		var m: Dictionary = _pois[cid]
		var nd: Variant = m.get("node")
		if not is_instance_valid(nd):
			continue
		var kind := str(m.get("kind", ""))
		if kind == "wreck" and not bool(m.get("looted", false)):
			var d := Vector2((m["pos"] as Vector3).x - pos.x, (m["pos"] as Vector3).z - pos.z).length()
			if d < best_d:
				best_d = d
				best = m
		elif kind == "outpost" and not bool(m.get("claimed", false)):
			var d := Vector2((m["pos"] as Vector3).x - pos.x, (m["pos"] as Vector3).z - pos.z).length()
			if d < best_d:
				best_d = d
				best = m
	return best

func nearest_active_haven(pos: Vector3, reach := 260.0) -> Dictionary:
	var best := {}
	var best_d := reach
	for cid in _pois.keys():
		var m: Dictionary = _pois[cid]
		if str(m.get("kind", "")) != "haven" or bool(m.get("cleared", false)):
			continue
		var nd: Variant = m.get("node")
		if not is_instance_valid(nd):
			continue
		var d := (m["pos"] as Vector3).distance_to(pos)
		if d < best_d:
			best_d = d
			best = m
	return best

func interact_f(pos: Vector3, reach: float, save, free_author := false) -> Dictionary:
	_save = save
	var m := nearest_interactable(pos, reach)
	if m.is_empty():
		return {}
	var cid := str(m["id"])
	var kind := str(m["kind"])
	if kind == "wreck":
		if save != null and not save.frontier_wrecks_looted.has(cid):
			save.frontier_wrecks_looted.append(cid)
			save.resources["brass"] = mini(99999, int(save.resources["brass"]) + 4)
			save.resources["caldera_silk"] = mini(99999, int(save.resources["caldera_silk"]) + 2)
			save.resources["volcanic_ore"] = mini(99999, int(save.resources["volcanic_ore"]) + 2)
		sync_from_save(save)
		return {"ok": true, "msg": "Salvaged Abyssal Wreck (%s): +4 Brass, +2 Caldera Silk, +2 Volcanic Ore!" % cid}
	elif kind == "outpost":
		if save == null:
			return {"ok": false, "reason": "No save"}
		if not free_author:
			if cid == LanternmouthTerrain.CHUNK_ID and not LanternmouthController.is_discovered(save):
				return {"ok": false, "reason": "Chart Lanternmouth Bay first before filing a harbour claim!"}
			if not (save.civic_state is Dictionary) or not bool((save.civic_state as Dictionary).get("frontier_unlocked", false)):
				return {"ok": false, "reason": "Frontier Expansion locked — celebrate Harbour Festival & complete a Post-Festival Ambition in Timetable [J] first!"}
			var poi_pos: Vector3 = m.get("pos", pos) as Vector3
			if not BayEngineering.can_afford_expedition(save, poi_pos, OUTPOST_CLAIM_COST, 210.0):
				return {"ok": false, "reason": "Need 3 Planks, 2 Fittings & 2 Brass (aboard nearby craft/skiff or First Light stores) to claim %s" % ("Lanternmouth Bay" if cid == LanternmouthTerrain.CHUNK_ID else "Frontier Island")}
			BayEngineering.debit_expedition_cost(save, poi_pos, OUTPOST_CLAIM_COST, 210.0)
		if not save.frontier_claims.has(cid):
			save.frontier_claims.append(cid)
		ensure_settlement(save, cid)
		BayEngineering.sync_frontier_sites(save)
		BayEngineering.ensure_rack(save, BayEngineering.frontier_site_id(cid))
		sync_from_save(save)
		if cid == LanternmouthTerrain.CHUNK_ID:
			return {"ok": true, "msg": "Claimed Lanternmouth Bay Harbour! Local Staging Rack online at Lantern Basin — survey anchors & haul materials across all 4 zones."}
		return {"ok": true, "msg": "Claimed Frontier Island (%s)! Staging Rack & finite shift convoy online." % cid}
	return {}

func fire_at_haven(pos: Vector3, save) -> Dictionary:
	_save = save
	if save != null and save.peaceful_harbour:
		return {}
	var h := nearest_active_haven(pos, 260.0)
	if h.is_empty():
		return {}
	var cid := str(h["id"])
	var hp := float(h.get("hp", 80.0)) - 40.0
	h["hp"] = hp
	if hp <= 0.0:
		h["cleared"] = true
		if save != null and not save.frontier_havens_cleared.has(cid):
			save.frontier_havens_cleared.append(cid)
			save.resources["brass"] = mini(99999, int(save.resources["brass"]) + 3)
			save.resources["scrap"] = mini(99999, int(save.resources["scrap"]) + 3)
			save.resources["fittings"] = mini(99999, int(save.resources["fittings"]) + 2)
		sync_from_save(save)
		return {"ok": true, "cleared": true, "msg": "Neutralised Corsair Pirate Haven (%s)! +3 Brass, +3 Scrap, +2 Fittings." % cid}
	return {"ok": true, "cleared": false, "msg": "Direct cannon hit on Frontier Pirate Haven (%d/80 HP left)!" % roundi(hp)}

func step(dt: float, clock: float, focus_pos: Vector3, save) -> void:
	_save = save
	last_event_msg = ""
	# Prune stale POI map references evicted by ProcgenFrontier
	for cid in _pois.keys():
		var m: Dictionary = _pois[cid]
		var nd: Variant = m.get("node")
		if not is_instance_valid(nd):
			_pois.erase(cid)
			continue
		if str(m.get("kind", "")) == "haven" and not bool(m.get("cleared", false)):
			var r_var: Variant = m.get("raider")
			if is_instance_valid(r_var):
				var r := r_var as Node3D
				var ang := clock * 0.72 + float(cid.hash() % 100) * 0.06
				r.position = Vector3(cos(ang) * 58.0, 38.0 + sin(clock * 1.4) * 3.0, sin(ang) * 58.0)
				r.rotation.y = -ang + PI
				var rprops: Array = m.get("raider_props", [])
				for rp in rprops:
					if rp is Node3D and is_instance_valid(rp):
						(rp as Node3D).rotation.z += dt * 36.0
			if save != null and not save.peaceful_harbour and not bool(m.get("warned", false)):
				if (m["pos"] as Vector3).distance_to(focus_pos) <= 240.0:
					m["warned"] = true
					last_event_msg = "⚠ FRONTIER PIRATE HAVEN (%s) SPOTTED! Guns [Ctrl] to engage or keep clear." % cid

		elif str(m.get("kind", "")) == "outpost":
			var ar: Variant = m.get("anem_rotor")
			if ar != null and is_instance_valid(ar) and bool(m.get("claimed", false)):
				(ar as Node3D).rotation.y += dt * 3.2
			var gr: Variant = m.get("geo_rotor")
			if gr != null and is_instance_valid(gr):
				(gr as Node3D).rotation.x += dt * 2.8
			var hr: Variant = m.get("hopper_rotor")
			if hr != null and is_instance_valid(hr) and bool(m.get("claimed", false)):
				(hr as Node3D).rotation.x += dt * 2.1
			var cr: Variant = m.get("chimney_rotor")
			if cr != null and is_instance_valid(cr) and m.get("lv2_root") != null and is_instance_valid(m["lv2_root"]) and (m["lv2_root"] as Node3D).visible:
				(cr as Node3D).rotation.y += dt * 3.4
			var sr: Variant = m.get("searchlight_rotor")
			if sr != null and is_instance_valid(sr) and m.get("lv3_root") != null and is_instance_valid(m["lv3_root"]) and (m["lv3_root"] as Node3D).visible:
				(sr as Node3D).rotation.y += dt * 1.15

	if save != null and not save.frontier_claims.is_empty():
		_convoy_timer += dt
		if _convoy_timer >= FRONTIER_CONVOY_INTERVAL:
			_convoy_timer -= FRONTIER_CONVOY_INTERVAL
			var delivered_now := 0
			for raw_cid in save.frontier_claims:
				var fcid := str(raw_cid)
				var rec := ensure_settlement(save, fcid)
				if rec.is_empty():
					continue
				if bool(rec.get("raid_blockaded", false)):
					continue
				var stk := int(rec.get("convoy_stock", 0))
				if stk <= 0:
					continue
				rec["convoy_stock"] = stk - 1
				delivered_now += 1
			if delivered_now > 0:
				save.resources["caldera_silk"] = mini(99999, int(save.resources["caldera_silk"]) + delivered_now)
				save.resources["volcanic_ore"] = mini(99999, int(save.resources["volcanic_ore"]) + delivered_now)
				convoy_deliveries += delivered_now
				if last_event_msg.is_empty():
					last_event_msg = "Frontier Convoy (%d active): +%d Caldera Silk, +%d Volcanic Ore delivered!" % [delivered_now, delivered_now, delivered_now]
