extends Node3D
## Phase V2 · "Blackwater Smuggler's Run" 3D Set-Piece & Subterranean Cave Airbase View:
##   - Beat A: Sea of 34 towering sunlit painterly cumulonimbus clouds (y = 195..255 m) + the colossal 238 m
##     riveted brass-and-iron Sky-Dreadnought *HMS Leviathan Crown* with 8 fast-spinning blurred propellers,
##     blinking signal lamps, armoured ventral gondolas, and visible propwash slipstream rings!
##   - Beat B: 230 m hexagonal-columnar hand-inked basalt dive canyon (`cel_basalt.gdshader`), swirling mist bands,
##     3 swaying red-and-brass canyon speed-sense gates, and the 85 m Natural Volcanic Stone Archway!
##   - Beat C: Enclosed cliff-ringed Emerald Smuggler's Lagoon (cave cliff wall visible straight through the arch!)
##     with 4 bobbing brass-and-amber Smuggler Flare Alignment Buoys!
##   - Beat D: Mechanized 26 m-tall iron-strapped Timber Blast-Doors (38 m clear opening) leading into the 210 m-deep
##     lantern-lit Subterranean Cave Airbase (*Blackwater Grotto*): 34 m-wide central seaplane canal (2.5x wingspan),
##     wide walkable timber slipway docks, 3 spanning riveted-steel overhead bridge gantry cranes, 28 warm amber
##     hanging lanterns, 2 buoyant twin-float scout seaplanes moored in recessed side water slips, and 4 animated
##     mechanics (glowing marshalling wands, rope haulers & Quartermaster Bruno)!

const Blackwater = preload("res://game/world/blackwater_layout.gd")
const LivingWorld = preload("res://game/living_world.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const Shore = preload("res://game/shore_contact.gd")
const Archipelago = preload("res://game/terrain/archipelago.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const METAL_NOR := "res://game/assets/textures/polyhaven/rusty_metal_sheet_nor_gl_1k.jpg"
const METAL_ROUGH := "res://game/assets/textures/polyhaven/rusty_metal_sheet_rough_1k.jpg"

var dreadnought_root := Node3D.new()
var dreadnought_props: Array[Node3D] = []
var dreadnought_lamps: Array[MeshInstance3D] = []
var wake_rings: Array[MeshInstance3D] = []

var blast_door_left := Node3D.new()
var blast_door_right := Node3D.new()
var bridge_trolleys: Array[Node3D] = []
var moored_floatplanes: Array[Dictionary] = []
var flare_buoys: Array[Node3D] = []
var canyon_flags: Array[Node3D] = []
var canyon_mist_puffs: Array[Dictionary] = []
var canyon_mist_gpu: Array[GPUParticles3D] = []
var cave_steam_gpu: Array[GPUParticles3D] = []
var rigged_cave_crew: Array[Dictionary] = []
var marshaller_arm_l: Node3D
var marshaller_arm_r: Node3D
var rope_crew_a: Node3D
var rope_crew_b: Node3D

var _cel_cliff_mat: ShaderMaterial
var _cel_cave_mat: ShaderMaterial
var _cloud_mat: ShaderMaterial
var _wood_plank: ShaderMaterial
var _wood_dark: ShaderMaterial
var _brass_hull: Material
var _iron_armour: Material
var _rust_gantry: Material
var _amber_lantern: StandardMaterial3D
var _red_pennant: StandardMaterial3D
var _mist_mat: ShaderMaterial
var _cove_steam_mat: ShaderMaterial

func setup(shared_cloud_mat: Material = null) -> void:
	_init_materials(shared_cloud_mat)
	_build_cumulonimbus_cloud_sea_and_dreadnought()
	_build_misty_basalt_canyon_and_archway()
	_build_emerald_lagoon_and_flare_buoys()
	_build_blast_doors_and_subterranean_cave_airbase()

func _make_metal(tint: Color, patina: Color, metallic: float, rough: float, panel_sc := 0.45, patina_amt := 0.28, rivet_amt := 0.70) -> Material:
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
	return _std(tint, rough, metallic * 0.3)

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

func _init_materials(shared_cloud_mat: Material) -> void:
	var r_nor := Archipelago._load_shared_tex(Archipelago.POLYHAVEN_ROCK_NOR)
	var cel_sh := preload("res://game/terrain/cel_basalt.gdshader")

	_cel_cliff_mat = ShaderMaterial.new()
	_cel_cliff_mat.shader = cel_sh
	_cel_cliff_mat.set_shader_parameter("lit_color", Color("#565a5e"))
	_cel_cliff_mat.set_shader_parameter("shadow_color", Color("#252c36"))
	_cel_cliff_mat.set_shader_parameter("moss_color", Color("#3b6434"))
	_cel_cliff_mat.set_shader_parameter("ink_color", Color("#111419"))
	_cel_cliff_mat.set_shader_parameter("ink_strength", 0.82)
	_cel_cliff_mat.set_shader_parameter("moss_amount", 0.78)
	_cel_cliff_mat.set_shader_parameter("canyon_mist", 0.44)
	_cel_cliff_mat.set_shader_parameter("cave_warmth", 0.0)
	if r_nor != null:
		_cel_cliff_mat.set_shader_parameter("rock_normal", r_nor)

	_cel_cave_mat = ShaderMaterial.new()
	_cel_cave_mat.shader = cel_sh
	_cel_cave_mat.set_shader_parameter("lit_color", Color("#5e4736"))
	_cel_cave_mat.set_shader_parameter("shadow_color", Color("#241b17"))
	_cel_cave_mat.set_shader_parameter("ink_color", Color("#0f0c0a"))
	_cel_cave_mat.set_shader_parameter("ink_strength", 0.76)
	_cel_cave_mat.set_shader_parameter("moss_amount", 0.0)
	_cel_cave_mat.set_shader_parameter("canyon_mist", 0.0)
	_cel_cave_mat.set_shader_parameter("cave_warmth", 0.92)
	if r_nor != null:
		_cel_cave_mat.set_shader_parameter("rock_normal", r_nor)

	if shared_cloud_mat is ShaderMaterial:
		_cloud_mat = shared_cloud_mat as ShaderMaterial
	var ghibli_cloud_sh := Shader.new()
	ghibli_cloud_sh.code = """
shader_type spatial;
render_mode unshaded, cull_back;
varying vec3 w_nrm;
varying vec3 w_pos;
void vertex() {
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 n = normalize(w_nrm);
	vec3 sun_d = normalize(vec3(-0.58, 0.74, 0.34));
	vec3 view_d = normalize(CAMERA_POSITION_WORLD - w_pos);
	float ndl = dot(n, sun_d) * 0.5 + 0.5;
	float up = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	float shade = ndl * 0.66 + up * 0.34;
	// Stepped 3-band Ghibli painterly cumulonimbus palette (ivory crown, periwinkle mid, slate-lavender shadow)
	vec3 c_shadow = vec3(0.47, 0.58, 0.74);
	vec3 c_mid = vec3(0.76, 0.85, 0.95);
	vec3 c_lit = vec3(1.00, 0.97, 0.90);
	vec3 col = mix(c_shadow, c_mid, smoothstep(0.32, 0.39, shade));
	col = mix(col, c_lit, smoothstep(0.60, 0.68, shade));
	float ndv = clamp(dot(n, view_d), 0.0, 1.0);
	float rim_glow = pow(1.0 - ndv, 2.4) * smoothstep(0.42, 0.85, shade);
	col = mix(col, vec3(1.0, 0.99, 0.94), rim_glow * 0.55);
	// Subtle hand-drawn cloud contour ink line on dark shadow edges
	float ink_rim = (1.0 - smoothstep(0.08, 0.19, ndv)) * (1.0 - smoothstep(0.35, 0.65, shade));
	col = mix(col, vec3(0.26, 0.34, 0.48), ink_rim * 0.52);
	if (!OUTPUT_IS_SRGB) {
		col = pow(max(col, vec3(0.0)), vec3(2.2));
	}
	ALBEDO = col;
}
"""
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = ghibli_cloud_sh

	_wood_plank = LivingWorld.make_timber_material(Color("#7c593e"), 0.74)
	_wood_dark = LivingWorld.make_timber_material(Color("#543b29"), 0.84)
	_brass_hull = _make_metal(Color("#cf9b42"), Color("#594021"), 0.82, 0.28, 0.28, 0.24, 0.82)
	_iron_armour = _make_metal(Color("#222830"), Color("#15191f"), 0.34, 0.56, 0.24, 0.36, 0.86)
	_rust_gantry = _make_metal(Color("#6b4a35"), Color("#39251a"), 0.52, 0.50, 0.65, 0.42, 0.68)
	_amber_lantern = _std(Color("#ff9d32"), 0.22, 0.0, 1.85)
	_red_pennant = _std(Color("#cf3a2b"), 0.78)
	_red_pennant.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mist_sh := Shader.new()
	mist_sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float soft = pow(ndv, 2.2);
	vec3 col = mix(vec3(0.76, 0.85, 0.88), vec3(0.96, 0.98, 0.98), ndv);
	if (!OUTPUT_IS_SRGB) {
		col = pow(max(col, vec3(0.0)), vec3(2.2));
	}
	ALBEDO = col;
	ALPHA = soft * 0.34;
}
"""
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = mist_sh
	_cove_steam_mat = ShaderMaterial.new()
	_cove_steam_mat.shader = STEAM_PUFF_SHADER
	_cove_steam_mat.render_priority = 1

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

func _s(parent: Node3D, r: float, pos: Vector3, m: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi

func _torus(parent: Node3D, ir: float, orad: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = ir
	tm.outer_radius = orad
	tm.rings = 16
	tm.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _bar(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var d := b - a
	var ln := d.length()
	if ln < 0.05:
		return null
	var mi := _c(parent, r, r, ln, (a + b) * 0.5, m, 8)
	var up := d / ln
	var side := up.cross(Vector3.RIGHT)
	if side.length_squared() < 0.001:
		side = up.cross(Vector3.FORWARD)
	side = side.normalized()
	mi.basis = Basis(side, up, side.cross(up).normalized())
	return mi

func _solid_cliff_box(sz: Vector3, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := _b(self, sz, pos, _cel_cliff_mat, rot)
	var shape := BoxShape3D.new()
	shape.size = sz * 0.94
	var body := Shore.solid(self, shape, pos, Shore.TERRAIN)
	body.rotation = rot
	return mi

# ==============================================================================
# 1) BEAT A — SUNLIT CUMULONIMBUS CLOUD SEA & 238 m BRASS-AND-IRON DREADNOUGHT
# ==============================================================================
func _build_faceted_dreadnought_hull(len_z: float, rad: float) -> ArrayMesh:
	var rings := 18
	var segs := 18
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for ri in rings:
		var u0 := float(ri) / float(rings)
		var u1 := float(ri + 1) / float(rings)
		var z0 := lerpf(-len_z * 0.5, len_z * 0.5, u0)
		var z1 := lerpf(-len_z * 0.5, len_z * 0.5, u1)
		var r0 := rad * sin(pow(u0, 0.70) * PI)
		var r1 := rad * sin(pow(u1, 0.70) * PI)
		for si in segs:
			var a0 := TAU * float(si) / float(segs)
			var a1 := TAU * float(si + 1) / float(segs)
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0 * 0.92, z0)
			var p10 := Vector3(cos(a1) * r0, sin(a1) * r0 * 0.92, z0)
			var p01 := Vector3(cos(a0) * r1, sin(a0) * r1 * 0.92, z1)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1 * 0.92, z1)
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

func _build_cumulonimbus_cloud_sea_and_dreadnought() -> void:
	var cloud_root := Node3D.new()
	cloud_root.name = "SmugglerCumulonimbusSea"
	add_child(cloud_root)

	# Towering sunlit cumulonimbus cloud spires & canyon-rim cloud sea (leaving the canyon dive throat wide clear!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1933
	for ci in 52:
		var side_sgn: float = -1.0 if (ci % 2 == 0) else 1.0
		var near_rim: bool = ci < 22
		var cx_off: float = rng.randf_range(64.0, 145.0) if near_rim else rng.randf_range(135.0, 460.0)
		var cx: float = Blackwater.CORRIDOR_X + side_sgn * cx_off
		var cz: float = rng.randf_range(940.0, 1680.0)
		var cy: float = rng.randf_range(148.0, 188.0) if near_rim else rng.randf_range(168.0, 236.0)
		var base_r: float = rng.randf_range(34.0, 68.0)
		var tower := Node3D.new()
		tower.position = Vector3(cx, cy, cz)
		cloud_root.add_child(tower)
		var main_s := _s(tower, base_r, Vector3.ZERO, _cloud_mat, Vector3(1.22, 0.86, 1.15))
		main_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var top_s := _s(tower, base_r * 0.74, Vector3(side_sgn * -7.0, base_r * 0.64, 4.0), _cloud_mat, Vector3(0.96, 1.12, 0.96))
		top_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var flank_s := _s(tower, base_r * 0.66, Vector3(14.0, -base_r * 0.22, -12.0), _cloud_mat, Vector3(1.12, 0.82, 1.05))
		flank_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Distant horizon cloud deck ahead behind the canyon head so Beat A feels perched high above an endless cloud ocean!
	for hi in 12:
		var hx: float = Blackwater.CORRIDOR_X + (float(hi) - 5.5) * 95.0
		if absf(hx - Blackwater.CORRIDOR_X) < 76.0:
			continue
		var hs := _s(cloud_root, 64.0, Vector3(hx, 156.0 + float(hi % 3) * 14.0, 1180.0 + float(hi % 4) * 115.0), _cloud_mat, Vector3(1.45, 0.72, 1.35))
		hs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Colossal 238 m Riveted Brass-and-Iron Sky-Dreadnought (*HMS Leviathan Crown*)
	dreadnought_root.name = "HMSLeviathanCrown"
	dreadnought_root.position = Blackwater.DREADNOUGHT_HOME
	add_child(dreadnought_root)

	var hull_mi := MeshInstance3D.new()
	hull_mi.mesh = _build_faceted_dreadnought_hull(238.0, 22.0)
	hull_mi.material_override = _iron_armour
	dreadnought_root.add_child(hull_mi)

	# Heavy riveted brass structural rib-straps, armoured prow ram & ventral keel pipework (matches sec_03/sec_04!)
	_c(dreadnought_root, 0.4, 5.2, 14.0, Vector3(0, 0, -123.0), _brass_hull, 14, Vector3(-PI * 0.5, 0, 0))
	for r_idx in 9:
		var rz: float = -88.0 + float(r_idx) * 22.0
		var uf: float = (rz + 119.0) / 238.0
		var rr: float = 22.15 * sin(pow(clampf(uf, 0.04, 0.96), 0.70) * PI)
		_torus(dreadnought_root, rr - 0.42, rr + 0.35, Vector3(0, 0, rz), _brass_hull, Vector3(PI * 0.5, 0, 0))

	# Ventral heavy iron catwalk keel truss, steam exhaust pipes & glowing signal-lamp armoured gondolas!
	_b(dreadnought_root, Vector3(6.8, 1.4, 146.0), Vector3(0, -23.5, -4.0), _iron_armour)
	for kz in range(-64, 68, 16):
		for side_k in [-1.0, 1.0]:
			var sk: float = float(side_k)
			_bar(dreadnought_root, Vector3(sk * 8.5, -17.5, float(kz)), Vector3(sk * 3.2, -23.5, float(kz)), 0.36, _iron_armour)
	for side_p in [-1.0, 1.0]:
		var sp_f: float = float(side_p)
		_c(dreadnought_root, 0.72, 0.72, 118.0, Vector3(sp_f * 9.8, -16.5, -6.0), _rust_gantry, 10, Vector3(PI * 0.5, 0, 0))

	var gond_positions: Array[Vector3] = [Vector3(0, -20.5, -46.0), Vector3(0, -21.2, 22.0)]
	var crimson_lamp := _std(Color("#ff3b28"), 0.2, 0.0, 2.8)
	for gp in gond_positions:
		_b(dreadnought_root, Vector3(8.6, 5.6, 28.0), gp, _iron_armour)
		_b(dreadnought_root, Vector3(9.0, 0.55, 28.4), gp + Vector3(0, 2.4, 0), _brass_hull)
		for wi in 5:
			_s(dreadnought_root, 0.75, gp + Vector3(4.35, 0.2, -8.0 + float(wi) * 4.0), _amber_lantern)
			_s(dreadnought_root, 0.75, gp + Vector3(-4.35, 0.2, -8.0 + float(wi) * 4.0), _amber_lantern)
		var sig := _s(dreadnought_root, 0.95, gp + Vector3(0, -3.1, -13.5), crimson_lamp)
		dreadnought_lamps.append(sig)

	# Cruciform brass-framed tail fins, dorsal conning cupola, heavy diesel smokestacks & signal pennants!
	_b(dreadnought_root, Vector3(46.0, 1.2, 30.0), Vector3(0, 0, 94.0), _brass_hull)
	_b(dreadnought_root, Vector3(1.2, 42.0, 30.0), Vector3(0, 0, 94.0), _brass_hull)
	_b(dreadnought_root, Vector3(9.5, 6.2, 22.0), Vector3(0, 21.5, -36.0), _iron_armour)
	_b(dreadnought_root, Vector3(10.2, 0.8, 22.8), Vector3(0, 24.8, -36.0), _brass_hull)
	for fn_z in [-22.0, -8.0]:
		_c(dreadnought_root, 1.8, 2.3, 11.5, Vector3(0, 25.0, float(fn_z)), _iron_armour, 10, Vector3(0.22, 0, 0))
		_torus(dreadnought_root, 1.65, 2.05, Vector3(0, 30.2, float(fn_z) + 1.2), _brass_hull, Vector3(PI * 0.5 + 0.22, 0, 0))
	for fl_z in [-58.0, 8.0]:
		_b(dreadnought_root, Vector3(0.18, 6.4, 3.8), Vector3(0, -27.2, float(fl_z)), _red_pennant)

	# 8 FAST-SPINNING 4-BLADE BRASS PROPELLERS + TRANSLUCENT MOTION-BLUR DISCS (fixes frozen props in AI video!)
	var blur_mat := _std(Color("#f3d894"), 0.25, 0.1, 0.55, 0.36)
	blur_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var prop_mounts: Array[Vector3] = [
		Vector3(-23.5, -5.5, -48.0), Vector3(23.5, -5.5, -48.0),
		Vector3(-25.5, -2.0, -4.0),  Vector3(25.5, -2.0, -4.0),
		Vector3(-23.0, -5.5, 42.0),  Vector3(23.0, -5.5, 42.0),
		Vector3(-14.5, -13.5, 84.0), Vector3(14.5, -13.5, 84.0),
	]
	for pm in prop_mounts:
		var nac := Node3D.new()
		nac.position = pm
		dreadnought_root.add_child(nac)
		_c(nac, 1.95, 1.55, 9.6, Vector3.ZERO, _brass_hull, 12, Vector3(PI * 0.5, 0, 0))
		_bar(dreadnought_root, Vector3(signf(pm.x) * 14.0, pm.y + 3.0, pm.z), pm, 0.34, _iron_armour)
		var hub := Node3D.new()
		hub.position = Vector3(0, 0, 5.1)
		nac.add_child(hub)
		_b(hub, Vector3(0.52, 9.6, 0.18), Vector3.ZERO, _brass_hull)
		_b(hub, Vector3(9.6, 0.52, 0.18), Vector3.ZERO, _brass_hull)
		var disc := _c(hub, 4.7, 4.7, 0.06, Vector3.ZERO, blur_mat, 18, Vector3(PI * 0.5, 0, 0))
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dreadnought_props.append(hub)

	# Diegetic translucent propwash wake-turbulence rings beneath the keel (gameplay affordance!)
	var wake_ring_mat := _std(Color("#fff2cf"), 0.4, 0.0, 0.85, 0.32)
	for wi in 3:
		var wr := _torus(dreadnought_root, 17.5, 18.6, Vector3(0, -34.0, -38.0 + float(wi) * 38.0), wake_ring_mat, Vector3(0.18, 0, 0))
		wake_rings.append(wr)

# ==============================================================================
# 2) BEAT B — MISTY HEXAGONAL-BASALT CHICANE CANYON & 85 m VOLCANIC ARCHWAY
# ==============================================================================
func _build_misty_basalt_canyon_and_archway() -> void:
	var cx := Blackwater.CORRIDOR_X
	var green_canopy := _std(Color("#365e2d"), 0.86)

	# 12 pairs of towering 145-235 m stepped hexagonal-columnar inked basalt canyon walls (z = 1275..1905)
	# Clear navigable inner gorge width = 52-64 m (thrilling speed sense while > 3.8x wider than Albatross wingspan!)
	for seg_i in 12:
		var z_c: float = 1280.0 + float(seg_i) * 56.0
		var chicane: float = sin(float(seg_i) * 0.65) * 9.0
		var half_gap: float = lerpf(36.0, 28.0, float(seg_i) / 11.0)
		var wall_h: float = lerpf(232.0, 144.0, float(seg_i) / 11.0)
		for side_w in [-1.0, 1.0]:
			var sw: float = float(side_w)
			var wx: float = cx + chicane + sw * (half_gap + 38.0)
			_solid_cliff_box(Vector3(76.0, wall_h, 60.0), Vector3(wx, wall_h * 0.5 - 4.0, z_c), Vector3(0, sw * 0.08, 0))
			for rib_j in 3:
				var rz_off: float = -18.0 + float(rib_j) * 18.0
				var rib_h: float = wall_h * (0.72 + 0.12 * float((seg_i + rib_j) % 3))
				_c(self, 7.2, 8.6, rib_h, Vector3(cx + chicane + sw * (half_gap + 4.5), rib_h * 0.5 - 3.0, z_c + rz_off), _cel_cliff_mat, 6)
			# Jagged volcanic spire crown & multi-dome Ghibli pine canopy on cliff rim
			var spire_h: float = 22.0 + float((seg_i * 7) % 19)
			_c(self, 3.5, 16.0, spire_h, Vector3(wx + sw * 6.0, wall_h + spire_h * 0.42, z_c - 8.0), _cel_cliff_mat, 6)
			_s(self, 16.0, Vector3(wx - sw * 12.0, wall_h + 2.0, z_c), green_canopy, Vector3(1.45, 0.72, 1.35))
			_s(self, 12.5, Vector3(wx - sw * 2.0, wall_h + 7.0, z_c + 11.0), green_canopy, Vector3(1.2, 0.85, 1.15))

		if seg_i % 2 == 0:
			var mp_gpu := _spawn_cove_mist(
				"CanyonMistGPU_%d" % (seg_i / 2),
				Vector3(cx + chicane, 32.0 + float(11 - seg_i) * 10.0, z_c),
				22, 9.5, 22.0, Color(0.84, 0.94, 0.96), 0.42
			)
			canyon_mist_gpu.append(mp_gpu)

	# 3 Diegetic Swaying Red-and-Brass Smuggler Speed-Sense Gates strung across the canyon dive!
	var rope_m := _std(Color("#8c7048"), 0.9)
	for gp in Blackwater.SPEED_GATES:
		var g_node := Node3D.new()
		g_node.position = gp
		add_child(g_node)
		_bar(g_node, Vector3(-28.0, 8.0, 0), Vector3(28.0, 8.0, 0), 0.16, rope_m)
		for fi in [-18.0, -9.0, 0.0, 9.0, 18.0]:
			var fx_p: float = float(fi)
			var flag_piv := Node3D.new()
			flag_piv.position = Vector3(fx_p, 7.8, 0)
			g_node.add_child(flag_piv)
			_b(flag_piv, Vector3(2.2, 3.6, 0.10), Vector3(0, -1.9, 0), _red_pennant)
			canyon_flags.append(flag_piv)
		for lx_s in [-15.0, 15.0]:
			var lx_f: float = float(lx_s)
			_s(g_node, 0.85, Vector3(lx_f, 6.2, 0), _amber_lantern)

	# MONUMENTAL 85 m NATURAL VOLCANIC STONE ARCHWAY AT z = 1650 (clear opening 48 m wide x 52 m tall!)
	var az := Blackwater.ARCH_CENTER.z
	_solid_cliff_box(Vector3(64.0, 128.0, 38.0), Vector3(cx - 56.0, 60.0, az))
	_solid_cliff_box(Vector3(64.0, 128.0, 38.0), Vector3(cx + 56.0, 60.0, az))
	# Spanning natural stone arch bridge overhead (bottom soffit at y = 54 m -> 100% clear below y = 50 m!)
	var arch_segs := 9
	for ai in arch_segs:
		var u0: float = float(ai) / float(arch_segs)
		var u1: float = float(ai + 1) / float(arch_segs)
		var um: float = (u0 + u1) * 0.5
		var ang: float = lerpf(-1.22, 1.22, um)
		var ax: float = cx + sin(ang) * 34.0
		var ay: float = 22.0 + cos(ang) * 39.0
		_b(self, Vector3(14.5, 13.5, 32.0), Vector3(ax, ay, az), _cel_cliff_mat, Vector3(0, 0, -ang * 0.82))
	_solid_cliff_box(Vector3(96.0, 22.0, 32.0), Vector3(cx, 69.0, az))
	_s(self, 18.0, Vector3(cx - 18.0, 81.0, az), green_canopy, Vector3(1.6, 0.5, 1.1))
	_s(self, 16.0, Vector3(cx + 20.0, 80.5, az), green_canopy, Vector3(1.5, 0.5, 1.1))
	# Swaying amber smuggler signal lanterns under the archway crown
	for ax_off in [-17.0, 0.0, 17.0]:
		var ao: float = float(ax_off)
		var ly: float = 52.0 if absf(ao) < 1.0 else 47.0
		_bar(self, Vector3(cx + ao, ly + 4.5, az), Vector3(cx + ao, ly, az), 0.12, rope_m)
		_s(self, 1.05, Vector3(cx + ao, ly - 0.6, az), _amber_lantern)

# ==============================================================================
# 3) BEAT C — CLIFF-RINGED EMERALD SMUGGLER'S LAGOON & FLARE ALIGNMENT BUOYS
# ==============================================================================
func _build_emerald_lagoon_and_flare_buoys() -> void:
	var cx := Blackwater.CORRIDOR_X
	var sand_m := _std(Color("#e2ca96"), 0.90)
	var palm_trunk := _std(Color("#6b4f37"), 0.88)
	var palm_leaf := _std(Color("#3a6e32"), 0.82)
	var waterfall_m := _std(Color("#e8f7f5"), 0.25, 0.0, 0.45, 0.76)

	# Flanking emerald cove cliffs, cascading cliff waterfalls & lush sandy palm beaches (z = 1985..2255)
	for side_c in [-1.0, 1.0]:
		var sc_f: float = float(side_c)
		_solid_cliff_box(Vector3(68.0, 136.0, 280.0), Vector3(cx + sc_f * 108.0, 64.0, 2120.0))
		_s(self, 22.0, Vector3(cx + sc_f * 92.0, 134.0, 2100.0), palm_leaf, Vector3(1.6, 0.65, 3.8))
		# Twin cascading cliff ribbon waterfalls & misty plunge pools feeding the Emerald Lagoon!
		var wf := _b(self, Vector3(0.85, 98.0, 4.4), Vector3(cx + sc_f * 73.5, 48.0, 2135.0 + sc_f * 28.0), waterfall_m)
		wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wf_mist := _s(self, 9.5, Vector3(cx + sc_f * 69.5, 2.2, 2135.0 + sc_f * 28.0), _mist_mat, Vector3(1.2, 0.45, 1.4))
		wf_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_s(self, 28.0, Vector3(cx + sc_f * 68.0, -0.4, 2120.0), sand_m, Vector3(0.85, 0.08, 4.1))
		for pi in 6:
			var pz: float = 2005.0 + float(pi) * 44.0
			var px: float = cx + sc_f * (63.5 + float(pi % 2) * 4.5)
			_c(self, 0.26, 0.44, 8.8, Vector3(px, 4.3, pz), palm_trunk, 7, Vector3(0, 0, -sc_f * 0.18))
			var crown_p := Vector3(px - sc_f * 0.85, 8.5, pz)
			_s(self, 1.35, crown_p + Vector3(0, 0.35, 0), palm_leaf, Vector3(1.2, 0.72, 1.2))
			for fronds in 6:
				var fa: float = float(fronds) * TAU / 6.0 + 0.3
				_b(self, Vector3(3.4, 0.16, 1.15), crown_p + Vector3(cos(fa) * 1.65, -0.25, sin(fa) * 1.65), palm_leaf, Vector3(0.12, -fa, -0.42))

	# 2 Pairs of Bobbing Brass-and-Amber Smuggler Flare Alignment Buoys marking the exact ON STEP touchdown lane!
	for bz in [2065.0, 2175.0]:
		for bx_off in [-19.0, 19.0]:
			var buoy := Node3D.new()
			buoy.position = Vector3(cx + float(bx_off), 0.0, float(bz))
			add_child(buoy)
			_c(buoy, 0.95, 1.25, 1.15, Vector3(0, 0.35, 0), _brass_hull, 10)
			_c(buoy, 0.14, 0.18, 2.8, Vector3(0, 2.1, 0), _iron_armour, 8)
			_s(buoy, 0.62, Vector3(0, 3.6, 0), _amber_lantern)
			flare_buoys.append(buoy)

# ==============================================================================
# 4) BEAT D — 26 m TIMBER BLAST-DOORS & SUBTERRANEAN LANTERN-LIT CAVE AIRBASE
# ==============================================================================
func _build_blast_doors_and_subterranean_cave_airbase() -> void:
	var cx := Blackwater.CORRIDOR_X
	var portal_z := Blackwater.BLAST_DOOR_POS.z  # 1930.0

	# Towering solid cliff massif above & flanking the 38 m-wide x 28 m-tall cave portal (always visible through the archway!)
	_solid_cliff_box(Vector3(84.0, 165.0, 42.0), Vector3(cx - 61.0, 79.0, portal_z))
	_solid_cliff_box(Vector3(84.0, 165.0, 42.0), Vector3(cx + 61.0, 79.0, portal_z))
	_solid_cliff_box(Vector3(195.0, 138.0, 230.0), Vector3(cx, 99.0, portal_z + 105.0))  # Solid mountain above cave roof (y >= 30 m)!

	# Heavy stone lintel & 26 m-tall Mechanized Iron-Strapped Timber Blast-Doors (clear width = 38 m = 2.8x wingspan!)
	_b(self, Vector3(46.0, 5.5, 8.0), Vector3(cx, 28.5, portal_z - 1.5), _cel_cliff_mat)
	blast_door_left.position = Vector3(cx - 19.0, 0.0, portal_z - 1.2)
	blast_door_right.position = Vector3(cx + 19.0, 0.0, portal_z - 1.2)
	add_child(blast_door_left)
	add_child(blast_door_right)
	for side_idx in 2:
		var piv := blast_door_left if side_idx == 0 else blast_door_right
		var dir_x: float = 1.0 if side_idx == 0 else -1.0
		_b(piv, Vector3(19.2, 26.5, 1.35), Vector3(dir_x * 9.6, 13.5, 0.0), _wood_plank)
		for strap_y in [3.5, 10.0, 16.5, 23.0]:
			_b(piv, Vector3(19.4, 0.72, 1.55), Vector3(dir_x * 9.6, float(strap_y), 0.0), _iron_armour)
		_bar(piv, Vector3(dir_x * 0.8, 3.8, 0.78), Vector3(dir_x * 18.2, 22.8, 0.78), 0.36, _wood_dark)
		_s(piv, 0.72, Vector3(dir_x * 17.6, 7.2, -0.95), _amber_lantern)

	# Subterranean Flooded Cavern Shell (z = portal_z .. portal_z+212, total width 60 m, central canal 34 m wide, ceiling y = 30 m!)
	var cave_root := Node3D.new()
	cave_root.name = "BlackwaterSubterraneanAirbase"
	add_child(cave_root)

	_solid_cliff_box(Vector3(16.0, 36.0, 218.0), Vector3(cx - 37.0, 16.0, portal_z + 108.0))
	_solid_cliff_box(Vector3(16.0, 36.0, 218.0), Vector3(cx + 37.0, 16.0, portal_z + 108.0))
	_solid_cliff_box(Vector3(88.0, 38.0, 18.0), Vector3(cx, 17.0, portal_z + 214.0))
	_b(cave_root, Vector3(68.0, 4.5, 216.0), Vector3(cx, 30.2, portal_z + 108.0), _cel_cave_mat)
	for arch_i in 7:
		var rz_c: float = portal_z + 18.0 + float(arch_i) * 28.0
		for side_r in [-1.0, 1.0]:
			var sr: float = float(side_r)
			_b(cave_root, Vector3(5.5, 28.0, 4.8), Vector3(cx + sr * 28.5, 14.0, rz_c), _cel_cave_mat)
			_b(cave_root, Vector3(16.0, 4.4, 4.6), Vector3(cx + sr * 21.0, 25.5, rz_c), _cel_cave_mat, Vector3(0, 0, -sr * 0.42))

	var tire_mat := _std(Color("#1b1e22"), 0.92)
	for side_d in [-1.0, 1.0]:
		var sd: float = float(side_d)
		var dock_x: float = cx + sd * 23.0
		_b(cave_root, Vector3(12.0, 0.42, 198.0), Vector3(dock_x, 0.96, portal_z + 102.0), _wood_dark)
		var d_sh := BoxShape3D.new()
		d_sh.size = Vector3(12.0, 1.4, 198.0)
		Shore.solid(cave_root, d_sh, Vector3(dock_x, 0.28, portal_z + 102.0))
		for pl_k in 44:
			var plz: float = portal_z + 6.0 + float(pl_k) * 4.4
			_b(cave_root, Vector3(11.9, 0.09, 3.6), Vector3(dock_x, 1.18, plz), _wood_plank if pl_k % 2 == 0 else _wood_dark)
		for bz_i in 9:
			var b_z: float = portal_z + 15.0 + float(bz_i) * 21.0
			var edge_x: float = cx + sd * 17.2
			_c(cave_root, 0.22, 0.25, 1.15, Vector3(edge_x + sd * 0.5, 1.62, b_z), _wood_dark, 8)
			_torus(cave_root, 0.28, 0.54, Vector3(edge_x - sd * 0.12, 0.65, b_z), tire_mat, Vector3(0, 0, PI * 0.5))
		_c(cave_root, 0.36, 0.36, 188.0, Vector3(cx + sd * 27.2, 4.8, portal_z + 100.0), _rust_gantry, 10, Vector3(PI * 0.5, 0, 0))
	_b(cave_root, Vector3(58.0, 0.46, 26.0), Vector3(cx, 0.98, portal_z + 188.0), _wood_plank)
	var rear_d_sh := BoxShape3D.new()
	rear_d_sh.size = Vector3(58.0, 1.4, 26.0)
	Shore.solid(cave_root, rear_d_sh, Vector3(cx, 0.28, portal_z + 188.0))

	for gc_i in 3:
		var gz: float = portal_z + 44.0 + float(gc_i) * 42.0
		_b(cave_root, Vector3(56.0, 1.45, 1.85), Vector3(cx, 21.8, gz), _rust_gantry)
		_b(cave_root, Vector3(56.0, 0.35, 2.35), Vector3(cx, 22.6, gz), _brass_hull)
		for side_g in [-1.0, 1.0]:
			var sg: float = float(side_g)
			_b(cave_root, Vector3(1.4, 21.0, 1.6), Vector3(cx + sg * 26.5, 11.2, gz), _rust_gantry)
		var trolley := Node3D.new()
		trolley.position = Vector3(cx + float(gc_i - 1) * 8.0, 20.8, gz)
		cave_root.add_child(trolley)
		_b(trolley, Vector3(3.6, 1.2, 2.4), Vector3.ZERO, _iron_armour)
		_bar(trolley, Vector3(0, -0.6, 0), Vector3(0, -7.2, 0), 0.11, _iron_armour)
		_torus(trolley, 0.35, 0.62, Vector3(0, -7.6, 0), _brass_hull, Vector3(PI * 0.5, 0, 0))
		bridge_trolleys.append(trolley)

	for lz_i in 7:
		var lz: float = portal_z + 16.0 + float(lz_i) * 26.0
		for lx_off in [-19.5, -8.5, 8.5, 19.5]:
			var lxo: float = float(lx_off)
			var ly: float = 17.5 if absf(lxo) < 12.0 else 11.5
			_bar(cave_root, Vector3(cx + lxo, ly + 3.5, lz), Vector3(cx + lxo, ly, lz), 0.06, _iron_armour)
			_c(cave_root, 0.24, 0.72, 0.34, Vector3(cx + lxo, ly + 0.18, lz), _brass_hull, 10)
			_s(cave_root, 0.58, Vector3(cx + lxo, ly - 0.35, lz), _amber_lantern)
		var clight := OmniLight3D.new()
		clight.position = Vector3(cx, 14.5, lz)
		clight.light_color = Color("#ff9d3b")
		clight.light_energy = 3.8
		clight.omni_range = 52.0
		cave_root.add_child(clight)

	var float_positions := [
		{"pos": Vector3(cx - 12.2, 0.88, portal_z + 56.0), "yaw": 0.22},
		{"pos": Vector3(cx + 12.2, 0.88, portal_z + 86.0), "yaw": -0.24},
	]
	for fp in float_positions:
		var holder := Node3D.new()
		holder.position = fp["pos"]
		holder.rotation.y = float(fp["yaw"])
		cave_root.add_child(holder)
		_build_moored_float_fighter(holder)
		moored_floatplanes.append({"node": holder, "base_y": 0.88, "phase": float(fp["yaw"]) * 3.0})

	var red_drum := _std(Color("#9e3426"), 0.65, 0.25)
	for cr_pos in [
		Vector3(cx + 21.0, 1.9, portal_z + 38.0),
		Vector3(cx - 21.2, 1.9, portal_z + 68.0),
		Vector3(cx + 20.5, 1.9, portal_z + 96.0),
		Vector3(cx - 21.5, 1.9, portal_z + 114.0),
		Vector3(cx + 20.2, 1.9, portal_z + 124.0),
	]:
		_b(cave_root, Vector3(2.2, 1.45, 2.2), cr_pos, _wood_plank)
		_b(cave_root, Vector3(1.5, 1.1, 1.6), cr_pos + Vector3(0.2, 1.25, -0.2), _wood_dark)
		_c(cave_root, 0.50, 0.50, 1.32, cr_pos + Vector3(-1.7, -0.06, 1.35), red_drum, 10)
		_c(cave_root, 0.48, 0.48, 1.32, cr_pos + Vector3(-1.5, -0.06, 2.55), _brass_hull, 10)

	# Warm billowing boiler steam stacks rising beside the subterranean cave slipway docks!
	cave_steam_gpu.clear()
	var cave_steam_spots := [
		Vector3(cx - 25.0, 5.2, portal_z + 52.0),
		Vector3(cx + 25.0, 5.2, portal_z + 94.0),
	]
	for si in cave_steam_spots.size():
		var sp_pos: Vector3 = cave_steam_spots[si]
		var cs := _spawn_cove_mist("CaveBoilerSteam_%d" % si, sp_pos, 26, 4.8, 4.6, Color(1.0, 0.92, 0.78), 0.54)
		cave_steam_gpu.append(cs)

	var wand_glow := _std(Color("#ffb838"), 0.12, 0.0, 4.2)
	var marshaller := _build_mechanic_body(cave_root, Vector3(cx + 18.2, 1.18, portal_z + 114.0), -2.45, Color("#495c6b"), Color("#e8a846"), "Idle_Torch_Loop", wand_glow, null)
	marshaller_arm_l = marshaller["arm_l"]
	marshaller_arm_r = marshaller["arm_r"]
	if marshaller_arm_l != null:
		_c(marshaller_arm_l, 0.07, 0.07, 0.72, Vector3(0, -0.62, -0.16), wand_glow, 8, Vector3(0.4, 0, 0))
	if marshaller_arm_r != null:
		_c(marshaller_arm_r, 0.07, 0.07, 0.72, Vector3(0, -0.62, -0.16), wand_glow, 8, Vector3(0.4, 0, 0))

	var m_a := _build_mechanic_body(cave_root, Vector3(cx - 19.2, 1.18, portal_z + 75.0), 1.4, Color("#6e5840"), Color("#48a296"), "Carry_Idle")
	var m_b := _build_mechanic_body(cave_root, Vector3(cx - 20.6, 1.18, portal_z + 77.2), 1.3, Color("#536350"), Color("#d47e42"), "Fixing_Kneeling")
	rope_crew_a = m_a["torso"]
	rope_crew_b = m_b["torso"]
	_bar(cave_root, Vector3(cx - 12.8, 1.25, portal_z + 62.0), Vector3(cx - 20.6, 2.05, portal_z + 77.2), 0.07, _std(Color("#b6925e"), 0.9))

	_build_mechanic_body(cave_root, Blackwater.BRUNO_DOCK_POS, -1.57, Color("#8c3b2b"), Color("#e8b852"), "Idle_Torch_Loop", null, _amber_lantern)

func _build_moored_float_fighter(root: Node3D) -> void:
	# Twin-float seaplane fighter (`moth.glb` + twin central pontoons so it sits authentically in water!)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file("res://game/assets/aircraft/moth.glb", st) == OK:
		var craft := doc.generate_scene(st) as Node3D
		if craft != null:
			root.add_child(craft)
	# Prominent twin Edo-style brass-and-slate water pontoons beneath the airframe
	for side_f in [-1.0, 1.0]:
		var sf: float = float(side_f)
		_s(root, 0.42, Vector3(sf * 1.15, -0.18, 0.0), _iron_armour, Vector3(0.85, 0.72, 4.8))
		_bar(root, Vector3(sf * 0.65, 0.55, -0.8), Vector3(sf * 1.15, -0.05, -0.8), 0.06, _brass_hull)
		_bar(root, Vector3(sf * 0.65, 0.55, 0.8), Vector3(sf * 1.15, -0.05, 0.8), 0.06, _brass_hull)

func _spawn_cove_mist(node_name: String, origin: Vector3, count: int, life: float, quad_sz: float, tint: Color, peak_alpha: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.position = origin
	p.amount = count
	p.lifetime = life
	p.preprocess = life * 0.65
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-42.0, -14.0, -42.0), Vector3(84.0, 56.0, 84.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(quad_sz * 0.55, 2.2, quad_sz * 0.35)
	proc.direction = Vector3(0.35, 0.85, 0.15).normalized()
	proc.spread = 28.0
	proc.initial_velocity_min = 1.2
	proc.initial_velocity_max = 2.6
	proc.gravity = Vector3(0.25, 0.22, 0.0)
	proc.scale_min = 0.85
	proc.scale_max = 1.45
	var grad := Gradient.new()
	grad.set_color(0, Color(tint.r, tint.g, tint.b, 0.0))
	grad.add_point(0.22, Color(tint.r, tint.g, tint.b, peak_alpha))
	grad.add_point(0.72, Color(tint.r, tint.g, tint.b, peak_alpha * 0.62))
	grad.set_color(1, Color(tint.r, tint.g, tint.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	proc.color_ramp = gt
	p.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(quad_sz, quad_sz)
	q.material = _cove_steam_mat
	p.draw_pass_1 = q
	add_child(p)
	return p

static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null

func _tint_aviator_garments(node: Node, coat_mat: Material, scarf_mat: Material) -> void:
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
		_tint_aviator_garments(c, coat_mat, scarf_mat)

func _build_mechanic_body(parent: Node3D, pos: Vector3, yaw: float, coat_col: Color, scarf_col: Color, clip_name := "Idle_Loop", wand_mat: Material = null, lantern_mat: Material = null) -> Dictionary:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)

	var av_tmpl := BayVisitors._get_aviator_template()
	if av_tmpl != null:
		var inst := av_tmpl.instantiate() as Node3D
		if inst != null:
			inst.name = "CaveMechanicAviatorGLB"
			n.add_child(inst)
			_tint_aviator_garments(inst, _std(coat_col, 0.65, 0.05), _std(scarf_col, 0.78))
			var ap := BayVisitors._find_anim_player(inst)
			if ap != null:
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				for c in ["Idle_Loop", "Idle_Torch_Loop", "Fixing_Kneeling", "Carry_Idle", "Walk_Loop"]:
					if ap.has_animation(c):
						var a := ap.get_animation(c)
						if a != null:
							a.loop_mode = Animation.LOOP_LINEAR
				var pick := clip_name if ap.has_animation(clip_name) else "Idle_Loop"
				if ap.has_animation(pick):
					ap.play(pick)
					ap.advance(float(rigged_cave_crew.size()) * 0.55)
			var skel := _find_skeleton(inst)
			if skel != null and (wand_mat != null or lantern_mat != null):
				if wand_mat != null:
					for bname in ["DEF-hand.L", "DEF-hand.R"]:
						var ba := BoneAttachment3D.new()
						ba.bone_name = bname
						skel.add_child(ba)
						_c(ba, 0.06, 0.06, 0.68, Vector3(0.0, 0.32, 0.0), wand_mat, 8)
				elif lantern_mat != null:
					var ba_l := BoneAttachment3D.new()
					ba_l.bone_name = "DEF-hand.L"
					skel.add_child(ba_l)
					_c(ba_l, 0.10, 0.11, 0.26, Vector3(0.0, -0.14, 0.0), lantern_mat, 8)
					_c(ba_l, 0.13, 0.08, 0.08, Vector3(0.0, 0.02, 0.0), _brass_hull, 8)
			rigged_cave_crew.append({"root": n, "anim": ap, "phase": float(rigged_cave_crew.size()) * 1.1})
			return {"root": n, "torso": null, "arm_l": null, "arm_r": null}

	# Procedural fallback if aviator.glb is absent
	var skin := _std(Color("#e0b28c"), 0.78)
	var coat := _std(coat_col, 0.84)
	_b(n, Vector3(0.44, 0.72, 0.28), Vector3(0, 0.36, 0), _std(Color("#262e36"), 0.88))
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.72, 0)
	n.add_child(torso)
	_b(torso, Vector3(0.54, 0.74, 0.32), Vector3(0, 0.37, 0), coat)
	_b(torso, Vector3(0.35, 0.36, 0.35), Vector3(0, 0.92, 0), skin)
	_b(torso, Vector3(0.40, 0.16, 0.40), Vector3(0, 1.12, 0), _std(scarf_col, 0.85))
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.34, 0.64, 0)
	torso.add_child(arm_l)
	_b(arm_l, Vector3(0.16, 0.56, 0.18), Vector3(0, -0.24, -0.06), coat)
	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.34, 0.64, 0)
	torso.add_child(arm_r)
	_b(arm_r, Vector3(0.16, 0.56, 0.18), Vector3(0, -0.24, -0.06), coat)
	return {"root": n, "torso": torso, "arm_l": arm_l, "arm_r": arm_r}

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _cove_steam_mat != null:
		_cove_steam_mat.set_shader_parameter("daylight", maxf(day, 0.55))
		_cove_steam_mat.set_shader_parameter("golden", gold)
		_cove_steam_mat.set_shader_parameter("twilight", twi)

func sync(clock: float, dt: float, plane_pos: Vector3) -> void:
	# 1) Dreadnought station-keeping, 8 fast-spinning propellers, blinking signal lamps & pulsing wake rings
	var dp := Blackwater.dreadnought_pos(clock)
	var dyaw := Blackwater.dreadnought_yaw(clock)
	dreadnought_root.position = dp
	dreadnought_root.rotation.y = -dyaw
	dreadnought_root.rotation.z = sin(clock * 0.38) * 0.025
	for pr in dreadnought_props:
		pr.rotation.z += dt * 34.0
	for li in dreadnought_lamps.size():
		var blink := 0.65 + 0.55 * maxf(0.0, sin(clock * 4.5 + float(li) * 1.8))
		dreadnought_lamps[li].scale = Vector3.ONE * blink
	for wi in wake_rings.size():
		var wp := fposmod(clock * 0.65 + float(wi) * 0.33, 1.0)
		wake_rings[wi].position.y = -24.0 - wp * 34.0
		var wsc := 0.72 + wp * 0.58
		wake_rings[wi].scale = Vector3(wsc, 1.0, wsc)

	# 2) Swaying canyon speed-sense pennants & drifting canyon mist
	for fi in canyon_flags.size():
		canyon_flags[fi].rotation.z = 0.28 + sin(clock * 3.8 + float(fi) * 0.9) * 0.24
	for mp in canyon_mist_puffs:
		var m_node: Node3D = mp["node"]
		var m_base: Vector3 = mp["base"]
		var m_ph: float = float(mp["phase"])
		m_node.position.x = m_base.x + sin(clock * 0.35 + m_ph) * 7.5

	# 3) Bobbing emerald flare alignment buoys
	for bi in flare_buoys.size():
		var fb := flare_buoys[bi]
		var sw := OceanSwell.sample(Vector2(fb.position.x, fb.position.z), clock)
		fb.position.y = float(sw["height"]) * 0.65
		fb.rotation.z = float((sw["slope"] as Vector2).x) * 0.35

	# 4) Mechanized 26 m Timber Blast-Doors swinging smoothly open on approach!
	var open_r := Blackwater.blast_door_open_ratio(plane_pos)
	blast_door_left.rotation.y = open_r * 1.38
	blast_door_right.rotation.y = -open_r * 1.38

	# 5) Traversing overhead steel bridge-crane trolleys, buoyant moored floatplanes & lively cave crew!
	for ti in bridge_trolleys.size():
		bridge_trolleys[ti].position.x = Blackwater.CORRIDOR_X + sin(clock * 0.32 + float(ti) * 2.1) * 14.0
	for mf in moored_floatplanes:
		var mn: Node3D = mf["node"]
		var ph: float = float(mf["phase"])
		mn.position.y = float(mf["base_y"]) + sin(clock * 1.8 + ph) * 0.11
		mn.rotation.z = sin(clock * 1.4 + ph) * 0.045
	if marshaller_arm_l != null and marshaller_arm_r != null:
		marshaller_arm_l.rotation.x = -2.25 + sin(clock * 4.6) * 0.52
		marshaller_arm_l.rotation.z = -0.35 + cos(clock * 4.6) * 0.28
		marshaller_arm_r.rotation.x = -2.25 - sin(clock * 4.6) * 0.52
		marshaller_arm_r.rotation.z = 0.35 - cos(clock * 4.6) * 0.28
	if rope_crew_a != null and rope_crew_b != null:
		var pull := sin(clock * 2.8) * 0.22
		rope_crew_a.rotation.x = 0.24 + pull
		rope_crew_b.rotation.x = 0.26 - pull
	for rc in rigged_cave_crew:
		var ap: AnimationPlayer = rc.get("anim", null) as AnimationPlayer
		if ap != null and is_instance_valid(ap):
			ap.advance(dt * 0.95)
