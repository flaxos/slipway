extends RefCounted
## Workshop outfitting, Pre-Surge Relics, liveries, hull wear and Guild Care Bonus.

const PIEZO := "piezo_core"
const FOILS := "step_foils"
const BLOWER := "harmonic_blower"
const GYRO := "gyro_sphere"

const LIVERY_DEFAULT := "vermilion"
const LIVERY_COBALT := "cobalt"
const LIVERY_OCHRE := "ochre"
const LIVERY_CRIMSON := "crimson"

const RELICS := [
	{
		"id": PIEZO,
		"key": KEY_1,
		"name": "Piezothermal Boiler Core",
		"short": "PIEZO",
		"cost": 120,
		"summary": "2.2× steam recharge & longer boost (+110 kg nose mass)",
	},
	{
		"id": FOILS,
		"key": KEY_2,
		"name": "Cavitating Step-Foils",
		"short": "FOILS",
		"cost": 95,
		"summary": "Early ON STEP takeoff, -38% water drag, softer touchdowns (-4% top speed)",
	},
	{
		"id": BLOWER,
		"key": KEY_3,
		"name": "Harmonic Supercharger",
		"short": "BLOWER",
		"cost": 155,
		"summary": "+16% radial thrust for heavy freight climbs",
	},
]

const ADVANCED_RELIC := {
	"id": GYRO,
	"key": KEY_4,
	"name": "Optical Horizon Gyro-Sphere",
	"short": "GYRO",
	"cost": 145,
	"summary": "Dampens 65% of crosswind & volcanic thermal drift (adds golden cockpit gyro dome)",
}

const LIVERIES := [
	{
		"id": LIVERY_DEFAULT,
		"key": KEY_0,
		"name": "First Light Vermilion",
		"cost": 0,
		"albatross": Color("#b4533d"),
		"moth": Color("#5e7f5e"),
		"summary": "Original hand-painted harbour trim",
	},
	{
		"id": LIVERY_COBALT,
		"key": KEY_4,
		"name": "Adriatic Cobalt",
		"cost": 70,
		"albatross": Color("#2f6c82"),
		"moth": Color("#2d6f79"),
		"summary": "Deep Aegean teal wings & cowlings",
	},
	{
		"id": LIVERY_OCHRE,
		"key": KEY_5,
		"name": "Charter Brass Ochre",
		"cost": 85,
		"albatross": Color("#c4893b"),
		"moth": Color("#b98439"),
		"summary": "Burnished ochre-gold syndicate trim",
	},
	{
		"id": LIVERY_CRIMSON,
		"key": KEY_6,
		"name": "Corsair Sun-Crimson",
		"cost": 110,
		"albatross": Color("#b83636"),
		"moth": Color("#a93b3b"),
		"summary": "Classic crimson racing floatplane livery",
	},
]

const MIN_HULL := 0.25
const MAX_CARE_POT := 120
const GREEN_THROTTLE_COST := 35

var hull := 1.0
var owned_relics: Array[String] = []
var equipped_relics: Array[String] = []
var owned_liveries: Array[String] = [LIVERY_DEFAULT]
var active_livery := LIVERY_DEFAULT
var care_pot := 0
var smooth_streak := 0
var bonus_claimed := 0
var spent := 0
var green_throttle_charge := 0.0

func has_relic(id: String) -> bool:
	return id in owned_relics

func is_equipped(id: String) -> bool:
	return id in equipped_relics

func has_livery(id: String) -> bool:
	return id in owned_liveries

static func relic_spec(id: String) -> Dictionary:
	for r in RELICS:
		if r["id"] == id:
			return r
	if id == GYRO:
		return ADVANCED_RELIC
	return {}

static func livery_spec(id: String) -> Dictionary:
	for l in LIVERIES:
		if l["id"] == id:
			return l
	return LIVERIES[0]

func active_livery_name() -> String:
	return str(livery_spec(active_livery)["name"])

func active_livery_color(compact: bool) -> Color:
	var spec := livery_spec(active_livery)
	return spec["moth"] if compact else spec["albatross"]

func equipped_tags() -> String:
	var tags: Array[String] = []
	for r in RELICS:
		if is_equipped(r["id"]):
			tags.append(r["short"])
	if is_equipped(GYRO):
		tags.append(ADVANCED_RELIC["short"])
	if has_green_throttle():
		tags.append("GREEN-THROTTLE")
	return " · ".join(tags)

func needs_repair() -> bool:
	return hull < 0.995

func repair_cost(discount := false) -> int:
	if not needs_repair():
		return 0
	var base := maxi(10, ceili((1.0 - hull) * 50.0))
	return maxi(5, ceili(float(base) * 0.5)) if discount else base

func buy_or_toggle_relic(id: String, available_scrip: int) -> Dictionary:
	var spec := relic_spec(id)
	if spec.is_empty():
		return {"ok": false, "message": "Unknown fitting."}
	if has_relic(id):
		if is_equipped(id):
			equipped_relics.erase(id)
			return {"ok": true, "cost": 0, "changed": true, "message": "%s stowed in workshop locker." % spec["name"]}
		equipped_relics.append(id)
		return {"ok": true, "cost": 0, "changed": true, "message": "%s fitted to the airframe." % spec["name"]}
	var cost: int = spec["cost"]
	if available_scrip < cost:
		return {"ok": false, "cost": 0, "message": "%s needs %d scrip (%d available)." % [spec["name"], cost, available_scrip]}
	owned_relics.append(id)
	equipped_relics.append(id)
	spent += cost
	return {"ok": true, "cost": cost, "changed": true, "bought": true, "message": "Installed %s (-%d scrip)." % [spec["name"], cost]}

func buy_or_apply_livery(id: String, available_scrip: int) -> Dictionary:
	var spec := livery_spec(id)
	if spec.is_empty() or spec["id"] != id:
		return {"ok": false, "message": "Unknown livery."}
	if has_livery(id):
		if active_livery == id:
			return {"ok": false, "cost": 0, "message": "%s is already painted on the hull." % spec["name"]}
		active_livery = id
		return {"ok": true, "cost": 0, "changed": true, "message": "Repainted craft in %s." % spec["name"]}
	var cost: int = spec["cost"]
	if available_scrip < cost:
		return {"ok": false, "cost": 0, "message": "%s needs %d scrip (%d available)." % [spec["name"], cost, available_scrip]}
	owned_liveries.append(id)
	active_livery = id
	spent += cost
	return {"ok": true, "cost": cost, "changed": true, "bought": true, "message": "Painted %s (-%d scrip)." % [spec["name"], cost]}

func repair(available_scrip: int, discount := false) -> Dictionary:
	if not needs_repair():
		return {"ok": false, "cost": 0, "message": "Hull is already sound at 100%."}
	var cost := repair_cost(discount)
	if available_scrip >= cost:
		hull = 1.0
		spent += cost
		return {"ok": true, "cost": cost, "changed": true, "message": "Hull patched and caulked to 100%% (-%d scrip)." % cost}
	if hull < 0.85:
		hull = 0.85
		return {"ok": true, "cost": 0, "changed": true, "message": "Emergency harbour patch applied to 85% (on the Guild tab)."}
	return {"ok": false, "cost": 0, "message": "Full overhaul needs %d scrip (%d available)." % [cost, available_scrip]}

func free_touch_up(amount := 0.15) -> bool:
	if not needs_repair():
		return false
	hull = minf(1.0, hull + amount)
	return true

func buy_green_throttle(available_scrip: int) -> Dictionary:
	if green_throttle_charge >= 0.99:
		return {"ok": false, "message": "Green-Throttle sulfur-salt tank is already full."}
	if available_scrip < GREEN_THROTTLE_COST:
		return {"ok": false, "message": "Spark-Spiked Green-Throttle costs %d scrip (%d available)." % [GREEN_THROTTLE_COST, available_scrip]}
	spent += GREEN_THROTTLE_COST
	green_throttle_charge = 1.0
	return {
		"ok": true,
		"cost": GREEN_THROTTLE_COST,
		"message": "Vance: Doped your manifolds with Spark-Spiked Green-Throttle (-%d scrip). +18%% emerald boost on Space!" % GREEN_THROTTLE_COST,
	}

func has_green_throttle() -> bool:
	return green_throttle_charge > 0.01

func burn_green_throttle(dt: float) -> bool:
	if green_throttle_charge <= 0.0:
		return false
	var prev := green_throttle_charge
	green_throttle_charge = maxf(0.0, green_throttle_charge - dt * 0.095)
	if prev > 0.0 and green_throttle_charge <= 0.0:
		# Mild sulfur-salt cylinder fouling when a doped tank runs dry
		hull = maxf(MIN_HULL, hull - 0.03)
		return true
	return false

func claim_care_bonus() -> Dictionary:
	if care_pot <= 0:
		return {"ok": false, "claimed": 0, "message": "No Guild Care Bonus waiting yet. Land smoothly to build one."}
	var payout := care_pot
	care_pot = 0
	bonus_claimed += payout
	return {"ok": true, "claimed": payout, "changed": true, "message": "Guild Care Bonus claimed: +%d scrip." % payout}

func record_contact(hard: bool) -> float:
	var dmg := 0.22 if hard else 0.06
	hull = maxf(MIN_HULL, hull - dmg)
	if hard:
		smooth_streak = 0
	return dmg

func record_landing(grade: String) -> Dictionary:
	match grade:
		"Smooth splashdown":
			smooth_streak += 1
			var add := 20 if smooth_streak >= 2 else 15
			var before := care_pot
			care_pot = mini(MAX_CARE_POT, care_pot + add)
			return {"bonus": care_pot - before, "damage": 0.0, "streak": smooth_streak}
		"Clean landing":
			var before := care_pot
			care_pot = mini(MAX_CARE_POT, care_pot + 5)
			return {"bonus": care_pot - before, "damage": 0.0, "streak": smooth_streak}
		"Heavy splashdown":
			smooth_streak = 0
			hull = maxf(MIN_HULL, hull - 0.10)
			return {"bonus": 0, "damage": 0.10, "streak": 0}
	return {"bonus": 0, "damage": 0.0, "streak": smooth_streak}

func flight_tuning() -> Dictionary:
	var wear := maxf(0.0, 0.80 - hull) / 0.55  # 0.0 above 80% hull, up to 1.0 at 25%
	var thrust := (1.16 if is_equipped(BLOWER) else 1.0) * (1.0 - 0.14 * wear)
	var water_drag := (0.62 if is_equipped(FOILS) else 1.0) * (1.0 + 0.28 * wear)
	var max_spd := 72.0
	if is_equipped(BLOWER):
		max_spd += 3.0
	if is_equipped(FOILS):
		max_spd -= 3.0
	return {
		"thrust_scale": thrust,
		"water_drag_scale": water_drag,
		"steam_burn_rate": 0.195 if is_equipped(PIEZO) else 0.26,
		"steam_recharge_rate": 0.165 if is_equipped(PIEZO) else 0.075,
		"steam_thrust": 3.5 if is_equipped(PIEZO) else 2.8,
		"step_enter_speed": 14.5 if is_equipped(FOILS) else 19.0,
		"step_exit_speed": 12.5 if is_equipped(FOILS) else 16.0,
		"max_speed": max_spd,
		"smooth_vs_limit": 4.6 if is_equipped(FOILS) else 3.8,
		"outfit_mass_kg": 110.0 if is_equipped(PIEZO) else 0.0,
		"wind_damp_scale": 0.35 if is_equipped(GYRO) else 1.0,
		"green_boost_scale": 1.18 if has_green_throttle() else 1.0,
	}

func record() -> Dictionary:
	return {
		"hull": hull,
		"owned_relics": owned_relics.duplicate(),
		"equipped_relics": equipped_relics.duplicate(),
		"owned_liveries": owned_liveries.duplicate(),
		"active_livery": active_livery,
		"care_pot": care_pot,
		"smooth_streak": smooth_streak,
		"bonus_claimed": bonus_claimed,
		"spent": spent,
		"green_throttle_charge": green_throttle_charge,
	}

func restore(data: Dictionary) -> bool:
	if data.is_empty():
		return true
	var h: Variant = data.get("hull", 1.0)
	if not (typeof(h) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(h)) or float(h) < MIN_HULL - 0.001 or float(h) > 1.001:
		return false
	for field in ["care_pot", "smooth_streak", "bonus_claimed", "spent"]:
		var v: Variant = data.get(field, 0)
		if not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or int(v) != float(v) or int(v) < 0:
			return false
	var valid_relic_ids := [PIEZO, FOILS, BLOWER, GYRO]
	var valid_livery_ids := [LIVERY_DEFAULT, LIVERY_COBALT, LIVERY_OCHRE, LIVERY_CRIMSON]
	var o_relics: Array[String] = []
	var raw_or: Variant = data.get("owned_relics", [])
	if not raw_or is Array:
		return false
	for item in raw_or:
		if not item is String or not item in valid_relic_ids or item in o_relics:
			return false
		o_relics.append(item)
	var e_relics: Array[String] = []
	var raw_er: Variant = data.get("equipped_relics", [])
	if not raw_er is Array:
		return false
	for item in raw_er:
		if not item is String or not item in o_relics or item in e_relics:
			return false
		e_relics.append(item)
	var o_livs: Array[String] = []
	var raw_ol: Variant = data.get("owned_liveries", [LIVERY_DEFAULT])
	if not raw_ol is Array:
		return false
	for item in raw_ol:
		if not item is String or not item in valid_livery_ids or item in o_livs:
			return false
		o_livs.append(item)
	if not LIVERY_DEFAULT in o_livs:
		o_livs.insert(0, LIVERY_DEFAULT)
	var act_liv: Variant = data.get("active_livery", LIVERY_DEFAULT)
	if not act_liv is String or not act_liv in o_livs:
		return false
	var gtc: Variant = data.get("green_throttle_charge", 0.0)
	if typeof(gtc) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(gtc)) or float(gtc) < -0.001 or float(gtc) > 1.001:
		return false
	hull = clampf(float(h), MIN_HULL, 1.0)
	owned_relics = o_relics
	equipped_relics = e_relics
	owned_liveries = o_livs
	active_livery = act_liv
	care_pot = mini(MAX_CARE_POT, int(data.get("care_pot", 0)))
	smooth_streak = int(data.get("smooth_streak", 0))
	bonus_claimed = int(data.get("bonus_claimed", 0))
	spent = int(data.get("spent", 0))
	green_throttle_charge = clampf(float(gtc), 0.0, 1.0)
	return true
