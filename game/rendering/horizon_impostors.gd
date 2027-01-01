extends Node3D
## Sprint G5 · Scale & Performance Pass (MultiMesh Horizon Impostors & HLOD Budgets).
## Draws 32 distant Storm-Wall island silhouettes & 48 high-altitude cumulus banks in just
## 2 GPU MultiMesh draw calls, and enforces distance-based HLOD culling across distant port clutter.

const Palette = preload("res://game/palette.gd")
const Archipelago = preload("res://game/terrain/archipelago.gd")

var isle_impostors: MultiMeshInstance3D
var cloud_impostors: MultiMeshInstance3D
var hlod_tagged_count := 0

func setup(cloud_mat: Material = null) -> void:
	_build_isle_impostors()
	_build_cloud_impostors(cloud_mat)

func _build_craggy_horizon_mesh() -> ArrayMesh:
	var sides := 12
	var rings := [
		[-0.50, 1.00, 0.00],
		[-0.20, 0.80, 0.05],
		[ 0.08, 0.56, 0.10],
		[ 0.30, 0.34, 0.04],
		[ 0.52, 0.08, 0.12],
	]
	var pts := PackedVector3Array()
	for r_idx in rings.size():
		var spec: Array = rings[r_idx]
		var y := float(spec[0])
		var rad := float(spec[1])
		var jit := float(spec[2])
		for c in sides:
			var ang := TAU * float(c) / float(sides)
			var crag := 1.0 + sin(ang * 3.0 + float(r_idx) * 1.4) * jit + cos(ang * 5.0 - float(r_idx)) * (jit * 0.55)
			var top_skew := 0.14 if r_idx == rings.size() - 1 else 0.0
			pts.append(Vector3(cos(ang) * rad * crag + top_skew, y + (sin(ang * 2.0) * 0.06 if r_idx >= 3 else 0.0), sin(ang) * rad * crag))
	pts.append(Vector3(0.12, 0.58, 0.02))
	var apex_idx := pts.size() - 1

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r_idx in rings.size() - 1:
		for c in sides:
			var cn := (c + 1) % sides
			var i0 := r_idx * sides + c
			var i1 := r_idx * sides + cn
			var i2 := (r_idx + 1) * sides + c
			var i3 := (r_idx + 1) * sides + cn
			st.add_vertex(pts[i0]); st.add_vertex(pts[i2]); st.add_vertex(pts[i1])
			st.add_vertex(pts[i1]); st.add_vertex(pts[i2]); st.add_vertex(pts[i3])
	var top_ring := (rings.size() - 1) * sides
	for c in sides:
		var cn := (c + 1) % sides
		st.add_vertex(pts[top_ring + c]); st.add_vertex(pts[apex_idx]); st.add_vertex(pts[top_ring + cn])
	st.generate_normals()
	return st.commit()

func _build_isle_impostors() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _build_craggy_horizon_mesh()
	mm.instance_count = 32

	var rng := RandomNumberGenerator.new()
	rng.seed = 251226
	for i in 32:
		var ang := float(i) * (TAU / 32.0) + rng.randf_range(-0.06, 0.06)
		var rad := rng.randf_range(5850.0, 8200.0)
		var sx := rng.randf_range(210.0, 440.0)
		var sy := rng.randf_range(260.0, 560.0)
		var sz := rng.randf_range(190.0, 390.0)
		var pos := Vector3(cos(ang) * rad, sy * 0.42 - 18.0, sin(ang) * rad)
		# Keep distant impostor cones clear of Lanternmouth Bay's western horizon (-5400, 900)
		if Vector2(pos.x - (-5400.0), pos.z - 900.0).length() < 2100.0:
			rad = rng.randf_range(8900.0, 9600.0)
			pos = Vector3(cos(ang) * rad, sy * 0.42 - 18.0, sin(ang) * rad)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sx, sy, sz))
		mm.set_instance_transform(i, Transform3D(b, pos))

	var mat: Material = Archipelago.shared_rock_material()

	isle_impostors = MultiMeshInstance3D.new()
	isle_impostors.name = "HorizonIsleImpostors"
	isle_impostors.multimesh = mm
	isle_impostors.material_override = mat
	isle_impostors.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isle_impostors.visibility_range_begin = 1800.0
	isle_impostors.visibility_range_end = 14000.0
	add_child(isle_impostors)

func _build_cloud_impostors(cloud_mat: Material) -> void:
	var mm := MultiMesh.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.55
	sm.radial_segments = 12
	sm.rings = 6
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sm
	mm.instance_count = 48

	var rng := RandomNumberGenerator.new()
	rng.seed = 261226
	for i in 48:
		var ang := float(i) * (TAU / 48.0) + rng.randf_range(-0.08, 0.08)
		var rad := rng.randf_range(3750.0, 7400.0)
		var sx := rng.randf_range(280.0, 560.0)
		var sy := rng.randf_range(46.0, 96.0)
		var sz := rng.randf_range(220.0, 460.0)
		var pos := Vector3(cos(ang) * rad, rng.randf_range(345.0, 520.0), sin(ang) * rad)
		var b := Basis(Vector3.UP, ang).scaled(Vector3(sx, sy, sz))
		mm.set_instance_transform(i, Transform3D(b, pos))

	var mat: Material = cloud_mat
	if mat == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Palette.SAIL
		fallback.roughness = 0.95
		mat = fallback

	cloud_impostors = MultiMeshInstance3D.new()
	cloud_impostors.name = "HorizonCloudImpostors"
	cloud_impostors.multimesh = mm
	cloud_impostors.material_override = mat
	cloud_impostors.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud_impostors.visibility_range_begin = 1100.0
	cloud_impostors.visibility_range_end = 13500.0
	add_child(cloud_impostors)

## Enforces HLOD culling on distant hub clutter while leaving nearby landmarks untouched.
func apply_hlod_pass(hub_roots: Dictionary) -> int:
	hlod_tagged_count = 0
	for k in hub_roots:
		var root_var: Variant = hub_roots[k]
		if is_instance_valid(root_var):
			_tag_subtree(root_var as Node)
	return hlod_tagged_count

func _tag_subtree(node: Node) -> void:
	if node is GPUParticles3D:
		var gp := node as GPUParticles3D
		if gp.visibility_range_end <= 0.0:
			gp.visibility_range_end = 580.0
			gp.visibility_range_end_margin = 70.0
			hlod_tagged_count += 1
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.visibility_range_end <= 0.0:
			var ov := mi.material_override
			var is_beacon_glow := (ov is StandardMaterial3D and (ov as StandardMaterial3D).emission_enabled) or (ov is ShaderMaterial and str((ov as ShaderMaterial).shader.resource_path).contains("lighthouse"))
			var aabb := mi.mesh.get_aabb()
			var max_dim := maxf(aabb.size.x * absf(mi.scale.x), maxf(aabb.size.y * absf(mi.scale.y), aabb.size.z * absf(mi.scale.z)))
			if max_dim < 0.55 and not is_beacon_glow:
				mi.visibility_range_end = 165.0
				mi.visibility_range_end_margin = 25.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				hlod_tagged_count += 1
			elif max_dim < 1.8:
				mi.visibility_range_end = 950.0 if is_beacon_glow else 520.0
				mi.visibility_range_end_margin = 65.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				hlod_tagged_count += 1
			elif max_dim < 7.5 and not is_beacon_glow:
				mi.visibility_range_end = 1850.0
				mi.visibility_range_end_margin = 160.0
				hlod_tagged_count += 1
	for c in node.get_children():
		_tag_subtree(c)
