extends "res://game/terrain/archipelago.gd"
## The caldera is open to the west. No geometry crosses the low-water channel.
const Region = preload("res://game/region.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const IRON := Color("#3c4b4a")
const BRICK := Color("#a3614a")
const SLATE := Color("#546a70")
const LIME := Color("#c6ad86")
const COPPER := Color("#98b09b")
const SOOT := Color("#555453")
const FERRY_HOLD := Vector3(736, 0.9, -206)
const FERRY_BERTH := Vector3(1123, 0.9, -277.5)
const FERRY_WALKWAY := Vector3(1123, 1.05, -285.5)

var world
var cradle := Node3D.new()
var tender := Node3D.new()
var tender_lamps := Node3D.new()
var lit_windows := Node3D.new()
var wheel := Node3D.new()
var mechanic := Node3D.new()
var exhaust: Array[Sprite3D] = []
var vent_steam: Array[Sprite3D] = []
var ferry_smoke: Array[Sprite3D] = []
var ferry_vessel := Node3D.new()
var ferry_lamps := Node3D.new()
var ferry_gangplank := Node3D.new()
var ferry_walkway_lights := Node3D.new()
var ferry_crew: Array[Node3D] = []
var ferry_path: Curve3D
var ferry_sign: Label3D
var walkway_sign: Label3D
var engine_eye := Node3D.new()
var ready_sign: Label3D
var shoulder_lenses: Array[MeshInstance3D] = []
var shoulder_board: Label3D
var shift_dock := Node3D.new()
var high_beacon: MeshInstance3D
var mast_hawsers: Node3D
var covered_lenses := Node3D.new()
var lashings_crew: Node3D
var night_lights := Node3D.new()
var boiler_audio: AudioStreamPlayer3D
var vent_audio: AudioStreamPlayer3D
var crane_audio: AudioStreamPlayer3D
var crane_block: Node3D
var crane_cable: MeshInstance3D
const ROCK_NORMAL_PATH := "res://game/assets/textures/polyhaven/seaside_rock_nor_gl_1k.jpg"
const ROCK_ROUGH_PATH := "res://game/assets/textures/polyhaven/seaside_rock_rough_1k.jpg"
const STEEL_NORMAL_PATH := "res://game/assets/textures/polyhaven/rusty_metal_sheet_nor_gl_1k.jpg"
const STEEL_ROUGH_PATH := "res://game/assets/textures/polyhaven/rusty_metal_sheet_rough_1k.jpg"
var _steel_normal_tex: ImageTexture
var _steel_rough_tex: ImageTexture
var _rock_mat: ShaderMaterial
var _masonry_mat: ShaderMaterial
var _crag_meshes: Array[ArrayMesh] = []
var crown_rotors: Array[Node3D] = []
var airfield_beacon: Node3D
var mouth_beacon: Node3D
var last_vent := -1
var last_crane := -1
# Sprint 05 · Living Caldera works, diagonal ore incline, fuel hulk, bathhouse steam & towed pump casting
var s5_root := Node3D.new()
var incline_skips: Array[Node3D] = []
var incline_skip_lamps: Array[OmniLight3D] = []
var incline_skip_beacons: Array[MeshInstance3D] = []
var ore_bin_heaps: Array[MeshInstance3D] = []
var ore_bins_sign: Label3D
var bathhouse_steam: Array[Sprite3D] = []
var still_steam: Array[Sprite3D] = []
var hulk_drums: Array[MeshInstance3D] = []
var fuel_hulk_sign: Label3D
var casting_node: Node3D
var casting_sign: Label3D
var installed_pump_node: Node3D
var tow_rope_mesh: MeshInstance3D
var crown_lift_car: Node3D
var _s5_state_driven := false

static func _load_surface_tex(res_path: String) -> ImageTexture:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.new()
	if img.load(abs_path) != OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _steel_material(tint: Color, metallic_val := 0.42, normal_val := 6.5, uv_val := 0.42) -> Material:
	if _steel_normal_tex != null and _steel_rough_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://game/terrain/kiln_steel.gdshader")
		sm.set_shader_parameter("steel_normal", _steel_normal_tex)
		sm.set_shader_parameter("steel_roughness", _steel_rough_tex)
		sm.set_shader_parameter("base_tint", tint)
		sm.set_shader_parameter("patina_tint", tint.lerp(BRICK.darkened(0.22), 0.55))
		sm.set_shader_parameter("base_metallic", metallic_val)
		sm.set_shader_parameter("normal_strength", normal_val)
		sm.set_shader_parameter("uv_scale", uv_val)
		return sm
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metallic_val
	m.roughness = 0.88
	return m

func _apply_steel_to_model(root: Node) -> void:
	if root == null or _steel_normal_tex == null or _steel_rough_tex == null:
		return
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var base := mi.get_active_material(s) as StandardMaterial3D
			if base == null or base.emission_enabled:
				continue
			mi.set_surface_override_material(s, _steel_material(base.albedo_color, maxf(base.metallic, 0.36), 6.0, 0.65))

func _ready() -> void:
	world = get_parent()
	_rock_mat = shared_rock_material()
	_masonry_mat = shared_masonry_material()
	_steel_normal_tex = _load_surface_tex(STEEL_NORMAL_PATH)
	_steel_rough_tex = _load_surface_tex(STEEL_ROUGH_PATH)
	_crag_meshes = shared_crag_meshes()

	# Massive interlocking volcanic earth-and-basalt horseshoe caldera with craggy buttresses,
	# stepped terraces, sheltered coastal coves, carved sea-cave nooks, and wide flat buildable
	# Crown mesa plateaus up top (supporting a town, hilltop airfield, airship terminal, lighthouse,
	# and open base sites). All west mouth, Cormorant high-mast, and Moth South Shoulder corridors stay clear.
	for spec in [
		# [name, center, radii, height, phase, sides, layers, plateau_ratio, shelf_t, nook_angle, nook_depth]
		["Kiln NW Base Mesa", Vector3(845, -8, -455), Vector2(142, 98), 104.0, 1.8, 56, 22, 0.72, 0.34, PI * 0.45, 0.14],
		["Kiln NW-North Saddle Ridge", Vector3(982, -9, -495), Vector2(105, 86), 108.0, 0.7, 48, 20, 0.66, 0.36, PI * 0.50, 0.22],
		["Kiln North Crown Mesa", Vector3(1148, -10, -545), Vector2(278, 162), 122.0, 2.4, 64, 26, 0.78, 0.32, PI * 0.56, 0.16],
		["Kiln Quay Backing Crag", Vector3(1176, -6, -396), Vector2(92, 54), 78.0, 3.9, 44, 18, 0.58, 0.38, -999.0, 0.0],
		["Kiln NE Caldera Col", Vector3(1415, -10, -425), Vector2(135, 92), 144.0, 1.3, 48, 22, 0.58, 0.40, -999.0, 0.0],
		["Kiln East Highland Mesa", Vector3(1455, -12, -295), Vector2(172, 165), 174.0, 4.1, 56, 24, 0.66, 0.36, PI, 0.18],
		["Kiln East-SE Buttress Ridge", Vector3(1425, -11, -155), Vector2(145, 118), 152.0, 2.9, 48, 22, 0.60, 0.38, -999.0, 0.0],
		["Kiln SE Rampart Mesa", Vector3(1290, -11, -55), Vector2(168, 122), 144.0, 5.2, 52, 22, 0.66, 0.36, -999.0, 0.0],
		["Kiln South Shoulder Saddle", Vector3(1065, -9, -12), Vector2(185, 108), 96.0, 3.3, 56, 22, 0.72, 0.36, -999.0, 0.0],
		["Kiln SW Lighthouse Mesa", Vector3(818, -8, -72), Vector2(126, 92), 108.0, 0.9, 52, 22, 0.68, 0.35, -PI * 0.42, 0.14],
		["Kiln NW Mouth Headland", Vector3(712, -5, -396), Vector2(72, 54), 66.0, 1.1, 40, 16, 0.56, 0.38, -999.0, 0.0],
		["Kiln SW Mouth Headland", Vector3(708, -5, -126), Vector2(62, 46), 56.0, 5.6, 40, 16, 0.54, 0.38, -999.0, 0.0],
		["Kiln South Arch Buttress", Vector3(885, -4, -148), Vector2(40, 32), 42.0, 2.2, 36, 14, 0.44, 0.40, -999.0, 0.0],
		# Sprint 05 · Outer 1.9-2.2 km Volcanic Caldera Amphitheatre Ring & Broken Far Skyline
		# Strictly surveyed outside West Cut, South High Slot (x=950..1020, z=+28..-217), Kiln Crown Airfield (z=-530) & 310m Carrier corridor (z=-780..-760 +/- 75m)!
		["Kiln Outer NW Talus Shoulder", Vector3(940, -14, -1080), Vector2(220, 150), 228.0, 1.4, 36, 14, 0.52, 0.36, -999.0, 0.0],
		["Kiln Outer NNE Caldera Wall", Vector3(1540, -16, -1090), Vector2(235, 165), 268.0, 2.8, 36, 14, 0.54, 0.34, -999.0, 0.0],
		["Kiln Outer ENE Rim Peak", Vector3(2060, -18, -485), Vector2(190, 155), 285.0, 4.1, 36, 14, 0.48, 0.35, -999.0, 0.0],
		["Kiln Far East Broken Skyline", Vector3(2120, -20, -245), Vector2(205, 210), 338.0, 0.6, 36, 14, 0.42, 0.32, -999.0, 0.0],
		["Kiln Outer ESE Scarp", Vector3(1940, -18, 225), Vector2(210, 180), 286.0, 3.5, 36, 14, 0.50, 0.35, -999.0, 0.0],
		["Kiln Outer SSE Rampart", Vector3(1500, -16, 560), Vector2(230, 165), 242.0, 5.1, 36, 14, 0.54, 0.36, -999.0, 0.0],
		["Kiln Outer SW Talus Spur", Vector3(680, -12, 360), Vector2(155, 125), 158.0, 2.1, 32, 12, 0.56, 0.38, -999.0, 0.0],
		["Kiln NE Lava Shelf", Vector3(1305, -6, -372), Vector2(44, 34), 54.0, 1.7, 24, 10, 0.62, 0.40, -999.0, 0.0],
		["Kiln SE Remnant Cone", Vector3(1320, -5, -178), Vector2(36, 30), 62.0, 4.4, 24, 10, 0.44, 0.38, -999.0, 0.0],
	]:
		var m := mesa_landform(spec[0], spec[1], spec[2], spec[3], spec[4], spec[5], spec[6], spec[7], spec[8], spec[9], spec[10])
		m.material_override = _rock_mat
	# Sculpted volcanic boulder clusters & rocky headland crags adding nooks along the coastline
	for stack_spec in [
		[0, Vector3(772, 8.0, -342), Vector3(18.0, 16.0, 15.0), Vector3(0.0, 0.6, 0.05)],
		[2, Vector3(786, 4.0, -334), Vector3(11.0, 9.5, 10.0), Vector3(0.1, 2.1, 0.0)],
		[1, Vector3(1148, 10.0, -148), Vector3(22.0, 20.0, 18.0), Vector3(0.0, 1.3, -0.06)],
		[3, Vector3(1168, 5.0, -162), Vector3(13.0, 11.0, 12.0), Vector3(0.05, 3.0, 0.0)],
	]:
		_crag(self, stack_spec[0], stack_spec[1], stack_spec[2], stack_spec[3])
	make_quays()
	make_guest_cradle()
	make_load_and_launch()
	make_pilot_lights()
	make_approach_marks()
	make_shift_dock()
	make_high_mast()
	make_sea_caves()
	make_crown_settlements()
	make_lashings()
	make_ferry_homecoming()
	_build_sprint05_kiln_works()
	var hoist := Region.KILN_SLIP + Vector3(-7, 8.1, -7.4)
	crane_block = fit_model("crane-block", hoist)
	_apply_steel_to_model(crane_block)
	crane_cable = world.box(self, Vector3(0.095, 1, 0.095), hoist + Vector3.UP * 4.0, IRON)
	crane_cable.material_override = _steel_material(IRON, 0.45, 5.5, 0.55)
	fit_model("rail-cradle", Region.KILN_COVERED + Vector3(5.5, -0.52, -10))
	for i in 6:
		vent_steam.append(puff())
	for i in 12:
		var ep := puff()
		ep.modulate = Color("#f6ede0")
		exhaust.append(ep)
	for i in 4:
		ferry_smoke.append(puff())
	sync(0.0)

func block(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var mesh_node: MeshInstance3D = world.box(self, size, at, tint)
	var shape := BoxShape3D.new()
	shape.size = size
	Contact.solid(self, shape, at)
	return mesh_node

func make_quays() -> void:
	var slip := Region.KILN_SLIP
	block(slip + Vector3(22, -0.9, -41), Vector3(103, 8.0, 27), SOOT)
	world.box(self, Vector3(103, 0.44, 28), slip + Vector3(22, 3.18, -41), LIME.darkened(0.27))
	block(slip + Vector3(9, 0.42, -22), Vector3(33, 1.54, 12), Palette.TIMBER)
	for x in range(-7, 25, 4):
		world.box(self, Vector3(0.16, 0.10, 11.85), slip + Vector3(x, 1.23, -22), IRON)
		world.barrel(self, 0.24, 0.34, 3.4, slip + Vector3(x, -0.24, -16.2), Palette.TIMBER, 8)
	# Upper Shift Town retaining terrace shifted cleanly east of Ada's Works (X [1199, 1233], Z [-320.5, -299.5], top Y = 10.00 m!)
	block(slip + Vector3(67, 5.1, -49), Vector3(34, 8.0, 21), SOOT)
	# Exterior uphill stone-and-timber staircase ascending in open air from East Quay (1200.8, 4.30) -> Landing (1213.2, 10.00)!
	for i in 10:
		var t_st := float(i) / 9.0
		var sx := lerpf(1201.0, 1211.2, t_st)
		var sy := lerpf(KilnLayout.QUAY_Y + 0.25, KilnLayout.TOWN_Y - 0.15, t_st)
		world.box(self, Vector3(1.25, 0.58, 3.6), Vector3(sx, sy, -297.2), Palette.TIMBER)
	# Top landing bridge connecting exterior stair top (z=-297.2) cleanly onto Tea Street Promenade (z=-299.7)
	world.box(self, Vector3(4.2, 0.42, 4.6), Vector3(1213.3, KilnLayout.TOWN_Y - 0.20, -297.6), Palette.TIMBER)
	for rz in [-299.0, -295.4]:
		var sr: MeshInstance3D = world.box(self, Vector3(11.8, 0.14, 0.14), Vector3(1206.1, (KilnLayout.QUAY_Y + KilnLayout.TOWN_Y) * 0.5 + 0.95, float(rz)), IRON)
		sr.rotation.z = atan2(KilnLayout.TOWN_Y - KilnLayout.QUAY_Y, 10.8)
	for i in 4:
		var house := slip + Vector3(-25 + i * 16, 3.4, -41.0 - (i % 2) * 2)
		building(house, Vector3(12.6, 5.2, 10.0), LIME if i % 3 != 0 else BRICK, SLATE)
		for side in [-1, 1]:
			world.box(self, Vector3(0.28, 1.45, 0.42), house + Vector3(side * 2.1, 2.10, 5.2), IRON)
	# Two Upper Shift Houses seated cleanly along north back of terrace (Z [-319.5, -310.5]), leaving wide-open Tea Street Promenade in front!
	for i in 2:
		building(slip + Vector3(56 + i * 16, 9.1, -54), Vector3(12, 5.0, 9), LIME, COPPER)
	var works := slip + Vector3(37, 3.42, -37)
	building(works, Vector3(25, 8.8, 15.3), BRICK, SLATE)
	world.box(self, Vector3(7.2, 6.7, 0.22), works + Vector3(0, 3.45, 7.77), IRON)
	for i in 7:
		world.box(self, Vector3(6.5, 0.11, 0.10), works + Vector3(0, 0.61 + i * 0.81, 7.92), COPPER.darkened(0.25))
	# The boiler house and open service porch share Ada’s main roofline.
	var porch := works + Vector3(0, 4.6, 9.1)
	var awning: MeshInstance3D = world.box(self, Vector3(21.8, 0.38, 3.8), porch, SLATE)
	awning.rotation.x = 0.14
	for x in [-10.4, -5.6, 5.6, 10.4]:
		world.box(self, Vector3(0.27, 4.43, 0.31), works + Vector3(x, 2.22, 10.46), IRON)
	var stack := works + Vector3(8.1, 12.2, -4.1)
	world.barrel(self, 1.35, 2.1, 16.5, stack, BRICK.darkened(0.32), 14)
	world.barrel(self, 1.66, 1.66, 1.55, stack + Vector3.UP * 7.65, IRON, 14)
	add_child(lit_windows)
	for x in [-8.6, 0.0, 8.6]:
		var wash := OmniLight3D.new()
		lit_windows.add_child(wash)
		wash.position = works + Vector3(x, 3.65, 10.2)
		wash.light_color = Palette.LANTERN
		wash.light_energy = 1.25
		wash.omni_range = 10.5
	for x in [-9.0, -6.0, 6.0, 9.0]:
		world.box(lit_windows, Vector3(1.8, 2.0, 0.17), works + Vector3(x, 4.9, 7.74), Palette.LANTERN, true)
	for x in [4.0, 22.0]:
		var lantern := slip + Vector3(x, 3.25, -14)
		world.barrel(self, 0.17, 0.28, 4.6, lantern - Vector3.UP * 0.2, IRON, 8)
		world.box(lit_windows, Vector3(0.65, 0.73, 0.65), lantern + Vector3.UP * 2.4, Palette.LANTERN, true)
	mechanic = world.person(self, COPPER)
	# Giant Copper Flywheel mounted on the WEST face of Ada's Engine House facing straight down the West Cut sightline!
	# (HARBOUR.md:115: "The western cut frames a flywheel before the inner water opens.")
	add_child(wheel)
	wheel.position = works + Vector3(-13.4, 5.6, 1.5)
	wheel.rotation.y = PI * 0.5
	wheel.scale = Vector3.ONE * 2.05
	world.box(self, Vector3(2.4, 7.6, 1.6), works + Vector3(-13.4, 3.8, 1.5), IRON)
	var wheel_glow := OmniLight3D.new()
	wheel_glow.light_color = Palette.LANTERN
	wheel_glow.light_energy = 2.6
	wheel_glow.omni_range = 28.0
	wheel_glow.position = works + Vector3(-15.5, 6.2, 1.5)
	lit_windows.add_child(wheel_glow)
	# Bright glowing copper wheel-house & boiler stack beacons readable right through the West Cut when running!
	world.box(lit_windows, Vector3(1.4, 1.4, 1.4), works + Vector3(-13.4, 11.2, 1.5), Palette.LANTERN, true)
	world.box(lit_windows, Vector3(1.4, 1.4, 1.4), works + Vector3(8.1, 20.8, -4.1), Palette.LANTERN, true)
	for i in 12:
		var angle := TAU * i / 12.0
		var spoke: MeshInstance3D = world.box(wheel, Vector3(0.24, 2.35, 0.30),
			Vector3(-sin(angle), cos(angle), 0) * 1.0, IRON)
		spoke.rotation.z = angle
		var rim: MeshInstance3D = world.box(wheel, Vector3(1.15, 0.27, 0.46),
			Vector3(-sin(angle), cos(angle), 0) * 2.27, COPPER)
		rim.rotation.z = angle
	var crane := slip + Vector3(-7, 0.95, -22)
	var crane_iron_mat := _steel_material(IRON, 0.46, 6.8, 0.42)
	var crane_brick_mat := _steel_material(BRICK, 0.24, 5.8, 0.36)
	for x in [-2.0, 2.0]:
		var leg := block(crane + Vector3(x, 8.1, 0), Vector3(0.75, 16.6, 1.3), IRON)
		leg.material_override = crane_iron_mat
	var boom: MeshInstance3D = world.box(self, Vector3(4.9, 0.62, 21), crane + Vector3(0, 16.2, 5), BRICK)
	boom.material_override = crane_brick_mat
	for d in [-1, 1]:
		var brace: MeshInstance3D = world.box(self, Vector3(0.38, 5.9, 0.44), crane + Vector3(0, 11.3, 0), IRON)
		brace.rotation.z = d * 0.66
		brace.material_override = crane_iron_mat
	var drop_arm: MeshInstance3D = world.box(self, Vector3(0.22, 7.6, 0.22), crane + Vector3(0, 12.1, 14.6), IRON)
	drop_arm.material_override = crane_iron_mat
	world.box(self, Vector3(0.55, 0.65, 0.65), crane + Vector3(0, 8.1, 14.6), Palette.LANTERN, true)
	var sign: Label3D = world.place_sign(slip + Vector3(13, 10.4, -25.0), "KILN BAY · ENGINE QUAY")
	sign.pixel_size = 0.015
	ready_sign = world.place_sign(works + Vector3(-2.5, 10.8, 6.5), "ADA’S WORKS · STEAM & TOW")
	ready_sign.pixel_size = 0.013

func make_guest_cradle() -> void:
	# The private fleet cradle is east of, and clear of, the public steam slip.
	var deck := Region.KILN_GUEST_BERTH + Vector3(0, 0.05, -12.5)
	block(deck, Vector3(24, 0.62, 3.5), Palette.TIMBER)
	for x in range(-11, 12, 2):
		world.box(self, Vector3(1.91, 0.08, 3.4), deck + Vector3(x, 0.33, 0), LIME.darkened(0.34))
	for x in [-10.2, 10.2]:
		world.barrel(self, 0.27, 0.44, 3.28, deck + Vector3(x, -0.21, 1.42), IRON, 8)
		world.box(self, Vector3(0.54, 0.51, 0.54), deck + Vector3(x, 1.72, 1.42), Palette.LANTERN, true)
	# A short gangway comes off the east quay without crossing the landing lane.
	var walk := deck + Vector3(9.7, 1.38, -16.0)
	var bridge: MeshInstance3D = world.box(self, Vector3(3.0, 0.44, 33.0), walk, Palette.TIMBER)
	bridge.rotation.x = 0.067
	Contact.mark_box(bridge)
	var plate: Label3D = world.place_sign(deck + Vector3(0, 2.50, -0.4), "GUEST CRADLE")
	plate.pixel_size = 0.024

func building(at: Vector3, size: Vector3, stucco: Color, roof: Color) -> void:
	block(at + Vector3.UP * size.y * 0.5, size, stucco)
	for side in [-1, 1]:
		var eave: MeshInstance3D = world.box(self, Vector3(size.x + 0.83, 0.35, size.z * 0.57),
			at + Vector3(0, size.y + 0.65, side * size.z * 0.26), roof)
		eave.rotation.x = side * 0.31
	for x in [-0.31, 0.31]:
		var window := at + Vector3(size.x * x, size.y * 0.64, size.z * 0.5 + 0.05)
		world.box(self, Vector3(1.75, 1.73, 0.13), window, IRON)
		world.box(self, Vector3(1.5, 1.42, 0.16), window, LIME.darkened(0.60))

func make_load_and_launch() -> void:
	var wreck := Region.KILN_WRECK + Vector3(-8, -0.22, -56)
	var hulk := SphereMesh.new()
	hulk.radial_segments = 20
	hulk.rings = 10
	var shell: MeshInstance3D = world.mesh(self, hulk, wreck, BRICK.darkened(0.3))
	shell.scale = Vector3(13.5, 2.9, 4.9)
	shell.rotation.z = -0.18
	var shape := BoxShape3D.new()
	shape.size = Vector3(11.7, 2.0, 3.4)
	Contact.solid(self, shape, wreck)
	world.box(self, Vector3(17.6, 0.35, 3.3), wreck + Vector3(0, 1.37, 0), Palette.TIMBER).rotation.z = -0.18
	add_child(cradle)
	for z in [-1.02, 1.02]:
		var float_mesh: MeshInstance3D = world.barrel(cradle, 0.44, 0.42, 3.7, Vector3(0, -0.13, z), COPPER, 12)
		float_mesh.rotation.z = PI * 0.5
	world.box(cradle, Vector3(3.55, 0.26, 2.75), Vector3.UP * 0.21, Palette.TIMBER)
	world.box(cradle, Vector3(2.6, 1.25, 1.7), Vector3.UP * 0.93, IRON)
	for x in [-0.78, 0.0, 0.78]:
		world.barrel(cradle, 0.33, 0.43, 0.43, Vector3(x, 1.72, 0), BRICK, 8)
	world.box(cradle, Vector3(0.58, 0.34, 0.38), Vector3(1.50, 1.96, 0), Palette.LANTERN, true)
	cradle.add_child(engine_eye)
	engine_eye.position = Vector3(1.38, 0.55, 0)
	add_child(tender)
	tender.add_child(tender_lamps)
	var hull: MeshInstance3D = world.mesh(tender, hulk, Vector3.ZERO, BRICK)
	hull.scale = Vector3(8.2, 1.7, 2.65)
	world.box(tender, Vector3(13.5, 0.27, 3.8), Vector3.UP * 0.6, Palette.TIMBER)
	world.box(tender, Vector3(4.2, 2.2, 3.3), Vector3(-2.4, 1.75, 0), LIME)
	world.box(tender, Vector3(4.85, 0.23, 3.9), Vector3(-2.4, 2.94, 0), SLATE)
	for z in [-1.68, 1.68]:
		world.box(tender, Vector3(2.9, 0.87, 0.12), Vector3(-2.55, 2.11, z), IRON)
		world.box(tender_lamps, Vector3(2.9, 0.87, 0.15), Vector3(-2.55, 2.11, z), Palette.LANTERN, true)
	world.barrel(tender, 0.34, 0.47, 2.9, Vector3(0.75, 2.2, 0), IRON, 10)

func make_pilot_lights() -> void:
	for pair in [[Region.KILN_GATE, 29.0], [Region.KILN_MOUTH, 28.0], [Region.KILN_WRECK, 38.0]]:
		for side in [-1, 1]:
			var point: Vector3 = pair[0] + Vector3(0, 0, side * pair[1])
			var tint := Palette.LANTERN if side < 0 else Palette.SKY
			world.barrel(self, 0.98, 1.43, 1.45, point, IRON, 9)
			world.barrel(self, 0.29, 0.34, 3.1, point + Vector3.UP * 2.15, tint, 8)
			world.box(self, Vector3(0.85, 0.68, 0.85), point + Vector3.UP * 3.88, tint, true)

func make_approach_marks() -> void:
	# Grounded stone-and-iron lighthouse-style signal towers flanking Moth's South Shoulder corridor
	# (rooted solidly into the South Shoulder Saddle slope with warm bands so nothing floats in mid-air).
	var iron_mat := _steel_material(IRON, 0.45, 6.2, 0.48)
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		var marker := Region.KILN_SOUTH_SLOT + Vector3(s * 35.0, -17.0, 8.0)
		# Stepped stone masonry base plinth descending deep into the rocky cliff flank
		var plinth: MeshInstance3D = world.barrel(self, 3.0, 6.2, 92.0, Vector3(marker.x, 54.0, marker.z), SOOT, 10)
		plinth.material_override = _masonry_mat
		world.barrel(self, 3.8, 3.8, 2.6, Vector3(marker.x, 100.5, marker.z), LIME.darkened(0.12), 10)
		# Cream & brick banded signal tower upper shaft + copper lantern gallery at exact marker height
		world.barrel(self, 1.8, 2.8, 27.0, Vector3(marker.x, 115.0, marker.z), LIME, 10)
		world.barrel(self, 2.25, 2.55, 5.2, Vector3(marker.x, 112.0, marker.z), BRICK, 10)
		world.barrel(self, 1.95, 2.15, 4.6, Vector3(marker.x, 122.0, marker.z), BRICK, 10)
		world.barrel(self, 2.8, 2.8, 1.4, marker + Vector3.DOWN * 2.4, COPPER, 10)
		var beacon: MeshInstance3D = world.barrel(self, 1.0, 1.55, 3.4, marker, IRON, 12)
		beacon.material_override = iron_mat
		var lens: MeshInstance3D = world.box(self, Vector3(2.4, 1.8, 2.4), marker + Vector3.UP * 1.7, Palette.LANTERN, true)
		shoulder_lenses.append(lens)
	shoulder_board = world.place_sign(Region.KILN_SOUTH_SLOT + Vector3(0, -13, 12), "")
	shoulder_board.pixel_size = 0.044
	# The rollout marks sit well south of the engine cradle's tow path.
	for point in [Vector3(930, 0.9, -216), Vector3(1100, 0.9, -217)]:
		world.barrel(self, 0.58, 0.94, 1.20, point, Palette.SAGE, 10)
		world.box(self, Vector3(0.58, 0.55, 0.6), point + Vector3.UP, Palette.LANTERN, true)

func fit_model(id: String, where: Vector3) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file("res://game/assets/kiln-expansion/" + id + ".glb", state) != OK:
		return null
	var fitting := document.generate_scene(state) as Node3D
	add_child(fitting)
	fitting.position = where
	for child in fitting.find_children("CloseDetail*", "MeshInstance3D", true, false):
		child.visibility_range_end = 95.0
		child.visibility_range_end_margin = 12.0
	return fitting

func make_lashings() -> void:
	add_child(night_lights)
	var previous_lip := Vector3.ZERO
	for i in 3:
		var at := Vector3(1022 + i * 25, 0.3, -328 - (i % 2) * 4.5)
		var length := [21.0, 23.5, 20.0][i] as float
		var paint: Color = [COPPER, BRICK, SLATE][i]
		block(at, Vector3(length, 2.5, 11.0), SOOT)
		var hull := SphereMesh.new()
		hull.radial_segments = 16
		hull.rings = 8
		var end: MeshInstance3D = world.mesh(self, hull, at + Vector3(-length * 0.33, -0.25, 0), paint)
		end.scale = Vector3(length * 0.59, 1.65, 5.3)
		world.box(self, Vector3(length, 0.35, 11.0), at + Vector3.UP * 1.43, Palette.TIMBER)
		if i == 0:
			for x in [-7, -4, -1, 3]:
				world.box(self, Vector3(2.3, 1.1, 1.8), at + Vector3(x, 2.15, 1.6), LIME.darkened(0.23))
			world.barrel(self, 0.3, 0.48, 3.9, at + Vector3(-7.5, 3.3, -2.1), IRON, 8)
		elif i == 1:
			building(at + Vector3(-2, 1.65, -1.6), Vector3(11, 4.0, 6.0), LIME, paint)
			world.barrel(self, 0.46, 0.65, 4.5, at + Vector3(-5.7, 7.4, -2.1), IRON, 12)
			for x in [-5.4, 1.4]:
				world.box(night_lights, Vector3(1.20, 1.42, 0.17), at + Vector3(x, 4.21, 1.46), Palette.LANTERN, true)
		else:
			block(at + Vector3(-1.5, 3.2, -1.7), Vector3(12.5, 3.0, 5.2), SLATE)
			world.box(self, Vector3(15.1, 0.30, 7.4), at + Vector3(-1.5, 4.85, -0.9), COPPER)
			for x in [-4.3, -1.6, 1.1]:
				world.box(night_lights, Vector3(1.9, 1.14, 0.14), at + Vector3(x, 3.27, 0.98), Palette.LANTERN, true)
		if i > 0:
			var lip := at + Vector3(-length * 0.5 + 0.65, 1.58, 1.6)
			var link := lip - previous_lip
			var middle := previous_lip.lerp(lip, 0.5)
			var angle := -atan2(link.z, link.x)
			var deck: MeshInstance3D = world.box(self, Vector3(link.length(), 0.24, 1.5), middle, Palette.TIMBER)
			deck.rotation.y = angle
			Contact.mark_box(deck)
			var rails := fit_model("barge-gangway", middle + Vector3.UP * 0.13)
			if rails != null:
				rails.rotation.y = angle
				rails.scale.x = link.length() / 3.42
		previous_lip = at + Vector3(length * 0.5 - 0.65, 1.58, 1.6)
		var lamp := at + Vector3(7.6, 4.35, 2.9)
		world.barrel(self, 0.18, 0.22, 3.4, lamp - Vector3.UP * 1.54, IRON, 8)
		world.box(night_lights, Vector3(.44, .55, .43), lamp, Palette.LANTERN, true)
		var spill := OmniLight3D.new()
		night_lights.add_child(spill)
		spill.position = lamp
		spill.omni_range = 7.0
		spill.light_color = Palette.LANTERN
		spill.light_energy = 1.2
	lashings_crew = world.person(self, COPPER)
	var plate: Label3D = world.place_sign(Vector3(1046, 8.5, -319), "THE LASHINGS")
	plate.pixel_size = 0.031

func make_ferry_homecoming() -> void:
	# Lit timber ferry walkway flush along the west stone quay face (clear of KILN_SLIP & KILN_GAUGE).
	var deck := FERRY_WALKWAY
	world.box(self, Vector3(26.0, 0.45, 6.0), deck + Vector3(0, 0.72, 0), Palette.TIMBER)
	for x in range(-12, 13, 4):
		world.barrel(self, 0.22, 0.30, 3.1, deck + Vector3(x, -0.45, 2.75), Palette.TIMBER, 8)
		world.box(self, Vector3(0.16, 0.08, 5.85), deck + Vector3(x, 0.98, 0), IRON)
		# Brass bollard posts along the ferry face
		world.barrel(self, 0.14, 0.18, 0.56, deck + Vector3(x, 1.20, 2.45), IRON, 8)
	add_child(ferry_walkway_lights)
	for x in [-10.5, -3.5, 3.5, 10.5]:
		var post := deck + Vector3(x, 2.45, 2.25)
		world.barrel(self, 0.10, 0.14, 3.3, post - Vector3.UP * 0.2, IRON, 8)
		world.box(ferry_walkway_lights, Vector3(0.46, 0.58, 0.46), post + Vector3.UP * 1.65, Palette.LANTERN, true)
		var glow := OmniLight3D.new()
		ferry_walkway_lights.add_child(glow)
		glow.position = post + Vector3.UP * 1.45
		glow.light_color = Palette.LANTERN
		glow.light_energy = 1.65
		glow.omni_range = 13.5
	# Festoon string of warm lanterns connecting the walkway posts
	for i in 12:
		var t := float(i) / 11.0
		var x := lerpf(-10.5, 10.5, t)
		var sag := sin(fposmod(t * 3.0, 1.0) * PI) * 0.48
		world.box(ferry_walkway_lights, Vector3(0.24, 0.28, 0.24), deck + Vector3(x, 3.92 - sag, 2.25), Palette.LANTERN, true)
	walkway_sign = world.place_sign(deck + Vector3(0, 5.2, 2.1), "FERRY WALKWAY")
	walkway_sign.pixel_size = 0.025

	# Mara's harbour ferry "Cinder Bell": slate hull, cream promenade cabin, vermilion funnel & gangplank.
	add_child(ferry_vessel)
	ferry_vessel.add_child(ferry_lamps)
	var hull_shape := SphereMesh.new()
	hull_shape.radial_segments = 20
	hull_shape.rings = 10
	var hull: MeshInstance3D = world.mesh(ferry_vessel, hull_shape, Vector3(0, 0.15, 0), SLATE.darkened(0.20))
	hull.scale = Vector3(2.65, 1.55, 9.2)
	world.box(ferry_vessel, Vector3(4.9, 0.26, 15.6), Vector3(0, 0.95, 0), Palette.SAIL)
	world.box(ferry_vessel, Vector3(5.05, 0.14, 15.8), Vector3(0, 0.72, 0), BRICK)
	# Lower passenger saloon & upper bridge wheelhouse
	world.box(ferry_vessel, Vector3(3.85, 2.05, 9.4), Vector3(0, 2.08, 0.35), Palette.SAIL.darkened(0.06))
	world.box(ferry_vessel, Vector3(4.25, 0.24, 10.4), Vector3(0, 3.22, 0.35), BRICK)
	world.box(ferry_vessel, Vector3(2.75, 1.55, 3.6), Vector3(0, 4.05, -1.75), Palette.SAIL)
	world.box(ferry_vessel, Vector3(3.15, 0.22, 4.05), Vector3(0, 4.92, -1.75), SLATE)
	# Brass-collared steam funnel
	world.barrel(ferry_vessel, 0.56, 0.64, 3.2, Vector3(0, 4.75, 1.85), Palette.VERMILION, 12)
	world.barrel(ferry_vessel, 0.62, 0.62, 0.42, Vector3(0, 5.75, 1.85), Color("#cfa04e"), 12)
	world.barrel(ferry_vessel, 0.58, 0.58, 0.46, Vector3(0, 6.22, 1.85), IRON, 12)
	# Masthead signal lantern
	world.barrel(ferry_vessel, 0.09, 0.13, 3.8, Vector3(0, 6.55, -2.65), Palette.TIMBER, 8)
	world.box(ferry_lamps, Vector3(0.54, 0.66, 0.54), Vector3(0, 8.45, -2.65), Palette.LANTERN, true)
	var mast_glow := OmniLight3D.new()
	ferry_lamps.add_child(mast_glow)
	mast_glow.position = Vector3(0, 8.2, -2.65)
	mast_glow.light_color = Palette.LANTERN
	mast_glow.light_energy = 1.9
	mast_glow.omni_range = 18.0
	# Glowing saloon and wheelhouse windows
	for side in [-1.0, 1.0]:
		for z in [-2.6, -0.4, 1.8, 3.8]:
			world.box(ferry_lamps, Vector3(0.14, 0.92, 1.28), Vector3(side * 1.96, 2.25, z), Palette.LANTERN, true)
		world.box(ferry_lamps, Vector3(0.14, 0.72, 2.2), Vector3(side * 1.40, 4.15, -1.75), Palette.LANTERN, true)
	world.box(ferry_lamps, Vector3(2.1, 0.72, 0.14), Vector3(0, 4.15, -3.56), Palette.LANTERN, true)
	var cabin_glow := OmniLight3D.new()
	ferry_lamps.add_child(cabin_glow)
	cabin_glow.position = Vector3(0, 2.6, 0.5)
	cabin_glow.light_color = Palette.LANTERN
	cabin_glow.light_energy = 1.4
	cabin_glow.omni_range = 14.0

	# Animated timber gangplank hinged on the port side (faces north toward walkway when moored facing east)
	ferry_vessel.add_child(ferry_gangplank)
	ferry_gangplank.position = Vector3(-2.35, 1.05, 0.8)
	world.box(ferry_gangplank, Vector3(4.3, 0.18, 1.45), Vector3(-2.15, 0.0, 0.0), Palette.TIMBER)
	for z in [-0.66, 0.66]:
		world.box(ferry_gangplank, Vector3(4.3, 0.09, 0.09), Vector3(-2.15, 0.78, z), Color("#cfa04e"))
	ferry_sign = world.place_sign(FERRY_HOLD + Vector3(0, 9.8, 0), "CINDER BELL · HOLDING OUTSIDE")
	ferry_sign.pixel_size = 0.026

	# Mara (ferry skipper) + 3 ferry crew/passengers who step onto the lit walkway on arrival.
	var coats := [Color("#2c586b"), Palette.VERMILION, Palette.SAGE, Color("#cfa04e")]
	for i in coats.size():
		var member: Node3D = world.person(self, coats[i])
		if i == 0:
			# Mara carries a warm harbour lantern on the walkway
			world.box(member, Vector3(0.24, 0.34, 0.24), Vector3(0.36, 0.96, 0.18), Palette.LANTERN, true)
		member.hide()
		ferry_crew.append(member)

	# Smooth navigable curve from outside the caldera mouth into the lit ferry walkway.
	ferry_path = Curve3D.new()
	ferry_path.bake_interval = 3.0
	var pts := PackedVector3Array([
		FERRY_HOLD,
		Vector3(828, 0.9, -238),
		Vector3(924, 0.9, -248),
		Vector3(1038, 0.9, -258),
		Vector3(1098, 0.9, -274),
		FERRY_BERTH,
	])
	for i in pts.size():
		if i == 0 or i == pts.size() - 1:
			ferry_path.add_point(pts[i])
		else:
			var prev := pts[i] - pts[i - 1]
			var nxt := pts[i + 1] - pts[i]
			var tan_v := (prev.normalized() + nxt.normalized()).normalized()
			var reach := minf(prev.length(), nxt.length()) * 0.24
			ferry_path.add_point(pts[i], -tan_v * reach, tan_v * reach)

func _crag(parent: Node3D, idx: int, pos: Vector3, scale_v: Vector3, rot_v := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _crag_meshes[posmod(idx, _crag_meshes.size())]
	mi.position = pos
	mi.scale = scale_v
	mi.rotation = rot_v
	mi.material_override = mat if mat != null else _rock_mat
	parent.add_child(mi)
	return mi

func make_high_mast() -> void:
	# Monumental Stone-and-Iron Airship Mooring Tower & Arched Masonry Viaduct.
	# Stands 56 m north of Cormorant's KILN_MAST centerline (z = -302 -> -468), completely clear of the carrier sweep.
	var stem := Region.KILN_MAST + Vector3(10, 0, -56)
	var iron_mat := _steel_material(IRON, 0.46, 6.4, 0.45)
	var brick_mat := _steel_material(BRICK, 0.24, 5.4, 0.38)

	# 1. Grounded Airship Mooring Pylon Tower tucked cleanly behind Ada's Quay houses (z = -321)
	# with cantilevered iron-and-brick docking apron reaching exact KILN_MAST stem (z = -302).
	var pylon_z := stem.z - 19.0
	for b_spec in [
		[0, Vector3(stem.x, 2.6, pylon_z - 2.0), Vector3(11.0, 7.0, 10.5), Vector3(0.0, 0.4, 0.0)],
		[2, Vector3(stem.x - 6.2, 1.8, pylon_z - 3.5), Vector3(7.2, 5.2, 6.8), Vector3(0.1, 1.4, 0.0)],
	]:
		_crag(self, b_spec[0], b_spec[1], b_spec[2], b_spec[3])
	# Tapered battered stone masonry lower shaft (100% clear behind Ada's quay & houses!)
	var base_tower: MeshInstance3D = world.barrel(self, 5.4, 7.8, 88.0, Vector3(stem.x, 44.0, pylon_z), SOOT, 10)
	base_tower.material_override = _masonry_mat
	var tower_col := BoxShape3D.new()
	tower_col.size = Vector3(10.8, 118.0, 11.0)
	Contact.solid(self, tower_col, Vector3(stem.x, 59.0, pylon_z))
	# Stone gallery ring & riveted steel cantilevered airship mooring belfry (y = 88 -> 118 m)
	world.barrel(self, 6.6, 6.6, 3.2, Vector3(stem.x, 88.0, pylon_z), LIME.darkened(0.20), 10)
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		var col_m: MeshInstance3D = world.box(self, Vector3(1.6, 30.0, 1.6), Vector3(stem.x + s * 4.0, 103.0, pylon_z), IRON)
		col_m.material_override = iron_mat
		# Diagonal iron knee-braces supporting the cantilevered airship apron out to stem.z = -302
		var strut: MeshInstance3D = world.box(self, Vector3(1.1, 1.2, 26.0), Vector3(stem.x + s * 3.8, 104.5, pylon_z + 10.5), IRON)
		strut.rotation.x = -0.68
		strut.material_override = iron_mat
	world.box(self, Vector3(11.4, 2.8, 11.4), Vector3(stem.x, 103.0, pylon_z), COPPER)
	# Brick airship docking apron cantilevered smoothly off the viaduct head + glowing crown beacon
	var apron: MeshInstance3D = world.box(self, Vector3(11.6, 2.8, 28.0), Vector3(stem.x, stem.y - 2.5, stem.z - 5.0), BRICK)
	apron.material_override = brick_mat
	high_beacon = world.box(self, Vector3(2.6, 2.6, 2.6), stem + Vector3.UP * 0.9, Palette.LANTERN, true)
	mast_hawsers = Node3D.new()
	add_child(mast_hawsers)
	for end in [Region.KILN_MAST + Vector3(16, -7, -5), Region.KILN_MAST + Vector3(-11, -7, -5)]:
		var start := stem + Vector3(0, -2.0, 3.0)
		var rope: MeshInstance3D = world.box(mast_hawsers, Vector3(0.19, 0.19, start.distance_to(end)), start.lerp(end, 0.5), Palette.TIMBER)
		rope.look_at(end)

	# 2. Arched Stone Masonry Airship Viaduct connecting Mooring Pylon (z = -321) -> Crown Town Terminal (z = -468)
	var v_deck := Vector3(stem.x, 111.8, -394.5)
	var deck_m: MeshInstance3D = world.box(self, Vector3(13.0, 2.6, 152.0), v_deck, SOOT)
	deck_m.material_override = _masonry_mat
	# Dark slate carriageway & dressed cream stone parapet walls (ZERO grass on road!)
	world.box(self, Vector3(9.4, 0.28, 150.0), v_deck + Vector3(0.0, 1.38, 0.0), SLATE.darkened(0.28))
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		world.box(self, Vector3(0.75, 1.45, 151.0), v_deck + Vector3(s * 6.0, 1.9, 0.0), LIME.darkened(0.16))
	# Heavy battered stone piers & sculpted masonry arch spandrels stepping cleanly into the cliff terraces
	var pier_zs := [pylon_z, -358.0, -396.0, -434.0, -468.0]
	for pi in pier_zs.size():
		var pz: float = float(pier_zs[pi])
		if pi > 0:
			# Battered lower pier footing + tapered masonry shaft + stone capital (reaches deep below water & hill slopes)
			var pier_base: MeshInstance3D = world.box(self, Vector3(12.4, 72.0, 11.0), Vector3(stem.x, 14.0, pz), SOOT)
			pier_base.material_override = _masonry_mat
			var pier_mid: MeshInstance3D = world.box(self, Vector3(9.8, 66.0, 8.0), Vector3(stem.x, 76.0, pz), SOOT)
			pier_mid.material_override = _masonry_mat
			world.box(self, Vector3(12.8, 3.0, 11.4), Vector3(stem.x, 108.8, pz), LIME.darkened(0.22))
			if pi == 1:
				_crag(self, 3, Vector3(stem.x, 2.4, pz), Vector3(10.2, 6.8, 9.6), Vector3(0.0, 0.8, 0.0))
			for side in [-1.0, 1.0]:
				var s: float = float(side)
				world.barrel(self, 0.14, 0.20, 3.2, Vector3(stem.x + s * 6.0, 114.2, pz), IRON, 6)
				world.box(self, Vector3(0.62, 0.68, 0.62), Vector3(stem.x + s * 6.0, 116.1, pz), Palette.LANTERN, true)
		# Sculpted Roman/Ghibli masonry arch spandrels spanning every viaduct bay
		if pi < pier_zs.size() - 1:
			var next_z: float = float(pier_zs[pi + 1])
			var mid_z := (pz + next_z) * 0.5
			var bay_len := absf(next_z - pz)
			var crown_ring: MeshInstance3D = world.box(self, Vector3(9.8, 3.6, bay_len * 0.42), Vector3(stem.x, 108.6, mid_z), SOOT)
			crown_ring.material_override = _masonry_mat
			for dir in [-1.0, 1.0]:
				var d: float = float(dir)
				var h1: MeshInstance3D = world.box(self, Vector3(9.4, 5.2, bay_len * 0.36), Vector3(stem.x, 102.5, mid_z + d * bay_len * 0.26), SOOT)
				h1.rotation.x = d * 0.48
				h1.material_override = _masonry_mat
				var h2: MeshInstance3D = world.box(self, Vector3(9.0, 5.6, bay_len * 0.28), Vector3(stem.x, 91.5, mid_z + d * bay_len * 0.39), SOOT)
				h2.rotation.x = d * 1.08
				h2.material_override = _masonry_mat

func _build_cave_portal(where: Vector3, heading_y: float, width: float, height: float, depth: float, caption: String) -> void:
	# Organic rock-carved basalt sea-cave grotto blended seamlessly into the cliff flank
	# (collision tucked strictly inside solid rock on Contact.LAYER so water mooring inside stays safe).
	var cave := Node3D.new()
	cave.position = where
	cave.rotation.y = heading_y
	add_child(cave)
	var half_w := width * 0.5

	# Sculpted horseshoe arch of 11 overlapping irregular volcanic crags framing a wide, inviting cave mouth
	var arch_count := 11
	for i in arch_count:
		var t := float(i) / float(arch_count - 1)
		var ang := lerpf(PI, 0.0, t)
		var rx := cos(ang) * (half_w + 8.2)
		var ry := sin(ang) * (height + 7.0)
		var crag_s := Vector3(
			lerpf(7.8, 9.5, sin(t * PI)),
			lerpf(8.8, 6.2, sin(t * PI)),
			lerpf(11.5, 14.5, sin(t * PI))
		)
		_crag(cave, i, Vector3(rx, ry, -depth * 0.16 - sin(t * PI) * 2.0), crag_s, Vector3(0.08 * sin(float(i)), float(i) * 0.7, ang - PI * 0.5))
		# Secondary deeper recessed rock shoulder blending back seamlessly into the main mesa wall
		_crag(cave, i + 2, Vector3(rx * 1.16, ry * 1.14 + 2.5, -depth * 0.38), crag_s * Vector3(1.20, 1.15, 1.35), Vector3(-0.1, float(i) * 1.1, (ang - PI * 0.5) * 0.6))

	# Additional rugged coastal boulders flanking both outer mouth corners (leaving the centre boat channel wide open!)
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		_crag(cave, 0 if s < 0.0 else 3, Vector3(s * (half_w + 11.5), 4.2, 2.0), Vector3(8.0, 6.8, 7.6), Vector3(0.0, s * 0.9, 0.12))
		_crag(cave, 2 if s < 0.0 else 1, Vector3(s * (half_w + 9.2), 12.0, -4.5), Vector3(7.6, 8.2, 10.0), Vector3(0.06, s * 1.6, -s * 0.18))
		# Hidden solid colliders strictly inside the rocky side walls on Contact.LAYER
		var side_col := BoxShape3D.new()
		side_col.size = Vector3(6.5, height + 6.0, depth * 0.85)
		Contact.solid(cave, side_col, Vector3(s * (half_w + 4.2), height * 0.45, -depth * 0.40), Contact.LAYER)
		# Interior rustic timber boat-dock catwalks & glowing amber cove lanterns
		world.box(cave, Vector3(2.4, 0.45, depth * 0.72), Vector3(s * (half_w - 1.6), 1.35, -depth * 0.44), Palette.TIMBER)
		for lz in [-2.8, -depth * 0.42, -depth * 0.74]:
			var zpos: float = float(lz)
			world.barrel(cave, 0.12, 0.16, 2.8, Vector3(s * (half_w - 1.6), 2.8, zpos), IRON, 6)
			world.box(cave, Vector3(0.55, 0.65, 0.55), Vector3(s * (half_w - 1.6), 4.4, zpos), Palette.LANTERN, true)

	# Hidden solid roof brow collider on Contact.LAYER + dark curved cavern interior vault
	var roof_col := BoxShape3D.new()
	roof_col.size = Vector3(width + 12.0, 7.0, depth * 0.85)
	Contact.solid(cave, roof_col, Vector3(0.0, height + 3.5, -depth * 0.40), Contact.LAYER)
	var back_col := BoxShape3D.new()
	back_col.size = Vector3(width + 6.0, height + 6.0, 5.0)
	Contact.solid(cave, back_col, Vector3(0.0, height * 0.5, -depth * 0.90), Contact.LAYER)
	var dark_mat: Material = world.mat(Color("#10191c"))
	for i in 5:
		var ang := lerpf(PI * 0.92, PI * 0.08, float(i) / 4.0)
		var liner: MeshInstance3D = world.box(cave, Vector3(width * 0.46, 3.5, depth * 0.86),
			Vector3(cos(ang) * (half_w + 1.2), sin(ang) * (height + 0.8), -depth * 0.46), Color("#10191c"))
		liner.rotation.z = ang - PI * 0.5
		liner.material_override = dark_mat
	world.box(cave, Vector3(width + 6.0, height + 6.0, 4.5), Vector3(0.0, height * 0.45, -depth * 0.88), Color("#0d1518"))
	var glow := OmniLight3D.new()
	glow.light_color = Palette.LANTERN
	glow.light_energy = 3.2
	glow.omni_range = width * 1.55
	glow.position = Vector3(0.0, height * 0.52, -depth * 0.44)
	cave.add_child(glow)
	# Overhead iron-caged grotto mouth lantern
	world.barrel(cave, 0.12, 0.12, 2.2, Vector3(0.0, height + 0.5, 1.2), IRON, 6)
	world.box(cave, Vector3(0.85, 0.95, 0.85), Vector3(0.0, height - 0.8, 1.2), Palette.LANTERN, true)
	if not caption.is_empty():
		var csign: Label3D = world.place_sign(where + Vector3(0.0, height + 9.5, 0.0), caption)
		csign.pixel_size = 0.024

func make_sea_caves() -> void:
	# 1. North Caldera Sea-Cave Boat Grotto deeply embedded into Grand North Mesa behind The Lashings
	_build_cave_portal(Vector3(1048.0, 0.0, -378.0), 0.0, 26.0, 17.5, 36.0, "CALDERA GROTTO CAVE")
	# 2. East Harbour Fuel Vault Cavern embedded into East Highland Mesa behind Ada's Covered Slip
	_build_cave_portal(Vector3(1284.0, 0.0, -292.0), -PI * 0.5, 22.0, 15.5, 32.0, "EAST FUEL CAVERN")
	# Copper Brim-Naphtha storage tanks gleaming inside the East Fuel Cavern mouth
	for z_off in [-4.5, 4.5]:
		var zf: float = float(z_off)
		var tk: MeshInstance3D = world.barrel(self, 1.8, 1.8, 9.0, Vector3(1296.0, 3.1, -292.0 + zf), BRICK, 12)
		tk.rotation.z = PI * 0.5
	# 3. Natural Volcanic Sea-Arch springing organically from Kiln South Arch Buttress (885, -148)
	# across a sheltered turquoise cove channel to a craggy seaward basalt stack (888, -190) — angled so you
	# see open blue water & the vermilion cove buoy gleaming right through its curved stone arch!
	var arch_root := Node3D.new()
	arch_root.position = Vector3(894.0, 0.0, -174.0)
	arch_root.rotation.y = 0.18
	add_child(arch_root)
	# Sculpt 11 overlapping organic crag segments forming a genuine weathered stone sea-arch
	var span_half := 20.0
	var arch_h := 26.0
	for i in 11:
		var t := float(i) / 10.0
		var ang := lerpf(PI, 0.0, t)
		var pz := cos(ang) * span_half
		var py := sin(ang) * arch_h
		var thickness := lerpf(7.6, 4.4, sin(t * PI))
		var width_x := lerpf(8.8, 6.0, sin(t * PI))
		_crag(arch_root, i, Vector3(0.0, py, pz), Vector3(width_x, thickness * 1.08, thickness), Vector3(ang - PI * 0.5, float(i) * 0.85, 0.08 * sin(float(i))))
	# Extra rugged outer sea-stack crag & boulders anchoring the seaward leg cleanly in the waves
	_crag(arch_root, 2, Vector3(1.5, 6.0, -span_half - 2.5), Vector3(9.5, 11.5, 9.0), Vector3(0.0, 1.1, 0.1))
	_crag(arch_root, 0, Vector3(-2.5, 2.2, -span_half - 6.8), Vector3(6.8, 5.5, 6.2), Vector3(0.1, 2.3, 0.0))
	# Hidden solid colliders on Contact.LAYER strictly inside the natural rock piers & arch crown
	for end_z in [-span_half, span_half]:
		var pcol := BoxShape3D.new()
		pcol.size = Vector3(10.0, 21.0, 9.5)
		Contact.solid(arch_root, pcol, Vector3(0.0, 10.0, float(end_z)), Contact.LAYER)
	var scol := BoxShape3D.new()
	scol.size = Vector3(9.0, 6.5, span_half * 2.1)
	Contact.solid(arch_root, scol, Vector3(0.0, arch_h + 1.0, 0.0), Contact.LAYER)
	# Glowing vermilion cove buoy tucked beneath the curved basalt sea-arch
	world.barrel(arch_root, 0.65, 0.85, 1.2, Vector3(0.0, 0.4, 0.0), Palette.VERMILION, 8)
	world.box(arch_root, Vector3(0.52, 0.58, 0.52), Vector3(0.0, 1.8, 0.0), Palette.LANTERN, true)

func make_crown_settlements() -> void:
	# --- A. KILN CROWN TOWN on the massive flat Grand North Mesa plateau (y = 112.0 m) ---
	# Every terrace, house, windmill, and runway corner sits 100% INSIDE the flat meadow footprint!
	var y_top := 112.0
	# Grounded stone retaining terrace & rim promenade (retaining apron descends 26 m into cliff earth!)
	var apron_wall: MeshInstance3D = world.box(self, Vector3(144.0, 26.0, 20.0), Vector3(1120.0, y_top - 12.2, -468.0), SOOT)
	apron_wall.material_override = _masonry_mat
	world.box(self, Vector3(146.0, 1.6, 18.0), Vector3(1120.0, y_top + 0.6, -468.0), LIME.darkened(0.22))
	for px in range(1056, 1188, 22):
		world.barrel(self, 0.16, 0.22, 3.8, Vector3(float(px), y_top + 3.2, -460.2), IRON, 6)
		world.box(self, Vector3(0.65, 0.72, 0.65), Vector3(float(px), y_top + 5.4, -460.2), Palette.LANTERN, true)

	# Airship Terminal Hall anchoring the north arrival plaza of the Crown Viaduct
	building(Vector3(1130.0, y_top + 0.8, -482.0), Vector3(24.0, 9.5, 16.0), LIME, BRICK)
	world.box(self, Vector3(8.5, 3.8, 0.2), Vector3(1130.0, y_top + 5.0, -473.9), Palette.LANTERN, true)
	var term_sign: Label3D = world.place_sign(Vector3(1130.0, y_top + 14.5, -474.0), "KILN CROWN TOWN · AIRSHIP TERMINAL")
	term_sign.pixel_size = 0.036

	# Clustered cliff-top town blocks (16 sunlit terracotta & cream houses deep inside the flat green plateau)
	var town_specs := [
		[Vector3(1042, y_top + 0.4, -488), Vector3(14, 6.8, 11), LIME, BRICK],
		[Vector3(1062, y_top + 0.4, -486), Vector3(12, 8.2, 10), BRICK, SLATE],
		[Vector3(1082, y_top + 0.4, -490), Vector3(15, 6.2, 12), LIME, COPPER],
		[Vector3(1102, y_top + 0.4, -484), Vector3(12, 7.6, 10), LIME.darkened(0.08), BRICK],
		[Vector3(1162, y_top + 0.4, -486), Vector3(14, 7.2, 11), LIME, BRICK],
		[Vector3(1180, y_top + 0.4, -492), Vector3(13, 6.4, 10), BRICK, SLATE],
		[Vector3(1036, y_top + 0.4, -514), Vector3(16, 7.5, 12), BRICK, SLATE],
		[Vector3(1060, y_top + 0.4, -516), Vector3(14, 9.2, 11), LIME, BRICK],
		[Vector3(1086, y_top + 0.4, -522), Vector3(15, 6.8, 12), LIME, COPPER],
		[Vector3(1114, y_top + 0.4, -518), Vector3(18, 8.4, 13), LIME, BRICK],
		[Vector3(1144, y_top + 0.4, -508), Vector3(15, 7.8, 11), BRICK, SLATE],
		[Vector3(1164, y_top + 0.4, -504), Vector3(14, 6.5, 11), LIME, COPPER],
		[Vector3(1054, y_top + 0.4, -548), Vector3(16, 8.0, 12), LIME, BRICK],
		[Vector3(1082, y_top + 0.4, -552), Vector3(14, 10.5, 12), BRICK, COPPER],
		[Vector3(1112, y_top + 0.4, -550), Vector3(16, 7.4, 11), LIME, SLATE],
		[Vector3(1142, y_top + 0.4, -554), Vector3(15, 8.2, 12), LIME, BRICK],
	]
	for ts in town_specs:
		var tpos: Vector3 = ts[0]
		var tsize: Vector3 = ts[1]
		building(tpos, tsize, ts[2], ts[3])
		world.box(self, Vector3(tsize.x * 0.42, 1.7, 0.18), tpos + Vector3(0.0, tsize.y * 0.55, tsize.z * 0.52), Palette.LANTERN, true)

	# Central Crown Clocktower & Bell-House anchoring the town skyline
	var clk := Vector3(1098.0, y_top + 0.4, -504.0)
	block(clk + Vector3(0, 11.0, 0), Vector3(7.6, 22.0, 7.6), LIME)
	world.box(self, Vector3(8.6, 2.2, 8.6), clk + Vector3(0, 22.6, 0), COPPER)
	world.box(self, Vector3(4.2, 4.2, 8.0), clk + Vector3(0, 17.5, 0), Palette.LANTERN, true)
	world.box(self, Vector3(8.0, 4.2, 4.2), clk + Vector3(0, 17.5, 0), Palette.LANTERN, true)

	# 3 Rotating Crown Windmills along the sunny upper meadow ridge
	for wm_pos in [Vector3(1012, y_top + 0.4, -504), Vector3(1022, y_top + 0.4, -548), Vector3(1168, y_top + 0.4, -578)]:
		var wp: Vector3 = wm_pos
		world.barrel(self, 1.35, 2.4, 13.5, wp + Vector3(0, 6.8, 0), LIME, 10)
		world.barrel(self, 1.6, 0.3, 2.6, wp + Vector3(0, 14.4, 0), BRICK, 10)
		var rotor := Node3D.new()
		rotor.position = wp + Vector3(0, 11.8, 2.0)
		add_child(rotor)
		for bi in 4:
			var blade: MeshInstance3D = world.box(rotor, Vector3(1.1, 7.2, 0.14), Vector3.ZERO, Palette.SAIL)
			blade.rotation.z = float(bi) * PI * 0.5
			blade.position = Vector3(-sin(blade.rotation.z), cos(blade.rotation.z), 0.0) * 3.8
		crown_rotors.append(rotor)

	# --- B. KILN CROWN HILLTOP AIRFIELD tucked 100% inside the flat eastern meadow wing (y = 112.3 m) ---
	# Visual runway flush with plateau (flight.gd handles smooth amphibious runway landing/takeoff without slab snags).
	var af := Vector3(1242.0, y_top + 0.30, -530.0)
	world.box(self, Vector3(96.0, 0.55, 18.0), af, SOOT.lightened(0.08))
	# Threshold stripes, centerline dashes & glowing amber edge lights
	for end_x in [-42.0, 42.0]:
		var ex: float = float(end_x)
		for sz in [-5.4, -1.8, 1.8, 5.4]:
			world.box(self, Vector3(7.0, 0.12, 1.4), af + Vector3(ex, 0.38, float(sz)), Palette.SAIL)
	for cx in range(-30, 34, 12):
		world.box(self, Vector3(5.8, 0.12, 0.75), af + Vector3(float(cx), 0.38, 0.0), Palette.SAIL)
	for rx in range(-44, 48, 16):
		for side in [-1.0, 1.0]:
			world.box(self, Vector3(0.52, 0.58, 0.52), af + Vector3(float(rx), 0.78, float(side) * 9.8), Palette.LANTERN, true)
	# Copper-roofed Airfield Hangar + Control Tower with rotating brass beacon
	var hpos := af + Vector3(-14.0, 0.3, -24.0)
	block(hpos + Vector3(0, 5.2, 0), Vector3(26.0, 10.4, 18.0), LIME.darkened(0.06))
	world.box(self, Vector3(28.0, 1.1, 19.8), hpos + Vector3(0, 10.8, 0), COPPER)
	world.box(self, Vector3(16.0, 7.2, 0.25), hpos + Vector3(0, 3.8, 9.1), Palette.LANTERN, true)
	var twr := af + Vector3(16.0, 0.3, -22.0)
	block(twr + Vector3(0, 8.5, 0), Vector3(6.2, 17.0, 6.2), LIME)
	world.box(self, Vector3(7.4, 2.6, 7.4), twr + Vector3(0, 16.2, 0), Palette.LANTERN, true)
	world.box(self, Vector3(8.4, 0.8, 8.4), twr + Vector3(0, 18.0, 0), BRICK)
	airfield_beacon = Node3D.new()
	airfield_beacon.position = twr + Vector3(0, 19.6, 0)
	add_child(airfield_beacon)
	world.box(airfield_beacon, Vector3(1.4, 1.1, 1.4), Vector3.ZERO, Palette.LANTERN, true)
	world.box(airfield_beacon, Vector3(4.2, 0.24, 0.24), Vector3(0, 0.85, 0), BRICK)
	var af_sign: Label3D = world.place_sign(af + Vector3(0.0, 16.0, -14.0), "KILN CROWN AIRFIELD")
	af_sign.pixel_size = 0.032

	# Sprint 07 · Walkable Crown Rim Promenade & Surveyed Cantilevered Kiln Crown Lift (x=1232, z=-440 -> -304.5: 0 ShoreContact.SOLIDS hits!)
	var walk_mid := Vector3(1232.0, KilnLayout.CROWN_Y - 0.14, -481.0)
	world.box(self, Vector3(9.0, 0.28, 80.0), walk_mid, Palette.TIMBER.darkened(0.08))
	# Grounded riveted-iron trestle bents anchored solidly into the North Crown Mesa rock (y=107.5 @ -452, y=88.1 @ -440)!
	for tz in [-452.0, -440.0]:
		for sx in [-3.4, 3.4]:
			world.box(self, Vector3(0.42, 28.0, 0.42), Vector3(1232.0 + float(sx), KilnLayout.CROWN_Y - 14.1, float(tz)), IRON)
	for lz in range(-516, -444, 12):
		for sx in [-4.2, 4.2]:
			world.barrel(self, 0.10, 0.14, 2.4, Vector3(1232.0 + float(sx), KilnLayout.CROWN_Y + 1.2, float(lz)), IRON, 6)
			world.box(self, Vector3(0.40, 0.44, 0.40), Vector3(1232.0 + float(sx), KilnLayout.CROWN_Y + 2.55, float(lz)), Palette.LANTERN, true)
	var headhouse := KitVisuals.build_hero_prop("kiln_crown_lift_headhouse")
	if headhouse != null:
		headhouse.name = "KilnCrownLiftHeadhouseGLB"
		headhouse.position = KilnLayout.CROWN_LIFT_TOP
		add_child(headhouse)
	else:
		world.box(self, Vector3(5.6, 0.36, 5.2), KilnLayout.CROWN_LIFT_TOP - Vector3(0.0, 0.18, 0.0), Palette.TIMBER)
	var top_sign: Label3D = world.place_sign(KilnLayout.CROWN_LIFT_TOP + Vector3(-4.25, 3.25, -2.55), "KILN CROWN LIFT [F / Z]\nDOWN TO SHIFT TOWN & ADA'S QUAY")
	top_sign.font_size = 21
	top_sign.pixel_size = 0.010
	top_sign.outline_size = 8
	top_sign.outline_modulate = Color("#12191c")
	var top_lamp := OmniLight3D.new()
	top_lamp.light_color = Palette.AMBER_GLOW
	top_lamp.light_energy = 2.8
	top_lamp.omni_range = 18.0
	top_lamp.position = KilnLayout.CROWN_LIFT_TOP + Vector3(0.0, 3.6, -1.8)
	add_child(top_lamp)
	# Lower Lift Receiving Bay on dedicated East Lift Apron (1232, 10.0, -304.5 — 5+ m clear east of Tea Street Awning!)
	var bot_p := KilnLayout.CROWN_LIFT_BOT
	world.box(self, Vector3(7.6, 12.0, 9.6), Vector3(bot_p.x, KilnLayout.TOWN_Y - 6.0, bot_p.z), SOOT)
	world.box(self, Vector3(7.6, 0.30, 9.6), Vector3(bot_p.x, KilnLayout.TOWN_Y - 0.12, bot_p.z), Palette.TIMBER)
	for sx in [-2.1, 2.1]:
		world.box(self, Vector3(0.24, 4.4, 0.24), bot_p + Vector3(float(sx), 2.2, -1.8), IRON)
	world.box(self, Vector3(4.8, 0.24, 0.32), bot_p + Vector3(0.0, 4.35, -1.8), COPPER)
	world.box(self, Vector3(0.45, 0.50, 0.45), bot_p + Vector3(0.0, 4.75, -1.8), Palette.LANTERN, true)
	var bot_lamp := OmniLight3D.new()
	bot_lamp.light_color = Palette.AMBER_GLOW
	bot_lamp.light_energy = 2.6
	bot_lamp.omni_range = 16.0
	bot_lamp.position = bot_p + Vector3(0.0, 3.8, 1.4)
	add_child(bot_lamp)
	var bot_sign: Label3D = world.place_sign(bot_p + Vector3(0.0, 5.80, -1.8), "KILN CROWN LIFT [F / Z]\nUP TO CROWN AIRFIELD (112 m)")
	bot_sign.font_size = 21
	bot_sign.pixel_size = 0.010
	bot_sign.outline_size = 8
	bot_sign.outline_modulate = Color("#12191c")
	# Twin steel hoist cables & animated counterweighted passenger/cargo lift car!
	var lift_a := KilnLayout.CROWN_LIFT_TOP + Vector3(0.0, 3.8, 1.85)
	var lift_b := bot_p + Vector3(0.0, 4.2, -1.6)
	var lift_len := lift_a.distance_to(lift_b)
	for cx in [-1.25, 1.25]:
		var ca := lift_a + Vector3(float(cx), 0.0, 0.0)
		var cb := lift_b + Vector3(float(cx), 0.0, 0.0)
		var cab: MeshInstance3D = world.box(self, Vector3(0.11, 0.11, lift_len), ca.lerp(cb, 0.5), IRON)
		cab.look_at(cb)
	crown_lift_car = Node3D.new()
	crown_lift_car.name = "KilnCrownLiftCar"
	crown_lift_car.position = lift_b.lerp(lift_a, 0.45)
	add_child(crown_lift_car)
	world.box(crown_lift_car, Vector3(2.8, 0.24, 2.4), Vector3(0.0, -1.5, 0.0), Palette.TIMBER)
	world.box(crown_lift_car, Vector3(2.9, 1.8, 2.5), Vector3(0.0, -0.5, 0.0), COPPER.darkened(0.12))
	world.box(crown_lift_car, Vector3(0.55, 0.55, 0.55), Vector3(0.0, 0.75, 0.0), Palette.LANTERN, true)

	# --- C. CLAIMABLE CLIFF-TOP BASE SITE on flat NW Harbor Headland Mesa (y = 96.2 m) ---
	# Open timber survey marker & hut (upgraded dynamically in 3D by crown_bases_view.gd when built!).
	var bpad := Vector3(845.0, 96.15, -455.0)
	world.box(self, Vector3(40.0, 0.45, 30.0), bpad, Palette.TIMBER.darkened(0.08))
	world.box(self, Vector3(34.0, 0.14, 24.0), bpad + Vector3(0, 0.28, 0), LIME.darkened(0.28))
	for sx in [-17.0, 17.0]:
		for sz in [-12.0, 12.0]:
			world.barrel(self, 0.18, 0.24, 3.4, bpad + Vector3(float(sx), 1.9, float(sz)), IRON, 6)
			world.box(self, Vector3(0.68, 0.74, 0.68), bpad + Vector3(float(sx), 3.9, float(sz)), Palette.LANTERN, true)
	building(bpad + Vector3(-18.0, 0.2, -16.0), Vector3(9.5, 4.8, 7.5), LIME, COPPER)
	world.box(self, Vector3(2.8, 1.4, 0.16), bpad + Vector3(-18.0, 2.7, -12.15), Palette.LANTERN, true)

	# --- D. CALDERA MOUTH LIGHTHOUSE on flat SW Mouth Headland Mesa (y = 100.2 m) ---
	var lh := Vector3(818.0, 100.2, -72.0)
	world.barrel(self, 2.6, 4.1, 24.0, lh + Vector3(0, 12.0, 0), Palette.SAIL, 12)
	world.barrel(self, 3.2, 3.5, 4.5, lh + Vector3(0, 10.0, 0), Palette.VERMILION, 12)
	world.barrel(self, 2.8, 3.0, 4.2, lh + Vector3(0, 18.0, 0), Palette.VERMILION, 12)
	world.barrel(self, 3.4, 3.4, 1.2, lh + Vector3(0, 24.2, 0), IRON, 12)
	world.barrel(self, 2.1, 0.4, 3.2, lh + Vector3(0, 29.2, 0), BRICK, 12)
	mouth_beacon = Node3D.new()
	mouth_beacon.position = lh + Vector3(0, 26.2, 0)
	add_child(mouth_beacon)
	world.box(mouth_beacon, Vector3(2.6, 2.4, 2.6), Vector3.ZERO, Palette.LANTERN, true)
	building(lh + Vector3(-12.0, 0.2, -6.0), Vector3(11.0, 5.2, 8.5), LIME, BRICK)
	world.box(self, Vector3(3.4, 1.5, 0.16), lh + Vector3(-12.0, 3.0, -1.65), Palette.LANTERN, true)
	var lh_sign: Label3D = world.place_sign(lh + Vector3(0.0, 34.0, 0.0), "KILN MOUTH LIGHTHOUSE")
	lh_sign.pixel_size = 0.032

	# --- E. EAST HIGHLAND WEATHER STATION & SIGNAL OUTPOST (flat East Highland Mesa, y = 162.2 m) ---
	var eh := Vector3(1445.0, 162.2, -295.0)
	world.box(self, Vector3(34.0, 0.75, 28.0), eh, LIME.darkened(0.24))
	building(eh + Vector3(4.0, 0.4, 0.0), Vector3(13.0, 6.2, 10.0), LIME, COPPER)
	world.box(self, Vector3(0.2, 1.8, 4.6), eh + Vector3(-2.6, 3.6, 0.0), Palette.LANTERN, true)
	world.barrel(self, 1.2, 2.2, 14.0, eh + Vector3(-11.0, 7.2, -8.0), LIME, 10)
	world.barrel(self, 1.4, 0.3, 2.4, eh + Vector3(-11.0, 15.0, -8.0), BRICK, 10)
	var eh_rotor := Node3D.new()
	eh_rotor.position = eh + Vector3(-13.0, 12.2, -8.0)
	eh_rotor.rotation.y = -PI * 0.5
	add_child(eh_rotor)
	for bi in 4:
		var blade: MeshInstance3D = world.box(eh_rotor, Vector3(1.0, 6.8, 0.14), Vector3.ZERO, Palette.SAIL)
		blade.rotation.z = float(bi) * PI * 0.5
		blade.position = Vector3(-sin(blade.rotation.z), cos(blade.rotation.z), 0.0) * 3.5
	crown_rotors.append(eh_rotor)

func make_shift_dock() -> void:
	add_child(shift_dock)
	shift_dock.add_child(covered_lenses)
	var berth := Region.KILN_COVERED
	for x in [-10.0, 10.0]:
		for z in [-11.0, 10.0]:
			var upright := berth + Vector3(x, 3.8, z)
			block(upright, Vector3(0.9, 9.2, 0.9), IRON)
			world.box(covered_lenses, Vector3(0.54, 0.82, 0.58), upright + Vector3.UP * 0.8, Palette.LANTERN, true)
	for side in [-1.0, 1.0]:
		var roof: MeshInstance3D = world.box(shift_dock, Vector3(12.2, 0.46, 24), berth + Vector3(side * 5.4, 8.3, 0), SLATE)
		roof.rotation.z = side * -0.17
		Contact.mark_box(roof)
	var deck: Label3D = world.place_sign(berth + Vector3(0, 9.3, 13.2), "ADA’S COVERED SLIP")
	deck.reparent(shift_dock, true)
	deck.pixel_size = 0.029
	var light := OmniLight3D.new()
	shift_dock.add_child(light)
	light.position = berth + Vector3.UP * 6.0
	light.light_color = Palette.LANTERN
	light.omni_range = 17.0
	light.light_energy = 1.3

func puff() -> Sprite3D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.40), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = fade
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 0.3
	sprite.modulate = Color("#dccfbc")
	add_child(sprite)
	return sprite

func rise(clouds: Array[Sprite3D], origin: Vector3, clock: float, width: float) -> void:
	for i in clouds.size():
		var phase := fposmod(clock * 0.31 + i * 1.00, float(clouds.size()))
		clouds[i].position = origin + Vector3(-phase * width * 0.45, phase * width, sin(phase) * width * 0.32)
		clouds[i].scale = Vector3.ONE * (0.6 + width * 0.17 + 0.18 * phase)
		clouds[i].modulate.a = (1.0 - phase / clouds.size()) * 0.75

## Kiln Bay is a restored, living NPC hub in the harbour-builder pivot: boiler lit, hoist working,
## Mara's ferry alongside the lantern walkway. Animation is ambient and driven only by the world clock.
static func south_open(clock: float) -> bool:
	var hour := fposmod(SkyClock.DAWN_HOUR + clock * 24.0 / SkyClock.DAY_SECONDS, 24.0)
	return hour >= 7.0 and hour < 18.0 and fposmod(clock, 90.0) < 60.0

func sync(clock: float) -> void:
	if _s5_state_driven:
		return
	sync_kiln_state(clock, true, 4, false, 4, "delivered", KilnLayout.CASTING_START_POS, Vector3.ZERO)

func _build_sprint05_kiln_works() -> void:
	## Sprint 05 · Walkable Dock-to-Quay ramp, diagonal lit Ore Incline & counterbalanced skips,
	## marked 0..4 Ore Bins, Upwind Bathhouse & Tea Street terrace + condensate pipe,
	## anchored Kiln Fuel Hulk + copper still & sealed drum stacks, and physical Lost Feed-Pump Casting!
	s5_root.name = "KilnSprint05Works"
	add_child(s5_root)

	# 1. Walkable Timber Ramp connecting Lower Dock Apron (2.10m) <-> Engine Quay (4.30m)
	var r_len := Vector2(8.0, KilnLayout.QUAY_Y - KilnLayout.DOCK_Y).length()
	var r_ang := atan2(KilnLayout.QUAY_Y - KilnLayout.DOCK_Y, 8.0)
	var ramp: MeshInstance3D = world.box(s5_root, Vector3(5.2, 0.30, r_len), Vector3(1168.5, (KilnLayout.DOCK_Y + KilnLayout.QUAY_Y) * 0.5 - 0.14, -284.0), Palette.TIMBER)
	ramp.rotation.x = r_ang
	for rx in [1166.0, 1171.0]:
		var rail: MeshInstance3D = world.box(s5_root, Vector3(0.14, 0.14, r_len), Vector3(rx, (KilnLayout.DOCK_Y + KilnLayout.QUAY_Y) * 0.5 + 0.92, -284.0), IRON)
		rail.rotation.x = r_ang

	# 2. Diagonal Ore Incline Trestle + 2 Counterbalanced Lit Ore Skips (ORE_INCLINE_BOT -> ORE_INCLINE_TOP)
	var inc_a := KilnLayout.ORE_INCLINE_BOT
	var inc_b := KilnLayout.ORE_INCLINE_TOP
	var inc_vec := inc_b - inc_a
	var inc_len := inc_vec.length()
	var inc_mid := inc_a.lerp(inc_b, 0.5)
	var track_root := Node3D.new()
	track_root.position = inc_mid
	s5_root.add_child(track_root)
	track_root.look_at(inc_b, Vector3.UP)
	for rx in [-1.35, 1.35]:
		world.box(track_root, Vector3(0.28, 0.32, inc_len), Vector3(rx, 0.0, 0.0), IRON)
		world.box(track_root, Vector3(0.42, 0.52, inc_len), Vector3(rx, -0.45, 0.0), Palette.TIMBER)
	for ti in 10:
		var zt := lerpf(-inc_len * 0.45, inc_len * 0.45, float(ti) / 9.0)
		world.box(track_root, Vector3(3.6, 0.24, 0.45), Vector3(0.0, -0.35, zt), Palette.TIMBER)
	# Overhead incline haul drum & trestle headframe at top bench
	world.box(s5_root, Vector3(5.6, 4.8, 4.8), inc_b + Vector3(0.0, 2.2, 0.0), IRON)
	world.barrel(s5_root, 1.15, 1.15, 3.6, inc_b + Vector3(0.0, 2.6, 0.0), COPPER, 12).rotation.z = PI * 0.5
	incline_skips.clear()
	incline_skip_lamps.clear()
	incline_skip_beacons.clear()
	for si in 2:
		var sk := Node3D.new()
		sk.position = inc_a.lerp(inc_b, 0.15 + float(si) * 0.55) + Vector3(0.0, 0.45, 0.0)
		sk.scale = Vector3.ONE * 1.95
		s5_root.add_child(sk)
		sk.look_at(inc_b + Vector3(0.0, 0.45, 0.0), Vector3.UP)
		var sk_glb := KitVisuals.build_hero_prop("kiln_ore_incline_skip")
		if sk_glb != null:
			sk.add_child(sk_glb)
		else:
			world.box(sk, Vector3(2.2, 1.6, 3.2), Vector3(0.0, 0.9, 0.0), IRON)
		var beacon_b: MeshInstance3D = world.box(sk, Vector3(1.85, 1.65, 1.85), Vector3(0.0, 2.35, -1.2), Palette.LANTERN, true)
		var sl := OmniLight3D.new()
		sl.light_color = Palette.LANTERN
		sl.light_energy = 3.8
		sl.omni_range = 34.0
		sl.position = Vector3(0.0, 2.4, -1.5)
		sk.add_child(sl)
		incline_skips.append(sk)
		incline_skip_lamps.append(sl)
		incline_skip_beacons.append(beacon_b)

	# 3. Marked Ore Bins Pad at Ada's Engine Quay (4 physical ore heaps mapped 1:1 to ore_bins 0..4!)
	var bins_p := KilnLayout.ORE_BINS_POS
	world.box(s5_root, Vector3(11.6, 0.36, 4.2), bins_p + Vector3(0.0, 0.18, 0.0), Palette.TIMBER)
	ore_bin_heaps.clear()
	for bi in 4:
		var bx := -4.05 + float(bi) * 2.7
		world.box(s5_root, Vector3(2.3, 0.92, 3.2), bins_p + Vector3(bx, 0.62, 0.0), IRON)
		var heap: MeshInstance3D = world.box(s5_root, Vector3(1.85, 0.95, 2.55), bins_p + Vector3(bx, 1.15, 0.0), Color("#4a3734"))
		ore_bin_heaps.append(heap)
	ore_bins_sign = world.place_sign(bins_p + Vector3(-1.2, 2.05, 1.9), "ORE BINS · 2/4")
	ore_bins_sign.pixel_size = 0.0115
	# Warm quay lantern lighting the Ore Bins & Stone Quay Apron at dusk/night (keeps Quiet vs Repaired works contrast sharp!)
	world.barrel(s5_root, 0.11, 0.14, 3.6, bins_p + Vector3(-6.2, 1.8, 2.2), IRON, 6)
	world.box(s5_root, Vector3(0.38, 0.44, 0.38), bins_p + Vector3(-6.2, 3.7, 2.2), Palette.LANTERN, true)
	var quay_lamp := OmniLight3D.new()
	quay_lamp.light_color = Palette.LANTERN
	quay_lamp.light_energy = 1.65
	quay_lamp.omni_range = 19.0
	quay_lamp.position = bins_p + Vector3(-5.8, 3.8, 2.8)
	s5_root.add_child(quay_lamp)

	# 4. Upwind Shift Housing, Bathhouse & Tea Street Terrace (y = 10.00m) + Grounded Condensate Pipe & Continuous Bathhouse Steam
	var tea := Vector3(1221.0, KilnLayout.TOWN_Y, -310.3)
	world.box(s5_root, Vector3(11.8, 0.22, 3.4), tea + Vector3(0.0, 3.55, 1.8), BRICK).rotation.x = 0.22
	for tx in [-5.2, -1.7, 1.7, 5.2]:
		world.barrel(s5_root, 0.10, 0.12, 3.4, tea + Vector3(tx, 1.7, 3.1), Palette.TIMBER, 8)
		world.box(s5_root, Vector3(0.38, 0.48, 0.38), tea + Vector3(tx, 3.15, 3.1), Palette.LANTERN, true)
	var tea_glow := OmniLight3D.new()
	tea_glow.light_color = Palette.LANTERN
	tea_glow.light_energy = 1.85
	tea_glow.omni_range = 17.5
	tea_glow.position = tea + Vector3(0.0, 3.2, 3.2)
	s5_root.add_child(tea_glow)
	# Warm lantern at Exterior Stair Top Landing lighting the Tea Street Promenade at dusk/night!
	world.barrel(s5_root, 0.11, 0.14, 3.4, KilnLayout.STAIR_TOP_POS + Vector3(-1.4, 1.7, 1.2), IRON, 6)
	world.box(s5_root, Vector3(0.38, 0.42, 0.38), KilnLayout.STAIR_TOP_POS + Vector3(-1.4, 3.5, 1.2), Palette.LANTERN, true)
	var stair_lamp := OmniLight3D.new()
	stair_lamp.light_color = Palette.LANTERN
	stair_lamp.light_energy = 1.45
	stair_lamp.omni_range = 16.5
	stair_lamp.position = KilnLayout.STAIR_TOP_POS + Vector3(-1.0, 3.5, 1.6)
	s5_root.add_child(stair_lamp)
	var tea_sign: Label3D = world.place_sign(tea + Vector3(-1.6, 4.85, 3.2), "SHIFT BATHS & TEA STREET")
	tea_sign.pixel_size = 0.011
	# Bathhouse brick chimney anchored cleanly to Shift House i=0 roof + grounded vertical copper condensate pipe on Ada's east wall
	var bp := KilnLayout.BATHHOUSE_POS
	world.barrel(s5_root, 0.65, 0.92, 6.4, bp + Vector3(0.0, 3.2, 2.5), BRICK.darkened(0.18), 10)
	world.barrel(s5_root, 0.20, 0.20, 6.8, Vector3(1198.8, KilnLayout.QUAY_Y + 3.4, -295.0), COPPER, 8)
	world.barrel(s5_root, 1.35, 1.35, 3.2, Vector3(1198.8, KilnLayout.QUAY_Y + 1.6, -293.4), COPPER, 12)
	bathhouse_steam.clear()
	for _bsi in 4:
		var bs_p: Sprite3D = puff()
		bs_p.pixel_size = 0.14
		bathhouse_steam.append(bs_p)

	# 5. Anchored Kiln Fuel Hulk & Copper Bitumen-Shale Retort (FUEL_HULK_POS = (1092, 0.9, -291))
	var hp := KilnLayout.FUEL_HULK_POS
	var h_root := Node3D.new()
	h_root.position = hp
	s5_root.add_child(h_root)
	block(hp + Vector3(0.0, -0.35, 0.0), Vector3(14.0, 1.8, 7.6), SOOT)
	world.box(h_root, Vector3(14.4, 0.32, 7.8), Vector3(0.0, 0.72, 0.0), Palette.TIMBER)
	var still_glb := KitVisuals.build_hero_prop("kiln_fuel_hulk_still")
	if still_glb != null:
		still_glb.position = Vector3(-1.8, 0.88, 0.0)
		h_root.add_child(still_glb)
	hulk_drums.clear()
	for di in 8:
		var drow := di / 4
		var dcol := di % 4
		var dm: MeshInstance3D = world.barrel(h_root, 0.36, 0.36, 1.05, Vector3(2.8 + float(dcol) * 0.95, 1.42, -1.2 + float(drow) * 2.1), Palette.VERMILION, 10)
		hulk_drums.append(dm)
	fuel_hulk_sign = world.place_sign(hp + Vector3(0.0, 7.2, 0.0), "KILN FUEL HULK · 2 DRUMS")
	fuel_hulk_sign.pixel_size = 0.024
	still_steam.clear()
	for _ssi in 3:
		still_steam.append(puff())

	# 6. Physical Lost Feed-Pump Casting (roadstead recovery actor) + Dynamic Tow Rope + Installed Pump inside Works
	casting_node = Node3D.new()
	casting_node.name = "KilnLostFeedPumpCasting"
	casting_node.position = KilnLayout.CASTING_START_POS
	s5_root.add_child(casting_node)
	var cast_glb := KitVisuals.build_hero_prop("kiln_feed_pump_casting")
	if cast_glb != null:
		casting_node.add_child(cast_glb)
	else:
		world.box(casting_node, Vector3(3.4, 1.6, 2.4), Vector3(0.0, 0.8, 0.0), COPPER)
	var c_omni := OmniLight3D.new()
	c_omni.light_color = Palette.LANTERN
	c_omni.light_energy = 2.0
	c_omni.omni_range = 16.0
	c_omni.position = Vector3(1.5, 2.6, 0.0)
	casting_node.add_child(c_omni)
	casting_sign = world.place_sign(KilnLayout.CASTING_START_POS + Vector3(0.0, 4.6, 0.0), "LOST FEED-PUMP CASTING [Shift/F TOW]")
	casting_sign.pixel_size = 0.025

	# Installed feed-pump casting bolted into Ada's open Engine Quay apron once repaired!
	installed_pump_node = Node3D.new()
	installed_pump_node.position = Vector3(1176.5, KilnLayout.QUAY_Y, -289.2)
	installed_pump_node.scale = Vector3.ONE * 0.88
	installed_pump_node.visible = false
	s5_root.add_child(installed_pump_node)
	var inst_glb := KitVisuals.build_hero_prop("kiln_feed_pump_casting")
	if inst_glb != null:
		installed_pump_node.add_child(inst_glb)

	# Dynamic taut brass-and-hemp tow cable visible whenever towing the casting!
	var rope_m := CylinderMesh.new()
	rope_m.top_radius = 0.09
	rope_m.bottom_radius = 0.09
	rope_m.height = 1.0
	rope_m.radial_segments = 6
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color("#d89e48")
	rope_mat.roughness = 0.65
	tow_rope_mesh = MeshInstance3D.new()
	tow_rope_mesh.mesh = rope_m
	tow_rope_mesh.material_override = rope_mat
	tow_rope_mesh.visible = false
	s5_root.add_child(tow_rope_mesh)

func sync_kiln_state(clock: float, pump_repaired: bool, ore_bins: int, fuel_divert: bool, fuel_hulk_drums: int, casting_state: String, casting_pos: Vector3, tow_anchor_pos: Vector3) -> void:
	## Pure read-only visual consumer of committed Kiln Bay save state.
	_s5_state_driven = true
	high_beacon.visible = true
	mast_hawsers.visible = false
	covered_lenses.visible = true
	var hour := fposmod(6.6 + clock / 20.0, 24.0)
	night_lights.visible = hour >= 18.2 or hour < 6.4
	lashings_crew.position = Vector3(1047 + 5.5 * sin(clock * 0.53), 1.91, -328.4)
	lashings_crew.rotation.y = PI / 2.0 if cos(clock * 0.53) > 0.0 else -PI / 2.0
	for fitting in shift_dock.get_children():
		if fitting is OmniLight3D or fitting is Label3D:
			fitting.visible = true
	var label := "SOUTH SHOULDER · OPEN" if south_open(clock) else "SOUTH SHOULDER · USE WEST LIGHTS"
	if shoulder_board.text != label:
		shoulder_board.text = label
		var color := Palette.LANTERN if south_open(clock) else Palette.VERMILION
		for lens in shoulder_lenses:
			lens.material_override = world.mat(color, true)
	cradle.visible = false
	var running := pump_repaired
	var ferry_called := running
	var ferry_prog := 1.0 if running else 0.0
	if crane_block != null:
		var crane_working := running
		var payout := 0.5 - 0.5 * cos(TAU * fposmod(clock + 2.0, 11.0) / 11.0) if crane_working else 0.0
		var hoist := Region.KILN_SLIP + Vector3(-7, 8.1 - 2.1 * payout, -7.4)
		var crane_head := Region.KILN_SLIP + Vector3(-7, 16.4, -7.4)
		crane_block.position = hoist
		crane_cable.position = crane_head.lerp(hoist, 0.5)
		crane_cable.scale.y = crane_head.y - hoist.y
	lit_windows.visible = running
	ready_sign.visible = true
	ready_sign.text = "ADA’S WORKS · LIVE (4 ORE/SHIFT)" if running else "ADA’S WORKS · PUMP DOWN (QUIET SHIFT)"
	wheel.rotation.z = clock * 1.14 if running else 0.0
	for ri in crown_rotors.size():
		crown_rotors[ri].rotation.z = clock * (0.48 + float(ri) * 0.07)
	if airfield_beacon != null:
		airfield_beacon.rotation.y = clock * 1.35
	if crown_lift_car != null:
		var lift_a_s := KilnLayout.CROWN_LIFT_TOP + Vector3(0.0, 2.2, 1.85)
		var lift_b_s := KilnLayout.CROWN_LIFT_BOT + Vector3(0.0, 2.5, -1.6)
		crown_lift_car.position = lift_b_s.lerp(lift_a_s, 0.5 - 0.5 * cos(clock * 0.24))
	if mouth_beacon != null:
		mouth_beacon.rotation.y = clock * 1.10
	mechanic.position = Region.KILN_SLIP + Vector3(10 + (3.2 * sin(clock * 0.76) if running else 0.0), 1.2, -20.0)
	mechanic.rotation.y = 1.50 if cos(clock * 0.76) > 0.0 else -1.50
	tender_lamps.visible = running
	var f := fposmod(maxf(clock, 0.0), 46.0)
	var leg := smoothstep(6.0, 19.0, f) * (1.0 - smoothstep(24.0, 41.0, f)) if running else 0.0
	tender.position = Region.KILN_TENDER + Vector3(57 * leg, sin(clock * 2.9) * 0.10, 31 * leg)
	tender.rotation.y = 0.48 if f < 23.0 or f > 43.0 else PI + 0.48
	sync_ferry(clock, true, ferry_called, ferry_prog)
	rise(vent_steam, Region.KILN_VENT + Vector3.UP * 14.0, clock, 13.0)
	# Quiet shift leaves ONLY gentle bathhouse steam; repaired works fires boiler stack + lit diagonal ore skips!
	for bs in bathhouse_steam:
		bs.visible = true
	rise(bathhouse_steam, KilnLayout.BATHHOUSE_STEAM_POS, clock * 0.72, 2.2)
	for steam in exhaust:
		steam.visible = running
	if running:
		rise(exhaust, Region.KILN_SLIP + Vector3(45.1, 24.8, -41.1), clock * 1.15, 7.8)
	# Diagonal ore incline skips travel smoothly up & down when pump is running, parked dark when quiet!
	for si in incline_skips.size():
		var phase := 0.5 - 0.5 * cos(clock * 0.28 + float(si) * PI) if running else (0.08 if si == 0 else 0.35)
		var sp := KilnLayout.ORE_INCLINE_BOT.lerp(KilnLayout.ORE_INCLINE_TOP, phase) + Vector3(0.0, 0.45, 0.0)
		incline_skips[si].position = sp
		if si < incline_skip_lamps.size():
			incline_skip_lamps[si].visible = running
		if si < incline_skip_beacons.size():
			incline_skip_beacons[si].visible = running
	# Ore bin heaps (0..4) & Fuel Hulk drums + still steam
	for bi in ore_bin_heaps.size():
		ore_bin_heaps[bi].visible = (bi < ore_bins)
	if ore_bins_sign != null:
		ore_bins_sign.text = "ORE BINS · %d/4%s" % [ore_bins, " (RETORT ON)" if fuel_divert else ""]
	for di in hulk_drums.size():
		hulk_drums[di].visible = (di < fuel_hulk_drums)
	if fuel_hulk_sign != null:
		fuel_hulk_sign.text = "KILN FUEL HULK · %d DRUMS%s" % [fuel_hulk_drums, " · RETORT LIVE" if fuel_divert else ""]
	for ss in still_steam:
		ss.visible = fuel_divert
	if fuel_divert:
		rise(still_steam, KilnLayout.FUEL_HULK_POS + Vector3(-1.8, 5.8, 0.0), clock * 0.9, 2.0)
	# Physical Lost Feed-Pump Casting & live tow rope!
	var cast_vis := casting_state in ["floating", "towed"]
	if casting_node != null:
		casting_node.visible = cast_vis
		if cast_vis:
			var sw := OceanSwell.sample(Vector2(casting_pos.x, casting_pos.z), clock)
			casting_node.position = Vector3(casting_pos.x, 0.9 + float(sw["height"]) * 0.55, casting_pos.z)
			if casting_state == "towed" and tow_anchor_pos != Vector3.ZERO:
				var to_v := tow_anchor_pos - casting_node.position
				if Vector2(to_v.x, to_v.z).length() > 0.5:
					casting_node.rotation.y = atan2(-to_v.z, to_v.x)
	if casting_sign != null:
		casting_sign.visible = cast_vis
		if cast_vis:
			casting_sign.position = casting_node.position + Vector3(0.0, 4.4, 0.0)
			casting_sign.text = "TOWING FEED-PUMP -> ADA'S QUAY [Shift Release]" if casting_state == "towed" else "LOST FEED-PUMP CASTING [Shift/F TOW]"
	if installed_pump_node != null:
		installed_pump_node.visible = running
	if tow_rope_mesh != null:
		var show_rope := (casting_state == "towed" and tow_anchor_pos != Vector3.ZERO and casting_node != null)
		tow_rope_mesh.visible = show_rope
		if show_rope:
			var p0 := tow_anchor_pos + Vector3(0.0, 0.65, 0.0)
			var p1 := casting_node.position + Vector3(0.0, 0.9, 0.0)
			var dv := p1 - p0
			var dlen := dv.length()
			if dlen > 0.25:
				tow_rope_mesh.position = p0.lerp(p1, 0.5)
				tow_rope_mesh.scale = Vector3(1.0, dlen, 1.0)
				var up_dir := dv / dlen
				var side_v := up_dir.cross(Vector3.UP)
				if side_v.length_squared() < 0.001:
					side_v = Vector3.RIGHT
				else:
					side_v = side_v.normalized()
				var fwd_v := side_v.cross(up_dir).normalized()
				tow_rope_mesh.basis = Basis(side_v, up_dir, fwd_v)
	shift_audio(clock, running, running, false)

func sync_ferry(clock: float, running: bool, ferry_called: bool, prog: float) -> void:
	ferry_vessel.visible = running
	ferry_sign.visible = running
	ferry_walkway_lights.visible = running and ferry_called
	walkway_sign.visible = running and ferry_called
	if not running:
		for member in ferry_crew:
			member.hide()
		for p in ferry_smoke:
			p.hide()
		return
	var bob := sin(clock * 2.1) * 0.11
	var roll_bob := sin(clock * 1.45) * 0.025
	var move_t := smoothstep(0.12, 0.82, prog)
	var span := ferry_path.get_baked_length()
	var dist := move_t * span
	var pos := ferry_path.sample_baked(dist)
	var ahead := ferry_path.sample_baked(minf(dist + 6.0, span))
	var astern := ferry_path.sample_baked(maxf(dist - 6.0, 0.0))
	var dir := (ahead - astern).normalized()
	# Ferry model bow points toward -Z; when facing east (+X), rotation.y = -PI/2 puts port side (-X) facing north (-Z) toward the walkway!
	var yaw := atan2(-dir.x, -dir.z) if dir.length_squared() > 0.01 else (-PI * 0.5)
	if move_t >= 0.995:
		yaw = -PI * 0.5
	ferry_vessel.position = pos + Vector3(0.0, bob, 0.0)
	ferry_vessel.rotation = Vector3(0.0, yaw, roll_bob)
	# Gangplank starts stowed upright (rotation.z = -1.35 rad) and lowers flat onto the walkway at 0.82..0.90.
	var plank_down := smoothstep(0.82, 0.90, prog)
	ferry_gangplank.rotation.z = lerpf(-1.32, -0.05, plank_down)
	# Funnel smoke rises continuously while holding or steaming, gentler once moored.
	var funnel_world := ferry_vessel.to_global(Vector3(0, 6.5, 1.85))
	for p in ferry_smoke:
		p.visible = true
	rise(ferry_smoke, funnel_world, clock * (1.25 if (ferry_called and prog < 0.85) else 0.72), 2.6 if prog < 0.85 else 1.7)
	ferry_sign.position = ferry_vessel.position + Vector3(0, 10.2, 0)
	if not ferry_called:
		ferry_sign.text = "CINDER BELL · HOLDING OUTSIDE"
	elif prog < 0.96:
		ferry_sign.text = "CINDER BELL · STEAMING IN"
	else:
		ferry_sign.text = "CINDER BELL · KILN FERRY"
	# Passengers & Mara step down the gangplank onto the lit walkway as prog passes 0.86..1.0.
	var walkway_y := FERRY_WALKWAY.y + 0.96
	var embark_start := FERRY_BERTH + Vector3(-0.8, 1.05, -2.6)
	var walkway_spots := [
		FERRY_WALKWAY + Vector3(-0.6, 0.96, 1.70),
		FERRY_WALKWAY + Vector3(-3.8, 0.96, 1.45),
		FERRY_WALKWAY + Vector3(2.8, 0.96, 1.65),
		FERRY_WALKWAY + Vector3(6.2, 0.96, 1.35),
	]
	for i in ferry_crew.size():
		var member := ferry_crew[i]
		var step_start := 0.85 + float(i) * 0.025
		if not ferry_called or prog < step_start:
			member.hide()
			continue
		member.show()
		var walk_t := smoothstep(step_start, minf(1.0, step_start + 0.075), prog)
		var spot: Vector3 = walkway_spots[i]
		if walk_t < 1.0:
			member.position = embark_start.lerp(spot, walk_t)
			member.position.y = lerpf(embark_start.y, walkway_y, walk_t)
			member.rotation.y = atan2(spot.x - embark_start.x, spot.z - embark_start.z)
		else:
			var sway := sin(clock * (0.65 + float(i) * 0.19) + float(i) * 1.4) * 0.85
			member.position = spot + Vector3(sway, 0.0, 0.0)
			member.rotation.y = sin(clock * 0.45 + float(i)) * 0.35

func port_sound(id: String, at: Vector3, reach: float) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = world.audio_cues.cues[id].stream
	sound.position = at
	sound.unit_size = 16.0
	sound.max_distance = reach
	add_child(sound)
	return sound

func shift_audio(clock: float, running: bool, commissioned: bool, waking_hoist := false) -> void:
	if boiler_audio == null:
		if not world.audio_cues.cues.has("kiln_boiler"):
			return
		boiler_audio = port_sound("kiln_boiler", Region.KILN_SLIP + Vector3(29, 6, -22), 160.0)
		vent_audio = port_sound("kiln_vent", Region.KILN_SLIP + Vector3(45, 23, -41), 175.0)
		crane_audio = port_sound("kiln_crane", Region.KILN_COVERED + Vector3(7, 4, -10), 85.0)
	var nearby: bool = world.focus_pos().distance_to(Region.KILN_SLIP) < 190.0
	if running and nearby and not boiler_audio.playing:
		boiler_audio.play()
	elif (not nearby or not running) and boiler_audio.playing:
		boiler_audio.stop()
	var vent_cycle := floori(clock / 7.0)
	if vent_cycle != last_vent:
		if running and nearby:
			vent_audio.play()
		last_vent = vent_cycle
	var crane_cycle := floori((clock + 2.0) / 11.0)
	if crane_cycle != last_crane:
		if (waking_hoist or (commissioned and night_lights.visible)) and nearby:
			crane_audio.play()
		last_crane = crane_cycle
