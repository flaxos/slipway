extends Node3D

const ShoreContact = preload("res://game/shore_contact.gd")
var shore: ShoreContact
var check_restored_position := false
var contact_notice := 0.0
const Escort = preload("res://game/kettle_escort.gd")
var escort_view := preload("res://game/kettle_escort_view.gd").new()
var warned_escort := false
const Passage = preload("res://game/crown_passage.gd")
var cormorant := preload("res://game/cormorant_view.gd").new()
var carrier_chart := false
var mast_target := Passage.WREN
const Service = preload("res://game/grotto_service.gd")
var rescue_view := preload("res://game/grotto_rescue_view.gd").new()
var board_view := preload("res://game/harbour_board.gd").new()
var board_mode := ""
var albatross_model: Node3D
var moth_model: Node3D
const Region = preload("res://game/region.gd")
var basin := preload("res://game/bellwater.gd").new()
var chart_basin := false
var chart_kiln := false
var chart_south := false
var chart_home := false
const Survey = preload("res://game/outer_survey.gd")
var far_lantern := preload("res://game/far_lantern.gd").new()
const Shift = preload("res://game/kiln_chapter.gd")
const Kiln = preload("res://game/kiln_recovery.gd")
var kiln_bay := preload("res://game/kiln_bay.gd").new()
var region_dressing := preload("res://game/region_dressing.gd").new()
const Flight = preload("res://game/flight.gd")
const SkyClock = preload("res://game/sky_clock.gd")
var sky_clock = SkyClock.new()
var sky_env: Environment
var sunlight: DirectionalLight3D
var lamps: Array[OmniLight3D] = []
var last_sky_sample := -100.0

const Salvage = preload("res://game/lanterns.gd")
const LagoonAudio = preload("res://game/lagoon_audio.gd")
const Career = preload("res://game/career.gd")
const Charter = preload("res://game/charter.gd")
const Palette = preload("res://game/palette.gd")
const CREAM := Palette.SAIL
const RED := Palette.VERMILION
const GOLD := Palette.LANTERN
var sim = Flight.new()
var career = Career.new()
var no_save := false
var dirty_clock := 0.0
var held_actions: Dictionary = {}
var save_path := Career.SAVE
var flash_time := 0.0
var flash_text := ""
var notice: Label
var blink_shoal: Node3D
var grotto_buildings := preload("res://game/grotto_buildings.gd").new()
var pod_mesh: Node3D
var rope: MeshInstance3D
var rope_material: StandardMaterial3D
var rope_mesh := ImmediateMesh.new()
var mast_lamps: Array[OmniLight3D] = []
var mast_lenses: Array[StandardMaterial3D] = []
var mechanic: Node3D
const VISITOR_BERTH := Career.GROTTO + Vector3(-40, 0, -2)
var visitor: Node3D
var audio_cues := LagoonAudio.new()
var winch_timer := 0.0
var guide: Label3D
var plane: Node3D
var propellers: Array[Node3D] = []
var cam: Camera3D
var hud: Label
var control_hint: Label
const PLANE_KEYS := "W/S  Throttle    ↑/↓  Pitch    A/D  Turn    Space  Steam    R  Tow assist    C  Postcard"
var cue: Label
var marker: Node3D
var wake: Node3D
var spray: CPUParticles3D
var touchdown: CPUParticles3D
var exhaust: CPUParticles3D
var welcome_lamp: Node3D
var demo := false
var demo_time := 0.0
var postcard := false
var hud_panel: PanelContainer
var sea_mat: ShaderMaterial

func _ready() -> void:
	shore = ShoreContact.new(get_world_3d())
	make_world()
	make_plane()
	make_wake()
	make_hud()
	make_ports()
	escort_view.name = "LastLightEscort"
	add_child(escort_view)
	rescue_view.name = "NightWatch"
	add_child(rescue_view)
	add_child(region_dressing)
	basin.name = "Bellwater"
	add_child(basin)
	far_lantern.name = "FarLantern"
	add_child(far_lantern)
	kiln_bay.name = "KilnBay"
	add_child(kiln_bay)
	add_child(audio_cues)
	demo = "--demo" in OS.get_cmdline_user_args()
	no_save = no_save or demo or "--no-save" in OS.get_cmdline_user_args() or "--capture" in OS.get_cmdline_user_args()
	var preview_kiln := "--kiln-preview" in OS.get_cmdline_user_args()
	var preview_survey := "--survey-preview" in OS.get_cmdline_user_args()
	var preview_return := "--return-ferry-preview" in OS.get_cmdline_user_args()
	var preview_fleet := "--fleet-preview" in OS.get_cmdline_user_args() or preview_return
	if "--escort-preview" in OS.get_cmdline_user_args() or preview_survey or preview_kiln or preview_fleet:
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lift_working = true
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.service.accept(Service.Route.LEE)
		career.service.bring_home()
		career.passage.owned = true
		career.passage.caught_underway = true
		career.passage.delivered_to_wren = true
		career.passage.berth = Passage.WREN
		career.passage.pos = Passage.WREN_POS
		career.passage.yaw = Passage.WREN_YAW
		career.clock = 223.0
		sim.pos = Service.STAFF_SLIP
		sim.yaw = -2.05
		if preview_survey or preview_kiln or preview_fleet:
			career.escort.accept(Escort.Route.LEE)
			career.escort.traveled = career.escort.route_length()
			career.escort.truce_seen = true
			career.escort.stage = Escort.Stage.SAFE_RETURN
			career.escort.debrief()
			career.clock = 170.0
			if preview_kiln or preview_fleet:
				career.survey.home_watch = Survey.Crew.IONA
				career.clock = 199.0
				sim.yaw = 1.02
				if preview_fleet:
					career.clock = 165.0
					career.kiln.start()
					career.kiln.deliver(career.clock - Kiln.REBUILD_SECONDS - 1.0)
					if preview_return:
						career.service.send_to_kiln(career.clock - Service.TRANSFER_SECONDS)
						career.service.advance_transfer(career.clock)
						sim.pos = Region.KILN_SLIP
						sim.yaw = -PI / 2.0
	elif "--airship-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lift_working = true
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.service.accept(Service.Route.LEE)
		career.service.bring_home()
		career.clock = 224.0
		carrier_chart = true
		sim.pos = career.passage.hook_position() - career.passage.heading() * 17.0 + Vector3.UP * 0.9
		sim.yaw = Passage.CROWN_YAW
		sim.wet = false
		sim.has_flown = true
		sim.speed = 24.0
		sim.throttle = 0.17
	elif "--rescue-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lift_working = true
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.clock = 242.0
		sim.pos = Career.GROTTO + Vector3(-21, 0, 10)
		sim.yaw = -1.08
	elif "--basin-preview" in OS.get_cmdline_user_args():
		no_save = true
		chart_basin = true
		career.leg = Career.Leg.COMPLETE
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.lift_working = true
		career.clock = 218.0
		sim.pos = Region.BASIN_PREVIEW
		sim.speed = 43.0
		sim.throttle = 0.49
		sim.wet = false
		sim.has_flown = true
		sim.yaw = atan2(Region.BELLWATER.x - sim.pos.x, sim.pos.z - Region.BELLWATER.z)
	elif "--lanterns-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.LANTERNS_OFFER
		career.lift_working = true
		career.clock = 184.0
		sim.pos = Career.GROTTO
		sim.yaw = atan2(Career.BLINK.x - sim.pos.x, -(Career.BLINK.z - sim.pos.z))
	elif "--lampwick-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.lift_working = true
		career.dispatch_sent = true
		career.dispatch_paid = true
		sim.pos = Career.GROTTO
		sim.yaw = -0.62
	elif "--dusk-preview" in OS.get_cmdline_user_args() or "--night-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.clock = 300.0 if "--night-preview" in OS.get_cmdline_user_args() else 247.0
	elif not no_save:
		load_career()
	cam = Camera3D.new()
	cam.fov = 59
	cam.far = 6400.0
	add_child(cam)
	cam.current = true
	cam.position = sim.pos + Vector3(10, 7, 22)
	cam.look_at(sim.pos + Vector3(0, 1, -8))
	postcard = "--postcard" in OS.get_cmdline_user_args()
	hud_panel.visible = not postcard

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

func make_world() -> void:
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
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c0d9d8")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	env.fog_light_color = Palette.MIST
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sunlight = sun
	sun.rotation_degrees = Vector3(-25, -34, 0)
	sun.light_color = Color("#ffe2b7")
	sun.light_energy = 0.77
	sun.shadow_enabled = true
	add_child(sun)
	var water := PlaneMesh.new()
	water.size = Vector2(9600, 9600)
	var surface := mesh(self, water, Vector3.ZERO, Color("#377f86"))
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = preload("res://game/mint_water.gdshader")
	surface.material_override = sea_mat
	make_clouds()
	var rng := RandomNumberGenerator.new()
	rng.seed = 447
	var coast := preload("res://game/terrain/archipelago.tscn").instantiate()
	add_child(coast)
	coast.set_water_features(sea_mat)
	for i in 18:
		box(self, Vector3(6.8, 0.34, 1.0), Vector3(-9, 0.78, 15.0 - i * 1.07), Color("#7d6350").lerp(CREAM, rng.randf_range(0,0.18)))
	for z in [14.0, 6.0, -3.0]:
		for x in [-12.2,-5.8]:
			barrel(self, 0.19, 0.22, 2.8, Vector3(x, 0.45, z), Color("#624f42"))
	box(self, Vector3(8, 0.6, 10), Vector3(-17, 0.95, 12), Color("#755848"))
	solid_box(Vector3(5.7, 3.4, 7.1), Vector3(-17, 2.65, 12), Color("#bd8962"))
	for i in [-1, 1]:
		var roof := box(self, Vector3(3.85, 0.28, 8), Vector3(-17 + i * 1.67, 4.86, 12), Color("#68453e"))
		roof.rotation.z = -float(i) * 0.38
	box(self, Vector3(0.07, 1.02, 1.7), Vector3(-14.13, 3.11, 12), GOLD, true)
	box(self, Vector3(1.5, 1, 0.08), Vector3(-17, 3.1, 8.42), GOLD, true)
	dress_dock()
	var signpost := Label3D.new()
	signpost.text = "BARNACLE JACK’S"
	signpost.font_size = 60
	signpost.pixel_size = 0.016
	signpost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	signpost.position = Vector3(-16.8, 6.12, 12)
	signpost.modulate = CREAM
	add_child(signpost)
	marker = Node3D.new()
	marker.position = Vector3(0, 0, -185)
	add_child(marker)
	barrel(marker, 1.4, 1.8, 1.2, Vector3.UP * 0.55, RED)
	barrel(marker, 0.11, 0.18, 9, Vector3.UP * 5, CREAM)
	box(marker, Vector3(0.9, 0.75, 0.9), Vector3.UP * 9.6, GOLD, true)

func make_clouds() -> void:
	# Broad, soft-edged-looking banks made from overlapping muted silhouettes.
	var shape := SphereMesh.new()
	shape.radius = 1
	shape.height = 2
	shape.radial_segments = 14
	shape.rings = 5
	for bank in [Vector3(-209, 102, -470), Vector3(27, 142, -500), Vector3(239, 119, -580)]:
		for i in 5:
			var puff := mesh(self, shape, bank + Vector3(i * 26, sin(float(i) * 1.5) * 5, 0), Color("#d8c8b1").lerp(Color("#f3dfc0"), float(i) / 5.0))
			puff.scale = Vector3(30 + (i % 3) * 6, 5.5 + (i % 2) * 3, 11)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func make_pine(where: Vector3, height: float) -> void:
	barrel(self, height * 0.045, height * 0.07, height * 0.54, where + Vector3.UP * height * 0.24, Palette.TIMBER)
	for i in 3:
		var h := float(i)
		barrel(self, 0.0, height * (0.29 - h * 0.064), height * 0.50, where + Vector3.UP * height * (0.42 + 0.21 * h), Palette.BASALT.lerp(Palette.SAGE, 0.30 + 0.21 * h), 6)

func dress_dock() -> void:
	for p in [Vector3(-6.0, 0.9, 11), Vector3(-12.0, 0.9, -1.8), Vector3(-13.2, 1.12, 8.2)]:
		barrel(self, 0.08, 0.09, 2.35, p + Vector3.UP * 1.15, Palette.INK)
		box(self, Vector3(0.29, 0.41, 0.29), p + Vector3.UP * 2.30, GOLD, true)
		box(self, Vector3(0.4, 0.055, 0.4), p + Vector3.UP * 2.54, Palette.INK)
		var glow := OmniLight3D.new()
		glow.light_color = GOLD
		glow.light_energy = 0.9
		glow.omni_range = 4.5
		add_child(glow)
		lamps.append(glow)
		glow.position = p + Vector3.UP * 2.18
	for i in 4:
		var crate := box(self, Vector3(0.70, 0.61, 0.64), Vector3(-11.1 - (i % 2) * 0.75, 1.25 + (i / 2) * 0.60, 11.35), Palette.TIMBER.lerp(CREAM, 0.20 + 0.14 * i))
		crate.rotation.y = float(i) * 0.06
	# Painted roof seam and lookout pennants repeat the aircraft’s vermilion.
	box(self, Vector3(0.17, 0.14, 8.1), Vector3(-17, 5.57, 12), RED)
	for i in 6:
		var banner := box(self, Vector3(0.45, 0.29, 0.035), Vector3(-15.1 + float(i) * 0.64, 3.74 - sin(float(i) * 0.63) * 0.36, 8.21), [RED, CREAM, Palette.SAGE][i % 3])
		banner.rotation.z = 0.08 * sin(float(i))

func make_wake() -> void:
	wake = Node3D.new()
	add_child(wake)
	for i in 14:
		var offset := float(i) + 1.0
		for side in [-1.0, 1.0]:
			var streak := box(wake, Vector3(0.14 + offset * 0.015, 0.012, 0.8 + offset * 0.19), Vector3(side * (0.44 + offset * 0.21), 0.035, 1.8 + offset * 0.93), Color("#a1cbb4").lerp(Color("#64a299"), offset / 15.0))
			streak.rotation.y = side * 0.22

	spray = flight_particles(self, 46, 0.48, Vector3(0, 0.47, 1), Color("#e1efe0"), false)
	touchdown = flight_particles(self, 54, 0.65, Vector3.UP, Color("#f2efe0"), true)
	exhaust = flight_particles(plane, 40, 0.53, Vector3(0, -0.25, 1), Color("#e1e9df"), false)
	exhaust.position = Vector3(0, 0.15, 1.7)

func flight_particles(parent: Node3D, count: int, seconds: float, direction: Vector3, tint: Color, burst: bool) -> CPUParticles3D:
	var plume := CPUParticles3D.new()
	plume.amount = count
	plume.process_mode = Node.PROCESS_MODE_ALWAYS
	plume.lifetime = seconds
	plume.one_shot = burst
	plume.explosiveness = 0.92 if burst else 0.0
	plume.emitting = false
	plume.direction = direction
	plume.spread = 75.0 if burst else 27.0
	plume.gravity = Vector3(0, -4, 0) if parent == self else Vector3(0, 0.6, 0)
	plume.initial_velocity_min = 2.5
	plume.initial_velocity_max = 9.5 if burst else 6.0
	plume.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	plume.emission_box_extents = Vector3(1.1, 0.07, 0.5)
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(tint, 0.48), Color(tint, 0.0)])
	plume.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.33, 0.26) if parent == self else Vector2(0.51, 0.44)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	quad.material = material
	plume.mesh = quad
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plume)
	return plume

func make_plane() -> void:
	plane = Node3D.new()
	add_child(plane)
	albatross_model = Node3D.new()
	moth_model = Node3D.new()
	plane.add_child(albatross_model)
	plane.add_child(moth_model)
	make_airframe(albatross_model, false, true)
	make_airframe(moth_model, true, true)
	moth_model.hide()

func make_airframe(model: Node3D, compact: bool, spinning: bool) -> Array[Node3D]:
	var airscrews: Array[Node3D] = []
	var livery := Palette.SAGE.darkened(0.16) if compact else RED
	if compact:
		model.scale = Vector3.ONE * 0.81
	var hull := SphereMesh.new()
	hull.radius = 1.0
	hull.height = 2.0
	hull.radial_segments = 16
	hull.rings = 8
	var boat := mesh(model, hull, Vector3(0, 0, 0), CREAM)
	boat.scale = Vector3(1.15, 0.83, 3.35)
	if compact:
		box(model, Vector3(0.20, 0.41, 1.55), Vector3(0, 1.05, 2.60), GOLD)
		for x in [-0.91, 0.91]:
			box(model, Vector3(0.13, 0.18, 2.10), Vector3(x, 0.17, 0.62), Palette.SAGE)
	var cabin := mesh(model, hull, Vector3(0, 0.57, -0.98), Color("#385d60"))
	cabin.scale = Vector3(0.81,0.59,1.55)
	box(model, Vector3(13.4, 0.22, 2.0), Vector3(0, 0.95, -0.12), CREAM)
	box(model, Vector3(4.6, 0.2, 0.95), Vector3(0, 0.83, 2.85), livery)
	box(model, Vector3(0.2, 1.27, 1.3), Vector3(0, 1.1, 2.72), livery)
	for side in [-1, 1]:
		var x: float = 3.25 * side
		box(model, Vector3(1.9, 0.24, 2.05), Vector3(side * 5.95, 0.95, -0.12), livery)
		var engine := mesh(model, hull, Vector3(x, 1.02, -0.54), livery)
		engine.scale = Vector3(0.57,0.52,1.48)
		var pontoon := mesh(model, hull, Vector3(side * 5, -0.52, 0), CREAM)
		pontoon.scale = Vector3(0.38,0.28,1.17)
		box(model, Vector3(0.14,1.31,0.16), Vector3(side*5, 0.24, 0.18), Color("#525b52"))
		var prop := Node3D.new()
		model.add_child(prop)
		prop.position = Vector3(x,1.02,-2.0)
		box(prop, Vector3(0.18, 2.22, 0.11), Vector3.ZERO, Color("#43454a"))
		box(prop, Vector3(0.19, 0.25, 0.12), Vector3(0,1.02,0), GOLD)
		box(prop, Vector3(0.19, 0.25, 0.12), Vector3(0,-1.02,0), GOLD)
		airscrews.append(prop)
		if spinning:
			propellers.append(prop)
	return airscrews

func make_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	hud_panel = panel
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.INK, 0.93)
	style.border_color = Color("#739686")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 13
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	panel.position = Vector2(22,22)
	layer.add_child(panel)
	layer.add_child(board_view)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var title := Label.new()
	title.text = "SLIPWAY & SPIRE"
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_font_size_override("font_size", 21)
	stack.add_child(title)
	cue = Label.new()
	cue.custom_minimum_size.x = 575
	cue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cue.add_theme_font_size_override("font_size", 18)
	stack.add_child(cue)
	hud = Label.new()
	hud.add_theme_color_override("font_color", CREAM)
	hud.add_theme_font_size_override("font_size", 16)
	stack.add_child(hud)
	notice = Label.new()
	notice.add_theme_color_override("font_color", GOLD)
	notice.add_theme_font_size_override("font_size", 18)
	stack.add_child(notice)
	control_hint = Label.new()
	control_hint.text = PLANE_KEYS
	control_hint.add_theme_font_size_override("font_size", 16)
	stack.add_child(control_hint)

func key(code: int) -> float:
	return float(Input.is_physical_key_pressed(code))

func _physics_process(dt: float) -> void:
	var actions := {}
	for code in [KEY_C, KEY_R, KEY_F, KEY_E, KEY_G, KEY_T, KEY_B, KEY_H, KEY_I, KEY_N, KEY_V, KEY_J, KEY_K, KEY_X, KEY_Y, KEY_U, KEY_L, KEY_M, KEY_O, KEY_P, KEY_Q, KEY_ESCAPE, KEY_ENTER, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_Z]:
		actions[code] = bool(key(code))
	step_controls(dt, key(KEY_W) - key(KEY_S), key(KEY_UP) - key(KEY_DOWN),
		key(KEY_D) - key(KEY_A), bool(key(KEY_SPACE)), actions)

func step_controls(dt: float, power: float, nose: float, turn: float, boost: bool, actions: Dictionary) -> void:
	var compact: bool = career.service.active == Service.MOTH
	shore.set_airframe_scale(0.81 if compact else 1.0)
	if check_restored_position:
		check_restored_position = false
		if not career.passage.occupied():
			check_saved_position()
	contact_notice = maxf(0.0, contact_notice - dt)
	var pressed := {}
	for code in actions:
		pressed[code] = actions[code] and not held_actions.get(code, false)
	held_actions = actions.duplicate()
	if pressed.get(KEY_C, false):
		board_mode = ""
		postcard = not postcard
		hud_panel.visible = not postcard
	if career.passage.occupied():
		audio_cues.boat_sound(0, 0, false, false, false)
		spray.emitting = false
		exhaust.emitting = false
		step_cormorant(dt, power, nose, turn, pressed)
		return
	if pressed.get(KEY_O, false) and career.service.staffed():
		carrier_chart = not carrier_chart
	control_hint.text = PLANE_KEYS
	var airship_wind: Vector3 = sky_clock.wind_at(career.passage.pos, career.clock)
	career.passage.tick(dt, 0.0, 0.0, 0.0, airship_wind, Career.BLINK, career.clock, shore.tender_motion, career.escort.engine_limit())
	if pressed.get(KEY_R, false):
		board_mode = ""
		var dropped: bool = career.current_tether().release()
		var called_escort_tow: bool = career.escort.underway()
		if called_escort_tow:
			career.escort.withdraw()
		sim = Flight.new()
		sim.pos = Service.STAFF_SLIP if called_escort_tow else recovery_point()
		var harbor := "Wren’s sheltered slip" if called_escort_tow else recovery_name()
		flash(("Towed to %s. The load is still afloat." if dropped else "Towed to %s. Logbook and stowed cargo kept.") % harbor)
		save_career()
	sim.cargo_kg = career.cargo_mass()
	sim.hull_mass = 4690.0 if compact else 5400.0
	sim.wing_area = 40.0 if compact else 44.0
	if demo:
		demo_time += dt
		power = 1.0 if demo_time < 18.0 else -1.0
		nose = 1.0 if demo_time < 18.0 else -0.45
		turn = 0.32 if demo_time > 21.0 else 0.0
	var was_wet: bool = sim.wet
	var firing: bool = boost and sim.steam > 0.02 and sim.throttle > 0.45
	var starting: bool = sim.throttle < 0.03 and power > 0.0
	var tether = career.current_tether()
	var towing: bool = tether.custody == Salvage.Custody.TOWED
	var tow_drag: float = sim.speed * (0.075 + 0.18 * tether.tension) if towing else 0.0
	var drift: Vector3 = career.charter.wind(sim.pos, career.clock) + sky_clock.wind_at(sim.pos, career.clock)
	drift += career.service.wind(sim.pos, career.clock) + Kiln.wind(sim.pos, career.clock) + Kiln.shoulder_wind(sim.pos, career.clock)
	drift += career.night_shift.exposed_drift(sim.pos, career.clock)
	var outer_wind := 1.0 - smoothstep(65.0, 240.0, sim.pos.distance_to(Region.RAFT_REACH))
	drift.z += 4.5 * outer_wind * (smoothstep(-545.0, -455.0, sim.pos.z))
	if towing:
		var pull: Vector3 = tether.pod - sim.pos
		pull.y = 0.0
		drift += pull.normalized() * (tether.tension * 2.2)
	sim.tick(dt, power, nose, turn, boost, drift, tow_drag, shore.aircraft_motion)
	if sim.impact_speed > 0.0:
		pressed.clear()
		report_contact()
	if starting and sim.throttle >= 0.03:
		audio_cues.sound("prop")
	if not was_wet and sim.wet:
		audio_cues.sound("splash", clampf(1.16 - sim.touchdown_speed / 135.0, 0.77, 1.08))
		touchdown.global_position = Vector3(sim.pos.x, 0.25, sim.pos.z)
		touchdown.restart()
		touchdown.emitting = true
	if boost and sim.steam > 0.02 and sim.throttle > 0.45 and not audio_cues.cues["steam"].playing:
		audio_cues.sound("steam")
	var works_was_ready: bool = career.kiln.working(career.clock)
	if career.tick(dt):
		report_ferry_arrival()
	if not works_was_ready and career.kiln.working(career.clock) and sim.pos.distance_to(Region.KILN_SLIP) < 155.0:
		audio_cues.sound("steam")
		flash("Ada: Brindle’s turning over. The steam slip is open.")
		save_career()
	var previous_pod: Vector3 = tether.pod
	var released: bool = tether.tick_tow(dt, sim.pos)
	if towing and not released and tether.custody == Salvage.Custody.TOWED \
		and (not shore.pod_clear(previous_pod, tether.pod) \
			or not shore.tether_clear(sim.pos, tether.pod)):
		tether.pod = previous_pod
		released = tether.release()
	if released:
		audio_cues.sound("strain")
		flash("The line parted. The load is still afloat.")
		save_career()
	if pressed.get(KEY_Y, false) and career.service.staffed():
		try_trapeze()
		if career.passage.occupied():
			render_cormorant(dt, true)
			return
	if board_mode.is_empty():
		advance_escort(dt, pressed, sim.pos, false)
	else:
		advance_escort(dt, {}, sim.pos, false)
	update_career(dt, pressed)
	update_conditions()
	update_salvage_view(dt)
	rescue_view.sync(career)
	escort_view.sync(career.escort, sim.pos, career.clock)
	cormorant.sync(career.passage, dt)
	audio_cues.carrier_sound(sim.pos.distance_to(career.passage.pos) < 210.0 and not career.passage.moored(),
		absf(career.passage.throttle), sim.pos.distance_to(career.passage.pos))
	albatross_model.visible = career.service.active == Service.ALBATROSS
	moth_model.visible = career.service.active == Service.MOTH
	sea_mat.set_shader_parameter("aircraft_xz", Vector2(sim.pos.x, sim.pos.z))
	sea_mat.set_shader_parameter("shadow_weight", 0.29 * (1.0 - smoothstep(1.0, 24.0, sim.pos.y)))
	wake.position = Vector3(sim.pos.x, 0, sim.pos.z)
	wake.rotation.y = -sim.yaw
	wake.visible = sim.wet and sim.speed > 3.0
	wake.scale.z = clampf(sim.speed / 23.0, 0.22, 1.45)
	wake.scale.x = lerpf(0.55, 1.06, smoothstep(6.0, 29.0, sim.speed))
	spray.position = Vector3(sim.pos.x, 0.24, sim.pos.z)
	spray.rotation.y = -sim.yaw
	spray.emitting = sim.wet and sim.on_step
	exhaust.emitting = firing
	audio_cues.boat_sound(sim.throttle, sim.speed, sim.wet, sim.on_step, firing)
	plane.position = sim.pos
	plane.rotation = Vector3(sim.pitch, -sim.yaw, -turn * minf(sim.speed / 85.0, 0.25))
	for prop in propellers:
		prop.rotation.z += dt * (1.5 + sim.throttle * 46)
	var forward := Vector3(sin(sim.yaw), 0, -cos(sim.yaw))
	var side := Vector3(cos(sim.yaw), 0, sin(sim.yaw))
	var goal: Vector3 = sim.pos - forward * 18.0 + side * 5.5 + Vector3.UP * 6.3
	var look_target: Vector3 = sim.pos + forward * 8.5 + Vector3.UP * 0.6
	if towing:
		var span: Vector3 = sim.pos.lerp(tether.pod, 0.47)
		goal = span - forward * 8.0 + side * 15.0 + Vector3.UP * 7.0
		look_target = span + forward * 4.0 + Vector3.UP * 1.2
	if postcard:
		goal = sim.pos - forward * 23.0 + side * 10.5 + Vector3.UP * 8.5
		look_target = sim.pos + forward * 12.0 - side * 2.0 + Vector3.UP * 3.4
		look_target.y -= clampf((sim.pos.y - 14.0) * 0.24, 0.0, 16.0)
		if towing:
			var midpoint: Vector3 = sim.pos.lerp(tether.pod, 0.5)
			goal = midpoint - forward * 8.0 + side * 22.0 + Vector3.UP * 7.0
			look_target = midpoint + Vector3.UP * 1.8
	if career.mast_powered() and sim.wet:
		var harbor_range: float = career.horizontal_distance(sim.pos, Career.GROTTO)
		var toward_port: Vector3 = (Career.GROTTO - sim.pos).normalized()
		var look_lift := smoothstep(18.0, 43.0, harbor_range) * (1.0 - smoothstep(105.0, 175.0, harbor_range))
		look_target.y += look_lift * maxf(0.0, forward.dot(toward_port)) * 7.5
	goal.y = maxf(goal.y, 3.0)
	if sim.wet and career.horizontal_distance(sim.pos, Career.GROTTO) < 44.0:
		# Keep the camera out over water when turning beside the cove wall.
		goal.z = maxf(goal.z, Career.GROTTO.z - 4.0)
	var camera_anchor: Vector3 = sim.pos + Vector3.UP * 1.25
	cam.position = shore.camera_clear(camera_anchor, cam.position.lerp(goal, 1.0 - exp(-dt * 3.1)))
	cam.look_at(look_target)
	var phase := "Afloat" if sim.wet else "Airborne"
	if sim.on_step:
		phase = "On the step"
	cue.text = active_instruction()
	if flash_time > 0.0:
		cue.text = flash_text
	hud.text = "%s   ·   %3.0f km/h   ·   %3.0f m   ·   Throttle %3.0f%%   ·   Steam %3.0f%%   ·   %s" % [phase, sim.speed*3.6, maxf(0,sim.pos.y-Flight.WATERLINE), sim.throttle*100,sim.steam*100, sky_clock.report_at(career.clock)]

func place_sign(where: Vector3, caption: String) -> Label3D:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = 42
	sign.outline_size = 6
	sign.pixel_size = 0.026
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = CREAM
	add_child(sign)
	sign.position = where
	return sign

func make_ports() -> void:
	var crown: Vector3 = Career.CROWN
	for offset in [-7.0, 7.0]:
		solid_box(Vector3(1.7, 33.0, 1.7), crown + Vector3(offset, -16.5, 0), Palette.TIMBER)
	solid_box(Vector3(17.8, 1.0, 6.0), crown, Palette.TIMBER)
	solid_box(Vector3(5.8, 4.4, 5.7), crown + Vector3(0, 2.6, -1.4), CREAM)
	solid_box(Vector3(6.7, 0.55, 6.7), crown + Vector3(0, 4.9, -1.4), RED)
	box(self, Vector3(1.4, 1.25, 0.1), crown + Vector3(0, 2.9, 1.51), GOLD, true)
	place_sign(crown + Vector3(0, 8.8, 0), "CROWN RELAY")
	cormorant.name = "CrownPassage"
	add_child(cormorant)
	var grotto: Vector3 = Career.GROTTO
	grotto_buildings.name = "GrottoBuildings"
	grotto_buildings.position = grotto
	add_child(grotto_buildings)
	place_sign(grotto + Vector3(-2.8, 7.0, -2.25), "WREN’S GROTTO")
	var blink: Vector3 = Career.BLINK
	blink_shoal = Node3D.new()
	add_child(blink_shoal)
	blink_shoal.position = blink + Vector3(-5.0, -4.5, -13.5)
	for i in 7:
		var angle := float(i) * TAU / 7.0
		var height := 1.9 + float(i % 3)
		var rock := barrel(blink_shoal, 2.7, 4.1, height, Vector3(sin(angle) * 5.2, 0.2, cos(angle) * 5.2), Palette.INK, 6)
		ShoreContact.mark_rock(rock, 6, 2.7, 4.1, height)
	make_salvage_view()
	place_sign(blink + Vector3(0, 9.0, 0), "BOILING KETTLE")
	make_lampwick()
	guide = place_sign(Vector3.ZERO, "◇")

func solid_box(size: Vector3, position_in_lagoon: Vector3, tint: Color) -> MeshInstance3D:
	var solid := box(self, size, position_in_lagoon, tint)
	ShoreContact.mark_box(solid)
	return solid

func report_contact() -> void:
	if sim.hard_strike:
		var dropped: bool = career.current_tether().release()
		audio_cues.sound("strain")
		flash("Hard strike. Pod loose and afloat. R calls a tow." if dropped else
			"Hard strike. Cargo kept. Turn clear or press R for a tow.")
		contact_notice = 1.0
		save_career()
	elif contact_notice <= 0.0:
		flash("Skimmed a solid surface. Ease off and steer clear.")
		contact_notice = 1.0

func check_saved_position() -> void:
	var moved := false
	if shore.inside_shore(sim.pos, sim.yaw):
		career.current_tether().release()
		sim = Flight.new()
		sim.pos = recovery_point()
		moved = true
	if career.lanterns.custody in [Salvage.Custody.TOWED, Salvage.Custody.FLOATING] \
		and shore.pod_inside_shore(career.lanterns.pod):
		career.lanterns.release()
		# A legacy pod inside what is now solid returns to the known water
		# recovery point at the Kettle, still the same cargo and unpaid job.
		career.lanterns.pod = Career.BLINK
		moved = true
	if career.kiln.tow.custody in [Salvage.Custody.TOWED, Salvage.Custody.FLOATING] \
		and shore.pod_inside_shore(career.kiln.tow.pod):
		career.kiln.tow.release()
		career.kiln.tow.pod = Region.KILN_WRECK
		moved = true
	if moved:
		sim.cargo_kg = career.cargo_mass()
		flash("Logbook recovered from a newly solid shoreline. Cargo and progress kept.")
		save_career()

func recovery_point() -> Vector3:
	match career.recovery_mooring:
		Region.NEEDLEHAVEN_ID: return Region.NEEDLEHAVEN
		Region.BELLWATER_ID: return Region.BELLWATER
		Region.RAFT_ID: return Region.RAFT_DESK
		Region.KILN_ID: return Region.KILN_SLIP
		Region.KILN_COVERED_ID: return Region.KILN_COVERED
	return Career.HOME

func recovery_name() -> String:
	match career.recovery_mooring:
		Region.NEEDLEHAVEN_ID: return "Needlehaven"
		Region.BELLWATER_ID: return "Bellwater"
		Region.RAFT_ID: return "Far Lantern"
		Region.KILN_ID: return "Kiln Bay"
		Region.KILN_COVERED_ID: return "Ada’s covered slip"
	return "Jack’s"

func at_far_lantern() -> bool:
	return sim.wet and sim.speed <= 8.0 and career.horizontal_distance(sim.pos, Region.RAFT_DESK) <= 18.0

func covered_service_available() -> bool:
	return career.night_shift.commissioned() and sim.wet and sim.speed <= 6.0 \
		and career.horizontal_distance(sim.pos, Region.KILN_COVERED) <= 8.0

func kiln_service_available() -> bool:
	return career.kiln.working(career.clock) and career.kiln.is_service_water(sim.pos, sim.speed, sim.wet)

func at_public_slip() -> bool:
	return covered_service_available() or kiln_service_available() or (sim.wet and sim.speed <= 8.0 and (
		career.horizontal_distance(sim.pos, Region.NEEDLEHAVEN) <= 13.0
		or career.horizontal_distance(sim.pos, Region.BELLWATER) <= 22.0 or at_far_lantern()))

func use_public_slip() -> void:
	# Moor in place in the marked water. A trailing load stays attached.
	sim.throttle = 0.0
	sim.speed = 0.0
	sim.steam = 1.0
	if covered_service_available():
		career.recovery_mooring = Region.KILN_COVERED_ID
	elif kiln_service_available():
		career.recovery_mooring = Region.KILN_ID
	elif at_far_lantern():
		career.recovery_mooring = Region.RAFT_ID
	else:
		career.recovery_mooring = Region.BELLWATER_ID if sim.pos.z < -1800.0 else Region.NEEDLEHAVEN_ID
	flash("%s slip. Steam topped up. R now calls a tow here." % recovery_name())
	save_career()

func report_ferry_arrival() -> void:
	var boat: String = career.service.craft_name(career.service.parked["id"])
	var berth: String = career.service.parked["berth"]
	flash("%s: %s is secured at %s." % [Service.FERRY_CREW, boat, career.service.berth_name(berth)])
	if sim.pos.distance_to(career.service.berth_position(berth)) < 180.0:
		audio_cues.sound("lamp")
	save_career()

func flash(message: String) -> void:
	flash_text = message
	flash_time = 4.5

func update_career(dt: float, pressed: Dictionary) -> void:
	flash_time = maxf(0.0, flash_time - dt)
	var choice := 1 if pressed.get(KEY_1, false) else (2 if pressed.get(KEY_2, false) else 0)
	if not demo and apply_board_keys(pressed):
		pressed = {}
		choice = 0
	if career.leg == Career.Leg.COMPLETE and choice > 0 and not demo:
		start_charter(choice)
	if not demo:
		if pressed.get(KEY_T, false) and rescue_wait_allowed():
			wait_for_rescue()
		if pressed.get(KEY_Q, false):
			if career.service.active != Service.MOTH:
				flash("South Shoulder chart is for Moth. Use the west pilot lights.")
			elif not chart_south and not Kiln.south_open(career.clock):
				flash("South Shoulder closed. Use the west pilot lights.")
			else:
				chart_south = not chart_south
				chart_kiln = chart_south or chart_kiln
				chart_home = false
		if pressed.get(KEY_I, false) and career.kiln.working(career.clock):
			chart_kiln = not chart_kiln
			if chart_kiln:
				chart_basin = false
				chart_home = sim.pos.x > Region.KILN_GATE.x
				if career.service.transferring():
					chart_home = career.service.transfer_destination() != Service.KILN
		if pressed.get(KEY_N, false):
			chart_basin = not chart_basin
			if chart_basin:
				chart_kiln = false
		if pressed.get(KEY_V, false):
			var handover: String = career.handle_packet(sim.pos, sim.speed, sim.wet)
			if not handover.is_empty():
				sim.cargo_kg = career.cargo_mass()
				flash(handover)
				save_career()
		if pressed.get(KEY_Z, false):
			var survey_result: String = career.handle_survey(sim.pos, sim.speed, sim.wet)
			if not survey_result.is_empty():
				sim.cargo_kg = career.cargo_mass()
				audio_cues.sound("lamp")
				flash(survey_result)
				save_career()
		salvage_controls(pressed)
		if pressed.get(KEY_H, false) and at_public_slip():
			use_public_slip()
	if pressed.get(KEY_F, false) and not demo:
		var result := ""
		if career.night_shift.active():
			var returning_gauges: bool = career.night_shift.stage == Shift.Stage.GAUGE_HOME
			var shift_load = career.night_shift.tow
			result = career.handle_night_shift(sim.pos, sim.speed, sim.wet, not career.night_shift.recovering() or shore.tether_clear(sim.pos, shift_load.pod))
			if not result.is_empty():
				if returning_gauges and not career.service.transferring():
					chart_south = false
					chart_kiln = false
					chart_home = false
				audio_cues.sound("hook" if shift_load.custody == Salvage.Custody.TOWED else "lamp")
		elif career.kiln.active() and (career.kiln.tow.custody == Salvage.Custody.TOWED \
			or career.kiln.tow.can_hook(sim.pos, sim.speed, sim.wet, false)):
			var was_towed: bool = career.kiln.tow.custody == Salvage.Custody.TOWED
			result = career.handle_kiln(sim.pos, sim.speed, sim.wet, was_towed or shore.tether_clear(sim.pos, career.kiln.tow.pod))
			if career.kiln.delivered():
				sim.throttle = 0.0
				sim.speed = 0.0
				audio_cues.sound("lamp")
			elif career.kiln.tow.custody == Salvage.Custody.TOWED:
				audio_cues.sound("winch" if was_towed else "hook")
		elif career.escort.return_pending() and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
			result = career.escort_debrief()
		elif career.service.underway():
			result = career.attend_rescue(sim.pos, sim.speed, sim.wet)
			if not result.is_empty():
				audio_cues.sound("lamp" if career.service.staffed() else "hook")
		elif career.charter.accepted != Charter.NONE:
			var reward: int = career.charter.deliver(sim.pos, sim.speed, sim.wet, career.clock)
			if reward > 0:
				result = "Lampwick delivery logged. +%d scrip. More work back at the Grotto." % reward
		elif career.leg == Career.Leg.BLINK_RUN \
			and career.lanterns.can_hook(sim.pos, sim.speed, sim.wet, career.window_open()) \
			and not shore.tether_clear(sim.pos, career.lanterns.pod):
			result = "The shore blocks the grapple. Approach from open water."
		else:
			var before: int = career.lanterns.custody
			result = career.act(sim.pos, sim.speed, sim.wet)
			if not result.is_empty():
				if career.lanterns.custody == Salvage.Custody.DELIVERED and before != Salvage.Custody.DELIVERED:
					audio_cues.sound("lamp")
					result = "Wren: You brought the relay home. Watch the mast. I’ll signal the incoming tender. +135 scrip."
				elif career.lanterns.custody == Salvage.Custody.TOWED:
					audio_cues.sound("hook" if before != Salvage.Custody.TOWED else "winch")
		if not result.is_empty():
			sim.cargo_kg = career.cargo_mass()
			flash(result)
			save_career()
		else:
			flash("Get closer and match the approach shown below.")
	update_world_structures(dt)
	career.service.track(sim.pos)
	var rescue_active: bool = career.service.underway()
	var escort_active: bool = career.escort.underway()
	var surveying: bool = career.survey.active()
	var shift_active: bool = career.night_shift.active()
	var kiln_job: bool = career.kiln.active() or shift_active
	var active: bool = career.charter.accepted != Charter.NONE
	var charting_kiln: bool = chart_kiln and not active and not career.carrying_packet() \
		and not kiln_job and not surveying and not rescue_active and not escort_active
	var viewing_carrier: bool = not active and not career.carrying_packet() and not charting_kiln and not kiln_job and not surveying and not escort_active and career.service.staffed() \
		and (carrier_chart or sim.pos.distance_to(career.passage.hook_position()) < 135.0) and not rescue_active
	var to_basin: bool = career.carrying_packet() or (chart_basin and career.leg == Career.Leg.COMPLETE and not active)
	var target: Vector3 = career.charter.target() if active else career.target()
	if escort_active:
		target = Service.STAFF_SLIP if career.escort.return_pending() else career.passage.hook_position()
	elif shift_active:
		target = career.night_shift.target(sim.pos)
	elif kiln_job:
		target = career.kiln.target(sim.pos)
	elif charting_kiln:
		target = Region.kiln_departure(sim.pos, Service.STAFF_SLIP) if chart_home else Region.kiln_approach(sim.pos, Region.KILN_SLIP)
	elif surveying:
		target = career.survey.waypoint(sim.pos, Service.STAFF_SLIP)
	elif viewing_carrier:
		target = career.passage.hook_position()
	elif rescue_active:
		target = career.service.return_target(sim.pos) if career.service.rescue == Service.Rescue.ABOARD else (Service.PUNT if career.service.reached_mark else career.service.mark())
	elif to_basin:
		target = Region.basin_waypoint(sim.pos, career.packet == Career.Packet.REPLY, Charter.HARBOR)
	var south_guidance: bool = chart_south and career.service.active == Service.MOTH \
		and (charting_kiln or career.night_shift.stage == Shift.Stage.GAUGE)
	if south_guidance and not Kiln.south_open(career.clock) and sim.pos.z > Region.KILN_SOUTH_SLOT.z + 20.0:
		chart_south = false
		south_guidance = false
		flash("South Shoulder closed. Wave off to the west pilot lights.")
	if south_guidance:
		if sim.pos.z > Region.KILN_SOUTH_LEAD.z + 18.0:
			target = Region.KILN_SOUTH_LEAD
		elif sim.pos.z > Region.KILN_SOUTH_SLOT.z + 15.0:
			target = Region.KILN_SOUTH_SLOT
		elif sim.pos.z > Region.KILN_SOUTH_EXIT.z + 18.0:
			target = Region.KILN_SOUTH_EXIT
	guide.position = target + Vector3.UP * 13
	var range_m: float = career.horizontal_distance(sim.pos, target)
	guide.visible = not postcard and range_m > 50.0
	var bearing := wrapf(atan2(target.x - sim.pos.x, -(target.z - sim.pos.z)) - sim.yaw, -PI, PI)
	var direction := "↑" if absf(bearing) < 0.2 else ("→" if bearing > 0.0 else "←")
	var approach := "Set down below 43 km/h"
	match career.leg:
		Career.Leg.LOAD: approach = "F  Load supplies while afloat"
		Career.Leg.CROWN_RUN: approach = "F  Lower supplies in flight · 8–58 m"
		Career.Leg.GROTTO_RUN: approach = "F  Fit regulator · afloat below 43 km/h"
		Career.Leg.LANTERNS_OFFER: approach = "J  Read the job board or F  Accept"
		Career.Leg.BLINK_RUN:
			approach = "Tow home · F  Unload below 43 km/h" if career.lanterns.custody == Salvage.Custody.TOWED else "F  Grapple within 18 m · afloat below 43 km/h"
		Career.Leg.RETURN_RELIC: approach = "F  Unload · afloat below 43 km/h"
	if active and career.charter.accepted == Charter.PUMPS:
		approach = "Air: 5–47 m"
	var place_name: String = career.charter.title() if active else career.place()
	if escort_active:
		place_name = "Iona’s debrief slip" if career.escort.return_pending() else "Cormorant · Last Light"
		approach = "F at slip for debrief" if career.escort.return_pending() else "Y to board the escort carrier"
	elif shift_active:
		place_name = "Iona’s slip" if target == Service.STAFF_SLIP else ("South Shoulder" if target in [Region.KILN_SOUTH_LEAD, Region.KILN_SOUTH_SLOT, Region.KILN_SOUTH_EXIT] else "Kiln Bay · Night Shift")
		approach = "F  Handoff afloat below 22 km/h"
		if career.night_shift.recovering() and target != Region.KILN_SLIP:
			approach = "F  Grapple condenser within 18 m"
	elif kiln_job:
		if target == Region.KILN_GATE or target == Region.KILN_MOUTH:
			place_name = "East pilot gate" if target == Region.KILN_GATE else "Kiln Bay entrance"
			approach = "Stay between the pilot lights"
		elif target == Region.KILN_SLIP:
			place_name = "Ada’s engine quay"
			approach = "F when the engine is in the berth"
		else:
			place_name = "Brindle’s engine cradle"
			approach = "F within 18 m, afloat below 43 km/h"
	elif charting_kiln:
		match target:
			Region.KILN_GATE: place_name = "East pilot gate"
			Region.KILN_MOUTH: place_name = "Kiln Bay entrance"
			Region.WRENS_EAST_APPROACH: place_name = "Wren’s east approach"
			Service.STAFF_SLIP: place_name = "Iona’s sheltered slip"
			_: place_name = "Kiln Bay · guest cradle"
		approach = "Land in clear water · K at the slip" if target in [Region.KILN_SLIP, Service.STAFF_SLIP] else "Follow the pilot lights"
	elif surveying:
		place_name = survey_target_name(target)
		approach = "Water: below 29 km/h" if target in [Region.RAFT_DESK, Region.RAFT_FLOAT, Service.STAFF_SLIP] else "Follow the outer pilot mark"
	elif viewing_carrier:
		place_name = "Cormorant trapeze"
		approach = "Y  Hook from astern"
	elif rescue_active:
		place_name = "Wren’s sheltered slip" if target == Service.STAFF_SLIP else ("Iona’s signal punt" if target == Service.PUNT else "Night Watch pilot mark")
		approach = "Water: below 29 km/h" if target in [Service.STAFF_SLIP, Service.PUNT] else "Follow the amber lamps"
	elif to_basin:
		place_name = "Bellwater Gate" if target == Region.BASIN_GATE else (
			"Lampwick reply desk" if target == Charter.HARBOR else "Bellwater Packet Quay")
		approach = "Follow the pilot lights" if target == Region.BASIN_GATE else "Water: below 43 km/h"
	if south_guidance and target in [Region.KILN_SOUTH_LEAD, Region.KILN_SOUTH_SLOT, Region.KILN_SOUTH_EXIT]:
		place_name = "South Shoulder"
		approach = "Hold marked height · Q returns to west lights"
	var line := "%s  %s  %dm   ·   %s   ·   %d kg   ·   %d scrip" % [direction, place_name, roundi(range_m), approach, roundi(career.cargo_mass()), career.scrip + career.charter.total_paid]
	notice.text = line
	if active and career.charter.may_deliver(sim.pos, sim.speed, sim.wet):
		notice.text = "F  Hand over the Lampwick cargo"
	elif not charting_kiln and not kiln_job and not surveying and not active and not rescue_active and career.can_act(sim.pos, sim.speed, sim.wet):
		notice.text = career.offer(sim.pos, sim.speed, sim.wet)
	elif career.can_wait(sim.pos, sim.speed, sim.wet):
		notice.text = "T  Wait at Wren’s until the Kettle opens"
	elif career.leg == Career.Leg.COMPLETE and not charting_kiln and not kiln_job and not surveying and not rescue_active and not career.carrying_packet() and career.charter.may_load(sim.pos, sim.speed, sim.wet, career.clock):
		notice.text = "1  Mail by water, up to 65 scrip     2  Pumps by crane, up to 130"
	if career.leg == Career.Leg.LANTERNS_OFFER:
		notice.text += "    ·    Mist at the Kettle    ·    Peaceful    ·    Retry next tide"
	if can_berth():
		notice.text += "    ·    B  Assisted slip"
	if career.service.can_pick_up(sim.pos, sim.speed, sim.wet, career.clock):
		notice.text = "F  Bring Iona aboard"
	elif career.service.can_return(sim.pos, sim.speed, sim.wet):
		notice.text = "F  Bring Iona home at the sheltered slip"
	elif rescue_wait_allowed():
		notice.text = "T  Wait at Wren’s until the lamp watch"
	if not board_port().is_empty():
		notice.text += "    ·    J  Jobs"
	if not fleet_port().is_empty():
		notice.text += "    ·    K  Fleet"
	if career.passage.owned and career.passage.berth == Passage.WREN and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
		notice.text += "    ·    Y  Hoist boat to Cormorant"
	var packet_action: String = career.packet_offer(sim.pos, sim.speed, sim.wet)
	if not packet_action.is_empty():
		notice.text = packet_action
	if at_public_slip():
		var slip_name := "Ada’s covered" if covered_service_available() else ("Kiln Bay" if kiln_service_available() else ("Far Lantern" if at_far_lantern() else ("Bellwater" if sim.pos.z < -1800.0 else "Needlehaven")))
		var service := "H  %s slip · Steam and tow service" % slip_name
		notice.text = service if packet_action.is_empty() else packet_action + "    ·    " + service
		if kiln_service_available() and not fleet_port().is_empty():
			notice.text += "   ·   K  Fleet"
	elif career.horizontal_distance(sim.pos, Region.NEEDLEHAVEN) < 82.0 and not active:
		notice.text += "    ·    Needlehaven public slip by the channel lights"
	var survey_offer: String = career.survey_action(sim.pos, sim.speed, sim.wet)
	if not survey_offer.is_empty():
		notice.text = survey_offer + ("    ·    H  Steam and tow service" if at_far_lantern() else "")
	if career.kiln.delivered() and not career.kiln.working(career.clock) and sim.pos.distance_to(Region.KILN_SLIP) < 85.0:
		notice.text = "Ada is fitting the engine · Steam slip opens in %ds" % ceili(career.kiln.ready_at - career.clock)
	update_board()
	dirty_clock += dt
	if dirty_clock > 8.0:
		save_career()

func update_world_structures(dt: float) -> void:
	var blink_height := 0.35 if career.lift_working and career.window_open() else -4.5
	blink_shoal.position.y = move_toward(blink_shoal.position.y, blink_height, dt * 0.95)
	grotto_buildings.set_lift_state(career.clock, career.lift_working)

func load_career() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	var restored_flight := Flight.new()
	if not data is Dictionary or not data.get("flight") is Dictionary \
		or not restored_flight.restore(data["flight"]) or not career.restore(data):
		no_save = true
		flash("Couldn’t read the logbook. This flight won’t overwrite it.")
		return
	sim = restored_flight
	sim.cargo_kg = career.cargo_mass()
	cormorant.sync(career.passage, 0.0)
	rescue_view.sync(career)
	chart_home = career.service.transfer_destination() in [Service.WATER, Service.HANGAR] or (career.service.parked_at_wrens() and sim.pos.x > Region.KILN_GATE.x)
	chart_kiln = career.service.transferring() or (career.service.parked_at_kiln() and sim.pos.x < Region.KILN_MOUTH.x) \
		or (chart_home and career.kiln.working(career.clock))
	check_restored_position = true

func save_career() -> void:
	dirty_clock = 0
	if no_save:
		return
	var result: int = career.save_file(sim.snapshot(), save_path)
	if result != OK:
		flash("Couldn’t write the logbook this time.")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_career()

func survey_target_name(target: Vector3) -> String:
	match target:
		Region.RAFT_DESK: return "Far Lantern chart quay"
		Region.RAFT_FLOAT: return "Far Lantern drift gauge"
		Region.RAFT_LEE: return "South lee"
		Region.RAFT_REACH: return "Open reach"
		Region.RAFT_ENTRY: return "Far Lantern entry lights"
		Region.OUTER_GATE: return "Outer pilot gate"
		Region.OUTER_HOME_MARK: return "Wren’s south approach"
	return "Iona’s sheltered slip"

func active_instruction() -> String:
	if career.night_shift.active():
		match career.night_shift.stage:
			Shift.Stage.PARTS, Shift.Stage.FREIGHT:
				return "Ada · Follow the west lights with the boiler parts."
			Shift.Stage.FOLIO, Shift.Stage.GAUGE_HOME:
				return "Iona · Return west with the signed paperwork."
			Shift.Stage.GAUGE:
				return "Mara · Deliver the gauge. Q charts the daylight shoulder for Moth."
			Shift.Stage.RECOVERY, Shift.Stage.REPEAT_RECOVERY:
				return "Mara · Bring both hull and cradle into the marked crane berth." if career.current_tether().custody == Salvage.Custody.TOWED else "Mara · Set down and approach the condenser’s amber float."
	if chart_kiln and career.charter.accepted == Charter.NONE and not career.carrying_packet() and not career.kiln.active() \
		and not career.survey.active() and not career.escort.underway() and not career.service.underway():
		if career.service.transferring():
			return "%s ferrying %s to %s · %ds" % [Service.FERRY_CREW, career.service.craft_name(career.service.parked["id"]),
				career.service.berth_name(career.service.transfer_destination()), ceili(career.service.transfer_remaining(career.clock))]
		if (chart_home and career.service.parked_at_wrens()) or (not chart_home and career.service.parked_at_kiln()):
			return "%s is secured · %s · I closes the chart" % [career.service.craft_name(career.service.parked["id"]),
				career.service.berth_name(career.service.parked["berth"])]
		return "Wren’s · Follow the westbound pilot marks. I closes the chart." if chart_home \
			else "Kiln Bay · Follow the east pilot lights. I closes the chart."
	if career.kiln.active():
		if career.kiln.tow.custody == Salvage.Custody.TOWED:
			return "Kiln Bay · Engine on the line. Tow to Ada’s quay; F reels or hands over."
		return "Kiln Bay · Use the sheltered mouth, set down, then grapple the amber cradle with F."
	if career.kiln.delivered() and sim.pos.distance_to(Region.KILN_SLIP) < 115.0:
		return "Ada’s works · Brindle is back on the harbour run." if career.kiln.working(career.clock) \
			else "Ada’s works · The crew is fitting Brindle’s engine."
	if career.survey.active():
		if career.survey.stage == Survey.Stage.RETURN:
			return "Far Lantern · Cargo aboard. Return to Iona’s slip and log it with Z." if career.survey.job == Survey.Job.SALVAGE \
				else "Far Lantern · Soundings aboard. Return to Iona’s slip and log them with Z."
		var crew := "Iona’s lee lamps" if career.survey.crew == Survey.Crew.IONA else "Plover’s pilot launch"
		if not career.survey.crew_ready(career.clock):
			return "Far Lantern · %s ready in %ds." % [crew, ceili(career.survey.ready_at - career.clock)]
		return "Far Lantern · %s ready. Set down in marked water; Z makes the handoff." % crew
	if career.escort.return_pending():
		return "Last Light · Neutral at Wren’s sheltered slip. F for Iona’s debrief and rig check."
	if career.escort.stage == Escort.Stage.MUSTER:
		return "Last Light · Rejoin Cormorant and sail for Plover’s amber signal outside the Kettle."
	if career.escort.stage == Escort.Stage.CROSSING:
		return "Last Light · Stay with Plover or rejoin Cormorant. X breaks off to Wren’s."
	if career.service.staffed() and not career.service.underway() and career.charter.accepted == Charter.NONE and not career.carrying_packet():
		var gap: float = sim.pos.distance_to(career.passage.hook_position())
		if gap < 135.0:
			var relative: Vector3 = sim.pos - career.passage.hook_position()
			var closing: float = Vector3(sin(sim.yaw) * sim.speed, sim.vs, -cos(sim.yaw) * sim.speed).dot(career.passage.heading()) - career.passage.speed
			return "Trapeze  ·  %.0f m  ·  Height %+.1f m  ·  Closing %+.0f km/h  ·  Y to hook" % [gap, relative.y, closing * 3.6]
		if carrier_chart:
			return "Crown passage · Find Cormorant’s lit trapeze beneath the envelope. O closes the bearing."
	if career.service.rescue == Service.Rescue.SEARCH:
		return "Night Watch · Spot the amber signal, set down, and get within 22 m below 29 km/h." if career.service.night(career.clock) else "Iona will relight the signal at dusk. Wait at Wren’s or return after dark."
	if career.service.rescue == Service.Rescue.ABOARD:
		return "Iona aboard · Follow the pilot mark south of the cliff, then turn into Wren’s sheltered slip."
	if career.carrying_packet():
		return "Bellwater packet · Leave room to splash down outside the quays." if career.packet == Career.Packet.OUTBOUND else "Quaymaster’s reply aboard · Take it to Lampwick’s water desk."
	if chart_basin and career.leg == Career.Leg.COMPLETE and career.charter.accepted == Charter.NONE:
		return "Bellwater · Follow the paired lights north of Lampwick. N closes the chart bearing."
	var active: bool = career.charter.accepted != Charter.NONE
	var site: Vector3 = career.charter.target() if active else career.target()
	var crown_style: bool = career.leg == Career.Leg.CROWN_RUN or (active and career.charter.accepted == Charter.PUMPS)
	var remaining: float = career.horizontal_distance(sim.pos, site)
	if crown_style and sim.wet:
		return "Hold ↑ to lift off. Your cargo needs a little more runway." if sim.on_step else "Throttle up with W and line up with the waypoint."
	if not crown_style and remaining < 170.0 and not career.can_act(sim.pos, sim.speed, sim.wet):
		if active and career.charter.may_deliver(sim.pos, sim.speed, sim.wet):
			return "You’re in the inlet. Hand over the mail when ready."
		if not sim.wet:
			return "Water approach: ease off with S and keep the nose nearly level."
		if sim.speed > 12.0:
			return "Afloat. Ease off and coast below 43 km/h before handing over."
	if active:
		var left := ceili(career.charter.due - career.clock)
		var wind: Vector3 = career.charter.wind(sim.pos, career.clock)
		var breeze := "East drift %.1f m/s" % wind.x
		if left > 0:
			return "%s.  %ds to the full fare." % [breeze, left]
		return "%s.  Full fare expired; you can still deliver." % breeze
	if career.leg == Career.Leg.COMPLETE and career.charter.may_load(sim.pos, sim.speed, sim.wet, career.clock):
		if not career.dispatch_sent:
			return "Grotto office: 1 / 2 pick freight, or F dispatch the courier."
		return "Grotto office: sheltered mail or a heavier crane delivery?"
	return career.instruction()

func make_lampwick() -> void:
	var harbor: Vector3 = Charter.HARBOR
	var crane: Vector3 = Charter.CRANE
	for i in 13:
		box(self, Vector3(0.86, 0.30, 5.8), harbor + Vector3(-15.0 + i * 0.92,-0.05,-5.05), Palette.TIMBER)
	for i in 3:
		var p := harbor + Vector3(-10.0 + i * 3.5, 2.2, -9.2)
		solid_box(Vector3(3.0,2.5,3.4), p, CREAM.lerp(Palette.SAGE, i * 0.14))
		solid_box(Vector3(3.24, 0.22, 4.2), p + Vector3(0, -1.29, 0.32), Palette.TIMBER)
		for x in [-1.22, 1.22]:
			for z in [-1.33, 1.33]:
				barrel(self, 0.115, 0.15, 2.20, Vector3(p.x + x, 0.39, p.z + z), Palette.TIMBER, 7)
		solid_box(Vector3(3.35,0.45,3.8), p + Vector3.UP * 1.42, RED)
		box(self, Vector3(0.48,0.40,0.08), p + Vector3(0,0.28,1.71), GOLD,true)
	place_sign(harbor + Vector3(0,7.0,0), "LAMPWICK INLET")
	var route_sign := place_sign(harbor + Vector3(20, 3.6, -7), "BELLWATER ROUTE · N")
	route_sign.pixel_size = 0.022
	solid_box(Vector3(1.3,28.0,1.3), crane - Vector3.UP * 14.0, Palette.TIMBER)
	solid_box(Vector3(8.5,0.55,1.15), crane, Palette.TIMBER)
	box(self, Vector3(0.12,3.9,0.12), crane + Vector3(-3.6,-1.8,0), Palette.INK)
	box(self, Vector3(0.48,0.5,0.40), crane + Vector3(-3.6,-3.75,0), GOLD,true)
	place_sign(crane + Vector3.UP * 5, "LAMPWICK CRANE")

func update_conditions() -> void:
	if absf(career.clock - last_sky_sample) < 0.25:
		return
	last_sky_sample = career.clock
	var day: float = sky_clock.light_at(career.clock)
	var mist: float = sky_clock.mist_at(career.clock)
	if career.leg == Career.Leg.BLINK_RUN:
		var kettle_fog := 1.0 - smoothstep(70.0, 200.0, sim.pos.distance_to(Career.BLINK))
		mist = maxf(mist, 0.52 * kettle_fog)
	if career.service.rescue == Service.Rescue.SEARCH and career.service.night(career.clock):
		mist = maxf(mist, 0.36 * (1.0 - smoothstep(60.0, 195.0, sim.pos.distance_to(Service.PUNT))))
	if career.escort.stage == Escort.Stage.CROSSING and career.escort.is_contested(sim.pos):
		mist = maxf(mist, 0.28)
	var sky_mat := sky_env.sky.sky_material as ShaderMaterial
	sky_mat.set_shader_parameter("daylight", day)
	sky_mat.set_shader_parameter("sea_mist", mist)
	sky_env.ambient_light_energy = lerpf(0.34, 0.44, day)
	sky_env.ambient_light_color = Color("#66889f").lerp(Color("#c0d9d8"), day)
	var basin_air := maxf(smoothstep(960.0, 1630.0, -sim.pos.z), smoothstep(510.0, 1020.0, absf(sim.pos.x)))
	sky_env.fog_density = lerpf(0.0018, 0.00048, basin_air) + 0.0056 * mist * lerpf(1.0, 0.19, basin_air)
	sky_env.fog_light_color = Color("#29465a").lerp(Palette.MIST, day)
	sunlight.light_energy = lerpf(0.12, 0.81, day) * (1.0 - 0.45 * mist)
	sunlight.light_color = Color("#98bada").lerp(Color("#ffe2b7"), day)
	sunlight.rotation_degrees.x = lerpf(-10.0, -41.0, day)
	sea_mat.set_shader_parameter("daylight", day)
	sea_mat.set_shader_parameter("sea_mist", mist)
	for lamp in lamps:
		lamp.light_energy = lerpf(1.43, 0.58, day)


func can_berth() -> bool:
	return career.mast_powered() and career.charter.accepted == Charter.NONE \
		and career.afloat_at(sim.pos, sim.speed, sim.wet, Career.SLIP)

func salvage_controls(pressed: Dictionary) -> void:
	if pressed.get(KEY_T, false) and career.can_wait(sim.pos, sim.speed, sim.wet):
		career.tick(career.window_seconds() + 0.01)
		flash("The Kettle is exposed. Follow the amber buoy.")
		save_career()
	if pressed.get(KEY_G, false) and career.current_tether().release():
		flash("Line released. The load is afloat.")
		save_career()
	if pressed.get(KEY_E, false) and career.lanterns.custody == Salvage.Custody.TOWED:
		if career.stow_pod(sim.pos, sim.speed, sim.wet):
			audio_cues.sound("hook")
			flash("310 kg secured aboard. Bring the archive relay to Wren’s.")
			save_career()
		else:
			flash("Reel all the way in with F, then slow below 22 km/h to stow.")
	if pressed.get(KEY_B, false) and career.service.staffed() and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
		sim = Flight.new()
		sim.pos = Service.STAFF_SLIP
		sim.yaw = -2.05
		var report: String = career.escort_debrief()
		flash(report if not report.is_empty() else "Iona caught your line and topped up the boiler. K opens the fleet board.")
		save_career()
	elif pressed.get(KEY_B, false) and can_berth():
		sim = Flight.new()
		sim.pos = Career.SLIP
		sim.yaw = -1.3
		flash("Wren’s mechanic caught your line. Secured at the sea slip.")
		save_career()

func make_salvage_view() -> void:
	var blink := Career.BLINK
	barrel(self, 0.65, 0.9, 0.8, blink + Vector3(-9, -0.7, 5), RED)
	barrel(self, 0.10, 0.17, 4.8, blink + Vector3(-9, 1.7, 5), Palette.INK)
	var buoy_lens := blink + Vector3(-9, 4.1, 5)
	box(self, Vector3(1.12, 0.8, 1.12), buoy_lens, GOLD, true)
	var buoy_light := OmniLight3D.new()
	add_child(buoy_light)
	buoy_light.position = buoy_lens
	buoy_light.light_color = GOLD
	buoy_light.omni_range = 15.0
	lamps.append(buoy_light)
	pod_mesh = Node3D.new()
	add_child(pod_mesh)
	var shell := CapsuleMesh.new()
	shell.height = 3.1
	shell.radius = 0.68
	var body := mesh(pod_mesh, shell, Vector3.ZERO, Palette.SAGE)
	body.rotation.z = PI / 2.0
	for x in [-0.73, 0.73]:
		var collar := barrel(pod_mesh, 0.71, 0.71, 0.16, Vector3(x, 0, 0), Palette.INK, 12)
		collar.rotation.z = PI / 2.0
	box(pod_mesh, Vector3(0.65, 0.20, 0.34), Vector3(0, 0.62, 0), GOLD, true)
	rope = MeshInstance3D.new()
	add_child(rope)
	rope_material = mat(CREAM, true)
	rope_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	rope_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rope.material_override = rope_material
	rope.mesh = rope_mesh

	var grotto := Career.GROTTO
	var tower := grotto + Vector3(-13, 0, -15)
	for x in [-2.4, 2.4]:
		var foot := barrel(self, 0.17, 0.48, 27.0, tower + Vector3(x, 13.5, 0), Palette.TIMBER)
		foot.rotation.z = x * 0.020
	box(self, Vector3(16.0, 0.64, 2.75), tower + Vector3(-4, 26.5, 1), Palette.TIMBER)
	for offset in [-10.0, -4.5, 1.0]:
		var point := tower + Vector3(offset, 27.5, 1.0)
		var lens := box(self, Vector3(1.14, 0.92, 0.91), point, Palette.INK, true)
		mast_lenses.append(lens.material_override as StandardMaterial3D)
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = point
		lamp.light_color = GOLD
		lamp.omni_range = 23.0
		lamp.light_energy = 1.7
		mast_lamps.append(lamp)
	place_sign(tower + Vector3(-4, 30.5, 1), "WREN’S MOORING MAST")
	box(self, Vector3(8.4, 0.36, 2.2), Career.SLIP + Vector3(0, -0.36, -3), Palette.TIMBER)
	box(self, Vector3(3.6, 0.18, 2.5), Career.SLIP + Vector3(0, -0.42, 0.0), Palette.TIMBER)
	for offset in [Vector3(-3.9, -0.80, -3.8), Vector3(3.9, -0.80, -3.8), Vector3(-1.6, -0.80, 0.8), Vector3(1.6, -0.80, 0.8)]:
		barrel(self, 0.13, 0.19, 1.7, Career.SLIP + offset, Palette.TIMBER, 8)
	place_sign(Career.SLIP + Vector3(-2, 2.9, -2.15), "SEA SLIP")
	for x in [-4.2, 2.8]:
		var post := Career.SLIP + Vector3(x, -0.1, -3.3)
		barrel(self, 0.10, 0.19, 2.7, post + Vector3.UP * 1.35, Palette.TIMBER)
		var socket := post + Vector3.UP * 2.7
		var lens := box(self, Vector3(0.45, 0.55, 0.45), socket, Palette.INK, true)
		mast_lenses.append(lens.material_override as StandardMaterial3D)
		var spill := OmniLight3D.new()
		add_child(spill)
		spill.position = socket + Vector3(0, -0.25, 0.55)
		spill.light_color = GOLD
		spill.light_energy = 2.2
		spill.omni_range = 15.0
		mast_lamps.append(spill)
	mechanic = Node3D.new()
	add_child(mechanic)
	mechanic.position = Career.SLIP + Vector3(2.6, -0.18, -3.4)
	barrel(mechanic, 0.29, 0.39, 1.04, Vector3.UP * 0.69, RED, 8)
	barrel(mechanic, 0.23, 0.24, 0.35, Vector3.UP * 1.33, CREAM, 12)
	barrel(mechanic, 0.28, 0.37, 0.14, Vector3.UP * 1.54, Palette.INK, 12)

	welcome_lamp = Node3D.new()
	mechanic.add_child(welcome_lamp)
	welcome_lamp.position = Vector3(0.34, 1.0, 0.05)
	box(welcome_lamp, Vector3(0.13, 0.64, 0.13), Vector3(0.24, 0.08, 0), Palette.TIMBER).rotation.z = -0.84
	box(welcome_lamp, Vector3(0.23, 0.35, 0.23), Vector3(0.47, 0.32, 0), GOLD, true)

	var guest_pier := VISITOR_BERTH + Vector3(3.8, -0.35, 0)
	box(self, Vector3(2.1, 0.52, 8.0), guest_pier, Palette.TIMBER)
	for z in [-3.8, 3.8]:
		barrel(self, 0.24, 0.34, 3.0, guest_pier + Vector3(0, -0.28, z), Palette.TIMBER)
	visitor = Node3D.new()
	add_child(visitor)
	var hull := SphereMesh.new()
	hull.radial_segments = 16
	hull.rings = 8
	mesh(visitor, hull, Vector3.ZERO, Palette.SAGE).scale = Vector3(2.0, 1.1, 5.0)
	box(visitor, Vector3(2.7, 1.7, 2.7), Vector3(0, 1.35, 0.8), CREAM)
	box(visitor, Vector3(3.0, 0.24, 3.0), Vector3(0, 2.29, 0.8), RED)
	box(visitor, Vector3(0.66, 0.46, 0.18), Vector3(0, 1.62, -0.62), GOLD, true)
	var cabin_light := OmniLight3D.new()
	visitor.add_child(cabin_light)
	cabin_light.position = Vector3(0, 2.9, -1.1)
	cabin_light.light_color = GOLD
	cabin_light.omni_range = 9.0

func update_salvage_view(dt: float) -> void:
	kiln_bay.sync(career.kiln, career.clock, career.night_shift)
	var salvage = career.current_tether()
	var remote_tow: bool = career.kiln.active() or career.night_shift.recovering()
	var towing: bool = salvage.custody == Salvage.Custody.TOWED
	pod_mesh.visible = not remote_tow and (towing or salvage.custody == Salvage.Custody.FLOATING \
		or (career.leg == Career.Leg.BLINK_RUN and salvage.custody == Salvage.Custody.SHOAL and career.window_open()))
	pod_mesh.position = salvage.pod + Vector3.UP * (-0.36 + 0.09 * sin(career.clock * 2.0))
	rope.visible = towing
	if towing:
		var stern := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw)) * -2.8
		var tail: Vector3 = sim.pos + stern + Vector3.UP * 0.10
		var eye: Vector3 = kiln_bay.engine_eye.global_position if remote_tow else pod_mesh.position + Vector3.UP * 0.64
		rope_mesh.clear_surfaces()
		rope_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var slack := clampf((salvage.line - sim.pos.distance_to(salvage.pod)) * 0.12, 0.0, 0.38)
		var side := Vector3.UP.cross(eye - tail).normalized() * 0.085
		for i in 7:
			var t := float(i) / 6.0
			var point: Vector3 = tail.lerp(eye, t) - Vector3.UP * (sin(t * PI) * slack * (1.0 - salvage.tension))
			rope_mesh.surface_add_vertex(point + side)
			rope_mesh.surface_add_vertex(point - side)
		rope_mesh.surface_end()
		rope_material.albedo_color = CREAM.lerp(GOLD, salvage.tension)
		winch_timer -= dt
		var winching: bool = salvage.reeling and salvage.line > Salvage.MIN_LINE
		if winch_timer <= 0.0 and (winching or salvage.tension > 0.18):
			audio_cues.sound("winch" if winching else "strain", lerpf(0.85, 1.36, salvage.tension))
			winch_timer = lerpf(0.48, 0.21, salvage.tension)
	else:
		winch_timer = 0.0
	var powered: bool = career.mast_powered()
	for i in mast_lamps.size():
		mast_lamps[i].visible = powered
		mast_lenses[i].emission = GOLD if powered else Palette.INK
	mechanic.visible = powered
	region_dressing.sync_restoration(powered)
	region_dressing.update_traffic(career.clock)
	basin.update_traffic(career.clock)
	far_lantern.sync(career.survey, career.clock)
	visitor.visible = powered
	if powered:
		var progress: float = career.visitor_progress()
		welcome_lamp.rotation.z = sin(career.clock * 5.1) * 0.55 * (1.0 - smoothstep(0.7, 1.0, progress))
		mechanic.rotation.y = atan2(visitor.position.x - mechanic.position.x, visitor.position.z - mechanic.position.z)
		visitor.position = (VISITOR_BERTH + Vector3(-66, 0, 117)).lerp(VISITOR_BERTH, smoothstep(0.0, 1.0, progress))
		visitor.rotation.y = -0.51

func start_charter(kind: int) -> void:
	if career.take_charter(kind, sim.pos, sim.speed, sim.wet):
		sim.cargo_kg = career.cargo_mass()
		flash("Charter loaded. Take the low lee or cross the exposed shelf.")
		save_career()
	elif kind == Charter.PUMPS and career.service.active == Service.MOTH:
		flash("The crane load needs Albatross. Switch at Iona’s slip.")
	else:
		flash("Charter unavailable. Berth at Wren’s with a free hold.")

func board_port() -> String:
	if not sim.wet or sim.speed > 4.0:
		return ""
	if career.horizontal_distance(sim.pos, Career.GROTTO) <= 43.0:
		return "Wren’s Grotto"
	if career.horizontal_distance(sim.pos, Career.HOME) <= 31.0:
		return "Barnacle Jack’s"
	if career.horizontal_distance(sim.pos, Charter.HARBOR) <= 43.0:
		return "Lampwick"
	if career.horizontal_distance(sim.pos, Region.BELLWATER) <= 43.0:
		return "Bellwater"
	if at_far_lantern():
		return "Far Lantern"
	if career.kiln.is_service_water(sim.pos, sim.speed, sim.wet):
		return "Kiln Bay"
	return ""

func rescue_wait_allowed() -> bool:
	return career.service.rescue == Service.Rescue.SEARCH and not career.service.night(career.clock) \
		and board_port() == "Wren’s Grotto" and sim.speed <= 2.0

func wait_for_rescue() -> void:
	career.tick(career.service.until_night(career.clock) + 0.03)
	flash("The watch has lit the pilot lamps. Iona’s beacon is active.")
	save_career()

func fleet_port() -> String:
	if career.leg != Career.Leg.COMPLETE or not career.service.staffed() or sim.speed > 4.0:
		return ""
	if career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
		return "Wren’s Grotto"
	if kiln_service_available():
		return "Kiln Bay"
	return ""

func can_exchange_craft() -> bool:
	return career.charter.accepted == Charter.NONE and not career.carrying_packet() and not career.escort.underway() \
		and not career.kiln.active() and not career.survey.active() and not career.night_shift.active()

func exchange_at_fleet_berth(slot: String) -> void:
	if not can_exchange_craft():
		flash("Finish your active job before changing boats.")
		return
	var incoming: Dictionary = career.service.exchange(slot, sim.steam)
	if incoming.is_empty():
		return
	sim = Flight.new()
	sim.pos = Region.KILN_SLIP if slot == Service.KILN else Service.STAFF_SLIP
	sim.yaw = -PI / 2.0 if slot == Service.KILN else -2.05
	sim.steam = float(incoming["steam"])
	flash("%s ready. %s secured in the %s." % [career.service.craft_name(career.service.active),
		career.service.craft_name(career.service.parked["id"]), career.service.berth_name(slot)])
	board_mode = ""
	save_career()

func apply_board_keys(pressed: Dictionary) -> bool:
	if pressed.get(KEY_ESCAPE, false):
		board_mode = ""
		return true
	if board_mode == "kiln" and board_port() in ["Wren’s Grotto", "Kiln Bay"]:
		var shift = career.night_shift
		var home := board_port() == "Wren’s Grotto"
		var job_started := false
		if career.can_take_night_shift():
			if home and career.service.active == Service.ALBATROSS and pressed.get(KEY_1, false):
				if shift.stage == Shift.Stage.OFFER:
					shift.stage = Shift.Stage.PARTS
					job_started = true
				elif shift.stage == Shift.Stage.COMPLETE:
					shift.stage = Shift.Stage.FREIGHT
					job_started = true
			elif not home and shift.stage == Shift.Stage.RECOVERY_OFFER and career.service.active == Service.ALBATROSS:
				if pressed.get(KEY_3, false) or pressed.get(KEY_4, false):
					job_started = shift.begin_recovery(pressed.get(KEY_4, false), career.clock)
			elif not home and shift.stage == Shift.Stage.COMPLETE and career.service.active == Service.ALBATROSS and pressed.get(KEY_3, false):
				shift.begin_repeat()
				job_started = true
			elif home and shift.stage == Shift.Stage.COMPLETE and career.service.active == Service.MOTH and pressed.get(KEY_2, false):
				shift.stage = Shift.Stage.GAUGE
				job_started = true
		if not home and pressed.get(KEY_X, false) and shift.divert():
			job_started = true
		if job_started:
			board_mode = ""
			sim.cargo_kg = career.cargo_mass()
			save_career()
			return true
		if pressed.get(KEY_J, false):
			board_mode = "jobs"
		elif pressed.get(KEY_X, false):
			if career.kiln.active() and career.kiln.tow.custody != Salvage.Custody.TOWED:
				career.kiln.accepted = false
				flash("Ada will leave the cradle where it is. The job can be resumed.")
				save_career()
			board_mode = "jobs"
		elif pressed.get(KEY_8, false) and career.can_start_kiln():
			career.kiln.start()
			board_mode = ""
			carrier_chart = false
			chart_basin = false
			flash("Kiln Bay accepted. Follow the pilot gate east of Wren’s.")
			save_career()
		return true
	if board_mode == "survey" and board_port() == "Wren’s Grotto":
		if pressed.get(KEY_X, false) or pressed.get(KEY_J, false):
			board_mode = "jobs"
		elif career.can_assign_survey():
			var watch := Survey.Crew.IONA if pressed.get(KEY_3, false) else (Survey.Crew.PLOVER if pressed.get(KEY_4, false) else Survey.Crew.NONE)
			var kind := Survey.Job.SURVEY if career.survey.finished() else Survey.Job.FINALE
			if pressed.get(KEY_8, false) and career.survey.finished():
				kind = Survey.Job.SALVAGE
				watch = Survey.Crew.IONA
			if career.survey.assign(kind, watch, career.clock):
				board_mode = ""
				sim.cargo_kg = career.cargo_mass()
				flash("Outer job accepted. Steer for the pilot gate west of the Kettle.")
				save_career()
		return true
	if board_mode == "escort" and board_port() == "Wren’s Grotto":
		if pressed.get(KEY_X, false) or pressed.get(KEY_J, false):
			board_mode = "jobs"
		elif (pressed.get(KEY_3, false) or pressed.get(KEY_4, false)) and career.can_take_escort():
			var route := Escort.Route.LEE if pressed.get(KEY_3, false) else Escort.Route.OPEN
			career.escort.accept(route, career.survey.finished())
			board_mode = ""
			flash("Last Light accepted. Board Cormorant at Iona’s slip and rally Plover.")
			save_career()
		return true
	if pressed.get(KEY_J, false) and not board_port().is_empty():
		board_mode = "" if board_mode == "jobs" else "jobs"
		if board_mode == "jobs":
			sim.throttle = 0.0
		return true
	if pressed.get(KEY_K, false) and not fleet_port().is_empty():
		board_mode = "" if board_mode == "fleet" else "fleet"
		sim.throttle = 0.0
		return true
	if board_mode == "jobs" and not board_port().is_empty():
		if pressed.get(KEY_O, false):
			board_mode = ""
			return true
		if pressed.get(KEY_ENTER, false) and board_port() == "Wren’s Grotto" and career.leg == Career.Leg.LANTERNS_OFFER:
			var accepted: String = career.act(sim.pos, sim.speed, sim.wet)
			if not accepted.is_empty():
				board_mode = ""
				flash(accepted)
				save_career()
			return true
		if pressed.get(KEY_F, false):
			board_mode = ""
			return false
		if pressed.get(KEY_8, false) and board_port() in ["Wren’s Grotto", "Kiln Bay"] and career.survey.finished():
			board_mode = "kiln"
			return true
		if board_port() == "Wren’s Grotto":
			if pressed.get(KEY_7, false) and career.escort.stores_open:
				board_mode = "survey"
			elif pressed.get(KEY_6, false) and career.passage.delivered_to_wren:
				board_mode = "escort"
			elif pressed.get(KEY_X, false) and career.escort.withdraw():
				flash("Escort called off. Return to Iona at Wren’s.")
				save_career()
			elif pressed.get(KEY_1, false) or pressed.get(KEY_2, false):
				start_charter(Charter.MAIL if pressed.get(KEY_1, false) else Charter.PUMPS)
			elif pressed.get(KEY_3, false) or pressed.get(KEY_4, false):
				var selected := Service.Route.LEE if pressed.get(KEY_3, false) else Service.Route.OPEN
				if career.can_accept_rescue() and career.service.accept(selected):
					flash("Night Watch accepted. Follow your route’s pilot lamp." if career.service.night(career.clock)
						else "Night Watch accepted. Press T here to wait for Iona’s signal.")
					save_career()
			elif pressed.get(KEY_X, false) and career.service.decline():
				flash("Night Watch stood down. You can take the call again.")
				save_career()
			elif pressed.get(KEY_T, false) and rescue_wait_allowed():
				wait_for_rescue()
			elif pressed.get(KEY_5, false) and not career.service.underway() and career.leg == Career.Leg.COMPLETE:
				var result: String = career.act(sim.pos, sim.speed, sim.wet)
				if not result.is_empty():
					flash(result)
					save_career()
		if pressed.get(KEY_V, false):
			var result: String = career.handle_packet(sim.pos, sim.speed, sim.wet)
			if not result.is_empty():
				flash(result)
				save_career()
		return true
	if board_mode == "fleet":
		var port := fleet_port()
		if port.is_empty():
			board_mode = ""
			return false
		if port == "Wren’s Grotto":
			if pressed.get(KEY_3, false) and career.kiln.working(career.clock) and career.service.send_to_kiln(career.clock):
				start_ferry_chart()
			elif career.service.parked_at_wrens() and (pressed.get(KEY_1, false) or pressed.get(KEY_2, false)):
				exchange_at_fleet_berth(Service.WATER if pressed.get(KEY_1, false) else Service.HANGAR)
		elif career.service.parked_at_kiln():
			if pressed.get(KEY_1, false):
				exchange_at_fleet_berth(Service.KILN)
			elif pressed.get(KEY_3, false) or pressed.get(KEY_4, false):
				var berth := Service.WATER if pressed.get(KEY_3, false) else Service.HANGAR
				if career.service.send_to_wrens(berth, career.clock):
					start_ferry_chart()
		return true
	board_mode = ""
	return false

func start_ferry_chart() -> void:
	var landing: String = career.service.transfer_destination()
	chart_kiln = true
	chart_home = landing != Service.KILN
	chart_basin = false
	flash("%s departing in %s · %s in %ds." % [Service.FERRY_CREW, career.service.craft_name(career.service.parked["id"]),
		career.service.berth_name(landing), int(Service.TRANSFER_SECONDS)])
	audio_cues.sound("prop")
	save_career()

func update_board() -> void:
	board_view.visible = not board_mode.is_empty() and not postcard
	if not board_view.visible:
		return
	var service = career.service
	var rows: Array[String] = []
	if board_mode == "fleet":
		var parked: Dictionary = service.parked
		var stored: String = service.craft_name(parked["id"])
		var port := fleet_port()
		rows.append("Active · %s    /    %s · %s" % [
			service.craft_name(service.active), stored, service.berth_name(parked["berth"])])
		if service.transferring():
			rows.append("%s is taking %s to %s · %ds" % [
				Service.FERRY_CREW, stored, service.berth_name(service.transfer_destination()), ceili(service.transfer_remaining(career.clock))])
		if port == "Wren’s Grotto" and service.parked_at_wrens():
			if can_exchange_craft():
				rows.append("1  Store your boat in the water cradle and launch %s" % stored)
				rows.append("2  Store your boat in the cliff hangar and launch %s" % stored)
			if career.kiln.working(career.clock):
				rows.append("3  Send %s with %s to Kiln Bay · %ds" % [stored, Service.FERRY_CREW, int(Service.TRANSFER_SECONDS)])
		elif port == "Kiln Bay" and service.parked_at_kiln():
			if can_exchange_craft():
				rows.append("1  Take %s and leave your current boat in the guest cradle" % stored)
			rows.append("3  Send %s with %s to Wren’s water cradle · %ds" % [stored, Service.FERRY_CREW, int(Service.TRANSFER_SECONDS)])
			rows.append("4  Send %s with %s to Wren’s cliff hangar · %ds" % [stored, Service.FERRY_CREW, int(Service.TRANSFER_SECONDS)])
		if not can_exchange_craft():
			rows.append("Finish your active job before changing boats.")
		var hint := "K or Esc  Close"
		if career.kiln.working(career.clock):
			hint += "    ·    I  Toggle the crossing chart after closing"
		board_view.present(port + " · Fleet", "Each boat keeps its name, berth and steam.", rows, hint)
		return
	if board_mode == "kiln" and career.kiln.working(career.clock):
		var stage: int = career.night_shift.stage
		rows.append(Kiln.approach_report(career.clock))
		rows.append("Ada works the crane. Mara rigs the condenser. Iona stamps the return folio.")
		if stage == Shift.Stage.RECOVERY_OFFER:
			if career.service.active == Service.ALBATROSS:
				rows.append("3  Mara draws the cradle into the lee · 85 scrip")
				rows.append("4  Exposed plume recovery · opt-in · 130 scrip · daylight lull only")
			else:
				rows.append("Bring Albatross for Mara’s condenser tow.")
		elif stage == Shift.Stage.OFFER or stage == Shift.Stage.COMPLETE:
			rows.append("1  From Wren’s: Albatross boiler parts · 480 kg · west lights")
			if stage == Shift.Stage.COMPLETE:
				rows.append("2  From Wren’s: Moth gauge dispatch · 85 kg · Q charts the south shoulder")
				rows.append("3  At Kiln: Albatross workshop tow · 85 scrip · sheltered water")
				rows.append("Covered slip open · H steam and tow · Cormorant loads bulk supplies with F at Wren’s mast")
		elif career.night_shift.active():
			rows.append("Manifest active · F handles the next handoff")
		var hint := "Esc  Close"
		if stage == Shift.Stage.RECOVERY:
			hint += " · X  Ask Mara to bring the loose cradle into the lee"
		board_view.present("Kiln Bay · The Night Shift", "Working port · Peaceful freight", rows, hint)
		return
	if board_mode == "kiln":
		rows.append("Ada’s steam tender Brindle needs its engine back. Fly east to the sheltered caldera mouth.")
		rows.append(Kiln.approach_report(career.clock))
		rows.append("F at the amber cradle grapples it. F again reels. G releases without losing the cradle.")
		rows.append("Tow both hull and cradle into the engine berth below 22 km/h. F hands it over for 155 scrip.")
		var status := "8  Accept peaceful salvage    ·    X  Decline" if career.can_start_kiln() else "Clear your active job to accept"
		if career.kiln.delivered():
			status = "Steam and tow service is open" if career.kiln.working(career.clock) else "Ada is fitting the recovered engine"
		elif career.kiln.active():
			status = "Salvage in progress    ·    X  Stand down once the line is off"
		board_view.present("Kiln Bay · Brindle’s engine", "Peaceful wreck recovery", rows, status + "    ·    J  Back")
		return
	if board_mode == "survey":
		rows.append("Peaceful round trip · Exchange a folio at Far Lantern and log the return at Wren’s.")
		rows.append("3  Assign Iona to the lee lamps · Longer sheltered approach, ready in 32 seconds.")
		rows.append("4  Assign Plover’s launch to the open reach · Shorter approach, crosswind, ready in 19 seconds.")
		rows.append("Z  Handoff below 29 km/h from the marked water. H at the guest berth tops up steam.")
		if career.survey.finished():
			rows.append("8  Drift gauge salvage · Iona marks the floating load in the lee. +75 scrip.")
		var available := "Survey +90 scrip" if career.survey.finished() else "First chart +180 scrip"
		if not career.can_assign_survey():
			available = "Finish active work before assigning a crew"
		board_view.present("Far Lantern", "Outer route · " + available, rows, "X  Decline    ·    J  Back")
		return
	if board_mode == "escort":
		rows.append("Contested work   ·   Corsair signal craft outside Wren’s truce buoys.")
		rows.append("Take Cormorant to Plover’s amber lamp. F rallies the working crew. Keep close enough to screen their crossing.")
		rows.append("3  Accept the north lee   ·   Longer dogleg with mist cover")
		rows.append("4  Accept the open reach   ·   Direct crossing with no cover")
		rows.append("P  One steam whistle to settle the crew. X withdraws to Wren’s. Debrief and repairs at the mast or Iona’s slip.")
		var hint := "X  Decline   ·   J  Back" if career.can_take_escort() else "Escort unavailable: finish other work and berth Cormorant at Wren’s. J  Back."
		board_view.present("Last Light Escort", "One run for Plover   ·   145 scrip on safe return", rows, hint)
		return
	var port := board_port()
	if port == "Wren’s Grotto":
		var rescue_row := "Night Watch   ·   Restore the mast to unlock the rescue call."
		if career.leg == Career.Leg.COMPLETE:
			match service.rescue:
				Service.Rescue.AVAILABLE:
					rescue_row = "Night Watch   ·   Peaceful rescue   ·   +85 scrip
Bellwater mechanic Iona Vale is drifting in a survey punt. Amber signal after dusk; slow water pickup."
					if career.can_accept_rescue():
						rescue_row += "
3  Lee buoys, longer and sheltered   /   4  Open reach, shorter with crosswind"
					else:
						rescue_row += "
Finish your active work before taking the call."
				Service.Rescue.SEARCH:
					rescue_row = "Night Watch   ·   %s route accepted   ·   %s
X  Stand down and retry later" % [
						"Lee" if service.route == Service.Route.LEE else "Open reach",
						"Signal is lit" if service.night(career.clock) else "T  Wait here until dusk"]
				Service.Rescue.ABOARD:
					rescue_row = "Night Watch   ·   Iona aboard. F at the sheltered slip to complete."
				Service.Rescue.HOME:
					rescue_row = "Night Watch   ·   Complete. Iona staffs the east slip; K opens fleet at the berth."
		rows.append(rescue_row)
		var lanterns_status: String = "Mast restored" if career.mast_powered() else career.instruction()
		if career.leg == Career.Leg.LANTERNS_OFFER:
			lanterns_status = "Peaceful · Dusk tide and sea mist · Slow to 43 km/h, grapple with F · Tow or stow and return to Wren’s\nEnter or F  Accept"
		rows.append("Lanterns in the Kettle   ·   " + lanterns_status)
		var available: bool = career.leg == Career.Leg.COMPLETE and not service.underway() and not career.carrying_packet() and not career.survey.active() and not career.escort.underway() and not career.kiln.active() 			and career.charter.may_load(sim.pos, sim.speed, sim.wet, career.clock)
		var mail_status := "Available" if available else ("In transit" if career.charter.accepted == Charter.MAIL else "Unavailable")
		var pump_status := "Needs Albatross" if service.active == Service.MOTH else ("Available" if available else (
			"In transit" if career.charter.accepted == Charter.PUMPS else "Unavailable"))
		rows.append("1  Lampwick mail   ·   Peaceful, sheltered water   ·   260 kg / 94 s / up to 65 scrip   ·   " + mail_status)
		rows.append("2  Crane pumps   ·   Peaceful, exposed ridge   ·   610 kg / 51 s / up to 130 scrip   ·   " + pump_status)
		rows.append("5  Grotto courier   ·   %s" % ("Returned" if career.dispatch_paid else (
			"En route" if career.dispatch_sent else "Uses the lift, +45 scrip on return")))
		if career.passage.delivered_to_wren:
			rows.append("6  Last Light Escort   ·   Contested outside truce   ·   Read briefing%s" % (
				"   /   Recurring" if career.survey.finished() else ("   /   Completed" if career.escort.stage == Escort.Stage.COMPLETE else "")))
		elif service.staffed():
			rows.append("Crown passage   ·   %s   ·   O charts Cormorant" % ("Wren’s berth commissioned" if career.passage.delivered_to_wren else "Report to the Crown trapeze"))
		if career.escort.stores_open:
			rows.append("7  Far Lantern   ·   " + ("Peaceful survey and salvage" if career.survey.finished() else "Peaceful outer survey · Read briefing"))
		if career.survey.finished():
			rows.append("8  Kiln Bay   ·   " + ("Workshop restored" if career.kiln.delivered() else "Peaceful engine recovery"))
	elif port == "Kiln Bay":
		rows.append("Ada’s workshop   ·   " + ("H for steam and tow service" if career.kiln.working(career.clock) else "Boiler service offline"))
		if career.survey.finished():
			rows.append("8  Brindle’s engine   ·   Read briefing")
	elif port == "Far Lantern":
		rows.append("Guest berth   ·   H for steam and tow service")
		rows.append("Chart quay   ·   Z for signed survey handoffs")
		rows.append("Drift gauge salvage is offered from Wren’s.")
	elif port == "Barnacle Jack’s":
		rows.append("The Crown Run   ·   " + career.instruction())
		rows.append("Wren’s posts salvage, rescue and Lampwick charters once the Grotto is restored.")
	else:
		rows.append("Bellwater packet   ·   Peaceful two-leg coastal work   ·   +110 scrip on return")
		var action: String = career.packet_offer(sim.pos, sim.speed, sim.wet)
		rows.append(action if not action.is_empty() else ("Complete" if career.packet == Career.Packet.COMPLETE else "Packet desk opens when you are berthed with the correct load."))
		rows.append("Lampwick charter handoffs still use F at the marked water desk or crane.")
	board_view.present(port + " · Job board", "Weather  " + sky_clock.report_at(career.clock), rows, "J or Esc  Close")

func try_trapeze() -> void:
	var passage = career.passage
	if career.current_tether().custody == Salvage.Custody.TOWED:
		flash("Stow or release the tow before taking the trapeze.")
		return
	var at_mast_slip: bool = (passage.berth == Passage.WREN and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet)) \
		or (passage.berth == Passage.KILN and sim.wet and sim.speed <= 8.0 and career.horizontal_distance(sim.pos, Region.KILN_GUEST_BERTH) < 22.0)
	if passage.owned and at_mast_slip:
		passage.boat_id = career.service.active
		board_mode = ""
		lock_flying_boat()
		audio_cues.sound("mooring")
		flash("Iona hoisted the flying boat aboard. You have the helm.")
		save_career()
		return
	if sim.pos.distance_to(passage.hook_position()) > 42.0:
		flash("Cormorant’s hook is out of range. Use O to chart it.")
		return
	var status: String = passage.capture_status(sim, career.clock)
	if not status.is_empty():
		flash(status)
		return
	if passage.capture(sim, career.service.active, career.clock):
		board_mode = ""
		audio_cues.sound("trapeze")
		lock_flying_boat()
		if passage.moored():
			flash("Trapeze secure. You have the Cormorant’s helm. U casts off.")
		else:
			flash("Flying boat secured underway. You have the Cormorant’s helm.")
		save_career()

func lock_flying_boat() -> void:
	var passage = career.passage
	sim.pos = passage.hook_position()
	sim.yaw = passage.yaw
	sim.pitch = 0.0
	sim.throttle = 0.0
	sim.speed = passage.speed
	sim.vs = passage.heave
	sim.wet = false
	sim.on_step = false

func step_cormorant(dt: float, power: float, vertical: float, turn: float, pressed: Dictionary) -> void:
	var passage = career.passage
	flash_time = maxf(0.0, flash_time - dt)
	if career.tick(dt):
		report_ferry_arrival()
	var wind: Vector3 = sky_clock.wind_at(passage.pos, career.clock)
	var bulk: bool = career.night_shift.stage == Shift.Stage.BULK
	var engine_limit: float = career.escort.engine_limit() * (0.86 if bulk else 1.0)
	passage.tick(dt, power, vertical, turn, wind, Career.BLINK, career.clock, shore.tender_motion, engine_limit)
	advance_escort(dt, pressed, passage.pos, true)
	if passage.impact and contact_notice <= 0.0:
		contact_notice = 1.5
		audio_cues.sound("strain")
		flash("Hull contact. Ease astern with S and climb clear.")
	var returned := false
	if pressed.get(KEY_M, false):
		if mast_target == Passage.WREN:
			mast_target = Passage.CROWN
		elif mast_target == Passage.CROWN and career.night_shift.commissioned():
			mast_target = Passage.KILN
		else:
			mast_target = Passage.WREN
	if pressed.get(KEY_U, false):
		if passage.moored():
			mast_target = Passage.KILN if bulk else (Passage.WREN if passage.berth != Passage.WREN else Passage.CROWN)
			passage.cast_off()
			audio_cues.sound("mooring")
			flash("Cast off. The crew has drawn the nose clear of the mast.")
			save_career()
		else:
			var port: String = passage.nearest_port(career.night_shift.commissioned())
			var status: String = passage.mooring_status(port)
			if status.is_empty() and passage.moor(port):
				audio_cues.sound("mooring")
				var report: String = career.escort_debrief() if port == Passage.WREN else ""
				flash(report if not report.is_empty() else "Made fast at %s. Airship and flying boat secured." % passage.port_name(port))
				save_career()
			else:
				flash(status)
	if pressed.get(KEY_F, false) and passage.moored():
		if passage.berth == Passage.WREN and career.night_shift.stage == Shift.Stage.COMPLETE and career.can_take_night_shift():
			career.night_shift.stage = Shift.Stage.BULK
			mast_target = Passage.KILN
			flash("Bulk supply manifest aboard Cormorant. F hands it over at Kiln’s high mast.")
			save_career()
		elif passage.berth == Passage.KILN and career.night_shift.stage == Shift.Stage.BULK:
			career.night_shift.stage = Shift.Stage.COMPLETE
			career.scrip += 210
			career.routes_flown += 1
			flash("Kiln mast delivery logged. +210 scrip.")
			save_career()
	if pressed.get(KEY_R, false):
		flash("Airship recovery: back off with S or climb. The flying boat remains secured.")
	if pressed.get(KEY_B, false) and passage.berth in [Passage.WREN, Passage.KILN] and career.night_shift.stage != Shift.Stage.BULK:
		passage.release(career.clock)
		sim.pos = Region.KILN_GUEST_BERTH + Vector3(-14, 0, 9) if passage.berth == Passage.KILN else Service.STAFF_SLIP
		sim.yaw = -2.05
		sim.pitch = 0.0
		sim.throttle = 0.0
		sim.speed = 0.0
		sim.vs = 0.0
		sim.wet = true
		audio_cues.sound("mooring")
		flash("Iona lowered your boat. Cormorant is still made fast above the slip.")
		save_career()
		returned = true
	if pressed.get(KEY_L, false) and not returned:
		var status: String = "Keep the flying boat aboard until the bulk manifest is handed over." if bulk else passage.launch_status()
		if status.is_empty():
			var heading: Vector3 = passage.heading()
			sim.pos = passage.hook_position() - heading * 13.0 - Vector3.UP * 1.6
			sim.speed = maxf(33.5, passage.speed + 6.0)
			sim.throttle = 0.63
			sim.yaw = passage.yaw
			sim.pitch = 0.08
			sim.vs = -0.7
			sim.wet = false
			sim.has_flown = true
			passage.release(career.clock)
			audio_cues.sound("trapeze")
			flash("Boat away. The carrier holds course, then heaves to. Y recovers from astern.")
			save_career()
			returned = true
		else:
			flash(status)
	if not returned:
		lock_flying_boat()
	update_world_structures(dt)
	update_conditions()
	update_salvage_view(dt)
	rescue_view.sync(career)
	escort_view.sync(career.escort, passage.pos if not returned else sim.pos, career.clock)
	render_cormorant(dt, not returned)
	if not returned and passage.moored() and career.night_shift.commissioned():
		if passage.berth == Passage.WREN and career.night_shift.stage == Shift.Stage.COMPLETE:
			notice.text += "   ·   F  Load Kiln bulk supplies"
		elif passage.berth == Passage.KILN and career.night_shift.stage == Shift.Stage.BULK:
			notice.text += "   ·   F  Hand over bulk supplies"
	dirty_clock += dt
	if dirty_clock > 8.0:
		save_career()

func render_cormorant(dt: float, piloting: bool) -> void:
	var passage = career.passage
	cormorant.sync(passage, dt)
	plane.position = sim.pos
	plane.rotation = Vector3(sim.pitch, -sim.yaw, 0)
	albatross_model.visible = career.service.active == Service.ALBATROSS
	moth_model.visible = career.service.active == Service.MOTH
	wake.hide()
	guide.hide()
	board_view.hide()
	audio_cues.carrier_sound(not passage.moored(), absf(passage.throttle), 12.0)
	var forward: Vector3 = passage.heading()
	var side := Vector3(-forward.z, 0, forward.x)
	var camera_goal: Vector3 = passage.pos - forward * (24.0 if postcard else 87.0) + side * (132.0 if postcard else 34.0) + Vector3.UP * (31.0 if postcard else 36.0)
	var look_target: Vector3 = passage.pos + forward * 8.0 - Vector3.UP * 6.0
	if not piloting:
		camera_goal = sim.pos - forward * 20.0 + side * 7.0 + Vector3.UP * 6.0
		look_target = sim.pos + forward * 12.0
	cam.position = cam.position.lerp(camera_goal, 1.0 - exp(-dt * 3.7))
	cam.look_at(look_target)
	if not piloting:
		return
	var bulk: bool = career.night_shift.stage == Shift.Stage.BULK
	var destination := Passage.KILN if bulk else mast_target
	var target: Vector3 = passage.port_position(destination)
	var bearing := wrapf(atan2(target.x - passage.pos.x, -(target.z - passage.pos.z)) - passage.yaw, -PI, PI)
	var arrow := "↑" if absf(bearing) < 0.24 else ("→" if bearing > 0.0 else "←")
	var range_m := roundi(Vector2(target.x - passage.pos.x, target.z - passage.pos.z).length())
	var angle_error := absf(rad_to_deg(wrapf(passage.port_heading(destination) - passage.yaw, -PI, PI)))
	control_hint.text = "W/S  Ahead and astern    ↑/↓  Ballast    A/D  Rudder    C  Postcard"
	cue.text = flash_text if flash_time > 0.0 else ("CORMORANT   ·   Kiln bulk supplies aboard" if bulk else "CORMORANT   ·   %s secured on the trapeze" % career.service.craft_name(passage.boat_id))
	hud.text = "%s   ·   %3.0f km/h   ·   %3.0f m   ·   Throttle %+3.0f%%   ·   Climb %+.1f m/s" % [
		"Made fast at " + passage.port_name(passage.berth) if passage.moored() else "Under way",
		passage.speed * 3.6, passage.pos.y, passage.throttle * 100.0, passage.heave]
	if passage.moored():
		notice.text = "U  Cast off"
		if not bulk and passage.berth in [Passage.WREN, Passage.KILN]:
			notice.text += "   ·   B  Lower flying boat"
	else:
		notice.text = "%s %s %dm · Δ height %+.0fm · Δ heading %.0f° · U moor" % [
			arrow, passage.port_name(destination), range_m, target.y - passage.pos.y, angle_error]
		if not bulk:
			notice.text += "   M mast   L launch"

	if career.escort.underway():
		var orders := escort_orders(passage.pos)
		if flash_time <= 0.0:
			cue.text = orders
		if not passage.moored():
			var waypoint: Vector3 = Service.STAFF_SLIP if career.escort.return_pending() else career.escort.sample(career.escort.traveled)
			var course := wrapf(atan2(waypoint.x - passage.pos.x, passage.pos.z - waypoint.z) - passage.yaw, -PI, PI)
			var pointer := "↑" if absf(course) < 0.24 else ("→" if course > 0.0 else "←")
			if career.escort.return_pending():
				notice.text = "%s Wren’s truce · %dm · U moor for debrief   M mast" % [arrow, range_m] if mast_target == Passage.WREN else "M  Set Wren’s mast for debrief"
			else:
				notice.text = "%s Plover %dm   ·   %s" % [pointer, roundi(career.escort.over_water(passage.pos, waypoint)),
					"F rally   X withdraw" if career.escort.stage == Escort.Stage.MUSTER else "P whistle   X withdraw"]

func escort_orders(pilot_pos: Vector3) -> String:
	var run = career.escort
	match run.stage:
		Escort.Stage.MUSTER: return "Last Light · Rally Plover at the amber Kettle mark."
		Escort.Stage.CROSSING:
			var radio_status := "TRUCE · crew safe" if run.truce_seen else "Watch the channel"
			if run.threat_active(pilot_pos):
				var bearing: Vector3 = run.signal_position(career.clock) - pilot_pos
				var heading: Vector3 = career.passage.heading() if career.passage.occupied() else Vector3(sin(sim.yaw), 0, -cos(sim.yaw))
				var side := Vector3(-heading.z, 0.0, heading.x)
				var direction := "astern" if bearing.dot(heading) < -2.0 else ("starboard" if bearing.dot(side) > 0 else "port")
				radio_status = "CORSAIR · " + direction
			var screen := "in cover" if run.covering(pilot_pos, career.clock) else ("close the gap" if run.over_water(pilot_pos, run.sample(run.traveled)) > Escort.WATCH_RANGE else "exposed")
			return "%s  ·  Plover %s  ·  Crew resolve %d%%  ·  Steam whistle %s" % [
				radio_status, screen, roundi((1.0 - run.pressure) * 100.0), "spent" if run.steam_used else "ready"]
		Escort.Stage.SAFE_RETURN: return "Plover cleared the truce marks. Moor at Wren’s to settle the escort."
		Escort.Stage.WITHDRAWAL: return "Escort broken off. Return to Wren’s for Iona’s debrief."
		Escort.Stage.LOST_RETURN: return "Plover has turned away. Make for Wren’s for the crew report and rig check."
	return ""

func advance_escort(dt: float, pressed: Dictionary, pilot_pos: Vector3, aboard: bool) -> void:
	var run = career.escort
	if not run.underway():
		warned_escort = false
		return
	var before: int = run.stage
	if pressed.get(KEY_X, false) and run.withdraw():
		flash("Plover turning away. Return to neutral water at Wren’s.")
	elif aboard and pressed.get(KEY_F, false) and run.rally(pilot_pos, true):
		audio_cues.sound("lamp")
		flash("Plover following. Keep the crew in sight beyond the truce marks.")
	elif aboard and pressed.get(KEY_P, false):
		if run.whistle(pilot_pos, career.clock, true):
			audio_cues.sound("steam_whistle")
			flash("Steam whistle sent. Plover holds course in your cover.")
			save_career()
		else:
			flash("Whistle unavailable. Close on Plover inside the contested reach and check your steam charge.")
	run.tick(dt, career.clock, pilot_pos)
	if run.stage != before:
		if run.stage in [Escort.Stage.SAFE_RETURN, Escort.Stage.LOST_RETURN]:
			audio_cues.sound("lamp" if run.stage == Escort.Stage.SAFE_RETURN else "strain")
			flash(escort_orders(pilot_pos))
		save_career()
	var challenge: bool = run.threat_active(pilot_pos)
	if challenge and not warned_escort:
		audio_cues.sound("escort_call")
	warned_escort = challenge
