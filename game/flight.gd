extends RefCounted
## Sim-lite: one continuous position/velocity. Flat waterline datum with expressive
## banking, step-planing transition feel, and landing-quality grading.
const WATERLINE := 0.9
var hull_mass := 5400.0
var wing_area := 44.0
var pos := Vector3(0, WATERLINE, 10)
var speed := 0.0
var vs := 0.0
var pitch := 0.0
var yaw := 0.0
var roll := 0.0
var throttle := 0.0
var steam := 1.0
var wet := true
var on_deck := false
var on_step := false
var silent_glide := false
var has_flown := false
var landed := false
var cargo_kg := 0.0
var distance := 0.0
var touchdown_speed := 0.0
var touchdown_vs := 0.0
var landing_grade := ""
var just_stepped := false
var just_splashed := false
var throttle_rate := 0.0
var pitch_rate := 0.0
var dive_ratio := 0.0
var step_pop := 0.0
var plow_pitch := 0.0
var impact_speed := 0.0
var hard_strike := false
var thrust_scale := 1.0
var water_drag_scale := 1.0
var step_enter_speed := 19.0
var step_exit_speed := 16.0
var max_speed := 72.0
var smooth_vs_limit := 3.8
var outfit_mass_kg := 0.0
var green_boost_scale := 1.0
var turn_scale := 1.0

func apply_tuning(t: Dictionary) -> void:
	thrust_scale = float(t.get("thrust_scale", 1.0))
	water_drag_scale = float(t.get("water_drag_scale", 1.0))
	step_enter_speed = float(t.get("step_enter_speed", 19.0))
	step_exit_speed = float(t.get("step_exit_speed", 16.0))
	max_speed = float(t.get("max_speed", 72.0))
	smooth_vs_limit = float(t.get("smooth_vs_limit", 3.8))
	outfit_mass_kg = float(t.get("outfit_mass_kg", 0.0))
	green_boost_scale = float(t.get("green_boost_scale", 1.0))
	turn_scale = float(t.get("turn_scale", 1.0))

func tick(dt: float, power: float, nose: float, turn: float, boost: bool, wind := Vector3.ZERO, tow_drag := 0.0, query_contact := Callable(), runway_y := -1000.0) -> void:
	var was_on_step := on_step
	just_stepped = false
	just_splashed = false
	landing_grade = ""
	step_pop = maxf(0.0, step_pop - dt)
	var has_runway := runway_y > WATERLINE + 2.0 and pos.y >= runway_y - 2.6
	var deck_plane := runway_y + 1.05
	if on_deck and not has_runway:
		on_deck = false
	var grounded := wet or on_deck
	var prev_thr := throttle
	throttle = clampf(throttle + power * dt * 0.65, 0.0, 1.0)
	throttle_rate = (throttle - prev_thr) / maxf(dt, 0.001)
	# Boost meter removed (Lifelines UAT): the only extra push is Green-Throttle's
	# emerald overdrive, which burns while the throttle is held wide open.
	var overdrive := green_boost_scale > 1.01 and throttle >= 0.97
	steam = 1.0  # legacy save field; no longer a gameplay resource
	var prev_pitch := pitch
	var target_pitch := nose * (0.31 if (not grounded or (on_deck and speed > 22.0)) else 0.22)
	pitch = move_toward(pitch, target_pitch, dt * 0.75)
	pitch_rate = (pitch - prev_pitch) / maxf(dt, 0.001)
	var previous_yaw := yaw
	# Differential-prop water-rudder pivot authority at low taxi speed (< 10 m/s) so flying boats
	# can turn cleanly inside tight coves (Wren's, Kiln, Orlov, First Light) without scraping quays.
	var yaw_rate := (0.68 - 0.16 * clampf(speed / 10.0, 0.0, 1.0)) if (wet and speed < 10.0) else (0.20 + 0.48 * clampf(speed / 15.0, 0.0, 1.0))
	yaw += turn * turn_scale * dt * yaw_rate
	# Expressive aircraft bank in flight (up to ~33 deg) and subtle outward heel on water (level on runway).
	var speed_authority := clampf(speed / 22.0, 0.0, 1.0)
	var target_roll := 0.0 if on_deck else ((-turn * 0.58 * speed_authority) if not wet else (turn * 0.11 * clampf(speed / 16.0, 0.0, 1.0)))
	var roll_rate := 4.4 if absf(turn) > 0.05 else 3.2
	roll = lerpf(roll, target_roll, 1.0 - exp(-dt * roll_rate))
	var total_mass := hull_mass + cargo_kg + outfit_mass_kg
	var weight_factor := hull_mass / total_mass
	# 44 m² / 5.4 t at sea level; about 37 m/s at CL=1.45.
	silent_glide = (not wet) and (not on_deck) and (throttle < 0.05) and (speed >= 16.0) and (pitch >= -0.08)
	var lift := 0.5 * 1.225 * wing_area * speed * speed * clampf(0.72 + pitch * 3.5, 0.05, 1.55) * (1.16 if silent_glide else 1.0)
	var planing := smoothstep(step_enter_speed - 6.0, step_enter_speed + 7.0, speed)
	var drag := 0.00175 * speed * speed * (0.65 if silent_glide else 1.0)
	if wet:
		drag += lerpf(0.5, 0.10, planing) * speed * 0.28 * water_drag_scale
	elif on_deck:
		# Smooth STOL runway roll + firm wheel/skid braking when throttle is cut
		drag += (0.62 * speed + 3.2) if throttle < 0.08 else (0.014 * speed)
	var boost_mult := green_boost_scale if overdrive else 1.0
	var runway_accel := 1.75 if (on_deck and throttle > 0.45) else (1.26 if (wet and throttle > 0.85) else 1.0)
	speed = clampf(speed + ((6.2 * thrust_scale * runway_accel * throttle) * boost_mult * weight_factor - drag - tow_drag - sin(pitch) * 3.0) * dt, 0.0, max_speed * (1.08 if overdrive else 1.0))
	on_step = wet and (speed > (step_exit_speed if on_step else step_enter_speed))
	if on_step and not was_on_step and wet:
		just_stepped = true
		step_pop = 0.65
	# Bow rides slightly nose-high while plowing water, then settles cleanly onto the step.
	var plow_target := 0.0
	if wet:
		var hump := smoothstep(3.0, 14.0, speed) * (1.0 - smoothstep(15.5, 22.0, speed))
		plow_target = hump * 0.095 + (0.025 if on_step else 0.0)
	plow_pitch = lerpf(plow_pitch, plow_target, 1.0 - exp(-dt * 5.0))
	var accel_y := lift / total_mass - 9.81
	if wet: # Water supports weight without pinning the craft to a plane.
		accel_y += maxf(0, (WATERLINE - pos.y) * 45.0 - vs * 9.0)
	elif on_deck:
		accel_y += maxf(0.0, (deck_plane - pos.y) * 45.0 - vs * 9.0)
	else:
		accel_y -= vs * 0.60
		# Gentle descent limiter for the first-fly experience.
		if vs < -8.0:
			accel_y += (-8.0 - vs) * 2.5
	vs = clampf(vs + accel_y * dt, -13.0, 14.0)
	# Submerged hull & wingtip floats resist ~92% of airborne windage when floating/taxiing on water.
	var wind_drift := Vector3.ZERO if on_deck else (wind * 0.08 if wet else wind)
	var velocity := Vector3(sin(yaw) * speed, vs, -cos(yaw) * speed) + wind_drift
	move_through_world(velocity, dt, query_contact, previous_yaw, has_runway, runway_y)
	if pos.y < 0.12: # Prevent submergence on an intentionally rough landing.
		pos.y = 0.12
		vs = maxf(vs, 0.0)
	if on_deck and pos.y < deck_plane - 0.12:
		pos.y = deck_plane - 0.12
		vs = maxf(vs, 0.0)
	if wet and pos.y > 1.10 and vs > 0.0:
		wet = false
		on_step = false
	if on_deck and pos.y > deck_plane + 0.22 and vs > 0.0:
		on_deck = false
	if not wet and not on_deck and pos.y > 5.0:
		has_flown = true
	if not wet and not on_deck and has_runway and pos.y <= deck_plane + 0.45 and vs < 0.0:
		touchdown_speed = speed
		touchdown_vs = absf(vs)
		pos.y = deck_plane
		vs = 0.0
		on_deck = true
		if has_flown:
			landed = true
			if touchdown_vs <= smooth_vs_limit and touchdown_speed <= 42.0:
				landing_grade = "Smooth runway touchdown"
			elif touchdown_vs <= 6.2 and touchdown_speed <= 50.0:
				landing_grade = "Clean runway landing"
			else:
				landing_grade = "Firm runway touchdown"
	if not wet and not on_deck and pos.y <= WATERLINE and vs < 0.0:
		just_splashed = true
		touchdown_speed = speed
		touchdown_vs = absf(vs)
		wet = true
		if has_flown:
			landed = true
			if touchdown_vs <= smooth_vs_limit and touchdown_speed <= 40.0:
				landing_grade = "Smooth splashdown"
			elif touchdown_vs <= 6.2 and touchdown_speed <= 48.0:
				landing_grade = "Clean landing"
			else:
				landing_grade = "Heavy splashdown"
	dive_ratio = clampf((-vs - 1.5) / 9.5, 0.0, 1.0) if (not wet and not on_deck) else 0.0

func move_through_world(velocity: Vector3, dt: float, query_contact: Callable, previous_yaw: float, has_runway := false, runway_y := -1000.0) -> void:
	var motion := velocity * dt
	var start := pos
	impact_speed = 0.0
	hard_strike = false
	var hit: Dictionary = query_contact.call(pos, motion, yaw, previous_yaw) if query_contact.is_valid() else {}
	if not hit.is_empty() and has_runway and pos.y >= runway_y - 0.5 and float((hit["normal"] as Vector3).y) > 0.72:
		# Flat upward support from a mesa/airfield slab beneath an active runway_y deck is landing gear
		# support handled cleanly by deck_plane, NOT a cliff strike! Side walls/hangars (normal.y <= 0.72) still collide.
		hit = {}
	if hit.is_empty():
		pos += motion
	else:
		var normal: Vector3 = hit["normal"]
		var frac := float(hit["fraction"])
		pos += motion * frac
		# On wet shoreline grounding (sloped beach/shoal), horizontalize the contact normal so
		# head-on beaching arrests forward speed cleanly instead of ski-jumping upward off the sand!
		var beach_grounding := wet and pos.y <= 1.65 and normal.y > 0.45
		var eff_normal := normal
		if beach_grounding:
			var h_n := Vector3(normal.x, 0.0, normal.z)
			if h_n.length_squared() > 0.0004:
				eff_normal = h_n.normalized()
			else:
				var h_v := Vector3(velocity.x, 0.0, velocity.z)
				eff_normal = -h_v.normalized() if h_v.length_squared() > 0.0004 else Vector3.FORWARD
		if frac <= 0.001:
			var push := Vector3(eff_normal.x, 0.0 if wet else eff_normal.y, eff_normal.z)
			if push.length_squared() > 0.0001:
				pos += push.normalized() * 0.06
		impact_speed = maxf(0.25, -eff_normal.dot(velocity))
		hard_strike = impact_speed >= 16.0
		var slide := velocity.slide(eff_normal)
		var lateral := Vector2(slide.x, slide.z)
		if hard_strike:
			throttle = 0.0
			pitch = 0.0
			roll = 0.0
			speed = 0.0
			vs = 0.0
		elif beach_grounding:
			speed = minf(speed, lateral.length() * 0.45)
			vs = minf(vs, 0.0)
			if speed > 1.2:
				yaw = atan2(lateral.x, -lateral.y)
			else:
				yaw = previous_yaw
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
		"pitch": pitch, "throttle": throttle, "steam": steam, "wet": wet, "on_deck": on_deck,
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
	if data.has("on_deck") and typeof(data.get("on_deck")) != TYPE_BOOL:
		return false
	pos = Vector3(p[0], p[1], p[2])
	speed = clampf(data["speed"], 0.0, maxf(max_speed, 99.0))
	vs = clampf(data["vs"], -13.0, 14.0)
	yaw = wrapf(data["yaw"], -PI, PI)
	pitch = clampf(data["pitch"], -0.31, 0.31)
	roll = 0.0
	plow_pitch = 0.0
	step_pop = 0.0
	throttle = clampf(data["throttle"], 0.0, 1.0)
	steam = clampf(data["steam"], 0.0, 1.0)
	wet = data["wet"]
	on_deck = bool(data.get("on_deck", false))
	has_flown = data["has_flown"]
	landed = data["landed"]
	return true
