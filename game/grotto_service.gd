extends RefCounted
## Rescue and the two named flying boats. Active position/steam live
## in the existing flight snapshot. Only the inactive craft occupies a berth.
const Region = preload("res://game/region.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const ALBATROSS := "albatross"
const MOTH := "moth"
const WATER := "wrens_water_cradle"
const HANGAR := "wrens_cliff_hangar"
const KILN := "kiln_guest_cradle"
const TRANSIT := "crew_to_kiln"
const TRANSFER_SECONDS := 36.0
const FERRY_CREW := "Nell"
const HOME_MARK := Vector3(77, 0.9, -321)
const STAFF_SLIP := Vector3(129, 0.9, -322)
const WATER_CRADLE := Vector3(148, 0.9, -329)
const HANGAR_BAY := Vector3(125, 27.9, -350)
const PUNT := Vector3(7, 0.9, -497)
const LEE_MARK := Vector3(-15, 0.9, -431)
const OPEN_MARK := Vector3(61, 0.9, -437)
const NIGHT_START := 18.5
const NIGHT_END := 5.3
const PAY := 85
const PASSENGER_MASS := 84.0

enum Rescue { AVAILABLE, SEARCH, ABOARD, HOME }
enum Route { NONE, LEE, OPEN }
var rescue := Rescue.AVAILABLE
var route := Route.NONE
var reached_mark := false
var active := ALBATROSS
var parked: Dictionary = {}
var sky := SkyClock.new()

func staffed() -> bool:
	return rescue == Rescue.HOME

func underway() -> bool:
	return rescue == Rescue.SEARCH or rescue == Rescue.ABOARD

func night(seconds: float) -> bool:
	var hour: float = sky.hour_at(seconds)
	return hour >= NIGHT_START or hour < NIGHT_END

func until_night(seconds: float) -> float:
	return fposmod(NIGHT_START - sky.hour_at(seconds), 24.0) * SkyClock.DAY_SECONDS / 24.0

func accept(choice: int) -> bool:
	if rescue != Rescue.AVAILABLE or choice not in [Route.LEE, Route.OPEN]:
		return false
	rescue = Rescue.SEARCH
	route = choice
	reached_mark = false
	return true

func decline() -> bool:
	if rescue != Rescue.SEARCH:
		return false
	rescue = Rescue.AVAILABLE
	route = Route.NONE
	reached_mark = false
	return true

func return_target(pos: Vector3) -> Vector3:
	# Lead inbound flights below the headland before turning east into the slip.
	return HOME_MARK if pos.z < -341.0 and pos.x < 150.0 else STAFF_SLIP

func mark() -> Vector3:
	return LEE_MARK if route == Route.LEE else OPEN_MARK

func track(pos: Vector3) -> void:
	if rescue == Rescue.SEARCH and not reached_mark:
		reached_mark = Vector2(pos.x - mark().x, pos.z - mark().z).length() <= 34.0

func wind(pos: Vector3, seconds: float) -> Vector3:
	if rescue != Rescue.SEARCH or not night(seconds):
		return Vector3.ZERO
	var reach := smoothstep(390.0, 446.0, -pos.z) * (1.0 - smoothstep(502.0, 560.0, -pos.z))
	var exposure := smoothstep(2.0, 66.0, pos.x)
	var windward := smoothstep(1.0, 26.0, pos.y)
	return Vector3(2.9, 0.0, -0.48) * reach * exposure * lerpf(0.22, 1.0, windward) * (0.72 + 0.28 * sin(seconds * 0.16))

func can_pick_up(pos: Vector3, speed: float, wet: bool, seconds: float) -> bool:
	return rescue == Rescue.SEARCH and night(seconds) and wet and speed <= 8.0 \
		and Vector2(pos.x - PUNT.x, pos.z - PUNT.z).length() <= 22.0

func can_return(pos: Vector3, speed: float, wet: bool) -> bool:
	return rescue == Rescue.ABOARD and at_staff_slip(pos, speed, wet)

func at_staff_slip(pos: Vector3, speed: float, wet: bool) -> bool:
	return wet and speed <= 8.0 and Vector2(pos.x - STAFF_SLIP.x, pos.z - STAFF_SLIP.z).length() <= 24.0

func bring_home() -> void:
	rescue = Rescue.HOME
	parked = {"id": MOTH, "berth": HANGAR, "steam": 1.0}

func craft_name(id: String) -> String:
	return "Moth" if id == MOTH else "Albatross"

func berth_name(id: String) -> String:
	match id:
		HANGAR: return "Cliff hangar"
		WATER: return "Water cradle"
		KILN: return "Kiln Bay guest berth"
		TRANSIT: return "En route to " + berth_port(transfer_destination())
	return ""

func berth_position(id: String) -> Vector3:
	match id:
		HANGAR: return HANGAR_BAY
		WATER: return WATER_CRADLE
		KILN: return Region.KILN_GUEST_BERTH
	return Vector3.ZERO

func parked_at_wrens() -> bool:
	return parked.get("berth") in [WATER, HANGAR]

func transferring() -> bool:
	return parked.get("berth") == TRANSIT

func parked_at_kiln() -> bool:
	return parked.get("berth") == KILN

func transfer_remaining(clock: float) -> float:
	return maxf(0.0, float(parked["departed"]) + TRANSFER_SECONDS - clock) if transferring() else 0.0

func berth_port(berth: String) -> String:
	return "Kiln Bay" if berth == KILN else "Wren’s Grotto"

func transfer_destination() -> String:
	return parked.get("to", KILN) if transferring() else ""

func send_to_kiln(clock: float) -> bool:
	if not staffed() or not parked_at_wrens():
		return false
	begin_transfer(KILN, clock)
	return true

func send_to_wrens(berth: String, clock: float) -> bool:
	if not staffed() or not parked_at_kiln() or berth not in [WATER, HANGAR]:
		return false
	begin_transfer(berth, clock)
	return true

func begin_transfer(destination: String, clock: float) -> void:
	parked["from"] = parked["berth"]
	parked["to"] = destination
	parked["departed"] = clock
	parked["berth"] = TRANSIT

func advance_transfer(clock: float) -> bool:
	if not transferring() or transfer_remaining(clock) > 0.0:
		return false
	parked["berth"] = transfer_destination()
	parked.erase("from")
	parked.erase("to")
	parked.erase("departed")
	return true

func can_park(berth: String) -> bool:
	return staffed() and parked_at_wrens() and berth in [WATER, HANGAR] and parked.get("berth") != berth

func exchange(berth: String, current_steam: float) -> Dictionary:
	# The parked hull can only be retrieved at the harbour that holds it.
	# Swap the local occupant and the piloted craft in the same transaction.
	var local := (parked_at_wrens() and berth in [WATER, HANGAR]) or (parked_at_kiln() and berth == KILN)
	if not staffed() or not local:
		return {}
	var incoming := parked.duplicate()
	parked = {"id": active, "berth": berth, "steam": current_steam}
	active = incoming["id"]
	return incoming

func record() -> Dictionary:
	return {"rescue": rescue, "route": route, "reached_mark": reached_mark, "active": active,
		"parked": parked.duplicate()}

func restore(data: Dictionary, chapter_complete: bool, clock := 0.0) -> bool:
	if data.is_empty():
		return true
	var stage: Variant = data.get("rescue")
	var selected: Variant = data.get("route")
	if not (typeof(stage) in [TYPE_INT, TYPE_FLOAT] and typeof(selected) in [TYPE_INT, TYPE_FLOAT]):
		return false
	if not is_finite(float(stage)) or not is_finite(float(selected)):
		return false
	var next_stage := int(stage)
	var next_route := int(selected)
	if next_stage != stage or next_route != selected or next_stage < Rescue.AVAILABLE or next_stage > Rescue.HOME \
		or next_route < Route.NONE or next_route > Route.OPEN or typeof(data.get("reached_mark")) != TYPE_BOOL:
		return false
	if (next_stage == Rescue.AVAILABLE) != (next_route == Route.NONE) or (next_stage != Rescue.AVAILABLE and not chapter_complete):
		return false
	if next_stage == Rescue.AVAILABLE and data["reached_mark"]:
		return false
	var next_active: Variant = data.get("active")
	var slot: Variant = data.get("parked")
	if next_active not in [ALBATROSS, MOTH] or not slot is Dictionary:
		return false
	if next_stage == Rescue.HOME:
		var other: Variant = slot.get("id")
		var charge: Variant = slot.get("steam")
		var berth: Variant = slot.get("berth")
		if other == next_active or other not in [ALBATROSS, MOTH] or berth not in [WATER, HANGAR, TRANSIT, KILN]:
			return false
		if berth == TRANSIT:
			var departure: Variant = slot.get("departed")
			var origin: Variant = slot.get("from")
			var destination: Variant = slot.get("to", KILN)
			var valid_route: bool = (origin in [WATER, HANGAR] and destination == KILN) \
				or (origin == KILN and destination in [WATER, HANGAR])
			if not valid_route or typeof(departure) not in [TYPE_INT, TYPE_FLOAT] \
				or not is_finite(float(departure)) or departure < 0.0 or departure > clock:
				return false
		elif slot.has("from") or slot.has("to") or slot.has("departed"):
			return false
		if not (typeof(charge) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(charge)) or charge < 0 or charge > 1:
			return false
	elif next_active != ALBATROSS or not slot.is_empty():
		return false
	rescue = next_stage
	route = next_route
	reached_mark = data["reached_mark"]
	active = next_active
	parked = slot.duplicate()
	return true
