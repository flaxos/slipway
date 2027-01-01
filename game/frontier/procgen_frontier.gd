extends "res://game/terrain/archipelago.gd"
## Sprint W2 · Procedural Frontier Chunks Beyond the Outer Storm Wall.
## Streams seeded, deterministic 900x900 m archipelago tiles constructed strictly from reusable
## TerrainStamp primitives, KitVisuals port structures, and the 4 Grand Biome palettes.
## Strictly avoids all authored landmarks and bounds memory via active chunk eviction.

const TerrainStamp = preload("res://game/terrain/terrain_stamp.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const Biomes = preload("res://game/biomes.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")

const CHUNK_SIZE := 900.0
const FRONTIER_MIN_R := 4750.0  ## Past Storm Wall boundary, completely clear of all authored landmarks
const LOAD_RING := 1            ## Loads 3x3 chunk neighbourhood (900m tiles -> ~2700m horizon)
const KEEP_RING := 2            ## Evicts any chunk beyond 2 grid steps
const WORLD_SEED := 241226
const CURATED_PREFAB_PATHS := [
	"res://game/prefabs/fishing_shanty_pier.json",
	"res://game/prefabs/tavern_harbour_cluster.json",
	"res://game/prefabs/cliffside_watch_bastion.json",
	"res://game/prefabs/carved_mesa_cove.json",
]

static var _prefab_cache: Array[Dictionary] = []
static var _prefab_cache_loaded := false
static var _spec_cache: Dictionary = {}  ## chunk_id -> deterministic spec copy

static func load_authored_prefabs() -> Array[Dictionary]:
	if _prefab_cache_loaded:
		return _prefab_cache
	_prefab_cache_loaded = true
	_prefab_cache.clear()
	for p in CURATED_PREFAB_PATHS:
		if not FileAccess.file_exists(p):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if parsed is Dictionary:
			var d: Dictionary = (parsed as Dictionary).duplicate(true)
			d["_source_path"] = p
			_prefab_cache.append(d)
	return _prefab_cache

var active_chunks: Dictionary = {}  ## Vector2i -> {node, spec, poi_state}
var total_loaded := 0
var total_unloaded := 0
var _npr = null
var _rock_mats: Dictionary = {}
var _storm_wall_root: Node3D
var _poi_callback: Callable = Callable()

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_build_biome_rock_mats()
	_build_storm_wall_markers()

func set_poi_builder(cb: Callable) -> void:
	_poi_callback = cb

func _build_biome_rock_mats() -> void:
	var base := shared_rock_material()
	var tints := {
		Biomes.SUNBREAK: Color("#7e8a70"),
		Biomes.CALDERA: Color("#7d604c"),
		Biomes.PIRATE_REEF: Color("#a85234"),
		Biomes.CITADEL: Color("#4a5d76"),
	}
	for bid in tints:
		if base is ShaderMaterial:
			var dup := (base as ShaderMaterial).duplicate() as ShaderMaterial
			dup.set_shader_parameter("base_tint", tints[bid])
			dup.set_shader_parameter("frontier_wet_rock", 1.0)
			_rock_mats[bid] = dup
		else:
			var sm := StandardMaterial3D.new()
			sm.albedo_color = tints[bid]
			sm.roughness = 0.88
			_rock_mats[bid] = sm

func _build_storm_wall_markers() -> void:
	_storm_wall_root = Node3D.new()
	_storm_wall_root.name = "StormWallBeacons"
	add_child(_storm_wall_root)
	var pylon_m := StandardMaterial3D.new()
	pylon_m.albedo_color = Color("#39434c")
	pylon_m.roughness = 0.65
	pylon_m.metallic = 0.35
	var glow_m := StandardMaterial3D.new()
	glow_m.albedo_color = Color("#54f0c8")
	glow_m.emission_enabled = true
	glow_m.emission = Color("#54f0c8")
	glow_m.emission_energy_multiplier = 2.0
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.6
	cyl.bottom_radius = 3.4
	cyl.height = 38.0
	cyl.radial_segments = 8
	var lantern := BoxMesh.new()
	lantern.size = Vector3(2.8, 3.4, 2.8)
	for i in 12:
		var ang := float(i) * (TAU / 12.0) + 0.18
		var pos := Vector3(cos(ang) * 4480.0, 0.0, sin(ang) * 4480.0)
		var p_mi := MeshInstance3D.new()
		p_mi.mesh = cyl
		p_mi.material_override = pylon_m
		p_mi.position = pos + Vector3(0.0, 17.0, 0.0)
		_storm_wall_root.add_child(p_mi)
		var l_mi := MeshInstance3D.new()
		l_mi.mesh = lantern
		l_mi.material_override = glow_m
		l_mi.position = pos + Vector3(0.0, 37.5, 0.0)
		_storm_wall_root.add_child(l_mi)
	if _npr != null:
		_npr.convert_subtree(_storm_wall_root)

static func chunk_coord(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		floori((world_pos.x + CHUNK_SIZE * 0.5) / CHUNK_SIZE),
		floori((world_pos.z + CHUNK_SIZE * 0.5) / CHUNK_SIZE)
	)

static func chunk_center(cx: int, cz: int) -> Vector3:
	return Vector3(float(cx) * CHUNK_SIZE, 0.0, float(cz) * CHUNK_SIZE)

static func is_frontier_chunk(cx: int, cz: int) -> bool:
	var c := chunk_center(cx, cz)
	if Vector2(c.x, c.z).length() < FRONTIER_MIN_R:
		return false
	# Also ensure wide clearance around Highspire Citadel and Far Horizon massifs
	if Vector2(c.x - Biomes.HIGHSPIRE_CITADEL.x, c.z - Biomes.HIGHSPIRE_CITADEL.z).length() < 920.0:
		return false
	if Vector2(c.x - 4350.0, c.z + 1450.0).length() < 780.0:
		return false
	if Vector2(c.x + 4350.0, c.z + 1850.0).length() < 780.0:
		return false
	return true

static func parse_chunk_id(chunk_id: String) -> Dictionary:
	if not chunk_id.begins_with("chunk_"):
		return {"ok": false}
	var parts := chunk_id.split("_")
	if parts.size() != 3:
		return {"ok": false}
	if not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return {"ok": false}
	var cx := int(parts[1])
	var cz := int(parts[2])
	if chunk_id != "chunk_%d_%d" % [cx, cz]:
		return {"ok": false}
	if absf(float(cx) * CHUNK_SIZE) > 11500.0 or absf(float(cz) * CHUNK_SIZE) > 11500.0:
		return {"ok": false}
	if not is_frontier_chunk(cx, cz):
		return {"ok": false}
	return {"ok": true, "cx": cx, "cz": cz, "coord": Vector2i(cx, cz)}

static func describe_chunk_id(chunk_id: String) -> Dictionary:
	if _spec_cache.has(chunk_id):
		return _spec_cache[chunk_id] as Dictionary
	var p := parse_chunk_id(chunk_id)
	if not bool(p.get("ok", false)):
		return {}
	var sp := describe_chunk(int(p["cx"]), int(p["cz"]))
	if not sp.is_empty():
		if _spec_cache.size() >= 128:
			_spec_cache.clear()
		_spec_cache[chunk_id] = sp
	return sp

## Returns the walkable/buildable upper Crown Plateau geometry for a deterministic Frontier chunk spec.
## Matches actual rendered geometry (plateau & carved_mesa render unrotated yaw=0; sea_arch rotates by -yaw).
static func crown_surface(spec: Dictionary) -> Dictionary:
	if spec.is_empty():
		return {}
	if str(spec.get("handcrafted_id", "")) == "lanternmouth_bay":
		var ridge_p := LanternmouthTerrain.local_to_world(LanternmouthTerrain.NORTH_CLIFFS_LOCAL)
		return {"pos": ridge_p, "half": Vector2(26.0, 22.0), "crown_y": ridge_p.y, "yaw": 0.0, "kind": "handcrafted_ridge", "shape": "ellipse"}
	var isle_p: Vector3 = spec.get("island_pos", Vector3.ZERO)
	var main_h: float = float(spec.get("island_height", 32.0))
	var st_arr: Array = spec.get("stamps", [])
	if not st_arr.is_empty() and st_arr[0] is Dictionary:
		var st0: Dictionary = st_arr[0]
		var kind := str(st0.get("kind", "plateau"))
		var yaw := float(st0.get("yaw", 0.0))
		if kind == "sea_arch":
			var spn := float(st0.get("span", 42.0))
			var leg_d := clampf(spn * 0.38, 10.0, 18.0)
			var cy := float(st0.get("height", main_h * 0.65)) + 9.5
			return {"pos": Vector3(isle_p.x, cy, isle_p.z), "half": Vector2(spn * 0.45, leg_d * 0.38), "crown_y": cy, "yaw": yaw, "kind": kind, "shape": "box"}
		var hv: Vector2 = st0.get("half", Vector2(36.0, 34.0))
		var scale_f := 0.48 if kind == "carved_mesa" else 0.62
		var cy_m := float(st0.get("height", main_h))
		return {"pos": Vector3(isle_p.x, cy_m, isle_p.z), "half": hv * scale_f, "crown_y": cy_m, "yaw": 0.0, "kind": kind, "shape": "ellipse"}
	return {"pos": Vector3(isle_p.x, main_h, isle_p.z), "half": Vector2(22.0, 20.0), "crown_y": main_h, "yaw": 0.0, "kind": "plateau", "shape": "ellipse"}

## Returns the coastal geothermal hot-spring vent position for Caldera Frontier chunks (Vector3.ZERO for non-Caldera chunks).
static func frontier_geothermal_pos(spec: Dictionary) -> Vector3:
	if spec.is_empty() or str(spec.get("biome_id", "")) != Biomes.CALDERA:
		return Vector3.ZERO
	var dock_p: Vector3 = spec["dock_pos"]
	var isle_p: Vector3 = spec["island_pos"]
	var out_dir := Vector3(dock_p.x - isle_p.x, 0.0, dock_p.z - isle_p.z).normalized()
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3.FORWARD
	var side := Vector3(-out_dir.z, 0.0, out_dir.x)
	return Vector3(dock_p.x, 1.05, dock_p.z) + side * 12.5 - out_dir * 2.0

static func _chunk_seed(cx: int, cz: int, salt := 0) -> int:
	var h: int = (WORLD_SEED ^ (cx * 73856093) ^ (cz * 19349663) ^ (salt * 83492791)) & 0x7fffffff
	return h if h != 0 else 1337

## Deterministic pure blueprint for chunk (cx, cz). Guarantees identical output on repeated visits.
static func describe_chunk(cx: int, cz: int) -> Dictionary:
	if not is_frontier_chunk(cx, cz):
		return {}
	if LanternmouthTerrain.is_lanternmouth_chunk(cx, cz):
		var lm_center := LanternmouthTerrain.WORLD_CENTER
		return {
			"coord": LanternmouthTerrain.CHUNK_COORD,
			"id": LanternmouthTerrain.CHUNK_ID,
			"seed": _chunk_seed(cx, cz, 1),
			"handcrafted": true,
			"handcrafted_id": "lanternmouth_bay",
			"display_name": LanternmouthTerrain.DISPLAY_NAME,
			"biome_id": Biomes.SUNBREAK,
			"archetype": "sandstone_headlands",
			"crown_color": Color("#4e8758"),
			"center": lm_center,
			"island_pos": LanternmouthTerrain.local_to_world(LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL),
			"island_height": LanternmouthTerrain.NORTH_CLIFFS_LOCAL.y,
			"dock_pos": LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_SHORE_LOCAL),
			"match_radius": LanternmouthTerrain.MATCH_RADIUS_M,
			"stamps": [],
			"kits": [],
			"prefab_id": "lanternmouth_bay_relief",
			"prefab_source": LanternmouthTerrain.SURFACE_BIN_PATH,
			"poi": "outpost",
		}
	var c := chunk_center(cx, cz)
	var rng := RandomNumberGenerator.new()
	rng.seed = _chunk_seed(cx, cz, 1)
	var biome_id: String = Biomes.dominant_id(c)
	var crown_col := Color("#4e8758")
	var arch_tag := "sunbreak_atoll"
	match biome_id:
		Biomes.CALDERA:
			arch_tag = "caldera_spire"
			crown_col = Color("#8f8358")
		Biomes.PIRATE_REEF:
			arch_tag = "arch_reef"
			crown_col = Color("#a8653f")
		Biomes.CITADEL:
			arch_tag = "citadel_shanty"
			crown_col = Color("#718899")

	var stamps: Array[Dictionary] = []
	var island_pos := c + Vector3(rng.randf_range(-160.0, 160.0), 0.0, rng.randf_range(-160.0, 160.0))
	var main_h := rng.randf_range(26.0, 56.0)
	var main_rx := rng.randf_range(38.0, 58.0)
	var main_rz := rng.randf_range(34.0, 52.0)
	var yaw := rng.randf_range(-PI, PI)

	var dock_ang := rng.randf_range(-0.85, 0.85) + (PI if cx > 0 else 0.0)
	var crown_y := main_h
	# Primary island landform selected per biome & deterministic hash (never a blocky box!)
	var pick := rng.randi() % 3
	if biome_id == Biomes.PIRATE_REEF and pick == 0:
		var arch_h := main_h * 0.65
		crown_y = arch_h + 9.5
		stamps.append({"kind": "sea_arch", "pos": island_pos, "span": rng.randf_range(38.0, 54.0), "height": arch_h, "yaw": yaw})
	elif pick == 1:
		stamps.append({"kind": "carved_mesa", "pos": island_pos, "half": Vector2(main_rx, main_rz), "height": main_h, "yaw": yaw, "cave_dir": dock_ang})
	else:
		stamps.append({"kind": "plateau", "pos": island_pos, "half": Vector2(main_rx, main_rz), "height": main_h, "yaw": yaw})

	# Secondary jagged sea stack companions framing the cove
	var stack_cnt := 2
	for si in stack_cnt:
		var ang := dock_ang + (1.25 if si == 0 else -1.35) + rng.randf_range(-0.25, 0.25)
		var d := rng.randf_range(main_rx + 30.0, main_rx + 92.0)
		var spos := island_pos + Vector3(cos(ang) * d, 0.0, sin(ang) * d)
		stamps.append({"kind": "sea_stack", "pos": spos, "radius": rng.randf_range(15.0, 26.0), "height": rng.randf_range(24.0, 62.0), "phase": rng.randf_range(0.0, TAU)})

	# Sprint D4: Stamp authored JSON prefabs from game/prefabs/*.json rotated to the cove dock heading!
	var d_rad := maxf(main_rx, main_rz) * 1.15 + 16.0
	var dock_pos := island_pos + Vector3(cos(dock_ang) * d_rad, 1.05, sin(dock_ang) * d_rad)
	var shore_fwd := Vector3(cos(dock_ang), 0.0, sin(dock_ang))
	var shore_side := Vector3(-shore_fwd.z, 0.0, shore_fwd.x)
	var kits: Array[Dictionary] = []
	var prefab_id := "fallback_cove"
	var prefab_src := ""
	var prefabs := load_authored_prefabs()
	if not prefabs.is_empty():
		var pf: Dictionary = prefabs[posmod(_chunk_seed(cx, cz, 3), prefabs.size())]
		prefab_id = str(pf.get("prefab", "authored_prefab"))
		prefab_src = str(pf.get("_source_path", ""))
		var rot_b := Basis(Vector3.UP, -dock_ang)
		for item in pf.get("pieces", []):
			if not item is Dictionary:
				continue
			var kid := str(item.get("kit_id", ""))
			var ov: Array = item.get("offset", [0.0, 0.0, 0.0])
			if kid.is_empty() or ov.size() != 3:
				continue
			var oy := float(ov[1])
			var local_v := Vector3(float(ov[0]), 0.0, float(ov[2]))
			var wpos: Vector3
			if oy >= 6.0:
				wpos = island_pos + rot_b * Vector3(clampf(local_v.x, -12.0, 12.0), 0.0, clampf(local_v.z, -12.0, 12.0)) + Vector3(0.0, crown_y, 0.0)
			else:
				wpos = dock_pos + rot_b * local_v
				wpos.y = 1.05
			kits.append({
				"kit_id": kid,
				"pos": wpos,
				"yaw": wrapf(float(item.get("yaw", 0.0)) + dock_ang, -PI, PI),
			})
	if kits.is_empty():
		kits = [
			{"kit_id": "wharf_deck", "pos": dock_pos, "yaw": dock_ang},
			{"kit_id": "wharf_deck", "pos": dock_pos + shore_fwd * 4.5, "yaw": dock_ang},
			{"kit_id": "crane_davit", "pos": dock_pos + shore_fwd * 4.5 + shore_side * 1.4, "yaw": dock_ang + 0.5},
			{"kit_id": "pylon_post", "pos": dock_pos - shore_side * 2.0, "yaw": dock_ang},
			{"kit_id": "watch_lantern_shack", "pos": island_pos + Vector3(0.0, crown_y, 0.0), "yaw": dock_ang},
			{"kit_id": "outpost_beacon", "pos": island_pos + shore_side * 8.0 + Vector3(0.0, crown_y, 0.0), "yaw": dock_ang},
		]

	# Deterministic Frontier Point-of-Interest (used in W3 content): 0=wreck, 1=haven, 2=outpost, 3=empty
	var poi_roll := posmod(_chunk_seed(cx, cz, 7), 4)
	var poi := "none"
	if poi_roll == 0:
		poi = "wreck"
	elif poi_roll == 1:
		poi = "haven"
	elif poi_roll == 2:
		poi = "outpost"

	return {
		"coord": Vector2i(cx, cz),
		"id": "chunk_%d_%d" % [cx, cz],
		"seed": rng.seed,
		"biome_id": biome_id,
		"archetype": arch_tag,
		"crown_color": crown_col,
		"center": c,
		"island_pos": island_pos,
		"island_height": main_h,
		"dock_pos": dock_pos,
		"stamps": stamps,
		"kits": kits,
		"prefab_id": prefab_id,
		"prefab_source": prefab_src,
		"poi": poi,
	}

func _load_chunk(key: Vector2i) -> void:
	if active_chunks.has(key):
		return
	var spec := describe_chunk(key.x, key.y)
	if spec.is_empty():
		return
	var root := Node3D.new()
	root.name = "FrontierChunk_" + str(spec["id"])
	add_child(root)

	if bool(spec.get("handcrafted", false)) and str(spec.get("handcrafted_id", "")) == "lanternmouth_bay":
		var lm := LanternmouthTerrain.new()
		lm.position = spec["center"] as Vector3
		root.add_child(lm)
		var lm_poi := {}
		if _poi_callback.is_valid():
			lm_poi = _poi_callback.call(root, spec)
		if _npr != null:
			_npr.convert_subtree(root)
		active_chunks[key] = {"node": root, "spec": spec, "poi": lm_poi, "lanternmouth_node": lm}
		total_loaded += 1
		return

	var bid := str(spec["biome_id"])
	var rmat: Material = _rock_mats.get(bid, shared_rock_material())
	var crown_col: Color = spec["crown_color"]

	var st_arr: Array = spec["stamps"]
	for i in st_arr.size():
		var st: Dictionary = st_arr[i]
		var kind := str(st["kind"])
		var spos: Vector3 = st["pos"]
		var lbl := "%s_%d" % [str(spec["id"]), i]
		match kind:
			"plateau":
				TerrainStamp.build_plateau(root, Vector3.ZERO, lbl, spos, st["half"], float(st["height"]), rmat, crown_col, false)
			"carved_mesa":
				var hvec: Vector2 = st["half"]
				var mh := float(st["height"])
				var mesa_mi: MeshInstance3D = mesa_landform(lbl, spos, hvec, mh, float(st["yaw"]), 32, 16, 0.58, 0.34, float(st.get("cave_dir", 0.0)), 0.28, 0.0)
				mesa_mi.material_override = rmat
				if mesa_mi.get_parent() != null:
					mesa_mi.reparent(root, false)
				var bushes := TerrainStamp.add_rim_bushes(root, spos, hvec.x * 0.56, hvec.y * 0.56, mh - 0.1, crown_col, int(spec.get("seed", 7)) + i * 19, 10)
				_tag_chunk_lod(bushes, 1450.0)
			"sea_arch":
				TerrainStamp.build_sea_arch(root, lbl, spos, float(st["span"]), float(st["height"]), float(st["yaw"]), rmat)
			"sea_stack":
				TerrainStamp.build_sea_stack(self, root, lbl, spos, float(st["radius"]), float(st["height"]), float(st["phase"]), rmat)

	# Contoured coastal rock/sand shoal dome tying Kit wharf cleanly into shore & depth-water foam
	var sand := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 1.0
	smesh.height = 1.8
	smesh.radial_segments = 16
	smesh.rings = 8
	sand.mesh = smesh
	sand.scale = Vector3(26.0, 2.35, 22.0)
	sand.material_override = rmat
	sand.position = (spec["dock_pos"] as Vector3) * Vector3(1, 0, 1) + Vector3(0, -1.35, 0)
	_tag_chunk_lod(sand, 1900.0)
	root.add_child(sand)

	# FM-1: Solid walkable/buildable colliders matching rendered dock shoal, Caldera geothermal bench & Crown Plateau!
	var dock_p: Vector3 = spec["dock_pos"]
	var dock_col := BoxShape3D.new()
	dock_col.size = Vector3(26.0, 1.4, 26.0)
	Contact.solid(root, dock_col, Vector3(dock_p.x, dock_p.y - 0.70, dock_p.z))
	var crown := crown_surface(spec)
	if not crown.is_empty() and str(crown.get("kind", "")) != "sea_arch":
		var cpos: Vector3 = crown["pos"]
		var chalf: Vector2 = crown["half"]
		var ccol := BoxShape3D.new()
		# Inscribed box inside unrotated plateau/carved_mesa ellipse stays strictly within solid rock!
		ccol.size = Vector3(chalf.x * 1.42, 1.6, chalf.y * 1.42)
		var cbody := Contact.solid(root, ccol, Vector3(cpos.x, cpos.y - 0.80, cpos.z))
		if cbody != null:
			cbody.rotation.y = -float(crown.get("yaw", 0.0))
	var gpos := frontier_geothermal_pos(spec)
	if gpos != Vector3.ZERO:
		var gcol := BoxShape3D.new()
		gcol.size = Vector3(14.0, 1.4, 14.0)
		Contact.solid(root, gcol, Vector3(gpos.x, gpos.y - 0.70, gpos.z))

	var kit_arr: Array = spec["kits"]
	for krec in kit_arr:
		var kid := str(krec["kit_id"])
		var knode: Node3D
		if kid == "windmill_post":
			knode = Node3D.new()
			var mast := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.28; cm.bottom_radius = 0.45; cm.height = 8.0
			mast.mesh = cm
			var m_timb := StandardMaterial3D.new()
			m_timb.albedo_color = Palette.TIMBER
			mast.material_override = m_timb
			mast.position = Vector3(0, 4.0, 0)
			knode.add_child(mast)
		else:
			knode = KitVisuals.build_piece_node(kid, false, true)
		knode.position = krec["pos"] as Vector3
		knode.rotation.y = -float(krec["yaw"])
		_tag_chunk_lod(knode, 1500.0)
		root.add_child(knode)

	var poi_meta := {}
	if _poi_callback.is_valid():
		poi_meta = _poi_callback.call(root, spec)
	_tag_chunk_lod(root, 1650.0)
	if _npr != null:
		_npr.convert_subtree(root)
	active_chunks[key] = {"node": root, "spec": spec, "poi": poi_meta}
	total_loaded += 1

func _unload_chunk(key: Vector2i) -> void:
	if not active_chunks.has(key):
		return
	var entry: Dictionary = active_chunks[key]
	var node: Node3D = entry["node"]
	active_chunks.erase(key)
	if node != null and is_instance_valid(node):
		node.queue_free()
	total_unloaded += 1

static func _tag_chunk_lod(node: Node, max_dist: float) -> void:
	if node is GPUParticles3D:
		var gp := node as GPUParticles3D
		if gp.visibility_range_end <= 0.0:
			gp.visibility_range_end = 950.0
			gp.visibility_range_end_margin = 90.0
	elif node is GeometryInstance3D and not (node is Label3D):
		var gi := node as GeometryInstance3D
		if gi.visibility_range_end <= 0.0:
			gi.visibility_range_end = max_dist
			gi.visibility_range_end_margin = 140.0
	for c in node.get_children():
		_tag_chunk_lod(c, max_dist)

func get_lanternmouth_node() -> Node3D:
	if not active_chunks.has(LanternmouthTerrain.CHUNK_COORD):
		return null
	var entry: Dictionary = active_chunks[LanternmouthTerrain.CHUNK_COORD] as Dictionary
	var lm := entry.get("lanternmouth_node", null) as Node3D
	return lm if (lm != null and is_instance_valid(lm)) else null

func sync_atmosphere(day: float, gold: float, twi: float, squall: float, haze_col: Color, dt := 0.0) -> void:
	var lm := get_lanternmouth_node()
	if lm != null and lm.has_method("sync_atmosphere"):
		lm.call("sync_atmosphere", day, gold, twi, squall, haze_col, dt)

func update_streaming(focus_pos: Vector3, force_load := false) -> Dictionary:
	var c_here := chunk_coord(focus_pos)
	var loaded_now := 0
	var unloaded_now := 0

	# Evict stale chunks outside KEEP_RING so GPU & memory stay bounded!
	var keys := active_chunks.keys()
	for k in keys:
		var kv: Vector2i = k
		if maxi(absi(kv.x - c_here.x), absi(kv.y - c_here.y)) > KEEP_RING:
			_unload_chunk(kv)
			unloaded_now += 1

	# Stream chunks near the frontier threshold (>= 3,800 m) or when explicitly forced
	if force_load or Vector2(focus_pos.x, focus_pos.z).length() >= FRONTIER_MIN_R - CHUNK_SIZE * 1.15:
		for dx in range(-LOAD_RING, LOAD_RING + 1):
			for dz in range(-LOAD_RING, LOAD_RING + 1):
				var key := Vector2i(c_here.x + dx, c_here.y + dz)
				if is_frontier_chunk(key.x, key.y) and not active_chunks.has(key):
					_load_chunk(key)
					loaded_now += 1

	return {
		"active_chunks": active_chunks.size(),
		"loaded_now": loaded_now,
		"unloaded_now": unloaded_now,
		"chunk": c_here,
		"in_frontier": is_frontier_chunk(c_here.x, c_here.y),
	}
