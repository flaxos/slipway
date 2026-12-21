extends Node3D
## Active 3D Wingman (Nell flying your parked second hero flying boat).
## Supports FORM_ECHELON, COVER_SALVAGE (with glowing flares), and RTB_GROTTO.

const Palette = preload("res://game/palette.gd")
const Service = preload("res://game/grotto_service.gd")

enum Mode { INACTIVE, ECHELON, COVER, INTERCEPT, RTB }

var world
var mode: int = Mode.INACTIVE
var craft_id := ""
var origin_berth := ""
var models := {}
var prop_hubs := {}
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var roll := 0.0
var pitch := 0.0
var orbit_angle := 0.0
var rtb_timer := 0.0
var flare_timer := 0.0
var flare_node := Node3D.new()
var flare_light := OmniLight3D.new()
var flare_age := 99.0
var wing_sign: Label3D

func _ready() -> void:
	world = get_parent()
	for id in [Service.ALBATROSS, Service.MOTH]:
		var holder := Node3D.new()
		holder.visible = false
		add_child(holder)
		prop_hubs[id] = world.make_airframe(holder, id == Service.MOTH, false)
		models[id] = holder

	# Glowing amber illumination flare with silk parachute & halo dropped during COVER_SALVAGE
	world.add_child(flare_node)
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.62
	core_mesh.height = 1.24
	world.mesh(flare_node, core_mesh, Vector3.ZERO, Palette.LANTERN, true)
	var chute := CylinderMesh.new()
	chute.top_radius = 0.35
	chute.bottom_radius = 1.65
	chute.height = 0.95
	chute.radial_segments = 10
	world.mesh(flare_node, chute, Vector3(0, 2.35, 0), Palette.SAIL)
	world.barrel(flare_node, 0.04, 0.04, 1.8, Vector3(0, 1.25, 0), Palette.INK, 5)
	var halo_grad := Gradient.new()
	halo_grad.set_offset(0, 0.0)
	halo_grad.set_color(0, Color(1.0, 0.86, 0.45, 0.82))
	halo_grad.add_point(0.45, Color(1.0, 0.72, 0.28, 0.32))
	halo_grad.set_offset(1, 1.0)
	halo_grad.set_color(1, Color(1.0, 0.65, 0.2, 0.0))
	var halo_tex := GradientTexture2D.new()
	halo_tex.width = 48
	halo_tex.height = 48
	halo_tex.fill = GradientTexture2D.FILL_RADIAL
	halo_tex.fill_from = Vector2(0.5, 0.5)
	halo_tex.fill_to = Vector2(1.0, 0.5)
	halo_tex.gradient = halo_grad
	var halo := Sprite3D.new()
	halo.texture = halo_tex
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.pixel_size = 0.14
	flare_node.add_child(halo)
	flare_light.light_color = Palette.LANTERN
	flare_light.light_energy = 4.2
	flare_light.omni_range = 52.0
	flare_node.add_child(flare_light)
	flare_node.hide()

	wing_sign = world.place_sign(Vector3.ZERO, "NELL · WINGMAN")
	wing_sign.pixel_size = 0.022
	wing_sign.hide()
	hide()

func active() -> bool:
	return mode != Mode.INACTIVE

func mode_label() -> String:
	match mode:
		Mode.ECHELON: return "Echelon"
		Mode.COVER: return "Cover"
		Mode.INTERCEPT: return "Intercept"
		Mode.RTB: return "RTB"
	return "Idle"

func launch(parked_id: String, berth: String, player_pos: Vector3, player_yaw: float) -> void:
	craft_id = parked_id
	origin_berth = berth
	mode = Mode.ECHELON
	var fwd := Vector3(sin(player_yaw), 0.0, -cos(player_yaw))
	var right := Vector3(cos(player_yaw), 0.0, sin(player_yaw))
	pos = Vector3(player_pos.x, maxf(16.0, player_pos.y + 4.0), player_pos.z) + right * 20.0 - fwd * 10.0
	vel = fwd * 30.0
	yaw = player_yaw
	roll = 0.0
	pitch = 0.0
	orbit_angle = 0.0
	rtb_timer = 0.0
	flare_timer = 1.0
	for id in models:
		models[id].visible = (id == craft_id)
	show()
	wing_sign.show()

func cycle_mode(corsair_active := false) -> int:
	match mode:
		Mode.ECHELON:
			mode = Mode.INTERCEPT if corsair_active else Mode.COVER
			flare_timer = 0.4
		Mode.COVER:
			mode = Mode.INTERCEPT if corsair_active else Mode.RTB
			if mode == Mode.RTB:
				rtb_timer = 5.5
			else:
				flare_timer = 0.35
		Mode.INTERCEPT:
			mode = Mode.RTB
			rtb_timer = 5.5
		Mode.RTB:
			mode = Mode.ECHELON
	return mode

func dock_immediately() -> void:
	mode = Mode.INACTIVE
	craft_id = ""
	origin_berth = ""
	rtb_timer = 0.0
	hide()
	flare_node.hide()
	wing_sign.hide()

func tick_wingman(dt: float, player_pos: Vector3, player_yaw: float, player_speed: float, player_wet: bool, cover_center: Vector3, home_pos: Vector3, corsair_pos := Vector3.ZERO) -> bool:
	# Returns true on the tick RTB finishes docking back at home berth.
	if not active():
		visible = false
		wing_sign.visible = false
		return false
	visible = true
	wing_sign.visible = not world.postcard
	for id in models:
		models[id].visible = (id == craft_id)
	if mode == Mode.INTERCEPT and corsair_pos == Vector3.ZERO:
		mode = Mode.ECHELON

	var goal := pos
	var cruise := maxf(30.0, player_speed + 4.0)
	if mode == Mode.ECHELON:
		var fwd := Vector3(sin(player_yaw), 0.0, -cos(player_yaw))
		var right := Vector3(cos(player_yaw), 0.0, sin(player_yaw))
		if player_wet and player_speed < 14.0:
			# Lazy protective figure-orbit overhead while player is afloat at low speed
			orbit_angle = wrapf(orbit_angle + dt * 0.48, -PI, PI)
			goal = Vector3(player_pos.x + cos(orbit_angle) * 46.0, 22.0, player_pos.z + sin(orbit_angle) * 46.0)
			cruise = 30.0
		else:
			goal = Vector3(player_pos.x, maxf(13.0, player_pos.y + 2.6), player_pos.z) + right * 16.5 + fwd * 4.5
	elif mode == Mode.COVER:
		orbit_angle = wrapf(orbit_angle + dt * 0.62, -PI, PI)
		var center := cover_center if cover_center != Vector3.ZERO else player_pos
		goal = Vector3(center.x + cos(orbit_angle) * 38.0, maxf(21.0, center.y + 18.5), center.z + sin(orbit_angle) * 38.0)
		cruise = 32.0
		flare_timer -= dt
		if flare_timer <= 0.0:
			flare_timer = 4.6
			flare_age = 0.0
			flare_node.position = pos - Vector3.UP * 1.5
			flare_node.show()
			world.audio_cues.sound("flare_pop")
	elif mode == Mode.INTERCEPT:
		orbit_ang_or_chase(dt, corsair_pos)
		goal = corsair_pos + Vector3(cos(orbit_angle) * 26.0, 5.5, sin(orbit_angle) * 26.0)
		cruise = 46.0
		flare_timer -= dt
		if flare_timer <= 0.0:
			flare_timer = 2.4
			flare_age = 0.0
			flare_node.position = pos - Vector3.UP * 1.2
			flare_node.show()
			world.audio_cues.sound("flare_pop", 1.12)
	elif mode == Mode.RTB:
		goal = home_pos + Vector3.UP * 36.0
		cruise = 42.0
		rtb_timer -= dt
		if rtb_timer <= 0.0 or (rtb_timer <= 4.3 and pos.distance_to(home_pos) < 42.0):
			dock_immediately()
			return true

	# Smooth arcade flight steering
	var to_goal := goal - pos
	var desired_vel := to_goal.normalized() * clampf(to_goal.length() * 1.35, 22.0, maxf(48.0, cruise)) if to_goal.length() > 1.0 else vel
	vel = vel.lerp(desired_vel, 1.0 - exp(-dt * 2.6))
	pos += vel * dt
	pos.y = maxf(9.0, pos.y)

	var flat_speed := Vector2(vel.x, vel.z).length()
	var target_yaw := atan2(vel.x, -vel.z) if flat_speed > 1.5 else yaw
	var yaw_err := wrapf(target_yaw - yaw, -PI, PI)
	yaw = wrapf(yaw + yaw_err * (1.0 - exp(-dt * 4.2)), -PI, PI)
	var target_roll := clampf(-yaw_err * 1.35, -0.58, 0.58)
	roll = lerpf(roll, target_roll, 1.0 - exp(-dt * 4.5))
	var target_pitch := clampf(vel.y / maxf(24.0, flat_speed), -0.26, 0.28)
	pitch = lerpf(pitch, target_pitch, 1.0 - exp(-dt * 4.0))

	position = pos
	rotation = Vector3(pitch, -yaw, roll)
	if prop_hubs.has(craft_id):
		for screw in prop_hubs[craft_id]:
			screw.rotation.z += dt * 44.0

	# Illumination flare gently parachutes toward the water
	if flare_node.visible:
		flare_age += dt
		flare_node.position.y = maxf(2.2, flare_node.position.y - dt * 4.8)
		var fade := clampf(1.0 - flare_age / 4.2, 0.0, 1.0)
		flare_light.light_energy = 3.2 * fade
		if flare_age >= 4.2:
			flare_node.hide()

	wing_sign.position = pos + Vector3.UP * 5.2
	wing_sign.text = "NELL · %s" % mode_label().to_upper()
	return false

func orbit_ang_or_chase(dt: float, _target: Vector3) -> void:
	orbit_angle = wrapf(orbit_angle + dt * 1.35, -PI, PI)
