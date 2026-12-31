extends Node3D
## Sprint P3 · Submerged Brass Wreck Field northwest of First Light Bay mouth.
## Features corroded twin boiler ironwork, sunken ribbing, amber warning buoy,
## and recoverable glowing Brass Relic Crates for Harbour Skiff & Albatross grapple salvage.

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Archipelago = preload("res://game/terrain/archipelago.gd")
const LivingWorld = preload("res://game/living_world.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const Contact = preload("res://game/shore_contact.gd")
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const WRECK_CENTER := FirstLightBay.CENTER + Vector3(-168.0, 0.0, -110.0)

var relic_crates: Array[Dictionary] = []
var volcanic_vents: Array[GPUParticles3D] = []
var _buoy_light: OmniLight3D
var _buoy_node: Node3D
var _steam_mat: ShaderMaterial

func _ready() -> void:
	name = "BrassWreckField"
	position = WRECK_CENTER
	_build_field()

func _std(col: Color, rough := 0.78, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_field() -> void:
	var rust := _std(Color("#74442b"), 0.72, 0.35)
	var hull_iron := _std(Color("#2d363e"), 0.58, 0.50)
	var brass := _std(Palette.BRASS, 0.34, 0.75)
	var copper := _std(Color("#b85d38"), 0.44, 0.55)
	var rope := _std(Color("#9e8458"), 0.90, 0.0)
	var glow_amber := _std(Palette.AMBER_GLOW, 0.25, 0.0, 2.0)
	var glow_coral := _std(Color("#4be6c8"), 0.30, 0.0, 1.45)
	var timber := LivingWorld.make_timber_material(Color("#5e4633"), 0.80)
	var rock := Archipelago.shared_rock_material()

	_steam_mat = ShaderMaterial.new()
	_steam_mat.shader = STEAM_PUFF_SHADER
	_steam_mat.render_priority = 1

	# Jagged shoal rocks cradling the wreck (safe fly/boat clear corridor around center)
	var crags := Archipelago.shared_crag_meshes()
	for spec in [
		[Vector3(-28, -2.5, 18), Vector3(12, 8.5, 10), 0.4],
		[Vector3(32, -2.5, -16), Vector3(10, 7.5, 9), 1.8],
	]:
		var mi := MeshInstance3D.new()
		mi.mesh = crags[0]
		mi.material_override = rock
		mi.position = spec[0]
		mi.scale = spec[1]
		mi.rotation.y = float(spec[2])
		add_child(mi)
		var sh := SphereShape3D.new()
		sh.radius = (spec[1] as Vector3).x * 0.72
		Contact.solid(self, sh, spec[0])

	# Cantilevered broken dreadnought-barge boiler hull angled dramatically out of the sea
	var wreck := Node3D.new()
	wreck.name = "DreadnoughtWreckHulk"
	wreck.position = Vector3(-6.0, -0.8, 0.0)
	wreck.rotation = Vector3(0.24, -0.52, -0.32)
	add_child(wreck)
	_box(wreck, Vector3(7.2, 4.4, 20.0), Vector3(0, 1.0, 0), hull_iron)
	_cyl(wreck, 2.2, 2.2, 7.4, Vector3(0, 4.0, -2.5), rust, 14, Vector3(0, 0, PI * 0.5))
	# Copper steam dome, riveted boiler straps & leaning iron salvage derrick boom
	_cyl(wreck, 1.15, 1.35, 1.8, Vector3(0.0, 6.2, -2.5), copper, 12)
	_cyl(wreck, 1.28, 1.28, 0.32, Vector3(0.0, 5.55, -2.5), brass, 12)
	for bz in [-4.5, -2.5, -0.5]:
		_cyl(wreck, 2.30, 2.30, 0.28, Vector3(0.0, 4.0, bz), brass, 14, Vector3(0, 0, PI * 0.5))
	_cyl(wreck, 0.75, 0.85, 8.5, Vector3(1.2, 6.8, -1.5), rust, 10, Vector3(0.15, 0, -0.25))
	_cyl(wreck, 0.75, 0.85, 7.2, Vector3(-1.4, 6.2, 1.8), hull_iron, 10, Vector3(-0.1, 0, 0.2))
	# Leaning lattice salvage boom overhanging the coral relic shoal
	for bx in [-0.42, 0.42]:
		_box(wreck, Vector3(0.22, 0.24, 11.5), Vector3(2.8 + bx, 7.2, -7.8), hull_iron, Vector3(0.36, -0.22, 0.0))
	_box(wreck, Vector3(1.15, 0.36, 0.52), Vector3(4.1, 9.1, -12.6), brass)
	_cyl(wreck, 0.055, 0.055, 6.8, Vector3(4.1, 5.6, -12.6), rope, 6)
	_box(wreck, Vector3(0.55, 0.65, 0.45), Vector3(4.1, 2.2, -12.6), brass)
	for i in 5:
		_box(wreck, Vector3(0.45, 5.2, 0.55), Vector3(3.8, 2.6, -7.0 + float(i) * 3.4), timber, Vector3(0, 0, -0.18))
	var hulk_shape := BoxShape3D.new()
	hulk_shape.size = Vector3(8.5, 9.0, 21.0)
	Contact.solid(self, hulk_shape, wreck.position + Vector3(0, 1.5, 0))

	# Volcanic Reef Steam Vents (Beat 1 steaming shoals + cracked wreck boiler flue!)
	volcanic_vents.clear()
	var vent_specs := [
		[Vector3(-23.5, 1.2, 14.5), 1.65],
		[Vector3(26.5, 1.0, -13.0), 1.45],
		[Vector3(-4.2, 6.8, -2.4), 1.35],
		[Vector3(12.5, 0.3, 6.5), 1.25],
		[Vector3(-12.8, 0.5, -9.5), 1.20],
	]
	for vi in vent_specs.size():
		var vs: Array = vent_specs[vi]
		_spawn_volcanic_vent("VolcanicReefSteam_%d" % vi, vs[0] as Vector3, float(vs[1]))

	# Amber Marker Buoy guiding both Harbour Skiff & Albatross from First Light mouth
	_buoy_node = Node3D.new()
	_buoy_node.position = Vector3(16.0, 0.0, 14.0)
	add_child(_buoy_node)
	_cyl(_buoy_node, 1.15, 1.35, 1.4, Vector3(0, 0.2, 0), rust, 10)
	_cyl(_buoy_node, 0.14, 0.22, 3.6, Vector3(0, 2.2, 0), brass, 8)
	_box(_buoy_node, Vector3(0.65, 0.75, 0.65), Vector3(0, 4.2, 0), glow_amber)
	_buoy_light = OmniLight3D.new()
	_buoy_light.light_color = Palette.AMBER_GLOW
	_buoy_light.light_energy = 1.6
	_buoy_light.omni_range = 14.0
	_buoy_light.position = Vector3(0, 4.2, 0)
	_buoy_node.add_child(_buoy_light)

	# 4 Salvageable Coral-Crusted Brass Radial Engine Relics (Beat 1 Hero GLBs!)
	relic_crates.clear()
	var crate_offsets := [
		Vector3(8.5, 0.0, -9.5),
		Vector3(-17.5, 0.0, -14.0),
		Vector3(14.0, 0.0, 2.0),
		Vector3(-12.0, 0.0, 16.5),
	]
	for i in crate_offsets.size():
		var cp: Vector3 = crate_offsets[i]
		var pod := Node3D.new()
		pod.name = "WreckRelic_%d" % i
		pod.position = cp
		add_child(pod)
		var relic_glb := KitVisuals.build_hero_prop("wreck_relic_engine")
		if relic_glb != null:
			relic_glb.scale = Vector3.ONE * 1.12
			relic_glb.rotation = Vector3(0.14 if i % 2 == 0 else -0.12, float(i) * 1.35, -0.10 if i % 2 == 0 else 0.14)
			pod.add_child(relic_glb)
		else:
			_box(pod, Vector3(1.85, 1.55, 1.85), Vector3(0, 0.45, 0), timber)
			_box(pod, Vector3(2.05, 0.22, 2.05), Vector3(0, 1.15, 0), brass)
			_cyl(pod, 0.42, 0.48, 1.75, Vector3(0, 0.70, 0), glow_coral, 10)
			_box(pod, Vector3(0.28, 0.45, 0.28), Vector3(0, 1.48, 0), glow_amber)
		if i % 2 == 0:
			var rlight := OmniLight3D.new()
			rlight.light_color = Color("#4be6c8")
			rlight.light_energy = 1.15
			rlight.omni_range = 8.5
			rlight.omni_attenuation = 1.6
			rlight.position = Vector3(0.0, 1.25, 0.0)
			pod.add_child(rlight)
		relic_crates.append({
			"id": "wreck_crate_%d" % i,
			"label": "Coral-Crusted Brass Relic Engine",
			"local_pos": cp,
			"world_pos": WRECK_CENTER + cp,
			"collected": false,
			"respawn": 0.0,
			"yield": {"brass": 2, "scrap": 3},
			"node": pod,
		})

func _spawn_volcanic_vent(vent_name: String, origin: Vector3, scale_s := 1.5) -> void:
	var p := GPUParticles3D.new()
	p.name = vent_name
	p.position = origin
	p.amount = 36
	p.lifetime = 5.4
	p.preprocess = 3.2
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-12.0, -3.0, -12.0), Vector3(28.0, 28.0, 28.0))

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.85 * scale_s
	proc.direction = Vector3(0.32, 1.0, -0.20).normalized()
	proc.spread = 22.0
	proc.initial_velocity_min = 1.45 * scale_s
	proc.initial_velocity_max = 2.45 * scale_s
	proc.gravity = Vector3(0.32, 0.28, -0.18)
	proc.damping_min = 0.22
	proc.damping_max = 0.42
	proc.scale_min = 0.90 * scale_s
	proc.scale_max = 1.45 * scale_s
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.52))
	sc_curve.add_point(Vector2(0.45, 1.45))
	sc_curve.add_point(Vector2(1.0, 2.65))
	var sc_tex := CurveTexture.new()
	sc_tex.curve = sc_curve
	proc.scale_curve = sc_tex
	var grad := Gradient.new()
	grad.set_color(0, Color(0.88, 0.96, 0.96, 0.0))
	grad.add_point(0.16, Color(0.90, 0.97, 0.96, 0.78))
	grad.add_point(0.65, Color(0.96, 0.96, 0.94, 0.52))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	p.process_material = proc

	var q := QuadMesh.new()
	q.size = Vector2(2.85 * scale_s, 2.85 * scale_s)
	q.material = _steam_mat
	p.draw_pass_1 = q
	add_child(p)
	volcanic_vents.append(p)

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _steam_mat != null:
		_steam_mat.set_shader_parameter("daylight", day)
		_steam_mat.set_shader_parameter("golden", gold)
		_steam_mat.set_shader_parameter("twilight", twi)

func tick(clock: float, dt: float) -> void:
	if _buoy_node != null:
		var sw: Dictionary = OceanSwell.sample(Vector2(WRECK_CENTER.x + 16.0, WRECK_CENTER.z + 14.0), clock)
		_buoy_node.position.y = float(sw["height"]) * 0.7
		_buoy_node.rotation = Vector3(float((sw["slope"] as Vector2).y) * 0.35, clock * 0.25, float((sw["slope"] as Vector2).x) * 0.35)
	for rc in relic_crates:
		if bool(rc["collected"]):
			rc["respawn"] = float(rc["respawn"]) - dt
			if float(rc["respawn"]) <= 0.0:
				rc["collected"] = false
				var pn: Node3D = rc["node"]
				if pn != null:
					pn.visible = true
			continue
		var pn: Node3D = rc["node"]
		if pn != null:
			var lp: Vector3 = rc["local_pos"]
			var sw: Dictionary = OceanSwell.sample(Vector2(WRECK_CENTER.x + lp.x, WRECK_CENTER.z + lp.z), clock)
			pn.position = Vector3(lp.x, float(sw["height"]) * 0.75 + 0.15 * sin(clock * 2.1 + lp.x), lp.z)
			pn.rotation.y = sin(clock * 0.7 + lp.z) * 0.22

func nearest_crate(world_pos: Vector3, max_reach := 22.0) -> Dictionary:
	var best := {}
	var best_d := max_reach
	for rc in relic_crates:
		if bool(rc["collected"]):
			continue
		var wp: Vector3 = rc["world_pos"]
		var d := Vector2(wp.x - world_pos.x, wp.z - world_pos.z).length()
		if d < best_d:
			best_d = d
			best = rc
	return best

func collect_crate(crate_id: String) -> Dictionary:
	for rc in relic_crates:
		if str(rc["id"]) == crate_id and not bool(rc["collected"]):
			rc["collected"] = true
			rc["respawn"] = 180.0
			var pn: Node3D = rc["node"]
			if pn != null:
				pn.visible = false
			return rc
	return {}
