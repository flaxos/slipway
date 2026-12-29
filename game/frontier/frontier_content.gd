extends Node3D
## Sprint W3 · Procedural Frontier Gameplay Content.
## Attaches interactive POIs to streamed ProcgenFrontier chunks beyond the Storm Wall:
##   - "wreck": Rare Abyssal Shipwrecks (+4 Brass, +2 Caldera Silk, +2 Volcanic Ore)
##   - "haven": Defended Corsair Pirate Havens (airborne intercept / guns [Ctrl] -> +Brass/Scrap/Fittings)
##   - "outpost": Claimable Frontier Islands (3 Planks, 2 Fittings, 2 Brass -> ongoing regional supply drops)

const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const OUTPOST_CLAIM_COST := {"planks": 3, "fittings": 2, "brass": 2}
const FRONTIER_CONVOY_INTERVAL := 12.0

var _pois: Dictionary = {}  ## chunk_id -> {id, kind, pos, node, ...}
var _save = null
var _convoy_timer := 0.0
var convoy_deliveries := 0
var last_event_msg := ""
var _steam_mat: ShaderMaterial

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

func _ensure_steam_mat() -> ShaderMaterial:
	if _steam_mat == null:
		_steam_mat = ShaderMaterial.new()
		_steam_mat.shader = STEAM_PUFF_SHADER
		_steam_mat.render_priority = 1
	return _steam_mat

func _tint_corsair_gannet(node: Node, iron_m: Material, crim_m: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null:
					if sm.resource_name == "SailclothCream":
						mi.set_surface_override_material(si, iron_m)
					elif sm.resource_name == "HandPaintedVermilion":
						mi.set_surface_override_material(si, crim_m)
	for c in node.get_children():
		_tint_corsair_gannet(c, iron_m, crim_m)

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _steam_mat != null:
		_steam_mat.set_shader_parameter("daylight", day)
		_steam_mat.set_shader_parameter("golden", gold)
		_steam_mat.set_shader_parameter("twilight", twi)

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

		# Tilted sunken hull ribs jutting out of open surf + sculpted coral-brass radial engine relic & abyssal vent steam!
		for ri in 5:
			var rib := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.85, 7.2, 1.1)
			rib.mesh = bm
			rib.material_override = timber_m
			rib.position = Vector3(-6.0 + float(ri) * 3.0, 1.4, sin(float(ri)) * 1.2)
			rib.rotation = Vector3(0.28, 0.2 * ri, -0.35)
			poi_node.add_child(rib)
		var turbine := Node3D.new()
		turbine.name = "AbyssalRelicMount"
		turbine.position = Vector3(0.0, 0.35, 0.0)
		turbine.visible = not looted
		poi_node.add_child(turbine)
		var relic_glb := KitVisuals.build_hero_prop("wreck_relic_engine")
		if relic_glb != null:
			relic_glb.name = "AbyssalRelicEngineGLB"
			relic_glb.scale = Vector3.ONE * 1.55
			relic_glb.rotation = Vector3(0.20, 0.45, -0.15)
			turbine.add_child(relic_glb)
		else:
			var fb_t := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 1.4; tm.bottom_radius = 1.8; tm.height = 3.2; tm.radial_segments = 10
			fb_t.mesh = tm
			fb_t.material_override = brass_m
			fb_t.position = Vector3(0, 1.6, 0)
			fb_t.rotation = Vector3(0.3, 0.2, 0.4)
			turbine.add_child(fb_t)
		var vsteam := GPUParticles3D.new()
		vsteam.name = "AbyssalWreckSteam"
		vsteam.position = Vector3(-1.8, 1.8, 1.2)
		vsteam.amount = 24
		vsteam.lifetime = 5.0
		vsteam.preprocess = 3.0
		vsteam.emitting = true
		vsteam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vsteam.visibility_aabb = AABB(Vector3(-12.0, -2.0, -12.0), Vector3(24.0, 26.0, 24.0))
		var vproc := ParticleProcessMaterial.new()
		vproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		vproc.emission_sphere_radius = 1.2
		vproc.direction = Vector3(0.2, 1.0, -0.1).normalized()
		vproc.spread = 22.0
		vproc.initial_velocity_min = 1.8
		vproc.initial_velocity_max = 3.2
		vproc.gravity = Vector3(0.25, 0.3, -0.15)
		var vgrad := Gradient.new()
		vgrad.set_color(0, Color(0.76, 0.96, 0.94, 0.0))
		vgrad.add_point(0.20, Color(0.80, 0.96, 0.94, 0.70))
		vgrad.set_color(1, Color(0.95, 0.96, 0.96, 0.0))
		var vgt := GradientTexture1D.new()
		vgt.gradient = vgrad
		vproc.color_ramp = vgt
		vsteam.process_material = vproc
		var vq := QuadMesh.new()
		vq.size = Vector2(3.6, 3.6)
		vq.material = _ensure_steam_mat()
		vsteam.draw_pass_1 = vq
		poi_node.add_child(vsteam)
		var buoy := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(1.1, 2.2, 1.1)
		buoy.mesh = lm
		buoy.material_override = buoy_m
		buoy.position = Vector3(3.4, 4.2, -1.8)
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
		var crim_m := _std(Color("#b8352a"), 0.65, 0.12)
		var red_m := _std(Color("#543030"), 0.85) if cleared else _emissive(Color("#ff4733"), 2.2)

		var fort_root := Node3D.new()
		fort_root.name = "FrontierHavenFortGLB"
		poi_node.add_child(fort_root)
		var base_b := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(9.4, 2.4, 9.4)
		base_b.mesh = bbm
		base_b.material_override = iron_m
		base_b.position = Vector3(0, 0.8, 0)
		fort_root.add_child(base_b)
		for px in [-4.0, 4.0]:
			for pz in [-4.0, 4.0]:
				var pil := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.55; pm.bottom_radius = 0.72; pm.height = 7.0; pm.radial_segments = 8
				pil.mesh = pm
				pil.material_override = iron_m
				pil.position = Vector3(px, -2.8, pz)
				fort_root.add_child(pil)
		var h_turret := KitVisuals.build_piece_node("flak_turret_dock", false)
		h_turret.position = Vector3(-2.1, 2.1, -1.8)
		fort_root.add_child(h_turret)
		var h_shack := KitVisuals.build_piece_node("watch_lantern_shack", false)
		h_shack.position = Vector3(2.0, 2.1, 1.4)
		fort_root.add_child(h_shack)
		var h_gunboat := KitVisuals.build_hero_prop("corsair_gunboat")
		if h_gunboat != null:
			h_gunboat.name = "HavenDockedGunboatGLB"
			h_gunboat.position = Vector3(-9.5, -0.8, 4.0)
			h_gunboat.rotation.y = 0.72
			fort_root.add_child(h_gunboat)
		var beacon := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.84, 1.08, 0.84)
		beacon.mesh = lbm
		beacon.material_override = red_m
		beacon.position = Vector3(2.0, 6.85, 1.4)
		poi_node.add_child(beacon)

		var raider := Node3D.new()
		raider.visible = not cleared
		poi_node.add_child(raider)
		var r_props: Array[Node3D] = []
		var gannet := BayFleet.load_craft_model("gannet", r_props)
		if gannet != null and gannet.get_child_count() > 0:
			gannet.name = "FrontierCorsairGannetGLB"
			gannet.scale = Vector3.ONE * 1.15
			_tint_corsair_gannet(gannet, iron_m, crim_m)
			raider.add_child(gannet)
		else:
			var wing := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(12.5, 0.35, 2.4)
			wing.mesh = wm
			wing.material_override = crim_m
			raider.add_child(wing)
			var fuse := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(1.8, 1.4, 7.6)
			fuse.mesh = fm
			fuse.material_override = iron_m
			raider.add_child(fuse)

		meta["pos"] = hpos
		meta["cleared"] = cleared
		meta["hp"] = 0.0 if cleared else 80.0
		meta["beacon"] = beacon
		meta["raider"] = raider
		meta["raider_props"] = r_props
		meta["warned"] = false

	elif kind == "outpost":
		var opos: Vector3 = dock_p * Vector3(1, 0, 1) + Vector3(0.0, 1.15, 0.0)
		poi_node.position = opos
		var claimed: bool = _save != null and _save.frontier_claims.has(cid)
		var iron_m := _std(Color("#343c44"), 0.55, 0.5)
		var aqua_m := _emissive(Color("#5ce8d4"), 1.6)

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
		derrick.name = "FrontierOutpostBeaconGLB"
		derrick.visible = claimed
		poi_node.add_child(derrick)
		var bcn := KitVisuals.build_piece_node("outpost_beacon", false)
		bcn.scale = Vector3.ONE * 1.35
		derrick.add_child(bcn)
		var pier := KitVisuals.build_piece_node("covered_pier", false)
		pier.position = Vector3(4.2, 0.0, 0.0)
		derrick.add_child(pier)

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
			if not (save.civic_state is Dictionary) or not bool((save.civic_state as Dictionary).get("frontier_unlocked", false)):
				return {"ok": false, "reason": "Frontier Expansion locked — celebrate Harbour Festival & complete a Post-Festival Ambition in Timetable [J] first!"}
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
				var rprops: Array = m.get("raider_props", [])
				for rp in rprops:
					if rp is Node3D and is_instance_valid(rp):
						(rp as Node3D).rotation.z += dt * 36.0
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
