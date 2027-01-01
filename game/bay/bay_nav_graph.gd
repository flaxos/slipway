extends RefCounted
## Sprint D3 · Live Bay Navigation Graph (A*).
## Pure GDScript walkable connectivity graph rebuilt whenever bay layout or stamped terrain changes.
## Enforces real physical connectivity: no walking across open water gaps, no scaling cliffs without
## stairs_flight, cliff_rope_net, or cliff_cargo_lift.

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")

const STEP_HEIGHT_MAX := 0.95  ## Max horizontal walk step-up without stairs/lift
const GRID_CELL_M := 12.0

var nodes: Array[Dictionary] = []  ## [{id, pos, kind, surface, piece_id}]
var adj: Array = []                ## Array[Array[Dictionary]] -> [{to, cost, kind, ...}]
var _walk_boxes: Array[Dictionary] = []  ## [{pos, yaw, hx, hz, min_y, max_y, kind}]
var _grid: Dictionary = {}         ## Vector2i -> Array[int]
var _path_cache: Dictionary = {}   ## int -> Array[Dictionary]
var _has_skycar_edges := false
var revision := 0

func rebuild(bay_node, bay_builder, save = null) -> void:
	nodes.clear()
	adj.clear()
	_walk_boxes.clear()
	_grid.clear()
	_path_cache.clear()
	_has_skycar_edges = false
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
	# 4c. FM-2 Claimed Frontier Islands (coastal Wharf apron, Caldera Geothermal bench & high Crown Plateau)
	if save != null:
		BayEngineering.sync_frontier_sites(save)
	for fs in BayEngineering.all_sites():
		if not bool(fs.get("is_frontier", false)):
			continue
		var fsid := str(fs["id"])
		var fname := str(fs["name"])
		if bool(fs.get("handcrafted", false)) and str(fs.get("chunk_id", "")) == LanternmouthTerrain.CHUNK_ID:
			# LB-3 · Compact grounded 4-zone Lanternmouth pedestrian lattices + verified mainland trails (<= ~95 nodes, zero O(N^2) lag!)
			var lm_zones := [
				["Lantern Basin Wharf", LanternmouthTerrain.INNER_BAY_SHORE_LOCAL, 10.0, 5.0],
				["Ochre Escarpment Quarry", LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL, 10.0, 5.0],
				["Galewatch Ridge Cliffs", LanternmouthTerrain.NORTH_CLIFFS_LOCAL, 10.0, 5.0],
				["Cedarstrand Timber Terrace", Vector3(-142.2, 12.59, 302.4), 8.0, 4.0],
				["South Basin Fishery Cove", Vector3(70.2, 1.01, 198.0), 8.0, 4.0],
			]
			for lz in lm_zones:
				var zl_name := str(lz[0])
				var zl_c: Vector3 = lz[1] as Vector3
				var zl_rad := float(lz[2])
				var zl_step := float(lz[3])
				var ox := -zl_rad
				while ox <= zl_rad + 0.1:
					var oz := -zl_rad
					while oz <= zl_rad + 0.1:
						var wp_z := LanternmouthTerrain.local_to_world(Vector3(zl_c.x + ox, 0.0, zl_c.z + oz))
						var gy_z := LanternmouthTerrain.raw_floor_at(wp_z)
						if gy_z >= 0.35 and LanternmouthTerrain.normal_at(wp_z).y >= LanternmouthTerrain.WALKABLE_MIN_NY:
							_add_node(Vector3(wp_z.x, gy_z, wp_z.z), "plateau", zl_name, "")
						oz += zl_step
					ox += zl_step
			_add_node(BayEngineering.rack_world_pos(fsid), "plateau", "Lantern Basin Rack", "")
			_add_node(BayEngineering.deposit_world_pos(fsid), "salvage", str(fs["deposit_label"]), "")
			# Relief-verified dry overland contour trails (100% h >= 0.35 m, ny >= 0.66, zero water crossings, zero cliff jumps!)
			var contour_trails := [
				[
					"Quarry Trail",
					[
						Vector2(81.0, -124.2), Vector2(73.8, -131.4), Vector2(73.8, -142.2), Vector2(72.0, -153.0),
						Vector2(63.0, -158.4), Vector2(54.0, -160.2), Vector2(46.8, -165.6), Vector2(39.6, -172.8),
						Vector2(32.4, -180.0), Vector2(28.8, -187.2), Vector2(23.4, -187.2), Vector2(21.6, -181.8), Vector2(18.0, -172.8), Vector2(14.4, -163.8),
						Vector2(12.6, -153.0), Vector2(10.8, -151.2), Vector2(9.0, -151.2), Vector2(7.2, -149.4),
						Vector2(5.4, -149.4), Vector2(3.6, -147.6), Vector2(1.8, -145.8), Vector2(-1.8, -142.2),
						Vector2(-3.6, -140.4), Vector2(-5.4, -131.4), Vector2(-7.2, -122.4), Vector2(-12.6, -113.4),
						Vector2(-18.0, -106.2), Vector2(-27.0, -102.6), Vector2(-36.0, -97.2), Vector2(-43.2, -90.0),
						Vector2(-52.2, -86.4), Vector2(-55.8, -84.6),
					],
				],
				[
					"Galewatch Trail",
					[
						Vector2(81.0, -124.2), Vector2(73.8, -131.4), Vector2(73.8, -142.2), Vector2(73.8, -151.2),
						Vector2(73.8, -156.6), Vector2(73.8, -160.2), Vector2(73.8, -162.0), Vector2(73.8, -163.8),
						Vector2(73.8, -165.6), Vector2(73.8, -167.4), Vector2(75.6, -169.2), Vector2(75.6, -171.0),
						Vector2(75.6, -172.8), Vector2(75.6, -174.6), Vector2(75.6, -176.4), Vector2(75.6, -178.2),
						Vector2(75.6, -180.0), Vector2(75.6, -185.4), Vector2(72.0, -194.4), Vector2(66.6, -203.4),
						Vector2(61.2, -212.4), Vector2(57.6, -221.4), Vector2(52.2, -230.4), Vector2(46.8, -237.6),
						Vector2(39.6, -244.8), Vector2(36.0, -250.2), Vector2(32.4, -253.8), Vector2(25.2, -261.0),
						Vector2(21.6, -270.0), Vector2(14.4, -277.2), Vector2(7.2, -282.6), Vector2(3.6, -291.6),
						Vector2(1.8, -300.6), Vector2(-5.4, -307.8), Vector2(-7.2, -316.8), Vector2(-10.8, -320.4),
						Vector2(-10.8, -322.2), Vector2(-10.8, -324.0), Vector2(-10.8, -325.8), Vector2(-10.8, -333.0),
						Vector2(-12.6, -334.8), Vector2(-14.4, -336.6), Vector2(-14.4, -338.4), Vector2(-14.4, -340.2),
						Vector2(-14.4, -343.8), Vector2(-14.4, -345.6),
					],
				],
				[
					"Lantern Basin Tavern Spur",
					[
						Vector2(88.2, -124.2), Vector2(91.0, -128.0), Vector2(94.0, -134.0), Vector2(94.0, -138.0), Vector2(96.0, -144.0), Vector2(98.0, -144.0),
					],
				],
				[
					"Escarpment Skycar Spur",
					[
						Vector2(-43.2, -90.0), Vector2(-34.0, -90.0), Vector2(-26.0, -90.0), Vector2(-22.0, -88.0),
					],
				],
			]
			for ct in contour_trails:
				var tlbl := str(ct[0])
				var wpts: Array = ct[1] as Array
				var prev_id := -1
				for wv in wpts:
					var lp2: Vector2 = wv as Vector2
					var wp_t := LanternmouthTerrain.local_to_world(Vector3(lp2.x, 0.0, lp2.y))
					var gy_t := LanternmouthTerrain.raw_floor_at(wp_t)
					if gy_t < 0.35:
						continue
					var nid := _add_node(Vector3(wp_t.x, gy_t, wp_t.z), "plateau", tlbl, "")
					if prev_id >= 0:
						var p_prev: Vector3 = nodes[prev_id]["pos"] as Vector3
						var p_cur: Vector3 = nodes[nid]["pos"] as Vector3
						var mid_p := p_prev.lerp(p_cur, 0.5)
						if p_prev.distance_to(p_cur) <= 13.5 and absf(p_cur.y - p_prev.y) <= 3.1 and LanternmouthTerrain.raw_floor_at(mid_p) >= 0.35:
							_add_edge(prev_id, nid, p_prev.distance_to(p_cur), "walk")
					prev_id = nid
			continue
		var dp: Vector3 = fs["dock_pos"]
		var ap: Vector3 = fs.get("ashore_pos", dp)
		var ph: Vector2 = fs["pad_half"]
		_add_node(dp, "plateau", fname + " Wharf", "")
		_add_node(ap, "plateau", fname + " Wharf", "")
		_add_node(BayEngineering.rack_world_pos(fsid), "plateau", fname + " Wharf", "")
		var dx_f := -ph.x + 2.0
		while dx_f <= ph.x - 1.5:
			var dz_f := -ph.y + 2.0
			while dz_f <= ph.y - 1.5:
				if (dx_f / ph.x) * (dx_f / ph.x) + (dz_f / ph.y) * (dz_f / ph.y) <= 0.96:
					_add_node(dp + Vector3(dx_f, 0.0, dz_f), "plateau", fname + " Wharf", "")
				dz_f += 5.2
			dx_f += 5.2
		var gp: Vector3 = fs.get("geothermal_pos", Vector3.ZERO)
		if gp != Vector3.ZERO:
			_add_node(gp, "plateau", fname + " Geothermal", "")
			for gox in [-4.5, 0.0, 4.5]:
				for goz in [-4.5, 0.0, 4.5]:
					if absf(gox) > 0.1 or absf(goz) > 0.1:
						_add_node(gp + Vector3(gox, 0.0, goz), "plateau", fname + " Geothermal", "")
		var cp: Vector3 = fs["crown_pos"]
		var ch: Vector2 = fs["crown_half"]
		var c_yaw := float(fs.get("crown_yaw", 0.0))
		var c_shape := str(fs.get("crown_shape", "ellipse"))
		var c_basis := Basis(Vector3.UP, -c_yaw)
		_add_node(cp, "plateau", fname + " Crown", "")
		_add_node(BayEngineering.deposit_world_pos(fsid), "salvage", str(fs["deposit_label"]), "")
		var cx_f := -ch.x + 2.0
		while cx_f <= ch.x - 1.5:
			var cz_f := -ch.y + 2.0
			while cz_f <= ch.y - 1.5:
				var ok_pt := ((cx_f / ch.x) * (cx_f / ch.x) + (cz_f / ch.y) * (cz_f / ch.y) <= 0.94) if c_shape == "ellipse" else true
				if ok_pt:
					_add_node(cp + c_basis * Vector3(cx_f, 0.0, cz_f), "plateau", fname + " Crown", "")
				cz_f += 5.2
			cx_f += 5.2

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
				if kid in ["wharf_deck", "walkway_ramp", "covered_pier", "skycar_drive_station", "skycar_boarding_platform"]:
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

	# 8. Sprint MA-5: Add live Passenger Skycar & commissioned Funicular multi-modal transfer edges!
	if save != null:
		if save.get("skycar_lines") is Array:
			for raw_ln in save.skycar_lines:
				if not (raw_ln is Dictionary):
					continue
				var ln: Dictionary = raw_ln
				if not bool(ln.get("commissioned", false)) or not bool(ln.get("service_open", false)):
					continue
				var st_a := str(ln.get("station_a_pid", ""))
				var st_b := str(ln.get("station_b_pid", ""))
				var pl_a := str(ln.get("platform_a_pid", ""))
				var pl_b := str(ln.get("platform_b_pid", ""))
				var na := _center_node_for_piece(pl_a if not pl_a.is_empty() else st_a)
				if na < 0:
					na = _center_node_for_piece(st_a)
				var nb := _center_node_for_piece(pl_b if not pl_b.is_empty() else st_b)
				if nb < 0:
					nb = _center_node_for_piece(st_b)
				if na >= 0 and nb >= 0 and na != nb:
					var dist_s := (nodes[na]["pos"] as Vector3).distance_to(nodes[nb]["pos"] as Vector3)
					var sc_cost := maxf(6.0, dist_s * 0.35)
					_add_directed_edge(na, nb, sc_cost, "skycar", {
						"line_id": str(ln.get("id", "")),
						"from_station_pid": st_a,
						"to_station_pid": st_b,
					})
					_add_directed_edge(nb, na, sc_cost, "skycar", {
						"line_id": str(ln.get("id", "")),
						"from_station_pid": st_b,
						"to_station_pid": st_a,
					})
					_has_skycar_edges = true
		if save.get("freight_routes") is Dictionary:
			for raw_inc in ((save.freight_routes as Dictionary).get("inclines", []) as Array):
				if not (raw_inc is Dictionary):
					continue
				var inc: Dictionary = raw_inc
				if not bool(inc.get("commissioned", false)):
					continue
				var ia := _center_node_for_piece(str(inc.get("start_pid", "")))
				var ib := _center_node_for_piece(str(inc.get("end_pid", "")))
				if ia >= 0 and ib >= 0 and ia != ib:
					var dist_f := (nodes[ia]["pos"] as Vector3).distance_to(nodes[ib]["pos"] as Vector3)
					_add_edge(ia, ib, maxf(5.0, dist_f * 0.65), "funicular")

func _center_node_for_piece(piece_id: String) -> int:
	if piece_id.is_empty():
		return -1
	for i in nodes.size():
		if str(nodes[i].get("piece_id", "")) == piece_id and str(nodes[i].get("kind", "")) == "piece":
			return i
	for i in nodes.size():
		if str(nodes[i].get("piece_id", "")) == piece_id:
			return i
	return -1

func _add_directed_edge(u: int, v: int, cost: float, kind: String, extra := {}) -> void:
	if u == v or u < 0 or v < 0:
		return
	var entry := {"to": v, "cost": cost, "kind": kind}
	for k in extra:
		entry[k] = extra[k]
	(adj[u] as Array).append(entry)

## Verifies that a Skycar Boarding Platform is physically connected to walkable footpaths/ground
## OUTSIDE that platform and its own Drive Station (refuses isolated floating platforms!).
func is_platform_connected_to_footpath(platform_pid: String, station_pid := "") -> bool:
	var start_id := _center_node_for_piece(platform_pid)
	if start_id < 0:
		return false
	var visited := {start_id: true}
	var queue: Array[int] = [start_id]
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		var cpid := str(nodes[cur].get("piece_id", ""))
		var ckind := str(nodes[cur].get("kind", ""))
		if cpid != platform_pid and cpid != station_pid and ckind != "site":
			return true
		for e in adj[cur]:
			if str(e.get("kind", "")) == "skycar":
				continue
			var nb: int = int(e["to"])
			if not visited.has(nb):
				visited[nb] = true
				queue.append(nb)
	return false

func _add_node(pos: Vector3, kind: String, surface: String, piece_id: String) -> int:
	var id := nodes.size()
	nodes.append({"id": id, "pos": pos, "kind": kind, "surface": surface, "piece_id": piece_id})
	adj.append([])
	var cell := Vector2i(int(floor(pos.x / GRID_CELL_M)), int(floor(pos.z / GRID_CELL_M)))
	if not _grid.has(cell):
		_grid[cell] = [id]
	else:
		(_grid[cell] as Array).append(id)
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
	var r_cells := maxi(1, int(ceil(max_xz / GRID_CELL_M)))
	if r_cells <= 3 and not _grid.is_empty():
		var cx := int(floor(world_pos.x / GRID_CELL_M))
		var cz := int(floor(world_pos.z / GRID_CELL_M))
		for dx in range(-r_cells, r_cells + 1):
			for dz in range(-r_cells, r_cells + 1):
				var cell := Vector2i(cx + dx, cz + dz)
				if not _grid.has(cell):
					continue
				for idx_v in (_grid[cell] as Array):
					var i: int = int(idx_v)
					var p: Vector3 = nodes[i]["pos"]
					var dy := absf(p.y - world_pos.y)
					if dy > max_y:
						continue
					var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
					if d <= max_xz and (d + dy * 1.5) < best_d:
						best_d = d + dy * 1.5
						best = i
		return best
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

func _find_path_by_ids(start_id: int, goal_id: int, allow_climb: bool, allow_skycar: bool) -> Array[Dictionary]:
	if start_id < 0 or goal_id < 0:
		return []
	if start_id == goal_id:
		return [{"pos": nodes[goal_id]["pos"], "edge_kind": "walk", "node_id": goal_id}]
	var cache_key: int = (start_id << 22) | (goal_id << 2) | (2 if allow_climb else 0) | (1 if allow_skycar else 0)
	if _path_cache.has(cache_key):
		return _path_cache[cache_key] as Array[Dictionary]

	var goal_p: Vector3 = nodes[goal_id]["pos"]
	var open_set: Array[int] = [start_id]
	var in_open := {start_id: true}
	var closed := {}
	var came_from := {}
	var came_edge := {}
	var came_meta := {}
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
				var wp := {
					"pos": nodes[walk_id]["pos"],
					"edge_kind": str(came_edge.get(walk_id, "walk")),
					"node_id": walk_id,
				}
				var meta: Dictionary = came_meta.get(walk_id, {})
				for mk in meta:
					wp[mk] = meta[mk]
				rev.append(wp)
				walk_id = int(came_from[walk_id])
			rev.append({"pos": nodes[start_id]["pos"], "edge_kind": "walk", "node_id": start_id})
			rev.reverse()
			if _path_cache.size() < 4096:
				_path_cache[cache_key] = rev
			return rev

		open_set.remove_at(best_idx)
		in_open.erase(cur)
		closed[cur] = true
		var cur_g := float(g_score[cur])

		for e in adj[cur]:
			var nb: int = int(e["to"])
			if closed.has(nb):
				continue
			var ek := str(e["kind"])
			if not allow_climb and ek == "climb":
				continue
			if not allow_skycar and ek == "skycar":
				continue
			# Never transit THROUGH a staged construction site to bridge onto another deck!
			if nb != goal_id and str(nodes[nb]["kind"]) == "site":
				continue
			var tent_g := cur_g + float(e["cost"])
			if tent_g < float(g_score.get(nb, 1e18)):
				came_from[nb] = cur
				came_edge[nb] = ek
				if ek == "skycar":
					came_meta[nb] = {
						"line_id": str(e.get("line_id", "")),
						"from_station_pid": str(e.get("from_station_pid", "")),
						"to_station_pid": str(e.get("to_station_pid", "")),
					}
				else:
					came_meta.erase(nb)
				g_score[nb] = tent_g
				# Admissible heuristic (scaled to 0.30 ONLY when live skycar edges exist so normal A* stays full speed!)
				var h_scale := 0.30 if (allow_skycar and _has_skycar_edges) else 1.0
				f_score[nb] = tent_g + (nodes[nb]["pos"] as Vector3).distance_to(goal_p) * h_scale
				if not in_open.has(nb):
					open_set.append(nb)
					in_open[nb] = true

	var empty_path: Array[Dictionary] = []
	if _path_cache.size() < 4096:
		_path_cache[cache_key] = empty_path
	return empty_path

## Deterministic A* shortest walkable/multi-modal path returning [{pos, edge_kind, node_id, ...}, ...] or [] if disconnected.
func find_path(from_pos: Vector3, to_pos: Vector3, allow_climb := true, allow_skycar := true) -> Array[Dictionary]:
	var start_id := nearest_node(from_pos)
	var goal_id := nearest_node(to_pos)
	var res := _find_path_by_ids(start_id, goal_id, allow_climb, allow_skycar)
	var out: Array[Dictionary] = []
	if not res.is_empty():
		out.append_array(res)
	return out

func is_reachable(from_pos: Vector3, to_pos: Vector3, allow_climb := true, allow_skycar := true) -> bool:
	var start_id := nearest_node(from_pos)
	var goal_id := nearest_node(to_pos)
	return not _find_path_by_ids(start_id, goal_id, allow_climb, allow_skycar).is_empty()
