extends Node3D

const Escort = preload("res://game/kettle_escort.gd")
const Palette = preload("res://game/palette.gd")
var lagoon
var plover := Node3D.new()
var corsair := Node3D.new()
var stores := Node3D.new()
var plover_wake := Node3D.new()
var watch_lamp := OmniLight3D.new()
var plover_sign: Label3D
var warning_sign: Label3D
var course_marks: Array[Node3D] = []
var deckhand := Node3D.new()

func _ready() -> void:
	lagoon = get_parent()
	make_plover()
	make_corsair()
	make_marks()
	make_stores()
	sync(lagoon.career.escort, lagoon.sim.pos, lagoon.career.clock)

func make_plover() -> void:
	add_child(plover)
	plover.name = "Plover"
	var shell := SphereMesh.new()
	shell.radial_segments = 16
	shell.rings = 9
	lagoon.mesh(plover, shell, Vector3(0, -0.12, 0), Palette.SAGE).scale = Vector3(2.2, 1.04, 6.8)
	lagoon.box(plover, Vector3(3.87, 0.25, 10.8), Vector3(0, 0.63, 0), Palette.TIMBER)
	lagoon.box(plover, Vector3(3.1, 1.99, 3.3), Vector3(0, 1.75, -1.25), Palette.SAIL)
	lagoon.box(plover, Vector3(3.45, 0.25, 3.77), Vector3(0, 2.91, -1.25), Palette.VERMILION)
	for x in [-0.86, 0.0, 0.86]:
		lagoon.box(plover, Vector3(0.55, 0.62, 0.14), Vector3(x, 2.05, -2.91), Palette.LANTERN, true)
	for x in [-1.4, 1.4]:
		for z in [-4.7, 3.25, 5.0]:
			lagoon.barrel(plover, 0.085, 0.12, 1.16, Vector3(x, 0.9, z), Palette.INK, 7)
	lagoon.box(plover, Vector3(2.38, 1.08, 1.75), Vector3(0, 1.23, 3.4), Palette.TIMBER)
	for x in [-0.76, 0.76]:
		lagoon.box(plover, Vector3(0.15, 1.18, 1.83), Vector3(x, 1.26, 3.4), Palette.INK)
	lagoon.barrel(plover, 0.13, 0.22, 3.86, Vector3(0.83, 3.12, 2.1), Palette.INK, 8)
	lagoon.box(plover, Vector3(0.68, 0.63, 0.70), Vector3(0.83, 5.2, 2.1), Palette.LANTERN, true)
	watch_lamp.light_color = Palette.LANTERN
	watch_lamp.omni_range = 12
	watch_lamp.light_energy = 1.1
	plover.add_child(watch_lamp)
	watch_lamp.position = Vector3(0.83, 4.53, 2.1)
	plover.add_child(plover_wake)
	for side in [-1.0, 1.0]:
		var wash: MeshInstance3D = lagoon.box(plover_wake, Vector3(0.18, 0.022, 7.5),
			Vector3(side * 1.16, -0.87, 8.75), Palette.SKY)
		wash.rotation.y = side * 0.21
	plover.add_child(deckhand)
	deckhand.position = Vector3(-0.65, 0.88, 3.26)
	lagoon.barrel(deckhand, 0.26, 0.36, 0.77, Vector3.UP * 0.72, Palette.VERMILION, 8)
	lagoon.barrel(deckhand, 0.18, 0.20, 0.31, Vector3.UP * 1.26, Palette.SAIL, 8)
	lagoon.barrel(deckhand, 0.19, 0.28, 0.14, Vector3.UP * 1.43, Palette.INK, 8)
	plover_sign = lagoon.place_sign(Vector3.ZERO, "PLOVER · WORK CREW")
	plover_sign.pixel_size = 0.023

func make_corsair() -> void:
	add_child(corsair)
	corsair.name = "CorsairSignaler"
	var hull := SphereMesh.new()
	hull.radial_segments = 16
	hull.rings = 9
	var skin := Color("#524653")
	lagoon.mesh(corsair, hull, Vector3.ZERO, skin).scale = Vector3(3.2, 2.95, 9.1)
	for z in [-3.9, 3.4]:
		lagoon.mesh(corsair, hull, Vector3(0, 0, z), Palette.VERMILION).scale = Vector3(2.99, 2.73, 0.34)
	lagoon.box(corsair, Vector3(0.28, 3.3, 3.7), Vector3(0, 1.94, 7.14), Palette.VERMILION)
	lagoon.box(corsair, Vector3(7.3, 0.17, 2.9), Vector3(0, 0.67, 6.3), skin)
	lagoon.mesh(corsair, hull, Vector3(0, -2.7, -0.2), Palette.INK).scale = Vector3(1.34, 0.91, 4.2)
	for x in [-1.33, 1.33]:
		for z in [0.8, -1.3]:
			lagoon.box(corsair, Vector3(0.18, 0.50, 0.62), Vector3(x, -2.56, z), Color("#fa8057"), true)
	lagoon.box(corsair, Vector3(0.85, 0.66, 0.71), Vector3(0, 2.65, -0.4), Color("#ff744f"), true)
	warning_sign = lagoon.place_sign(Vector3.ZERO, "CORSAIR SIGNAL")
	warning_sign.modulate = Color("#ff9e83")
	warning_sign.pixel_size = 0.022

func make_marks() -> void:
	for i in 2:
		var mark := Node3D.new()
		mark.position = Escort.LEE_WAY[1] + Vector3(7.0, 0.0, -9.0) if i == 0 else Escort.OPEN_WAY[1] + Vector3(11, 0, 8)
		add_child(mark)
		beacon(mark, Palette.SAGE if i == 0 else Palette.VERMILION, Palette.LANTERN)
		course_marks.append(mark)
	for z in [-367.0, -327.0]:
		var limit := Node3D.new()
		limit.position = Vector3(Escort.TRUCE_X, 0.9, z)
		add_child(limit)
		beacon(limit, Palette.SAIL, Color("#c3f2d3"))
		var flag: Label3D = lagoon.place_sign(limit.position + Vector3.UP * 5.0, "WREN’S TRUCE")
		flag.reparent(limit, true)
		flag.pixel_size = 0.024
		course_marks.append(limit)

func beacon(parent: Node3D, paint: Color, lens: Color) -> void:
	lagoon.barrel(parent, 0.48, 0.77, 0.92, Vector3(0, -0.34, 0), paint, 9)
	lagoon.barrel(parent, 0.1, 0.16, 3.2, Vector3(0, 1.38, 0), Palette.INK, 8)
	lagoon.box(parent, Vector3(0.58, 0.63, 0.57), Vector3(0, 3.11, 0), lens, true)

func make_stores() -> void:
	add_child(stores)
	stores.position = Escort.SAFE_PIER + Vector3(5.25, 0.0, 1.8)
	lagoon.box(stores, Vector3(4.1, 0.35, 11.9), Vector3(0, 0.05, 0), Palette.TIMBER)
	for z in [-4.8, 4.9]:
		lagoon.barrel(stores, 0.18, 0.29, 2.4, Vector3(1.55, -0.55, z), Palette.INK, 8)
	for z in [-2.5, -0.88, 0.81]:
		lagoon.box(stores, Vector3(1.38, 0.86, 1.15), Vector3(0.6, 0.65, z), Palette.TIMBER)
		lagoon.box(stores, Vector3(0.14, 0.87, 1.17), Vector3(0.92, 0.65, z), Palette.SAIL)
	lagoon.barrel(stores, 0.11, 0.18, 3.35, Vector3(1.5, 1.21, -3.8), Palette.INK, 8)
	lagoon.box(stores, Vector3(0.73, 0.71, 0.72), Vector3(1.5, 3.07, -3.8), Palette.LANTERN, true)
	var dock_lamp := OmniLight3D.new()
	dock_lamp.light_color = Palette.LANTERN
	dock_lamp.omni_range = 13
	dock_lamp.light_energy = 1.25
	stores.add_child(dock_lamp)
	dock_lamp.position = Vector3(1.42, 2.75, -3.8)
	var title: Label3D = lagoon.place_sign(stores.position + Vector3(1.4, 4.73, -0.6), "PLOVER · NIGHT STORES")
	title.reparent(stores, true)
	title.pixel_size = 0.025

func sync(run, pilot_pos: Vector3, now: float) -> void:
	var live: bool = run.underway()
	var finished: bool = run.stores_open and not live
	plover.visible = live or finished
	plover_sign.visible = live
	stores.visible = run.stores_open
	for mark in course_marks:
		mark.visible = live
	if plover.visible:
		var point: Vector3 = Escort.SAFE_PIER if finished else run.sample(run.traveled)
		var delta: Vector3 = run.sample(run.traveled + 0.3) - run.sample(run.traveled - 0.3)
		if run.stage in [Escort.Stage.WITHDRAWAL, Escort.Stage.LOST_RETURN]:
			delta = -delta
		plover.position = point + Vector3.UP * sin(now * 2.1) * 0.12
		if delta.length_squared() > 0.0001:
			plover.rotation.y = atan2(-delta.x, -delta.z)
		plover_wake.visible = run.stage in [Escort.Stage.CROSSING, Escort.Stage.WITHDRAWAL, Escort.Stage.LOST_RETURN]
		plover_sign.position = point + Vector3.UP * 7.0
		deckhand.position.x = sin(now * 0.97) * 0.62
		deckhand.rotation.y = -0.46 if cos(now * 0.97) > 0 else 0.46
		watch_lamp.light_energy = 2.9 if run.steam_used and now < run.whistle_until else 0.95
	var challenged: bool = run.threat_active(pilot_pos)
	corsair.visible = challenged
	warning_sign.visible = challenged
	if challenged:
		corsair.position = run.signal_position(now)
		corsair.rotation.y = 1.03 + cos(now * 0.56) * 0.58
		warning_sign.position = corsair.position + Vector3.UP * 6.65
