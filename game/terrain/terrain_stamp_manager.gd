extends Node3D
## Sprint D4 · Live Runtime Terrain Stamp Authoring Manager.
## Places, scales, deletes, and persists authorable TerrainStamp landforms (plateaus, sea stacks,
## carved mesas, sea arches, cliff shelves), registering live ShoreContact terrain colliders,
## walkable plateau tops, and build sockets automatically!

signal stamps_changed()

const Archipelago = preload("res://game/terrain/archipelago.gd")
const TerrainStamp = preload("res://game/terrain/terrain_stamp.gd")
const Contact = preload("res://game/shore_contact.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Palette = preload("res://game/palette.gd")

const STAMP_KINDS := ["plateau", "sea_stack", "carved_mesa", "sea_arch", "cliff_shelf"]
const STAMP_META := {
	"plateau": {"label": "Basalt Build Plateau", "half": Vector2(14.0, 13.0), "height": 12.0},
	"sea_stack": {"label": "Jagged Sea Stack", "radius": 11.0, "height": 24.0},
	"carved_mesa": {"label": "Carved Sea-Cave Mesa", "half": Vector2(16.0, 14.0), "height": 18.0},
	"sea_arch": {"label": "Volcanic Sea Arch", "span": 28.0, "height": 22.0},
	"cliff_shelf": {"label": "Cliffside Terrace Shelf", "half": Vector2(11.0, 9.5), "height": 9.5},
}

var placed: Array[Dictionary] = []  ## [{id, kind, pos, yaw, scale_w, scale_h, node, top_y, half_xz, bay_surf_ref, bay_sock_refs}]
var _next_seq := 1
var _npr = null
var _arch_helper: Node3D = null

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_arch_helper = Archipelago.new()
	_arch_helper.build_default = false
	_arch_helper.name = "StampMeshHelper"
	add_child(_arch_helper)

static func is_valid_kind(kind: String) -> bool:
	return kind in STAMP_KINDS

func clear_all(bay_save = null) -> void:
	for rec in placed:
		_unregister_bay_hooks(rec)
		var n: Node3D = rec.get("node") as Node3D
		if n != null and is_instance_valid(n):
			n.queue_free()
	placed.clear()
	_next_seq = 1
	if bay_save != null:
		sync_to_save(bay_save)
	stamps_changed.emit()

func place_stamp(kind: String, world_pos: Vector3, yaw := 0.0, scale_w := 1.0, scale_h := 1.0, bay_save = null, forced_id := "") -> Dictionary:
	if not is_valid_kind(kind):
		return {}
	var sw := clampf(scale_w, 0.45, 2.8)
	var sh := clampf(scale_h, 0.45, 2.8)
	var sid := forced_id if not forced_id.is_empty() else "stamp_%d" % _next_seq
	_next_seq += 1
	if sid.begins_with("stamp_"):
		_next_seq = maxi(_next_seq, int(sid.trim_prefix("stamp_")) + 1)

	var base_pos := Vector3(world_pos.x, 0.0, world_pos.z)
	var meta: Dictionary = STAMP_META[kind]
	var rmat := Archipelago.shared_rock_material()
	var built_node: Node3D = null
	var top_y := -1000.0
	var half_xz := Vector2.ZERO
	var bay_surf_ref: Variant = null
	var bay_sock_refs: Array = []

	match kind:
		"plateau":
			half_xz = (meta["half"] as Vector2) * sw
			var h := float(meta["height"]) * sh
			var res := TerrainStamp.build_plateau(self, Vector3.ZERO, sid, base_pos, half_xz, h, rmat, Palette.SAGE, true)
			built_node = res["node"] as Node3D
			built_node.rotation.y = -yaw
			top_y = h
		"cliff_shelf":
			half_xz = (meta["half"] as Vector2) * sw
			var h := float(meta["height"]) * sh
			var res := TerrainStamp.build_cliff_shelf(self, sid, base_pos, half_xz, h, rmat, true)
			built_node = res["node"] as Node3D
			built_node.rotation.y = -yaw
			top_y = h
		"carved_mesa":
			half_xz = (meta["half"] as Vector2) * sw
			var h := float(meta["height"]) * sh
			var res := TerrainStamp.build_cave_mesa(self, sid, base_pos, half_xz, h, yaw, rmat)
			built_node = res["node"] as Node3D
			top_y = h
		"sea_arch":
			var sp := float(meta["span"]) * sw
			var h := float(meta["height"]) * sh
			var res := TerrainStamp.build_sea_arch(self, sid, base_pos, sp, h, yaw, rmat)
			built_node = res["node"] as Node3D
			top_y = -1000.0
		"sea_stack":
			var rad := float(meta["radius"]) * sw
			var h := float(meta["height"]) * sh
			built_node = TerrainStamp.build_sea_stack(_arch_helper, self, sid, base_pos, rad, h, yaw, rmat)
			var csh := CylinderShape3D.new()
			csh.top_radius = rad * 0.55
			csh.bottom_radius = rad * 0.95
			csh.height = h
			Contact.solid(built_node, csh, Vector3(0.0, h * 0.5, 0.0), Contact.TERRAIN)
			top_y = -1000.0

	if built_node == null:
		return {}
	if _npr != null:
		_npr.convert_subtree(built_node)

	# Register walkable plateau/mesa/shelf top surface & build sockets into FirstLightBay so PilotWalk, BayBuilder & NavGraph see them live!
	if top_y > 0.0 and half_xz.x > 1.0:
		var lp := base_pos - FirstLightBay.CENTER
		var surf := [
			lp.x - half_xz.x, lp.x + half_xz.x,
			lp.z - half_xz.y, lp.z + half_xz.y,
			top_y, "Authored " + str(meta["label"]), false,
		]
		FirstLightBay.extra_surfaces.append(surf)
		bay_surf_ref = surf
		var s_top := {"offset": Vector3(lp.x, top_y, lp.z), "dir": Vector3(0.0, 1.0, 0.0), "accepts": ["shelter", "lookout", "turret", "building", "rig_mount", "winch", "beacon", "workshop"]}
		var s_edge := {"offset": Vector3(lp.x, top_y, lp.z - half_xz.y), "dir": Vector3(0.0, 0.0, -1.0), "accepts": ["dock", "walkway", "bridge", "rig_mount", "turret", "lift"]}
		FirstLightBay.extra_sockets.append(s_top)
		FirstLightBay.extra_sockets.append(s_edge)
		bay_sock_refs = [s_top, s_edge]

	var rec := {
		"id": sid,
		"kind": kind,
		"pos": base_pos,
		"yaw": yaw,
		"scale_w": sw,
		"scale_h": sh,
		"node": built_node,
		"top_y": top_y,
		"half_xz": half_xz,
		"bay_surf_ref": bay_surf_ref,
		"bay_sock_refs": bay_sock_refs,
	}
	placed.append(rec)
	if bay_save != null:
		sync_to_save(bay_save)
	stamps_changed.emit()
	return rec

func _unregister_bay_hooks(rec: Dictionary) -> void:
	var sref: Variant = rec.get("bay_surf_ref", null)
	if sref != null:
		var idx := FirstLightBay.extra_surfaces.find(sref)
		if idx >= 0:
			FirstLightBay.extra_surfaces.remove_at(idx)
	for sk in rec.get("bay_sock_refs", []):
		var sidx := FirstLightBay.extra_sockets.find(sk)
		if sidx >= 0:
			FirstLightBay.extra_sockets.remove_at(sidx)

func remove_stamp(stamp_id: String, bay_save = null) -> bool:
	for i in placed.size():
		if str(placed[i]["id"]) == stamp_id:
			var rec: Dictionary = placed[i]
			_unregister_bay_hooks(rec)
			var n: Node3D = rec.get("node") as Node3D
			if n != null and is_instance_valid(n):
				n.queue_free()
			placed.remove_at(i)
			if bay_save != null:
				sync_to_save(bay_save)
			stamps_changed.emit()
			return true
	return false

func remove_nearest(world_pos: Vector3, reach := 48.0, bay_save = null) -> Dictionary:
	var best_i := -1
	var best_d := reach
	for i in placed.size():
		var p: Vector3 = placed[i]["pos"]
		var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
		if d < best_d:
			best_d = d
			best_i = i
	if best_i < 0:
		return {"ok": false, "reason": "No authored terrain stamp within %.0f m" % reach}
	var rec: Dictionary = placed[best_i]
	var sid := str(rec["id"])
	var lbl := str(STAMP_META.get(str(rec["kind"]), {}).get("label", str(rec["kind"])))
	remove_stamp(sid, bay_save)
	return {"ok": true, "id": sid, "label": lbl}

## Walkable floor query over authored plateaus / carved mesas / cliff shelves (used by PilotWalk & BayBuilder).
func walkable_floor_near(world_pos: Vector3, current_y: float) -> float:
	var best := -1000.0
	for rec in placed:
		var ty: float = float(rec.get("top_y", -1000.0))
		if ty < 0.0 or absf(ty - current_y) > 3.2:
			continue
		var hxz: Vector2 = rec.get("half_xz", Vector2.ZERO)
		if hxz.x <= 0.1:
			continue
		var p: Vector3 = rec["pos"]
		var rel := Basis(Vector3.UP, float(rec.get("yaw", 0.0))) * (world_pos - p)
		if absf(rel.x) <= hxz.x + 0.35 and absf(rel.z) <= hxz.y + 0.35:
			best = maxf(best, ty)
	return best

func sync_to_save(bay_save) -> void:
	if bay_save == null:
		return
	var arr: Array = []
	for rec in placed:
		var p: Vector3 = rec["pos"]
		arr.append({
			"id": str(rec["id"]),
			"kind": str(rec["kind"]),
			"pos": [snappedf(p.x, 0.05), snappedf(p.y, 0.05), snappedf(p.z, 0.05)],
			"yaw": snappedf(float(rec["yaw"]), 0.001),
			"scale_w": snappedf(float(rec["scale_w"]), 0.01),
			"scale_h": snappedf(float(rec["scale_h"]), 0.01),
		})
	bay_save.terrain_stamps = arr

func load_from_save(bay_save) -> void:
	clear_all(null)
	if bay_save == null or not (bay_save.get("terrain_stamps") is Array):
		return
	for raw in bay_save.terrain_stamps:
		if not raw is Dictionary:
			continue
		var pa: Array = raw.get("pos", [0.0, 0.0, 0.0])
		if pa.size() != 3:
			continue
		place_stamp(
			str(raw.get("kind", "")),
			Vector3(float(pa[0]), float(pa[1]), float(pa[2])),
			float(raw.get("yaw", 0.0)),
			float(raw.get("scale_w", 1.0)),
			float(raw.get("scale_h", 1.0)),
			null,
			str(raw.get("id", ""))
		)

func export_stamps(origin: Vector3) -> Array:
	var out: Array = []
	for rec in placed:
		var v: Vector3 = (rec["pos"] as Vector3) - origin
		out.append({
			"kind": str(rec["kind"]),
			"offset": [snappedf(v.x, 0.05), snappedf(v.y, 0.05), snappedf(v.z, 0.05)],
			"yaw": snappedf(float(rec["yaw"]), 0.001),
			"scale_w": snappedf(float(rec["scale_w"]), 0.01),
			"scale_h": snappedf(float(rec["scale_h"]), 0.01),
		})
	return out

func import_stamps(stamps_arr: Array, origin: Vector3, rot_yaw := 0.0, bay_save = null) -> int:
	var basis := Basis(Vector3.UP, -rot_yaw)
	var cnt := 0
	for item in stamps_arr:
		if not item is Dictionary:
			continue
		var kind := str(item.get("kind", ""))
		var ov: Array = item.get("offset", [0.0, 0.0, 0.0])
		if not is_valid_kind(kind) or ov.size() != 3:
			continue
		var wpos := origin + basis * Vector3(float(ov[0]), float(ov[1]), float(ov[2]))
		var wyaw := wrapf(float(item.get("yaw", 0.0)) + rot_yaw, -PI, PI)
		var sw := float(item.get("scale_w", 1.0))
		var sh := float(item.get("scale_h", 1.0))
		if not place_stamp(kind, wpos, wyaw, sw, sh, null).is_empty():
			cnt += 1
	if bay_save != null:
		sync_to_save(bay_save)
	return cnt
