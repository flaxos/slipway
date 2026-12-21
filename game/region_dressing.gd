extends Node3D
## A few repeatable shore pieces, placed at authored working sites.
const Region = preload("res://game/region.gd")
const Contact = preload("res://game/shore_contact.gd")
const Palette = preload("res://game/palette.gd")
var lagoon
var station_lenses: Array[StandardMaterial3D] = []
var station_lights: Array[OmniLight3D] = []
var signal_powered := false
var tender := Node3D.new()
const TENDER_NEAR := Vector3(-64, 0.53, -446)
const TENDER_FAR := Vector3(-18, 0.53, -408)
const TENDER_PERIOD := 106.0

func _ready() -> void:
	lagoon = get_parent()
	for id in Region.CHANNELS:
		var pair: Array = Region.CHANNELS[id]
		for i in 2:
			buoy(pair[i], i == 0, id == "grotto")

	var haven := Region.NEEDLEHAVEN + Vector3(-13, 0, -5)
	pier(haven, 16.0, 4.2)
	house(haven + Vector3(-4, 0.95, -2.8), Vector3(5.4, 3.1, 4.5), Palette.SAGE, Palette.TIMBER)
	house(haven + Vector3(-10, 0.95, -5), Vector3(4.3, 2.6, 3.8), Palette.TIMBER, Palette.VERMILION)
	var stack := haven + Vector3(-1.2, 1.45, 1.02)
	lagoon.barrel(self, 0.46, 0.46, 1.25, stack, Palette.INK, 10)
	lagoon.barrel(self, 0.48, 0.53, 0.20, stack + Vector3.UP * 0.48, Palette.VERMILION, 10)
	lagoon.place_sign(Region.NEEDLEHAVEN + Vector3(-11, 6.7, -4.0), "NEEDLEHAVEN · PUBLIC SLIP")

	var crown := Region.CROWN_LANDING + Vector3(0, 0, -5)
	pier(crown, 19.0, 4.8)
	house(crown + Vector3(3.7, 0.95, -2.0), Vector3(7.2, 3.2, 4.0), Palette.SAIL, Palette.TIMBER)
	house(crown + Vector3(14, 1.0, -9), Vector3(8.2, 4.0, 4.3), Palette.SAGE, Palette.TIMBER)
	for x in [-6.0, -2.0, 2.0]:
		var tower := crown + Vector3(x, 0, -1.7)
		lagoon.box(self, Vector3(0.3, 8.8, 0.34), tower + Vector3.UP * 4.42, Palette.INK)
		lagoon.box(self, Vector3(0.43, 0.38, 0.43), tower + Vector3.UP * 8.9, Palette.LANTERN, true)
	pier(crown + Vector3(14, 6, -13), 14.0, 3.6)
	house(crown + Vector3(14, 7.1, -13.6), Vector3(6.4, 3.1, 4.3), Palette.SAIL, Palette.VERMILION)
	lagoon.place_sign(crown + Vector3(4, 7.8, 1.7), "CROWN TENDERS")

	var kettle := Region.KETTLE_JETTY
	pier(kettle, 11.0, 3.0)
	house(kettle + Vector3(-1.2, 1.0, -2.2), Vector3(4.7, 2.7, 3.4), Palette.BASALT, Palette.VERMILION)
	# A narrow lamp gantry on the sheltered side keeps the exposed tide lane empty.
	for x in [-4.2, 4.2]:
		lagoon.box(self, Vector3(0.21, 5.7, 0.26), kettle + Vector3(x, 2.9, -0.6), Palette.TIMBER)
	lagoon.box(self, Vector3(8.8, 0.32, 0.33), kettle + Vector3(0, 5.65, -0.6), Palette.TIMBER)
	lagoon.box(self, Vector3(0.52, 0.62, 0.53), kettle + Vector3(0, 5.22, -0.6), Palette.LANTERN, true)
	lagoon.place_sign(kettle + Vector3(-2.0, 7.1, 0), "KETTLE SOUNDINGS")

	var lampwick := Region.LAMPWICK_QUAYS
	pier(lampwick, 24.0, 4.8)
	pier(lampwick + Vector3(-10, 4.7, -7.0), 17.0, 3.8)
	for i in 4:
		var above := float(i > 1) * 4.7
		var x := 7.8 - i * 6.8
		house(lampwick + Vector3(x, 1.0 + above, -2.45 - above * 1.45),
			Vector3(4.7, 2.7 + 0.37 * i, 4.2), Palette.SAIL.lerp(Palette.SAGE, float(i) * 0.20),
			Palette.TIMBER if i % 2 else Palette.VERMILION)
	lagoon.place_sign(lampwick + Vector3(1.0, 8, 1.0), "LAMPWICK WEIGH QUAY")
	make_tender()

func make_tender() -> void:
	tender.name = "NeedlehavenTender"
	add_child(tender)
	var shape := SphereMesh.new()
	shape.radial_segments = 16
	shape.rings = 8
	var hull: MeshInstance3D = lagoon.mesh(tender, shape, Vector3.ZERO, Palette.SAGE)
	hull.scale = Vector3(1.9, 0.95, 4.7)
	var hull_proxy := CapsuleShape3D.new()
	hull_proxy.radius = 1.25
	hull_proxy.height = 8.0
	var body := Contact.solid(tender, hull_proxy, Vector3.ZERO)
	body.rotation.x = PI / 2.0
	var wheelhouse: MeshInstance3D = lagoon.box(tender, Vector3(2.43, 1.34, 2.72), Vector3(0, 1.17, 0.35), Palette.SAIL)
	Contact.mark_box(wheelhouse)
	lagoon.box(tender, Vector3(2.68, 0.19, 3.04), Vector3(0, 1.91, 0.35), Palette.VERMILION)
	for x in [-0.68, 0.0, 0.68]:
		lagoon.box(tender, Vector3(0.36, 0.42, 0.075), Vector3(x, 1.35, -1.02), Palette.LANTERN, true)
	lagoon.barrel(tender, 0.12, 0.18, 1.7, Vector3(0, 2.3, 1.44), Palette.INK, 8)
	lagoon.box(tender, Vector3(0.38, 0.35, 0.32), Vector3(0, 3.18, 1.44), Palette.LANTERN, true)
	for lateral in [-1.0, 1.0]:
		var wake: MeshInstance3D = lagoon.box(tender, Vector3(0.14, 0.025, 5.25),
			Vector3(lateral * 1.12, -0.50, 5.82), Palette.SKY)
		wake.rotation.y = lateral * 0.20
	update_traffic(0.0)

func update_traffic(clock: float) -> void:
	var phase := fposmod(clock / TENDER_PERIOD, 1.0)
	# Run a closed circuit outside the public-slip approach and the job lanes.
	var along := (1.0 - cos(TAU * phase)) * 0.5
	var lateral := 11.0 * sin(TAU * phase)
	tender.position = TENDER_NEAR.lerp(TENDER_FAR, along) + Vector3(lateral, 0, -lateral * 0.8)
	var direction := (TENDER_FAR - TENDER_NEAR) * (0.5 * sin(TAU * phase)) \
		+ Vector3(11.0, 0, -8.8) * cos(TAU * phase)
	tender.rotation.y = atan2(-direction.x, -direction.z)

func pier(at: Vector3, width: float, depth: float) -> void:
	var deck: MeshInstance3D = lagoon.box(self, Vector3(width, 0.38, depth), at - Vector3.UP * 0.1, Palette.TIMBER)
	Contact.mark_box(deck)
	for x in [-0.43, -0.16, 0.16, 0.43]:
		for z in [-0.37, 0.37]:
			var height := maxf(2.3, at.y + 1.0)
			var p := at + Vector3(x * width, -height * 0.5 - 0.08, z * depth)
			lagoon.barrel(self, 0.19, 0.24, height, p, Palette.INK, 7)

func house(at: Vector3, size: Vector3, wall: Color, roof: Color) -> void:
	var cabin := at + Vector3(0, size.y * 0.50, 0)
	var structure: MeshInstance3D = lagoon.box(self, size, cabin, wall)
	Contact.mark_box(structure)
	for side in [-1.0, 1.0]:
		var roof_part: MeshInstance3D = lagoon.box(self, Vector3(size.x + 0.45, 0.23, size.z * 0.57),
			cabin + Vector3(0, size.y * 0.5 + 0.26, side * size.z * 0.27), roof)
		roof_part.rotation.x = side * 0.28
		Contact.mark_box(roof_part)
		lagoon.box(self, Vector3(size.x * 0.20, size.y * 0.27, 0.10),
			cabin + Vector3(side * size.x * 0.26, 0.15, size.z * 0.5), Palette.LANTERN, true)
	for x in [-0.43, 0.43]:
		for z in [-0.39, 0.39]:
			var foot := at + Vector3(x * size.x, -0.55, z * size.z)
			lagoon.barrel(self, 0.18, 0.23, 2.12, foot, Palette.TIMBER, 7)

func buoy(at: Vector3, port: bool, powered_by_wren: bool) -> void:
	var paint := Palette.VERMILION if port else Palette.SAGE
	lagoon.barrel(self, 0.58, 0.78, 0.67, at + Vector3.UP * 0.35, paint, 10)
	lagoon.barrel(self, 0.12, 0.24, 2.15, at + Vector3.UP * 1.53, Palette.INK, 8)
	var lens: MeshInstance3D = lagoon.box(self, Vector3(0.45, 0.41, 0.45), at + Vector3.UP * 2.62,
		Palette.INK if powered_by_wren else Palette.LANTERN, true)
	if powered_by_wren:
		station_lenses.append(lens.material_override)
		var lamp := OmniLight3D.new()
		lamp.light_color = Palette.LANTERN
		lamp.omni_range = 8.5
		lamp.light_energy = 1.1
		lamp.visible = false
		add_child(lamp)
		lamp.position = at + Vector3.UP * 2.66
		station_lights.append(lamp)

func sync_restoration(powered: bool) -> void:
	if powered == signal_powered:
		return
	signal_powered = powered
	for lens in station_lenses:
		lens.emission = Palette.LANTERN if powered else Palette.INK
	for lamp in station_lights:
		lamp.visible = powered
