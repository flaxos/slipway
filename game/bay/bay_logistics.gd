extends Node3D
## Sprint P4 · Grounded Bay Logistics Rigging Network.
## Connects beach salvage nodes, pylons, cranes, cliff cargo hoists & slipway winches to the
## Shipwright Workbench / Covered Pier using Cable Spools. Every connected Source <-> Depot path
## hauls real resources continuously along swaying catenary cables with animated brass pulley blocks
## and moving timber cargo crates, while flagging unconnected stub lines clearly as IDLE.

const Palette = preload("res://game/palette.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")

const CYCLE_SECONDS := 7.0      ## Full transit duration per cable span (well under 60 s metric)
const MAX_SPAN_M := 145.0       ## Max grounded cable span between adjacent bay endpoints
const MAX_OUTPOST_SPAN_M := 420.0 ## Long-span inter-island & cliff-top aerial cableways
const ENDPOINT_REACH_M := 6.5   ## On-foot anchoring radius around an endpoint
const ROPE_SEGMENTS := 12

var links: Array[Dictionary] = []
var endpoints: Dictionary = {}  ## endpoint_id -> {id, kind, kit_id, label, pos, anchor, yield}
var delivered_total := 0
var delivered_counts: Dictionary = {}
var last_delivery_text := ""
var last_delivery_clock := -99.0

var _visual_root: Node3D
var _bollard_root: Node3D
var _preview_root: Node3D
var _preview_segs: Array[MeshInstance3D] = []
var _link_nodes: Dictionary = {}  ## link_id -> {root, segs, pulleys, crate, lantern, p0, p1, sag}
var _next_seq := 1
var _npr = null
var _bay_save = null
var _last_outposts = null

var _rope_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _crate_mat: StandardMaterial3D
var _timber_mat: StandardMaterial3D
var _active_lamp_mat: StandardMaterial3D
var _idle_lamp_mat: StandardMaterial3D
var _preview_mat: StandardMaterial3D

var _cyl_mesh: CylinderMesh
var _crate_mesh: BoxMesh
var _pulley_mesh: CylinderMesh
var _lamp_mesh: BoxMesh
var _bollard_post_mesh: CylinderMesh
var _bollard_ring_mesh: CylinderMesh

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_visual_root = Node3D.new()
	_visual_root.name = "LogisticsCables"
	add_child(_visual_root)
	_bollard_root = Node3D.new()
	_bollard_root.name = "SalvageBollards"
	add_child(_bollard_root)
	_preview_root = Node3D.new()
	_preview_root.name = "RigPreview"
	add_child(_preview_root)

	_rope_mat = _std(Color("#947348"), 0.92)
	_brass_mat = _std(Palette.BRASS_BRIGHT, 0.34, 0.65)
	_crate_mat = _std(Color("#b68652"), 0.85)
	_timber_mat = _std(Palette.TIMBER.darkened(0.28), 0.92)
	_active_lamp_mat = _emissive(Palette.AMBER_GLOW, 1.55)
	_idle_lamp_mat = _emissive(Color("#ff4d2e"), 1.35)
	_preview_mat = _emissive(Color("#5ce8d4"), 1.2)

	_cyl_mesh = CylinderMesh.new()
	_cyl_mesh.top_radius = 0.055
	_cyl_mesh.bottom_radius = 0.055
	_cyl_mesh.height = 1.0
	_cyl_mesh.radial_segments = 6

	_crate_mesh = BoxMesh.new()
	_crate_mesh.size = Vector3(0.74, 0.56, 0.74)

	_pulley_mesh = CylinderMesh.new()
	_pulley_mesh.top_radius = 0.24
	_pulley_mesh.bottom_radius = 0.24
	_pulley_mesh.height = 0.14
	_pulley_mesh.radial_segments = 10

	_lamp_mesh = BoxMesh.new()
	_lamp_mesh.size = Vector3(0.24, 0.24, 0.24)

	_bollard_post_mesh = CylinderMesh.new()
	_bollard_post_mesh.top_radius = 0.18
	_bollard_post_mesh.bottom_radius = 0.22
	_bollard_post_mesh.height = 1.55
	_bollard_post_mesh.radial_segments = 8

	_bollard_ring_mesh = CylinderMesh.new()
	_bollard_ring_mesh.top_radius = 0.26
	_bollard_ring_mesh.bottom_radius = 0.26
	_bollard_ring_mesh.height = 0.14
	_bollard_ring_mesh.radial_segments = 10

	for _i in ROPE_SEGMENTS:
		var seg := MeshInstance3D.new()
		seg.mesh = _cyl_mesh
		seg.material_override = _preview_mat
		seg.visible = false
		_preview_root.add_child(seg)
		_preview_segs.append(seg)

func _std(col: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _emissive(col: Color, energy := 1.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

static func _anchor_height_for(kit_id: String) -> float:
	match kit_id:
		"pylon_post": return 3.65
		"crane_davit": return 4.75
		"cliff_cargo_lift": return 4.85
		"brass_slip_winch": return 1.95
		"workbench_shed": return 2.95
		"covered_pier": return 3.15
		"fuel_pump_dock": return 2.85
		"watch_lantern_shack": return 3.25
		"warehouse_depot": return 3.45
		"market_hall": return 3.15
		"hangar_slip": return 3.85
		"outpost_beacon": return 5.85
		"airship_mast": return 48.0
		_: return 2.2

static func _role_for_tags(tags: Array) -> String:
	if "workbench" in tags or "market_stall" in tags or "warehouse" in tags or "market" in tags or "fuel" in tags or "shelter" in tags:
		return "depot"
	if "rig_node" in tags or "rig_mount" in tags or "crane" in tags or "lift" in tags or "winch" in tags:
		return "relay"
	return ""

func _max_span_for(id_a: String, id_b: String) -> float:
	if id_a.begins_with("outpost:") or id_b.begins_with("outpost:"):
		return MAX_OUTPOST_SPAN_M
	var ka := str(endpoints.get(id_a, {}).get("kit_id", ""))
	var kb := str(endpoints.get(id_b, {}).get("kit_id", ""))
	if ka == "outpost_beacon" or kb == "outpost_beacon" or ka == "airship_mast" or kb == "airship_mast":
		return MAX_OUTPOST_SPAN_M
	return MAX_SPAN_M

func refresh_endpoints(bay_node, bay_builder, bay_outposts = null, save = null) -> void:
	if bay_outposts != null:
		_last_outposts = bay_outposts
	if save != null:
		_bay_save = save
	endpoints.clear()
	if _bollard_root != null:
		for c in _bollard_root.get_children():
			c.queue_free()
	if bay_node != null:
		for sn in bay_node.salvage_nodes:
			var eid := "node:" + str(sn["id"])
			var wpos: Vector3 = sn["world_pos"]
			var bollard_pos: Vector3 = wpos + Vector3(1.15, 0.0, 0.0)
			endpoints[eid] = {
				"id": eid,
				"role": "source",
				"kit_id": "salvage_node",
				"label": str(sn["label"]),
				"pos": bollard_pos,
				"anchor": bollard_pos + Vector3(0.0, 1.45, 0.0),
				"yield": (sn["yield"] as Dictionary).duplicate(),
			}
			if _bollard_root != null:
				var st := Node3D.new()
				st.position = bollard_pos
				_bollard_root.add_child(st)
				var post := MeshInstance3D.new()
				post.mesh = _bollard_post_mesh
				post.material_override = _timber_mat
				post.position = Vector3(0, 0.78, 0)
				st.add_child(post)
				var ring := MeshInstance3D.new()
				ring.mesh = _bollard_ring_mesh
				ring.material_override = _brass_mat
				ring.position = Vector3(0, 1.45, 0)
				st.add_child(ring)
	if bay_builder != null:
		for rec in bay_builder.placed:
			var kp: Resource = KitCatalog.get_piece(str(rec["kit_id"]))
			if kp == null:
				continue
			var role := _role_for_tags(kp.function_tags)
			if role.is_empty():
				continue
			var eid := "piece:" + str(rec["id"])
			var ppos: Vector3 = rec["pos"]
			var ah := _anchor_height_for(str(kp.id))
			endpoints[eid] = {
				"id": eid,
				"role": role,
				"kit_id": str(kp.id),
				"label": str(kp.display_name),
				"pos": ppos,
				"anchor": ppos + Vector3(0.0, ah, 0.0),
				"yield": {},
			}
	var outp = bay_outposts if bay_outposts != null else _last_outposts
	var sv = save if save != null else _bay_save
	if outp != null and sv != null:
		for ep in outp.claimed_endpoints(sv):
			endpoints[str(ep["id"])] = ep
	if _npr != null and _bollard_root != null:
		_npr.convert_subtree(_bollard_root)
	_prune_orphaned_links()
	recompute_network()

func _prune_orphaned_links() -> void:
	var kept: Array[Dictionary] = []
	for l in links:
		if endpoints.has(str(l["from_id"])) and endpoints.has(str(l["to_id"])):
			kept.append(l)
	if kept.size() != links.size():
		links = kept
		_sync_save_links()
		_rebuild_visuals()

func load_from_save(save, bay_node, bay_builder, bay_outposts = null) -> void:
	_bay_save = save
	links.clear()
	_next_seq = 1
	refresh_endpoints(bay_node, bay_builder, bay_outposts, save)
	if save != null:
		for raw_l in save.rig_links:
			var lid := str(raw_l["id"])
			var fid := str(raw_l["from_id"])
			var tid := str(raw_l["to_id"])
			if endpoints.has(fid) and endpoints.has(tid) and fid != tid:
				links.append({
					"id": lid,
					"from_id": fid,
					"to_id": tid,
					"progress": clampf(float(raw_l.get("progress", 0.0)), 0.0, 1.0),
					"active": false,
					"flow_forward": true,
					"haul_res": "driftwood",
					"idle_reason": "",
				})
				if lid.begins_with("rig_"):
					_next_seq = maxi(_next_seq, int(lid.trim_prefix("rig_")) + 1)
	recompute_network()
	_rebuild_visuals()

func _sync_save_links() -> void:
	if _bay_save == null:
		return
	var arr: Array = []
	for l in links:
		arr.append({
			"id": str(l["id"]),
			"from_id": str(l["from_id"]),
			"to_id": str(l["to_id"]),
			"progress": snappedf(float(l.get("progress", 0.0)), 0.001),
		})
	_bay_save.rig_links = arr

func nearest_endpoint(world_pos: Vector3, reach := ENDPOINT_REACH_M, v_tol := 4.8) -> Dictionary:
	var best := {}
	var best_d := 99999.0
	for eid in endpoints:
		var ep: Dictionary = endpoints[eid]
		var p: Vector3 = ep["pos"]
		if absf(p.y - world_pos.y) > v_tol:
			continue
		var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
		var kid := str(ep.get("kit_id", ""))
		var limit := maxf(reach, 9.5) if (kid == "outpost_site" or kid == "outpost_beacon") else reach
		if d < limit and d < best_d:
			best_d = d
			best = ep
	return best

## Returns the closest rideable aerial cableway zip-line starting near `world_pos`.
func nearest_zipline_from(world_pos: Vector3, reach := 7.2) -> Dictionary:
	var best := {}
	var best_d := reach
	for l in links:
		var fid := str(l["from_id"])
		var tid := str(l["to_id"])
		if not endpoints.has(fid) or not endpoints.has(tid):
			continue
		var ep_a: Dictionary = endpoints[fid]
		var ep_b: Dictionary = endpoints[tid]
		for pair in [[ep_a, ep_b], [ep_b, ep_a]]:
			var src: Dictionary = pair[0]
			var dst: Dictionary = pair[1]
			var sp: Vector3 = src["pos"]
			var dp: Vector3 = dst["pos"]
			if absf(sp.y - world_pos.y) > 4.8:
				continue
			var d := Vector2(sp.x - world_pos.x, sp.z - world_pos.z).length()
			var lim := maxf(reach, 9.5) if str(src.get("kit_id", "")) in ["outpost_site", "outpost_beacon"] else reach
			if d < lim and d < best_d:
				best_d = d
				var dist := sp.distance_to(dp)
				var dur := clampf(dist / 18.0, 1.1, 7.5)
				var to_land := dp
				var horiz := Vector3(sp.x - dp.x, 0.0, sp.z - dp.z)
				if horiz.length() > 3.0:
					to_land = dp + horiz.normalized() * 1.4
				var src_anc: Vector3 = src.get("anchor", sp + Vector3(0.0, 2.2, 0.0))
				var dst_anc: Vector3 = dst.get("anchor", dp + Vector3(0.0, 2.2, 0.0))
				var sag_m := clampf(dist * 0.055, 1.0, 5.5)
				best = {
					"link_id": str(l["id"]),
					"from_id": str(src["id"]),
					"to_id": str(dst["id"]),
					"from_pos": src_anc - Vector3(0.0, 2.18, 0.0),
					"to_pos": dst_anc - Vector3(0.0, 2.18, 0.0),
					"land_pos": to_land,
					"sag": sag_m,
					"to_label": str(dst["label"]),
					"dist": dist,
					"duration": dur,
				}
	return best

func has_link(id_a: String, id_b: String) -> bool:
	for l in links:
		var f := str(l["from_id"])
		var t := str(l["to_id"])
		if (f == id_a and t == id_b) or (f == id_b and t == id_a):
			return true
	return false

func can_link(id_a: String, id_b: String, save, free_author := false) -> Dictionary:
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return {"ok": false, "reason": "Pick a second rigging endpoint"}
	if not endpoints.has(id_a) or not endpoints.has(id_b):
		return {"ok": false, "reason": "Endpoint missing"}
	if has_link(id_a, id_b):
		return {"ok": false, "reason": "Line already strung between those anchors"}
	var pa: Vector3 = endpoints[id_a]["anchor"]
	var pb: Vector3 = endpoints[id_b]["anchor"]
	var dist := pa.distance_to(pb)
	var max_span := _max_span_for(id_a, id_b)
	if dist > max_span:
		return {"ok": false, "reason": "Span too long (%.0f / %.0f m)" % [dist, max_span]}
	if not free_author and (save == null or int(save.cable_spools) < 1):
		return {"ok": false, "reason": "Need 1 Cable Spool (craft at Workbench [4])"}
	return {"ok": true, "dist": dist, "reason": ""}

func add_link(id_a: String, id_b: String, save, free_author := false) -> Dictionary:
	_bay_save = save
	var chk := can_link(id_a, id_b, save, free_author)
	if not bool(chk["ok"]):
		return chk
	if not free_author and save != null:
		save.cable_spools = maxi(0, int(save.cable_spools) - 1)
	var lid := "rig_%d" % _next_seq
	_next_seq += 1
	var link := {
		"id": lid,
		"from_id": id_a,
		"to_id": id_b,
		"progress": 0.0,
		"active": false,
		"flow_forward": true,
		"haul_res": "driftwood",
		"idle_reason": "",
	}
	links.append(link)
	recompute_network()
	_sync_save_links()
	_rebuild_visuals()
	return {"ok": true, "link": link}

func unlink_nearest(world_pos: Vector3, reach: float, save, free_author := false) -> Dictionary:
	var ep := nearest_endpoint(world_pos, reach)
	if ep.is_empty():
		return {"ok": false, "reason": "No rigging endpoint nearby"}
	var eid := str(ep["id"])
	for i in range(links.size() - 1, -1, -1):
		var l: Dictionary = links[i]
		if str(l["from_id"]) == eid or str(l["to_id"]) == eid:
			var label := "%s <-> %s" % [
				str(endpoints.get(str(l["from_id"]), {}).get("label", "?")),
				str(endpoints.get(str(l["to_id"]), {}).get("label", "?")),
			]
			links.remove_at(i)
			if not free_author and save != null:
				save.cable_spools = mini(999, int(save.cable_spools) + 1)
			recompute_network()
			_sync_save_links()
			_rebuild_visuals()
			return {"ok": true, "label": label}
	return {"ok": false, "reason": "No cable attached to %s" % str(ep["label"])}

func remove_links_for_piece(piece_id: String, save, free_author := false) -> int:
	var target := "piece:" + piece_id
	var removed := 0
	for i in range(links.size() - 1, -1, -1):
		var l: Dictionary = links[i]
		if str(l["from_id"]) == target or str(l["to_id"]) == target:
			links.remove_at(i)
			removed += 1
	if removed > 0:
		if not free_author and save != null:
			save.cable_spools = mini(999, int(save.cable_spools) + removed)
		recompute_network()
		_sync_save_links()
		_rebuild_visuals()
	return removed

func recompute_network() -> void:
	var adj: Dictionary = {}
	for l in links:
		var u := str(l["from_id"])
		var v := str(l["to_id"])
		if not adj.has(u): adj[u] = []
		if not adj.has(v): adj[v] = []
		(adj[u] as Array).append(v)
		(adj[v] as Array).append(u)

	var seen: Dictionary = {}
	var comp_info: Dictionary = {}
	for start_id in adj:
		if seen.has(start_id):
			continue
		var q: Array = [start_id]
		seen[start_id] = true
		var nodes: Array = []
		var sources: Array = []
		var depots: Array = []
		var qi := 0
		while qi < q.size():
			var cur: String = str(q[qi])
			qi += 1
			nodes.append(cur)
			var ep: Dictionary = endpoints.get(cur, {})
			var role := str(ep.get("role", ""))
			if role == "source":
				sources.append(cur)
			elif role == "depot":
				depots.append(cur)
			for nb in adj.get(cur, []):
				if not seen.has(nb):
					seen[nb] = true
					q.append(nb)

		var dist_src := _bfs_distances(sources, adj)
		var hauls: bool = not sources.is_empty() and not depots.is_empty()
		var res_pick := "driftwood"
		if not sources.is_empty():
			var y: Dictionary = endpoints[sources[0]].get("yield", {})
			if y.has("scrap"):
				res_pick = "scrap"
			elif y.has("brass"):
				res_pick = "brass"
			elif y.has("driftwood"):
				res_pick = "driftwood"
		for n in nodes:
			comp_info[n] = {
				"hauls": hauls,
				"has_source": not sources.is_empty(),
				"has_depot": not depots.is_empty(),
				"dist_src": dist_src,
				"res": res_pick,
			}

	for l in links:
		var u := str(l["from_id"])
		var v := str(l["to_id"])
		var ci: Dictionary = comp_info.get(u, {})
		if bool(ci.get("hauls", false)):
			l["active"] = true
			l["idle_reason"] = ""
			var dmap: Dictionary = ci.get("dist_src", {})
			var du := int(dmap.get(u, 99))
			var dv := int(dmap.get(v, 99))
			l["flow_forward"] = du <= dv
			var src_ep: Dictionary = endpoints.get(u if l["flow_forward"] else v, {})
			var sy: Dictionary = src_ep.get("yield", {})
			if not sy.is_empty():
				l["haul_res"] = str(sy.keys()[0])
			else:
				l["haul_res"] = str(ci.get("res", "driftwood"))
		else:
			l["active"] = false
			if not bool(ci.get("has_source", false)) and not bool(ci.get("has_depot", false)):
				l["idle_reason"] = "Connect Salvage Node <-> Workbench/Pier"
			elif not bool(ci.get("has_source", false)):
				l["idle_reason"] = "Missing Salvage Node link"
			else:
				l["idle_reason"] = "Missing Workbench/Depot link"

func _bfs_distances(seeds: Array, adj: Dictionary) -> Dictionary:
	var dist := {}
	var q: Array = []
	for s in seeds:
		dist[s] = 0
		q.append(s)
	var i := 0
	while i < q.size():
		var u := str(q[i])
		i += 1
		var du := int(dist[u])
		for v in adj.get(u, []):
			if not dist.has(v):
				dist[v] = du + 1
				q.append(v)
	return dist

func _rebuild_visuals() -> void:
	if _visual_root == null:
		return
	for c in _visual_root.get_children():
		c.queue_free()
	_link_nodes.clear()

	for l in links:
		var fid := str(l["from_id"])
		var tid := str(l["to_id"])
		if not endpoints.has(fid) or not endpoints.has(tid):
			continue
		var p0: Vector3 = endpoints[fid]["anchor"]
		var p1: Vector3 = endpoints[tid]["anchor"]
		var span := p0.distance_to(p1)
		var sag := clampf(span * 0.048, 0.45, 7.5)

		var root := Node3D.new()
		root.name = "RigCable_" + str(l["id"])
		_visual_root.add_child(root)

		var segs: Array[MeshInstance3D] = []
		for _s in ROPE_SEGMENTS:
			var sm := MeshInstance3D.new()
			sm.mesh = _cyl_mesh
			sm.material_override = _rope_mat
			root.add_child(sm)
			segs.append(sm)

		var pulleys: Array[MeshInstance3D] = []
		var lanterns: Array[MeshInstance3D] = []
		var active_b := bool(l.get("active", false))
		for endp in [p0, p1]:
			var pul := MeshInstance3D.new()
			pul.mesh = _pulley_mesh
			pul.material_override = _brass_mat
			pul.position = endp
			root.add_child(pul)
			pulleys.append(pul)
			var lmp := MeshInstance3D.new()
			lmp.mesh = _lamp_mesh
			lmp.material_override = _active_lamp_mat if active_b else _idle_lamp_mat
			lmp.position = endp + Vector3(0.0, 0.32, 0.0)
			root.add_child(lmp)
			lanterns.append(lmp)

		var crate := Node3D.new()
		crate.name = "CableTrolleyMount"
		var trolley_glb := KitVisuals.build_hero_prop("cable_trolley")
		if trolley_glb != null:
			trolley_glb.name = "CableTrolleyGLB"
			crate.add_child(trolley_glb)
		else:
			var c_box := MeshInstance3D.new()
			c_box.mesh = _crate_mesh
			c_box.material_override = _crate_mat
			c_box.position = Vector3(0.0, -0.52, 0.0)
			crate.add_child(c_box)
			var sling := MeshInstance3D.new()
			sling.mesh = _cyl_mesh
			sling.material_override = _rope_mat
			sling.scale = Vector3(0.7, 0.48, 0.7)
			sling.position = Vector3(0.0, -0.22, 0.0)
			crate.add_child(sling)
		crate.visible = active_b
		root.add_child(crate)

		_link_nodes[str(l["id"])] = {
			"root": root,
			"segs": segs,
			"pulleys": pulleys,
			"lanterns": lanterns,
			"crate": crate,
			"p0": p0,
			"p1": p1,
			"sag": sag,
		}
	if _npr != null and _visual_root != null:
		_npr.convert_subtree(_visual_root)

func _curve_point(p0: Vector3, p1: Vector3, sag: float, t: float, clock: float) -> Vector3:
	var p := p0.lerp(p1, t)
	var arch := 4.0 * t * (1.0 - t)
	p.y -= sag * arch
	p.x += sin(clock * 1.45 + t * PI) * 0.09 * arch
	return p

func _place_span(seg: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.01:
		seg.visible = false
		return
	seg.visible = true
	seg.position = (a + b) * 0.5
	var up := dir / length
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var right := up.cross(ref).normalized()
	var fwd := right.cross(up).normalized()
	seg.basis = Basis(right, up, fwd)
	seg.scale = Vector3(1.0, length, 1.0)

func step(dt: float, clock: float, save, preview_from_id := "", preview_to_pos := Vector3.ZERO, speed_mult := 1.0) -> Dictionary:
	_bay_save = save
	var active_count := 0
	var idle_count := 0
	var first_idle_msg := ""

	for l in links:
		var lid := str(l["id"])
		var is_active := bool(l.get("active", false))
		if is_active:
			active_count += 1
			var prev_p := float(l.get("progress", 0.0))
			var next_p := prev_p + (dt * maxf(0.25, speed_mult)) / CYCLE_SECONDS
			if next_p >= 1.0:
				next_p = fmod(next_p, 1.0)
				_credit_delivery(l, save, clock)
			l["progress"] = next_p
		else:
			idle_count += 1
			if first_idle_msg.is_empty():
				first_idle_msg = str(l.get("idle_reason", "Idle line"))

		if _link_nodes.has(lid):
			var vn: Dictionary = _link_nodes[lid]
			var p0: Vector3 = vn["p0"]
			var p1: Vector3 = vn["p1"]
			var sag: float = vn["sag"]
			var segs: Array = vn["segs"]
			for i in ROPE_SEGMENTS:
				var t0 := float(i) / float(ROPE_SEGMENTS)
				var t1 := float(i + 1) / float(ROPE_SEGMENTS)
				_place_span(segs[i], _curve_point(p0, p1, sag, t0, clock), _curve_point(p0, p1, sag, t1, clock))
			for p in vn["pulleys"]:
				var pm: MeshInstance3D = p
				pm.look_at(p1 if p == vn["pulleys"][0] else p0, Vector3.UP)
				if is_active:
					pm.rotate_object_local(Vector3.RIGHT, clock * 3.4)
			var lcol_mat := _active_lamp_mat if is_active else _idle_lamp_mat
			for lm in vn["lanterns"]:
				var lmm: MeshInstance3D = lm
				lmm.material_override = lcol_mat
			var crate: Node3D = vn["crate"]
			crate.visible = is_active
			if is_active:
				var u := float(l["progress"])
				if not bool(l.get("flow_forward", true)):
					u = 1.0 - u
				crate.position = _curve_point(p0, p1, sag, u, clock)
				crate.rotation = Vector3(sin(clock * 2.2) * 0.08, atan2(p1.x - p0.x, p1.z - p0.z), cos(clock * 1.9) * 0.06)

	var show_prev := not preview_from_id.is_empty() and endpoints.has(preview_from_id)
	for i in ROPE_SEGMENTS:
		if i < _preview_segs.size():
			var seg: MeshInstance3D = _preview_segs[i]
			if show_prev:
				var a0: Vector3 = endpoints[preview_from_id]["anchor"]
				var t0 := float(i) / float(ROPE_SEGMENTS)
				var t1 := float(i + 1) / float(ROPE_SEGMENTS)
				_place_span(seg, _curve_point(a0, preview_to_pos, 0.7, t0, clock), _curve_point(a0, preview_to_pos, 0.7, t1, clock))
			else:
				seg.visible = false

	var rate_pm := roundi(float(active_count) * (60.0 / CYCLE_SECONDS))
	var warn := ""
	if idle_count > 0:
		warn = "IDLE LINE (%d): %s" % [idle_count, first_idle_msg]
	return {
		"total": links.size(),
		"active": active_count,
		"idle": idle_count,
		"throughput_per_min": rate_pm,
		"delivered_total": delivered_total,
		"last_delivery": last_delivery_text,
		"warning": warn,
	}

func _credit_delivery(l: Dictionary, save, clock: float) -> void:
	if save == null:
		return
	var eid := str(l["from_id"] if bool(l.get("flow_forward", true)) else l["to_id"])
	var ep: Dictionary = endpoints.get(eid, {})
	if str(ep.get("role", "")) != "source":
		return
	var sy: Dictionary = ep.get("yield", {})
	if str(ep.get("kit_id", "")) == "outpost_site" and not sy.is_empty():
		var parts: Array[String] = []
		for k in sy:
			var rk := str(k)
			var amt := int(sy[k])
			if amt <= 0 or not save.resources.has(rk):
				continue
			save.resources[rk] = mini(99999, int(save.resources[rk]) + amt)
			delivered_total += amt
			delivered_counts[rk] = int(delivered_counts.get(rk, 0)) + amt
			parts.append("+%d %s" % [amt, rk.capitalize().replace("_", " ")])
		if not parts.is_empty():
			last_delivery_text = "%s: %s" % [str(ep.get("label", "Outpost")), ", ".join(parts)]
			last_delivery_clock = clock
		return
	var rname := str(l.get("haul_res", "driftwood"))
	if not save.resources.has(rname):
		rname = "driftwood"
	save.resources[rname] = mini(99999, int(save.resources[rname]) + 1)
	delivered_total += 1
	delivered_counts[rname] = int(delivered_counts.get(rname, 0)) + 1
	last_delivery_text = "+1 %s hauled" % rname.capitalize()
	last_delivery_clock = clock

func hud_summary() -> Dictionary:
	var active_c := 0
	var idle_c := 0
	var first_idle := ""
	for l in links:
		if bool(l.get("active", false)):
			active_c += 1
		else:
			idle_c += 1
			if first_idle.is_empty():
				first_idle = str(l.get("idle_reason", "Idle line"))
	return {
		"total": links.size(),
		"active": active_c,
		"idle": idle_c,
		"throughput_per_min": roundi(float(active_c) * (60.0 / CYCLE_SECONDS)),
		"delivered_total": delivered_total,
		"last_delivery": last_delivery_text,
		"warning": "IDLE LINE (%d): %s" % [idle_c, first_idle] if idle_c > 0 else "",
	}
