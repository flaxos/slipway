extends Node3D
## Sprint W3 · Procedural Frontier Gameplay Content.
## Attaches interactive POIs to streamed ProcgenFrontier chunks beyond the Storm Wall:
##   - "wreck": Rare Abyssal Shipwrecks (+4 Brass, +2 Caldera Silk, +2 Volcanic Ore)
##   - "haven": Defended Corsair Pirate Havens (airborne intercept / guns [Ctrl] -> +Brass/Scrap/Fittings)
##   - "outpost": Claimable Frontier Islands (3 Planks, 2 Fittings, 2 Brass -> ongoing regional supply drops)

const Palette = preload("res://game/palette.gd")

const OUTPOST_CLAIM_COST := {"planks": 3, "fittings": 2, "brass": 2}
const FRONTIER_CONVOY_INTERVAL := 12.0

var _pois: Dictionary = {}  ## chunk_id -> {id, kind, pos, node, ...}
var _save = null
var _convoy_timer := 0.0
var convoy_deliveries := 0
var last_event_msg := ""

func _std(col: Color, rough := 0.78, metal := 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _emissive(col: Color, energy := 1.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

## Callback invoked synchronously inside ProcgenFrontier._load_chunk(key).
func build_chunk_poi(chunk_root: Node3D, spec: Dictionary) -> Dictionary:
	var cid := str(spec.get("id", ""))
	var kind := str(spec.get("poi", "none"))
	if kind == "none" or cid.is_empty():
		return {}
	var dock_p: Vector3 = spec["dock_pos"]
	var isle_p: Vector3 = spec["island_pos"]
	var out_dir := Vector3(dock_p.x - isle_p.x, 0.0, dock_p.z - isle_p.z).normalized()
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3.FORWARD

	var poi_node := Node3D.new()
	poi_node.name = "FrontierPOI_" + kind
	chunk_root.add_child(poi_node)
	var meta := {"id": cid, "kind": kind, "node": poi_node}

	if kind == "wreck":
		var wpos: Vector3 = dock_p * Vector3(1, 0, 1) + out_dir * 42.0 + Vector3(0.0, 0.2, 0.0)
		poi_node.position = wpos
		var timber_m := _std(Color("#543d2b"), 0.90)
		var brass_m := _std(Palette.BRASS_BRIGHT, 0.32, 0.7)
		var looted: bool = _save != null and _save.frontier_wrecks_looted.has(cid)
		var buoy_m := _std(Color("#445058"), 0.8) if looted else _emissive(Color("#54f0c8"), 2.1)

		# Tilted sunken hull ribs jutting out of open surf
		for ri in 5:
			var rib := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.85, 7.2, 1.1)
			rib.mesh = bm
			rib.material_override = timber_m
			rib.position = Vector3(-6.0 + float(ri) * 3.0, 1.4, sin(float(ri)) * 1.2)
			rib.rotation = Vector3(0.28, 0.2 * ri, -0.35)
			poi_node.add_child(rib)
		var turbine := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 1.4; tm.bottom_radius = 1.8; tm.height = 3.2; tm.radial_segments = 10
		turbine.mesh = tm
		turbine.material_override = brass_m
		turbine.position = Vector3(0, 1.6, 0)
		turbine.rotation = Vector3(0.3, 0.2, 0.4)
		turbine.visible = not looted
		poi_node.add_child(turbine)
		var buoy := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(1.1, 2.2, 1.1)
		buoy.mesh = lm
		buoy.material_override = buoy_m
		buoy.position = Vector3(0.0, 4.5, 0.0)
		poi_node.add_child(buoy)

		meta["pos"] = wpos
		meta["looted"] = looted
		meta["turbine"] = turbine
		meta["buoy"] = buoy

	elif kind == "haven":
		var hpos: Vector3 = dock_p * Vector3(1, 0, 1) + out_dir * 26.0 + Vector3(0.0, 1.0, 0.0)
		poi_node.position = hpos
		var cleared: bool = _save != null and _save.frontier_havens_cleared.has(cid)
		var iron_m := _std(Color("#2b282e"), 0.55, 0.5)
		var red_m := _std(Color("#543030"), 0.85) if cleared else _emissive(Color("#ff4733"), 2.2)

		var base_b := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(6.5, 8.0, 6.5)
		base_b.mesh = bbm
		base_b.material_override = iron_m
		base_b.position = Vector3(0, 4.0, 0)
		poi_node.add_child(base_b)
		var beacon := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(1.6, 2.0, 1.6)
		beacon.mesh = lbm
		beacon.material_override = red_m
		beacon.position = Vector3(0, 9.2, 0)
		poi_node.add_child(beacon)

		var raider := Node3D.new()
		raider.visible = not cleared
		poi_node.add_child(raider)
		var wing := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(12.5, 0.35, 2.4)
		wing.mesh = wm
		wing.material_override = _std(Color("#a83428"), 0.65, 0.2)
		raider.add_child(wing)
		var fuse := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(1.8, 1.4, 7.6)
		fuse.mesh = fm
		fuse.material_override = _std(Color("#363138"), 0.65, 0.3)
		raider.add_child(fuse)

		meta["pos"] = hpos
		meta["cleared"] = cleared
		meta["hp"] = 0.0 if cleared else 80.0
		meta["beacon"] = beacon
		meta["raider"] = raider
		meta["warned"] = false

	elif kind == "outpost":
		var opos: Vector3 = dock_p * Vector3(1, 0, 1) + Vector3(0.0, 1.15, 0.0)
		poi_node.position = opos
		var claimed: bool = _save != null and _save.frontier_claims.has(cid)
		var brass_m := _std(Palette.BRASS_BRIGHT, 0.35, 0.65)
		var iron_m := _std(Color("#343c44"), 0.55, 0.5)
		var aqua_m := _emissive(Color("#5ce8d4"), 1.6)
		var amber_m := _emissive(Palette.AMBER_GLOW, 2.2)

		var stake := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.25; sm.bottom_radius = 0.35; sm.height = 5.5
		stake.mesh = sm
		stake.material_override = iron_m
		stake.position = Vector3(0, 2.75, 0)
		stake.visible = not claimed
		poi_node.add_child(stake)
		var smark := MeshInstance3D.new()
		var smb := BoxMesh.new()
		smb.size = Vector3(0.85, 0.95, 0.85)
		smark.mesh = smb
		smark.material_override = aqua_m
		smark.position = Vector3(0, 5.8, 0)
		smark.visible = not claimed
		poi_node.add_child(smark)

		var derrick := Node3D.new()
		derrick.visible = claimed
		poi_node.add_child(derrick)
		for lx in [-1.6, 1.6]:
			for lz in [-1.6, 1.6]:
				var leg := MeshInstance3D.new()
				var lm := BoxMesh.new()
				lm.size = Vector3(0.32, 9.5, 0.32)
				leg.mesh = lm
				leg.material_override = iron_m
				leg.position = Vector3(lx * 0.8, 4.75, lz * 0.8)
				derrick.add_child(leg)
		var crown := MeshInstance3D.new()
		var crm := BoxMesh.new()
		crm.size = Vector3(3.2, 0.48, 3.2)
		crown.mesh = crm
		crown.material_override = brass_m
		crown.position = Vector3(0, 9.6, 0)
		derrick.add_child(crown)
		var lamp := MeshInstance3D.new()
		var lab := BoxMesh.new()
		lab.size = Vector3(0.85, 0.95, 0.85)
		lamp.mesh = lab
		lamp.material_override = amber_m
		lamp.position = Vector3(0, 10.4, 0)
		derrick.add_child(lamp)

		meta["pos"] = opos
		meta["claimed"] = claimed
		meta["stake"] = stake
		meta["smark"] = smark
		meta["derrick"] = derrick

	_pois[cid] = meta
	return meta

func sync_from_save(save) -> void:
	_save = save
	for cid in _pois.keys():
		var m: Dictionary = _pois[cid]
		var nd: Variant = m.get("node")
		if not is_instance_valid(nd):
			_pois.erase(cid)
			continue
		var kind := str(m.get("kind", ""))
		if kind == "wreck":
			var looted: bool = save != null and save.frontier_wrecks_looted.has(cid)
			m["looted"] = looted
			if m.get("turbine") != null and is_instance_valid(m["turbine"]):
				(m["turbine"] as Node3D).visible = not looted
			if m.get("buoy") != null and is_instance_valid(m["buoy"]):
				(m["buoy"] as MeshInstance3D).material_override = _std(Color("#445058"), 0.8) if looted else _emissive(Color("#54f0c8"), 2.1)
		elif kind == "haven":
			var cleared: bool = save != null and save.frontier_havens_cleared.has(cid)
			m["cleared"] = cleared
			m["hp"] = 0.0 if cleared else 80.0
			if m.get("raider") != null and is_instance_valid(m["raider"]):
				(m["raider"] as Node3D).visible = not cleared
			if m.get("beacon") != null and is_instance_valid(m["beacon"]):
				(m["beacon"] as MeshInstance3D).material_override = _std(Color("#543030"), 0.85) if cleared else _emissive(Color("#ff4733"), 2.2)
		elif kind == "outpost":
			var claimed: bool = save != null and save.frontier_claims.has(cid)
			m["claimed"] = claimed
			if m.get("stake") != null and is_instance_valid(m["stake"]):
				(m["stake"] as Node3D).visible = not claimed
			if m.get("smark") != null and is_instance_valid(m["smark"]):
				(m["smark"] as Node3D).visible = not claimed
			if m.get("derrick") != null and is_instance_valid(m["derrick"]):
				(m["derrick"] as Node3D).visible = claimed

func nearest_interactable(pos: Vector3, reach := 56.0) -> Dictionary:
	var best := {}
	var best_d := reach
	for cid in _pois.keys():
		var m: Dictionary = _pois[cid]
		var nd: Variant = m.get("node")
		if not is_instance_valid(nd):
			continue
		var kind := str(m.get("kind", ""))
		if kind == "wreck" and not bool(m.get("looted", false)):
			var d := Vector2((m["pos"] as Vector3).x - pos.x, (m["pos"] as Vector3).z - pos.z).length()
			if d < best_d:
				best_d = d
				best = m
		elif kind == "outpost" and not bool(m.get("claimed", false)):
			var d := Vector2((m["pos"] as Vector3).x - pos.x, (m["pos"] as Vector3).z - pos.z).length()
			if d < best_d:
				best_d = d
				best = m
	return best

func nearest_active_haven(pos: Vector3, reach := 260.0) -> Dictionary:
	var best := {}
	var best_d := reach
	for cid in _pois.keys():
		var m: Dictionary = _pois[cid]
		if str(m.get("kind", "")) != "haven" or bool(m.get("cleared", false)):
			continue
		var nd: Variant = m.get("node")
		if not is_instance_valid(nd):
			continue
		var d := (m["pos"] as Vector3).distance_to(pos)
		if d < best_d:
			best_d = d
			best = m
	return best

func interact_f(pos: Vector3, reach: float, save, free_author := false) -> Dictionary:
	_save = save
	var m := nearest_interactable(pos, reach)
	if m.is_empty():
		return {}
	var cid := str(m["id"])
	var kind := str(m["kind"])
	if kind == "wreck":
		if save != null and not save.frontier_wrecks_looted.has(cid):
			save.frontier_wrecks_looted.append(cid)
			save.resources["brass"] = mini(99999, int(save.resources["brass"]) + 4)
			save.resources["caldera_silk"] = mini(99999, int(save.resources["caldera_silk"]) + 2)
			save.resources["volcanic_ore"] = mini(99999, int(save.resources["volcanic_ore"]) + 2)
		sync_from_save(save)
		return {"ok": true, "msg": "Salvaged Abyssal Wreck (%s): +4 Brass, +2 Caldera Silk, +2 Volcanic Ore!" % cid}
	elif kind == "outpost":
		if save == null:
			return {"ok": false, "reason": "No save"}
		if not free_author:
			for k in OUTPOST_CLAIM_COST:
				if int(save.resources.get(k, 0)) < int(OUTPOST_CLAIM_COST[k]):
					return {"ok": false, "reason": "Need 3 Planks, 2 Fittings & 2 Brass to claim Frontier Island"}
			for k in OUTPOST_CLAIM_COST:
				save.resources[k] = int(save.resources[k]) - int(OUTPOST_CLAIM_COST[k])
		if not save.frontier_claims.has(cid):
			save.frontier_claims.append(cid)
		sync_from_save(save)
		return {"ok": true, "msg": "Claimed Frontier Island (%s)! Automated regional convoy supply active." % cid}
	return {}

func fire_at_haven(pos: Vector3, save) -> Dictionary:
	_save = save
	if save != null and save.peaceful_harbour:
		return {}
	var h := nearest_active_haven(pos, 260.0)
	if h.is_empty():
		return {}
	var cid := str(h["id"])
	var hp := float(h.get("hp", 80.0)) - 40.0
	h["hp"] = hp
	if hp <= 0.0:
		h["cleared"] = true
		if save != null and not save.frontier_havens_cleared.has(cid):
			save.frontier_havens_cleared.append(cid)
			save.resources["brass"] = mini(99999, int(save.resources["brass"]) + 3)
			save.resources["scrap"] = mini(99999, int(save.resources["scrap"]) + 3)
			save.resources["fittings"] = mini(99999, int(save.resources["fittings"]) + 2)
		sync_from_save(save)
		return {"ok": true, "cleared": true, "msg": "Neutralised Corsair Pirate Haven (%s)! +3 Brass, +3 Scrap, +2 Fittings." % cid}
	return {"ok": true, "cleared": false, "msg": "Direct cannon hit on Frontier Pirate Haven (%d/80 HP left)!" % roundi(hp)}

func step(dt: float, clock: float, focus_pos: Vector3, save) -> void:
	_save = save
	last_event_msg = ""
	# Prune stale POI map references evicted by ProcgenFrontier
	for cid in _pois.keys():
		var m: Dictionary = _pois[cid]
		var nd: Variant = m.get("node")
		if not is_instance_valid(nd):
			_pois.erase(cid)
			continue
		if str(m.get("kind", "")) == "haven" and not bool(m.get("cleared", false)):
			var r_var: Variant = m.get("raider")
			if is_instance_valid(r_var):
				var r := r_var as Node3D
				var ang := clock * 0.72 + float(cid.hash() % 100) * 0.06
				r.position = Vector3(cos(ang) * 58.0, 38.0 + sin(clock * 1.4) * 3.0, sin(ang) * 58.0)
				r.rotation.y = -ang + PI
			if save != null and not save.peaceful_harbour and not bool(m.get("warned", false)):
				if (m["pos"] as Vector3).distance_to(focus_pos) <= 240.0:
					m["warned"] = true
					last_event_msg = "⚠ FRONTIER PIRATE HAVEN (%s) SPOTTED! Guns [Ctrl] to engage or keep clear." % cid

	if save != null and not save.frontier_claims.is_empty():
		_convoy_timer += dt
		if _convoy_timer >= FRONTIER_CONVOY_INTERVAL:
			_convoy_timer -= FRONTIER_CONVOY_INTERVAL
			var n: int = save.frontier_claims.size()
			save.resources["caldera_silk"] = mini(99999, int(save.resources["caldera_silk"]) + n)
			save.resources["volcanic_ore"] = mini(99999, int(save.resources["volcanic_ore"]) + n)
			convoy_deliveries += n
			if last_event_msg.is_empty():
				last_event_msg = "Frontier Islands (%d): +%d Caldera Silk, +%d Volcanic Ore delivered!" % [n, n, n]
