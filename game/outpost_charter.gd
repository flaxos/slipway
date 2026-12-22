extends RefCounted
## Phase E6 authoritative state:
## 1) Wayfarer Mobile Floating Outpost Barge + Modular Salvage Derrick (4 deep-water anchorages)
## 2) CSS Ironwake Brass Charter Twin-Hull Armored Dirigible Crown patrol & mid-air Sky-Mail snag
## 3) Opt-in Guild Acoustic Distress Flare open-sea rescue (with Nell Wingman Cover bonus)

const Region = preload("res://game/region.gd")

const WAYFARER_COST := 320
const DERRICK_COST := 180
const TRANSIT_SECONDS := 45.0
const TRUCE_RADIUS := 100.0
const DERRICK_DISPATCH_SCALE := 0.80

const SKYMAIL_MASS := 120.0
const SKYMAIL_PAY := 155
const SKYMAIL_COOLDOWN := 55.0

const SOS_MASS := 180.0
const SOS_BASE_PAY := 175
const SOS_COVER_BONUS := 45

const ANCHORAGES := [
	{"id": "kettle_lee", "name": "Kettle Lee", "pos": Vector3(-235.0, 0.9, -230.0)},
	{"id": "orlov_shelf", "name": "Orlov Shelf", "pos": Vector3(-830.0, 0.9, -1080.0)},
	{"id": "kiln_sound", "name": "Kiln Sound", "pos": Vector3(655.0, 0.9, -460.0)},
	{"id": "bellwater_sound", "name": "Bellwater Sound", "pos": Vector3(-260.0, 0.9, -1820.0)},
]

const SOS_SITES := [
	{"id": "kettle_south", "name": "Kettle South Shoal", "pos": Vector3(-290.0, 0.9, -115.0)},
	{"id": "west_drift", "name": "West Drift Channel", "pos": Vector3(-680.0, 0.9, -760.0)},
	{"id": "east_caldera", "name": "East Caldera Reach", "pos": Vector3(385.0, 0.9, -95.0)},
]

enum SosStage { NONE, SIGNAL, ABOARD }

# Wayfarer mobile floating outpost state
var owned := false
var derrick_built := false
var anchor_id := "kettle_lee"
var from_anchor := ""
var departed := 0.0
var transit_duration := 0.0

# CSS Ironwake Crown-layer Sky-Mail state
var mail_aboard := false
var mail_cooldown_until := 0.0
var sky_mails := 0

# Opt-in Guild Distress Flare state
var sos_stage: int = SosStage.NONE
var sos_site_idx := 0
var sos_cover_bonus := false
var sos_rescues := 0

var total_earned := 0
var spent_outpost := 0

static func anchor_spec(id: String) -> Dictionary:
	for a in ANCHORAGES:
		if a["id"] == id:
			return a
	return {}

static func anchor_pos(id: String) -> Vector3:
	var spec := anchor_spec(id)
	return spec.get("pos", ANCHORAGES[0]["pos"])

static func anchor_name(id: String) -> String:
	var spec := anchor_spec(id)
	return str(spec.get("name", "Kettle Lee"))

static func next_anchor_id(current_id: String) -> String:
	for i in ANCHORAGES.size():
		if ANCHORAGES[i]["id"] == current_id:
			return str(ANCHORAGES[(i + 1) % ANCHORAGES.size()]["id"])
	return str(ANCHORAGES[0]["id"])

func in_transit(clock: float) -> bool:
	return owned and not from_anchor.is_empty() and transit_duration > 0.0 and clock < departed + transit_duration

func transit_remaining(clock: float) -> float:
	if not in_transit(clock):
		return 0.0
	return maxf(0.0, departed + transit_duration - clock)

func transit_progress(clock: float) -> float:
	if not owned or from_anchor.is_empty() or transit_duration <= 0.0:
		return 1.0
	return clampf((clock - departed) / transit_duration, 0.0, 1.0)

func world_pos(clock: float) -> Vector3:
	if not owned:
		return Vector3.ZERO
	if in_transit(clock):
		var p0 := anchor_pos(from_anchor)
		var p1 := anchor_pos(anchor_id)
		return p0.lerp(p1, smoothstep(0.0, 1.0, transit_progress(clock)))
	return anchor_pos(anchor_id)

func world_yaw(clock: float) -> float:
	if in_transit(clock):
		var d := anchor_pos(anchor_id) - anchor_pos(from_anchor)
		if d.length_squared() > 1.0:
			return atan2(d.x, -d.z)
	return 0.35

func anchored(clock: float) -> bool:
	return owned and not in_transit(clock)

func dispatch_speed_scale() -> float:
	return DERRICK_DISPATCH_SCALE if (owned and derrick_built) else 1.0

func cargo_mass() -> float:
	var m := 0.0
	if mail_aboard:
		m += SKYMAIL_MASS
	if sos_stage == SosStage.ABOARD:
		m += SOS_MASS
	return m

func buy_wayfarer(available_scrip: int, staffed: bool) -> Dictionary:
	if owned:
		return {"ok": false, "message": "Wayfarer Mobile Outpost Barge is already in your fleet."}
	if not staffed:
		return {"ok": false, "message": "Bring Iona home (Night Watch) before commissioning a mobile outpost barge."}
	if available_scrip < WAYFARER_COST:
		return {"ok": false, "message": "Wayfarer Mobile Outpost needs %d scrip (%d available)." % [WAYFARER_COST, available_scrip]}
	owned = true
	anchor_id = "kettle_lee"
	from_anchor = ""
	departed = 0.0
	transit_duration = 0.0
	spent_outpost += WAYFARER_COST
	return {
		"ok": true,
		"bought": true,
		"cost": WAYFARER_COST,
		"message": "Iona: Wayfarer Mobile Outpost Barge anchored at Kettle Lee (-%d scrip)! Relocate her anytime from the Chart Table [M → 5]." % WAYFARER_COST,
	}

func buy_derrick(available_scrip: int) -> Dictionary:
	if not owned:
		return {"ok": false, "message": "Commission the Wayfarer Mobile Outpost Barge first."}
	if derrick_built:
		return {"ok": false, "message": "Wayfarer’s Modular Salvage Derrick is already mounted."}
	if available_scrip < DERRICK_COST:
		return {"ok": false, "message": "Wayfarer Salvage Derrick needs %d scrip (%d available)." % [DERRICK_COST, available_scrip]}
	derrick_built = true
	spent_outpost += DERRICK_COST
	return {
		"ok": true,
		"bought": true,
		"cost": DERRICK_COST,
		"message": "Wren: Salvage Derrick bolted to Wayfarer (-%d scrip)! Crack Blink-Island Vaults right at the barge & speed up crew dispatches 20%%." % DERRICK_COST,
	}

func start_relocate(target_anchor: String, clock: float) -> Dictionary:
	if not owned:
		return {"ok": false, "message": "Commission Wayfarer Mobile Outpost (Tab → 9 → 5) first."}
	if in_transit(clock):
		return {"ok": false, "message": "Wayfarer is already steaming to %s (%ds left)." % [anchor_name(anchor_id), ceili(transit_remaining(clock))]}
	var dest := target_anchor if not anchor_spec(target_anchor).is_empty() else next_anchor_id(anchor_id)
	if dest == anchor_id:
		dest = next_anchor_id(anchor_id)
	from_anchor = anchor_id
	anchor_id = dest
	departed = clock
	transit_duration = TRANSIT_SECONDS
	return {
		"ok": true,
		"dest": dest,
		"message": "Iona: Wayfarer weighing anchor — steaming from %s to %s (%ds)." % [anchor_name(from_anchor), anchor_name(anchor_id), int(TRANSIT_SECONDS)],
	}

func advance_transit(clock: float) -> String:
	if owned and not from_anchor.is_empty() and not in_transit(clock):
		from_anchor = ""
		departed = 0.0
		transit_duration = 0.0
		return "Iona: Wayfarer Mobile Outpost anchored at %s! Lanterns lit, truce buoys deployed & Workshop open." % anchor_name(anchor_id)
	return ""

func at_wayfarer(pos: Vector3, speed: float, wet: bool, clock: float) -> bool:
	if not anchored(clock) or not wet or speed > 8.0:
		return false
	var wp := world_pos(clock)
	return Vector2(pos.x - wp.x, pos.z - wp.z).length() <= 34.0

func in_wayfarer_truce(pos: Vector3, clock: float) -> bool:
	if not anchored(clock):
		return false
	var wp := world_pos(clock)
	return Vector2(pos.x - wp.x, pos.z - wp.z).length() <= TRUCE_RADIUS

# --- CSS Ironwake Brass Charter Twin-Hull Armored Dirigible (Crown Layer @ 108m) ---
static func convoy_pose(clock: float) -> Dictionary:
	var period := 240.0
	var ang := fposmod(maxf(0.0, clock) / period, 1.0) * TAU
	var center := Vector3(-520.0, 108.0, -940.0)
	var rx := 420.0
	var rz := 260.0
	var pos := Vector3(center.x + cos(ang) * rx, center.y + sin(ang * 2.0) * 3.5, center.z + sin(ang) * rz)
	var d_ang := TAU / period
	var vel := Vector3(-sin(ang) * rx * d_ang, cos(ang * 2.0) * 7.0 * d_ang, cos(ang) * rz * d_ang)
	var yaw := atan2(vel.x, -vel.z)
	return {"pos": pos, "yaw": yaw, "vel": vel}

func mail_hook_pos(clock: float) -> Vector3:
	var p := convoy_pose(clock)
	var pos: Vector3 = p["pos"]
	var yaw: float = float(p["yaw"])
	var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
	return pos - fwd * 14.0 - Vector3.UP * 7.5

func mail_available(clock: float) -> bool:
	return not mail_aboard and clock >= mail_cooldown_until

func can_snag_mail(pos: Vector3, wet: bool, clock: float) -> bool:
	if wet or not mail_available(clock):
		return false
	return pos.distance_to(mail_hook_pos(clock)) <= 58.0

func snag_mail(pos: Vector3, wet: bool, clock: float) -> Dictionary:
	if not can_snag_mail(pos, wet, clock):
		return {}
	mail_aboard = true
	return {
		"ok": true,
		"message": "Vance: Clean Crown-layer pass off CSS Ironwake! 120 kg Sky-Mail aboard — deliver afloat at Wren’s, Port Orlov, or Wayfarer (+%d scrip)." % SKYMAIL_PAY,
	}

func can_deliver_mail(pos: Vector3, speed: float, wet: bool, grotto_pos: Vector3, clock: float) -> bool:
	if not mail_aboard or not wet or speed > 12.0:
		return false
	if Vector2(pos.x - grotto_pos.x, pos.z - grotto_pos.z).length() <= 45.0:
		return true
	if Vector2(pos.x - Region.ORLOV_SLIP.x, pos.z - Region.ORLOV_SLIP.z).length() <= 45.0:
		return true
	return at_wayfarer(pos, speed, wet, clock)

func deliver_mail(pos: Vector3, speed: float, wet: bool, grotto_pos: Vector3, clock: float) -> Dictionary:
	if not can_deliver_mail(pos, speed, wet, grotto_pos, clock):
		return {}
	mail_aboard = false
	mail_cooldown_until = clock + SKYMAIL_COOLDOWN
	sky_mails += 1
	total_earned += SKYMAIL_PAY
	var who := "Iona" if at_wayfarer(pos, speed, wet, clock) else ("Vance" if Vector2(pos.x - Region.ORLOV_SLIP.x, pos.z - Region.ORLOV_SLIP.z).length() <= 45.0 else "Wren")
	return {
		"pay": SKYMAIL_PAY,
		"message": "%s: Crown Sky-Mail pouch from CSS Ironwake logged intact — +%d scrip!" % [who, SKYMAIL_PAY],
	}

func drop_mail() -> String:
	if not mail_aboard:
		return ""
	mail_aboard = false
	return "Crown Sky-Mail consignment stood down."

# --- Opt-In Guild Acoustic Distress Flare Rescue ---
func sos_active() -> bool:
	return sos_stage != SosStage.NONE

func current_sos_site() -> Dictionary:
	return SOS_SITES[posmod(sos_site_idx, SOS_SITES.size())]

func accept_sos(staffed: bool) -> Dictionary:
	if not staffed:
		return {"ok": false, "message": "Bring Iona home (Night Watch) before answering open-sea Guild Distress Flares."}
	if sos_active():
		return {"ok": false, "message": "Distress rescue already underway (%s)." % str(current_sos_site()["name"])}
	sos_stage = SosStage.SIGNAL
	sos_cover_bonus = false
	var site := current_sos_site()
	return {
		"ok": true,
		"site": site,
		"message": "Plover: Acoustic Distress Flare spotted at %s! Splash down by the raft [F] — bring them to Wren’s or Wayfarer (+%d scrip; +%d with Nell Cover)." % [
			str(site["name"]), SOS_BASE_PAY, SOS_COVER_BONUS],
	}

func stand_down_sos() -> String:
	if not sos_active():
		return ""
	sos_stage = SosStage.NONE
	sos_cover_bonus = false
	return "Plover: Guild launch will relieve that distress channel. Standing down SOS call."

func can_pickup_sos(pos: Vector3, speed: float, wet: bool) -> bool:
	if sos_stage != SosStage.SIGNAL or not wet or speed > 8.0:
		return false
	var spos: Vector3 = current_sos_site()["pos"]
	return Vector2(pos.x - spos.x, pos.z - spos.z).length() <= 28.0

func pickup_sos(pos: Vector3, speed: float, wet: bool, wingman_cover: bool) -> Dictionary:
	if not can_pickup_sos(pos, speed, wet):
		return {}
	sos_stage = SosStage.ABOARD
	sos_cover_bonus = wingman_cover
	var cover_txt := " Nell’s Cover flares kept the swell lit (+%d bonus)!" % SOS_COVER_BONUS if wingman_cover else ""
	return {
		"ok": true,
		"message": "Plover: Downed freelancer aboard (180 kg)!%s Bring them to Wren’s Grotto or Wayfarer Outpost." % cover_txt,
	}

func can_deliver_sos(pos: Vector3, speed: float, wet: bool, grotto_pos: Vector3, clock: float) -> bool:
	if sos_stage != SosStage.ABOARD or not wet or speed > 12.0:
		return false
	if Vector2(pos.x - grotto_pos.x, pos.z - grotto_pos.z).length() <= 45.0:
		return true
	return at_wayfarer(pos, speed, wet, clock)

func deliver_sos(pos: Vector3, speed: float, wet: bool, grotto_pos: Vector3, clock: float) -> Dictionary:
	if not can_deliver_sos(pos, speed, wet, grotto_pos, clock):
		return {}
	var pay := SOS_BASE_PAY + (SOS_COVER_BONUS if sos_cover_bonus else 0)
	var covered := sos_cover_bonus
	sos_stage = SosStage.NONE
	sos_cover_bonus = false
	sos_site_idx = (sos_site_idx + 1) % SOS_SITES.size()
	sos_rescues += 1
	total_earned += pay
	var where := ("Wayfarer Outpost (%s)" % anchor_name(anchor_id)) if at_wayfarer(pos, speed, wet, clock) else "Wren’s Grotto"
	var cov_note := " (includes +%d Nell Cover bonus)" % SOS_COVER_BONUS if covered else ""
	return {
		"pay": pay,
		"message": "Iona: Downed crew safe ashore at %s! Guild salvage bonus +%d scrip%s." % [where, pay, cov_note],
	}

func record() -> Dictionary:
	return {
		"owned": owned,
		"derrick_built": derrick_built,
		"anchor_id": anchor_id,
		"from_anchor": from_anchor,
		"departed": departed,
		"transit_duration": transit_duration,
		"mail_aboard": mail_aboard,
		"mail_cooldown_until": mail_cooldown_until,
		"sky_mails": sky_mails,
		"sos_stage": sos_stage,
		"sos_site_idx": sos_site_idx,
		"sos_cover_bonus": sos_cover_bonus,
		"sos_rescues": sos_rescues,
		"total_earned": total_earned,
		"spent_outpost": spent_outpost,
	}

func restore(data: Dictionary, staffed: bool, clock: float) -> bool:
	if data.is_empty():
		return true
	for bf in ["owned", "derrick_built", "mail_aboard", "sos_cover_bonus"]:
		if typeof(data.get(bf, false)) != TYPE_BOOL:
			return false
	var n_owned := bool(data.get("owned", false))
	var n_derrick := bool(data.get("derrick_built", false))
	if n_derrick and not n_owned:
		return false
	if n_owned and not staffed:
		return false
	var n_anchor: Variant = data.get("anchor_id", "kettle_lee")
	var n_from: Variant = data.get("from_anchor", "")
	if not n_anchor is String or anchor_spec(n_anchor).is_empty():
		return false
	if not n_from is String or (not n_from.is_empty() and (not n_owned or anchor_spec(n_from).is_empty())):
		return false
	for flt_k in ["departed", "transit_duration", "mail_cooldown_until"]:
		var fv: Variant = data.get(flt_k, 0.0)
		if typeof(fv) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(fv)) or float(fv) < 0.0:
			return false
	var n_dep := float(data.get("departed", 0.0))
	var n_dur := float(data.get("transit_duration", 0.0))
	if not n_from.is_empty() and (n_dur <= 0.0 or n_dep > clock + 1.0):
		return false
	for int_k in ["sky_mails", "sos_stage", "sos_site_idx", "sos_rescues", "total_earned", "spent_outpost"]:
		var iv: Variant = data.get(int_k, 0)
		if typeof(iv) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(iv)) or int(iv) != float(iv) or int(iv) < 0:
			return false
	var n_sos := int(data.get("sos_stage", SosStage.NONE))
	var n_idx := int(data.get("sos_site_idx", 0))
	if n_sos < SosStage.NONE or n_sos > SosStage.ABOARD or n_idx >= SOS_SITES.size():
		return false
	if n_sos != SosStage.NONE and not staffed:
		return false
	owned = n_owned
	derrick_built = n_derrick
	anchor_id = n_anchor
	from_anchor = n_from
	departed = n_dep
	transit_duration = n_dur
	mail_aboard = bool(data.get("mail_aboard", false))
	mail_cooldown_until = float(data.get("mail_cooldown_until", 0.0))
	sky_mails = int(data.get("sky_mails", 0))
	sos_stage = n_sos
	sos_site_idx = n_idx
	sos_cover_bonus = bool(data.get("sos_cover_bonus", false))
	sos_rescues = int(data.get("sos_rescues", 0))
	total_earned = int(data.get("total_earned", 0))
	spent_outpost = int(data.get("spent_outpost", 0))
	advance_transit(clock)
	return true
