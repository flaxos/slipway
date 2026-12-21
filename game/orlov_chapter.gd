extends RefCounted
## Port Orlov (Brass Charter Citadel) contracts, opt-in Red-Pennant Corsair
## interception state, and Cormorant Crown-mast bulk consignments.

const Region = preload("res://game/region.gd")
const Charter = preload("res://game/charter.gd")

enum Contract { NONE, NAPHTHA_PEACEFUL, BLOCKADE_CONTESTED, MAST_BULK }

const PEACEFUL_MASS := 380.0
const PEACEFUL_PAY := 145
const BLOCKADE_MASS := 320.0
const BLOCKADE_PAY := 215
const WINGMAN_ESCORT_BONUS := 35
const MAST_BULK_PAY := 240
const TRUCE_RADIUS := 145.0

var visited := false
var active_contract: int = Contract.NONE
var intercepted_by_nell := false
var completed_peaceful := 0
var completed_blockade := 0
var completed_mast := 0
var total_earned := 0

func active() -> bool:
	return active_contract != Contract.NONE

func plane_active() -> bool:
	return active_contract in [Contract.NAPHTHA_PEACEFUL, Contract.BLOCKADE_CONTESTED]

func mast_bulk_active() -> bool:
	return active_contract == Contract.MAST_BULK

func corsair_threat_active() -> bool:
	return active_contract == Contract.BLOCKADE_CONTESTED

func cargo_mass() -> float:
	match active_contract:
		Contract.NAPHTHA_PEACEFUL: return PEACEFUL_MASS
		Contract.BLOCKADE_CONTESTED: return BLOCKADE_MASS
	return 0.0

func mark_visited() -> bool:
	if visited:
		return false
	visited = true
	return true

func in_truce_zone(pos: Vector3, grotto: Vector3, home: Vector3) -> bool:
	var centers: Array[Vector3] = [
		Region.ORLOV_SLIP,
		grotto,
		home,
		Region.KILN_SLIP,
		Charter.HARBOR,
		Region.RAFT_DESK,
		Region.NEEDLEHAVEN,
		Region.BELLWATER,
	]
	for c in centers:
		if Vector2(pos.x - c.x, pos.z - c.z).length() <= TRUCE_RADIUS:
			return true
	return false

func start_plane_contract(kind: int) -> Dictionary:
	if active():
		return {"ok": false, "message": "Finish your active Port Orlov consignment before taking another."}
	if kind == Contract.NAPHTHA_PEACEFUL:
		visited = true
		active_contract = Contract.NAPHTHA_PEACEFUL
		intercepted_by_nell = false
		return {
			"ok": true,
			"message": "Vance: Sealed naphtha valves aboard (380 kg). Clean sea-level lane to Wren’s Grotto — +%d scrip on tally." % PEACEFUL_PAY,
		}
	if kind == Contract.BLOCKADE_CONTESTED:
		visited = true
		active_contract = Contract.BLOCKADE_CONTESTED
		intercepted_by_nell = false
		return {
			"ok": true,
			"message": "Vance: Charter tariff run loaded (320 kg, +%d scrip). Fair warning: Red-Pennant scouts are past the truce buoys — fly fast or launch Nell [U]!" % BLOCKADE_PAY,
		}
	return {"ok": false, "message": "Unknown Port Orlov contract."}

func start_mast_bulk() -> Dictionary:
	if active():
		return {"ok": false, "message": "Finish your active Port Orlov consignment first."}
	visited = true
	active_contract = Contract.MAST_BULK
	intercepted_by_nell = false
	return {
		"ok": true,
		"message": "Vance: Bulk Charter naphtha drums secured beneath Cormorant. Cast off [U] and make fast at Wren’s high mast for +%d scrip." % MAST_BULK_PAY,
	}

func stand_down() -> String:
	if not active():
		return ""
	active_contract = Contract.NONE
	intercepted_by_nell = false
	return "Vance: Consignment logged off the slate. Port Orlov cranes stay open whenever you’re ready."

func can_deliver_plane(pos: Vector3, speed: float, wet: bool, grotto: Vector3) -> bool:
	if not plane_active() or not wet or speed > 12.0:
		return false
	return Vector2(pos.x - grotto.x, pos.z - grotto.z).length() <= 45.0

func deliver_plane(pos: Vector3, speed: float, wet: bool, grotto: Vector3) -> Dictionary:
	if not can_deliver_plane(pos, speed, wet, grotto):
		return {}
	var kind := active_contract
	var had_nell := intercepted_by_nell
	active_contract = Contract.NONE
	intercepted_by_nell = false
	var pay := PEACEFUL_PAY
	if kind == Contract.BLOCKADE_CONTESTED:
		pay = BLOCKADE_PAY + (WINGMAN_ESCORT_BONUS if had_nell else 0)
		completed_blockade += 1
	else:
		completed_peaceful += 1
	total_earned += pay
	var bonus_note := " (includes +%d Nell Intercept bonus)" % WINGMAN_ESCORT_BONUS if (kind == Contract.BLOCKADE_CONTESTED and had_nell) else ""
	var msg := "Vance: Wren’s slip tallied the Port Orlov manifest — +%d scrip%s!" % [pay, bonus_note]
	return {"pay": pay, "kind": kind, "intercepted": had_nell, "message": msg}

func deliver_mast_bulk() -> Dictionary:
	if not mast_bulk_active():
		return {}
	active_contract = Contract.NONE
	intercepted_by_nell = false
	completed_mast += 1
	total_earned += MAST_BULK_PAY
	return {
		"pay": MAST_BULK_PAY,
		"message": "Wren: Cormorant’s Crown bulk consignment from Port Orlov logged at the high mast — +%d scrip!" % MAST_BULK_PAY,
	}

func record() -> Dictionary:
	return {
		"visited": visited,
		"active_contract": active_contract,
		"intercepted_by_nell": intercepted_by_nell,
		"completed_peaceful": completed_peaceful,
		"completed_blockade": completed_blockade,
		"completed_mast": completed_mast,
		"total_earned": total_earned,
	}

func restore(data: Dictionary, passage_occupied := false) -> bool:
	if data.is_empty():
		return true
	var vis: Variant = data.get("visited", false)
	var inter: Variant = data.get("intercepted_by_nell", false)
	if typeof(vis) != TYPE_BOOL or typeof(inter) != TYPE_BOOL:
		return false
	var ac: Variant = data.get("active_contract", Contract.NONE)
	if typeof(ac) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(ac)) or int(ac) != float(ac) \
		or int(ac) < Contract.NONE or int(ac) > Contract.MAST_BULK:
		return false
	for f in ["completed_peaceful", "completed_blockade", "completed_mast", "total_earned"]:
		var v: Variant = data.get(f, 0)
		if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)) or int(v) != float(v) or int(v) < 0:
			return false
	if int(ac) == Contract.MAST_BULK and not passage_occupied:
		return false
	visited = bool(vis)
	active_contract = int(ac)
	intercepted_by_nell = bool(inter) and active_contract == Contract.BLOCKADE_CONTESTED
	completed_peaceful = int(data.get("completed_peaceful", 0))
	completed_blockade = int(data.get("completed_blockade", 0))
	completed_mast = int(data.get("completed_mast", 0))
	total_earned = int(data.get("total_earned", 0))
	return true
