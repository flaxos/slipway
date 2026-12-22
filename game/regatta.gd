extends RefCounted
## The Verdigris Cup seaplane pylon racing circuit, Gannet Mk.II Skimmer float-racer,
## and 6-landmark Archipelago Postcard Expedition Logbook.

const Region = preload("res://game/region.gd")

const GANNET_ID := "gannet"
const GANNET_NAME := "Gannet Mk.II"
const GANNET_COST := 290
const POSTCARD_PAY := 45
const MASTERY_BONUS := 150
const REPEAT_RACE_PAY := 25
const GATE_RADIUS := 30.0
const GATE_ALT_TOL := 24.0

const COURSES := [
	{
		"id": "lagoon_sprint",
		"name": "Lagoon Sprint",
		"gold": 68.0,
		"silver": 88.0,
		"gold_pay": 120,
		"silver_pay": 75,
		"bronze_pay": 40,
		"summary": "5 gates · Jack’s → Needlehaven → Crown → Wren’s → Jack’s · Gold < 1:08",
		"gates": [
			Vector3(0.0, 24.0, -195.0),
			Vector3(-35.0, 28.0, -450.0),
			Vector3(18.0, 56.0, -565.0),
			Vector3(120.0, 32.0, -290.0),
			Vector3(4.0, 22.0, -18.0),
		],
	},
	{
		"id": "caldera_ridge",
		"name": "Caldera Ridge Cup",
		"gold": 98.0,
		"silver": 122.0,
		"gold_pay": 185,
		"silver_pay": 115,
		"bronze_pay": 60,
		"summary": "6 gates · Wren’s → Kettle → Lampwick → Crown → East Reach → Wren’s · Gold < 1:38",
		"gates": [
			Vector3(-12.0, 26.0, -355.0),
			Vector3(-158.0, 24.0, -410.0),
			Vector3(-170.0, 34.0, -680.0),
			Vector3(10.0, 62.0, -580.0),
			Vector3(240.0, 36.0, -320.0),
			Vector3(82.0, 24.0, -335.0),
		],
	},
]

const LANDMARKS := [
	{"id": "jacks", "name": "Barnacle Jack’s & The Bent Prop", "pos": Vector3(0.0, 0.9, 10.0)},
	{"id": "wrens", "name": "Wren’s Cliffside Grotto", "pos": Vector3(106.0, 0.9, -343.0)},
	{"id": "crown", "name": "Crown Relay Spire", "pos": Vector3(0.0, 33.0, -575.0)},
	{"id": "far_lantern", "name": "Far Lantern Raft Collective", "pos": Region.RAFT_DESK},
	{"id": "kiln_bay", "name": "Kiln Bay & Cinder Bell", "pos": Region.KILN_SLIP},
	{"id": "port_orlov", "name": "Port Orlov Citadel", "pos": Region.ORLOV_SLIP},
]

var gannet_owned := false
var gannet_active := false

var active_course := ""
var gate_index := 0
var elapsed := 0.0

var best_times: Dictionary = {}
var medals: Dictionary = {}
var postcards: Array[String] = []
var mastery_claimed := false
var races_finished := 0
var total_earned := 0
var spent_regatta := 0

static func course_spec(id: String) -> Dictionary:
	for c in COURSES:
		if c["id"] == id:
			return c
	return {}

static func landmark_spec(id: String) -> Dictionary:
	for lm in LANDMARKS:
		if lm["id"] == id:
			return lm
	return {}

static func format_time(sec: float) -> String:
	var mins := int(floor(maxf(0.0, sec) / 60.0))
	var rem := maxf(0.0, sec) - float(mins) * 60.0
	return "%d:%04.1f" % [mins, rem]

func racing() -> bool:
	return not active_course.is_empty()

func current_gates() -> Array:
	var spec := course_spec(active_course)
	if spec.is_empty():
		return []
	return spec["gates"]

func current_gate_pos() -> Vector3:
	var gates := current_gates()
	if gate_index >= 0 and gate_index < gates.size():
		return gates[gate_index]
	return Vector3.ZERO

func next_gate_pos() -> Vector3:
	var gates := current_gates()
	if gate_index + 1 >= 0 and gate_index + 1 < gates.size():
		return gates[gate_index + 1]
	return Vector3.ZERO

func buy_gannet(available_scrip: int) -> Dictionary:
	if gannet_owned:
		return {"ok": false, "message": "Gannet Mk.II Skimmer is already moored at Jack’s Racing Slip."}
	if available_scrip < GANNET_COST:
		return {"ok": false, "message": "Gannet Mk.II Skimmer needs %d scrip (%d available)." % [GANNET_COST, available_scrip]}
	gannet_owned = true
	spent_regatta += GANNET_COST
	return {
		"ok": true,
		"cost": GANNET_COST,
		"message": "Sera: Sleek crimson Gannet Mk.II is floating at Jack’s Racing Slip (-%d scrip)! Board via F at her slip or T → 6." % GANNET_COST,
	}

func board_gannet() -> Dictionary:
	if not gannet_owned:
		return {"ok": false, "message": "Commission the Gannet Mk.II Skimmer at The Bent Prop first."}
	if gannet_active:
		return {"ok": false, "message": "You are already piloting Gannet Mk.II."}
	gannet_active = true
	return {"ok": true, "message": "Jack: Four-blade brass prop singing — Gannet Mk.II Skimmer is all yours!"}

func return_from_gannet(small_name: String) -> Dictionary:
	if not gannet_active:
		return {"ok": false, "message": "You are not currently piloting Gannet Mk.II."}
	if racing():
		return {"ok": false, "message": "Finish or withdraw from the active Verdigris Cup race first."}
	gannet_active = false
	return {"ok": true, "message": "Jack: Gannet Mk.II tied off at the racing slip. %s ready on the water." % small_name}

func start_race(course_id: String) -> Dictionary:
	var spec := course_spec(course_id)
	if spec.is_empty():
		return {"ok": false, "message": "Unknown Verdigris Cup circuit."}
	if racing():
		return {"ok": false, "message": "Already racing %s (press X to withdraw)." % str(course_spec(active_course).get("name", ""))}
	active_course = course_id
	gate_index = 0
	elapsed = 0.0
	return {
		"ok": true,
		"course": str(spec["name"]),
		"message": "Sera: Verdigris Cup — %s! Slice through Gate 1/%d; beat %s for Gold!" % [
			str(spec["name"]), (spec["gates"] as Array).size(), format_time(float(spec["gold"]))],
	}

func withdraw_race() -> String:
	if not racing():
		return ""
	var cname := str(course_spec(active_course).get("name", "race"))
	active_course = ""
	gate_index = 0
	elapsed = 0.0
	return "Sera: %s clock waved off. Line up at The Bent Prop whenever you want another crack." % cname

func _medal_rank(m: String) -> int:
	match m:
		"gold": return 3
		"silver": return 2
		"bronze": return 1
	return 0

func _medal_pay(spec: Dictionary, m: String) -> int:
	match m:
		"gold": return int(spec["gold_pay"])
		"silver": return int(spec["silver_pay"])
		"bronze": return int(spec["bronze_pay"])
	return 0

func tick_race(dt: float, player_pos: Vector3) -> Dictionary:
	# Returns {} or {"event": "gate"|"finish", ...}
	if not racing():
		return {}
	elapsed += dt
	var gates := current_gates()
	if gate_index >= gates.size():
		return {}
	var target: Vector3 = gates[gate_index]
	var flat := Vector2(player_pos.x - target.x, player_pos.z - target.z).length()
	if flat <= GATE_RADIUS and absf(player_pos.y - target.y) <= GATE_ALT_TOL:
		gate_index += 1
		if gate_index < gates.size():
			return {
				"event": "gate",
				"passed": gate_index,
				"total": gates.size(),
				"elapsed": elapsed,
			}
		# Finished the Verdigris Cup circuit!
		var cid := active_course
		var spec := course_spec(cid)
		var finish_time := elapsed
		active_course = ""
		gate_index = 0
		elapsed = 0.0
		races_finished += 1
		var medal := "bronze"
		if finish_time <= float(spec["gold"]):
			medal = "gold"
		elif finish_time <= float(spec["silver"]):
			medal = "silver"
		var prev_medal := str(medals.get(cid, ""))
		var pay := REPEAT_RACE_PAY
		if _medal_rank(medal) > _medal_rank(prev_medal):
			pay = _medal_pay(spec, medal) - _medal_pay(spec, prev_medal)
			medals[cid] = medal
		var is_pb := not best_times.has(cid) or finish_time < float(best_times[cid])
		if is_pb:
			best_times[cid] = snappedf(finish_time, 0.1)
		total_earned += pay
		var medal_label := medal.to_upper()
		var pb_tag := " · NEW RECORD!" if is_pb else ""
		var msg := "Sera: %s finished in %s — %s MEDAL%s (+%d scrip)!" % [
			str(spec["name"]), format_time(finish_time), medal_label, pb_tag, pay]
		return {
			"event": "finish",
			"course_id": cid,
			"medal": medal,
			"time": finish_time,
			"pay": pay,
			"pb": is_pb,
			"message": msg,
		}
	return {}

func nearest_landmark(pos: Vector3, max_dist := 280.0) -> Dictionary:
	var best := {}
	var best_d := max_dist
	for lm in LANDMARKS:
		var p: Vector3 = lm["pos"]
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d < best_d:
			best_d = d
			best = lm
	return best

func snap_postcard(pos: Vector3) -> Dictionary:
	var lm := nearest_landmark(pos, 280.0)
	if lm.is_empty():
		return {"ok": false, "message": "Fly within 280 m of an archipelago landmark in Postcard view [C] to stamp a postcard."}
	var lid: String = str(lm["id"])
	var lname: String = str(lm["name"])
	if lid in postcards:
		return {"ok": false, "already": true, "id": lid, "message": "Postcard already stamped for %s (%d/%d collected)." % [lname, postcards.size(), LANDMARKS.size()]}
	postcards.append(lid)
	var pay := POSTCARD_PAY
	var bonus := false
	if postcards.size() == LANDMARKS.size() and not mastery_claimed:
		mastery_claimed = true
		pay += MASTERY_BONUS
		bonus = true
	total_earned += pay
	var msg := "Wren: Postcard stamped — %s (%d/%d, +%d scrip)!" % [lname, postcards.size(), LANDMARKS.size(), pay]
	if bonus:
		msg = "Wren: All 6 Archipelago Postcards stamped — Master Pilot commendation! +%d scrip!" % pay
	return {"ok": true, "id": lid, "name": lname, "pay": pay, "mastery": bonus, "message": msg}

func pace_racer_pose() -> Dictionary:
	if not racing():
		return {}
	var spec := course_spec(active_course)
	var gates: Array = spec["gates"]
	var gold_sec: float = float(spec["gold"])
	var total_segs := gates.size()
	var progress := clampf(elapsed / maxf(1.0, gold_sec * 1.03), 0.0, 0.999)
	var seg_f := progress * float(total_segs)
	var idx := mini(int(floor(seg_f)), total_segs - 1)
	var local_t := seg_f - float(idx)
	var p0: Vector3 = (gates[idx - 1] if idx > 0 else (gates[0] + Vector3(0.0, 0.0, 140.0)))
	var p1: Vector3 = gates[idx]
	var pos := p0.lerp(p1, local_t)
	var dir := (p1 - p0).normalized()
	var yaw := atan2(dir.x, -dir.z)
	return {"pos": pos, "yaw": yaw, "dir": dir}

func record() -> Dictionary:
	return {
		"gannet_owned": gannet_owned,
		"gannet_active": gannet_active,
		"best_times": best_times.duplicate(),
		"medals": medals.duplicate(),
		"postcards": postcards.duplicate(),
		"mastery_claimed": mastery_claimed,
		"races_finished": races_finished,
		"total_earned": total_earned,
		"spent_regatta": spent_regatta,
	}

func restore(data: Dictionary, sovereign_active := false) -> bool:
	if data.is_empty():
		return true
	for bf in ["gannet_owned", "gannet_active", "mastery_claimed"]:
		if typeof(data.get(bf, false)) != TYPE_BOOL:
			return false
	var g_own: bool = bool(data.get("gannet_owned", false))
	var g_act: bool = bool(data.get("gannet_active", false))
	if g_act and not g_own:
		return false
	if g_act and sovereign_active:
		return false
	for inf in ["races_finished", "total_earned", "spent_regatta"]:
		var v: Variant = data.get(inf, 0)
		if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)) or int(v) != float(v) or int(v) < 0:
			return false
	var valid_courses := ["lagoon_sprint", "caldera_ridge"]
	var raw_bt: Variant = data.get("best_times", {})
	if not raw_bt is Dictionary:
		return false
	var clean_bt: Dictionary = {}
	for k in raw_bt:
		if not k is String or not k in valid_courses:
			return false
		var tv: Variant = raw_bt[k]
		if typeof(tv) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(tv)) or float(tv) <= 0.0:
			return false
		clean_bt[k] = float(tv)
	var raw_m: Variant = data.get("medals", {})
	if not raw_m is Dictionary:
		return false
	var clean_m: Dictionary = {}
	for k in raw_m:
		if not k is String or not k in valid_courses:
			return false
		var mv: Variant = raw_m[k]
		if not mv is String or mv not in ["bronze", "silver", "gold"]:
			return false
		clean_m[k] = mv
	var valid_lm := ["jacks", "wrens", "crown", "far_lantern", "kiln_bay", "port_orlov"]
	var raw_pc: Variant = data.get("postcards", [])
	if not raw_pc is Array:
		return false
	var clean_pc: Array[String] = []
	for item in raw_pc:
		if not item is String or not item in valid_lm or item in clean_pc:
			return false
		clean_pc.append(item)
	gannet_owned = g_own
	gannet_active = g_act
	best_times = clean_bt
	medals = clean_m
	postcards = clean_pc
	mastery_claimed = bool(data.get("mastery_claimed", false))
	races_finished = int(data.get("races_finished", 0))
	total_earned = int(data.get("total_earned", 0))
	spent_regatta = int(data.get("spent_regatta", 0))
	active_course = ""
	gate_index = 0
	elapsed = 0.0
	return true
