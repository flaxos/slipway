extends Node3D
## Functional Spinning Archipelago Lighthouses & POI Lantern Landing Runways.
## - Mounts 6 grounded coastal lighthouse towers (First Light Headland, Wren's Headland,
##   Lampwick Bluff, Far Lantern Sea-Caisson, Port Orlov East Bastion, Sunbreak Point)
##   and upgrades 5 existing lighthouse/airfield/sky-hub towers (Kiln Mouth, Kiln Airfield,
##   Orlov Airfield, Solstice Sky-Hub, Highspire Citadel) with real rotating Fresnel optics,
##   twin 180°-opposed volumetric sweeping beams, and a nearest-2 dynamic SpotLight3D pool
##   that physically illuminates cliffs, water, docks, and aircraft as beams pass.
## - Syncs player-built `outpost_beacon` pieces into miniature spinning brass lighthouses.
## - Builds 12 zero-collision POI Lantern Landing Runways (emerald entry threshold with
##   subtle upward approach flares, sequentially pulsing golden-amber flank lines guiding
##   landing direction, and vermilion rollout/stop gates) plus live HUD approach guidance.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Palette = preload("res://game/palette.gd")
const Region = preload("res://game/region.gd")
const Biomes = preload("res://game/biomes.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const Contact = preload("res://game/shore_contact.gd")
const BEAM_SHADER := preload("res://game/shaders/lighthouse_beam.gdshader")

const WARM_BEAM := Color("#ffd97d")
const GREEN_BEAM := Color("#5ef5b0")
const SKY_BEAM := Color("#a8f4ff")
const GOLD_SKY_BEAM := Color("#ffe9a6")

const THRESHOLD_COL := Color("#42f5a8")
const AMBER_COL := Color("#ffbc4a")
const STOP_COL := Color("#ff563b")

const PULSE_BUCKETS := 6
const DYNAMIC_SPOT_POOL := 2

## Full catalogue of archipelago lighthouses & aerodrome beacons.
## `build_tower = true` builds a full grounded architectural lighthouse tower from `base_pos`;
## `build_tower = false` mounts the spinning Fresnel turret + beams directly onto an existing tower head.
const LIGHTHOUSES := [
	{
		"id": "first_light_lh",
		"name": "First Light Headland Lighthouse",
		"sign_text": "FIRST LIGHT LIGHTHOUSE",
		"build_tower": true,
		"style": "coastal_striped",
		"base_pos": FirstLightBay.CENTER + Vector3(122.0, 84.0, -6.0),
		"tower_h": 22.0,
		"plinth_depth": 8.0,
		"beam_len": 230.0,
		"beam_r_end": 18.0,
		"tilt_deg": 13.5,
		"rpm": 0.72,
		"phase": 0.4,
		"color_a": WARM_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "wrens_lh",
		"name": "Wren's Headland Lighthouse",
		"sign_text": "WREN'S POINT LIGHTHOUSE",
		"build_tower": true,
		"style": "coastal_striped",
		"base_pos": Vector3(128.0, 65.0, -378.0),
		"tower_h": 20.0,
		"plinth_depth": 8.0,
		"beam_len": 215.0,
		"beam_r_end": 16.5,
		"tilt_deg": 12.0,
		"rpm": 0.84,
		"phase": 1.6,
		"color_a": WARM_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "lampwick_lh",
		"name": "Lampwick Bluff Lighthouse",
		"sign_text": "LAMPWICK LIGHTHOUSE",
		"build_tower": true,
		"style": "coastal_striped",
		"base_pos": Vector3(-204.0, 50.0, -744.0),
		"tower_h": 21.0,
		"plinth_depth": 8.0,
		"beam_len": 220.0,
		"beam_r_end": 17.0,
		"tilt_deg": 10.5,
		"rpm": 0.78,
		"phase": 2.8,
		"color_a": WARM_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "far_lantern_lh",
		"name": "Far Lantern Sea Lighthouse",
		"sign_text": "FAR LANTERN LIGHTHOUSE",
		"build_tower": true,
		"style": "sea_caisson",
		"base_pos": Vector3(-1090.0, 0.0, -492.0),
		"tower_h": 31.0,
		"plinth_depth": 6.0,
		"beam_len": 245.0,
		"beam_r_end": 19.0,
		"tilt_deg": 6.5,
		"rpm": 0.66,
		"phase": 0.9,
		"color_a": WARM_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "orlov_lh",
		"name": "Port Orlov Bastion Lighthouse",
		"sign_text": "ORLOV HEADLIGHT",
		"build_tower": true,
		"style": "brass_charter",
		"base_pos": Region.ORLOV_SLIP + Vector3(132.0, 79.0, -58.0),
		"tower_h": 22.0,
		"plinth_depth": 10.0,
		"beam_len": 235.0,
		"beam_r_end": 18.0,
		"tilt_deg": 11.5,
		"rpm": 0.74,
		"phase": 3.5,
		"color_a": WARM_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "sunbreak_lh",
		"name": "Sunbreak Point Lighthouse",
		"sign_text": "SUNBREAK LIGHTHOUSE",
		"build_tower": true,
		"style": "coastal_striped",
		"base_pos": Biomes.SUNBREAK_SANDBAR + Vector3(32.0, 52.0, 14.0),
		"tower_h": 19.0,
		"plinth_depth": 8.0,
		"beam_len": 210.0,
		"beam_r_end": 16.5,
		"tilt_deg": 10.5,
		"rpm": 0.80,
		"phase": 4.7,
		"color_a": WARM_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "kiln_mouth_lh",
		"name": "Kiln Mouth Lighthouse",
		"sign_text": "",
		"build_tower": false,
		"base_pos": Vector3(818.0, 126.4, -72.0),
		"tower_h": 0.0,
		"beam_len": 245.0,
		"beam_r_end": 19.5,
		"tilt_deg": 13.0,
		"rpm": 1.10,
		"phase": 0.0,
		"color_a": WARM_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "kiln_airfield_lh",
		"name": "Kiln Crown Airfield Beacon",
		"sign_text": "",
		"build_tower": false,
		"base_pos": Vector3(1258.0, 132.2, -552.0),
		"tower_h": 0.0,
		"beam_len": 175.0,
		"beam_r_end": 13.5,
		"tilt_deg": 6.5,
		"rpm": 1.35,
		"phase": 0.0,
		"color_a": GREEN_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "orlov_airfield_lh",
		"name": "Orlov Crown Airfield Beacon",
		"sign_text": "",
		"build_tower": false,
		"base_pos": Vector3(-1281.0, 143.9, -1473.0),
		"tower_h": 0.0,
		"beam_len": 175.0,
		"beam_r_end": 13.5,
		"tilt_deg": 6.5,
		"rpm": 1.25,
		"phase": 0.0,
		"color_a": GREEN_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "solstice_sky_lh",
		"name": "Solstice Sky-Hub Beacon",
		"sign_text": "",
		"build_tower": false,
		"base_pos": Biomes.SOLSTICE_HUB + Vector3(0.0, 194.0, 0.0),
		"tower_h": 0.0,
		"beam_len": 235.0,
		"beam_r_end": 18.5,
		"tilt_deg": 9.5,
		"rpm": 0.62,
		"phase": 1.1,
		"color_a": SKY_BEAM,
		"color_b": WARM_BEAM,
	},
	{
		"id": "highspire_sky_lh",
		"name": "Highspire Citadel Beacon",
		"sign_text": "",
		"build_tower": false,
		"base_pos": Biomes.HIGHSPIRE_CITADEL + Vector3(0.0, 76.0, -44.0),
		"tower_h": 0.0,
		"beam_len": 255.0,
		"beam_r_end": 20.0,
		"tilt_deg": 8.0,
		"rpm": 0.58,
		"phase": 2.3,
		"color_a": GOLD_SKY_BEAM,
		"color_b": GOLD_SKY_BEAM,
	},
]

## 12 POI Lantern Landing Runways (zero-collision buoys/stanchions flanking each approach lane).
## Entry threshold (i = 0) = emerald green + vertical approach flare; flank lines = sequential
## golden-amber running-rabbit wave from start -> end; rollout end (i = pairs-1) = vermilion red.
const RUNWAYS := [
	{
		"id": "first_light",
		"name": "First Light Bay Lane",
		"kind": "water",
		"start": FirstLightBay.CENTER + Vector3(18.0, 0.0, -140.0),
		"end": FirstLightBay.CENTER + Vector3(18.0, 0.0, -12.0),
		"half_width": 24.0,
		"pairs": 5,
	},
	{
		"id": "jacks",
		"name": "Barnacle Jack's Lane",
		"kind": "water",
		"start": Vector3(24.0, 0.0, -125.0),
		"end": Vector3(14.0, 0.0, 6.0),
		"half_width": 18.0,
		"pairs": 5,
	},
	{
		"id": "wrens",
		"name": "Wren's Grotto Lane",
		"kind": "water",
		"start": Vector3(245.0, 0.0, -310.0),
		"end": Vector3(105.0, 0.0, -310.0),
		"half_width": 19.0,
		"pairs": 5,
	},
	{
		"id": "wrens_crown",
		"name": "Wren's Crown Strip",
		"kind": "deck",
		"start": Vector3(-6.0, 38.0, -366.0),
		"end": Vector3(92.0, 38.0, -366.0),
		"half_width": 10.5,
		"pairs": 5,
	},
	{
		"id": "kiln_water",
		"name": "Kiln Caldera Lane",
		"kind": "water",
		"start": Vector3(810.0, 0.0, -252.0),
		"end": Vector3(1010.0, 0.0, -246.0),
		"half_width": 22.0,
		"pairs": 6,
	},
	{
		"id": "kiln_airfield",
		"name": "Kiln Crown Airfield",
		"kind": "deck",
		"start": Vector3(1196.0, 112.6, -530.0),
		"end": Vector3(1288.0, 112.6, -530.0),
		"half_width": 10.6,
		"pairs": 6,
	},
	{
		"id": "orlov_water",
		"name": "Port Orlov Basin Lane",
		"kind": "water",
		"start": Vector3(-1020.0, 0.0, -1220.0),
		"end": Vector3(-1155.0, 0.0, -1355.0),
		"half_width": 22.0,
		"pairs": 5,
	},
	{
		"id": "orlov_airfield",
		"name": "Orlov Crown Airfield",
		"kind": "deck",
		"start": Vector3(-1254.0, 126.5, -1455.0),
		"end": Vector3(-1336.0, 126.5, -1455.0),
		"half_width": 10.6,
		"pairs": 5,
	},
	{
		"id": "far_lantern",
		"name": "Far Lantern Lane",
		"kind": "water",
		"start": Vector3(-980.0, 0.0, -560.0),
		"end": Vector3(-1125.0, 0.0, -562.0),
		"half_width": 20.0,
		"pairs": 5,
	},
	{
		"id": "blackwater",
		"name": "Blackwater Lagoon Lane",
		"kind": "water",
		"start": Vector3(-780.0, 0.0, 1995.0),
		"end": Vector3(-780.0, 0.0, 2245.0),
		"half_width": 18.0,
		"pairs": 5,
	},
	{
		"id": "bellwater",
		"name": "Bellwater Strait Lane",
		"kind": "water",
		"start": Vector3(-308.0, 0.0, -2215.0),
		"end": Vector3(-308.0, 0.0, -2340.0),
		"half_width": 20.0,
		"pairs": 5,
	},
	{
		"id": "solstice_hub",
		"name": "Solstice Sky-Deck",
		"kind": "deck",
		"start": Biomes.SOLSTICE_HUB + Vector3(-58.0, 0.1, 0.0),
		"end": Biomes.SOLSTICE_HUB + Vector3(58.0, 0.1, 0.0),
		"half_width": 17.0,
		"pairs": 6,
	},
	{
		"id": "highspire_citadel",
		"name": "Highspire Crown Deck",
		"kind": "deck",
		"start": Biomes.HIGHSPIRE_CITADEL + Vector3(-62.0, 0.1, 0.0),
		"end": Biomes.HIGHSPIRE_CITADEL + Vector3(62.0, 0.1, 0.0),
		"half_width": 17.0,
		"pairs": 6,
	},
]

var lighthouses: Array[Dictionary] = []
var runways: Array[Dictionary] = []
var player_beacons: Array[Dictionary] = []

var _lh_root: Node3D
var _rw_root: Node3D
var _player_root: Node3D
var _spot_pool: Array[SpotLight3D] = []
var _beam_mats: Array[ShaderMaterial] = []
var _player_beam_mat: ShaderMaterial
var _flare_mat: ShaderMaterial
var _amber_pulse_mats: Array[StandardMaterial3D] = []
var _thresh_mat: StandardMaterial3D
var _stop_mat: StandardMaterial3D
var _lens_warm_mat: StandardMaterial3D
var _lens_green_mat: StandardMaterial3D
var _lens_sky_mat: StandardMaterial3D
var _cream_mat: StandardMaterial3D
var _stripe_mat: StandardMaterial3D
var _iron_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _copper_mat: StandardMaterial3D
var _stone_mat: StandardMaterial3D
var _timber_mat: StandardMaterial3D
var _npr = null
var _allow_spots := true
var _atmo_boost := 0.52  # 0.34 noon -> 0.68 golden -> 0.96 night
var _player_beacon_sig := ""
var _halo_tex: GradientTexture2D
var _amber_halos: Array[Array] = []  # 6 pulse buckets of Sprite3D halos
var _last_halo_clock := -999.0

func setup(npr_pipeline, allow_spots := true) -> void:
	_npr = npr_pipeline
	_allow_spots = allow_spots
	_init_shared_materials()
	_lh_root = Node3D.new()
	_lh_root.name = "ArchipelagoLighthouses"
	add_child(_lh_root)
	_rw_root = Node3D.new()
	_rw_root.name = "PoiLanternRunways"
	add_child(_rw_root)
	_player_root = Node3D.new()
	_player_root.name = "PlayerOutpostBeacons"
	add_child(_player_root)

	for spec in LIGHTHOUSES:
		_build_lighthouse(spec)
	for rspec in RUNWAYS:
		_build_runway(rspec)
	_init_spot_pool()
	if _npr != null:
		_npr.convert_subtree(_lh_root)
		_npr.convert_subtree(_rw_root)
	sync_atmosphere(0.85, 0.25, 0.0)
	tick(0.0, FirstLightBay.CENTER)

func _std(col: Color, rough := 0.80, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _init_shared_materials() -> void:
	_cream_mat = _std(Color("#ede2ca"), 0.84)
	_stripe_mat = _std(Color("#b84333"), 0.80)
	_iron_mat = _std(Color("#2d363e"), 0.56, 0.32)
	_brass_mat = _std(Palette.BRASS, 0.38, 0.55)
	_copper_mat = _std(Color("#4c8276"), 0.48, 0.36)
	_stone_mat = _std(Color("#555b60"), 0.92)
	_timber_mat = _std(Color("#6b4f38"), 0.86)

	_lens_warm_mat = _std(Color("#fff2c2"), 0.15, 0.0, 2.4)
	_lens_green_mat = _std(Color("#9affcf"), 0.15, 0.0, 2.4)
	_lens_sky_mat = _std(Color("#c4fbff"), 0.15, 0.0, 2.4)

	_thresh_mat = _std(THRESHOLD_COL, 0.20, 0.0, 2.2)
	_stop_mat = _std(STOP_COL, 0.20, 0.0, 2.1)
	_amber_pulse_mats.clear()
	_amber_halos.clear()
	for _i in PULSE_BUCKETS:
		_amber_pulse_mats.append(_std(AMBER_COL, 0.22, 0.0, 1.9))
		_amber_halos.append([])

	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.95))
	grad.set_offset(1, 0.32)
	grad.set_color(1, Color(1.0, 0.96, 0.88, 0.42))
	grad.add_point(1.0, Color(1.0, 0.9, 0.7, 0.0))
	_halo_tex = GradientTexture2D.new()
	_halo_tex.width = 48
	_halo_tex.height = 48
	_halo_tex.fill = GradientTexture2D.FILL_RADIAL
	_halo_tex.fill_from = Vector2(0.5, 0.5)
	_halo_tex.fill_to = Vector2(1.0, 0.5)
	_halo_tex.gradient = grad

	_flare_mat = ShaderMaterial.new()
	_flare_mat.shader = BEAM_SHADER
	_flare_mat.set_shader_parameter("beam_color", THRESHOLD_COL)
	_flare_mat.set_shader_parameter("cone_length", 14.0)
	_flare_mat.set_shader_parameter("intensity", 0.46)
	_flare_mat.set_shader_parameter("mist_drift", 0.55)

	_player_beam_mat = ShaderMaterial.new()
	_player_beam_mat.shader = BEAM_SHADER
	_player_beam_mat.set_shader_parameter("beam_color", WARM_BEAM)
	_player_beam_mat.set_shader_parameter("cone_length", 76.0)
	_player_beam_mat.set_shader_parameter("intensity", _atmo_boost)
	_player_beam_mat.set_shader_parameter("mist_drift", 0.45)
	_beam_mats.append(_player_beam_mat)

func _make_beam_mat(col: Color, length_m: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = BEAM_SHADER
	sm.set_shader_parameter("beam_color", col)
	sm.set_shader_parameter("cone_length", length_m)
	sm.set_shader_parameter("intensity", _atmo_boost)
	sm.set_shader_parameter("mist_drift", 0.45)
	_beam_mats.append(sm)
	return sm

func _lens_mat_for(col: Color) -> StandardMaterial3D:
	if col.g > col.r + 0.15 and col.b < 0.85:
		return _lens_green_mat
	if col.b > col.r + 0.15:
		return _lens_sky_mat
	return _lens_warm_mat

func _init_spot_pool() -> void:
	_spot_pool.clear()
	if not _allow_spots:
		return
	for i in DYNAMIC_SPOT_POOL:
		var sp := SpotLight3D.new()
		sp.name = "DynamicLighthouseSpot_%d" % i
		sp.light_color = WARM_BEAM
		sp.light_energy = 8.0
		sp.spot_range = 240.0
		sp.spot_attenuation = 1.15
		sp.spot_angle = 22.0
		sp.spot_angle_attenuation = 1.25
		sp.shadow_enabled = false
		sp.visible = false
		add_child(sp)
		_spot_pool.append(sp)

func _cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material, sides := 12, cast_shadow := true) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_shadow := true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _apply_vis_range(node: Node, max_dist: float, margin := 160.0) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.visibility_range_end = max_dist
		gi.visibility_range_end_margin = margin
	for c in node.get_children():
		_apply_vis_range(c, max_dist, margin)

func _build_lighthouse(spec: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "LH_" + str(spec["id"])
	var base_pos: Vector3 = spec["base_pos"]
	var build_tower := bool(spec.get("build_tower", false))
	var tower_h := float(spec.get("tower_h", 20.0))
	root.position = base_pos
	_lh_root.add_child(root)

	var lantern_local_y := 0.0
	if build_tower:
		var style := str(spec.get("style", "coastal_striped"))
		var plinth_d := float(spec.get("plinth_depth", 8.0))
		# Deep stone foundation plinth rooting seamlessly into cliff rock or sea bed
		var base_r := 4.8 if style == "sea_caisson" else 4.2
		_cyl(root, base_r * 0.96, base_r * 1.18, plinth_d + 2.4, Vector3(0.0, 1.2 - plinth_d * 0.5, 0.0), _stone_mat, 12)
		if style == "sea_caisson":
			# Stepped Eddystone stone sea-caisson breakwater + mooring fender ring
			_cyl(root, 6.2, 7.6, 5.2, Vector3(0.0, 1.6, 0.0), _stone_mat, 14)
			_cyl(root, 5.6, 6.0, 1.2, Vector3(0.0, 4.4, 0.0), _iron_mat, 14)
		# Tapered masonry lighthouse shaft with signature maritime bands
		var body_mat := _brass_mat if style == "brass_charter" else _cream_mat
		var band_mat := _iron_mat if style == "brass_charter" else _stripe_mat
		_cyl(root, 2.35, 3.85, tower_h, Vector3(0.0, tower_h * 0.5, 0.0), body_mat, 14)
		# Signature vermilion / iron maritime daymark stripes
		for frac: float in [0.34, 0.68]:
			var hy := tower_h * frac
			var r_at := lerpf(3.85, 2.35, frac) + 0.08
			_cyl(root, r_at - 0.14, r_at + 0.10, tower_h * 0.16, Vector3(0.0, hy, 0.0), band_mat, 14)
		# Cast-iron catwalk gallery + parapet railing
		_cyl(root, 3.45, 3.15, 0.95, Vector3(0.0, tower_h + 0.35, 0.0), _iron_mat, 14)
		_cyl(root, 3.55, 3.55, 0.25, Vector3(0.0, tower_h + 1.55, 0.0), _iron_mat, 14, false)
		for pi in 8:
			var ang := float(pi) * (TAU / 8.0)
			_cyl(root, 0.09, 0.10, 1.15, Vector3(cos(ang) * 3.35, tower_h + 1.0, sin(ang) * 3.35), _iron_mat, 6, false)
		# Glazed lantern room uprights + patinated copper cupola dome + lightning finial
		lantern_local_y = tower_h + 2.45
		for pi in 6:
			var ang := float(pi) * (TAU / 6.0)
			_cyl(root, 0.11, 0.11, 3.2, Vector3(cos(ang) * 2.15, lantern_local_y, sin(ang) * 2.15), _brass_mat, 6, false)
		_cyl(root, 2.55, 2.65, 0.55, Vector3(0.0, lantern_local_y + 1.75, 0.0), _iron_mat, 14)
		_cyl(root, 0.35, 2.45, 2.65, Vector3(0.0, lantern_local_y + 3.25, 0.0), _copper_mat, 14)
		_cyl(root, 0.08, 0.16, 2.2, Vector3(0.0, lantern_local_y + 5.3, 0.0), _brass_mat, 6, false)
		# Small keeper's cottage beside cliff lighthouses (skip on narrow sea-caisson)
		if style != "sea_caisson":
			var cot := Vector3(-7.6, 0.0, 2.2)
			_box(root, Vector3(7.4, 4.2, 5.8), cot + Vector3(0.0, 2.1, 0.0), _cream_mat)
			_box(root, Vector3(8.2, 1.1, 6.6), cot + Vector3(0.0, 4.65, 0.0), _stripe_mat)
			_box(root, Vector3(2.2, 1.25, 0.16), cot + Vector3(0.0, 2.35, -2.95), _lens_warm_mat, false)
		# Solid aircraft collision cylinder for the new physical lighthouse tower shaft
		var cs := CylinderShape3D.new()
		cs.radius = 4.2
		cs.height = tower_h + 6.0
		Contact.solid(root, cs, Vector3(0.0, (tower_h + 6.0) * 0.5, 0.0), Contact.LAYER)
		var stxt := str(spec.get("sign_text", ""))
		if not stxt.is_empty():
			var lbl := WorldSign.new()
			lbl.visibility_range_end = 560.0
			lbl.fade_distance = 112.0
			lbl.text = stxt
			lbl.font_size = 44
			lbl.outline_size = 6
			lbl.outline_modulate = Color(Palette.INK, 0.92)
			lbl.pixel_size = 0.026
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.modulate = Color(Palette.SAIL, 0.92)
			lbl.position = Vector3(0.0, lantern_local_y + 7.6, 0.0)
			root.add_child(lbl)

	# Build spinning Fresnel optical carriage + twin 180°-opposed sweeping volumetric beams!
	var rotor := _build_fresnel_rotor(
		float(spec.get("beam_len", 220.0)),
		float(spec.get("beam_r_end", 17.5)),
		deg_to_rad(float(spec.get("tilt_deg", 11.0))),
		spec.get("color_a", WARM_BEAM) as Color,
		spec.get("color_b", WARM_BEAM) as Color,
		1.45 if build_tower else 1.55
	)
	rotor.position = Vector3(0.0, lantern_local_y, 0.0)
	root.add_child(rotor)
	_apply_vis_range(root, 3000.0, 220.0)

	lighthouses.append({
		"id": str(spec["id"]),
		"name": str(spec["name"]),
		"world_pos": base_pos + Vector3(0.0, lantern_local_y, 0.0),
		"rotor": rotor,
		"rpm": float(spec.get("rpm", 0.75)),
		"phase": float(spec.get("phase", 0.0)),
		"tilt_rad": deg_to_rad(float(spec.get("tilt_deg", 11.0))),
		"color_a": spec.get("color_a", WARM_BEAM) as Color,
		"beam_len": float(spec.get("beam_len", 220.0)),
	})

func _make_halo(parent: Node3D, pos: Vector3, tint: Color, psize := 0.068) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = _halo_tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.pixel_size = psize
	sp.modulate = tint
	sp.shaded = false
	sp.transparent = true
	sp.no_depth_test = false
	sp.position = pos
	parent.add_child(sp)
	return sp

func _build_fresnel_rotor(beam_len: float, beam_r_end: float, tilt_rad: float, col_a: Color, col_b: Color, lens_r: float, shared_mat: ShaderMaterial = null) -> Node3D:
	var rotor := Node3D.new()
	rotor.name = "FresnelRotor"
	# Brass Fresnel prism drum housing + bright optical core halo visible even head-on!
	_cyl(rotor, lens_r * 0.78, lens_r * 0.78, lens_r * 1.45, Vector3.ZERO, _brass_mat, 10, false)
	_make_halo(rotor, Vector3.ZERO, Color(col_a.lerp(Color.WHITE, 0.35), 0.86), lens_r * 0.145)
	var cols := [col_a, col_b]
	var dir_v := Vector3(0.0, -sin(tilt_rad), -cos(tilt_rad))
	for side_i in 2:
		var arm := Node3D.new()
		arm.rotation.y = float(side_i) * PI
		rotor.add_child(arm)
		var col: Color = cols[side_i]
		# Glowing bullseye Fresnel glass lens face
		var lens := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = lens_r * 0.62
		sm.height = lens_r * 1.24
		sm.radial_segments = 10
		sm.rings = 6
		lens.mesh = sm
		lens.material_override = _lens_mat_for(col)
		lens.position = Vector3(0.0, 0.0, -lens_r * 0.75)
		lens.scale = Vector3(1.0, 1.0, 0.42)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(lens)
		# Volumetric sweeping cone projecting outward along -Z, tilted down by tilt_rad
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = lens_r * 0.68
		cm.bottom_radius = beam_r_end
		cm.height = beam_len
		cm.radial_segments = 14
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		cone.mesh = cm
		cone.material_override = shared_mat if shared_mat != null else _make_beam_mat(col, beam_len)
		cone.position = dir_v * (lens_r * 0.85 + beam_len * 0.5)
		cone.rotation.x = PI * 0.5 - tilt_rad
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(cone)
	return rotor

func _build_runway(rspec: Dictionary) -> void:
	var rid := str(rspec["id"])
	var kind := str(rspec["kind"])
	var p_start: Vector3 = rspec["start"]
	var p_end: Vector3 = rspec["end"]
	var half_w := float(rspec["half_width"])
	var pairs := maxi(3, int(rspec["pairs"]))
	var span := p_end - p_start
	var flat := Vector3(span.x, 0.0, span.z)
	var length := maxf(flat.length(), 1.0)
	var fwd := flat / length
	var right := Vector3(-fwd.z, 0.0, fwd.x)

	var rw_node := Node3D.new()
	rw_node.name = "Runway_" + rid
	_rw_root.add_child(rw_node)

	var buoys: Array[Dictionary] = []
	for i in pairs:
		var t := float(i) / float(pairs - 1)
		var center_pt := p_start.lerp(p_end, t)
		var role := "thresh" if i == 0 else ("stop" if i == pairs - 1 else "amber")
		var bucket := i % PULSE_BUCKETS
		var lamp_mat: StandardMaterial3D = _thresh_mat if role == "thresh" else (_stop_mat if role == "stop" else _amber_pulse_mats[bucket])
		for side: float in [-1.0, 1.0]:
			var pos: Vector3 = center_pt + right * (side * half_w)
			var marker := Node3D.new()
			marker.position = pos
			rw_node.add_child(marker)
			if kind == "water":
				# Floating timber-and-iron harbour spar buoy (ZERO collision body -> safe fly/taxi clearance!)
				var float_col := _stripe_mat if side < 0.0 else _copper_mat
				_cyl(marker, 0.62, 0.88, 0.92, Vector3(0.0, 0.25, 0.0), float_col, 8, false)
				_cyl(marker, 0.76, 0.76, 0.22, Vector3(0.0, 0.68, 0.0), _iron_mat, 8, false)
				var mast_h := 3.6 if role == "thresh" else (3.1 if role == "stop" else 2.65)
				_cyl(marker, 0.11, 0.17, mast_h, Vector3(0.0, 0.72 + mast_h * 0.5, 0.0), _iron_mat, 6, false)
				var lamp_y := 0.72 + mast_h + 0.35
				_cyl(marker, 0.62, 0.48, 0.18, Vector3(0.0, lamp_y - 0.38, 0.0), _brass_mat, 8, false)
				var lsz := 0.96 if role == "thresh" else (0.86 if role == "stop" else 0.80)
				_box(marker, Vector3(lsz, lsz * 1.12, lsz), Vector3(0.0, lamp_y, 0.0), lamp_mat, false)
				_cyl(marker, 0.14, 0.62, 0.42, Vector3(0.0, lamp_y + lsz * 0.62, 0.0), _brass_mat, 8, false)
				var h_col := THRESHOLD_COL if role == "thresh" else (STOP_COL if role == "stop" else AMBER_COL)
				var h_sp := _make_halo(marker, Vector3(0.0, lamp_y, 0.0), Color(h_col, 0.88 if role != "amber" else 0.78), 0.105 if role == "thresh" else 0.088)
				if role == "amber":
					_amber_halos[bucket].append(h_sp)
				# Subtle upward emerald guide flare at entry threshold so pilots spot entry mouth from altitude!
				if role == "thresh":
					var flare := MeshInstance3D.new()
					var fcm := CylinderMesh.new()
					fcm.top_radius = 0.42
					fcm.bottom_radius = 3.2
					fcm.height = 14.0
					fcm.radial_segments = 10
					fcm.rings = 1
					fcm.cap_top = false
					fcm.cap_bottom = false
					flare.mesh = fcm
					flare.material_override = _flare_mat
					flare.position = Vector3(0.0, lamp_y + 7.2, 0.0)
					flare.rotation.x = PI  # Apex at lantern (y=0), flare upward to +14 m
					flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					marker.add_child(flare)
				buoys.append({"node": marker, "base_pos": pos})
			else:
				# Elevated hilltop / sky-deck brass runway edge stanchion
				var post_h := 2.1 if role == "thresh" else 1.35
				_cyl(marker, 0.14, 0.20, post_h, Vector3(0.0, post_h * 0.5, 0.0), _brass_mat, 6, false)
				var lsz := 0.92 if role == "thresh" else 0.76
				_box(marker, Vector3(lsz, lsz * 1.05, lsz), Vector3(0.0, post_h + lsz * 0.5, 0.0), lamp_mat, false)
				var h_col_d := THRESHOLD_COL if role == "thresh" else (STOP_COL if role == "stop" else AMBER_COL)
				var h_sp_d := _make_halo(marker, Vector3(0.0, post_h + lsz * 0.5, 0.0), Color(h_col_d, 0.86 if role != "amber" else 0.76), 0.095 if role == "thresh" else 0.078)
				if role == "amber":
					_amber_halos[bucket].append(h_sp_d)
				if role == "thresh":
					var flare := MeshInstance3D.new()
					var fcm := CylinderMesh.new()
					fcm.top_radius = 0.38
					fcm.bottom_radius = 2.8
					fcm.height = 14.0
					fcm.radial_segments = 10
					fcm.rings = 1
					fcm.cap_top = false
					fcm.cap_bottom = false
					flare.mesh = fcm
					flare.material_override = _flare_mat
					flare.position = Vector3(0.0, post_h + 7.4, 0.0)
					flare.rotation.x = PI
					flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					marker.add_child(flare)

	_apply_vis_range(rw_node, 1550.0, 180.0)
	runways.append({
		"id": rid,
		"name": str(rspec["name"]),
		"kind": kind,
		"start": p_start,
		"end": p_end,
		"center": (p_start + p_end) * 0.5,
		"fwd": fwd,
		"right": right,
		"length": length,
		"half_width": half_w,
		"pairs": pairs,
		"buoys": buoys,
		"node": rw_node,
	})

## Mounts miniature spinning Fresnel heads on player-placed `outpost_beacon` pieces.
func sync_player_outpost_beacons(bay_builder) -> void:
	if bay_builder == null or _player_root == null:
		return
	var sig := ""
	var items: Array[Dictionary] = []
	for p in bay_builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		if str(p.get("kit_id", "")) == "outpost_beacon":
			var pos: Vector3 = p["pos"]
			sig += "%s:%.1f,%.1f,%.1f;" % [str(p["id"]), pos.x, pos.y, pos.z]
			items.append(p)
	if sig == _player_beacon_sig:
		return
	_player_beacon_sig = sig
	for c in _player_root.get_children():
		c.queue_free()
	player_beacons.clear()
	for idx in items.size():
		var p: Dictionary = items[idx]
		var wpos: Vector3 = (p["pos"] as Vector3) + Vector3(0.0, 6.08, 0.0)
		var rotor := _build_fresnel_rotor(76.0, 6.5, deg_to_rad(8.0), WARM_BEAM, WARM_BEAM, 0.55, _player_beam_mat)
		rotor.position = wpos
		_apply_vis_range(rotor, 1400.0, 120.0)
		_player_root.add_child(rotor)
		player_beacons.append({
			"id": str(p["id"]),
			"world_pos": wpos,
			"rotor": rotor,
			"rpm": 1.15,
			"phase": float(idx) * 1.3,
		})

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	var night := 1.0 - clampf(day, 0.0, 1.0)
	_atmo_boost = clampf(0.36 + gold * 0.34 + twi * 0.28 + night * 0.56, 0.34, 0.98)
	for bm in _beam_mats:
		if bm != null:
			bm.set_shader_parameter("intensity", _atmo_boost)
	if _flare_mat != null:
		_flare_mat.set_shader_parameter("intensity", clampf(_atmo_boost * 0.72, 0.28, 0.72))
	var lamp_e := lerpf(2.8, 1.75, clampf(day - gold * 0.50, 0.0, 1.0))
	if _thresh_mat != null:
		_thresh_mat.emission_energy_multiplier = lamp_e * 1.08
	if _stop_mat != null:
		_stop_mat.emission_energy_multiplier = lamp_e
	for sp in _spot_pool:
		sp.light_energy = lerpf(16.0, 4.2, clampf(day - gold * 0.45, 0.0, 1.0))

func tick(clock: float, focus_pos: Vector3) -> void:
	# 1) Rotate every archipelago lighthouse & aerodrome beacon continuously
	for lh in lighthouses:
		var rotor: Node3D = lh["rotor"]
		if rotor != null and is_instance_valid(rotor):
			rotor.rotation.y = fposmod(clock * float(lh["rpm"]) + float(lh["phase"]), TAU)
	for pb in player_beacons:
		var rotor: Node3D = pb["rotor"]
		if rotor != null and is_instance_valid(rotor):
			rotor.rotation.y = fposmod(clock * float(pb["rpm"]) + float(pb["phase"]), TAU)

	# 2) Drive the nearest-2 real dynamic SpotLight3Ds to physically rake cliffs, docks & craft!
	if not _spot_pool.is_empty():
		var ranked: Array[Dictionary] = []
		for lh in lighthouses:
			var d := focus_pos.distance_to(lh["world_pos"] as Vector3)
			if d < 620.0:
				ranked.append({"d": d, "lh": lh})
		ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
		for si in _spot_pool.size():
			var sp := _spot_pool[si]
			if si < ranked.size():
				var lh: Dictionary = ranked[si]["lh"]
				var rotor: Node3D = lh["rotor"]
				var tilt := float(lh["tilt_rad"])
				sp.visible = true
				sp.light_color = lh["color_a"] as Color
				sp.spot_range = float(lh["beam_len"]) * 1.05
				sp.global_position = lh["world_pos"] as Vector3
				sp.rotation = Vector3(-tilt, rotor.rotation.y, 0.0)
			else:
				sp.visible = false

	# 3) Running-rabbit directional pulse wave along every POI lantern runway (O(1) shared materials!)
	var base_e := lerpf(2.5, 1.55, clampf((0.98 - _atmo_boost) / 0.62, 0.0, 1.0))
	var wave_pos := fposmod(clock * 2.8, float(PULSE_BUCKETS))
	var update_halos := absf(clock - _last_halo_clock) >= 0.08
	if update_halos:
		_last_halo_clock = clock
	for bi in _amber_pulse_mats.size():
		var dist := absf(float(bi) - wave_pos)
		dist = minf(dist, float(PULSE_BUCKETS) - dist)
		var pulse := clampf(1.0 - dist * 0.55, 0.0, 1.0)
		_amber_pulse_mats[bi].emission_energy_multiplier = base_e * (0.72 + 0.85 * pulse)
		if update_halos:
			var h_scl := 0.88 + 0.36 * pulse
			for h_sp in _amber_halos[bi]:
				if h_sp != null and is_instance_valid(h_sp):
					(h_sp as Sprite3D).scale = Vector3.ONE * h_scl

	# 4) Gentle swell bobbing on nearby water runway buoys only (within 520 m)
	for rw in runways:
		if str(rw["kind"]) != "water":
			continue
		if focus_pos.distance_to(rw["center"] as Vector3) > 520.0:
			continue
		for b in rw["buoys"]:
			var nd: Node3D = b["node"]
			var bp: Vector3 = b["base_pos"]
			if nd != null and is_instance_valid(nd):
				var sw: Dictionary = OceanSwell.sample(Vector2(bp.x, bp.z), clock)
				nd.position.y = float(sw["height"]) * 0.72
				var sl: Vector2 = sw["slope"]
				nd.rotation.x = sl.y * 0.45
				nd.rotation.z = -sl.x * 0.45

## Returns live approach guidance for the HUD when flying toward any POI lantern runway.
func approach_guidance(craft_pos: Vector3, craft_yaw: float, speed: float, wet: bool, on_deck := false) -> Dictionary:
	if (wet or on_deck) and speed < 5.0:
		return {"active": false, "text": "", "heavy": false, "runway_id": ""}
	var craft_fwd := Vector3(sin(craft_yaw), 0.0, -cos(craft_yaw))
	var best_score := 99999.0
	var best := {"active": false, "text": "", "heavy": false, "runway_id": ""}
	for rw in runways:
		var p_start: Vector3 = rw["start"]
		var fwd: Vector3 = rw["fwd"]
		var right: Vector3 = rw["right"]
		var length: float = float(rw["length"])
		var half_w: float = float(rw["half_width"])
		var rel := craft_pos - p_start
		var along := Vector2(rel.x, rel.z).dot(Vector2(fwd.x, fwd.z))
		var lat := Vector2(rel.x, rel.z).dot(Vector2(right.x, right.z))
		var agl := craft_pos.y - p_start.y
		if along < -360.0 or along > length + 30.0:
			continue
		if absf(lat) > maxf(half_w * 3.8, 72.0):
			continue
		if agl < -6.0 or agl > 145.0:
			continue
		var align_dot := Vector2(craft_fwd.x, craft_fwd.z).dot(Vector2(fwd.x, fwd.z))
		if align_dot < 0.42:
			continue
		var dist_to_thresh := maxf(0.0, -along)
		var score := dist_to_thresh + absf(lat) * 2.5
		if score < best_score:
			best_score = score
			var rname := str(rw["name"]).to_upper()
			var cue := ""
			var heavy := false
			if wet and along >= -15.0 and along <= length + 20.0:
				cue = "%s · IN LANTERN LANE · Slow for dock" % rname
			elif absf(lat) <= half_w * 0.65:
				if along < 0.0:
					cue = "%s · ON GLIDEPATH · %d m to green gate" % [rname, roundi(dist_to_thresh)]
				else:
					cue = "%s · ALIGNED · Cut throttle & flare" % rname
			else:
				var steer := "LEFT" if lat > 0.0 else "RIGHT"
				heavy = absf(lat) > half_w * 1.35
				cue = "%s · Steer %s (%d m off-axis)" % [rname, steer, roundi(absf(lat))]
			best = {"active": true, "text": cue, "heavy": heavy, "runway_id": str(rw["id"]), "aligned": absf(lat) <= half_w * 0.75}
	return best

## Authoritative Flight-Corridor Clearance Validator (Sprint MA-4 / MA-5).
## Checks a 3D line segment (cableway, funicular rail, skycar span) or vertical piece column [p0, p1]
## against ALL 12 protected water/air landing runways in RUNWAYS.
## Protects the active aircraft wingspan channel (22 m core channel on water lanes, full deck width on strips)
## up to 20 m AGL above water / 18 m AGL above deck strips, keeping high overhead spans (> 20 m) clear!
static func check_corridor_clearance(p0: Vector3, p1: Vector3, extra_margin := 0.0) -> Dictionary:
	var seg_len := p0.distance_to(p1)
	var samples := clampi(int(ceilf(seg_len / 3.5)), 1, 80)
	if seg_len < 0.05:
		samples = 1
	for rw in RUNWAYS:
		var r_start: Vector3 = rw["start"]
		var r_end: Vector3 = rw["end"]
		var r_vec := Vector2(r_end.x - r_start.x, r_end.z - r_start.z)
		var r_len := r_vec.length()
		if r_len < 1.0:
			continue
		var r_fwd := r_vec / r_len
		var r_right := Vector2(-r_fwd.y, r_fwd.x)
		var hw := float(rw["half_width"])
		var is_deck := str(rw.get("kind", "water")) == "deck"
		var prot_hw := (hw + extra_margin) if is_deck else (clampf(hw * 0.46, 9.5, 11.0) + extra_margin)
		var clear_h := 18.0 if is_deck else 20.0
		var base_y := r_start.y
		for si in samples + 1:
			var t := float(si) / float(samples) if samples > 0 else 0.0
			var pt := p0.lerp(p1, t)
			var rel := Vector2(pt.x - r_start.x, pt.z - r_start.z)
			var along := rel.dot(r_fwd)
			if along < -4.0 or along > r_len - 1.0:
				continue
			var lat := absf(rel.dot(r_right))
			if lat > prot_hw:
				continue
			var agl := pt.y - base_y
			if agl >= -2.5 and agl <= clear_h:
				var rname := str(rw["name"])
				return {
					"ok": false,
					"runway_id": str(rw["id"]),
					"runway_name": rname,
					"clear_y": base_y + clear_h,
					"reason": "Flight corridor blocked: crosses %s (route around or span above %.0f m)." % [rname, base_y + clear_h],
				}
	return {"ok": true, "runway_id": "", "runway_name": "", "clear_y": 0.0, "reason": ""}
