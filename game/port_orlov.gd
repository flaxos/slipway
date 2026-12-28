extends "res://game/terrain/archipelago.gd"
## Port Orlov: Brass Charter vertical citadel on the NW rim.
## Features a sea-level fortified cave slipway, animated twin-track steam funicular,
## terracotta Crown refinery plateau, Slipway Truce buoys, and Cormorant high mast.

const Region = preload("res://game/region.gd")

const IRON := Color("#354446")
const OCHRE := Color("#c68c3e")
const BRICK := Color("#a85c42")
const SLATE := Color("#465961")
const CREAM := Color("#ede3cc")
const COPPER := Color("#9c6848")
const SOOT := Color("#3e4849")

var world
var _rock_mat: ShaderMaterial
var _masonry_mat: ShaderMaterial
var _crags: Array[ArrayMesh] = []
var car_a := Node3D.new()
var car_b := Node3D.new()
var funicular_wheel := Node3D.new()
var mast_hawsers := Node3D.new()
var high_beacon: MeshInstance3D
var orlov_rotors: Array[Node3D] = []
var orlov_af_beacon: Node3D
var refinery_steam: Array[Sprite3D] = []
var funicular_start := Vector3.ZERO
var funicular_top := Vector3.ZERO
var orlov_awnings: Array[Node3D] = []
var orlov_exchange_sign: Label3D

func _crag(parent: Node3D, idx: int, pos: Vector3, scale_v: Vector3, rot_v := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _crags[posmod(idx, _crags.size())]
	mi.position = pos
	mi.scale = scale_v
	mi.rotation = rot_v
	mi.material_override = _rock_mat
	parent.add_child(mi)
	return mi

func _ready() -> void:
	world = get_parent()
	_rock_mat = shared_rock_material()
	_masonry_mat = shared_masonry_material()
	_crags = shared_crag_meshes()
	var slip := Region.ORLOV_SLIP
	# Monumental interlocking earth-and-basalt mesas framing Port Orlov's sea cave,
	# terraced Crown citadel, and flat NW hilltop airfield (y = 126.0 m), leaving SE basin open.
	for spec in [
		# [name, center, radii, height, phase, sides, layers, plateau_ratio, shelf_t, nook_angle, nook_depth]
		["Orlov Citadel Mesa", slip + Vector3(-12, -10, -118), Vector2(88, 66), 98.0, 1.4, 48, 22, 0.78, 0.36, PI * 0.50, 0.22],
		["Orlov NW Airfield Mesa", slip + Vector3(-115, -10, -75), Vector2(92, 74), 136.0, 3.1, 52, 22, 0.80, 0.34, -999.0, 0.0],
		["Orlov West Promontory", slip + Vector3(-152, -8, 35), Vector2(64, 54), 96.0, 5.2, 40, 18, 0.68, 0.36, -999.0, 0.0],
		["Orlov East Bastion Mesa", slip + Vector3(88, -9, -110), Vector2(72, 60), 132.0, 2.3, 44, 20, 0.72, 0.36, -999.0, 0.0],
		["Orlov East Headland", slip + Vector3(138, -7, -62), Vector2(52, 44), 86.0, 4.4, 36, 16, 0.64, 0.38, -999.0, 0.0],
		["Orlov North Highland", slip + Vector3(-75, -12, -182), Vector2(98, 80), 174.0, 0.9, 44, 20, 0.70, 0.38, -999.0, 0.0],
		["Orlov NE Highland", slip + Vector3(48, -11, -182), Vector2(94, 78), 164.0, 3.8, 44, 20, 0.70, 0.38, -999.0, 0.0],
	]:
		mesa_landform(spec[0], spec[1], spec[2], spec[3], spec[4], spec[5], spec[6], spec[7], spec[8], spec[9], spec[10]).material_override = _rock_mat

	make_sea_cave_slip()
	make_funicular()
	make_crown_citadel_and_mast()
	make_truce_buoys()

	for i in 5:
		refinery_steam.append(puff())

	world.place_sign(slip + Vector3(-18.0, 14.5, -24.0), "PORT ORLOV · SEA CAVE")
	world.place_sign(Region.ORLOV_MAST + Vector3(0.0, 11.0, 0.0), "ORLOV CROWN MAST")
	_build_orlov_market_awnings()

func block(at: Vector3, size: Vector3, tint: Color) -> void:
	world.box(self, size, at, tint)
	var shape := BoxShape3D.new()
	shape.size = size
	Contact.solid(self, shape, at)

func make_sea_cave_slip() -> void:
	var slip := Region.ORLOV_SLIP
	# Twin masonry & iron cave portal piers embedded into sculpted volcanic crag shoulders
	var lp: MeshInstance3D = world.box(self, Vector3(16, 19.0, 18), slip + Vector3(-26, 7.5, -38), SOOT)
	lp.material_override = _masonry_mat
	var rp: MeshInstance3D = world.box(self, Vector3(16, 19.0, 18), slip + Vector3(6, 7.5, -38), SOOT)
	rp.material_override = _masonry_mat
	for px in [-26.0, 6.0]:
		var sbox := BoxShape3D.new()
		sbox.size = Vector3(16, 19.0, 18)
		Contact.solid(self, sbox, slip + Vector3(float(px), 7.5, -38))
	# Sculpted volcanic rock crag shoulders blending the fortified sea-cave portal into the cliff mass
	for c_spec in [
		[0, slip + Vector3(-39, 9.0, -40), Vector3(13.0, 15.0, 14.0), Vector3(0.0, 0.4, 0.1)],
		[1, slip + Vector3(19, 9.5, -40), Vector3(13.5, 16.0, 14.0), Vector3(0.0, 2.2, -0.1)],
		[2, slip + Vector3(-28, 25.0, -46), Vector3(14.0, 11.0, 15.0), Vector3(0.1, 1.1, 0.0)],
		[3, slip + Vector3(8, 25.5, -46), Vector3(14.5, 11.5, 15.0), Vector3(-0.08, 3.0, 0.0)],
	]:
		_crag(self, c_spec[0], c_spec[1], c_spec[2], c_spec[3])
	# Heavy riveted iron arch lintel, stepped Brass Charter cornice & warm terracotta gatehouse
	world.box(self, Vector3(48, 4.6, 16), slip + Vector3(-10, 18.8, -38), IRON)
	world.box(self, Vector3(50, 1.4, 17.6), slip + Vector3(-10, 21.6, -38), OCHRE)
	world.box(self, Vector3(36, 1.5, 17.5), slip + Vector3(-10, 16.0, -38), OCHRE)
	# Warm cream & terracotta sea-gate watchhouse crowning the portal arch
	world.box(self, Vector3(24, 6.2, 11.5), slip + Vector3(-10, 25.0, -38), CREAM)
	world.box(self, Vector3(25.8, 1.8, 13.0), slip + Vector3(-10, 28.8, -38), BRICK)
	for wx in [-6.5, 0.0, 6.5]:
		world.box(self, Vector3(3.2, 2.2, 0.45), slip + Vector3(-10.0 + wx, 25.2, -32.1), Palette.LANTERN, true)
	# Warm glowing lanterns strung beneath the cave arch
	for lx in [-6.0, 0.0, 6.0]:
		world.box(self, Vector3(0.9, 0.9, 0.9), slip + Vector3(-10.0 + lx, 14.8, -29.8), Palette.LANTERN, true)
	# Warm glowing recessed cave bay interior
	world.box(self, Vector3(15.5, 11.0, 12.0), slip + Vector3(-10, 6.0, -45), Color("#202d2f"))
	world.box(self, Vector3(11.0, 3.2, 1.2), slip + Vector3(-10, 9.5, -43.5), Palette.LANTERN, true)
	var cave_light := OmniLight3D.new()
	cave_light.light_color = Palette.LANTERN
	cave_light.light_energy = 2.8
	cave_light.omni_range = 46.0
	cave_light.position = slip + Vector3(-10, 8.5, -32)
	add_child(cave_light)

	# Western service timber quay & Factor Vance's harbourmaster shed (outside SE landing lane)
	block(slip + Vector3(-34, 0.5, -18), Vector3(14, 2.6, 26), Palette.TIMBER)
	world.box(self, Vector3(10.5, 5.4, 9.0), slip + Vector3(-35, 4.4, -22), CREAM)
	world.box(self, Vector3(11.4, 1.4, 9.8), slip + Vector3(-35, 7.6, -22), BRICK)
	world.box(self, Vector3(0.4, 2.2, 5.2), slip + Vector3(-29.6, 4.6, -22), Palette.LANTERN, true)

	# Guild-Charter naphtha loading crane & stacked burnished ochre fuel drums
	world.barrel(self, 0.65, 0.95, 10.5, slip + Vector3(-31, 6.2, -9), IRON, 8)
	var boom: MeshInstance3D = world.box(self, Vector3(9.5, 0.65, 0.65), slip + Vector3(-26.5, 11.4, -9), OCHRE)
	boom.rotation.z = 0.28
	for i in 5:
		var dpos := slip + Vector3(-33.5 + float(i % 3) * 1.45, 2.6 + float(i / 3) * 1.6, -13.5 - float(i / 3) * 0.4)
		world.barrel(self, 0.52, 0.52, 1.45, dpos, OCHRE if i % 2 == 0 else COPPER, 8)

	# Harbour approach lantern posts flanking the cave slipway
	for off in [Vector3(-24, 0, -28), Vector3(2, 0, -28), Vector3(-29, 0, -6)]:
		var p: Vector3 = slip + off
		world.barrel(self, 0.22, 0.30, 5.4, p + Vector3(0, 3.0, 0), IRON, 6)
		world.box(self, Vector3(0.85, 0.90, 0.85), p + Vector3(0, 6.1, 0), Palette.LANTERN, true)

func make_funicular() -> void:
	var slip := Region.ORLOV_SLIP
	funicular_start = slip + Vector3(16.0, 5.5, -40.0)
	funicular_top = slip + Vector3(16.0, 88.0, -76.0)
	var span := funicular_top - funicular_start
	var length := span.length()
	var mid := funicular_start.lerp(funicular_top, 0.5)
	var pitch_ang := atan2(span.y, absf(span.z))

	# Twin inclined steel funicular rails & timber trestle piers up the basalt cliff
	for rail_x in [-2.6, 2.6]:
		var rail: MeshInstance3D = world.box(self, Vector3(0.42, 0.55, length), mid + Vector3(rail_x, 0, 0), IRON)
		rail.rotation.x = pitch_ang
	for i in 6:
		var t := float(i + 1) / 7.0
		var pt := funicular_start.lerp(funicular_top, t)
		world.box(self, Vector3(7.2, 0.85, 1.2), pt + Vector3(0, -0.5, 0), Palette.TIMBER)
		world.box(self, Vector3(6.8, 1.2, 1.2), pt + Vector3(0, -1.6, -2.5), SOOT)

	# Upper funicular winding house & rotating bronze flywheel
	world.box(self, Vector3(12.0, 6.8, 9.5), funicular_top + Vector3(0, 3.2, -5.0), SLATE)
	world.box(self, Vector3(12.8, 1.4, 10.2), funicular_top + Vector3(0, 7.1, -5.0), BRICK)
	world.box(self, Vector3(5.6, 2.2, 0.4), funicular_top + Vector3(0, 3.8, -0.1), Palette.LANTERN, true)
	funicular_wheel.position = funicular_top + Vector3(0, 3.5, 0.4)
	add_child(funicular_wheel)
	var rim := TorusMesh.new()
	rim.outer_radius = 2.6
	rim.inner_radius = 2.15
	var rim_mesh: MeshInstance3D = world.mesh(funicular_wheel, rim, Vector3.ZERO, OCHRE)
	rim_mesh.rotation.x = PI * 0.5
	for spoke in 3:
		var sp: MeshInstance3D = world.box(funicular_wheel, Vector3(4.8, 0.35, 0.35), Vector3.ZERO, IRON)
		sp.rotation.z = float(spoke) * PI / 3.0

	# Two counterbalanced funicular cable cars carrying Brass Charter naphtha drums
	for idx in 2:
		var car := car_a if idx == 0 else car_b
		add_child(car)
		world.box(car, Vector3(3.6, 1.1, 4.8), Vector3(0, 0.5, 0), OCHRE)
		world.box(car, Vector3(3.8, 0.35, 5.0), Vector3(0, 1.15, 0), IRON)
		world.barrel(car, 0.65, 0.65, 1.6, Vector3(-0.85, 1.9, -0.9), COPPER, 8)
		world.barrel(car, 0.65, 0.65, 1.6, Vector3(0.85, 1.9, 0.8), BRICK, 8)
		world.box(car, Vector3(0.7, 0.7, 0.7), Vector3(0, 2.1, 2.3), Palette.LANTERN, true)

func make_crown_citadel_and_mast() -> void:
	var slip := Region.ORLOV_SLIP
	var crown_base := slip + Vector3(-12.0, 88.0, -76.0)
	# Terraced Brass Charter Crown citadel halls, grounded retaining wall & hilltop town (y = 88.0 m)
	var retainer: MeshInstance3D = world.box(self, Vector3(72, 24.0, 42), crown_base + Vector3(0, -11.5, -14), SOOT)
	retainer.material_override = _masonry_mat
	world.box(self, Vector3(74, 2.4, 44), crown_base + Vector3(0, -0.4, -14), CREAM.darkened(0.22))
	for spec in [
		[Vector3(-16, 4.8, 2), Vector3(16, 9.6, 13), CREAM, BRICK],
		[Vector3(6, 5.4, -2), Vector3(18, 10.8, 14), OCHRE, SLATE],
		[Vector3(-4, 8.2, -10), Vector3(14, 16.4, 12), CREAM, BRICK],
		[Vector3(-28, 4.2, -18), Vector3(14, 8.4, 11), OCHRE, BRICK],
		[Vector3(24, 4.6, -18), Vector3(15, 9.2, 11), CREAM, SLATE],
		[Vector3(-8, 4.4, -26), Vector3(16, 8.8, 12), CREAM, BRICK],
		[Vector3(14, 4.0, -28), Vector3(13, 8.0, 10), BRICK, SLATE],
	]:
		world.box(self, spec[1], crown_base + spec[0], spec[2])
		world.box(self, Vector3(spec[1].x + 1.4, 1.8, spec[1].z + 1.4), crown_base + spec[0] + Vector3(0, spec[1].y * 0.5 + 0.8, 0), spec[3])
		world.box(self, Vector3(spec[1].x * 0.65, 2.0, 0.5), crown_base + spec[0] + Vector3(0, 1.4, spec[1].z * 0.5 + 0.2), Palette.LANTERN, true)
	# Twin copper Brim-Naphtha cracking towers & turning ridge windmill
	for sx in [-22.0, 22.0]:
		world.barrel(self, 2.0, 2.9, 24.0, crown_base + Vector3(sx, 12.0, -4.0), COPPER, 10)
		world.barrel(self, 2.5, 2.5, 1.4, crown_base + Vector3(sx, 22.0, -4.0), IRON, 10)
	var wm := crown_base + Vector3(-34.0, 0.6, -24.0)
	world.barrel(self, 1.3, 2.3, 13.5, wm + Vector3(0, 6.8, 0), CREAM, 10)
	world.barrel(self, 1.5, 0.3, 2.4, wm + Vector3(0, 14.2, 0), BRICK, 10)
	var r_node := Node3D.new()
	r_node.position = wm + Vector3(0, 11.6, 2.0)
	add_child(r_node)
	for bi in 4:
		var bl: MeshInstance3D = world.box(r_node, Vector3(1.0, 7.0, 0.14), Vector3.ZERO, Palette.SAIL)
		bl.rotation.z = float(bi) * PI * 0.5
		bl.position = Vector3(-sin(bl.rotation.z), cos(bl.rotation.z), 0.0) * 3.6
	orlov_rotors.append(r_node)

	# --- ORLOV CROWN HILLTOP AIRFIELD on flat NW Mesa plateau (y = 126.2 m, 100% inside grass!) ---
	var af := Vector3(-1295.0, 126.2, -1455.0)
	world.box(self, Vector3(86.0, 0.55, 18.0), af, SOOT.lightened(0.08))
	for end_x in [-37.0, 37.0]:
		var ex: float = float(end_x)
		for sz in [-5.4, -1.8, 1.8, 5.4]:
			world.box(self, Vector3(6.5, 0.12, 1.3), af + Vector3(ex, 0.32, float(sz)), Palette.SAIL)
	for cx in range(-26, 30, 12):
		world.box(self, Vector3(5.6, 0.12, 0.72), af + Vector3(float(cx), 0.32, 0.0), Palette.SAIL)
	for rx in range(-38, 42, 15):
		for side in [-1.0, 1.0]:
			world.box(self, Vector3(0.50, 0.56, 0.50), af + Vector3(float(rx), 0.68, float(side) * 9.8), Palette.LANTERN, true)
	var hp := af + Vector3(-12.0, 0.2, -20.0)
	world.box(self, Vector3(22.0, 9.2, 15.0), hp + Vector3(0, 4.6, 0), CREAM)
	world.box(self, Vector3(23.8, 1.1, 16.6), hp + Vector3(0, 9.6, 0), BRICK)
	world.box(self, Vector3(13.0, 6.2, 0.25), hp + Vector3(0, 3.4, 7.6), Palette.LANTERN, true)
	var tw := af + Vector3(14.0, 0.2, -18.0)
	world.box(self, Vector3(5.8, 15.0, 5.8), tw + Vector3(0, 7.5, 0), OCHRE)
	world.box(self, Vector3(6.8, 2.4, 6.8), tw + Vector3(0, 14.4, 0), Palette.LANTERN, true)
	world.box(self, Vector3(7.6, 0.8, 7.6), tw + Vector3(0, 16.0, 0), BRICK)
	orlov_af_beacon = Node3D.new()
	orlov_af_beacon.position = tw + Vector3(0, 17.5, 0)
	add_child(orlov_af_beacon)
	world.box(orlov_af_beacon, Vector3(1.3, 1.0, 1.3), Vector3.ZERO, Palette.LANTERN, true)
	world.box(orlov_af_beacon, Vector3(3.8, 0.22, 0.22), Vector3(0, 0.78, 0), BRICK)
	var oaf_sign: Label3D = world.place_sign(af + Vector3(0.0, 15.0, -12.0), "ORLOV CROWN AIRFIELD")
	oaf_sign.pixel_size = 0.032

	# Grounded Stone Masonry Pier & Cantilevered Cormorant High Dirigible Mast at Region.ORLOV_MAST
	var mast := Region.ORLOV_MAST
	var mpier: MeshInstance3D = world.barrel(self, 3.6, 5.2, 42.0, mast + Vector3(0, -19.5, -16.0), SOOT, 10)
	mpier.material_override = _masonry_mat
	world.box(self, Vector3(5.4, 3.4, 26.0), mast + Vector3(0, -1.5, -8.0), OCHRE)
	world.barrel(self, 2.8, 2.4, 3.6, mast + Vector3(0, 0.0, 0.0), IRON, 12)
	high_beacon = world.box(self, Vector3(1.8, 1.8, 1.8), mast + Vector3(0, 3.6, 0.0), Palette.LANTERN, true)
	var mast_light := OmniLight3D.new()
	mast_light.light_color = Palette.LANTERN
	mast_light.light_energy = 2.6
	mast_light.omni_range = 65.0
	mast_light.position = mast + Vector3(0, 4.5, 0.0)
	add_child(mast_light)

	# Mooring hawsers visible when Cormorant is made fast at Orlov Crown mast
	mast_hawsers.position = mast
	add_child(mast_hawsers)
	for side in [-1.0, 1.0]:
		var line: MeshInstance3D = world.box(mast_hawsers, Vector3(0.18, 0.18, 11.5), Vector3(side * 2.2, -1.8, 4.6), Palette.SAIL)
		line.rotation.y = side * -0.22
	mast_hawsers.hide()

func make_truce_buoys() -> void:
	var slip := Region.ORLOV_SLIP
	# Slipway Truce yellow-and-amber bell-buoys ringing the outer basin (clear of landing lane!)
	for off in [
		Vector3(56.0, 0.0, 48.0),
		Vector3(84.0, 0.0, 8.0),
		Vector3(-42.0, 0.0, 74.0),
		Vector3(16.0, 0.0, 88.0),
	]:
		var bp: Vector3 = slip + off
		world.barrel(self, 0.65, 1.0, 1.3, bp, Color("#e8b64a"), 8)
		world.barrel(self, 0.14, 0.18, 3.2, bp + Vector3(0, 1.8, 0), IRON, 6)
		world.box(self, Vector3(0.78, 0.80, 0.78), bp + Vector3(0, 3.6, 0), Palette.LANTERN, true)

func puff() -> Sprite3D:
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(0.97, 0.96, 0.91, 0.44))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(0.97, 0.96, 0.91, 0.0))
	var tex := GradientTexture2D.new()
	tex.width = 40
	tex.height = 40
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.pixel_size = 0.55
	add_child(sp)
	return sp

func _build_orlov_market_awnings() -> void:
	var slip := Region.ORLOV_SLIP
	orlov_awnings.clear()
	var silk_cols := [Color("#d99c42"), Color("#c95a3d"), Color("#e8c36e"), Color("#3e8582")]
	for ai in 4:
		var aw := Node3D.new()
		aw.position = slip + Vector3(-28.8, 3.6, -26.5 + float(ai) * 4.8)
		add_child(aw)
		# Timber canopy posts + stretched Caldera Silk market awning + warm stall lantern
		for sz in [-1.8, 1.8]:
			world.barrel(aw, 0.09, 0.11, 3.0, Vector3(0.0, -0.3, sz), Palette.TIMBER, 6)
		var cloth: MeshInstance3D = world.box(aw, Vector3(5.6, 0.22, 4.4), Vector3(0.8, 1.35, 0.0), silk_cols[ai % silk_cols.size()])
		cloth.rotation.z = -0.22
		world.box(aw, Vector3(0.46, 0.50, 0.46), Vector3(2.4, 0.78, 0.0), Palette.LANTERN, true)
		aw.visible = false
		orlov_awnings.append(aw)
	orlov_exchange_sign = world.place_sign(slip + Vector3(-31.0, 10.6, -19.0), "ORLOV SILK EXCHANGE\nAWNINGS 0/4")
	orlov_exchange_sign.font_size = 28
	orlov_exchange_sign.pixel_size = 0.014
	orlov_exchange_sign.outline_size = 8
	orlov_exchange_sign.outline_modulate = Color("#12191c")

func sync_orlov_state(clock: float, cormorant_moored_here: bool, awnings_built: int, open_orders: int, quote_price: int) -> void:
	sync(clock, cormorant_moored_here)
	for ai in orlov_awnings.size():
		orlov_awnings[ai].visible = (ai < awnings_built)
	if orlov_exchange_sign != null:
		orlov_exchange_sign.text = "ORLOV SILK EXCHANGE\nAWNINGS %d/4 · %ds (%d ORDERS)" % [awnings_built, quote_price, open_orders]

func sync(clock: float, cormorant_moored_here: bool) -> void:
	# Smooth counterbalanced twin-track funicular motion
	var cycle := 0.5 + 0.5 * sin(clock * 0.22)
	car_a.position = funicular_start.lerp(funicular_top, cycle) + Vector3(-2.6, 0.4, 0.0)
	car_b.position = funicular_start.lerp(funicular_top, 1.0 - cycle) + Vector3(2.6, 0.4, 0.0)
	funicular_wheel.rotation.z = clock * 1.15
	for r_node in orlov_rotors:
		r_node.rotation.z = clock * 0.52
	if orlov_af_beacon != null:
		orlov_af_beacon.rotation.y = clock * 1.25
	mast_hawsers.visible = cormorant_moored_here
	if high_beacon != null:
		high_beacon.scale = Vector3.ONE * (0.92 + 0.18 * sin(clock * 3.6))
	var stack_pos := Region.ORLOV_SLIP + Vector3(10.0, 113.0, -102.0)
	for i in refinery_steam.size():
		var ph := fposmod(clock * 0.30 + float(i), float(refinery_steam.size()))
		var sp := refinery_steam[i]
		sp.position = stack_pos + Vector3(sin(ph * 0.8 + float(i)) * (2.2 + ph), ph * 7.2, cos(ph * 0.6) * 1.8)
		sp.scale = Vector3.ONE * (0.7 + ph * 0.35)
		sp.modulate.a = (1.0 - ph / float(refinery_steam.size())) * 0.58
