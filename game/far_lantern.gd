extends "res://game/terrain/archipelago.gd"
## Far Lantern is a fixed civic raft harbour, with an open water guest berth.
const Region = preload("res://game/region.gd")
const Survey = preload("res://game/outer_survey.gd")
const Service = preload("res://game/grotto_service.gd")
const TIMBER := Color("#836652")
const COPPER := Color("#ba775c")
const GREEN := Color("#668e86")
const OCHRE := Color("#d1a16d")
var world
var watch := Node3D.new()
var home_chart := Node3D.new()
var approach_lamps := Node3D.new()
var gauge := Node3D.new()
var quay_crew: Node3D
var crew_origin: Vector3

func _ready() -> void:
	world = get_parent()
	for spec in [
		[Vector3(-1275, -8, -720), Vector2(136, 67), 156.0, 3.4],
		[Vector3(-1430, -11, -695), Vector2(133, 111), 236.0, 1.8],
		[Vector3(-1487, -12, -474), Vector2(145, 118), 284.0, 4.2],
		[Vector3(-1324, -6, -467), Vector2(70, 40), 111.0, 2.2],
		[Vector3(-1167, -6, -682), Vector2(75, 52), 104.0, 4.5],
		[Vector3(-1194, -3, -462), Vector2(35, 26), 41.0, 3.2],
		[Vector3(-1038, -3, -638), Vector2(39, 22), 39.0, 4.4],
		[Vector3(-907, -4, -703), Vector2(46, 34), 70.0, 2.1],
		[Vector3(-840, -4, -501), Vector2(34, 16), 68.0, 2.9],
		[Vector3(-1425, -8, -856), Vector2(127, 67), 187.0, 1.4],
	]:
		landform("Far Lantern basalt", spec[0], spec[1], spec[2], spec[3], 36, 18)
	var berth := Region.RAFT_DESK + Vector3(0, 0, -8)
	make_barge(berth + Vector3(-9, 0, -28), Vector3(53, 3, 23), COPPER, 2)
	make_barge(berth + Vector3(-62, 0, -27), Vector3(39, 3, 19), GREEN, 1)
	make_barge(berth + Vector3(-51, 0, 9), Vector3(38, 3, 19), OCHRE, 1)
	make_barge(berth + Vector3(-7, 0, -67), Vector3(43, 3, 20), GREEN, 2)
	gangway(berth + Vector3(-39, 2.4, -27), Vector3(8, 0.55, 4))
	gangway(berth + Vector3(-58, 2.4, -9), Vector3(4, 0.55, 18))
	gangway(berth + Vector3(-8, 2.4, -48), Vector3(4, 0.55, 20))
	# Give each working deck a distinct silhouette within the existing hull footprints.
	var tender_deck := berth + Vector3(-62, 2.1, -27)
	var chart_deck := berth + Vector3(-51, 2.1, 9)
	var freight_deck := berth + Vector3(5, 2.1, -64)
	for j in 5:
		var cargo := freight_deck + Vector3(j * 2.1 - 4, 0.6, 5.5)
		world.box(self, Vector3(1.78, 1.25, 1.62), cargo, TIMBER.lerp(OCHRE, j * 0.12))
		for band in [-0.57, 0.57]:
			world.box(self, Vector3(0.19, 1.28, 1.66), cargo + Vector3(band, 0, 0), Palette.INK)
	for end in [-1.0, 1.0]:
		world.barrel(self, 1.4, 1.15, 3.6, tender_deck + Vector3(end * 10, 1.1, 3.7), GREEN.darkened(0.32), 12)
		world.barrel(self, 0.53, 0.68, 4.9, tender_deck + Vector3(end * 7.9, 4.1, -1.7), Palette.INK, 10)
	world.box(self, Vector3(12.3, 0.24, 4.6), chart_deck + Vector3(2, 3.25, 6.3), COPPER)
	for x in [-3.8, 7.8]:
		world.box(self, Vector3(0.20, 3.35, 0.19), chart_deck + Vector3(x, 1.61, 7.9), TIMBER)
	var desk := chart_deck + Vector3(2, 0.81, 6.1)
	world.box(self, Vector3(5.0, 1.55, 1.7), desk, TIMBER)
	world.box(self, Vector3(3.6, 0.06, 1.42), desk + Vector3.UP * 0.8, Palette.SAIL)
	quay_crew = world.rescue_view.person(self, GREEN)
	crew_origin = chart_deck + Vector3(1, 0.03, 8.1)
	var crane := berth + Vector3(-29, 2.5, -28)
	world.box(self, Vector3(19, 0.9, 1.1), crane + Vector3(6, 17, 0), OCHRE)
	world.box(self, Vector3(0.28, 8, 0.28), crane + Vector3(14, 13, 0), Palette.INK)
	solid_box(self, Vector3(1.1, 19, 1.1), crane + Vector3.UP * 9, Palette.INK)
	var quay_label: Label3D = world.place_sign(berth + Vector3(-10, 12.0, -16), "FAR LANTERN · CHART QUAY")
	quay_label.pixel_size = 0.028
	var hopper := berth + Vector3(-33.0, 2.0, -25.5)
	world.barrel(self, 1.4, 1.7, 1.7, hopper + Vector3.UP, Palette.INK, 10)
	world.barrel(self, 1.05, 1.05, 0.6, hopper + Vector3.UP * 1.95, OCHRE, 10)
	for marker: Vector3 in [berth + Vector3(-15, 0, -16), berth + Vector3(11, 0, -16)]:
		world.barrel(self, 0.24, 0.37, 5.4, marker + Vector3.UP * 3.5, Palette.INK, 8)
		world.box(self, Vector3(0.9, 0.75, 0.82), marker + Vector3.UP * 6.3, Palette.LANTERN, true)
	for pair in [[Region.OUTER_GATE, 25.0], [Region.RAFT_ENTRY, 22.0], [berth + Vector3(52, 0, 0), 15.0]]:
		beacon(self, pair[0] + Vector3(0, 0, pair[1]), Palette.LANTERN)
		beacon(self, pair[0] - Vector3(0, 0, pair[1]), Palette.SKY)
	add_child(approach_lamps)
	for point in [Region.RAFT_LEE, Vector3(-905, 0.9, -563), Vector3(-1116, 0.9, -565)]:
		beacon(approach_lamps, point, Palette.LANTERN)
	add_child(watch)
	world.box(watch, Vector3(7.0, 1.1, 2.8), Vector3.UP * 0.25, GREEN)
	world.box(watch, Vector3(2.1, 1.7, 1.7), Vector3(-1.0, 1.4, 0), Palette.SAIL)
	world.barrel(watch, 0.17, 0.26, 2.1, Vector3(1.9, 1.7, 0), Palette.INK)
	world.barrel(watch, 0.32, 0.32, 0.45, Vector3(1.9, 2.7, 0), Palette.LANTERN, 8).material_override = world.mat(Palette.LANTERN, true)
	add_child(gauge)
	world.barrel(gauge, 0.82, 1.01, 0.85, Vector3.ZERO, COPPER)
	world.barrel(gauge, 0.17, 0.24, 0.65, Vector3.UP * 0.65, Palette.LANTERN, 8).material_override = world.mat(Palette.LANTERN, true)
	var label: Label3D = world.place_sign(Region.RAFT_FLOAT + Vector3.UP * 3, "DRIFT GAUGE")
	label.reparent(gauge)
	label.position = Vector3.UP * 3
	add_child(home_chart)
	home_chart.position = Service.STAFF_SLIP + Vector3(8, 0.28, -8.0)
	world.box(home_chart, Vector3(5.3, 2.8, 0.45), Vector3.UP * 3.6, TIMBER)
	world.box(home_chart, Vector3(4.7, 2.2, 0.12), Vector3(0, 3.6, 0.29), Palette.SAIL)
	for mark in [Vector2(-1.4, 0.16), Vector2(-0.65, -0.18), Vector2(0.10, 0.05), Vector2(1.15, -0.36), Vector2(1.6, -0.48)]:
		world.box(home_chart, Vector3(0.22, 0.18, 0.10), Vector3(mark.x, 3.6 + mark.y, 0.37), GREEN)
	for x in [-2.1, 2.1]:
		world.box(home_chart, Vector3(0.22, 4.8, 0.27), Vector3(x, 2.4, 0), Palette.INK)
		world.box(home_chart, Vector3(0.39, 0.43, 0.36), Vector3(x, 4.6, 0.36), Palette.LANTERN, true)
	var title: Label3D = world.place_sign(home_chart.position + Vector3(0, 5.5, 0), "THE OUTER CHART · WREN’S")
	title.reparent(home_chart, true)
	title.pixel_size = 0.025
	sync(Survey.new(), 0.0)

func solid_box(parent: Node3D, size: Vector3, at: Vector3, tint: Color) -> void:
	world.box(parent, size, at, tint)
	var shape := BoxShape3D.new()
	shape.size = size
	Contact.solid(parent, shape, at)

func gangway(at: Vector3, size: Vector3) -> void:
	solid_box(self, size, at, TIMBER)
	var rail := Vector3(size.x, 0.16, 0.16) if size.x > size.z else Vector3(0.16, 0.16, size.z)
	var shoulder := Vector3(0, 0.9, size.z * 0.48) if size.x > size.z else Vector3(size.x * 0.48, 0.9, 0)
	world.box(self, rail, at + shoulder, Palette.INK)
	world.box(self, rail, at + Vector3(-shoulder.x, shoulder.y, -shoulder.z), Palette.INK)

func make_barge(at: Vector3, size: Vector3, color: Color, cabins: int) -> void:
	solid_box(self, size, at, color.darkened(0.26))
	world.box(self, Vector3(size.x + 0.6, 0.38, size.z + 0.7), at + Vector3.UP * 1.65, TIMBER)
	for i in cabins:
		var cabin := at + Vector3(15.0 * (i - (cabins - 1) * 0.5), 4.1, -1.2)
		solid_box(self, Vector3(12, 4.9, 9), cabin, Palette.SAIL)
		for side in [-1, 1]:
			var roof: MeshInstance3D = world.box(self, Vector3(12.9, 0.38, 5.4),
				cabin + Vector3(0, 3.05, side * 2.4), color)
			roof.rotation.x = side * 0.23
		world.barrel(self, 0.55, 0.62, 3.1, cabin + Vector3(-3.5, 3.9, -1.3), Palette.INK)
		for x in [-3.5, 0.0, 3.5]:
			world.box(self, Vector3(1.9, 1.4, 0.1), cabin + Vector3(x, 0.25, 4.54), Palette.LANTERN, true)
		for x in [-5.5, 5.5]:
			world.box(self, Vector3(0.18, 0.27, 3.4), cabin + Vector3(x, -1.74, 6.0), Palette.INK)
	for x in range(-int(size.x * 0.42), int(size.x * 0.42), 4):
		world.box(self, Vector3(0.07, 0.06, size.z * 0.94), at + Vector3(x, 1.86, 0), TIMBER.darkened(0.20))
	for x: float in [-0.43, 0.43]:
		for z: float in [-0.41, 0.38]:
			var post := at + Vector3(size.x * x, 2.44, size.z * z)
			world.barrel(self, 0.18, 0.3, 1.32, post, Palette.INK, 7)
	for x: float in [-0.40, 0.40]:
		var cargo := at + Vector3(x * size.x, 2.47, size.z * 0.23)
		world.box(self, Vector3(2.6, 1.32, 2.1), cargo, OCHRE.darkened(0.23))
		for band in [-0.76, 0.76]:
			world.box(self, Vector3(0.19, 1.36, 2.14), cargo + Vector3(band, 0.0, 0.0), TIMBER)
	for x in range(-int(size.x * 0.42), int(size.x * 0.42), 3):
		world.box(self, Vector3(0.66, 0.68, 0.44), at + Vector3(x, 1.3, size.z * 0.52), Palette.INK)

func beacon(parent: Node3D, at: Vector3, color: Color) -> void:
	world.barrel(parent, 0.65, 1.0, 1.1, at, Palette.INK)
	world.barrel(parent, 0.15, 0.25, 2.1, at + Vector3.UP * 1.55, color)
	world.barrel(parent, 0.4, 0.47, 0.52, at + Vector3.UP * 2.72, color, 8).material_override = world.mat(color, true)

func sync(run: Survey, clock: float) -> void:
	quay_crew.position = crew_origin + Vector3(3.6 * sin(clock * 0.46), 0, 0)
	quay_crew.rotation.y = PI / 2 if cos(clock * 0.46) > 0 else -PI / 2
	home_chart.visible = run.finished()
	var ready := run.crew_ready(clock)
	approach_lamps.visible = (ready and run.crew == Survey.Crew.IONA) or run.home_watch == Survey.Crew.IONA
	watch.visible = run.crew == Survey.Crew.PLOVER or run.home_watch == Survey.Crew.PLOVER
	var duration := clampf((run.ready_at - clock) / Survey.OPEN_TIME, 0.0, 1.0) if run.crew == Survey.Crew.PLOVER else 0.0
	watch.position = Region.RAFT_ENTRY.lerp(Region.RAFT_REACH, duration) + Vector3(0, sin(clock * 3.0) * 0.16, -13)
	watch.rotation.y = 0.19 * sin(clock)
	gauge.visible = run.job == Survey.Job.SALVAGE and run.stage == Survey.Stage.OUTBOUND and ready
	gauge.position = Region.RAFT_FLOAT + Vector3.UP * sin(clock * 3.0) * 0.17
