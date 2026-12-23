extends RefCounted
## Lifelines · reconnect stranded island communities with real, terrain-grounded rigging.
## Authoritative persisted state owned by Career ("lifelines" v2 block): cable spools aboard,
## restored islands and their gifts. Completion is judged live from the rigging graph, so the
## world — not a menu — decides when a community is reconnected.

const Region = preload("res://game/region.gd")
const HOME := Vector3(0.0, 0.9, 10.0)  # Barnacle Jack's (mirrors Career.HOME without a cyclic preload)

const SPOOL_METRES := 150.0
const SPOOL_METRES_WREN_CREW := 200.0
const SPOOL_KG := 55.0
const SPOOL_COST := 20
const PLANE_SPOOL_CAP := 4
const CARRIER_SPOOL_CAP := 10
const YARD_RADIUS := 90.0
const DIVIDEND_PER_LIFELINE := 25

const TOWER_KINDS := ["pylon", "pulley", "lift", "beacon_mast"]

const SITES := [
	{
		"id": "kiln_fuel",
		"name": "Kiln Bay Fuel Line",
		"island": "Kiln Bay",
		"speaker": "ada",
		"need": "Ada's boilers are stone cold. Float a pontoon over the hot vent and run a feed line to the boiler-house rock.",
		"mode": "connect",
		"a": {"pos": Vector3(956.0, 0.9, -368.0), "r": 55.0, "kinds": ["pontoon"], "label": "Hot vent · pontoon on the steaming water"},
		"b": {"pos": Vector3(1045.0, 24.5, -381.0), "r": 45.0, "kinds": TOWER_KINDS, "label": "Boiler-house rock · pylon or tower"},
		"pay": 180,
		"gift": "kiln_yard",
		"gift_text": "Ada's foundry spins cable for you — free spools at Kiln Bay.",
		"live_line": "Ada: Feed line's hot! The boilers are roaring again — take all the cable you can carry, it's on the house.",
	},
	{
		"id": "wren_lift",
		"name": "Wren's Cliff Lift",
		"island": "Wren's Grotto",
		"speaker": "wren",
		"need": "The cliff-top village has been cut off since the stairs fell. Put a Counterweight Lift on the ledge and cable it down to a pontoon in the cove.",
		"mode": "connect",
		"a": {"pos": Vector3(118.0, 0.9, -322.0), "r": 60.0, "kinds": ["pontoon"], "label": "Grotto cove · pontoon on the water"},
		"b": {"pos": Vector3(153.0, 93.0, -393.0), "r": 42.0, "kinds": ["lift"], "label": "Cliff-top ledge · Counterweight Lift"},
		"pay": 160,
		"gift": "wren_crew",
		"gift_text": "Wren's riggers splice tighter — each spool now covers 200 m of cable.",
		"live_line": "Wren: Listen to that winch! The village is coming down the lift for the first time in years. My riggers owe you — we'll splice every spool longer from now on.",
	},
	{
		"id": "lantern_moor",
		"name": "Far Lantern Moorings",
		"island": "Far Lantern",
		"speaker": "plover",
		"need": "The raft collective is drifting off its chart. Float a mooring pontoon by the raft and run two lines to two separate rock anchors.",
		"mode": "moor",
		"moor_lines": 2,
		"a": {"pos": Vector3(-1102.0, 0.9, -529.0), "r": 120.0, "kinds": ["pontoon"], "label": "Raft · mooring pontoon on the water"},
		"b": {"pos": Vector3(-1102.0, 0.9, -529.0), "r": 340.0, "kinds": ["pylon"], "label": "Any two rock anchors · winch pylons"},
		"pay": 240,
		"gift": "lighthouse",
		"gift_text": "The raft's lighthouse is lit — Far Lantern becomes a free spool yard.",
		"live_line": "Plover: She's holding! Both lines taut and the lighthouse is burning for the first time since the Surge. Come by for cable any time.",
	},
	{
		"id": "solstice_exchange",
		"name": "Solstice Thermal Exchange",
		"island": "Solstice Hub",
		"speaker": "ada",
		"need": "The geothermal cauldron below Solstice needs a feeder tether. Float a pontoon on the lagoon and link it to a Hot-Spring Lift Balloon over the spring.",
		"mode": "connect",
		"a": {"pos": Vector3(2950.0, 0.9, -520.0), "r": 120.0, "kinds": ["balloon"], "label": "Solstice cauldron · Hot-Spring Lift Balloon"},
		"b": {"pos": Vector3(2820.0, 0.9, -460.0), "r": 85.0, "kinds": ["pontoon"], "label": "Solstice lagoon · Wooden Pontoon"},
		"pay": 280,
		"gift": "swivel_cranes",
		"gift_text": "Swivel Harbour Cranes unlocked — linked pontoons earn +45/cycle & yards load 2 spools at a time.",
		"live_line": "Ada: Solstice cauldron's roaring through the exchange! Fitting swivel brass cranes onto every linked pontoon — double-loading spools from here on out.",
	},
	{
		"id": "deadmans_watch",
		"name": "Deadman's Arch Watch-Post",
		"island": "Deadman's Arch",
		"speaker": "bram",
		"need": "Corsairs own the arch until the beacons speak. Bolt towers atop both North and South Arch Pillars and string a high watch-line across the gap.",
		"mode": "connect",
		"a": {"pos": Vector3(-3265.0, 289.0, -835.0), "r": 65.0, "kinds": TOWER_KINDS, "label": "North Arch Pillar · pylon or tower"},
		"b": {"pos": Vector3(-2925.0, 272.0, -535.0), "r": 65.0, "kinds": TOWER_KINDS, "label": "South Arch Pillar · pylon or tower"},
		"pay": 320,
		"gift": "drydock_unlock",
		"gift_text": "Floating Drydock [I → 0] unlocked — build a mobile Workshop & repair cradle anywhere over open water.",
		"live_line": "Bram: Both arch pillars are singing clear across Deadman's gap! Salvaged blueprints for a Floating Drydock — build it anywhere out on the reef [I → 0].",
	},
	{
		"id": "highspire_relay",
		"name": "Highspire Bell-Relay",
		"island": "Highspire Citadel",
		"speaker": "wren",
		"need": "Too steep and too tall for one straight line. Chain a 2-hop relay from the Highspire sea pontoon through an intermediate balloon up to the rim ledge.",
		"mode": "relay",
		"min_hops": 2,
		"a": {"pos": Vector3(220.0, 0.9, -4190.0), "r": 95.0, "kinds": ["pontoon"], "label": "Highspire sea · Wooden Pontoon"},
		"b": {"pos": Vector3(220.0, 391.7, -4410.0), "r": 85.0, "kinds": TOWER_KINDS, "label": "Highspire rim ledge · pylon or tower"},
		"pay": 380,
		"gift": "signal_mirror",
		"gift_text": "Signal Mirror Relay live — full Chart Table intel (Blink-Islands, Relics & Vitality) + 30 scrip lifeline dividend.",
		"live_line": "Wren: Listen to the Highspire bell echoing over the cloud sea! Every signal mirror across the archipelago is flashing in sync.",
	},
]

var spools := 0
var spent_spools := 0
var total_earned := 0
var restored: Array[String] = []

static func site_spec(sid: String) -> Dictionary:
	for s in SITES:
		if str(s["id"]) == sid:
			return s
	return {}

func is_restored(sid: String) -> bool:
	return sid in restored

func restored_count() -> int:
	return restored.size()

func all_restored() -> bool:
	return restored.size() >= SITES.size()

func has_swivel_cranes() -> bool:
	return is_restored("solstice_exchange")

func has_drydock_unlock() -> bool:
	return is_restored("deadmans_watch")

func has_signal_mirror() -> bool:
	return is_restored("highspire_relay")

func vitality_stage() -> int:
	var n := restored.size()
	if n >= 5:
		return 3
	if n >= 3:
		return 2
	if n >= 1:
		return 1
	return 0

func dividend_per_lifeline() -> int:
	return 30 if has_signal_mirror() else DIVIDEND_PER_LIFELINE

func next_site() -> Dictionary:
	for s in SITES:
		if not is_restored(str(s["id"])):
			return s
	return {}

func spool_metres() -> float:
	return SPOOL_METRES_WREN_CREW if is_restored("wren_lift") else SPOOL_METRES

func spools_for_span(span: float) -> int:
	return maxi(1, ceili(span / spool_metres()))

func spool_mass() -> float:
	return float(spools) * SPOOL_KG

func spool_cap(on_carrier: bool) -> int:
	return CARRIER_SPOOL_CAP if on_carrier else PLANE_SPOOL_CAP

## Spool yards: Jack's always; the carrier deck; and every island that has gifted a yard.
func yard_at(pos: Vector3, on_carrier: bool) -> Dictionary:
	if on_carrier:
		return {"name": "CSS Sovereign Dawn cable locker", "cost": SPOOL_COST}
	var yards := [{"name": "Barnacle Jack's Rigging Yard", "pos": HOME, "cost": SPOOL_COST}]
	if is_restored("kiln_fuel"):
		yards.append({"name": "Ada's Kiln Foundry", "pos": Region.KILN_SLIP, "cost": 0})
	if is_restored("lantern_moor"):
		yards.append({"name": "Far Lantern Lighthouse", "pos": Region.RAFT_DESK, "cost": 0})
	for y in yards:
		var yp: Vector3 = y["pos"]
		if Vector2(pos.x - yp.x, pos.z - yp.z).length() <= YARD_RADIUS:
			return y
	return {}

func load_spool(pos: Vector3, on_carrier: bool, available_scrip: int) -> Dictionary:
	var yard := yard_at(pos, on_carrier)
	if yard.is_empty():
		return {"ok": false, "message": "No cable here — load spools at Barnacle Jack's Rigging Yard (or a restored island's yard)."}
	var cap := spool_cap(on_carrier)
	if spools >= cap:
		return {"ok": false, "message": "Hold full: %d/%d cable spools (%d kg)." % [spools, cap, roundi(spool_mass())]}
	var cost := int(yard["cost"])
	var batch := 2 if has_swivel_cranes() else 1
	var room := cap - spools
	var want := mini(batch, room)
	if cost > 0:
		want = mini(want, available_scrip / cost)
	if want <= 0:
		return {"ok": false, "message": "A spool costs %d scrip (%d available)." % [cost, available_scrip]}
	spools += want
	spent_spools += cost * want
	var total_cost := cost * want
	return {
		"ok": true,
		"loaded": want,
		"cost": total_cost,
		"message": "%s: loaded %d × %d m cable spool%s (%s) — %d/%d aboard, %d kg." % [
			str(yard["name"]), want, roundi(spool_metres()), "" if want == 1 else "s", "free" if total_cost == 0 else "-%d scrip" % total_cost, spools, cap, roundi(spool_mass())
		],
	}

func can_afford_span(span: float) -> bool:
	return spools >= spools_for_span(span)

func consume_for_span(span: float) -> int:
	var need := spools_for_span(span)
	spools = maxi(0, spools - need)
	return need

# --- Live completion judged from the rigging graph -------------------------------------

static func _in_zone(rigging, n: Dictionary, zone: Dictionary) -> bool:
	if not (str(n["kind"]) in zone["kinds"]):
		return false
	var p: Vector3 = rigging.node_world_pos(n)
	var c: Vector3 = zone["pos"]
	return Vector2(p.x - c.x, p.z - c.z).length() <= float(zone["r"])

static func zone_nodes(rigging, zone: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for n in rigging.nodes:
		if _in_zone(rigging, n, zone):
			out.append(str(n["id"]))
	return out

static func _min_hops(rigging, from_ids: Array[String], to_ids: Array[String]) -> int:
	if from_ids.is_empty() or to_ids.is_empty():
		return -1
	var adj: Dictionary = {}
	for lk in rigging.links:
		var a := str(lk["a"])
		var b := str(lk["b"])
		if not adj.has(a):
			adj[a] = []
		if not adj.has(b):
			adj[b] = []
		(adj[a] as Array).append(b)
		(adj[b] as Array).append(a)
	var dist: Dictionary = {}
	var queue: Array = []
	for f in from_ids:
		dist[f] = 0
		queue.append(f)
	while not queue.is_empty():
		var cur := str(queue.pop_front())
		var d := int(dist[cur])
		if cur in to_ids:
			return d
		for nb in adj.get(cur, []):
			if not dist.has(nb):
				dist[nb] = d + 1
				queue.append(nb)
	return -1

## Progress summary for one site: what is in place, what is missing.
static func site_progress(rigging, s: Dictionary) -> Dictionary:
	var a_ids := zone_nodes(rigging, s["a"])
	var b_ids := zone_nodes(rigging, s["b"])
	if str(s["mode"]) == "moor":
		var anchors: Dictionary = {}
		for lk in rigging.links:
			var la := str(lk["a"])
			var lb := str(lk["b"])
			if la in a_ids and lb in b_ids:
				anchors[lb] = true
			elif lb in a_ids and la in b_ids:
				anchors[la] = true
		var need := int(s.get("moor_lines", 2))
		return {"a": not a_ids.is_empty(), "b": anchors.size() >= 1, "lines": anchors.size(), "need": need, "hops": 1 if anchors.size() >= need else 0, "done": anchors.size() >= need}
	var hops := _min_hops(rigging, a_ids, b_ids)
	if str(s["mode"]) == "relay":
		var min_h := int(s.get("min_hops", 2))
		var relay_done := hops >= min_h
		return {"a": not a_ids.is_empty(), "b": not b_ids.is_empty(), "lines": 1 if relay_done else 0, "need": min_h, "hops": hops, "done": relay_done}
	var done := hops >= 1
	return {"a": not a_ids.is_empty(), "b": not b_ids.is_empty(), "lines": 1 if done else 0, "need": 1, "hops": hops, "done": done}

## Returns newly restored sites (exactly once each); pays out and unlocks gifts.
func check_restorations(rigging) -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	for s in SITES:
		var sid := str(s["id"])
		if is_restored(sid):
			continue
		if bool(site_progress(rigging, s)["done"]):
			restored.append(sid)
			total_earned += int(s["pay"])
			fresh.append(s)
	return fresh

func objective_text(rigging) -> String:
	var s := next_site()
	if s.is_empty():
		return "All six lifelines are live — the whole archipelago is awake and humming."
	var prog := site_progress(rigging, s)
	var step := ""
	if not bool(prog["a"]):
		step = "Place: %s." % str(s["a"]["label"])
	elif not bool(prog["b"]):
		step = "Place: %s." % str(s["b"]["label"])
	elif str(s["mode"]) == "moor":
		step = "Moor lines %d/%d — link the pontoon to another rock anchor." % [int(prog["lines"]), int(prog["need"])]
	elif str(s["mode"]) == "relay":
		step = "2-hop relay required — link through an intermediate balloon/pylon (not 1 direct span)."
	else:
		step = "Link the two ends with cable (L in Rigging, or fly it with N)."
	return "Lifeline %d/%d · %s — %s  [I] Rigging · %d spool%s aboard" % [
		restored.size() + 1, SITES.size(), str(s["name"]), step, spools, "" if spools == 1 else "s"
	]

func record() -> Dictionary:
	return {
		"spools": spools,
		"spent_spools": spent_spools,
		"total_earned": total_earned,
		"restored": restored.duplicate(),
	}

func restore(data: Dictionary) -> bool:
	spools = 0
	spent_spools = 0
	total_earned = 0
	restored.clear()
	if data.is_empty():
		return true
	var sp := int(data.get("spools", 0))
	var ss := int(data.get("spent_spools", 0))
	var te := int(data.get("total_earned", 0))
	if sp < 0 or sp > CARRIER_SPOOL_CAP or ss < 0 or te < 0:
		return false
	var r_in = data.get("restored", [])
	if not (r_in is Array):
		return false
	var expected_pay := 0
	var seen: Dictionary = {}
	for rid in r_in:
		var sid := str(rid)
		var spec := site_spec(sid)
		if spec.is_empty() or seen.has(sid):
			return false
		seen[sid] = true
		expected_pay += int(spec["pay"])
	if te != expected_pay:
		return false
	spools = sp
	spent_spools = ss
	total_earned = te
	for rid in r_in:
		restored.append(str(rid))
	return true
