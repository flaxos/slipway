extends Node3D
## Local coordinates in metres. Coastline changes are scenic and have no mission authority.
const _SELF_SCRIPT := preload("res://game/terrain/archipelago.gd")
const Contact = preload("res://game/shore_contact.gd")
const Stone = preload("res://game/terrain/basalt.tres")
const Palette = preload("res://game/palette.gd")
const REEF_CENTER := Vector2(-191.0, -302.0)
const REEF_RADII := Vector2(35.0, 29.0)
const REEF_MOUTH := -0.80
const REEF_HALF_GAP := 0.50

const ReefStone = preload("res://game/terrain/reef.tres")
const POLYHAVEN_ROCK_NOR := "res://game/assets/textures/polyhaven/seaside_rock_nor_gl_1k.jpg"
const POLYHAVEN_ROCK_ROUGH := "res://game/assets/textures/polyhaven/seaside_rock_rough_1k.jpg"

static var _shared_rock_mat: ShaderMaterial
static var _shared_masonry_mat: ShaderMaterial
static var _shared_crags: Array[ArrayMesh] = []

var full_triangles := 0
var lod_triangles := 0
## Set false before adding to the tree to use this node only as a landform builder (no starter map).
var build_default := true

static func _load_shared_tex(res_path: String) -> ImageTexture:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.new()
	if img.load(abs_path) != OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func shared_rock_material() -> ShaderMaterial:
	if _shared_rock_mat != null:
		return _shared_rock_mat
	_shared_rock_mat = ShaderMaterial.new()
	var nor := _load_shared_tex(POLYHAVEN_ROCK_NOR)
	var rough := _load_shared_tex(POLYHAVEN_ROCK_ROUGH)
	if nor != null and rough != null:
		_shared_rock_mat.shader = preload("res://game/terrain/kiln_rock.gdshader")
		_shared_rock_mat.set_shader_parameter("rock_normal", nor)
		_shared_rock_mat.set_shader_parameter("rock_roughness", rough)
		_shared_rock_mat.set_shader_parameter("grass_amount", 1.0)
	else:
		_shared_rock_mat.shader = preload("res://game/terrain/bellwater_stone.gdshader")
	return _shared_rock_mat

static func shared_masonry_material() -> ShaderMaterial:
	if _shared_masonry_mat != null:
		return _shared_masonry_mat
	_shared_masonry_mat = ShaderMaterial.new()
	var nor := _load_shared_tex(POLYHAVEN_ROCK_NOR)
	var rough := _load_shared_tex(POLYHAVEN_ROCK_ROUGH)
	if nor != null and rough != null:
		_shared_masonry_mat.shader = preload("res://game/terrain/kiln_rock.gdshader")
		_shared_masonry_mat.set_shader_parameter("rock_normal", nor)
		_shared_masonry_mat.set_shader_parameter("rock_roughness", rough)
		_shared_masonry_mat.set_shader_parameter("grass_amount", 0.0)
		_shared_masonry_mat.set_shader_parameter("masonry_tint", Vector3(0.35, 0.34, 0.30))
	else:
		_shared_masonry_mat.shader = preload("res://game/terrain/bellwater_stone.gdshader")
	return _shared_masonry_mat

static func build_crag_mesh(seed_val: float, segs := 14, rings := 9) -> ArrayMesh:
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
			var f1 := 1.0 - absf(sin(theta * 3.0 + seed_val + phi * 1.4))
			var f2 := cos(theta * 5.0 - seed_val * 1.7 + phi * 2.6)
			var f3 := sin(phi * 4.0 + seed_val * 0.6 + cos(theta * 2.0) * 1.2)
			var rad := 0.88 + f1 * 0.19 + f2 * 0.075 + f3 * 0.055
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

static func shared_crag_meshes() -> Array[ArrayMesh]:
	if _shared_crags.is_empty():
		for seed_v in [1.1, 2.7, 4.3, 6.2]:
			_shared_crags.append(build_crag_mesh(float(seed_v)))
	return _shared_crags

func _ready() -> void:
	if not build_default or get_script() != _SELF_SCRIPT:
		return
	# Grounded volcanic earth-and-basalt mesas with broad coastal skirts, stepped terraces,
	# recessed cave nooks, and flat green Crown plateaus — keeping every working water slip,
	# approach channel, and reef opening clear while staying well under the 55k triangle budget.
	var rock_mat := shared_rock_material()
	mesa_landform("Wren Headland", Vector3(128, -3, -378), Vector2(26, 17), 68, 0.45, 48, 20, 0.68, 0.36).material_override = rock_mat
	mesa_landform("Wren High Ridge", Vector3(154, -5, -396), Vector2(34, 24), 98, 2.1, 48, 20, 0.74, 0.34).material_override = rock_mat
	mesa_landform("Wren Eastern Spur", Vector3(174, -4, -372), Vector2(24, 18), 70, 4.8, 32, 16, 0.66, 0.36, PI * 0.58, 0.22).material_override = rock_mat
	mesa_landform("Wren Tidal Foot", Vector3(146, -2, -357), Vector2(15, 9), 11, 1.7, 24, 12, 0.52, 0.40).material_override = rock_mat
	mesa_landform("Wren Separated Stack", Vector3(169, -3, -346), Vector2(8, 7), 22, 5.2, 24, 12, 0.44, 0.42).material_override = rock_mat

	# Kettle Rim: wide flat green plateau at y = 84.0 m hosting Claimable Mesa Base #2!
	mesa_cluster("Kettle Rim", Vector3(-220, -4, -426), Vector2(40, 29), 88, 1.0, 0.78, rock_mat, 40, 16)
	mesa_cluster("Kettle Outer Islets", Vector3(-177, -3, -425), Vector2(15, 11), 29, 3.0, 0.56, rock_mat)
	mesa_cluster("Kettle Shorn Rock", Vector3(-87, -3, -319), Vector2(10, 7.5), 23, 2.7, 0.52, rock_mat)
	mesa_cluster("Jack East", Vector3(75, -4, -97), Vector2(21, 15), 48, 4.2, 0.66, rock_mat)
	mesa_cluster("Jack Middle", Vector3(110, -4, -186), Vector2(22, 22), 58, 1.2, 0.68, rock_mat)
	mesa_cluster("Jack West", Vector3(-118, -4, -188), Vector2(20, 15), 34, 1.9, 0.64, rock_mat)
	# Sprint 04 · Folded basalt headland chain framing the bright slit into Wren's Grotto cove
	# (clear of Jack's x=14..24 lane, First Light takeoff, and Wren's z=-310 +/- 19 water runway).
	mesa_landform("Wren Folded Buttress", Vector3(72, -4, -248), Vector2(18, 12), 44, 3.1, 32, 16, 0.60, 0.36, -0.35, 0.24).material_override = rock_mat
	mesa_cluster("Grotto Outer Rampart", Vector3(172, -4, -261), Vector2(24, 18), 60, 2.6, 0.66, rock_mat)
	# Outer Peaks: wide flat green Crown plateau at y = 112.0 m hosting Wren's Crown Village & Airstrip!
	mesa_cluster("Outer Peaks", Vector3(238, -6, -468), Vector2(52, 40), 118, 3.7, 0.78, rock_mat, 48, 20)
	mesa_cluster("Far Kettle", Vector3(-290, -6, -482), Vector2(30, 19), 72, 2.2, 0.68, rock_mat)
	mesa_cluster("Needlehaven Leigh", Vector3(-74, -4, -496), Vector2(13, 13), 34, 1.4, 0.62, rock_mat)
	mesa_landform("Needlehaven Rampart", Vector3(-92, -4, -528), Vector2(20, 13), 55, 4.6, 32, 16, 0.66, 0.36).material_override = rock_mat
	mesa_cluster("Crown Buttress", Vector3(68, -5, -626), Vector2(27, 23), 86, 3.9, 0.72, rock_mat)
	mesa_landform("Lampwick Terraced Lee", Vector3(-162, -3, -708), Vector2(16, 10), 24, 1.9, 32, 16, 0.62, 0.38).material_override = rock_mat
	mesa_landform("Lampwick Low Point", Vector3(-143, -2, -704), Vector2(7, 7), 9, 4.2, 24, 12, 0.46, 0.42).material_override = rock_mat
	# Lampwick Shelf: flat green bluff at y = 50.0 m hosting Lampwick Bluff Market & Lighthouse!
	mesa_cluster("Lampwick Shelf", Vector3(-208, -4, -748), Vector2(34, 24), 54, 2.5, 0.76, rock_mat, 40, 16)
	make_reef()

func mesa_cluster(label: String, center: Vector3, radii: Vector2, height: float, phase: float,
		plateau_ratio: float, mat: Material, sides := 32, layers := 16) -> void:
	mesa_landform(label, center, radii, height, phase, sides, layers, plateau_ratio, 0.36).material_override = mat
	mesa_landform(label + " Shoulder", center + Vector3(-radii.x * 0.66, 1, radii.y * 0.44),
		radii * 0.46, height * 0.48, phase + 1.5, 24, 12, maxf(0.50, plateau_ratio - 0.14), 0.38).material_override = mat
	mesa_landform(label + " Islet", center + Vector3(radii.x * 1.18, 2, radii.y * 0.48),
		radii * 0.22, height * 0.18, phase - 0.9, 16, 8, 0.42, 0.42).material_override = mat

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
		var next_row := mini(row + stride, layers)
		for col in range(0, sides, stride):
			var a := row * sides + col
			var b := next_row * sides + col
			var next := (col + stride) % sides
			var c := row * sides + next
			var d := next_row * sides + next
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
	return build_crag_mesh(seed_val, segs, rings)

static func clear_static_caches() -> void:
	_shared_rock_mat = null
	_shared_masonry_mat = null
	_shared_crags.clear()
