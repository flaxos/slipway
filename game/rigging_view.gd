extends Node3D
## 3D World View & Live Animator for Milestone R2 Aerial Rigging Contraptions:
## Wooden pontoons (growing waterfront homes when linked!), cliff winch pylons,
## spinning brass pulley towers, hoisting counterweight cliff-lifts, inflating 76 m
## Hot-Spring Lift Balloons with landable wooden sky-platforms, moored trader airships,
## moving pulley cargo carriages, live fly-the-line tow cable, and holographic build cursor.

const Rigging = preload("res://game/rigging.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Palette = preload("res://game/palette.gd")

var _mats: Dictionary = {}
var _node_views: Dictionary = {}   # id -> {root, kind, wheels, counterweight, lift_cage, cottage, docked_ship}
var _link_views: Dictionary = {}   # id -> {root, carriage, cable_mesh, a_id, b_id}
var _tow_line_mesh: ImmediateMesh
var _tow_line_inst: MeshInstance3D
var _ghost_root: Node3D
var _ghost_ring: MeshInstance3D
var _ghost_pillar: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _ghost_drop: MeshInstance3D

func _ready() -> void:
	_tow_line_mesh = ImmediateMesh.new()
	_tow_line_inst = MeshInstance3D.new()
	_tow_line_inst.mesh = _tow_line_mesh
	var tow_mat := StandardMaterial3D.new()
	tow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tow_mat.albedo_color = Palette.BRASS_BRIGHT
	tow_mat.emission_enabled = true
	tow_mat.emission = Palette.AMBER_GLOW
	tow_mat.emission_energy_multiplier = 1.4
	_tow_line_inst.material_override = tow_mat
	add_child(_tow_line_inst)

	_ghost_root = Node3D.new()
	_ghost_root.visible = false
	add_child(_ghost_root)
	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.albedo_color = Color(Palette.BRASS_BRIGHT, 0.55)
	var torus := TorusMesh.new()
	torus.inner_radius = 7.5
	torus.outer_radius = 9.0
	_ghost_ring = MeshInstance3D.new()
	_ghost_ring.mesh = torus
	_ghost_ring.material_override = ghost_mat
	_ghost_root.add_child(_ghost_ring)
	var beacon := CylinderMesh.new()
	beacon.top_radius = 0.5
	beacon.bottom_radius = 1.2
	beacon.height = 24.0
	_ghost_pillar = MeshInstance3D.new()
	_ghost_pillar.mesh = beacon
	_ghost_pillar.position = Vector3.UP * 12.0
	_ghost_pillar.material_override = ghost_mat
	_ghost_root.add_child(_ghost_pillar)
	_ghost_mat = ghost_mat
	# Plumb-line from the cursor height down to where the anchor will actually seat.
	var drop := CylinderMesh.new()
	drop.top_radius = 0.18
	drop.bottom_radius = 0.18
	drop.height = 1.0
	_ghost_drop = MeshInstance3D.new()
	_ghost_drop.mesh = drop
	_ghost_drop.material_override = ghost_mat
	_ghost_drop.visible = false
	add_child(_ghost_drop)

func set_ghost_state(valid: bool, cursor_pos: Vector3, seat_pos: Vector3, build_mode: bool) -> void:
	if _ghost_mat != null:
		_ghost_mat.albedo_color = Color("#6dffb0", 0.6) if valid else Color("#ff5a3c", 0.6)
	if _ghost_drop == null:
		return
	var gap := cursor_pos.y - seat_pos.y
	_ghost_drop.visible = build_mode and gap > 2.0
	if _ghost_drop.visible:
		_ghost_drop.position = Vector3(seat_pos.x, seat_pos.y + gap * 0.5, seat_pos.z)
		_ghost_drop.scale = Vector3(1.0, gap, 1.0)

func _mat(key: String, col: Color, rough := 0.84, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_node_mesh(rec: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = str(rec["id"])
	add_child(root)
	var kind := str(rec["kind"])
	var wood: Material = LivingWorld.make_timber_material(Color("#7c593c"), 0.78)
	var plank: Material = LivingWorld.make_timber_material(Color("#5e4635"), 0.62)
	var wall: Material = LivingWorld.make_timber_material(Color("#c6976c"), 1.05)
	var roof := _mat("rig_roof", Color("#ab4935"), 0.82)
	var brass := _mat("rig_brass", Palette.BRASS, 0.38, 0.62)
	var iron := _mat("rig_iron", Color("#282e36"), 0.62, 0.50)
	var rope := _mat("rig_rope", Color("#c9a568"), 0.90)
	var glow := _mat("rig_glow", Palette.AMBER_GLOW, 0.35, 0.0, 1.55)
	var silk_ivory: Material = LivingWorld.make_silk_material(Color("#f5e8cc"), Color("#bf4634"), Color("#e5a13c"), 0.0, 0.36)
	var silk_crimson: Material = LivingWorld.make_silk_material(Color("#f5e8cc"), Color("#bf4634"), Color("#e5a13c"), 1.0, 0.25)
	var silk_saffron: Material = LivingWorld.make_silk_material(Color("#e8a840"), Color("#bf4634"), Color("#f5d68a"), 0.0, 0.32)

	var wheels: Array[Node3D] = []
	var counterweight: Node3D = null
	var lift_cage: Node3D = null
	var cottage: Node3D = null
	var docked_ship: Node3D = null
	var turret_head: Node3D = null
	var beacon_ring: Node3D = null
	var windmill_rotor: Node3D = null
	var swivel_crane: Node3D = null

	match kind:
		"pontoon":
			_box(root, Vector3(13.0, 0.9, 11.0), Vector3.ZERO, wood)
			for sx in [-5.4, 5.4]:
				for sz in [-4.5, 4.5]:
					_cyl(root, 0.36, 0.42, 2.2, Vector3(sx, 0.8, sz), brass, 8)
			_cyl(root, 0.16, 0.22, 5.5, Vector3(5.0, 2.8, 4.0), iron, 8)
			_box(root, Vector3(0.7, 0.85, 0.7), Vector3(5.0, 5.8, 4.0), glow)
			# Waterfront cottage appears once linked to a working contraption!
			cottage = Node3D.new()
			cottage.position = Vector3(-1.5, 0.45, -1.0)
			cottage.visible = false
			root.add_child(cottage)
			_box(cottage, Vector3(6.2, 3.8, 5.4), Vector3(0, 1.9, 0), wall)
			for side in [-1.0, 1.0]:
				_box(cottage, Vector3(4.0, 0.28, 6.4), Vector3(side * 1.7, 4.4, 0), roof, Vector3(0, 0, -side * 0.40))
			_box(cottage, Vector3(1.8, 1.1, 0.12), Vector3(0, 2.2, 2.72), glow)
			# Swivel Harbour Crane (unlocked by Solstice Thermal Exchange on linked pontoons!)
			swivel_crane = Node3D.new()
			swivel_crane.position = Vector3(4.2, 0.5, -3.5)
			swivel_crane.visible = false
			root.add_child(swivel_crane)
			_cyl(swivel_crane, 0.45, 0.58, 7.2, Vector3(0, 3.6, 0), brass, 8)
			_box(swivel_crane, Vector3(0.55, 0.55, 7.4), Vector3(0, 7.1, -3.2), iron, Vector3(-0.22, 0, 0))
			_box(swivel_crane, Vector3(0.18, 3.2, 0.18), Vector3(0, 6.2, -6.4), rope)
			_box(swivel_crane, Vector3(1.1, 0.9, 1.1), Vector3(0, 4.3, -6.4), glow)

		"pylon":
			_box(root, Vector3(7.0, 1.6, 7.0), Vector3(0, 0.8, 0), iron)
			_box(root, Vector3(0.8, 14.5, 0.8), Vector3(-2.4, 7.6, 0), wood, Vector3(0, 0, -0.14))
			_box(root, Vector3(0.8, 14.5, 0.8), Vector3(2.4, 7.6, 0), wood, Vector3(0, 0, 0.14))
			_box(root, Vector3(4.8, 0.9, 1.2), Vector3(0, 14.2, 0), brass)
			var w := _cyl(root, 2.0, 2.0, 0.5, Vector3(0, 14.8, 0), brass, 14, Vector3(PI * 0.5, 0, 0))
			wheels.append(w)
			_box(root, Vector3(1.0, 1.2, 1.0), Vector3(0, 17.2, 0), glow)

		"pulley":
			_box(root, Vector3(8.5, 1.8, 8.5), Vector3(0, 0.9, 0), iron)
			for sx in [-2.8, 2.8]:
				_box(root, Vector3(0.9, 18.0, 0.9), Vector3(sx, 9.2, 0), iron)
			_box(root, Vector3(8.8, 1.4, 2.2), Vector3(0, 18.2, 0), brass)
			for sx in [-2.2, 2.2]:
				var pw := _cyl(root, 2.4, 2.4, 0.6, Vector3(sx, 18.2, 1.2), brass, 14, Vector3(PI * 0.5, 0, 0))
				wheels.append(pw)
			counterweight = Node3D.new()
			counterweight.position = Vector3(0, 8.0, 0)
			root.add_child(counterweight)
			_box(counterweight, Vector3(2.8, 3.4, 2.8), Vector3.ZERO, iron)
			_cyl(counterweight, 0.15, 0.15, 9.0, Vector3(0, 5.2, 0), rope, 6)
			_box(root, Vector3(1.1, 1.2, 1.1), Vector3(0, 20.0, 0), glow)

		"lift":
			_box(root, Vector3(9.0, 1.4, 9.0), Vector3(0, 0.7, 0), wood)
			for sx in [-3.4, 3.4]:
				_box(root, Vector3(0.65, 28.0, 0.65), Vector3(sx, 14.0, 0), iron)
			_box(root, Vector3(8.6, 1.4, 2.4), Vector3(0, 28.2, 0), brass)
			var lw := _cyl(root, 2.2, 2.2, 0.6, Vector3(0, 28.4, 0), brass, 14, Vector3(PI * 0.5, 0, 0))
			wheels.append(lw)
			lift_cage = Node3D.new()
			lift_cage.position = Vector3(0, 6.0, 0)
			root.add_child(lift_cage)
			_box(lift_cage, Vector3(5.6, 0.5, 5.2), Vector3.ZERO, wood)
			_box(lift_cage, Vector3(5.6, 0.4, 5.2), Vector3(0, 4.2, 0), brass)
			_box(lift_cage, Vector3(2.8, 2.4, 2.6), Vector3(0, 1.4, 0), wall)
			_box(lift_cage, Vector3(0.7, 0.8, 0.7), Vector3(0, 3.6, 2.3), glow)

		"balloon":
			# Real landable 74 x 24 m wooden sky-platform suspended beneath a 76 m stitched thermal-silk balloon!
			_box(root, Vector3(74.0, 2.4, 25.0), Vector3(0, -1.2, 0), plank)
			for sx in [-32.0, -16.0, 0.0, 16.0, 32.0]:
				for sz in [-11.5, 11.5]:
					_box(root, Vector3(0.65, 0.85, 0.65), Vector3(sx, 1.0, sz), glow)
			var bag := SphereMesh.new()
			bag.radius = 38.0
			bag.height = 58.0
			bag.radial_segments = 20
			bag.rings = 12
			var bmesh := MeshInstance3D.new()
			bmesh.mesh = bag
			bmesh.material_override = silk_ivory
			bmesh.position = Vector3(0, 48.0, 0)
			bmesh.scale = Vector3(1.12, 1.0, 0.94)
			root.add_child(bmesh)
			for g in 6:
				var rib := MeshInstance3D.new()
				rib.mesh = bag
				rib.material_override = silk_crimson if g % 2 == 0 else silk_saffron
				rib.position = Vector3(0, 48.0, 0)
				rib.rotation.y = float(g) * (TAU / 6.0)
				rib.scale = Vector3(0.28, 0.99, 0.96)
				root.add_child(rib)
			_cyl(root, 14.0, 19.0, 11.0, Vector3(0, 16.0, 0), iron, 14)
			_cyl(root, 12.0, 16.0, 2.4, Vector3(0, 10.5, 0), brass, 14)
			for k in 6:
				var a := float(k) * (TAU / 6.0)
				_cyl(root, 0.28, 0.28, 44.0, Vector3(cos(a) * 28.0, 22.0, sin(a) * 14.0), rope, 6)
			# Sky-platform settler cabin grows when tethered!
			cottage = Node3D.new()
			cottage.position = Vector3(-18.0, 0.0, -17.5)
			cottage.visible = false
			root.add_child(cottage)
			_box(cottage, Vector3(24.0, 1.8, 12.0), Vector3(18.0, -0.9, 0.0), wood)
			_box(cottage, Vector3(7.0, 4.2, 6.2), Vector3(6.0, 2.1, 0), wall)
			_box(cottage, Vector3(7.0, 4.2, 6.2), Vector3(26.0, 2.1, 0), wall)
			_box(cottage, Vector3(2.0, 1.2, 0.14), Vector3(6.0, 2.3, 3.12), glow)
			_box(cottage, Vector3(2.0, 1.2, 0.14), Vector3(26.0, 2.3, 3.12), glow)

		"dock_ring":
			_box(root, Vector3(4.2, 1.6, 22.0), Vector3(0, 0.8, -8.0), brass)
			_box(root, Vector3(1.2, 1.4, 1.2), Vector3(0, 2.6, -18.5), glow)
			# Moored NPC Trader Airship arrives physically once linked!
			docked_ship = Node3D.new()
			docked_ship.position = Vector3(0, 5.0, -34.0)
			docked_ship.visible = false
			root.add_child(docked_ship)
			var env := SphereMesh.new()
			env.radius = 7.5
			env.height = 15.0
			env.radial_segments = 16
			env.rings = 10
			var sm := MeshInstance3D.new()
			sm.mesh = env
			sm.material_override = silk_ivory
			sm.position = Vector3(0, 6.5, 0)
			sm.scale = Vector3(0.88, 0.90, 2.6)
			docked_ship.add_child(sm)
			var st := MeshInstance3D.new()
			st.mesh = env
			st.material_override = silk_crimson
			st.position = Vector3(0, 6.5, 0)
			st.scale = Vector3(0.91, 0.30, 2.55)
			docked_ship.add_child(st)
			_box(docked_ship, Vector3(4.2, 3.2, 16.0), Vector3(0, -1.5, 0), wood)
			_box(docked_ship, Vector3(4.4, 1.1, 11.0), Vector3(0, -1.2, 0), glow)

		"turret":
			# Riveted Brass Octagon Flak Defense Casemate anchored atop a sturdy weathered-timber gun-raft!
			_box(root, Vector3(12.6, 1.4, 12.6), Vector3(0, 0.0, 0), plank)
			for sx in [-5.4, 5.4]:
				for sz in [-5.4, 5.4]:
					_cyl(root, 0.45, 0.52, 2.2, Vector3(sx, 0.9, sz), brass, 8)
			_cyl(root, 4.4, 5.2, 3.6, Vector3(0, 2.4, 0), iron, 8)
			_cyl(root, 3.8, 4.2, 1.2, Vector3(0, 4.6, 0), brass, 8)
			turret_head = Node3D.new()
			turret_head.position = Vector3(0, 5.6, 0)
			root.add_child(turret_head)
			_box(turret_head, Vector3(3.6, 2.4, 4.6), Vector3.ZERO, iron)
			_cyl(turret_head, 0.34, 0.44, 7.8, Vector3(-0.85, 0.3, -4.4), brass, 8, Vector3(PI * 0.5, 0, 0))
			_cyl(turret_head, 0.34, 0.44, 7.8, Vector3(0.85, 0.3, -4.4), brass, 8, Vector3(PI * 0.5, 0, 0))
			_box(turret_head, Vector3(1.1, 0.9, 1.1), Vector3(0, 1.5, 0.6), glow)

		"beacon_mast":
			# Thermal Updraft Steam Beacon Spire crowned with a glowing emerald-gold updraft ring!
			var emerald := _mat("rig_emerald", Color("#58f0c8"), 0.32, 0.1, 2.0)
			_box(root, Vector3(10.5, 1.6, 10.5), Vector3(0, 0.2, 0), plank)
			for sx in [-2.6, 2.6]:
				_box(root, Vector3(0.85, 24.0, 0.85), Vector3(sx, 12.2, 0), iron, Vector3(0, 0, -sx * 0.04))
			_cyl(root, 2.4, 3.6, 4.0, Vector3(0, 24.5, 0), brass, 10)
			beacon_ring = Node3D.new()
			beacon_ring.position = Vector3(0, 29.0, 0)
			root.add_child(beacon_ring)
			for k in 8:
				var a := float(k) * (TAU / 8.0)
				_box(beacon_ring, Vector3(3.6, 0.75, 0.75), Vector3(cos(a) * 6.5, 0.0, sin(a) * 6.5), emerald, Vector3(0, -a, 0))
			_box(beacon_ring, Vector3(1.8, 2.2, 1.8), Vector3.ZERO, glow)

		"windmill":
			# Ridge Windmill Winch Tower with 4 spinning canvas-and-timber sails!
			var canvas_m := _mat("rig_canvas", Palette.SAIL, 0.85)
			_cyl(root, 2.3, 3.6, 13.0, Vector3(0, 6.5, 0), plank, 8)
			_box(root, Vector3(3.8, 2.6, 5.2), Vector3(0, 13.8, 0.4), wood)
			_box(root, Vector3(0.9, 0.9, 0.9), Vector3(0, 15.6, 0.4), glow)
			windmill_rotor = Node3D.new()
			windmill_rotor.position = Vector3(0, 13.8, -2.5)
			root.add_child(windmill_rotor)
			_cyl(windmill_rotor, 0.9, 0.9, 1.2, Vector3.ZERO, brass, 10, Vector3(PI * 0.5, 0, 0))
			for i in 4:
				var arm := Node3D.new()
				arm.rotation.z = float(i) * PI * 0.5
				windmill_rotor.add_child(arm)
				_box(arm, Vector3(0.42, 9.2, 0.28), Vector3(0, 4.9, 0), iron)
				_box(arm, Vector3(2.2, 6.8, 0.14), Vector3(1.15, 5.4, 0.08), canvas_m, Vector3(0, 0.22, 0))

		"drydock":
			# Floating Drydock Pontoon (unlocked by Deadman's Arch Watch-Post): outer-biome Workshop & repair cradle!
			_box(root, Vector3(18.0, 1.0, 14.0), Vector3(0, -0.1, 0), plank)
			for sx in [-7.6, 7.6]:
				_box(root, Vector3(2.8, 2.2, 13.6), Vector3(sx, 1.0, 0), wood)
				_cyl(root, 0.42, 0.52, 11.0, Vector3(sx, 6.2, 0), iron, 8)
			_box(root, Vector3(18.0, 1.6, 2.0), Vector3(0, 11.8, 0), brass)
			for sx in [-7.4, 7.4]:
				for sz in [-5.8, 5.8]:
					_box(root, Vector3(0.85, 0.95, 0.85), Vector3(sx, 2.7, sz), glow)
			_box(root, Vector3(0.24, 4.2, 0.24), Vector3(0, 9.2, 0), rope)
			_box(root, Vector3(2.4, 1.4, 2.4), Vector3(0, 6.8, 0), brass)

	return {
		"root": root,
		"kind": kind,
		"wheels": wheels,
		"counterweight": counterweight,
		"lift_cage": lift_cage,
		"cottage": cottage,
		"docked_ship": docked_ship,
		"turret_head": turret_head,
		"beacon_ring": beacon_ring,
		"windmill_rotor": windmill_rotor,
		"swivel_crane": swivel_crane,
	}

func _build_link_mesh(lk: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = str(lk["id"])
	add_child(root)
	var cable_mesh := ImmediateMesh.new()
	var cable_inst := MeshInstance3D.new()
	cable_inst.mesh = cable_mesh
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Palette.BRASS_BRIGHT if str(lk["kind"]) == "balloon_tether" else Color("#d4b172")
	cable_inst.material_override = cmat
	root.add_child(cable_inst)

	# Animated Pulley Cargo Carriage riding smoothly along the catenary rope!
	var carriage := Node3D.new()
	root.add_child(carriage)
	var brass := _mat("rig_brass", Palette.BRASS, 0.38, 0.62)
	var wood := _mat("rig_wood", Color("#7c593c"), 0.88)
	var glow := _mat("rig_glow", Palette.AMBER_GLOW, 0.35, 0.0, 1.55)
	_cyl(carriage, 0.75, 0.75, 0.4, Vector3(0, 0.2, 0), brass, 10, Vector3(PI * 0.5, 0, 0))
	_box(carriage, Vector3(0.3, 2.2, 0.3), Vector3(0, -1.1, 0), brass)
	_box(carriage, Vector3(2.8, 2.1, 2.4), Vector3(0, -2.9, 0), wood)
	_box(carriage, Vector3(0.6, 0.7, 0.6), Vector3(0, -2.5, 1.25), glow)
	# Winged Brass Zip-Skiff Glider upgrade (activates visually when a Steam Beacon Mast powers the network!)
	var zip_wings := Node3D.new()
	zip_wings.position = Vector3(0, -2.0, 0)
	zip_wings.visible = false
	carriage.add_child(zip_wings)
	var wing_m := _mat("rig_zip_wing", Palette.PARCHMENT, 0.72)
	_box(zip_wings, Vector3(6.8, 0.16, 1.4), Vector3.ZERO, wing_m)
	_box(zip_wings, Vector3(1.4, 0.45, 3.6), Vector3(0, -0.2, 0), brass)

	return {
		"root": root,
		"cable_mesh": cable_mesh,
		"carriage": carriage,
		"zip_wings": zip_wings,
		"a_id": str(lk["a"]),
		"b_id": str(lk["b"]),
	}

func sync(rigging: Rigging, clock: float, dt: float, craft_pos: Vector3, build_mode: bool, ghost_pos: Vector3, squall := 0.0, salvage_hoist = null, has_cranes := false) -> void:
	# Reconcile placed node views
	var seen_nodes: Dictionary = {}
	for n in rigging.nodes:
		var nid := str(n["id"])
		seen_nodes[nid] = true
		if not _node_views.has(nid):
			_node_views[nid] = _build_node_mesh(n)
		var v: Dictionary = _node_views[nid]
		var root: Node3D = v["root"]
		var wp := rigging.node_world_pos(n)
		var kind := str(n["kind"])
		if kind in ["pontoon", "drydock"]:
			wp.y += sin(clock * 1.4 + float(nid.hash() % 17)) * 0.09
		elif kind == "balloon":
			wp.y += sin(clock * 0.6 + float(nid.hash() % 13)) * 0.35
			if salvage_hoist != null:
				wp.y += float(salvage_hoist.balloon_hoist_dip(nid))
			if rigging.tug_balloon_id == nid:
				var tv: Vector3 = rigging.tug_vel
				root.rotation = Vector3(clampf(-tv.z * 0.008, -0.14, 0.14), 0.0, clampf(tv.x * 0.008, -0.14, 0.14))
			else:
				root.rotation = Vector3.ZERO
		root.position = wp
		var linked := rigging.link_count_for(nid) > 0
		for wh in v["wheels"]:
			(wh as Node3D).rotation.z -= dt * (2.4 if linked else 0.25)
		if v["counterweight"] != null:
			(v["counterweight"] as Node3D).position.y = 8.0 + sin(clock * (1.8 if linked else 0.2)) * 3.8
		if v["lift_cage"] != null:
			(v["lift_cage"] as Node3D).position.y = 13.5 + sin(clock * (0.85 if linked else 0.15)) * 10.5
		if v["cottage"] != null:
			(v["cottage"] as Node3D).visible = linked
		if v["docked_ship"] != null:
			var ds: Node3D = v["docked_ship"]
			ds.visible = linked
			if linked:
				ds.position.y = 5.0 + sin(clock * 0.8 + float(nid.hash() % 9)) * 1.15
				ds.rotation.z = sin(clock * 0.6) * 0.03
		if v.get("turret_head") != null:
			var th: Node3D = v["turret_head"]
			th.rotation.y = -float(n.get("aim_yaw", clock * 0.45))
		if v.get("beacon_ring") != null:
			var br: Node3D = v["beacon_ring"]
			br.rotation.y = clock * 1.9
			br.position.y = 29.0 + sin(clock * 2.6) * 0.65
		if v.get("windmill_rotor") != null:
			var wr: Node3D = v["windmill_rotor"]
			wr.rotation.z -= dt * (5.8 if squall > 0.25 else 2.2)
		if v.get("swivel_crane") != null:
			var sc: Node3D = v["swivel_crane"]
			sc.visible = has_cranes and linked
			if sc.visible:
				sc.rotation.y = sin(clock * 0.75 + float(nid.hash() % 11)) * 0.85

	for old_id in _node_views.keys():
		if not seen_nodes.has(old_id):
			(_node_views[old_id]["root"] as Node3D).queue_free()
			_node_views.erase(old_id)

	# Reconcile live cable spans & animated pulley carriages
	var seen_links: Dictionary = {}
	for lk in rigging.links:
		var lid := str(lk["id"])
		seen_links[lid] = true
		if not _link_views.has(lid):
			_link_views[lid] = _build_link_mesh(lk)
		var lv: Dictionary = _link_views[lid]
		var na := rigging.node_by_id(str(lk["a"]))
		var nb := rigging.node_by_id(str(lk["b"]))
		if na.is_empty() or nb.is_empty():
			continue
		var pa := rigging.node_world_pos(na) + Vector3.UP * (14.5 if str(na["kind"]) in ["pylon", "pulley"] else (26.0 if str(na["kind"]) == "lift" else 3.5))
		var pb := rigging.node_world_pos(nb) + Vector3.UP * (14.5 if str(nb["kind"]) in ["pylon", "pulley"] else (26.0 if str(nb["kind"]) == "lift" else 3.5))
		var span := pa.distance_to(pb)
		var sag := clampf(span * 0.065, 2.0, 22.0)
		var cmesh: ImmediateMesh = lv["cable_mesh"]
		cmesh.clear_surfaces()
		cmesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for s in 17:
			var t := float(s) / 16.0
			var pt := pa.lerp(pb, t) - Vector3.UP * (4.0 * sag * t * (1.0 - t))
			cmesh.surface_add_vertex(pt)
		cmesh.surface_end()
		# Ping-pong pulley carriage (with winged Brass Zip-Skiff Glider when Steam Beacon Mast is built!)
		var ph := float(lk.get("phase", 0.0))
		var ping := ph * 2.0 if ph < 0.5 else (2.0 - ph * 2.0)
		var cpos := pa.lerp(pb, ping) - Vector3.UP * (4.0 * sag * ping * (1.0 - ping))
		(lv["carriage"] as Node3D).position = cpos
		if lv.get("zip_wings") != null:
			(lv["zip_wings"] as Node3D).visible = rigging.active_beacon_count() > 0

	for old_lid in _link_views.keys():
		if not seen_links.has(old_lid):
			(_link_views[old_lid]["root"] as Node3D).queue_free()
			_link_views.erase(old_lid)

	# Live Fly-the-Line taut cable OR twin braided brass Balloon Tug hawsers!
	_tow_line_mesh.clear_surfaces()
	if not rigging.tug_balloon_id.is_empty():
		var bsrc := rigging.node_by_id(rigging.tug_balloon_id)
		if not bsrc.is_empty():
			var bpos := rigging.node_world_pos(bsrc)
			for side_off in [Vector3(-6.0, -1.5, 0.0), Vector3(6.0, -1.5, 0.0)]:
				var p0: Vector3 = bpos + (side_off as Vector3)
				var p1: Vector3 = craft_pos
				var sag := clampf(p0.distance_to(p1) * 0.055, 1.0, 10.0)
				_tow_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
				for i in 13:
					var t := float(i) / 12.0
					_tow_line_mesh.surface_add_vertex(p0.lerp(p1, t) - Vector3.UP * (4.0 * sag * t * (1.0 - t)))
				_tow_line_mesh.surface_end()
	elif not rigging.towing_from_id.is_empty():
		var src := rigging.node_by_id(rigging.towing_from_id)
		if not src.is_empty():
			var p0 := rigging.node_world_pos(src) + Vector3.UP * 5.0
			var p1 := craft_pos
			var sag := clampf(p0.distance_to(p1) * 0.08, 1.5, 18.0)
			_tow_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			for i in 13:
				var t := float(i) / 12.0
				_tow_line_mesh.surface_add_vertex(p0.lerp(p1, t) - Vector3.UP * (4.0 * sag * t * (1.0 - t)))
			_tow_line_mesh.surface_end()

	# Holographic brass build beacon when Rigging View (I) is open
	_ghost_root.visible = build_mode
	if build_mode:
		_ghost_root.position = ghost_pos
		_ghost_ring.rotation.y = clock * 1.4
