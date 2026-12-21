extends Node3D

const Passage = preload("res://game/crown_passage.gd")
const Shore = preload("res://game/shore_contact.gd")
const Palette = preload("res://game/palette.gd")
const CANVAS := Color("#e2cfaa")
const BRASS := Color("#a08054")
const FIN := Color("#925b4e")
const IRON := Color("#334d50")
var lagoon
var ship := Node3D.new()
var propellers: Array[Node3D] = []
var rig_lights: Array[StandardMaterial3D] = []
var mast_line: MeshInstance3D

func _ready() -> void:
	lagoon = get_parent()
	ship.name = "Cormorant"
	add_child(ship)
	make_ship()
	make_mast(Passage.CROWN_POS + Vector3(0, -1.0, 48.0), true)
	make_mast(Passage.WREN_POS + Vector3(50.0, -1.0, 0), false)
	mast_line = lagoon.box(self, Vector3(0.17, 0.17, 1.0), Vector3.ZERO, IRON)
	sync(lagoon.career.passage, 0.0)

func make_ship() -> void:
	var skin := SphereMesh.new()
	skin.radius = 1.0
	skin.height = 2.0
	skin.radial_segments = 32
	skin.rings = 18
	lagoon.mesh(ship, skin, Vector3.ZERO, CANVAS).scale = Vector3(10.7, 10.15, 44.5)
	# Painted frames and longerons break up the envelope at flying-boat scale.
	for z in [-34.5, -28.5, -20.0, -9.0, 3.0, 14.0, 24.5, 33.5]:
		var section: float = sqrt(1.0 - pow(z / 44.5, 2))
		var strap: MeshInstance3D = lagoon.mesh(ship, skin, Vector3(0, 0, z), FIN if z in [-28.5, 24.5] else BRASS)
		strap.scale = Vector3(section * 10.86, section * 10.27, 0.62)
	var stripe: MeshInstance3D = lagoon.mesh(ship, skin, Vector3(0, -3.1, 0), Palette.SAGE)
	stripe.scale = Vector3(10.57, 0.62, 42.0)
	for side in [-1.0, 1.0]:
		for z in [-20.0, -5.0, 12.0]:
			beam(ship, Vector3(side * 6.2, -7.2, z), Vector3(side * 3.2, -12.0, z - 2.0), 0.28, IRON)
		for z in [-12.5, 13.0]:
			var engine: MeshInstance3D = lagoon.mesh(ship, skin, Vector3(side * 9.8, -6.7, z), FIN)
			engine.scale = Vector3(2.17, 1.74, 4.0)
			beam(ship, Vector3(side * 5, -9.8, z), Vector3(side * 10, -6.1, z), 0.48, IRON)
			var prop := Node3D.new()
			ship.add_child(prop)
			prop.position = Vector3(side * 9.8, -6.7, z + 3.5)
			var blade: MeshInstance3D = lagoon.box(prop, Vector3(0.42, 7.4, 0.20), Vector3.ZERO, IRON)
			blade.rotation.z = 0.43
			lagoon.box(prop, Vector3(7.4, 0.42, 0.20), Vector3.ZERO, BRASS).rotation.z = 0.43
			propellers.append(prop)
		var fin: MeshInstance3D = lagoon.box(ship, Vector3(8.0, 0.53, 10.4), Vector3(side * 4.4, 0.6, 33.2), FIN)
		fin.rotation.y = side * 0.21
		var walkway: MeshInstance3D = lagoon.box(ship, Vector3(2.0, 0.32, 33.0), Vector3(side * 3.8, -11.3, -3.0), Palette.TIMBER)
		walkway.rotation.z = side * 0.022
		for z in range(-19, 14, 4):
			lagoon.box(ship, Vector3(0.13, 0.34, 1.10), Vector3(side * 3.65, -9.86, z), Palette.LANTERN, true)
			lagoon.barrel(ship, 0.09, 0.12, 1.29, Vector3(side * 4.62, -10.58, z), IRON, 6)
		lagoon.box(ship, Vector3(0.12, 0.16, 33.0), Vector3(side * 4.62, -9.99, -3.0), brass_rail())
	lagoon.box(ship, Vector3(0.44, 10.3, 11.9), Vector3(0, 4.4, 32.9), FIN)
	var cabin: MeshInstance3D = lagoon.mesh(ship, skin, Vector3(0, -10.2, -3.0), IRON)
	cabin.scale = Vector3(3.71, 2.94, 18.2)
	var nose: MeshInstance3D = lagoon.mesh(ship, skin, Vector3(0, -10.6, -18.4), BRASS)
	nose.scale = Vector3(2.83, 2.5, 7.75)
	for x in [-1.38, 0.0, 1.38]:
		lagoon.box(ship, Vector3(1.04, 0.86, 0.14), Vector3(x, -9.8, -24.31), Palette.LANTERN, true)
	lagoon.barrel(ship, 0.15, 0.22, 5.1, Vector3(0, 11.6, -20.3), IRON, 8)
	var pennant: MeshInstance3D = lagoon.box(ship, Vector3(2.12, 0.88, 0.09), Vector3(0.91, 13.7, -20.3), FIN)
	pennant.rotation.z = -0.13
	var hook_z := Passage.HOOK_AFT
	var hook_y := -Passage.HOOK_DROP
	lagoon.box(ship, Vector3(13.8, 0.34, 0.48), Vector3(0, hook_y + 0.95, hook_z), BRASS)
	for x in [-6.5, 6.5]:
		lagoon.box(ship, Vector3(0.24, 1.96, 0.26), Vector3(x, hook_y + 1.12, hook_z), IRON)
		var lens: MeshInstance3D = lagoon.box(ship, Vector3(0.52, 0.51, 0.53), Vector3(x, hook_y + 0.63, hook_z + 0.38), Palette.LANTERN, true)
		rig_lights.append(lens.material_override as StandardMaterial3D)
		beam(ship, Vector3(x, hook_y + 2, hook_z), Vector3(x * 0.47, -11.67, hook_z), 0.12, IRON)
		beam(ship, Vector3(x, hook_y + 2, hook_z), Vector3(x * 0.47, -11.67, hook_z - 6.2), 0.12, IRON)
	var envelope := CapsuleShape3D.new()
	envelope.height = 83.0
	envelope.radius = 9.15
	var core := Shore.solid(ship, envelope, Vector3.ZERO, Shore.AIRSHIP)
	core.rotation.x = PI / 2.0
	var carriage := BoxShape3D.new()
	carriage.size = Vector3(6.1, 4.2, 35.3)
	Shore.solid(ship, carriage, Vector3(0, -10.5, -3.5), Shore.AIRSHIP)
	var tag: Label3D = lagoon.place_sign(Vector3.ZERO, "CORMORANT")
	tag.reparent(ship, false)
	tag.position = Vector3(0, 13.5, 2.7)
	tag.pixel_size = 0.049

func make_mast(head: Vector3, crown: bool) -> void:
	var feet_y := 0.0 if crown else 23.5
	var width := 3.8 if crown else 5.1
	for i in [-1.0, 1.0]:
		var foot := Vector3(head.x + width * i, feet_y, head.z + (0 if crown else 2.5))
		var high := head + Vector3(i, -4.1, 0)
		beam(self, foot, high, 0.73 if crown else 0.54, Palette.TIMBER)
		for part in 4:
			var start := foot.lerp(high, float(part) * 0.25)
			var end := foot.lerp(high, float(part + 1) * 0.25)
			start.x += -2.0 * i
			beam(self, start, end, 0.23, IRON)
	lagoon.box(self, Vector3(7.2, 0.52, 7.2), head + Vector3.UP * -3.6, Palette.TIMBER)
	var cap: MeshInstance3D = lagoon.barrel(self, 1.25, 1.50, 3.1, head - Vector3.UP * 1.7, IRON, 10)
	Shore.mark_rock(cap, 10, 1.25, 1.50, 3.1)
	for x in [-2.7, 2.7]:
		lagoon.box(self, Vector3(0.63, 0.53, 0.63), head + Vector3(x, -2.51, 0), Palette.LANTERN, true)
	var label: Label3D = lagoon.place_sign(head + Vector3.UP * 4.0, "CROWN HIGH MAST" if crown else "WREN’S HIGH BERTH")
	label.pixel_size = 0.047

func brass_rail() -> Color:
	return BRASS.lightened(0.11)

func beam(parent: Node3D, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var member: MeshInstance3D = lagoon.box(parent, Vector3(width, width, a.distance_to(b)), (a + b) * 0.5, tint)
	member.look_at(parent.to_global(b))

func sync(passage, dt: float) -> void:
	ship.position = passage.pos
	ship.rotation.y = -passage.yaw
	var tone := Palette.SAGE.lightened(0.38) if passage.occupied() else Palette.LANTERN
	for lens in rig_lights:
		lens.emission = tone
	for prop in propellers:
		prop.rotation.z += dt * (0.38 if passage.moored() else 2.3 + absf(passage.throttle) * 15.0)
	mast_line.visible = passage.moored()
	if mast_line.visible:
		var nose: Vector3 = passage.pos + passage.heading() * 43.5 - Vector3.UP * 1.8
		var cleat: Vector3 = passage.pos + passage.heading() * (48.0 if passage.berth == Passage.CROWN else 50.0) - Vector3.UP * 1.0
		mast_line.position = (nose + cleat) * 0.5
		mast_line.look_at(cleat)
		mast_line.scale.z = nose.distance_to(cleat)
