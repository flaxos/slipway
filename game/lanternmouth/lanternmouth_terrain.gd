extends Node3D
## Lanternmouth Bay · Handcrafted Relief-Derived Frontier Harbour (Sprints LB-1..LB-5).
## Occupies fixed Frontier address `chunk_-6_1` (world origin `(-5400, 0, 900)`), facing
## First Light Bay via its wide eastern entrance (*The Lantern Narrows*).
##
## Features:
##   - Exact 493x501 float32 heightfield (`surface.bin`, STEP = 1.8 m) with instant HeightMapShape3D
##     collision on layer `1 << 5` (ShoreContact.TERRAIN) — zero streaming stalls!
##   - Multi-LOD sandstone terrain (LOD0/LOD1/LOD2) + clustered coastal gums + handcrafted Blender
##     prior-habitation props (Watchfire Head beacon ruin, derelict jetty cairns, coastal gum groves).
##   - Static analytical `floor_at`, `normal_at`, `walkable_floor_y`, `beach_wade_floor`,
##     `step_ashore_spot`, `zone_id_at`, and `surface_name` queries shared by walking, swimming,
##     construction, power, logistics, navigation, and discovery.

const Archipelago = preload("res://game/terrain/archipelago.gd")
const ShoreContact = preload("res://game/shore_contact.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const Palette = preload("res://game/palette.gd")
const LIGHTHOUSE_BEAM_SHADER := preload("res://game/shaders/lighthouse_beam.gdshader")

const CHUNK_COORD := Vector2i(-6, 1)
const CHUNK_ID := "chunk_-6_1"
const DISPLAY_NAME := "Lanternmouth Bay"
const WORLD_CENTER := Vector3(-5400.0, 0.0, 900.0)
const SURVEY_RADIUS_M := 485.0
const MATCH_RADIUS_M := 460.0

const WIDTH := 493
const DEPTH := 501
const STEP := 1.8
const HALF_EXTENT_X := (WIDTH - 1) * STEP * 0.5   ## 442.8 m
const HALF_EXTENT_Z := (DEPTH - 1) * STEP * 0.5   ## 450.0 m
const WALKABLE_MIN_NY := 0.66                     ## ~48.7 deg cliff-climb block

# Relief-verified local coordinates (add WORLD_CENTER for world coordinates)
const EASTERN_APPROACH_LOCAL := Vector3(538.0, 87.0, -47.0)
const NARROWS_HARBOUR_LOCAL := Vector3(274.0, 0.9, -47.0)
const WATCHFIRE_HEAD_LOCAL := Vector3(268.2, 27.90, -145.8)
const REDSTONE_POINT_LOCAL := Vector3(171.0, 20.26, 160.2)
const INNER_BAY_SHORE_LOCAL := Vector3(81.0, 1.15, -124.2)     ## Mainland-connected Lantern Basin Harbour shore
const INNER_BAY_WATER_LOCAL := Vector3(76.0, 0.9, -102.0)      ## Deep -5.0 m open mooring right off Lantern Basin shore
const NORTH_BEACH_LOCAL := Vector3(-109.8, 1.14, -388.8)       ## Galewatch Strand
const NORTH_CLIFFS_LOCAL := Vector3(-14.4, 33.81, -345.6)      ## Galewatch Ridge
const WEST_BEACH_LOCAL := Vector3(-394.2, 1.34, -207.0)        ## Saltcreek Strand
const WEST_QUARRY_RIM_LOCAL := Vector3(-55.8, 25.17, -84.6)    ## Ochre Escarpment
const WEST_QUARRY_UPPER_LOCAL := Vector3(-221.4, 29.54, -66.6) ## Upper Quarry Bench
const SOUTH_BEACH_LOCAL := Vector3(-111.6, 1.37, 388.8)        ## Cedarstrand Cove
const SOUTH_TIMBER_LOCAL := Vector3(-142.2, 12.59, 302.4)      ## Cedarstrand Terrace
const SOUTH_COVE_LOCAL := Vector3(70.2, 3.35, 207.0)           ## South Basin Cove

const SURFACE_BIN_PATH := "res://game/lanternmouth/surface.bin"
const LOD0_PATH := "res://game/lanternmouth/lanternmouth_lod0.glb"
const LOD1_PATH := "res://game/lanternmouth/lanternmouth_lod1.glb"
const LOD2_PATH := "res://game/lanternmouth/lanternmouth_lod2.glb"
const FOLIAGE_PATH := "res://game/lanternmouth/lanternmouth_foliage.glb"
const CLIFF_SHADER_PATH := "res://game/lanternmouth/lanternmouth_cliff.gdshader"

const PROP_WATCHFIRE_BEACON := "res://game/assets/props/lb_watchfire_beacon.glb"
const PROP_DERELICT_CAIRN := "res://game/assets/props/lb_derelict_jetty_cairn.glb"
const PROP_GUM_CLUSTER := "res://game/assets/props/lb_coastal_gum_cluster.glb"
const PROP_QUARRY_DERRICK := "res://game/assets/props/lb_sandstone_quarry_derrick.glb"
const PROP_SHIPYARD_SLIP := "res://game/assets/props/lb_harbour_shipyard_slip.glb"

static var _elevations: PackedFloat32Array = PackedFloat32Array()
static var _elev_loaded := false
static var _cached_heightmap: HeightMapShape3D = null
static var _cached_meshes: Dictionary = {}   ## path -> ArrayMesh
static var _cached_prop_scenes: Dictionary = {}  ## path -> PackedScene / Node3D template
static var _shared_cliff_mat: ShaderMaterial = null
static var _shared_foliage_mat: StandardMaterial3D = null

var _cliff_mat: ShaderMaterial = null
var _beacon_node: Node3D = null
var _beacon_rotor: Node3D = null
var _beacon_lens_glow: MeshInstance3D = null
var _beacon_beam: MeshInstance3D = null
var _beacon_light: OmniLight3D = null
var _beacon_lit := false
var _props_root: Node3D = null

# ------------------------------------------------------------------------------------------------
# Static Analytical Heightfield & Geography Queries
# ------------------------------------------------------------------------------------------------
static func _ensure_elevations() -> void:
	if _elev_loaded:
		return
	_elev_loaded = true
	if not FileAccess.file_exists(SURFACE_BIN_PATH):
		push_error("LanternmouthTerrain: missing " + SURFACE_BIN_PATH)
		return
	var bytes := FileAccess.get_file_as_bytes(SURFACE_BIN_PATH)
	var arr := bytes.to_float32_array()
	if arr.size() == WIDTH * DEPTH:
		_elevations = arr
	else:
		push_error("LanternmouthTerrain: unexpected surface.bin length %d" % arr.size())

static func local_to_world(local_p: Vector3) -> Vector3:
	return WORLD_CENTER + local_p

static func world_to_local_pos(world_p: Vector3) -> Vector3:
	return world_p - WORLD_CENTER

static func is_in_bounds(world_pos: Vector3, pad := 4.0) -> bool:
	var dx := absf(world_pos.x - WORLD_CENTER.x)
	var dz := absf(world_pos.z - WORLD_CENTER.z)
	return dx <= HALF_EXTENT_X + pad and dz <= HALF_EXTENT_Z + pad

static func is_lanternmouth_chunk(cx: int, cz: int) -> bool:
	return cx == CHUNK_COORD.x and cz == CHUNK_COORD.y

static func is_lanternmouth_chunk_id(chunk_id: String) -> bool:
	return chunk_id == CHUNK_ID

## Exact bilinear-triangulated relief elevation matching surface.bin & HeightMapShape3D.
static func raw_floor_at(world_pos: Vector3) -> float:
	if not is_in_bounds(world_pos, 0.0):
		return -5.0
	_ensure_elevations()
	if _elevations.is_empty():
		return -5.0
	var p := world_pos - WORLD_CENTER
	var gx := p.x / STEP + float(WIDTH - 1) * 0.5
	var gz := p.z / STEP + float(DEPTH - 1) * 0.5
	var col := floori(gx)
	var row := floori(gz)
	if col < 0 or row < 0 or col >= WIDTH - 1 or row >= DEPTH - 1:
		return -5.0
	var idx := row * WIDTH + col
	var u := gx - float(col)
	var v := gz - float(row)
	var a := _elevations[idx]
	var b := _elevations[idx + 1]
	var c := _elevations[idx + WIDTH]
	var d := _elevations[idx + WIDTH + 1]
	if u + v <= 1.0:
		return WORLD_CENTER.y + a + u * (b - a) + v * (c - a)
	return WORLD_CENTER.y + d + (1.0 - u) * (c - d) + (1.0 - v) * (b - d)

## Surface normal sampled cleanly via central finite differences over surface.bin.
static func normal_at(world_pos: Vector3) -> Vector3:
	if not is_in_bounds(world_pos, 0.0):
		return Vector3.UP
	var eps := STEP
	var hl := raw_floor_at(world_pos + Vector3(-eps, 0.0, 0.0))
	var hr := raw_floor_at(world_pos + Vector3(eps, 0.0, 0.0))
	var hb := raw_floor_at(world_pos + Vector3(0.0, 0.0, -eps))
	var hf := raw_floor_at(world_pos + Vector3(0.0, 0.0, eps))
	return Vector3(hl - hr, 2.0 * eps, hb - hf).normalized()

## Walkable floor query for PilotWalk / BayMain (`-1000.0` sentinel on deep water or sheer cliffs).
static func walkable_floor_y(world_pos: Vector3, current_y: float, allow_wade := true) -> float:
	if not is_in_bounds(world_pos, 0.0):
		return -1000.0
	var h := raw_floor_at(world_pos)
	var min_y := PilotWalk.WADE_TO_SWIM_Y if allow_wade else 0.10
	if h < min_y:
		return -1000.0
	if current_y > -500.0 and absf(h - current_y) > 3.25:
		return -1000.0
	var n := normal_at(world_pos)
	# Enforce walkable slope across all above-surf terrain (> 0.15 m) so sheer sea cliffs reject swim haul-out!
	if h > 0.15 and n.y < WALKABLE_MIN_NY:
		return -1000.0
	return h

## Sloping sandy beach / sheltered shore wade query for seamless Swim <-> Wade <-> Walk.
static func beach_wade_floor(world_pos: Vector3) -> float:
	if not is_in_bounds(world_pos, 0.0):
		return -1000.0
	var h := raw_floor_at(world_pos)
	if h < -0.78 or h > 2.35:
		return -1000.0
	var n := normal_at(world_pos)
	if n.y < 0.72:
		return -1000.0
	return h

static func zone_id_at(world_pos: Vector3) -> String:
	if not is_in_bounds(world_pos, 140.0):
		return ""
	var lp := world_pos - WORLD_CENTER
	if Vector2(lp.x - WATCHFIRE_HEAD_LOCAL.x, lp.z - WATCHFIRE_HEAD_LOCAL.z).length() <= 62.0:
		return "watchfire_head"
	if Vector2(lp.x - REDSTONE_POINT_LOCAL.x, lp.z - REDSTONE_POINT_LOCAL.z).length() <= 72.0:
		return "redstone_point"
	if Vector2(lp.x - NARROWS_HARBOUR_LOCAL.x, lp.z - NARROWS_HARBOUR_LOCAL.z).length() <= 115.0 and lp.y < 85.0:
		return "lantern_narrows"
	if Vector2(lp.x - NORTH_BEACH_LOCAL.x, lp.z - NORTH_BEACH_LOCAL.z).length() <= 125.0 and lp.y < 14.0:
		return "galewatch_strand"
	if Vector2(lp.x - WEST_BEACH_LOCAL.x, lp.z - WEST_BEACH_LOCAL.z).length() <= 135.0 and lp.y < 14.0:
		return "saltcreek_strand"
	if Vector2(lp.x - SOUTH_BEACH_LOCAL.x, lp.z - SOUTH_BEACH_LOCAL.z).length() <= 145.0 or lp.z > 155.0:
		return "south_beaches"
	if lp.z < -200.0:
		return "north_cliffs"
	if lp.x < -30.0 and lp.z >= -200.0 and lp.z <= 155.0:
		return "west_quarry"
	return "inner_bay"

static func surface_name(world_pos: Vector3) -> String:
	if not is_in_bounds(world_pos, 20.0):
		return ""
	match zone_id_at(world_pos):
		"watchfire_head":
			return "Lanternmouth · Watchfire Head"
		"redstone_point":
			return "Lanternmouth · Redstone Point"
		"galewatch_strand":
			return "Lanternmouth · Galewatch Strand"
		"saltcreek_strand":
			return "Lanternmouth · Saltcreek Strand"
		"north_cliffs":
			return "Lanternmouth · Galewatch Ridge"
		"west_quarry":
			return "Lanternmouth · Ochre Escarpment"
		"south_beaches":
			return "Lanternmouth · Cedarstrand Cove"
		"lantern_narrows":
			return "Lanternmouth · The Lantern Narrows"
		_:
			return "Lanternmouth · Lantern Basin"

## Canonical beaches & basin landings where seaplanes and skiffs can step ashore via [E].
static func landing_anchors() -> Array[Dictionary]:
	return [
		{"id": "inner_bay", "name": "Lanternmouth · Lantern Basin Shore", "pos": local_to_world(INNER_BAY_SHORE_LOCAL), "water": local_to_world(INNER_BAY_WATER_LOCAL)},
		{"id": "galewatch_strand", "name": "Lanternmouth · Galewatch Strand", "pos": local_to_world(NORTH_BEACH_LOCAL), "water": local_to_world(NORTH_BEACH_LOCAL + Vector3(0.0, -0.24, -22.0))},
		{"id": "saltcreek_strand", "name": "Lanternmouth · Saltcreek Strand", "pos": local_to_world(WEST_BEACH_LOCAL), "water": local_to_world(WEST_BEACH_LOCAL + Vector3(-22.0, -0.44, 0.0))},
		{"id": "cedarstrand_cove", "name": "Lanternmouth · Cedarstrand Cove", "pos": local_to_world(SOUTH_BEACH_LOCAL), "water": local_to_world(SOUTH_BEACH_LOCAL + Vector3(0.0, -0.47, 22.0))},
		{"id": "south_cove", "name": "Lanternmouth · South Basin Cove", "pos": local_to_world(Vector3(70.2, 1.35, 198.0)), "water": local_to_world(Vector3(70.2, 0.9, 174.0))},
	]

## Returns nearest safe dry/shallow beach or inner basin landing point for [E] step ashore / reboard.
static func step_ashore_spot(vessel_pos: Vector3, max_reach := 52.0) -> Dictionary:
	if not is_in_bounds(vessel_pos, max_reach + 16.0) or vessel_pos.y > 7.5:
		return {}
	var best := {}
	var best_d := max_reach
	# 1) Check canonical beaches & Inner Bay shore anchors first
	for a in landing_anchors():
		var ap: Vector3 = a["pos"]
		var ay := raw_floor_at(ap)
		var d := Vector2(vessel_pos.x - ap.x, vessel_pos.z - ap.z).length()
		if d < best_d and ay >= 0.45 and ay <= 3.5:
			best_d = d
			best = {"pos": Vector3(ap.x, ay, ap.z), "name": str(a["name"]), "distance": d, "anchor_id": str(a["id"])}
	# 2) Also probe local shoreline ring so landing anywhere along a gentle beach works naturally
	var ring_max := minf(max_reach, 32.0)
	for rad in [8.0, 14.0, 20.0, 28.0]:
		if float(rad) >= best_d or float(rad) > ring_max:
			break
		for di in 16:
			var ang := float(di) * (TAU / 16.0)
			var cand := Vector3(vessel_pos.x + cos(ang) * float(rad), 0.0, vessel_pos.z + sin(ang) * float(rad))
			if not is_in_bounds(cand, 0.0):
				continue
			var h := raw_floor_at(cand)
			if h < 0.55 or h > 2.25:
				continue
			var n := normal_at(cand)
			if n.y < 0.80:
				continue
			var d2 := Vector2(vessel_pos.x - cand.x, vessel_pos.z - cand.z).length()
			if d2 < best_d:
				best_d = d2
				best = {"pos": Vector3(cand.x, h, cand.z), "name": surface_name(cand), "distance": d2, "anchor_id": zone_id_at(cand)}
		if not best.is_empty():
			break
	return best

## Distance from any point inside Lanternmouth Bay to the nearest shallow water / shoreline edge
## (used by BayBuilder & BayEngineering for shore/pier/wharf anchoring across the sheltered bay).
static func dist_to_waterline(world_pos: Vector3, search_radius := 24.0) -> float:
	if not is_in_bounds(world_pos, 0.0):
		return 999.0
	var h0 := raw_floor_at(world_pos)
	if h0 <= 0.15:
		return 0.0
	var best := search_radius + 1.0
	for rad in [4.0, 8.0, 12.0, 16.0, 20.0, 24.0]:
		if float(rad) > search_radius:
			break
		for di in 12:
			var ang := float(di) * (TAU / 12.0)
			var p := Vector3(world_pos.x + cos(ang) * float(rad), 0.0, world_pos.z + sin(ang) * float(rad))
			if raw_floor_at(p) <= 0.15:
				best = minf(best, float(rad))
				break
		if best <= search_radius:
			return best
	return 999.0

# ------------------------------------------------------------------------------------------------
# Cached Resource Loaders (Zero Reload Stall on Chunk Streaming)
# ------------------------------------------------------------------------------------------------
static func _load_glb_first_mesh(res_path: String) -> ArrayMesh:
	if _cached_meshes.has(res_path):
		return _cached_meshes[res_path] as ArrayMesh
	if not FileAccess.file_exists(res_path):
		push_error("LanternmouthTerrain: missing GLB " + res_path)
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(res_path, st) != OK:
		push_error("LanternmouthTerrain: failed to parse GLB " + res_path)
		return null
	var root_n := doc.generate_scene(st) as Node3D
	if root_n == null:
		return null
	var found_mesh: ArrayMesh = null
	for c in root_n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh != null:
			found_mesh = mi.mesh as ArrayMesh
			break
	root_n.free()
	if found_mesh != null:
		_cached_meshes[res_path] = found_mesh
	return found_mesh

static func _instantiate_prop_glb(res_path: String) -> Node3D:
	if not _cached_prop_scenes.has(res_path):
		if not FileAccess.file_exists(res_path):
			return null
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(res_path, st) != OK:
			return null
		var tmpl := doc.generate_scene(st) as Node3D
		if tmpl == null:
			return null
		var ps := PackedScene.new()
		_sanitize_prop_materials(tmpl)
		_set_owner_recursive(tmpl, tmpl)
		ps.pack(tmpl)
		tmpl.free()
		_cached_prop_scenes[res_path] = ps
	var packed := _cached_prop_scenes.get(res_path) as PackedScene
	return packed.instantiate() as Node3D if packed != null else null

static func _sanitize_prop_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm is StandardMaterial3D:
					var dup := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
					# Clear GLTF doubleSided so NPRPipeline applies Ghibli 3-band toon shading cleanly
					# and suppress harsh white specular glare under Compatibility (--low) lighting!
					dup.cull_mode = BaseMaterial3D.CULL_BACK
					dup.roughness = maxf(dup.roughness, 0.74)
					dup.metallic_specular = 0.08
					var c := dup.albedo_color
					var luma := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
					if luma > 0.48:
						# Tone pale/bleached corrugated roofs & sandstone blocks into warm coastal steel/ochre
						dup.albedo_color = c.lerp(Color("#607988") if dup.metallic > 0.25 else Color("#8f6f4d"), 0.62)
					mi.mesh.surface_set_material(si, dup)
	for ch in node.get_children():
		_sanitize_prop_materials(ch)

static func _set_owner_recursive(node: Node, own: Node) -> void:
	for c in node.get_children():
		c.owner = own
		_set_owner_recursive(c, own)

static func _get_shared_cliff_mat() -> ShaderMaterial:
	if _shared_cliff_mat != null:
		return _shared_cliff_mat
	_shared_cliff_mat = ShaderMaterial.new()
	_shared_cliff_mat.shader = preload(CLIFF_SHADER_PATH)
	var nor := Archipelago._load_shared_tex(Archipelago.POLYHAVEN_ROCK_NOR)
	var rough := Archipelago._load_shared_tex(Archipelago.POLYHAVEN_ROCK_ROUGH)
	if nor != null and rough != null:
		_shared_cliff_mat.set_shader_parameter("rock_normal", nor)
		_shared_cliff_mat.set_shader_parameter("rock_roughness", rough)
		_shared_cliff_mat.set_shader_parameter("use_rock_maps", 1.0)
	else:
		_shared_cliff_mat.set_shader_parameter("use_rock_maps", 0.0)
	return _shared_cliff_mat

static func _get_shared_foliage_mat() -> StandardMaterial3D:
	if _shared_foliage_mat != null:
		return _shared_foliage_mat
	_shared_foliage_mat = StandardMaterial3D.new()
	_shared_foliage_mat.albedo_color = Color.WHITE
	_shared_foliage_mat.vertex_color_use_as_albedo = true
	_shared_foliage_mat.roughness = 0.86
	_shared_foliage_mat.metallic = 0.0
	return _shared_foliage_mat

static func _get_shared_heightmap() -> HeightMapShape3D:
	if _cached_heightmap != null:
		return _cached_heightmap
	_ensure_elevations()
	if _elevations.size() != WIDTH * DEPTH:
		return null
	var hm := HeightMapShape3D.new()
	hm.map_width = WIDTH
	hm.map_depth = DEPTH
	hm.map_data = _elevations
	_cached_heightmap = hm
	return _cached_heightmap

# ------------------------------------------------------------------------------------------------
# Runtime Scene Assembly (Multi-LOD Relief, HeightMapShape3D, Wild Coastal Landmarks)
# ------------------------------------------------------------------------------------------------
func _ready() -> void:
	name = "LanternmouthBay"
	_ensure_elevations()
	_cliff_mat = _get_shared_cliff_mat()
	_build_terrain_lods()
	_build_collision()
	_build_wild_landmarks()

func _build_terrain_lods() -> void:
	var lod_specs := [
		["TerrainLOD0", LOD0_PATH, 0.0, 860.0, 0.0, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON],
		["TerrainLOD1", LOD1_PATH, 860.0, 2100.0, 0.0, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON],
		["TerrainLOD2", LOD2_PATH, 2100.0, 5400.0, 0.0, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
	]
	for sp in lod_specs:
		var m := _load_glb_first_mesh(str(sp[1]))
		if m == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = str(sp[0])
		mi.mesh = m
		mi.material_override = _cliff_mat
		mi.visibility_range_begin = float(sp[2])
		mi.visibility_range_end = float(sp[3])
		mi.visibility_range_begin_margin = float(sp[4])
		mi.visibility_range_end_margin = float(sp[5])
		mi.cast_shadow = int(sp[6]) as GeometryInstance3D.ShadowCastingSetting
		add_child(mi)

	var fol_mesh := _load_glb_first_mesh(FOLIAGE_PATH)
	if fol_mesh != null:
		var fmi := MeshInstance3D.new()
		fmi.name = "LanternmouthFoliage"
		fmi.mesh = fol_mesh
		fmi.material_override = _get_shared_foliage_mat()
		fmi.visibility_range_begin = 0.0
		fmi.visibility_range_end = 1150.0
		fmi.visibility_range_end_margin = 95.0
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(fmi)

func _build_collision() -> void:
	var hm := _get_shared_heightmap()
	if hm == null:
		return
	var body := StaticBody3D.new()
	body.name = "LanternmouthTerrainCollision"
	body.collision_layer = ShoreContact.TERRAIN
	body.collision_mask = 0
	body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	var col := CollisionShape3D.new()
	col.name = "HeightMapCollider"
	col.shape = hm
	# Scale X/Z by STEP=1.8m so sample (col, row) sits exactly at ((col - 246)*1.8, elev, (row - 250)*1.8)
	col.scale = Vector3(STEP, 1.0, STEP)
	body.add_child(col)
	add_child(body)

func _build_wild_landmarks() -> void:
	_props_root = Node3D.new()
	_props_root.name = "WildCoastalLandmarks"
	add_child(_props_root)

	# 1) Watchfire Head entrance beacon ruin (sits majestically atop northern jaw facing east)
	var wf_y := raw_floor_at(local_to_world(WATCHFIRE_HEAD_LOCAL))
	var wf_pos := Vector3(WATCHFIRE_HEAD_LOCAL.x, wf_y - 0.12, WATCHFIRE_HEAD_LOCAL.z)
	_beacon_node = _instantiate_prop_glb(PROP_WATCHFIRE_BEACON)
	if _beacon_node != null:
		_beacon_node.name = "WatchfireHeadBeacon"
		_beacon_node.position = wf_pos
		_beacon_node.rotation.y = -0.35
		_tag_prop_lod(_beacon_node, 2600.0)
		_props_root.add_child(_beacon_node)
		_beacon_rotor = _beacon_node.find_child("Rotor_BeaconLens", true, false) as Node3D
		# Solid sandstone tower cylinder collider (excludes sweeping upper air)
		var b_cyl := CylinderShape3D.new()
		b_cyl.radius = 2.45
		b_cyl.height = 10.4
		ShoreContact.solid(_beacon_node, b_cyl, Vector3(0.0, 5.2, 0.0))
		# Twin 180-deg sweeping volumetric lighthouse beams (shared lighthouse_beam.gdshader: blend_add + depth_draw_never!)
		var beam_len := 155.0
		var tilt_rad := deg_to_rad(8.0)
		var dir_a := Vector3(0.0, -sin(tilt_rad), -cos(tilt_rad))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.56
		cone.bottom_radius = 10.5
		cone.height = beam_len
		cone.radial_segments = 16
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		var bm := ShaderMaterial.new()
		bm.shader = LIGHTHOUSE_BEAM_SHADER
		bm.set_shader_parameter("beam_color", Color("#ffd97d"))
		bm.set_shader_parameter("cone_length", beam_len)
		bm.set_shader_parameter("intensity", 0.72)
		bm.set_shader_parameter("mist_drift", 0.45)

		_beacon_beam = MeshInstance3D.new()
		_beacon_beam.name = "WatchfireBeamCone"
		_beacon_beam.mesh = cone
		_beacon_beam.material_override = bm
		_beacon_beam.position = dir_a * (0.85 + beam_len * 0.5)
		_beacon_beam.rotation.x = PI * 0.5 - tilt_rad
		_beacon_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beacon_beam.visible = false

		# Dedicated Fresnel core glow mesh toggled on relight (never mutates shared Forward+ _toon_cache!)
		_beacon_lens_glow = MeshInstance3D.new()
		_beacon_lens_glow.name = "WatchfireLensGlow"
		var lcore := CylinderMesh.new()
		lcore.top_radius = 0.56
		lcore.bottom_radius = 0.56
		lcore.height = 0.98
		lcore.radial_segments = 12
		_beacon_lens_glow.mesh = lcore
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Palette.AMBER_GLOW
		lm.emission_enabled = true
		lm.emission = Palette.AMBER_GLOW
		lm.emission_energy_multiplier = 2.8
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beacon_lens_glow.material_override = lm
		_beacon_lens_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beacon_lens_glow.visible = false

		var beam_opp_holder := Node3D.new()
		beam_opp_holder.name = "WatchfireBeamOppHolder"
		beam_opp_holder.rotation.y = PI
		var opp_beam := MeshInstance3D.new()
		opp_beam.name = "WatchfireBeamConeOpp"
		opp_beam.mesh = cone
		opp_beam.material_override = bm
		opp_beam.position = dir_a * (0.85 + beam_len * 0.5)
		opp_beam.rotation.x = PI * 0.5 - tilt_rad
		opp_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam_opp_holder.add_child(opp_beam)
		_beacon_lens_glow.add_child(beam_opp_holder)

		if _beacon_rotor != null:
			_beacon_rotor.add_child(_beacon_beam)
			_beacon_rotor.add_child(_beacon_lens_glow)
		else:
			_beacon_beam.position = Vector3(0.0, 8.1, 0.0) + dir_a * (0.85 + beam_len * 0.5)
			_beacon_lens_glow.position = Vector3(0.0, 8.1, 0.0)
			_beacon_node.add_child(_beacon_beam)
			_beacon_node.add_child(_beacon_lens_glow)
		_beacon_light = OmniLight3D.new()
		_beacon_light.light_color = Palette.AMBER_GLOW
		_beacon_light.light_energy = 3.2
		_beacon_light.omni_range = 48.0
		_beacon_light.position = Vector3(0.0, 8.15, 0.0)
		_beacon_light.visible = false
		_beacon_node.add_child(_beacon_light)

	# 2) Traces of prior habitation: weathered derelict jetty cairns seated on verified flat mainland benches
	var cairn_spots := [
		["Cairn_LanternBasin", Vector3(81.0, 0.0, -126.0), 0.12],
		["Cairn_GalewatchStrand", Vector3(-109.8, 0.0, -392.4), 0.15],
		["Cairn_SaltcreekStrand", Vector3(-394.2, 0.0, -185.4), -1.42],
		["Cairn_CedarstrandCove", Vector3(-97.2, 0.0, 387.0), 3.02],
		["Cairn_RedstonePoint", Vector3(171.0, 0.0, 160.2), 0.65],
	]
	for cs in cairn_spots:
		var lp: Vector3 = cs[1]
		var gy := raw_floor_at(local_to_world(lp))
		if gy < 0.25:
			continue
		var cnode := _instantiate_prop_glb(PROP_DERELICT_CAIRN)
		if cnode == null:
			continue
		cnode.name = str(cs[0])
		cnode.position = Vector3(lp.x, gy - 0.10, lp.z)
		cnode.rotation.y = float(cs[2])
		_tag_prop_lod(cnode, 1100.0)
		_props_root.add_child(cnode)

	# 3) Sculpted wind-bent coastal gum groves seated on verified flat clifftop & cove benches
	var grove_spots := [
		[Vector3(237.6, 0.0, -136.8), 0.4, 1.15],
		[Vector3(171.0, 0.0, 126.0), 2.1, 1.22],
		[Vector3(-28.8, 0.0, -354.6), 1.3, 1.20],
		[Vector3(-78.0, 0.0, -64.0), 2.7, 1.18],
		[Vector3(-147.6, 0.0, 302.4), 0.9, 1.25],
		[Vector3(66.6, 0.0, 216.0), 1.8, 1.12],
		[Vector3(-133.2, 0.0, -383.4), 2.4, 1.08],
		[Vector3(-372.6, 0.0, -226.8), 0.7, 1.12],
	]
	for gi in grove_spots.size():
		var gs: Array = grove_spots[gi]
		var gp: Vector3 = gs[0]
		var gy := raw_floor_at(local_to_world(gp))
		if gy < 1.2:
			continue
		var gnode := _instantiate_prop_glb(PROP_GUM_CLUSTER)
		if gnode == null:
			continue
		gnode.name = "CoastalGumGrove_%d" % gi
		gnode.position = Vector3(gp.x, gy - 0.14, gp.z)
		gnode.rotation.y = float(gs[1])
		var sc := float(gs[2])
		gnode.scale = Vector3(sc, sc, sc)
		_tag_prop_lod(gnode, 1450.0)
		_props_root.add_child(gnode)

static func _tag_prop_lod(node: Node, max_dist: float) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.visibility_range_end = max_dist
		gi.visibility_range_end_margin = 110.0
	for c in node.get_children():
		_tag_prop_lod(c, max_dist)

func set_beacon_lit(lit: bool) -> void:
	_beacon_lit = lit
	if _beacon_beam != null:
		_beacon_beam.visible = lit
	if _beacon_light != null:
		_beacon_light.visible = lit
	if _beacon_lens_glow != null:
		_beacon_lens_glow.visible = lit

func sync_atmosphere(day: float, gold: float, twi: float, squall: float, haze_col: Color, dt := 0.0) -> void:
	if _cliff_mat != null:
		_cliff_mat.set_shader_parameter("daylight_factor", day)
		_cliff_mat.set_shader_parameter("golden_factor", gold)
		_cliff_mat.set_shader_parameter("squall_factor", squall)
		_cliff_mat.set_shader_parameter("haze_tint", Vector3(haze_col.r, haze_col.g, haze_col.b))
	if _beacon_lit and _beacon_rotor != null and dt > 0.0:
		_beacon_rotor.rotation.y = wrapf(_beacon_rotor.rotation.y + dt * 0.72, -PI, PI)
	if _beacon_light != null and _beacon_lit:
		_beacon_light.light_energy = lerpf(4.8, 2.2, day) + gold * 1.4 + twi * 0.8
	if _beacon_beam != null and _beacon_lit:
		var bm := _beacon_beam.material_override as ShaderMaterial
		if bm != null:
			var beam_int := clampf(lerpf(0.86, 0.24, day) + gold * 0.16 + twi * 0.18 + squall * 0.14, 0.20, 1.15)
			bm.set_shader_parameter("intensity", beam_int)

static func clear_static_caches() -> void:
	_cached_heightmap = null
	_cached_meshes.clear()
	_cached_prop_scenes.clear()
	_shared_cliff_mat = null
	_shared_foliage_mat = null
