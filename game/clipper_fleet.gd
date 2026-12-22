extends RefCounted
## Sovereign-6 Heavy Sea Clipper, 2nd Pilot Tomas, Heavy Consortium Mega-Freight,
## and The Bent Prop Tavern roster & rumors.

const Region = preload("res://game/region.gd")
const Service = preload("res://game/grotto_service.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const BlinkBreach = preload("res://game/blink_breach.gd")

const SOVEREIGN_ID := "sovereign"
const SOVEREIGN_NAME := "Sovereign-6"
const SOVEREIGN_COST := 380
const TOMAS_COST := 160
const ROUND_COST := 15

enum HeavyJob { NONE, ORLOV_TURBINE, KILN_DREDGE }

const HEAVY_JOBS := {
	HeavyJob.ORLOV_TURBINE: {
		"name": "Port Orlov Twin-Turbine Manifold",
		"short": "Port Orlov · Turbine",
		"mass": 1100.0,
		"pay": 265,
		"dest": Region.ORLOV_SLIP,
		"dest_name": "Port Orlov",
	},
	HeavyJob.KILN_DREDGE: {
		"name": "Kiln Caldera Dredge Boiler",
		"short": "Kiln Bay · Dredge Boiler",
		"mass": 1150.0,
		"pay": 245,
		"dest": Region.KILN_SLIP,
		"dest_name": "Kiln Bay",
	},
}

var sovereign_owned := false
var sovereign_active := false
var tomas_hired := false

var tomas_route := ""
var tomas_craft := ""
var tomas_departed := 0.0
var tomas_duration := 0.0
var tomas_pay := 0

var heavy_job: int = HeavyJob.NONE
var completed_heavy := 0
var completed_tomas := 0
var tavern_rounds := 0
var total_earned := 0
var spent_fleet := 0

func heavy_active() -> bool:
	return heavy_job != HeavyJob.NONE

func tomas_active() -> bool:
	return not tomas_route.is_empty()

func cargo_mass() -> float:
	if HEAVY_JOBS.has(heavy_job):
		return float(HEAVY_JOBS[heavy_job]["mass"])
	return 0.0

func heavy_target() -> Vector3:
	if HEAVY_JOBS.has(heavy_job):
		return HEAVY_JOBS[heavy_job]["dest"]
	return Vector3.ZERO

func heavy_place_name() -> String:
	if HEAVY_JOBS.has(heavy_job):
		return str(HEAVY_JOBS[heavy_job]["short"])
	return ""

func tomas_remaining(clock: float) -> float:
	if not tomas_active() or tomas_duration <= 0.0:
		return 0.0
	return maxf(0.0, tomas_departed + tomas_duration - clock)

func tomas_progress(clock: float) -> float:
	if not tomas_active() or tomas_duration <= 0.0:
		return 0.0
	return clampf((clock - tomas_departed) / tomas_duration, 0.0, 1.0)

func tomas_world_position(clock: float) -> Vector3:
	if not tomas_active():
		return Vector3.ZERO
	var spec := FleetDispatch.route_spec(tomas_route)
	var dest: Vector3 = spec.get("dest", Region.LAGOON_BUOY)
	var p := tomas_progress(clock)
	var leg_t := (p * 2.0) if p <= 0.5 else ((1.0 - p) * 2.0)
	return Region.LAGOON_BUOY.lerp(dest, smoothstep(0.0, 1.0, leg_t))

func craft_display_name(id: String) -> String:
	if id == SOVEREIGN_ID:
		return SOVEREIGN_NAME
	return "Moth" if id == Service.MOTH else "Albatross"

func buy_sovereign(available_scrip: int, staffed: bool) -> Dictionary:
	if sovereign_owned:
		return {"ok": false, "message": "Sovereign-6 Sea Clipper is already commissioned in your fleet."}
	if not staffed:
		return {"ok": false, "message": "Bring Iona home (Night Watch at Wren’s) before commissioning a heavy clipper."}
	if available_scrip < SOVEREIGN_COST:
		return {"ok": false, "message": "Sovereign-6 Sea Clipper needs %d scrip (%d available)." % [SOVEREIGN_COST, available_scrip]}
	sovereign_owned = true
	spent_fleet += SOVEREIGN_COST
	return {
		"ok": true,
		"cost": SOVEREIGN_COST,
		"message": "Jack: Four-engine Sovereign-6 is riding Wren’s Deep Lagoon Buoy (-%d scrip)! Swap aboard via K or press F at her buoy." % SOVEREIGN_COST,
	}

func hire_tomas(available_scrip: int, staffed: bool) -> Dictionary:
	if tomas_hired:
		return {"ok": false, "message": "Tomas is already on your squadron roster."}
	if not staffed:
		return {"ok": false, "message": "Bring Iona home (Night Watch at Wren’s) before hiring a second pilot."}
	if available_scrip < TOMAS_COST:
		return {"ok": false, "message": "Hiring Tomas takes a %d scrip retainer (%d available)." % [TOMAS_COST, available_scrip]}
	tomas_hired = true
	spent_fleet += TOMAS_COST
	return {
		"ok": true,
		"cost": TOMAS_COST,
		"message": "Tomas: Signed on the ledger (-%d scrip)! I can run independent Chart Table dispatches even while Nell flies your wing." % TOMAS_COST,
	}

func buy_round(available_scrip: int, clock: float, breach: BlinkBreach) -> Dictionary:
	if available_scrip < ROUND_COST:
		return {"ok": false, "message": "A round of spiced rum at The Bent Prop costs %d scrip." % ROUND_COST}
	spent_fleet += ROUND_COST
	tavern_rounds += 1
	var next_site := breach.site_for_cycle(breach.cycle_index(clock) + (0 if breach.is_active(clock) or breach.is_warning(clock) else 1))
	var rumors := [
		"Sera: To neutral truce buoys and fast boilers! Word is magma’s rumbling under %s next — bring Nell for cover." % str(next_site["name"]),
		"Jack: Best thing about The Bent Prop is watching Charter factors and Red-Pennant aces split the same rum pitcher.",
		"Mara: Cinder Bell’s crew swears a four-engine Sovereign-6 can haul dredge boilers straight over the east swells without breaking a sweat.",
		"Vance: Port Orlov’s twin-turbine consignments pay top Charter scrip — if you’ve got a heavy clipper hull to lift 1,100 kilos.",
	]
	var line: String = rumors[(tavern_rounds - 1) % rumors.size()]
	return {"ok": true, "cost": ROUND_COST, "message": line}

func board_sovereign() -> Dictionary:
	if not sovereign_owned:
		return {"ok": false, "message": "Commission Sovereign-6 at The Bent Prop Tavern first."}
	if sovereign_active:
		return {"ok": false, "message": "You are already at the helm of Sovereign-6."}
	if tomas_active() and tomas_craft == SOVEREIGN_ID:
		return {"ok": false, "message": "Tomas is out flying Sovereign-6 on dispatch."}
	sovereign_active = true
	return {"ok": true, "message": "Iona: Cast off the buoy lines — all four radials turning on Sovereign-6!"}

func return_to_small_boat(small_name: String) -> Dictionary:
	if not sovereign_active:
		return {"ok": false, "message": "You are not currently piloting Sovereign-6."}
	if heavy_active():
		return {"ok": false, "message": "Deliver your 1,100+ kg heavy consortium load before stepping down from Sovereign-6."}
	if tomas_active() and tomas_craft != SOVEREIGN_ID:
		return {"ok": false, "message": "Tomas is currently flying %s on dispatch." % craft_display_name(tomas_craft)}
	sovereign_active = false
	return {"ok": true, "message": "Iona: Sovereign-6 made fast to Wren’s Deep Lagoon Buoy. %s ready on the water." % small_name}

func start_heavy_job(kind: int, kiln_working: bool, orlov_visited: bool) -> Dictionary:
	if not HEAVY_JOBS.has(kind):
		return {"ok": false, "message": "Unknown heavy consortium contract."}
	if not sovereign_active:
		return {"ok": false, "message": "Heavy Consortium loads (1,100+ kg) require piloting Sovereign-6 Sea Clipper."}
	if heavy_active():
		return {"ok": false, "message": "Deliver your current heavy consignment before loading another."}
	if kind == HeavyJob.KILN_DREDGE and not kiln_working:
		return {"ok": false, "message": "Restore Brindle’s engine at Kiln Bay before hauling dredge boilers there."}
	if kind == HeavyJob.ORLOV_TURBINE and not orlov_visited:
		return {"ok": false, "message": "Visit Port Orlov (NW rim) first to open twin-turbine consortium manifests."}
	heavy_job = kind
	var spec: Dictionary = HEAVY_JOBS[kind]
	return {
		"ok": true,
		"message": "Jack: Heavy crane lowered the %s (%d kg) into Sovereign-6’s hold — +%d scrip at %s!" % [
			str(spec["name"]), roundi(float(spec["mass"])), int(spec["pay"]), str(spec["dest_name"])],
	}

func stand_down_heavy() -> String:
	if not heavy_active():
		return ""
	heavy_job = HeavyJob.NONE
	return "Jack: Heavy consortium consignment lifted back onto the quay."

func can_deliver_heavy(pos: Vector3, speed: float, wet: bool) -> bool:
	if not heavy_active() or not sovereign_active or not wet or speed > 12.0:
		return false
	var dest := heavy_target()
	return Vector2(pos.x - dest.x, pos.z - dest.z).length() <= 46.0

func deliver_heavy(pos: Vector3, speed: float, wet: bool) -> Dictionary:
	if not can_deliver_heavy(pos, speed, wet):
		return {}
	var kind := heavy_job
	var spec: Dictionary = HEAVY_JOBS[kind]
	var pay: int = int(spec["pay"])
	heavy_job = HeavyJob.NONE
	completed_heavy += 1
	total_earned += pay
	var who := "Vance" if kind == HeavyJob.ORLOV_TURBINE else "Ada"
	return {
		"pay": pay,
		"kind": kind,
		"message": "%s: Sovereign-6 delivered the %s intact — +%d scrip!" % [who, str(spec["name"]), pay],
	}

func free_craft_for_tomas(service: Service, fleet: FleetDispatch, wingman_active: bool) -> String:
	# Strictly pick one owned hull that is NOT piloted by player, NOT flown by Nell, and NOT in ferry transit!
	if sovereign_owned and not sovereign_active:
		return SOVEREIGN_ID
	if sovereign_active and service.staffed():
		# Player is in Sovereign-6; `service.active` is moored at the Deep Lagoon Buoy & available for Tomas!
		if (not fleet.active() or fleet.craft_id != service.active) and not (wingman_active and service.parked.get("id", "") == service.active):
			return service.active
	return ""

func tomas_route_payout(route_id: String, craft: String, has_seismic: bool, mast_bonus := 1.0) -> int:
	var spec := FleetDispatch.route_spec(route_id)
	if spec.is_empty():
		return 0
	var mult := (1.25 if has_seismic else 1.0) * (1.30 if craft == SOVEREIGN_ID else 1.0) * mast_bonus
	return roundi(float(spec["pay"]) * mult)

func can_tomas_dispatch(route_id: String, service: Service, fleet: FleetDispatch, wingman_active: bool, kiln_working: bool, orlov_visited: bool) -> Dictionary:
	if not tomas_hired:
		return {"ok": false, "reason": "Hire Tomas at The Bent Prop Tavern first."}
	if tomas_active():
		return {"ok": false, "reason": "Tomas is already flying %s." % craft_display_name(tomas_craft)}
	var spec := FleetDispatch.route_spec(route_id)
	if spec.is_empty():
		return {"ok": false, "reason": "Unknown route."}
	if bool(spec.get("needs_kiln", false)) and not kiln_working:
		return {"ok": false, "reason": "Restore Kiln Bay first."}
	if bool(spec.get("needs_orlov", false)) and not orlov_visited:
		return {"ok": false, "reason": "Visit Port Orlov first."}
	var craft := free_craft_for_tomas(service, fleet, wingman_active)
	if craft.is_empty():
		return {"ok": false, "reason": "No spare boat available for Tomas."}
	return {"ok": true, "craft": craft, "reason": ""}

func start_tomas_dispatch(route_id: String, service: Service, fleet: FleetDispatch, wingman_active: bool, clock: float, kiln_working: bool, orlov_visited: bool, speed_scale := 1.0, mast_bonus := 1.0) -> Dictionary:
	var gate := can_tomas_dispatch(route_id, service, fleet, wingman_active, kiln_working, orlov_visited)
	if not bool(gate["ok"]):
		return {"ok": false, "message": str(gate["reason"])}
	var spec := FleetDispatch.route_spec(route_id)
	var craft: String = str(gate["craft"])
	tomas_route = route_id
	tomas_craft = craft
	tomas_departed = clock
	tomas_duration = maxf(10.0, float(spec["duration"]) * speed_scale)
	tomas_pay = tomas_route_payout(route_id, craft, fleet.has_base(FleetDispatch.SEISMIC), mast_bonus)
	var bonus_txt := " (+30% Sovereign heavy hold!)" if craft == SOVEREIGN_ID else ""
	return {
		"ok": true,
		"craft": craft,
		"pay": tomas_pay,
		"message": "Tomas: Taking %s on %s (+%d scrip in %ds)%s" % [
			craft_display_name(craft), str(spec["name"]), tomas_pay, roundi(tomas_duration), bonus_txt],
	}

func advance_tomas(clock: float) -> Dictionary:
	if not tomas_active() or tomas_remaining(clock) > 0.0:
		return {}
	var spec := FleetDispatch.route_spec(tomas_route)
	var settled := {
		"route_id": tomas_route,
		"route_name": str(spec.get("name", tomas_route)),
		"craft_id": tomas_craft,
		"pay": tomas_pay,
	}
	total_earned += tomas_pay
	completed_tomas += 1
	tomas_route = ""
	tomas_craft = ""
	tomas_departed = 0.0
	tomas_duration = 0.0
	tomas_pay = 0
	return settled

func record() -> Dictionary:
	return {
		"sovereign_owned": sovereign_owned,
		"sovereign_active": sovereign_active,
		"tomas_hired": tomas_hired,
		"tomas_route": tomas_route,
		"tomas_craft": tomas_craft,
		"tomas_departed": tomas_departed,
		"tomas_duration": tomas_duration,
		"tomas_pay": tomas_pay,
		"heavy_job": heavy_job,
		"completed_heavy": completed_heavy,
		"completed_tomas": completed_tomas,
		"tavern_rounds": tavern_rounds,
		"total_earned": total_earned,
		"spent_fleet": spent_fleet,
	}

func restore(data: Dictionary, staffed: bool, clock: float, active_small_id: String, nell_active: bool, nell_craft: String) -> bool:
	if data.is_empty():
		return true
	for bf in ["sovereign_owned", "sovereign_active", "tomas_hired"]:
		if typeof(data.get(bf, false)) != TYPE_BOOL:
			return false
	var sov_own: bool = bool(data.get("sovereign_owned", false))
	var sov_act: bool = bool(data.get("sovereign_active", false))
	var tom_hire: bool = bool(data.get("tomas_hired", false))
	if sov_act and not sov_own:
		return false
	if (sov_own or tom_hire) and not staffed:
		return false
	for inf in ["tomas_pay", "completed_heavy", "completed_tomas", "tavern_rounds", "total_earned", "spent_fleet"]:
		var v: Variant = data.get(inf, 0)
		if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)) or int(v) != float(v) or int(v) < 0:
			return false
	for flf in ["tomas_departed", "tomas_duration"]:
		var fv: Variant = data.get(flf, 0.0)
		if typeof(fv) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(fv)) or float(fv) < 0.0:
			return false
	var hj: Variant = data.get("heavy_job", HeavyJob.NONE)
	if typeof(hj) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(hj)) or int(hj) != float(hj) \
		or int(hj) < HeavyJob.NONE or int(hj) > HeavyJob.KILN_DREDGE:
		return false
	if int(hj) != HeavyJob.NONE and not sov_act:
		return false
	var tr: Variant = data.get("tomas_route", "")
	var tc: Variant = data.get("tomas_craft", "")
	if not (tr is String and tc is String):
		return false
	if not tr.is_empty():
		if not tom_hire or FleetDispatch.route_spec(tr).is_empty():
			return false
		if tc not in [SOVEREIGN_ID, Service.ALBATROSS, Service.MOTH]:
			return false
		if tc == SOVEREIGN_ID and (not sov_own or sov_act):
			return false
		if tc != SOVEREIGN_ID and (not sov_act or tc != active_small_id):
			return false
		if nell_active and tc == nell_craft:
			return false
		if float(data.get("tomas_departed", 0.0)) > clock + 0.01 or float(data.get("tomas_duration", 0.0)) <= 0.0:
			return false
	sovereign_owned = sov_own
	sovereign_active = sov_act
	tomas_hired = tom_hire
	tomas_route = tr
	tomas_craft = tc
	tomas_departed = float(data.get("tomas_departed", 0.0))
	tomas_duration = float(data.get("tomas_duration", 0.0))
	tomas_pay = int(data.get("tomas_pay", 0))
	heavy_job = int(hj)
	completed_heavy = int(data.get("completed_heavy", 0))
	completed_tomas = int(data.get("completed_tomas", 0))
	tavern_rounds = int(data.get("tavern_rounds", 0))
	total_earned = int(data.get("total_earned", 0))
	spent_fleet = int(data.get("spent_fleet", 0))
	return true
