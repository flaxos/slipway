extends Node3D
## Slipway & Spire — harbour-builder runtime (pivot sprint S0).
## Boots free-roam on foot into First Light Bay beside the battered Albatross. The player can walk the
## beach and wharf, board the seaplane (E), fly the archipelago with the kept flight model, land, taxi
## back alongside any walkable dock or beach and step ashore (E). The authored neighbour hubs (Barnacle
## Jack's, Wren's Grotto, Kiln Bay, Port Orlov, Far Lantern, Bellwater, the Blackwater cave) are live
## ambient scenery. There is no mission board and no scrip for errands (pivot decision 5).
##
## Tests drive `step_input(dt, input)` directly; `_physics_process` only gathers keyboard input.

const Flight = preload("res://game/flight.gd")
const ShoreContact = preload("res://game/shore_contact.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Biomes = preload("res://game/biomes.gd")
const Palette = preload("res://game/palette.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const LagoonAudio = preload("res://game/lagoon_audio.gd")
const CockpitHud = preload("res://game/cockpit_hud.gd")
const ControlSettings = preload("res://game/control_settings.gd")
const SettingsPanel = preload("res://game/settings_panel.gd")
const GrandRegions = preload("res://game/grand_regions.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const LeviathanView = preload("res://game/leviathan_view.gd")
const Slipway = preload("res://game/world/living_slipway.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")
const NprPipeline = preload("res://game/rendering/npr_pipeline.gd")

const JACKS := Vector3(0.0, 0.9, 10.0)
const WRENS := Vector3(106.0, 0.9, -343.0)
const CRAFT_NAME := "Albatross"
const BOARD_RANGE := 18.0
const STEP_ASHORE_SPEED := 3.2
const AUTOSAVE_SECONDS := 8.0

var save := BaySave.new()
var save_path := BaySave.DEFAULT_PATH
var no_save := false
var save_blocked := false
var load_status := "missing"
var sim = Flight.new()
var shore: ShoreContact
var sky_clock = SkyClock.new()
var mode := "foot"
var clock := 150.0
var autosave_timer := 0.0
var flash_time := 0.0
var flash_text := ""
var last_landing_grade := ""
var contacts := 0
var _current_biome: Dictionary = Biomes.PROFILES[Biomes.SUNBREAK]
var _last_sky_sample := -100.0

# World
var sky_env: Environment
var sunlight: DirectionalLight3D
var sea_mat: ShaderMaterial
var cloud_mat: ShaderMaterial
var lamps: Array[OmniLight3D] = []
var bay: Node3D
var grand_regions: Node3D
var living_world: Node3D
var carrier = Leviathan.new()
var carrier_view: Node3D
var slipway_ambience = Slipway.new()
var hub_views := {}

# Player
var pilot_walk: Node3D
var plane: Node3D
var propellers: Array[Node3D] = []
var cam: Camera3D
var audio_cues: Node
var wake: Node3D
var spray: CPUParticles3D
var touchdown: CPUParticles3D

# UI
var cockpit_hud: Control
var control_settings := ControlSettings.new()
var settings_panel: Control
var settings_path := ControlSettings.DEFAULT_PATH
var settings_open := false
var npr := NprPipeline.new()
var force_low_cli := false
var pending_ui_keys: Array[int] = []
var _held := {}

func _ready() -> void:
	shore = ShoreContact.new(get_world_3d())
	var args := OS.get_cmdline_user_args()
	no_save = no_save or "--no-save" in args
	force_low_cli = "--low" in args
	if not no_save:
		control_settings.load_file(settings_path)
	if force_low_cli:
		control_settings.graphics_preset = "low"
	# Aviator and audio exist before the hub views, which read focus_pos() and audio cues in _ready.
	pilot_walk = PilotWalk.new()
	pilot_walk.name = "Aviator"
	pilot_walk.floor_query = _walk_floor_query
	add_child(pilot_walk)
	audio_cues = LagoonAudio.new()
	audio_cues.name = "Audio"
	add_child(audio_cues)
	_make_world()
	_make_plane()
	_make_fx()
	_make_hud()
	_start_session(args)
	cam = Camera3D.new()
	cam.name = "ChaseCamera"
	cam.fov = 60.0
	cam.far = 14000.0
	add_child(cam)
	cam.current = true
	_snap_camera()
	audio_cues.setup_spatial_harbour(self, cam)
	npr.setup(self, cam, sky_env, "low" if force_low_cli else control_settings.graphics_preset)
	_update_conditions(true)
	_update_presentation(0.0)
	_snap_camera()

# ------------------------------------------------------------------------------------------------
# Host helpers used by the authored hub views (kiln_bay, port_orlov, far_lantern, bellwater, ...).
func mat(tint: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.86
	m.emission_enabled = glow
	m.emission = tint
	m.emission_energy_multiplier = 0.8
	return m

func mesh(parent: Node3D, shape: Mesh, where: Vector3, tint: Color, glow := false) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = shape
	obj.material_override = mat(tint, glow)
	parent.add_child(obj)
	obj.position = where
	return obj

func box(parent: Node3D, size: Vector3, where: Vector3, tint: Color, glow := false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent, shape, where, tint, glow)

func barrel(parent: Node3D, top: float, bottom: float, h: float, p: Vector3, tint: Color, sides := 7) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = h
	shape.radial_segments = sides
	return mesh(parent, shape, p, tint)

func solid_box(size: Vector3, where: Vector3, tint: Color) -> MeshInstance3D:
	var solid := box(self, size, where, tint)
	ShoreContact.mark_box(solid)
	return solid

func place_sign(where: Vector3, caption: String) -> Label3D:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = 38
	sign.outline_size = 5
	sign.outline_modulate = Color(Palette.INK, 0.90)
	sign.pixel_size = 0.022
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(Palette.SAIL, 0.90)
	add_child(sign)
	sign.position = where
	return sign

func person(parent: Node3D, coat: Color) -> Node3D:
	var person_root := Node3D.new()
	parent.add_child(person_root)
	for x in [-0.13, 0.13]:
		box(person_root, Vector3(0.15, 0.48, 0.21), Vector3(x, 0.28, 0), Palette.INK)
	barrel(person_root, 0.27, 0.36, 0.76, Vector3(0, 0.84, 0), coat, 10)
	barrel(person_root, 0.20, 0.23, 0.35, Vector3(0, 1.34, 0), Palette.SAIL, 10)
	barrel(person_root, 0.23, 0.31, 0.17, Vector3(0, 1.57, 0), Palette.INK, 10)
	return person_root

func focus_pos() -> Vector3:
	return pilot_walk.pos if mode == "foot" else sim.pos

# ------------------------------------------------------------------------------------------------
func _make_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	sky_env = env
	var sky := Sky.new()
	var palette := ShaderMaterial.new()
	palette.shader = preload("res://game/dawn_sky.gdshader")
	palette.set_shader_parameter("upper", Palette.SKY.darkened(0.16))
	palette.set_shader_parameter("lower", Palette.DAWN.darkened(0.07))
	sky.sky_material = palette
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c0d9d8")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	env.fog_light_color = Palette.MIST
	world.environment = env
	add_child(world)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-25, -34, 0)
	sunlight.light_color = Color("#ffe2b7")
	sunlight.light_energy = 0.77
	sunlight.shadow_enabled = true
	add_child(sunlight)
	var water := PlaneMesh.new()
	water.size = Vector2(26000, 26000)
	var surface := mesh(self, water, Vector3(0.0, 0.0, -2000.0), Color("#0d5c78"))
	surface.name = "Sea"
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = preload("res://game/mint_water.gdshader")
	surface.material_override = sea_mat
	_make_clouds()
	var coast := preload("res://game/terrain/archipelago.tscn").instantiate()
	coast.name = "Archipelago"
	add_child(coast)
	coast.set_water_features(sea_mat)
	_make_barnacle_jacks()
	bay = FirstLightBay.new()
	add_child(bay)
	# Authored neighbour hubs (ambient NPC scenery until P7 turns them into trade/recruit hubs).
	var grotto := preload("res://game/grotto_buildings.gd").new()
	grotto.name = "WrensGrotto"
	grotto.position = WRENS
	add_child(grotto)
	place_sign(WRENS + Vector3(-2.8, 7.0, -2.25), "WREN’S GROTTO")
	for spec in [
		["RegionDressing", "res://game/region_dressing.gd"],
		["Bellwater", "res://game/bellwater.gd"],
		["FarLantern", "res://game/far_lantern.gd"],
		["KilnBay", "res://game/kiln_bay.gd"],
		["PortOrlov", "res://game/port_orlov.gd"],
		["BentProp", "res://game/bent_prop_view.gd"],
		["LivingSlipway", "res://game/living_harbour_view.gd"],
	]:
		var view: Node3D = load(str(spec[1])).new()
		view.name = str(spec[0])
		add_child(view)
		hub_views[str(spec[0])] = view
	var cove: Node3D = preload("res://game/smuggler_cove_view.gd").new()
	cove.name = "BlackwaterCove"
	add_child(cove)
	cove.setup(cloud_mat)
	hub_views["BlackwaterCove"] = cove
	grand_regions = GrandRegions.new()
	grand_regions.name = "GrandArchipelago"
	add_child(grand_regions)
	grand_regions.setup(cloud_mat)
	living_world = LivingWorld.new()
	living_world.name = "LivingWorld"
	add_child(living_world)
	carrier_view = LeviathanView.new()
	carrier_view.name = "SovereignDawn"
	add_child(carrier_view)

func _make_clouds() -> void:
	cloud_mat = ShaderMaterial.new()
	cloud_mat.shader = preload("res://game/cloud_bank.gdshader")
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = 16
	shape.rings = 8
	var banks := [
		[Vector3(-360, 148, -680), 1.15], [Vector3(45, 182, -790), 1.35], [Vector3(420, 155, -720), 1.20],
		[Vector3(-840, 195, -560), 1.45], [Vector3(960, 210, -540), 1.40], [Vector3(-420, 225, -1820), 1.65],
		[Vector3(310, 190, -1620), 1.50], [Vector3(-620, 170, 980), 1.30], [Vector3(80, 200, 1240), 1.55],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for spec in banks:
		var group := Node3D.new()
		group.position = spec[0]
		add_child(group)
		var s: float = spec[1]
		for i in 7:
			var t := (float(i) - 3.0) / 3.0
			var puff := MeshInstance3D.new()
			puff.mesh = shape
			puff.material_override = cloud_mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var dome := 1.0 - t * t * 0.65
			puff.position = Vector3(t * 98.0 * s, dome * 18.0 * s + rng.randf_range(-4.0, 5.0), rng.randf_range(-16.0, 16.0) * s)
			puff.scale = Vector3((28.0 + dome * 24.0) * s, (10.0 + dome * 19.0) * s, (22.0 + dome * 14.0) * s)
			group.add_child(puff)

func _make_barnacle_jacks() -> void:
	# Barnacle Jack's yard: the nearest living harbour, now a neighbour hub (P7) rather than a job board.
	var plank := LivingWorld.make_timber_material(Color("#765840"), 0.78)
	var wall := LivingWorld.make_timber_material(Color("#8c6244"), 0.86)
	var roof := LivingWorld.make_timber_material(Color("#5c3d32"), 0.92)
	var rng := RandomNumberGenerator.new()
	rng.seed = 447
	for i in 18:
		var dp := box(self, Vector3(6.8, 0.34, 1.0), Vector3(-9, 0.78, 15.0 - i * 1.07), Color("#7d6350").lerp(Palette.SAIL, rng.randf_range(0, 0.18)))
		dp.material_override = plank
	for z in [14.0, 6.0, -3.0]:
		for x in [-12.2, -5.8]:
			barrel(self, 0.19, 0.22, 2.8, Vector3(x, 0.45, z), Color("#624f42")).material_override = roof
	box(self, Vector3(8, 0.6, 10), Vector3(-17, 0.95, 12), Color("#755848")).material_override = plank
	solid_box(Vector3(5.7, 3.4, 7.1), Vector3(-17, 2.65, 12), Color("#bd8962")).material_override = wall
	for i in [-1, 1]:
		var r := box(self, Vector3(3.85, 0.28, 8), Vector3(-17 + i * 1.67, 4.86, 12), Color("#68453e"))
		r.rotation.z = -float(i) * 0.38
		r.material_override = roof
	box(self, Vector3(0.07, 1.02, 1.7), Vector3(-14.13, 3.11, 12), Palette.LANTERN, true)
	box(self, Vector3(1.5, 1, 0.08), Vector3(-17, 3.1, 8.42), Palette.LANTERN, true)
	for p in [Vector3(-6.0, 0.9, 11), Vector3(-12.0, 0.9, -1.8), Vector3(-13.2, 1.12, 8.2)]:
		barrel(self, 0.08, 0.09, 2.35, p + Vector3.UP * 1.15, Palette.INK)
		box(self, Vector3(0.29, 0.41, 0.29), p + Vector3.UP * 2.30, Palette.LANTERN, true)
		var glow := OmniLight3D.new()
		glow.light_color = Palette.LANTERN
		glow.light_energy = 0.9
		glow.omni_range = 4.5
		add_child(glow)
		glow.position = p + Vector3.UP * 2.18
		lamps.append(glow)
	var signpost := place_sign(Vector3(-16.8, 6.12, 12), "BARNACLE JACK’S")
	signpost.font_size = 54
	signpost.pixel_size = 0.016

func _make_plane() -> void:
	plane = Node3D.new()
	plane.name = "Albatross"
	add_child(plane)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file("res://game/assets/aircraft/albatross.glb", state) == OK:
		var craft := document.generate_scene(state) as Node3D
		if craft != null:
			plane.add_child(craft)
			for detail in craft.find_children("CloseDetail*", "MeshInstance3D", true, false):
				detail.visibility_range_end = 90.0
				detail.visibility_range_end_margin = 12.0
			for candidate in craft.find_children("Prop*", "Node3D", true, false):
				if not candidate.name.contains("_"):
					propellers.append(candidate)
	if propellers.is_empty():
		# Primitive stand-in if the model fails to load (keeps headless tests meaningful).
		box(plane, Vector3(13.4, 0.22, 2.0), Vector3(0, 0.95, -0.12), Palette.SAIL)
		var hull := box(plane, Vector3(2.2, 1.6, 6.6), Vector3.ZERO, Palette.SAIL)
		hull.name = "StandInHull"
		for side in [-1.0, 1.0]:
			var prop := Node3D.new()
			prop.position = Vector3(3.25 * side, 1.02, -2.0)
			plane.add_child(prop)
			box(prop, Vector3(0.18, 2.22, 0.11), Vector3.ZERO, Palette.INK)
			propellers.append(prop)

func _puff_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.92))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.45, Color(1, 1, 1, 0.55))
	var tex := GradientTexture2D.new()
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	return tex

func _particles(parent: Node3D, count: int, seconds: float, direction: Vector3, tint: Color, burst: bool, puff_size := 0.55) -> CPUParticles3D:
	var plume := CPUParticles3D.new()
	plume.amount = count
	plume.lifetime = seconds
	plume.one_shot = burst
	plume.explosiveness = 0.92 if burst else 0.0
	plume.emitting = false
	plume.direction = direction
	plume.spread = 75.0 if burst else 24.0
	plume.gravity = Vector3(0, -4, 0)
	plume.initial_velocity_min = 2.5
	plume.initial_velocity_max = 9.5 if burst else 5.8
	plume.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	plume.emission_box_extents = Vector3(1.1, 0.07, 0.5)
	var fade := Gradient.new()
	fade.set_color(0, Color(tint, 0.58))
	fade.set_color(1, Color(tint, 0.0))
	plume.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(puff_size, puff_size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _puff_texture()
	quad.material = m
	plume.mesh = quad
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plume)
	return plume

func _make_fx() -> void:
	wake = Node3D.new()
	wake.name = "Wake"
	add_child(wake)
	var foam := _puff_texture()
	for i in 14:
		var offset := float(i) + 1.0
		var fade := 1.0 - smoothstep(1.0, 15.0, offset)
		for side in [-1.0, 1.0]:
			var quad := QuadMesh.new()
			quad.size = Vector2(0.85 + offset * 0.16, 1.55 + offset * 0.24)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_texture = foam
			m.albedo_color = Color("#e3f3e8", 0.56 * fade)
			var patch := MeshInstance3D.new()
			patch.mesh = quad
			patch.material_override = m
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.position = Vector3(side * (0.48 + offset * 0.24), 0.06, 2.2 + offset * 0.95)
			patch.rotation = Vector3(-PI * 0.5, side * 0.24, 0.0)
			wake.add_child(patch)
	spray = _particles(self, 46, 0.52, Vector3(0, 0.45, 1), Color("#edf6f0"), false)
	touchdown = _particles(self, 68, 0.78, Vector3.UP, Color("#f4f8f2"), true, 0.72)

func _make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	cockpit_hud = CockpitHud.new()
	layer.add_child(cockpit_hud)
	settings_panel = SettingsPanel.new()
	layer.add_child(settings_panel)
	settings_panel.sync_from(control_settings)
	settings_panel.visible = false
	cockpit_hud.action_requested.connect(func(code: int) -> void: pending_ui_keys.append(code))
	settings_panel.settings_changed.connect(_on_controls_changed)
	settings_panel.close_requested.connect(func() -> void: _set_settings_open(false))
	cockpit_hud.control_hint.text = control_settings.footer_summary()

# ------------------------------------------------------------------------------------------------
func _start_session(args: PackedStringArray) -> void:
	if not no_save:
		load_status = save.load_file(save_path)
		if load_status == "rejected":
			save_blocked = true
	if load_status != "ok":
		save = BaySave.new()
		save.clock = 150.0
		save.mode = "foot"
		save.foot_pos = FirstLightBay.FOOT_SPAWN
		save.foot_yaw = FirstLightBay.FOOT_SPAWN_YAW
		var moored = Flight.new()
		moored.pos = FirstLightBay.MOORING
		moored.yaw = FirstLightBay.MOORING_YAW
		save.craft = moored.snapshot()
	clock = save.clock
	sim = Flight.new()
	sim.restore(save.craft)
	mode = save.mode
	if mode == "foot":
		pilot_walk.enter(save.foot_pos, save.foot_yaw, "pontoon", FirstLightBay.surface_name(save.foot_pos), save.foot_pos, Vector2(12000.0, 12000.0), maxf(save.foot_pos.y, 1.05), sim.pos)
		pilot_walk.pos = save.foot_pos
	if save_blocked:
		flash("Your bay logbook couldn’t be read, so it’s been left untouched. This session won’t save.")
	elif load_status == "missing":
		show_radio("First Light Bay — a cold cove with a rotten wharf and your battered Albatross. Walk the wharf, board her with E, and see what’s out there.")

func flash(message: String) -> void:
	flash_text = message
	flash_time = 5.0

func show_radio(line: String) -> void:
	if cockpit_hud != null:
		cockpit_hud.show_radio("jack", line, "FIRST LIGHT BAY", 9.0)

func _walk_floor_query(pos: Vector3, current: float) -> float:
	var f := FirstLightBay.walkable_floor(pos)
	if f > -100.0:
		return f
	var slip := Slipway.walkable_floor_y(pos, -1000.0)
	if slip > -100.0:
		return slip
	return Blackwater.walkable_cave_floor_y(pos, current)

## Any walkable surface the aviator can stand on (beach, wharf, Jack's yard decks, the cave docks).
func walkable_at(pos: Vector3) -> bool:
	if FirstLightBay.walkable_floor(pos) > -100.0:
		return true
	if Blackwater.walkable_cave_floor_y(pos, 1.2) > -100.0:
		return true
	var jl := pos - Vector3(-9.0, 0.0, 6.0)
	return absf(jl.x) <= 4.2 and jl.z >= -14.0 and jl.z <= 9.5

func near_craft() -> bool:
	return mode == "foot" and pilot_walk.pos.distance_to(sim.pos) <= BOARD_RANGE

func can_step_ashore() -> bool:
	if mode != "craft" or not sim.wet or sim.speed > STEP_ASHORE_SPEED:
		return false
	return not FirstLightBay.nearest_step_ashore(sim.pos).is_empty() or _jacks_step_point().length() > 0.0

func _jacks_step_point() -> Vector3:
	var d := Vector2(sim.pos.x - (-9.0), sim.pos.z - 6.0).length()
	return Vector3(-9.0, 1.12, clampf(sim.pos.z, -7.0, 15.0)) if d <= 22.0 else Vector3.ZERO

func board() -> bool:
	if not near_craft():
		return false
	mode = "craft"
	pilot_walk.exit()
	audio_cues.sound("prop")
	flash("Aboard the %s. W throttle, ↑/↓ pitch, A/D turn. Land, then taxi alongside a dock or beach and press E to step ashore." % CRAFT_NAME)
	_save_now()
	return true

func step_ashore() -> bool:
	if not can_step_ashore():
		if mode == "craft" and sim.wet and sim.speed > STEP_ASHORE_SPEED:
			flash("Slow down below %d km/h to step ashore." % roundi(STEP_ASHORE_SPEED * 3.6))
		elif mode == "craft" and sim.wet:
			flash("Taxi alongside a dock or beach to step ashore.")
		return false
	var spot := FirstLightBay.nearest_step_ashore(sim.pos)
	var dest: Vector3 = spot["pos"] if not spot.is_empty() else _jacks_step_point()
	var label: String = str(spot.get("name", "Barnacle Jack’s Yard"))
	sim.throttle = 0.0
	sim.speed = 0.0
	mode = "foot"
	var face := atan2(sim.pos.x - dest.x, -(sim.pos.z - dest.z)) + PI
	pilot_walk.enter(dest, face, "pontoon", label, dest, Vector2(12000.0, 12000.0), dest.y, sim.pos)
	audio_cues.sound("mooring")
	flash("Stepped ashore at %s." % label)
	_save_now()
	return true

func _set_settings_open(opened: bool) -> void:
	settings_open = opened
	settings_panel.visible = opened
	if opened:
		settings_panel.sync_from(control_settings)
	audio_cues.sound("radio_click")

func _on_controls_changed() -> void:
	cockpit_hud.control_hint.text = control_settings.footer_summary()
	npr.apply_preset(self, control_settings.graphics_preset)
	_update_conditions(true)
	if not no_save and not force_low_cli:
		control_settings.save_file(settings_path)

# ------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	var raw_power := float(Input.is_physical_key_pressed(control_settings.key_for("throttle_up"))) - float(Input.is_physical_key_pressed(control_settings.key_for("throttle_down")))
	var raw_nose := float(Input.is_physical_key_pressed(control_settings.key_for("pitch_up"))) - float(Input.is_physical_key_pressed(control_settings.key_for("pitch_down")))
	var raw_turn := float(Input.is_physical_key_pressed(control_settings.key_for("turn_right"))) - float(Input.is_physical_key_pressed(control_settings.key_for("turn_left")))
	var axes: Dictionary = control_settings.apply_axes(raw_power, raw_nose, raw_turn)
	var keys := {}
	for code in [KEY_F1, KEY_ESCAPE]:
		keys[code] = Input.is_physical_key_pressed(code)
	keys[KEY_E] = Input.is_physical_key_pressed(control_settings.key_for("walk_deck"))
	keys[KEY_F] = Input.is_physical_key_pressed(control_settings.key_for("interact"))
	keys[KEY_SPACE] = Input.is_physical_key_pressed(control_settings.key_for("boost"))
	step_input(dt, {
		"power": float(axes["power"]), "nose": float(axes["nose"]), "turn": float(axes["turn"]),
		"walk": raw_power, "walk_turn": raw_turn, "keys": keys,
	})

## One simulation step. `input`: power/nose/turn (flight axes), walk/walk_turn (on-foot), keys {code: held}.
func step_input(dt: float, input: Dictionary) -> void:
	var keys: Dictionary = input.get("keys", {})
	var pressed := {}
	for code in keys:
		if bool(keys[code]) and not bool(_held.get(code, false)):
			pressed[code] = true
	_held = keys.duplicate()
	for code in pending_ui_keys:
		pressed[code] = true
	pending_ui_keys.clear()
	if pressed.has(KEY_F1) or (settings_open and pressed.has(KEY_ESCAPE)):
		_set_settings_open(not settings_open)
		return
	if settings_open:
		return
	clock += dt
	flash_time = maxf(0.0, flash_time - dt)
	if mode == "foot":
		_step_foot(dt, input, pressed)
	else:
		_step_craft(dt, input, pressed)
	_step_world(dt)
	_update_presentation(dt)
	autosave_timer += dt
	if autosave_timer >= AUTOSAVE_SECONDS:
		_save_now()

func _step_foot(dt: float, input: Dictionary, pressed: Dictionary) -> void:
	if pressed.has(KEY_E) and board():
		return
	var prev: Vector3 = pilot_walk.pos
	pilot_walk.craft_ref_pos = sim.pos
	pilot_walk.tick(dt, float(input.get("walk", 0.0)), float(input.get("walk_turn", 0.0)), bool(pressed.get(KEY_SPACE, false)), clock)
	# Keep the aviator on real walkable surfaces: no strolling across the sea.
	if not walkable_at(pilot_walk.pos):
		pilot_walk.pos = Vector3(prev.x, pilot_walk.pos.y, prev.z)
		pilot_walk.position = pilot_walk.pos
	var floor_here := _walk_floor_query(pilot_walk.pos, pilot_walk.floor_y)
	if floor_here > -100.0:
		pilot_walk.floor_y = floor_here

func _step_craft(dt: float, input: Dictionary, pressed: Dictionary) -> void:
	if pressed.has(KEY_E) and step_ashore():
		return
	var drift: Vector3 = sky_clock.wind_at(sim.pos, clock) + sky_clock.squall_wind_at(sim.pos, clock)
	var deck_y: float = carrier.deck_height_at(sim.pos)
	var runway_y: float = maxf(grand_regions.runway_height_at(sim.pos), deck_y)
	var updraft: float = grand_regions.thermal_updraft_at(sim.pos)
	if updraft > 0.05 and runway_y <= 2.0 and not sim.wet and not sim.on_deck:
		drift.y += updraft
	if Blackwater.is_inside_cave(sim.pos):
		drift = Vector3.ZERO
	elif Blackwater.is_in_canyon_or_cove(sim.pos):
		drift *= 0.22
	var power := float(input.get("power", 0.0))
	var nose := float(input.get("nose", 0.0))
	var turn := float(input.get("turn", 0.0))
	sim.tick(dt, power, nose, turn, false, drift, 0.0, shore.aircraft_motion, runway_y)
	if sim.on_deck and carrier.is_on_deck(sim.pos):
		sim.pos = carrier.carry_point(sim.pos)
		sim.yaw = wrapf(sim.yaw + float(carrier.last_yaw_delta), -PI, PI)
	if sim.impact_speed > 0.0:
		contacts += 1
		audio_cues.sound("strain", 0.8)
		if sim.hard_strike:
			flash("Hard strike! Turn clear of the rocks.")
	if sim.just_splashed:
		touchdown.global_position = Vector3(sim.pos.x, 0.25, sim.pos.z)
		touchdown.restart()
		touchdown.emitting = true
		audio_cues.sound("heavy_splash" if sim.touchdown_vs > 6.2 else "smooth_splash")
	if not sim.landing_grade.is_empty():
		last_landing_grade = sim.landing_grade
		flash(sim.landing_grade)
		_save_now()

func _step_world(dt: float) -> void:
	carrier.tick(dt)
	slipway_ambience.tick(dt)

# ------------------------------------------------------------------------------------------------
func _update_presentation(dt: float) -> void:
	var swell: Dictionary = OceanSwell.sample(Vector2(sim.pos.x, sim.pos.z), clock)
	var wet_bob: float = float(swell["height"]) * (0.55 if sim.speed < 6.0 else 0.2) if sim.wet else 0.0
	plane.position = sim.pos + Vector3(0.0, wet_bob, 0.0)
	var slope: Vector2 = swell["slope"]
	var wave_pitch: float = slope.y * 0.25 if sim.wet else 0.0
	var wave_roll: float = slope.x * 0.25 if sim.wet else 0.0
	plane.rotation = Vector3(sim.pitch + sim.plow_pitch + wave_pitch, -sim.yaw, sim.roll + wave_roll)
	var spin: float = 1.8 if mode == "foot" else (9.5 + sim.throttle * 48.0)
	for prop in propellers:
		prop.rotation.z += dt * spin
	var forward := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw))
	wake.visible = sim.wet and sim.speed > 2.5
	wake.position = Vector3(sim.pos.x, 0.0, sim.pos.z)
	wake.rotation.y = -sim.yaw
	spray.emitting = sim.wet and sim.speed > 8.0
	spray.global_position = sim.pos - forward * 2.0 + Vector3.UP * 0.3
	_update_camera(dt, forward)
	_update_conditions(false)
	_sync_world_views(dt)
	_update_hud(dt)
	audio_cues.boat_sound(sim.throttle if mode == "craft" else 0.0, sim.speed, sim.wet, sim.on_step, false, false, absf(sim.roll) / 0.58, dt, false, false, 1.0, sim.dive_ratio, Blackwater.is_inside_cave(sim.pos))

func _update_camera(dt: float, forward: Vector3) -> void:
	var goal: Vector3
	var look: Vector3
	if mode == "foot":
		var wf := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
		goal = pilot_walk.pos - wf * 6.4 + Vector3.UP * 3.1
		look = pilot_walk.pos + wf * 2.5 + Vector3.UP * 1.45
	else:
		var side := Vector3(cos(sim.yaw), 0.0, sin(sim.yaw))
		goal = sim.pos - forward * (18.2 - sim.dive_ratio * 1.8) + side * (5.3 - sim.roll * 4.2) + Vector3.UP * (6.2 + sim.dive_ratio * 1.35)
		look = sim.pos + forward * 9.0 + Vector3.UP * (0.75 + sim.pitch * 3.5)
	goal.y = maxf(goal.y, 2.2)
	var anchor: Vector3 = (pilot_walk.pos if mode == "foot" else sim.pos) + Vector3.UP * 1.25
	cam.position = shore.camera_clear(anchor, cam.position.lerp(goal, 1.0 - exp(-dt * (5.0 if mode == "foot" else 3.1))))
	cam.look_at(look)
	if mode == "craft":
		cam.rotation.z += sim.roll * 0.13
	var target_fov: float = 60.0 if mode == "foot" else 58.0 + clampf(sim.speed / 55.0, 0.0, 1.0) * 4.5 + sim.dive_ratio * 7.8
	cam.fov = lerpf(cam.fov, target_fov, 1.0 - exp(-dt * 4.5))

func _snap_camera() -> void:
	if cam == null:
		return
	if mode == "foot":
		var wf := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
		cam.position = pilot_walk.pos - wf * 6.4 + Vector3.UP * 3.1
		cam.look_at(pilot_walk.pos + wf * 2.5 + Vector3.UP * 1.20)
	else:
		var f := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw))
		cam.position = sim.pos - f * 18.2 + Vector3.UP * 6.2
		cam.look_at(sim.pos + f * 9.0)

func _update_conditions(force: bool) -> void:
	var fp := focus_pos()
	if not force and absf(clock - _last_sky_sample) < 0.25:
		return
	_last_sky_sample = clock
	var biome: Dictionary = Biomes.sample(fp)
	_current_biome = biome
	var day: float = sky_clock.light_at(clock)
	var gold: float = sky_clock.golden_at(clock)
	var twi: float = sky_clock.twilight_at(clock)
	var squall: float = sky_clock.squall_at(clock)
	var mist: float = maxf(sky_clock.mist_at(clock), squall * 0.42)
	var sky_mat := sky_env.sky.sky_material as ShaderMaterial
	sky_mat.set_shader_parameter("linear_space", 1.0 if npr.is_forward_plus() else 0.0)
	sky_mat.set_shader_parameter("daylight", day)
	sky_mat.set_shader_parameter("golden", gold)
	sky_mat.set_shader_parameter("twilight", twi)
	sky_mat.set_shader_parameter("sea_mist", mist)
	sky_mat.set_shader_parameter("upper", biome["sky_upper"])
	sky_mat.set_shader_parameter("lower", biome["sky_lower"])
	sky_mat.set_shader_parameter("sun_tint", biome["sun_tint"])
	sky_mat.set_shader_parameter("haze_tint", biome["fog_color"])
	var amb_day: Color = (biome["ambient_color"] as Color).lerp(Color("#7a6894"), clampf(gold * 0.72 + twi * 0.35, 0.0, 0.90))
	sky_env.ambient_light_energy = lerpf(0.30, float(biome["ambient_energy"]) * lerpf(1.0, 0.88, gold), day)
	sky_env.ambient_light_color = Color("#464b74").lerp(amb_day, day)
	sky_env.fog_density = float(biome["fog_density"]) + 0.0028 * mist
	var fog_dusk: Color = (biome["fog_color"] as Color).lerp(Color("#c4846c"), gold * 0.65)
	sky_env.fog_light_color = Color("#1e2440").lerp(fog_dusk, day)
	var sun_dusk: Color = (biome["sun_color"] as Color).lerp(Color("#ffab52"), gold * 0.85)
	sunlight.light_energy = lerpf(0.16, float(biome["sun_energy"]) * lerpf(1.0, 1.18, gold), day) * (1.0 - 0.38 * mist) * (1.0 - 0.28 * squall)
	sunlight.light_color = Color("#889ec8").lerp(sun_dusk, day)
	sunlight.rotation_degrees.x = lerpf(-10.5, lerpf(-43.0, -13.5, gold * 0.82), day)
	for target in [sea_mat, cloud_mat]:
		target.set_shader_parameter("daylight", day)
		target.set_shader_parameter("golden", gold)
		target.set_shader_parameter("twilight", twi)
		target.set_shader_parameter("sea_mist", mist)
	sea_mat.set_shader_parameter("distance_haze", fog_dusk)
	sea_mat.set_shader_parameter("aircraft_xz", Vector2(sim.pos.x, sim.pos.z))
	cloud_mat.set_shader_parameter("lit_tint", biome["cloud_lit"])
	cloud_mat.set_shader_parameter("shadow_tint", biome["cloud_shadow"])
	cloud_mat.set_shader_parameter("haze_tint", fog_dusk)
	for lamp in lamps:
		lamp.light_energy = lerpf(1.65, 0.62, clampf(day - gold * 0.45, 0.0, 1.0))
	npr.update_biome_lut(fp, force)

func _sync_world_views(dt: float) -> void:
	var fp := focus_pos()
	grand_regions.tick(clock, dt)
	living_world.tick(clock, carrier)
	carrier_view.sync(carrier, clock, dt)
	(hub_views["KilnBay"] as Node3D).call("sync", clock)
	(hub_views["FarLantern"] as Node3D).call("sync", clock)
	(hub_views["PortOrlov"] as Node3D).call("sync", clock, false)
	(hub_views["BentProp"] as Node3D).call("sync", clock, dt)
	(hub_views["LivingSlipway"] as Node3D).call("sync", slipway_ambience, clock, dt, sea_mat, false)
	(hub_views["BlackwaterCove"] as Node3D).call("sync", clock, dt, fp)
	audio_cues.sync_spatial_harbour(Slipway.zeppelin_pos(clock), slipway_ambience.weld_arc_intensity(clock), false, false, Blackwater.dreadnought_pos(clock))

func _update_hud(dt: float) -> void:
	var fp := focus_pos()
	cockpit_hud.update_header(CRAFT_NAME if mode == "craft" else "On foot", save.scrip, 0.0, sky_clock.report_at(clock), flash_time > 0.0,
		str(_current_biome.get("name", "Sunbreak Shoals")), str(_current_biome.get("danger", "SAFE HAVEN")), bool(_current_biome.get("safe", true)))
	var heading: float = sim.yaw if mode == "craft" else pilot_walk.yaw
	var home := FirstLightBay.CENTER + Vector3(0.0, 0.0, 30.0)
	var home_range := Vector2(fp.x - home.x, fp.z - home.z).length()
	var bearing := wrapf(atan2(home.x - fp.x, -(home.z - fp.z)) - heading, -PI, PI)
	cockpit_hud.update_compass(heading, bearing, "First Light Bay", home_range, home_range > 60.0)
	var phase := "On foot"
	if mode == "craft":
		phase = "On runway" if sim.on_deck else ("On the step" if sim.on_step else ("Afloat" if sim.wet else "Airborne"))
	cockpit_hud.update_flight_instruments(phase, sim.speed if mode == "craft" else 0.0, maxf(0.0, fp.y - Flight.WATERLINE), sim.vs if mode == "craft" else 0.0, sim.throttle, 1.0, false, sim.on_step and mode == "craft")
	var primary := {}
	var coach := ""
	if mode == "foot":
		if near_craft():
			primary = {"key": KEY_E, "key_label": "E", "verb": "Board the %s" % CRAFT_NAME}
		else:
			coach = "Walk to the %s at the end of the wharf (W/S walk · A/D turn · Space hop)" % CRAFT_NAME
	elif can_step_ashore():
		primary = {"key": KEY_E, "key_label": "E", "verb": "Step ashore"}
	elif sim.wet and sim.speed < 9.0:
		coach = "Taxi alongside a dock or beach, then slow below %d km/h to step ashore" % roundi(STEP_ASHORE_SPEED * 3.6)
	cockpit_hud.update_prompts(primary, [], coach, dt)
	cockpit_hud.cue.text = flash_text if flash_time > 0.0 else ("First Light Bay · derelict cove" if home_range < 160.0 else "%s · %d m from home" % [str(_current_biome.get("name", "Open sea")), roundi(home_range)])
	cockpit_hud.tick_radio(dt)

# ------------------------------------------------------------------------------------------------
func capture_state() -> void:
	save.clock = clock
	save.mode = mode
	if mode == "foot":
		save.foot_pos = pilot_walk.pos
		save.foot_yaw = pilot_walk.yaw
	save.craft = sim.snapshot()

func _save_now() -> void:
	autosave_timer = 0.0
	if no_save or save_blocked:
		return
	capture_state()
	save.save_file(save_path)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_now()
