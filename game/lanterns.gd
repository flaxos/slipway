extends RefCounted
## One authored salvage load. Career owns its lifetime and settlement.
const ID := "lanterns-in-the-kettle"
const POD_ID := "kettle-archive-pod"
const MASS := 310.0
const REACH := 18.0
const STOW_REACH := 4.0
const MIN_LINE := 3.0
const SITE := Vector3(-126, 0.9, -370)

enum Custody { SHOAL, FLOATING, TOWED, ABOARD, DELIVERED }
var load_id := POD_ID
var custody := Custody.SHOAL
var pod := SITE
var opening := 18.0
var line := 0.0
var reeling := false
var tension := 0.0

func can_hook(pos: Vector3, speed: float, wet: bool, exposed: bool) -> bool:
	return (custody == Custody.FLOATING or (custody == Custody.SHOAL and exposed)) \
		and wet and speed <= 12.0 and pos.distance_to(pod) <= REACH

func hook(pos: Vector3) -> void:
	custody = Custody.TOWED
	line = maxf(MIN_LINE, pos.distance_to(pod))

func release() -> bool:
	if custody != Custody.TOWED:
		return false
	custody = Custody.FLOATING
	line = 0.0
	reeling = false
	tension = 0.0
	return true

func can_stow(pos: Vector3, speed: float, wet: bool) -> bool:
	return custody == Custody.TOWED and reeling and wet and speed <= 6.0 \
		and line <= MIN_LINE and pos.distance_to(pod) <= STOW_REACH

func tick_tow(dt: float, pos: Vector3) -> bool:
	if custody != Custody.TOWED:
		return false
	if reeling:
		line = move_toward(line, MIN_LINE, 3.0 * dt)
	var gap := pod.distance_to(pos)
	tension = clampf((gap - line) / 6.0, 0.0, 1.0)
	if tension >= 1.0 or pos.y > 5.0:
		return release()
	var horizontal_target := Vector3(pos.x, SITE.y, pos.z)
	var pull := minf(maxf(gap - line, 0.0) * 5.0, 19.0)
	pod = pod.move_toward(horizontal_target, pull * dt)
	return false

func record() -> Dictionary:
	return {"pod_id": load_id, "custody": custody, "opening": opening,
		"pod": [pod.x, pod.y, pod.z], "line": line, "reeling": reeling}

func restore(data: Dictionary) -> bool:
	if data.get("pod_id") != load_id or typeof(data.get("reeling")) != TYPE_BOOL:
		return false
	var point: Variant = data.get("pod")
	if not point is Array or point.size() != 3:
		return false
	for value in [data.get("custody"), data.get("opening"), data.get("line")] + point:
		if not (typeof(value) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(value)):
			return false
	var state := int(data["custody"])
	var length := float(data["line"])
	if state != data["custody"] or state < Custody.SHOAL or state > Custody.DELIVERED or data["opening"] < 0:
		return false
	if state == Custody.TOWED:
		if length < MIN_LINE or length > REACH:
			return false
	elif length != 0 or data["reeling"]:
		return false
	custody = state
	opening = float(data["opening"])
	pod = Vector3(point[0], SITE.y, point[2])
	line = length
	reeling = data["reeling"]
	return true
