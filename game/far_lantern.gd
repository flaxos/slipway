extends "res://game/terrain/archipelago.gd"
## Far Lantern is a fixed civic raft harbour, with an open water guest berth.
const Region = preload("res://game/region.gd")
const RaftLayout = preload("res://game/world/far_lantern_layout.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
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
# Sprint 06 · Living Collective Raft barge loops, Lantern Table, Ferry/Tender wakes & Second Pontoon
var s6_root := Node3D.new()
var _s6_state_driven := false
var second_pontoon_root: Node3D
var second_pontoon_body: StaticBody3D
var second_pontoon_stakes: Node3D
var ferry_vessel: Node3D
var ferry_wake: MeshInstance3D
var ferry_queue_flag: MeshInstance3D
var tender_vessel: Node3D
var tender_wake: MeshInstance3D
var tender_queue_flag: MeshInstance3D
var raft_status_sign: Label3D
var tessa_npc: Node3D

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
	make_barge(berth + Vector3(-51, 0, 9), Vector3(38, 3, 19), OCHRE, 1, true)
	make_barge(berth + Vector3(-7, 0, -67), Vector3(43, 3, 20), GREEN, 2)
	gangway(berth + Vector3(-39, 1.60, -27), Vector3(8.4, 0.48, 4.4))
	gangway(berth + Vector3(-58, 1.60, -9), Vector3(4.4, 0.48, 18.6))
	gangway(berth + Vector3(-8, 1.60, -48), Vector3(4.4, 0.48, 19.2))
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
	quay_crew = world.person(self, GREEN)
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
	home_chart.position = Vector3(129.0, 0.9, -322.0) + Vector3(8, 0.28, -8.0)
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
	_build_sprint06_raft_streets()
	sync(0.0)

func solid_box(parent: Node3D, size: Vector3, at: Vector3, tint: Color) -> void:
	world.box(parent, size, at, tint)
	var shape := BoxShape3D.new()
	shape.size = size
	Contact.solid(parent, shape, at)

func gangway(at: Vector3, size: Vector3) -> void:
	# Walkable brow deck without tall interior wall collisions (flush top at DECK_Y = 2.74m!)
	world.box(self, size, at, TIMBER)
	var rail := Vector3(size.x, 0.16, 0.16) if size.x > size.z else Vector3(0.16, 0.16, size.z)
	var shoulder := Vector3(0, 0.9, size.z * 0.48) if size.x > size.z else Vector3(size.x * 0.48, 0.9, 0)
	world.box(self, rail, at + shoulder, Palette.INK)
	world.box(self, rail, at + Vector3(-shoulder.x, shoulder.y, -shoulder.z), Palette.INK)

func make_barge(at: Vector3, size: Vector3, color: Color, cabins: int, skip_east_crate := false) -> void:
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
		if skip_east_crate and x > 0.0:
			continue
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

## Far Lantern is an active collective raft hub (Sprint 06: berth priority, hinged loops & second pontoon).
func sync(clock: float) -> void:
	if _s6_state_driven:
		return
	sync_raft_state(clock, "unassigned", false, 2, false)

func _build_sprint06_raft_streets() -> void:
	s6_root.name = "FarLanternSprint06Collective"
	add_child(s6_root)
	var dy := RaftLayout.DECK_Y

	# 1. Two new Hinged Brows completing BOTH closed walkable barge-street loops around the Common Kitchen court!
	#    Loop 1 closer: SE Courtyard Brow (X=-1193.0, Z=-588..-565)
	gangway(Vector3(-1193.0, dy - 0.24, -576.5), Vector3(4.8, 0.48, 22.8))
	var brow_se := Node3D.new()
	brow_se.position = Vector3(-1193.0, dy, -578.0)
	brow_se.rotation.y = PI * 0.5
	s6_root.add_child(brow_se)
	var bse_glb := KitVisuals.build_hero_prop("far_lantern_hinged_brow")
	if bse_glb != null:
		brow_se.add_child(bse_glb)

	#    Loop 2 closer: NW Houseboat-Court Hinged Brow (West Tender NE corner -> North Ferry west corner!)
	gangway(Vector3(-1205.2, dy - 0.24, -619.5), Vector3(4.6, 0.48, 25.4))
	gangway(Vector3(-1197.0, dy - 0.24, -631.0), Vector3(17.5, 0.48, 4.6))
	var brow_nw := Node3D.new()
	brow_nw.position = Vector3(-1205.2, dy, -619.0)
	brow_nw.rotation.y = PI * 0.5
	s6_root.add_child(brow_nw)
	var bnw_glb := KitVisuals.build_hero_prop("far_lantern_hinged_brow")
	if bnw_glb != null:
		brow_nw.add_child(bnw_glb)

	# 2. Common Kitchen Lantern Table & Tessa Harbormaster on the sunlit South Courtyard Barge!
	var tbl_root := Node3D.new()
	tbl_root.position = Vector3(-1198.8, dy, -560.5)
	tbl_root.rotation.y = 0.22
	s6_root.add_child(tbl_root)
	var tbl_glb := KitVisuals.build_hero_prop("far_lantern_kitchen_table")
	if tbl_glb != null:
		tbl_root.add_child(tbl_glb)
	else:
		world.box(tbl_root, Vector3(4.2, 1.0, 1.6), Vector3(0.0, 0.5, 0.0), TIMBER)
	var k_lamp := OmniLight3D.new()
	k_lamp.light_color = Palette.LANTERN
	k_lamp.light_energy = 2.4
	k_lamp.omni_range = 24.0
	k_lamp.position = Vector3(-1198.8, dy + 3.1, -560.5)
	s6_root.add_child(k_lamp)
	# Warm promenade lamps along the East Wide Berth & North Ferry barge so dusk/night visits glow warmly!
	for lp in [Vector3(-1161.0, dy, -591.5), Vector3(-1182.0, dy, -591.5), Vector3(-1169.0, dy, -631.0), Vector3(-1214.0, dy, -591.5)]:
		world.barrel(s6_root, 0.12, 0.16, 3.8, lp + Vector3(0.0, 1.9, 0.0), Palette.INK, 6)
		world.box(s6_root, Vector3(0.42, 0.48, 0.42), lp + Vector3(0.0, 3.9, 0.0), Palette.LANTERN, true)
		var om := OmniLight3D.new()
		om.light_color = Palette.LANTERN
		om.light_energy = 1.55
		om.omni_range = 19.0
		om.position = lp + Vector3(0.0, 3.9, 0.0)
		s6_root.add_child(om)

	tessa_npc = world.person(s6_root, OCHRE)
	tessa_npc.position = Vector3(-1201.5, dy, -558.5)
	tessa_npc.rotation.y = 0.65

	# Deep-water mooring anchor chains angling down from outer barge corners into deep ground
	for mc in [
		[Vector3(-1144.0, 1.8, -588.0), Vector3(-1130.0, -9.0, -578.0)],
		[Vector3(-1147.0, 1.8, -647.0), Vector3(-1132.0, -9.0, -658.0)],
		[Vector3(-1242.0, 1.8, -590.0), Vector3(-1256.0, -9.0, -580.0)],
		[Vector3(-1194.0, 1.8, -553.0), Vector3(-1182.0, -9.0, -540.0)],
	]:
		var pa: Vector3 = mc[0]
		var pb: Vector3 = mc[1]
		var ch: MeshInstance3D = world.box(s6_root, Vector3(0.24, 0.24, pa.distance_to(pb)), pa.lerp(pb, 0.5), Palette.INK)
		ch.look_at(pb, Vector3.UP)

	# 3. Optional Second Pontoon Berth (hidden until supplied with 2 Planks + 2 Wood + 1 Fitting; stakes visible before!)
	second_pontoon_stakes = Node3D.new()
	second_pontoon_stakes.position = RaftLayout.SECOND_PONTOON_CENTER
	s6_root.add_child(second_pontoon_stakes)
	for sx in [-7.5, 7.5]:
		for sz in [-5.5, 5.5]:
			world.barrel(second_pontoon_stakes, 0.34, 0.42, 4.2, Vector3(sx, 1.0, sz), TIMBER.darkened(0.2), 8)
			world.box(second_pontoon_stakes, Vector3(0.45, 0.45, 0.45), Vector3(sx, 3.2, sz), Palette.SKY, true)
	var st_lbl: Label3D = world.place_sign(RaftLayout.SECOND_PONTOON_CENTER + Vector3(0.0, 5.0, 0.0), "SURVEYED 2ND PONTOON\nEAST MOORING DOLPHINS")
	st_lbl.font_size = 24
	st_lbl.pixel_size = 0.0065
	st_lbl.outline_size = 8
	st_lbl.outline_modulate = Color("#12191c")
	st_lbl.reparent(second_pontoon_stakes, true)

	second_pontoon_root = Node3D.new()
	second_pontoon_root.visible = false
	s6_root.add_child(second_pontoon_root)
	var spc := RaftLayout.SECOND_PONTOON_CENTER
	world.box(second_pontoon_root, Vector3(17.6, 3.0, 13.6), spc, COPPER.darkened(0.22))
	world.box(second_pontoon_root, Vector3(18.2, 0.38, 14.2), spc + Vector3.UP * 1.65, TIMBER)
	var p2_sh := BoxShape3D.new()
	p2_sh.size = Vector3(18.2, 3.2, 14.2)
	second_pontoon_body = Contact.solid(s6_root, p2_sh, spc + Vector3(0.0, 0.1, 0.0), 0)
	# Upright 6.0 m Hinged Brow cleanly spanning the 5.1 m open water gap between East Barge & Second Pontoon!
	world.box(second_pontoon_root, Vector3(6.2, 0.30, 3.2), Vector3(-1140.6, dy - 0.16, -603.0), TIMBER)
	var brow_p2 := Node3D.new()
	brow_p2.position = Vector3(-1140.6, dy, -603.0)
	second_pontoon_root.add_child(brow_p2)
	var bp2_glb := KitVisuals.build_hero_prop("far_lantern_hinged_brow")
	if bp2_glb != null:
		brow_p2.add_child(bp2_glb)
	for px in [-6.5, 6.5]:
		world.barrel(second_pontoon_root, 0.14, 0.18, 3.8, spc + Vector3(px, 3.7, -5.0), Palette.INK, 6)
		world.box(second_pontoon_root, Vector3(0.48, 0.54, 0.48), spc + Vector3(px, 5.7, -5.0), Palette.LANTERN, true)
	var p2_omni := OmniLight3D.new()
	p2_omni.light_color = Palette.LANTERN
	p2_omni.light_energy = 2.0
	p2_omni.omni_range = 24.0
	p2_omni.position = spc + Vector3(0.0, 5.6, 0.0)
	second_pontoon_root.add_child(p2_omni)
	var p2_lbl: Label3D = world.place_sign(spc + Vector3(0.0, 5.4, 0.0), "2ND PONTOON BERTH\nLIVE · FERRY & TENDER")
	p2_lbl.font_size = 24
	p2_lbl.pixel_size = 0.006
	p2_lbl.outline_size = 8
	p2_lbl.outline_modulate = Color("#12191c")
	p2_lbl.reparent(second_pontoon_root, true)

	# 4. Public Ferry & Repair Tender vessels with live water wakes & queue flags!
	ferry_vessel = Node3D.new()
	s6_root.add_child(ferry_vessel)
	world.box(ferry_vessel, Vector3(13.5, 1.9, 4.8), Vector3(0.0, 0.7, 0.0), GREEN.darkened(0.12))
	world.box(ferry_vessel, Vector3(8.2, 2.2, 3.6), Vector3(-0.6, 2.4, 0.0), Palette.SAIL)
	world.box(ferry_vessel, Vector3(8.6, 0.35, 3.9), Vector3(-0.6, 3.6, 0.0), COPPER)
	for wx in [-2.6, 0.0, 2.6]:
		world.box(ferry_vessel, Vector3(1.4, 0.9, 3.74), Vector3(-0.6 + wx, 2.45, 0.0), Palette.LANTERN, true)
	ferry_wake = world.box(ferry_vessel, Vector3(11.0, 0.12, 3.2), Vector3(-11.8, 0.05, 0.0), Color("#e8f8f5"), true)
	ferry_queue_flag = world.box(ferry_vessel, Vector3(0.2, 1.4, 2.2), Vector3(4.8, 4.4, 0.0), Palette.VERMILION, true)

	tender_vessel = Node3D.new()
	s6_root.add_child(tender_vessel)
	world.box(tender_vessel, Vector3(11.8, 1.8, 4.4), Vector3(0.0, 0.65, 0.0), COPPER.darkened(0.18))
	world.box(tender_vessel, Vector3(4.6, 2.2, 3.2), Vector3(-2.4, 2.3, 0.0), Palette.INK)
	world.box(tender_vessel, Vector3(5.4, 0.55, 0.55), Vector3(2.8, 3.8, 0.0), OCHRE)
	world.box(tender_vessel, Vector3(0.8, 0.8, 0.8), Vector3(5.2, 3.4, 0.0), Palette.LANTERN, true)
	tender_wake = world.box(tender_vessel, Vector3(10.0, 0.12, 2.8), Vector3(-10.5, 0.05, 0.0), Color("#e8f8f5"), true)
	tender_queue_flag = world.box(tender_vessel, Vector3(0.2, 1.4, 2.2), Vector3(4.4, 4.5, 0.0), Palette.VERMILION, true)

	raft_status_sign = world.place_sign(Vector3(-1198.8, dy + 4.5, -560.5), "LANTERN TABLE\nVOTE BERTH PRIORITY [F]")
	raft_status_sign.font_size = 24
	raft_status_sign.pixel_size = 0.0055
	raft_status_sign.outline_size = 8
	raft_status_sign.outline_modulate = Color("#12191c")
	raft_status_sign.reparent(s6_root, true)

func sync_raft_state(clock: float, berth_priority: String, second_pontoon: bool, reef_baskets: int, ferry_commuters_active: bool) -> void:
	_s6_state_driven = true
	quay_crew.position = crew_origin + Vector3(3.6 * sin(clock * 0.46), 0, 0)
	quay_crew.rotation.y = PI / 2 if cos(clock * 0.46) > 0 else -PI / 2
	home_chart.visible = false
	approach_lamps.visible = true
	watch.visible = true
	var duration := 0.5 + 0.5 * sin(clock * 0.05)
	watch.position = Region.RAFT_ENTRY.lerp(Region.RAFT_REACH, duration) + Vector3(0, sin(clock * 3.0) * 0.16, -13)
	watch.rotation.y = 0.19 * sin(clock)
	gauge.visible = false
	gauge.position = Region.RAFT_FLOAT + Vector3.UP * sin(clock * 3.0) * 0.17

	if second_pontoon_root != null:
		second_pontoon_root.visible = second_pontoon
	if second_pontoon_body != null:
		second_pontoon_body.collision_layer = Contact.LAYER if second_pontoon else 0
	if second_pontoon_stakes != null:
		second_pontoon_stakes.visible = not second_pontoon

	var ferry_active := second_pontoon or berth_priority == "ferry"
	var tender_active := second_pontoon or berth_priority == "tender"
	var sw := OceanSwell.sample(Vector2(-1160.0, -585.0), clock)
	var bob := float(sw["height"]) * 0.35

	if ferry_vessel != null:
		if ferry_active:
			# Ferry works the Wide Berth and visibly pulls away/arrives with white wake!
			var leg_f := 0.5 - 0.5 * cos(clock * 0.18)
			ferry_vessel.position = RaftLayout.WIDE_BERTH_VESSEL_POS.lerp(RaftLayout.WIDE_BERTH_VESSEL_POS + Vector3(36.0, 0.0, 8.0), leg_f * 0.45) + Vector3(0.0, bob, 0.0)
			ferry_vessel.rotation.y = -0.18
			ferry_wake.visible = true
			ferry_wake.scale.x = 0.8 + 0.55 * absf(sin(clock * 0.18))
			ferry_queue_flag.visible = false
		else:
			ferry_vessel.position = RaftLayout.QUEUE_HOLD_FERRY_POS + Vector3(0.0, bob, sin(clock * 0.4) * 1.2)
			ferry_vessel.rotation.y = -0.55
			ferry_wake.visible = false
			ferry_queue_flag.visible = true

	if tender_vessel != null:
		if second_pontoon:
			var leg_t2 := 0.5 - 0.5 * cos(clock * 0.21 + 1.4)
			tender_vessel.position = RaftLayout.SECOND_BERTH_VESSEL_POS.lerp(RaftLayout.SECOND_BERTH_VESSEL_POS + Vector3(18.0, 0.0, 3.0), leg_t2 * 0.40) + Vector3(0.0, bob, 0.0)
			tender_vessel.rotation.y = -0.14
			tender_wake.visible = true
			tender_wake.scale.x = 0.75 + 0.45 * absf(sin(clock * 0.21 + 1.4))
			tender_queue_flag.visible = false
		elif tender_active:
			var leg_t := 0.5 - 0.5 * cos(clock * 0.20)
			tender_vessel.position = RaftLayout.WIDE_BERTH_VESSEL_POS.lerp(RaftLayout.WIDE_BERTH_VESSEL_POS + Vector3(28.0, 0.0, 6.0), leg_t * 0.42) + Vector3(0.0, bob, 0.0)
			tender_vessel.rotation.y = -0.14
			tender_wake.visible = true
			tender_wake.scale.x = 0.75 + 0.45 * absf(sin(clock * 0.20))
			tender_queue_flag.visible = false
		else:
			tender_vessel.position = RaftLayout.QUEUE_HOLD_TENDER_POS + Vector3(sin(clock * 0.35) * 1.4, bob, 0.0)
			tender_vessel.rotation.y = 0.45
			tender_wake.visible = false
			tender_queue_flag.visible = true

	if raft_status_sign != null:
		var mode_txt := "2ND PONTOON · BOTH LIVE" if second_pontoon else (
			"WIDE BERTH: PUBLIC FERRY" if berth_priority == "ferry" else (
			"WIDE BERTH: REPAIR TENDER" if berth_priority == "tender" else "WIDE BERTH: QUEUEING"))
		var comm_tag := " · COMMUTERS" if ferry_commuters_active else ""
		raft_status_sign.text = "LANTERN TABLE\n%s · %d FISH%s" % [mode_txt, reef_baskets, comm_tag]
