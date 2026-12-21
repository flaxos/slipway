extends RefCounted
## A story-specific arcade encounter. Pressure represents the crew losing
## confidence in the crossing. There are no weapons or damage projectiles.
enum Stage { AVAILABLE, MUSTER, CROSSING, SAFE_RETURN, WITHDRAWAL, LOST_RETURN, RETREATED, LOST, COMPLETE }
enum Route { NONE, LEE, OPEN }
const PAY := 145
const MUSTER_POINT := Vector3(-106, 0.9, -353)
const SAFE_PIER := Vector3(49, 0.9, -329)
const LEE_WAY := [MUSTER_POINT, Vector3(-78, 0.9, -386), Vector3(-42, 0.9, -391), Vector3(3, 0.9, -365), SAFE_PIER]
const OPEN_WAY := [MUSTER_POINT, Vector3(-57, 0.9, -348), Vector3(0, 0.9, -343), SAFE_PIER]
const WATCH_RANGE := 94.0
const COVER_RANGE := 52.0
const WHISTLE_SECONDS := 6.5
const TRUCE_X := -7.0

var stage := Stage.AVAILABLE
var route := Route.NONE
var traveled := 0.0
var pressure := 0.0
var steam_used := false
var whistle_until := 0.0
var strain := false
var truce_seen := false
var stores_open := false

func underway() -> bool:
	return stage in [Stage.MUSTER, Stage.CROSSING, Stage.SAFE_RETURN, Stage.WITHDRAWAL, Stage.LOST_RETURN]

func return_pending() -> bool:
	return stage in [Stage.SAFE_RETURN, Stage.WITHDRAWAL, Stage.LOST_RETURN]

func can_accept(recurring := false) -> bool:
	return stage in [Stage.AVAILABLE, Stage.RETREATED, Stage.LOST] or (recurring and stage == Stage.COMPLETE)

func accept(which: int, recurring := false) -> bool:
	if not can_accept(recurring) or which not in [Route.LEE, Route.OPEN]:
		return false
	stage = Stage.MUSTER
	route = which
	traveled = 0.0
	pressure = 0.0
	steam_used = false
	whistle_until = 0.0
	strain = false
	truce_seen = false
	return true

func routes() -> Array:
	return LEE_WAY if route == Route.LEE else OPEN_WAY

func route_length() -> float:
	var marks := routes()
	var length := 0.0
	for i in range(1, marks.size()):
		length += marks[i - 1].distance_to(marks[i])
	return length

func sample(distance: float) -> Vector3:
	var marks := routes()
	var remaining := maxf(distance, 0.0)
	for i in range(1, marks.size()):
		var segment: float = marks[i - 1].distance_to(marks[i])
		if remaining <= segment:
			return marks[i - 1].lerp(marks[i], remaining / segment)
		remaining -= segment
	return marks.back()

func over_water(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func is_truce(point: Vector3) -> bool:
	return point.x >= TRUCE_X and point.z >= -405.0 and point.z <= -288.0

func is_contested(point: Vector3) -> bool:
	return point.x < TRUCE_X and point.x >= -168.0 and point.z >= -413.0 and point.z <= -318.0

func rally(at: Vector3, piloting: bool) -> bool:
	if stage != Stage.MUSTER or not piloting or over_water(at, MUSTER_POINT) > 47.0:
		return false
	stage = Stage.CROSSING
	return true

func covering(point: Vector3, now: float) -> bool:
	var courier := sample(traveled)
	if over_water(point, courier) > WATCH_RANGE:
		return false
	var in_lee := route == Route.LEE and courier.z < -375.0
	return over_water(point, courier) <= COVER_RANGE or in_lee or (steam_used and now < whistle_until)

func threat_active(point: Vector3) -> bool:
	return stage == Stage.CROSSING and traveled >= 13.0 and is_contested(sample(traveled)) and is_contested(point)

func signal_position(clock: float) -> Vector3:
	var water := sample(traveled)
	var x_offset := -15.0 - 11.0 * cos(clock * 0.56)
	return Vector3(minf(TRUCE_X - 15.0, water.x + x_offset),
		53.6 + sin(clock * 0.93) * 3.4,
		clampf(water.z - 22.0 + sin(clock * 0.57) * 11.1, -412.5, -318.5))

func whistle(at: Vector3, now: float, aboard: bool) -> bool:
	if not aboard or not threat_active(at) or steam_used or over_water(at, sample(traveled)) > WATCH_RANGE:
		return false
	steam_used = true
	whistle_until = now + WHISTLE_SECONDS
	pressure = maxf(0.0, pressure - 0.3)
	return true

func withdraw() -> bool:
	if stage not in [Stage.MUSTER, Stage.CROSSING]:
		return false
	strain = pressure >= 0.50
	stage = Stage.WITHDRAWAL
	return true

func engine_limit() -> float:
	return 0.73 if strain else 1.0

func tick(dt: float, clock: float, pilot_pos: Vector3) -> void:
	if stage in [Stage.WITHDRAWAL, Stage.LOST_RETURN]:
		traveled = maxf(0.0, traveled - dt * 7.0)
		return
	if stage != Stage.CROSSING:
		return
	var courier := sample(traveled)
	if over_water(pilot_pos, courier) <= WATCH_RANGE:
		var pace := 8.5 if covering(pilot_pos, clock) or is_truce(courier) else 5.1
		traveled = minf(route_length(), traveled + dt * pace)
	var current := sample(traveled)
	if is_truce(current):
		truce_seen = true
		pressure = maxf(0.0, pressure - dt * 0.25)
	elif traveled >= 13.0:
		# The crew waits if the pilot leaves signal range. They can turn back
		# from the contested reach even if the player is already in neutral water.
		var change := -0.18 if covering(pilot_pos, clock) else 0.13
		pressure = clampf(pressure + dt * change, 0.0, 1.0)
		if pressure >= 1.0:
			stage = Stage.LOST_RETURN
			strain = true
			return
	if traveled >= route_length() - 0.01:
		stage = Stage.SAFE_RETURN

func debrief() -> String:
	match stage:
		Stage.SAFE_RETURN:
			stage = Stage.COMPLETE
			strain = false
			if stores_open:
				return "Plover is home with the stores run. +145 scrip."
			stores_open = true
			return "Plover is home. Iona opens the night stores. +145 scrip."
		Stage.WITHDRAWAL:
			stage = Stage.RETREATED
			strain = false
			return "Iona checked the rig. Crew safe at Wren’s. The escort can be tried again."
		Stage.LOST_RETURN:
			stage = Stage.LOST
			strain = false
			return "Plover turned back without the crate. Crew accounted for. Iona repaired the rig."
	return ""

func record() -> Dictionary:
	return {"stage": stage, "route": route, "traveled": traveled, "pressure": pressure,
		"steam_used": steam_used, "whistle_until": whistle_until, "strain": strain, "truce_seen": truce_seen, "stores_open": stores_open}

func restore(data: Dictionary, allowed: bool, clock: float) -> bool:
	if data.is_empty():
		return true
	for key in ["stage", "route", "traveled", "pressure", "whistle_until"]:
		var value: Variant = data.get(key)
		if not (typeof(value) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(value)):
			return false
	for key in ["steam_used", "strain", "truce_seen"]:
		if typeof(data.get(key)) != TYPE_BOOL:
			return false
	var next_stage := int(data["stage"])
	var next_route := int(data["route"])
	if next_stage != data["stage"] or next_route != data["route"] or next_stage < Stage.AVAILABLE or next_stage > Stage.COMPLETE 		or next_route < Route.NONE or next_route > Route.OPEN or (next_stage == Stage.AVAILABLE) != (next_route == Route.NONE):
		return false
	if next_stage != Stage.AVAILABLE and not allowed:
		return false
	var marks := LEE_WAY if next_route == Route.LEE else OPEN_WAY
	var length := 0.0
	for i in range(1, marks.size()):
		length += marks[i - 1].distance_to(marks[i])
	if data["traveled"] < 0.0 or data["traveled"] > length + 0.01 or data["pressure"] < 0.0 or data["pressure"] > 1.0 		or data["whistle_until"] < 0.0 or data["whistle_until"] > clock + WHISTLE_SECONDS + 0.01:
		return false
	if (not data["steam_used"] and data["whistle_until"] != 0.0) 		or (data["strain"] and next_stage not in [Stage.WITHDRAWAL, Stage.LOST_RETURN]) 		or (next_stage in [Stage.SAFE_RETURN, Stage.COMPLETE] and (data["traveled"] < length - 0.02 or not data["truce_seen"])) 		or (next_stage in [Stage.AVAILABLE, Stage.MUSTER] and (data["traveled"] != 0.0 or data["steam_used"] or data["truce_seen"])):
		return false
	var opened: Variant = data.get("stores_open", next_stage == Stage.COMPLETE)
	if typeof(opened) != TYPE_BOOL or (next_stage == Stage.COMPLETE and not opened) \
		or (opened and next_stage == Stage.AVAILABLE):
		return false
	stores_open = opened
	stage = next_stage
	route = next_route
	traveled = float(data["traveled"])
	pressure = float(data["pressure"])
	steam_used = data["steam_used"]
	whistle_until = float(data["whistle_until"])
	strain = data["strain"]
	truce_seen = data["truce_seen"]
	return true
