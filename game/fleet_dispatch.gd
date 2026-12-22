extends RefCounted
## Nell's timed archipelago crew dispatch and Wren's Grotto physical base upgrades.

const Region = preload("res://game/region.gd")
const Service = preload("res://game/grotto_service.gd")
const Charter = preload("res://game/charter.gd")

const GEOTHERMAL := "geothermal_tap"
const RAILWAY := "marine_railway"
const SEISMIC := "seismic_array"

const BASE_UPGRADES := [
	{
		"id": GEOTHERMAL,
		"key": KEY_1,
		"name": "Geothermal Boiler Tap",
		"cost": 140,
		"summary": "Vents cliff steam: auto-pressurizes boiler to 100% at Wren’s & +25% local recharge",
	},
	{
		"id": RAILWAY,
		"key": KEY_2,
		"name": "Submerged Marine Railway",
		"cost": 165,
		"summary": "Slipway drydock rails: 50% off all hull repairs & +15% free hull touch-up at Wren’s",
	},
	{
		"id": SEISMIC,
		"key": KEY_3,
		"name": "Seismic & Barometric Array",
		"cost": 190,
		"summary": "Upper mast sensor crown: Chart Table tide/ridge telemetry & +25% Nell dispatch pay",
	},
]

const ROUTES := [
	{
		"id": "lampwick_mail",
		"key": KEY_1,
		"name": "Lampwick Mail Shuttle",
		"dest_name": "Lampwick Inlet",
		"dest": Charter.HARBOR,
		"duration": 65.0,
		"pay": 50,
		"needs_kiln": false,
		"summary": "Sheltered mail run · 65s",
	},
	{
		"id": "bellwater_packet",
		"key": KEY_2,
		"name": "Bellwater Packet Express",
		"dest_name": "Bellwater Basin",
		"dest": Region.BELLWATER,
		"duration": 90.0,
		"pay": 85,
		"needs_kiln": false,
		"summary": "Northern coastal packet · 90s",
	},
	{
		"id": "kiln_freight",
		"key": KEY_3,
		"name": "Kiln Bay Steam Freight",
		"dest_name": "Kiln Bay",
		"dest": Region.KILN_SLIP,
		"duration": 80.0,
		"pay": 110,
		"needs_kiln": true,
		"needs_orlov": false,
		"summary": "Caldera works supply run · 80s",
	},
	{
		"id": "orlov_naphtha",
		"key": KEY_4,
		"name": "Port Orlov Naphtha Shuttle",
		"dest_name": "Port Orlov",
		"dest": Region.ORLOV_SLIP,
		"duration": 75.0,
		"pay": 125,
		"needs_kiln": false,
		"needs_orlov": true,
		"summary": "NW Charter citadel haul · 75s",
	},
]

var owned_bases: Array[String] = []
var spent_base := 0

var active_route := ""
var craft_id := ""
var origin_berth := ""
var departed := 0.0
var duration := 0.0
var pending_pay := 0
var total_earned := 0
var completed_runs := 0

static func base_spec(id: String) -> Dictionary:
	for b in BASE_UPGRADES:
		if b["id"] == id:
			return b
	return {}

static func route_spec(id: String) -> Dictionary:
	for r in ROUTES:
		if r["id"] == id:
			return r
	return {}

func has_base(id: String) -> bool:
	return id in owned_bases

func buy_base_upgrade(id: String, available_scrip: int) -> Dictionary:
	var spec := base_spec(id)
	if spec.is_empty():
		return {"ok": false, "message": "Unknown base upgrade."}
	if has_base(id):
		return {"ok": false, "message": "%s is already built at Wren’s Grotto." % spec["name"]}
	var cost: int = int(spec["cost"])
	if available_scrip < cost:
		return {"ok": false, "message": "%s needs %d scrip (%d available)." % [spec["name"], cost, available_scrip]}
	owned_bases.append(id)
	spent_base += cost
	return {"ok": true, "bought": true, "cost": cost, "message": "Wren: Built %s (-%d scrip). Take a look at the cliffside!" % [spec["name"], cost]}

func active() -> bool:
	return not active_route.is_empty()

func remaining(clock: float) -> float:
	if not active():
		return 0.0
	return maxf(0.0, departed + duration - clock)

func progress(clock: float) -> float:
	if not active() or duration <= 0.0:
		return 0.0
	return clampf((clock - departed) / duration, 0.0, 1.0)

func route_payout(route_id: String, mast_bonus := 1.0) -> int:
	var spec := route_spec(route_id)
	if spec.is_empty():
		return 0
	var base: float = float(spec["pay"])
	return roundi(base * (1.25 if has_base(SEISMIC) else 1.0) * mast_bonus)

func world_position(clock: float, service: Service) -> Vector3:
	if not active():
		return Vector3.ZERO
	var spec := route_spec(active_route)
	var origin := service.berth_position(origin_berth)
	if origin == Vector3.ZERO:
		origin = Service.STAFF_SLIP
	var dest: Vector3 = spec.get("dest", Service.STAFF_SLIP)
	var p := progress(clock)
	var leg_t := (p * 2.0) if p <= 0.5 else ((1.0 - p) * 2.0)
	return origin.lerp(dest, smoothstep(0.0, 1.0, leg_t))

func can_dispatch(route_id: String, service: Service, kiln_working: bool, orlov_visited := false) -> Dictionary:
	var spec := route_spec(route_id)
	if spec.is_empty():
		return {"ok": false, "reason": "Unknown route."}
	if not service.staffed():
		return {"ok": false, "reason": "Bring Iona home (Night Watch) to unlock crew dispatches."}
	if active():
		return {"ok": false, "reason": "Nell is already flying %s." % service.craft_name(craft_id)}
	if service.transferring():
		return {"ok": false, "reason": "Nell is currently ferrying %s between harbours." % service.craft_name(service.parked.get("id", ""))}
	if bool(spec.get("needs_kiln", false)) and not kiln_working:
		return {"ok": false, "reason": "Restore Brindle’s engine at Kiln Bay first."}
	if bool(spec.get("needs_orlov", false)) and not orlov_visited:
		return {"ok": false, "reason": "Visit Port Orlov (NW rim) first to open this charter lane."}
	if service.parked.is_empty():
		return {"ok": false, "reason": "No second aircraft available at berth."}
	return {"ok": true, "reason": ""}

func start_dispatch(route_id: String, service: Service, clock: float, kiln_working: bool, orlov_visited := false, speed_scale := 1.0, mast_bonus := 1.0) -> Dictionary:
	var gate := can_dispatch(route_id, service, kiln_working, orlov_visited)
	if not bool(gate["ok"]):
		return {"ok": false, "message": str(gate["reason"])}
	var spec := route_spec(route_id)
	active_route = route_id
	craft_id = str(service.parked["id"])
	origin_berth = str(service.parked["berth"])
	departed = clock
	duration = maxf(10.0, float(spec["duration"]) * speed_scale)
	pending_pay = route_payout(route_id, mast_bonus)
	return {
		"ok": true,
		"craft": service.craft_name(craft_id),
		"route": str(spec["name"]),
		"pay": pending_pay,
		"message": "Nell: Taking %s on %s (+%d scrip in %ds)." % [
			service.craft_name(craft_id), str(spec["name"]), pending_pay, roundi(duration)],
	}

func advance(clock: float) -> Dictionary:
	if not active() or remaining(clock) > 0.0:
		return {}
	var spec := route_spec(active_route)
	var settled := {
		"route_id": active_route,
		"route_name": str(spec.get("name", active_route)),
		"craft_id": craft_id,
		"berth": origin_berth,
		"pay": pending_pay,
	}
	total_earned += pending_pay
	completed_runs += 1
	active_route = ""
	craft_id = ""
	origin_berth = ""
	departed = 0.0
	duration = 0.0
	pending_pay = 0
	return settled

func record() -> Dictionary:
	return {
		"owned_bases": owned_bases.duplicate(),
		"spent_base": spent_base,
		"active_route": active_route,
		"craft_id": craft_id,
		"origin_berth": origin_berth,
		"departed": departed,
		"duration": duration,
		"pending_pay": pending_pay,
		"total_earned": total_earned,
		"completed_runs": completed_runs,
	}

func restore(data: Dictionary, staffed: bool, clock: float) -> bool:
	if data.is_empty():
		return true
	var valid_bases := [GEOTHERMAL, RAILWAY, SEISMIC]
	var raw_bases: Variant = data.get("owned_bases", [])
	if not raw_bases is Array:
		return false
	var next_bases: Array[String] = []
	for item in raw_bases:
		if not item is String or not item in valid_bases or item in next_bases:
			return false
		next_bases.append(item)
	for field in ["spent_base", "pending_pay", "total_earned", "completed_runs"]:
		var v: Variant = data.get(field, 0)
		if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)) or int(v) != float(v) or int(v) < 0:
			return false
	for ffield in ["departed", "duration"]:
		var fv: Variant = data.get(ffield, 0.0)
		if typeof(fv) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(fv)) or float(fv) < 0.0:
			return false
	var r_id: Variant = data.get("active_route", "")
	var c_id: Variant = data.get("craft_id", "")
	var b_id: Variant = data.get("origin_berth", "")
	if not (r_id is String and c_id is String and b_id is String):
		return false
	if not r_id.is_empty():
		if not staffed or route_spec(r_id).is_empty() or c_id not in [Service.ALBATROSS, Service.MOTH] \
			or b_id not in [Service.WATER, Service.HANGAR, Service.KILN] \
			or float(data.get("departed", 0.0)) > clock + 0.01 or float(data.get("duration", 0.0)) <= 0.0:
			return false
	owned_bases = next_bases
	spent_base = int(data.get("spent_base", 0))
	active_route = r_id
	craft_id = c_id
	origin_berth = b_id
	departed = float(data.get("departed", 0.0))
	duration = float(data.get("duration", 0.0))
	pending_pay = int(data.get("pending_pay", 0))
	total_earned = int(data.get("total_earned", 0))
	completed_runs = int(data.get("completed_runs", 0))
	return true
