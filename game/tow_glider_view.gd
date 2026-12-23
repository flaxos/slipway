extends Node3D
## Phase L4 · 3D View for Multi-Body Glider-Barge Tows:
## 14 m twin-boom weathered-timber & stitched-canvas cargo glider, live tension-colored tow cable,
## and glowing painted chalk landing zone on the active destination runway/sky-hub.

const TowGlider = preload("res://game/tow_glider.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Palette = preload("res://game/palette.gd")

var _glider: Node3D
var _pennant: Node3D
var _cable_mesh: ImmediateMesh
var _cable_mat: StandardMaterial3D
var _cable_inst: MeshInstance3D
var _zone: Node3D
var _zone_beacons: Array[Node3D] = []

func _mat(col: Color, rough := 0.72, metal := 0.0, glow := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, sz: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _ready() -> void:
	_build_glider()
	_build_cable()
	_build_zone()
	_glider.visible = false
	_cable_inst.visible = false
	_zone.visible = false

func _build_glider() -> void:
	_glider = Node3D.new()
	_glider.name = "GliderBarge"
	add_child(_glider)
	var wood: Material = LivingWorld.make_timber_material(Color("#7c593c"), 0.72)
	var canvas := _mat(Palette.SAIL, 0.80)
	var gold := _mat(Palette.BRASS_BRIGHT, 0.36, 0.65)
	var crimson := _mat(Color("#c94b38"), 0.82)
	var glow := _mat(Palette.AMBER_GLOW, 0.35, 0.0, 2.0)

	# Central cargo pod fuselage & stacked freight crate
	_box(_glider, Vector3(2.8, 1.9, 7.6), Vector3(0, 0.6, 0), wood)
	_box(_glider, Vector3(3.0, 0.45, 7.8), Vector3(0, 1.5, 0), gold)
	_box(_glider, Vector3(1.9, 1.2, 2.4), Vector3(0, 1.85, 0.4), _mat(Color("#a8783e")))
	# Nose brass tow-ring
	_box(_glider, Vector3(0.65, 0.65, 0.8), Vector3(0, 0.8, -4.1), gold)
	# Wide 14 m braced canvas wing + chalk-gold racing stripes
	_box(_glider, Vector3(14.6, 0.28, 2.7), Vector3(0, 2.05, -0.4), canvas)
	for sx in [-4.5, 4.5]:
		_box(_glider, Vector3(1.4, 0.32, 2.76), Vector3(sx, 2.07, -0.4), gold)
	# Twin tail booms & elevated stabilizer
	for sx in [-3.1, 3.1]:
		_box(_glider, Vector3(0.36, 0.36, 7.2), Vector3(sx, 1.45, 3.2), wood)
		_box(_glider, Vector3(0.28, 1.8, 1.5), Vector3(sx, 2.15, 6.4), crimson)
	_box(_glider, Vector3(6.8, 0.22, 1.3), Vector3(0, 2.95, 6.4), canvas)
	# Wingtip amber beacons & landing skids
	for sx in [-7.1, 7.1]:
		_box(_glider, Vector3(0.55, 0.55, 0.55), Vector3(sx, 2.15, -0.4), glow)
	for sx in [-1.5, 1.5]:
		_box(_glider, Vector3(0.3, 0.28, 5.2), Vector3(sx, -0.45, 0.0), wood)
	# Fluttering red-gold tail pennant
	_pennant = Node3D.new()
	_pennant.position = Vector3(0, 3.05, 7.0)
	_glider.add_child(_pennant)
	_box(_pennant, Vector3(0.14, 0.85, 3.4), Vector3(0, 0, 1.7), crimson)

func _build_cable() -> void:
	_cable_mesh = ImmediateMesh.new()
	_cable_mat = StandardMaterial3D.new()
	_cable_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cable_mat.albedo_color = Color("#d4b172")
	_cable_inst = MeshInstance3D.new()
	_cable_inst.mesh = _cable_mesh
	_cable_inst.material_override = _cable_mat
	add_child(_cable_inst)

func _build_zone() -> void:
	_zone = Node3D.new()
	_zone.name = "GliderLandingZone"
	add_child(_zone)
	var chalk := _mat(Color("#fff2c2"), 0.5, 0.0, 1.6, 0.52)
	var ring := _mat(Color("#72ff9f"), 0.4, 0.0, 2.2, 0.72)
	_box(_zone, Vector3(70.0, 0.25, 1.8), Vector3(0, 0.8, -16.0), chalk)
	_box(_zone, Vector3(70.0, 0.25, 1.8), Vector3(0, 0.8, 16.0), chalk)
	_box(_zone, Vector3(1.8, 0.25, 34.0), Vector3(-35.0, 0.8, 0), chalk)
	_box(_zone, Vector3(1.8, 0.25, 34.0), Vector3(35.0, 0.8, 0), chalk)
	for sx in [-35.0, 35.0]:
		for sz in [-16.0, 16.0]:
			var b := _box(_zone, Vector3(2.2, 4.0, 2.2), Vector3(sx, 2.8, sz), ring)
			_zone_beacons.append(b)
	# Bullseye center pad
	var bm := CylinderMesh.new()
	bm.top_radius = 12.0
	bm.bottom_radius = 12.0
	bm.height = 0.24
	bm.radial_segments = 20
	var bmi := MeshInstance3D.new()
	bmi.mesh = bm
	bmi.material_override = ring
	bmi.position = Vector3(0, 0.9, 0)
	_zone.add_child(bmi)

func sync(tow_glider: TowGlider, craft_pos: Vector3, clock: float) -> void:
	if not tow_glider.is_active():
		_glider.visible = false
		_cable_inst.visible = false
		_zone.visible = false
		return

	_glider.visible = true
	_glider.position = tow_glider.pos
	if tow_glider.is_adrift():
		_glider.position.y = 0.9 + sin(clock * 1.8) * 0.16
	_glider.rotation = Vector3(tow_glider.pitch, -tow_glider.yaw, tow_glider.roll)
	_pennant.rotation.y = sin(clock * 9.5) * 0.28

	# Show chalk landing zone on the active destination runway
	var spec := tow_glider.active_spec()
	if not spec.is_empty():
		_zone.visible = true
		var t: Vector3 = spec["target"]
		_zone.position = t
		var pulse := 0.85 + 0.30 * maxf(0.0, sin(clock * 4.0))
		for b in _zone_beacons:
			b.scale = Vector3(1.0, pulse, 1.0)
	else:
		_zone.visible = false

	# Live tension-tinted tow cable from aircraft tail to glider nose
	_cable_mesh.clear_surfaces()
	if tow_glider.is_towing():
		_cable_inst.visible = true
		var t_val := clampf(tow_glider.tension, 0.0, 1.0)
		_cable_mat.albedo_color = Color("#d4b172").lerp(Color("#ffae4a"), clampf(t_val * 2.0, 0.0, 1.0)).lerp(Color("#ff4b38"), clampf((t_val - 0.55) * 2.2, 0.0, 1.0))
		var fwd_g := Vector3(sin(tow_glider.yaw), 0.0, -cos(tow_glider.yaw))
		var p0 := craft_pos
		var p1 := tow_glider.pos + fwd_g * 4.2 + Vector3.UP * 0.8
		var sag := lerpf(6.5, 0.6, t_val)
		_cable_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for i in 15:
			var t := float(i) / 14.0
			_cable_mesh.surface_add_vertex(p0.lerp(p1, t) - Vector3.UP * (4.0 * sag * t * (1.0 - t)))
		_cable_mesh.surface_end()
	else:
		_cable_inst.visible = false
