extends RefCounted
## Phase L2 · Balloon-Hoist Salvage (Heavy Pre-Surge Submerged Relics).
## Authoritative persisted state owned by Career ("salvage_hoist" v2 block).
## Submerged relics sit visibly beneath shallow water; too heavy for a seaplane alone,
## so the player floats/hovers a Hot-Spring Lift Balloon overhead, harpoons the wreck [Shift],
## watches the balloon dip & winch the dripping relic up over 12 s, then claims it afloat [F].

const HOIST_SECONDS := 12.0
const BALLOON_MAX_RANGE := 110.0
const CLAIM_RADIUS := 34.0
const SUBMERGED_Y := -5.5
const SURFACED_Y := 1.35

const SITES := [
	{
		"id": "sunbreak_turbine",
		"name": "Sunbreak Brass Turbine",
		"biome": "Sunbreak Shoals",
		"pos": Vector3(240.0, SUBMERGED_Y, 290.0),
		"pay": 260,
		"speaker": "wren",
		"shape": "turbine",
		"hoist_line": "Wren: Hoist chain caught the Brass Turbine! Keep clear while the balloon strains her up.",
		"surfaced_line": "Wren: Turbine's breached the surface! Splash down beside the wooden sling and press [F] to claim it.",
	},
	{
		"id": "caldera_bathysphere",
		"name": "Caldera Thermal Bathysphere",
		"biome": "Caldera Hot Springs",
		"pos": Vector3(2220.0, SUBMERGED_Y, -1085.0),
		"pay": 300,
		"speaker": "ada",
		"shape": "bathysphere",
		"hoist_line": "Ada: Chain latched the old Thermal Bathysphere! Watch that balloon dip under two tonnes of bronze.",
		"surfaced_line": "Ada: Bathysphere's bobbing in the Sulfur Basin! Set down on the water and press [F] to collect.",
	},
	{
		"id": "deadmans_gondola",
		"name": "Deadman's Sunken Gondola",
		"biome": "Red-Arch Pirate Reef",
		"pos": Vector3(-2960.0, SUBMERGED_Y, -560.0),
		"pay": 340,
		"speaker": "bram",
		"shape": "gondola",
		"hoist_line": "Bram: Harpoon's fast on the Sunken Gondola! Keep watch on the red-pennants while she rises.",
		"surfaced_line": "Bram: Gondola's clear of the reef! Drop onto the water and press [F] to snag the vault inside.",
	},
]

const VALID_STATES := ["submerged", "hoisting", "surfaced", "recovered"]

var states: Dictionary = {}  # id -> {state, progress, balloon_id}
var total_earned := 0

func _init() -> void:
	for s in SITES:
		states[str(s["id"])] = {"state": "submerged", "progress": 0.0, "balloon_id": ""}

static func site_spec(sid: String) -> Dictionary:
	for s in SITES:
		if str(s["id"]) == sid:
			return s
	return {}

func site_state(sid: String) -> Dictionary:
	if not states.has(sid):
		return {"state": "submerged", "progress": 0.0, "balloon_id": ""}
	return states[sid]

func recovered_count() -> int:
	var c := 0
	for s in SITES:
		if str(site_state(str(s["id"]))["state"]) == "recovered":
			c += 1
	return c

func active_sites() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in SITES:
		var sid := str(s["id"])
		var st := site_state(sid)
		if str(st["state"]) != "recovered":
			out.append({
				"id": sid,
				"name": str(s["name"]),
				"pos": s["pos"],
				"pay": int(s["pay"]),
				"state": str(st["state"]),
				"progress": float(st["progress"]),
				"balloon_id": str(st["balloon_id"]),
			})
	return out

func relic_world_pos(sid: String) -> Vector3:
	var spec := site_spec(sid)
	if spec.is_empty():
		return Vector3.ZERO
	var base: Vector3 = spec["pos"]
	var st := site_state(sid)
	var kind := str(st["state"])
	if kind == "surfaced":
		return Vector3(base.x, SURFACED_Y, base.z)
	if kind == "hoisting":
		return Vector3(base.x, lerpf(SUBMERGED_Y, SURFACED_Y, clampf(float(st["progress"]), 0.0, 1.0)), base.z)
	return base

func nearest_submerged(pos: Vector3, max_dist := 175.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for s in SITES:
		var sid := str(s["id"])
		if str(site_state(sid)["state"]) != "submerged":
			continue
		var p: Vector3 = s["pos"]
		var d := pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = s
	return best

func nearest_surfaced(pos: Vector3, max_dist := CLAIM_RADIUS) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for s in SITES:
		var sid := str(s["id"])
		if str(site_state(sid)["state"]) != "surfaced":
			continue
		var p := relic_world_pos(sid)
		var hd := Vector2(pos.x - p.x, pos.z - p.z).length()
		if hd < best_d:
			best_d = hd
			best = s
	return best

func start_hoist(sid: String, balloon_node: Dictionary) -> Dictionary:
	var spec := site_spec(sid)
	if spec.is_empty():
		return {"ok": false, "message": "Unknown salvage wreck."}
	var st := site_state(sid)
	if str(st["state"]) != "submerged":
		return {"ok": false, "message": "%s is already %s." % [str(spec["name"]), str(st["state"])]}
	if balloon_node.is_empty() or str(balloon_node.get("kind", "")) != "balloon":
		return {"ok": false, "message": "Too heavy for the plane — float a Hot-Spring Lift Balloon [I → 5] overhead first!"}
	var bp: Vector3 = balloon_node["pos"]
	var rp: Vector3 = spec["pos"]
	var hd := Vector2(bp.x - rp.x, bp.z - rp.z).length()
	if hd > BALLOON_MAX_RANGE:
		return {"ok": false, "message": "Nearest balloon is %.0f m away — place one within %.0f m of %s." % [hd, BALLOON_MAX_RANGE, str(spec["name"])]}
	st["state"] = "hoisting"
	st["progress"] = 0.0
	st["balloon_id"] = str(balloon_node["id"])
	states[sid] = st
	return {
		"ok": true,
		"site": spec,
		"message": str(spec["hoist_line"]),
	}

func balloon_hoist_dip(balloon_id: String) -> float:
	if balloon_id.is_empty():
		return 0.0
	for s in SITES:
		var sid := str(s["id"])
		var st := site_state(sid)
		if str(st["state"]) == "hoisting" and str(st["balloon_id"]) == balloon_id:
			var p := clampf(float(st["progress"]), 0.0, 1.0)
			return -14.0 * sin(p * PI)
	return 0.0

func tick(dt: float, rigging) -> Dictionary:
	var surfaced: Array[Dictionary] = []
	for s in SITES:
		var sid := str(s["id"])
		var st := site_state(sid)
		if str(st["state"]) != "hoisting":
			continue
		var bid := str(st["balloon_id"])
		if rigging == null or rigging.node_by_id(bid).is_empty():
			st["state"] = "submerged"
			st["progress"] = 0.0
			st["balloon_id"] = ""
			states[sid] = st
			continue
		var nxt := minf(1.0, float(st["progress"]) + dt / HOIST_SECONDS)
		st["progress"] = nxt
		if nxt >= 1.0:
			st["state"] = "surfaced"
			surfaced.append(s)
		states[sid] = st
	return {"surfaced": surfaced[0] if not surfaced.is_empty() else {}}

func claim_surfaced(pos: Vector3, speed: float, wet: bool) -> Dictionary:
	if not wet or speed > 12.5:
		return {"ok": false}
	var spec := nearest_surfaced(pos, CLAIM_RADIUS)
	if spec.is_empty():
		return {"ok": false}
	var sid := str(spec["id"])
	var st := site_state(sid)
	var pay := int(spec["pay"])
	st["state"] = "recovered"
	st["progress"] = 1.0
	states[sid] = st
	total_earned += pay
	return {
		"ok": true,
		"pay": pay,
		"site": spec,
		"message": "Salvage logged · %s recovered! (+%d scrip)" % [str(spec["name"]), pay],
	}

func record() -> Dictionary:
	var out := {}
	for s in SITES:
		var sid := str(s["id"])
		var st := site_state(sid)
		out[sid] = {
			"state": str(st["state"]),
			"progress": float(st["progress"]),
			"balloon_id": str(st["balloon_id"]),
		}
	return {"sites": out, "total_earned": total_earned}

func restore(data: Dictionary) -> bool:
	if data.is_empty():
		_init()
		total_earned = 0
		return true
	var sites_var: Variant = data.get("sites")
	var earned_var: Variant = data.get("total_earned", 0)
	if not (sites_var is Dictionary) or not (typeof(earned_var) in [TYPE_INT, TYPE_FLOAT]):
		return false
	var earned := int(earned_var)
	if earned < 0:
		return false
	var sites_d: Dictionary = sites_var
	for k in sites_d:
		if site_spec(str(k)).is_empty():
			return false
	var next_states: Dictionary = {}
	var expected_earned := 0
	for s in SITES:
		var sid := str(s["id"])
		var raw: Variant = sites_d.get(sid, {"state": "submerged", "progress": 0.0, "balloon_id": ""})
		if not (raw is Dictionary):
			return false
		var rd: Dictionary = raw
		var st_name := str(rd.get("state", "submerged"))
		var prog_var: Variant = rd.get("progress", 0.0)
		var bid_var: Variant = rd.get("balloon_id", "")
		if not (st_name in VALID_STATES):
			return false
		if not (typeof(prog_var) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(prog_var)):
			return false
		var prog := float(prog_var)
		if prog < 0.0 or prog > 1.0:
			return false
		if typeof(bid_var) != TYPE_STRING:
			return false
		if st_name == "recovered":
			expected_earned += int(s["pay"])
		next_states[sid] = {"state": st_name, "progress": prog, "balloon_id": str(bid_var)}
	if earned != expected_earned:
		return false
	states = next_states
	total_earned = earned
	return true
