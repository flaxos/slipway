extends RefCounted
## Phase V1 · "The Living Slipway" Unified Harbour Gameplay Systems:
##   1. Beat 1 — Active Clutch-and-Brake Volcanic Reef Derrick Salvage (tension vs volcanic steam surges + +165 kg physical slung relic).
##   2. Beat 2 — Physical Floating Drydock Timber-Cradle Lift, Blue Arc-Welding Refit & Coral-Cooled Condenser Install.
##   3. Beat 3 — Walkable Two-Story Bent Prop Tavern Upper-Balcony Dusk Wager (Sera's Reef-to-Zeppelin challenge).
##   4. Beat 4 — Dusk Silver Rigid Zeppelin (LZ-4 Argent Spire) Low Harbour Pass & Trailing Coiled Mooring-Line Grapple.

const REEF_DERRICK_POS := Vector3(16.0, 0.9, 44.0)
const REEF_HOOK_POS := Vector3(9.2, 0.9, 44.0)
const REEF_VENT_CENTER := Vector3(25.5, 0.0, 49.5)
const DRYDOCK_CRADLE_POS := Vector3(-15.2, 0.9, 26.8)
const BOILER_POS := Vector3(-17.8, 1.35, 13.8)
const TAVERN_ORIGIN := Vector3(-22.0, 0.0, -4.5)
const TAVERN_BALCONY_POS := Vector3(-21.5, 4.65, -4.5)

const SLUNG_RELIC_MASS := 165.0
const FIRST_RELIC_PAY := 240
const REPEAT_RELIC_PAY := 220
const ZEPPELIN_BASE_PAY := 210
const WAGER_BONUS_PAY := 110
const WAGER_DURATION := 180.0
const CRADLE_SEQUENCE_SEC := 3.6
const ZEPPELIN_COOLDOWN_SEC := 45.0

const VALID_RELIC_STATES := ["submerged", "reeling", "slung", "cooldown"]

# Persisted career fields
var relic_state := "submerged"
var relic_progress := 0.0
var coral_condenser_fitted := false
var relics_installed := 0
var drydock_overhauls := 0
var wager_active := false
var wager_remaining := 0.0
var wagers_won := 0
var zeppelin_transfers := 0
var total_earned := 0

# Transient real-time physics & animation state (not serialized)
var winch_strain := 0.0
var vent_cycle := 0.0         # 0..6.0 s deterministic volcanic vent cycle
var relic_cooldown := 0.0
var cradle_timer := 0.0
var cradle_lifting := false
var zeppelin_cd := 0.0
var winch_clank_accum := 0.0

## Deterministic volcanic reef fumarole cycle:
##   0.00..3.45 -> "calm"
##   3.45..4.60 -> "warning" (1.15 s bubbling amber telegraph)
##   4.60..6.00 -> "erupting" (1.40 s violent steam surge spiking winch strain!)
func vent_phase() -> String:
	var c := fposmod(vent_cycle, 6.0)
	if c >= 4.60:
		return "erupting"
	if c >= 3.45:
		return "warning"
	return "calm"

func is_vent_erupting() -> bool:
	return vent_phase() == "erupting"

func is_vent_warning() -> bool:
	return vent_phase() == "warning"

func cargo_mass() -> float:
	return SLUNG_RELIC_MASS if relic_state == "slung" else 0.0

func condenser_thrust_scale() -> float:
	return 1.10 if coral_condenser_fitted else 1.0

## Smooth 0..1..0 cradle hoist curve when overhauling an aircraft in the Floating Drydock
func cradle_lift_height() -> float:
	if cradle_timer <= 0.0:
		return 0.0
	var t := 1.0 - clampf(cradle_timer / CRADLE_SEQUENCE_SEC, 0.0, 1.0)
	var lift := smoothstep(0.0, 0.24, t) * (1.0 - smoothstep(0.78, 1.0, t))
	return lift * 2.35

func is_welding_active(clock: float) -> bool:
	if cradle_timer > 0.35 and cradle_timer < CRADLE_SEQUENCE_SEC - 0.35:
		return true
	# Ambient shipwright welding bursts on the drydock cradle every few seconds!
	var cyc := fposmod(clock, 7.5)
	return (cyc >= 0.6 and cyc <= 2.9) or (cyc >= 4.1 and cyc <= 5.8)

func weld_arc_intensity(clock: float) -> float:
	if not is_welding_active(clock):
		return 0.0
	var boost := 1.35 if cradle_timer > 0.0 else 1.0
	var flicker := 0.55 + 0.45 * absf(sin(clock * 37.0) * cos(clock * 23.0))
	return clampf(flicker * boost, 0.0, 1.6)

## Deterministic low harbour pass for the 186 m Silver Rigid Zeppelin (LZ-4 Argent Spire)
static func zeppelin_pos(clock: float) -> Vector3:
	# Timed so golden-hour dusk (clock ~ 232..238, 18:15-18:30) frames LZ-4 Argent Spire broadside right above The Bent Prop!
	var ang := clock * 0.016 - 2.09
	var x := -38.0 + cos(ang) * 115.0
	var z := -46.0 + sin(ang - 1.55) * 95.0
	var y := 55.0 + sin(clock * 0.35) * 1.8
	return Vector3(x, y, z)

static func zeppelin_yaw(clock: float) -> float:
	var p0 := zeppelin_pos(clock)
	var p1 := zeppelin_pos(clock + 0.25)
	var d := p1 - p0
	return atan2(d.x, -d.z)

static func zeppelin_mooring_rings(clock: float) -> Array[Vector3]:
	var zp := zeppelin_pos(clock)
	var zyaw := zeppelin_yaw(clock)
	var fwd := Vector3(sin(zyaw), 0.0, -cos(zyaw))
	var right := Vector3(cos(zyaw), 0.0, sin(zyaw))
	var sway := sin(clock * 1.35) * 1.5
	return [
		zp + fwd * 28.0 - Vector3.UP * 20.5 + right * sway,
		zp - fwd * 4.0 - Vector3.UP * 22.0 - right * (sway * 0.8),
		zp - fwd * 36.0 - Vector3.UP * 20.0 + right * (sway * 1.1),
	]

func nearest_mooring_ring(pos: Vector3, clock: float, max_dist := 29.0) -> Dictionary:
	var rings := zeppelin_mooring_rings(clock)
	var best_d := max_dist
	var best_idx := -1
	var best_p := Vector3.ZERO
	for idx in rings.size():
		var d := pos.distance_to(rings[idx])
		if d < best_d:
			best_d = d
			best_idx = idx
			best_p = rings[idx]
	if best_idx < 0:
		return {}
	return {"index": best_idx, "pos": best_p, "dist": best_d}

func near_reef_derrick(pos: Vector3, max_hd := 12.5) -> bool:
	return Vector2(pos.x - REEF_HOOK_POS.x, pos.z - REEF_HOOK_POS.z).length() <= max_hd

func near_drydock_cradle(pos: Vector3, max_hd := 9.8) -> bool:
	return Vector2(pos.x - DRYDOCK_CRADLE_POS.x, pos.z - DRYDOCK_CRADLE_POS.z).length() <= max_hd

func near_tavern_balcony(pos: Vector3) -> bool:
	return pos.y >= 3.4 and Vector2(pos.x - TAVERN_BALCONY_POS.x, pos.z - TAVERN_BALCONY_POS.z).length() <= 10.5

## Attach the piling derrick hook to the submerged Coral-Crusted Brass Relic Engine
func start_derrick_salvage() -> Dictionary:
	if relic_state == "slung":
		return {"ok": false, "message": "Relic engine is already slung (+165 kg)! Taxi to the Floating Drydock Cradle [F] or grapple LZ-4 Argent Spire overhead."}
	if relic_state == "cooldown":
		return {"ok": false, "message": "Tide is uncovering the next reef engine (%.0fs remaining)." % maxf(1.0, relic_cooldown)}
	if relic_state == "reeling":
		return {"ok": true, "already": true, "message": "Hold [F] or [Space] to reel the derrick winch — ease off when the volcanic vents erupt!"}
	relic_state = "reeling"
	relic_progress = 0.08
	winch_strain = 0.16
	vent_cycle = 0.4
	return {
		"ok": true,
		"message": "Jack: Hook's fast on a glowing Pre-Surge Brass Engine! Hold [F]/[Space] to reel her up — release brake when the black vents blow!",
	}

## Advances volcanic vent cycle, clutch-and-brake winch tension, cradle lift, and wager timers.
func tick(dt: float, reeling_input: bool, near_derrick: bool) -> Dictionary:
	var events: Dictionary = {}
	vent_cycle = fposmod(vent_cycle + dt, 6.0)
	if zeppelin_cd > 0.0:
		zeppelin_cd = maxf(0.0, zeppelin_cd - dt)
	if cradle_timer > 0.0:
		var prev := cradle_timer
		cradle_timer = maxf(0.0, cradle_timer - dt)
		if prev > 0.0 and cradle_timer <= 0.0:
			cradle_lifting = false
			events["cradle_splashed"] = true
	if relic_state == "cooldown":
		relic_cooldown = maxf(0.0, relic_cooldown - dt)
		if relic_cooldown <= 0.0:
			relic_state = "submerged"
			relic_progress = 0.0
	if wager_active:
		wager_remaining = maxf(0.0, wager_remaining - dt)
		if wager_remaining <= 0.0:
			wager_active = false
			events["wager_expired"] = "Sera: Sun's down, pilot — wager clock ran out! Climb back up to The Bent Prop balcony anytime for another round."

	if relic_state == "reeling":
		var phase := vent_phase()
		if reeling_input and near_derrick:
			var pull_rate := 0.15 if phase == "erupting" else 0.25
			var strain_rate := 0.92 if phase == "erupting" else (0.28 if phase == "warning" else 0.18)
			relic_progress = minf(1.0, relic_progress + pull_rate * dt)
			winch_strain = minf(1.05, winch_strain + strain_rate * dt)
			winch_clank_accum += dt * (9.5 if phase == "erupting" else 6.5)
			if winch_clank_accum >= 1.0:
				winch_clank_accum -= 1.0
				events["winch_clank"] = clampf(0.86 + winch_strain * 0.44, 0.85, 1.35)
			if phase == "erupting":
				events["vent_jolt"] = 0.16
		else:
			# Holding the ratchet brake cools cable tension while holding height!
			var cool := 0.24 if phase == "erupting" else 0.58
			winch_strain = maxf(0.0, winch_strain - cool * dt)
			if phase == "erupting":
				events["vent_jolt"] = 0.06

		if winch_strain >= 1.0:
			# Shear-pin snap! Drops relic back partially without soft-locking
			winch_strain = 0.15
			relic_progress = maxf(0.05, relic_progress - 0.32)
			events["snapped"] = true
			events["message"] = "WINCH SHEAR-PIN SNAPPED in the volcanic surge! Ease off [F]/[Space] when the reef vents blow white steam!"
		elif relic_progress >= 1.0:
			relic_state = "slung"
			relic_progress = 1.0
			winch_strain = 0.0
			events["breached"] = true
			events["message"] = "Coral-crusted Pre-Surge Engine hoisted clear (+165 kg slung)! Taxi to the Floating Drydock Cradle [F] to weld it in, or fly it up to LZ-4 Argent Spire!"
	return events

## Physical Floating Drydock Cradle hoist, arc-welding hull overhaul & Pre-Surge Relic installation!
func trigger_drydock_cradle(workshop, available_scrip: int) -> Dictionary:
	var had_relic := (relic_state == "slung")
	var needed_repair: bool = workshop.needs_repair()
	if not had_relic and not needed_repair and cradle_timer > 0.2:
		return {"ok": false, "message": "Drydock cradle is already winching your hull — watch the blue arc-welders work!"}

	var repair_debit := 0
	if needed_repair:
		var rres: Dictionary = workshop.repair(available_scrip, false)
		if bool(rres.get("ok", false)):
			repair_debit = int(rres.get("cost", 0))
		else:
			workshop.hull = maxf(workshop.hull, 0.85)

	cradle_timer = CRADLE_SEQUENCE_SEC
	cradle_lifting = true
	drydock_overhauls += 1

	var pay := 0
	var msg := ""
	if had_relic:
		relic_state = "cooldown"
		relic_progress = 0.0
		relic_cooldown = 28.0
		relics_installed += 1
		if not coral_condenser_fitted:
			coral_condenser_fitted = true
			pay = FIRST_RELIC_PAY
			msg = "Wren: Welded the Coral-Cooled Pre-Surge Condenser into your nacelles (+10%% climb thrust, +%d scrip) & arc-welded hull to 100%%!" % pay
		else:
			pay = REPEAT_RELIC_PAY
			msg = "Wren: Stripped & appraised the reef Pre-Surge Engine on the drydock cradle (+%d scrip) & trued your hull to 100%%!" % pay
		total_earned += pay
	elif repair_debit > 0:
		msg = "Floating Drydock Cradle hoisted hull clear — blue arc-welders patched & caulked plates to 100%% (-%d scrip)!" % repair_debit
	else:
		msg = "Floating Drydock Cradle hoisted hull for inspection — rivets tight, boiler steamed, plates gleaming at 100%!"

	return {
		"ok": true,
		"pay": pay,
		"cost": repair_debit,
		"had_relic": had_relic,
		"repaired": needed_repair,
		"message": msg,
	}

## Accept Captain Sera's Dusk Reef-to-Zeppelin Wager on The Bent Prop's 2nd-story lantern balcony!
func accept_tavern_wager() -> Dictionary:
	if wager_active:
		return {
			"ok": true,
			"already": true,
			"message": "Sera: Clock's ticking (%.0fs left)! Grapple LZ-4 Argent Spire's mooring coil overhead [F] for the +%d scrip purse!" % [wager_remaining, ZEPPELIN_BASE_PAY + WAGER_BONUS_PAY],
		}
	wager_active = true
	wager_remaining = WAGER_DURATION
	return {
		"ok": true,
		"message": "Sera: Bet's on! Catch one of LZ-4 Argent Spire's hanging mooring coils [F] within 3 minutes — extra +110 scrip if you pull it off (+320 total, or haul a Reef Relic straight up)!",
	}

## Grapple one of LZ-4 Argent Spire's 3 trailing coiled-rope mooring lines in flight!
func grapple_zeppelin_mooring() -> Dictionary:
	if zeppelin_cd > 0.0 and relic_state != "slung" and not wager_active:
		return {
			"ok": false,
			"message": "LZ-4 Argent Spire's cargo hatch is cycling manifests (%.0fs) — bring a slung Reef Relic or Tavern Wager to transfer immediately!" % zeppelin_cd,
		}
	var had_relic := (relic_state == "slung")
	var had_wager := wager_active
	var pay := ZEPPELIN_BASE_PAY
	if had_relic:
		relic_state = "cooldown"
		relic_progress = 0.0
		relic_cooldown = 28.0
		relics_installed += 1
		pay += 90
	if had_wager:
		wager_active = false
		wager_remaining = 0.0
		wagers_won += 1
		pay += WAGER_BONUS_PAY
	zeppelin_transfers += 1
	total_earned += pay
	zeppelin_cd = ZEPPELIN_COOLDOWN_SEC
	var tag := "Relic + Sera's Dusk Wager settled" if (had_relic and had_wager) else ("Sera's Dusk Wager won" if had_wager else ("Coral Relic hoisted aboard" if had_relic else "Twilight Sky-Manifest transferred"))
	return {
		"ok": true,
		"pay": pay,
		"had_relic": had_relic,
		"had_wager": had_wager,
		"message": "LZ-4 Argent Spire mooring coil grappled! %s (+%d scrip)!" % [tag, pay],
	}

## Multi-level walkable floor elevation for Barnacle Jack's unified pontoon, drydock & 2-story Bent Prop Tavern!
static func walkable_floor_y(p: Vector3, default_y: float) -> float:
	# Bent Prop Tavern 2nd-story open-rafter balcony: x in [-26.8, -16.8], z in [-10.2, 0.8] -> y = 4.65
	if p.x >= -27.2 and p.x <= -16.6 and p.z >= -10.4 and p.z <= 0.9:
		# If already up on or near the upper deck (or entering from top of stairs at z ~ 0.9)
		return 4.65
	# Exterior wooden staircase on south/east side of The Bent Prop:
	# x in [-19.8, -15.4], z from 6.4 (bottom y = 1.15) climbing north to 0.8 (top y = 4.65)!
	if p.x >= -20.2 and p.x <= -15.2 and p.z >= 0.8 and p.z <= 6.8:
		var stair_t := clampf((6.6 - p.z) / 5.7, 0.0, 1.0)
		return lerpf(1.15, 4.65, stair_t)
	return default_y

func record() -> Dictionary:
	return {
		"relic_state": "submerged" if relic_state in ["reeling", "cooldown"] else relic_state,
		"coral_condenser_fitted": coral_condenser_fitted,
		"relics_installed": relics_installed,
		"drydock_overhauls": drydock_overhauls,
		"wager_active": wager_active,
		"wager_remaining": wager_remaining,
		"wagers_won": wagers_won,
		"zeppelin_transfers": zeppelin_transfers,
		"total_earned": total_earned,
	}

func restore(data: Dictionary) -> bool:
	if data.is_empty():
		relic_state = "submerged"
		relic_progress = 0.0
		coral_condenser_fitted = false
		relics_installed = 0
		drydock_overhauls = 0
		wager_active = false
		wager_remaining = 0.0
		wagers_won = 0
		zeppelin_transfers = 0
		total_earned = 0
		return true
	var rs_var: Variant = data.get("relic_state", "submerged")
	if typeof(rs_var) != TYPE_STRING or not (str(rs_var) in ["submerged", "slung"]):
		return false
	var cc_var: Variant = data.get("coral_condenser_fitted", false)
	var wa_var: Variant = data.get("wager_active", false)
	if typeof(cc_var) != TYPE_BOOL or typeof(wa_var) != TYPE_BOOL:
		return false
	for k in ["relics_installed", "drydock_overhauls", "wagers_won", "zeppelin_transfers", "total_earned"]:
		var v: Variant = data.get(k, 0)
		if not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or int(v) != float(v) or int(v) < 0:
			return false
	var wr_var: Variant = data.get("wager_remaining", 0.0)
	if not (typeof(wr_var) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(wr_var)) or float(wr_var) < 0.0 or float(wr_var) > WAGER_DURATION + 1.0:
		return false
	var ri := int(data.get("relics_installed", 0))
	var ww := int(data.get("wagers_won", 0))
	var zt := int(data.get("zeppelin_transfers", 0))
	var te := int(data.get("total_earned", 0))
	if bool(cc_var) and ri < 1:
		return false
	if ww > zt:
		return false
	if not bool(wa_var) and float(wr_var) > 0.01:
		return false
	# Strict earnings bounds check so corrupted/forged payouts are rejected cleanly
	var min_possible := zt * ZEPPELIN_BASE_PAY + ww * WAGER_BONUS_PAY
	var max_possible := ri * FIRST_RELIC_PAY + zt * (ZEPPELIN_BASE_PAY + 90) + ww * WAGER_BONUS_PAY
	if te < min_possible or te > max_possible:
		return false
	if (ri > 0 or zt > 0) and te <= 0:
		return false
	if ri == 0 and zt == 0 and te != 0:
		return false

	relic_state = str(rs_var)
	relic_progress = 1.0 if relic_state == "slung" else 0.0
	coral_condenser_fitted = bool(cc_var)
	relics_installed = ri
	drydock_overhauls = int(data.get("drydock_overhauls", 0))
	wager_active = bool(wa_var)
	wager_remaining = float(wr_var) if wager_active else 0.0
	wagers_won = ww
	zeppelin_transfers = zt
	total_earned = te
	return true
