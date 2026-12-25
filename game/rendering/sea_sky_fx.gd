extends RefCounted
## Sprint G2 · Sea, Sky, Painterly Clouds & Volumetric Atmosphere Builder.
## Builds the camera-snapped Gerstner ocean patch + outer horizon skirt, curved hull Kelvin
## V-wake ribbon, GPU hydro-spray particles, 28-tower distant cumulonimbus horizon impostors,
## Forward+ local sea-mist FogVolumes, and synced crepuscular god-ray shafts.

const CLOUD_IMPOSTOR_SHADER := preload("res://game/shaders/cloud_impostor.gdshader")
const WAKE_SHADER := preload("res://game/shaders/hull_wake.gdshader")
const SPRAY_SHADER := preload("res://game/shaders/spray_foam.gdshader")
const GOD_RAY_SHADER := preload("res://game/shaders/god_rays.gdshader")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const GRID_HALF := 180.0
const GRID_STEP := 2.5
const OUTER_HALF := 18000.0

var sea_root: Node3D
var sea_near: MeshInstance3D
var sea_skirt: MeshInstance3D

var wake_mesh: MeshInstance3D
var wake_mat: ShaderMaterial

var step_spray: GPUParticles3D
var touchdown_spray: GPUParticles3D
var spray_mat: ShaderMaterial

var wingtip_vapor_l: GPUParticles3D
var wingtip_vapor_r: GPUParticles3D
var diesel_exhaust_l: GPUParticles3D
var diesel_exhaust_r: GPUParticles3D
var flight_fx_mat: ShaderMaterial

var cloud_impostors: MultiMeshInstance3D
var cloud_impostor_mat: ShaderMaterial

var fog_volumes: Array[FogVolume] = []
var god_ray_group: Node3D
var god_ray_pivots: Array[Node3D] = []
var god_ray_mat: ShaderMaterial

var coastal_gulls: MultiMeshInstance3D
var _gull_specs: Array[Dictionary] = []

static func build_subdivided_grid(half_extent: float, step: float) -> ArrayMesh:
	var n := int(round((half_extent * 2.0) / step))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var cols := n + 1
	verts.resize(cols * cols)
	norms.resize(cols * cols)
	uvs.resize(cols * cols)
	for iz in cols:
		var z := -half_extent + float(iz) * step
		var v := float(iz) / float(n)
		for ix in cols:
			var x := -half_extent + float(ix) * step
			var u := float(ix) / float(n)
			var k := iz * cols + ix
			verts[k] = Vector3(x, 0.0, z)
			norms[k] = Vector3.UP
			uvs[k] = Vector2(u, v)
	idx.resize(n * n * 6)
	var p := 0
	for iz in n:
		for ix in n:
			var a := iz * cols + ix
			var b := a + 1
			var c := (iz + 1) * cols + ix
			var d := c + 1
			# Upward +Y face winding: (a -> b -> c) and (b -> d -> c)
			idx[p] = a
			idx[p + 1] = b
			idx[p + 2] = c
			idx[p + 3] = b
			idx[p + 4] = d
			idx[p + 5] = c
			p += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

static func build_hollow_skirt(inner_half: float, outer_half: float) -> ArrayMesh:
	# 4 non-overlapping rectangular strips framing [-inner_half, +inner_half]^2 out to +-outer_half.
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var rects := [
		Vector4(-outer_half, -outer_half,  outer_half, -inner_half), # North strip
		Vector4(-outer_half,  inner_half,  outer_half,  outer_half), # South strip
		Vector4(-outer_half, -inner_half, -inner_half,  inner_half), # West strip
		Vector4( inner_half, -inner_half,  outer_half,  inner_half), # East strip
	]
	for ri in rects.size():
		var r: Vector4 = rects[ri]
		var base := verts.size()
		verts.append(Vector3(r.x, 0.0, r.y))
		verts.append(Vector3(r.z, 0.0, r.y))
		verts.append(Vector3(r.x, 0.0, r.w))
		verts.append(Vector3(r.z, 0.0, r.w))
		for _j in 4:
			norms.append(Vector3.UP)
			uvs.append(Vector2.ZERO)
		idx.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

func build_gerstner_sea(parent: Node3D, sea_mat: ShaderMaterial) -> Node3D:
	sea_root = Node3D.new()
	sea_root.name = "Sea"
	parent.add_child(sea_root)

	sea_near = MeshInstance3D.new()
	sea_near.name = "SeaNearGerstner"
	sea_near.mesh = build_subdivided_grid(GRID_HALF, GRID_STEP)
	sea_near.material_override = sea_mat
	sea_near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea_near.extra_cull_margin = 2000.0
	sea_root.add_child(sea_near)

	sea_skirt = MeshInstance3D.new()
	sea_skirt.name = "SeaHorizonSkirt"
	sea_skirt.mesh = build_hollow_skirt(GRID_HALF, OUTER_HALF)
	sea_skirt.material_override = sea_mat
	sea_skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea_skirt.extra_cull_margin = 2000.0
	sea_root.add_child(sea_skirt)
	return sea_root

func snap_sea(focus_xz: Vector2) -> void:
	if sea_root == null:
		return
	sea_root.position = Vector3(
		snappedf(focus_xz.x, GRID_STEP),
		0.0,
		snappedf(focus_xz.y, GRID_STEP)
	)

func build_cumulonimbus_impostors(parent: Node3D) -> MultiMeshInstance3D:
	cloud_impostor_mat = ShaderMaterial.new()
	cloud_impostor_mat.shader = CLOUD_IMPOSTOR_SHADER

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 30

	var rng := RandomNumberGenerator.new()
	rng.seed = 2402
	for i in mm.instance_count:
		var angle := (float(i) / float(mm.instance_count)) * TAU + rng.randf_range(-0.08, 0.08)
		var ring_r := rng.randf_range(2400.0, 6200.0)
		var w := rng.randf_range(760.0, 1540.0)
		var h := rng.randf_range(360.0, 740.0)
		# Bias tallest anvil clouds toward distant western dusk horizon & northern Citadel cloud deck
		if sin(angle) < -0.25 or cos(angle) < -0.25:
			h *= 1.18
			w *= 1.12
		var cy := rng.randf_range(215.0, 420.0) + h * 0.25
		var pos := Vector3(cos(angle) * ring_r, cy, sin(angle) * ring_r)
		var xform := Transform3D(Basis.from_scale(Vector3(w, h, 1.0)), pos)
		mm.set_instance_transform(i, xform)
		mm.set_instance_custom_data(i, Color(rng.randf_range(0.5, 48.0), rng.randf_range(0.25, 1.0), 0.0, 1.0))

	cloud_impostors = MultiMeshInstance3D.new()
	cloud_impostors.name = "CumulonimbusImpostors"
	cloud_impostors.multimesh = mm
	cloud_impostors.material_override = cloud_impostor_mat
	cloud_impostors.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_impostors.extra_cull_margin = 9000.0
	parent.add_child(cloud_impostors)
	return cloud_impostors

func _build_wake_mesh(width: float, length: float, cols: int, rows: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in rows + 1:
		var v := float(r) / float(rows)
		var z := 0.8 + v * length
		for c in cols + 1:
			var u := float(c) / float(cols)
			var x := (u - 0.5) * width
			verts.append(Vector3(x, 0.0, z))
			norms.append(Vector3.UP)
			uvs.append(Vector2(u, v))
	var stride := cols + 1
	for r in rows:
		for c in cols:
			var a := r * stride + c
			var b := a + 1
			var c_i := (r + 1) * stride + c
			var d := c_i + 1
			idx.append_array([a, b, c_i, b, d, c_i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

func _make_gpu_spray(parent: Node3D, count: int, seconds: float, burst: bool, speed_min: float, speed_max: float, puff_sz: float, spread_deg: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = seconds
	p.one_shot = burst
	p.explosiveness = 0.92 if burst else 0.0
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-24.0, -6.0, -24.0), Vector3(48.0, 22.0, 48.0))

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(1.15, 0.12, 0.65)
	proc.direction = Vector3(0.0, 0.42, 1.0).normalized()
	proc.spread = spread_deg
	proc.initial_velocity_min = speed_min
	proc.initial_velocity_max = speed_max
	proc.gravity = Vector3(0.0, -6.8, 0.0)
	proc.damping_min = 1.2
	proc.damping_max = 2.4
	proc.scale_min = 0.65
	proc.scale_max = 1.35

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.90))
	grad.add_point(0.55, Color(1.0, 1.0, 1.0, 0.58))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	p.process_material = proc

	var q := QuadMesh.new()
	q.size = Vector2(puff_sz, puff_sz)
	q.material = spray_mat
	p.draw_pass_1 = q
	parent.add_child(p)
	return p

func build_wake_and_gpu_spray(parent: Node3D) -> Dictionary:
	wake_mat = ShaderMaterial.new()
	wake_mat.shader = WAKE_SHADER
	wake_mat.render_priority = -5

	wake_mesh = MeshInstance3D.new()
	wake_mesh.name = "Wake"
	wake_mesh.mesh = _build_wake_mesh(24.0, 44.0, 14, 28)
	wake_mesh.material_override = wake_mat
	wake_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake_mesh.extra_cull_margin = 36.0
	wake_mesh.visible = false
	parent.add_child(wake_mesh)

	spray_mat = ShaderMaterial.new()
	spray_mat.shader = SPRAY_SHADER
	spray_mat.render_priority = -2

	step_spray = _make_gpu_spray(parent, 160, 0.56, false, 5.2, 13.0, 0.44, 42.0)
	step_spray.name = "StepSprayGPU"
	touchdown_spray = _make_gpu_spray(parent, 110, 0.80, true, 5.8, 14.5, 0.68, 72.0)
	touchdown_spray.name = "TouchdownSprayGPU"

	return {
		"wake": wake_mesh,
		"spray": step_spray,
		"touchdown": touchdown_spray,
	}

func update_wake_and_spray(sim_pos: Vector3, sim_yaw: float, sim_speed: float, sim_roll: float, sim_wet: bool, sim_on_step: bool) -> void:
	var speed_ratio := clampf(sim_speed / 40.0, 0.0, 1.5)
	if wake_mesh != null:
		wake_mesh.visible = sim_wet and sim_speed > 1.8
		wake_mesh.position = Vector3(sim_pos.x, 0.0, sim_pos.z)
		wake_mesh.rotation.y = -sim_yaw
	if wake_mat != null:
		wake_mat.set_shader_parameter("speed_ratio", speed_ratio)
		wake_mat.set_shader_parameter("on_step", 1.0 if sim_on_step else 0.0)
		wake_mat.set_shader_parameter("bank_roll", clampf(sim_roll / 0.58, -1.0, 1.0))

	if step_spray != null:
		var emitting := sim_wet and sim_speed > 6.5
		step_spray.emitting = emitting
		var forward := Vector3(sin(sim_yaw), 0.0, -cos(sim_yaw))
		step_spray.global_position = sim_pos - forward * 1.4 + Vector3.UP * 0.28
		step_spray.rotation.y = -sim_yaw
		step_spray.amount_ratio = clampf((sim_speed - 5.5) / 28.0, 0.15, 1.0) if emitting else 0.0

	if touchdown_spray != null and sim_wet:
		touchdown_spray.global_position = Vector3(sim_pos.x, 0.25, sim_pos.z)

func trigger_touchdown_burst(pos: Vector3) -> void:
	if touchdown_spray == null:
		return
	touchdown_spray.global_position = Vector3(pos.x, 0.28, pos.z)
	touchdown_spray.restart()
	touchdown_spray.emitting = true

func _make_flight_trail(parent: Node3D, node_name: String, count: int, life: float, quad_sz: float, col_grad: Gradient, speed_min: float, speed_max: float, spread_deg: float, grav: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.amount = count
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-90.0, -70.0, -90.0), Vector3(180.0, 140.0, 180.0))

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	proc.direction = Vector3(0.0, 0.0, 1.0)
	proc.spread = spread_deg
	proc.initial_velocity_min = speed_min
	proc.initial_velocity_max = speed_max
	proc.gravity = grav
	proc.damping_min = 0.85
	proc.damping_max = 1.65
	proc.scale_min = 0.72
	proc.scale_max = 1.24
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.42))
	sc_curve.add_point(Vector2(0.45, 1.18))
	sc_curve.add_point(Vector2(1.0, 1.85))
	var sc_tex := CurveTexture.new()
	sc_tex.curve = sc_curve
	proc.scale_curve = sc_tex
	var gtex := GradientTexture1D.new()
	gtex.gradient = col_grad
	proc.color_ramp = gtex
	p.process_material = proc

	var q := QuadMesh.new()
	q.size = Vector2(quad_sz, quad_sz)
	q.material = flight_fx_mat
	p.draw_pass_1 = q
	parent.add_child(p)
	return p

func build_aircraft_flight_fx(parent: Node3D) -> Dictionary:
	flight_fx_mat = ShaderMaterial.new()
	flight_fx_mat.shader = STEAM_PUFF_SHADER
	flight_fx_mat.render_priority = 2

	var vapor_grad := Gradient.new()
	vapor_grad.set_color(0, Color(1.0, 1.0, 1.0, 0.58))
	vapor_grad.add_point(0.45, Color(0.95, 0.98, 1.0, 0.30))
	vapor_grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))

	var exhaust_grad := Gradient.new()
	exhaust_grad.set_color(0, Color(0.20, 0.18, 0.22, 0.64))
	exhaust_grad.add_point(0.48, Color(0.30, 0.28, 0.32, 0.34))
	exhaust_grad.set_color(1, Color(0.46, 0.44, 0.48, 0.0))

	wingtip_vapor_l = _make_flight_trail(parent, "WingtipVaporL", 160, 0.56, 0.78, vapor_grad, 0.8, 1.8, 4.5, Vector3(0.0, -0.18, 0.0))
	wingtip_vapor_r = _make_flight_trail(parent, "WingtipVaporR", 160, 0.56, 0.78, vapor_grad, 0.8, 1.8, 4.5, Vector3(0.0, -0.18, 0.0))
	wingtip_vapor_l.fixed_fps = 120
	wingtip_vapor_r.fixed_fps = 120
	diesel_exhaust_l = _make_flight_trail(parent, "DieselExhaustL", 72, 0.74, 1.08, exhaust_grad, 3.2, 6.2, 13.0, Vector3(0.0, 0.42, 0.0))
	diesel_exhaust_r = _make_flight_trail(parent, "DieselExhaustR", 72, 0.74, 1.08, exhaust_grad, 3.2, 6.2, 13.0, Vector3(0.0, 0.42, 0.0))
	diesel_exhaust_l.fixed_fps = 90
	diesel_exhaust_r.fixed_fps = 90

	return {
		"vapor_l": wingtip_vapor_l,
		"vapor_r": wingtip_vapor_r,
		"exhaust_l": diesel_exhaust_l,
		"exhaust_r": diesel_exhaust_r,
	}

func update_aircraft_flight_fx(
	plane_xform: Transform3D,
	sim_speed: float,
	sim_roll: float,
	sim_throttle: float,
	sim_wet: bool,
	sim_dive: float,
	craft_id: String,
	active_flight: bool
) -> void:
	var half_span := 6.78
	var wing_y := 1.33
	var wing_z := -0.45
	var eng_x := 3.05
	var eng_y := 1.28
	var eng_z := 0.38
	if craft_id == "moth":
		half_span = 5.38
		wing_y = 1.08
		wing_z = -0.34
		eng_x = 0.0
		eng_y = 1.56
		eng_z = 0.55
	elif craft_id == "gannet":
		half_span = 5.85
		wing_y = 1.12
		wing_z = -0.40
		eng_x = 2.25
		eng_y = 1.15
		eng_z = 0.25

	var vapor_strength := 0.0
	if active_flight and not sim_wet:
		vapor_strength = clampf(maxf((absf(sim_roll) - 0.18) / 0.34, maxf(sim_dive * 1.18, (sim_speed - 38.0) / 22.0)), 0.0, 1.0)
	var vapor_on := vapor_strength > 0.08
	if wingtip_vapor_l != null:
		wingtip_vapor_l.global_transform = Transform3D(plane_xform.basis, plane_xform * Vector3(-half_span, wing_y, wing_z))
		wingtip_vapor_l.emitting = vapor_on
		wingtip_vapor_l.amount_ratio = clampf(vapor_strength, 0.22, 1.0) if vapor_on else 0.0
	if wingtip_vapor_r != null:
		wingtip_vapor_r.global_transform = Transform3D(plane_xform.basis, plane_xform * Vector3(half_span, wing_y, wing_z))
		wingtip_vapor_r.emitting = vapor_on
		wingtip_vapor_r.amount_ratio = clampf(vapor_strength, 0.22, 1.0) if vapor_on else 0.0

	var exhaust_on := active_flight and sim_throttle > 0.22
	var exhaust_ratio := clampf((sim_throttle - 0.18) * 1.22, 0.18, 1.0) if exhaust_on else 0.0
	if diesel_exhaust_l != null:
		diesel_exhaust_l.global_transform = Transform3D(plane_xform.basis, plane_xform * Vector3(-eng_x, eng_y, eng_z))
		diesel_exhaust_l.emitting = exhaust_on
		diesel_exhaust_l.amount_ratio = exhaust_ratio
	if diesel_exhaust_r != null:
		diesel_exhaust_r.global_transform = Transform3D(plane_xform.basis, plane_xform * Vector3(eng_x, eng_y, eng_z))
		diesel_exhaust_r.emitting = exhaust_on and eng_x > 0.1
		diesel_exhaust_r.amount_ratio = exhaust_ratio if eng_x > 0.1 else 0.0

func build_volumetric_atmosphere(parent: Node3D, allow_volumetric_fog := true) -> void:
	# Local coastal sea-mist Volumetric FogVolumes catching golden sun shafts in Forward+
	if allow_volumetric_fog:
		var bank_specs := [
			["SeaMistFirstLight", Vector3(-320.0, 11.0, 565.0), Vector3(190.0, 22.0, 170.0), 0.016],
			["SeaMistJacksChannel", Vector3(-25.0, 9.0, -65.0), Vector3(240.0, 20.0, 220.0), 0.014],
			["SeaMistKilnThroat", Vector3(1065.0, 15.0, -255.0), Vector3(210.0, 30.0, 190.0), 0.015],
		]
		for spec in bank_specs:
			var fv := FogVolume.new()
			fv.name = str(spec[0])
			fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			fv.size = spec[2] as Vector3
			fv.position = spec[1] as Vector3
			var fm := FogMaterial.new()
			fm.density = float(spec[3])
			fm.albedo = Color("#dbeff5")
			fm.emission = Color("#121a24")
			fm.edge_fade = 0.78
			fv.material = fm
			parent.add_child(fv)
			fog_volumes.append(fv)

	# Soft conical crepuscular god-ray shafts anchored at major headland & caldera sky gaps (smooth radial edge fade)
	god_ray_mat = ShaderMaterial.new()
	god_ray_mat.shader = GOD_RAY_SHADER
	god_ray_mat.render_priority = 2
	god_ray_group = Node3D.new()
	god_ray_group.name = "CrepuscularGodRays"
	parent.add_child(god_ray_group)

	var ray_anchors := [
		[Vector3(-445.0, 128.0, 445.0), 28.0, 145.0],
		[Vector3(-235.0, 134.0, 390.0), 32.0, 155.0],
		[Vector3(-125.0, 132.0, -140.0), 34.0, 165.0],
		[Vector3(1010.0, 145.0, -340.0), 38.0, 180.0],
		[Vector3(-780.0, 142.0, 1690.0), 32.0, 160.0],
	]
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.24
	cone_mesh.bottom_radius = 1.0
	cone_mesh.height = 1.0
	cone_mesh.radial_segments = 16
	cone_mesh.rings = 1
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	for i in ray_anchors.size():
		var spec: Array = ray_anchors[i]
		var pivot := Node3D.new()
		pivot.name = "GodRayPivot_%d" % i
		pivot.position = spec[0] as Vector3
		god_ray_group.add_child(pivot)
		var r_w: float = float(spec[1])
		var h: float = float(spec[2])
		var shaft := MeshInstance3D.new()
		shaft.mesh = cone_mesh
		shaft.material_override = god_ray_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.position = Vector3(0.0, -h * 0.36, 0.0)
		shaft.scale = Vector3(r_w, h, r_w)
		shaft.extra_cull_margin = 500.0
		pivot.add_child(shaft)
		god_ray_pivots.append(pivot)

func sync_atmosphere(
	use_forward_plus_npr: bool,
	sky_env: Environment,
	sunlight: DirectionalLight3D,
	sun_dir: Vector3,
	day: float,
	gold: float,
	twi: float,
	mist: float,
	squall: float,
	biome: Dictionary,
	fog_dusk: Color
) -> void:
	if cloud_impostor_mat != null:
		cloud_impostor_mat.set_shader_parameter("daylight", day)
		cloud_impostor_mat.set_shader_parameter("golden", gold)
		cloud_impostor_mat.set_shader_parameter("twilight", twi)
		cloud_impostor_mat.set_shader_parameter("sea_mist", mist)
		cloud_impostor_mat.set_shader_parameter("sun_dir", sun_dir)
		cloud_impostor_mat.set_shader_parameter("lit_tint", biome["cloud_lit"])
		cloud_impostor_mat.set_shader_parameter("shadow_tint", biome["cloud_shadow"])
		cloud_impostor_mat.set_shader_parameter("haze_tint", fog_dusk)

	if wake_mat != null:
		wake_mat.set_shader_parameter("daylight", day)
		wake_mat.set_shader_parameter("golden", gold)
		wake_mat.set_shader_parameter("twilight", twi)
		wake_mat.set_shader_parameter("sea_state", lerpf(1.0, 1.65, squall))

	if spray_mat != null:
		spray_mat.set_shader_parameter("daylight", day)
		spray_mat.set_shader_parameter("golden", gold)

	if flight_fx_mat != null:
		flight_fx_mat.set_shader_parameter("daylight", day)
		flight_fx_mat.set_shader_parameter("golden", gold)
		flight_fx_mat.set_shader_parameter("twilight", twi)

	# Forward+ hardware volumetric fog & shadowed directional god rays (sky_affect=0 avoids coarse sky froxel diamonds)
	if sky_env != null:
		sky_env.volumetric_fog_enabled = use_forward_plus_npr
		if use_forward_plus_npr:
			var fog_base := fog_dusk.lerp(Color("#f2a662"), gold * 0.45)
			sky_env.volumetric_fog_density = lerpf(0.00016, 0.00105, clampf(mist * 0.85 + gold * 0.48, 0.0, 1.0))
			sky_env.volumetric_fog_albedo = Color("#1e2840").lerp(fog_base, day)
			sky_env.volumetric_fog_emission = Color("#0c1020").lerp(fog_base * 0.16, gold * day)
			sky_env.volumetric_fog_anisotropy = lerpf(0.32, 0.48, gold)
			sky_env.volumetric_fog_detail_spread = 2.6
			sky_env.volumetric_fog_length = 420.0
			sky_env.volumetric_fog_sky_affect = 0.0
			sky_env.volumetric_fog_temporal_reprojection_enabled = true

	if sunlight != null:
		sunlight.light_volumetric_fog_energy = lerpf(0.38, 0.72, clampf(gold * 0.85 + mist * 0.3, 0.0, 1.0)) * day

	for fv in fog_volumes:
		fv.visible = use_forward_plus_npr
		var fm := fv.material as FogMaterial
		if fm != null and use_forward_plus_npr:
			fm.albedo = Color("#3a4868").lerp(fog_dusk, day)

	var ray_vis := use_forward_plus_npr and day > 0.14
	if god_ray_group != null:
		god_ray_group.visible = ray_vis
	var beam_tint := Color("#fffae0").lerp(Color("#ffaa52"), clampf(gold * 0.90 + twi * 0.25, 0.0, 1.0))
	if god_ray_mat != null:
		god_ray_mat.set_shader_parameter("beam_color", beam_tint)
		var strength := clampf(day * (0.035 + gold * 0.13) * (1.0 - mist * 0.35) * (1.0 - squall * 0.42), 0.0, 0.16)
		god_ray_mat.set_shader_parameter("intensity", strength if use_forward_plus_npr else 0.0)
	if ray_vis:
		var up_axis := sun_dir.normalized()
		var side := up_axis.cross(Vector3.UP)
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized()
		var fwd := side.cross(up_axis).normalized()
		var beam_basis := Basis(side, up_axis, fwd)
		for pivot in god_ray_pivots:
			pivot.basis = beam_basis

func build_coastal_gulls(parent: Node3D) -> MultiMeshInstance3D:
	if coastal_gulls != null:
		return coastal_gulls
	var verts := PackedVector3Array([
		Vector3(0.0, 0.0, -0.35), Vector3(-0.36, 0.22, 0.05), Vector3(0.0, 0.03, 0.22),
		Vector3(0.0, 0.0, -0.35), Vector3(0.0, 0.03, 0.22), Vector3(0.36, 0.22, 0.05),
		Vector3(-0.36, 0.22, 0.05), Vector3(-0.78, 0.06, 0.30), Vector3(-0.08, 0.02, 0.20),
		Vector3(0.36, 0.22, 0.05), Vector3(0.08, 0.02, 0.20), Vector3(0.78, 0.06, 0.30),
	])
	var cols := PackedColorArray([
		Color("#faf8f2"), Color("#f5f2ea"), Color("#e8e4da"),
		Color("#faf8f2"), Color("#e8e4da"), Color("#f5f2ea"),
		Color("#f5f2ea"), Color("#2c353d"), Color("#ebe8e0"),
		Color("#f5f2ea"), Color("#ebe8e0"), Color("#2c353d"),
	])
	var norms := PackedVector3Array()
	for _i in verts.size():
		norms.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = am
	mm.instance_count = 28

	var colonies := [
		[Vector3(-322.0, 24.0, 578.0), 42.0, 12.0],  # First Light Bay headland
		[Vector3(-12.0, 26.0, 6.0), 48.0, 14.0],     # The Bent Prop & Drydock
		[Vector3(1148.0, 32.0, -268.0), 54.0, 16.0], # Kiln Bay caldera mouth
		[Vector3(-191.0, 22.0, -302.0), 38.0, 10.0], # Kettle Reef shoals
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9942
	_gull_specs.clear()
	for i in mm.instance_count:
		var col_spec: Array = colonies[i % colonies.size()]
		_gull_specs.append({
			"center": (col_spec[0] as Vector3) + Vector3(rng.randf_range(-10.0, 10.0), rng.randf_range(-4.0, 14.0), rng.randf_range(-10.0, 10.0)),
			"radius": float(col_spec[1]) * rng.randf_range(0.55, 1.25),
			"alt_amp": rng.randf_range(1.6, float(col_spec[2]) * 0.4),
			"speed": rng.randf_range(0.22, 0.42) * (1.0 if i % 2 == 0 else -1.0),
			"phase": rng.randf_range(0.0, TAU),
			"scale": rng.randf_range(0.85, 1.28),
		})

	var gmat := StandardMaterial3D.new()
	gmat.vertex_color_use_as_albedo = true
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	coastal_gulls = MultiMeshInstance3D.new()
	coastal_gulls.name = "CoastalGullFlocks"
	coastal_gulls.multimesh = mm
	coastal_gulls.material_override = gmat
	coastal_gulls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coastal_gulls.visibility_range_end = 1450.0
	coastal_gulls.extra_cull_margin = 2000.0
	parent.add_child(coastal_gulls)
	tick_gulls(0.0)
	return coastal_gulls

func tick_gulls(clock_val: float) -> void:
	if coastal_gulls == null or coastal_gulls.multimesh == null:
		return
	var mm := coastal_gulls.multimesh
	for i in _gull_specs.size():
		var sp: Dictionary = _gull_specs[i]
		var ang: float = clock_val * float(sp["speed"]) + float(sp["phase"])
		var r: float = float(sp["radius"])
		var c: Vector3 = sp["center"] as Vector3
		var pos := Vector3(
			c.x + cos(ang) * r,
			c.y + sin(ang * 2.0 + float(sp["phase"])) * float(sp["alt_amp"]),
			c.z + sin(ang) * r
		)
		var dir_sign := 1.0 if float(sp["speed"]) > 0.0 else -1.0
		var yaw := -ang + (PI * 0.5 if dir_sign > 0.0 else -PI * 0.5)
		var flap := sin(clock_val * 7.2 + float(sp["phase"]) * 3.0)
		var wing_y := clampf(flap, -1.0, 1.0)
		if absf(wing_y) < 0.22:
			wing_y = 0.22 if wing_y >= 0.0 else -0.22
		var sc := float(sp["scale"])
		var b := Basis(Vector3.UP, yaw).rotated(Vector3(0.0, 0.0, 1.0), 0.16 * dir_sign).scaled(Vector3(sc, sc * wing_y, sc))
		mm.set_instance_transform(i, Transform3D(b, pos))
