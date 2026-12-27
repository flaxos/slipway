extends Node3D
## Sprint 06 · Low Atoll Reef Group (Surveyed Side Route between Far Lantern, Port Orlov & Bellwater).
## Contrasts with the volcanic basalt cliffs: windward white-foam coral reef crescent, two charted
## navigable passes (South Pass & East Pass), sheltered turquoise-blue lagoon, leeward sand cays &
## old coral terraces, white-washed rainwater cistern roofs, fish racks, market canoes, weather station,
## deep-water safe bypass, and live reef-tender / second-ferry circuit feeding First Light's fish seller.

const Palette = preload("res://game/palette.gd")
const Contact = preload("res://game/shore_contact.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const Archipelago = preload("res://game/terrain/archipelago.gd")

# Surveyed open-water center well clear of Far Lantern (-1161,-563), Port Orlov (-1180,-1380) &
# orlov_water SE approach (-773,-973 -> -1155,-1355), Bellwater Ranges (z <= -1385), Lampwick (-179,-714),
# all 13 NavBeacons runways & 310 m Carrier corridor!
const ATOLL_CENTER := Vector3(-560.0, 0.0, -1140.0)
const LAGOON_ANCHOR := ATOLL_CENTER + Vector3(0.0, 0.9, 10.0)
const PIER_Y := 2.15
const PIER_STEP_POS := ATOLL_CENTER + Vector3(49.0, PIER_Y, -30.5)
const FISH_RACK_POS := ATOLL_CENTER + Vector3(52.0, PIER_Y, -44.0)

# Two charted navigable passes into the Blue Lagoon + Deep Safe Bypass outside the white reef!
const SOUTH_PASS_OUTER := ATOLL_CENTER + Vector3(0.0, 0.9, 155.0)
const SOUTH_PASS_ENTRY := ATOLL_CENTER + Vector3(0.0, 0.9, 95.0)
const EAST_PASS_OUTER := ATOLL_CENTER + Vector3(160.0, 0.9, 0.0)
const EAST_PASS_ENTRY := ATOLL_CENTER + Vector3(100.0, 0.9, 0.0)
const DEEP_BYPASS_SOUTH := ATOLL_CENTER + Vector3(175.0, 0.9, 10.0)
const DEEP_BYPASS_NORTH := ATOLL_CENTER + Vector3(185.0, 0.9, -225.0)

const CORAL_SAND := Color("#d4b680")
const CORAL_PALE := Color("#bca588")
const WHITE_FOAM := Color("#dce8e4")
const LAGOON_MINT := Color("#46c2ba")
const CISTERN_WHITE := Color("#d8ded6")
const TEAL_WOOD := Color("#3e7470")
const TIMBER := Color("#8a684a")
const COPPER := Color("#ba775c")

var reef_tender: Node3D
var reef_tender_flag: MeshInstance3D
var second_ferry: Node3D
var weather_vane: Node3D
var atoll_sign: Label3D
var wind_flag_mesh: MeshInstance3D
var _mats: Dictionary = {}

static func is_at_atoll(pos: Vector3) -> bool:
	return Vector2(pos.x - ATOLL_CENTER.x, pos.z - ATOLL_CENTER.z).length() <= 195.0

static func is_atoll_dock(pos: Vector3) -> bool:
	return Vector2(pos.x - LAGOON_ANCHOR.x, pos.z - LAGOON_ANCHOR.z).length() <= 82.0 and pos.y <= 14.0

static func step_ashore_spot(vessel_pos: Vector3, reach := 54.0) -> Dictionary:
	if vessel_pos.y > 6.5:
		return {}
	var d := Vector2(vessel_pos.x - PIER_STEP_POS.x, vessel_pos.z - PIER_STEP_POS.z).length()
	if d <= reach:
		return {
			"pos": PIER_STEP_POS,
			"name": "Atoll Reef Fish Pier",
			"distance": d,
		}
	return {}

static func on_atoll_pier(foot_pos: Vector3) -> bool:
	var lp := foot_pos - ATOLL_CENTER
	return absf(foot_pos.y - PIER_Y) <= 1.8 and lp.x >= 44.0 and lp.x <= 54.0 and lp.z >= -42.0 and lp.z <= -25.0

static func near_fish_rack(foot_pos: Vector3, reach := 10.0) -> bool:
	if absf(foot_pos.y - PIER_Y) > 2.2:
		return false
	return Vector2(foot_pos.x - FISH_RACK_POS.x, foot_pos.z - FISH_RACK_POS.z).length() <= reach

static func walkable_floor_y(pos: Vector3, current_y: float) -> float:
	if not is_at_atoll(pos):
		return -1000.0
	var lp := pos - ATOLL_CENTER
	# Exclude the two white-washed cistern cottages on NE Fish Cay (local centers (60.5,-56) & (42,-57))
	if lp.x >= 55.5 and lp.x <= 65.5 and lp.z >= -60.5 and lp.z <= -51.5:
		return -1000.0
	if lp.x >= 37.5 and lp.x <= 46.5 and lp.z >= -61.5 and lp.z <= -52.5:
		return -1000.0
	var ok := false
	# Fish Pier jutting south into Blue Lagoon
	if lp.x >= 44.5 and lp.x <= 53.5 and lp.z >= -41.0 and lp.z <= -26.0:
		ok = true
	# Main NE Sand Cay & Coral Terrace around fish racks & weather station
	elif lp.x >= 34.0 and lp.x <= 69.0 and lp.z >= -64.0 and lp.z <= -40.0:
		ok = true
	if not ok:
		return -1000.0
	if current_y > -500.0 and absf(PIER_Y - current_y) > 2.0:
		return -1000.0
	return PIER_Y

static func surface_name(pos: Vector3) -> String:
	if walkable_floor_y(pos, -1000.0) <= -100.0:
		return ""
	return "Coral Atoll · Reef Fish Pier & Weather Cay"

func _mat(key: String, col: Color, rough := 0.86, glow := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

func _box(parent: Node3D, sz: Vector3, at: Vector3, mat: Material, rot := Vector3.ZERO, solid := false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	if solid:
		var sh := BoxShape3D.new()
		sh.size = sz
		Contact.solid(parent, sh, at)
	return mi

func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, at: Vector3, mat: Material, sides := 12, solid := false) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	if solid:
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r_top, r_bot) * 0.92
		sh.height = h
		Contact.solid(parent, sh, at)
	return mi

func _ready() -> void:
	name = "AtollReefGroup"
	position = ATOLL_CENTER
	var sand_m := _mat("sand", CORAL_SAND, 0.92)
	var coral_m := _mat("coral", CORAL_PALE, 0.90)
	var foam_m := _mat("foam", WHITE_FOAM, 0.72, 0.08)
	var lagoon_m := _mat("lagoon", LAGOON_MINT, 0.45, 0.14)
	var white_m := _mat("white", CISTERN_WHITE, 0.84)
	var timber_m := _mat("timber", TIMBER, 0.86)
	var teal_m := _mat("teal", TEAL_WOOD, 0.78)
	var copper_m := _mat("copper", COPPER, 0.48)
	var lamp_m := _mat("lamp", Palette.LANTERN, 0.35, 1.8)
	var green_m := _mat("green_mark", Color("#44e2b8"), 0.35, 1.6)
	var red_m := _mat("red_mark", Palette.VERMILION, 0.35, 1.6)

	# 1. Subtle submerged shallow turquoise lagoon floor well below ocean wave troughs (zero water-surface poking!)
	_cyl(self, 96.0, 108.0, 0.35, Vector3(0.0, -1.35, 0.0), lagoon_m, 28, false)

	# 2. Windward White Coral Reef Crescent (NW -> W -> SW -> NNW arcs, leaving wide South Pass & East Pass open!)
	var crag_meshes := Archipelago.shared_crag_meshes()
	var reef_angles := [
		-2.75, -2.42, -2.08, -1.75, -1.42, -1.08, -0.75,  # NNW -> N -> NE outer barrier
		2.80, 2.48, 2.15,                                   # WSW -> SW barrier (stops well west of South Pass!)
	]
	for ai in reef_angles.size():
		var ang: float = reef_angles[ai]
		var rad := 124.0 + sin(float(ai) * 1.7) * 6.0
		var rx := cos(ang) * rad
		var rz := sin(ang) * rad
		# Organic flattened coral crag reef head + irregular scalloped surf-foam apron (same solid collision footprint!)
		var crag_mi := MeshInstance3D.new()
		crag_mi.mesh = crag_meshes[ai % crag_meshes.size()]
		crag_mi.material_override = coral_m
		crag_mi.position = Vector3(rx, 0.15, rz)
		crag_mi.rotation = Vector3(0.0, -ang + 0.35 * sin(float(ai)), 0.0)
		crag_mi.scale = Vector3(13.5, 1.55, 22.0)
		add_child(crag_mi)
		var sh := CylinderShape3D.new()
		sh.radius = 18.0
		sh.height = 2.2
		Contact.solid(self, sh, Vector3(rx, -0.15, rz))
		var foam_mi := MeshInstance3D.new()
		foam_mi.mesh = crag_meshes[(ai + 2) % crag_meshes.size()]
		foam_mi.material_override = foam_m
		foam_mi.position = Vector3(rx * 1.03, -0.05, rz * 1.03)
		foam_mi.rotation = Vector3(0.0, -ang + 0.15, 0.0)
		foam_mi.scale = Vector3(16.8, 0.42, 26.5)
		add_child(foam_mi)

	# 3. SW Natural Coral Sand Cay (organic low 4.2 m sandbank + coral outcrop contrast against volcanic spires!)
	var sw_sand := MeshInstance3D.new()
	sw_sand.mesh = crag_meshes[1]
	sw_sand.material_override = sand_m
	sw_sand.position = Vector3(-76.0, 0.55, 54.0)
	sw_sand.rotation = Vector3(0.0, 0.42, 0.0)
	sw_sand.scale = Vector3(34.0, 3.2, 27.0)
	add_child(sw_sand)
	var sw_sh := CylinderShape3D.new()
	sw_sh.radius = 30.0
	sw_sh.height = 3.6
	Contact.solid(self, sw_sh, Vector3(-76.0, 0.6, 54.0))
	var sw_coral := MeshInstance3D.new()
	sw_coral.mesh = crag_meshes[3]
	sw_coral.material_override = coral_m
	sw_coral.position = Vector3(-82.0, 2.5, 58.0)
	sw_coral.rotation = Vector3(0.0, 1.15, 0.0)
	sw_coral.scale = Vector3(18.0, 2.2, 14.5)
	add_child(sw_coral)

	# 4. NE Leeward Settlement Cay (Walkable Sand Terrace + Cistern Roofs + Fish Racks + Weather Station!)
	#    Local center (+52, 0, -52) => World (-508, 0, -1192)
	_box(self, Vector3(38.0, 2.5, 28.0), Vector3(52.0, 0.90, -52.0), sand_m, Vector3.ZERO, true)
	_cyl(self, 24.0, 31.0, 2.2, Vector3(52.0, 0.65, -52.0), coral_m, 14, false)
	# Timber Fish Pier jutting south into Blue Lagoon (local X [44.5, 53.5], Z [-41, -26])
	_box(self, Vector3(9.2, 0.45, 16.5), Vector3(49.0, PIER_Y - 0.22, -33.5), timber_m, Vector3.ZERO, true)
	for px in [45.0, 53.0]:
		for pz in [-39.0, -33.0, -27.0]:
			_cyl(self, 0.22, 0.26, 3.4, Vector3(px, 0.6, pz), timber_m, 6, false)

	# Two White-Washed Rainwater Cistern Cottages (sloped white catchment roofs + timber cistern barrels!)
	for ci in 2:
		var cx := 60.5 if ci == 0 else 42.0
		var cz := -56.0 if ci == 0 else -57.0
		_box(self, Vector3(8.4, 4.0, 7.6), Vector3(cx, PIER_Y + 2.0, cz), white_m, Vector3.ZERO, true)
		_box(self, Vector3(9.4, 0.35, 8.6), Vector3(cx, PIER_Y + 4.35, cz), white_m, Vector3(0.18, 0.0, 0.0), false)
		_box(self, Vector3(2.2, 1.5, 0.2), Vector3(cx, PIER_Y + 2.2, cz + 3.85), lamp_m, Vector3.ZERO, false)
		# Rainwater cistern tank fed by gutter pipe
		_cyl(self, 1.15, 1.22, 2.4, Vector3(cx + 4.9, PIER_Y + 1.2, cz + 1.5), teal_m, 10, false)
		_cyl(self, 0.14, 0.14, 2.8, Vector3(cx + 4.5, PIER_Y + 3.0, cz + 1.5), copper_m, 6, false)

	# Sprint 06 Hero Prop: Market Canoe, Hanging Fish Racks & Copper Weather Vane!
	var rack_node := Node3D.new()
	rack_node.position = Vector3(52.0, PIER_Y, -44.0)
	add_child(rack_node)
	var rack_glb := KitVisuals.build_hero_prop("atoll_reef_canoe_rack")
	if rack_glb != null:
		rack_node.add_child(rack_glb)
	else:
		_box(rack_node, Vector3(4.2, 2.2, 1.4), Vector3(0.0, 1.1, 0.0), timber_m)

	# Atoll Weather Station Mast (tall copper anemometer + bright weather beacon visible across the sea!)
	var wx_pos := Vector3(64.0, PIER_Y, -44.0)
	_cyl(self, 0.20, 0.30, 11.5, wx_pos + Vector3(0.0, 5.75, 0.0), copper_m, 8, false)
	_box(self, Vector3(0.95, 1.05, 0.95), wx_pos + Vector3(0.0, 11.8, 0.0), lamp_m, Vector3.ZERO, false)
	var wx_omni := OmniLight3D.new()
	wx_omni.light_color = Palette.LANTERN
	wx_omni.light_energy = 2.0
	wx_omni.omni_range = 32.0
	wx_omni.position = wx_pos + Vector3(0.0, 11.8, 0.0)
	add_child(wx_omni)
	weather_vane = Node3D.new()
	weather_vane.position = wx_pos + Vector3(0.0, 10.6, 0.0)
	add_child(weather_vane)
	_box(weather_vane, Vector3(3.4, 0.16, 0.16), Vector3.ZERO, copper_m)
	wind_flag_mesh = _box(self, Vector3(2.8, 0.95, 0.10), wx_pos + Vector3(1.4, 8.8, 0.0), green_m)

	# 5. Charted Pass & Deep Bypass Channel Buoys (zero collision, crisp readability!)
	# South Pass buoys: local (+-28, 0, +95)
	for sx in [-28.0, 28.0]:
		_cyl(self, 0.55, 0.85, 2.6, Vector3(sx, 1.1, 95.0), teal_m, 8, false)
		_box(self, Vector3(0.85, 0.95, 0.85), Vector3(sx, 2.8, 95.0), green_m if sx < 0.0 else lamp_m)
	# East Pass buoys: local (+98, 0, +-28)
	for sz in [-28.0, 28.0]:
		_cyl(self, 0.55, 0.85, 2.6, Vector3(98.0, 1.1, sz), teal_m, 8, false)
		_box(self, Vector3(0.85, 0.95, 0.85), Vector3(98.0, 2.8, sz), green_m if sz < 0.0 else lamp_m)
	# Deep Safe Bypass outer marker buoy in wide-open eastern sea channel (local +175, +10 -> World (-385, -1130))
	_cyl(self, 0.85, 1.25, 4.2, Vector3(175.0, 1.6, 10.0), copper_m, 8, false)
	_box(self, Vector3(1.2, 1.3, 1.2), Vector3(175.0, 4.2, 10.0), green_m)
	var byp_lbl := Label3D.new()
	byp_lbl.text = "REEF DEEP BYPASS\nCLEAR SEA CHANNEL"
	byp_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	byp_lbl.font_size = 34
	byp_lbl.pixel_size = 0.022
	byp_lbl.outline_size = 8
	byp_lbl.outline_modulate = Color("#12191c")
	byp_lbl.modulate = Color("#dffcf4")
	byp_lbl.position = Vector3(175.0, 7.6, 10.0)
	add_child(byp_lbl)

	# 6. Reef Fish Tender & Second Evening Reef Ferry (zero collision animated vessels!)
	reef_tender = Node3D.new()
	add_child(reef_tender)
	_box(reef_tender, Vector3(3.2, 1.15, 8.6), Vector3(0.0, 0.55, 0.0), teal_m)
	_box(reef_tender, Vector3(2.1, 1.3, 2.8), Vector3(0.0, 1.55, -0.8), white_m)
	_box(reef_tender, Vector3(0.45, 0.50, 0.45), Vector3(0.0, 2.55, -0.8), lamp_m)
	reef_tender_flag = _box(reef_tender, Vector3(0.12, 0.95, 1.75), Vector3(0.0, 3.35, 1.4), red_m)
	reef_tender_flag.visible = false

	second_ferry = Node3D.new()
	second_ferry.visible = false
	add_child(second_ferry)
	_box(second_ferry, Vector3(4.2, 1.4, 11.8), Vector3(0.0, 0.65, 0.0), copper_m)
	_box(second_ferry, Vector3(3.2, 1.6, 5.4), Vector3(0.0, 1.85, 0.0), white_m)
	for lx in [-1.65, 1.65]:
		_box(second_ferry, Vector3(0.18, 0.85, 4.4), Vector3(lx, 1.9, 0.0), lamp_m)

	# Crisp high-contrast lagoon title label
	atoll_sign = Label3D.new()
	atoll_sign.text = "CORAL ATOLL\nREEF LAGOON & FISH PIER"
	atoll_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	atoll_sign.font_size = 34
	atoll_sign.pixel_size = 0.018
	atoll_sign.outline_size = 8
	atoll_sign.outline_modulate = Color("#12191c")
	atoll_sign.modulate = Color("#fff3d4")
	atoll_sign.position = Vector3(49.0, PIER_Y + 9.2, -38.0)
	add_child(atoll_sign)

func sync_atoll_state(clock: float, baskets: int, missed_delivery: bool, second_ferry_active: bool, wind_speed: float) -> void:
	if weather_vane != null:
		weather_vane.rotation.y = clock * (1.2 + wind_speed * 0.45)
	if wind_flag_mesh != null:
		wind_flag_mesh.material_override = _mat("red_mark", Palette.VERMILION, 0.35, 1.6) if missed_delivery else _mat("green_mark", Color("#44e2b8"), 0.35, 1.6)
	if atoll_sign != null:
		var st := "CROSSWIND DELAY · RESTORE BY SKIFF" if missed_delivery else ("2ND FERRY ACTIVE" if second_ferry_active else "PASSES CLEAR")
		atoll_sign.text = "CORAL ATOLL · %d BASKETS · %s" % [baskets, st]
	if reef_tender != null:
		var sw := OceanSwell.sample(Vector2(ATOLL_CENTER.x, ATOLL_CENTER.z), clock)
		if missed_delivery:
			# Sheltered inside lagoon near fish pier waving crosswind delay flag!
			reef_tender.position = Vector3(24.0, 0.3 + float(sw["height"]) * 0.35, -14.0)
			reef_tender.rotation.y = 0.4 + sin(clock * 0.6) * 0.12
		else:
			# Actively plying the South Pass outward toward Far Lantern & First Light!
			var leg := 0.5 - 0.5 * cos(clock * 0.14)
			reef_tender.position = Vector3(18.0, 0.3 + float(sw["height"]) * 0.35, lerpf(-16.0, 138.0, leg))
			reef_tender.rotation.y = 0.0 if sin(clock * 0.14) >= 0.0 else PI
		if reef_tender_flag != null:
			reef_tender_flag.visible = missed_delivery
	if second_ferry != null:
		second_ferry.visible = second_ferry_active
		if second_ferry_active:
			var ang := clock * 0.18
			# Orbit cleanly inside open central/south lagoon water (zero overlap with NE cay, SW cay, or pier!)
			second_ferry.position = Vector3(cos(ang) * 40.0 + 6.0, 0.35, sin(ang) * 34.0 + 22.0)
			second_ferry.rotation.y = -ang + PI * 0.5
