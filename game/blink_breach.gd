extends RefCounted
## Ephemeral Blink-Island seismic breaches & Pre-Surge Vault salvage.

const PERIOD := 260.0
const WARN_SECONDS := 35.0
const ACTIVE_SECONDS := 140.0
const VAULT_MASS := 260.0
const BASE_PAY := 165
const COVER_BONUS := 25

const SITES := [
	{"id": "sunken_exchange", "name": "Sunken Exchange Shoal", "pos": Vector3(-390.0, 0.9, 65.0)},
	{"id": "glassbell_guyot", "name": "Glassbell Guyot", "pos": Vector3(490.0, 0.9, -620.0)},
	{"id": "salt_spire_vent", "name": "Salt-Spire Vent", "pos": Vector3(-540.0, 0.9, -1120.0)},
]

enum Custody { NONE, ABOARD }

var custody := Custody.NONE
var aboard_site := ""
var aboard_covered := false
var claimed_cycle := -1
var vaults_cracked := 0
var total_earned := 0

func cycle_index(clock: float) -> int:
	return int(floor(maxf(0.0, clock) / PERIOD))

func cycle_phase(clock: float) -> float:
	return fposmod(maxf(0.0, clock), PERIOD)

func site_for_cycle(idx: int) -> Dictionary:
	return SITES[posmod(idx, SITES.size())]

func current_site(clock: float) -> Dictionary:
	return site_for_cycle(cycle_index(clock))

func is_warning(clock: float) -> bool:
	var idx := cycle_index(clock)
	if idx == claimed_cycle:
		return false
	var ph := cycle_phase(clock)
	return ph >= 0.0 and ph < WARN_SECONDS

func island_emerged(clock: float) -> bool:
	var ph := cycle_phase(clock)
	return ph >= WARN_SECONDS and ph < (WARN_SECONDS + ACTIVE_SECONDS)

func is_active(clock: float) -> bool:
	var idx := cycle_index(clock)
	if idx == claimed_cycle:
		return false
	return island_emerged(clock)

func warn_remaining(clock: float) -> float:
	if not is_warning(clock):
		return 0.0
	return maxf(0.0, WARN_SECONDS - cycle_phase(clock))

func active_remaining(clock: float) -> float:
	if not is_active(clock):
		return 0.0
	return maxf(0.0, WARN_SECONDS + ACTIVE_SECONDS - cycle_phase(clock))

func rise_factor(clock: float) -> float:
	if not island_emerged(clock):
		return 0.0
	var elapsed := cycle_phase(clock) - WARN_SECONDS
	var up := smoothstep(0.0, 12.0, elapsed)
	var down := 1.0 - smoothstep(ACTIVE_SECONDS - 14.0, ACTIVE_SECONDS, elapsed)
	return clampf(up * down, 0.0, 1.0)

func vault_exposed(clock: float) -> bool:
	return custody == Custody.NONE and is_active(clock) and rise_factor(clock) > 0.35

func mass() -> float:
	return VAULT_MASS if custody == Custody.ABOARD else 0.0

func thermal_wind(pos: Vector3, clock: float, unlocked: bool) -> Vector3:
	if not unlocked or not is_active(clock):
		return Vector3.ZERO
	var site_pos: Vector3 = current_site(clock)["pos"]
	var flat := Vector2(pos.x - site_pos.x, pos.z - site_pos.z).length()
	if flat > 135.0:
		return Vector3.ZERO
	var near := 1.0 - smoothstep(22.0, 135.0, flat)
	var air := smoothstep(2.0, 26.0, pos.y) * (1.0 - smoothstep(95.0, 170.0, pos.y))
	var r := rise_factor(clock)
	var swirl := Vector3(cos(clock * 0.8) * 2.2, 5.2, sin(clock * 0.8) * 2.2)
	return swirl * near * air * r

func can_salvage(pos: Vector3, speed: float, wet: bool, clock: float, unlocked: bool) -> bool:
	if not unlocked or not vault_exposed(clock) or not wet or speed > 12.0:
		return false
	var site_pos: Vector3 = current_site(clock)["pos"]
	return Vector2(pos.x - site_pos.x, pos.z - site_pos.z).length() <= 24.0

func salvage(pos: Vector3, speed: float, wet: bool, clock: float, unlocked: bool, wingman_cover: bool) -> String:
	if not can_salvage(pos, speed, wet, clock, unlocked):
		return ""
	var site := current_site(clock)
	custody = Custody.ABOARD
	aboard_site = str(site["name"])
	aboard_covered = wingman_cover
	claimed_cycle = cycle_index(clock)
	var cover_note := " Nell’s flare cover adds +%d scrip!" % COVER_BONUS if wingman_cover else ""
	return "Wren: Pre-Surge Vault aboard from %s (260 kg)! Bring it home to Wren’s slip.%s" % [aboard_site, cover_note]

func can_deliver(pos: Vector3, speed: float, wet: bool, grotto: Vector3) -> bool:
	if custody != Custody.ABOARD or not wet or speed > 12.0:
		return false
	return Vector2(pos.x - grotto.x, pos.z - grotto.z).length() <= 43.0

func deliver(pos: Vector3, speed: float, wet: bool, grotto: Vector3) -> Dictionary:
	if not can_deliver(pos, speed, wet, grotto):
		return {}
	var pay := BASE_PAY + (COVER_BONUS if aboard_covered else 0)
	var from_name := aboard_site
	var had_cover := aboard_covered
	custody = Custody.NONE
	aboard_site = ""
	aboard_covered = false
	vaults_cracked += 1
	total_earned += pay
	var msg := "Wren: Cracked the %s vault — +%d scrip%s!" % [
		from_name if not from_name.is_empty() else "Blink-Island",
		pay,
		" (includes +%d Nell cover bonus)" % COVER_BONUS if had_cover else "",
	]
	return {"pay": pay, "message": msg, "covered": had_cover}

func record() -> Dictionary:
	return {
		"custody": custody,
		"aboard_site": aboard_site,
		"aboard_covered": aboard_covered,
		"claimed_cycle": claimed_cycle,
		"vaults_cracked": vaults_cracked,
		"total_earned": total_earned,
	}

func restore(data: Dictionary) -> bool:
	if data.is_empty():
		return true
	var c: Variant = data.get("custody", Custody.NONE)
	if typeof(c) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(c)) or int(c) != float(c) or int(c) < Custody.NONE or int(c) > Custody.ABOARD:
		return false
	var site_name: Variant = data.get("aboard_site", "")
	if not site_name is String:
		return false
	var cov: Variant = data.get("aboard_covered", false)
	if typeof(cov) != TYPE_BOOL:
		return false
	for f in ["vaults_cracked", "total_earned"]:
		var v: Variant = data.get(f, 0)
		if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)) or int(v) != float(v) or int(v) < 0:
			return false
	var cc: Variant = data.get("claimed_cycle", -1)
	if typeof(cc) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(cc)) or int(cc) != float(cc) or int(cc) < -1:
		return false
	custody = int(c)
	aboard_site = site_name
	aboard_covered = bool(cov) and custody == Custody.ABOARD
	claimed_cycle = int(cc)
	vaults_cracked = int(data.get("vaults_cracked", 0))
	total_earned = int(data.get("total_earned", 0))
	return true
