extends Node3D
## Red-Pennant Corsair Rival (Captain Sera's Crimson Skimmer).
## Purely visual (zero physics traps), strictly opt-in on Port Orlov Blockade Runs,
## respects neutral Slipway Truce rings and splashed-down pilots per Articles of the Pennant.

const Palette = preload("res://game/palette.gd")
const Region = preload("res://game/region.gd")

const CRIMSON := Color("#c43430")
const CHECKER_OCHRE := Color("#e5ad48")

var world
var airframe := Node3D.new()
var prop_hubs: Array = []
var flare_node := Node3D.new()
var flare_light := OmniLight3D.new()
var flare_age := 99.0
var corsair_sign: Label3D

var active_encounter := false
var disengaged := false
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var roll := 0.0
var pitch := 0.0
var orbit_ang := 0.0
var pressure_timer := 0.0
var flare_timer := 0.0
var intercept_progress := 0.0
var hailed_spot := false
var hailed_truce := false

func _ready() -> void:
	world = get_parent()
	add_child(airframe)
	prop_hubs = world.make_airframe(airframe, true, false)
	_paint_red_pennant()

	# Crimson-amber warning tracer flare fired across bow
	world.add_child(flare_node)
	var orb := SphereMesh.new()
	orb.radius = 0.55
	orb.height = 1.1
	world.mesh(flare_node, orb, Vector3.ZERO, Color("#ff6a45"), true)
	flare_light.light_color = Color("#ff6a45")
	flare_light.light_energy = 3.4
	flare_light.omni_range = 38.0
	flare_node.add_child(flare_light)
	flare_node.hide()

	corsair_sign = world.place_sign(Vector3.ZERO, "RED-PENNANT · SERA")
	corsair_sign.pixel_size = 0.024
	corsair_sign.modulate = Color("#ff9d82", 0.94)
	corsair_sign.hide()
	hide()

func _paint_red_pennant() -> void:
	for node in airframe.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m == null:
				continue
			if m.resource_name in ["CourierSage", "HandPaintedVermilion"] or mi.name.contains("CourierSage"):
				var dup := m.duplicate() as StandardMaterial3D
				dup.albedo_color = CRIMSON
				mi.set_surface_override_material(s, dup)
			elif m.resource_name == "BoilerCopper":
				var dup2 := m.duplicate() as StandardMaterial3D
				dup2.albedo_color = CHECKER_OCHRE
				mi.set_surface_override_material(s, dup2)
	# Twin sun-faded crimson pennant ribbons trailing the tail fin
	world.box(airframe, Vector3(0.08, 0.28, 1.85), Vector3(-0.35, 1.15, 3.65), CRIMSON, true)
	world.box(airframe, Vector3(0.08, 0.24, 1.55), Vector3(0.35, 1.15, 3.55), CHECKER_OCHRE, true)

func reset_encounter() -> void:
	active_encounter = false
	disengaged = false
	pressure_timer = 0.0
	flare_timer = 0.0
	intercept_progress = 0.0
	hailed_spot = false
	hailed_truce = false
	hide()
	flare_node.hide()
	corsair_sign.hide()

func spawn_for_run(player_pos: Vector3) -> void:
	active_encounter = true
	disengaged = false
	pressure_timer = 0.0
	flare_timer = 1.6
	intercept_progress = 0.0
	hailed_spot = false
	hailed_truce = false
	# Wait outside Port Orlov's SE Slipway Truce ring along the return corridor toward Wren's
	pos = Region.ORLOV_SLIP + Vector3(230.0, 46.0, 210.0)
	if player_pos.distance_to(pos) < 95.0:
		pos = player_pos + Vector3(145.0, 28.0, 115.0)
	vel = Vector3(28.0, 0.0, 24.0)
	yaw = atan2(vel.x, -vel.z)
	show()
	corsair_sign.show()

func threat_live() -> bool:
	return active_encounter and not disengaged

func tick_corsair(dt: float, should_exist: bool, player_pos: Vector3, player_wet: bool, in_truce: bool,
		wingman_intercepting: bool, wingman_pos: Vector3) -> Dictionary:
	# Returns optional event dict: {"event": "spotted"|"truce"|"graze"|"intercepted"}
	var ev := {}
	if not should_exist:
		if active_encounter:
			reset_encounter()
		return ev
	if not active_encounter:
		spawn_for_run(player_pos)

	visible = true
	corsair_sign.visible = not world.postcard
	var goal := pos
	var cruise := 38.0
	var dist_player := pos.distance_to(player_pos)

	if disengaged:
		# Bank away toward open north-west skies after Nell intercepts her
		goal = Region.ORLOV_SLIP + Vector3(-420.0, 88.0, 420.0)
		cruise = 46.0
		corsair_sign.text = "RED-PENNANT · PEELING OFF"
	elif wingman_intercepting and wingman_pos != Vector3.ZERO:
		# Nell is engaging Sera! Dramatic weaving dogfight loop & retreat trigger
		orbit_ang = wrapf(orbit_ang + dt * 1.15, -PI, PI)
		var fight_center := player_pos.lerp(pos, 0.65)
		goal = Vector3(fight_center.x + cos(orbit_ang) * 62.0, maxf(32.0, player_pos.y + 16.0), fight_center.z + sin(orbit_ang) * 62.0)
		cruise = 42.0
		corsair_sign.text = "RED-PENNANT · ENGAGED BY NELL"
		if wingman_pos.distance_to(pos) < 120.0:
			intercept_progress += dt
		else:
			intercept_progress += dt * 0.55
		if intercept_progress >= 3.2:
			disengaged = true
			ev = {"event": "intercepted"}
	elif in_truce or player_wet:
		# Respect neutral Slipway Truce rings and never shoot pilots in the water!
		orbit_ang = wrapf(orbit_ang + dt * 0.45, -PI, PI)
		var standoff := Region.ORLOV_SLIP.lerp(Vector3(106.0, 0.9, -343.0), 0.35)
		goal = Vector3(standoff.x + cos(orbit_ang) * 125.0, 56.0, standoff.z + sin(orbit_ang) * 125.0)
		cruise = 32.0
		pressure_timer = maxf(0.0, pressure_timer - dt * 2.0)
		corsair_sign.text = "RED-PENNANT · HOLDING OUTSIDE TRUCE"
		if hailed_spot and not hailed_truce and in_truce:
			hailed_truce = true
			ev = {"event": "truce"}
	else:
		# Airborne outside truce buoys: close in on player's quarter with telegraphed warning flares
		corsair_sign.text = "RED-PENNANT · SERA"
		if not hailed_spot and dist_player < 290.0:
			hailed_spot = true
			ev = {"event": "spotted"}
		var offset := Vector3(cos(orbit_ang) * 32.0, 8.0, sin(orbit_ang) * 32.0)
		orbit_ang = wrapf(orbit_ang + dt * 0.72, -PI, PI)
		goal = player_pos + offset
		goal.y = maxf(18.0, goal.y)
		cruise = 41.0
		if dist_player < 82.0:
			flare_timer -= dt
			if flare_timer <= 0.0:
				flare_timer = 2.6
				flare_age = 0.0
				flare_node.position = pos.lerp(player_pos, 0.45) + Vector3.UP * 2.0
				flare_node.show()
				world.audio_cues.sound("flare_pop", 1.18)
		if dist_player < 58.0:
			pressure_timer += dt
			if pressure_timer >= 4.5:
				pressure_timer = 0.0
				ev = {"event": "graze"}
		else:
			pressure_timer = maxf(0.0, pressure_timer - dt)

	var to_goal := goal - pos
	var desired_vel := to_goal.normalized() * clampf(to_goal.length() * 1.3, 24.0, maxf(46.0, cruise)) if to_goal.length() > 1.0 else vel
	vel = vel.lerp(desired_vel, 1.0 - exp(-dt * 2.4))
	pos += vel * dt
	pos.y = maxf(14.0, pos.y)

	var flat_speed := Vector2(vel.x, vel.z).length()
	var target_yaw := atan2(vel.x, -vel.z) if flat_speed > 1.5 else yaw
	var yaw_err := wrapf(target_yaw - yaw, -PI, PI)
	yaw = wrapf(yaw + yaw_err * (1.0 - exp(-dt * 4.5)), -PI, PI)
	roll = lerpf(roll, clampf(-yaw_err * 1.45, -0.68, 0.68), 1.0 - exp(-dt * 4.5))
	pitch = lerpf(pitch, clampf(vel.y / maxf(24.0, flat_speed), -0.28, 0.28), 1.0 - exp(-dt * 4.0))

	position = pos
	rotation = Vector3(pitch, -yaw, roll)
	for screw in prop_hubs:
		screw.rotation.z += dt * 52.0

	if flare_node.visible:
		flare_age += dt
		flare_node.position += Vector3(0.0, -2.5, 0.0) * dt
		flare_light.light_energy = 3.4 * clampf(1.0 - flare_age / 2.2, 0.0, 1.0)
		if flare_age >= 2.2:
			flare_node.hide()

	corsair_sign.position = pos + Vector3.UP * 5.2
	return ev
