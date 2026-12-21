extends RefCounted
## A separate manifest from Brindle's original engine job.
const Region = preload("res://game/region.gd")
const Tether = preload("res://game/lanterns.gd")
const Kiln = preload("res://game/kiln_recovery.gd")
const Service = preload("res://game/grotto_service.gd")

enum Stage { OFFER, PARTS, RECOVERY_OFFER, RECOVERY, FOLIO, COMPLETE, FREIGHT, GAUGE, BULK, REPEAT_RECOVERY, GAUGE_HOME }
const LEE := Vector3(1085, 0.9, -228)
const EXPOSED := Vector3(792, 0.9, -250)
var stage := Stage.OFFER
var tow := Tether.new()
var exposed := false

func _init() -> void:
	tow.load_id = "kiln-night-shift-condenser"

func active() -> bool:
	return stage in [Stage.PARTS, Stage.FOLIO, Stage.FREIGHT, Stage.GAUGE, Stage.BULK, Stage.GAUGE_HOME] or recovering()

func recovering() -> bool:
	return stage in [Stage.RECOVERY, Stage.REPEAT_RECOVERY]

func commissioned() -> bool:
	return stage >= Stage.COMPLETE

func mass() -> float:
	match stage:
		Stage.PARTS, Stage.FREIGHT: return 480.0
		Stage.GAUGE: return 85.0
		Stage.FOLIO, Stage.GAUGE_HOME: return 16.0
	return 0.0

func begin_recovery(take_exposed: bool, clock: float) -> bool:
	if stage != Stage.RECOVERY_OFFER or (take_exposed and not Kiln.south_open(clock)):
		return false
	stage = Stage.RECOVERY
	exposed = take_exposed
	tow.custody = Tether.Custody.FLOATING
	tow.pod = EXPOSED if exposed else LEE
	return true

func begin_repeat() -> void:
	stage = Stage.REPEAT_RECOVERY
	exposed = false
	tow.custody = Tether.Custody.FLOATING
	tow.pod = LEE

func divert() -> bool:
	if stage != Stage.RECOVERY or not exposed or tow.custody != Tether.Custody.FLOATING or not tow.pod.is_equal_approx(EXPOSED):
		return false
	exposed = false
	tow.pod = LEE
	return true

func exposed_drift(pos: Vector3, clock: float) -> Vector3:
	if stage != Stage.RECOVERY or not exposed:
		return Vector3.ZERO
	var offset := pos - EXPOSED
	var reach := 1.0 - smoothstep(20.0, 76.0, Vector2(offset.x, offset.z).length())
	var gust := (0.72 + 0.28 * sin(clock * 0.43)) * (0.72 if Kiln.south_open(clock) else 1.65)
	return Vector3(0.15, 0.0, 1.95) * reach * gust

func target(pos: Vector3) -> Vector3:
	match stage:
		Stage.FOLIO, Stage.GAUGE_HOME: return Region.kiln_departure(pos, Service.STAFF_SLIP)
		Stage.RECOVERY, Stage.REPEAT_RECOVERY: return Region.KILN_SLIP if tow.custody == Tether.Custody.TOWED else tow.pod
		Stage.GAUGE: return Region.kiln_approach(pos, Region.KILN_GAUGE)
		_: return Region.kiln_approach(pos, Region.KILN_SLIP)

func record() -> Dictionary:
	return {"stage": stage, "exposed": exposed, "condenser": tow.record()}

func restore(data: Dictionary, unlocked: bool) -> bool:
	if data.is_empty():
		return true
	var value: Variant = data.get("stage")
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(value)) or int(value) != value or value < Stage.OFFER or value > Stage.GAUGE_HOME:
		return false
	var saved_stage := int(value)
	if (saved_stage != Stage.OFFER and not unlocked) or typeof(data.get("exposed")) != TYPE_BOOL:
		return false
	if not data.get("condenser") is Dictionary or not tow.restore(data["condenser"]):
		return false
	if saved_stage in [Stage.RECOVERY, Stage.REPEAT_RECOVERY]:
		if tow.custody not in [Tether.Custody.FLOATING, Tether.Custody.TOWED]:
			return false
		if saved_stage == Stage.REPEAT_RECOVERY and data["exposed"]:
			return false
	elif saved_stage >= Stage.FOLIO:
		if tow.custody != Tether.Custody.DELIVERED:
			return false
	elif tow.custody != Tether.Custody.SHOAL:
		return false
	stage = saved_stage
	exposed = data["exposed"]
	return true
