extends Node3D
## Manages built KitPieces in First Light Bay (Player Build Mode, Dev Town Author Mode & Save/Load).
## Provides magnetic socket snapping, ghost collision validation, 100%-refund deconstruction,
## walkable platform/ramp elevation queries, and JSON Town Prefab export/import round-trips.

const KitPiece = preload("res://game/kit/kit_piece.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Contact = preload("res://game/shore_contact.gd")

signal bay_changed()

var placed: Array[Dictionary] = []   # {"id", "kit_id", "pos": Vector3, "yaw": float, "hp": int, "node": Node3D}
var _next_seq := 1
var _prefab_cache: Dictionary = {}

static func make_piece_id(seq: int) -> String:
	return "kp_%04d" % seq

func clear_all() -> void:
	for p in placed:
		var n: Node3D = p.get("node")
		if n != null and is_instance_valid(n):
			n.queue_free()
	placed.clear()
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
		_spawn_entry(pid, kit_id, wpos, wyaw, hp)
		_next_seq += 1
	if bay_save != null:
		sync_to_save(bay_save)

func sync_to_save(bay_save) -> void:
	if bay_save == null:
		return
	var arr: Array = []
	for p in placed:
		var v: Vector3 = p["pos"]
		arr.append({
			"id": str(p["id"]),
			"kit_id": str(p["kit_id"]),
			"pos": [v.x, v.y, v.z],
			"yaw": float(p["yaw"]),
			"hp": int(p["hp"]),
		})
	bay_save.pieces = arr

func _spawn_entry(pid: String, kit_id: String, wpos: Vector3, wyaw: float, hp: int) -> Dictionary:
	var vis := KitVisuals.build_piece_node(kit_id, false)
	vis.position = wpos
	vis.rotation.y = -wyaw
	add_child(vis)
	var rec := {
		"id": pid,
		"kit_id": kit_id,
		"pos": wpos,
		"yaw": wyaw,
		"hp": hp,
		"node": vis,
	}
	placed.append(rec)
	return rec

## Collects all open world sockets from First Light Bay base docks AND every placed KitPiece.
func all_world_sockets() -> Array[Dictionary]:
	var socks: Array[Dictionary] = []
	for bs in FirstLightBay.STARTER_SOCKETS:
		socks.append({
			"world_pos": (bs["offset"] as Vector3) + FirstLightBay.CENTER,
			"world_dir": (bs["dir"] as Vector3).normalized(),
			"accepts": bs["accepts"],
			"owner_id": "first_light_base",
		})
	for es in FirstLightBay.extra_sockets:
		socks.append({
			"world_pos": (es["offset"] as Vector3) + FirstLightBay.CENTER,
			"world_dir": (es["dir"] as Vector3).normalized(),
			"accepts": es["accepts"],
			"owner_id": "first_light_plateau",
		})
	for p in placed:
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
				"owner_id": str(p["id"]),
			})
	return socks

static func _accepts_piece(accepts: Array, piece: Resource) -> bool:
	for a in accepts:
		if piece.has_tag(str(a)):
			return true
	return false

## Finds the best snap transform near `cursor_pos` for `piece` rotated by `user_yaw`.
func resolve_snap(cursor_pos: Vector3, user_yaw: float, piece: Resource, max_snap := 4.4) -> Dictionary:
	var best_pos := cursor_pos
	var best_yaw := user_yaw
	var snapped := false
	var best_d := max_snap
	if piece == null:
		return {"pos": best_pos, "yaw": best_yaw, "snapped": false}

	var basis := Basis(Vector3.UP, -user_yaw)
	for ws in all_world_sockets():
		if not _accepts_piece(ws["accepts"], piece):
			continue
		var anchor_p: Vector3 = ws["world_pos"]
		var anchor_dir: Vector3 = ws["world_dir"]
		if Vector2(cursor_pos.x - anchor_p.x, cursor_pos.z - anchor_p.z).length() > max_snap + 2.5:
			continue
		# Check vertical stack mount first ("top" socket -> align base origin on anchor)
		if anchor_dir.y > 0.7:
			var d_top := cursor_pos.distance_to(anchor_p)
			if d_top < best_d:
				best_d = d_top
				best_pos = anchor_p
				best_yaw = user_yaw
				snapped = true
			continue
		# Cardinal edge socket alignment: match our socket closest to opposing `-anchor_dir`
		var want_dir := -anchor_dir
		for ms in piece.sockets:
			var mdir := (basis * (ms["dir"] as Vector3)).normalized()
			if mdir.dot(want_dir) < 0.75:
				continue
			var cand_origin := anchor_p - basis * (ms["offset"] as Vector3)
			var d_edge := Vector2(cursor_pos.x - cand_origin.x, cursor_pos.z - cand_origin.z).length()
			if d_edge < best_d:
				best_d = d_edge
				best_pos = cand_origin
				best_yaw = user_yaw
				snapped = true
	return {"pos": best_pos, "yaw": best_yaw, "snapped": snapped}

func can_place(piece: Resource, pos: Vector3, town_author := false, resources := {}, unlocked_bps: Array = []) -> Dictionary:
	if piece == null:
		return {"ok": false, "reason": "No piece selected"}
	if not town_author:
		if bool(piece.get("requires_blueprint")) and not (str(piece.id) in unlocked_bps):
			return {"ok": false, "reason": "Buy Blueprint from Visiting Seaplane [T]"}
		for k in piece.cost:
			if int(resources.get(k, 0)) < int(piece.cost[k]):
				return {"ok": false, "reason": "Need %s" % piece.cost_text()}
		if pos.distance_to(FirstLightBay.CENTER) > 280.0:
			return {"ok": false, "reason": "Too far from First Light Bay"}
	# Prevent stacking identical footprints on top of one another (unless vertical rig mount on deck)
	var is_mount: bool = piece.has_tag("rig_mount") or piece.has_tag("crane") or piece.has_tag("workbench") or piece.has_tag("fuel") or piece.has_tag("building")
	for p in placed:
		var other := KitCatalog.get_piece(str(p["kit_id"]))
		var d_xz := Vector2(pos.x - (p["pos"] as Vector3).x, pos.z - (p["pos"] as Vector3).z).length()
		var d_y := absf(pos.y - (p["pos"] as Vector3).y)
		if d_y < 1.2 and d_xz < 1.4:
			if is_mount and other != null and other.has_tag("dock") and not other.has_tag("building") and not other.has_tag("crane") and not other.has_tag("rig_mount"):
				continue
			return {"ok": false, "reason": "Overlaps existing %s" % str(p["kit_id"])}
	return {"ok": true, "reason": ""}

func place_piece(kit_id: String, pos: Vector3, yaw: float, town_author := false, bay_save = null) -> Dictionary:
	var piece := KitCatalog.get_piece(kit_id)
	var res: Dictionary = bay_save.resources if bay_save != null else {}
	var bps: Array = bay_save.unlocked_blueprints if bay_save != null else []
	var chk := can_place(piece, pos, town_author, res, bps)
	if not bool(chk["ok"]):
		return {}
	if not town_author and bay_save != null:
		for k in piece.cost:
			bay_save.resources[k] = int(bay_save.resources[k]) - int(piece.cost[k])
	var pid := make_piece_id(_next_seq)
	_next_seq += 1
	var rec := _spawn_entry(pid, kit_id, pos, yaw, piece.max_hp)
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

func deconstruct_piece(pid: String, bay_save = null, refund := true) -> Dictionary:
	for i in placed.size():
		if str(placed[i]["id"]) != pid:
			continue
		var rec: Dictionary = placed[i]
		var piece := KitCatalog.get_piece(str(rec["kit_id"]))
		if refund and piece != null and bay_save != null:
			for k in piece.cost:
				bay_save.resources[k] = int(bay_save.resources.get(k, 0)) + int(piece.cost[k])
		var n: Node3D = rec.get("node")
		if n != null and is_instance_valid(n):
			n.queue_free()
		placed.remove_at(i)
		sync_to_save(bay_save)
		bay_changed.emit()
		return rec
	return {}

## Returns walkable surface Y over any placed KitPiece deck/walkway/bridge/stairs, or -1000.
func walkable_floor_y(world_pos: Vector3, current_y: float) -> float:
	var best := -1000.0
	for p in placed:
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
		var piece := KitCatalog.get_piece(str(p["kit_id"]))
		if piece == null or piece.walkable_half == Vector2.ZERO:
			continue
		var ppos: Vector3 = p["pos"]
		var lp: Vector3 = Basis(Vector3.UP, float(p["yaw"])) * (world_pos - ppos)
		if absf(lp.x) <= piece.walkable_half.x + 0.15 and absf(lp.z) <= piece.walkable_half.y + 0.15:
			return true
	return false

func count_with_tag(tag: String) -> int:
	var c := 0
	for p in placed:
		var kp := KitCatalog.get_piece(str(p["kit_id"]))
		if kp != null and kp.has_tag(tag) and int(p.get("hp", 100)) > 0:
			c += 1
	return c

func pieces_with_tag(tag: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in placed:
		var kp := KitCatalog.get_piece(str(p["kit_id"]))
		if kp != null and kp.has_tag(tag):
			out.append(p)
	return out

func repair_all(bay_save = null) -> int:
	var repaired := 0
	for p in placed:
		var kp := KitCatalog.get_piece(str(p["kit_id"]))
		if kp == null:
			continue
		if int(p.get("hp", kp.max_hp)) < kp.max_hp:
			p["hp"] = kp.max_hp
			repaired += 1
	if bay_save != null:
		sync_to_save(bay_save)
	if repaired > 0:
		bay_changed.emit()
	return repaired

# ------------------------------------------------------------------------------------------------
# Dev Town Author Mode: Export & Import Prefabs cleanly (used across P2, P7-P10, and W2 procgen!)
func export_prefab(prefab_name: String, origin: Vector3) -> Dictionary:
	var entries: Array = []
	for p in placed:
		var v: Vector3 = (p["pos"] as Vector3) - origin
		entries.append({
			"kit_id": str(p["kit_id"]),
			"offset": [snappedf(v.x, 0.05), snappedf(v.y, 0.05), snappedf(v.z, 0.05)],
			"yaw": snappedf(float(p["yaw"]), 0.001),
		})
	return {"prefab": prefab_name, "version": 1, "pieces": entries}

func save_prefab_file(prefab_name: String, path: String, origin: Vector3) -> Error:
	var payload := export_prefab(prefab_name, origin)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return OK

func load_prefab_file(path: String, origin: Vector3, rot_yaw := 0.0, replace := false, bay_save = null) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return 0
	return import_prefab(parsed as Dictionary, origin, rot_yaw, replace, bay_save)

func import_prefab(data: Dictionary, origin: Vector3, rot_yaw := 0.0, replace := false, bay_save = null) -> int:
	if replace:
		clear_all()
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
	if bay_save != null:
		sync_to_save(bay_save)
		bay_changed.emit()
	return count
