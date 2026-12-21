extends RefCounted
## The floating engine cradle uses the same winch and lines as the archive pod.
const Tether = preload("res://game/lanterns.gd")
const Region = preload("res://game/region.gd")
const Clock = preload("res://game/sky_clock.gd")
const PAY := 155
const REBUILD_SECONDS := 18.0
const DELIVERY_RADIUS := 22.0
const SERVICE_RADIUS := DELIVERY_RADIUS

var tow := Tether.new()
var accepted := false
var ready_at := 0.0

func _init() -> void:
	tow.load_id = "kiln-tender-engine"
	tow.pod = Region.KILN_WRECK

func active() -> bool:
	return accepted and tow.custody != Tether.Custody.DELIVERED

func delivered() -> bool:
	return tow.custody == Tether.Custody.DELIVERED

func working(clock: float) -> bool:
	return delivered() and clock >= ready_at

func is_service_water(pos: Vector3, speed: float, wet: bool) -> bool:
	return wet and speed <= 8.0 and flat(pos, Region.KILN_SLIP) <= SERVICE_RADIUS

func flat(pos: Vector3, target: Vector3) -> float:
	return Vector2(pos.x - target.x, pos.z - target.z).length()

func at_crane(pos: Vector3, speed: float, wet: bool) -> bool:
	return wet and speed <= 6.0 and flat(pos, Region.KILN_SLIP) <= DELIVERY_RADIUS \
		and tow.custody == Tether.Custody.TOWED and flat(tow.pod, Region.KILN_SLIP) <= DELIVERY_RADIUS

func start() -> void:
	accepted = true
	if tow.custody == Tether.Custody.SHOAL:
		tow.custody = Tether.Custody.FLOATING

func deliver(clock: float) -> void:
	tow.release()
	tow.custody = Tether.Custody.DELIVERED
	ready_at = clock + REBUILD_SECONDS

func target(pos: Vector3) -> Vector3:
	return Region.kiln_approach(pos, Region.KILN_SLIP if tow.custody == Tether.Custody.TOWED else tow.pod)

static func wind(pos: Vector3, clock: float) -> Vector3:
	var span := pos - Region.KILN_VENT
	var near := 1.0 - smoothstep(28.0, 128.0, Vector2(span.x, span.z).length())
	var air := smoothstep(5.0, 34.0, pos.y) * (1.0 - smoothstep(115.0, 205.0, pos.y))
	var pulse := 0.74 + 0.26 * sin(clock * 0.28)
	return Vector3(-3.5, 5.6, 1.9) * near * air * pulse

func record() -> Dictionary:
	return {"accepted": accepted, "ready_at": ready_at, "cradle": tow.record()}

func restore(data: Dictionary, unlocked: bool, clock: float) -> bool:
	if data.is_empty():
		return true
	var due: Variant = data.get("ready_at")
	if typeof(data.get("accepted")) != TYPE_BOOL or typeof(due) not in [TYPE_INT, TYPE_FLOAT] \
		or not is_finite(float(due)) or due < 0.0 or due > clock + REBUILD_SECONDS + 0.01:
		return false
	var load_data: Variant = data.get("cradle")
	if not load_data is Dictionary or not tow.restore(load_data) or tow.custody == Tether.Custody.ABOARD:
		return false
	var started := tow.custody != Tether.Custody.SHOAL
	if (started and not unlocked) or (data["accepted"] and not started) \
		or (not data["accepted"] and tow.custody == Tether.Custody.TOWED) \
		or (due > 0.0) != delivered() or (delivered() and not data["accepted"]):
		return false
	if not started and flat(tow.pod, Region.KILN_WRECK) > 0.02:
		return false
	accepted = data["accepted"]
	ready_at = float(due)
	return true


static func south_open(clock: float) -> bool:
	var hour := fposmod(Clock.DAWN_HOUR + clock * 24.0 / Clock.DAY_SECONDS, 24.0)
	return hour >= 7.0 and hour < 18.0 and fposmod(clock, 90.0) < 60.0

static func approach_report(clock: float) -> String:
	if south_open(clock):
		return "West lights open · South Shoulder open, thermal drift"
	return "West lights open · South Shoulder closed, plume or darkness"

static func shoulder_wind(pos: Vector3, clock: float) -> Vector3:
	var near := 1.0 - smoothstep(26.0, 112.0, Vector2(pos.x - Region.KILN_SOUTH_SLOT.x, pos.z - Region.KILN_SOUTH_SLOT.z).length())
	var airborne := smoothstep(40.0, 108.0, pos.y) * (1.0 - smoothstep(158.0, 210.0, pos.y))
	return Vector3(3.0, 4.2, -1.2) * near * airborne * (0.7 if south_open(clock) else 1.0)
