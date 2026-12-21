extends RefCounted
## Repeatable jobs, independent of the story ledger. Time advances with flying.
const INIT := Vector3(106, 0.9, -343)
const HARBOR := Vector3(-150, 0.9, -685)
const CRANE := Vector3(-127, 26, -731)
const NONE := 0
const MAIL := 1
const PUMPS := 2
const COOLDOWN := 20.0

var accepted := NONE
var due := 0.0
var ready := 0.0
var total_paid := 0
var done := 0
var on_time := 0

func mass() -> float:
	return 260.0 if accepted == MAIL else (610.0 if accepted == PUMPS else 0.0)

func target() -> Vector3:
	return CRANE if accepted == PUMPS else (HARBOR if accepted == MAIL else INIT)

func title() -> String:
	return "Lampwick Crane" if accepted == PUMPS else "Lampwick Inlet"

func range_to(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func may_load(pos: Vector3, speed: float, afloat: bool, now: float) -> bool:
	return accepted == NONE and now >= ready and afloat and speed <= 12.0 and range_to(pos, INIT) <= 42.0

func load(which: int, pos: Vector3, speed: float, afloat: bool, now: float) -> bool:
	if not which in [MAIL, PUMPS] or not may_load(pos, speed, afloat, now):
		return false
	accepted = which
	due = now + (94.0 if which == MAIL else 51.0)
	return true

func may_deliver(pos: Vector3, speed: float, afloat: bool) -> bool:
	if accepted == MAIL:
		return afloat and speed <= 12.0 and range_to(pos, HARBOR) <= 47.0
	if accepted == PUMPS:
		return not afloat and speed <= 57.0 and absf(pos.y - CRANE.y) <= 21.0 and range_to(pos, CRANE) <= 76.0
	return false

func deliver(pos: Vector3, speed: float, afloat: bool, now: float) -> int:
	if not may_deliver(pos, speed, afloat):
		return 0
	var timely := now <= due
	var reward := (65 if timely else 44) if accepted == MAIL else (130 if timely else 52)
	total_paid += reward
	done += 1
	on_time += int(timely)
	ready = now + COOLDOWN
	accepted = NONE
	due = 0.0
	return reward

func wind(pos: Vector3, now: float) -> Vector3:
	if accepted == NONE:
		return Vector3.ZERO
	# Exposed water and tops catch the ridge wind; the inlet has a lee.
	var exposure := smoothstep(3.0, 24.0, pos.y)
	var west_lee := smoothstep(70.0, 175.0, -pos.x) * (1.0 - smoothstep(12.0, 38.0, pos.y))
	var reach := smoothstep(345.0, 510.0, -pos.z)
	var pulse := 0.62 + 0.38 * sin(now * 0.11)
	var east := reach * (0.65 + 5.8 * pulse * exposure) * (1.0 - 0.90 * west_lee)
	return Vector3(east, 0.0, east * 0.14)

func record() -> Dictionary:
	return {"plan":accepted, "due":due, "ready":ready, "paid":total_paid, "done":done, "on_time":on_time}

func restore(data: Dictionary) -> bool:
	if data.is_empty():
		return true # Original logbooks can continue the chapter.
	for key in ["plan","due","ready","paid","done","on_time"]:
		var v: Variant = data.get(key)
		if not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or float(v) < 0:
			return false
	if not int(data["plan"]) in [NONE, MAIL, PUMPS] or int(data["on_time"]) > int(data["done"]):
		return false
	if (int(data["plan"]) == NONE) != (float(data["due"]) == 0.0):
		return false
	accepted = int(data["plan"])
	due = float(data["due"])
	ready = float(data["ready"])
	total_paid = int(data["paid"])
	done = int(data["done"])
	on_time = int(data["on_time"])
	return true
