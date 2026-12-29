extends RefCounted
## Sprint D3 · Live Bay Navigation Graph (A*).
## Pure GDScript walkable connectivity graph rebuilt whenever bay layout or stamped terrain changes.
## Enforces real physical connectivity: no walking across open water gaps, no scaling cliffs without
## stairs_flight, cliff_rope_net, or cliff_cargo_lift.

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")

const STEP_HEIGHT_MAX := 0.95  ## Max horizontal walk step-up without stairs/lift

var nodes: Array[Dictionary] = []  ## [{id, pos, kind, surface, piece_id}]
var adj: Array = []                ## Array[Array[Dictionary]] -> [{to, cost, kind}]
var _walk_boxes: Array[Dictionary] = []  ## [{pos, yaw, hx, hz, min_y, max_y, kind}]
var revision := 0

func rebuild(bay_node, bay_builder) -> void:
	nodes.clear()
	adj.clear()
	_walk_boxes.clear()
	revision += 1

	var c: Vector3 = FirstLightBay.CENTER

	# 1. Base FirstLightBay Old Wharf spine & T-Head (DECK_Y = 1.05)
	for z_off in [8.0, 11.5, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 44.0, 48.0, 52.0, 56.0]:
		_add_node(c + Vector3(0.0, FirstLightBay.DECK_Y, z_off), "wharf", "Old Wharf", "")
	for x_off in [-5.2, -2.8, 2.8, 5.2]:
		_add_node(c + Vector3(x_off, FirstLightBay.DECK_Y, 9.5), "wharf", "Wharf T-Head", "")
		_add_node(c + Vector3(x_off, FirstLightBay.DECK_Y, 12.2), "wharf", "Wharf T-Head", "")
	# Wharf-to-beach transition node
	_add_node(c + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5), "beach", "First Light Beach", "")

	# 2. Curved First Light Beach lattice (step 5.5 m) + exact salvage pile spots
	var beach_surf: Array = FirstLightBay.SURFACES[0]
	var bx := -38.5
	while bx <= 38.6:
		var bz := 57.5
		while bz <= 85.5:
			var lp := Vector3(bx, FirstLightBay.BEACH_Y, bz)
			if FirstLightBay._inside_surface(lp, beach_surf):
				_add_node(c + lp, "beach", "First Light Beach", "")
			bz += 5.5
		bx += 5.5
	if bay_node != null and bay_node.get("salvage_nodes") is Array:
		for sn in bay_node.salvage_nodes:
			var sp: Vector3 = sn["world_pos"]
			_add_node(Vector3(sp.x, FirstLightBay.BEACH_Y, sp.z), "salvage", str(sn.get("label", "Salvage")), "")
	# Public Tide-Catch Rack waypoint on east lee shore frontage (Sprint 02)
	_add_node(FirstLightBay.TIDE_RACK_POS, "salvage", "Public Tide Catch Rack", "")

	# 3. Cliff Lookout terrace (LOOKOUT_Y = 10.6), Cliff Rope Net, and Walkable Bluff Switchback (Sprint 02)
	for lx in [9.0, 12.0, 15.0]:
		for lz in [86.4, 89.5, 92.0]:
			_add_node(c + Vector3(lx, FirstLightBay.LOOKOUT_Y, lz), "lookout", "Cliff Lookout", "")
	var net_bot := _add_node(c + Vector3(12.0, FirstLightBay.BEACH_Y, 83.2), "climb_end", "Cliff Cargo Net Bottom", "")
	var net_top := _add_node(c + Vector3(12.0, FirstLightBay.LOOKOUT_Y, 86.4), "climb_end", "Cliff Cargo Net Top", "")
	_add_edge(net_bot, net_top, 16.0, "climb")
	var prev_sb := -1
	for r in FirstLightBay.SWITCHBACK_RAMPS:
		var ra: Vector3 = c + (r["a"] as Vector3)
		var rb: Vector3 = c + (r["b"] as Vector3)
		var rm := (ra + rb) * 0.5
		var id_a := _add_node(ra, "switchback", str(r["name"]), "")
		var id_m := _add_node(rm, "switchback", str(r["name"]), "")
		var id_b := _add_node(rb, "switchback", str(r["name"]), "")
		var seg_d := ra.distance_to(rm) * 0.85
		_add_edge(id_a, id_m, seg_d, "switchback")
		_add_edge(id_m, id_b, seg_d, "switchback")
		if prev_sb >= 0:
			_add_edge(prev_sb, id_a, (nodes[prev_sb]["pos"] as Vector3).distance_to(ra) * 0.85, "switchback")
		prev_sb = id_b

	# 4. Stamped extra_surfaces (clifftop plateaus, W1/D4 Terrain Stamps)
	for s in FirstLightBay.extra_surfaces:
		var min_x := float(s[0])
		var max_x := float(s[1])
		var min_z := float(s[2])
		var max_z := float(s[3])
		var sy := float(s[4])
		var sname := str(s[5])
		var sx := min_x + 2.0
		while sx <= max_x - 1.5:
			var sz := min_z + 2.0
			while sz <= max_z - 1.5:
				var lp := Vector3(sx, sy, sz)
				if FirstLightBay._inside_surface(lp, s):
					_add_node(c + lp, "plateau", sname, "")
				sz += 5.5
			sx += 5.5
		# Always include exact center of plateau
		var mid_lp := Vector3((min_x + max_x) * 0.5, sy, (min_z + max_z) * 0.5)
		if FirstLightBay._inside_surface(mid_lp, s):
			_add_node(c + mid_lp, "plateau", sname, "")
	# 4b. MA-1 Remote Engineering Site ledges (walkable rock plateaus)
	for rs in BayEngineering.REMOTE_SITES:
		var rsp: Vector3 = rs["pos"]
		var rhalf: Vector2 = rs["pad_half"]
		var rname := str(rs["name"])
		_add_node(rsp, "plateau", rname, "")
		_add_node(BayEngineering.rack_world_pos(str(rs["id"])), "plateau", rname, "")
		_add_node(BayEngineering.deposit_world_pos(str(rs["id"])), "salvage", str(rs["deposit_label"]), "")
		for ox in [-rhalf.x * 0.6, 0.0, rhalf.x * 0.6]:
			for oz in [-rhalf.y * 0.6, 0.0, rhalf.y * 0.6]:
				if absf(ox) > 0.1 or absf(oz) > 0.1:
					_add_node(rsp + Vector3(ox, 0.0, oz), "plateau", rname, "")

	# 5. Placed walkable KitPieces (wharf_deck, walkway_ramp, rope_bridge, stairs_flight, cliff_cargo_lift, buildings)
	var lift_pieces: Array[Dictionary] = []
	if bay_builder != null:
		for rec in bay_builder.placed:
			var kid := str(rec["kit_id"])
			var pid := str(rec["id"])
			var kp: Resource = KitCatalog.get_piece(kid)
			if kp == null:
				continue
			var pos: Vector3 = rec["pos"]
			var yaw: float = float(rec.get("yaw", 0.0))
			# Staged construction sites are target waypoints ONLY — NEVER walkable floor boxes!
			if str(rec.get("state", "complete")) == "staged":
				_add_node(pos, "site", "Staged " + str(kp.display_name), pid)
				continue
			var wh: Vector2 = kp.walkable_half
			if wh.x <= 0.05 or wh.y <= 0.05:
				continue
			var basis := Basis(Vector3.UP, -yaw)
			if kid == "stairs_flight":
				_walk_boxes.append({"pos": pos, "yaw": yaw, "hx": wh.x + 0.55, "hz": wh.y + 0.55, "min_y": pos.y - 0.5, "max_y": pos.y + 3.0, "kind": "stairs"})
				var b_id := _add_node(pos + basis * Vector3(0.0, 0.0, 2.0), "stairs", "Stairs Bot", pid)
				var m_id := _add_node(pos + basis * Vector3(0.0, 1.2, 0.0), "stairs", "Stairs Mid", pid)
				var t_id := _add_node(pos + basis * Vector3(0.0, 2.4, -2.0), "stairs", "Stairs Top", pid)
				_add_edge(b_id, m_id, 2.6, "stairs")
				_add_edge(m_id, t_id, 2.6, "stairs")
			elif kid == "rope_bridge":
				_walk_boxes.append({"pos": pos, "yaw": yaw, "hx": wh.x + 0.55, "hz": wh.y + 0.65, "min_y": pos.y - 0.8, "max_y": pos.y + 0.9, "kind": "bridge"})
				var s_id := _add_node(pos + basis * Vector3(0.0, 0.0, 2.9), "bridge", "Rope Bridge", pid)
				var m_id := _add_node(pos, "bridge", "Rope Bridge", pid)
				var n_id := _add_node(pos + basis * Vector3(0.0, 0.0, -2.9), "bridge", "Rope Bridge", pid)
				_add_edge(s_id, m_id, 3.1, "bridge")
				_add_edge(m_id, n_id, 3.1, "bridge")
			elif kid == "cliff_cargo_lift":
				_walk_boxes.append({"pos": pos, "yaw": yaw, "hx": wh.x + 0.55, "hz": wh.y + 0.55, "min_y": pos.y - 0.8, "max_y": pos.y + 0.9, "kind": "lift"})
				var base_id := _add_node(pos, "lift", "Cliff Cargo Lift", pid)
				lift_pieces.append({"pos": pos, "pid": pid, "node_id": base_id})
			else:
				_walk_boxes.append({"pos": pos, "yaw": yaw, "hx": wh.x + 0.45, "hz": wh.y + 0.45, "min_y": pos.y - 0.8, "max_y": pos.y + 0.9, "kind": "deck"})
				var c_id := _add_node(pos, "piece", str(kp.display_name), pid)
				if kid in ["wharf_deck", "walkway_ramp", "covered_pier"]:
					for loc in [
						Vector3(wh.x * 0.88, 0.0, 0.0),
						Vector3(-wh.x * 0.88, 0.0, 0.0),
						Vector3(0.0, 0.0, wh.y * 0.88),
						Vector3(0.0, 0.0, -wh.y * 0.88),
					]:
						var e_id := _add_node(pos + basis * loc, "deck_edge", str(kp.display_name), pid)
						_add_edge(c_id, e_id, loc.length(), "walk")

	# 6. Connect vertical Cliff Cargo Lift shafts to walkable surfaces above or below (within 8.0 m XZ)
	for lp_info in lift_pieces:
		var lpos: Vector3 = lp_info["pos"]
		var lpid: String = str(lp_info["pid"])
		var lid: int = int(lp_info["node_id"])
		var best_other := -1
		var best_score := 99999.0
		for ni in nodes.size():
			if ni == lid:
				continue
			var np: Vector3 = nodes[ni]["pos"]
			var dy := absf(np.y - lpos.y)
			if dy < 2.0 or dy > 18.0:
				continue
			var dxz := Vector2(np.x - lpos.x, np.z - lpos.z).length()
			if dxz <= 8.5:
				var sc := dxz * 2.0 + dy * 0.25
				if sc < best_score:
					best_score = sc
					best_other = ni
		if best_other >= 0:
			_add_edge(lid, best_other, 4.2, "lift")
		elif lpos.y > FirstLightBay.BEACH_Y + 2.0:
			# Elevated lift directly over beach/wharf — create a bottom landing node if terrain exists below!
			var probe := Vector3(lpos.x, FirstLightBay.BEACH_Y, lpos.z - 4.0)
			var fy := FirstLightBay.walkable_floor_near(probe, FirstLightBay.BEACH_Y)
			if fy > -100.0:
				var bot_id := _add_node(Vector3(probe.x, fy, probe.z), "lift_bot", "Cliff Lift Base", lpid)
				_add_edge(lid, bot_id, 4.2, "lift")

	# 7. Connect horizontally walkable edges ONLY when every midpoint lies over solid ground/deck/bridge!
	var n_count := nodes.size()
	for i in n_count:
		var pi: Vector3 = nodes[i]["pos"]
		var ki := str(nodes[i]["kind"])
		for j in range(i + 1, n_count):
			var pj: Vector3 = nodes[j]["pos"]
			var kj := str(nodes[j]["kind"])
			if ki == "site" and kj == "site":
				continue
			var dy := absf(pi.y - pj.y)
			if dy > STEP_HEIGHT_MAX:
				continue
			var dxz := Vector2(pi.x - pj.x, pi.z - pj.z).length()
			if dxz < 0.05:
				_add_edge(i, j, 0.1, "walk")
				continue
			var max_reach := 6.8 if (ki in ["beach", "plateau", "salvage"] and kj in ["beach", "plateau", "salvage"]) else 4.6
			if dxz > max_reach:
				continue
			if ki == "site" or kj == "site":
				var solid_p := pj if ki == "site" else pi
				var site_p := pi if ki == "site" else pj
				if _point_has_floor(solid_p) and _point_has_floor(solid_p.lerp(site_p, 0.35)):
					_add_edge(i, j, pi.distance_to(pj), "walk")
			elif _segment_is_walkable(pi, pj):
				_add_edge(i, j, pi.distance_to(pj), "walk")

func _add_node(pos: Vector3, kind: String, surface: String, piece_id: String) -> int:
	var id := nodes.size()
	nodes.append({"id": id, "pos": pos, "kind": kind, "surface": surface, "piece_id": piece_id})
	adj.append([])
	return id

func _add_edge(u: int, v: int, cost: float, kind: String) -> void:
	if u == v or u < 0 or v < 0:
		return
	for e in adj[u]:
		if int(e["to"]) == v:
			if cost < float(e["cost"]):
				e["cost"] = cost
				e["kind"] = kind
			return
	(adj[u] as Array).append({"to": v, "cost": cost, "kind": kind})
	(adj[v] as Array).append({"to": u, "cost": cost, "kind": kind})

func _point_has_floor(p: Vector3) -> bool:
	if FirstLightBay.walkable_floor_near(p, p.y) > -100.0:
		return true
	if BayEngineering.walkable_floor_near(p, p.y) > -100.0:
		return true
	for wb in _walk_boxes:
		if p.y < float(wb["min_y"]) or p.y > float(wb["max_y"]):
			continue
		var rel: Vector3 = p - (wb["pos"] as Vector3)
		var inv_rot := Basis(Vector3.UP, float(wb["yaw"])) * rel
		if absf(inv_rot.x) <= float(wb["hx"]) and absf(inv_rot.z) <= float(wb["hz"]):
			return true
	return false

func _segment_is_walkable(a: Vector3, b: Vector3) -> bool:
	for frac in [0.25, 0.5, 0.75]:
		var m := a.lerp(b, frac)
		if not _point_has_floor(m):
			return false
	return true

func nearest_node(world_pos: Vector3, max_xz := 6.5, max_y := 2.4) -> int:
	var best := -1
	var best_d := 99999.0
	for i in nodes.size():
		var p: Vector3 = nodes[i]["pos"]
		var dy := absf(p.y - world_pos.y)
		if dy > max_y:
			continue
		var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
		if d <= max_xz and (d + dy * 1.5) < best_d:
			best_d = d + dy * 1.5
			best = i
	return best

## Deterministic A* shortest walkable path returning [{pos, edge_kind, node_id}, ...] or [] if disconnected.
func find_path(from_pos: Vector3, to_pos: Vector3, allow_climb := true) -> Array[Dictionary]:
	var start_id := nearest_node(from_pos)
	var goal_id := nearest_node(to_pos)
	if start_id < 0 or goal_id < 0:
		return []
	if start_id == goal_id:
		return [{"pos": nodes[goal_id]["pos"], "edge_kind": "walk", "node_id": goal_id}]

	var goal_p: Vector3 = nodes[goal_id]["pos"]
	var open_set: Array[int] = [start_id]
	var in_open := {start_id: true}
	var closed := {}
	var came_from := {}
	var came_edge := {}
	var g_score := {start_id: 0.0}
	var f_score := {start_id: (nodes[start_id]["pos"] as Vector3).distance_to(goal_p)}

	while not open_set.is_empty():
		var best_idx := 0
		var cur: int = open_set[0]
		var best_f := float(f_score.get(cur, 1e18))
		for oi in range(1, open_set.size()):
			var cand: int = open_set[oi]
			var cf := float(f_score.get(cand, 1e18))
			if cf < best_f or (absf(cf - best_f) < 1e-4 and cand < cur):
				best_f = cf
				cur = cand
				best_idx = oi
		if cur == goal_id:
			var rev: Array[Dictionary] = []
			var walk_id := cur
			while walk_id != start_id:
				rev.append({
					"pos": nodes[walk_id]["pos"],
					"edge_kind": str(came_edge.get(walk_id, "walk")),
					"node_id": walk_id,
				})
				walk_id = int(came_from[walk_id])
			rev.append({"pos": nodes[start_id]["pos"], "edge_kind": "walk", "node_id": start_id})
			rev.reverse()
			return rev

		open_set.remove_at(best_idx)
		in_open.erase(cur)
		closed[cur] = true
		var cur_g := float(g_score[cur])

		for e in adj[cur]:
			var nb: int = int(e["to"])
			if closed.has(nb):
				continue
			if not allow_climb and str(e["kind"]) == "climb":
				continue
			# Never transit THROUGH a staged construction site to bridge onto another deck!
			if nb != goal_id and str(nodes[nb]["kind"]) == "site":
				continue
			var tent_g := cur_g + float(e["cost"])
			if tent_g < float(g_score.get(nb, 1e18)):
				came_from[nb] = cur
				came_edge[nb] = str(e["kind"])
				g_score[nb] = tent_g
				f_score[nb] = tent_g + (nodes[nb]["pos"] as Vector3).distance_to(goal_p)
				if not in_open.has(nb):
					open_set.append(nb)
					in_open[nb] = true

	return []

func is_reachable(from_pos: Vector3, to_pos: Vector3, allow_climb := true) -> bool:
	return not find_path(from_pos, to_pos, allow_climb).is_empty()
