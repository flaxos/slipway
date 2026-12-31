extends Node3D

const Region = preload("res://game/region.gd")
const Palette = preload("res://game/palette.gd")
const Shore = preload("res://game/shore_contact.gd")
const OCHRE := Color("#cba36d")
const LIMESTONE := Color("#dfcea5")
const RED_TILE := Color("#9c5646")
const VERDIGRIS := Color("#638179")
const PLASTER := Color("#c5907e")
const QUAY := Color("#707c75")
const ROOFS := [RED_TILE, Color("#88614f"), Color("#765c4f"), Color("#617e77")]
const WALLS := [OCHRE, LIMESTONE, PLASTER, Color("#aeae87"), Color("#b9cbb4")]

var lagoon
var blocks: Dictionary = {}
var traffic: Array[Node3D] = []
var cottage_count := 0
var silk_exchange_sign: Label3D
var silk_demand_banner: MeshInstance3D

func _ready() -> void:
	lagoon = get_parent()
	var range_meshes := preload("res://game/terrain/bellwater_ranges.gd").new()
	range_meshes.name = "BasinRanges"
	add_child(range_meshes)
	make_west_bank()
	make_east_cut()
	for spec in [
		[Vector3(-77, 0, -1465), true], [Vector3(134, 0, -1465), false],
		[Vector3(-108, 0, -1760), true], [Vector3(165, 0, -1760), false],
		[Vector3(-224, 0, -2110), true], [Vector3(-61, 0, -2110), false],
		[Vector3(-350, 0, -2267), true], [Vector3(-295, 0, -2267), false],
		[Vector3(-356, 0, -2418), true], [Vector3(-296, 0, -2418), false],
	]:
		beacon(spec[0], spec[1])
	# Larger entry lights are readable against the headlands on the way north.
	headlight(Vector3(-119, 0, -1532), true)
	headlight(Vector3(189, 0, -1532), false)
	for i in 3:
		make_vessel(i)
	make_sky_banks()
	bake_blocks()
	_build_silk_exchange()
	update_traffic(0.0)

func mark_block(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	Shore.solid(self, shape, at)

func piece(at: Vector3, size: Vector3, color: Color, bank: String, glow := false, pitched := false) -> void:
	var key := [bank, color, glow, pitched]
	if not blocks.has(key):
		blocks[key] = []
	blocks[key].append(Transform3D(Basis.from_scale(size), at))

func roof_mesh() -> ArrayMesh:
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [
		Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5),
		Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5),
		Vector3(0, 0.5, -0.31), Vector3(0, 0.5, 0.31),
	]
	for index in [0, 1, 4, 1, 2, 5, 1, 5, 4, 2, 3, 5, 3, 0, 4, 3, 4, 5, 0, 3, 2, 0, 2, 1]:
		roof.add_vertex(corners[index])
	roof.generate_normals()
	return roof.commit()

func bake_blocks() -> void:
	var hipped := roof_mesh()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	for key in blocks:
		var items: Array = blocks[key]
		var scene_mesh: Mesh = hipped if key[3] else cube
		var grouped := MultiMesh.new()
		grouped.transform_format = MultiMesh.TRANSFORM_3D
		grouped.mesh = scene_mesh
		grouped.instance_count = items.size()
		for i in items.size():
			grouped.set_instance_transform(i, items[i])
		var part := MultiMeshInstance3D.new()
		part.name = key[0] + "Materials"
		part.multimesh = grouped
		part.material_override = lagoon.mat(key[1], key[2])
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(key[0]).ends_with("Details"):
			part.visibility_range_end = 480.0
			part.visibility_range_end_margin = 55.0
		add_child(part, true)
	blocks.clear()

func quay(at: Vector3, width: float, length: float, bank: String) -> void:
	var size := Vector3(width, at.y + 3.0, length)
	var plinth := Vector3(at.x, (at.y - 3.0) * 0.5, at.z)
	piece(plinth, size, QUAY, bank)
	mark_block(plinth, size)
	piece(at + Vector3.UP * 0.22, Vector3(width + 1.2, 0.50, length + 1.0), LIMESTONE, bank)
	for z in range(-int(length / 2.0) + 3, int(length / 2.0), 7):
		piece(at + Vector3(width * 0.50, -0.46, z), Vector3(0.22, 0.4, 4.9), OCHRE.darkened(0.27), bank + "Details")
	for z in range(-int(length / 2.0) + 5, int(length / 2.0), 12):
		piece(at + Vector3(width * 0.5 - 0.8, 0.75, z), Vector3(0.33, 1.5, 0.45), Palette.TIMBER, bank + "Details")

func town_house(at: Vector3, size: Vector3, index: int, bank: String, face := 1.0, detail := true) -> void:
	var wall: Color = WALLS[index % WALLS.size()]
	var roof: Color = ROOFS[(index + 1) % ROOFS.size()]
	var center := at + Vector3.UP * size.y * 0.5
	piece(center, size, wall, bank)
	mark_block(center, size)
	var roof_base := at + Vector3.UP * size.y
	piece(roof_base + Vector3.UP * 0.18, Vector3(size.x + 0.72, 0.42, size.z + 0.68), roof.darkened(0.14), bank)
	if index % 5 != 0:
		var rise := 1.65 + float(index % 4) * 0.70
		piece(roof_base + Vector3.UP * (0.38 + rise * 0.5), Vector3(size.x + 0.58, rise, size.z + 0.58), roof, bank, false, true)
	if detail and index % 2 == 0:
		var stack := roof_base + Vector3(-size.x * 0.29, 1.5, size.z * 0.26)
		piece(stack, Vector3(0.94, 3.06, 0.95), wall.darkened(0.28), bank + "Details")
		piece(stack + Vector3.UP * 1.57, Vector3(1.19, 0.32, 1.19), roof.darkened(0.20), bank + "Details")
	var front := at.x + size.x * 0.5 * face
	var floor_count := maxi(1, int(size.y / 3.9))
	if not detail:
		floor_count = mini(floor_count, 2)
	var window_count := maxi(2, int(size.z / 3.2))
	for level in floor_count:
		var y := at.y + 2.0 + level * 3.35
		for span in window_count:
			var z := at.z + (float(span + 1) / float(window_count + 1) - 0.5) * (size.z - 0.6)
			var warm := (span + level + index) % 5 != 0
			var frame_group := bank + "Details"
			var window_group := frame_group if detail else bank
			if detail:
				piece(Vector3(front, y, z), Vector3(0.28, 2.04, 1.56), wall.darkened(0.38), frame_group)
				piece(Vector3(front + 0.27 * face, y - 1.10, z), Vector3(0.60, 0.24, 1.82), LIMESTONE.darkened(0.10), frame_group)
			piece(Vector3(front + 0.17 * face, y, z), Vector3(0.22, 1.50, 1.18),
				Color("#e9ae67") if warm else Color("#476664"), window_group, warm)
			if detail:
				piece(Vector3(front + 0.34 * face, y, z), Vector3(0.10, 1.48, 0.10), wall.darkened(0.30), frame_group)
	if detail:
		var door := Vector3(front + 0.17 * face, at.y + 1.03, at.z)
		piece(door, Vector3(0.28, 2.20, 1.61), VERDIGRIS.darkened(0.22), bank + "Details")
		if index % 3 == 0:
			piece(door + Vector3(0.94 * face, 1.65, 0), Vector3(2.14, 0.26, size.z * 0.58), roof, bank)
	cottage_count += 1

func stairs(at: Vector3, rise: float, run: float, bank: String) -> void:
	for i in 24:
		var t := float(i + 1) / 24.0
		var tread := at + Vector3(0, t * rise - 0.24, t * run)
		piece(tread, Vector3(5.2, 0.59, absf(run) / 24.0 + 0.13), LIMESTONE.darkened(0.16), bank)
		if i % 4 == 0:
			piece(tread + Vector3(2.28, 0.76, 0), Vector3(0.21, 1.5, 0.23), Palette.TIMBER, bank)
	var landing := at + Vector3(-3.1, rise - 0.18, run)
	piece(landing, Vector3(7.4, 0.56, 6.2), LIMESTONE, bank)
	for support in [0.26, 0.56, 0.86]:
		var length: float = rise * support
		piece(at + Vector3(2.1, length / 2.0, run * support),
			Vector3(0.68, length, 0.68), QUAY, bank)

func make_west_bank() -> void:
	quay(Vector3(-429, 2.1, -2348), 70, 304, "LowerQuay")
	quay(Vector3(-499, 17.0, -2348), 68, 279, "Market")
	quay(Vector3(-558, 41.5, -2371), 56, 206, "Steps")
	quay(Vector3(-601, 62.0, -2382), 37, 133, "Upper")
	for i in 19:
		var z := -2486.0 + i * 15.5
		if i != 7 and i != 8 and i != 10:
			town_house(Vector3(-442 - float(i % 3) * 3.1, 2.6, z),
				Vector3(18.5 + i % 4, 7.7 + (i * 5 % 9), 12.2 + i % 2), i, "LowerQuay")
		if i < 17 and i != 6 and i != 9:
			town_house(Vector3(-509 - float(i % 2) * 2.7, 17.4, z + 5),
				Vector3(15.0 + i % 4, 9.6 + (i * 3 % 7), 11.7), i + 3, "Market")
		if i > 2 and i < 16:
			town_house(Vector3(-562, 41.9, z), Vector3(17.0, 8.5 + (i * 7 % 9), 11.4), i + 1, "Steps")
		if i > 5 and i < 14:
			town_house(Vector3(-601, 62.4, z - 9.0), Vector3(15.0, 8.9 + (i * 5 % 12), 12.8), i, "Upper", 1.0, false)

	for z in [-2461.0, -2359.0, -2259.0]:
		stairs(Vector3(-461.7, 2.8, z), 14.5, 31, "Market")
		stairs(Vector3(-526.1, 17.7, z + 22.0), 24.0, -37, "Steps")
		piece(Vector3(-456, 2.77, z), Vector3(13, 0.44, 6.4), LIMESTONE, "LowerQuay")
	for z in range(-2478, -2216, 8):
		for ledge in [Vector2(-464.7, 17), Vector2(-529.6, 41.5)]:
			piece(Vector3(ledge.x, ledge.y - 4.2, z), Vector3(0.62, 5.6, 1.08), QUAY.darkened(0.22), "MarketDetails")
			piece(Vector3(ledge.x + 0.31, ledge.y - 0.45, z), Vector3(0.57, 0.61, 7.54), LIMESTONE.darkened(0.20), "Market")


	# Packet office, roofed fish market, and the clock tower anchor different terraces.
	town_house(Vector3(-419, 2.65, -2348), Vector3(22, 10.3, 27), 1, "LowerQuay")
	for z in [-2363.0, -2355.0, -2347.0, -2339.0, -2332.0]:
		piece(Vector3(-402, 4.7, z), Vector3(0.65, 4.1, 0.65), OCHRE, "LowerQuay")
	piece(Vector3(-405, 7.04, -2348), Vector3(9.6, 0.45, 36), VERDIGRIS, "LowerQuay")
	quay(Vector3(-376, 1.12, -2352), 36, 14, "LowerQuay")
	quay(Vector3(-373, 1.12, -2391), 42, 8, "LowerQuay")
	for i in 14:
		var z := -2230.0 - i * 17.7
		piece(Vector3(-396.6, 4.6, z), Vector3(0.32, 4.9, 0.31), Palette.TIMBER, "LowerQuayDetails")
		piece(Vector3(-396.6, 7.11, z), Vector3(0.72, 0.68, 0.72), Palette.LANTERN, "LowerQuay", true)
		var size := Vector3(2.3, 1.5, 3.0)
		piece(Vector3(-405 - (i % 3) * 1.25, 3.1, z - 2.6), size, ROOFS[i % ROOFS.size()], "LowerQuayDetails")
	for z in range(-2489, -2202, 22):
		piece(Vector3(-413, 2.62, z), Vector3(14.0, 0.035, 0.18), QUAY.lightened(0.21), "LowerQuayDetails")
	for z in [-2421.0, -2368.0, -2331.0, -2285.0]:
		var light := OmniLight3D.new()
		light.light_color = Palette.LANTERN
		light.omni_range = 17.0
		light.light_energy = 2.2
		add_child(light)
		light.position = Vector3(-397, 6.75, z)
	for i in 6:
		var z := -2368.0 + i * 4.9
		var cloth: Color = [VERDIGRIS, OCHRE, PLASTER][i % 3]
		piece(Vector3(-398.5, 6.64, z), Vector3(4.6, 0.27, 3.15), cloth, "LowerQuay")
		piece(Vector3(-396.18, 6.39, z), Vector3(0.14, 0.53, 3.15), cloth.lightened(0.11), "LowerQuayDetails")
	for i in 6:
		var p := Vector3(-411.0 + i * 13.8, 1.2, -2199 - i * 2.2)
		var sea_wall: MeshInstance3D = lagoon.barrel(self, 4.1, 6.6, 3.9, p, QUAY, 8)
		Shore.mark_rock(sea_wall, 8, 4.1, 6.6, 3.9)
	town_house(Vector3(-551, 42, -2323), Vector3(13.0, 32.0, 13.2), 3, "Steps")
	for lift in 4:
		piece(Vector3(-551, 75.0 + lift * 1.72, -2323), Vector3(13.1 - lift * 2.3, 1.73, 13.4 - lift * 2.3), VERDIGRIS, "Steps")
	piece(Vector3(-543.8, 68.7, -2323), Vector3(0.50, 4.4, 4.4), Palette.INK, "Steps")
	piece(Vector3(-543.45, 68.7, -2323), Vector3(0.32, 3.6, 3.6), Palette.SAIL, "Steps")
	piece(Vector3(-543.25, 69.23, -2323), Vector3(0.2, 1.2, 0.21), Palette.INK, "Steps")
	piece(Vector3(-543.23, 68.7, -2322.55), Vector3(0.2, 0.20, 1.02), Palette.INK, "Steps")
	sign_at(Vector3(-405, 15.2, -2348), "BELLWATER PACKET QUAY")
	sign_at(Vector3(-491, 30.0, -2428), "ROPE MARKET")
	sign_at(Vector3(-546, 84.0, -2323), "BELL STEPS")
	for i in 5:
		var at := Vector3(-547 - i % 2 * 6, 42.2 + float(i % 2) * 20.2, -2291 + i * 13.5)
		var tree: MeshInstance3D = lagoon.barrel(self, 0.25, 1.55, 7.2, at + Vector3.UP * 4.6, VERDIGRIS.darkened(0.30), 7)
		tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lagoon.barrel(self, 0.20, 0.25, 2.6, at + Vector3.UP * 0.7, Palette.TIMBER, 6)

func make_east_cut() -> void:
	quay(Vector3(433, 1.8, -2470), 64, 168, "EastCut")
	quay(Vector3(492, 11.8, -2510), 49, 117, "EastCut")
	for i in 9:
		town_house(Vector3(431, 2.2, -2535 + i * 17.2), Vector3(25, 10.5 + i % 4, 13.6),
			i + 5, "EastCut", -1.0, false)
		if i < 6:
			town_house(Vector3(480, 12.2, -2554 + i * 16.0), Vector3(23, 9.5 + i % 3, 12.3),
				i, "EastCut", -1.0, false)
	for i in 3:
		var p := Vector3(414 + i * 16, 14, -2549)
		var tank: MeshInstance3D = lagoon.barrel(self, 5.6, 6.6, 23.0, p, VERDIGRIS, 12)
		Shore.mark_rock(tank, 12, 5.6, 6.6, 23.0)
	for z in [-2512.0, -2467.0]:
		piece(Vector3(410, 11.5, z), Vector3(1.0, 19.2, 1.0), Palette.INK, "EastCut")
		piece(Vector3(401, 21.1, z), Vector3(21.0, 0.9, 1.15), OCHRE, "EastCut")
		piece(Vector3(393, 17.5, z), Vector3(0.20, 6.8, 0.20), Palette.INK, "EastCut")
	for z in [-2541.0, -2501.0, -2461.0, -2419.0]:
		var light := OmniLight3D.new()
		light.light_color = Palette.LANTERN
		light.omni_range = 26.0
		light.light_energy = 2.3
		add_child(light)
		light.position = Vector3(414, 6.3, z)
		piece(Vector3(407, 4.0, z), Vector3(0.38, 4.8, 0.37), Palette.INK, "EastCutDetails")
		piece(Vector3(407, 6.56, z), Vector3(0.95, 0.76, 0.95), Palette.LANTERN, "EastCut", true)
	sign_at(Vector3(405, 28, -2460), "EAST CUT WORKS")

func beacon(at: Vector3, port: bool) -> void:
	var paint := Palette.VERMILION if port else VERDIGRIS
	lagoon.barrel(self, 1.1, 1.55, 1.25, at + Vector3.UP * 0.48, paint, 10)
	lagoon.barrel(self, 0.18, 0.32, 4.4, at + Vector3.UP * 2.7, Palette.INK, 8)
	piece(at + Vector3.UP * 5.13, Vector3(0.89, 0.76, 0.89), Palette.LANTERN, "PilotLights", true)

func headlight(at: Vector3, port: bool) -> void:
	var shaft: MeshInstance3D = lagoon.barrel(self, 3.1, 4.2, 19.0, at + Vector3.UP * 8.8, LIMESTONE, 10)
	Shore.mark_rock(shaft, 10, 3.1, 4.2, 19.0)
	lagoon.barrel(self, 3.14, 3.44, 2.3, at + Vector3.UP * 19, Palette.VERMILION if port else VERDIGRIS, 10)
	piece(at + Vector3.UP * 21.25, Vector3(3.95, 2.4, 3.95), Palette.LANTERN, "PilotLights", true)
	lagoon.barrel(self, 0.0, 3.2, 3.6, at + Vector3.UP * 24, RED_TILE, 10)
	var lamp := OmniLight3D.new()
	lamp.light_color = Palette.LANTERN
	lamp.light_energy = 1.6
	lamp.omni_range = 44
	add_child(lamp)
	lamp.position = at + Vector3.UP * 21.6

func make_vessel(index: int) -> void:
	var boat := Node3D.new()
	add_child(boat)
	traffic.append(boat)
	var shell := SphereMesh.new()
	shell.radial_segments = 20
	shell.rings = 10
	var length := 13.0 + 3.5 * index
	lagoon.mesh(boat, shell, Vector3.ZERO, [VERDIGRIS, RED_TILE, Palette.TIMBER][index]).scale = Vector3(3.5, 1.85, length)
	var hull := CapsuleShape3D.new()
	hull.radius = 2.4
	hull.height = length * 1.88
	var proxy := Shore.solid(boat, hull, Vector3.ZERO)
	proxy.rotation.x = PI / 2.0
	var house: MeshInstance3D = lagoon.box(boat, Vector3(5.0, 2.75, 7.0), Vector3(0, 2.4, 1.8), LIMESTONE)
	Shore.mark_box(house)
	lagoon.box(boat, Vector3(5.6, 0.36, 7.8), Vector3(0, 4.0, 1.8), ROOFS[index])
	for x in [-1.5, 0.0, 1.5]:
		lagoon.box(boat, Vector3(0.92, 0.75, 0.12), Vector3(x, 2.95, -1.72), Palette.LANTERN, true)
	lagoon.barrel(boat, 0.54, 0.67, 4.1, Vector3(0, 4.85, 5.2), Palette.INK, 9)
	for z in [-9.2, 8.5]:
		lagoon.barrel(boat, 0.10, 0.21, 6.3, Vector3(0, 4.5, z), Palette.TIMBER, 8)
		lagoon.box(boat, Vector3(0.55, 0.55, 0.55), Vector3(0, 7.9, z), Palette.LANTERN, true)
	for side in [-1.0, 1.0]:
		var trail: MeshInstance3D = lagoon.box(boat, Vector3(0.40, 0.024, 16.5),
			Vector3(side * 2.75, -0.70, length + 5.5), Color("#82b7b1"))
		trail.rotation.y = side * 0.17

func update_traffic(clock: float) -> void:
	for i in traffic.size():
		var beat := TAU * fposmod(clock / (160.0 + i * 32.0) + i * 0.27, 1.0)
		var center := Vector3(-134 + i * 141, 0.76, -2530 + i * 83)
		traffic[i].position = center + Vector3(cos(beat) * (64 + i * 18), sin(beat * 2.0) * 0.09, sin(beat) * (86 + i * 11))
		traffic[i].rotation.y = atan2(sin(beat) * (64 + i * 18), -cos(beat) * (86 + i * 11))

func make_sky_banks() -> void:
	var shape := SphereMesh.new()
	shape.radial_segments = 14
	shape.rings = 6
	for i in 6:
		var cloud: MeshInstance3D = lagoon.mesh(self, shape,
			Vector3(-820 + i * 102, 215 + cos(i * 0.85) * 17, -2866 + sin(i * 0.74) * 75),
			Color("#c0c7c0").lerp(Color("#ebd5b0"), float(i) / 8.0))
		cloud.scale = Vector3(120 + i * 5, 15 + (i % 3) * 6, 51)
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sign_at(at: Vector3, label: String) -> void:
	var sign: Label3D = lagoon.place_sign(at, label)
	sign.pixel_size = 0.056

func _build_silk_exchange() -> void:
	# Sprint 06 · Live Bellwater Silk Exchange awning & demand indicator visible from the water runway!
	var ex_root := Node3D.new()
	ex_root.name = "BellwaterSilkExchange"
	ex_root.position = Vector3(-378.0, 2.2, -2350.0)
	add_child(ex_root)
	lagoon.box(ex_root, Vector3(9.0, 0.35, 14.0), Vector3(0.0, 4.4, 0.0), Color("#d99c42"))
	silk_demand_banner = lagoon.box(ex_root, Vector3(0.35, 2.4, 11.5), Vector3(4.5, 5.8, 0.0), Palette.LANTERN, true)
	silk_exchange_sign = lagoon.place_sign(Vector3(-362.0, 14.2, -2325.0), "BELLWATER SILK EXCHANGE\nHIGH DEMAND · 55s")
	silk_exchange_sign.font_size = 36
	silk_exchange_sign.pixel_size = 0.032
	silk_exchange_sign.outline_size = 8
	silk_exchange_sign.outline_modulate = Color("#12191c")
	silk_exchange_sign.modulate = Color("#ffe599")

func sync_bellwater_state(open_orders: int, quote_price: int, high_demand: bool) -> void:
	if silk_demand_banner != null:
		silk_demand_banner.visible = high_demand and open_orders > 0
	if silk_exchange_sign != null:
		var hd_txt := "HIGH DEMAND" if (high_demand and open_orders > 0) else "SILK EXCHANGE"
		silk_exchange_sign.text = "BELLWATER SILK EXCHANGE\n%s · %ds (%d ORDERS)" % [hd_txt, quote_price, open_orders]
