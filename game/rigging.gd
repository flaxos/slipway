extends RefCounted
## Milestone R2 · Hands-On Aerial Rigging, Ropes, Pulleys, Counterweight Lifts &
## Deployable Hot-Spring Lift Balloons.
## Authoritative persisted state owned by Career ("rigging" v2 block).

const Biomes = preload("res://game/biomes.gd")

const CYCLE_SECONDS := 35.0
const MAX_LINK_SPAN := 460.0
const BALLOON_DECK_HALF := Vector2(37.0, 12.5)
const BALLOON_OPERATING_Y := 175.0
const BALLOON_INFLATE_RATE := 0.30  # ~3.3s full inflation once tethered!

const MODULES := [
	{
		"kind": "pontoon",
		"key": KEY_1,
		"name": "Wooden Pontoon Deck",
		"cost": 65,
		"summary": "Floating timber log-deck & winch bollard · grows a waterfront cottage when linked",
	},
	{
		"kind": "pylon",
		"key": KEY_2,
		"name": "Cliff Winch Pylon",
		"cost": 85,
		"summary": "Riveted brass A-frame winch anchor for cliff-to-sea pulley cableways",
	},
	{
		"kind": "pulley",
		"key": KEY_3,
		"name": "Pulley Sheave Tower",
		"cost": 110,
		"summary": "Double-sheave counterweight pulley rig · +35% network haul payout",
	},
	{
		"kind": "lift",
		"key": KEY_4,
		"name": "Counterweight Cliff-Lift",
		"cost": 135,
		"summary": "Vertical timber elevator hoist · +50 scrip/cycle when linked into a rig",
	},
	{
		"kind": "balloon",
		"key": KEY_5,
		"name": "Hot-Spring Lift Balloon",
		"cost": 180,
		"summary": "76 m stitched thermal-silk balloon hoisting a landable 175 m wooden sky-platform when tethered",
	},
	{
		"kind": "dock_ring",
		"key": KEY_6,
		"name": "Sky-Dock Mooring Boom",
		"cost": 120,
		"summary": "Cantilevered airship spar · draws in a moored trader airship (+35 scrip/cycle)",
	},
	{
		"kind": "turret",
		"key": KEY_7,
		"name": "Brass Flak Defense Turret",
		"cost": 145,
		"summary": "Auto-tracking twin flak casemate · defends rigs from raids (+25 scrip/cycle security bonus)",
	},
	{
		"kind": "beacon_mast",
		"key": KEY_8,
		"name": "Steam Beacon Mast",
		"cost": 160,
		"summary": "Thermal updraft ring spire (+14 m/s climb boost) · launches Zip-Skiffs along cables (+40/cycle)",
	},
	{
		"kind": "windmill",
		"key": KEY_9,
		"name": "Windmill Winch",
		"cost": 130,
		"summary": "Ridge windmill winch (35 m+ ledge) · +35/cycle & +40% network payout during squalls",
	},
	{
		"kind": "drydock",
		"key": KEY_0,
		"name": "Floating Drydock",
		"cost": 150,
		"summary": "Mobile outer-biome Workshop & hull repair cradle (unlocks at Deadman's Arch · +45/cycle)",
	},
]

const VALID_KINDS := ["pontoon", "pylon", "pulley", "lift", "balloon", "dock_ring", "turret", "beacon_mast", "windmill", "drydock"]
const THERMAL_CHAIN_BONUS := 35

var nodes: Array[Dictionary] = []
var links: Array[Dictionary] = []
var next_node_id := 1
var next_link_id := 1
var towing_from_id := ""
var tug_balloon_id := ""
var tug_vel := Vector3.ZERO
var balloons_relocated := 0
var spent_rigging := 0
var pending_scrip := 0
var total_earned := 0
var cycles_completed := 0
var thermal_chains_completed := 0
var thermal_bonus_earned := 0
var _cycle_accum := 0.0

static func module_spec(kind: String) -> Dictionary:
	for m in MODULES:
		if str(m["kind"]) == kind:
			return m
	return {}

func node_by_id(nid: String) -> Dictionary:
	for n in nodes:
		if str(n["id"]) == nid:
			return n
	return {}

func has_link(id_a: String, id_b: String) -> bool:
	for lk in links:
		var a := str(lk["a"])
		var b := str(lk["b"])
		if (a == id_a and b == id_b) or (a == id_b and b == id_a):
			return true
	return false

func link_count_for(nid: String) -> int:
	var c := 0
	for lk in links:
		if str(lk["a"]) == nid or str(lk["b"]) == nid:
			c += 1
	return c

func is_over_hot_spring(pos: Vector3) -> bool:
	for sp in [Biomes.SOLSTICE_SPRING, Biomes.SULFUR_SPRING, Biomes.AMBER_SPRING, Vector3(956.0, 0.0, -368.0)]:
		if Vector2(pos.x - sp.x, pos.z - sp.z).length() <= 240.0:
			return true
	return false

func snap_position(kind: String, raw_pos: Vector3) -> Vector3:
	match kind:
		"pontoon":
			return Vector3(raw_pos.x, 0.9, raw_pos.z)
		"drydock":
			return Vector3(raw_pos.x, 0.9, raw_pos.z)
		"balloon":
			# Starts at low tethered staging altitude and hoists smoothly to BALLOON_OPERATING_Y once linked!
			return Vector3(raw_pos.x, maxf(24.0, minf(raw_pos.y, 48.0)), raw_pos.z)
		"dock_ring":
			# Snap right onto the rim of a nearby balloon platform or pylon if within 85 m
			var near := nearest_node(raw_pos, 85.0, "balloon")
			if not near.is_empty():
				return node_world_pos(near) + Vector3(0.0, 0.0, -20.0)
			return Vector3(raw_pos.x, maxf(10.0, raw_pos.y), raw_pos.z)
		"turret":
			return Vector3(raw_pos.x, maxf(1.2, raw_pos.y), raw_pos.z)
		"beacon_mast":
			return Vector3(raw_pos.x, maxf(2.0, raw_pos.y), raw_pos.z)
		_:
			return Vector3(raw_pos.x, maxf(2.0, raw_pos.y), raw_pos.z)

func node_world_pos(n: Dictionary) -> Vector3:
	var base: Vector3 = n["pos"]
	if str(n["kind"]) == "balloon":
		var infl := clampf(float(n.get("inflation", 0.0)), 0.0, 1.0)
		return Vector3(base.x, lerpf(base.y, BALLOON_OPERATING_Y, infl), base.z)
	return base

func nearest_node(pos: Vector3, max_dist := 70.0, filter_kind := "", exclude_id := "") -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for n in nodes:
		var nid := str(n["id"])
		if nid == exclude_id:
			continue
		if not filter_kind.is_empty() and str(n["kind"]) != filter_kind:
			continue
		var wp := node_world_pos(n)
		var d := pos.distance_to(wp)
		if d < best_d:
			best_d = d
			best = n
	return best

func nearest_balloon_over(pos: Vector3, max_hd := 110.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_hd
	for n in nodes:
		if str(n["kind"]) != "balloon":
			continue
		var wp := node_world_pos(n)
		var hd := Vector2(pos.x - wp.x, pos.z - wp.z).length()
		if hd < best_d:
			best_d = hd
			best = n
	return best

func place_module(kind: String, raw_pos: Vector3, available_scrip: int, free_bolt := false) -> Dictionary:
	var spec := module_spec(kind)
	if spec.is_empty():
		return {"ok": false, "message": "Unknown rigging module."}
	var cost := 0 if (free_bolt and kind == "pylon") else int(spec["cost"])
	if available_scrip < cost:
		return {"ok": false, "message": "%s needs %d scrip (%d available)." % [str(spec["name"]), cost, available_scrip]}
	var pos := snap_position(kind, raw_pos)
	for existing in nodes:
		if node_world_pos(existing).distance_to(pos) < 18.0:
			return {"ok": false, "message": "Too close to %s — move clear by at least 18 m." % str(existing["label"])}
	var nid := "rig_%d" % next_node_id
	next_node_id += 1
	var over_spring := is_over_hot_spring(pos)
	var node_rec := {
		"id": nid,
		"kind": kind,
		"label": "%s #%d" % [str(spec["name"]), next_node_id - 1],
		"pos": pos,
		"over_spring": over_spring,
		"inflation": 0.25 if (kind == "balloon" and over_spring) else 0.0,
		"free": free_bolt and kind == "pylon",
	}
	nodes.append(node_rec)
	spent_rigging += cost
	var extra := ""
	if kind == "balloon":
		extra = " Tether it to a pontoon or pylon [L / N] to inflate and hoist the 175 m sky-platform!"
	elif kind == "dock_ring":
		extra = " Link to a balloon or pylon to draw in a moored trader airship!"
	return {
		"ok": true,
		"id": nid,
		"cost": cost,
		"node": node_rec,
		"message": "Wren: Erected %s (-%d scrip).%s" % [str(node_rec["label"]), cost, extra],
	}

func classify_link(a: Dictionary, b: Dictionary) -> String:
	var ka := str(a["kind"])
	var kb := str(b["kind"])
	if ka == "balloon" or kb == "balloon":
		return "balloon_tether"
	if ka == "lift" or kb == "lift":
		return "lift_cable"
	if ka == "pontoon" and kb == "pontoon":
		return "rope_bridge"
	return "pulley_line"

func link_nodes(id_a: String, id_b: String) -> Dictionary:
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return {"ok": false, "message": "Select two distinct rigging anchors to link."}
	var a := node_by_id(id_a)
	var b := node_by_id(id_b)
	if a.is_empty() or b.is_empty():
		return {"ok": false, "message": "Rigging anchor not found."}
	if has_link(id_a, id_b):
		return {"ok": false, "message": "Those anchors are already linked."}
	var span := node_world_pos(a).distance_to(node_world_pos(b))
	if span > MAX_LINK_SPAN:
		return {"ok": false, "message": "Cable span %.0f m exceeds %.0f m maximum — add an intermediate pulley pylon." % [span, MAX_LINK_SPAN]}
	var lkind := classify_link(a, b)
	var lid := "link_%d" % next_link_id
	next_link_id += 1
	var rec := {
		"id": lid,
		"a": id_a,
		"b": id_b,
		"kind": lkind,
		"phase": fposmod(float(next_link_id) * 0.37, 1.0),
	}
	links.append(rec)
	if towing_from_id == id_a or towing_from_id == id_b:
		towing_from_id = ""
	var label := "Thermal Balloon Tether" if lkind == "balloon_tether" else ("Counterweight Lift Cable" if lkind == "lift_cable" else ("Pontoon Rope Bridge" if lkind == "rope_bridge" else "Pulley Cableway"))
	return {
		"ok": true,
		"id": lid,
		"kind": lkind,
		"message": "Ada: Spliced %s between %s and %s (%.0f m) — carriages running! (+%d scrip/cycle)" % [
			label, str(a["label"]), str(b["label"]), span, cycle_payout()
		],
	}

## Cockpit Fly-the-Line verb (`N`): hook a live cable from Node A, fly across space, splice into Node B!
func toggle_fly_cable(craft_pos: Vector3) -> Dictionary:
	if towing_from_id.is_empty():
		var src := nearest_node(craft_pos, 68.0)
		if src.is_empty():
			return {"ok": false, "message": "Fly within 68 m of a rigging anchor to hook a live cable [N], or press [I] to build."}
		towing_from_id = str(src["id"])
		return {
			"ok": true,
			"action": "hooked",
			"from_id": towing_from_id,
			"message": "Rigging cable hooked to %s! Fly to another anchor (<= 460 m) and press [N] to splice." % str(src["label"]),
		}
	var dst := nearest_node(craft_pos, 72.0, "", towing_from_id)
	if not dst.is_empty():
		var res := link_nodes(towing_from_id, str(dst["id"]))
		return res
	var old_src := node_by_id(towing_from_id)
	towing_from_id = ""
	return {
		"ok": true,
		"action": "released",
		"message": "Released rigging cable from %s." % str(old_src.get("label", "anchor")),
	}

func active_balloon_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "balloon" and float(n.get("inflation", 0.0)) >= 0.92:
			c += 1
	return c

func active_dock_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "dock_ring" and link_count_for(str(n["id"])) > 0:
			c += 1
	return c

func active_pulley_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "pulley" and link_count_for(str(n["id"])) > 0:
			c += 1
	return c

func active_lift_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "lift" and link_count_for(str(n["id"])) > 0:
			c += 1
	return c

func active_turret_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "turret":
			c += 1
	return c

func active_beacon_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "beacon_mast":
			c += 1
	return c

func active_windmill_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "windmill" and link_count_for(str(n["id"])) > 0:
			c += 1
	return c

func active_drydock_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "drydock":
			c += 1
	return c

func active_pontoon_count() -> int:
	var c := 0
	for n in nodes:
		if str(n["kind"]) == "pontoon" and link_count_for(str(n["id"])) > 0:
			c += 1
	return c

func drydock_near(pos: Vector3, radius := 40.0) -> Dictionary:
	return nearest_node(pos, radius, "drydock")

func award_thermal_chain() -> Dictionary:
	thermal_chains_completed += 1
	thermal_bonus_earned += THERMAL_CHAIN_BONUS
	total_earned += THERMAL_CHAIN_BONUS
	return {
		"ok": true,
		"pay": THERMAL_CHAIN_BONUS,
		"message": "Silent Thermal Chain! Soared 3 thermals at zero throttle (+%d scrip)." % THERMAL_CHAIN_BONUS,
	}

func beacon_updraft_at(pos: Vector3) -> float:
	var best := 0.0
	for n in nodes:
		if str(n["kind"]) != "beacon_mast":
			continue
		var wp := node_world_pos(n)
		var hd := Vector2(pos.x - wp.x, pos.z - wp.z).length()
		if hd <= 58.0 and pos.y >= wp.y - 4.0 and pos.y <= wp.y + 185.0:
			best = maxf(best, 14.0 * (1.0 - hd / 58.0))
	return best

func cycle_payout(squall := 0.0, has_cranes := false) -> int:
	if links.is_empty():
		return 0
	var wm := active_windmill_count()
	var crane_bonus := active_pontoon_count() * 45 if has_cranes else 0
	var base := links.size() * 45 + active_lift_count() * 50 + active_balloon_count() * 55 + active_dock_count() * 35 + active_turret_count() * 25 + active_beacon_count() * 40 + wm * 35 + active_drydock_count() * 45 + crane_bonus
	var mult := 1.0 + float(active_pulley_count()) * 0.35
	if squall > 0.25 and wm > 0:
		mult *= 1.40
	return int(round(float(base) * mult))

## Auto-firing Brass Flak Defense Turrets defend your rigging hubs from hostile pirates & raids!
func tick_turrets(dt: float, combat) -> int:
	var shots := 0
	for n in nodes:
		if str(n["kind"]) != "turret":
			continue
		var cd := maxf(0.0, float(n.get("fire_cd", 0.0)) - dt)
		n["fire_cd"] = cd
		if cd > 0.0:
			continue
		var wp := node_world_pos(n) + Vector3.UP * 5.2
		var target: Dictionary = combat.nearest_hostile(wp, 420.0)
		if not target.is_empty():
			n["fire_cd"] = 0.55
			var dir := ((target["pos"] as Vector3) - wp).normalized()
			n["aim_yaw"] = atan2(dir.x, -dir.z)
			combat.projectiles.append({
				"kind": "gunner_shell",
				"pos": wp + dir * 4.5,
				"vel": dir * 245.0,
				"dmg": 22.0,
				"ttl": 1.85,
			})
			combat.effects.append({"kind": "flak", "pos": wp + dir * 5.0, "ttl": 0.25})
			shots += 1
	return shots

func collect_earnings() -> Dictionary:
	if pending_scrip <= 0:
		return {"ok": false, "message": "No rigging haul earnings ready yet — link pulleys, lifts, or balloons to earn scrip every 35 s."}
	var pay := pending_scrip
	pending_scrip = 0
	total_earned += pay
	return {
		"ok": true,
		"pay": pay,
		"message": "Wren: Collected +%d scrip from your operating rigging & pulley network!" % pay,
	}

func tick(dt: float, squall := 0.0, has_cranes := false) -> Dictionary:
	var newly_inflated := ""
	# Inflate any tethered hot-spring balloon smoothly up to its 175 m sky-platform elevation!
	for n in nodes:
		if str(n["kind"]) == "balloon":
			var tethered := link_count_for(str(n["id"])) > 0
			var prev := float(n.get("inflation", 0.0))
			if tethered and prev < 1.0:
				var rate := BALLOON_INFLATE_RATE * (1.35 if bool(n.get("over_spring", false)) else 0.90)
				var nxt := minf(1.0, prev + dt * rate)
				n["inflation"] = nxt
				if prev < 0.95 and nxt >= 0.95:
					newly_inflated = str(n["label"])
	# Advance animated cargo carriage phases along every live pulley/lift span
	for lk in links:
		var speed := 0.14 if str(lk["kind"]) == "pulley_line" else (0.18 if str(lk["kind"]) == "lift_cable" else 0.09)
		lk["phase"] = fposmod(float(lk.get("phase", 0.0)) + dt * speed, 1.0)
	# Bank operating contraption haul revenue every CYCLE_SECONDS
	var banked := 0
	if not links.is_empty():
		_cycle_accum += dt
		while _cycle_accum >= CYCLE_SECONDS:
			_cycle_accum -= CYCLE_SECONDS
			var p := cycle_payout(squall, has_cranes)
			if p > 0:
				pending_scrip += p
				cycles_completed += 1
				banked += p
	return {"inflated": newly_inflated, "banked": banked}

## Inflated player-built Hot-Spring Lift Balloons create real landable ON RUNWAY wooden sky-decks!
func runway_height_at(pos: Vector3) -> float:
	for n in nodes:
		if str(n["kind"]) != "balloon":
			continue
		if float(n.get("inflation", 0.0)) < 0.85:
			continue
		var c := node_world_pos(n)
		if absf(pos.x - c.x) <= BALLOON_DECK_HALF.x and absf(pos.z - c.z) <= BALLOON_DECK_HALF.y and pos.y >= c.y - 3.0:
			return c.y
	return -1000.0

func start_balloon_tug(bid: String) -> Dictionary:
	var n := node_by_id(bid)
	if n.is_empty() or str(n["kind"]) != "balloon":
		return {"ok": false, "message": "Aim harpoon at one of your Hot-Spring Lift Balloons to tug it."}
	var keep: Array[Dictionary] = []
	for lk in links:
		if str(lk["a"]) != bid and str(lk["b"]) != bid:
			keep.append(lk)
	links = keep
	if towing_from_id == bid:
		towing_from_id = ""
	tug_balloon_id = bid
	tug_vel = Vector3.ZERO
	return {"ok": true, "node": n, "message": "Hitched %s! Fly gently to tow it to a new thermal vent, then press [G] to drop anchor." % str(n["label"])}

func tick_balloon_tug(dt: float, craft_pos: Vector3, craft_yaw: float, wind: Vector3) -> void:
	if tug_balloon_id.is_empty():
		return
	var n := node_by_id(tug_balloon_id)
	if n.is_empty():
		tug_balloon_id = ""
		tug_vel = Vector3.ZERO
		return
	var fwd := Vector3(sin(craft_yaw), 0.0, -cos(craft_yaw))
	var cur := node_world_pos(n)
	var target := craft_pos - fwd * 68.0
	target.y = maxf(32.0, craft_pos.y - 6.0)
	var wanted := (target - cur) * 0.95 + wind * 0.35
	tug_vel = tug_vel.lerp(wanted, minf(1.0, dt * 1.8))
	var next_wp := cur + tug_vel * dt
	next_wp.y = maxf(32.0, next_wp.y)
	# Write back into base pos so inflation stays intact!
	var infl := clampf(float(n.get("inflation", 0.0)), 0.0, 1.0)
	var base_y := (next_wp.y - BALLOON_OPERATING_Y * infl) / maxf(0.05, 1.0 - infl) if infl < 0.95 else 38.0
	n["pos"] = Vector3(next_wp.x, clampf(base_y, 24.0, 140.0), next_wp.z)

func drop_balloon_anchor() -> Dictionary:
	if tug_balloon_id.is_empty():
		return {"ok": false}
	var n := node_by_id(tug_balloon_id)
	tug_balloon_id = ""
	tug_vel = Vector3.ZERO
	if n.is_empty():
		return {"ok": false}
	var p: Vector3 = n["pos"]
	var over_sp := is_over_hot_spring(p)
	n["over_spring"] = over_sp
	balloons_relocated += 1
	return {
		"ok": true,
		"node": n,
		"over_spring": over_sp,
		"message": "Anchored %s at new mooring%s!" % [str(n["label"]), " (OVER HOT SPRING THERMAL!)" if over_sp else ""],
	}

func record() -> Dictionary:
	var out_nodes: Array = []
	for n in nodes:
		var p: Vector3 = n["pos"]
		out_nodes.append({
			"id": str(n["id"]),
			"kind": str(n["kind"]),
			"label": str(n["label"]),
			"pos": [p.x, p.y, p.z],
			"over_spring": bool(n.get("over_spring", false)),
			"inflation": float(n.get("inflation", 0.0)),
			"free": bool(n.get("free", false)),
		})
	var out_links: Array = []
	for lk in links:
		out_links.append({
			"id": str(lk["id"]),
			"a": str(lk["a"]),
			"b": str(lk["b"]),
			"kind": str(lk["kind"]),
			"phase": float(lk.get("phase", 0.0)),
		})
	return {
		"nodes": out_nodes,
		"links": out_links,
		"next_node_id": next_node_id,
		"next_link_id": next_link_id,
		"spent_rigging": spent_rigging,
		"pending_scrip": pending_scrip,
		"total_earned": total_earned,
		"cycles_completed": cycles_completed,
		"thermal_chains_completed": thermal_chains_completed,
		"thermal_bonus_earned": thermal_bonus_earned,
		"balloons_relocated": balloons_relocated,
	}

func restore(data: Dictionary) -> bool:
	nodes.clear()
	links.clear()
	towing_from_id = ""
	tug_balloon_id = ""
	tug_vel = Vector3.ZERO
	next_node_id = 1
	next_link_id = 1
	spent_rigging = 0
	pending_scrip = 0
	total_earned = 0
	cycles_completed = 0
	thermal_chains_completed = 0
	thermal_bonus_earned = 0
	balloons_relocated = 0
	_cycle_accum = 0.0
	if data.is_empty():
		return true
	if not (data.get("nodes") is Array) or not (data.get("links") is Array):
		return false
	var id_set: Dictionary = {}
	var expected_spent := 0
	for raw_n in data["nodes"]:
		if not (raw_n is Dictionary):
			return false
		var nid := str(raw_n.get("id", ""))
		var kind := str(raw_n.get("kind", ""))
		var pa = raw_n.get("pos")
		if nid.is_empty() or id_set.has(nid) or not (kind in VALID_KINDS) or not (pa is Array) or pa.size() != 3:
			return false
		var spec := module_spec(kind)
		var is_free := bool(raw_n.get("free", false))
		if is_free and kind != "pylon":
			return false
		if not is_free:
			expected_spent += int(spec["cost"])
		var pos := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		var infl := float(raw_n.get("inflation", 0.0))
		if infl < 0.0 or infl > 1.05:
			return false
		id_set[nid] = true
		nodes.append({
			"id": nid,
			"kind": kind,
			"label": str(raw_n.get("label", str(spec["name"]))),
			"pos": pos,
			"over_spring": bool(raw_n.get("over_spring", false)),
			"inflation": clampf(infl, 0.0, 1.0),
			"free": is_free,
		})
	for raw_l in data["links"]:
		if not (raw_l is Dictionary):
			return false
		var a := str(raw_l.get("a", ""))
		var b := str(raw_l.get("b", ""))
		if not id_set.has(a) or not id_set.has(b) or a == b:
			return false
		links.append({
			"id": str(raw_l.get("id", "link_%d" % (links.size() + 1))),
			"a": a,
			"b": b,
			"kind": str(raw_l.get("kind", "pulley_line")),
			"phase": clampf(float(raw_l.get("phase", 0.0)), 0.0, 1.0),
		})
	var saved_spent := int(data.get("spent_rigging", expected_spent))
	if saved_spent < 0 or saved_spent != expected_spent:
		return false
	spent_rigging = saved_spent
	pending_scrip = int(data.get("pending_scrip", 0))
	total_earned = int(data.get("total_earned", 0))
	cycles_completed = int(data.get("cycles_completed", 0))
	thermal_chains_completed = int(data.get("thermal_chains_completed", 0))
	thermal_bonus_earned = int(data.get("thermal_bonus_earned", 0))
	balloons_relocated = int(data.get("balloons_relocated", 0))
	if pending_scrip < 0 or total_earned < 0 or cycles_completed < 0 or thermal_chains_completed < 0 or thermal_bonus_earned < 0 or balloons_relocated < 0:
		return false
	if thermal_bonus_earned != thermal_chains_completed * THERMAL_CHAIN_BONUS:
		return false
	next_node_id = maxi(int(data.get("next_node_id", nodes.size() + 1)), nodes.size() + 1)
	next_link_id = maxi(int(data.get("next_link_id", links.size() + 1)), links.size() + 1)
	return true
