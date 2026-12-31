extends RefCounted
## Sprint W1 · Modular Reusable TerrainStamp Kit (Cliffs, Caves, Sea Stacks, Sea Arches & Build Plateaus).
## Shared across First Light Bay rebuild (W1), Living Archipelago hubs (P7-G4), and Procgen Frontier (W2-G5).

const Archipelago = preload("res://game/terrain/archipelago.gd")
const Contact = preload("res://game/shore_contact.gd")
const Palette = preload("res://game/palette.gd")

static func _rock_mat(tint := Color(1, 1, 1)) -> Material:
	var m := Archipelago.shared_rock_material()
	if tint == Color(1, 1, 1):
		return m
	if m is ShaderMaterial:
		var dup := (m as ShaderMaterial).duplicate() as ShaderMaterial
		var b: Color = dup.get_shader_parameter("base_tint")
		if b != Color():
			dup.set_shader_parameter("base_tint", b.lerp(tint, 0.35))
		return dup
	return m

static func _moss_mat(col := Palette.SAGE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.88
	return m

static func add_rim_bushes(parent: Node3D, center: Vector3, radius_x: float, radius_z: float, top_y: float, bush_col := Palette.SAGE, seed_val := 101, count := 10) -> MultiMeshInstance3D:
	# Stylized multi-lobe Ghibli cliff foliage clusters along cliff rims (1 MultiMesh draw call).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lobes := [
		[Vector3(0.0, 0.24, 0.0), 0.72, Color(1.06, 1.08, 1.02)],
		[Vector3(-0.48, 0.08, 0.22), 0.56, Color(0.84, 0.90, 0.82)],
		[Vector3(0.46, 0.05, -0.24), 0.54, Color(0.76, 0.84, 0.76)],
	]
	for lobe in lobes:
		var offset: Vector3 = lobe[0] as Vector3
		var rad: float = float(lobe[1])
		var tint: Color = lobe[2] as Color
		var sp := SphereMesh.new()
		sp.radius = rad
		sp.height = rad * 1.48
		sp.radial_segments = 7
		sp.rings = 3
		var arrays := sp.get_mesh_arrays()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idxs: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for ii in idxs:
			var v := verts[ii] + offset
			var grad := clampf(0.74 + v.y * 0.42, 0.52, 1.15)
			st.set_color(Color(tint.r * grad, tint.g * grad, tint.b * grad, 1.0))
			st.set_normal(norms[ii])
			st.add_vertex(v)
	var bush_mesh := st.commit()

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bush_mesh
	mm.instance_count = maxi(count, 1)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in mm.instance_count:
		var ang := (float(i) / float(mm.instance_count)) * TAU + rng.randf_range(-0.24, 0.24)
		var r_frac := rng.randf_range(0.55, 0.95)
		var pos := center + Vector3(cos(ang) * radius_x * r_frac, top_y + rng.randf_range(-0.22, 0.14), sin(ang) * radius_z * r_frac)
		var sc := rng.randf_range(0.95, 2.25)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * rng.randf_range(0.95, 1.4), sc * rng.randf_range(0.72, 1.08), sc * rng.randf_range(0.95, 1.4)))
		mm.set_instance_transform(i, Transform3D(b, pos))
		var warm := rng.randf_range(0.72, 1.12)
		mm.set_instance_color(i, Color(0.74 * warm, 0.92 * warm, 0.72 * warm, 1.0))

	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = bush_col
	bmat.vertex_color_use_as_albedo = true
	bmat.roughness = 0.90

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CliffBushes"
	mmi.multimesh = mm
	mmi.material_override = bmat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

static func _glow_mat(col: Color, energy := 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

static func _faceted_cylinder(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func build_sea_stack(builder, parent: Node3D, label: String, local_pos: Vector3, radius: float, height: float, phase := 0.0, mat: Material = null) -> Node3D:
	var rmat: Material = mat if mat != null else _rock_mat()
	var n := Node3D.new()
	n.name = "StampStack_" + label
	n.position = local_pos
	parent.add_child(n)
	if builder != null and builder.has_method("mesa_landform"):
		var main_m: MeshInstance3D = builder.mesa_landform(label, Vector3.ZERO, Vector2(radius, radius * 0.92), height, phase, 24, 12, 0.42, 0.44)
		main_m.material_override = rmat
		var sh_m: MeshInstance3D = builder.mesa_landform(label + "_Sh", Vector3(radius * 0.55, -1.0, radius * 0.25), Vector2(radius * 0.56, radius * 0.48), height * 0.45, phase + 1.4, 18, 8, 0.55, 0.4)
		sh_m.material_override = rmat
		if main_m.get_parent() != null:
			main_m.reparent(n, false)
		if sh_m.get_parent() != null:
			sh_m.reparent(n, false)
	else:
		_faceted_cylinder(n, radius * 0.45, radius, height, Vector3(0, height * 0.5, 0), rmat, 9)
	return n

static func build_plateau(parent: Node3D, world_origin: Vector3, label: String, local_pos: Vector3, half_xz: Vector2, height: float, mat: Material = null, moss_col := Palette.SAGE, add_sockets := true, add_bushes := true) -> Dictionary:
	var rmat: Material = mat if mat != null else _rock_mat()
	var n := Node3D.new()
	n.name = "StampPlateau_" + label
	n.position = local_pos
	parent.add_child(n)

	var top_y := local_pos.y + height
	var w := half_xz.x * 2.0
	var d := half_xz.y * 2.0
	var rx := maxf(w, d) * 0.56
	# Sculpted octagonal basalt cliff base + tapered terrace shoulder + bevelled meadow rim & bush clusters
	_faceted_cylinder(n, rx * 0.94, rx * 1.08, height + 4.0, Vector3(0, height * 0.5 - 2.0, 0), rmat, 10, Vector3(0, 0.25, 0))
	_faceted_cylinder(n, rx * 1.02, rx * 0.90, height * 0.42, Vector3(0, height * 0.72, 0), rmat, 10, Vector3(0, 0.65, 0))
	var crown_shoulder := _faceted_cylinder(n, rx * 0.88, rx * 1.00, 1.4, Vector3(0, height - 0.68, 0), rmat, 12, Vector3(0, 0.25, 0))
	crown_shoulder.scale = Vector3(w / (rx * 1.72), 1.0, d / (rx * 1.72))
	if add_bushes:
		add_rim_bushes(n, Vector3.ZERO, half_xz.x * 0.82, half_xz.y * 0.82, height - 0.05, moss_col, int(absf(local_pos.x * 13.0 + local_pos.z * 7.0)) + 17, 18)

	var s := BoxShape3D.new()
	s.size = Vector3(w + 1.8, height + 1.0, d + 1.8)
	Contact.solid(n, s, Vector3(0, height * 0.5 - 0.5, 0), Contact.TERRAIN)

	var surf := [
		local_pos.x - half_xz.x, local_pos.x + half_xz.x,
		local_pos.z - half_xz.y, local_pos.z + half_xz.y,
		top_y, label, false,
	]
	var sockets: Array[Dictionary] = []
	if add_sockets:
		sockets.append({"offset": Vector3(local_pos.x, top_y, local_pos.z), "dir": Vector3(0.0, 1.0, 0.0), "accepts": ["shelter", "lookout", "turret", "building", "rig_mount", "winch", "beacon", "workshop"]})
		sockets.append({"offset": Vector3(local_pos.x, top_y, local_pos.z - half_xz.y), "dir": Vector3(0.0, 0.0, -1.0), "accepts": ["dock", "walkway", "bridge", "rig_mount", "turret", "lift"]})
	return {"node": n, "surface": surf, "sockets": sockets, "world_center": world_origin + Vector3(local_pos.x, top_y, local_pos.z)}

static func build_cliff_shelf(parent: Node3D, label: String, local_pos: Vector3, half_xz: Vector2, top_y: float, mat: Material = null, add_sockets := true) -> Dictionary:
	return build_plateau(parent, Vector3.ZERO, label, Vector3(local_pos.x, 0.0, local_pos.z), half_xz, top_y, mat, Color("#73995f"), add_sockets)

static func build_cave_mesa(parent: Node3D, label: String, local_pos: Vector3, half_xz: Vector2, height: float, cave_facing_yaw := 0.0, mat: Material = null) -> Dictionary:
	var rmat: Material = mat if mat != null else _rock_mat()
	var n := Node3D.new()
	n.name = "StampCaveMesa_" + label
	n.position = local_pos
	n.rotation.y = -cave_facing_yaw
	parent.add_child(n)

	var w := half_xz.x * 2.0
	var d := half_xz.y * 2.0
	var mouth_w := minf(w * 0.44, 15.0)
	var arch_h := minf(height * 0.46, 12.5)
	var wall_w := (w - mouth_w) * 0.5

	# Two thick flanking rock piers framing an open water/shore cave gallery!
	for sx_v in [-1.0, 1.0]:
		var sx := float(sx_v)
		var px: float = sx * (mouth_w * 0.5 + wall_w * 0.5)
		_box(n, Vector3(wall_w, height, d), Vector3(px, height * 0.5, 0), rmat)
		var sh := BoxShape3D.new()
		sh.size = Vector3(wall_w, height, d)
		Contact.solid(n, sh, Vector3(px, height * 0.5, 0), Contact.TERRAIN)

	# Back cliff wall behind the recessed cave pocket + high bridged roof slab
	_box(n, Vector3(w, height, d * 0.34), Vector3(0, height * 0.5, d * 0.33), rmat)
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(w, height, d * 0.34)
	Contact.solid(n, bsh, Vector3(0, height * 0.5, d * 0.33), Contact.TERRAIN)

	var roof_h := maxf(4.0, height - arch_h)
	_box(n, Vector3(w, roof_h, d), Vector3(0, arch_h + roof_h * 0.5, 0), rmat)
	_faceted_cylinder(n, maxf(w, d) * 0.44, maxf(w, d) * 0.52, 1.1, Vector3(0, height + 0.15, 0), rmat, 10)
	add_rim_bushes(n, Vector3.ZERO, half_xz.x * 0.78, half_xz.y * 0.78, height + 0.45, Palette.SAGE, int(absf(local_pos.x * 17.0 + local_pos.z)) + 31, 14)
	var rsh := BoxShape3D.new()
	rsh.size = Vector3(w, roof_h, d)
	Contact.solid(n, rsh, Vector3(0, arch_h + roof_h * 0.5, 0), Contact.TERRAIN)

	# Interior mineral crystal / sea-smuggler lantern sconces deep inside cave opening
	for cx in [-mouth_w * 0.36, mouth_w * 0.36]:
		var crystal := _box(n, Vector3(0.9, 1.8, 0.9), Vector3(cx, 2.2, d * 0.08), _glow_mat(Color("#54e6c8"), 1.5), Vector3(0.2, 0.4, 0.15))
		crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lantern := _box(n, Vector3(0.45, 0.55, 0.45), Vector3(0.0, arch_h - 1.1, -d * 0.36), _glow_mat(Palette.AMBER_GLOW, 2.0))
	lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return {"node": n, "mouth_width": mouth_w, "arch_height": arch_h}

static func build_sea_arch(parent: Node3D, label: String, local_pos: Vector3, span_width: float, arch_height: float, yaw := 0.0, mat: Material = null) -> Dictionary:
	var rmat: Material = mat if mat != null else _rock_mat()
	var n := Node3D.new()
	n.name = "StampSeaArch_" + label
	n.position = local_pos
	n.rotation.y = -yaw
	parent.add_child(n)

	var leg_w := clampf(span_width * 0.28, 7.5, 14.0)
	var leg_d := clampf(span_width * 0.38, 10.0, 18.0)
	var half_gap := span_width * 0.5 + leg_w * 0.5

	for sx_v in [-1.0, 1.0]:
		var sx := float(sx_v)
		var lp := Vector3(sx * half_gap, arch_height * 0.5 - 2.0, 0.0)
		_faceted_cylinder(n, leg_w * 0.68, leg_w * 1.15, arch_height + 6.0, lp, rmat, 9, Vector3(0, sx * 0.4, -sx * 0.08))
		_faceted_cylinder(n, leg_w * 0.52, leg_w * 0.85, arch_height * 0.65, Vector3(sx * (half_gap + leg_w * 0.45), arch_height * 0.32 - 2.0, 0.0), rmat, 8)
		var lsh := BoxShape3D.new()
		lsh.size = Vector3(leg_w * 1.45, arch_height + 6.0, leg_d * 1.25)
		Contact.solid(n, lsh, lp, Contact.TERRAIN)

	# Vaulted tapered arch crown with bevelled rock parapet & cliff bush clusters
	var bridge_h := 9.5
	var bridge_y := arch_height + bridge_h * 0.5
	var arch_top := _faceted_cylinder(n, (span_width + leg_w * 1.9) * 0.54, (span_width + leg_w * 2.3) * 0.56, bridge_h, Vector3(0, bridge_y, 0), rmat, 10)
	arch_top.scale = Vector3(1.0, 1.0, leg_d / (span_width * 0.65))
	var crown_rock := _faceted_cylinder(n, (span_width + leg_w * 1.35) * 0.48, (span_width + leg_w * 1.75) * 0.52, 1.5, Vector3(0, arch_height + bridge_h + 0.4, 0), rmat, 10)
	crown_rock.scale = Vector3(1.0, 1.0, (leg_d * 0.85) / (span_width * 0.65))
	add_rim_bushes(n, Vector3.ZERO, (span_width + leg_w) * 0.42, leg_d * 0.36, arch_height + bridge_h + 0.8, Color("#497543"), int(absf(local_pos.x * 19.0 + local_pos.z)) + 53, 8)
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(span_width + leg_w * 2.2, bridge_h, leg_d * 0.86)
	Contact.solid(n, bsh, Vector3(0, bridge_y, 0), Contact.TERRAIN)

	# Warm cliffside navigation flare on inner buttress so players spy the fly-through corridor from afar
	_box(n, Vector3(0.55, 0.7, 0.55), Vector3(-span_width * 0.48, 8.5, 0.0), _glow_mat(Palette.AMBER_GLOW, 1.8))
	return {"node": n, "clearance": arch_height, "span": span_width}
