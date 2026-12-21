extends RefCounted
## One carrier and one trapeze. When a boat is latched, its existing flight
## snapshot is suspended and all player steering belongs to the airship.
const ID := "cormorant"
const Region = preload("res://game/region.gd")
const KILN := "kiln_high_mast"
const ORLOV := "orlov_high_mast"
const CROWN := "crown_high_mast"
const WREN := "wrens_mooring_mast"
const CROWN_POS := Vector3(15, 86, -651)
const WREN_POS := Vector3(39, 72, -357)
const CROWN_YAW := PI
const WREN_YAW := PI / 2.0
const HOOK_DROP := 29.0
const HOOK_AFT := 12.0
const MAX_SPEED := 29.0
const MAX_HEAVE := 6.0
const KETTLE_MIN_HEIGHT := 70.0
const NORMAL_MIN_HEIGHT := 53.0
const MAX_HEIGHT := 195.0
const STEAM_LIMIT := 44.0

var owned := false
var berth := CROWN
var boat_id := ""
var pos := CROWN_POS
var yaw := CROWN_YAW
var speed := 0.0
var heave := 0.0
var throttle := 0.0
var rig_ready_at := 0.0
var caught_underway := false
var delivered_to_wren := false
var turn_rate := 0.0
var last_drift := Vector3.ZERO
var impact := false
var hove_to := false

func occupied() -> bool:
	return not boat_id.is_empty()

func moored() -> bool:
	return not berth.is_empty()

func heading() -> Vector3:
	return Vector3(sin(yaw), 0, -cos(yaw))

func hook_position() -> Vector3:
	return pos - heading() * HOOK_AFT - Vector3.UP * HOOK_DROP

func port_position(id: String) -> Vector3:
	if id == ORLOV:
		return Region.ORLOV_MAST
	return Region.KILN_MAST if id == KILN else (WREN_POS if id == WREN else CROWN_POS)

func port_heading(id: String) -> float:
	if id == ORLOV:
		return PI * 0.75
	return PI / 2.0 if id == KILN else (WREN_YAW if id == WREN else CROWN_YAW)

func port_name(id: String) -> String:
	if id == ORLOV:
		return "Orlov Crown mast"
	return "Kiln high mast" if id == KILN else ("Wren’s mast" if id == WREN else "Crown high mast")

func nearest_port(kiln_open := false, orlov_open := true) -> String:
	var nearest := WREN if pos.distance_squared_to(WREN_POS) < pos.distance_squared_to(CROWN_POS) else CROWN
	if kiln_open and pos.distance_squared_to(Region.KILN_MAST) < pos.distance_squared_to(port_position(nearest)):
		nearest = KILN
	if orlov_open and pos.distance_squared_to(Region.ORLOV_MAST) < pos.distance_squared_to(port_position(nearest)):
		nearest = ORLOV
	return nearest

func clearance_floor(where: Vector3, kettle: Vector3) -> float:
	var distance := Vector2(where.x - kettle.x, where.z - kettle.z).length()
	return lerpf(KETTLE_MIN_HEIGHT, NORMAL_MIN_HEIGHT, smoothstep(98.0, 152.0, distance))

func capture_status(plane, now: float) -> String:
	if occupied():
		return "The trapeze is occupied."
	if now < rig_ready_at:
		return "Rig cycling. Fly a clean circuit before rejoining."
	if plane.wet:
		return "Air approach only. Climb behind the amber trapeze."
	var relative: Vector3 = plane.pos - hook_position()
	var forward := heading()
	var along := relative.dot(forward)
	var repeatable_height := absf(relative.y) <= 4.3
	var side := absf(relative.dot(Vector3(forward.z, 0, -forward.x)))
	if not repeatable_height or side > 5.6 or along < -11.5 or along > 3.6:
		return "Join from astern. Centre the hook and hold its height."
	if absf(wrapf(plane.yaw - yaw, -PI, PI)) > 0.40:
		return "Match the carrier’s heading."
	var plane_velocity := Vector3(sin(plane.yaw) * plane.speed, plane.vs, -cos(plane.yaw) * plane.speed)
	var closing := (plane_velocity - velocity()).dot(forward)
	if closing < -2.5 or closing > (29.0 if moored() or absf(speed) < 4.0 else 15.0):
		return "Reduce closing speed and try again."
	if absf(plane.vs - heave) > 3.2:
		return "Level out against the rig before hooking."
	return ""

func capture(plane, id: String, now: float) -> bool:
	if not capture_status(plane, now).is_empty():
		return false
	owned = true
	hove_to = false
	boat_id = id
	caught_underway = caught_underway or (not moored() and absf(speed) >= 8.0)
	return true

func launch_status() -> String:
	if not occupied():
		return "No flying boat on the trapeze."
	if moored():
		return "Cast off before launching."
	if speed < 19.0:
		return "Build at least 68 km/h of carrier speed before launch."
	if speed > 27.0 or absf(heave) > 2.0 or absf(turn_rate) > 0.09:
		return "Steady the carrier at 68–97 km/h before launch."
	return ""

func release(now: float) -> void:
	boat_id = ""
	hove_to = false
	rig_ready_at = now + 0.90

func mooring_status(id: String) -> String:
	if id not in [CROWN, WREN, KILN, ORLOV]:
		return "That berth does not take the Cormorant."
	if moored():
		return "Already made fast."
	var offset := pos - port_position(id)
	if Vector2(offset.x, offset.z).length() > 11.5 or absf(offset.y) > 6.0:
		return "Bring the nose into the mast box and match its height."
	if absf(wrapf(yaw - port_heading(id), -PI, PI)) > 0.36:
		return "Line up with the mast’s inbound arrows."
	if absf(speed) > 3.8 or absf(heave) > 1.8:
		return "Ease off. Moor below 14 km/h and hold height."
	return ""

func moor(id: String) -> bool:
	if not occupied() or not mooring_status(id).is_empty():
		return false
	berth = id
	pos = port_position(id)
	yaw = port_heading(id)
	speed = 0.0
	heave = 0.0
	throttle = 0.0
	turn_rate = 0.0
	last_drift = Vector3.ZERO
	if id == WREN and caught_underway:
		delivered_to_wren = true
	return true

func cast_off() -> bool:
	if not occupied() or not moored():
		return false
	# The mast winch clears the nose. Reverse thrust remains available.
	pos -= heading() * 7.5
	berth = ""
	return true

func velocity() -> Vector3:
	return heading() * speed + Vector3.UP * heave + last_drift

func tick(dt: float, power: float, lift: float, turn: float, wind: Vector3,
		kettle: Vector3, now: float, motion_test: Callable, engine_limit := 1.0) -> void:
	impact = false
	if moored():
		return
	var old_yaw := yaw
	if occupied():
		throttle = clampf(throttle + power * dt * 0.22, -0.28, 1.0)
		turn_rate = move_toward(turn_rate, turn * 0.29, dt * 0.24)
		heave = move_toward(heave, lift * MAX_HEAVE, dt * 2.65)
	else:
		# A released carrier runs a steady heading. It does not chase the
		# plane. After clearing the approach it settles onto recovery speed.
		var recovery_power := 0.0 if hove_to or now > rig_ready_at + 34.0 else 0.78
		throttle = move_toward(throttle, recovery_power, dt * 0.18)
		turn_rate = move_toward(turn_rate, 0.0, dt * 0.30)
		heave = move_toward(heave, 0.0, dt * 3.1)
	var ordered_speed := throttle * MAX_SPEED * engine_limit
	speed = move_toward(speed, ordered_speed, dt * (3.35 if absf(ordered_speed) < absf(speed) else 2.9))
	yaw = wrapf(yaw + turn_rate * dt, -PI, PI)
	last_drift = wind * 0.34
	var motion := velocity() * dt
	var next := pos + motion
	next.y = clampf(next.y, clearance_floor(next, kettle), MAX_HEIGHT)
	motion.y = next.y - pos.y
	if is_zero_approx(motion.y) and absf(heave) > 0.01:
		heave = 0.0
	var contact: Dictionary = motion_test.call(pos, motion, yaw, old_yaw)
	if contact.is_empty():
		pos += motion
	else:
		pos += motion * float(contact["fraction"])
		yaw = old_yaw
		heave = 0.0
		speed = 0.0
		throttle = 0.0
		turn_rate = 0.0
		impact = true
		hove_to = true

func record() -> Dictionary:
	return {"owned": owned, "berth": berth, "boat": boat_id, "pos": [pos.x, pos.y, pos.z],
		"yaw": yaw, "speed": speed, "heave": heave, "throttle": throttle, "rig_ready_at": rig_ready_at,
		"turn_rate": turn_rate, "hove_to": hove_to, "caught_underway": caught_underway, "wrens_service": delivered_to_wren}

func restore(data: Dictionary, service, clock: float) -> bool:
	if data.is_empty():
		return true
	for field in ["owned", "caught_underway", "wrens_service", "hove_to"]:
		if typeof(data.get(field)) != TYPE_BOOL:
			return false
	var target: Variant = data.get("berth")
	var pilot_boat: Variant = data.get("boat")
	if target not in ["", CROWN, WREN, KILN, ORLOV] or pilot_boat not in ["", service.active]:
		return false
	if data["owned"] and not service.staffed():
		return false
	if not data["owned"] and (target != CROWN or pilot_boat != "" or data["caught_underway"] or data["wrens_service"]):
		return false
	if data["wrens_service"] and not data["caught_underway"]:
		return false
	var position: Variant = data.get("pos")
	if not position is Array or position.size() != 3:
		return false
	for value in position + [data.get("yaw"), data.get("speed"), data.get("heave"),
			data.get("throttle"), data.get("turn_rate"), data.get("rig_ready_at")]:
		if not (typeof(value) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(value)):
			return false
	if position[1] < NORMAL_MIN_HEIGHT - 0.01 or position[1] > MAX_HEIGHT + 0.01 		or data["speed"] < -MAX_SPEED * 0.28 - 0.01 or data["speed"] > MAX_SPEED + 0.01 		or absf(data["heave"]) > MAX_HEAVE + 0.01 or data["throttle"] < -0.28 or data["throttle"] > 1.0 		or absf(data["turn_rate"]) > 0.30 or data["rig_ready_at"] < 0.0 or data["rig_ready_at"] > clock + 0.91:
		return false
	owned = data["owned"]
	berth = target
	boat_id = pilot_boat
	pos = port_position(berth) if moored() else Vector3(position[0], position[1], position[2])
	yaw = port_heading(berth) if moored() else wrapf(data["yaw"], -PI, PI)
	speed = 0.0 if moored() else data["speed"]
	heave = 0.0 if moored() else data["heave"]
	throttle = 0.0 if moored() else data["throttle"]
	turn_rate = 0.0 if moored() else data["turn_rate"]
	rig_ready_at = data["rig_ready_at"]
	caught_underway = data["caught_underway"]
	delivered_to_wren = data["wrens_service"]
	hove_to = data["hove_to"]
	return true
