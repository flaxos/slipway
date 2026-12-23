extends Node3D
## Phase L2 · 3D View for Balloon-Hoist Salvage (submerged Pre-Surge relics, rising bubbles,
## taut vertical hoist chain up to the lifting Hot-Spring Lift Balloon, dripping spray & sling).

const SalvageHoist = preload("res://game/salvage_hoist.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Palette = preload("res://game/palette.gd")

var _views: Dictionary = {}  # id -> {root, body, bubbles, chain, sling, beacon, spray}

func _mat(col: Color, rough := 0.55, metal := 0.0, glow := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, sz: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, rt: float, rb: float, h: float, p: Vector3, m: Material, sides := 12, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _sphere(parent: Node3D, r: float, p: Vector3, m: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _ready() -> void:
	for s in SalvageHoist.SITES:
		_build_site(s)

func _build_site(s: Dictionary) -> void:
	var sid := str(s["id"])
	var root := Node3D.new()
	root.name = "Relic_" + sid
	var base: Vector3 = s["pos"]
	root.position = Vector3(base.x, 0.0, base.z)
	add_child(root)

	var brass := _mat(Palette.BRASS, 0.36, 0.68)
	var bronze := _mat(Color("#7a5832"), 0.52, 0.55)
	var dark_iron := _mat(Color("#252d35"), 0.58, 0.60)
	var glow_cyan := _mat(Color("#72f0e6"), 0.25, 0.0, 2.2, 0.85)
	var glow_amber := _mat(Palette.AMBER_GLOW, 0.28, 0.0, 2.8)
	var bubble_m := _mat(Color("#e8f8fb"), 0.2, 0.0, 0.6, 0.72)
	var wood: Material = LivingWorld.make_timber_material(Color("#7a5638"), 0.72)

	var body := Node3D.new()
	body.position = Vector3(0.0, base.y, 0.0)
	root.add_child(body)

	match str(s["shape"]):
		"turbine":
			_cyl(body, 2.9, 2.9, 5.2, Vector3(0, 1.4, 0), bronze, 14, Vector3(0, 0, PI * 0.5))
			_cyl(body, 3.25, 3.25, 0.7, Vector3(-2.3, 1.4, 0), brass, 14, Vector3(0, 0, PI * 0.5))
			_cyl(body, 3.25, 3.25, 0.7, Vector3(2.3, 1.4, 0), brass, 14, Vector3(0, 0, PI * 0.5))
			_cyl(body, 1.2, 1.6, 2.2, Vector3(0, 3.8, 0), glow_cyan, 10)
		"bathysphere":
			_sphere(body, 3.2, Vector3(0, 2.2, 0), bronze)
			for i in 4:
				var a := float(i) * PI * 0.5
				_cyl(body, 0.85, 0.85, 0.7, Vector3(cos(a) * 3.05, 2.2, sin(a) * 3.05), glow_cyan, 10, Vector3(0, -a, PI * 0.5))
			_cyl(body, 1.3, 1.6, 1.4, Vector3(0, 5.2, 0), brass, 12)
		_:
			# Sunken dirigible gondola hull
			_box(body, Vector3(4.4, 3.4, 10.2), Vector3(0, 1.6, 0), wood)
			_box(body, Vector3(4.7, 0.65, 10.5), Vector3(0, 3.0, 0), brass)
			_box(body, Vector3(2.2, 1.4, 2.2), Vector3(0, 1.8, 4.3), glow_cyan)
			_cyl(body, 0.55, 0.55, 2.6, Vector3(0, 4.4, 0), dark_iron, 10)

	# Floating wooden salvage sling + pulsing recovery beacon once surfaced
	var sling := Node3D.new()
	sling.visible = false
	body.add_child(sling)
	for sx in [-3.4, 3.4]:
		_box(sling, Vector3(0.85, 0.75, 7.6), Vector3(sx, -0.35, 0), wood)
	for sz in [-3.3, 3.3]:
		_box(sling, Vector3(7.6, 0.55, 0.75), Vector3(0, -0.35, sz), brass)
	var beacon := _sphere(sling, 0.95, Vector3(0, 6.2, 0), glow_amber)
	_cyl(sling, 0.14, 0.18, 5.6, Vector3(0, 3.4, 0), dark_iron, 8)

	# Surface bubble ring signaling where a sunken relic sits below
	var bubbles: Array[Node3D] = []
	var b_root := Node3D.new()
	root.add_child(b_root)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var b := _sphere(b_root, 0.42 + float(i % 3) * 0.18, Vector3(cos(a) * (3.8 + float(i % 2) * 2.2), 1.0, sin(a) * (3.8 + float(i % 2) * 2.2)), bubble_m)
		bubbles.append(b)
	var marker := _cyl(b_root, 6.5, 6.5, 0.22, Vector3(0, 0.95, 0), _mat(Color("#5ceee4"), 0.35, 0.0, 1.4, 0.32), 20)
	marker.name = "SurfaceRing"

	# Vertical taut hoist chain + dripping spray while actively winched by a balloon
	var chain := _cyl(root, 0.28, 0.28, 1.0, Vector3.ZERO, dark_iron, 8)
	chain.visible = false
	var spray := Node3D.new()
	spray.visible = false
	body.add_child(spray)
	for k in 6:
		var sa := TAU * float(k) / 6.0
		_sphere(spray, 0.46, Vector3(cos(sa) * 2.4, -1.2 - float(k % 3) * 1.1, sin(sa) * 2.4), bubble_m)

	_views[sid] = {
		"root": root, "body": body, "bubbles": bubbles, "b_root": b_root,
		"chain": chain, "sling": sling, "beacon": beacon, "spray": spray,
	}

func sync(salvage_hoist, rigging, clock: float) -> void:
	for s in SalvageHoist.SITES:
		var sid := str(s["id"])
		var v: Dictionary = _views[sid]
		var st: Dictionary = salvage_hoist.site_state(sid)
		var kind := str(st["state"])
		var root: Node3D = v["root"]
		if kind == "recovered":
			root.visible = false
			continue
		root.visible = true
		var body: Node3D = v["body"]
		var wp: Vector3 = salvage_hoist.relic_world_pos(sid)
		var bob := sin(clock * 1.8 + wp.x * 0.01) * (0.28 if kind == "surfaced" else 0.08)
		body.position.y = wp.y + bob
		body.rotation.z = sin(clock * 1.3 + wp.z * 0.02) * (0.045 if kind == "hoisting" else 0.02)

		var b_root: Node3D = v["b_root"]
		b_root.visible = (kind == "submerged" or kind == "hoisting")
		if b_root.visible:
			var bubbles: Array = v["bubbles"]
			for i in bubbles.size():
				var rise := fposmod(clock * 1.8 + float(i) * 0.65, 4.2)
				var b: Node3D = bubbles[i]
				b.position.y = 0.25 + rise * 0.45
				b.scale = Vector3.ONE * (1.2 - rise * 0.22)
			var ring := b_root.get_node_or_null("SurfaceRing") as Node3D
			if ring != null:
				var pulse := 1.0 + 0.14 * sin(clock * 2.8)
				ring.scale = Vector3(pulse, 1.0, pulse)

		var sling: Node3D = v["sling"]
		sling.visible = (kind == "surfaced")
		var beacon: Node3D = v["beacon"]
		if sling.visible:
			beacon.scale = Vector3.ONE * (0.88 + 0.26 * maxf(0.0, sin(clock * 4.5)))

		var spray: Node3D = v["spray"]
		spray.visible = (kind == "hoisting")
		if spray.visible:
			spray.position.y = -fposmod(clock * 5.0, 3.2)

		var chain: MeshInstance3D = v["chain"]
		if kind == "hoisting" and rigging != null:
			var bn: Dictionary = rigging.node_by_id(str(st["balloon_id"]))
			if not bn.is_empty():
				var b_top: Vector3 = rigging.node_world_pos(bn) + Vector3.UP * salvage_hoist.balloon_hoist_dip(str(bn["id"]))
				var rel_top := Vector3(0.0, body.position.y + 3.2, 0.0)
				var local_b := b_top - root.position
				var delta := local_b - rel_top
				var ln := delta.length()
				if ln > 1.0:
					chain.visible = true
					chain.position = (rel_top + local_b) * 0.5
					chain.scale = Vector3(1.0, ln, 1.0)
					var up_dir := delta / ln
					var side := up_dir.cross(Vector3.RIGHT)
					if side.length_squared() < 0.001:
						side = up_dir.cross(Vector3.FORWARD)
					side = side.normalized()
					var fwd := side.cross(up_dir).normalized()
					chain.basis = Basis(side, up_dir, fwd)
				else:
					chain.visible = false
			else:
				chain.visible = false
		else:
			chain.visible = false
