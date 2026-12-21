extends RefCounted
## Sim-lite: one continuous position/velocity. Flat water, explicit safety assists.
const WATERLINE := 0.9
var hull_mass := 5400.0
var wing_area := 44.0
var pos := Vector3(0, WATERLINE, 10)
var speed := 0.0
var vs := 0.0
var pitch := 0.0
var yaw := 0.0
var throttle := 0.0
var steam := 1.0
var wet := true
var on_step := false
var has_flown := false
var landed := false
var cargo_kg := 0.0
var distance := 0.0
var touchdown_speed := 0.0
var impact_speed := 0.0
var hard_strike := false

func tick(dt: float, power: float, nose: float, turn: float, boost: bool, wind := Vector3.ZERO, tow_drag := 0.0, query_contact := Callable()) -> void:
	throttle = clampf(throttle + power * dt * 0.65, 0.0, 1.0)
	var firing := boost and steam > 0.02 and throttle > 0.45
	steam = clampf(steam + dt * (-0.26 if firing else 0.075), 0.0, 1.0)
	var target_pitch := nose * (0.31 if not wet else 0.22)
	pitch = move_toward(pitch, target_pitch, dt * 0.75)
	var previous_yaw := yaw
	yaw += turn * dt * (0.20 + 0.48 * clampf(speed / 15.0, 0, 1))
	var weight_factor := hull_mass / (hull_mass + cargo_kg)
	# 44 m² / 5.4 t at sea level; about 37 m/s at CL=1.45.
	var lift := 0.5 * 1.225 * wing_area * speed * speed * clampf(0.72 + pitch * 3.5, 0.05, 1.55)
	var planing := smoothstep(13.0, 26.0, speed)
	var drag := 0.00175 * speed * speed
	if wet:
		drag += lerpf(0.5, 0.10, planing) * speed * 0.28
	speed = clampf(speed + ((6.2 * throttle + (2.8 if firing else 0.0)) * weight_factor - drag - tow_drag - sin(pitch) * 3.0) * dt, 0.0, 72.0)
	on_step = wet and (speed > (16.0 if on_step else 19.0))
	var accel_y := lift / (hull_mass + cargo_kg) - 9.81
	if wet: # Water supports weight without pinning the craft to a plane.
		accel_y += maxf(0, (WATERLINE - pos.y) * 45.0 - vs * 9.0)
	else:
		accel_y -= vs * 0.60
		# Gentle descent limiter for the first-fly experience.
		if vs < -8.0:
			accel_y += (-8.0 - vs) * 2.5
	vs = clampf(vs + accel_y * dt, -13.0, 14.0)
	var velocity := Vector3(sin(yaw) * speed, vs, -cos(yaw) * speed) + wind
	move_through_world(velocity, dt, query_contact, previous_yaw)
	if pos.y < 0.12: # Prevent submergence on an intentionally rough landing.
		pos.y = 0.12
		vs = maxf(vs, 0.0)
	if wet and pos.y > 1.10 and vs > 0.0:
		wet = false
		on_step = false
	if not wet and pos.y > 5.0:
		has_flown = true
	if not wet and pos.y <= WATERLINE and vs < 0.0:
		touchdown_speed = speed
		wet = true
		if has_flown:
			landed = true

func move_through_world(velocity: Vector3, dt: float, query_contact: Callable, previous_yaw: float) -> void:
	var motion := velocity * dt
	var start := pos
	impact_speed = 0.0
	hard_strike = false
	var hit: Dictionary = query_contact.call(pos, motion, yaw, previous_yaw) if query_contact.is_valid() else {}
	if hit.is_empty():
		pos += motion
	else:
		var normal: Vector3 = hit["normal"]
		pos += motion * float(hit["fraction"])
		impact_speed = maxf(0.25, -normal.dot(velocity))
		hard_strike = impact_speed >= 16.0
		var slide := velocity.slide(normal)
		var lateral := Vector2(slide.x, slide.z)
		if hard_strike:
			throttle = 0.0
			pitch = 0.0
			speed = 0.0
			vs = 0.0
		else:
			speed = minf(speed, lateral.length() * 0.76)
			vs = clampf(slide.y, -6.0, 6.0)
			if speed > 0.6:
				yaw = atan2(lateral.x, -lateral.y)
			else:
				yaw = previous_yaw
	distance += Vector2(pos.x - start.x, pos.z - start.z).length()

func snapshot() -> Dictionary:
	return {"pos": [pos.x, pos.y, pos.z], "speed": speed, "vs": vs, "yaw": yaw,
		"pitch": pitch, "throttle": throttle, "steam": steam, "wet": wet,
		"has_flown": has_flown, "landed": landed}

func restore(data: Dictionary) -> bool:
	var p: Variant = data.get("pos")
	if not p is Array or p.size() != 3:
		return false
	var numbers: Array = p.duplicate()
	for field in ["speed", "vs", "yaw", "pitch", "throttle", "steam"]:
		numbers.append(data.get(field))
	for value in numbers:
		if not (typeof(value) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(value)):
			return false
	for field in ["wet","has_flown","landed"]:
		if typeof(data.get(field)) != TYPE_BOOL:
			return false
	pos = Vector3(p[0], p[1], p[2])
	speed = clampf(data["speed"], 0.0, 72.0)
	vs = clampf(data["vs"], -13.0, 14.0)
	yaw = wrapf(data["yaw"], -PI, PI)
	pitch = clampf(data["pitch"], -0.31, 0.31)
	throttle = clampf(data["throttle"], 0.0, 1.0)
	steam = clampf(data["steam"], 0.0, 1.0)
	wet = data["wet"]
	has_flown = data["has_flown"]
	landed = data["landed"]
	return true
