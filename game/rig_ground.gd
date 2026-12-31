extends RefCounted
## Lifelines L1 · Terrain-grounded rigging rules.
## Anchors drop onto the real world: pylons bolt into rock (even cliff faces), towers need a
## level ledge, pontoons must float on open water, and every cable must clear the terrain.

const TIDE_LINE := 3.5          # hits below this are tidal sand / shingle — won't hold an anchor
const PYLON_MIN_UP := 0.30      # ~72° — winch pylons bolt into steep rock faces
const TOWER_MIN_UP := 0.72      # ~44° — pulley / lift / beacon towers need a ledge
const TURRET_MIN_UP := 0.70
const WINDMILL_MIN_Y := 35.0
const WINDMILL_MIN_UP := 0.65
const SEARCH_RINGS := [0.0, 5.0, 10.0, 15.0]
const CABLE_END_SKIP := 7.0     # metres at each end that may sit inside the anchor's rock

static func _probe(shore, xz: Vector3) -> Dictionary:
	var top := Vector3(xz.x, 720.0, xz.z)
	var bottom := Vector3(xz.x, -6.0, xz.z)
	var hit: Dictionary = shore.trace(top, bottom)
	if hit.is_empty():
		return {"water": true}
	var hp: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	return {"water": hp.y < 0.6, "pos": hp, "up": n.normalized().dot(Vector3.UP)}

static func _check_kind(kind: String, probe: Dictionary) -> Dictionary:
	var water := bool(probe.get("water", false))
	var pos: Vector3 = probe.get("pos", Vector3.ZERO)
	var up := float(probe.get("up", 0.0))
	match kind:
		"pontoon":
			if water:
				return {"ok": true, "surface": "water"}
			return {"ok": false, "reason": "Pontoons float — move the cursor out over open water."}
		"drydock":
			if water:
				return {"ok": true, "surface": "water"}
			return {"ok": false, "reason": "Floating Drydocks float — move the cursor out over open water."}
		"turret":
			if water:
				return {"ok": true, "surface": "water"}
			if pos.y < TIDE_LINE:
				return {"ok": false, "reason": "Tidal sand won't hold a gun raft — use open water or rock."}
			if up < TURRET_MIN_UP:
				return {"ok": false, "reason": "Too steep for a gun casemate (%d°)." % roundi(rad_to_deg(acos(clampf(up, -1.0, 1.0))))}
			return {"ok": true, "surface": "rock"}
		"pylon", "pulley":
			if water:
				return {"ok": false, "reason": "Open water — anchors need rock. Use a Pontoon [1] on water."}
			if pos.y < TIDE_LINE:
				return {"ok": false, "reason": "Tidal sand & shingle won't hold an anchor — move up onto the rock."}
			if up < PYLON_MIN_UP:
				return {"ok": false, "reason": "Overhanging rock — find a face the bolt can bite into."}
			return {"ok": true, "surface": "rock face" if up < TOWER_MIN_UP else "rock"}
		"lift", "beacon_mast":
			if water:
				return {"ok": false, "reason": "Towers need solid ground — no rock under the cursor."}
			if pos.y < TIDE_LINE:
				return {"ok": false, "reason": "Tidal sand won't carry a tower — find a rock ledge above the tide."}
			if up < TOWER_MIN_UP:
				return {"ok": false, "reason": "Too steep for a tower (%d°) — find a ledge, or bolt a Winch Pylon [2] here." % roundi(rad_to_deg(acos(clampf(up, -1.0, 1.0))))}
			return {"ok": true, "surface": "ledge"}
		"windmill":
			if water:
				return {"ok": false, "reason": "Windmills need a high rock ridge (35 m+)."}
			if pos.y < WINDMILL_MIN_Y:
				return {"ok": false, "reason": "Too low for steady ridge wind (%.0f m) — place above 35 m." % pos.y}
			if up < WINDMILL_MIN_UP:
				return {"ok": false, "reason": "Too steep for a Windmill tower (%d°)." % roundi(rad_to_deg(acos(clampf(up, -1.0, 1.0))))}
			return {"ok": true, "surface": "ridge ledge"}
	return {"ok": true, "surface": "air"}

## Resolve the cursor into a grounded placement. Searches small rings around the cursor so
## the anchor "falls" onto the nearest valid surface. Balloons & dock rings keep their own rules.
static func resolve(shore, kind: String, raw: Vector3) -> Dictionary:
	if shore == null or kind in ["balloon", "dock_ring"]:
		return {"ok": true, "pos": raw, "surface": "air", "grounded": false}
	var first_reason := ""
	for r in SEARCH_RINGS:
		var steps := 1 if r <= 0.0 else 8
		for i in steps:
			var a := TAU * float(i) / float(steps)
			var xz := raw + Vector3(cos(a) * r, 0.0, sin(a) * r)
			var probe := _probe(shore, xz)
			var verdict := _check_kind(kind, probe)
			if bool(verdict["ok"]):
				var p: Vector3
				if str(verdict["surface"]) == "water":
					p = Vector3(xz.x, 0.9, xz.z)
				else:
					p = probe["pos"]
				return {"ok": true, "pos": p, "surface": str(verdict["surface"]), "grounded": true, "up": float(probe.get("up", 1.0))}
			if first_reason.is_empty():
				first_reason = str(verdict.get("reason", "No valid ground here."))
	return {"ok": false, "pos": raw, "reason": first_reason, "grounded": false}

## Cable must clear rock between anchors (ends may sit inside their own anchor's rock).
static func cable_clear(shore, a: Vector3, b: Vector3) -> Dictionary:
	if shore == null:
		return {"ok": true}
	var span := a.distance_to(b)
	if span <= CABLE_END_SKIP * 2.0 + 1.0:
		return {"ok": true}
	var dir := (b - a) / span
	var p0 := a + dir * CABLE_END_SKIP + Vector3.UP * 1.5
	var p1 := b - dir * CABLE_END_SKIP + Vector3.UP * 1.5
	var hit: Dictionary = shore.trace(p0, p1)
	if hit.is_empty():
		hit = shore.trace(p1, p0)
	if hit.is_empty():
		return {"ok": true}
	return {"ok": false, "block": hit["position"]}
