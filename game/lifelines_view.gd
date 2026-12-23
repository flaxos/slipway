extends Node3D
## Lifelines · in-world presentation of stranded vs reconnected island communities.
## Before: red distress beacon, dark island, glowing anchor-zone rings that tell you where to build.
## After: warm lamps, villagers on the quay, goods riding the line, and a per-island landmark wake-up.

const Lifelines = preload("res://game/lifelines.gd")
const Palette = preload("res://game/palette.gd")

const BARGE_ROUTES := [
	{"id": "barge_kiln_wren", "req": ["kiln_fuel", "wren_lift"], "name": "Kiln–Wren Ferry", "a": Vector3(145.0, 0.9, -290.0), "b": Vector3(810.0, 0.9, -252.0), "speed": 0.018},
	{"id": "barge_wren_lantern", "req": ["wren_lift", "lantern_moor"], "name": "Wren–Lantern Barge", "a": Vector3(-80.0, 0.9, -365.0), "b": Vector3(-1020.0, 0.9, -515.0), "speed": 0.015},
	{"id": "barge_kiln_solstice", "req": ["kiln_fuel", "solstice_exchange"], "name": "Kiln–Solstice Supply", "a": Vector3(1420.0, 0.9, -380.0), "b": Vector3(2760.0, 0.9, -460.0), "speed": 0.014},
]

var _sites: Dictionary = {}
var _barges: Array[Dictionary] = []

func _mat(col: Color, glow := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col, alpha)
	m.roughness = 0.7
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, sz: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, segs := 12) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _sphere(parent: Node3D, r: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.75
	sm.radial_segments = 10
	sm.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _ring(parent: Node3D, center: Vector3, radius: float, m: Material) -> Node3D:
	var root := Node3D.new()
	root.position = center
	parent.add_child(root)
	var segs := 28
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var seg := _box(root, Vector3(p0.distance_to(p1) * 0.62, 0.5, 1.2), (p0 + p1) * 0.5, m)
		seg.rotation.y = -atan2(p1.z - p0.z, p1.x - p0.x)
	return root

func _label(parent: Node3D, txt: String, pos: Vector3, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font_size = 46
	l.outline_size = 8
	l.outline_modulate = Color(Palette.INK, 0.92)
	l.modulate = col
	l.pixel_size = 0.04
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	parent.add_child(l)
	return l

func _villager(parent: Node3D, pos: Vector3, coat: Color) -> Node3D:
	var v := Node3D.new()
	v.position = pos
	parent.add_child(v)
	_box(v, Vector3(0.5, 0.7, 0.32), Vector3(0, 1.05, 0), _mat(coat))
	_box(v, Vector3(0.42, 0.7, 0.26), Vector3(0, 0.35, 0), _mat(Color("#2a343d")))
	_box(v, Vector3(0.34, 0.36, 0.34), Vector3(0, 1.6, 0), _mat(Color("#e2b893")))
	return v

func _ready() -> void:
	for s in Lifelines.SITES:
		_build_site(s)
	_build_barges()

func _build_barges() -> void:
	var timber := _mat(Color("#7c593c"))
	var dark_hull := _mat(Color("#473427"))
	var brass := _mat(Palette.BRASS)
	var warm := _mat(Palette.LANTERN, 2.2)
	var crate_m := _mat(Color("#a8783e"))
	for spec in BARGE_ROUTES:
		var b := Node3D.new()
		b.name = str(spec["id"])
		b.visible = false
		add_child(b)
		_box(b, Vector3(5.6, 1.8, 13.5), Vector3(0, 0.4, 0), dark_hull)
		_box(b, Vector3(5.0, 0.5, 12.6), Vector3(0, 1.4, 0), timber)
		_box(b, Vector3(3.6, 2.6, 4.2), Vector3(0, 2.8, 2.4), timber)
		_cyl(b, 0.5, 0.6, 3.6, Vector3(0, 4.8, 2.2), brass, 8)
		_box(b, Vector3(1.8, 1.3, 1.8), Vector3(-1.0, 2.2, -2.5), crate_m)
		_box(b, Vector3(1.5, 1.1, 1.5), Vector3(1.1, 2.1, -2.2), crate_m)
		_box(b, Vector3(0.85, 0.85, 0.85), Vector3(0, 2.6, -6.4), warm)
		_barges.append({"node": b, "spec": spec, "pos": spec["a"], "active": false})

func active_barge_positions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bd in _barges:
		if bool(bd["active"]):
			out.append({"name": str(bd["spec"]["name"]), "pos": bd["pos"]})
	return out

func _build_site(s: Dictionary) -> void:
	var sid := str(s["id"])
	var root := Node3D.new()
	root.name = "Lifeline_" + sid
	add_child(root)
	var za: Dictionary = s["a"]
	var zb: Dictionary = s["b"]
	var a_pos: Vector3 = za["pos"]
	var b_pos: Vector3 = zb["pos"]
	var ring_red := _mat(Color("#ff5a3c"), 1.6, 0.85)
	var ring_amber := _mat(Palette.AMBER_GLOW, 1.8, 0.9)
	var ring_a := _ring(root, a_pos + Vector3.UP * 0.6, minf(float(za["r"]), 60.0), ring_red)
	var ring_b := _ring(root, b_pos + Vector3.UP * 0.6, minf(float(zb["r"]), 60.0), ring_red)
	var label_a := _label(root, str(za["label"]).to_upper(), a_pos + Vector3.UP * 16.0, Color("#ffc9a8"))
	var label_b := _label(root, str(zb["label"]).to_upper(), b_pos + Vector3.UP * 18.0, Color("#ffc9a8"))

	# Island beacon: red distress flare before, warm harbour lantern after.
	var island_pos: Vector3 = b_pos if str(s["mode"]) == "connect" else a_pos + Vector3(-22.0, 0.0, -10.0)
	var beacon := Node3D.new()
	beacon.position = island_pos
	root.add_child(beacon)
	_cyl(beacon, 0.25, 0.32, 9.0, Vector3(0, 4.5, 0), _mat(Color("#4a3628")))
	var flare_mat := _mat(Color("#ff3b2a"), 3.0)
	var flare := _box(beacon, Vector3(1.1, 1.1, 1.1), Vector3(0, 9.6, 0), flare_mat)
	var pennant := _box(beacon, Vector3(0.1, 1.6, 3.2), Vector3(0, 7.6, 1.7), _mat(Color("#b8322a")))
	var stranded_lbl := _label(beacon, "%s · STRANDED" % str(s["island"]).to_upper(), Vector3(0, 14.0, 0), Color("#ff8a70"))

	# Restored set dressing (hidden until the community is reconnected)
	var after := Node3D.new()
	after.visible = false
	root.add_child(after)
	var warm := _mat(Palette.LANTERN, 2.4)
	var lamp_line := 5
	for i in lamp_line:
		var t := float(i) / float(lamp_line - 1)
		var lp := island_pos.lerp(island_pos + Vector3(14.0, 0.0, 8.0), t)
		_cyl(after, 0.12, 0.16, 3.2, lp + Vector3(0, 1.6, 0), _mat(Color("#3b2b20")))
		_box(after, Vector3(0.6, 0.6, 0.6), lp + Vector3(0, 3.4, 0), warm)
	var coats := [Color("#8b5a3c"), Color("#2f636b"), Color("#9c4f3d"), Color("#547855")]
	var villagers: Array[Node3D] = []
	for i in 4:
		villagers.append(_villager(after, island_pos + Vector3(3.0 + float(i) * 2.2, 0.0, 4.0 + float(i % 2) * 1.5), coats[i]))
	var landmark := Node3D.new()
	landmark.position = island_pos
	after.add_child(landmark)
	var spinner: Node3D = null
	match sid:
		"kiln_fuel":
			# Boiler house wakes: glowing furnace mouth and a tall working chimney plume.
			_box(landmark, Vector3(8.0, 6.0, 7.0), Vector3(-10.0, 3.0, -6.0), _mat(Color("#5a4436")))
			_box(landmark, Vector3(3.0, 2.0, 0.3), Vector3(-10.0, 2.2, -2.4), _mat(Color("#ff7a2a"), 3.2))
			_cyl(landmark, 0.9, 1.2, 12.0, Vector3(-12.0, 9.0, -8.0), _mat(Color("#3a3230")))
			for k in 5:
				var puff := _sphere(landmark, 1.8 + k * 0.55, Vector3(-12.0 + k * 0.8, 16.0 + k * 3.4, -8.0), _mat(Color("#e8e2d9"), 0.0, 0.52 - k * 0.08))
				puff.name = "Puff%d" % k
		"wren_lift":
			# Cliff-top village lamps come on along the ledge.
			for k in 6:
				_box(landmark, Vector3(0.7, 0.7, 0.7), Vector3(-14.0 + k * 5.5, 4.2, -6.0 + (k % 2) * 3.0), warm)
				_cyl(landmark, 0.1, 0.14, 3.8, Vector3(-14.0 + k * 5.5, 1.9, -6.0 + (k % 2) * 3.0), _mat(Color("#3b2b20")))
		"lantern_moor":
			# The raft lighthouse is lit with a sweeping beam.
			_cyl(landmark, 1.6, 2.4, 18.0, Vector3(0, 9.0, 0), _mat(Palette.SAIL))
			_cyl(landmark, 2.0, 2.0, 2.4, Vector3(0, 19.0, 0), _mat(Palette.LANTERN, 3.0))
			spinner = Node3D.new()
			spinner.position = Vector3(0, 19.0, 0)
			landmark.add_child(spinner)
			var beam := _box(spinner, Vector3(1.6, 1.6, 70.0), Vector3(0, 0, 36.0), _mat(Color("#ffe6a8"), 2.0, 0.22))
			beam.name = "Beam"
		"solstice_exchange":
			# Steam condenser & twin brass crane masts below Solstice!
			_cyl(landmark, 3.2, 3.8, 7.5, Vector3(-6.0, 3.8, -4.0), _mat(Palette.BRASS))
			_cyl(landmark, 1.4, 1.8, 12.0, Vector3(-6.0, 10.0, -4.0), _mat(Color("#52f0df"), 1.9))
			_cyl(landmark, 0.45, 0.65, 11.0, Vector3(6.0, 5.5, 2.0), _mat(Color("#3a3230")))
			_box(landmark, Vector3(1.0, 1.0, 9.5), Vector3(6.0, 10.5, -2.5), _mat(Palette.BRASS))
		"deadmans_watch":
			# Sandstone arch watchtower with burning brass beacon!
			_box(landmark, Vector3(6.2, 12.0, 6.2), Vector3(0, 6.0, 0), _mat(Color("#5e4232")))
			_box(landmark, Vector3(7.2, 1.6, 7.2), Vector3(0, 12.5, 0), _mat(Palette.BRASS))
			_box(landmark, Vector3(2.2, 2.4, 2.2), Vector3(0, 14.5, 0), warm)
			_box(landmark, Vector3(0.2, 2.8, 6.0), Vector3(3.8, 10.0, 2.6), _mat(Color("#d94f3c")))
		"highspire_relay":
			# Brass bell-spire & rotating signal mirror crowning Highspire!
			_cyl(landmark, 1.2, 2.4, 16.0, Vector3(0, 8.0, 0), _mat(Palette.BRASS))
			_cyl(landmark, 2.2, 1.0, 3.2, Vector3(0, 15.0, 0), _mat(Palette.AMBER_GLOW, 2.4))
			spinner = Node3D.new()
			spinner.position = Vector3(0, 19.5, 0)
			landmark.add_child(spinner)
			_box(spinner, Vector3(5.6, 4.2, 0.5), Vector3.ZERO, _mat(Color("#f4f6f0"), 2.2))

	# Cascading Vitality Stages (grow organically as 3+ and 5+ lifelines come alive!)
	var stage_2 := Node3D.new()
	stage_2.position = island_pos
	stage_2.visible = false
	after.add_child(stage_2)
	var cottage_wall := _mat(Color("#c6976c"))
	var roof_t := _mat(Color("#ab4935"))
	for ci in 2:
		var cx := -14.0 + float(ci) * 26.0
		_box(stage_2, Vector3(5.4, 3.6, 4.8), Vector3(cx, 1.8, 10.0), cottage_wall)
		_box(stage_2, Vector3(6.2, 1.2, 5.6), Vector3(cx, 4.1, 10.0), roof_t)
		_box(stage_2, Vector3(1.5, 1.0, 0.14), Vector3(cx, 2.2, 12.45), warm)
	# Overhead pennant / laundry line strung between the new cottages
	for pi in 7:
		var pt := float(pi) / 6.0
		_box(stage_2, Vector3(0.9, 1.1, 0.12), Vector3(lerpf(-12.0, 12.0, pt), 6.2 - sin(pt * PI) * 1.4, 10.0), _mat(Color("#e8c874") if pi % 2 == 0 else Color("#d94f3c")))

	var stage_3 := Node3D.new()
	stage_3.position = island_pos
	stage_3.visible = false
	after.add_child(stage_3)
	for li in 9:
		var lt := float(li) / 8.0
		var lx := lerpf(-18.0, 18.0, lt)
		_box(stage_3, Vector3(0.85, 0.85, 0.85), Vector3(lx, 11.2 - sin(lt * PI) * 2.2, -3.0), warm)
	var mirror_mast := _cyl(stage_3, 0.35, 0.5, 14.0, Vector3(12.0, 7.0, -10.0), _mat(Palette.BRASS))
	mirror_mast.name = "SignalMirrorMast"
	_box(stage_3, Vector3(2.8, 2.8, 0.4), Vector3(12.0, 14.5, -10.0), _mat(Color("#dff6ff"), 2.4))

	# Goods carriages on the actual catenary cable are animated by RiggingView.
	_sites[sid] = {
		"spec": s, "ring_a": ring_a, "ring_b": ring_b, "label_a": label_a, "label_b": label_b,
		"ring_red": ring_red, "ring_amber": ring_amber, "beacon": beacon, "flare": flare, "flare_mat": flare_mat,
		"pennant": pennant, "stranded_lbl": stranded_lbl, "after": after, "villagers": villagers,
		"spinner": spinner, "landmark": landmark, "stage_2": stage_2, "stage_3": stage_3,
	}

func _set_ring(ring: Node3D, m: Material) -> void:
	for c in ring.get_children():
		(c as MeshInstance3D).material_override = m

func sync(lifelines, rigging, clock: float, rig_mode: bool) -> void:
	var vstage: int = lifelines.vitality_stage()
	for sid in _sites:
		var v: Dictionary = _sites[sid]
		var s: Dictionary = v["spec"]
		var done: bool = lifelines.is_restored(sid)
		var prog: Dictionary = Lifelines.site_progress(rigging, s)
		var ring_a: Node3D = v["ring_a"]
		var ring_b: Node3D = v["ring_b"]
		ring_a.visible = not done
		ring_b.visible = not done
		(v["label_a"] as Label3D).visible = not done and rig_mode
		(v["label_b"] as Label3D).visible = not done and rig_mode
		if not done:
			_set_ring(ring_a, v["ring_amber"] if bool(prog["a"]) else v["ring_red"])
			_set_ring(ring_b, v["ring_amber"] if bool(prog["b"]) else v["ring_red"])
			var pulse := 1.0 + 0.08 * sin(clock * 3.0)
			ring_a.scale = Vector3(pulse, 1.0, pulse)
			ring_b.scale = Vector3(pulse, 1.0, pulse)
		(v["flare"] as Node3D).visible = not done
		(v["pennant"] as Node3D).visible = not done
		(v["stranded_lbl"] as Label3D).visible = not done
		if not done:
			(v["flare_mat"] as StandardMaterial3D).emission_energy_multiplier = 1.2 + 2.4 * maxf(0.0, sin(clock * 5.0))
		var after: Node3D = v["after"]
		after.visible = done
		(v["stage_2"] as Node3D).visible = done and vstage >= 2
		(v["stage_3"] as Node3D).visible = done and vstage >= 3
		if not done:
			continue
		var vill: Array = v["villagers"]
		for i in vill.size():
			(vill[i] as Node3D).rotation.y = sin(clock * 0.8 + float(i)) * 0.9
		if v["spinner"] != null:
			(v["spinner"] as Node3D).rotation.y = clock * 0.9
		var lm: Node3D = v["landmark"]
		for k in 5:
			var puff := lm.get_node_or_null("Puff%d" % k) as Node3D
			if puff != null:
				var rise := fposmod(float(k) * 3.4 + clock * 2.4, 17.0)
				puff.position.y = 15.5 + rise
				puff.position.x = -12.0 + rise * 0.16

	# Animate automated Inter-Island Wooden Ferry Barges between restored pairs!
	for idx in _barges.size():
		var bd: Dictionary = _barges[idx]
		var spec: Dictionary = bd["spec"]
		var live := true
		for req_id in spec["req"]:
			if not lifelines.is_restored(str(req_id)):
				live = false
				break
		bd["active"] = live
		var bnode: Node3D = bd["node"]
		bnode.visible = live
		if not live:
			continue
		var ph := fposmod(clock * float(spec["speed"]) + float(idx) * 0.31, 1.0)
		var forward := ph < 0.5
		var t := (ph * 2.0) if forward else (2.0 - ph * 2.0)
		var pa: Vector3 = spec["a"]
		var pb: Vector3 = spec["b"]
		var pos := pa.lerp(pb, t)
		pos.y = 0.9 + sin(clock * 1.6 + float(idx) * 2.0) * 0.14
		var dir := (pb - pa) if forward else (pa - pb)
		bnode.position = pos
		bnode.rotation.y = atan2(dir.x, -dir.z)
		bd["pos"] = pos
