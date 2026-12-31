extends "res://game/terrain/archipelago.gd"
## Grand Archipelago Outer Regions, Living Sunbreak Wooden Pontoon Villages,
## Colossal Tethered Hot-Spring Balloon Sky-Hub (Solstice), Red-Arch Pirate Reef,
## and Cloud-Deck Citadel (Milestone R1).
## Sits cleanly as a sibling node to VerdigrisCoast so every existing route & test stays clear.

const Biomes = preload("res://game/biomes.gd")
const LivingWorld = preload("res://game/living_world.gd")
const TerrainStamp = preload("res://game/terrain/terrain_stamp.gd")
const Slipway = preload("res://game/world/living_slipway.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const SKY_HUBS := [
	{
		"id": "solstice_hub",
		"name": "Solstice Balloon Sky-Hub",
		"pos": Biomes.SOLSTICE_HUB,
		"half": Vector2(62.0, 17.5),
		"region": Biomes.CALDERA,
	},
	{
		"id": "highspire_citadel",
		"name": "Highspire Citadel Deck",
		"pos": Biomes.HIGHSPIRE_CITADEL,
		"half": Vector2(66.0, 17.5),
		"region": Biomes.CITADEL,
	},
]

const HOT_SPRINGS := [
	{"id": "solstice_spring", "name": "Solstice Geothermal Cauldron", "pos": Biomes.SOLSTICE_SPRING, "radius": 210.0, "top_y": 325.0, "lift": 9.8},
	{"id": "sulfur_spring", "name": "Sulfur Basin Hot Spring", "pos": Biomes.SULFUR_SPRING, "radius": 145.0, "top_y": 270.0, "lift": 8.2},
	{"id": "amber_spring", "name": "Amber Vent Hot Spring", "pos": Biomes.AMBER_SPRING, "radius": 145.0, "top_y": 270.0, "lift": 8.2},
]

var _mats: Dictionary = {}
var _rock_mat: Material
var _masonry_mat: Material
var _crags: Array[ArrayMesh] = []
var _cloud_mat: Material

var _solstice_float_root: Node3D
var _moored_ships: Array[Dictionary] = []
var _steam_puffs: Array[Dictionary] = []
var caldera_steam_columns: Array[GPUParticles3D] = []
var _steam_mat: ShaderMaterial
var _windmills: Array[Node3D] = []
var _sway_pontoons: Array[Dictionary] = []
var _crowd_walkers: Array[Dictionary] = []
var _citadel_patrols: Array[Dictionary] = []
var _region_ships: Array[Dictionary] = []

func _apply_distance_lod(node: Node, max_dist := 1150.0, fade_margin := 140.0) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.visibility_range_end = max_dist
		gi.visibility_range_end_margin = fade_margin
	for c in node.get_children():
		_apply_distance_lod(c, max_dist, fade_margin)

func _add_crowd_walker(parent: Node3D, a: Vector3, b: Vector3, coat_col: Color, hat_col: Color, speed_val: float, phase: float) -> void:
	var rig := Node3D.new()
	parent.add_child(rig)
	var coat_m := _mat("crowd_coat_" + coat_col.to_html(false), coat_col, 0.80)
	var hat_m := _mat("crowd_hat_" + hat_col.to_html(false), hat_col, 0.72)
	var skin_m := _mat("crowd_skin", Color("#eab98e"), 0.75)
	_cyl(rig, 0.24, 0.30, 0.92, Vector3(0, 0.95, 0), coat_m, 8)
	var hm := SphereMesh.new()
	hm.radius = 0.20
	hm.height = 0.40
	_mesh_node(rig, hm, Vector3(0, 1.56, 0), skin_m)
	_cyl(rig, 0.22, 0.26, 0.14, Vector3(0, 1.74, 0), hat_m, 8)
	_cyl(rig, 0.10, 0.12, 0.60, Vector3(-0.11, 0.30, 0), hat_m, 6)
	_cyl(rig, 0.10, 0.12, 0.60, Vector3(0.11, 0.30, 0), hat_m, 6)
	_apply_distance_lod(rig, 900.0, 90.0)
	_crowd_walkers.append({"node": rig, "a": a, "b": b, "speed": speed_val, "phase": phase})

func _add_market_stall(parent: Node3D, pos: Vector3, yaw: float, stripe_col: Color) -> void:
	var stall := Node3D.new()
	stall.position = pos
	stall.rotation.y = yaw
	parent.add_child(stall)
	var timber_dark := _mat("timber_dark", Color("#493324"), 0.90)
	var awning_m := _mat("stall_" + stripe_col.to_html(false), stripe_col, 0.86, 0.0, 0.0, true)
	var glow := _mat("glow_win", Color("#ffb756"), 0.4, 0.0, 1.45)
	_box(stall, Vector3(3.4, 0.95, 1.7), Vector3(0, 0.48, 0), timber_dark)
	for sx in [-1.5, 1.5]:
		_cyl(stall, 0.09, 0.10, 2.7, Vector3(sx, 1.35, -0.7), timber_dark, 6)
	_box(stall, Vector3(3.8, 0.12, 2.4), Vector3(0, 2.65, 0.15), awning_m, Vector3(0.24, 0, 0))
	_box(stall, Vector3(0.28, 0.34, 0.28), Vector3(1.4, 2.15, 0.6), glow)
	_apply_distance_lod(stall, 1050.0, 120.0)

func _ready() -> void:
	pass

func setup(cloud_material: Material) -> void:
	_cloud_mat = cloud_material
	_rock_mat = shared_rock_material()
	_masonry_mat = shared_masonry_material()
	_crags = shared_crag_meshes()
	_build_sunbreak_shoals()
	_build_caldera_hot_springs()
	_build_red_arch_pirate_reef()
	_build_cloud_deck_citadel()
	_build_horizon_massifs()

func _mat(key: String, color: Color, rough := 0.84, metal := 0.0, glow := 0.0, double_sided := false) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

func _mesh_node(parent: Node3D, shape: Mesh, pos: Vector3, material: Material, rot := Vector3.ZERO, scl := Vector3.ONE, cast_shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh_node(parent, b, pos, material, rot)

func _cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, material: Material, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = sides
	return _mesh_node(parent, c, pos, material, rot)

func _solid_box(size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Contact.LAYER
	body.collision_mask = 0
	body.position = pos
	body.rotation = rot
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

func _rope_span(parent: Node3D, a: Vector3, b: Vector3, sag: float, radius: float, material: Material, segments := 7) -> void:
	var prev := a
	for i in range(1, segments + 1):
		var t := float(i) / float(segments)
		var pt := a.lerp(b, t) - Vector3.UP * (4.0 * sag * t * (1.0 - t))
		var seg := pt - prev
		var length := seg.length()
		if length > 0.05:
			var cyl := CylinderMesh.new()
			cyl.top_radius = radius
			cyl.bottom_radius = radius
			cyl.height = length
			cyl.radial_segments = 6
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.material_override = material
			mi.position = (prev + pt) * 0.5
			var up := seg / length
			var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
			var right := up.cross(ref).normalized()
			var fwd := right.cross(up).normalized()
			mi.basis = Basis(right, up, fwd)
			parent.add_child(mi)
		prev = pt

func _add_mesa(parent: Node3D, label: String, pos: Vector3, rx: float, rz: float, height: float, yaw: float, seed_id: int, cave_dir := -999.0, solid := true) -> void:
	var phase := fposmod(float(seed_id) * 1.37, TAU)
	var world_pos := pos + (parent.position if parent != self else Vector3.ZERO)
	var mi := mesa_landform(label, world_pos, Vector2(rx, rz), height, phase, 44, 20, 0.72, 0.36, cave_dir, 0.28 if cave_dir > -100.0 else 0.0, yaw)
	mi.material_override = _rock_mat
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = Contact.LAYER
		body.collision_mask = 0
		body.position = world_pos
		body.rotation.y = yaw
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = minf(rx, rz) * 0.70
		shape.height = height
		cs.shape = shape
		cs.position = Vector3.UP * (height * 0.46)
		body.add_child(cs)
		add_child(body)

func _add_wooden_home(parent: Node3D, pos: Vector3, yaw: float, scale_v := 1.0, roof_key := "roof_terra") -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = yaw
	h.scale = Vector3.ONE * scale_v
	parent.add_child(h)
	var wood_deck: Material = LivingWorld.make_timber_material(Color("#72533b"), 0.76)
	var wood_wall: Material = LivingWorld.make_timber_material(Color("#9e7450"), 1.05)
	var timber_dark := _mat("timber_dark", Color("#493324"), 0.90)
	var roof_mat: Material = LivingWorld.make_timber_material(Color("#7d3f31") if roof_key == "roof_terra" else Color("#3b585d"), 1.15)
	var glow_win := _mat("glow_win", Color("#ffae4a"), 0.4, 0.0, 1.45)
	var cloth_awning := _mat("cloth_awning", Color("#d8b97c"), 0.92, 0.0, 0.0, true)

	# Timber stilt porch + main cabin
	_box(h, Vector3(9.4, 0.48, 8.8), Vector3(0, 0.24, 0), wood_deck)
	for sx in [-4.0, 4.0]:
		for sz in [-3.8, 3.8]:
			_cyl(h, 0.22, 0.26, 3.8, Vector3(sx, -1.5, sz), timber_dark, 6)
	_box(h, Vector3(6.4, 4.0, 5.8), Vector3(0, 2.48, -0.4), wood_wall)
	# Pitched overhanging timber-shingle roof
	for side in [-1.0, 1.0]:
		_box(h, Vector3(4.3, 0.30, 7.2), Vector3(side * 1.85, 5.15, -0.4), roof_mat, Vector3(0, 0, -side * 0.42))
	# Framed mullioned cabin windows & porch awning
	for wx in [-1.3, 1.4]:
		_box(h, Vector3(1.56, 1.24, 0.08), Vector3(wx, 2.7, 2.51), timber_dark)
		_box(h, Vector3(1.32, 1.00, 0.12), Vector3(wx, 2.7, 2.52), glow_win)
		_box(h, Vector3(0.09, 1.20, 0.15), Vector3(wx, 2.7, 2.53), timber_dark)
		_box(h, Vector3(1.48, 0.09, 0.15), Vector3(wx, 2.7, 2.53), timber_dark)
	_box(h, Vector3(0.08, 1.24, 1.66), Vector3(3.21, 2.7, -0.4), timber_dark)
	_box(h, Vector3(0.12, 1.00, 1.42), Vector3(3.22, 2.7, -0.4), glow_win)
	_box(h, Vector3(0.15, 1.20, 0.09), Vector3(3.23, 2.7, -0.4), timber_dark)
	_box(h, Vector3(5.6, 0.12, 2.3), Vector3(0, 3.65, 3.15), cloth_awning, Vector3(0.24, 0, 0))
	# Porch posts + hanging lantern
	for sx in [-2.6, 2.6]:
		_cyl(h, 0.10, 0.12, 3.3, Vector3(sx, 2.0, 3.9), timber_dark, 6)
	_box(h, Vector3(0.36, 0.50, 0.36), Vector3(2.6, 2.85, 4.15), glow_win)
	# Chimney
	_box(h, Vector3(0.85, 2.4, 0.85), Vector3(-1.8, 5.7, -1.4), timber_dark)

func _add_windmill(parent: Node3D, pos: Vector3, height := 14.0, sail_radius := 6.8) -> void:
	var timber_dark := _mat("timber_dark", Color("#523a29"), 0.90)
	var stone := _mat("mill_stone", Color("#d8c8aa"), 0.88)
	var sail := _mat("mill_sail", Color("#f2e4c2"), 0.92, 0.0, 0.0, true)
	var roof := _mat("roof_terra", Color("#a34734"), 0.82)
	_cyl(parent, height * 0.14, height * 0.24, height, pos + Vector3.UP * (height * 0.5), stone, 8)
	_cyl(parent, 0.25, height * 0.18, height * 0.26, pos + Vector3.UP * (height * 1.10), roof, 8)
	var hub := Node3D.new()
	hub.position = pos + Vector3(0, height * 0.92, height * 0.19)
	parent.add_child(hub)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = float(i) * PI * 0.5
		hub.add_child(arm)
		_box(arm, Vector3(0.22, sail_radius, 0.16), Vector3(0, sail_radius * 0.5, 0), timber_dark)
		_box(arm, Vector3(sail_radius * 0.28, sail_radius * 0.72, 0.06), Vector3(sail_radius * 0.15, sail_radius * 0.58, 0.08), sail)
	_windmills.append(hub)

func _add_palm_cluster(parent: Node3D, center: Vector3, count: int, seed_id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_id
	var trunk_mat := _mat("palm_trunk", Color("#7a5c3c"), 0.90)
	var frond_mat := _mat("palm_frond", Color("#3b7d3c"), 0.85, 0.0, 0.0, true)
	for i in count:
		var ang := float(i) * (TAU / maxf(1.0, float(count))) + rng.randf_range(-0.3, 0.3)
		var rad := rng.randf_range(3.0, 12.0)
		var base := center + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var h := rng.randf_range(7.0, 13.5)
		var lean_x := rng.randf_range(-0.22, 0.22)
		var lean_z := rng.randf_range(-0.22, 0.22)
		var palm := Node3D.new()
		palm.position = base
		palm.rotation = Vector3(lean_x, rng.randf_range(0.0, TAU), lean_z)
		parent.add_child(palm)
		_cyl(palm, 0.20, 0.42, h, Vector3.UP * (h * 0.5), trunk_mat, 6)
		for f in 6:
			var fa := float(f) * (TAU / 6.0)
			_box(palm, Vector3(1.1, 0.10, 4.4), Vector3(sin(fa) * 2.1, h - 0.1, cos(fa) * 2.1), frond_mat, Vector3(0.45, fa, 0.0))

# ==============================================================================
# 1) SUNBREAK SHOALS · Yellow-Sand Beaches & Swaying Wooden Pontoon Villages
# ==============================================================================
func _build_sunbreak_shoals() -> void:
	var root := Node3D.new()
	root.name = "SunbreakShoals"
	add_child(root)

	var wood_deck := _mat("wood_deck", Color("#7c593c"), 0.88)
	var rope_mat := _mat("rope_hemp", Color("#c29f66"), 0.92)
	var sand_mat := _mat("yellow_sand", Palette.SAND_GOLD, 0.93)
	var brass_mat := _mat("brass_trim", Palette.BRASS, 0.42, 0.55)
	var lantern_mat := _mat("glow_win", Color("#ffb756"), 0.4, 0.0, 1.4)
	var banner_red := _mat("banner_red", Color("#c94b38"), 0.86, 0.0, 0.0, true)
	var banner_gold := _mat("banner_gold", Color("#e5b44c"), 0.86, 0.0, 0.0, true)

	# Organic golden-yellow sandbar spit & coastal beach west of Barnacle Jack's pontoons!
	# Built from Slipway.sunbreak_west_beach_height() so visual sand, ConcavePolygonShape3D collider,
	# and walkable/wading ground match to 0.00 m — zero sand poking through the floating wooden pontoons!
	_build_sunbreak_west_beach(root, sand_mat)
	_add_mesa(root, "SunbreakWestKnoll", Vector3(-78.0, -2.0, 24.0), 22.0, 19.0, 19.0, 0.4, 7101, -999.0, true)
	var palm_y := maxf(1.5, Slipway.sunbreak_west_beach_height(-65.0, 15.0) - 0.15)
	_add_palm_cluster(root, Vector3(-65.0, palm_y, 15.0), 6, 7102)
	_add_windmill(root, Vector3(-76.0, 16.5, 23.0), 13.0, 6.2)

	# Connected Wooden Pontoon Platform Homes & Rope Bridges extending west of Jack's dock!
	var pontoons := [
		{"pos": Vector3(-34.0, 0.85, 16.0), "yaw": 0.12, "roof": "roof_terra"},
		{"pos": Vector3(-47.0, 0.85, 6.0), "yaw": 0.42, "roof": "roof_teal"},
		{"pos": Vector3(-44.0, 0.85, 31.0), "yaw": -0.25, "roof": "roof_terra"},
		{"pos": Vector3(-32.0, 0.85, -17.0), "yaw": 0.30, "roof": "roof_teal"},
	]
	for idx in pontoons.size():
		var spec: Dictionary = pontoons[idx]
		var pp: Vector3 = spec["pos"]
		var p_node := Node3D.new()
		p_node.position = pp
		root.add_child(p_node)
		# Floating log-barge pontoon base + wooden cabin + static shore/boat/swim colliders
		_box(p_node, Vector3(11.6, 0.72, 10.6), Vector3(0, 0.0, 0), wood_deck)
		_add_wooden_home(p_node, Vector3(0, 0.32, 0), float(spec["yaw"]), 1.0, str(spec["roof"]))
		_solid_box(Vector3(11.6, 1.85, 10.6), Vector3(pp.x, 0.25, pp.z))
		_solid_box(Vector3(6.4, 4.0, 5.8), Vector3(pp.x, 3.2, pp.z), Vector3(0.0, float(spec["yaw"]), 0.0))
		_sway_pontoons.append({"node": p_node, "base_y": float(pp.y), "phase": float(idx) * 1.65})

	# Rope bridges, plank gangways & hanging lantern pennant lines linking Jack's to the pontoon village & west beach!
	var spans := [
		[Vector3(-21.0, 1.15, 13.0), Vector3(-28.5, 1.15, 15.5)],
		[Vector3(-38.0, 1.15, 12.0), Vector3(-43.0, 1.15, 9.0)],
		[Vector3(-36.0, 1.15, 21.0), Vector3(-41.5, 1.15, 27.0)],
		[Vector3(-48.0, 1.18, 11.0), Vector3(-56.5, 1.55, 16.5)],
	]
	for sp in spans:
		var a: Vector3 = sp[0]
		var b: Vector3 = sp[1]
		var mid := (a + b) * 0.5
		var seg := b - a
		var flat_len := Vector2(seg.x, seg.z).length()
		var yaw := atan2(seg.x, seg.z)
		var pitch := -atan2(seg.y, maxf(flat_len, 0.1))
		_box(root, Vector3(2.4, 0.24, seg.length() + 0.6), mid, wood_deck, Vector3(pitch, yaw, 0))
		_solid_box(Vector3(2.4, 0.95, seg.length() + 0.4), mid + Vector3(0.0, -0.58, 0.0), Vector3(pitch, yaw, 0))
		# Swaying hemp handrail ropes + overhead lantern string
		var side := Vector3(cos(yaw), 0, -sin(yaw)) * 1.15
		_rope_span(root, a + side + Vector3.UP * 1.2, b + side + Vector3.UP * 1.2, 0.35, 0.06, rope_mat, 5)
		_rope_span(root, a - side + Vector3.UP * 1.2, b - side + Vector3.UP * 1.2, 0.35, 0.06, rope_mat, 5)
		_rope_span(root, a + Vector3.UP * 5.2, b + Vector3.UP * 5.2, 0.95, 0.05, rope_mat, 6)
		_box(root, Vector3(0.32, 0.44, 0.32), mid + Vector3.UP * 4.35, lantern_mat)
		_box(root, Vector3(0.10, 0.65, 0.95), mid + Vector3.UP * 4.55 + side * 0.4, banner_red if mid.z > 13.0 else banner_gold)

	# Sunbreak Sandbar Atoll (SE golden yellow sand island & pontoon stilt hamlet at (420, 0, 520))
	var atoll := Node3D.new()
	atoll.position = Biomes.SUNBREAK_SANDBAR
	root.add_child(atoll)
	var sand_disc := CylinderMesh.new()
	sand_disc.top_radius = 92.0
	sand_disc.bottom_radius = 126.0
	sand_disc.height = 5.4
	sand_disc.radial_segments = 28
	var sand_disc_mi := _mesh_node(atoll, sand_disc, Vector3(0, 1.3, 0), sand_mat, Vector3.ZERO, Vector3(1.16, 1.0, 0.88))
	var sb_col_pts := PackedVector3Array()
	for si in 24:
		var sa := TAU * float(si) / 24.0
		sb_col_pts.append(Vector3(cos(sa) * 92.0 * 1.16, 4.0, sin(sa) * 92.0 * 0.88))
		sb_col_pts.append(Vector3(cos(sa) * 116.0 * 1.16, -0.5, sin(sa) * 116.0 * 0.88))
	var sb_sh := ConvexPolygonShape3D.new()
	sb_sh.points = sb_col_pts
	Contact.solid(atoll, sb_sh, Vector3.ZERO, Contact.TERRAIN)
	_solid_box(Vector3(24.0, 2.0, 5.2), Biomes.SUNBREAK_SANDBAR + Vector3(-86.0, 0.3, -18.0))
	var _unused_disc := sand_disc_mi
	_add_mesa(atoll, "SunbreakSandbarCrest", Vector3(38.0, -2.0, 18.0), 46.0, 40.0, 54.0, 0.6, 7110, -999.0, true)
	_add_palm_cluster(atoll, Vector3(-28.0, 3.8, -14.0), 8, 7111)
	_add_palm_cluster(atoll, Vector3(12.0, 3.8, -42.0), 6, 7112)
	_add_wooden_home(atoll, Vector3(-48.0, 3.8, 12.0), 0.7, 1.15, "roof_terra")
	_add_wooden_home(atoll, Vector3(-22.0, 3.8, 34.0), -0.4, 1.05, "roof_teal")
	_add_wooden_home(atoll, Vector3(-62.0, 0.9, -24.0), 1.1, 1.1, "roof_terra")
	_box(atoll, Vector3(24.0, 0.65, 5.2), Vector3(-86.0, 1.0, -18.0), wood_deck)
	_cyl(atoll, 0.25, 0.35, 12.0, Vector3(-96.0, 6.0, -18.0), brass_mat, 8)
	_box(atoll, Vector3(0.9, 1.1, 0.9), Vector3(-96.0, 12.2, -18.0), lantern_mat)
	_rope_span(atoll, Vector3(-48.0, 9.5, 12.0), Vector3(-62.0, 7.0, -24.0), 2.8, 0.08, rope_mat, 7)
	# Sprint G4 · Sunbreak coastal sea stacks, market bazaar stalls, moored trading skiff & villagers
	TerrainStamp.build_sea_stack(self, atoll, "SunbreakEastStack", Vector3(96.0, -2.0, -48.0), 24.0, 62.0, 1.2)
	TerrainStamp.build_sea_stack(self, atoll, "SunbreakNorthSpire", Vector3(-44.0, -2.0, -82.0), 16.0, 44.0, 2.8)
	_add_market_stall(atoll, Vector3(-34.0, 3.8, 2.0), 0.35, Color("#d4573b"))
	_add_market_stall(atoll, Vector3(-46.0, 3.8, -6.0), -0.45, Color("#2f7e8a"))
	var dory := _box(atoll, Vector3(3.4, 1.1, 8.8), Vector3(-94.0, 0.55, -2.0), wood_deck, Vector3(0, 0.28, 0))
	_box(dory, Vector3(2.2, 0.9, 3.2), Vector3(0, 0.75, 0.5), lantern_mat)
	_apply_distance_lod(dory, 1200.0, 120.0)
	_region_ships.append({"node": dory, "base_y": 0.55, "phase": 0.9})
	_add_crowd_walker(atoll, Vector3(-56.0, 3.8, 8.0), Vector3(-26.0, 3.8, 26.0), Color("#cf6041"), Color("#3e5456"), 0.42, 0.2)
	_add_crowd_walker(atoll, Vector3(-76.0, 1.1, -18.0), Vector3(-94.0, 1.1, -18.0), Color("#3c737c"), Color("#c99c4d"), 0.38, 1.5)
	_add_crowd_walker(atoll, Vector3(-32.0, 3.8, -8.0), Vector3(-48.0, 3.8, 8.0), Color("#467a57"), Color("#4f3827"), 0.35, 2.7)

func _build_sunbreak_west_beach(root: Node3D, sand_mat: Material) -> void:
	var nx := 40
	var nz := 36
	var cx := Slipway.SUNBREAK_BEACH_CENTER.x
	var cz := Slipway.SUNBREAK_BEACH_CENTER.y
	var x0 := cx - 38.0
	var x1 := cx + 38.0
	var z0 := cz - 36.0
	var z1 := cz + 36.0
	var cols := nx + 1
	var pts := PackedVector3Array()
	var nrms := PackedVector3Array()
	var uvs := PackedVector2Array()
	pts.resize(cols * (nz + 1))
	nrms.resize(cols * (nz + 1))
	uvs.resize(cols * (nz + 1))
	for iz in nz + 1:
		var wz := lerpf(z0, z1, float(iz) / float(nz))
		for ix in nx + 1:
			var wx := lerpf(x0, x1, float(ix) / float(nx))
			var idx := iz * cols + ix
			pts[idx] = Vector3(wx, Slipway.sunbreak_west_beach_height(wx, wz), wz)
			uvs[idx] = Vector2(wx * 0.08, wz * 0.08)
	var eps := 0.45
	for iz in nz + 1:
		for ix in nx + 1:
			var idx := iz * cols + ix
			var p := pts[idx]
			var hx := Slipway.sunbreak_west_beach_height(p.x + eps, p.z) - Slipway.sunbreak_west_beach_height(p.x - eps, p.z)
			var hz := Slipway.sunbreak_west_beach_height(p.x, p.z + eps) - Slipway.sunbreak_west_beach_height(p.x, p.z - eps)
			nrms[idx] = Vector3(-hx, 2.0 * eps, -hz).normalized()
	var indices := PackedInt32Array()
	for iz in nz:
		for ix in nx:
			var a := iz * cols + ix
			var b := a + 1
			var c := (iz + 1) * cols + ix
			var d := c + 1
			var max_y := maxf(maxf(pts[a].y, pts[b].y), maxf(pts[c].y, pts[d].y))
			if max_y < -2.35:
				continue
			indices.append_array([a, b, c, b, d, c])
	var col_faces := PackedVector3Array()
	for iz in range(0, nz, 2):
		for ix in range(0, nx, 2):
			var a := iz * cols + ix
			var b := a + 2
			var c := (iz + 2) * cols + ix
			var d := c + 2
			var max_y := maxf(maxf(pts[a].y, pts[b].y), maxf(pts[c].y, pts[d].y))
			if max_y >= -0.30:
				col_faces.append_array([pts[a], pts[b], pts[c], pts[b], pts[d], pts[c]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	arrays[Mesh.ARRAY_NORMAL] = nrms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "SunbreakWestBeach"
	mi.mesh = mesh
	mi.material_override = sand_mat
	root.add_child(mi)
	var col_sh := ConcavePolygonShape3D.new()
	col_sh.set_faces(col_faces)
	col_sh.backface_collision = true
	Contact.solid(mi, col_sh, Vector3.ZERO, Contact.TERRAIN)

# ==============================================================================
# 2) CALDERA HOT SPRINGS · Steaming Pools & Colossal SOLSTICE BALLOON SKY-HUB!
# ==============================================================================
func _build_caldera_hot_springs() -> void:
	var root := Node3D.new()
	root.name = "CalderaHotSprings"
	add_child(root)

	var c := Biomes.SOLSTICE_SPRING  # (2950, 0.9, -520)
	# Ring the glowing turquoise geothermal cauldron with colossal 380–460 m Basalt Mesas
	# (wide clear West & South sky approaches for aircraft!).
	var caldera_mesas := [
		["CalderaNorthWall", Vector3(c.x - 120.0, -6.0, c.z - 560.0), 250.0, 195.0, 445.0, 0.22, 7201],
		["CalderaNorthEastPeak", Vector3(c.x + 410.0, -6.0, c.z - 420.0), 220.0, 210.0, 462.0, -0.35, 7202],
		["CalderaEastBastion", Vector3(c.x + 580.0, -6.0, c.z + 90.0), 230.0, 240.0, 418.0, 0.45, 7203],
		["CalderaSouthEastButtress", Vector3(c.x + 260.0, -6.0, c.z + 520.0), 210.0, 185.0, 385.0, -0.20, 7204],
		["CalderaWestSentinel", Vector3(c.x - 620.0, -6.0, c.z - 540.0), 185.0, 165.0, 355.0, 0.60, 7205],
		["SulfurRimMesa", Vector3(Biomes.SULFUR_SPRING.x - 290.0, -6.0, Biomes.SULFUR_SPRING.z - 220.0), 175.0, 155.0, 330.0, 0.15, 7206],
		["AmberRimMesa", Vector3(Biomes.AMBER_SPRING.x + 280.0, -6.0, Biomes.AMBER_SPRING.z + 240.0), 170.0, 160.0, 315.0, -0.45, 7207],
	]
	for spec in caldera_mesas:
		_add_mesa(root, str(spec[0]), spec[1], float(spec[2]), float(spec[3]), float(spec[4]), float(spec[5]), int(spec[6]), -999.0, true)

	# Glowing brass anchor capstans around each of the 3 geothermal hot springs + monumental GPU steam columns
	var brass_mat := _mat("brass_trim", Palette.BRASS, 0.40, 0.58)
	var iron_mat := _mat("iron_dark", Color("#2a3038"), 0.62, 0.48)
	_steam_mat = ShaderMaterial.new()
	_steam_mat.shader = STEAM_PUFF_SHADER
	_steam_mat.render_priority = 1
	caldera_steam_columns.clear()

	for sp in HOT_SPRINGS:
		var sp_pos: Vector3 = sp["pos"]
		var r_ring: float = float(sp["radius"]) * 0.85
		for k in 6:
			var ang := float(k) * (TAU / 6.0)
			var pier := Vector3(sp_pos.x + cos(ang) * r_ring, 0.0, sp_pos.z + sin(ang) * r_ring)
			_cyl(root, 4.8, 7.0, 11.0, pier + Vector3.UP * 4.5, _masonry_mat, 8)
			_cyl(root, 2.2, 2.6, 3.5, pier + Vector3.UP * 11.2, brass_mat, 8)
		# Monumental billowing GPUParticles3D geothermal steam column rising into Solstice's thermal throat!
		var is_main := str(sp["id"]) == "solstice_spring"
		var p := GPUParticles3D.new()
		p.name = "CalderaSteamColumn_" + str(sp["id"])
		p.position = sp_pos + Vector3(0.0, 4.0, 0.0)
		p.amount = 64 if is_main else 32
		p.lifetime = 12.0 if is_main else 9.0
		p.preprocess = 9.0 if is_main else 6.0
		p.emitting = true
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-110.0, -10.0, -110.0), Vector3(220.0, 360.0 if is_main else 260.0, 220.0))

		var proc := ParticleProcessMaterial.new()
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		proc.emission_sphere_radius = 18.0 if is_main else 11.0
		proc.direction = Vector3(0.04, 1.0, -0.04).normalized()
		proc.spread = 10.5 if is_main else 13.5
		proc.initial_velocity_min = 27.0 if is_main else 17.5
		proc.initial_velocity_max = 36.0 if is_main else 24.0
		proc.gravity = Vector3(0.32, 0.45, -0.20)
		proc.damping_min = 0.02
		proc.damping_max = 0.08
		proc.scale_min = 0.88
		proc.scale_max = 1.38
		var sc_curve := Curve.new()
		sc_curve.add_point(Vector2(0.0, 0.56))
		sc_curve.add_point(Vector2(0.45, 1.48))
		sc_curve.add_point(Vector2(1.0, 2.35))
		var sc_tex := CurveTexture.new()
		sc_tex.curve = sc_curve
		proc.scale_curve = sc_tex
		var grad := Gradient.new()
		grad.set_color(0, Color(0.80, 0.98, 0.95, 0.0))
		grad.add_point(0.12, Color(0.84, 0.98, 0.95, 0.76))
		grad.add_point(0.68, Color(0.96, 0.96, 0.92, 0.52))
		grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		var grad_tex := GradientTexture1D.new()
		grad_tex.gradient = grad
		proc.color_ramp = grad_tex
		p.process_material = proc

		var q := QuadMesh.new()
		var qsz := 40.0 if is_main else 26.0
		q.size = Vector2(qsz, qsz)
		q.material = _steam_mat
		p.draw_pass_1 = q
		root.add_child(p)
		caldera_steam_columns.append(p)

	# === THE SHOWPIECE: COLOSSAL TETHERED HOT-SPRING BALLOON SKY-HUB (SOLSTICE) ===
	var hub := Node3D.new()
	hub.name = "SolsticeBalloonHub"
	hub.position = Biomes.SOLSTICE_HUB  # (2950, 290, -520)
	root.add_child(hub)
	_solstice_float_root = hub

	var wood_deck: Material = LivingWorld.make_timber_material(Color("#7c593c"), 0.62)
	var deck_plank: Material = LivingWorld.make_timber_material(Color("#5e4635"), 0.56)
	var rope_mat := _mat("rope_hemp", Color("#c29f66"), 0.92)
	var silk_ivory: Material = LivingWorld.make_silk_material(Color("#f5e8cc"), Color("#b84333"), Color("#e39d3b"), 0.0, 0.42)
	var silk_saffron: Material = LivingWorld.make_silk_material(Color("#e8aa46"), Color("#b84333"), Color("#f5d182"), 0.0, 0.36)
	var silk_crimson: Material = LivingWorld.make_silk_material(Color("#f5e8cc"), Color("#bd4231"), Color("#e39d3b"), 1.0, 0.32)
	var lantern_mat := _mat("glow_win", Color("#ffb756"), 0.4, 0.0, 1.55)
	var thermal_glow := _mat("thermal_burner", Color("#52f0df"), 0.4, 0.0, 1.95)

	# 1) Colossal 180m x 125m Stitched Thermal-Silk Balloon Dome centered 102 m above the flight deck
	var dome_center := Vector3(0, 108.0, 0)
	var main_bag := SphereMesh.new()
	main_bag.radius = 88.0
	main_bag.height = 132.0
	main_bag.radial_segments = 24
	main_bag.rings = 14
	_mesh_node(hub, main_bag, dome_center, silk_ivory, Vector3.ZERO, Vector3(1.12, 1.0, 0.94))

	# Patchwork decorative thermal-silk gores & brass equatorial harness girdle
	for g in 8:
		var ga := float(g) * (TAU / 8.0)
		var gore_mat := silk_crimson if g % 2 == 0 else silk_saffron
		var rib := SphereMesh.new()
		rib.radius = 89.2
		rib.height = 130.0
		rib.radial_segments = 14
		rib.rings = 10
		_mesh_node(hub, rib, dome_center, gore_mat, Vector3(0, ga, 0), Vector3(0.26, 0.99, 0.96))

	# Equatorial riveted brass ring-girdle + glowing sky-beacons + crown finial spire
	var girdle := TorusMesh.new()
	girdle.inner_radius = 88.0
	girdle.outer_radius = 96.0
	girdle.rings = 24
	girdle.ring_segments = 8
	_mesh_node(hub, girdle, dome_center + Vector3(0, -10.0, 0), brass_mat, Vector3.ZERO, Vector3(1.06, 1.0, 0.90))
	_cyl(hub, 0.8, 3.2, 22.0, dome_center + Vector3(0, 74.0, 0), brass_mat, 8)
	_box(hub, Vector3(2.8, 3.2, 2.8), dome_center + Vector3(0, 86.0, 0), lantern_mat)

	# Huge underside thermal steam intake throat catching rising turquoise hot-spring plume!
	_cyl(hub, 32.0, 44.0, 26.0, Vector3(0, 34.0, 0), iron_mat, 16)
	_cyl(hub, 26.0, 38.0, 4.5, Vector3(0, 21.0, 0), brass_mat, 16)
	_cyl(hub, 22.0, 22.0, 1.8, Vector3(0, 24.0, 0), thermal_glow, 16)

	# Heavy criss-crossing suspension cables + glowing hanging lantern garlands from balloon girdle to sky-platform!
	for k in 12:
		var ang := float(k) * (TAU / 12.0)
		var top_pt := dome_center + Vector3(cos(ang) * 90.0, -12.0, sin(ang) * 78.0)
		var bot_pt := Vector3(cos(ang) * 62.0, 2.0, sin(ang) * 34.0)
		_rope_span(hub, top_pt, bot_pt, 1.4, 0.36, rope_mat, 5)
		if k % 2 == 0:
			_box(hub, Vector3(1.4, 1.8, 1.4), top_pt.lerp(bot_pt, 0.68), lantern_mat)

	# 8 colossal braided anchor tether cables down 290 m to the stone hot-spring rim capstans!
	for k in 6:
		var ang := float(k) * (TAU / 6.0)
		var deck_anchor := Vector3(cos(ang) * 56.0, -3.5, sin(ang) * 32.0)
		var rim_anchor := Vector3(cos(ang) * 178.5, -278.0, sin(ang) * 178.5)
		_rope_span(hub, deck_anchor, rim_anchor, 14.0, 0.55, rope_mat, 8)

	# 2) Massive Suspended Wooden Sky-Platform & Real Landable 124 x 32 m Flight Deck (y = 0 local = 290 m world!)
	_box(hub, Vector3(128.0, 3.2, 36.0), Vector3(0, -1.6, 0), deck_plank)
	# Under-deck heavy timber trusses & brass keel ribs
	for x_truss in [-52.0, -26.0, 0.0, 26.0, 52.0]:
		_box(hub, Vector3(2.4, 6.5, 42.0), Vector3(x_truss, -5.8, 0), iron_mat)
		_box(hub, Vector3(2.8, 2.2, 54.0), Vector3(x_truss, -2.5, 0), wood_deck)
	# Painted runway centerline dashes + glowing amber deck edge beacons
	var paint_cream := _mat("runway_paint", Palette.PARCHMENT, 0.85)
	for i in 7:
		_box(hub, Vector3(8.5, 0.10, 1.1), Vector3(-48.0 + float(i) * 16.0, 0.06, 0.0), paint_cream)
	for sx in [-58.0, -35.0, -12.0, 12.0, 35.0, 58.0]:
		for sz in [-16.2, 16.2]:
			_cyl(hub, 0.20, 0.25, 1.6, Vector3(sx, 0.8, sz), brass_mat, 6)
			_box(hub, Vector3(0.65, 0.72, 0.65), Vector3(sx, 1.85, sz), lantern_mat)

	# 3) Flanking Multi-Tier Wooden Town Decks, Homes, Hangars & Rope Catwalks (clear of the 32 m runway!)
	_box(hub, Vector3(92.0, 2.2, 22.0), Vector3(0, -1.1, -30.0), wood_deck)
	_box(hub, Vector3(86.0, 2.2, 20.0), Vector3(0, -1.1, 29.0), wood_deck)
	_box(hub, Vector3(76.0, 1.8, 16.0), Vector3(0, -9.5, -24.0), wood_deck)  # lower suspended gallery deck!
	_add_wooden_home(hub, Vector3(-32.0, 0.0, -31.0), 0.08, 1.25, "roof_terra")
	_add_wooden_home(hub, Vector3(-6.0, 0.0, -32.0), -0.05, 1.35, "roof_teal")
	_add_wooden_home(hub, Vector3(24.0, 0.0, -31.0), 0.14, 1.25, "roof_terra")
	_add_wooden_home(hub, Vector3(-24.0, 0.0, 29.0), PI - 0.1, 1.2, "roof_teal")
	_add_wooden_home(hub, Vector3(18.0, 0.0, 29.0), PI + 0.08, 1.3, "roof_terra")
	_add_windmill(hub, Vector3(42.0, 0.0, -32.0), 16.0, 7.8)
	_add_windmill(hub, Vector3(-42.0, 0.0, 29.0), 14.0, 6.8)

	# 4) 3 Cantilevered Mooring Booms with 3 Physically Docked NPC Airships Gently Bobbing!
	var dock_specs := [
		{"boom": Vector3(0, 0, -42.0), "ship": Vector3(0, 6.0, -76.0), "yaw": 0.15, "len": 64.0, "hull": Color("#d8c29d"), "stripe": Color("#b84333")},
		{"boom": Vector3(-56.0, -2.0, -28.0), "ship": Vector3(-92.0, 2.0, -52.0), "yaw": -0.62, "len": 52.0, "hull": Color("#cbd6d4"), "stripe": Color("#2d6f7a")},
		{"boom": Vector3(54.0, -2.0, 28.0), "ship": Vector3(92.0, 4.0, 56.0), "yaw": 2.45, "len": 58.0, "hull": Color("#e0c796"), "stripe": Color("#c88a34")},
	]
	for idx in dock_specs.size():
		var d: Dictionary = dock_specs[idx]
		var b_pos: Vector3 = d["boom"]
		var s_pos: Vector3 = d["ship"]
		_box(hub, Vector3(5.0, 1.4, 24.0), (b_pos + s_pos * 0.42) * 0.5, brass_mat, Vector3(0, atan2(s_pos.x - b_pos.x, s_pos.z - b_pos.z), 0))
		var ship := _build_npc_airship(float(d["len"]), d["hull"], d["stripe"])
		ship.position = s_pos
		ship.rotation.y = float(d["yaw"])
		hub.add_child(ship)
		_rope_span(hub, b_pos + Vector3.UP * 1.5, s_pos + Vector3(0, -4.0, 0), 2.4, 0.24, rope_mat, 5)
		_moored_ships.append({"node": ship, "base_y": s_pos.y, "phase": float(idx) * 2.1})
	# Sprint G4 · Solstice geothermal rim stacks, sky-deck copper boilers, market stalls & sky-riggers
	TerrainStamp.build_sea_stack(self, root, "SolsticeThermalStackW", Vector3(c.x - 310.0, -4.0, c.z + 240.0), 34.0, 118.0, 0.9)
	TerrainStamp.build_sea_stack(self, root, "SolsticeThermalStackE", Vector3(c.x + 285.0, -4.0, c.z - 210.0), 38.0, 132.0, 2.3)
	for bx in [-42.0, 42.0]:
		var boiler := _cyl(hub, 2.2, 2.6, 5.2, Vector3(bx, 2.6, -26.0), brass_mat, 10)
		_apply_distance_lod(boiler, 1300.0, 140.0)
	_add_market_stall(hub, Vector3(-16.0, 0.0, -27.5), 0.0, Color("#e09c38"))
	_add_market_stall(hub, Vector3(12.0, 0.0, -27.5), 0.0, Color("#b84333"))
	_add_crowd_walker(hub, Vector3(-44.0, 0.0, -24.0), Vector3(36.0, 0.0, -24.0), Color("#b55b3c"), Color("#2c3844"), 0.45, 0.4)
	_add_crowd_walker(hub, Vector3(-34.0, 0.0, 25.0), Vector3(28.0, 0.0, 25.0), Color("#387279"), Color("#d6a34a"), 0.40, 1.8)
	_add_crowd_walker(hub, Vector3(-30.0, -8.6, -22.0), Vector3(30.0, -8.6, -22.0), Color("#634d39"), Color("#c45538"), 0.36, 3.1)

func _build_npc_airship(length: float, bag_col: Color, stripe_col: Color) -> Node3D:
	var ship := Node3D.new()
	var bag_mat: Material = LivingWorld.make_silk_material(bag_col, stripe_col, Palette.BRASS_BRIGHT, 0.0, 0.24)
	var stripe_mat: Material = LivingWorld.make_silk_material(bag_col, stripe_col, Palette.BRASS_BRIGHT, 1.0, 0.14)
	var timber: Material = LivingWorld.make_timber_material(Color("#7c593c"), 0.78)
	var brass := _mat("brass_trim", Palette.BRASS, 0.42, 0.55)
	var glow := _mat("glow_win", Color("#ffb756"), 0.4, 0.0, 1.4)

	var env := SphereMesh.new()
	env.radius = length * 0.18
	env.height = length * 0.36
	env.radial_segments = 16
	env.rings = 10
	_mesh_node(ship, env, Vector3(0, length * 0.15, 0), bag_mat, Vector3.ZERO, Vector3(0.85, 0.92, 2.8))
	_mesh_node(ship, env, Vector3(0, length * 0.15, 0), stripe_mat, Vector3.ZERO, Vector3(0.88, 0.32, 2.74))
	# Tail fins
	_box(ship, Vector3(length * 0.34, 0.4, length * 0.16), Vector3(0, length * 0.15, length * 0.36), stripe_mat)
	_box(ship, Vector3(0.4, length * 0.26, length * 0.16), Vector3(0, length * 0.16, length * 0.36), stripe_mat)
	# Underslung wooden boat-gondola with warm lit portholes
	_box(ship, Vector3(length * 0.10, length * 0.08, length * 0.42), Vector3(0, -length * 0.04, 0), timber)
	_box(ship, Vector3(length * 0.106, length * 0.03, length * 0.28), Vector3(0, -length * 0.035, 0), glow)
	_cyl(ship, 0.35, 0.35, length * 0.14, Vector3(0, length * 0.04, -length * 0.12), brass, 6)
	_cyl(ship, 0.35, 0.35, length * 0.14, Vector3(0, length * 0.04, length * 0.12), brass, 6)
	return ship

# ==============================================================================
# 3) RED-ARCH PIRATE REEF · Terracotta Sandstone Sea-Arches & Corsair Coves
# ==============================================================================
func _build_red_arch_pirate_reef() -> void:
	var root := Node3D.new()
	root.name = "RedArchPirateReef"
	add_child(root)

	var c := Biomes.DEADMANS_ARCH  # (-3100, 0.9, -680)
	# Giant Terracotta Sandstone Mesas & Pillars flanking a 240 m wide fly-through Grand Sea-Arch!
	_add_mesa(root, "RedArchNorthPillar", Vector3(c.x - 165.0, -6.0, c.z - 155.0), 125.0, 115.0, 295.0, 0.32, 7301, -999.0, true)
	_add_mesa(root, "RedArchSouthPillar", Vector3(c.x + 175.0, -6.0, c.z + 145.0), 130.0, 120.0, 278.0, -0.40, 7302, -999.0, true)
	_add_mesa(root, "RedArchWestCitadel", Vector3(c.x - 420.0, -6.0, c.z + 190.0), 195.0, 175.0, 338.0, 0.18, 7303, 0.45, true)
	_add_mesa(root, "RedArchOuterSpire", Vector3(c.x + 390.0, -6.0, c.z - 340.0), 150.0, 135.0, 260.0, -0.25, 7304, -999.0, true)

	# Monumental Overhead Sandstone Arch Span bridging North & South Pillars (175 m clear fly-through!)
	var arch_a := Vector3(c.x - 125.0, 178.0, c.z - 118.0)
	var arch_b := Vector3(c.x + 135.0, 172.0, c.z + 112.0)
	for i in 11:
		var t := float(i) / 10.0
		var arc_h := sin(t * PI) * 58.0
		var pt := arch_a.lerp(arch_b, t) + Vector3.UP * arc_h
		var crag := _crags[i % _crags.size()]
		var scl := Vector3(58.0, 34.0 + sin(t * PI) * 14.0, 52.0)
		_mesh_node(root, crag, pt, _rock_mat, Vector3(0.1 * sin(t * 5.0), t * 2.2, 0.12), scl)

	# Deadman's Arch Pirate Timber Cove, Red Beacon Lanterns & Shipwreck Ribs
	var wood_deck := _mat("wood_deck", Color("#7c593c"), 0.88)
	var pirate_red := _mat("pirate_lantern", Color("#ff5b3a"), 0.4, 0.0, 1.75)
	var rope_mat := _mat("rope_hemp", Color("#c29f66"), 0.92)
	var cove_pier := Vector3(c.x - 195.0, 1.0, c.z + 150.0)
	_box(root, Vector3(48.0, 1.2, 14.0), cove_pier, wood_deck, Vector3(0, 0.35, 0))
	_add_wooden_home(root, cove_pier + Vector3(-12.0, 0.6, -2.0), 0.35, 1.3, "roof_terra")
	_add_wooden_home(root, cove_pier + Vector3(14.0, 0.6, 3.0), -0.20, 1.15, "roof_terra")
	for x_off in [-22.0, 0.0, 22.0]:
		_cyl(root, 0.25, 0.35, 10.5, cove_pier + Vector3(x_off, 5.2, 6.2), wood_deck, 6)
		_box(root, Vector3(1.1, 1.4, 1.1), cove_pier + Vector3(x_off, 10.8, 6.2), pirate_red)
	_rope_span(root, cove_pier + Vector3(-22.0, 10.5, 6.2), cove_pier + Vector3(22.0, 10.5, 6.2), 2.4, 0.14, rope_mat, 6)

	# Tilted Giant Wooden Shipwreck Ribs jutting out of the cobalt reef
	for i in 7:
		var rib_pos := Vector3(c.x + 75.0 + float(i) * 14.0, 3.5, c.z - 95.0 + float(i) * 8.0)
		_box(root, Vector3(1.6, 18.0, 2.2), rib_pos, wood_deck, Vector3(0.32, 0.45, -0.45))
	# Sprint G4 · Red-Arch sandstone stack silhouettes, cliff watch bridge, moored Corsair ship & crew
	var terra_rock := _rock_mat
	TerrainStamp.build_sea_stack(self, root, "RedArchReefNeedleW", Vector3(c.x - 295.0, -4.0, c.z - 220.0), 32.0, 148.0, 1.7, terra_rock)
	TerrainStamp.build_sea_stack(self, root, "RedArchReefNeedleE", Vector3(c.x + 255.0, -4.0, c.z - 165.0), 28.0, 122.0, 3.1, terra_rock)
	var cliff_walk := _box(root, Vector3(36.0, 0.85, 6.5), Vector3(c.x - 165.0, 42.0, c.z - 72.0), wood_deck, Vector3(0, 0.65, 0))
	_apply_distance_lod(cliff_walk, 1300.0, 140.0)
	_box(root, Vector3(1.4, 1.4, 1.4), Vector3(c.x - 150.0, 44.0, c.z - 64.0), pirate_red)
	var corsair := _build_npc_airship(54.0, Color("#3e3136"), Color("#d64332"))
	corsair.position = Vector3(c.x + 24.0, 26.0, c.z + 18.0)
	corsair.rotation.y = -0.48
	root.add_child(corsair)
	_apply_distance_lod(corsair, 1700.0, 180.0)
	_moored_ships.append({"node": corsair, "base_y": 26.0, "phase": 1.35})
	_add_market_stall(root, cove_pier + Vector3(0.0, 0.6, -2.5), 0.35, Color("#9e312b"))
	_add_crowd_walker(root, cove_pier + Vector3(-18.0, 0.6, 2.0), cove_pier + Vector3(18.0, 0.6, 2.0), Color("#7d2e29"), Color("#242930"), 0.44, 0.7)
	_add_crowd_walker(root, cove_pier + Vector3(-12.0, 0.6, -2.0), cove_pier + Vector3(10.0, 0.6, -2.0), Color("#3b444f"), Color("#d14834"), 0.39, 2.2)

# ==============================================================================
# 4) CLOUD-DECK CITADEL · Billowing Cloud Sea & 550 m Brass Fortress Spires
# ==============================================================================
func _build_cloud_deck_citadel() -> void:
	var root := Node3D.new()
	root.name = "CloudDeckCitadel"
	add_child(root)

	var c := Biomes.HIGHSPIRE_CITADEL  # (220, 420, -4550)
	# Sweeping Billowing Cloud Sea layer at y = 250–292 m across the northern expanse!
	if _cloud_mat != null:
		var puff := SphereMesh.new()
		puff.radius = 1.0
		puff.height = 1.8
		puff.radial_segments = 14
		puff.rings = 8
		var rng := RandomNumberGenerator.new()
		rng.seed = 7400
		for ix in range(-4, 5):
			for iz in range(0, 5):
				var cx := float(ix) * 560.0 + rng.randf_range(-110.0, 110.0)
				var cz := -3150.0 - float(iz) * 620.0 + rng.randf_range(-110.0, 110.0)
				var cy := rng.randf_range(248.0, 276.0)
				var sx := rng.randf_range(280.0, 420.0)
				var sy := rng.randf_range(34.0, 62.0)
				var sz := rng.randf_range(240.0, 380.0)
				_mesh_node(root, puff, Vector3(cx, cy, cz), _cloud_mat, Vector3.ZERO, Vector3(sx, sy, sz), false)

	# 5 Monumental 460–560 m Alpine Slate & Brass Fortress Spires piercing the cloud sea!
	_add_mesa(root, "HighspireCentralMesa", Vector3(c.x, -8.0, c.z), 230.0, 195.0, 420.0, 0.0, 7401, -999.0, true)
	_add_mesa(root, "HighspireWestBastion", Vector3(c.x - 540.0, -8.0, c.z - 220.0), 195.0, 175.0, 540.0, 0.35, 7402, -999.0, true)
	_add_mesa(root, "HighspireEastSpire", Vector3(c.x + 560.0, -8.0, c.z - 190.0), 185.0, 185.0, 565.0, -0.28, 7403, -999.0, true)
	_add_mesa(root, "HighspireNorthKeep", Vector3(c.x + 40.0, -8.0, c.z - 640.0), 260.0, 210.0, 585.0, 0.12, 7404, -999.0, true)
	_add_mesa(root, "HighspireSouthGate", Vector3(c.x - 420.0, -8.0, c.z + 520.0), 165.0, 155.0, 470.0, -0.42, 7405, -999.0, true)

	# Highspire Citadel Top: Real Landable 130 x 32 m Brass-Framed Crown Runway Deck (y = 420 m!)
	var top := Node3D.new()
	top.position = c
	root.add_child(top)
	var slate_deck := _mat("citadel_deck", Color("#3b4450"), 0.80)
	var brass_mat := _mat("brass_trim", Palette.BRASS, 0.38, 0.62)
	var dome_copper := _mat("dome_copper", Color("#4e877e"), 0.45, 0.45)
	var lantern_mat := _mat("glow_win", Color("#ffb756"), 0.4, 0.0, 1.6)
	var paint_cream := _mat("runway_paint", Palette.PARCHMENT, 0.85)

	_box(top, Vector3(134.0, 2.4, 34.0), Vector3(0, -1.2, 0), slate_deck)
	for i in 7:
		_box(top, Vector3(9.0, 0.10, 1.2), Vector3(-50.0 + float(i) * 16.5, 0.06, 0.0), paint_cream)
	for sx in [-60.0, -30.0, 0.0, 30.0, 60.0]:
		for sz in [-16.2, 16.2]:
			_box(top, Vector3(0.85, 1.1, 0.85), Vector3(sx, 1.1, sz), lantern_mat)

	# Brass Citadel Keep, Copper Observatory Dome & Twin Cantilevered Carrier Docking Spars (clear of runway!)
	_box(top, Vector3(54.0, 28.0, 32.0), Vector3(0, 14.0, -44.0), _masonry_mat)
	_cyl(top, 14.0, 18.0, 14.0, Vector3(0, 34.0, -44.0), brass_mat, 14)
	var dome := SphereMesh.new()
	dome.radius = 15.0
	dome.height = 24.0
	_mesh_node(top, dome, Vector3(0, 42.0, -44.0), dome_copper)
	_cyl(top, 0.9, 2.2, 26.0, Vector3(0, 62.0, -44.0), brass_mat, 8)
	_box(top, Vector3(3.2, 3.6, 3.2), Vector3(0, 76.0, -44.0), lantern_mat)
	# Twin giant cantilevered airship mooring arms projecting south-west & south-east
	for side in [-1.0, 1.0]:
		_box(top, Vector3(58.0, 3.6, 6.4), Vector3(side * 68.0, 18.0, -44.0), brass_mat)
		_box(top, Vector3(2.8, 3.2, 2.8), Vector3(side * 96.0, 21.5, -44.0), lantern_mat)
		_add_windmill(top, Vector3(side * 42.0, 0.0, 38.0), 18.0, 9.0)
	# Sprint G4 · Cloud-Deck Citadel Admiralty colonnades, orbiting Patrol Airships & Deck Officers
	var crimson_flag := _mat("banner_red", Color("#c94b38"), 0.86, 0.0, 0.0, true)
	for sx in [-45.0, -15.0, 15.0, 45.0]:
		var col_p := _cyl(top, 0.45, 0.55, 8.5, Vector3(sx, 4.2, -26.0), brass_mat, 8)
		_apply_distance_lod(col_p, 1450.0, 150.0)
		var flg := _box(top, Vector3(0.20, 1.4, 3.4), Vector3(sx, 8.2, -27.5), crimson_flag)
		_apply_distance_lod(flg, 1450.0, 150.0)
	for pi in 2:
		var pat := _build_npc_airship(68.0, Color("#e8edf2"), Color("#c8933c"))
		root.add_child(pat)
		_citadel_patrols.append({"node": pat, "center": c + Vector3(0.0, 58.0 + float(pi) * 26.0, -18.0), "radius": 185.0 + float(pi) * 70.0, "speed": 0.14 if pi == 0 else -0.11, "phase": float(pi) * PI})
	_add_crowd_walker(top, Vector3(-52.0, 0.0, -21.0), Vector3(52.0, 0.0, -21.0), Color("#263f63"), Color("#e8c15d"), 0.42, 0.5)
	_add_crowd_walker(top, Vector3(-28.0, 0.0, 22.0), Vector3(28.0, 0.0, 22.0), Color("#465d78"), Color("#c84638"), 0.38, 1.9)

# ==============================================================================
# 5) EPIC DISTANT FRAMING HORIZON MASSIFS (320–480 m silhouettes from frame 1!)
# ==============================================================================
func _build_horizon_massifs() -> void:
	var root := Node3D.new()
	root.name = "HorizonMassifs"
	add_child(root)
	var distant := [
		["FarSouthEastWall", Vector3(1850.0, -10.0, 1450.0), 340.0, 280.0, 365.0, 0.35, 7501],
		["FarSouthWestRidge", Vector3(-1950.0, -10.0, 1380.0), 360.0, 290.0, 340.0, -0.25, 7502],
		["FarSouthGatePeak", Vector3(-180.0, -10.0, 2650.0), 420.0, 310.0, 395.0, 0.12, 7503],
		["FarEastCalderaRange", Vector3(4350.0, -10.0, -1450.0), 380.0, 320.0, 475.0, 0.50, 7504],
		["FarWestReefRange", Vector3(-4350.0, -10.0, -1850.0), 390.0, 300.0, 410.0, -0.45, 7505],
	]
	for spec in distant:
		_add_mesa(root, str(spec[0]), spec[1], float(spec[2]), float(spec[3]), float(spec[4]), float(spec[5]), int(spec[6]), -999.0, false)

# ==============================================================================
# RUNTIME QUERIES & ANIMATION
# ==============================================================================
func runway_height_at(pos: Vector3) -> float:
	for hub in SKY_HUBS:
		var c: Vector3 = hub["pos"]
		var h: Vector2 = hub["half"]
		if absf(pos.x - c.x) <= h.x and absf(pos.z - c.z) <= h.y and pos.y >= c.y - 3.2:
			return c.y
	return -1000.0

func sky_hub_at(pos: Vector3, on_deck: bool, speed: float) -> Dictionary:
	if not on_deck or speed > 10.0:
		return {}
	for hub in SKY_HUBS:
		var c: Vector3 = hub["pos"]
		var h: Vector2 = hub["half"]
		if absf(pos.x - c.x) <= h.x + 8.0 and absf(pos.z - c.z) <= h.y + 8.0 and absf(pos.y - c.y) <= 6.0:
			return hub
	return {}

func thermal_updraft_at(pos: Vector3) -> float:
	var best := 0.0
	for sp in HOT_SPRINGS:
		var sp_pos: Vector3 = sp["pos"]
		var d := Vector2(pos.x - sp_pos.x, pos.z - sp_pos.z).length()
		var rad := float(sp["radius"])
		var top_y := float(sp["top_y"])
		if d < rad and pos.y < top_y:
			var horiz := 1.0 - smoothstep(rad * 0.35, rad, d)
			var vert := 1.0 - smoothstep(top_y * 0.78, top_y, pos.y)
			best = maxf(best, float(sp["lift"]) * horiz * vert)
	return best

func tick(clock: float, dt: float) -> void:
	# Gentle thermal bob on Solstice Balloon Sky-Hub & moored NPC airships
	if _solstice_float_root != null:
		_solstice_float_root.position.y = Biomes.SOLSTICE_HUB.y + sin(clock * 0.45) * 0.42
	for entry in _moored_ships:
		var ship: Node3D = entry["node"]
		var ph: float = float(entry["phase"])
		ship.position.y = float(entry["base_y"]) + sin(clock * 0.72 + ph) * 1.45
		ship.rotation.z = sin(clock * 0.55 + ph) * 0.032
	for p_entry in _sway_pontoons:
		var p_node: Node3D = p_entry["node"]
		var ph: float = float(p_entry["phase"])
		p_node.position.y = float(p_entry["base_y"]) + sin(clock * 1.25 + ph) * 0.08
		p_node.rotation.z = sin(clock * 0.95 + ph) * 0.014
	for mill in _windmills:
		mill.rotation.z -= dt * 1.35
	for rs in _region_ships:
		var sn: Node3D = rs["node"]
		var ph: float = float(rs["phase"])
		sn.position.y = float(rs["base_y"]) + sin(clock * 1.15 + ph) * 0.22
		sn.rotation.z = sin(clock * 0.9 + ph) * 0.05
	for cw in _crowd_walkers:
		var rig: Node3D = cw["node"]
		var pa: Vector3 = cw["a"]
		var pb: Vector3 = cw["b"]
		var t: float = 0.5 + 0.5 * sin(clock * float(cw["speed"]) + float(cw["phase"]))
		rig.position = pa.lerp(pb, t)
		var dv: Vector3 = (pb - pa) * (1.0 if cos(clock * float(cw["speed"]) + float(cw["phase"])) >= 0.0 else -1.0)
		if dv.length_squared() > 0.01:
			rig.rotation.y = atan2(dv.x, dv.z)
	for cp in _citadel_patrols:
		var ship: Node3D = cp["node"]
		var cen: Vector3 = cp["center"]
		var rad: float = float(cp["radius"])
		var ang: float = float(cp["phase"]) + clock * float(cp["speed"])
		ship.position = cen + Vector3(cos(ang) * rad, sin(clock * 0.5 + float(cp["phase"])) * 4.5, sin(ang) * rad)
		var tangent := Vector3(-sin(ang), 0.0, cos(ang)) * signf(float(cp["speed"]))
		ship.rotation.y = atan2(tangent.x, -tangent.z)
	# Animate rising billowing geothermal hot-spring steam columns!
	for sp in _steam_puffs:
		var node: MeshInstance3D = sp["node"]
		var origin: Vector3 = sp["origin"]
		var max_h: float = float(sp["max_h"])
		var base_s: float = float(sp["base_scale"])
		var frac := fposmod(float(sp["phase"]) + clock * 0.055, 1.0)
		var ang := float(sp["angle"]) + frac * 1.8
		var swirl_r := (1.0 - frac * 0.55) * 26.0
		node.position = origin + Vector3(cos(ang) * swirl_r, 8.0 + frac * max_h, sin(ang) * swirl_r)
		var s := base_s * (0.55 + sin(frac * PI) * 1.35)
		node.scale = Vector3(s, s * 0.72, s)

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _steam_mat != null:
		_steam_mat.set_shader_parameter("daylight", day)
		_steam_mat.set_shader_parameter("golden", gold)
		_steam_mat.set_shader_parameter("twilight", twi)
