extends Node3D
## Sprint G5 · Scale & Performance Pass (MultiMesh Horizon Impostors & HLOD Budgets).
## Draws 32 distant Storm-Wall island silhouettes & 48 high-altitude cumulus banks in just
## 2 GPU MultiMesh draw calls, and enforces distance-based HLOD culling across distant port clutter.

const Palette = preload("res://game/palette.gd")

var isle_impostors: MultiMeshInstance3D
var cloud_impostors: MultiMeshInstance3D
var hlod_tagged_count := 0

func setup(cloud_mat: Material = null) -> void:
	_build_isle_impostors()
	_build_cloud_impostors(cloud_mat)

func _build_isle_impostors() -> void:
	var mm := MultiMesh.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.62
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 10
	cm.rings = 1
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = 32

	var rng := RandomNumberGenerator.new()
	rng.seed = 251226
	for i in 32:
		var ang := float(i) * (TAU / 32.0) + rng.randf_range(-0.06, 0.06)
		var rad := rng.randf_range(5850.0, 8200.0)
		var sx := rng.randf_range(190.0, 410.0)
		var sy := rng.randf_range(240.0, 510.0)
		var sz := rng.randf_range(170.0, 360.0)
		var pos := Vector3(cos(ang) * rad, sy * 0.44 - 18.0, sin(ang) * rad)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sx, sy, sz))
		mm.set_instance_transform(i, Transform3D(b, pos))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#596e7d")
	mat.roughness = 0.96
	mat.metallic = 0.0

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
		var rad := rng.randf_range(2950.0, 6800.0)
		var sx := rng.randf_range(260.0, 520.0)
		var sy := rng.randf_range(42.0, 88.0)
		var sz := rng.randf_range(210.0, 440.0)
		var pos := Vector3(cos(ang) * rad, rng.randf_range(220.0, 390.0), sin(ang) * rad)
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
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.visibility_range_end <= 0.0:
			var aabb := mi.mesh.get_aabb()
			var max_dim := maxf(aabb.size.x * absf(mi.scale.x), maxf(aabb.size.y * absf(mi.scale.y), aabb.size.z * absf(mi.scale.z)))
			if max_dim < 1.8:
				mi.visibility_range_end = 950.0
				mi.visibility_range_end_margin = 90.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				hlod_tagged_count += 1
			elif max_dim < 7.5:
				mi.visibility_range_end = 2400.0
				mi.visibility_range_end_margin = 180.0
				hlod_tagged_count += 1
	for c in node.get_children():
		_tag_subtree(c)
