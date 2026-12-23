extends RefCounted
## Phase V2 · "Blackwater Smuggler's Run" — Continuous 4-Beat Gameplay Set-Piece & Subterranean Cave Airbase:
##   - Beat A: Sunlit Cumulonimbus Cloud-Sea & Colossal 238 m Brass-and-Iron Sky-Dreadnought (*HMS Leviathan Crown*)
##     underbelly shadow/wake pass (+95 scrip Dreadnought Wake Bonus + propwash turbulence + echoing brass horn).
##   - Beat B: Steep dive through narrow mist-shrouded inked-basalt chicane canyon (3 swaying red-and-brass speed gates)
##     & tight thread beneath the 85 m Natural Volcanic Stone Archway (+115 scrip Archway Thread Bonus).
##   - Beat C: Unbroken high-G pull-out flare & hydrodynamic ON STEP splashdown between bobbing amber flare buoys
##     on the hidden Emerald Smuggler's Lagoon (+65 scrip Hydro-Step Flare Bonus).
##   - Beat D: Taxiing through mechanized 26 m-tall Timber Blast-Doors (38 m clear opening, 34 m internal canal = 2.5x wingspan)
##     into the warm, lantern-lit Subterranean Cave Airbase (*Blackwater Grotto*) with stone-cavern reverb, overhead steel
##     bridge cranes, buoyant moored twin-float seaplanes, waving marshalling mechanics, Workshop (`Tab`), On-Foot dock walk (`E`),
##     Smuggler Mustard-Gold & Navy two-tone livery, and outbound Blackwater Heavy-Oil Contraband runs (+235 scrip)!

# Continuous north-to-south (+Z, yaw = PI) run corridor in clear southern Sunbreak waters (x = -780.0)
const CORRIDOR_X := -780.0
const CLOUD_LAUNCH_POS := Vector3(-780.0, 204.0, 1040.0)
const CLOUD_LAUNCH_YAW := PI
const DREADNOUGHT_HOME := Vector3(-780.0, 224.0, 1175.0)
const SPEED_GATES := [
	Vector3(-772.0, 148.0, 1380.0),
	Vector3(-788.0, 104.0, 1580.0),
	Vector3(-780.0, 62.0, 1780.0),
]
const ARCH_CENTER := Vector3(-780.0, 28.0, 1950.0)
const EMERALD_TOUCHDOWN := Vector3(-780.0, 0.9, 2110.0)
const BLAST_DOOR_POS := Vector3(-780.0, 0.9, 2270.0)
const CAVE_SLIP_POS := Vector3(-780.0, 0.9, 2390.0)
const CAVE_RELAUNCH_POS := Vector3(-780.0, 0.9, 2436.0)
const BRUNO_DOCK_POS := Vector3(-761.2, 1.18, 2388.0)

# Rewards & cargo
const BASE_ARRIVAL_PAY := 150
const REPEAT_ARRIVAL_PAY := 110
const WAKE_BONUS_PAY := 95
const ARCH_BONUS_PAY := 115
const STEP_BONUS_PAY := 65
const REPEAT_BONUS_SCALE := 0.55
const CONTRABAND_MASS := 290.0
const CONTRABAND_PAY := 235

# Persisted career fields
var runs_completed := 0
var best_time_sec := 0.0
var smuggler_livery_unlocked := false
var smuggler_livery_active := false
var contraband_active := false
var contraband_deliveries := 0
var total_earned := 0

# Live run-attempt telemetry (transient)
var run_active := false
var run_elapsed := 0.0
var beat_a_wake := false
var beat_b_arch := false
var beat_c_step := false
var gates_cleared := 0
var horn_sounded := false
var arch_whooshed := false
var blast_chime_played := false
var _last_z := 0.0

static func dreadnought_pos(clock: float) -> Vector3:
	# Gentle majestic station-keeping drift above the cumulonimbus canyon head so dive alignment is always thrilling & fair!
	return DREADNOUGHT_HOME + Vector3(sin(clock * 0.14) * 14.0, sin(clock * 0.32) * 2.4, cos(clock * 0.11) * 9.0)

static func dreadnought_yaw(clock: float) -> float:
	return 1.32 + sin(clock * 0.10) * 0.08

## Propwash wake intensity (0.0..1.0) directly beneath HMS Leviathan Crown's 238 m hull & 8 propellers
static func dreadnought_wake_at(pos: Vector3, clock: float) -> float:
	var dp := dreadnought_pos(clock)
	var yaw := dreadnought_yaw(clock)
	var rel := pos - dp
	var cos_y := cos(-yaw)
	var sin_y := sin(-yaw)
	var lx := rel.x * cos_y - rel.z * sin_y
	var lz := rel.x * sin_y + rel.z * cos_y
	# Hull envelope is ~34 m wide (lx), ~228 m long (lz), keel at dp.y - 18 m, wake extends 58 m below keel
	var w_lat := 1.0 - smoothstep(14.0, 42.0, absf(lx))
	var w_lon := 1.0 - smoothstep(82.0, 132.0, absf(lz))
	var dy := (dp.y - 16.0) - pos.y
	var w_vert := smoothstep(-14.0, 4.0, dy) * (1.0 - smoothstep(38.0, 68.0, dy))
	return clampf(w_lat * w_lon * w_vert, 0.0, 1.0)

## Smooth 0.18..1.0 opening ratio for the 26 m-tall mechanized Timber Blast-Doors at z = 2270
static func blast_door_open_ratio(plane_pos: Vector3) -> float:
	var hd := Vector2(plane_pos.x - BLAST_DOOR_POS.x, plane_pos.z - BLAST_DOOR_POS.z).length()
	if plane_pos.z > BLAST_DOOR_POS.z - 85.0 and plane_pos.z < 2495.0 and absf(plane_pos.x - CORRIDOR_X) < 62.0:
		return 1.0
	return clampf(0.18 + 0.82 * (1.0 - smoothstep(75.0, 290.0, hd)), 0.18, 1.0)

static func is_inside_cave(pos: Vector3) -> bool:
	return absf(pos.x - CORRIDOR_X) < 31.0 and pos.z >= 2270.0 and pos.z <= 2485.0 and pos.y <= 34.0

static func is_in_canyon_or_cove(pos: Vector3) -> bool:
	return absf(pos.x - CORRIDOR_X) < 135.0 and pos.z >= 1240.0 and pos.z <= 2490.0

static func near_cave_slip(pos: Vector3) -> bool:
	return Vector2(pos.x - CAVE_SLIP_POS.x, pos.z - CAVE_SLIP_POS.z).length() <= 32.0 and pos.z < 2418.0 and pos.y <= 4.5

static func near_cave_relaunch(pos: Vector3) -> bool:
	return Vector2(pos.x - CAVE_RELAUNCH_POS.x, pos.z - CAVE_RELAUNCH_POS.z).length() <= 18.5 and pos.y <= 4.5

static func near_bruno_on_foot(pos: Vector3) -> bool:
	return pos.distance_to(BRUNO_DOCK_POS) <= 5.2

## On-foot walkable timber docks flanking Blackwater Cave's 34 m-wide central seaplane canal!
static func walkable_cave_floor_y(p: Vector3, current_y: float) -> float:
	if p.z >= 2274.0 and p.z <= 2474.0:
		if (p.x >= -808.0 and p.x <= -796.5) or (p.x >= -763.5 and p.x <= -752.0) or (p.z >= 2444.0 and p.x >= -808.0 and p.x <= -752.0):
			if current_y <= 4.5:
				return 1.18
	return -1000.0

func cargo_mass() -> float:
	return CONTRABAND_MASS if contraband_active else 0.0

func start_cloud_dive(pos: Vector3) -> void:
	run_active = true
	run_elapsed = 0.0
	beat_a_wake = false
	beat_b_arch = false
	beat_c_step = false
	gates_cleared = 0
	horn_sounded = false
	arch_whooshed = false
	blast_chime_played = false
	_last_z = pos.z

func tick(dt: float, plane_pos: Vector3, speed: float, wet: bool, on_step: bool, roll: float, clock: float) -> Dictionary:
	var events := {}
	var wake := dreadnought_wake_at(plane_pos, clock)

	# Auto-arm the Smuggler's Run whenever a pilot flies up into the cloud-sea entry or passes under HMS Leviathan Crown!
	if not run_active and not is_inside_cave(plane_pos):
		if (wake > 0.16) or (absf(plane_pos.x - CORRIDOR_X) < 120.0 and plane_pos.z >= 1020.0 and plane_pos.z <= 1340.0 and plane_pos.y >= 175.0):
			start_cloud_dive(plane_pos)
			events["run_armed"] = true

	if wake > 0.18 and not horn_sounded:
		horn_sounded = true
		events["dreadnought_horn"] = true

	if run_active:
		run_elapsed += dt
		# Beat A: Bank beneath HMS Leviathan Crown's shadowed propwash keel!
		if not beat_a_wake and wake > 0.18 and (absf(roll) > 0.16 or speed > 22.0):
			beat_a_wake = true
			events["beat_a"] = true

		# Canyon Chicane Speed-Sense Gates (3 swaying red-and-brass marker gates)
		for g_idx in range(gates_cleared, SPEED_GATES.size()):
			var gp: Vector3 = SPEED_GATES[g_idx]
			if plane_pos.z >= gp.z - 8.0 and absf(plane_pos.x - gp.x) < 38.0 and absf(plane_pos.y - gp.y) < 62.0:
				gates_cleared = g_idx + 1
				events["gate_whoosh"] = gates_cleared
				break

		# Beat B: Thread beneath the 85 m Natural Volcanic Stone Archway (z = 1650, crown y = 54 m)!
		var crossed_arch := (_last_z <= ARCH_CENTER.z and plane_pos.z >= ARCH_CENTER.z - 4.0) or absf(plane_pos.z - ARCH_CENTER.z) <= 10.0
		if not beat_b_arch and not wet and crossed_arch and absf(plane_pos.x - ARCH_CENTER.x) <= 25.0 and plane_pos.y <= 51.0 and plane_pos.y >= 2.2:
			beat_b_arch = true
			arch_whooshed = true
			events["beat_b"] = true

		# Beat C: Unbroken flare & crisp ON STEP splashdown on the Emerald Smuggler's Lagoon (z = 1980..2265)!
		if not beat_c_step and wet and (on_step or speed >= 14.0) and plane_pos.z >= 1980.0 and plane_pos.z <= 2268.0 and absf(plane_pos.x - CORRIDOR_X) <= 46.0:
			beat_c_step = true
			events["beat_c"] = true

		# Blast-door threshold cue entering Blackwater Subterranean Cave Airbase!
		if not blast_chime_played and is_inside_cave(plane_pos):
			blast_chime_played = true
			events["entered_cave"] = true

	_last_z = plane_pos.z
	events["wake"] = wake
	return events

func settle_run_at_cave_slip() -> Dictionary:
	if not run_active and not (beat_a_wake or beat_b_arch or beat_c_step):
		return {"ok": false}
	var first_time := (runs_completed == 0)
	var base_pay := BASE_ARRIVAL_PAY if first_time else REPEAT_ARRIVAL_PAY
	var b_scale := 1.0 if first_time else REPEAT_BONUS_SCALE
	var wake_pay := int(round(float(WAKE_BONUS_PAY) * b_scale)) if beat_a_wake else 0
	var arch_pay := int(round(float(ARCH_BONUS_PAY) * b_scale)) if beat_b_arch else 0
	var step_pay := int(round(float(STEP_BONUS_PAY) * b_scale)) if beat_c_step else 0
	var payout := base_pay + wake_pay + arch_pay + step_pay

	runs_completed += 1
	total_earned += payout
	var elapsed := maxf(4.0, run_elapsed)
	if best_time_sec <= 0.01 or elapsed < best_time_sec:
		best_time_sec = elapsed

	var newly_unlocked_livery := false
	if not smuggler_livery_unlocked:
		smuggler_livery_unlocked = true
		smuggler_livery_active = true
		newly_unlocked_livery = true

	var beats_hit := int(beat_a_wake) + int(beat_b_arch) + int(beat_c_step)
	run_active = false
	beat_a_wake = false
	beat_b_arch = false
	beat_c_step = false
	gates_cleared = 0

	return {
		"ok": true,
		"payout": payout,
		"first_time": first_time,
		"beats_hit": beats_hit,
		"elapsed": elapsed,
		"unlocked_livery": newly_unlocked_livery,
	}

func accept_contraband() -> Dictionary:
	if contraband_active:
		return {"ok": false, "message": "Bruno: Blackwater Heavy-Oil Manifold (290 kg) is already strapped in your hold!"}
	contraband_active = true
	return {
		"ok": true,
		"message": "Bruno: Loaded 290 kg Blackwater Heavy-Oil Manifold! Slip it into Barnacle Jack’s or Port Orlov [F] for +%d scrip!" % CONTRABAND_PAY,
	}

func deliver_contraband(port_name: String) -> Dictionary:
	if not contraband_active:
		return {"ok": false}
	contraband_active = false
	contraband_deliveries += 1
	total_earned += CONTRABAND_PAY
	return {
		"ok": true,
		"payout": CONTRABAND_PAY,
		"message": "Jack: Quietly offloaded Bruno’s Blackwater Heavy-Oil Manifold at %s (+%d scrip)!" % [port_name, CONTRABAND_PAY],
	}

func toggle_smuggler_livery() -> Dictionary:
	if not smuggler_livery_unlocked:
		return {"ok": false, "message": "Bruno: Complete one Blackwater Canyon-to-Cave Run first to earn the Smuggler Mustard & Navy colours!"}
	smuggler_livery_active = not smuggler_livery_active
	return {
		"ok": true,
		"active": smuggler_livery_active,
		"message": "Bruno: Repainted hull in weathered Smuggler Mustard-Gold & Deep Navy!" if smuggler_livery_active else "Bruno: Restored standard Workshop livery colours.",
	}

func record() -> Dictionary:
	return {
		"runs_completed": runs_completed,
		"best_time_sec": snappedf(best_time_sec, 0.01),
		"smuggler_livery_unlocked": smuggler_livery_unlocked,
		"smuggler_livery_active": smuggler_livery_active,
		"contraband_active": contraband_active,
		"contraband_deliveries": contraband_deliveries,
		"total_earned": total_earned,
	}

func restore(raw: Variant) -> bool:
	if raw == null:
		return true
	if not (raw is Dictionary):
		return false
	var d: Dictionary = raw
	if d.is_empty():
		return true

	for k in ["runs_completed", "contraband_deliveries", "total_earned"]:
		var v: Variant = d.get(k, 0)
		if not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or int(v) < 0 or float(v) != float(int(v)):
			return false
	for bk in ["smuggler_livery_unlocked", "smuggler_livery_active", "contraband_active"]:
		if d.has(bk) and typeof(d[bk]) != TYPE_BOOL:
			return false
	var bt_raw: Variant = d.get("best_time_sec", 0.0)
	if not (typeof(bt_raw) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(bt_raw)) or float(bt_raw) < 0.0 or float(bt_raw) > 36000.0:
		return false

	var rc := int(d.get("runs_completed", 0))
	var cd := int(d.get("contraband_deliveries", 0))
	var te := int(d.get("total_earned", 0))
	var liv_u := bool(d.get("smuggler_livery_unlocked", false))
	var liv_a := bool(d.get("smuggler_livery_active", false))
	var cb_a := bool(d.get("contraband_active", false))
	var bt := float(bt_raw)

	if liv_a and not liv_u:
		return false
	if liv_u and rc <= 0:
		return false
	if rc == 0 and bt > 0.01:
		return false

	# Strict payout bound verification against forged total_earned
	var max_run_earn := 0
	if rc >= 1:
		max_run_earn += BASE_ARRIVAL_PAY + WAKE_BONUS_PAY + ARCH_BONUS_PAY + STEP_BONUS_PAY
	if rc >= 2:
		var rep_max := REPEAT_ARRIVAL_PAY + int(round(float(WAKE_BONUS_PAY) * REPEAT_BONUS_SCALE)) + int(round(float(ARCH_BONUS_PAY) * REPEAT_BONUS_SCALE)) + int(round(float(STEP_BONUS_PAY) * REPEAT_BONUS_SCALE))
		max_run_earn += (rc - 1) * rep_max
	var min_run_earn := 0
	if rc >= 1:
		min_run_earn = BASE_ARRIVAL_PAY + maxi(0, rc - 1) * REPEAT_ARRIVAL_PAY
	var min_earn := min_run_earn + cd * CONTRABAND_PAY
	var max_earn := max_run_earn + cd * CONTRABAND_PAY
	if te < min_earn or te > max_earn:
		return false

	runs_completed = rc
	best_time_sec = bt
	smuggler_livery_unlocked = liv_u
	smuggler_livery_active = liv_a
	contraband_active = cb_a
	contraband_deliveries = cd
	total_earned = te
	return true
