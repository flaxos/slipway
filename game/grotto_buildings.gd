extends Node3D
## Models use Grotto-local coordinates. The flight model keeps its current
## arcade approach rules. These coarse shapes describe the structures to Godot.
const Contact = preload("res://game/shore_contact.gd")
const ASSETS := "res://game/assets/wrens-grotto/"
const CAGE_AT := Vector3(11, 2.1, -4.5)
const HOIST := Vector3(11, 34.5, -4.5)
const Palette = preload("res://game/palette.gd")

var cage := AnimatableBody3D.new()
var cable := MeshInstance3D.new()
var repair_lens := StandardMaterial3D.new()
var repair_light := OmniLight3D.new()
var geothermal_rig := Node3D.new()
var geothermal_puffs: Array[Sprite3D] = []
var railway_rig := Node3D.new()
var seismic_rig := Node3D.new()
var seismic_spinner := Node3D.new()

func _ready() -> void:
	add_model("workshop", self)
	add_model("lift_walkways", self)
	cage.name = "LiftCage"
	cage.sync_to_physics = false
	cage.collision_layer = Contact.LAYER
	cage.collision_mask = 0
	cage.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	cage.position = CAGE_AT
	add_child(cage)
	add_model("lift_cage", cage)
	proxy(cage, Vector3(0, -1.08, 0), Vector3(3.25, 0.20, 2.17))
	for x in [-1.58, 1.58]:
		proxy(cage, Vector3(x, 0.04, 0), Vector3(0.18, 2.3, 2.10))

	var fixed := StaticBody3D.new()
	fixed.name = "HarbourStructure"
	fixed.collision_layer = Contact.LAYER
	fixed.collision_mask = 0
	fixed.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	add_child(fixed)
	proxy(fixed, Vector3(3.1, 2.2, -8), Vector3(12, 3.88, 5.05))
	proxy(fixed, Vector3(4.8, 0.42, -5.75), Vector3(17.4, 0.20, 3.15))
	proxy(fixed, Vector3(13, 16.3, -7.12), Vector3(12.7, 0.20, 2.87))
	proxy(fixed, Vector3(14, 26.12, -7.12), Vector3(8.8, 0.20, 2.87))

	var rope := CylinderMesh.new()
	rope.top_radius = 0.058
	rope.bottom_radius = 0.058
	rope.height = 1.0
	rope.radial_segments = 8
	rope.rings = 0
	var rope_material := StandardMaterial3D.new()
	rope_material.albedo_color = Palette.TIMBER.darkened(0.30)
	cable.material_override = rope_material
	cable.mesh = rope
	add_child(cable)

	var signal_box := MeshInstance3D.new()
	var lens := BoxMesh.new()
	lens.size = Vector3(0.35, 0.45, 0.22)
	signal_box.mesh = lens
	signal_box.material_override = repair_lens
	repair_lens.emission_enabled = true
	add_child(signal_box)
	signal_box.position = Vector3(13.52, 2.45, -5.2)
	add_child(repair_light)
	repair_light.position = signal_box.position + Vector3(0.0, 0.0, 0.23)
	repair_light.omni_range = 3.6
	repair_light.light_energy = 0.55
	for x in [-0.8, 4.8, 7.2]:
		var window_light := OmniLight3D.new()
		window_light.light_color = Palette.LANTERN
		window_light.light_energy = 0.85
		window_light.omni_range = 6.5
		add_child(window_light)
		window_light.position = Vector3(x, 2.66, -4.55)
	_build_base_upgrades()
	set_lift_state(0.0, false)
	sync_base_upgrades(0.0, false, false, false)

func add_model(id: String, parent: Node3D) -> void:
	var path := ASSETS + id + ".glb"
	var model: Node
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := load(path) as PackedScene
		if packed != null:
			model = packed.instantiate()
	else:
		# play.sh also starts clean source checkouts before the editor has
		# generated an import cache. Blender output has no external resources.
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file(path, state) == OK:
			model = document.generate_scene(state)
	if model == null:
		push_error("Unable to load Grotto model " + path)
		return
	model.name = id
	parent.add_child(model)
	for child in model.find_children("CloseDetail*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		mesh.visibility_range_end = 115.0
		mesh.visibility_range_end_margin = 12.0

func proxy(parent: CollisionObject3D, center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = center
	parent.add_child(collider)

func set_lift_state(clock: float, working: bool) -> void:
	var rise := (1.0 - absf(fposmod(clock, 34.0) / 17.0 - 1.0)) * 25.0 if working else 0.0
	cage.position.y = CAGE_AT.y + rise
	var hook_y := cage.position.y + 1.79
	cable.position = Vector3(HOIST.x, (HOIST.y + hook_y) * 0.5, HOIST.z)
	cable.scale.y = HOIST.y - hook_y
	var signal_color := Palette.LANTERN if working else Palette.VERMILION
	repair_lens.albedo_color = signal_color
	repair_lens.emission = signal_color
	repair_light.light_color = signal_color

func _make_mat(tint: Color, glow := false, metal := 0.0, rough := 0.55) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metal
	m.roughness = rough
	if glow:
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = 1.15
	return m

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: StandardMaterial3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, r1: float, r2: float, h: float, pos: Vector3, mat: StandardMaterial3D, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r2
	cm.height = h
	cm.radial_segments = sides
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_base_upgrades() -> void:
	var copper := _make_mat(Color("#b97349"), false, 0.65, 0.36)
	var brass := _make_mat(Color("#d4a24e"), false, 0.72, 0.30)
	var iron := _make_mat(Color("#344446"), false, 0.45, 0.56)
	var timber := _make_mat(Palette.TIMBER, false, 0.0, 0.80)
	var glow := _make_mat(Palette.LANTERN, true, 0.0, 0.40)

	# 1. Geothermal Boiler Tap: copper cliff riser, steam pressure drum & vent puffs
	geothermal_rig.name = "GeothermalTap"
	add_child(geothermal_rig)
	_add_cyl(geothermal_rig, 0.34, 0.40, 8.6, Vector3(-2.6, 4.4, -6.2), copper, 12)
	_add_cyl(geothermal_rig, 0.72, 0.72, 2.3, Vector3(-2.6, 2.2, -5.2), copper, 14)
	_add_cyl(geothermal_rig, 0.78, 0.78, 0.18, Vector3(-2.6, 3.05, -5.2), brass, 14)
	_add_cyl(geothermal_rig, 0.78, 0.78, 0.18, Vector3(-2.6, 1.35, -5.2), brass, 14)
	_add_box(geothermal_rig, Vector3(0.42, 0.42, 0.18), Vector3(-2.6, 2.4, -4.46), glow)
	var geo_light := OmniLight3D.new()
	geo_light.light_color = Palette.LANTERN
	geo_light.light_energy = 1.15
	geo_light.omni_range = 7.5
	geo_light.position = Vector3(-2.6, 2.8, -3.9)
	geothermal_rig.add_child(geo_light)
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(1, 1, 1, 0.48))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(1, 1, 1, 0.0))
	var tex := GradientTexture2D.new()
	tex.width = 24
	tex.height = 24
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	for i in 4:
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.pixel_size = 0.22
		sp.modulate = Color("#f0ece2")
		geothermal_rig.add_child(sp)
		geothermal_puffs.append(sp)

	# 2. Submerged Marine Railway: inclined slipway rails, winch capstan & warm floodlights
	railway_rig.name = "MarineRailway"
	add_child(railway_rig)
	for x in [1.4, 4.2]:
		_add_box(railway_rig, Vector3(0.18, 0.16, 7.8), Vector3(x, -0.35, -0.8), iron, Vector3(0.24, 0, 0))
	for i in 8:
		var t := float(i) / 7.0
		var z := lerpf(-4.1, 2.4, t)
		var y := lerpf(0.32, -1.18, t)
		_add_box(railway_rig, Vector3(3.4, 0.14, 0.34), Vector3(2.8, y, z), timber, Vector3(0.24, 0, 0))
	# Winch drum & lantern bollards at top of slipway
	_add_box(railway_rig, Vector3(2.2, 1.25, 1.5), Vector3(2.8, 0.95, -4.3), iron)
	_add_cyl(railway_rig, 0.38, 0.38, 1.6, Vector3(2.8, 1.45, -3.9), brass, 12, Vector3(0, 0, PI * 0.5))
	for x in [0.9, 4.7]:
		_add_cyl(railway_rig, 0.08, 0.11, 2.3, Vector3(x, 1.45, -3.5), iron, 8)
		_add_box(railway_rig, Vector3(0.36, 0.44, 0.36), Vector3(x, 2.65, -3.5), glow)
	var rail_light := OmniLight3D.new()
	rail_light.light_color = Palette.LANTERN
	rail_light.light_energy = 1.35
	rail_light.omni_range = 10.0
	rail_light.position = Vector3(2.8, 2.4, -2.2)
	railway_rig.add_child(rail_light)

	# 3. Seismic & Barometric Array: rotating brass anemometer mast atop upper terrace
	seismic_rig.name = "SeismicArray"
	add_child(seismic_rig)
	var base := Vector3(14.0, 26.3, -7.1)
	_add_cyl(seismic_rig, 0.14, 0.30, 7.2, base + Vector3(0, 3.6, 0), iron, 10)
	_add_cyl(seismic_rig, 0.62, 0.72, 0.45, base + Vector3(0, 6.2, 0), copper, 12)
	_add_box(seismic_rig, Vector3(0.55, 0.68, 0.55), base + Vector3(0, 7.45, 0), glow)
	var seis_light := OmniLight3D.new()
	seis_light.light_color = Palette.LANTERN
	seis_light.light_energy = 1.6
	seis_light.omni_range = 18.0
	seis_light.position = base + Vector3(0, 7.6, 0)
	seismic_rig.add_child(seis_light)
	seismic_spinner.position = base + Vector3(0, 6.8, 0)
	seismic_rig.add_child(seismic_spinner)
	_add_box(seismic_spinner, Vector3(4.2, 0.12, 0.12), Vector3.ZERO, brass)
	_add_box(seismic_spinner, Vector3(0.12, 0.12, 4.2), Vector3.ZERO, brass)
	for pt in [Vector3(2.1, 0, 0), Vector3(-2.1, 0, 0), Vector3(0, 0, 2.1), Vector3(0, 0, -2.1)]:
		_add_cyl(seismic_spinner, 0.34, 0.18, 0.38, pt, copper, 10)

func sync_base_upgrades(clock: float, has_geo: bool, has_rail: bool, has_seismic: bool) -> void:
	geothermal_rig.visible = has_geo
	railway_rig.visible = has_rail
	seismic_rig.visible = has_seismic
	if has_geo:
		for i in geothermal_puffs.size():
			var ph := fposmod(clock * 0.62 + float(i) * 1.0, float(geothermal_puffs.size()))
			var sp := geothermal_puffs[i]
			sp.position = Vector3(-2.6 + sin(ph * 1.4) * 0.45, 8.9 + ph * 1.35, -6.2 - ph * 0.25)
			sp.scale = Vector3.ONE * (0.45 + ph * 0.28)
			sp.modulate.a = (1.0 - ph / float(geothermal_puffs.size())) * 0.70
	if has_seismic:
		seismic_spinner.rotation.y = clock * 1.65
