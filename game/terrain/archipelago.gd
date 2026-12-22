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

## Massive, grounded earth-and-basalt headland with craggy volcanic buttresses,
## stepped mid-cliff terraces, optional carved cave nook, and a genuinely flat
## buildable Crown mesa plateau on top (for cliff towns, airfields, and bases).
func mesa_landform(label: String, center: Vector3, radii: Vector2, height: float,
		phase: float, sides: int, layers: int, plateau_ratio := 0.70,
		shelf_t := 0.36, nook_angle := -999.0, nook_depth := 0.0, heading := 0.0) -> MeshInstance3D:
	var wall_layers := maxi(layers - 3, 8)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for row in layers + 1:
		for col in sides:
			var angle := TAU * float(col) / sides
			var pt := _mesa_point(angle, row, wall_layers, layers, radii, height, phase, plateau_ratio, shelf_t, nook_angle, nook_depth)
			points.append(pt)
			var is_top := row >= wall_layers
			colours.append(Palette.SAGE if is_top else Color("#3b524d"))
	for row in layers + 1:
		for col in sides:
			if row >= wall_layers:
				normals.append(Vector3.UP)
			else:
				var left := points[row * sides + posmod(col - 1, sides)]
				var right := points[row * sides + posmod(col + 1, sides)]
				var down := points[maxi(row - 1, 0) * sides + col]
				var up := points[mini(row + 1, layers) * sides + col]
				normals.append((up - down).cross(right - left).normalized())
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
	shape.surface_set_material(0, Stone)
	var feature := MeshInstance3D.new()
	feature.name = label
	feature.mesh = shape
	feature.position = center
	feature.rotation.y = heading
	add_child(feature)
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
	return feature

func _mesa_outline(angle: float, phase: float) -> float:
	# Broad volcanic headland silhouette keeping plateau tops generous (>= 0.82)
	return 0.96 + 0.085 * sin(angle * 2.0 + phase) \
		+ 0.055 * cos(angle * 3.0 - phase * 0.7) \
		+ 0.028 * sin(angle * 5.0 + phase * 1.3)

func _mesa_point(angle: float, row: int, wall_layers: int, total_layers: int,
		radii: Vector2, height: float, phase: float, plateau_ratio: float,
		shelf_t: float, nook_angle: float, nook_depth: float) -> Vector3:
	var outline := _mesa_outline(angle, phase)
	if row >= wall_layers:
		# Flat buildable mesa top plateau at exact y = height
		var top_step := float(row - wall_layers) / float(maxi(total_layers - wall_layers, 1))
		var r_frac := plateau_ratio * (1.0 - top_step)
		if row == total_layers:
			return Vector3(0.0, height, 0.0)
		var rim_plan := Vector2(cos(angle), sin(angle)) * radii * (outline * r_frac)
		return Vector3(rim_plan.x, height, rim_plan.y)
	var t := float(row) / float(wall_layers)
	# Broad flaring earth/basalt coastal skirt at sea level tapering monotonically up into craggy rock walls
	var coastal_skirt := lerpf(1.28, 0.98, smoothstep(0.0, 0.30, t))
	var upper_taper := lerpf(1.06, plateau_ratio / 0.98, smoothstep(0.18, 1.0, t))
	# Two distinct geological earth-and-basalt terrace ledges for layered volume & nooks
	var low_shelf := exp(-pow((t - shelf_t) / 0.085, 2.0)) * (0.12 + 0.045 * sin(angle * 3.0 + phase))
	var high_shelf := exp(-pow((t - (shelf_t + 0.34)) / 0.075, 2.0)) * (0.065 + 0.03 * cos(angle * 4.0 - phase))
	# Angular ridged basalt buttress fins & rocky clefts (fading cleanly before the flat rim)
	var crag_env := (1.0 - smoothstep(0.80, 1.0, t)) * smoothstep(0.0, 0.08, t + 0.04)
	var ridge_a := 1.0 - absf(sin(angle * 4.0 + phase * 0.9 + t * 0.55))
	var ridge_b := 1.0 - absf(cos(angle * 7.0 - phase * 1.2 - t * 0.90))
	var ridge_c := sin(angle * 13.0 + phase * 1.7 + t * 4.2)
	var buttresses := ((ridge_a - 0.50) * 0.12 + (ridge_b - 0.50) * 0.065 + ridge_c * 0.020) * crag_env
	# Horizontal stepped basalt rock bedding ledges
	var strata_step := (smoothstep(0.35, 0.65, fposmod(t * 5.0 + sin(angle * 2.0 + phase) * 0.18, 1.0)) - 0.5) * 0.036 * crag_env
	var width := outline * coastal_skirt * upper_taper + low_shelf + high_shelf + buttresses + strata_step
	# Prevent inverted mushroom undercuts: cliff walls always support the plateau rim above them
	var rim_floor := outline * plateau_ratio * lerpf(1.06, 1.005, smoothstep(0.55, 1.0, t))
	width = maxf(width, rim_floor)
	# Optional deeply recessed rocky alcove / sea-cave nook carved into the lower cliff face
	if nook_depth > 0.01 and nook_angle > -100.0:
		var ang_diff := absf(wrapf(angle - nook_angle, -PI, PI))
		var nook_arc := 1.0 - smoothstep(0.16, 0.56, ang_diff)
		var nook_vert := 1.0 - smoothstep(0.24, 0.58, t)
		width *= 1.0 - nook_depth * nook_arc * nook_vert
	var y_val := height * t
	# Flatten both cliff terraces slightly so stepped rocky benches catch grass & light cleanly
	y_val -= exp(-pow((t - shelf_t) / 0.075, 2.0)) * height * 0.030
	y_val -= exp(-pow((t - (shelf_t + 0.34)) / 0.065, 2.0)) * height * 0.016
	var plan := Vector2(cos(angle), sin(angle)) * radii * maxf(0.18, width)
	return Vector3(plan.x, y_val, plan.y)

## Sculpted organic crag/boulder mesh for natural sea-cave vaults, sea-arches, and rocky buttresses.
func rock_crag_mesh(seed_val: float, segs := 14, rings := 9) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in rings + 1:
		var v := float(r) / float(rings)
		var phi := v * PI
		var sin_p := sin(phi)
		var cos_p := cos(phi)
		for s in segs:
			var theta := TAU * float(s) / float(segs)
			var dir := Vector3(cos(theta) * sin_p, cos_p, sin(theta) * sin_p)
			# Faceted angular volcanic crag perturbation (organic rock, never a smooth ball or box)
			var f1 := 1.0 - absf(sin(theta * 3.0 + seed_val + phi * 1.4))
			var f2 := cos(theta * 5.0 - seed_val * 1.7 + phi * 2.6)
			var f3 := sin(phi * 4.0 + seed_val * 0.6 + cos(theta * 2.0) * 1.2)
			var rad := 0.88 + f1 * 0.19 + f2 * 0.075 + f3 * 0.055
			# Slightly flatten bottom so boulders seat solidly on water or cliff ledges
			var pt := dir * rad
			if pt.y < -0.55:
				pt.y = lerpf(pt.y, -0.58, 0.65)
			points.append(pt)
			normals.append(Vector3.ZERO)
	for r in rings:
		for s in segs:
			var next_s := (s + 1) % segs
			var a := r * segs + s
			var b := (r + 1) * segs + s
			var c := r * segs + next_s
			var d := (r + 1) * segs + next_s
			# Outward CCW winding (phi runs north->south while theta runs CCW around +Y)
			indices.append_array([a, b, c, c, b, d])
	for i in range(0, indices.size(), 3):
		var i0 := indices[i]
		var i1 := indices[i + 1]
		var i2 := indices[i + 2]
		var fn := (points[i2] - points[i0]).cross(points[i1] - points[i0])
		normals[i0] += fn
		normals[i1] += fn
		normals[i2] += fn
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-6 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
