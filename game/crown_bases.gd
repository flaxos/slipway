extends RefCounted
## Phase E7 authoritative state:
## 1) Three claimable flat-top Mesa Base Sites (Kiln NW Mesa, Kettle Rim Overlook, Bellwater Bluff)
##    with four modular 3D build tiers each (Hilltop Airstrip Pad, Hangar & Workshop, Airship Mast, Settlement).
## 2) Three public Crown Hilltop Airfields (Kiln Crown, Wren's Crown, Orlov Crown) + Crown Plateau Express airmail.
## 3) Three navigable Volcanic Sea-Cave Anchorages (exact-once brass chart marker discovery bounty).

const PAD_COST := 140
const HANGAR_COST := 160
const MAST_COST := 210
const TOWN_COST := 190
const TOWN_GRANT := 45
const MAST_DISPATCH_BONUS := 0.15

const EXPRESS_MASS := 110.0
const EXPRESS_PAY := 150
const EXPRESS_TOWN_BONUS := 25
const CAVE_BOUNTY := 55

const TIER_ORDER := ["pad", "hangar", "mast", "town"]
const TIER_COSTS := {
	"pad": PAD_COST,
	"hangar": HANGAR_COST,
	"mast": MAST_COST,
	"town": TOWN_COST,
}
const TIER_LABELS := {
	"pad": "Hilltop Airstrip Pad",
	"hangar": "Cliff-Top Hangar & Workshop",
	"mast": "Crown Airship Mooring Mast",
	"town": "Cliffside Settlement & Windmill",
}

const SITES := [
	{
		"id": "kiln_nw_mesa",
		"name": "Kiln NW Mesa",
		"region": "Kiln Bay",
		"pos": Vector3(845.0, 96.2, -455.0),
		"half": Vector2(48.0, 18.0),
	},
	{
		"id": "kettle_rim_mesa",
		"name": "Kettle Rim Overlook",
		"region": "Kettle Atoll",
		"pos": Vector3(-220.0, 84.2, -426.0),
		"half": Vector2(36.0, 14.0),
	},
	{
		"id": "bellwater_bluff",
		"name": "Bellwater Bluff",
		"region": "Bellwater Basin",
		"pos": Vector3(-447.0, 127.2, -1885.0),
		"half": Vector2(48.0, 18.0),
	},
]

const AIRFIELDS := [
	{
		"id": "kiln_crown_af",
		"name": "Kiln Crown Airfield",
		"pos": Vector3(1242.0, 112.3, -530.0),
		"half": Vector2(64.0, 20.0),
	},
	{
		"id": "wrens_crown_af",
		"name": "Wren’s Crown Airstrip",
		"pos": Vector3(238.0, 112.2, -468.0),
		"half": Vector2(46.0, 16.0),
	},
	{
		"id": "orlov_crown_af",
		"name": "Orlov Crown Airfield",
		"pos": Vector3(-1295.0, 126.2, -1455.0),
		"half": Vector2(54.0, 18.0),
	},
]

const SEA_CAVES := [
	{
		"id": "kiln_grotto_cave",
		"name": "Kiln Caldera Grotto Cave",
		"pos": Vector3(1048.0, 0.9, -378.0),
	},
	{
		"id": "wrens_smuggler_cave",
		"name": "Wren’s Smuggler Sea-Cave",
		"pos": Vector3(172.0, 0.9, -240.0),
	},
	{
		"id": "bellwater_east_cave",
		"name": "Bellwater Sea-Cave Grotto",
		"pos": Vector3(234.0, 0.9, -1835.0),
	},
]

var sites: Dictionary = {}
var charted_caves: Array[String] = []
var express_dest := ""
var express_done := 0
var total_earned := 0
var spent_bases := 0

func _init() -> void:
	reset_sites()

func reset_sites() -> void:
	sites.clear()
	for s in SITES:
		sites[str(s["id"])] = {"pad": false, "hangar": false, "mast": false, "town": false}

static func site_spec(site_id: String) -> Dictionary:
	for s in SITES:
		if str(s["id"]) == site_id:
			return s
	return {}

static func airfield_spec(af_id: String) -> Dictionary:
	for af in AIRFIELDS:
		if str(af["id"]) == af_id:
			return af
	return {}

static func cave_spec(cave_id: String) -> Dictionary:
	for c in SEA_CAVES:
		if str(c["id"]) == cave_id:
			return c
	return {}

static func horiz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func has_tier(site_id: String, tier: String) -> bool:
	if not sites.has(site_id):
		return false
	return bool((sites[site_id] as Dictionary).get(tier, false))

func site_tier_count(site_id: String) -> int:
	var c := 0
	for tier in TIER_ORDER:
		if has_tier(site_id, tier):
			c += 1
	return c

func total_built_tiers() -> int:
	var total := 0
	for s in SITES:
		total += site_tier_count(str(s["id"]))
	return total

func max_tiers() -> int:
	return SITES.size() * TIER_ORDER.size()

func built_masts() -> int:
	var n := 0
	for s in SITES:
		if has_tier(str(s["id"]), "mast"):
			n += 1
	return n

func built_towns() -> int:
	var n := 0
	for s in SITES:
		if has_tier(str(s["id"]), "town"):
			n += 1
	return n

func dispatch_bonus_scale() -> float:
	return 1.0 + float(built_masts()) * MAST_DISPATCH_BONUS

func next_upgrade(site_id: String) -> Dictionary:
	if not sites.has(site_id):
		return {}
	for tier in TIER_ORDER:
		if not has_tier(site_id, tier):
			return {
				"tier": tier,
				"label": str(TIER_LABELS[tier]),
				"cost": int(TIER_COSTS[tier]),
			}
	return {}

func build_tier(site_id: String, tier: String, available_scrip: int, staffed: bool) -> Dictionary:
	var spec := site_spec(site_id)
	if spec.is_empty():
		return {"ok": false, "message": "Unknown Crown mesa base site."}
	if not tier in TIER_ORDER:
		return {"ok": false, "message": "Unknown base structure tier."}
	if not staffed:
		return {"ok": false, "message": "Bring Iona home (Night Watch) before claiming Crown mesa bases."}
	if has_tier(site_id, tier):
		return {"ok": false, "message": "%s already built at %s." % [TIER_LABELS[tier], spec["name"]]}
	if tier in ["hangar", "mast"] and not has_tier(site_id, "pad"):
		return {"ok": false, "message": "Grade the Hilltop Airstrip Pad at %s first." % spec["name"]}
	if tier == "town" and not has_tier(site_id, "hangar"):
		return {"ok": false, "message": "Build the Cliff-Top Hangar & Workshop at %s first." % spec["name"]}
	var cost: int = int(TIER_COSTS[tier])
	if available_scrip < cost:
		return {"ok": false, "message": "%s at %s needs %d scrip (%d available)." % [TIER_LABELS[tier], spec["name"], cost, available_scrip]}
	var st: Dictionary = sites[site_id]
	st[tier] = true
	spent_bases += cost
	var bonus_text := ""
	if tier == "town":
		total_earned += TOWN_GRANT
		bonus_text = " Charter Inauguration Grant +%d scrip!" % TOWN_GRANT
	var speaker_line := ""
	match tier:
		"pad":
			speaker_line = "Ada: Graded and lit the hilltop airstrip atop %s (-%d scrip)! Land up top anytime for 100%% steam & free hull patch." % [spec["name"], cost]
		"hangar":
			speaker_line = "Wren: Cliff-top hangar & workshop raised on %s (-%d scrip)! Open [Tab] Workshop right from the plateau." % [spec["name"], cost]
		"mast":
			speaker_line = "Iona: Airship mooring mast raised on %s (-%d scrip)! Nell & Tomas dispatches now earn +%d%% Crown network bonus." % [spec["name"], cost, int(round(float(built_masts()) * MAST_DISPATCH_BONUS * 100.0))]
		"town":
			speaker_line = "Mara: Settlers & lanterns have lit %s (-%d scrip)!%s Crown Express payouts boosted +%d scrip." % [spec["name"], cost, bonus_text, EXPRESS_TOWN_BONUS]
	return {
		"ok": true,
		"bought": true,
		"site_id": site_id,
		"tier": tier,
		"cost": cost,
		"message": speaker_line,
	}

## Returns the elevated flat plateau deck height if pos is horizontally inside a public Crown
## Airfield or Mesa Base landing zone (and near/above deck elevation), else -1000.0 (normal sea).
func runway_height_at(pos: Vector3) -> float:
	for af in AIRFIELDS:
		var c: Vector3 = af["pos"]
		var h: Vector2 = af["half"]
		if absf(pos.x - c.x) <= h.x and absf(pos.z - c.z) <= h.y and pos.y >= c.y - 2.6:
			return c.y
	for s in SITES:
		var c: Vector3 = s["pos"]
		var h: Vector2 = s["half"]
		var graded := has_tier(str(s["id"]), "pad")
		var scale := 1.0 if graded else 0.72
		if absf(pos.x - c.x) <= h.x * scale and absf(pos.z - c.z) <= h.y * scale and pos.y >= c.y - 2.6:
			return c.y
	return -1000.0

func site_at(pos: Vector3, max_dist := 58.0) -> Dictionary:
	for s in SITES:
		var c: Vector3 = s["pos"]
		if horiz_dist(pos, c) <= max_dist and absf(pos.y - c.y) <= 18.0:
			return s
	return {}

func airfield_at(pos: Vector3, max_dist := 64.0) -> Dictionary:
	for af in AIRFIELDS:
		var c: Vector3 = af["pos"]
		if horiz_dist(pos, c) <= max_dist and absf(pos.y - c.y) <= 18.0:
			return af
	return {}

func at_workshop_plateau(pos: Vector3, on_deck: bool, speed: float) -> Dictionary:
	if not on_deck or speed > 9.0:
		return {}
	var s := site_at(pos, 56.0)
	if not s.is_empty() and has_tier(str(s["id"]), "hangar"):
		return s
	return {}

func cave_at(pos: Vector3, wet: bool, speed: float) -> Dictionary:
	if not wet or speed > 11.0:
		return {}
	for c in SEA_CAVES:
		var cid := str(c["id"])
		if cid in charted_caves:
			continue
		if horiz_dist(pos, c["pos"]) <= 26.0:
			return c
	return {}

func chart_cave(cave_id: String) -> Dictionary:
	var spec := cave_spec(cave_id)
	if spec.is_empty():
		return {"ok": false, "message": "Unknown sea-cave anchorage."}
	if cave_id in charted_caves:
		return {"ok": false, "message": "%s is already charted." % spec["name"]}
	charted_caves.append(cave_id)
	charted_caves.sort()
	total_earned += CAVE_BOUNTY
	return {
		"ok": true,
		"pay": CAVE_BOUNTY,
		"cave_id": cave_id,
		"count": charted_caves.size(),
		"message": "Iona: Charted %s (%d/%d caves) & recovered Pre-Surge brass beacon (+%d scrip)!" % [
			spec["name"], charted_caves.size(), SEA_CAVES.size(), CAVE_BOUNTY
		],
	}

func express_active() -> bool:
	return not express_dest.is_empty()

func cargo_mass() -> float:
	return EXPRESS_MASS if express_active() else 0.0

func express_dest_spec() -> Dictionary:
	if express_dest.is_empty():
		return {}
	var af := airfield_spec(express_dest)
	if not af.is_empty():
		return af
	return site_spec(express_dest)

func express_target_pos() -> Vector3:
	var spec := express_dest_spec()
	return spec.get("pos", Vector3.ZERO)

func express_dest_name() -> String:
	var spec := express_dest_spec()
	return str(spec.get("name", ""))

func valid_express_targets() -> Array[String]:
	var out: Array[String] = []
	for af in AIRFIELDS:
		out.append(str(af["id"]))
	for s in SITES:
		var sid := str(s["id"])
		if has_tier(sid, "pad"):
			out.append(sid)
	return out

func accept_express(exclude_id := "") -> Dictionary:
	if express_active():
		return {"ok": false, "message": "Crown Plateau Express pouch is already aboard for %s." % express_dest_name()}
	var pool := valid_express_targets()
	var filtered: Array[String] = []
	for tid in pool:
		if tid != exclude_id:
			filtered.append(tid)
	if filtered.is_empty():
		filtered = pool
	express_dest = filtered[express_done % filtered.size()]
	return {
		"ok": true,
		"dest_id": express_dest,
		"dest_name": express_dest_name(),
		"message": "Ada: Crown Plateau Express pouch loaded (110 kg) — climb onto %s’s hilltop runway and press F (+%d scrip)." % [
			express_dest_name(), EXPRESS_PAY + (EXPRESS_TOWN_BONUS if built_towns() > 0 else 0)
		],
	}

func can_deliver_express(pos: Vector3, speed: float, on_deck: bool) -> bool:
	if not express_active() or not on_deck or speed > 12.0:
		return false
	var target := express_target_pos()
	return horiz_dist(pos, target) <= 62.0 and absf(pos.y - target.y) <= 14.0

func deliver_express(pos: Vector3, speed: float, on_deck: bool) -> Dictionary:
	if not can_deliver_express(pos, speed, on_deck):
		return {"ok": false, "pay": 0}
	var dest_name := express_dest_name()
	var pay := EXPRESS_PAY + (EXPRESS_TOWN_BONUS if built_towns() > 0 else 0)
	express_dest = ""
	express_done += 1
	total_earned += pay
	return {
		"ok": true,
		"pay": pay,
		"dest_name": dest_name,
		"message": "Mara: Crown Plateau Express pouch delivered atop %s (+%d scrip)! Hilltop airmail keeps the mesatowns humming." % [dest_name, pay],
	}

func cancel_express() -> String:
	if not express_active():
		return ""
	var prev := express_dest_name()
	express_dest = ""
	return "Crown Plateau Express to %s stood down." % prev

func record() -> Dictionary:
	var sites_out: Dictionary = {}
	for s in SITES:
		var sid := str(s["id"])
		var st: Dictionary = sites[sid]
		sites_out[sid] = {
			"pad": bool(st.get("pad", false)),
			"hangar": bool(st.get("hangar", false)),
			"mast": bool(st.get("mast", false)),
			"town": bool(st.get("town", false)),
		}
	return {
		"sites": sites_out,
		"charted_caves": charted_caves.duplicate(),
		"express_dest": express_dest,
		"express_done": express_done,
		"total_earned": total_earned,
		"spent_bases": spent_bases,
	}

func restore(data: Dictionary, staffed: bool) -> bool:
	if data.is_empty():
		reset_sites()
		charted_caves.clear()
		express_dest = ""
		express_done = 0
		total_earned = 0
		spent_bases = 0
		return true
	var raw_sites: Variant = data.get("sites", {})
	var raw_caves: Variant = data.get("charted_caves", [])
	var raw_dest: Variant = data.get("express_dest", "")
	var raw_done: Variant = data.get("express_done", 0)
	var raw_earned: Variant = data.get("total_earned", 0)
	var raw_spent: Variant = data.get("spent_bases", 0)
	if not raw_sites is Dictionary or not raw_caves is Array or typeof(raw_dest) != TYPE_STRING:
		return false
	for iv in [raw_done, raw_earned, raw_spent]:
		if not (typeof(iv) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(iv)) or int(iv) != float(iv) or int(iv) < 0:
			return false
	var next_sites: Dictionary = {}
	var expected_spent := 0
	var any_built := false
	for k in (raw_sites as Dictionary).keys():
		if typeof(k) != TYPE_STRING or site_spec(str(k)).is_empty():
			return false
	for s in SITES:
		var sid := str(s["id"])
		var raw_st: Variant = (raw_sites as Dictionary).get(sid, {})
		if not raw_st is Dictionary:
			return false
		var st_d: Dictionary = raw_st
		for tk in st_d.keys():
			if not str(tk) in TIER_ORDER or typeof(st_d[tk]) != TYPE_BOOL:
				return false
		var pad := bool(st_d.get("pad", false))
		var hangar := bool(st_d.get("hangar", false))
		var mast := bool(st_d.get("mast", false))
		var town := bool(st_d.get("town", false))
		if (hangar or mast) and not pad:
			return false
		if town and not hangar:
			return false
		if pad:
			any_built = true
			expected_spent += PAD_COST
		if hangar:
			expected_spent += HANGAR_COST
		if mast:
			expected_spent += MAST_COST
		if town:
			expected_spent += TOWN_COST
		next_sites[sid] = {"pad": pad, "hangar": hangar, "mast": mast, "town": town}
	if any_built and not staffed:
		return false
	if int(raw_spent) != expected_spent:
		return false
	var next_caves: Array[String] = []
	for cv in (raw_caves as Array):
		if typeof(cv) != TYPE_STRING or cave_spec(str(cv)).is_empty() or str(cv) in next_caves:
			return false
		next_caves.append(str(cv))
	next_caves.sort()
	var dest_s := str(raw_dest)
	if not dest_s.is_empty():
		var ok_dest := not airfield_spec(dest_s).is_empty()
		if not ok_dest:
			if not site_spec(dest_s).is_empty() and bool((next_sites[dest_s] as Dictionary).get("pad", false)):
				ok_dest = true
		if not ok_dest:
			return false
	sites = next_sites
	charted_caves = next_caves
	express_dest = dest_s
	express_done = int(raw_done)
	total_earned = int(raw_earned)
	spent_bases = int(raw_spent)
	return true
