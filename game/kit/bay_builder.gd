extends Node3D
## Manages built KitPieces in First Light Bay (Player Build Mode, Dev Town Author Mode & Save/Load).
## Provides magnetic socket snapping, ghost collision validation, 100%-refund deconstruction,
## walkable platform/ramp elevation queries, and JSON Town Prefab export/import round-trips.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const KitPiece = preload("res://game/kit/kit_piece.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const Contact = preload("res://game/shore_contact.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")

const MAX_CANTILEVER_HOPS := 2
const MAX_TRUSS_CANTILEVER_HOPS := 3
const SHALLOW_SHORE_REACH_M := 16.5
const OUTPOST_BUILD_RADIUS_M := 78.0
const FRONTIER_BUILD_RADIUS_M := 95.0

signal bay_changed()

var placed: Array[Dictionary] = []   # {"id", "kit_id", "pos": Vector3, "yaw": float, "hp": int, "support_hops": int, "node": Node3D}
var _piece_by_id: Dictionary = {}
var topology_revision := 0
var _next_seq := 1
var _prefab_cache: Dictionary = {}
var _bay_outposts = null
var _frontier_content = null
var _terrain_stamps = null

func set_world_context(outposts, frontier_content = null, terrain_stamps = null) -> void:
	_bay_outposts = outposts
	_frontier_content = frontier_content
	_terrain_stamps = terrain_stamps

static func make_piece_id(seq: int) -> String:
	return "kp_%04d" % seq

func clear_all() -> void:
	for p in placed:
		var n: Node3D = p.get("node")
		if n != null and is_instance_valid(n):
			n.queue_free()
	placed.clear()
	_piece_by_id.clear()
	topology_revision += 1
	_next_seq = 1

func restore_from_save(save_pieces: Array, bay_save = null) -> void:
	clear_all()
	for raw in save_pieces:
		if not raw is Dictionary:
			continue
		var d: Dictionary = raw
		var kit_id := str(d.get("kit_id", ""))
		var piece := KitCatalog.get_piece(kit_id)
		if piece == null:
			continue
		var pv: Array = d.get("pos", [0.0, 0.0, 0.0])
		if pv.size() != 3:
			continue
		var wpos := Vector3(float(pv[0]), float(pv[1]), float(pv[2]))
		var wyaw := float(d.get("yaw", 0.0))
		var pid := str(d.get("id", make_piece_id(_next_seq)))
		var hp := int(d.get("hp", piece.max_hp))
		var st := str(d.get("state", "complete"))
		if st != "staged":
			st = "complete"
		var deliv: Dictionary = {}
		if d.get("delivered") is Dictionary:
			for dk in (d["delivered"] as Dictionary):
				var dv := int((d["delivered"] as Dictionary)[dk])
				if dv > 0:
					deliv[str(dk)] = dv
		var aprog := float(d.get("assembly_progress", 1.0 if st == "complete" else 0.0))
		_spawn_entry(pid, kit_id, wpos, wyaw, hp, st, deliv, aprog)
		if pid.begins_with("kp_"):
			_next_seq = maxi(_next_seq, int(pid.trim_prefix("kp_")) + 1)
		else:
			_next_seq += 1
	recompute_support(bay_save)
	if bay_save != null:
		sync_to_save(bay_save)

func sync_to_save(bay_save) -> void:
	if bay_save == null:
		return
	var arr: Array = []
	for p in placed:
		var v: Vector3 = p["pos"]
		var entry := {
			"id": str(p["id"]),
			"kit_id": str(p["kit_id"]),
			"pos": [v.x, v.y, v.z],
			"yaw": float(p["yaw"]),
			"hp": int(p["hp"]),
		}
		var st := str(p.get("state", "complete"))
		if st == "staged":
			entry["state"] = "staged"
			entry["delivered"] = (p.get("delivered", {}) as Dictionary).duplicate()
			entry["assembly_progress"] = snappedf(float(p.get("assembly_progress", 0.0)), 0.001)
		arr.append(entry)
	bay_save.pieces = arr
	FrontierContent.reconcile_frontier_masts(bay_save, self)

func _build_staged_node(kit_id: String, delivered: Dictionary, assembly_progress: float) -> Node3D:
	var root := Node3D.new()
	root.name = "StagedSite_" + kit_id
	var piece := KitCatalog.get_piece(kit_id)
	var fp: Vector3 = piece.footprint if piece != null else Vector3(3.4, 2.4, 3.4)
	var scaf := KitVisuals.build_hero_prop("site_scaffold_frame")
	if scaf != null:
		scaf.name = "SiteScaffoldGLB"
		scaf.scale = Vector3(clampf(fp.x / 4.0, 0.65, 2.2), 1.0, clampf(fp.z / 4.0, 0.65, 2.2))
		root.add_child(scaf)
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#9b7c54")
		var pad := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(maxf(2.4, fp.x * 0.85), 0.16, maxf(2.4, fp.z * 0.85))
		pad.mesh = bm
		pad.material_override = m
		pad.position = Vector3(0.0, 0.08, 0.0)
		root.add_child(pad)
	var stack_root := Node3D.new()
	stack_root.name = "MaterialStack"
	root.add_child(stack_root)
	var crate_m := BoxMesh.new()
	crate_m.size = Vector3(0.62, 0.42, 0.62)
	var mat_dw := StandardMaterial3D.new()
	mat_dw.albedo_color = Color("#b8864c")
	mat_dw.roughness = 0.86
	var mat_sc := StandardMaterial3D.new()
	mat_sc.albedo_color = Color("#6a737d")
	mat_sc.roughness = 0.62
	mat_sc.metallic = 0.25
	for ci in 8:
		var mi := MeshInstance3D.new()
		mi.mesh = crate_m
		mi.material_override = mat_dw if (ci % 2 == 0) else mat_sc
		var layer := ci / 4
		var idx := ci % 4
		mi.position = Vector3(-0.42 + float(idx % 2) * 0.78, 0.26 + float(layer) * 0.44, -0.38 + float(idx / 2) * 0.76)
		mi.visible = false
		stack_root.add_child(mi)
	var lbl := WorldSign.new()
	lbl.name = "ScaffoldLabel"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.pixel_size = 0.011
	lbl.modulate = Color("#ffd57a")
	lbl.outline_modulate = Color("#1e1712")
	lbl.outline_size = 7
	lbl.position = Vector3(0.0, 3.25, 0.0)
	root.add_child(lbl)
	_refresh_staged_node_visuals(root, kit_id, delivered, assembly_progress)
	return root

func _refresh_staged_node_visuals(root: Node3D, kit_id: String, delivered: Dictionary, assembly_progress: float) -> void:
	if root == null or not is_instance_valid(root):
		return
	var piece := KitCatalog.get_piece(kit_id)
	var total_deliv := 0
	for dk in delivered:
		total_deliv += int(delivered[dk])
	var stack_root := root.get_node_or_null("MaterialStack")
	if stack_root != null:
		for i in stack_root.get_child_count():
			var c := stack_root.get_child(i)
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = (i < mini(total_deliv, stack_root.get_child_count()))
	var lbl := root.get_node_or_null("ScaffoldLabel") as Label3D
	if lbl != null and piece != null:
		var total_cost := 0
		var needs: Array[String] = []
		for ck in piece.cost:
			var req := int(piece.cost[ck])
			var have := int(delivered.get(ck, 0))
			total_cost += req
			if have < req:
				needs.append("%d %s" % [req - have, str(ck).capitalize()])
		if needs.is_empty():
			var pct := roundi(clampf(assembly_progress, 0.0, 1.0) * 100.0)
			lbl.text = "SITE: %s\nMATERIALS READY (%d/%d) · [F] Assemble (%d%%)" % [str(piece.display_name), total_deliv, total_cost, pct]
			(lbl as WorldSign).set_sign_color(Color("#7ef5c4"))
		else:
			lbl.text = "SITE: %s (%d/%d)\nNeeds: %s" % [str(piece.display_name), total_deliv, total_cost, ", ".join(needs)]
			(lbl as WorldSign).set_sign_color(Color("#ffd57a"))

func _attach_piece_collider(vis: Node3D, kit_id: String) -> void:
	var piece := KitCatalog.get_piece(kit_id)
	if piece == null or vis == null:
		return
	var fp: Vector3 = piece.footprint
	if fp.x <= 0.1 or fp.z <= 0.1:
		return
	# Sub-deck hull/foundation collider: stops Skiff, Seaplane, and Swimmers cleanly at deck edges
	# while staying 0.45 m below the on-foot torso capsule (floor_y + 0.42) so walking on decks never snags!
	var sh := BoxShape3D.new()
	if piece.has_tag("bridge"):
		sh.size = Vector3(maxf(0.8, fp.x - 0.12), 0.36, maxf(0.8, fp.z - 0.12))
		Contact.solid(vis, sh, Vector3(0.0, -0.22, 0.0))
	elif piece.walkable_half == Vector2.ZERO:
		# Non-walkable vertical posts/pylons block both boats and walkers cleanly
		sh.size = Vector3(maxf(0.6, fp.x * 0.72), maxf(1.8, fp.y), maxf(0.6, fp.z * 0.72))
		Contact.solid(vis, sh, Vector3(0.0, sh.size.y * 0.5 - 0.85, 0.0))
	else:
		sh.size = Vector3(maxf(0.8, fp.x - 0.10), 1.85, maxf(0.8, fp.z - 0.10))
		Contact.solid(vis, sh, Vector3(0.0, -0.96, 0.0))

func _spawn_entry(pid: String, kit_id: String, wpos: Vector3, wyaw: float, hp: int, state := "complete", delivered := {}, assembly_progress := 1.0) -> Dictionary:
	var vis: Node3D
	if state == "staged":
		vis = _build_staged_node(kit_id, delivered, assembly_progress)
	else:
		vis = KitVisuals.build_piece_node(kit_id, false)
		_attach_piece_collider(vis, kit_id)
	vis.position = wpos
	vis.rotation.y = -wyaw
	add_child(vis)
	var rec := {
		"id": pid,
		"kit_id": kit_id,
		"pos": wpos,
		"yaw": wyaw,
		"hp": hp,
		"state": state,
		"delivered": delivered.duplicate(),
		"assembly_progress": clampf(assembly_progress, 0.0, 1.0),
		"support_hops": 0,
		"node": vis,
	}
	placed.append(rec)
	_piece_by_id[pid] = rec
	topology_revision += 1
	return rec

## Collects all open world sockets from First Light Bay base docks AND every placed KitPiece.
func all_world_sockets() -> Array[Dictionary]:
	var socks: Array[Dictionary] = []
	for bs in FirstLightBay.STARTER_SOCKETS:
		socks.append({
			"world_pos": (bs["offset"] as Vector3) + FirstLightBay.CENTER,
			"world_dir": (bs["dir"] as Vector3).normalized(),
			"accepts": bs["accepts"],
			"socket_type": str(bs.get("socket_type", "structural")),
			"owner_id": "first_light_base",
		})
	for es in FirstLightBay.extra_sockets:
		socks.append({
			"world_pos": (es["offset"] as Vector3) + FirstLightBay.CENTER,
			"world_dir": (es["dir"] as Vector3).normalized(),
			"accepts": es["accepts"],
			"socket_type": str(es.get("socket_type", "structural")),
			"owner_id": "first_light_plateau",
		})
	for p in placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var piece := KitCatalog.get_piece(str(p["kit_id"]))
		if piece == null:
			continue
		var yaw := float(p["yaw"])
		var basis := Basis(Vector3.UP, -yaw)
		var base_pos: Vector3 = p["pos"]
		for s in piece.sockets:
			socks.append({
				"world_pos": base_pos + basis * (s["offset"] as Vector3),
				"world_dir": (basis * (s["dir"] as Vector3)).normalized(),
				"accepts": s["accepts"],
				"socket_type": str(s.get("socket_type", "structural")),
				"owner_id": str(p["id"]),
			})
	return socks

static func _socket_types_compatible(world_stype: String, piece_stype: String) -> bool:
	var ws := world_stype if not world_stype.is_empty() else "structural"
	var ps := piece_stype if not piece_stype.is_empty() else "structural"
	return ws == ps

static func _accepts_piece(accepts: Array, piece: Resource, world_stype := "structural") -> bool:
	if piece == null:
		return false
	var tag_ok := false
	for a in accepts:
		if piece.has_tag(str(a)):
			tag_ok = true
			break
	if not tag_ok:
		return false
	# Typed non-structural sockets (shaft, belt, cable, rail, water_intake, steam_pipe) require a matching port on the piece!
	if world_stype != "structural" and not world_stype.is_empty():
		return piece.has_socket_type(world_stype)
	return true

func _overlaps_placed(piece: Resource, pos: Vector3, allow_staged_base := false) -> bool:
	if piece == null:
		return false
	var is_mount: bool = piece.has_tag("rig_mount") or piece.has_tag("crane") or piece.has_tag("workbench") or piece.has_tag("fuel") or piece.has_tag("building") or piece.has_tag("mechanical")
	for p in placed:
		var other := KitCatalog.get_piece(str(p["kit_id"]))
		var other_done := (str(p.get("state", "complete")) == "complete")
		var base_ok := other_done or allow_staged_base
		var d_xz := Vector2(pos.x - (p["pos"] as Vector3).x, pos.z - (p["pos"] as Vector3).z).length()
		var d_y := absf(pos.y - (p["pos"] as Vector3).y)
		if d_y < 1.2 and d_xz < 1.4:
			if base_ok and is_mount and other != null and (other.has_tag("dock") or other.has_tag("piling") or other.has_tag("foundation") or other.has_tag("truss_beam") or other.has_tag("cliff_bracket")) and not other.has_tag("building") and not other.has_tag("crane") and not other.has_tag("rig_mount") and not other.has_tag("mechanical"):
				continue
			if base_ok and (piece.has_tag("piling") or piece.has_tag("foundation")) and other != null and other.has_tag("dock") and not other.has_tag("building"):
				continue
			if base_ok and piece.has_tag("dock") and not piece.has_tag("building") and other != null and (other.has_tag("piling") or other.has_tag("foundation")):
				continue
			return true
	return false

## Returns true when an adjacent/mounted piece already occupies this socket connection.
func is_socket_occupied(ws: Dictionary) -> bool:
	var ap: Vector3 = ws["world_pos"]
	var adir: Vector3 = ws["world_dir"]
	var owner_id := str(ws.get("owner_id", ""))
	if adir.y > 0.7:
		for p in placed:
			if str(p["id"]) == owner_id:
				continue
			var kp := KitCatalog.get_piece(str(p["kit_id"]))
			if kp == null:
				continue
			var ppos: Vector3 = p["pos"]
			if absf(ppos.y - ap.y) <= 1.25 and Vector2(ppos.x - ap.x, ppos.z - ap.z).length() < 1.35:
				if kp.has_tag("building") or kp.has_tag("crane") or kp.has_tag("rig_mount") or kp.has_tag("workbench") or kp.has_tag("fuel") or kp.has_tag("turret"):
					return true
		return false
	var probe := ap + adir * 1.35
	# Do not expose outward sockets that point straight back into the starter Old Wharf / T-Head solid deck
	if owner_id != "first_light_base":
		var loc := probe - FirstLightBay.CENTER
		var in_old_wharf := absf(loc.x) <= 2.0 and loc.z >= 8.2 and loc.z <= 57.0 and absf(probe.y - FirstLightBay.DECK_Y) <= 0.9
		var in_thead := absf(loc.x) <= 6.2 and loc.z >= 5.7 and loc.z <= 13.3 and absf(probe.y - FirstLightBay.DECK_Y) <= 0.9
		if in_old_wharf or in_thead:
			return true
	var stype := str(ws.get("socket_type", "structural"))
	var y_ref := ap.y - (0.95 if stype == "shaft" else (1.15 if stype == "belt" else 0.0))
	for p in placed:
		if str(p["id"]) == owner_id:
			continue
		var kp := KitCatalog.get_piece(str(p["kit_id"]))
		if kp == null:
			continue
		# Floor decks / stone foundations below y=0 never block elevated horizontal shaft/belt/cable couplings!
		if stype != "structural" and _is_deck_or_span(kp) and not kp.has_tag("building") and not kp.has_tag("mechanical") and not kp.has_tag("rig_mount"):
			continue
		var ppos: Vector3 = p["pos"]
		if absf(ppos.y - y_ref) > 1.35:
			continue
		var lp: Vector3 = Basis(Vector3.UP, float(p["yaw"])) * (probe - ppos)
		var hx := maxf(0.65 if stype in ["shaft", "belt"] else 1.0, float(kp.footprint.x) * 0.5)
		var hz := maxf(0.65 if stype in ["shaft", "belt"] else 1.0, float(kp.footprint.z) * 0.5)
		if absf(lp.x) <= hx and absf(lp.z) <= hz:
			return true
	return false

## Open world sockets compatible with `piece` (or all open sockets if `piece == null`).
func open_world_sockets(piece: Resource = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ws in all_world_sockets():
		var stype := str(ws.get("socket_type", "structural"))
		if piece != null:
			if not _accepts_piece(ws["accepts"], piece, stype):
				continue
			# Pure shaft/belt/cable pieces mount onto vertical "top" pads or matching typed couplings — hide non-snappable side structural deck rings!
			var wdir: Vector3 = ws["world_dir"]
			if stype == "structural" and wdir.y <= 0.7 and not piece.has_socket_type("structural"):
				continue
		if is_socket_occupied(ws):
			continue
		out.append(ws)
	return out

## Finds the best snap transform near `cursor_pos` for `piece` rotated by `user_yaw`.
## Supports both user-chosen cardinal orientation and smart auto-alignment for 2-socket spans
## (walkways, rope bridges, stairs, drive axles, drive belts) with strict typed socket matching.
func resolve_snap(cursor_pos: Vector3, user_yaw: float, piece: Resource, max_snap := 3.6, disable_snap := false) -> Dictionary:
	var best_pos := cursor_pos
	var best_yaw := user_yaw
	var best_sock_pos := Vector3.ZERO
	var best_sock_dir := Vector3.UP
	var best_sock_type := "structural"
	var snapped := false
	var auto_rotated := false
	var best_score := max_snap
	if piece == null or disable_snap:
		return {
			"pos": best_pos, "yaw": best_yaw, "snapped": false,
			"socket_pos": Vector3.ZERO, "socket_dir": Vector3.UP, "socket_type": "structural", "auto_rotated": false,
		}

	var basis := Basis(Vector3.UP, -user_yaw)
	for ws in open_world_sockets(piece):
		var anchor_p: Vector3 = ws["world_pos"]
		var anchor_dir: Vector3 = ws["world_dir"]
		var anchor_stype: String = str(ws.get("socket_type", "structural"))
		if Vector2(cursor_pos.x - anchor_p.x, cursor_pos.z - anchor_p.z).length() > max_snap + 3.5:
			continue
		# 1) Vertical stack mount ("top" socket -> align base origin on anchor)
		if anchor_dir.y > 0.7:
			if anchor_stype != "structural":
				continue
			if absf(cursor_pos.y - anchor_p.y) > 3.6:
				continue
			var d_top := Vector2(cursor_pos.x - anchor_p.x, cursor_pos.z - anchor_p.z).length()
			if d_top < best_score and not _overlaps_placed(piece, anchor_p):
				best_score = d_top
				best_pos = anchor_p
				best_yaw = user_yaw
				best_sock_pos = anchor_p
				best_sock_dir = anchor_dir
				best_sock_type = anchor_stype
				snapped = true
				auto_rotated = false
			continue
		# 2) Cardinal edge socket alignment: enforce strict socket_type match, prefer exact user_yaw first
		if absf(cursor_pos.y - anchor_p.y) > 3.8:
			continue
		var want_dir := -anchor_dir
		var matched_exact := false
		for ms in piece.sockets:
			var ldir: Vector3 = ms["dir"]
			if ldir.y > 0.5:
				continue
			if not _socket_types_compatible(anchor_stype, str(ms.get("socket_type", "structural"))):
				continue
			var mdir := (basis * ldir).normalized()
			if mdir.dot(want_dir) < 0.70:
				continue
			var cand_origin := anchor_p - basis * (ms["offset"] as Vector3)
			if _overlaps_placed(piece, cand_origin):
				continue
			var d_center := Vector2(cursor_pos.x - cand_origin.x, cursor_pos.z - cand_origin.z).length()
			var d_ring := Vector2(cursor_pos.x - anchor_p.x, cursor_pos.z - anchor_p.z).length()
			var typed_bonus := 1.65 if anchor_stype != "structural" else 0.0
			var eff_d := minf(d_center, d_ring + 0.35) - typed_bonus
			if eff_d < best_score:
				best_score = eff_d
				best_pos = cand_origin
				best_yaw = user_yaw
				best_sock_pos = anchor_p
				best_sock_dir = anchor_dir
				best_sock_type = anchor_stype
				snapped = true
				auto_rotated = false
				matched_exact = true
		if matched_exact:
			continue
		# Smart auto-align for 2-socket bridges/walkways/stairs/axles/belts or angled orientation!
		var best_auto_err := 999.0
		var best_auto_yaw := user_yaw
		var best_auto_origin := Vector3.ZERO
		var found_auto := false
		for ms in piece.sockets:
			var ldir: Vector3 = ms["dir"]
			if ldir.y > 0.5:
				continue
			if not _socket_types_compatible(anchor_stype, str(ms.get("socket_type", "structural"))):
				continue
			var cand_yaw := wrapf(atan2(ldir.x, ldir.z) - atan2(want_dir.x, want_dir.z), -PI, PI)
			cand_yaw = wrapf(roundf(cand_yaw / (PI * 0.5)) * (PI * 0.5), -PI, PI)
			var cb := Basis(Vector3.UP, -cand_yaw)
			if (cb * ldir).normalized().dot(want_dir) < 0.85:
				continue
			var cand_origin := anchor_p - cb * (ms["offset"] as Vector3)
			if _overlaps_placed(piece, cand_origin):
				continue
			var ang_err := absf(wrapf(cand_yaw - user_yaw, -PI, PI))
			if ang_err < best_auto_err:
				best_auto_err = ang_err
				best_auto_yaw = cand_yaw
				best_auto_origin = cand_origin
				found_auto = true
		if found_auto:
			var d_center := Vector2(cursor_pos.x - best_auto_origin.x, cursor_pos.z - best_auto_origin.z).length()
			var d_ring := Vector2(cursor_pos.x - anchor_p.x, cursor_pos.z - anchor_p.z).length()
			var typed_bonus := 1.65 if anchor_stype != "structural" else 0.0
			var eff_d := minf(d_center, d_ring + 0.35) + 0.25 - typed_bonus
			if eff_d < best_score:
				best_score = eff_d
				best_pos = best_auto_origin
				best_yaw = best_auto_yaw
				best_sock_pos = anchor_p
				best_sock_dir = anchor_dir
				best_sock_type = anchor_stype
				snapped = true
				auto_rotated = true
	return {
		"pos": best_pos, "yaw": best_yaw, "snapped": snapped,
		"socket_pos": best_sock_pos, "socket_dir": best_sock_dir, "socket_type": best_sock_type, "auto_rotated": auto_rotated,
	}

## Returns the matching typed socket kind ("shaft", "belt", "cable", "structural") connecting placed pieces `a` & `b`, or "".
func connection_type_between(a: Dictionary, b: Dictionary, tol := 0.55) -> String:
	var kp_a := KitCatalog.get_piece(str(a.get("kit_id", "")))
	var kp_b := KitCatalog.get_piece(str(b.get("kit_id", "")))
	if kp_a == null or kp_b == null:
		return ""
	var ba := Basis(Vector3.UP, -float(a.get("yaw", 0.0)))
	var bb := Basis(Vector3.UP, -float(b.get("yaw", 0.0)))
	var pa: Vector3 = a["pos"]
	var pb: Vector3 = b["pos"]
	var best_t := ""
	for sa in kp_a.sockets:
		var wa := pa + ba * (sa["offset"] as Vector3)
		var da := (ba * (sa["dir"] as Vector3)).normalized()
		var ta := str(sa.get("socket_type", "structural"))
		for sb in kp_b.sockets:
			var tb := str(sb.get("socket_type", "structural"))
			if ta != tb:
				continue
			var wb := pb + bb * (sb["offset"] as Vector3)
			var db := (bb * (sb["dir"] as Vector3)).normalized()
			if wa.distance_to(wb) <= tol and da.dot(db) <= -0.65:
				if ta != "structural":
					return ta
				best_t = ta
	return best_t

## Checks whether `pos` lies inside First Light Bay OR any claimed Outpost / claimed Frontier Island.
func is_in_buildable_zone(pos: Vector3, bay_save = null) -> bool:
	if bay_save != null:
		BayEngineering.sync_frontier_sites(bay_save)
	if not BayEngineering.site_at_pos(pos).is_empty():
		return true
	if pos.distance_to(FirstLightBay.CENTER) <= 280.0:
		return true
	if bay_save != null and _bay_outposts != null:
		for s in _bay_outposts.SITES:
			if str(s["id"]) in bay_save.claimed_outposts:
				var sp: Vector3 = s["pos"]
				if Vector2(pos.x - sp.x, pos.z - sp.z).length() <= OUTPOST_BUILD_RADIUS_M:
					return true
	if bay_save != null and _frontier_content != null and _frontier_content.get("_pois") is Dictionary:
		for cid in _frontier_content._pois:
			# Real Frontier chunks route strictly through BayEngineering.site_at_pos (closing Y-band home-warehouse backdoor!)
			if bool(ProcgenFrontier.parse_chunk_id(str(cid)).get("ok", false)):
				continue
			if str(cid) in bay_save.frontier_claims:
				var p: Dictionary = _frontier_content._pois[cid]
				if p.has("pos"):
					var fp: Vector3 = p["pos"]
					if Vector2(pos.x - fp.x, pos.z - fp.z).length() <= FRONTIER_BUILD_RADIUS_M:
						return true
	return false

## Returns solid natural ground / plateau / wharf / outpost-pad / remote-site elevation near `pos`, or -1000 if open water/air.
func ground_support_y(pos: Vector3, bay_save = null) -> float:
	if bay_save != null:
		BayEngineering.sync_frontier_sites(bay_save)
	var best := FirstLightBay.walkable_floor_near(pos, pos.y, false)
	if best < 0.35:
		best = -1000.0
	best = maxf(best, BayEngineering.walkable_floor_near(pos, pos.y))
	if LanternmouthTerrain.is_in_bounds(pos, 0.0):
		var lm_g := LanternmouthTerrain.walkable_floor_y(pos, pos.y)
		if lm_g > -100.0:
			best = maxf(best, lm_g)
	if _terrain_stamps != null and _terrain_stamps.has_method("walkable_floor_near"):
		best = maxf(best, float(_terrain_stamps.call("walkable_floor_near", pos, pos.y)))
	if _bay_outposts != null:
		for s in _bay_outposts.SITES:
			var sp: Vector3 = s["pos"]
			if Vector2(pos.x - sp.x, pos.z - sp.z).length() <= 13.5 and absf(pos.y - sp.y) <= 2.6:
				best = maxf(best, sp.y)
	if bay_save != null and _frontier_content != null and _frontier_content.get("_pois") is Dictionary:
		for cid in _frontier_content._pois:
			if str(cid) in bay_save.frontier_claims:
				var p: Dictionary = _frontier_content._pois[cid]
				if p.has("pos"):
					var fp: Vector3 = p["pos"]
					if Vector2(pos.x - fp.x, pos.z - fp.z).length() <= 28.0 and absf(pos.y - fp.y) <= 3.5:
						best = maxf(best, fp.y)
	return best

## Distance from `pos` (XZ) to the nearest natural First Light wharf/beach or claimed outpost/frontier shoreline.
func _dist_to_shore_anchor(pos: Vector3, bay_save = null) -> float:
	var best := 99999.0
	var loc := pos - FirstLightBay.CENTER
	# First Light Old Wharf (x in [-6.5..6.5], z in [5..52]) and curved Beach (x in [-52..52], z in [47..72])
	var dx_w := maxf(0.0, absf(loc.x) - 6.5)
	var dz_w := maxf(0.0, maxf(5.0 - loc.z, loc.z - 52.0))
	best = minf(best, Vector2(dx_w, dz_w).length())
	var dx_b := maxf(0.0, absf(loc.x) - 50.0)
	var dz_b := maxf(0.0, maxf(47.0 - loc.z, loc.z - 72.0))
	best = minf(best, Vector2(dx_b, dz_b).length())
	if _bay_outposts != null:
		for s in _bay_outposts.SITES:
			var sp: Vector3 = s["pos"]
			best = minf(best, Vector2(pos.x - sp.x, pos.z - sp.z).length())
	for fs in BayEngineering.all_sites():
		if bool(fs.get("is_frontier", false)):
			if bool(fs.get("handcrafted", false)) and str(fs.get("chunk_id", "")) == LanternmouthTerrain.CHUNK_ID:
				if LanternmouthTerrain.is_in_bounds(pos, 24.0):
					best = minf(best, LanternmouthTerrain.dist_to_waterline(pos, 24.0))
			var dp: Vector3 = fs["dock_pos"]
			best = minf(best, Vector2(pos.x - dp.x, pos.z - dp.z).length())
			var gp: Vector3 = fs.get("geothermal_pos", Vector3.ZERO)
			if gp != Vector3.ZERO:
				best = minf(best, Vector2(pos.x - gp.x, pos.z - gp.z).length())
	if bay_save != null and _frontier_content != null and _frontier_content.get("_pois") is Dictionary:
		for cid in _frontier_content._pois:
			if str(cid) in bay_save.frontier_claims:
				var p: Dictionary = _frontier_content._pois[cid]
				if p.has("pos"):
					var fp: Vector3 = p["pos"]
					best = minf(best, Vector2(pos.x - fp.x, pos.z - fp.z).length())
	return best

## FM-1: Hides/shows placed Frontier pieces (r >= 4000 m) in strict sync with ProcgenFrontier.active_chunks
## so evicted Frontier chunks leave zero stray floating meshes and zero inner-Bay GPU overhead.
func sync_frontier_piece_visibility(frontier_node) -> Dictionary:
	var total_fp := 0
	var vis_fp := 0
	for p in placed:
		var pp: Vector3 = p["pos"]
		if Vector2(pp.x, pp.z).length() < 4000.0:
			continue
		total_fp += 1
		var ckey: Vector2i = ProcgenFrontier.chunk_coord(pp)
		var want_vis: bool = frontier_node != null and (frontier_node.active_chunks is Dictionary) and bool((frontier_node.active_chunks as Dictionary).has(ckey))
		var nd: Node3D = p.get("node") as Node3D
		if nd != null and is_instance_valid(nd):
			nd.visible = want_vis
		if want_vis:
			vis_fp += 1
	return {"frontier_pieces": total_fp, "visible_frontier_pieces": vis_fp}

static func _is_deck_or_span(piece: Resource) -> bool:
	return piece.has_tag("dock") or piece.has_tag("walkway") or piece.has_tag("bridge") or piece.has_tag("stairs") or piece.has_tag("piling") or piece.has_tag("foundation") or piece.has_tag("truss_beam") or piece.has_tag("cliff_bracket")

static func _is_structural_foundation(piece: Resource) -> bool:
	return piece.has_tag("piling") or piece.has_tag("dock") or piece.has_tag("walkway") or piece.has_tag("bridge") or piece.has_tag("stairs") or piece.has_tag("foundation") or piece.has_tag("truss_beam") or piece.has_tag("cliff_bracket")

func _is_direct_anchor(piece: Resource, pos: Vector3, bay_save = null) -> bool:
	if piece == null:
		return false
	# 1. Seabed / Beach Timber Piling Post or Basalt Stone Foundation anchors directly up to 2nd-story stilt height (+3.2 m) (cliff_bracket requires rock/cliff!)
	if not piece.has_tag("cliff_bracket") and (piece.has_tag("piling") or piece.has_tag("foundation")) and pos.y <= FirstLightBay.DECK_Y + 3.2:
		return true
	# 2. Directly resting on solid natural ground, beach, cliff plateau, outpost pad, remote engineering ledge, or authored TerrainStamp!
	var gy := ground_support_y(pos, bay_save)
	var vtol := 3.4 if bool(piece.get("allows_cliff_mount")) else 1.65
	if gy > -100.0 and absf(pos.y - gy) <= vtol:
		return true
	# 2b. Cliff Rock Bracket can bolt onto cliff rims within 3.5 m horizontally of a rock plateau edge!
	if piece.has_tag("cliff_bracket"):
		for d_off in [Vector3(3.0, 0.0, 0.0), Vector3(-3.0, 0.0, 0.0), Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -3.0)]:
			var ngy := ground_support_y(pos + d_off, bay_save)
			if ngy > -100.0 and absf(pos.y - ngy) <= 3.6:
				return true
	# 3. Shallow-water stilt structures right beside shore/wharf/claimed docks (waterline height only; cliff_bracket requires rock/cliff!)
	if not piece.has_tag("cliff_bracket") and absf(pos.y - FirstLightBay.DECK_Y) <= 1.4 and _dist_to_shore_anchor(pos, bay_save) <= SHALLOW_SHORE_REACH_M:
		return true
	return false

func _horizontal_reach(kp: Resource) -> float:
	if kp == null:
		return 2.0
	var fp: Vector3 = kp.footprint
	return maxf(fp.x, fp.z) * 0.5

## Deterministic BFS structural solver. Computes `support_hops` for every placed piece
## (0 = ground/seabed anchored, 1..2 = cantilevered span, -1 = unsupported/floating).
func recompute_support(bay_save = null, exclude_id := "", extra_candidate := {}) -> Dictionary:
	var items: Array[Dictionary] = []
	for p in placed:
		if str(p["id"]) == exclude_id:
			continue
		items.append(p)
	if not extra_candidate.is_empty():
		items.append(extra_candidate)

	var hops: Dictionary = {}
	var queue: Array[Dictionary] = []
	for item in items:
		var iid := str(item["id"])
		var kp := KitCatalog.get_piece(str(item["kit_id"]))
		if _is_direct_anchor(kp, item["pos"] as Vector3, bay_save):
			hops[iid] = 0
			queue.append(item)

	# Multi-pass relaxation (handles vertical stacking on top of cantilevered decks cleanly)
	var changed := true
	var guard := 0
	while changed and guard < 16:
		changed = false
		guard += 1
		for a in items:
			if str(a.get("state", "complete")) != "complete":
				continue
			var aid := str(a["id"])
			if not hops.has(aid):
				continue
			var ah := int(hops[aid])
			var kp_a := KitCatalog.get_piece(str(a["kit_id"]))
			if kp_a == null or not _is_structural_foundation(kp_a):
				continue
			var pa: Vector3 = a["pos"]
			var ra := _horizontal_reach(kp_a)
			var top_a := pa.y + (float(kp_a.ramp_rise_y) if kp_a.ramp_slope_z else float(kp_a.walkable_top_y))
			for b in items:
				var bid := str(b["id"])
				if bid == aid:
					continue
				var kp_b := KitCatalog.get_piece(str(b["kit_id"]))
				if kp_b == null:
					continue
				var pb: Vector3 = b["pos"]
				var rb := _horizontal_reach(kp_b)
				var dxz := Vector2(pa.x - pb.x, pa.z - pb.z).length()
				var cur_bh: int = int(hops.get(bid, 999))

				# Case A: Vertical mount sitting ON TOP of a supported deck / piling / foundation / truss_beam (inherits hops!)
				var max_h_a := MAX_TRUSS_CANTILEVER_HOPS if (kp_a.has_tag("truss_beam") or kp_b.has_tag("truss_beam")) else MAX_CANTILEVER_HOPS
				if ah <= max_h_a and dxz <= ra + 1.65 and (absf(pb.y - pa.y) <= 1.25 or absf(pb.y - top_a) <= 1.25):
					var mount_h := ah
					if ah == 0 and (kp_a.has_tag("piling") or kp_a.has_tag("foundation") or kp_a.has_tag("cliff_bracket")) and _is_deck_or_span(kp_b):
						mount_h = 0  # Ground/seabed foundation anchors deck at 0 hops!
					if mount_h < cur_bh:
						hops[bid] = mount_h
						changed = true
					continue

				# Case B: Horizontal edge cantilever from supported deck/span/truss to adjacent deck/walkway/bridge/stairs/truss
				if _is_deck_or_span(kp_b) and ah < max_h_a:
					var edge_lim := ra + rb + 1.6
					var dy_lim := 2.8 if (kp_a.has_tag("stairs") or kp_b.has_tag("stairs") or kp_a.has_tag("walkway") or kp_b.has_tag("walkway") or kp_a.has_tag("truss_beam") or kp_b.has_tag("truss_beam")) else 1.25
					if dxz <= edge_lim and absf(pb.y - pa.y) <= dy_lim:
						var next_h := ah + 1
						if next_h <= max_h_a and next_h < cur_bh:
							hops[bid] = next_h
							changed = true

	if exclude_id.is_empty() and extra_candidate.is_empty():
		for p in placed:
			p["support_hops"] = int(hops.get(str(p["id"]), -1))
	return hops

## Evaluates structural grounding for placing `piece` at `(pos, yaw)`.
func evaluate_structural_support(piece: Resource, pos: Vector3, yaw: float, bay_save = null) -> Dictionary:
	if piece == null:
		return {"ok": false, "hops": -1, "label": "INVALID", "reason": "No piece selected"}
	var cand := {"id": "__cand__", "kit_id": str(piece.id), "pos": pos, "yaw": yaw}
	var hops := recompute_support(bay_save, "", cand)
	var ch := int(hops.get("__cand__", -1))
	var max_allowed_h := MAX_TRUSS_CANTILEVER_HOPS if (piece.has_tag("truss_beam") or ch == MAX_TRUSS_CANTILEVER_HOPS) else MAX_CANTILEVER_HOPS
	if ch == 0:
		return {"ok": true, "hops": 0, "label": "ANCHORED", "reason": ""}
	if ch > 0 and ch <= max_allowed_h:
		return {"ok": true, "hops": ch, "label": "CANTILEVER %d/%d" % [ch, max_allowed_h], "reason": ""}
	# Give a clear, actionable plain-English engineering reason!
	if _is_deck_or_span(piece):
		if pos.y > FirstLightBay.DECK_Y + 1.6:
			return {"ok": false, "hops": -1, "label": "UNSUPPORTED", "reason": "Floating deck — connect from stairs/plateau or add a Piling Post"}
		return {"ok": false, "hops": -1, "label": "CANTILEVER LIMIT", "reason": "Exceeds %d-tile cantilever — drive a Timber Piling Post underneath" % MAX_CANTILEVER_HOPS}
	if pos.y > FirstLightBay.DECK_Y + 1.5:
		return {"ok": false, "hops": -1, "label": "FLOATING", "reason": "Floating building — needs cliff plateau or supported Wharf Deck underneath"}
	return {"ok": false, "hops": -1, "label": "DEEP WATER", "reason": "Deep water — extend a supported Wharf Deck + Piling Post here first"}

func can_deconstruct(pid: String, bay_save = null, town_author := false, logistics = null) -> Dictionary:
	if town_author:
		return {"ok": true, "reason": ""}
	# Sprint 07: NEVER allow removing the Twin Seaplane Hangar while a hull is in maintenance or an AI flight is airborne!
	if bay_save != null:
		var target_kit := ""
		var target_rec := {}
		var hangar_count := 0
		var mast_count := 0
		for p_chk in placed:
			var k_id := str(p_chk.get("kit_id", ""))
			if k_id == "hangar_slip":
				hangar_count += 1
			elif k_id == "airship_mast":
				mast_count += 1
			if str(p_chk.get("id", "")) == pid:
				target_kit = k_id
				target_rec = p_chk
		if not target_rec.is_empty():
			if bay_save != null:
				BayEngineering.sync_frontier_sites(bay_save)
			var rsite_d := BayEngineering.site_at_pos(target_rec["pos"] as Vector3)
			var refunds_by_site: Dictionary = {}
			var add_refund := func(site_k: String, items: Dictionary):
				if items.is_empty():
					return
				if not refunds_by_site.has(site_k):
					refunds_by_site[site_k] = {}
				for rk in items:
					var q := int(items[rk])
					if q > 0:
						refunds_by_site[site_k][str(rk)] = int((refunds_by_site[site_k] as Dictionary).get(str(rk), 0)) + q
			var kp_d := KitCatalog.get_piece(target_kit)
			var piece_ref: Dictionary = ((target_rec.get("delivered", {}) as Dictionary) if str(target_rec.get("state", "complete")) == "staged" else (kp_d.cost if kp_d != null else {})).duplicate()
			add_refund.call(rsite_d, piece_ref)
			if target_kit == "steam_boiler_engine":
				add_refund.call(rsite_d, BayPower.boiler_refund_map(bay_save, pid))
			if BayIndustry.is_station_kit(target_kit):
				add_refund.call(rsite_d, BayIndustry.pending_station_items(bay_save, pid))
			if target_kit == "funicular_station":
				var inc_by_site: Dictionary = BayFreight.pending_incline_items_by_site(bay_save, pid, target_rec["pos"] as Vector3)
				for isk in inc_by_site:
					add_refund.call(str(isk), inc_by_site[isk] as Dictionary)
			if target_kit in ["skycar_drive_station", "skycar_anchor_tower", "skycar_boarding_platform"]:
				var sc_chk: Dictionary = BaySkycars.can_deconstruct_piece(pid, bay_save)
				if not bool(sc_chk.get("ok", true)):
					return sc_chk
				var sc_by_site: Dictionary = BaySkycars.pending_skycar_items_by_site(bay_save, pid)
				for sck in sc_by_site:
					add_refund.call(str(sck), sc_by_site[sck] as Dictionary)
			var links_by_site: Dictionary = {}
			if logistics != null:
				var tp_id := "piece:" + pid
				var ts_id := "site:" + pid
				for l_live in logistics.links:
					var lf := str(l_live["from_id"])
					var lt := str(l_live["to_id"])
					if lf == tp_id or lt == tp_id or lf == ts_id or lt == ts_id:
						var lmap: Dictionary = logistics.link_refund_items_by_site(l_live, bay_save)
						for lsk in lmap:
							add_refund.call(str(lsk), lmap[lsk] as Dictionary)
				for buf_eid in [tp_id, ts_id]:
					for bm in (logistics.node_buffers.get(buf_eid, []) as Array):
						add_refund.call(rsite_d, {str(bm): 1})
				if logistics.crane_states.has(tp_id):
					var csl := str((logistics.crane_states[tp_id] as Dictionary).get("suspended_load", ""))
					if not csl.is_empty():
						add_refund.call(rsite_d, {csl: 1})
			else:
				links_by_site = BayLogistics.pending_links_items_by_site(bay_save, pid, self)
				for lsk in links_by_site:
					add_refund.call(str(lsk), links_by_site[lsk] as Dictionary)
				for buf_eid2 in ["piece:" + pid, "site:" + pid]:
					for bm2 in (bay_save.node_buffers.get(buf_eid2, []) as Array):
						add_refund.call(rsite_d, {str(bm2): 1})
				if bay_save.crane_states.has("piece:" + pid):
					var csl2 := str((bay_save.crane_states["piece:" + pid] as Dictionary).get("suspended_load", ""))
					if not csl2.is_empty():
						add_refund.call(rsite_d, {csl2: 1})
			for chk_sid in refunds_by_site:
				var chk_map: Dictionary = refunds_by_site[chk_sid] as Dictionary
				if not chk_map.is_empty() and not BayIndustry.can_credit_items(bay_save, str(chk_sid), chk_map):
					var sname := ("%s Staging Rack" % str(BayEngineering.site_by_id(str(chk_sid)).get("short", str(chk_sid)))) if not str(chk_sid).is_empty() else "Local storage/vessel"
					return {"ok": false, "reason": "%s lacks space for combined piece, incline & cableway refunds — unload first." % sname}
		if target_kit == "hangar_slip" and hangar_count <= 1:
			for h_k in bay_save.hull_states:
				if bool((bay_save.hull_states[h_k] as Dictionary).get("in_maintenance", false)):
					return {"ok": false, "reason": "Cannot remove Hangar while %s is up on the Maintenance Trestle!" % str(h_k).capitalize()}
			for r_raw in bay_save.supply_routes:
				if r_raw is Dictionary and not (str((r_raw as Dictionary).get("stage", "paused")) in ["paused", "relieved"]):
					return {"ok": false, "reason": "Cannot remove Hangar while %s is out on an active AI flight!" % str((r_raw as Dictionary).get("craft_id", "aircraft")).capitalize()}
		if target_kit == "airship_mast" and str(target_rec.get("state", "complete")) == "complete" and bay_save.sky_harbour_state is Dictionary and not (bay_save.sky_harbour_state as Dictionary).is_empty():
			var shs: Dictionary = bay_save.sky_harbour_state
			var tpos_m: Vector3 = target_rec.get("pos", Vector3.ZERO) as Vector3
			var t_is_fr := Vector2(tpos_m.x, tpos_m.z).length() >= 4000.0
			var cur_sh_bid := str(shs.get("berth_id", "first_light"))
			var ac_sh: Dictionary = shs.get("active_contract", {}) as Dictionary
			var ac_active := bool(ac_sh.get("active", false))
			var ac_bid := str(ac_sh.get("berth_id", ""))
			var complete_masts := 0
			var same_site_masts := 0
			var target_fcid := ""
			if t_is_fr:
				var fsid_m := BayEngineering.site_at_pos(tpos_m)
				target_fcid = BayEngineering.chunk_id_from_site(fsid_m)
			for pm_c in placed:
				if str(pm_c.get("kit_id", "")) == "airship_mast" and str(pm_c.get("state", "complete")) == "complete":
					complete_masts += 1
					var pm_p: Vector3 = pm_c["pos"] as Vector3
					if t_is_fr:
						if not target_fcid.is_empty() and FrontierContent.piece_matches_frontier_chunk(pm_p, target_fcid):
							same_site_masts += 1
					elif Vector2(pm_p.x, pm_p.z).length() < 4000.0:
						same_site_masts += 1
			var fr_berth_key := ("frontier:" + target_fcid) if not target_fcid.is_empty() else ""
			var guards_active_berth := (complete_masts <= 1) or (not t_is_fr and same_site_masts <= 1 and cur_sh_bid == "first_light") or (t_is_fr and same_site_masts <= 1 and (cur_sh_bid == fr_berth_key or (ac_active and ac_bid == fr_berth_key)))
			if guards_active_berth:
				if str(shs.get("dock_state", "patrol")) != "patrol" or bool(bay_save.sky_harbour_docked):
					return {"ok": false, "reason": "Cast off CSS Sovereign Dawn [K -> 1] before dismantling the Airship Mooring Mast!"}
				if not (shs.get("pad_crates", []) as Array).is_empty() or not (shs.get("lift_out_queue", []) as Array).is_empty() or bool((shs.get("lift_in_transit", {}) as Dictionary).get("active", false)) or bool((shs.get("workshop_job", {}) as Dictionary).get("active", false)) or int(shs.get("pending_spools", 0)) > 0:
					return {"ok": false, "reason": "Finish Onboard Sky-Workshop & clear Mast Ground Pad/Lift crates before dismantling the Airship Mooring Mast!"}
				if ac_active:
					return {"ok": false, "reason": "Finish active Bulk Buyer contract before dismantling the Airship Mooring Mast!"}
	var before := recompute_support(bay_save)
	var after := recompute_support(bay_save, pid)
	for p in placed:
		var other_id := str(p["id"])
		if other_id == pid:
			continue
		if int(before.get(other_id, -1)) >= 0 and int(after.get(other_id, -1)) < 0:
			var kp := KitCatalog.get_piece(str(p["kit_id"]))
			var nm: String = str(kp.display_name) if kp != null else str(p["kit_id"])
			return {"ok": false, "reason": "Cannot remove — supports %s (remove it first or add a Piling Post)" % nm}
	return {"ok": true, "reason": ""}

func _overlaps_civic_structure(piece: Resource, pos: Vector3, bay_save) -> String:
	if piece == null or bay_save == null or not (bay_save.civic_state is Dictionary) or (bay_save.civic_state as Dictionary).is_empty():
		return ""
	var cs: Dictionary = bay_save.civic_state
	var fp_r: float = maxf(float(piece.footprint.x), float(piece.footprint.z)) * 0.5
	var c := FirstLightBay.CENTER
	# Lee-Side Interchange Pier footprint (x=+8.7..+18.3, z=26.3..32.7 & gangway x=+2.0..+9.0, z=28.1..30.9)
	if str(cs.get("lee_build_state", "none")) in ["building", "built"]:
		var lp := pos - c
		if absf(lp.y - FirstLightBay.DECK_Y) < 4.0:
			if lp.x + fp_r > 8.2 and lp.x - fp_r < 18.8 and lp.z + fp_r > 25.8 and lp.z - fp_r < 33.2:
				return "Lee-Side Interchange Pier"
			if lp.x + fp_r > 2.4 and lp.x - fp_r < 8.8 and lp.z + fp_r > 27.9 and lp.z - fp_r < 31.1:
				return "Lee Interchange Gangway"
	# Building / built Neighbourhood Civic Pavilions
	var plot_coords := {
		"west_promenade": [Vector3(-6.5, FirstLightBay.BEACH_Y, 72.5), Vector3(5.5, FirstLightBay.BEACH_Y, 72.5)],
		"south_terrace": [Vector3(-17.5, FirstLightBay.BEACH_Y, 81.0), Vector3(18.5, FirstLightBay.BEACH_Y, 81.5)],
	}
	var cplots: Dictionary = cs.get("civic_plots", {}) as Dictionary
	for pid in plot_coords:
		var pd: Dictionary = cplots.get(pid, {}) as Dictionary
		if not (str(pd.get("status", "unoffered")) in ["building", "built"]):
			continue
		var loc_v: Vector3 = (plot_coords[pid] as Array)[1 if bool(pd.get("use_alternate", false)) else 0]
		var wpos := c + loc_v
		if absf(pos.y - wpos.y) < 4.2 and Vector2(pos.x - wpos.x, pos.z - wpos.z).length() < (3.4 + fp_r):
			return "Civic Market Pavilion"
	return ""

func can_place(piece: Resource, pos: Vector3, town_author := false, resources := {}, unlocked_bps: Array = [], bay_save = null, boss_free := false) -> Dictionary:
	if piece == null:
		return {"ok": false, "reason": "No piece selected", "support": ""}
	if not town_author:
		if not boss_free:
			if bool(piece.get("requires_blueprint")) and not (str(piece.id) in unlocked_bps):
				return {"ok": false, "reason": "Blueprint required — buy at %s" % KitCatalog.blueprint_source_label(str(piece.id)), "support": ""}
			if bay_save != null:
				BayEngineering.sync_frontier_sites(bay_save)
			var rsite := BayEngineering.site_at_pos(pos)
			if not rsite.is_empty():
				# Remote engineering sites strictly require physical flown/staged materials in the local Staging Rack (ZERO home teleport!)
				var rpool := BayEngineering.rack_items(bay_save, rsite)
				for k in piece.cost:
					if int(rpool.get(k, 0)) < int(piece.cost[k]):
						var sname := str(BayEngineering.site_by_id(rsite).get("short", rsite))
						return {"ok": false, "reason": "%s Staging Rack needs %s — fly & unload materials [F]" % [sname, piece.cost_text()], "support": ""}
			else:
				for k in piece.cost:
					if int(resources.get(k, 0)) < int(piece.cost[k]):
						return {"ok": false, "reason": "Need %s" % piece.cost_text(), "support": ""}
		if not is_in_buildable_zone(pos, bay_save):
			return {"ok": false, "reason": "Outside buildable bay / claimed Outpost / Remote Site", "support": ""}
	# Prevent stacking identical footprints on top of one another (unless vertical rig mount on complete deck or piling under complete deck)
	if _overlaps_placed(piece, pos, false):
		return {"ok": false, "reason": "Overlaps existing piece", "support": ""}
	var civic_hit := _overlaps_civic_structure(piece, pos, bay_save)
	if not civic_hit.is_empty():
		return {"ok": false, "reason": "Overlaps %s" % civic_hit, "support": ""}
	if not town_author:
		var col_top := pos + Vector3(0.0, maxf(1.5, float(piece.footprint.y)), 0.0)
		var cor_chk := NavBeacons.check_corridor_clearance(pos, col_top, 0.5)
		if not bool(cor_chk.get("ok", true)):
			return {"ok": false, "reason": str(cor_chk["reason"]), "support": ""}
		var sup := evaluate_structural_support(piece, pos, 0.0, bay_save)
		if not bool(sup["ok"]):
			return {"ok": false, "reason": str(sup["reason"]), "support": str(sup["label"])}
		return {"ok": true, "reason": "", "support": str(sup["label"])}
	return {"ok": true, "reason": "", "support": "FREE AUTHOR"}

func can_stake(piece: Resource, pos: Vector3, unlocked_bps: Array = [], bay_save = null, allow_staged_ground_base := false, boss_free := false) -> Dictionary:
	if piece == null:
		return {"ok": false, "reason": "No piece selected", "support": ""}
	if not boss_free and bool(piece.get("requires_blueprint")) and not (str(piece.id) in unlocked_bps):
		return {"ok": false, "reason": "Blueprint required — buy at %s" % KitCatalog.blueprint_source_label(str(piece.id)), "support": ""}
	if not is_in_buildable_zone(pos, bay_save):
		return {"ok": false, "reason": "Outside buildable bay / claimed Outpost / Frontier Island", "support": ""}
	var allow_sb := allow_staged_ground_base and ground_support_y(pos, bay_save) > -100.0
	if _overlaps_placed(piece, pos, allow_sb):
		return {"ok": false, "reason": "Overlaps existing piece", "support": ""}
	var civic_hit := _overlaps_civic_structure(piece, pos, bay_save)
	if not civic_hit.is_empty():
		return {"ok": false, "reason": "Overlaps %s" % civic_hit, "support": ""}
	var col_top_s := pos + Vector3(0.0, maxf(1.5, float(piece.footprint.y)), 0.0)
	var cor_chk_s := NavBeacons.check_corridor_clearance(pos, col_top_s, 0.5)
	if not bool(cor_chk_s.get("ok", true)):
		return {"ok": false, "reason": str(cor_chk_s["reason"]), "support": ""}
	var sup := evaluate_structural_support(piece, pos, 0.0, bay_save)
	if not bool(sup["ok"]):
		return {"ok": false, "reason": str(sup["reason"]), "support": str(sup["label"])}
	return {"ok": true, "reason": "", "support": str(sup["label"])}

func stake_site(kit_id: String, pos: Vector3, yaw: float, bay_save = null, allow_staged_ground_base := false, boss_free := false) -> Dictionary:
	var piece := KitCatalog.get_piece(kit_id)
	var bps: Array = bay_save.unlocked_blueprints if bay_save != null else []
	var chk := can_stake(piece, pos, bps, bay_save, allow_staged_ground_base, boss_free)
	if not bool(chk["ok"]):
		return {}
	var pid := make_piece_id(_next_seq)
	_next_seq += 1
	var rec := _spawn_entry(pid, kit_id, pos, yaw, piece.max_hp, "staged", {}, 0.0)
	recompute_support(bay_save)
	sync_to_save(bay_save)
	bay_changed.emit()
	return rec

func _rebuild_piece_index() -> void:
	_piece_by_id.clear()
	for p in placed:
		_piece_by_id[str(p["id"])] = p

func find_piece(pid: String) -> Dictionary:
	if _piece_by_id.size() != placed.size():
		_rebuild_piece_index()
	if _piece_by_id.has(pid):
		var rec: Dictionary = _piece_by_id[pid] as Dictionary
		if str(rec.get("id", "")) == pid:
			return rec
		_rebuild_piece_index()
		if _piece_by_id.has(pid):
			return _piece_by_id[pid] as Dictionary
	return {}

func staged_sites() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in placed:
		if str(p.get("state", "complete")) == "staged":
			out.append(p)
	return out

func nearest_staged_site(world_pos: Vector3, reach := 5.8) -> Dictionary:
	var best := {}
	var best_d := reach
	for p in placed:
		if str(p.get("state", "complete")) != "staged":
			continue
		var pp: Vector3 = p["pos"]
		if absf(pp.y - world_pos.y) > 3.2:
			continue
		var d := Vector2(pp.x - world_pos.x, pp.z - world_pos.z).length()
		if d < best_d:
			best_d = d
			best = p
	return best

func site_needed_counts(rec: Dictionary) -> Dictionary:
	if str(rec.get("state", "complete")) != "staged":
		return {}
	var piece := KitCatalog.get_piece(str(rec.get("kit_id", "")))
	if piece == null:
		return {}
	var deliv: Dictionary = rec.get("delivered", {})
	var out: Dictionary = {}
	for k in piece.cost:
		var rem := int(piece.cost[k]) - int(deliv.get(k, 0))
		if rem > 0:
			out[str(k)] = rem
	return out

func site_needed_resource(rec: Dictionary) -> String:
	var needs := site_needed_counts(rec)
	if needs.is_empty():
		return ""
	return str(needs.keys()[0])

func site_accepts_resource(rec: Dictionary, res_id: String) -> bool:
	return int(site_needed_counts(rec).get(res_id, 0)) > 0

func site_materials_ready(rec: Dictionary) -> bool:
	if str(rec.get("state", "complete")) != "staged":
		return false
	return site_needed_counts(rec).is_empty()

func deliver_to_site(pid: String, res_id: String, bay_save = null, amount := 1) -> Dictionary:
	var rec := find_piece(pid)
	if rec.is_empty() or str(rec.get("state", "complete")) != "staged":
		return {"ok": false, "accepted": 0, "reason": "No staged site"}
	var piece := KitCatalog.get_piece(str(rec["kit_id"]))
	if piece == null:
		return {"ok": false, "accepted": 0, "reason": "Unknown kit piece"}
	var needs := site_needed_counts(rec)
	var rem := int(needs.get(res_id, 0))
	if rem <= 0:
		return {"ok": false, "accepted": 0, "reason": "%s does not need %s" % [str(piece.display_name), res_id.capitalize()]}
	var add_n := mini(maxi(1, amount), rem)
	var deliv: Dictionary = rec["delivered"]
	deliv[res_id] = int(deliv.get(res_id, 0)) + add_n
	_refresh_staged_node_visuals(rec.get("node") as Node3D, str(rec["kit_id"]), deliv, float(rec.get("assembly_progress", 0.0)))
	sync_to_save(bay_save)
	return {
		"ok": true,
		"accepted": add_n,
		"ready": site_materials_ready(rec),
		"label": str(piece.display_name),
		"msg": "Delivered +%d %s to %s site%s" % [add_n, res_id.capitalize(), str(piece.display_name), " — READY TO ASSEMBLE!" if site_materials_ready(rec) else "."],
	}

func assemble_site(pid: String, bay_save = null, amount := 1.0) -> Dictionary:
	var rec := find_piece(pid)
	if rec.is_empty() or str(rec.get("state", "complete")) != "staged":
		return {"ok": false, "completed": false, "reason": "No staged site"}
	var piece := KitCatalog.get_piece(str(rec["kit_id"]))
	if piece == null:
		return {"ok": false, "completed": false, "reason": "Unknown kit piece"}
	if not site_materials_ready(rec):
		var need_k := site_needed_resource(rec)
		return {"ok": false, "completed": false, "reason": "Deliver remaining %s to %s pad first" % [need_k.capitalize(), str(piece.display_name)]}
	var prog := clampf(float(rec.get("assembly_progress", 0.0)) + maxf(0.1, amount), 0.0, 1.0)
	rec["assembly_progress"] = prog
	if prog >= 1.0:
		rec["state"] = "complete"
		rec["hp"] = piece.max_hp
		var old_n: Node3D = rec.get("node")
		if old_n != null and is_instance_valid(old_n):
			old_n.queue_free()
		var vis := KitVisuals.build_piece_node(str(rec["kit_id"]), false)
		_attach_piece_collider(vis, str(rec["kit_id"]))
		vis.position = rec["pos"]
		vis.rotation.y = -float(rec["yaw"])
		add_child(vis)
		rec["node"] = vis
		topology_revision += 1
		recompute_support(bay_save)
		sync_to_save(bay_save)
		bay_changed.emit()
		return {"ok": true, "completed": true, "node": vis, "rec": rec, "msg": "Assembled %s from delivered materials!" % str(piece.display_name)}
	_refresh_staged_node_visuals(rec.get("node") as Node3D, str(rec["kit_id"]), rec["delivered"] as Dictionary, prog)
	sync_to_save(bay_save)
	return {"ok": true, "completed": false, "progress": prog, "msg": "Assembling %s (%d%%)..." % [str(piece.display_name), roundi(prog * 100.0)]}

func place_piece(kit_id: String, pos: Vector3, yaw: float, town_author := false, bay_save = null, boss_free := false) -> Dictionary:
	var piece := KitCatalog.get_piece(kit_id)
	var res: Dictionary = bay_save.resources if bay_save != null else {}
	var bps: Array = bay_save.unlocked_blueprints if bay_save != null else []
	var chk := can_place(piece, pos, town_author, res, bps, bay_save, boss_free)
	if not bool(chk["ok"]):
		return {}
	if not town_author and not boss_free and bay_save != null:
		if bay_save != null:
			BayEngineering.sync_frontier_sites(bay_save)
		var rsite := BayEngineering.site_at_pos(pos)
		if not rsite.is_empty():
			if not BayEngineering.debit_rack(bay_save, rsite, piece.cost):
				return {}
		else:
			for k in piece.cost:
				bay_save.resources[k] = int(bay_save.resources[k]) - int(piece.cost[k])
	var pid := make_piece_id(_next_seq)
	_next_seq += 1
	var rec := _spawn_entry(pid, kit_id, pos, yaw, piece.max_hp)
	if boss_free and not town_author:
		rec["boss_free"] = true
	recompute_support(bay_save)
	sync_to_save(bay_save)
	bay_changed.emit()
	return rec

func nearest_placed(world_pos: Vector3, reach := 5.5) -> Dictionary:
	var best := {}
	var best_d := reach
	for p in placed:
		var d := (p["pos"] as Vector3).distance_to(world_pos)
		if d < best_d:
			best_d = d
			best = p
	return best

func deconstruct_piece(pid: String, bay_save = null, refund := true, town_author := false, logistics = null) -> Dictionary:
	var chk := can_deconstruct(pid, bay_save, town_author, logistics)
	if not bool(chk["ok"]):
		return {"blocked": true, "reason": str(chk["reason"])}
	for i in placed.size():
		if str(placed[i]["id"]) != pid:
			continue
		var rec: Dictionary = placed[i]
		var piece := KitCatalog.get_piece(str(rec["kit_id"]))
		if refund and not bool(rec.get("boss_free", false)) and piece != null and bay_save != null:
			BayEngineering.sync_frontier_sites(bay_save)
			var rsite := BayEngineering.site_at_pos(rec["pos"] as Vector3)
			if str(rec.get("state", "complete")) == "staged":
				var deliv: Dictionary = rec.get("delivered", {})
				if not rsite.is_empty():
					BayEngineering.refund_to_rack(bay_save, rsite, deliv)
				else:
					for dk in deliv:
						bay_save.resources[dk] = int(bay_save.resources.get(dk, 0)) + int(deliv[dk])
			else:
				if not rsite.is_empty():
					BayEngineering.refund_to_rack(bay_save, rsite, piece.cost)
				else:
					for k in piece.cost:
						bay_save.resources[k] = int(bay_save.resources.get(k, 0)) + int(piece.cost[k])
		if bay_save != null and pid in bay_save.commissioned_pieces:
			bay_save.commissioned_pieces.erase(pid)
		if bay_save != null:
			BayPower.on_piece_removed(bay_save, pid, str(rec["kit_id"]), rec["pos"] as Vector3)
			BayIndustry.on_piece_removed(bay_save, pid, rec["pos"] as Vector3)
			BayFreight.on_piece_removed_save(bay_save, pid, rec["pos"] as Vector3, null, refund)
			BaySkycars.on_piece_removed_save(bay_save, pid, refund)
		var n: Node3D = rec.get("node")
		if n != null and is_instance_valid(n):
			n.queue_free()
		placed.remove_at(i)
		_piece_by_id.erase(pid)
		topology_revision += 1
		recompute_support(bay_save)
		sync_to_save(bay_save)
		bay_changed.emit()
		return rec
	return {}

## Returns walkable surface Y over any placed KitPiece deck/walkway/bridge/stairs, or -1000.
func walkable_floor_y(world_pos: Vector3, current_y: float) -> float:
	var best := -1000.0
	for p in placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var piece := KitCatalog.get_piece(str(p["kit_id"]))
		if piece == null or piece.walkable_half == Vector2.ZERO:
			continue
		var ppos: Vector3 = p["pos"]
		var basis_inv := Basis(Vector3.UP, float(p["yaw"]))
		var lp: Vector3 = basis_inv * (world_pos - ppos)
		if absf(lp.x) > piece.walkable_half.x + 0.15 or absf(lp.z) > piece.walkable_half.y + 0.15:
			continue
		var sy := ppos.y + float(piece.walkable_top_y)
		if piece.ramp_slope_z:
			var t := clampf((piece.walkable_half.y - lp.z) / maxf(0.1, piece.walkable_half.y * 2.0), 0.0, 1.0)
			sy = ppos.y + t * float(piece.ramp_rise_y)
		if absf(sy - current_y) <= 3.2:
			best = maxf(best, sy)
		if piece.has_tag("lift"):
			var top_y := ppos.y + 5.15
			if absf(top_y - current_y) <= 3.2:
				best = maxf(best, top_y)
	return best

func has_walkable_at(world_pos: Vector3) -> bool:
	for p in placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var piece := KitCatalog.get_piece(str(p["kit_id"]))
		if piece == null or piece.walkable_half == Vector2.ZERO:
			continue
		var ppos: Vector3 = p["pos"]
		var lp: Vector3 = Basis(Vector3.UP, float(p["yaw"])) * (world_pos - ppos)
		if absf(lp.x) <= piece.walkable_half.x + 0.15 and absf(lp.z) <= piece.walkable_half.y + 0.15:
			return true
	return false

func completed_count() -> int:
	var c := 0
	for p in placed:
		if str(p.get("state", "complete")) == "complete":
			c += 1
	return c

func count_with_tag(tag: String, include_staged := false) -> int:
	var c := 0
	for p in placed:
		if not include_staged and str(p.get("state", "complete")) != "complete":
			continue
		var kp := KitCatalog.get_piece(str(p["kit_id"]))
		if kp != null and kp.has_tag(tag) and int(p.get("hp", 100)) > 0:
			c += 1
	return c

func pieces_with_tag(tag: String, include_staged := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in placed:
		if not include_staged and str(p.get("state", "complete")) != "complete":
			continue
		var kp := KitCatalog.get_piece(str(p["kit_id"]))
		if kp != null and kp.has_tag(tag):
			out.append(p)
	return out

func repair_all(bay_save = null) -> int:
	var repaired := 0
	for p in placed:
		var ppos: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
		if Vector2(ppos.x, ppos.z).length() >= 4000.0:
			continue
		var kp := KitCatalog.get_piece(str(p["kit_id"]))
		if kp == null:
			continue
		if int(p.get("hp", kp.max_hp)) < kp.max_hp:
			p["hp"] = kp.max_hp
			repaired += 1
	if bay_save != null:
		sync_to_save(bay_save)
	if repaired > 0:
		topology_revision += 1
		bay_changed.emit()
	return repaired

# ------------------------------------------------------------------------------------------------
# Dev Town Author Mode: Export & Import v1/v2 Prefabs cleanly (used across Studio, P2, P7-P10, and W2 procgen!)
func export_prefab(prefab_name: String, origin: Vector3, stamp_manager = null) -> Dictionary:
	var entries: Array = []
	for p in placed:
		var v: Vector3 = (p["pos"] as Vector3) - origin
		entries.append({
			"kit_id": str(p["kit_id"]),
			"offset": [snappedf(v.x, 0.05), snappedf(v.y, 0.05), snappedf(v.z, 0.05)],
			"yaw": snappedf(float(p["yaw"]), 0.001),
		})
	var stamps_out: Array = stamp_manager.export_stamps(origin) if (stamp_manager != null and stamp_manager.has_method("export_stamps")) else []
	return {"prefab": prefab_name, "version": 2, "stamps": stamps_out, "pieces": entries}

func save_prefab_file(prefab_name: String, path: String, origin: Vector3, stamp_manager = null) -> Error:
	var payload := export_prefab(prefab_name, origin, stamp_manager)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return OK

func load_prefab_file(path: String, origin: Vector3, rot_yaw := 0.0, replace := false, bay_save = null, stamp_manager = null) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return 0
	return import_prefab(parsed as Dictionary, origin, rot_yaw, replace, bay_save, stamp_manager)

func import_prefab(data: Dictionary, origin: Vector3, rot_yaw := 0.0, replace := false, bay_save = null, stamp_manager = null) -> int:
	if replace:
		clear_all()
		if bay_save != null:
			bay_save.power_state = {}
			bay_save.industry_stations = {}
			bay_save.freight_routes = {"inclines": [], "commissioned_links": []}
			bay_save.skycar_lines = []
		if stamp_manager != null and stamp_manager.has_method("clear_all"):
			stamp_manager.clear_all(bay_save)
	if stamp_manager != null and data.has("stamps") and data["stamps"] is Array:
		stamp_manager.import_stamps(data["stamps"] as Array, origin, rot_yaw, bay_save)
	var basis := Basis(Vector3.UP, -rot_yaw)
	var count := 0
	for item in data.get("pieces", []):
		if not item is Dictionary:
			continue
		var kit_id := str(item.get("kit_id", ""))
		var ov: Array = item.get("offset", [0.0, 0.0, 0.0])
		if ov.size() != 3 or KitCatalog.get_piece(kit_id) == null:
			continue
		var wpos := origin + basis * Vector3(float(ov[0]), float(ov[1]), float(ov[2]))
		var wyaw := wrapf(float(item.get("yaw", 0.0)) + rot_yaw, -PI, PI)
		var pid := make_piece_id(_next_seq)
		_next_seq += 1
		_spawn_entry(pid, kit_id, wpos, wyaw, KitCatalog.get_piece(kit_id).max_hp)
		count += 1
	recompute_support(bay_save)
	if bay_save != null:
		sync_to_save(bay_save)
	bay_changed.emit()
	return count
