extends "res://game/terrain/archipelago.gd"
## Port Orlov: Brass Charter vertical citadel on the NW rim.
## Features a sea-level fortified cave slipway, animated twin-track steam funicular,
## terracotta Crown refinery plateau, Slipway Truce buoys, and Cormorant high mast.

const Region = preload("res://game/region.gd")
const Passage = preload("res://game/crown_passage.gd")

const IRON := Color("#354446")
const OCHRE := Color("#c68c3e")
const BRICK := Color("#a85c42")
const SLATE := Color("#465961")
const CREAM := Color("#ede3cc")
const COPPER := Color("#9c6848")
const SOOT := Color("#3e4849")

var world
var car_a := Node3D.new()
var car_b := Node3D.new()
var funicular_wheel := Node3D.new()
var mast_hawsers := Node3D.new()
var high_beacon: MeshInstance3D
var refinery_steam: Array[Sprite3D] = []
var funicular_start := Vector3.ZERO
var funicular_top := Vector3.ZERO

func _ready() -> void:
	world = get_parent()
	var slip := Region.ORLOV_SLIP
	# Monumental basalt crescent framing the NW sea cave, leaving the entire SE basin open.
	for spec in [
		[slip + Vector3(-12, -10, -115), Vector2(78, 66), 118.0, 1.4],
		[slip + Vector3(-115, -10, -75), Vector2(72, 68), 146.0, 3.1],
		[slip + Vector3(-145, -8, 35), Vector2(60, 56), 96.0, 5.2],
		[slip + Vector3(85, -9, -108), Vector2(64, 58), 132.0, 2.3],
		[slip + Vector3(135, -7, -60), Vector2(48, 46), 88.0, 4.4],
		[slip + Vector3(-75, -12, -175), Vector2(88, 76), 178.0, 0.9],
		[slip + Vector3(45, -11, -175), Vector2(84, 74), 166.0, 3.8],
	]:
		landform("Port Orlov basalt wall", spec[0], spec[1], spec[2], spec[3], 40, 20)
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://game/terrain/bellwater_stone.gdshader")
	for child in get_children():
		if child is MeshInstance3D:
			child.material_override = rock

	make_sea_cave_slip()
	make_funicular()
	make_crown_citadel_and_mast()
	make_truce_buoys()

	for i in 5:
		refinery_steam.append(puff())

	world.place_sign(slip + Vector3(-18.0, 14.5, -24.0), "PORT ORLOV · SEA CAVE")
	world.place_sign(Region.ORLOV_MAST + Vector3(0.0, 11.0, 0.0), "ORLOV CROWN MAST")

func block(at: Vector3, size: Vector3, tint: Color) -> void:
	world.box(self, size, at, tint)
	var shape := BoxShape3D.new()
	shape.size = size
	Contact.solid(self, shape, at)

func make_sea_cave_slip() -> void:
	var slip := Region.ORLOV_SLIP
	# Twin basalt & iron cave portal piers framing the sheltered northern sea-cave dock
	block(slip + Vector3(-26, 7.5, -38), Vector3(16, 19.0, 18), SOOT)
	block(slip + Vector3(6, 7.5, -38), Vector3(16, 19.0, 18), SOOT)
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
	# Terraced Brass Charter Crown citadel halls & twin cracking refinery stacks on the sunlit cliff lip
	world.box(self, Vector3(54, 4.5, 34), crown_base + Vector3(0, -1.8, 0), SOOT)
	for spec in [
		[Vector3(-16, 4.8, 2), Vector3(16, 9.6, 13), CREAM, BRICK],
		[Vector3(6, 5.4, -2), Vector3(18, 10.8, 14), OCHRE, SLATE],
		[Vector3(-4, 8.2, -10), Vector3(14, 16.4, 12), CREAM, BRICK],
	]:
		world.box(self, spec[1], crown_base + spec[0], spec[2])
		world.box(self, Vector3(spec[1].x + 1.4, 1.8, spec[1].z + 1.4), crown_base + spec[0] + Vector3(0, spec[1].y * 0.5 + 0.8, 0), spec[3])
		world.box(self, Vector3(spec[1].x * 0.65, 2.0, 0.5), crown_base + spec[0] + Vector3(0, 1.4, spec[1].z * 0.5 + 0.2), Palette.LANTERN, true)
	# Twin copper Brim-Naphtha cracking towers
	for sx in [-22.0, 22.0]:
		world.barrel(self, 2.0, 2.9, 24.0, crown_base + Vector3(sx, 12.0, -4.0), COPPER, 10)
		world.barrel(self, 2.5, 2.5, 1.4, crown_base + Vector3(sx, 22.0, -4.0), IRON, 10)

	# Cantilevered Cormorant High Dirigible Mast at Region.ORLOV_MAST (-1192, 118, -1434)
	var mast := Region.ORLOV_MAST
	world.barrel(self, 1.5, 3.4, 34.0, mast + Vector3(0, -15.5, -14.0), IRON, 10)
	world.box(self, Vector3(4.2, 3.2, 24.0), mast + Vector3(0, -1.5, -7.0), OCHRE)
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

func sync(clock: float, cormorant_moored_here: bool) -> void:
	# Smooth counterbalanced twin-track funicular motion
	var cycle := 0.5 + 0.5 * sin(clock * 0.22)
	car_a.position = funicular_start.lerp(funicular_top, cycle) + Vector3(-2.6, 0.4, 0.0)
	car_b.position = funicular_start.lerp(funicular_top, 1.0 - cycle) + Vector3(2.6, 0.4, 0.0)
	funicular_wheel.rotation.z = clock * 1.15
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
