extends Node3D
## Local coordinates in metres. Coastline changes are scenic and have no mission authority.
const Contact = preload("res://game/shore_contact.gd")
const Stone = preload("res://game/terrain/basalt.tres")
const Palette = preload("res://game/palette.gd")
const REEF_CENTER := Vector2(-191.0, -302.0)
const REEF_RADII := Vector2(35.0, 29.0)
const REEF_MOUTH := -0.80
const REEF_HALF_GAP := 0.50

const ReefStone = preload("res://game/terrain/reef.tres")

var full_triangles := 0
var lod_triangles := 0

func _ready() -> void:
	# Keep the working face behind Wren's lift. The lower ledges meet one ridge,
	# while the higher peaks run inland and leave the sea slip in open water.
	landform("Wren Headland", Vector3(128, -3, -375), Vector2(28, 19), 68, 0.45, 96, 48)
	landform("Wren High Ridge", Vector3(151, -5, -392), Vector2(32, 23), 104, 2.1, 64, 32)
	landform("Wren Eastern Spur", Vector3(168, -4, -369), Vector2(24, 19), 72, 4.8, 48, 24)
	landform("Wren Tidal Foot", Vector3(146, -2, -357), Vector2(17, 10), 9, 1.7, 32, 16)
	landform("Wren Separated Stack", Vector3(166, -3, -346), Vector2(8, 7), 22, 5.2, 32, 16)

	cluster("Kettle Rim", Vector3(-216, -4, -424), Vector2(42, 29), 91, 1.0)
	cluster("Kettle Outer Islets", Vector3(-177, -3, -421), Vector2(17, 12), 29, 3.0)
	cluster("Kettle Shorn Rock", Vector3(-87, -3, -325), Vector2(13, 10), 23, 2.7)
	cluster("Jack East", Vector3(72, -4, -97), Vector2(24, 17), 47, 4.2)
	cluster("Jack Middle", Vector3(107, -4, -186), Vector2(25, 26), 56, 1.2)
	cluster("Jack West", Vector3(-116, -4, -188), Vector2(22, 16), 31, 1.9)
	cluster("Grotto Outer Rampart", Vector3(167, -4, -273), Vector2(26, 20), 59, 2.6)
	cluster("Outer Peaks", Vector3(230, -6, -458), Vector2(34, 27), 128, 3.7)
	cluster("Far Kettle", Vector3(-288, -6, -480), Vector2(30, 18), 67, 2.2)
	cluster("Needlehaven Leigh", Vector3(-63, -4, -499), Vector2(18, 19), 33, 1.4)
	landform("Needlehaven Rampart", Vector3(-85, -4, -522), Vector2(23, 15), 54, 4.6, 32, 16)
	cluster("Crown Buttress", Vector3(66, -5, -623), Vector2(27, 25), 86, 3.9)
	landform("Lampwick Terraced Lee", Vector3(-158, -3, -706), Vector2(17, 10), 22, 1.9, 40, 20)
	landform("Lampwick Low Point", Vector3(-143, -2, -704), Vector2(7, 7), 8, 4.2, 24, 12)
	cluster("Lampwick Shelf", Vector3(-198, -4, -741), Vector2(28, 21), 49, 2.5)
	make_reef()

func cluster(label: String, center: Vector3, radii: Vector2, height: float, phase: float) -> void:
	landform(label, center, radii, height, phase, 32, 16)
	landform(label + " Shoulder", center + Vector3(-radii.x * 0.70, 1, radii.y * 0.48),
		radii * 0.48, height * 0.48, phase + 1.5, 24, 12)
	landform(label + " Islet", center + Vector3(radii.x * 1.27, 2, radii.y * 0.54),
		radii * 0.24, height * 0.16, phase - 0.9, 16, 8)

func landform(label: String, center: Vector3, radii: Vector2, height: float,
		phase: float, sides: int, layers: int, reef := false, heading := 0.0) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for row in layers + 1:
		var fraction := float(row) / layers
		for col in sides:
			var angle := TAU * float(col) / sides
			points.append(coast_point(angle, fraction, radii, height, phase, reef))
			colours.append(coast_colour(angle, fraction, phase, reef))
	for row in layers + 1:
		for col in sides:
			var left := points[row * sides + posmod(col - 1, sides)]
			var right := points[row * sides + posmod(col + 1, sides)]
			var down := points[maxi(row - 1, 0) * sides + col]
			var up := points[mini(row + 1, layers) * sides + col]
			normals.append(Vector3.UP if row == layers else (up - down).cross(right - left).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	var full := ring_indices(sides, layers, 1)
	var half := ring_indices(sides, layers, 2)
	var quarter := ring_indices(sides, layers, 4)
	arrays[Mesh.ARRAY_INDEX] = full
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.65: half, 2.5: quarter})
	shape.surface_set_material(0, ReefStone if reef else Stone)
	var feature := MeshInstance3D.new()
	feature.name = label
	feature.mesh = shape
	feature.position = center
	feature.rotation.y = heading
	add_child(feature)
	# Half-resolution faces follow the authored shoreline and ridges. They
	# give gaps between landforms instead of treating a cluster as a wall.
	var rock := ConcavePolygonShape3D.new()
	var faces := PackedVector3Array()
	faces.resize(half.size())
	for i in half.size():
		faces[i] = points[half[i]]
	rock.set_faces(faces)
	rock.backface_collision = true
	Contact.solid(feature, rock, Vector3.ZERO, Contact.TERRAIN)
	full_triangles += full.size() / 3
	lod_triangles += quarter.size() / 3

func coast_point(angle: float, t: float, radii: Vector2, height: float, phase: float, reef: bool) -> Vector3:
	var outline := 0.86 + 0.12 * sin(angle * 3.0 + phase) + 0.082 * cos(angle * 5.0 - phase)
	var gully := sin(angle * 10.0 + t * 1.1 + phase)
	var gullies := (gully - pow(maxf(0.0, -gully), 4.0)) * 0.055 + 0.030 * cos(angle * 19.0 - t * 5.0)
	var seam := t * 8.0 + sin(angle * 3.0 + phase) * 0.22 + cos(angle * 5.0) * 0.14
	var ledges := (smoothstep(0.49, 0.68, fposmod(seam, 1.0)) - 0.55) * 0.09 * sin(t * PI)
	var shoulder := lerpf(1.0, 0.65, smoothstep(0.0, 0.24, t))
	var crown := pow(maxf(0.002, 1.0 - pow(t, 4.0)), 0.36) * (1.0 - 0.22 * t)
	var width := (outline + gullies + ledges) * shoulder * crown
	var crest := sin(angle * 2.0 + phase) * sin(t * PI) * 0.055
	if reef:
		width = outline * pow(maxf(0.002, 1.0 - t), 0.46)
	var lean := Vector2(cos(phase), sin(phase)) * radii * (0.41 if not reef else 0.08) * t * t
	var plan := lean if t == 1.0 else Vector2(cos(angle), sin(angle)) * radii * width + lean
	return Vector3(plan.x, height * (t + crest), plan.y)

func coast_colour(angle: float, t: float, phase: float, reef: bool) -> Color:
	var seam := t * 28.0 + 0.45 * sin(angle * 3.0 + phase) + 0.21 * cos(angle * 9.0 - t * 8.0)
	var band := clampf(0.18 + 0.15 * sin(seam) + 0.11 * sin(angle * 9.0 + phase), 0.0, 0.5)
	var basalt := Color("#294544").lerp(Color("#778b73"), band)
	var moss := smoothstep(0.69, 0.95, t + sin(angle * 4.0 + phase) * 0.15) * 0.68
	if reef:
		return Color("#7f9980").lerp(Color("#d7cc9c"), 0.52 + 0.25 * sin(seam))
	return basalt.lerp(Palette.SAGE, moss)

func ring_indices(sides: int, layers: int, stride: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for row in range(0, layers, stride):
		for col in range(0, sides, stride):
			var a := row * sides + col
			var b := (row + stride) * sides + col
			var next := (col + stride) % sides
			var c := row * sides + next
			var d := (row + stride) * sides + next
			indices.append_array([a, c, b, c, d, b])
	return indices

func make_reef() -> void:
	# The northeastern opening faces the Kettle route. The shoals are separate
	# small cays on a common submerged shelf, with a deeper lagoon between them.
	var arc := [0.0, 0.47, 0.82, 1.1, 1.81, 2.33, 2.88, 3.23, 3.82, 4.12, 4.75]
	var sizes := [7.2, 10.7, 4.2, 5.8, 11.6, 7.1, 9.4, 5.6, 8.9, 4.4, 7.6]
	for i in arc.size():
		var angle: float = REEF_MOUTH + REEF_HALF_GAP + 0.22 + arc[i]
		var point := REEF_CENTER + Vector2(cos(angle), sin(angle)) * REEF_RADII
		var width: float = sizes[i]
		landform("Reef Cay %02d" % i, Vector3(point.x, -1.0, point.y),
			Vector2(width, 3.7 + width * 0.16), 1.7 + width * 0.12,
			angle, 24, 12, true, PI / 2.0 - angle)

func set_water_features(water: ShaderMaterial) -> void:
	water.set_shader_parameter("reef_center", REEF_CENTER)
	water.set_shader_parameter("reef_radii", REEF_RADII)
	water.set_shader_parameter("reef_mouth", REEF_MOUTH)
	water.set_shader_parameter("reef_half_gap", REEF_HALF_GAP)
