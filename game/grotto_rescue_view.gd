extends Node3D

const Service = preload("res://game/grotto_service.gd")
const Region = preload("res://game/region.gd")
const Palette = preload("res://game/palette.gd")
const Shore = preload("res://game/shore_contact.gd")
var lagoon
var punt := Node3D.new()
var survivor: Node3D
var distress: OmniLight3D
var signal_mesh: MeshInstance3D
var rescue_marks: Array[Node3D] = []
var harbour := Node3D.new()
var pier_body: StaticBody3D
var hangar_body: StaticBody3D
var crew: Node3D
var stored_boats := {}
var stored_hulls := {}
var stored_props := {}
var pilots := {}
var ferry_tracks: Dictionary = {}
var ferry_hand: Node3D
var mooring_lines := Node3D.new()
var parked_sign: Label3D
var parked_key := ""

func _ready() -> void:
	lagoon = get_parent()
	make_punt()
	for i in 2:
		var mark := Node3D.new()
		mark.position = [Service.LEE_MARK, Service.OPEN_MARK][i]
		add_child(mark)
		var paint := Palette.SAGE if i == 0 else Palette.VERMILION
		lagoon.barrel(mark, 0.55, 0.74, 0.86, Vector3(0, -0.35, 0), paint, 9)
		lagoon.barrel(mark, 0.13, 0.19, 2.8, Vector3(0, 1.0, 0), Palette.TIMBER, 8)
		lagoon.box(mark, Vector3(0.58, 0.64, 0.58), Vector3(0, 2.56, 0), Palette.LANTERN, true)
		rescue_marks.append(mark)
	make_berths()
	for id in [Service.ALBATROSS, Service.MOTH]:
		var boat := Node3D.new()
		boat.visible = false
		add_child(boat)
		stored_props[id] = lagoon.make_airframe(boat, id == Service.MOTH, false)
		var pilot := person(boat, Palette.SAGE)
		pilot.position = Vector3(0, 0.10, -1.05)
		pilot.scale = Vector3.ONE * 0.71
		pilots[id] = pilot
		pilot.hide()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.9 if id == Service.ALBATROSS else 0.72
		shape.height = 6.1 if id == Service.ALBATROSS else 5.0
		var body := Shore.solid(boat, shape, Vector3.ZERO, 0)
		body.rotation.x = PI / 2.0
		stored_hulls[id] = body
		stored_boats[id] = boat
	parked_sign = lagoon.place_sign(Service.HANGAR_BAY + Vector3(0, 4, 3), "")
	parked_sign.pixel_size = 0.022
	ferry_hand = person(self, Palette.SAGE)
	ferry_hand.hide()
	make_mooring_lines()
	for origin in [Service.WATER, Service.HANGAR]:
		ferry_tracks[origin] = make_ferry_track(origin)

func make_punt() -> void:
	add_child(punt)
	punt.position = Service.PUNT
	var shell := SphereMesh.new()
	shell.radial_segments = 18
	shell.rings = 9
	lagoon.mesh(punt, shell, Vector3(0, -0.29, 0), Palette.TIMBER).scale = Vector3(1.14, 0.59, 3.28)
	lagoon.box(punt, Vector3(1.87, 0.23, 4.85), Vector3(0, 0, 0), Palette.SAIL)
	lagoon.box(punt, Vector3(1.43, 0.75, 2.0), Vector3(0, 0.42, 0.96), Palette.SAGE)
	lagoon.barrel(punt, 0.13, 0.19, 4.11, Vector3(0, 2.0, -1.25), Palette.INK, 8)
	signal_mesh = lagoon.box(punt, Vector3(1.05, 0.88, 1.05), Vector3(0, 4.2, -1.25), Palette.LANTERN, true)
	distress = OmniLight3D.new()
	distress.light_color = Palette.LANTERN
	distress.omni_range = 17.0
	punt.add_child(distress)
	distress.position = signal_mesh.position
	survivor = person(punt, Palette.VERMILION)
	survivor.position = Vector3(0.32, 0.11, -0.2)

func make_berths() -> void:
	add_child(harbour)
	harbour.position = Service.STAFF_SLIP
	var pier_size := Vector3(23, 0.54, 5.0)
	var pier := Vector3(8, -0.03, -6.7)
	lagoon.box(harbour, pier_size, pier, Palette.TIMBER)
	var deck_contact := BoxShape3D.new()
	deck_contact.size = pier_size
	pier_body = Shore.solid(harbour, deck_contact, pier, 0)
	for x in [-2.0, 3.0, 8.0, 13.0, 18.0]:
		for z in [-8.4, -4.8]:
			lagoon.barrel(harbour, 0.14, 0.24, 2.65, Vector3(x, -0.50, z), Palette.INK, 8)
		lagoon.box(harbour, Vector3(4.35, 0.10, 3.7), Vector3(x, 0.29, -6.7), Palette.SAIL.darkened(0.40))
	for x in [-2.0, 17.4]:
		var base := Vector3(x, 1.1, -6.4)
		lagoon.barrel(harbour, 0.09, 0.14, 3.2, base, Palette.INK, 8)
		lagoon.box(harbour, Vector3(0.69, 0.67, 0.72), base + Vector3.UP * 1.7, Palette.LANTERN, true)
		var light := OmniLight3D.new()
		light.light_color = Palette.LANTERN
		light.light_energy = 2.2
		light.omni_range = 17.0
		harbour.add_child(light)
		light.position = base + Vector3.UP * 1.4
	# The cliff bay lines up with the upper lift instead of asking aircraft
	# to fly into the rock. The crew lowers the selected hull to the slip.
	var bay := Service.HANGAR_BAY - harbour.position
	lagoon.box(harbour, Vector3(16.8, 5.5, 0.82), bay + Vector3(0, 1.65, -3.2), Palette.INK)
	for x in [-8.25, 8.25]:
		lagoon.box(harbour, Vector3(0.50, 5.63, 1.02), bay + Vector3(x, 1.8, -2.65), Palette.TIMBER)
	var bay_floor := bay + Vector3(0, -0.86, 0.4)
	lagoon.box(harbour, Vector3(17.2, 0.57, 8.7), bay_floor, Palette.TIMBER)
	var bay_contact := BoxShape3D.new()
	bay_contact.size = Vector3(17.2, 0.57, 8.7)
	hangar_body = Shore.solid(harbour, bay_contact, bay_floor, 0)
	for x in [-6.5, 6.5]:
		var near := bay_floor + Vector3(x, -0.33, 3.6)
		var far := bay_floor + Vector3(x + 2.0, -5.6, -8.0)
		var truss: MeshInstance3D = lagoon.box(harbour, Vector3(0.46, 0.46, near.distance_to(far)), (near + far) * 0.5, Palette.TIMBER)
		truss.look_at(harbour.to_global(far))
	lagoon.box(harbour, Vector3(17.7, 0.51, 4.8), bay + Vector3(0, 4.71, -1.8), Palette.VERMILION)
	for x in [-7.0, 7.0]:
		lagoon.box(harbour, Vector3(0.42, 0.59, 0.55), bay + Vector3(x, 3.9, 0.69), Palette.LANTERN, true)
	var hangar_lamp := OmniLight3D.new()
	hangar_lamp.light_color = Palette.LANTERN
	hangar_lamp.light_energy = 1.8
	hangar_lamp.omni_range = 14.0
	harbour.add_child(hangar_lamp)
	hangar_lamp.position = bay + Vector3(0, 4.1, 1.3)
	var plate: Label3D = lagoon.place_sign(Service.STAFF_SLIP + Vector3(0, 4.3, -6.0), "IONA’S SHELTERED SLIP")
	plate.pixel_size = 0.026
	plate.reparent(harbour, true)
	crew = person(harbour, Palette.VERMILION)

func person(parent: Node3D, coat: Color) -> Node3D:
	var person_root := Node3D.new()
	parent.add_child(person_root)
	for x in [-0.13, 0.13]:
		lagoon.box(person_root, Vector3(0.15, 0.48, 0.21), Vector3(x, 0.28, 0), Palette.INK)
	lagoon.barrel(person_root, 0.27, 0.36, 0.76, Vector3(0, 0.84, 0), coat, 10)
	lagoon.barrel(person_root, 0.20, 0.23, 0.35, Vector3(0, 1.34, 0), Palette.SAIL, 10)
	lagoon.barrel(person_root, 0.23, 0.31, 0.17, Vector3(0, 1.57, 0), Palette.INK, 10)
	return person_root

func sync(career) -> void:
	var service = career.service
	var searching: bool = service.rescue == Service.Rescue.SEARCH
	punt.visible = searching
	punt.position.y = Service.PUNT.y + sin(career.clock * 2.4) * 0.12
	punt.rotation.y = 0.24 + sin(career.clock * 0.55) * 0.13
	var signal_active: bool = searching and service.night(career.clock)
	signal_mesh.visible = signal_active
	distress.visible = signal_active
	distress.light_energy = 1.1 + 1.2 * (0.5 + 0.5 * sin(career.clock * 5.8))
	for i in 2:
		rescue_marks[i].visible = signal_active
	if harbour.visible != service.staffed():
		harbour.visible = service.staffed()
		pier_body.collision_layer = Shore.LAYER if harbour.visible else 0
		hangar_body.collision_layer = Shore.LAYER if harbour.visible else 0
	crew.position = Vector3(4.9 + sin(career.clock * 0.56) * 3.1, 0.35, -5.9)
	crew.rotation.y = -0.55 if cos(career.clock * 0.56) > 0 else 0.55
	var wingman_out: bool = lagoon.wingman_view != null and lagoon.wingman_view.active()
	sync_fleet(service, career.clock, career.fleet.active() or wingman_out)

func make_mooring_lines() -> void:
	add_child(mooring_lines)
	mooring_lines.hide()
	var dock := Region.KILN_GUEST_BERTH
	for end in [-1, 1]:
		var points := PackedVector3Array([
			dock + Vector3(2.75 * end, 0.31, -0.46),
			dock + Vector3(6.1 * end, 0.18, -6.0),
			dock + Vector3(10.2 * end, 0.94, -11.1),
		])
		for i in 2:
			var rope: MeshInstance3D = lagoon.box(mooring_lines, Vector3(0.073, 0.073, points[i].distance_to(points[i + 1])),
				points[i].lerp(points[i + 1], 0.5), Palette.SAIL.darkened(0.28))
			rope.look_at(points[i + 1])

func make_ferry_track(origin: String) -> Curve3D:
	var start := Service.HANGAR_BAY if origin == Service.HANGAR else Service.WATER_CRADLE
	var points := PackedVector3Array([
		start,
		Vector3(140, 29, -314) if origin == Service.HANGAR else Vector3(192, 2.5, -323),
		Vector3(249, 31, -299),
		Vector3(Region.KILN_GATE.x, 42, Region.KILN_GATE.z),
		Vector3(Region.KILN_MOUTH.x, 28, Region.KILN_MOUTH.z),
		Vector3(1045, 5.2, -240),
		Vector3(1134, 1.2, -247),
		Region.KILN_GUEST_BERTH,
	])
	var track := Curve3D.new()
	track.bake_interval = 3.0
	for i in points.size():
		if i == 0 or i == points.size() - 1:
			track.add_point(points[i])
		else:
			var before := points[i] - points[i - 1]
			var after := points[i + 1] - points[i]
			var tangent := (before.normalized() + after.normalized()).normalized()
			var reach := minf(before.length(), after.length()) * 0.22
			track.add_point(points[i], -tangent * reach, tangent * reach)
	return track

func sync_fleet(service: Service, clock: float, dispatched := false) -> void:
	var park_id: String = service.parked.get("id", "")
	var berth: String = service.parked.get("berth", "")
	var moving := service.transferring()
	var at_kiln := service.parked_at_kiln()
	var token := park_id + ":" + berth + ":" + ("out" if dispatched else "in")
	if token != parked_key:
		parked_key = token
		for id in stored_boats:
			var model: Node3D = stored_boats[id]
			var hull: StaticBody3D = stored_hulls[id]
			model.visible = (id == park_id) and not dispatched
			pilots[id].visible = model.visible and moving
			if model.visible and not moving:
				model.position = service.berth_position(berth)
				model.rotation = Vector3(0, -PI / 2.0 if at_kiln else PI / 2.0 + 0.24, 0)
			hull.collision_layer = Shore.LAYER if model.visible and not moving else 0
		parked_sign.visible = not park_id.is_empty() and not dispatched
		ferry_hand.visible = at_kiln and not dispatched
		mooring_lines.visible = at_kiln and not dispatched
		if not park_id.is_empty() and not dispatched:
			var name_upper := service.craft_name(park_id).to_upper()
			parked_sign.text = (name_upper + " · NELL’S FERRY") if moving else (name_upper + " · MADE FAST" if at_kiln else name_upper)
	if park_id.is_empty() or dispatched:
		return
	var boat: Node3D = stored_boats[park_id]
	if moving:
		var homebound := service.transfer_destination() != Service.KILN
		var path: Curve3D = ferry_tracks[service.transfer_destination() if homebound else service.parked["from"]]
		var progress := 1.0 - service.transfer_remaining(clock) / Service.TRANSFER_SECONDS
		var span := path.get_baked_length()
		var at := (0.5 - 0.5 * cos(progress * PI)) * span
		if homebound:
			at = span - at
		boat.position = path.sample_baked(at)
		var ahead := path.sample_baked(minf(at + 5.0, span))
		var astern := path.sample_baked(maxf(at - 5.0, 0.0))
		var direction := (ahead - astern).normalized() * (-1.0 if homebound else 1.0)
		boat.rotation = Vector3(asin(clampf(direction.y, -1.0, 1.0)) * 0.65, -atan2(direction.x, -direction.z), 0.0)
		for screw in stored_props[park_id]:
			screw.rotation.z = clock * 21.0
	elif at_kiln:
		boat.position.y = Region.KILN_GUEST_BERTH.y + 0.06 * sin(clock * 2.2)
		ferry_hand.position = Region.KILN_GUEST_BERTH + Vector3(-2.0 + 2.4 * sin(clock * 0.64), 0.32, -12.4)
		ferry_hand.rotation.y = PI / 2.0 if cos(clock * 0.64) > 0.0 else -PI / 2.0
	parked_sign.position = boat.position + Vector3.UP * 3.8
