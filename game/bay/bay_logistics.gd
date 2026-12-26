extends Node3D
## Sprint P4 · Grounded Bay Logistics Rigging Network.
## Connects beach salvage nodes, pylons, cranes, cliff cargo hoists & slipway winches to the
## Shipwright Workbench / Covered Pier using Cable Spools. Every connected Source <-> Depot path
## hauls real resources continuously along swaying catenary cables with animated brass pulley blocks
## and moving timber cargo crates, while flagging unconnected stub lines clearly as IDLE.

const Palette = preload("res://game/palette.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")

const CYCLE_SECONDS := 3.0      ## One hop transit duration per cable span
const SOURCE_CADENCE_S := 5.0   ## Discrete crate production cadence per connected source node
const NODE_BUFFER_CAP := 6      ## Per-node crate buffer limit (drives real backpressure)
const MAX_SPAN_M := 145.0       ## Max grounded cable span between adjacent bay endpoints
const MAX_OUTPOST_SPAN_M := 420.0 ## Long-span inter-island & cliff-top aerial cableways
const ENDPOINT_REACH_M := 6.5   ## On-foot anchoring radius around an endpoint
const ROPE_SEGMENTS := 12

var links: Array[Dictionary] = []
var endpoints: Dictionary = {}  ## endpoint_id -> {id, kind, kit_id, label, pos, anchor, yield}
var node_buffers: Dictionary = {}    ## eid -> Array[String] of discrete buffered crates
var source_timers: Dictionary = {}   ## eid -> float production timer
var produced_total := 0
var deposited_manual_total := 0
var discarded_total := 0
var delivered_total := 0
var delivered_counts: Dictionary = {}
var last_delivery_text := ""
var last_delivery_clock := -99.0

var _visual_root: Node3D
var _stockpile_root: Node3D
var _bollard_root: Node3D
var _preview_root: Node3D
var _preview_segs: Array[MeshInstance3D] = []
var _link_nodes: Dictionary = {}  ## link_id -> {root, segs, pulleys, crate, lantern, p0, p1, sag}
var _stockpile_nodes: Dictionary = {} ## depot_eid -> Array[MeshInstance3D]
var _last_stock_count := -1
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
	_stockpile_root = Node3D.new()
	_stockpile_root.name = "DepotStockpiles"
	add_child(_stockpile_root)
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
			var hp_ratio := clampf(float(rec.get("hp", kp.max_hp)) / float(maxi(1, kp.max_hp)), 0.0, 1.0)
			endpoints[eid] = {
				"id": eid,
				"role": role,
				"kit_id": str(kp.id),
				"label": str(kp.display_name),
				"pos": ppos,
				"anchor": ppos + Vector3(0.0, ah, 0.0),
				"yield": {},
				"hp_ratio": hp_ratio,
			}
	var outp = bay_outposts if bay_outposts != null else _last_outposts
	var sv = save if save != null else _bay_save
	if outp != null and sv != null:
		for ep in outp.claimed_endpoints(sv):
			endpoints[str(ep["id"])] = ep
	if _npr != null and _bollard_root != null:
		_npr.convert_subtree(_bollard_root)
	_ensure_buffers_for_endpoints()
	_rebuild_stockpiles()
	_prune_orphaned_links()
	recompute_network()

func _enqueue_yield_interleaved(buf: Array, sy: Dictionary) -> void:
	if sy.is_empty():
		if buf.size() < NODE_BUFFER_CAP:
			buf.append("driftwood")
			produced_total += 1
		return
	var rem: Dictionary = {}
	var max_amt := 0
	for rk in sy:
		var a := maxi(1, int(sy[rk]))
		rem[str(rk)] = a
		max_amt = maxi(max_amt, a)
	for _round in max_amt:
		for rk in rem.keys():
			if int(rem[rk]) > 0 and buf.size() < NODE_BUFFER_CAP:
				buf.append(str(rk))
				produced_total += 1
				rem[rk] = int(rem[rk]) - 1

func _ensure_buffers_for_endpoints() -> void:
	for eid in endpoints:
		if not node_buffers.has(eid):
			var init_arr: Array[String] = []
			var ep: Dictionary = endpoints[eid]
			if str(ep.get("role", "")) == "source":
				_enqueue_yield_interleaved(init_arr, ep.get("yield", {}) as Dictionary)
			node_buffers[eid] = init_arr
		if not source_timers.has(eid):
			source_timers[eid] = 0.0
	for old_id in node_buffers.keys():
		if not endpoints.has(old_id):
			discarded_total += (node_buffers[old_id] as Array).size()
			node_buffers.erase(old_id)
			source_timers.erase(old_id)

func _rebuild_stockpiles() -> void:
	if _stockpile_root == null:
		return
	for c in _stockpile_root.get_children():
		c.queue_free()
	_stockpile_nodes.clear()
	_last_stock_count = -1
	var cr_m := BoxMesh.new()
	cr_m.size = Vector3(0.58, 0.48, 0.58)
	for eid in endpoints:
		var ep: Dictionary = endpoints[eid]
		if str(ep.get("role", "")) != "depot":
			continue
		var base_p: Vector3 = ep["pos"]
		var crates: Array[MeshInstance3D] = []
		for ci in 12:
			var layer := ci / 4
			var idx := ci % 4
			var ox := -1.45 + float(idx % 2) * 0.66
			var oz := 1.45 + float(idx / 2) * 0.66
			var mi := MeshInstance3D.new()
			mi.mesh = cr_m
			mi.material_override = _crate_mat if (ci % 2 == 0) else _brass_mat
			mi.position = base_p + Vector3(ox, 0.25 + float(layer) * 0.50, oz)
			mi.rotation.y = float(ci) * 0.17
			mi.visible = false
			_stockpile_root.add_child(mi)
			crates.append(mi)
		_stockpile_nodes[eid] = crates
	if _npr != null:
		_npr.convert_subtree(_stockpile_root)

func _sync_stockpile_visuals(save) -> void:
	if save == null or _stockpile_nodes.is_empty():
		return
	var tot := 0
	for k in save.resources:
		tot += int(save.resources[k])
	var show_n := clampi(tot / 4, 0, 12)
	if show_n == _last_stock_count:
		return
	_last_stock_count = show_n
	for eid in _stockpile_nodes:
		var arr: Array = _stockpile_nodes[eid]
		for i in arr.size():
			(arr[i] as MeshInstance3D).visible = (i < show_n)

func total_buffered_and_in_transit() -> int:
	var n := 0
	for eid in node_buffers:
		n += (node_buffers[eid] as Array).size()
	for l in links:
		if not str(l.get("carrying", "")).is_empty():
			n += 1
	return n

func sync_stockpiles(save) -> void:
	_sync_stockpile_visuals(save)

func has_any_link(eid: String) -> bool:
	for l in links:
		if str(l["from_id"]) == eid or str(l["to_id"]) == eid:
			return true
	return false

func deposit_manual_crate(world_pos: Vector3, res_id: String, amount: int, save, reach := 6.0) -> Dictionary:
	var best_depot := {}
	var best_depot_d := reach
	var best_hopper := {}
	var best_hopper_d := reach
	for eid_k in endpoints:
		var cand: Dictionary = endpoints[eid_k]
		var p: Vector3 = cand["pos"]
		if absf(p.y - world_pos.y) > 4.5:
			continue
		var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
		if d >= reach:
			continue
		var r := str(cand.get("role", ""))
		if r == "depot" and d < best_depot_d:
			best_depot_d = d
			best_depot = cand
		elif (r == "relay" or (r == "source" and has_any_link(str(eid_k)))) and d < best_hopper_d:
			best_hopper_d = d
			best_hopper = cand
	var ep: Dictionary = best_depot if not best_depot.is_empty() else best_hopper
	if ep.is_empty():
		return {"ok": false, "reason": "No Workbench, Warehouse, or Rigging Hopper nearby"}
	var eid := str(ep["id"])
	var role := str(ep.get("role", ""))
	var rk := res_id if (save != null and save.resources.has(res_id)) else "driftwood"
	var amt := maxi(1, amount)
	if role == "depot":
		if save != null:
			save.resources[rk] = mini(99999, int(save.resources[rk]) + amt)
		delivered_total += amt
		deposited_manual_total += amt
		delivered_counts[rk] = int(delivered_counts.get(rk, 0)) + amt
		_sync_stockpile_visuals(save)
		return {"ok": true, "mode": "depot", "label": str(ep["label"]), "msg": "Deposited +%d %s directly into %s stockpile!" % [amt, rk.capitalize(), str(ep["label"])]}
	if not node_buffers.has(eid):
		node_buffers[eid] = []
	var buf: Array = node_buffers[eid]
	var added := 0
	for _i in amt:
		if buf.size() < NODE_BUFFER_CAP:
			buf.append(rk)
			added += 1
			deposited_manual_total += 1
	if added == 0:
		return {"ok": false, "reason": "%s hopper buffer full (%d/%d)" % [str(ep["label"]), buf.size(), NODE_BUFFER_CAP]}
	recompute_network()
	sync_to_save()
	return {"ok": true, "mode": "hopper", "label": str(ep["label"]), "msg": "Loaded +%d %s crate%s into %s rigging hopper!" % [added, rk.capitalize(), "s" if added > 1 else "", str(ep["label"])]}

func _prune_orphaned_links() -> void:
	var kept: Array[Dictionary] = []
	for l in links:
		if endpoints.has(str(l["from_id"])) and endpoints.has(str(l["to_id"])):
			kept.append(l)
		elif not str(l.get("carrying", "")).is_empty():
			discarded_total += 1
	if kept.size() != links.size():
		links = kept
		sync_to_save()
		_rebuild_visuals()

func load_from_save(save, bay_node, bay_builder, bay_outposts = null) -> void:
	_bay_save = save
	links.clear()
	node_buffers.clear()
	source_timers.clear()
	produced_total = 0
	deposited_manual_total = 0
	discarded_total = 0
	delivered_total = 0
	delivered_counts.clear()
	last_delivery_text = ""
	last_delivery_clock = -99.0
	_next_seq = 1
	if save != null and save.get("node_buffers") is Dictionary and not (save.node_buffers as Dictionary).is_empty():
		for eid in save.node_buffers:
			var copied: Array[String] = []
			for it in save.node_buffers[eid]:
				copied.append(str(it))
				produced_total += 1
			node_buffers[str(eid)] = copied
	refresh_endpoints(bay_node, bay_builder, bay_outposts, save)
	if save != null:
		for raw_l in save.rig_links:
			var lid := str(raw_l["id"])
			var fid := str(raw_l["from_id"])
			var tid := str(raw_l["to_id"])
			if endpoints.has(fid) and endpoints.has(tid) and fid != tid:
				var cargo := str(raw_l.get("carrying", ""))
				links.append({
					"id": lid,
					"from_id": fid,
					"to_id": tid,
					"progress": clampf(float(raw_l.get("progress", 0.0)), 0.0, 1.0),
					"active": false,
					"flow_forward": true,
					"haul_res": "driftwood",
					"carrying": cargo,
					"idle_reason": "",
				})
				if not cargo.is_empty():
					produced_total += 1
				if lid.begins_with("rig_"):
					_next_seq = maxi(_next_seq, int(lid.trim_prefix("rig_")) + 1)
	recompute_network()
	_rebuild_visuals()
	_sync_stockpile_visuals(save)

func sync_to_save() -> void:
	if _bay_save == null:
		return
	var arr: Array = []
	for l in links:
		arr.append({
			"id": str(l["id"]),
			"from_id": str(l["from_id"]),
			"to_id": str(l["to_id"]),
			"progress": snappedf(float(l.get("progress", 0.0)), 0.001),
			"carrying": str(l.get("carrying", "")),
		})
	_bay_save.rig_links = arr
	var nb_out: Dictionary = {}
	for eid in node_buffers:
		var buf: Array = node_buffers[eid]
		# An empty source buffer must reload empty, without its initial crate stock.
		nb_out[str(eid)] = buf.duplicate()
	_bay_save.node_buffers = nb_out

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
		"carrying": "",
		"idle_reason": "",
	}
	links.append(link)
	recompute_network()
	sync_to_save()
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
			if not str(l.get("carrying", "")).is_empty():
				discarded_total += 1
			links.remove_at(i)
			if not free_author and save != null:
				save.cable_spools = mini(999, int(save.cable_spools) + 1)
			recompute_network()
			sync_to_save()
			_rebuild_visuals()
			return {"ok": true, "label": label}
	return {"ok": false, "reason": "No cable attached to %s" % str(ep["label"])}

func remove_links_for_piece(piece_id: String, save, free_author := false) -> int:
	var target := "piece:" + piece_id
	var removed := 0
	for i in range(links.size() - 1, -1, -1):
		var l: Dictionary = links[i]
		if str(l["from_id"]) == target or str(l["to_id"]) == target:
			if not str(l.get("carrying", "")).is_empty():
				discarded_total += 1
			links.remove_at(i)
			removed += 1
	if removed > 0:
		if not free_author and save != null:
			save.cable_spools = mini(999, int(save.cable_spools) + removed)
		recompute_network()
		sync_to_save()
		_rebuild_visuals()
	return removed

func recompute_network() -> void:
	var adj: Dictionary = {}
	var cargo_nodes := {}
	for l in links:
		var u := str(l["from_id"])
		var v := str(l["to_id"])
		if not adj.has(u): adj[u] = []
		if not adj.has(v): adj[v] = []
		(adj[u] as Array).append(v)
		(adj[v] as Array).append(u)
		if not str(l.get("carrying", "")).is_empty():
			cargo_nodes[u] = true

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
		var dist_dep := _bfs_distances(depots, adj)
		var has_hopper_cargo := false
		for n in nodes:
			if cargo_nodes.has(n) or (str(endpoints.get(n, {}).get("role", "")) != "depot" and not (node_buffers.get(n, []) as Array).is_empty()):
				has_hopper_cargo = true
				break
		var hauls: bool = not depots.is_empty() and (not sources.is_empty() or has_hopper_cargo)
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
				"dist_dep": dist_dep,
				"res": res_pick,
			}

	for l in links:
		var u := str(l["from_id"])
		var v := str(l["to_id"])
		var ci: Dictionary = comp_info.get(u, {})
		if bool(ci.get("hauls", false)):
			l["active"] = true
			l["idle_reason"] = ""
			var ddep: Dictionary = ci.get("dist_dep", {})
			var dsrc: Dictionary = ci.get("dist_src", {})
			var ddu := int(ddep.get(u, 99))
			var ddv := int(ddep.get(v, 99))
			if ddu != ddv:
				l["flow_forward"] = ddu > ddv
			else:
				l["flow_forward"] = int(dsrc.get(u, 99)) <= int(dsrc.get(v, 99))
			var src_ep: Dictionary = endpoints.get(u if l["flow_forward"] else v, {})
			var sy: Dictionary = src_ep.get("yield", {})
			if not sy.is_empty():
				l["haul_res"] = str(sy.keys()[0])
			else:
				l["haul_res"] = str(ci.get("res", "driftwood"))
		else:
			l["active"] = false
			l["status"] = "NO DEPOT ROUTE" if not bool(ci.get("has_depot", false)) else "STARVED"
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

func sync_endpoint_health(bay_builder) -> void:
	if bay_builder == null:
		return
	for rec in bay_builder.placed:
		var eid := "piece:" + str(rec["id"])
		if not endpoints.has(eid):
			continue
		var kp: Resource = KitCatalog.get_piece(str(rec["kit_id"]))
		if kp == null:
			continue
		(endpoints[eid] as Dictionary)["hp_ratio"] = clampf(float(rec.get("hp", kp.max_hp)) / float(maxi(1, kp.max_hp)), 0.0, 1.0)

func step(dt: float, clock: float, save, preview_from_id := "", preview_to_pos := Vector3.ZERO, speed_mult := 1.0) -> Dictionary:
	_bay_save = save
	var active_count := 0
	var idle_count := 0
	var buffer_full_count := 0
	var starved_count := 0
	var damaged_links := 0
	var first_idle_msg := ""
	var connected_sources := {}
	for l in links:
		if bool(l.get("active", false)):
			for k in ["from_id", "to_id"]:
				var eid := str(l[k])
				if str(endpoints.get(eid, {}).get("role", "")) == "source":
					connected_sources[eid] = true

	# 1. Connected Sources generate discrete crates into local buffers (capped at NODE_BUFFER_CAP)
	for sid in connected_sources:
		var buf: Array = node_buffers.get(sid, [])
		if buf.size() >= NODE_BUFFER_CAP:
			continue
		var t_s := float(source_timers.get(sid, 0.0)) + dt * maxf(0.25, speed_mult)
		if t_s >= SOURCE_CADENCE_S:
			t_s = fmod(t_s, SOURCE_CADENCE_S)
			var ep: Dictionary = endpoints[sid]
			_enqueue_yield_interleaved(buf, ep.get("yield", {}) as Dictionary)
			node_buffers[sid] = buf
		source_timers[sid] = t_s

	# 2. Each active cableway pulls 1 discrete crate upstream & delivers downstream (strict conservation of mass!)
	for l in links:
		var lid := str(l["id"])
		var is_active := bool(l.get("active", false))
		var hauling_now := false
		if is_active:
			active_count += 1
			var up_id := str(l["from_id"] if bool(l.get("flow_forward", true)) else l["to_id"])
			var dn_id := str(l["to_id"] if bool(l.get("flow_forward", true)) else l["from_id"])
			var up_ep: Dictionary = endpoints.get(up_id, {})
			var dn_ep: Dictionary = endpoints.get(dn_id, {})
			var up_buf: Array = node_buffers.get(up_id, [])
			var dn_buf: Array = node_buffers.get(dn_id, [])
			var dn_is_depot := (str(dn_ep.get("role", "")) == "depot")
			var carry := str(l.get("carrying", ""))

			if carry.is_empty() and not up_buf.is_empty() and (dn_is_depot or dn_buf.size() < NODE_BUFFER_CAP):
				carry = str(up_buf.pop_front())
				l["carrying"] = carry
				l["haul_res"] = carry
				l["progress"] = 0.0

			if not carry.is_empty():
				hauling_now = true
				var up_hp: float = float(up_ep.get("hp_ratio", 1.0))
				var dn_hp: float = float(dn_ep.get("hp_ratio", 1.0))
				var is_dmg_slow: bool = (up_hp < 0.5 or dn_hp < 0.5)
				var dmg_mult: float = 0.5 if is_dmg_slow else 1.0
				if is_dmg_slow:
					damaged_links += 1
					l["status"] = "DAMAGED (50%)"
				else:
					l["status"] = "HAULING"
				var up_k := str(up_ep.get("kit_id", ""))
				var dn_k := str(dn_ep.get("kit_id", ""))
				var powered_boost := 1.4 if (up_k in ["crane_davit", "cliff_cargo_lift", "brass_slip_winch"] or dn_k in ["crane_davit", "cliff_cargo_lift", "brass_slip_winch"]) else 1.0
				var next_p := float(l.get("progress", 0.0)) + (dt * maxf(0.25, speed_mult) * powered_boost * dmg_mult) / CYCLE_SECONDS
				if next_p >= 1.0:
					if dn_is_depot:
						_deposit_at_depot(carry, dn_ep, save, clock)
						l["carrying"] = ""
						l["progress"] = 0.0
					elif dn_buf.size() < NODE_BUFFER_CAP:
						dn_buf.append(carry)
						node_buffers[dn_id] = dn_buf
						l["carrying"] = ""
						l["progress"] = 0.0
					else:
						l["progress"] = 0.99
						l["status"] = "BUFFER FULL"
						buffer_full_count += 1
				else:
					l["progress"] = next_p
			else:
				if not dn_is_depot and dn_buf.size() >= NODE_BUFFER_CAP:
					l["status"] = "BUFFER FULL"
					buffer_full_count += 1
				else:
					l["status"] = "STARVED"
					starved_count += 1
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
				if hauling_now:
					pm.rotate_object_local(Vector3.RIGHT, clock * 3.4)
			var is_dmg_link: bool = (str(l.get("status", "")) == "DAMAGED (50%)")
			var lcol_mat := _active_lamp_mat if (is_active and not is_dmg_link) else _idle_lamp_mat
			for lm in vn["lanterns"]:
				var lmm: MeshInstance3D = lm
				lmm.material_override = lcol_mat
			var crate: Node3D = vn["crate"]
			crate.visible = hauling_now
			if hauling_now:
				var u := float(l["progress"])
				if not bool(l.get("flow_forward", true)):
					u = 1.0 - u
				crate.position = _curve_point(p0, p1, sag, u, clock)
				crate.rotation = Vector3(sin(clock * 2.2) * 0.08, atan2(p1.x - p0.x, p1.z - p0.z), cos(clock * 1.9) * 0.06)

	_sync_stockpile_visuals(save)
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

	var rate_pm := roundi(float(connected_sources.size()) * (60.0 / SOURCE_CADENCE_S) * maxf(0.25, speed_mult))
	var warn := ""
	if idle_count > 0:
		warn = "IDLE LINE (%d): %s" % [idle_count, first_idle_msg]
	elif damaged_links > 0:
		warn = "DAMAGED LINE (%d at 50%% speed — repair!)" % damaged_links
	return {
		"total": links.size(),
		"active": active_count,
		"idle": idle_count,
		"damaged": damaged_links,
		"buffer_full": buffer_full_count,
		"starved": starved_count,
		"throughput_per_min": rate_pm,
		"delivered_total": delivered_total,
		"produced_total": produced_total,
		"deposited_manual_total": deposited_manual_total,
		"discarded_total": discarded_total,
		"buffered_total": total_buffered_and_in_transit(),
		"last_delivery": last_delivery_text,
		"warning": warn,
	}

func _deposit_at_depot(res_id: String, depot_ep: Dictionary, save, clock: float) -> void:
	if save == null:
		return
	var rname := res_id if save.resources.has(res_id) else "driftwood"
	save.resources[rname] = mini(99999, int(save.resources[rname]) + 1)
	delivered_total += 1
	delivered_counts[rname] = int(delivered_counts.get(rname, 0)) + 1
	last_delivery_text = "+1 %s -> %s" % [rname.capitalize().replace("_", " "), str(depot_ep.get("label", "Depot"))]
	last_delivery_clock = clock

func hud_summary() -> Dictionary:
	var active_c := 0
	var idle_c := 0
	var first_idle := ""
	var src_c := 0
	for l in links:
		if bool(l.get("active", false)):
			active_c += 1
			for k in ["from_id", "to_id"]:
				if str(endpoints.get(str(l[k]), {}).get("role", "")) == "source":
					src_c += 1
		else:
			idle_c += 1
			if first_idle.is_empty():
				first_idle = str(l.get("idle_reason", "Idle line"))
	return {
		"total": links.size(),
		"active": active_c,
		"idle": idle_c,
		"throughput_per_min": roundi(float(maxi(src_c, 1 if active_c > 0 else 0)) * (60.0 / SOURCE_CADENCE_S)),
		"delivered_total": delivered_total,
		"produced_total": produced_total,
		"buffered_total": total_buffered_and_in_transit(),
		"last_delivery": last_delivery_text,
		"warning": "IDLE LINE (%d): %s" % [idle_c, first_idle] if idle_c > 0 else "",
	}
