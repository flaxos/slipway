extends Node3D
## 3D visual presentation for The Verdigris Cup seaplane pylon racing gates,
## Captain Sera's pace-plane, and Gannet Mk.II's Racing Slip pontoon at Barnacle Jack's.
## Purely visual (zero physics collision traps).

const Palette = preload("res://game/palette.gd")
const Region = preload("res://game/region.gd")
const Regatta = preload("res://game/regatta.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")

var world
var slip_root := Node3D.new()
var gannet_parked := Node3D.new()
var slip_sign: Label3D

var race_root := Node3D.new()
var gate_active_node := Node3D.new()
var gate_next_node := Node3D.new()
var gate_ring_mesh: MeshInstance3D
var gate_sign: Label3D

var pace_racer := Node3D.new()
var pace_props: Array = []
var pace_sign: Label3D

func _ready() -> void:
	world = get_parent()
	_build_gannet_slip()
	_build_race_gates()
	_build_pace_racer()

func _build_gannet_slip() -> void:
	slip_root.name = "GannetRacingSlip"
	slip_root.position = Vector3(Region.GANNET_SLIP.x, 0.0, Region.GANNET_SLIP.z)
	add_child(slip_root)

	# Checkered crimson-and-ochre racing finger pontoon beside The Bent Prop Tavern
	world.box(slip_root, Vector3(2.4, 0.65, 9.5), Vector3(-4.2, 0.45, 0.0), Color("#7d5e49"))
	world.box(slip_root, Vector3(2.6, 0.16, 9.7), Vector3(-4.2, 0.84, 0.0), Palette.VERMILION)
	world.barrel(slip_root, 0.24, 0.28, 3.8, Vector3(-4.2, 1.9, 4.2), Palette.INK, 6)
	world.box(slip_root, Vector3(0.68, 0.72, 0.68), Vector3(-4.2, 4.1, 4.2), Palette.LANTERN, true)

	# Moored Gannet Mk.II Skimmer (hidden whenever player is piloting her!)
	gannet_parked.position = Vector3(0.0, 0.9, 0.0)
	gannet_parked.rotation.y = 0.28
	slip_root.add_child(gannet_parked)
	world.make_gannet_airframe(gannet_parked, false)

	slip_sign = world.place_sign(Region.GANNET_SLIP + Vector3(0.0, 6.2, 0.0), "GANNET MK.II · RACING SLIP [F]")
	slip_sign.pixel_size = 0.019
	slip_sign.hide()
	slip_root.hide()

func _build_race_gates() -> void:
	race_root.name = "VerdigrisCupGates"
	add_child(race_root)
	race_root.add_child(gate_active_node)
	race_root.add_child(gate_next_node)

	# Active gate: twin checkered crimson/cream racing pylons rising from floating pontoons + glowing golden aerial hoop!
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 24.0
		world.barrel(gate_active_node, 1.8, 2.2, 1.4, Vector3(x, -23.0, 0.0), Palette.VERMILION, 10)
		for seg in 5:
			var col := Palette.VERMILION if seg % 2 == 0 else Palette.SAIL
			world.barrel(gate_active_node, 0.72 - float(seg) * 0.06, 0.80 - float(seg) * 0.06, 6.5,
				Vector3(x, -19.0 + float(seg) * 6.5, 0.0), col, 8)
		world.box(gate_active_node, Vector3(1.5, 1.6, 1.5), Vector3(x, 12.2, 0.0), Palette.LANTERN, true)
		# Fluttering crimson-gold racing pennant atop each pylon
		world.box(gate_active_node, Vector3(0.14, 1.8, 5.2), Vector3(x, 10.6, 2.8), Color("#e8b64a"), true)

	# Glowing aerial hoop centered on the exact gate altitude!
	var torus := TorusMesh.new()
	torus.outer_radius = 19.5
	torus.inner_radius = 18.2
	torus.rings = 36
	torus.ring_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(Palette.LANTERN, 0.88)
	gate_ring_mesh = MeshInstance3D.new()
	gate_ring_mesh.mesh = torus
	gate_ring_mesh.material_override = rmat
	gate_ring_mesh.rotation.x = PI * 0.5
	gate_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate_active_node.add_child(gate_ring_mesh)

	# Next-gate preview ring (subtle seafoam teal hoop ahead)
	var next_torus := TorusMesh.new()
	next_torus.outer_radius = 17.5
	next_torus.inner_radius = 16.7
	next_torus.rings = 28
	next_torus.ring_segments = 6
	var nmat := StandardMaterial3D.new()
	nmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	nmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	nmat.albedo_color = Color("#74d8c5", 0.45)
	var nm := MeshInstance3D.new()
	nm.mesh = next_torus
	nm.material_override = nmat
	nm.rotation.x = PI * 0.5
	nm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate_next_node.add_child(nm)

	gate_sign = world.place_sign(Vector3.ZERO, "GATE 1")
	gate_sign.pixel_size = 0.036
	gate_sign.modulate = Color(Palette.LANTERN, 0.96)
	gate_sign.hide()
	race_root.hide()

func _build_pace_racer() -> void:
	pace_racer.name = "RegattaPaceRacer"
	add_child(pace_racer)
	pace_props = world.make_gannet_airframe(pace_racer, false)
	# Tint Captain Sera's pace-racer classic Red-Pennant crimson & gold!
	for node in pace_racer.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m != null and (m.resource_name == "HandPaintedVermilion" or mi.name.contains("HandPaintedVermilion")):
				var dup := m.duplicate() as StandardMaterial3D
				dup.albedo_color = Color("#c83230")
				mi.set_surface_override_material(s, dup)
	pace_sign = world.place_sign(Vector3.ZERO, "PACE · SERA")
	pace_sign.pixel_size = 0.022
	pace_sign.modulate = Color("#ffd07a", 0.92)
	pace_sign.hide()
	pace_racer.hide()

func sync(regatta: Regatta, clock: float, dt: float) -> void:
	# 1. Racing slip pontoon & moored Gannet Mk.II (zero craft duplication!)
	slip_root.visible = regatta.gannet_owned
	gannet_parked.visible = regatta.gannet_owned and not regatta.gannet_active
	if gannet_parked.visible:
		var swell := OceanSwell.sample(Vector2(Region.GANNET_SLIP.x, Region.GANNET_SLIP.z), clock)
		gannet_parked.position.y = 0.9 + float(swell["height"]) * 0.65
		gannet_parked.rotation.z = float((swell["slope"] as Vector2).x) * 0.40
	slip_sign.visible = not world.postcard and gannet_parked.visible

	# 2. Active Verdigris Cup racing pylons, aerial hoop & Sera pace-plane
	var active := regatta.racing()
	race_root.visible = active
	pace_racer.visible = active
	gate_sign.visible = active and not world.postcard
	pace_sign.visible = active and not world.postcard
	if not active:
		return

	var cur_pos := regatta.current_gate_pos()
	var nxt_pos := regatta.next_gate_pos()
	gate_active_node.position = cur_pos
	var gate_yaw := 0.0
	if nxt_pos != Vector3.ZERO:
		var flat_d := Vector2(nxt_pos.x - cur_pos.x, nxt_pos.z - cur_pos.z)
		if flat_d.length() > 1.0:
			gate_yaw = -atan2(flat_d.x, -flat_d.y)
	gate_active_node.rotation.y = gate_yaw
	gate_ring_mesh.scale = Vector3.ONE * (1.0 + 0.05 * sin(clock * 5.2))

	gate_next_node.visible = nxt_pos != Vector3.ZERO
	if gate_next_node.visible:
		gate_next_node.position = nxt_pos
		gate_next_node.rotation.y = gate_yaw

	var gates := regatta.current_gates()
	gate_sign.position = cur_pos + Vector3.UP * 22.0
	gate_sign.text = "GATE %d / %d" % [regatta.gate_index + 1, gates.size()]

	var pose := regatta.pace_racer_pose()
	if not pose.is_empty():
		var ppos: Vector3 = pose["pos"]
		var pyaw: float = float(pose["yaw"])
		pace_racer.position = ppos
		pace_racer.rotation = Vector3(0.02, -pyaw, sin(clock * 1.4) * 0.18)
		pace_sign.position = ppos + Vector3.UP * 4.8
		for p in pace_props:
			p.rotation.z += dt * 62.0
