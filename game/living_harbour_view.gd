extends Node3D
## Phase V1 · "The Living Slipway" 3D Visual Scene & Animated World Craft (Concept Video Beats 1, 2 & 4):
##   - Beat 1 (00:00-00:03): Open-water steaming lava-cracked black volcanic reef + piling lattice salvage derrick
##     hoisting a glowing 4-eyed coral-and-kelp brass relic engine with pouring water curtains & surface ripples.
##   - Beat 2 (00:04-00:09): Buoyant blue-drum & rubber-tire floating drydock yard, operable timber keel cradle,
##     weathered olive-drab sister flying boat, east-facing arc-welder showering 85 electric-blue sparks + cyan core,
##     rusty lattice jib crane, gleaming riveted copper steam boiler venting white plumes, and 2 mechanics
##     rolling a rusty fuel drum & clinking frothy beer mugs!
##   - Beat 3/Bay Backdrop (00:08-00:12): 2 working harbour steam trawlers cruising the misty western bay.
##   - Beat 4 (00:10-00:14): Distant atmospheric dark-basalt fjord waterfall cliffs + the 186 m gleaming
##     faceted riveted-silver rigid zeppelin *LZ-4 Argent Spire* with 14 glowing portholes, 4 volumetric
##     downward searchlight cones, and 3 hanging coiled-rope mooring lines!

const Palette = preload("res://game/palette.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Slipway = preload("res://game/world/living_slipway.gd")
const Archipelago = preload("res://game/terrain/archipelago.gd")
const Contact = preload("res://game/shore_contact.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const METAL_NOR := "res://game/assets/textures/polyhaven/rusty_metal_sheet_nor_gl_1k.jpg"
const METAL_ROUGH := "res://game/assets/textures/polyhaven/rusty_metal_sheet_rough_1k.jpg"

var drydock_root := Node3D.new()
var cradle_node := Node3D.new()
var sister_boat := Node3D.new()
var weld_sparks: CPUParticles3D
var weld_streaks: Array[MeshInstance3D] = []
var weld_deck_glow: MeshInstance3D
var weld_core: MeshInstance3D
var weld_halo: MeshInstance3D
var weld_light: OmniLight3D
var weld_visor: MeshInstance3D
var welder_arm: Node3D
var boiler_plume_a: CPUParticles3D
var boiler_plume_b: CPUParticles3D
var boiler_steam_puffs: Array[Dictionary] = []
var boiler_gpu_steam: Array[GPUParticles3D] = []
var reef_gpu_steam: Array[GPUParticles3D] = []
var rigged_dockhands: Array[Dictionary] = []
var _gpu_steam_mat: ShaderMaterial

var derrick_root := Node3D.new()
var derrick_cable: MeshInstance3D
var derrick_hook := Node3D.new()
var relic_node := Node3D.new()
var relic_water_curtain: CPUParticles3D
var relic_water_streams: Array[MeshInstance3D] = []
var reef_steam_puffs: Array[Dictionary] = []
var relic_ripples: Array[MeshInstance3D] = []
var reef_vents: Array[CPUParticles3D] = []
var lava_veins: Array[StandardMaterial3D] = []

var roller_a := Node3D.new()
var roller_b := Node3D.new()
var rolling_drum: MeshInstance3D
var mug_a: Node3D
var mug_b: Node3D

var zeppelin_root := Node3D.new()
var zeppelin_props: Array[Node3D] = []
var searchlight_pivots: Array[Node3D] = []
var mooring_lines: Array[Dictionary] = []

var _trawlers: Array[Dictionary] = []
var _jack_skirt := Node3D.new()
var _puff_tex: GradientTexture2D

var _wood_plank: ShaderMaterial
var _wood_dark: ShaderMaterial
var _copper_mat: Material
var _rust_steel: Material
var _drum_blue: Material
var _silver_duralumin: Material
var _olive_duralumin: Material
var _vol_cone_mat: ShaderMaterial
var _steam_puff_mat: ShaderMaterial
var _tire_mat: StandardMaterial3D
var _rope_mat: StandardMaterial3D

func _ready() -> void:
	_init_shared_materials()
	_build_jacks_dock_buoyancy_clutter()
	_build_volcanic_reef_and_derrick()
	_build_living_floating_drydock()
	_build_bay_steam_trawlers()
	_build_waterfall_basalt_cliffs()
	_build_silver_rigid_zeppelin()

func _get_puff_tex() -> GradientTexture2D:
	if _puff_tex != null:
		return _puff_tex
	var g := Gradient.new()
	g.set_offset(0, 0.0)
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.add_point(0.45, Color(1, 1, 1, 0.56))
	g.set_offset(2, 1.0)
	g.set_color(2, Color(1, 1, 1, 0.0))
	_puff_tex = GradientTexture2D.new()
	_puff_tex.width = 32
	_puff_tex.height = 32
	_puff_tex.fill = GradientTexture2D.FILL_RADIAL
	_puff_tex.fill_from = Vector2(0.5, 0.5)
	_puff_tex.fill_to = Vector2(1.0, 0.5)
	_puff_tex.gradient = g
	return _puff_tex

func _make_metal(tint: Color, patina: Color, metallic: float, rough: float, panel_sc := 0.55, patina_amt := 0.28, rivet_amt := 0.55) -> Material:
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
		sm.set_shader_parameter("panel_scale", panel_sc)
		sm.set_shader_parameter("patina_amount", patina_amt)
		sm.set_shader_parameter("rivet_amount", rivet_amt)
		return sm
	var std := StandardMaterial3D.new()
	std.albedo_color = tint
	std.metallic = metallic * 0.3
	std.roughness = rough
	return std

func _std(col: Color, rough := 0.80, metal := 0.0, glow := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _init_shared_materials() -> void:
	_wood_plank = LivingWorld.make_timber_material(Color("#72533c"), 0.76)
	_wood_dark = LivingWorld.make_timber_material(Color("#543b2a"), 0.84)
	_copper_mat = _make_metal(Color("#c96d3b"), Color("#4d3a2e"), 0.84, 0.26, 0.78, 0.28, 0.72)
	_rust_steel = _make_metal(Color("#634c3c"), Color("#3e291e"), 0.52, 0.50, 0.85, 0.45, 0.50)
	_drum_blue = _make_metal(Color("#3d6385"), Color("#3f3128"), 0.54, 0.42, 1.15, 0.28, 0.35)
	_silver_duralumin = _make_metal(Color("#cdd2d9"), Color("#7c8088"), 0.88, 0.24, 0.20, 0.18, 0.78)
	_olive_duralumin = _make_metal(Color("#6d7567"), Color("#423c32"), 0.46, 0.45, 0.65, 0.30, 0.62)
	_tire_mat = _std(Color("#1c1f23"), 0.92, 0.04)
	_rope_mat = _std(Color("#b89562"), 0.91)

	_vol_cone_mat = ShaderMaterial.new()
	_vol_cone_mat.shader = preload("res://game/terrain/volumetric_cone.gdshader")
	_vol_cone_mat.set_shader_parameter("beam_color", Color(1.0, 0.92, 0.74, 1.0))
	_vol_cone_mat.set_shader_parameter("intensity", 0.66)

	var steam_sh := Shader.new()
	steam_sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
varying vec3 wn;
void vertex() {
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float core = smoothstep(0.05, 0.58, ndv);
	float sun_h = clamp(dot(wn, normalize(vec3(-0.66, 0.30, -0.68))) * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = mix(vec3(0.58, 0.55, 0.68), vec3(1.00, 0.94, 0.86), smoothstep(0.20, 0.82, sun_h));
	ALPHA = core * 0.82;
}
"""
	_steam_puff_mat = ShaderMaterial.new()
	_steam_puff_mat.shader = steam_sh
	_gpu_steam_mat = ShaderMaterial.new()
	_gpu_steam_mat.shader = STEAM_PUFF_SHADER
	_gpu_steam_mat.render_priority = 1

func _make_gpu_steam(parent: Node3D, node_name: String, origin: Vector3, count: int, life: float, quad_sz: float, tint: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.position = origin
	p.amount = count
	p.lifetime = life
	p.preprocess = life * 0.65
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-10.0, -2.0, -10.0), Vector3(22.0, 22.0, 22.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.42
	proc.direction = Vector3(0.32, 1.0, -0.22).normalized()
	proc.spread = 20.0
	proc.initial_velocity_min = 1.6
	proc.initial_velocity_max = 2.8
	proc.gravity = Vector3(0.28, 0.25, -0.15)
	proc.scale_min = 0.78
	proc.scale_max = 1.38
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.46))
	sc.add_point(Vector2(0.45, 1.38))
	sc.add_point(Vector2(1.0, 2.45))
	var sct := CurveTexture.new()
	sct.curve = sc
	proc.scale_curve = sct
	var grad := Gradient.new()
	grad.set_color(0, Color(tint.r, tint.g, tint.b, 0.0))
	grad.add_point(0.16, Color(tint.r, tint.g, tint.b, 0.82))
	grad.add_point(0.65, Color(tint.r, tint.g, tint.b, 0.52))
	grad.set_color(1, Color(tint.r, tint.g, tint.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	proc.color_ramp = gt
	p.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(quad_sz, quad_sz)
	q.material = _gpu_steam_mat
	p.draw_pass_1 = q
	parent.add_child(p)
	return p

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _gpu_steam_mat != null:
		_gpu_steam_mat.set_shader_parameter("daylight", day)
		_gpu_steam_mat.set_shader_parameter("golden", gold)
		_gpu_steam_mat.set_shader_parameter("twilight", twi)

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

func _s(parent: Node3D, r: float, pos: Vector3, m: Material, scale_v := Vector3.ONE) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi

func _torus(parent: Node3D, ir: float, orad: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = ir
	tm.outer_radius = orad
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

func _make_steam_cluster(parent: Node3D, base_r: float, pos: Vector3) -> Node3D:
	var cl := Node3D.new()
	cl.position = pos
	parent.add_child(cl)
	var lobes := [
		{"off": Vector3.ZERO, "sc": 1.0},
		{"off": Vector3(base_r * 0.48, base_r * 0.22, -base_r * 0.20), "sc": 0.78},
		{"off": Vector3(-base_r * 0.44, -base_r * 0.16, base_r * 0.24), "sc": 0.72},
		{"off": Vector3(base_r * 0.12, base_r * 0.46, base_r * 0.28), "sc": 0.66},
	]
	for lb in lobes:
		var mi := _s(cl, base_r * float(lb["sc"]), lb["off"], _steam_puff_mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cl

func _make_plume(parent: Node3D, pos: Vector3, count: int, lifetime: float, vel_min: float, vel_max: float, puff_sz: float, col: Color, grav := Vector3(0.9, 2.2, -0.4)) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = count
	p.lifetime = lifetime
	p.explosiveness = 0.0
	p.randomness = 0.35
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = grav
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.scale_amount_min = 0.65
	p.scale_amount_max = 2.05
	var q := QuadMesh.new()
	q.size = Vector2(puff_sz, puff_sz)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = _get_puff_tex()
	m.albedo_color = col
	q.material = m
	p.mesh = q
	parent.add_child(p)
	return p

func _build_jacks_dock_buoyancy_clutter() -> void:
	_jack_skirt.name = "JacksDockBuoyancy"
	add_child(_jack_skirt)
	for dz in [13.5, 9.5, 5.5, 1.5, -2.2]:
		_c(_jack_skirt, 0.42, 0.42, 1.9, Vector3(-6.1, 0.25, dz), _drum_blue, 10, Vector3(0, 0, PI * 0.5))
		_torus(_jack_skirt, 0.22, 0.42, Vector3(-5.52, 0.58, dz), _tire_mat, Vector3(0, 0, PI * 0.5))
	_torus(_jack_skirt, 0.28, 0.64, Vector3(-6.5, 1.02, 14.1), _rope_mat)
	_torus(_jack_skirt, 0.18, 0.46, Vector3(-6.5, 1.15, 14.1), _rope_mat)

# ==============================================================================
# 1) BEAT 1 — OPEN-WATER STEAMING VOLCANIC REEF & PILING DERRICK (00:00-00:03)
# ==============================================================================
func _build_volcanic_reef_and_derrick() -> void:
	var reef_root := Node3D.new()
	reef_root.name = "HarbourVolcanicReef"
	add_child(reef_root)

	# Wet dark volcanic basalt shader using Poly Haven `seaside_rock` normal relief + surf sheen!
	var vrock_sh := Shader.new()
	vrock_sh.code = """
shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 nt = texture(rock_normal, wp.xz * 0.18 + wp.xy * 0.12).xyz * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + vec3(nt.x, nt.y, 0.0) * 1.15);
	float wet = 1.0 - smoothstep(0.0, 2.2, wp.y);
	vec3 base = mix(vec3(0.20, 0.18, 0.18), vec3(0.09, 0.10, 0.12), wet * 0.7);
	ALBEDO = base * (0.85 + 0.30 * clamp(nt.y + 0.5, 0.0, 1.0));
	ROUGHNESS = mix(0.76, 0.24, wet);
	SPECULAR = mix(0.35, 0.72, wet);
}
"""
	var basalt_wet := ShaderMaterial.new()
	basalt_wet.shader = vrock_sh
	var r_nor := Archipelago._load_shared_tex(Archipelago.POLYHAVEN_ROCK_NOR)
	if r_nor != null:
		basalt_wet.set_shader_parameter("rock_normal", r_nor)

	var crags := Archipelago.shared_crag_meshes()
	# Positioned in crystal-clear open turquoise water at (22..29, 0, 44..54) — zero sand overlap!
	var vent_specs := [
		{"pos": Vector3(26.5, -0.3, 50.5), "sc": Vector3(4.8, 3.8, 4.4), "lava": true},
		{"pos": Vector3(21.2, -0.4, 47.2), "sc": Vector3(3.1, 2.1, 2.9), "lava": false},
		{"pos": Vector3(24.0, -0.5, 54.8), "sc": Vector3(3.6, 2.4, 3.4), "lava": true},
		{"pos": Vector3(18.5, -0.7, 51.4), "sc": Vector3(2.1, 1.3, 2.0), "lava": false},
	]
	for idx in vent_specs.size():
		var vs: Dictionary = vent_specs[idx]
		var vp: Vector3 = vs["pos"]
		var vsc: Vector3 = vs["sc"]
		var mi := MeshInstance3D.new()
		mi.mesh = crags[idx % crags.size()]
		mi.material_override = basalt_wet
		mi.position = vp
		mi.scale = vsc
		mi.rotation.y = float(idx) * 1.3
		reef_root.add_child(mi)
		var r_sh := CylinderShape3D.new()
		r_sh.radius = maxf(vsc.x, vsc.z) * 0.85
		r_sh.height = maxf(2.6, vsc.y * 1.35)
		Contact.solid(reef_root, r_sh, Vector3(vp.x, vp.y + r_sh.height * 0.35, vp.z), Contact.TERRAIN)
		if bool(vs["lava"]):
			var lmat := _std(Color("#ff621f"), 0.28, 0.0, 3.6)
			lava_veins.append(lmat)
			_b(reef_root, Vector3(0.28, vsc.y * 0.88, 0.34), vp + Vector3(-0.7, vsc.y * 0.38, 0.8), lmat, Vector3(-0.28, 0.3, 0.32))
			_b(reef_root, Vector3(0.22, vsc.y * 0.65, 0.26), vp + Vector3(0.6, vsc.y * 0.30, 0.9), lmat, Vector3(0.32, -0.2, -0.26))
		if idx < 3:
			var plume := _make_plume(reef_root, vp + Vector3(0, vsc.y * 0.68, 0), 30, 2.6, 1.8, 3.6, 1.65, Color(0.97, 0.96, 0.94, 0.64))
			plume.emitting = false
			reef_vents.append(plume)
			# Painterly billowing GPUParticles3D volcanic reef steam column (replaces solid sphere snowmen & flat CPU beads!)
			var rgpu := _make_gpu_steam(reef_root, "SlipwayReefSteam_%d" % idx, vp + Vector3(0, vsc.y * 0.65, 0), 34, 4.8, 3.0, Color(0.92, 0.96, 0.96))
			reef_gpu_steam.append(rgpu)

	# Timber-Piling Open-Lattice Salvage Derrick Crane in open turquoise water at (16.0, 0.0, 44.0), boom extending WEST to (9.2, 44.0) (frame_02.png!)
	derrick_root.name = "PilingSalvageDerrick"
	derrick_root.position = Vector3(Slipway.REEF_DERRICK_POS.x, 0.0, Slipway.REEF_DERRICK_POS.z)
	derrick_root.rotation.y = PI
	add_child(derrick_root)

	var iron_dark := _std(Color("#252a30"), 0.58, 0.35)
	var brass_m := _std(Color("#cfa04e"), 0.34, 0.45)
	for px in [-2.0, 2.0]:
		for pz in [-2.0, 2.0]:
			_c(derrick_root, 0.21, 0.25, 4.5, Vector3(px, 1.15, pz), _wood_dark, 8)
	_b(derrick_root, Vector3(4.8, 0.26, 4.8), Vector3(0, 2.22, 0), _wood_plank)
	var der_sh := BoxShape3D.new()
	der_sh.size = Vector3(4.8, 3.6, 4.8)
	Contact.solid(derrick_root, der_sh, Vector3(0.0, 0.6, 0.0))
	for dp in 7:
		_b(derrick_root, Vector3(4.84, 0.08, 0.56), Vector3(0, 2.38, -2.1 + float(dp) * 0.70), _wood_plank if dp % 2 == 0 else _wood_dark)
	for side in [-1.9, 1.9]:
		_b(derrick_root, Vector3(4.2, 0.15, 0.15), Vector3(0, 1.25, side), _wood_dark, Vector3(0, 0, 0.36))
		_b(derrick_root, Vector3(4.2, 0.15, 0.15), Vector3(0, 1.25, side), _wood_dark, Vector3(0, 0, -0.36))
		_b(derrick_root, Vector3(0.15, 0.15, 4.2), Vector3(side, 1.25, 0), _wood_dark, Vector3(0.36, 0, 0))
	# Tapered 4-legged open X-braced derrick tower + spoked cable drum (matches frame_02.png open crane tower!)
	var t_legs := [Vector2(-1.45, -1.25), Vector2(0.35, -1.25), Vector2(-1.45, 1.25), Vector2(0.35, 1.25)]
	for lg in t_legs:
		var b_p := Vector3(lg.x, 2.35, lg.y)
		var t_p := Vector3(-0.65 + signf(lg.x + 0.55) * 0.45, 7.25, signf(lg.y) * 0.55)
		_build_cable_bar(derrick_root, b_p, t_p, 0.11, _rust_steel)
	for h_lvl in [3.8, 5.4, 7.1]:
		var sp_w := lerpf(1.7, 0.9, (h_lvl - 2.35) / 4.9)
		_b(derrick_root, Vector3(sp_w, 0.14, 0.14), Vector3(-0.55, h_lvl, -sp_w * 0.62), _rust_steel)
		_b(derrick_root, Vector3(sp_w, 0.14, 0.14), Vector3(-0.55, h_lvl, sp_w * 0.62), _rust_steel)
		_b(derrick_root, Vector3(0.14, 0.14, sp_w * 1.25), Vector3(-0.55 - sp_w * 0.48, h_lvl, 0), _rust_steel)
		_b(derrick_root, Vector3(0.14, 0.14, sp_w * 1.25), Vector3(-0.55 + sp_w * 0.48, h_lvl, 0), _rust_steel)
	_build_cable_bar(derrick_root, Vector3(-1.45, 2.4, -1.2), Vector3(0.1, 5.4, -0.8), 0.065, iron_dark)
	_build_cable_bar(derrick_root, Vector3(0.35, 2.4, -1.2), Vector3(-1.1, 5.4, -0.8), 0.065, iron_dark)
	_build_cable_bar(derrick_root, Vector3(-1.45, 2.4, 1.2), Vector3(0.1, 5.4, 0.8), 0.065, iron_dark)
	_build_cable_bar(derrick_root, Vector3(0.35, 2.4, 1.2), Vector3(-1.1, 5.4, 0.8), 0.065, iron_dark)
	# Compact winch gearbox & spoked cable drum on platform
	_b(derrick_root, Vector3(1.45, 1.05, 1.65), Vector3(-0.55, 2.92, 0), _rust_steel)
	_c(derrick_root, 0.54, 0.54, 1.35, Vector3(0.35, 3.05, 0), iron_dark, 12, Vector3(PI * 0.5, 0, 0))
	_torus(derrick_root, 0.48, 0.62, Vector3(0.35, 3.05, 0.72), brass_m)

	var boom_base := Vector3(0.35, 3.15, 0.0)
	var boom_tip := Vector3(6.8, 11.4, 0.0)  # rotated PI -> world (9.2, 11.4, 44.0) == REEF_HOOK_POS!
	_build_lattice_boom(derrick_root, boom_base, boom_tip, 0.68)
	for sz in [-0.55, 0.55]:
		_build_cable_bar(derrick_root, Vector3(-1.05, 7.2, sz), boom_tip + Vector3(0, -0.1, sz * 0.25), 0.055, iron_dark)
	_c(derrick_root, 0.44, 0.44, 0.26, boom_tip, brass_m, 14, Vector3(PI * 0.5, 0, 0))

	derrick_cable = _c(derrick_root, 0.065, 0.065, 1.0, Vector3(boom_tip.x, 6.0, 0.0), iron_dark, 8)
	derrick_hook.position = Vector3(boom_tip.x, 3.2, 0.0)
	derrick_root.add_child(derrick_hook)
	_b(derrick_hook, Vector3(0.56, 0.78, 0.42), Vector3(0, 0.45, 0), iron_dark)
	_torus(derrick_hook, 0.16, 0.30, Vector3(0, -0.08, 0), iron_dark, Vector3(PI * 0.5, 0, 0))

	relic_node.position = Vector3(boom_tip.x, -2.6, 0.0)
	derrick_root.add_child(relic_node)
	_populate_coral_relic_mesh(relic_node)

	relic_water_curtain = _make_plume(relic_node, Vector3(0, -0.35, 0), 54, 0.90, 0.8, 2.2, 0.82, Color(0.92, 0.99, 1.0, 0.78), Vector3(0, -9.8, 0))
	relic_water_curtain.direction = Vector3.DOWN
	relic_water_curtain.spread = 45.0
	relic_water_curtain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	relic_water_curtain.emission_box_extents = Vector3(1.60, 0.35, 1.40)
	relic_water_curtain.emitting = false

	# 28 deterministic pouring white water-sheet ribbons streaming off the coral relic into the sea (frame_02.png!)
	var stream_mat := _std(Color("#eefdfb"), 0.22, 0.0, 0.48, 0.74)
	for wsi in 28:
		var wmi := _b(derrick_root, Vector3(0.065, 0.85, 0.065), Vector3(boom_tip.x, 1.0, 0.0), stream_mat)
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		relic_water_streams.append(wmi)

	for ri in 4:
		var rmat := _std(Color("#e8fdfb"), 0.3, 0.0, 0.55, 0.58)
		var ring := _torus(derrick_root, 1.85, 2.12, Vector3(boom_tip.x, 0.08, 0.0), rmat)
		relic_ripples.append(ring)

func _populate_coral_relic_mesh(target: Node3D) -> void:
	var brass_m := _make_metal(Color("#c4903a"), Color("#453726"), 0.80, 0.30, 0.9, 0.34, 0.72)
	var bronze_dark := _make_metal(Color("#5c462e"), Color("#2c2520"), 0.62, 0.42, 1.1, 0.38, 0.65)
	var amber_eye := _std(Color("#ff7812"), 0.20, 0.0, 1.65)
	var amber_hot := _std(Color("#ffb83c"), 0.16, 0.0, 2.10)
	var coral_red := _std(Color("#c94333"), 0.78)
	var coral_cyan := _std(Color("#4ea39f"), 0.74)
	var barnacle_cream := _std(Color("#cfc3a8"), 0.88)
	var kelp_green := _std(Color("#3a522b"), 0.88)
	var chain_iron := _std(Color("#252a30"), 0.58, 0.35)

	# Sculpted Multi-Cylinder Pre-Surge Brass Marine Engine Block (replaces flat yellow box -> exact match to frame_02.png!)
	_b(target, Vector3(2.85, 1.35, 2.15), Vector3(0, -0.08, 0), bronze_dark)
	_c(target, 0.82, 0.86, 3.10, Vector3(0, 0.48, 0), brass_m, 16, Vector3(0, 0, PI * 0.5))
	# 4 Ribbed Copper Cylinder Heads + Brass Valve Covers along the top spine
	for ci in 4:
		var cx_pos := -1.05 + float(ci) * 0.70
		_c(target, 0.36, 0.40, 0.85, Vector3(cx_pos, 1.15, 0.0), _copper_mat, 12)
		_s(target, 0.37, Vector3(cx_pos, 1.56, 0.0), brass_m, Vector3(1.0, 0.65, 1.0))
		_torus(target, 0.28, 0.42, Vector3(cx_pos, 1.18, 0.0), bronze_dark)
	# Curved side copper intake manifolds
	for side_z in [-1.0, 1.0]:
		_c(target, 0.16, 0.16, 2.65, Vector3(0, 0.92, side_z * 0.92), _copper_mat, 10, Vector3(0, 0, PI * 0.5))
		_b(target, Vector3(2.45, 0.48, 0.34), Vector3(0, -0.68, side_z * 0.68), brass_m)
	# Twin Spoked Side Turbine Flywheels (left & right ends of engine block!)
	for side_x in [-1.0, 1.0]:
		var fx: float = float(side_x) * 1.66
		_torus(target, 0.72, 0.98, Vector3(fx, 0.12, 0), brass_m, Vector3(0, 0, PI * 0.5))
		_c(target, 0.34, 0.34, 0.44, Vector3(fx, 0.12, 0), bronze_dark, 12, Vector3(0, 0, PI * 0.5))
		for spk in 3:
			_b(target, Vector3(0.16, 1.72, 0.16), Vector3(fx, 0.12, 0), bronze_dark, Vector3(float(spk) * PI / 3.0, 0, 0))
	# 4 Warm Glowing Amber Furnace Porthole Lenses (dark bronze bezels + rich orange-amber core that won't clip white!)
	var eye_offsets: Array[Vector3] = [Vector3(-0.36, 0.05, 1.14), Vector3(0.36, 0.05, 1.14), Vector3(0.0, 0.38, 1.14), Vector3(0.0, -0.28, 1.14)]
	for ep in eye_offsets:
		for sz_dir in [-1.0, 1.0]:
			var s_f: float = float(sz_dir)
			var ez: float = ep.z * s_f
			_torus(target, 0.16, 0.25, Vector3(ep.x, ep.y, ez), bronze_dark, Vector3(PI * 0.5, 0, 0))
			_c(target, 0.18, 0.18, 0.12, Vector3(ep.x, ep.y, ez), amber_eye, 10, Vector3(PI * 0.5, 0, 0))
			_s(target, 0.10, Vector3(ep.x, ep.y, ez + s_f * 0.04), amber_hot)
	# 4-point heavy iron chain bridle meeting at the derrick hook
	for cx in [-1.10, 1.10]:
		for cz in [-0.82, 0.82]:
			_build_cable_bar(target, Vector3(cx, 1.15, cz), Vector3(0, 2.28, 0), 0.075, chain_iron)
	# Branching Red Staghorn Coral Crowns, Turquoise Sponge & Cream Barnacle Clusters
	for side in [-1.0, 1.0]:
		var root_c := Vector3(side * 1.12, 1.48, 0.32)
		_c(target, 0.05, 0.15, 1.25, root_c, coral_red, 7, Vector3(0.24, 0, -side * 0.52))
		_c(target, 0.04, 0.11, 0.88, root_c + Vector3(side * 0.28, 0.22, -0.26), coral_red, 7, Vector3(-0.34, 0, -side * 0.85))
		_c(target, 0.03, 0.09, 0.72, root_c + Vector3(side * 0.10, 0.35, 0.28), coral_red, 7, Vector3(0.55, 0, -side * 0.28))
		_s(target, 0.30, Vector3(side * 0.65, 0.74, 1.02), coral_cyan)
		_s(target, 0.24, Vector3(-side * 0.82, 0.42, -1.04), coral_cyan)
		_s(target, 0.22, Vector3(side * 0.95, -0.25, 0.98), barnacle_cream)
	# Dripping dark-olive sea-kelp ribbons hanging off the crankcase
	for ki in 11:
		var kx := -1.35 + float(ki) * 0.27
		var kz := -0.82 + float(ki % 4) * 0.54
		_b(target, Vector3(0.13, 1.65 + float(ki % 3) * 0.42, 0.07), Vector3(kx, -1.45, kz), kelp_green, Vector3(0.08, float(ki) * 0.7, 0.06))

func build_slung_relic_mini(parent: Node3D) -> Node3D:
	var pod := Node3D.new()
	pod.name = "SlungCoralRelic"
	pod.scale = Vector3.ONE * 0.52
	pod.visible = false
	parent.add_child(pod)
	_populate_coral_relic_mesh(pod)
	return pod

# ==============================================================================
# 2) BEAT 2 — UNOBSTRUCTED FLOATING DRYDOCK, BLUE WELDING & COPPER BOILER (00:04-00:09)
# ==============================================================================
func _build_living_floating_drydock() -> void:
	# Centered at (-14.5, 0.0, 23.0): east edge at x = -5.9 (clear of HOME (0,0.9,10)),
	# north edge connects seamlessly to Jack's slip & Bent Prop gangway, completely unobstructed from east!
	drydock_root.name = "LivingFloatingDrydock"
	drydock_root.position = Vector3(-14.5, 0.0, 23.0)
	add_child(drydock_root)

	var iron_dark := _std(Color("#252a30"), 0.56, 0.35)
	var brass_m := _std(Color("#d4a44e"), 0.30, 0.45)
	var net_mat := _std(Color("#6b5c49"), 0.94)

	# 17.2 x 20.4 m weathered timber pontoon raft with individual chunky relief planks, curb beams, blue oil drums & tire fenders!
	_b(drydock_root, Vector3(17.2, 0.36, 20.4), Vector3(0.0, 0.88, 0.0), _wood_dark)
	_b(drydock_root, Vector3(17.6, 0.32, 20.8), Vector3(0.0, 0.58, 0.0), _wood_dark)
	# Static shore/boat/swim colliders for Floating Drydock raft & vertical copper boiler
	var dd_sh := BoxShape3D.new()
	dd_sh.size = Vector3(17.6, 1.8, 20.8)
	Contact.solid(self, dd_sh, Vector3(-14.5, 0.24, 23.0))
	var boil_sh := CylinderShape3D.new()
	boil_sh.radius = 1.25
	boil_sh.height = 4.5
	Contact.solid(self, boil_sh, Vector3(-11.7, 3.35, 18.4))
	for pl_i in 26:
		var plz := -9.75 + float(pl_i) * 0.78
		var p_h := 0.09 + float(pl_i % 3) * 0.015
		_b(drydock_root, Vector3(17.1, p_h, 0.64), Vector3(0.0, 1.11, plz), _wood_plank if pl_i % 2 == 0 else _wood_dark)
	for curb_x in [-8.35, 8.35]:
		_b(drydock_root, Vector3(0.36, 0.22, 20.2), Vector3(curb_x, 1.24, 0.0), _wood_dark)
	for dz in [-8.4, -5.0, -1.6, 1.8, 5.2, 8.4]:
		_c(drydock_root, 0.48, 0.48, 2.2, Vector3(7.9, 0.28, dz), _drum_blue, 12, Vector3(0, 0, PI * 0.5))
		_c(drydock_root, 0.48, 0.48, 2.2, Vector3(-7.9, 0.28, dz), _drum_blue, 12, Vector3(0, 0, PI * 0.5))
	for tz in [-6.8, -2.4, 2.4, 6.8]:
		_torus(drydock_root, 0.26, 0.50, Vector3(8.84, 0.60, tz), _tire_mat, Vector3(0, 0, PI * 0.5))
		_torus(drydock_root, 0.26, 0.50, Vector3(-8.84, 0.60, tz), _tire_mat, Vector3(0, 0, PI * 0.5))
		_c(drydock_root, 0.18, 0.21, 1.05, Vector3(8.22, 1.42, tz), _wood_dark, 8)
	for tx in [-5.4, 0.0, 5.4]:
		_c(drydock_root, 0.48, 0.48, 2.2, Vector3(tx, 0.28, 9.5), _drum_blue, 12, Vector3(PI * 0.5, 0, 0))
		_torus(drydock_root, 0.26, 0.50, Vector3(tx, 0.60, 10.42), _tire_mat, Vector3(PI * 0.5, 0, 0))

	# Deck Clutter along the eastern waterfront edge (frame_06.png!)
	_s(drydock_root, 1.15, Vector3(4.8, 1.25, 1.4), net_mat, Vector3(1.35, 0.46, 1.15))
	_torus(drydock_root, 0.34, 0.74, Vector3(6.4, 1.20, -2.2), _rope_mat)
	_torus(drydock_root, 0.30, 0.66, Vector3(6.6, 1.20, 7.6), _rope_mat)
	var anc := Node3D.new()
	anc.position = Vector3(6.8, 1.22, -7.8)
	anc.rotation = Vector3(0.08, 0.65, 0.0)
	drydock_root.add_child(anc)
	_c(anc, 0.09, 0.09, 2.2, Vector3(0, 0, 0), _rust_steel, 8, Vector3(PI * 0.5, 0, 0))
	_c(anc, 0.07, 0.07, 1.4, Vector3(0, 0, -0.85), _rust_steel, 8, Vector3(0, 0, PI * 0.5))
	_torus(anc, 0.52, 0.64, Vector3(0, 0, 0.75), _rust_steel, Vector3(PI * 0.5, 0, 0))
	_b(drydock_root, Vector3(1.5, 0.95, 1.4), Vector3(3.4, 1.55, -1.6), _rust_steel)
	_c(drydock_root, 0.42, 0.42, 1.25, Vector3(3.4, 1.72, -1.6), iron_dark, 12, Vector3(0, 0, PI * 0.5))

	# Rusty Steel Lattice Jib Crane standing center-deck between flying boat & copper boiler (frame_06.png!)
	var crane_base := Vector3(0.4, 1.15, -0.8)
	_c(drydock_root, 0.78, 0.95, 0.75, crane_base + Vector3(0, 0.35, 0), _rust_steel, 12)
	_b(drydock_root, Vector3(1.25, 2.6, 1.25), crane_base + Vector3(0, 1.8, 0), _rust_steel)
	var jib_tip := crane_base + Vector3(2.2, 8.8, 3.4)
	_build_lattice_boom(drydock_root, crane_base + Vector3(0.2, 2.2, 0.2), jib_tip, 0.58)
	_build_cable_bar(drydock_root, crane_base + Vector3(-0.2, 3.1, -0.2), jib_tip, 0.05, iron_dark)
	_build_cable_bar(drydock_root, jib_tip, jib_tip - Vector3(0, 3.4, 0), 0.05, iron_dark)
	_b(drydock_root, Vector3(0.42, 0.58, 0.34), jib_tip - Vector3(0, 3.6, 0), iron_dark)

	# GLEAMING RIVETED VERTICAL COPPER STEAM BOILER positioned out on the open east deck (local (2.8, 1.15, -4.6) -> world (-11.7, 1.15, 18.4))!
	var bp := Vector3(2.8, 1.15, -4.6)
	for leg_i in 3:
		var la := TAU * float(leg_i) / 3.0 + 0.3
		_c(drydock_root, 0.11, 0.13, 0.75, bp + Vector3(cos(la) * 0.95, 0.35, sin(la) * 0.95), iron_dark, 8)
	_c(drydock_root, 1.16, 1.16, 3.35, bp + Vector3(0, 2.20, 0), _copper_mat, 18)
	_s(drydock_root, 1.16, bp + Vector3(0, 3.85, 0), _copper_mat, Vector3(1.0, 0.55, 1.0))
	_s(drydock_root, 1.12, bp + Vector3(0, 0.55, 0), _copper_mat, Vector3(1.0, 0.35, 1.0))
	_c(drydock_root, 1.20, 1.20, 0.22, bp + Vector3(0, 2.30, 0), brass_m, 18)
	_b(drydock_root, Vector3(0.24, 0.58, 0.65), bp + Vector3(1.08, 1.35, 0.0), iron_dark)
	_c(drydock_root, 0.24, 0.24, 0.14, bp + Vector3(1.02, 2.90, 0.55), brass_m, 12, Vector3(0, 0, PI * 0.5))
	var red_wheel := _std(Color("#a8352a"), 0.55, 0.2)
	for vw in [Vector3(0.25, 2.15, 1.38), Vector3(0.30, 2.50, -1.38), Vector3(0.42, 4.35, 0.42)]:
		_torus(drydock_root, 0.17, 0.24, bp + vw, red_wheel, Vector3(PI * 0.5, 0, 0))
	# Curved U-bend copper side steam pipes & manifolds (exact match to frame_06 & frame_10!)
	for side_s in [-1.0, 1.0]:
		_c(drydock_root, 0.13, 0.13, 0.65, bp + Vector3(0.0, 3.15, side_s * 1.24), _copper_mat, 10, Vector3(PI * 0.5, 0, 0))
		_c(drydock_root, 0.13, 0.13, 1.75, bp + Vector3(0.0, 2.35, side_s * 1.50), _copper_mat, 10)
		_c(drydock_root, 0.13, 0.13, 0.65, bp + Vector3(0.0, 1.48, side_s * 1.24), _copper_mat, 10, Vector3(PI * 0.5, 0, 0))
	_c(drydock_root, 0.17, 0.21, 1.40, bp + Vector3(0.0, 4.65, 0.0), _copper_mat, 10)
	_c(drydock_root, 0.27, 0.19, 0.16, bp + Vector3(0.0, 5.36, 0.0), brass_m, 10)
	_c(drydock_root, 0.14, 0.16, 1.95, bp + Vector3(0.0, 3.85, -1.50), _copper_mat, 10)
	_c(drydock_root, 0.23, 0.15, 0.14, bp + Vector3(0.0, 4.82, -1.50), brass_m, 10)
	boiler_plume_a = _make_plume(drydock_root, bp + Vector3(0.0, 5.5, 0.0), 34, 2.9, 2.0, 3.6, 1.75, Color(0.98, 0.97, 0.95, 0.68))
	boiler_plume_b = _make_plume(drydock_root, bp + Vector3(0.0, 4.9, -1.50), 26, 2.5, 1.6, 3.1, 1.45, Color(0.98, 0.97, 0.95, 0.60))
	boiler_plume_a.emitting = false
	boiler_plume_b.emitting = false
	boiler_gpu_steam.append(_make_gpu_steam(drydock_root, "DrydockBoilerSteamA", bp + Vector3(0.0, 5.50, 0.0), 38, 4.8, 2.8, Color(1.0, 0.98, 0.94)))
	boiler_gpu_steam.append(_make_gpu_steam(drydock_root, "DrydockBoilerSteamB", bp + Vector3(0.0, 4.90, -1.50), 28, 4.2, 2.2, Color(1.0, 0.98, 0.94)))

	# OPERABLE TIMBER KEEL CRADLE + WEATHERED OLIVE-DRAB SISTER FLYING BOAT (local (-0.7, 1.15, 4.2) -> world (-15.2, 1.15, 27.2))
	cradle_node.position = Vector3(-0.7, 1.15, 4.2)
	drydock_root.add_child(cradle_node)
	for cz in [-2.6, 0.0, 2.6]:
		_b(cradle_node, Vector3(3.4, 0.36, 0.42), Vector3(0, 0.18, cz), _wood_dark)
		_b(cradle_node, Vector3(0.36, 1.15, 0.38), Vector3(-1.25, 0.72, cz), _wood_dark, Vector3(0, 0, -0.25))
		_b(cradle_node, Vector3(0.36, 1.15, 0.38), Vector3(1.25, 0.72, cz), _wood_dark, Vector3(0, 0, 0.25))
	_b(cradle_node, Vector3(0.34, 0.28, 6.4), Vector3(-1.05, 0.38, 0), _wood_plank)
	_b(cradle_node, Vector3(0.34, 0.28, 6.4), Vector3(1.05, 0.38, 0), _wood_plank)

	sister_boat.position = Vector3(0.0, 1.55, 0.0)
	sister_boat.rotation.y = -2.55  # Nose pointing ENE toward the camera & boiler just like frame_06.png!
	cradle_node.add_child(sister_boat)
	_build_weathered_sister_seaplane(sister_boat)

	# LIVE ARC-WELDER MECHANIC ON THE EAST CHINE + BLINDING CYAN CORE & 85 ELECTRIC-BLUE SPARKS (frame_06.png!)
	var welder := Node3D.new()
	welder.position = Vector3(1.95, 1.15, 3.85)
	welder.rotation.y = 1.25
	drydock_root.add_child(welder)
	var skin := _std(Color("#dfa982"), 0.78)
	var apron := _std(Color("#4c382a"), 0.86)
	var shirt := _std(Color("#546875"), 0.84)
	_b(welder, Vector3(0.44, 0.70, 0.28), Vector3(0, 0.35, 0), _std(Color("#283038"), 0.88))
	_b(welder, Vector3(0.54, 0.74, 0.32), Vector3(0, 1.06, 0), shirt)
	_b(welder, Vector3(0.56, 0.82, 0.08), Vector3(0, 0.92, -0.17), apron)
	_b(welder, Vector3(0.34, 0.36, 0.34), Vector3(0, 1.62, -0.04), skin)
	weld_visor = _b(welder, Vector3(0.36, 0.16, 0.10), Vector3(0, 1.64, -0.21), _std(Color("#8cf8ff"), 0.15, 0.0, 4.2))
	welder_arm = Node3D.new()
	welder_arm.position = Vector3(0.28, 1.32, -0.10)
	welder.add_child(welder_arm)
	_b(welder_arm, Vector3(0.16, 0.16, 0.62), Vector3(0, 0, -0.28), shirt)
	_c(welder_arm, 0.035, 0.045, 0.42, Vector3(0, 0.04, -0.66), brass_m, 8, Vector3(PI * 0.5, 0, 0))

	var arc_origin := Vector3(1.46, 2.24, 3.65)
	# Blinding white-cyan plasma core + soft additive halo sprite right outside the hull chine!
	weld_core = _s(drydock_root, 0.24, arc_origin, _std(Color("#f0ffff"), 0.08, 0.0, 6.0))
	weld_Core_no_shadow()
	var halo_q := QuadMesh.new()
	halo_q.size = Vector2(2.45, 2.45)
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hmat.albedo_texture = _get_puff_tex()
	hmat.albedo_color = Color(0.38, 0.90, 1.0, 0.92)
	weld_halo = MeshInstance3D.new()
	weld_halo.mesh = halo_q
	weld_halo.material_override = hmat
	weld_halo.position = arc_origin + Vector3(0.12, 0.0, 0.0)
	weld_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drydock_root.add_child(weld_halo)

	# Additive cyan light pool projected directly onto the wet timber drydock planks beneath the welder (frame_06.png!)
	var pool_q := QuadMesh.new()
	pool_q.size = Vector2(4.2, 4.2)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_texture = _get_puff_tex()
	pmat.albedo_color = Color(0.28, 0.84, 1.0, 0.72)
	weld_deck_glow = MeshInstance3D.new()
	weld_deck_glow.mesh = pool_q
	weld_deck_glow.material_override = pmat
	weld_deck_glow.position = Vector3(1.85, 1.16, 3.55)
	weld_deck_glow.rotation.x = -PI * 0.5
	weld_deck_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drydock_root.add_child(weld_deck_glow)

	# 22 deterministic ballistic 3D electric-blue & white-hot spark streaks showering & bouncing off the planks!
	var streak_mat := _std(Color("#9ef8ff"), 0.1, 0.0, 4.8)
	var streak_hot := _std(Color("#ffffff"), 0.1, 0.0, 5.5)
	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.055, 0.055, 0.34)
	for si in 22:
		var smi := MeshInstance3D.new()
		smi.mesh = streak_mesh
		smi.material_override = streak_hot if si % 3 == 0 else streak_mat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drydock_root.add_child(smi)
		weld_streaks.append(smi)

	weld_sparks = CPUParticles3D.new()
	weld_sparks.position = arc_origin
	weld_sparks.amount = 88
	weld_sparks.lifetime = 0.68
	weld_sparks.explosiveness = 0.10
	weld_sparks.randomness = 0.60
	weld_sparks.local_coords = false
	weld_sparks.direction = Vector3(0.72, -0.32, -0.25).normalized()
	weld_sparks.spread = 72.0
	weld_sparks.gravity = Vector3(0, -13.0, 0)
	weld_sparks.initial_velocity_min = 3.4
	weld_sparks.initial_velocity_max = 8.8
	var sq := QuadMesh.new()
	sq.size = Vector2(0.24, 0.24)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.albedo_texture = _get_puff_tex()
	smat.albedo_color = Color("#9ef6ff")
	sq.material = smat
	weld_sparks.mesh = sq
	drydock_root.add_child(weld_sparks)

	weld_light = OmniLight3D.new()
	weld_light.position = arc_origin + Vector3(0.45, -0.1, 0.0)
	weld_light.light_color = Color("#4ee0ff")
	weld_light.light_energy = 5.2
	weld_light.omni_range = 19.5
	drydock_root.add_child(weld_light)

	# TWO ANIMATED DOCKHANDS ROLLING A RUSTY FUEL DRUM & CLINKING BEER MUGS ON THE OPEN EAST FOREDECK!
	_c(drydock_root, 0.44, 0.44, 1.18, Vector3(4.8, 1.74, -8.2), _drum_blue, 12)
	rolling_drum = _c(drydock_root, 0.45, 0.45, 1.28, Vector3(5.6, 1.60, -6.2), _rust_steel, 14, Vector3(0, 0.25, PI * 0.5))
	mug_a = _build_dockhand(drydock_root, roller_a, Color("#738491"), Color("#2f3842"))
	mug_b = _build_dockhand(drydock_root, roller_b, Color("#7d7868"), Color("#38312a"))

func weld_Core_no_shadow() -> void:
	if weld_core != null:
		weld_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_weathered_sister_seaplane(root: Node3D) -> void:
	var teal_belly := _make_metal(Color("#477278"), Color("#343d3b"), 0.42, 0.48, 0.75, 0.32, 0.62)
	var roundel_red := _std(Color("#9e352b"), 0.78)
	var roundel_cream := _std(Color("#dfd6c3"), 0.82)

	# Instance the sculpted Blender hero twin-engine flying boat (`albatross.glb`) and clothe it in riveted weathered olive-drab & sea-teal PBR metal!
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file("res://game/assets/aircraft/albatross.glb", st) == OK:
		var craft := doc.generate_scene(st) as Node3D
		if craft != null:
			craft.scale = Vector3.ONE * 1.16
			craft.position = Vector3(0.0, 0.42, 0.0)
			root.add_child(craft)
			for node in craft.find_children("*", "MeshInstance3D", true, false):
				var mi := node as MeshInstance3D
				if mi == null or mi.mesh == null:
					continue
				for s in mi.mesh.get_surface_count():
					var m := mi.get_active_material(s) as StandardMaterial3D
					if m == null:
						continue
					var rn := m.resource_name
					if rn == "HandPaintedVermilion" or mi.name.contains("HandPaintedVermilion"):
						mi.set_surface_override_material(s, teal_belly)
					elif rn == "BoilerCopper" or mi.name.contains("BoilerCopper"):
						mi.set_surface_override_material(s, _copper_mat)
					elif rn == "BurnishedBrass" or mi.name.contains("BurnishedBrass"):
						mi.set_surface_override_material(s, _rust_steel)
					elif m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_color.get_luminance() > 0.32:
						mi.set_surface_override_material(s, _olive_duralumin)
			var p_idx := 0
			for prop_n in craft.find_children("Prop*", "Node3D", true, false):
				if not prop_n.name.contains("_"):
					(prop_n as Node3D).rotation.z = 0.42 + float(p_idx) * 0.65
					p_idx += 1
			for side_r in [-1.0, 1.0]:
				_c(craft, 0.42, 0.42, 0.06, Vector3(side_r * 0.92, 0.38, 1.45), roundel_cream, 12, Vector3(0, 0, PI * 0.5))
				_c(craft, 0.28, 0.28, 0.08, Vector3(side_r * 0.93, 0.38, 1.45), roundel_red, 12, Vector3(0, 0, PI * 0.5))
			return

	# Fallback procedural airframe if GLB unavailable
	var glass_dark := _std(Color("#263842"), 0.24, 0.15)
	var prop_dark := _std(Color("#24272b"), 0.55, 0.25)
	_s(root, 1.0, Vector3(0, 0.38, 0), _olive_duralumin, Vector3(1.18, 0.96, 4.95))
	_s(root, 1.0, Vector3(0, -0.08, -0.2), teal_belly, Vector3(1.14, 0.52, 4.55))
	_b(root, Vector3(1.45, 0.62, 1.65), Vector3(0, 0.98, -1.55), glass_dark)
	_b(root, Vector3(14.6, 0.24, 2.25), Vector3(0, 1.72, -0.25), _olive_duralumin)
	for side in [-1.0, 1.0]:
		_c(root, 0.62, 0.54, 1.85, Vector3(side * 2.85, 1.74, -0.75), _olive_duralumin, 14, Vector3(PI * 0.5, 0, 0))
		for bi in 2:
			_b(root, Vector3(0.18, 2.55, 0.08), Vector3(side * 2.85, 1.74, -1.96), prop_dark, Vector3(0, 0, 0.42 + float(bi) * PI * 0.5))

func _tint_dockhand(node: Node, coat_mat: Material, scarf_mat: Material) -> void:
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
		_tint_dockhand(c, coat_mat, scarf_mat)

func _build_dockhand(parent: Node3D, root: Node3D, shirt_c: Color, cap_c: Color) -> Node3D:
	parent.add_child(root)
	var bv = load("res://game/bay/bay_visitors.gd")
	var av_tmpl: PackedScene = bv._get_aviator_template() if bv != null else null
	if av_tmpl != null:
		var inst := av_tmpl.instantiate() as Node3D
		if inst != null:
			inst.name = "DrydockMechanicAviatorGLB"
			inst.rotation.y = PI
			root.add_child(inst)
			_tint_dockhand(inst, _std(shirt_c, 0.66), _std(Color("#e8a846") if rigged_dockhands.size() % 2 == 0 else Color("#4ca8a0"), 0.78))
			var ap: AnimationPlayer = bv._find_anim_player(inst)
			if ap != null:
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				var clip := "Carry_Walk" if ap.has_animation("Carry_Walk") else "Idle_Loop"
				if ap.has_animation(clip):
					var anim := ap.get_animation(clip)
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
					ap.play(clip)
					ap.advance(float(rigged_dockhands.size()) * 0.6)
			rigged_dockhands.append({"root": root, "anim": ap})
			var mug := Node3D.new()
			mug.position = Vector3(0.32, 1.18, -0.34)
			mug.visible = false
			root.add_child(mug)
			_c(mug, 0.095, 0.095, 0.24, Vector3.ZERO, _std(Color("#eb9f34"), 0.3, 0.0, 0.6), 8)
			_c(mug, 0.10, 0.10, 0.07, Vector3(0, 0.13, 0), _std(Color("#fbf6ea"), 0.85), 8)
			return mug
	var skin := _std(Color("#e0b38d"), 0.78)
	var shirt := _std(shirt_c, 0.84)
	var overalls := _std(Color("#2d3844"), 0.86)
	var cap := _std(cap_c, 0.85)
	_b(root, Vector3(0.44, 0.74, 0.28), Vector3(0, 0.37, 0), overalls)
	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0, 0.74, 0)
	root.add_child(torso)
	_b(torso, Vector3(0.52, 0.72, 0.30), Vector3(0, 0.36, 0), shirt)
	_b(torso, Vector3(0.34, 0.36, 0.34), Vector3(0, 0.90, 0), skin)
	_b(torso, Vector3(0.40, 0.16, 0.42), Vector3(0, 1.08, -0.03), cap)
	var arm := Node3D.new()
	arm.name = "ArmR"
	arm.position = Vector3(0.32, 0.62, 0)
	torso.add_child(arm)
	_b(arm, Vector3(0.16, 0.56, 0.18), Vector3(0, -0.24, -0.08), shirt)
	var mug := Node3D.new()
	mug.position = Vector3(0, -0.48, -0.20)
	mug.visible = false
	arm.add_child(mug)
	_c(mug, 0.095, 0.095, 0.24, Vector3.ZERO, _std(Color("#eb9f34"), 0.3, 0.0, 0.6), 8)
	_c(mug, 0.10, 0.10, 0.07, Vector3(0, 0.13, 0), _std(Color("#fbf6ea"), 0.85), 8)
	return mug

func _build_lattice_boom(parent: Node3D, a: Vector3, b: Vector3, width: float) -> void:
	var seg := b - a
	var ln := seg.length()
	var mid := (a + b) * 0.5
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = mid
	var up_dir := seg / maxf(0.01, ln)
	var side := up_dir.cross(Vector3.RIGHT)
	if side.length_squared() < 0.01:
		side = up_dir.cross(Vector3.FORWARD)
	side = side.normalized()
	var fwd := side.cross(up_dir).normalized()
	holder.basis = Basis(side, up_dir, fwd)
	var hw := width * 0.5
	for sx in [-hw, hw]:
		for sz in [-hw, hw]:
			_b(holder, Vector3(0.09, ln, 0.09), Vector3(sx, 0, sz), _rust_steel)
	var bays := maxi(3, int(ln / 1.4))
	var step_h := ln / float(bays)
	var diag := sqrt(width * width + step_h * step_h)
	var ang := atan2(width, step_h)
	for i in bays:
		var y_c := -ln * 0.5 + (float(i) + 0.5) * step_h
		var sgn := 1.0 if i % 2 == 0 else -1.0
		_b(holder, Vector3(0.06, diag, 0.06), Vector3(0, y_c, hw), _rust_steel, Vector3(0, 0, sgn * ang))
		_b(holder, Vector3(0.06, diag, 0.06), Vector3(0, y_c, -hw), _rust_steel, Vector3(0, 0, -sgn * ang))

func _build_cable_bar(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var d := b - a
	var ln := d.length()
	var mi := _c(parent, r, r, ln, (a + b) * 0.5, m, 6)
	if ln > 0.01:
		var up_d := d / ln
		var side := up_d.cross(Vector3.RIGHT)
		if side.length_squared() < 0.001:
			side = up_d.cross(Vector3.FORWARD)
		side = side.normalized()
		mi.basis = Basis(side, up_d, side.cross(up_d).normalized())
	return mi

# ==============================================================================
# 3) WORKING HARBOUR STEAM TRAWLERS IN THE MISTY WESTERN BAY (00:08-00:12)
# ==============================================================================
func _build_bay_steam_trawlers() -> void:
	var hull_grey := _make_metal(Color("#55626d"), Color("#3e352e"), 0.42, 0.52, 0.85, 0.36, 0.5)
	var cabin_cream := _std(Color("#dfd6c3"), 0.84)
	var red_boot := _std(Color("#8c352b"), 0.78)
	var lamp_warm := _std(Color("#ffb852"), 0.3, 0.0, 2.2)

	var smoke_sh := Shader.new()
	smoke_sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
void fragment() {
	float fres = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.9);
	ALBEDO = mix(vec3(0.76, 0.74, 0.76), vec3(0.95, 0.90, 0.86), fres);
	ALPHA = fres * 0.38;
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = smoke_sh
	var sp := SphereMesh.new()
	sp.radius = 0.9
	sp.height = 1.4

	var specs := [
		{"center": Vector3(-135.0, 0.0, -38.0), "r": 22.0, "spd": 0.055, "phase": 0.4},
		{"center": Vector3(-125.0, 0.0, 92.0), "r": 18.0, "spd": -0.042, "phase": 2.1},
	]
	for idx in specs.size():
		var s: Dictionary = specs[idx]
		var ship := Node3D.new()
		ship.position = s["center"]
		add_child(ship)
		_b(ship, Vector3(5.2, 2.1, 16.5), Vector3(0, 1.15, 0), hull_grey)
		_b(ship, Vector3(4.6, 1.4, 5.8), Vector3(0, 2.45, -5.8), hull_grey)
		_b(ship, Vector3(5.35, 0.45, 16.8), Vector3(0, 0.35, 0), red_boot)
		_b(ship, Vector3(3.6, 2.5, 4.4), Vector3(0, 3.1, -1.2), cabin_cream)
		_b(ship, Vector3(3.75, 0.65, 1.8), Vector3(0, 3.65, -2.6), lamp_warm)
		_c(ship, 0.42, 0.46, 3.2, Vector3(0, 5.2, 0.4), _rust_steel, 10)
		_c(ship, 0.14, 0.22, 8.8, Vector3(0, 5.6, -4.4), _wood_dark, 8)
		_c(ship, 0.10, 0.14, 5.4, Vector3(0, 4.8, -2.4), _wood_dark, 8, Vector3(0.68, 0, 0))
		_s(ship, 0.28, Vector3(0, 9.8, -4.4), lamp_warm)
		var puffs: Array[MeshInstance3D] = []
		for pi in 4:
			var pmi := MeshInstance3D.new()
			pmi.mesh = sp
			pmi.material_override = smat
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(pmi)
			puffs.append(pmi)
		_trawlers.append({"node": ship, "center": s["center"], "r": float(s["r"]), "spd": float(s["spd"]), "phase": float(s["phase"]), "puffs": puffs})

# ==============================================================================
# 4) BEAT 4 — DISTANT ATMOSPHERIC FJORD WATERFALL CLIFFS & SILVER ZEPPELIN (00:10-00:14)
# ==============================================================================
func _build_waterfall_basalt_cliffs() -> void:
	# Broad multi-buttress fjord canyon walls at 920-1250 m horizon range with atmospheric twilight haze
	# and wide cascading white ribbon waterfalls (recreates frame_14.png without close grey pillars!).
	var cliffs_root := Node3D.new()
	cliffs_root.name = "HarbourWaterfallSpires"
	add_child(cliffs_root)

	var cliff_sh := Shader.new()
	cliff_sh.code = """
shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 uv = abs(wn.x) > 0.6 ? wp.zy * 0.012 : wp.xy * 0.012;
	vec3 nt = texture(rock_normal, uv).xyz * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + vec3(nt.x, nt.y, 0.0) * 0.75);
	float strata = 0.5 + 0.5 * sin(wp.y * 0.065 + cos(wp.x * 0.014 + wp.z * 0.011) * 2.2);
	float vert_groove = 0.5 + 0.5 * sin(wp.z * 0.045 + wp.x * 0.038 + nt.x * 1.4);
	vec3 rock = mix(vec3(0.18, 0.19, 0.25), vec3(0.32, 0.30, 0.36), strata * 0.65 + vert_groove * 0.35);
	float rim_canopy = smoothstep(0.55, 0.90, wn.y) * smoothstep(140.0, 220.0, wp.y);
	rock = mix(rock, vec3(0.19, 0.24, 0.21), rim_canopy * 0.72);
	float dist = distance(CAMERA_POSITION_WORLD, wp);
	float aerial = smoothstep(380.0, 1850.0, dist);
	vec3 haze_col = mix(vec3(0.56, 0.48, 0.62), vec3(0.76, 0.58, 0.54), clamp(1.0 - wp.y / 360.0, 0.0, 1.0));
	ALBEDO = mix(rock, haze_col, clamp(aerial * 0.48, 0.0, 0.62));
	ROUGHNESS = 0.90;
	SPECULAR = 0.22;
}
"""
	var cmat := ShaderMaterial.new()
	cmat.shader = cliff_sh
	var r_nor := Archipelago._load_shared_tex(Archipelago.POLYHAVEN_ROCK_NOR)
	if r_nor != null:
		cmat.set_shader_parameter("rock_normal", r_nor)

	var wf_sh := Shader.new()
	wf_sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
void fragment() {
	float scroll = UV.y * 6.0 - TIME * 1.25;
	float streak = 0.55 + 0.45 * sin(UV.x * 22.0 + sin(scroll * 2.2) * 1.5) * cos(scroll * 3.1);
	float edge = smoothstep(0.0, 0.22, UV.x) * smoothstep(0.0, 0.22, 1.0 - UV.x);
	float top_fade = smoothstep(0.0, 0.09, UV.y);
	float alpha = clamp(edge * top_fade * (0.50 + 0.38 * streak), 0.0, 0.86);
	ALBEDO = mix(vec3(0.80, 0.84, 0.94), vec3(0.99, 0.96, 0.94), streak);
	ALPHA = alpha;
}
"""
	var wf_mat := ShaderMaterial.new()
	wf_mat.shader = wf_sh

	var tree_dark := _std(Color("#222a2a"), 0.92)
	var cliff_specs := [
		# Left WNW sheer fjord waterfall massif framing The Bent Prop & Zeppelin (frame_14.png left!)
		{"pos": Vector3(-860.0, -6.0, -210.0), "rx": 185.0, "rz": 235.0, "h": 275.0, "yaw": 0.28, "wf": true, "wf_dir": Vector3(0.95, 0.0, 0.24)},
		# Right NNW sheer fjord massif creating a wide dramatic twilight canyon gap behind The Bent Prop (frame_14.png right!)
		{"pos": Vector3(-680.0, -6.0, -760.0), "rx": 210.0, "rz": 175.0, "h": 295.0, "yaw": -0.35, "wf": false, "wf_dir": Vector3.RIGHT},
		# WSW distant waterfall cliff wall
		{"pos": Vector3(-890.0, -6.0, 320.0), "rx": 195.0, "rz": 180.0, "h": 245.0, "yaw": -0.22, "wf": true, "wf_dir": Vector3(0.92, 0.0, -0.34)},
	]
	for idx in cliff_specs.size():
		var cs: Dictionary = cliff_specs[idx]
		var cp: Vector3 = cs["pos"]
		var h: float = float(cs["h"])
		var rx: float = float(cs["rx"])
		var rz: float = float(cs["rz"])
		# Main massif + stepped lower shoulder buttress so it reads as a natural rugged cliff massif, never a cylinder!
		var mi := MeshInstance3D.new()
		mi.mesh = _build_sheer_monolith_mesh(rx, rz, h, float(idx) * 2.1 + 0.7)
		mi.material_override = cmat
		mi.position = cp
		mi.rotation.y = float(cs["yaw"])
		cliffs_root.add_child(mi)

		var sub := MeshInstance3D.new()
		sub.mesh = _build_sheer_monolith_mesh(rx * 0.68, rz * 0.72, h * 0.64, float(idx) * 3.4 + 1.9)
		sub.material_override = cmat
		sub.position = cp + Vector3(rx * 0.42, 0.0, rz * 0.48)
		sub.rotation.y = float(cs["yaw"]) + 0.65
		cliffs_root.add_child(sub)

		if bool(cs["wf"]):
			var wdir: Vector3 = (cs["wf_dir"] as Vector3).normalized()
			var wf_pos := cp + Vector3(wdir.x * (rx * 0.88), h * 0.42, wdir.z * (rz * 0.88))
			var qm := QuadMesh.new()
			qm.size = Vector2(24.0, h * 0.84)
			var wmi := MeshInstance3D.new()
			wmi.mesh = qm
			wmi.material_override = wf_mat
			wmi.position = wf_pos
			wmi.rotation.y = atan2(wdir.x, wdir.z)
			wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cliffs_root.add_child(wmi)
			_make_plume(cliffs_root, Vector3(wf_pos.x, 2.5, wf_pos.z), 20, 3.4, 1.5, 3.4, 16.0, Color(0.94, 0.94, 0.98, 0.38), Vector3(0.5, 1.4, 0.0))

func _build_sheer_monolith_mesh(rx: float, rz: float, h: float, seed_v: float) -> ArrayMesh:
	var sides := 24
	var rings := 8
	var pts := PackedVector3Array()
	var nrms := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in rings + 1:
		var t := float(r) / float(rings)
		var step_ledge := 0.05 * sin(t * PI * 3.0)
		var prof := 1.12 if t < 0.08 else (lerpf(1.0, 0.78, pow(t, 1.4)) + step_ledge)
		var y := h * minf(1.0, t * 1.04) * (0.94 + 0.06 * sin(seed_v + float(r))) if r < rings else h
		if r == rings:
			prof = 0.01
		for s in sides:
			var a := TAU * float(s) / float(sides)
			# Angular rocky buttress ridges & clefts instead of a smooth circle!
			var crag := 1.0 + 0.22 * sin(a * 3.0 + seed_v) + 0.14 * cos(a * 5.0 - seed_v * 1.4) + 0.08 * sin(a * 9.0 + t * 4.0)
			var crown_jag := (0.95 + 0.06 * sin(a * 4.0 + seed_v)) if (r >= rings - 2 and r < rings) else 1.0
			pts.append(Vector3(cos(a) * rx * prof * crag, y * crown_jag, sin(a) * rz * prof * crag))
			nrms.append(Vector3.ZERO)
	for r in rings:
		for s in sides:
			var ns := (s + 1) % sides
			var i0 := r * sides + s
			var i1 := (r + 1) * sides + s
			var i2 := r * sides + ns
			var i3 := (r + 1) * sides + ns
			idx.append_array([i0, i2, i1, i2, i3, i1])
	for k in range(0, idx.size(), 3):
		var a0 := idx[k]
		var a1 := idx[k + 1]
		var a2 := idx[k + 2]
		var fn := (pts[a1] - pts[a0]).cross(pts[a2] - pts[a0])
		nrms[a0] += fn
		nrms[a1] += fn
		nrms[a2] += fn
	for i in nrms.size():
		nrms[i] = nrms[i].normalized() if nrms[i].length_squared() > 1e-6 else Vector3.UP
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nrms
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

func _build_faceted_zeppelin_hull(length: float, radius: float) -> ArrayMesh:
	var sides := 16
	var stations := 16
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for st in stations:
		var u0 := float(st) / float(stations)
		var u1 := float(st + 1) / float(stations)
		var z0 := lerpf(-length * 0.5, length * 0.5, u0)
		var z1 := lerpf(-length * 0.5, length * 0.5, u1)
		var r0 := radius * sin(pow(u0, 0.72) * PI)
		var r1 := radius * sin(pow(u1, 0.72) * PI)
		for s in sides:
			var a0 := TAU * float(s) / float(sides)
			var a1 := TAU * float(s + 1) / float(sides)
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0 * 0.94, z0)
			var p10 := Vector3(cos(a1) * r0, sin(a1) * r0 * 0.94, z0)
			var p01 := Vector3(cos(a0) * r1, sin(a0) * r1 * 0.94, z1)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1 * 0.94, z1)
			var fn := (p01 - p00).cross(p10 - p00).normalized()
			verts.append_array([p00, p01, p10, p10, p01, p11])
			norms.append_array([fn, fn, fn, fn, fn, fn])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

func _build_silver_rigid_zeppelin() -> void:
	zeppelin_root.name = "LZ4ArgentSpire"
	add_child(zeppelin_root)

	var iron_dark := _std(Color("#2d333b"), 0.52, 0.35)
	var bronze_car := _make_metal(Color("#8c6e4e"), Color("#423326"), 0.72, 0.34, 0.85, 0.26, 0.68)
	var porthole_glow := _std(Color("#ffab3e"), 0.22, 0.0, 1.75)
	var spot_lens := _std(Color("#ffeed0"), 0.12, 0.0, 3.6)

	var hull_mi := MeshInstance3D.new()
	hull_mi.mesh = _build_faceted_zeppelin_hull(186.0, 16.5)
	hull_mi.material_override = _silver_duralumin
	zeppelin_root.add_child(hull_mi)
	_c(zeppelin_root, 0.25, 2.6, 5.5, Vector3(0, 0, -94.0), iron_dark, 12, Vector3(-PI * 0.5, 0, 0))
	# Structural dark duralumin ring-frames & rigging brace wires along the 186 m envelope (frame_14.png!)
	for rz_frame in [-66.0, -44.0, -22.0, 0.0, 22.0, 44.0, 64.0]:
		var rzf: float = float(rz_frame)
		var uf: float = (rzf + 93.0) / 186.0
		var r_ring: float = 16.62 * sin(pow(clampf(uf, 0.04, 0.96), 0.72) * PI)
		_torus(zeppelin_root, r_ring - 0.22, r_ring + 0.12, Vector3(0, 0, rzf), iron_dark, Vector3(PI * 0.5, 0, 0))
	_b(zeppelin_root, Vector3(36.0, 0.85, 26.0), Vector3(0, 0, 73.0), _silver_duralumin)
	_b(zeppelin_root, Vector3(0.85, 32.0, 26.0), Vector3(0, 0, 73.0), _silver_duralumin)
	_c(zeppelin_root, 1.8, 2.4, 2.2, Vector3(0, 15.6, -12.0), iron_dark, 12)

	for side in [-1.0, 1.0]:
		for pi in 14:
			var pz := -42.0 + float(pi) * 5.8
			var u := (pz + 93.0) / 186.0
			var rx := 16.55 * sin(pow(clampf(u, 0.05, 0.95), 0.72) * PI)
			_c(zeppelin_root, 0.86, 0.86, 0.22, Vector3(side * rx, 1.2, pz), iron_dark, 12, Vector3(0, 0, PI * 0.5))
			_c(zeppelin_root, 0.68, 0.68, 0.30, Vector3(side * rx, 1.2, pz), porthole_glow, 12, Vector3(0, 0, PI * 0.5))

	var gond := Node3D.new()
	gond.position = Vector3(0, -16.8, -22.0)
	zeppelin_root.add_child(gond)
	_b(gond, Vector3(5.6, 4.2, 24.0), Vector3.ZERO, bronze_car)
	_s(gond, 2.8, Vector3(0, 0, -12.0), bronze_car, Vector3(1.0, 0.75, 1.15))
	_s(gond, 2.6, Vector3(0, 0, 12.0), bronze_car, Vector3(0.95, 0.72, 1.05))
	# Individual warm-amber mullioned promenade cabin windows + nose observation deck!
	for wi in 8:
		var wz := -9.2 + float(wi) * 2.55
		_b(gond, Vector3(5.78, 1.25, 1.75), Vector3(0, 0.55, wz), porthole_glow)
	_b(gond, Vector3(4.2, 1.15, 2.2), Vector3(0, 0.52, -12.4), porthole_glow)
	for gz in [-32.0, -12.0]:
		for side_g in [-1.0, 1.0]:
			_build_cable_bar(zeppelin_root, Vector3(side_g * 9.5, -8.5, gz), Vector3(side_g * 2.6, -15.0, gz), 0.11, iron_dark)

	var aft_car := Node3D.new()
	aft_car.position = Vector3(0, -15.2, 34.0)
	zeppelin_root.add_child(aft_car)
	_b(aft_car, Vector3(3.6, 2.8, 11.5), Vector3.ZERO, bronze_car)
	for awi in 4:
		_b(aft_car, Vector3(3.76, 0.88, 1.85), Vector3(0, 0.35, -3.6 + float(awi) * 2.4), porthole_glow)

	for side in [-1.0, 1.0]:
		var pod := Node3D.new()
		pod.position = Vector3(side * 17.8, -4.2, 6.0)
		zeppelin_root.add_child(pod)
		_c(pod, 1.85, 1.55, 8.6, Vector3.ZERO, _silver_duralumin, 12, Vector3(PI * 0.5, 0, 0))
		_build_cable_bar(zeppelin_root, Vector3(side * 12.5, -1.5, 6.0), pod.position, 0.18, iron_dark)
		_build_cable_bar(zeppelin_root, Vector3(side * 11.0, -7.5, 6.0), pod.position, 0.16, iron_dark)
		var prop := Node3D.new()
		prop.position = Vector3(0, 0, 4.6)
		pod.add_child(prop)
		_b(prop, Vector3(0.32, 6.4, 0.16), Vector3.ZERO, iron_dark)
		_b(prop, Vector3(6.4, 0.32, 0.16), Vector3.ZERO, iron_dark)
		zeppelin_props.append(prop)

	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.85
	cone_mesh.bottom_radius = 15.0
	cone_mesh.height = 54.0
	cone_mesh.radial_segments = 24
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false

	var spot_mounts := [
		{"pos": Vector3(0, -18.8, -33.5), "pitch": 0.40, "roll": -0.10},
		{"pos": Vector3(0, -18.8, -10.5), "pitch": -0.24, "roll": 0.14},
		{"pos": Vector3(17.8, -6.0, 4.0), "pitch": 0.14, "roll": 0.22},
		{"pos": Vector3(0, -16.6, 31.0), "pitch": -0.18, "roll": -0.12},
	]
	for sm in spot_mounts:
		var piv := Node3D.new()
		piv.position = sm["pos"]
		piv.rotation = Vector3(float(sm["pitch"]), 0.0, float(sm["roll"]))
		zeppelin_root.add_child(piv)
		_s(piv, 0.85, Vector3.ZERO, spot_lens)
		var cmi := MeshInstance3D.new()
		cmi.mesh = cone_mesh
		cmi.material_override = _vol_cone_mat
		cmi.position = Vector3(0, -27.0, 0)
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(cmi)
		searchlight_pivots.append(piv)

	var drop_anchors := [
		Vector3(0, -18.5, -28.0),
		Vector3(0, -15.5, 4.0),
		Vector3(0, -16.2, 36.0),
	]
	var beacon_amber := _std(Color("#ffb74d"), 0.25, 0.0, 2.4)
	for di in drop_anchors.size():
		var anc_p: Vector3 = drop_anchors[di]
		var rope_line := _c(zeppelin_root, 0.13, 0.13, 1.0, anc_p, _rope_mat, 6)
		var coil_holder := Node3D.new()
		zeppelin_root.add_child(coil_holder)
		_torus(coil_holder, 1.75, 2.04, Vector3.ZERO, _rope_mat, Vector3(0, 0.12, PI * 0.5))
		_torus(coil_holder, 1.50, 1.78, Vector3(0.18, -0.20, 0.06), _rope_mat, Vector3(0.08, -0.14, PI * 0.5))
		_torus(coil_holder, 1.92, 2.18, Vector3(-0.16, 0.14, -0.05), _rope_mat, Vector3(-0.06, 0.20, PI * 0.5))
		var strobe := _s(coil_holder, 0.34, Vector3(0, 2.25, 0), beacon_amber)
		mooring_lines.append({"anchor": anc_p, "line": rope_line, "coil": coil_holder, "strobe": strobe})

func sync(lh: Slipway, clock: float, dt: float, sea_mat: ShaderMaterial = null, player_in_cradle := false) -> void:
	var dd_swell := OceanSwell.sample(Vector2(-14.5, 23.0), clock)
	var dd_slope: Vector2 = dd_swell["slope"]
	drydock_root.position.y = float(dd_swell["height"]) * 0.38
	drydock_root.rotation.z = dd_slope.x * 0.14
	drydock_root.rotation.x = dd_slope.y * 0.12
	_jack_skirt.position.y = float(dd_swell["height"]) * 0.22

	var lift_h := lh.cradle_lift_height()
	cradle_node.position.y = 1.15 + lift_h * 0.45
	sister_boat.visible = (not player_in_cradle and lh.cradle_timer <= 0.01)

	var arc_int := lh.weld_arc_intensity(clock)
	var welding_now := arc_int > 0.05
	if weld_sparks != null:
		weld_sparks.emitting = welding_now
	if weld_core != null:
		weld_core.visible = welding_now
		weld_core.scale = Vector3.ONE * (0.75 + 0.55 * arc_int)
	if weld_halo != null:
		weld_halo.visible = welding_now
		weld_halo.scale = Vector3.ONE * (0.75 + 0.65 * arc_int)
	if weld_deck_glow != null:
		weld_deck_glow.visible = welding_now
		weld_deck_glow.scale = Vector3.ONE * (0.85 + 0.35 * arc_int)
	for si in weld_streaks.size():
		var smi := weld_streaks[si]
		smi.visible = welding_now
		if welding_now:
			var st := fposmod(clock * (2.2 + float(si % 5) * 0.35) + float(si) * 0.19, 1.0)
			var az := -0.85 + float(si % 7) * 0.28
			var spd_h := 1.4 + float(si % 4) * 0.65
			var vx := cos(az) * spd_h
			var vz := sin(az) * spd_h
			var sx := 1.46 + vx * st
			var sz := 3.65 + vz * st
			var drop := 2.24 + 0.45 * st - 3.6 * st * st
			var vy := 0.45 - 7.2 * st
			if drop < 1.18:
				# Bounce sparks off the timber deck planks!
				var bt := st - 0.62
				drop = 1.18 + maxf(0.0, 0.95 * bt - 3.2 * bt * bt)
				vy = 0.95 - 6.4 * bt
			smi.position = Vector3(sx, drop, sz)
			var vdir := Vector3(vx, vy, vz).normalized()
			var r_side := vdir.cross(Vector3.UP)
			if r_side.length_squared() < 0.001:
				r_side = Vector3.RIGHT
			r_side = r_side.normalized()
			smi.basis = Basis(r_side, r_side.cross(vdir).normalized(), -vdir)
			smi.scale = Vector3(1.0, 1.0, lerpf(1.25, 0.45, st))
	if weld_light != null:
		weld_light.visible = welding_now
		weld_light.light_energy = arc_int * 4.6
	if weld_visor != null:
		weld_visor.visible = welding_now
	if welder_arm != null:
		welder_arm.rotation.x = sin(clock * 14.0) * 0.06 if welding_now else 0.25
	if sea_mat != null:
		sea_mat.set_shader_parameter("weld_xz", Vector2(-12.5, 26.8))
		sea_mat.set_shader_parameter("weld_glow", arc_int)

	var shift_t := fposmod(clock, 12.0)
	var t_a := roller_a.get_node_or_null("Torso") as Node3D
	var t_b := roller_b.get_node_or_null("Torso") as Node3D
	var arm_a := t_a.get_node_or_null("ArmR") as Node3D if t_a != null else null
	var arm_b := t_b.get_node_or_null("ArmR") as Node3D if t_b != null else null
	if shift_t < 7.2:
		var roll_u := 0.5 - 0.5 * cos(TAU * shift_t / 7.2)
		var drum_z := lerpf(-7.4, -4.6, roll_u)
		rolling_drum.visible = true
		rolling_drum.position = Vector3(5.8, 1.56, drum_z)
		rolling_drum.rotation.x = roll_u * 6.2
		var dir_sgn := 1.0 if shift_t < 3.6 else -1.0
		roller_a.position = Vector3(5.35, 1.15, drum_z - dir_sgn * 0.95)
		roller_b.position = Vector3(6.25, 1.15, drum_z - dir_sgn * 0.92)
		var face_yaw := PI if dir_sgn > 0.0 else 0.0
		roller_a.rotation.y = face_yaw
		roller_b.rotation.y = face_yaw
		if t_a != null:
			t_a.rotation.x = 0.36
			t_b.rotation.x = 0.34
		if arm_a != null:
			arm_a.rotation.x = -0.95 + sin(clock * 7.0) * 0.14
			arm_b.rotation.x = -0.95 - sin(clock * 7.0) * 0.14
		mug_a.visible = false
		mug_b.visible = false
	else:
		rolling_drum.position = Vector3(6.1, 1.56, -7.2)
		roller_a.position = Vector3(4.05, 1.15, -8.2)
		roller_b.position = Vector3(5.55, 1.15, -8.2)
		roller_a.rotation.y = -PI * 0.5
		roller_b.rotation.y = PI * 0.5
		var toast_u := (shift_t - 7.2) / 4.8
		var clink_lift := sin(clampf(toast_u * 1.4, 0.0, 1.0) * PI)
		if t_a != null:
			t_a.rotation.x = -0.06 * clink_lift
			t_b.rotation.x = -0.06 * clink_lift
		if arm_a != null:
			arm_a.rotation.x = -0.85 - clink_lift * 0.65
			arm_b.rotation.x = -0.85 - clink_lift * 0.65
		mug_a.visible = true
		mug_b.visible = true
	for rd in rigged_dockhands:
		var ap: AnimationPlayer = rd.get("anim", null) as AnimationPlayer
		if ap != null and is_instance_valid(ap):
			ap.advance(dt * 0.95)

	var vphase := lh.vent_phase()
	var lava_pulse := 4.2 if vphase == "erupting" else (3.3 + sin(clock * 14.0) * 0.8 if vphase == "warning" else 2.4 + sin(clock * 2.5) * 0.4)
	for lm in lava_veins:
		lm.emission_energy_multiplier = lava_pulse
	for rv in reef_vents:
		rv.initial_velocity_max = 6.8 if vphase == "erupting" else (4.4 if vphase == "warning" else 2.8)
		rv.scale_amount_max = 2.9 if vphase == "erupting" else 1.95
	var surge_scale := 1.45 if vphase == "erupting" else (1.15 if vphase == "warning" else 0.90)
	for sp_d in reef_steam_puffs:
		var frac := fposmod(clock * 0.38 + float(sp_d["phase"]), 1.0)
		var orig_v: Vector3 = sp_d["origin"]
		var smi_v: Node3D = sp_d["node"]
		smi_v.position = orig_v + Vector3(sin(frac * 6.0 + orig_v.x) * 0.45 + frac * 1.3, frac * 8.2 * surge_scale, -frac * 0.9)
		var env_fade := sin(clampf(frac, 0.04, 0.98) * PI * 0.90)
		var sc_v := (0.58 + frac * 1.85) * surge_scale * (0.45 + 0.65 * env_fade)
		smi_v.scale = Vector3(sc_v, sc_v * 0.90, sc_v)
	for bp_d in boiler_steam_puffs:
		var bfrac := fposmod(clock * 0.36 + float(bp_d["phase"]), 1.0)
		var borig: Vector3 = bp_d["origin"]
		var bmi: Node3D = bp_d["node"]
		var bmul: float = float(bp_d["scale"])
		bmi.position = borig + Vector3(sin(bfrac * 5.0) * 0.28 + bfrac * 1.6, bfrac * 8.6 * bmul, -bfrac * 1.2)
		var benv := sin(clampf(bfrac, 0.04, 0.98) * PI * 0.88)
		var bsc := (0.55 + bfrac * 1.85) * bmul * (0.48 + 0.65 * benv)
		bmi.scale = Vector3(bsc, bsc * 0.94, bsc)

	var r_state := lh.relic_state
	if r_state in ["slung", "cooldown"]:
		relic_node.visible = false
		relic_water_curtain.emitting = false
		for ws in relic_water_streams:
			ws.visible = false
		for rr in relic_ripples:
			rr.visible = false
		derrick_hook.position.y = 6.8
	else:
		relic_node.visible = true
		var prog := lh.relic_progress if r_state == "reeling" else (0.42 + 0.08 * sin(clock * 1.1))
		var relic_y := lerpf(-1.65, 3.85, clampf(prog, 0.0, 1.0))
		relic_node.position.y = relic_y + sin(clock * 2.6) * 0.09
		relic_node.rotation.y = sin(clock * 0.9) * 0.18
		relic_node.rotation.z = sin(clock * 2.2) * (0.11 if vphase == "erupting" else 0.04)
		derrick_hook.position.y = relic_node.position.y + 2.35
		var above_water := relic_node.position.y > -0.35
		relic_water_curtain.emitting = above_water
		var drop_h := maxf(0.35, relic_node.position.y - 0.1)
		for wsi in relic_water_streams.size():
			var wmi := relic_water_streams[wsi]
			wmi.visible = above_water
			if above_water:
				var wa := TAU * float(wsi) / float(relic_water_streams.size())
				var wr := 0.85 + float(wsi % 3) * 0.36
				var fall_t := fposmod(clock * 2.4 + float(wsi) * 0.17, 1.0)
				wmi.position = Vector3(6.8 + cos(wa) * wr, relic_node.position.y - 0.35 - fall_t * drop_h, sin(wa) * wr * 0.85)
				wmi.scale.y = clampf(drop_h * 0.42, 0.45, 1.35)
		for idx in relic_ripples.size():
			var rr := relic_ripples[idx]
			rr.visible = above_water
			if above_water:
				var rp := fposmod(clock * 0.85 + float(idx) * 0.33, 1.0)
				var rsc := 0.55 + rp * 1.65
				rr.scale = Vector3(rsc, 1.0, rsc)
	var boom_top_y := 11.3
	var cable_len := maxf(0.6, boom_top_y - (derrick_hook.position.y + 0.65))
	derrick_cable.position.y = boom_top_y - cable_len * 0.5
	derrick_cable.scale.y = cable_len

	for tr in _trawlers:
		var ang := clock * float(tr["spd"]) + float(tr["phase"])
		var c: Vector3 = tr["center"]
		var r: float = float(tr["r"])
		var sn: Node3D = tr["node"]
		var pos := c + Vector3(cos(ang) * r, sin(clock * 1.3 + float(tr["phase"])) * 0.18, sin(ang) * r * 0.65)
		var nxt := c + Vector3(cos(ang + 0.05 * signf(float(tr["spd"]))) * r, 0.0, sin(ang + 0.05 * signf(float(tr["spd"]))) * r * 0.65)
		sn.position = pos
		sn.rotation.y = atan2(nxt.x - pos.x, nxt.z - pos.z) + PI
		sn.rotation.z = sin(clock * 1.1 + float(tr["phase"])) * 0.04
		var puffs: Array = tr["puffs"]
		for pi in puffs.size():
			var frac := fposmod(clock * 0.28 + float(pi) * 0.25, 1.0)
			var pmi: MeshInstance3D = puffs[pi]
			pmi.position = pos + Vector3(frac * 3.5, 6.8 + frac * 7.5, -frac * 2.0)
			pmi.scale = Vector3.ONE * (0.55 + frac * 1.7)

	var zp := Slipway.zeppelin_pos(clock)
	var zyaw := Slipway.zeppelin_yaw(clock)
	zeppelin_root.position = zp
	zeppelin_root.rotation.y = -zyaw
	zeppelin_root.rotation.z = sin(clock * 0.42) * 0.022
	for pr in zeppelin_props:
		pr.rotation.z += dt * 16.0
	for si in searchlight_pivots.size():
		var piv := searchlight_pivots[si]
		piv.rotation.z = sin(clock * 0.55 + float(si) * 1.4) * 0.16
	var world_rings := Slipway.zeppelin_mooring_rings(clock)
	for mi in mooring_lines.size():
		var entry: Dictionary = mooring_lines[mi]
		var anc_local: Vector3 = entry["anchor"]
		var ring_world: Vector3 = world_rings[mi]
		var ring_local: Vector3 = zeppelin_root.to_local(ring_world)
		var coil: Node3D = entry["coil"]
		coil.position = ring_local
		var delta := ring_local - anc_local
		var ln := maxf(1.0, delta.length())
		var line_mi: MeshInstance3D = entry["line"]
		line_mi.position = (anc_local + ring_local) * 0.5
		line_mi.scale = Vector3(1.0, ln, 1.0)
		var up_d := delta / ln
		var side := up_d.cross(Vector3.RIGHT)
		if side.length_squared() < 0.001:
			side = up_d.cross(Vector3.FORWARD)
		side = side.normalized()
		line_mi.basis = Basis(side, up_d, side.cross(up_d).normalized())
		var strobe: Node3D = entry["strobe"]
		strobe.scale = Vector3.ONE * (0.85 + 0.35 * maxf(0.0, sin(clock * 4.2 + float(mi))))
	if sea_mat != null:
		sea_mat.set_shader_parameter("zeppelin_xz", Vector2(zp.x, zp.z))
		sea_mat.set_shader_parameter("zeppelin_glow", 0.95)
