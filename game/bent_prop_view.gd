extends Node3D
## Phase V1 · Rebuilt Two-Story Open-Truss "The Bent Prop" Aviator Tavern (Concept Video Beat 3: 00:08-00:13)
## + Wren's Deep Lagoon Buoy visibly mooring Sovereign-6 (or the displaced small boat).
## Built on buoyant blue-steel oil-drum & rubber-tire pontoons with an exterior walkable timber staircase,
## ground-floor striped-awning bar, open exposed-rafter 2nd-story deck, 24 warm Edison string lights,
## round corrugated-metal watchtower cupola, smoking stovepipes, and 11 animated aviator patrons!

const Palette = preload("res://game/palette.gd")
const Region = preload("res://game/region.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Archipelago = preload("res://game/terrain/archipelago.gd")
const Contact = preload("res://game/shore_contact.gd")
const Slipway = preload("res://game/world/living_slipway.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const METAL_NOR := "res://game/assets/textures/polyhaven/rusty_metal_sheet_nor_gl_1k.jpg"
const METAL_ROUGH := "res://game/assets/textures/polyhaven/rusty_metal_sheet_rough_1k.jpg"

var world
var tav_root := Node3D.new()
var tavern_prop := Node3D.new()

var _patrons: Array[Dictionary] = []
var rigged_patrons: Array[Dictionary] = []
var _stove_smoke: Array[Dictionary] = []
var stove_smoke_gpu: Array[GPUParticles3D] = []
var _smoke_mat: ShaderMaterial
var _wood_dark: ShaderMaterial
var _wood_plank: ShaderMaterial
var _wood_beam: ShaderMaterial
var _drum_blue: Material
var _tin_metal: Material
var _tire_rubber: StandardMaterial3D
var _bulb_glow: StandardMaterial3D
var _rope_mat: StandardMaterial3D

func _ready() -> void:
	world = get_parent()
	_init_materials()
	_build_bent_prop_tavern()

func _make_metal(tint: Color, patina: Color, metallic := 0.65, rough := 0.38, panel := 0.65) -> Material:
	var nor := Archipelago._load_shared_tex(METAL_NOR)
	var rgh := Archipelago._load_shared_tex(METAL_ROUGH)
	if nor != null and rgh != null:
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://game/terrain/weathered_metal.gdshader")
		sm.set_shader_parameter("metal_normal", nor)
		sm.set_shader_parameter("metal_roughness", rgh)
		sm.set_shader_parameter("base_tint", tint)
		sm.set_shader_parameter("patina_tint", patina)
		sm.set_shader_parameter("base_metallic", metallic)
		sm.set_shader_parameter("base_roughness", rough)
		sm.set_shader_parameter("panel_scale", panel)
		return sm
	var std := StandardMaterial3D.new()
	std.albedo_color = tint
	std.metallic = metallic
	std.roughness = rough
	return std

func _std(col: Color, rough := 0.82, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _init_materials() -> void:
	_wood_dark = LivingWorld.make_timber_material(Color("#5c4230"), 0.82)
	_wood_plank = LivingWorld.make_timber_material(Color("#76563e"), 0.74)
	_wood_beam = LivingWorld.make_timber_material(Color("#684a34"), 0.62)
	_drum_blue = _make_metal(Color("#385b7a"), Color("#3e3128"), 0.52, 0.44, 1.2)
	_tin_metal = _make_metal(Color("#6d7175"), Color("#523b2c"), 0.64, 0.42, 1.4)
	_tire_rubber = _std(Color("#1d2024"), 0.92, 0.04)
	_bulb_glow = _std(Color("#ff952a"), 0.25, 0.0, 1.65)
	_rope_mat = _std(Color("#b6925e"), 0.92)

func _b(parent: Node3D, sz: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _c(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, m: Material, sides := 12, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 14
	tm.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build_bent_prop_tavern() -> void:
	# Moored safely west of Jack's runway (-22.0, 0.0, -4.5), clear of GANNET_SLIP (-11.5, 0.9, -15.5)
	var origin := Slipway.TAVERN_ORIGIN
	tav_root.name = "TheBentProp"
	tav_root.position = origin
	add_child(tav_root)

	var iron_dark := _std(Color("#272d33"), 0.58, 0.55)
	var brass_m := _std(Color("#cfa04e"), 0.34, 0.72)
	var awning_green := _std(Color("#3a5f56"), 0.88)
	var awning_cream := _std(Color("#dfd3b8"), 0.88)
	var glass_warm := _std(Color("#ffba5a"), 0.3, 0.0, 1.9)

	# 1) BUOYANT BLUE-DRUM & TIRE-FENDER PONTOON RAFT (14.6 x 15.6 m) + Catwalk to Jack's Drydock
	_b(tav_root, Vector3(14.4, 0.42, 15.6), Vector3(0.0, 0.94, 0.0), _wood_plank)
	_b(tav_root, Vector3(14.8, 0.34, 15.9), Vector3(0.0, 0.62, 0.0), _wood_dark)
	# Static shore/boat/swim colliders matching the buoyant pontoon raft, gangway & watchtower cabin
	var raft_sh := BoxShape3D.new()
	raft_sh.size = Vector3(14.8, 1.8, 15.9)
	Contact.solid(self, raft_sh, origin + Vector3(0.0, 0.25, 0.0))
	var gang_sh := BoxShape3D.new()
	gang_sh.size = Vector3(4.3, 1.7, 9.6)
	Contact.solid(self, gang_sh, origin + Vector3(5.4, 0.30, 11.8))
	var cab_sh := BoxShape3D.new()
	cab_sh.size = Vector3(5.6, 7.2, 6.8)
	Contact.solid(self, cab_sh, origin + Vector3(2.8, 4.7, -3.4))
	# Half-submerged blue steel oil-drum floats under the pontoon edge (exact match to 00:08-00:11!)
	for dz in [-6.2, -3.6, -1.0, 1.6, 4.2, 6.6]:
		_c(tav_root, 0.48, 0.48, 2.2, Vector3(6.6, 0.28, dz), _drum_blue, 12, Vector3(0, 0, PI * 0.5))
		_c(tav_root, 0.48, 0.48, 2.2, Vector3(-6.6, 0.28, dz), _drum_blue, 12, Vector3(0, 0, PI * 0.5))
	for dx in [-4.5, -1.5, 1.5, 4.5]:
		_c(tav_root, 0.48, 0.48, 2.2, Vector3(dx, 0.28, 7.1), _drum_blue, 12, Vector3(PI * 0.5, 0, 0))
	# Black rubber tire fenders hung along the timber fascia + timber mooring bollards
	for tz in [-5.4, -1.8, 1.8, 5.4]:
		_torus(tav_root, 0.28, 0.52, Vector3(7.42, 0.62, tz), _tire_rubber, Vector3(0, 0, PI * 0.5))
		_c(tav_root, 0.17, 0.20, 1.05, Vector3(6.85, 1.45, tz), _wood_dark, 8)
	for tx in [-4.2, 0.0, 4.2]:
		_torus(tav_root, 0.28, 0.52, Vector3(tx, 0.62, 7.95), _tire_rubber, Vector3(PI * 0.5, 0, 0))
	# Coiled rope pile & wooden rum barrels on the foredeck
	_torus(tav_root, 0.32, 0.72, Vector3(5.6, 1.24, 6.2), _rope_mat)
	_torus(tav_root, 0.22, 0.54, Vector3(5.6, 1.38, 6.2), _rope_mat)
	for bi in 3:
		_c(tav_root, 0.42, 0.46, 1.05, Vector3(-5.2 + float(bi) * 1.05, 1.65, 6.2), _wood_dark, 10)

	# Planked gangway connecting The Bent Prop directly to Jack's dock & Living Drydock (z = +8 -> +16)
	_b(tav_root, Vector3(4.2, 0.30, 9.6), Vector3(5.4, 0.96, 11.8), _wood_dark)
	for gp_i in 14:
		var gpz := 7.3 + float(gp_i) * 0.68
		_b(tav_root, Vector3(4.26, 0.09, 0.54), Vector3(5.4, 1.14, gpz), _wood_plank if gp_i % 2 == 0 else _wood_beam)
	for fpx in 15:
		var px_f := -6.6 + float(fpx) * 0.94
		_b(tav_root, Vector3(0.80, 0.07, 4.2), Vector3(px_f, 1.17, 5.5), _wood_plank if fpx % 2 == 0 else _wood_beam)
	for gz in [8.8, 12.2, 15.4]:
		_c(tav_root, 0.44, 0.44, 3.6, Vector3(5.4, 0.28, gz), _drum_blue, 10, Vector3(0, 0, PI * 0.5))
		_torus(tav_root, 0.24, 0.46, Vector3(7.52, 0.62, gz), _tire_rubber, Vector3(0, 0, PI * 0.5))

	# 2) GROUND-FLOOR OPEN TIMBER VERANDA BAR & RIGHT-REAR CLAPBOARD WATCHTOWER CABIN (exact match to frame_10 & frame_14!)
	_b(tav_root, Vector3(5.6, 7.2, 6.8), Vector3(2.8, 4.7, -3.4), _wood_dark)
	# Sloped weathered-shingle side gable on the right watchtower cabin
	_b(tav_root, Vector3(3.4, 0.22, 7.1), Vector3(1.5, 8.7, -3.4), _wood_beam, Vector3(0, 0, 0.42))
	_b(tav_root, Vector3(3.4, 0.22, 7.1), Vector3(4.1, 8.7, -3.4), _wood_beam, Vector3(0, 0, -0.42))
	# Warm glowing mullioned cabin windows
	_b(tav_root, Vector3(1.3, 1.25, 0.16), Vector3(3.4, 6.2, 0.05), glass_warm)
	_b(tav_root, Vector3(0.08, 1.28, 0.20), Vector3(3.4, 6.2, 0.06), _wood_dark)
	_b(tav_root, Vector3(1.32, 0.08, 0.20), Vector3(3.4, 6.2, 0.06), _wood_dark)
	_b(tav_root, Vector3(0.16, 1.25, 1.35), Vector3(5.62, 6.2, -3.4), glass_warm)
	_b(tav_root, Vector3(1.4, 1.2, 0.16), Vector3(-1.6, 2.8, -5.2), glass_warm)

	# Heavy 6-post timber framing supporting the 2nd-story open-air aviator balcony
	var post_xs := [-4.4, 0.2, 4.6]
	var post_zs := [-5.4, -0.4, 4.8]
	for px in post_xs:
		for pz in post_zs:
			_b(tav_root, Vector3(0.38, 3.55, 0.38), Vector3(px, 2.88, pz), _wood_beam)
			# Diagonal knee braces
			if pz != -0.4:
				_b(tav_root, Vector3(0.22, 1.15, 0.22), Vector3(px, 4.15, pz - signf(pz) * 0.42), _wood_beam, Vector3(signf(pz) * 0.65, 0, 0))

	# Ground-floor wooden bar counter + green/cream striped canvas sun-awning facing the south/east veranda (00:09-00:11!)
	_b(tav_root, Vector3(5.4, 1.12, 1.1), Vector3(-1.2, 1.72, 2.2), _wood_dark)
	_b(tav_root, Vector3(5.7, 0.14, 1.35), Vector3(-1.2, 2.32, 2.2), _wood_plank)
	for st in 7:
		var aw_m := awning_green if st % 2 == 0 else awning_cream
		_b(tav_root, Vector3(0.92, 0.09, 2.3), Vector3(-4.0 + float(st) * 0.92, 3.92, 4.4), aw_m, Vector3(0.32, 0, 0))

	# 3) WALKABLE EXTERIOR TIMBER STAIRCASE (East/South flank: x_local = +4.6, climbing z = +10.8 -> +5.2 in world, i.e. local z = +10.9 -> +5.3)
	# Matches Slipway.walkable_floor_y(p): world x = -22 + 4.4 = -17.6 (within [-20.2, -15.2]), world z = 6.5 -> 0.8 (local z = 11.0 -> 5.3)!
	var steps := 11
	for s_idx in steps:
		var frac := float(s_idx) / float(steps - 1)
		var sy := lerpf(1.28, 4.58, frac)
		var sz := lerpf(10.9, 5.3, frac)
		_b(tav_root, Vector3(2.4, 0.18, 0.62), Vector3(4.4, sy, sz), _wood_plank)
	# Inclined stair stringer beams & handrails
	var stair_len := Vector2(5.8, 3.45).length()
	var stair_pitch := atan2(3.35, 5.6)
	for side_x in [3.15, 5.65]:
		_b(tav_root, Vector3(0.22, 0.32, stair_len), Vector3(side_x, 2.90, 8.1), _wood_beam, Vector3(stair_pitch, 0, 0))
		_b(tav_root, Vector3(0.16, 0.16, stair_len), Vector3(side_x, 3.92, 8.1), _wood_beam, Vector3(stair_pitch, 0, 0))
		for post_f in [0.0, 0.5, 1.0]:
			_b(tav_root, Vector3(0.16, 1.05, 0.16), Vector3(side_x, lerpf(1.75, 5.05, post_f), lerpf(10.9, 5.3, post_f)), _wood_beam)

	# 4) SECOND-STORY OPEN-AIR AVIATOR BALCONY, X-BRACED RAILINGS & EXPOSED-TRUSS GABLE ROOF (y = 4.65 -> 9.4)
	_b(tav_root, Vector3(10.4, 0.32, 11.2), Vector3(0.2, 4.62, -0.1), _wood_plank)
	# Upper timber columns holding the open gable roof
	for px in [-4.4, 0.2, 4.6]:
		for pz in [-5.3, -0.1, 5.1]:
			if px == -4.4 and pz < 0.0:
				continue
			_b(tav_root, Vector3(0.34, 3.15, 0.34), Vector3(px, 6.32, pz), _wood_beam)

	# Iconic X-braced wooden balcony railings around the 2nd-story open deck (exact match to 00:08-00:12!)
	# East front rail (x = 4.75, z = -5.2..+3.8 leaving stair opening at z = +3.8..+5.3)
	_build_x_rail_span(tav_root, Vector3(4.75, 4.78, -5.2), Vector3(4.75, 4.78, 3.6), 4)
	# South rail (z = 5.25, x = -4.4..+3.1 leaving stair landing opening on right)
	_build_x_rail_span(tav_root, Vector3(-4.4, 4.78, 5.25), Vector3(3.1, 4.78, 5.25), 3)
	# North rail (z = -5.35, x = 0.2..+4.75)
	_build_x_rail_span(tav_root, Vector3(0.2, 4.78, -5.35), Vector3(4.75, 4.78, -5.35), 2)

	# Open Exposed King-Post Triangular Timber Gable Roof (centered over open deck x = -0.8, facing the south-east harbour just like frame_10 & frame_14!)
	var ridge_x := -0.8
	var ridge_y := 9.75
	var eave_y := 7.75
	for tz in [-4.8, -1.5, 1.8, 5.1]:
		# Horizontal collar tie-beam + central vertical king-post + twin diagonal king-post struts!
		_b(tav_root, Vector3(9.4, 0.30, 0.30), Vector3(ridge_x, eave_y, tz), _wood_beam)
		_b(tav_root, Vector3(0.30, ridge_y - eave_y, 0.30), Vector3(ridge_x, (ridge_y + eave_y) * 0.5, tz), _wood_beam)
		for side in [-1.0, 1.0]:
			_b(tav_root, Vector3(2.55, 0.22, 0.24), Vector3(ridge_x + side * 1.45, eave_y + 0.78, tz), _wood_beam, Vector3(0, 0, -side * 0.56))
	_b(tav_root, Vector3(0.34, 0.34, 10.6), Vector3(ridge_x, ridge_y, 0.15), _wood_beam)
	for side in [-1.0, 1.0]:
		_b(tav_root, Vector3(5.3, 0.22, 10.8), Vector3(ridge_x + side * 2.32, 8.76, 0.15), _wood_dark, Vector3(0, 0, -side * 0.40))

	# 5) 26 WARM AMBER CAGED EDISON STRING LANTERNS DRAPED UNDER THE OPEN RAFTERS (00:08-00:13!)
	var bulb_sphere := SphereMesh.new()
	bulb_sphere.radius = 0.16
	bulb_sphere.height = 0.34
	bulb_sphere.radial_segments = 10
	bulb_sphere.rings = 6
	var string_spans := [
		[Vector3(-4.4, 7.62, 5.05), Vector3(3.0, 7.62, 5.05), 7],
		[Vector3(3.4, 7.62, -4.4), Vector3(3.4, 7.62, 5.0), 6],
		[Vector3(-4.2, 7.65, 1.8), Vector3(3.0, 7.65, 1.8), 5],
		[Vector3(-4.2, 7.65, -1.5), Vector3(2.8, 7.65, -1.5), 4],
		[Vector3(-3.8, 3.85, 4.9), Vector3(2.6, 3.85, 4.9), 4],
	]
	for sp in string_spans:
		var p_a: Vector3 = sp[0]
		var p_b: Vector3 = sp[1]
		var cnt: int = int(sp[2])
		for bi in cnt:
			var t := (float(bi) + 0.5) / float(cnt)
			var sag := 4.0 * 0.40 * t * (1.0 - t)
			var bp := p_a.lerp(p_b, t) - Vector3.UP * sag
			var bmi := MeshInstance3D.new()
			bmi.mesh = bulb_sphere
			bmi.material_override = _bulb_glow
			bmi.position = bp
			bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tav_root.add_child(bmi)
			_c(tav_root, 0.14, 0.21, 0.11, bp + Vector3(0, 0.16, 0), iron_dark, 8)

	for lpos in [Vector3(0.4, 6.9, 2.2), Vector3(1.2, 3.3, 3.2)]:
		var olight := OmniLight3D.new()
		olight.light_color = Color("#ff9d36")
		olight.light_energy = 2.6
		olight.omni_range = 26.0
		olight.position = lpos
		tav_root.add_child(olight)

	# 6) TALL CYLINDRICAL RIVETED-TIN ROOFTOP WATCHTOWER CUPOLA & TWIN SMOKING STOVEPIPES (exact right-of-gable silhouette in frame_10 & frame_14!)
	var cup_pos := Vector3(2.8, 10.65, -2.6)
	_c(tav_root, 1.48, 1.58, 3.5, cup_pos, _tin_metal, 18)
	_c(tav_root, 1.56, 1.56, 0.16, cup_pos + Vector3(0, 0.75, 0), iron_dark, 18)
	_c(tav_root, 1.58, 1.58, 0.16, cup_pos + Vector3(0, -0.55, 0), iron_dark, 18)
	_c(tav_root, 0.10, 1.92, 1.05, cup_pos + Vector3(0, 2.22, 0), _tin_metal, 18)
	_c(tav_root, 0.04, 0.05, 1.55, cup_pos + Vector3(0, 3.25, 0), iron_dark, 6)
	_b(tav_root, Vector3(0.82, 0.24, 0.06), cup_pos + Vector3(0.36, 3.85, 0), brass_m)
	for wi in 4:
		var wa := float(wi) * PI * 0.5 + 0.35
		_b(tav_root, Vector3(0.52, 0.68, 0.52), cup_pos + Vector3(cos(wa) * 1.32, 0.25, sin(wa) * 1.32), glass_warm, Vector3(0, -wa, 0))
	# Twin tall iron stovepipe chimneys rising visibly beside the gable & tin watchtower!
	var stove_heads := [Vector3(0.8, 11.4, -1.8), Vector3(-4.2, 10.6, -2.2)]
	for sh in stove_heads:
		_c(tav_root, 0.17, 0.20, 2.9, sh - Vector3(0, 1.15, 0), iron_dark, 10)
		_c(tav_root, 0.34, 0.09, 0.28, sh + Vector3(0, 0.42, 0), iron_dark, 10)
	_build_stovepipe_smoke(origin, stove_heads)

	# Signature spinning giant brass bent-propeller gable crest (kept for sovereign_tavern_test.gd!)
	tavern_prop.position = Vector3(4.78, 8.55, -0.1)
	tav_root.add_child(tavern_prop)
	_c(tavern_prop, 0.30, 0.30, 0.45, Vector3.ZERO, brass_m, 10, Vector3(0, 0, PI * 0.5))
	var b1 := _b(tavern_prop, Vector3(0.12, 2.35, 0.38), Vector3(0.12, 1.12, 0), _wood_dark)
	b1.rotation.x = 0.22
	var b2 := _b(tavern_prop, Vector3(0.12, 2.25, 0.38), Vector3(0.12, -1.08, 0), _wood_dark)
	b2.rotation.x = -0.35

	# 7) TABLES & 10 ANIMATED AVIATOR PATRONS CROWDING BOTH DECKS (incl. Sera & Old Marco upstairs!)
	for tbl_z in [-2.8, 0.8, 3.4]:
		_c(tav_root, 0.82, 0.82, 0.12, Vector3(2.4, 5.56, tbl_z), _wood_plank, 10)
		_c(tav_root, 0.14, 0.22, 0.78, Vector3(2.4, 5.14, tbl_z), _wood_dark, 8)

	var patron_specs := [
		# Upper open-air balcony aviators (y = 4.78)
		{"pos": Vector3(3.4, 4.78, 0.9), "yaw": -1.2, "coat": Color("#8e2f2b"), "hat": Color("#3a2720"), "mug": true, "phase": 0.0},   # Captain Sera!
		{"pos": Vector3(1.5, 4.78, 0.7), "yaw": 1.4, "coat": Color("#5c4835"), "hat": Color("#354448"), "mug": true, "phase": 1.1},    # Old Marco
		{"pos": Vector3(3.6, 4.78, -2.7), "yaw": -1.6, "coat": Color("#6e4c32"), "hat": Color("#473628"), "mug": true, "phase": 2.3},
		{"pos": Vector3(1.4, 4.78, -2.9), "yaw": 1.3, "coat": Color("#3d5463"), "hat": Color("#2c333a"), "mug": false, "phase": 3.4},
		{"pos": Vector3(4.1, 4.78, 2.9), "yaw": 1.5, "coat": Color("#7a5738"), "hat": Color("#3d2f24"), "mug": true, "phase": 4.2},
		{"pos": Vector3(-1.4, 4.78, 4.4), "yaw": 0.1, "coat": Color("#4d5d48"), "hat": Color("#323a34"), "mug": true, "phase": 5.0},
		# Ground-floor bar & dockside aviators (y = 1.15)
		{"pos": Vector3(0.6, 1.15, 2.0), "yaw": 1.57, "coat": Color("#dfd6c3"), "hat": Color("#44352a"), "mug": false, "phase": 0.7},  # Bartender
		{"pos": Vector3(2.8, 1.15, 1.4), "yaw": -1.5, "coat": Color("#6a452d"), "hat": Color("#2f3840"), "mug": true, "phase": 1.9},
		{"pos": Vector3(3.1, 1.15, 3.2), "yaw": -1.9, "coat": Color("#465866"), "hat": Color("#3a2b20"), "mug": true, "phase": 2.8},
		{"pos": Vector3(5.4, 1.15, -2.4), "yaw": 1.2, "coat": Color("#7c4a36"), "hat": Color("#2d3638"), "mug": false, "phase": 3.9},
	]
	for ps in patron_specs:
		_add_animated_patron(tav_root, ps)

	var sign: Label3D = world.place_sign(origin + Vector3(0.5, 12.6, -1.5), "THE BENT PROP · TAVERN")
	sign.pixel_size = 0.017

func _build_x_rail_span(parent: Node3D, a: Vector3, b: Vector3, bays: int) -> void:
	var seg := b - a
	var total_len := seg.length()
	if total_len < 0.2:
		return
	var yaw := atan2(seg.x, seg.z)
	var mid := (a + b) * 0.5
	_b(parent, Vector3(0.16, 0.14, total_len + 0.16), mid + Vector3.UP * 1.02, _wood_beam, Vector3(0, yaw, 0))
	_b(parent, Vector3(0.14, 0.12, total_len + 0.16), mid + Vector3.UP * 0.14, _wood_beam, Vector3(0, yaw, 0))
	var bay_len := total_len / float(maxi(1, bays))
	var diag_len := sqrt(bay_len * bay_len + 0.88 * 0.88)
	var diag_ang := atan2(0.88, bay_len)
	for i in bays:
		var t0 := float(i) / float(bays)
		var t1 := float(i + 1) / float(bays)
		var bc := a.lerp(b, (t0 + t1) * 0.5) + Vector3.UP * 0.58
		_b(parent, Vector3(0.10, 0.10, diag_len), bc, _wood_beam, Vector3(diag_ang, yaw, 0))
		_b(parent, Vector3(0.10, 0.10, diag_len), bc, _wood_beam, Vector3(-diag_ang, yaw, 0))
		if i > 0:
			_b(parent, Vector3(0.15, 1.05, 0.15), a.lerp(b, t0) + Vector3.UP * 0.52, _wood_beam)

func _find_skel_bp(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skel_bp(c)
		if f != null:
			return f
	return null

func _tint_patron_garments(node: Node, coat_mat: Material, scarf_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null:
					if sm.resource_name == "AviatorJacket":
						mi.set_surface_override_material(si, coat_mat)
					elif sm.resource_name == "AviatorScarf":
						mi.set_surface_override_material(si, scarf_mat)
	for c in node.get_children():
		_tint_patron_garments(c, coat_mat, scarf_mat)

func _add_animated_patron(parent: Node3D, spec: Dictionary) -> void:
	var p := Node3D.new()
	p.position = spec["pos"]
	p.rotation.y = float(spec["yaw"])
	parent.add_child(p)
	var coat := _std(spec["coat"], 0.72)
	var hat := _std(spec["hat"], 0.78)
	var has_mug := bool(spec.get("mug", false))
	var av_tmpl := BayVisitors._get_aviator_template()
	if av_tmpl != null:
		var inst := av_tmpl.instantiate() as Node3D
		if inst != null:
			inst.name = "TavernPatronAviatorGLB"
			p.add_child(inst)
			_tint_patron_garments(inst, coat, hat)
			var ap := BayVisitors._find_anim_player(inst)
			if ap != null:
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				var clip := "Idle_Torch_Loop" if has_mug else "Idle_Loop"
				if not ap.has_animation(clip):
					clip = "Idle_Loop"
				if ap.has_animation(clip):
					var anim := ap.get_animation(clip)
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
					ap.play(clip)
					ap.advance(float(spec["phase"]) * 0.45)
			if has_mug:
				var skel := _find_skel_bp(inst)
				if skel != null:
					var ba := BoneAttachment3D.new()
					ba.bone_name = "DEF-hand.R"
					skel.add_child(ba)
					var amber_mug := _std(Color("#e69c32"), 0.35, 0.0, 0.55)
					var foam_top := _std(Color("#faf4e6"), 0.85)
					_c(ba, 0.085, 0.085, 0.20, Vector3(0.0, 0.04, 0.06), amber_mug, 8)
					_c(ba, 0.09, 0.09, 0.055, Vector3(0.0, 0.15, 0.06), foam_top, 8)
			rigged_patrons.append({
				"node": p,
				"anim": ap,
				"base_yaw": float(spec["yaw"]),
				"phase": float(spec["phase"]),
			})
			return
	# Procedural fallback if aviator.glb is absent
	var skin := _std(Color("#e2b792"), 0.78)
	var pants := _std(Color("#2a333c"), 0.86)
	_b(p, Vector3(0.42, 0.72, 0.26), Vector3(0, 0.36, 0), pants)
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.72, 0)
	p.add_child(torso)
	_b(torso, Vector3(0.52, 0.72, 0.30), Vector3(0, 0.36, 0), coat)
	_b(torso, Vector3(0.34, 0.36, 0.34), Vector3(0, 0.92, 0), skin)
	_b(torso, Vector3(0.40, 0.18, 0.40), Vector3(0, 1.12, 0), hat)
	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.33, 0.64, 0)
	torso.add_child(arm_r)
	_b(arm_r, Vector3(0.16, 0.54, 0.18), Vector3(0, -0.22, -0.06), coat)
	if has_mug:
		var amber_mug := _std(Color("#e69c32"), 0.35, 0.0, 0.55)
		var foam_top := _std(Color("#faf4e6"), 0.85)
		_c(arm_r, 0.09, 0.09, 0.22, Vector3(0, -0.46, -0.18), amber_mug, 8)
		_c(arm_r, 0.095, 0.095, 0.06, Vector3(0, -0.34, -0.18), foam_top, 8)
	_patrons.append({
		"torso": torso,
		"arm": arm_r,
		"mug": has_mug,
		"phase": float(spec["phase"]),
	})

func _build_stovepipe_smoke(origin: Vector3, heads: Array) -> void:
	if _smoke_mat == null:
		_smoke_mat = ShaderMaterial.new()
		_smoke_mat.shader = STEAM_PUFF_SHADER
		_smoke_mat.render_priority = 1
	for hi in heads.size():
		var h: Vector3 = heads[hi]
		var gp := GPUParticles3D.new()
		gp.name = "TavernStoveSmokeGPU_%d" % hi
		gp.position = origin + h + Vector3(0.0, 0.45, 0.0)
		gp.amount = 24
		gp.lifetime = 4.6
		gp.preprocess = 2.6
		gp.emitting = true
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.visibility_aabb = AABB(Vector3(-6.0, -2.0, -6.0), Vector3(16.0, 16.0, 16.0))
		var proc := ParticleProcessMaterial.new()
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		proc.emission_sphere_radius = 0.22
		proc.direction = Vector3(0.42, 1.0, -0.20).normalized()
		proc.spread = 16.0
		proc.initial_velocity_min = 1.05
		proc.initial_velocity_max = 1.85
		proc.gravity = Vector3(0.32, 0.16, -0.14)
		proc.damping_min = 0.24
		proc.damping_max = 0.42
		proc.scale_min = 0.72
		proc.scale_max = 1.15
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.44))
		sc.add_point(Vector2(0.48, 1.38))
		sc.add_point(Vector2(1.0, 2.35))
		var sct := CurveTexture.new()
		sct.curve = sc
		proc.scale_curve = sct
		var grad := Gradient.new()
		grad.set_color(0, Color(0.95, 0.89, 0.82, 0.0))
		grad.add_point(0.16, Color(0.94, 0.87, 0.80, 0.76))
		grad.add_point(0.65, Color(0.76, 0.72, 0.78, 0.46))
		grad.set_color(1, Color(0.68, 0.65, 0.72, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = grad
		proc.color_ramp = gt
		gp.process_material = proc
		var q := QuadMesh.new()
		q.size = Vector2(1.55, 1.55)
		q.material = _smoke_mat
		gp.draw_pass_1 = q
		add_child(gp)
		stove_smoke_gpu.append(gp)

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _smoke_mat != null:
		_smoke_mat.set_shader_parameter("daylight", day)
		_smoke_mat.set_shader_parameter("golden", gold)
		_smoke_mat.set_shader_parameter("twilight", twi)

func sync(clk: float, dt: float) -> void:
	tavern_prop.rotation.x += dt * 0.85

	# Buoyant gentle OceanSwell heave & roll on The Bent Prop's oil-drum pontoon raft!
	var tav_swell := OceanSwell.sample(Vector2(Slipway.TAVERN_ORIGIN.x, Slipway.TAVERN_ORIGIN.z), clk)
	tav_root.position.y = float(tav_swell["height"]) * 0.36
	var t_slope: Vector2 = tav_swell["slope"]
	tav_root.rotation.z = t_slope.x * 0.14
	tav_root.rotation.x = t_slope.y * 0.12

	# Animate rigged tavern aviator patrons swaying & raising mugs to the accordion!
	for rp in rigged_patrons:
		var ap: AnimationPlayer = rp.get("anim") as AnimationPlayer
		if ap != null and is_instance_valid(ap):
			ap.advance(dt * 0.92)
		var nd: Node3D = rp.get("node") as Node3D
		if nd != null and is_instance_valid(nd):
			var ph := float(rp["phase"])
			nd.rotation.y = float(rp["base_yaw"]) + sin(clk * 1.05 + ph * 1.3) * 0.12
	for p in _patrons:
		var ph: float = float(p["phase"])
		var torso: Node3D = p["torso"]
		var arm: Node3D = p["arm"]
		torso.rotation.z = sin(clk * 1.9 + ph) * 0.055
		torso.rotation.y = sin(clk * 1.1 + ph * 1.3) * 0.14
		if bool(p["mug"]):
			var toast := maxf(0.0, sin(clk * 1.35 + ph * 1.7))
			arm.rotation.x = -0.55 - pow(toast, 2.0) * 0.95
		else:
			arm.rotation.x = -0.22 + sin(clk * 2.4 + ph) * 0.22
