extends Node3D
## Models use Grotto-local coordinates. The flight model keeps its current
## arcade approach rules. These coarse shapes describe the structures to Godot.
const WorldSign = preload("res://game/rendering/world_sign.gd")
const Contact = preload("res://game/shore_contact.gd")
const ASSETS := "res://game/assets/wrens-grotto/"
const CAGE_AT := Vector3(11, 2.1, -4.5)
const HOIST := Vector3(11, 34.5, -4.5)
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const LivingWorld = preload("res://game/living_world.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")

var cage := AnimatableBody3D.new()
var cable := MeshInstance3D.new()
var repair_lens := StandardMaterial3D.new()
var repair_light := OmniLight3D.new()
var geothermal_rig := Node3D.new()
var geothermal_puffs: Array[Sprite3D] = []
var railway_rig := Node3D.new()
var seismic_rig := Node3D.new()
var seismic_spinner := Node3D.new()

# Sprint 04 · High Loom, Winding Sea Cave, Drying Yard, Funicular & Crown Airstrip visuals
var s4_root := Node3D.new()
var silk_banners: Array[MeshInstance3D] = []
var refurb_banners: Array[MeshInstance3D] = []
var weaver_nodes: Array[Node3D] = []
var chimney_puffs: Array[MeshInstance3D] = []
var waterfall_sheets: Array[MeshInstance3D] = []
var loom_frame_lamp: MeshInstance3D
var loom_frame_omni: OmniLight3D
var loom_status_sign: Label3D
var crown_windsock: Node3D
var _lift_override_y := -1000.0
var _last_silk_lots := 2
var _last_refurbished := false
var _last_frame_broken := false
var _last_weavers := 2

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
	_build_sprint04_grotto_precinct()
	set_lift_state(0.0, false)
	sync_base_upgrades(0.0, false, false, false)
	sync_loom_state(0.0, 2, false, false, 2)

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

func set_lift_override(world_y: float) -> void:
	_lift_override_y = world_y

func set_lift_state(clock: float, working: bool) -> void:
	if _lift_override_y > -500.0:
		cage.position.y = clampf(_lift_override_y - global_position.y + 0.95, CAGE_AT.y, CAGE_AT.y + 25.5)
	else:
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

func _to_local(wp: Vector3) -> Vector3:
	return wp - WrensLayout.WRENS_ORIGIN

func _set_mat_color(mi: MeshInstance3D, col: Color, emit_energy := 0.0) -> void:
	if mi == null:
		return
	var mat := mi.material_override
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		sm.set_shader_parameter("albedo_color", col)
		if emit_energy > 0.0:
			sm.set_shader_parameter("emission_color", col)
			sm.set_shader_parameter("emission_energy", emit_energy)
	elif mat is StandardMaterial3D:
		var std := mat as StandardMaterial3D
		std.albedo_color = col
		if emit_energy > 0.0:
			std.emission_enabled = true
			std.emission = col
			std.emission_energy_multiplier = emit_energy

func _build_weaver(parent: Node3D, pos: Vector3, tunic_col: Color, scarf_col: Color, yaw: float) -> Node3D:
	var w := Node3D.new()
	w.position = pos
	w.rotation.y = yaw
	parent.add_child(w)
	var trousers := _make_mat(Color("#323942"), false, 0.0, 0.88)
	var tunic := _make_mat(tunic_col, false, 0.0, 0.82)
	var scarf := _make_mat(scarf_col, false, 0.0, 0.78)
	var skin := _make_mat(Color("#e6b992"), false, 0.0, 0.75)
	_add_box(w, Vector3(0.42, 0.72, 0.28), Vector3(0.0, 0.36, 0.0), trousers)
	_add_box(w, Vector3(0.52, 0.68, 0.32), Vector3(0.0, 1.04, 0.0), tunic)
	_add_box(w, Vector3(0.46, 0.16, 0.36), Vector3(0.0, 1.36, 0.0), scarf)
	_add_box(w, Vector3(0.32, 0.34, 0.32), Vector3(0.0, 1.58, 0.0), skin)
	_add_cyl(w, 0.24, 0.26, 0.14, Vector3(0.0, 1.78, 0.0), scarf, 10)
	return w

func _build_sprint04_grotto_precinct() -> void:
	## Sprint 04 · Complete navigable Wren's Grotto: sea-cave pier & winding cave arch,
	## cliff waterfall drift, mid-cliff condensate tank, Upper Drying Yard with live silk
	## flags, Sora's High Loom House + shared doorway + saddle-visible chimney,
	## walkable Crown Switchback Stairs, Crown Viewpoint homes, and Wren's Crown Airstrip.
	s4_root.name = "WrensSprint04Precinct"
	add_child(s4_root)

	var timber: Material = LivingWorld.make_timber_material(Color("#73553c"), 0.78)
	var timber_dk: Material = LivingWorld.make_timber_material(Color("#4c3525"), 0.86)
	var basalt := _make_mat(Color("#3e484a"), false, 0.04, 0.90)
	var basalt_wet := _make_mat(Color("#273338"), false, 0.08, 0.42)
	var plaster := _make_mat(Color("#e8dec8"), false, 0.0, 0.86)
	var roof := _make_mat(Color("#b6543d"), false, 0.0, 0.84)
	var vermilion := _make_mat(Color("#c44a32"), false, 0.0, 0.72)
	var cream := _make_mat(Color("#efe5cc"), false, 0.0, 0.84)
	var iron := _make_mat(Color("#333b42"), false, 0.45, 0.54)
	var brass := _make_mat(Palette.BRASS_BRIGHT, false, 0.72, 0.30)
	var copper := _make_mat(Color("#bd6638"), false, 0.62, 0.38)
	var glow := _make_mat(Palette.AMBER_GLOW, true, 0.0, 0.30)

	# 1. Sea-Cave Landing Pier extension + painted loading edge + pilings + solid collider (y_local = 0.52 -> world 1.42)
	var py := WrensLayout.QUAY_Y - WrensLayout.WRENS_ORIGIN.y
	_add_box_mat(s4_root, Vector3(19.0, 0.28, 6.2), Vector3(4.0, py - 0.14, -1.6), timber)
	var pier_col := BoxShape3D.new()
	# Waterline fender & piling collider (world y in [-0.24, 0.52]): blocks Skiff, Swimmers, and seaplane
	# hulls/keels cleanly at the pier edge while letting high parasol wings clear low docking aprons even in wave troughs.
	pier_col.size = Vector3(19.0, 0.76, 6.2)
	Contact.solid(s4_root, pier_col, Vector3(4.0, py - 1.28, -1.6))
	_add_box_mat(s4_root, Vector3(16.0, 0.06, 0.34), Vector3(4.0, py + 0.02, 1.32), vermilion)
	_add_box_mat(s4_root, Vector3(15.6, 0.07, 0.14), Vector3(4.0, py + 0.02, 0.98), cream)
	for px in [-4.5, 0.5, 5.5, 10.5, 13.0]:
		_add_cyl_mat(s4_root, 0.20, 0.24, 3.4, Vector3(px, py - 1.6, 1.25), timber_dk, 8)
		_add_cyl_mat(s4_root, 0.20, 0.24, 3.4, Vector3(px, py - 1.6, -4.1), timber_dk, 8)

	# Winding Sea-Cave Walkable Gallery & Basalt Sea-Cave Arch (east flank -> funicular foot)
	_add_box_mat(s4_root, Vector3(10.0, 0.26, 5.8), Vector3(14.0, py - 0.13, -4.8), timber)
	_add_box_mat(s4_root, Vector3(8.5, 0.26, 7.2), Vector3(14.8, py - 0.13, -10.0), timber)
	var gal_a_sh := BoxShape3D.new()
	gal_a_sh.size = Vector3(10.0, 0.76, 5.8)
	Contact.solid(s4_root, gal_a_sh, Vector3(14.0, py - 1.28, -4.8))
	var gal_b_sh := BoxShape3D.new()
	gal_b_sh.size = Vector3(8.5, 0.76, 7.2)
	Contact.solid(s4_root, gal_b_sh, Vector3(14.8, py - 1.28, -10.0))
	# Sculpted basalt sea-cave arch ribs framing the winding gallery + warm cave wall lanterns
	_add_box_mat(s4_root, Vector3(2.8, 7.5, 9.2), Vector3(19.4, py + 3.2, -7.8), basalt_wet, Vector3(0.0, 0.0, 0.14))
	_add_box_mat(s4_root, Vector3(9.2, 2.2, 7.6), Vector3(15.8, py + 6.6, -9.2), basalt, Vector3(0.08, 0.0, -0.18))
	_add_box_mat(s4_root, Vector3(2.6, 6.2, 4.4), Vector3(13.2, py + 2.8, -13.2), basalt_wet, Vector3(-0.12, 0.15, 0.0))
	for lp in [Vector3(16.8, py + 2.6, -5.2), Vector3(17.8, py + 2.7, -9.8), Vector3(14.4, py + 2.5, -12.6)]:
		_add_box_mat(s4_root, Vector3(0.32, 0.42, 0.32), lp, glow)
	var cave_lbl := WorldSign.new()
	cave_lbl.text = "SEA-CAVE WALK · FUNICULAR LIFT [F]"
	cave_lbl.font_size = 38
	cave_lbl.pixel_size = 0.0085
	cave_lbl.modulate = Color("#ffdca0")
	cave_lbl.position = _to_local(WrensLayout.FUNICULAR_BOTTOM) + Vector3(0.0, 3.6, 0.8)
	cave_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s4_root.add_child(cave_lbl)

	# 2. Waterfall Drift cascading down the eastern basalt face (visible from cove, cave & high flight!)
	waterfall_sheets.clear()
	var wf_mat := StandardMaterial3D.new()
	wf_mat.albedo_color = Color(0.84, 0.97, 0.98, 0.62)
	wf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wf_mat.emission_enabled = true
	wf_mat.emission = Color(0.76, 0.94, 0.96)
	wf_mat.emission_energy_multiplier = 0.42
	wf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for wi in 3:
		var wf := _add_box_mat(s4_root, Vector3(1.55 - float(wi) * 0.28, 34.0, 0.24),
			Vector3(20.6 + float(wi) * 1.15, 17.0, -17.0 - float(wi) * 0.6), wf_mat, Vector3(0.14, -0.35, 0.0))
		wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		waterfall_sheets.append(wf)
	# Misty splash ring at waterfall foot
	var splash_m := StandardMaterial3D.new()
	splash_m.albedo_color = Color(0.92, 0.99, 1.0, 0.46)
	splash_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	splash_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_cyl_mat(s4_root, 3.6, 4.4, 0.35, Vector3(21.4, -0.35, -14.8), splash_m, 14)

	# 3. Mid-Cliff Condensate Water Tank & Funicular Station Headframe (halfway up at y = 17.30 m!)
	var mid_stn := KitVisuals.build_hero_prop("wrens_funicular_station")
	if mid_stn != null:
		mid_stn.position = _to_local(WrensLayout.FUNICULAR_MID) + Vector3(0.8, 0.0, 0.2)
		s4_root.add_child(mid_stn)
	else:
		_add_cyl_mat(s4_root, 1.1, 1.1, 3.0, _to_local(WrensLayout.FUNICULAR_MID) + Vector3(2.8, 1.5, 0.0), copper, 12)
	var mid_lbl := WorldSign.new()
	mid_lbl.text = "CONDENSATE TANK · MID-STOP"
	mid_lbl.font_size = 32
	mid_lbl.pixel_size = 0.0078
	mid_lbl.modulate = Color("#c8ece0")
	mid_lbl.position = _to_local(WrensLayout.FUNICULAR_MID) + Vector3(3.2, 4.2, 0.8)
	mid_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s4_root.add_child(mid_lbl)

	# 4. Upper High Loom Terrace, Drying Yard & Wind Court (y_local = 26.22 -> world 27.12, x_world 111.8..130.5)
	var ly := WrensLayout.LOOM_Y - WrensLayout.WRENS_ORIGIN.y
	_add_box_mat(s4_root, Vector3(19.2, 0.36, 10.8), Vector3(15.2, ly - 0.18, -10.3), timber)
	# Heavy diagonal cliff braces beneath upper terrace
	for bx in [1.0, 7.5, 14.0, 21.0]:
		_add_box_mat(s4_root, Vector3(0.36, 9.0, 0.36), Vector3(bx, ly - 4.2, -6.4), timber_dk, Vector3(0.38, 0.0, 0.0))
	# Upper Funicular Landing Headframe (rotated PI so copper tank sits west, keeping walkway & sightline to Sora's door open!)
	var top_stn := KitVisuals.build_hero_prop("wrens_funicular_station")
	if top_stn != null:
		top_stn.position = _to_local(WrensLayout.FUNICULAR_TOP) + Vector3(0.0, 0.0, -0.4)
		top_stn.rotation.y = PI
		s4_root.add_child(top_stn)
	# Warm lantern wash across the Upper Loom Terrace & Silk Drying Yard so weavers & flags glow warmly at dawn/dusk
	for tl_p in [Vector3(10.5, ly + 3.6, -12.5), Vector3(17.5, ly + 3.8, -10.5)]:
		var t_omni := OmniLight3D.new()
		t_omni.light_color = Color("#ffcf82")
		t_omni.light_energy = 1.65
		t_omni.omni_range = 15.0
		t_omni.position = tl_p
		s4_root.add_child(t_omni)

	# 5. Sora's High Loom House (wrens_high_loom.glb) with Shared Doorway & Saddle-Visible Copper Chimney!
	var loom_node := Node3D.new()
	loom_node.name = "SorasHighLoomHouse"
	loom_node.position = _to_local(WrensLayout.LOOM_HOUSE_POS)
	s4_root.add_child(loom_node)
	var loom_glb := KitVisuals.build_hero_prop("wrens_high_loom")
	if loom_glb != null:
		loom_node.add_child(loom_glb)
	else:
		_add_box_mat(loom_node, Vector3(7.8, 4.2, 5.0), Vector3(0.0, 2.1, 0.0), plaster)
	# Frame Service Status Lantern & Sign right beside Sora's tension wheel / shared door
	var flm := StandardMaterial3D.new()
	flm.albedo_color = Palette.AMBER_GLOW
	flm.emission_enabled = true
	flm.emission = Palette.AMBER_GLOW
	flm.emission_energy_multiplier = 2.0
	loom_frame_lamp = _add_box_mat(loom_node, Vector3(0.38, 0.46, 0.38), Vector3(-4.22, 3.05, 1.35), flm)
	loom_frame_omni = OmniLight3D.new()
	loom_frame_omni.light_color = Palette.AMBER_GLOW
	loom_frame_omni.light_energy = 1.5
	loom_frame_omni.omni_range = 9.0
	loom_frame_omni.position = Vector3(-4.22, 3.15, 1.55)
	loom_node.add_child(loom_frame_omni)
	loom_status_sign = WorldSign.new()
	loom_status_sign.text = "SORA'S HIGH LOOM · 2 SILK LOTS"
	loom_status_sign.font_size = 42
	loom_status_sign.pixel_size = 0.009
	loom_status_sign.modulate = Color("#ffe599")
	loom_status_sign.position = Vector3(0.0, 5.2, 3.2)
	loom_status_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	loom_node.add_child(loom_status_sign)

	# Chimney Smoke Puffs rising from the copper loom chimney (+17 m above terrace -> visible from high flight!)
	chimney_puffs.clear()
	var sq := QuadMesh.new()
	sq.size = Vector2(1.65, 1.65)
	for ci in 5:
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.97, 0.94, 0.88, 0.50)
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var pmi := MeshInstance3D.new()
		pmi.mesh = sq
		pmi.material_override = cm
		pmi.position = _to_local(WrensLayout.CHIMNEY_TOP_POS) + Vector3(0.0, float(ci) * 1.4, 0.0)
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s4_root.add_child(pmi)
		chimney_puffs.append(pmi)

	# 2 Reachable Weaver Figures (Sora at porch door + Lin at drying yard)
	weaver_nodes.clear()
	weaver_nodes.append(_build_weaver(s4_root, _to_local(WrensLayout.SORA_DOOR_POS) + Vector3(-1.45, 0.0, -0.25), Color("#9c3329"), Color("#f2c252"), 0.25))
	weaver_nodes.append(_build_weaver(s4_root, _to_local(WrensLayout.DRYING_RACK_POS) + Vector3(1.6, 0.0, 1.55), Color("#2d6964"), Color("#efe2c2"), -0.35))

	# 6. Silk Drying Yard & Live Silk Flag Lines (strictly clear of z=-310 landing lane!)
	var rack_node := Node3D.new()
	rack_node.name = "WrensSilkDryingYard"
	rack_node.position = _to_local(WrensLayout.DRYING_RACK_POS)
	s4_root.add_child(rack_node)
	var rack_glb := KitVisuals.build_hero_prop("wrens_silk_drying_frame")
	if rack_glb != null:
		rack_node.add_child(rack_glb)
	# 4 Live Caldera Silk Drying Banners mapped 1:1 to save.hub_states["wrens"]["silk_lots"] (0..4)
	silk_banners.clear()
	var banner_cols := [Color("#c9392b"), Color("#f0b53e"), Color("#d65336"), Color("#e8d49c")]
	for bi in 4:
		var bm := _make_mat(banner_cols[bi], false, 0.0, 0.78)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var bx := -3.0 + float(bi) * 2.0
		var banner := _add_box_mat(rack_node, Vector3(1.42, 2.75, 0.07), Vector3(bx, 2.72, 0.08), bm)
		silk_banners.append(banner)

	# Refurbished Long Silk Pennant Run (east cliff brow — appears once Sora's chapter/refurbishment succeeds!)
	var refurb_root := Node3D.new()
	refurb_root.name = "WrensRefurbishedSilkRun"
	refurb_root.position = _to_local(WrensLayout.REFURB_RACK_POS)
	s4_root.add_child(refurb_root)
	var refurb_glb := KitVisuals.build_hero_prop("wrens_silk_drying_frame")
	if refurb_glb != null:
		refurb_glb.rotation.y = PI * 0.42
		refurb_root.add_child(refurb_glb)
	refurb_banners.clear()
	for ri in 3:
		var rm := _make_mat(Color("#e83d2c") if ri % 2 == 0 else Color("#f7c84d"), false, 0.0, 0.72)
		rm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var rb := _add_box_mat(refurb_root, Vector3(1.55, 3.65, 0.08), Vector3(float(ri - 1) * 1.1, 2.85, float(ri - 1) * 2.2), rm, Vector3(0.0, PI * 0.42, 0.0))
		rb.visible = false
		refurb_banners.append(rb)

	# 7. Walkable Crown Switchback Stairs connecting High Loom (27.12 m) <-> Crown Viewpoint (38.00 m)
	var my := WrensLayout.SWITCHBACK_MID_Y - WrensLayout.WRENS_ORIGIN.y
	var cy := WrensLayout.CROWN_Y - WrensLayout.WRENS_ORIGIN.y
	# Flight 1: x_world 112.5 -> 103.5 (local +6.5 -> -2.5), z_world -353.3 (local -10.3)
	var f1_len := Vector2(9.0, 5.44).length()
	var f1_ang := atan2(5.44, 9.0)
	_add_box_mat(s4_root, Vector3(f1_len, 0.30, 4.6), Vector3(2.0, (ly + my) * 0.5 - 0.15, -10.3), timber, Vector3(0.0, 0.0, -f1_ang))
	for hz in [-8.1, -12.5]:
		_add_box_mat(s4_root, Vector3(f1_len, 0.14, 0.14), Vector3(2.0, (ly + my) * 0.5 + 0.92, hz), timber_dk, Vector3(0.0, 0.0, -f1_ang))
	# Mid Overlook Landing (x_world 98.4..104.2 -> local -7.6..-1.8, z_world -355.8..-350.8 -> local -12.8..-7.8)
	_add_box_mat(s4_root, Vector3(6.0, 0.36, 5.2), Vector3(-4.7, my - 0.18, -10.3), timber)
	_add_cyl_mat(s4_root, 0.22, 0.28, 10.0, Vector3(-7.2, my - 5.1, -8.2), timber_dk, 8)
	_add_box_mat(s4_root, Vector3(0.34, 0.44, 0.34), Vector3(-7.2, my + 2.3, -8.2), glow)
	# Flight 2: z_world -355.5 -> -365.5 (local -12.5 -> -22.5), x_world 101.1 (local -4.9)
	var f2_len := Vector2(10.0, 5.44).length()
	var f2_ang := atan2(5.44, 10.0)
	_add_box_mat(s4_root, Vector3(4.8, 0.30, f2_len), Vector3(-4.9, (my + cy) * 0.5 - 0.15, -17.5), timber, Vector3(f2_ang, 0.0, 0.0))
	for hx in [-7.1, -2.7]:
		_add_box_mat(s4_root, Vector3(0.14, 0.14, f2_len), Vector3(hx, (my + cy) * 0.5 + 0.92, -17.5), timber_dk, Vector3(f2_ang, 0.0, 0.0))

	# 8. Crown Viewpoint, Wind Court Cottages & Wren's Crown Airstrip (108 x 21 m at world y = 38.0 m!)
	var strip_loc := _to_local(WrensLayout.CROWN_STRIP_CENTER)
	var view_loc := _to_local(WrensLayout.CROWN_VIEWPOINT_POS)
	# Main timber-and-steel Crown Airstrip deck (y_top == CROWN_Y == 38.0 m) + Viewpoint overlook (x_world 97.5..104.5, z -376.5..-365.5)
	_add_box_mat(s4_root, Vector3(108.0, 0.65, 21.0), strip_loc + Vector3(0.0, -0.325, 0.0), timber)
	_add_box_mat(s4_root, Vector3(7.4, 0.65, 11.4), Vector3(-5.0, cy - 0.325, -28.0), timber)
	# Painted runway edge curbing, threshold bars & center dashes
	for ez in [-10.2, 10.2]:
		_add_box_mat(s4_root, Vector3(106.0, 0.10, 0.36), strip_loc + Vector3(0.0, 0.05, ez), timber_dk)
	for tx in [-50.5, 50.5]:
		_add_box_mat(s4_root, Vector3(1.6, 0.06, 16.5), strip_loc + Vector3(tx, 0.03, 0.0), vermilion)
	for di in 8:
		var dx := -40.0 + float(di) * 11.4
		_add_box_mat(s4_root, Vector3(5.4, 0.05, 0.55), strip_loc + Vector3(dx, 0.025, 0.0), cream)
	# Structural basalt buttress piers & braced timber trestles down into the sea below Crown Strip
	for px in [-42.0, -14.0, 14.0, 42.0]:
		_add_cyl_mat(s4_root, 2.2, 4.8, 38.5, strip_loc + Vector3(px, -19.5, -5.8), basalt, 10)
		_add_cyl_mat(s4_root, 1.8, 4.2, 38.5, strip_loc + Vector3(px, -19.5, 5.8), basalt, 10)
		_add_box_mat(s4_root, Vector3(1.4, 0.9, 19.6), strip_loc + Vector3(px, -1.0, 0.0), iron)
	# 2 Crown Wind-Court Cottages on a grounded north-edge timber plinth + basalt cliff piers (safely north of strip!)
	_add_box_mat(s4_root, Vector3(16.0, 0.65, 7.0), view_loc + Vector3(0.0, -0.325, -9.8), timber)
	for cpx in [-5.8, 5.8]:
		_add_cyl_mat(s4_root, 1.5, 3.6, 38.5, view_loc + Vector3(cpx, -19.5, -9.8), basalt, 10)
	for hi in 2:
		var hpos := view_loc + Vector3(-4.0 + float(hi) * 8.2, 0.0, -9.8)
		_add_box_mat(s4_root, Vector3(5.6, 3.2, 4.4), hpos + Vector3(0.0, 1.6, 0.0), plaster)
		_add_box_mat(s4_root, Vector3(6.2, 0.28, 3.0), hpos + Vector3(0.0, 3.45, 1.05), roof, Vector3(0.32, 0.0, 0.0))
		_add_box_mat(s4_root, Vector3(6.2, 0.28, 3.0), hpos + Vector3(0.0, 3.45, -1.05), roof, Vector3(-0.32, 0.0, 0.0))
		_add_box_mat(s4_root, Vector3(1.1, 1.1, 0.14), hpos + Vector3(0.0, 1.85, 2.22), glow)
	# Windsock mast grounded on the south-east corner of the Crown Viewpoint timber deck
	_add_cyl_mat(s4_root, 0.09, 0.14, 5.2, view_loc + Vector3(2.2, 2.6, 1.6), iron, 8)
	crown_windsock = Node3D.new()
	crown_windsock.position = view_loc + Vector3(2.2, 5.05, 1.6)
	s4_root.add_child(crown_windsock)
	_add_cyl_mat(crown_windsock, 0.20, 0.42, 2.1, Vector3(1.05, 0.0, 0.0), vermilion, 8, Vector3(0.0, 0.0, PI * 0.5))
	var crown_lbl := WorldSign.new()
	crown_lbl.text = "WREN'S CROWN STRIP · STAIRS TO SORA'S LOOM"
	crown_lbl.font_size = 42
	crown_lbl.pixel_size = 0.009
	crown_lbl.modulate = Color("#ffe599")
	crown_lbl.position = view_loc + Vector3(1.5, 4.8, 4.5)
	crown_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s4_root.add_child(crown_lbl)

func _add_box_mat(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _add_cyl_mat(parent: Node3D, r1: float, r2: float, h: float, pos: Vector3, mat: Material, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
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

func sync_loom_state(clock: float, silk_lots: int, frame_broken: bool, refurbished: bool, weavers_active: int) -> void:
	## Pure read-only visual consumer of committed Wren's Grotto loom state.
	_last_silk_lots = silk_lots
	_last_frame_broken = frame_broken
	_last_refurbished = refurbished
	_last_weavers = weavers_active
	for bi in silk_banners.size():
		var b := silk_banners[bi]
		var vis := bi < silk_lots
		b.visible = vis
		if vis:
			b.rotation.x = sin(clock * 2.4 + float(bi) * 1.15) * 0.14
			b.rotation.z = cos(clock * 1.8 + float(bi) * 0.9) * 0.05
	for ri in refurb_banners.size():
		var rb := refurb_banners[ri]
		rb.visible = refurbished
		if refurbished:
			rb.rotation.x = sin(clock * 2.2 + float(ri) * 1.4) * 0.16
	for wi in weaver_nodes.size():
		var wn := weaver_nodes[wi]
		wn.visible = wi < weavers_active
		if wn.visible:
			wn.position.y = (WrensLayout.LOOM_Y - WrensLayout.WRENS_ORIGIN.y) + absf(sin(clock * 2.6 + float(wi) * 1.8)) * 0.06
	if loom_frame_lamp != null:
		var col := Color("#ff4d36") if frame_broken else Palette.AMBER_GLOW
		var en := (1.1 + 0.9 * absf(sin(clock * 4.5))) if frame_broken else 2.1
		_set_mat_color(loom_frame_lamp, col, en)
	if loom_frame_omni != null:
		loom_frame_omni.light_color = Color("#ff4d36") if frame_broken else Palette.AMBER_GLOW
		loom_frame_omni.light_energy = 1.1 if frame_broken else 1.7
	if loom_status_sign != null:
		if frame_broken:
			loom_status_sign.text = "SORA'S HIGH LOOM · FRAME SERVICE DUE (1/SHIFT) · %d LOT%s" % [silk_lots, "" if silk_lots == 1 else "S"]
			(loom_status_sign as WorldSign).set_sign_color(Color("#ffb380"))
		elif refurbished:
			loom_status_sign.text = "SORA'S HIGH LOOM · REFURBISHED · %d SILK LOT%s" % [silk_lots, "" if silk_lots == 1 else "S"]
			(loom_status_sign as WorldSign).set_sign_color(Color("#b8f5c8"))
		else:
			loom_status_sign.text = "SORA'S HIGH LOOM · %d SILK LOT%s" % [silk_lots, "" if silk_lots == 1 else "S"]
			(loom_status_sign as WorldSign).set_sign_color(Color("#ffe599"))
	var chim_base := _to_local(WrensLayout.CHIMNEY_TOP_POS)
	for ci in chimney_puffs.size():
		var pm := chimney_puffs[ci]
		var cyc := fmod(clock * 0.36 + float(ci) * 0.20, 1.0)
		pm.position = chim_base + Vector3(cyc * 4.2 + sin(clock + float(ci)) * 0.35, cyc * 6.5, -cyc * 2.2)
		pm.scale = Vector3.ONE * (0.75 + cyc * 2.1)
		if pm.material_override is StandardMaterial3D:
			(pm.material_override as StandardMaterial3D).albedo_color.a = (1.0 - cyc) * (0.30 if frame_broken else 0.56)
	for wi in waterfall_sheets.size():
		var wf := waterfall_sheets[wi]
		wf.position.y = 17.0 - fmod(clock * 5.2 + float(wi) * 1.1, 2.2) * 0.35
	if crown_windsock != null:
		crown_windsock.rotation.y = sin(clock * 1.5) * 0.22
		crown_windsock.rotation.z = -0.14 + sin(clock * 3.1) * 0.08
